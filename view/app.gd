extends Control
## The application shell: owns the profile, the settings, the session and the screens.

const HomeScreen = preload("res://view/home/home_screen.gd")
## The run's screen (the mine, the fight, the dock) is loaded after the workshop is up, on a
## worker thread (the owner's workshop review L2, December 2, 2026): about half the game's
## scripts, and so about half the wait before the first page. `_ensure_descent` makes it the
## moment it is needed, waiting for the load if it is not done yet.
const RUN_SCREEN: String = "res://view/run/descent_screen.gd"
## The phone's workshop pages, compiled on a worker after the first page is up.
const PHONE_PAGES: Array = ["res://view/phone/delvers_phone.gd", "res://view/phone/vault_phone.gd", "res://view/phone/market_phone.gd",
	"res://view/phone/bestiary_phone.gd", "res://view/phone/profile_phone.gd"]
const Tips = preload("res://view/ui/tips.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const FaceMarks = preload("res://view/dice/face_marks.gd")
const Lift = preload("res://view/home/lift.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const GameMenu = preload("res://view/menu/game_menu.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")

var saves: DeepSaveStore
var settings: Dictionary = {}
var profile: Dictionary = {}
var session: DeepSession
var home: Control
var _descent: Control = null
## The run's screen, for whoever asks from outside (the tools, the suites): made on the spot if it
## is not made yet, waiting for its load. The app itself reads `_descent`, which may be null.
var descent: Control:
	get:
		_ensure_descent()
		return _descent
## The run's screen asked for on a worker thread and not taken yet.
var _run_loading: bool = false
var menu: CanvasLayer
var _toasts: VBoxContainer
## How this lapidary reached the party they are in as a guest ({kind, address, port} or
## {kind, lobby}): the way back to its run if the game closes under them (`_offer_rejoin`).
var _joined: Dictionary = {}
## How long the fight has been won, in fight time, so the rail running out waits for the blow that won it.
var _won_for: float = 0.0
## How many times the workshop has been redrawn from the profile; see `_profile_changed`.
var _refreshes: int = 0
## While above zero, the workshop is not redrawn on every change; see `_back_home`.
var _home_held: int = 0
## Every "run_id:mine" whose final boss this lapidary has seen fall; see `_note_conquest`.
var _conquests: Dictionary = {}
## True for the frame between the Descend click putting the cage up and the run's screen
## being built behind it; see `_on_run_started`.
var _behind_cage: bool = false
const WON_BEAT: float = 1.2
## The most fight time one frame may play while a turn is sped up (see `_process`), and the
## wall's time a frame takes, smoothed.
const FRAME_GAME_MOST: float = 0.5
var _real_frame: float = 1.0 / 60.0
## A change made by looking (a stone seen) waits this long to be saved, so a sweep of the
## pointer over new tiles is one write; see `_touched`.
const TOUCH_SAVE_WAIT: float = 1.5
var _touch_pending: bool = false

func _ready() -> void:
	## The phone form is picked first: the canvas it lays everything out on is its own.
	DeepUi.phone = DeepUi.detect_phone()
	if DeepUi.phone:
		var window: Window = get_tree().root
		window.content_scale_size = DeepUi.PHONE_CANVAS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		DeepUi.fit_safe_area(window)
		window.size_changed.connect(func() -> void:
			DeepUi.fit_safe_area(window)
			get_tree().call_group(&"phone_safe_area", &"safe_area_changed"))
		## The safe area drawn over everything, when asked for (DEEPCUT_SAFE_OVERLAY=1, review E1).
		DeepUi.add_safe_overlay(window)
		## (The docks' measures are made the phone's as the run's screen is made, `_ensure_descent`.)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## Every stone's etch is worked out in the background before anyone opens the vault.
	if not Thumbs.headless():
		GemMesh.warm_etches()
	theme = DeepUi.theme()
	Tips.adopt_engine_tooltips(get_tree())
	## Leaning labels that clip their text keep room for their lean (DeepUi.lean_room).
	get_tree().node_added.connect(DeepUi.lean_watch)
	## A smaller window draws everything smaller: the smallest text grows to stay readable.
	if DisplayServer.get_name() != "headless":
		DeepUi.rescale(self)
		get_viewport().size_changed.connect(func() -> void: DeepUi.rescale(self))
	var backdrop := ColorRect.new()
	backdrop.color = DeepUi.INK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	saves = DeepSaveStore.new()
	settings = saves.load_settings()
	DeepAudio.start(self, settings)
	DeepMusic.start(self, settings)
	profile = saves.load_profile()
	## A save that was there but could not be read (damaged with no good backup, or written by a
	## newer version) is kept under a name of its own before a new profile is written over it.
	var kept_aside: String = saves.keep_aside("profile.json") if profile.is_empty() and saves.profile_unreadable else ""
	if not profile.is_empty() and DeepProfile.repair(profile):
		saves.save_profile(profile)
	if profile.is_empty():
		profile = DeepProfile.new_profile(str(settings.get("player_name", DeepProfile.DEFAULT_NAME)))
		saves.save_profile(profile)
		if not kept_aside.is_empty():
			toast.call_deferred("Your save could not be read, so a new profile was started. The old one is kept as %s." % kept_aside, DeepUi.BAD)
	elif profile.has("settings") or not profile.has("characters"):
		## A profile from before characters: its settings become characters, its vault stays.
		profile = DeepProfile.migrate(profile)
		saves.save_profile(profile)
	var upgraded: bool = DeepProfile.upgrade(profile)
	## A starter color given up for good before spares were handed back comes back now.
	var spared: bool = not DeepProfile.spare_starters(profile).is_empty()
	if DeepProfile.tidy(profile) or upgraded or spared or DeepEconomy.roll_day(profile):
		saves.save_profile(profile)
	Inspector.vault = profile.get("vault", {})
	session = DeepSession.new()
	session.saves = saves
	session.speed = float(settings.get("speed", 1.0))
	add_child(session)
	session.lobby_changed.connect(func(lobby: Dictionary) -> void:
		_announce_finds(lobby)
		_send_party_marks()
		_refresh_home(true))
	session.status_changed.connect(func(_status: String) -> void:
		## The lobby Invite opened is up: its invite list now.
		if _invite_on_open and session.is_host and not session.invite_code.is_empty():
			_invite_on_open = false
			_open_invites.call_deferred()
		elif _invite_on_open and _status in ["local", "offline"]:
			_invite_on_open = false
		## First, so the menu's word on the party below already knows a retry is under way.
		_sync_host_lost()
		_fetch_steam_avatar()
		_refresh_home())
	session.run_started.connect(_on_run_started)
	session.run_event.connect(_on_run_event)
	session.run_ended.connect(_on_run_ended)
	session.refused.connect(func(message: String) -> void:
		toast(message, DeepUi.BAD)
		if _descent != null and _descent.visible:
			_descent.refused())
	session.error.connect(func(message: String) -> void: toast(message, DeepUi.BAD))
	session.invited.connect(_on_invited)
	session.claimed.connect(_on_claimed)
	session.removed.connect(func(message: String) -> void:
		toast(message, DeepUi.MUTED, "party")
		_leave_party.call_deferred())
	home = HomeScreen.new()
	home.depart_requested.connect(_depart)
	home.member_changed.connect(func(fields: Dictionary) -> void: session.update_member(fields))
	home.mine_chosen.connect(func(mine: String) -> void: session.choose_mine(mine))
	home.daily_chosen.connect(func(date: String) -> void: session.choose_daily(date))
	home.hazard_chosen.connect(func(tier: int) -> void: session.choose_hazard(tier))
	home.spar_requested.connect(spar)
	home.host_requested.connect(_host)
	home.join_requested.connect(_join)
	home.steam_host_requested.connect(_host_steam)
	home.steam_join_requested.connect(_join_steam)
	home.invite_requested.connect(_invite)
	home.kick_requested.connect(func(id: String) -> void:
		if session.kick(id):
			toast("They are back in their own workshop.", DeepUi.MUTED, "party"))
	home.leave_party_requested.connect(_leave_party)
	home.profile_changed.connect(_profile_changed)
	## A small change made by looking (a stone seen, the Market opened): saved, nothing rebuilt.
	home.profile_touched.connect(_touched)
	home.menu_requested.connect(open_menu)
	home.settings_requested.connect(func() -> void:
		if not menu.is_open():
			menu.open_settings(settings, _menu_context()))
	home.player_name_requested.connect(_edit_player_name)
	add_child(home)
	## A window wider than 21:9 lays the screens in the middle of it, again as it changes.
	_fit_wide()
	get_viewport().size_changed.connect(_fit_wide)
	## The run's screen: at once with no window (the suites read it straight away); in a window
	## after the workshop's first frames (`_prewarm`), or the moment a run needs it.
	if DisplayServer.get_name() == "headless":
		_ensure_descent()
	menu = GameMenu.new()
	menu.settings_changed.connect(_apply_settings)
	menu.player_name_changed.connect(_rename_player)
	menu.closed.connect(_menu_closed)
	menu.abandon_requested.connect(func() -> void:
		## A bout in the Sparring Pit is simply left: nothing is at stake to abandon.
		if DeepSparring.is_bout(session.run):
			spar_leave()
			return
		session.send({"kind": "abandon"}))
	menu.leave_requested.connect(_leave_party)
	menu.join_requested.connect(_join_steam)
	menu.rejoin_requested.connect(_rejoin)
	menu.rejoin_declined.connect(_forget_party_run)
	menu.quit_requested.connect(_quit)
	menu.reopen_requested.connect(_reopen)
	menu.invite_requested.connect(_invite)
	menu.kick_requested.connect(_kick_from_menu)
	## The menu's word on the party follows the line as it opens and as the party comes back.
	session.status_changed.connect(func(_status: String) -> void:
		if menu.is_open():
			menu.reshow(_menu_context()))
	session.run_event.connect(func(event: Dictionary) -> void:
		if menu.is_open() and str(event.get("kind", "")) == "presence":
			menu.reshow(_menu_context()))
	## A guest whose host is gone mid-run is shown it and the way out in the menu, not only
	## told by a toast that fades: the room's buttons answer nothing until the host is back,
	## and a guest who missed the toast was stranded (November 20, 2026).
	session.status_changed.connect(func(status: String) -> void:
		if status == "lost" and not session.is_host and session.in_run() and _in_descent() and not menu.is_open():
			open_menu.call_deferred())
	add_child(menu)
	_apply_settings(true)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.alignment = BoxContainer.ALIGNMENT_CENTER
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.z_index = 100
	add_child(_toasts)
	## Starting the party alone sets its lobby and its status, and each drew the whole workshop:
	## three drawings in the first frame where one will do (December 2, 2026: a phone pays a
	## quarter second and more for each). Held, then drawn once below.
	_home_held += 1
	session.start_local(member())
	_home_held -= 1
	var checkpoint: Dictionary = saves.load_checkpoint()
	if bool(checkpoint.get("ok", false)):
		_cover_resume()
		session.resume_run(checkpoint.run, checkpoint.lobby)
		## The run is saved at a tunnel, a landing, the door of every room and the start of every
		## turn of a fight (November 21, 2026), so say so: a fight picks up at the start of the
		## turn it was left in, any other room starts over from its door, with the same creatures
		## and the same dice. A frame later, so it stands over the run and not under its dock.
		toast.call_deferred("Picked up where the expedition was saved. A fight goes on from the start of the turn you left it in; any other room starts over from its door.", DeepUi.MUTED, "lift")
	else:
		_refresh_home()
		if not str(checkpoint.get("set_aside", "")).is_empty():
			toast.call_deferred("The saved expedition could not be read and was set aside (%s)." % str(checkpoint.set_aside), DeepUi.BAD)
	_prewarm.call_deferred()
	## Started by Steam to answer a friend's invitation.
	var invited_to: String = SteamMessagesTransport.launch_lobby(OS.get_cmdline_args() + OS.get_cmdline_user_args())
	if not invited_to.is_empty():
		_on_invited.call_deferred(invited_to)
	elif not bool(checkpoint.get("ok", false)) and not settings.get("party_run", {}).is_empty():
		_offer_rejoin.call_deferred()

func _in_descent() -> bool:
	## The run's screen is made and on show.
	return _descent != null and _descent.visible

func _cover_resume() -> void:
	## A saved run picked up as the game starts: the workshop stood for 10 to 16 seconds while
	## the run's screen loaded ("Waiting for everyone to be ready.", a grey DESCEND), and a key
	## pressed then reached the run once it was up (a 3 took the third spoils card; December 5,
	## 2026). A plain cover stands over it until the run's screen is up, taking every key and press.
	if DeepUi.headless():
		return
	var cover := ResumeCover.new()
	cover.done = func() -> bool: return _in_descent() or not session.in_run()
	add_child(cover)

class ResumeCover extends Control:
	## "Resuming your dig…" on the ink, over everything but the toasts, until `done` says the
	## run's screen is up; then a moment more (what was pressed while the screen was being built
	## arrives after it) as it fades. Every key and press meanwhile is spent here.
	var done: Callable = Callable()
	var _left: float = -1.0
	var _born: int = 0

	func _ready() -> void:
		_born = Time.get_ticks_msec()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 95
		var middle := CenterContainer.new()
		middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(middle)
		var row := DeepUi.hbox(middle, DeepUi.gap_px(14))
		DeepUi.icon(row, "lift", DeepUi.glyph_px(30, 0), DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var said := DeepUi.label(row, "Resuming your dig…", 30, DeepUi.PAPER)
		said.add_theme_font_override("font", DeepUi.display_font())

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), DeepUi.INK)

	func _input(event: InputEvent) -> void:
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()

	func _process(delta: float) -> void:
		if _left < 0.0:
			## Up for at most a minute and a half, whatever happens.
			if (done.is_valid() and bool(done.call())) or Time.get_ticks_msec() - _born > 90000:
				_left = 0.35
			return
		_left -= delta
		modulate.a = clampf(_left / 0.35, 0.0, 1.0)
		if _left <= 0.0:
			queue_free()

func _start_run_load() -> void:
	## Asks for the run's screen on a worker thread (once). Without a window it loads at once.
	if _descent != null or _run_loading or DisplayServer.get_name() == "headless":
		return
	if ResourceLoader.load_threaded_request(RUN_SCREEN, "", false) == OK:
		_run_loading = true

func _await_descent() -> void:
	## Waits, a frame at a time, for the run's screen to finish loading, then makes it.
	if _descent == null:
		_start_run_load()
		while _run_loading and ResourceLoader.load_threaded_get_status(RUN_SCREEN) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
	_ensure_descent()

func _ensure_descent() -> void:
	## Makes the run's screen if it is not made yet: taken from the worker if it was asked for
	## (waiting for it if it is still loading), else loaded here. The docks' sizes become the
	## phone's first, the settings that live on the mine's scripts are taken up, and it stands
	## between the workshop and the menu.
	if _descent != null:
		return
	var script: Script = null
	if _run_loading:
		script = ResourceLoader.load_threaded_get(RUN_SCREEN)
		_run_loading = false
	if script == null:
		script = load(RUN_SCREEN)
	if DeepUi.phone:
		load("res://view/battle/battle_screen.gd").use_phone_sizes()
	_apply_run_settings()
	_descent = script.new()
	_descent.command.connect(_descent_command)
	_descent.home_requested.connect(_back_home)
	_descent.menu_requested.connect(open_menu)
	_descent.visible = false
	add_child(_descent)
	if home != null and is_instance_valid(home):
		move_child(_descent, home.get_index() + 1)
	_fit_wide()
	_descent.apply_quality()
	_descent.apply_look()

func _fit_wide() -> void:
	## Past 21:9 the screens stop growing sideways and stand in the middle of the window (card
	## E3, owner, December 6, 2026): the workshop and the run are laid in `DeepUi.page_width` of
	## the canvas, and what is their backdrop (the app's ink here, the cave, the room, the bands)
	## runs on under the sides (`DeepUi.bleed`). The phone's canvas is never capped.
	var canvas: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	var side: float = 0.0 if DeepUi.phone else floor((canvas.x - DeepUi.page_width(canvas)) * 0.5)
	for screen in [home, _descent]:
		if screen != null and is_instance_valid(screen):
			(screen as Control).offset_left = side
			(screen as Control).offset_right = -side
	DeepUi.set_wide_side(side)

func _apply_run_settings() -> void:
	## The settings kept on the mine's own scripts, once they are loaded: the camera's shake, the
	## mine's quality and its edge softening, the ink the rock is drawn in.
	if not ResourceLoader.has_cached(RUN_SCREEN) and _descent == null:
		return
	load("res://view/battle/camera_rig.gd").comfort = clampf(float(settings.get("shake", 1.0)), 0.0, 1.0)
	var stage: Script = load("res://view/run/mine_stage.gd")
	stage.quality_pref = int(settings.get("quality", 0))
	stage.soften_pref = bool(settings.get("fxaa", false))
	## The ink the rock is drawn in, and the one pass a weak machine can drop.
	var looks: Script = load("res://view/battle/looks.gd")
	looks.pref = looks.HOUSE if bool(settings.get("outlines", true)) else "off"

func _fetch_steam_avatar() -> void:
	## Once Steam is running (a Steam party, or a launch from an invitation), the profile chip
	## shows the player's Steam avatar. Steam is never started just for the picture.
	if Engine.has_meta("steam_face_asked") or not SteamMessagesTransport._started:
		return
	var api: Object = SteamMessagesTransport.singleton()
	if api == null or not api.has_method("getPlayerAvatar") or not api.has_method("getSteamID") or not api.has_signal("avatar_loaded"):
		return
	Engine.set_meta("steam_face_asked", true)
	api.connect("avatar_loaded", func(_id: Variant, width: int, data: PackedByteArray) -> void:
		if width <= 0 or data.size() < width * width * 4:
			return
		var image := Image.create_from_data(width, width, false, Image.FORMAT_RGBA8, data)
		Engine.set_meta("steam_face", ImageTexture.create_from_image(image))
		## The face stands on the bar (the player's key, the party's seats): the bar alone.
		_refresh_home(true))
	api.call("getPlayerAvatar", 2, api.call("getSteamID"))

func _prewarm() -> void:
	## The first stone or die ever photographed pays for compiling everything a stone is
	## drawn with. Paying it now, while the workshop is being looked at, keeps it out of the
	## first fight, whose rail shows these very stones and dice.
	for _i in range(3):
		await get_tree().process_frame
	## The phone's pages are compiled on a worker too, so a page's first visit is as quick as
	## its second (the owner's workshop review L5: 150 to 280 ms the first time).
	if DeepUi.phone:
		## The run's screen is half the game's scripts, and compiling it on a phone's worker took
		## half a minute while every page waited on it (December 2, 2026): the pages first, and one
		## at a time (scripts that share classes, compiled on two workers at once, can race).
		for page in PHONE_PAGES:
			if ResourceLoader.has_cached(page) or ResourceLoader.load_threaded_request(page, "", false) != OK:
				continue
			while ResourceLoader.load_threaded_get_status(page) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			if ResourceLoader.load_threaded_get_status(page) == ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(page)
	## The run's screen, loaded on a worker thread while the workshop is looked at, then made and
	## warmed (its shaders paid for) a frame later. Not on a phone: drawing a hidden room there
	## held the workshop back for seconds, and it is paid for behind the lift's cage instead.
	await _await_descent()
	## The creatures' models (the Bestiary and the inspector show them) after it, not beside it.
	ResourceLoader.load_threaded_request("res://view/creatures/creature_stage.gd", "", false)
	await get_tree().process_frame
	if not DeepUi.phone:
		_descent.warm_up()
	## One photograph a frame, not all in one (review L5: the batch was a 343 ms frame a second
	## after the workshop came up).
	var loadout: Dictionary = member()
	for stone in loadout.rail:
		if stone is Dictionary:
			await get_tree().process_frame
			Thumbs.request(Thumbs.gem_key(stone), "gem", {"stone": stone}, func(_texture: Texture2D) -> void: pass)
	for die in loadout.dice:
		await get_tree().process_frame
		Thumbs.request(Thumbs.die_key(die, 0), "die", {"die": die, "face": 0}, func(_texture: Texture2D) -> void: pass)
	## And the Market's Geodes and case, whose first open compiled the Geode's drawing.
	await get_tree().process_frame
	if home != null and is_instance_valid(home):
		home.prewarm()

func member() -> Dictionary:
	var character_key: String = str(profile.get("current_character", DeepContent.starter_character()))
	var loadout: Dictionary = DeepProfile.loadout(profile, character_key)
	## The last run's depth and ending decide the Grubstake: a lapidary who fell early, or
	## short of a mine's first Warden they have never beaten, is shown mercy.
	var history: Array = profile.get("history", [])
	var last: Dictionary = history[history.size() - 1] if not history.is_empty() else {}
	return {"name": str(profile.get("name", DeepProfile.DEFAULT_NAME)), "character": character_key, "rail": loadout.rail, "dice": loadout.dice, "id": str(profile.get("id", "")),
		"birthstone": DeepProfile.worn_birthstone(profile, character_key),
		"last_depth": int(last.get("depth", 0)), "last_outcome": str(last.get("outcome", "")), "last_warden_unbeaten": DeepBoons.warden_unbeaten(profile, last),
		"gold": int(profile.get("gold", 0)), "insured": bool(profile.get("outfit", {}).get("insure", false)), "sockets": DeepProfile.open_sockets(profile, character_key),
		"daily_state": DeepEconomy.daily_state(profile), "showcase": DeepProfile.showcase(profile),
		"hazard_top": DeepProfile.hazard_top(profile), "hazard_open": DeepProfile.open_mines(profile, DeepProfile.hazard_top(profile)),
		"brought": profile.get("brought", {}), "seen_rise": DeepBestiary.risers(profile)}

func _kit(loadout: Dictionary) -> Dictionary:
	## What the lobby is told whenever the profile changes: who goes down, wearing what,
	## whether they can pay their own way, and whether today's seam would pay them. And how the
	## last run ended: without it the Grubstake's mercy went by the run before the game was
	## started, never the fall just come home from.
	var fields: Dictionary = {}
	for key in ["character", "birthstone", "rail", "dice", "gold", "insured", "sockets", "daily_state", "showcase", "hazard_top", "hazard_open",
			"last_depth", "last_outcome", "last_warden_unbeaten", "brought", "seen_rise"]:
		fields[key] = loadout[key]
	return fields

## Each party member's best find from their last haul, as last told (`_announce_finds`).
var _finds_heard: Dictionary = {}
var _finds_ready: bool = false

func _announce_finds(lobby: Dictionary) -> void:
	## The party line (review card E3, November 13, 2026): when another member settles a haul,
	## its best find is said to everyone, "Rue brought home an Exquisite Prism". What members
	## had brought before this player joined is heard without being said.
	var names: Dictionary = DeepSession.shown_names(lobby)
	for id in lobby.get("members", {}):
		var member: Dictionary = lobby.members[id]
		var brought: Variant = member.get("brought", {})
		if not brought is Dictionary or (brought as Dictionary).is_empty():
			continue
		var stamp: String = "%s:%s:%s" % [str(brought.get("run", "")), str(brought.get("skill", "")), str(brought.get("at", ""))]
		var heard: String = str(_finds_heard.get(str(id), ""))
		_finds_heard[str(id)] = stamp
		if not _finds_ready or heard == stamp or str(id) == str(session.local_id):
			continue
		var tier: String = str(DeepStone.TIER_NAMES.get(str(brought.get("tier", "")), ""))
		var skill: String = str(DeepContent.skill(str(brought.get("skill", ""))).get("name", ""))
		if skill.is_empty():
			continue
		var article: String = "an" if tier.left(1) in ["A", "E", "I", "O", "U"] else "a"
		toast("%s brought home %s %s %s" % [str(names.get(id, member.get("name", "Someone"))), article, tier, skill], DeepUi.tier_color(str(brought.get("tier", ""))), "crown")
	_finds_ready = true

func _refresh_home(party_only: bool = false) -> void:
	if home == null:
		return
	## Held while several changes land together (see `_back_home`): drawn once, after.
	if _home_held > 0:
		return
	## A change to the party alone redraws only what shows the party (see home.refresh). It is
	## not counted: a profile change that set it off still draws its own page after it.
	var bar_only: bool = party_only and home._partial.is_empty() and not home.shows_party()
	## A workshop left open past midnight (UTC) turns over to the new day's commissions and
	## shelf, and to a new seam the party is told this lapidary has not dug yet.
	if DeepEconomy.roll_day(profile):
		## A new day changes the whole workshop, whatever part a click said it touched.
		home._partial = []
		bar_only = false
		saves.save_profile(profile)
		if str(session.local_member().get("daily_state", "")) != DeepEconomy.daily_state(profile):
			session.update_member({"daily_state": DeepEconomy.daily_state(profile)})
	if not bar_only:
		_refreshes += 1
	home.refresh(profile, session.lobby, session.status, session.is_host, session.local_id, session.can_start(), settings, session.invite_code, bar_only)

func _touched() -> void:
	## Saved a moment later, once for however many looks land in the meantime; and before a
	## run starts or the game closes, whichever comes first.
	if _touch_pending:
		return
	_touch_pending = true
	get_tree().create_timer(TOUCH_SAVE_WAIT, true, false, true).timeout.connect(_save_touched)

func _save_touched() -> void:
	if _touch_pending:
		_touch_pending = false
		saves.save_profile(profile)

## Whether the engine makes mouse events from a finger (the project's default).
var _touch_as_mouse: bool = bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))

func _input(event: InputEvent) -> void:
	## On a touch screen every control here answers the mouse events the engine makes from a
	## finger. The touch itself is kept from the controls (after every node's own _input has
	## seen it): it arrives just after the press made from it, so it landed on whatever that
	## press had just built and not yet laid out, and a button that took it fired when the finger
	## lifted. A tap that shut the phone's party sheet pressed "Descend as ..." that way and set
	## out (verify-a, November 30, 2026); controls that heard both acted twice.
	if _touch_as_mouse and event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	## A phone never sends the close request: the game is put in the background and may be
	## killed there, so a save waiting on its timer is written the moment the game is paused.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_touched()
	## Haptics stop when the game goes to the back or loses focus, and wait a breath after it
	## comes back (the phone pass, H1: a buzz left running felt like a stuck low hum).
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		DeepAudio.haptics_pause()
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		DeepAudio.haptics_resume()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		DeepAudio.haptics_write_log()

func _profile_changed() -> void:
	saves.save_profile(profile)
	Inspector.vault = profile.get("vault", {})
	## The host's lobby answers a member update by redrawing the workshop already; a second
	## redraw straight after it doubled the cost of every click that changes the profile.
	var refreshed: int = _refreshes
	session.update_member(_kit(member()))
	if _refreshes == refreshed:
		_refresh_home()

func _depart(seed_value: int) -> void:
	session.update_member(_kit(member()))
	var result: Dictionary = session.start_run(seed_value)
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)

func _host(port: int) -> void:
	_joined = {}
	var result: Dictionary = session.host_lan(member(), port)
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)
	_refresh_home()

func _join(address: String, port: int) -> void:
	settings.last_address = address
	saves.save_settings(settings)
	_joined = {"kind": "lan", "address": address, "port": port}
	var result: Dictionary = session.join_lan(address, member(), port)
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)
	_refresh_home()

func _host_steam() -> void:
	_joined = {}
	var result: Dictionary = session.host_steam(member())
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)
	_refresh_home()

func _join_steam(lobby_id: String) -> void:
	var result: Dictionary = session.join_steam(lobby_id, member())
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)
		return
	_joined = {"kind": "steam", "lobby": lobby_id.strip_edges()}
	if _descent != null:
		_descent.visible = false
	home.visible = true
	home.open("descend")
	_refresh_home()

## Invite was pressed before the Steam lobby was open: the invite list opens as it does.
var _invite_on_open: bool = false

func _invite() -> void:
	## Invite friends (the owner's workshop review U1, December 2, 2026: Steam only, no party
	## menu): alone, a friends-only Steam lobby is opened first and the overlay's invite list as
	## soon as Steam says it is open; hosting, the list at once. Without the overlay (a run from
	## the editor, or Steam started after the game), the lobby ID on the clipboard is the
	## invitation, for a friend to paste into Steam.
	if session.is_host and not session.invite_code.is_empty():
		_open_invites()
		return
	if session.status == "opening":
		_invite_on_open = true
		return
	if not session.is_host and session.lobby.get("order", []).size() > 1:
		toast("The host invites friends to this party.", DeepUi.MUTED, "party")
		return
	_invite_on_open = true
	_host_steam()
	if session.status != "opening":
		_invite_on_open = false

func _open_invites() -> void:
	if session.invite_friends():
		return
	DisplayServer.clipboard_set(session.invite_code)
	toast("No Steam overlay: the lobby ID is on your clipboard for a friend.", DeepUi.MUTED, "copy")

func _on_invited(lobby_id: String) -> void:
	## A Steam invitation accepted. From the workshop it simply joins; from a run it asks first.
	if session.in_run() and _in_descent():
		open_menu()
		menu.ask_to_join(lobby_id)
	else:
		_join_steam(lobby_id)

func _on_run_started(state: Dictionary) -> void:
	_save_touched()
	## A bout in the Sparring Pit costs nothing and is told to nobody (`_spar_started`).
	if DeepSparring.is_bout(state):
		_spar_started()
		return
	## Said once the run's screen is up (below), so it stands over the room and not in its dock.
	var said: Array = []
	## Each lapidary pays their own way down, once, as the run reaches them.
	var paid: Dictionary = DeepEconomy.charge_departure(profile, state, session.local_id)
	if not paid.is_empty():
		saves.save_profile(profile)
		if int(paid.get("paid", 0)) > 0:
			## Name the insurance when it was paid in full, so a free fare does not read as 15 for the way down.
			var fare_paid: int = int(paid.get("fare", 0))
			var cover: int = int(paid.get("insurance", 0))
			var words: String = "Paid %d gold for the way down" % int(paid.paid)
			if cover > 0 and int(paid.paid) >= fare_paid + cover:
				words = ("Paid %d gold for the way down and %d to insure the haul" % [fare_paid, cover]) if fare_paid > 0 else ("Paid %d gold to insure the haul" % cover)
			said.append([words, DeepUi.ACCENT, "coin"])
	## The day's seam: every attempt is written down, and told the score to beat.
	var attempt: Dictionary = DeepEconomy.begin_daily(profile, state)
	if not attempt.is_empty() and not bool(attempt.get("again", false)):
		saves.save_profile(profile)
		if not bool(attempt.get("eligible", false)):
			said.append(["Today's seam: beat the Quarry to be paid for it", DeepUi.MUTED, "calendar"])
		elif int(attempt.get("best_score", 0)) > 0:
			said.append(["Today's seam: your best today is %d" % int(attempt.best_score), DeepUi.ACCENT, "calendar"])
		else:
			said.append(["Today's seam: your first dig today", DeepUi.ACCENT, "calendar"])
	## Leaving the workshop, the cage goes down the shaft over the change of screens. It goes
	## up in the frame of the click, the run's screen is built behind it a frame later and shown
	## the frame after that: all three in the click's frame held the workshop still for up to
	## half a second before anything answered.
	var caged: bool = home.visible and not DeepUi.headless()
	if caged:
		## Whatever a plate said about the workshop goes with it (X10: the fare's plate stayed
		## over the ride down).
		Tips.hide_all()
		Lift.ride(self, true, str(state.get("mine", "")))
		_behind_cage = true
		await get_tree().process_frame
		## Gone again before it was built (the party broke up in that frame): nothing to show.
		if not session.in_run():
			_behind_cage = false
			return
	## The run's screen, if it is still loading (Descend pressed in the first seconds): the cage
	## is already down over the workshop while it finishes.
	await _await_descent()
	if not session.in_run():
		_behind_cage = false
		return
	## A phone pays for the room's shaders here, behind the cage (see `_prewarm`).
	if caged and DeepUi.phone and not bool(_descent.get_meta("warmed", false)):
		_descent.set_meta("warmed", true)
		_descent.warm_up()
		for _i in range(4):
			await get_tree().process_frame
		if not session.in_run():
			_behind_cage = false
			return
	_descent.daily_best = attempt
	_descent.bind(session.local_id, session.forecast)
	_descent.show_state(session.run)
	## A run picked up from its checkpoint in a beaten boss's hall.
	_note_conquest(session.run)
	if caged:
		var built: int = session.revision
		await get_tree().process_frame
		_behind_cage = false
		if not session.in_run():
			return
		## A step that came in meanwhile is drawn now.
		if session.revision != built:
			_descent.show_state(session.run)
	home.visible = false
	_descent.visible = true
	## The run's screen starts from the party as it stands: who is in the menu, and whether the
	## host is there at all (a run picked up again after the host came back).
	_marks_sent = {}
	_send_party_marks()
	_sync_host_lost()
	for entry in said:
		toast.call_deferred(entry[0], entry[1], entry[2])
	## A guest's run is noted with the way back to it, so a game that closes under them can
	## offer to rejoin when it starts again.
	if not session.is_host and not _joined.is_empty():
		var host: Dictionary = session.lobby.get("members", {}).get(str(session.lobby.get("host", "")), {})
		var record: Dictionary = _joined.duplicate()
		## The seat's token, which the host gave this lapidary alone, is what takes the seat back.
		record.merge({"host": str(host.get("name", "")), "mine": str(state.get("mine", "")), "token": session.seat_token}, true)
		if settings.get("party_run", {}) != record:
			settings.party_run = record
			saves.save_settings(settings)

func _on_run_event(event: Dictionary) -> void:
	## The run's screen is still to be built behind the cage: it is drawn from the run as it
	## stands then, this step and all.
	if _behind_cage:
		return
	_ensure_descent()
	_descent.handle(event)
	_descent.show_state(session.run)
	_note_conquest(session.run)
	## The bout is over: its plate, once the fight's own title has had its moment.
	if event.has("spar") and DeepSparring.is_bout(session.run):
		_spar_over(event.spar)
	elif DeepSparring.is_bout(session.run):
		_place_spar_pieces()

func _note_conquest(run: Dictionary) -> void:
	## A mine's final boss is dead. What it opens holds whether or not the party rides up (see
	## DeepProfile.grant_conquest), so it is opened now, and said in the boss's hall, rather
	## than when the cage reaches the workshop. The day's seam opens nothing, nor does a bout.
	if run.is_empty() or not run.get("daily", {}).is_empty() or not bool(run.get("records", {}).get("boss", false)) or DeepSparring.is_bout(run):
		return
	var mine_key: String = str(run.get("mine", ""))
	var key: String = "%s:%s" % [str(run.get("run_id", "")), mine_key]
	if _conquests.has(key):
		return
	_conquests[key] = true
	var unlocked: Array = DeepProfile.grant_conquest(profile, mine_key, DeepDescent.hazard_tier(run), DeepDescent.run_slot(run) if DeepDescent.branching(run) else 0)
	if not unlocked.is_empty():
		saves.save_profile(profile)
	## The first conquest's purse is paid when the run comes home, fall or ride.
	var purse: int = 0 if profile.get("conquest_paid", []).has(mine_key) else DeepEconomy.conquest_purse(mine_key)
	_ensure_descent()
	_descent.conquered(mine_key, unlocked, purse, profile)

func _descent_command(cmd: Dictionary) -> void:
	## Everything the run asks for goes to the rules, except a turn asked to hurry: that is
	## only the clock, which the host owns. A turn hurries only while it is held (a button, a
	## finger or Space kept down, the owner's call of November 10, 2026): `held` false lets go.
	if str(cmd.get("kind", "")) != "hurry":
		session.send(cmd)
		return
	if not bool(cmd.get("held", true)):
		session.hurried = false
		return
	if session.hurried or not session.in_run() or not DeepDescent.in_battle(session.run) or str(DeepDescent.battle(session.run).get("phase", "")) != "resolving":
		return
	if not session.is_host and session.in_party():
		toast("In a party, fights play at the host's speed.", DeepUi.MUTED, "hourglass")
		return
	if session.speed >= DeepSession.HURRY_SPEED:
		return
	session.hurried = true

func _process(delta: float) -> void:
	if DeepMusic.service() != null:
		## The music follows the party: the workshop, or the mine they are in and what is
		## happening there. The mine picked on the map is written before anyone descends.
		var run: Dictionary = session.run if session.in_run() and _in_descent() else {}
		DeepMusic.follow(DeepMusic.where_now(run, str(session.lobby.get("mine", ""))))
	## A locked-in turn plays at the fight speed, bolts, numbers and all; everything else,
	## planning included, runs at 1×.
	var fight: Dictionary = DeepDescent.battle(session.run) if session.in_run() and DeepDescent.in_battle(session.run) else {}
	var resolving: bool = str(fight.get("phase", "")) == "resolving"
	## A won fight whose closing step is still playing (the last rail's count, a Second Wind)
	## is settled: the rules say it is over, and the rest plays at hurry speed (P3, Nov 13).
	var settled: bool = str(fight.get("phase", "")) == "over" and str(fight.get("outcome", "")) == "victory" and not bool(fight.get("announced", false))
	## The host's clock paces every step of a turn, so a guest plays it at the host's speed.
	var pace: float = session.effective_speed() if session.is_host else session.host_speed
	## A turn is hurried while it is held, and never past its end.
	if not resolving:
		session.hurried = false
	var want: float = clampf(pace, 1.0, 8.0) if (resolving or settled) and not session.paused else 1.0
	## With the last creature down, what is left of the rail runs out at hurry speed at the
	## least (three times the pace, never under DeepSession.HURRY_SPEED), its gems that only
	## attack not played at all (DeepBattle `unopposed`). It waits out a beat first: the blow
	## that won the fight (a gem counted out over its socket, then landing twenty times over)
	## is still being thrown when the state says everything is dead, and speeding that up
	## turned the finisher into a blur.
	## The beat is counted from the killing blow seen to land (the creatures' bars read zero on
	## the screen), not from the step the rules killed them on: that step's count, its bolts and
	## its landings are still to play, and speeding them up gave away the turn's end before it
	## was seen (owner, November 17, 2026).
	if (resolving or settled) and not session.paused and DeepBattle.living(fight.get("enemies", [])).is_empty() and _descent != null and _descent.foes_seen_down():
		_won_for += delta
		if _won_for > WON_BEAT:
			want = clampf(maxf(want * 3.0, DeepSession.HURRY_SPEED), 3.0, 8.0)
	else:
		_won_for = 0.0
	## A rail that keeps firing plays out faster and faster, past the fight speed's own top:
	## two hundred gems of one rail would otherwise take minutes to watch (DeepBattle.rush).
	if resolving and not session.paused:
		want = minf(want * DeepBattle.rush(DeepBattle.rail_plays(DeepDescent.battle(session.run))), DeepBattle.RUSH_MOST)
	## A heavy blow holds the clock for a beat; the last one of a fight runs in slow motion.
	## Whatever speed the fight is played at, a held beat is held.
	var warp: float = ScreenFx.time_warp()
	if warp < 1.0:
		want = minf(want, warp)
	## No frame plays more than FRAME_GAME_MOST of fight time: a fast clock on a slow frame
	## handed every particle, tween and fidget seconds to catch up on at once, which slowed
	## the next frame further, until a rushed rail of thousands of phantoms stalled the game
	## for minutes (November 17, 2026). Slow frames now slow the fight instead.
	var real: float = delta / maxf(Engine.time_scale, 0.001)
	_real_frame = lerpf(_real_frame, clampf(real, 1.0 / 240.0, 1.0), 0.2)
	if want > 1.0:
		want = maxf(1.0, minf(want, FRAME_GAME_MOST / _real_frame))
	if not is_equal_approx(Engine.time_scale, want):
		Engine.time_scale = want

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	## Waits for the etch warm-up, then lets go of every shared mesh, texture and sky.
	GemMesh.release()
	Thumbs.GemView.release()
	Thumbs.GeodeView.release()
	Thumbs.GeodeView.GeodeMesh.release()
	## (The mine's shared pieces exist only if the run's screen was ever loaded.)
	if ResourceLoader.has_cached("res://view/run/mine_stage.gd"):
		var stage: Script = load("res://view/run/mine_stage.gd")
		stage.release()
		stage.BattleFx.release()
	DeepUi.release_fonts()
	GemIcons.release()
	FaceMarks.release()
	## The Steam avatar is kept on the Engine, which outlives the renderer.
	if Engine.has_meta("steam_face"):
		Engine.remove_meta("steam_face")

func _on_run_ended(results: Dictionary) -> void:
	## (A bout never ends this way, and would bring nothing home if it did.)
	if DeepSparring.is_bout(session.run):
		return
	_forget_party_run()
	## The records as they stood, so the over page can say what the run moved forward.
	_ensure_descent()
	var before: Dictionary = _descent.get_script().records_before(profile, results)
	var applied: Dictionary = _take_home(results, session.local_id)
	_descent.note_progress(before, applied, results, profile)
	_descent.show_state(session.run)

func _on_claimed(results: Dictionary, player_id: String) -> void:
	## A share of a run this lapidary dropped out of and was not back for the end of, kept by
	## its host until they came back. Taken once: the history knows every run it was handed.
	var run_id: String = str(results.get("run_id", ""))
	if run_id.is_empty() or profile.get("history", []).any(func(h: Dictionary) -> bool: return str(h.get("run_id", "")) == run_id):
		return
	var applied: Dictionary = _take_home(results, player_id)
	## A share of nothing is not worth a word.
	if not applied.get("tray", []).is_empty():
		toast("Your share of a run you dropped out of: %s for the tray." % DeepUi.plural(applied.get("tray", []).size(), "stone"), DeepUi.ACCENT, "bag")
	_refresh_home()

func _take_home(results: Dictionary, player_id: String) -> Dictionary:
	## What a run brought this lapidary, into the profile and said aloud.
	var applied: Dictionary = DeepProfile.apply_result(profile, results, player_id)
	## A starter color the run gave up for good: the workshop finds a spare of it.
	var spares: Array = DeepProfile.spare_starters(profile)
	saves.save_profile(profile)
	Inspector.vault = profile.get("vault", {})
	if not applied.get("unlocked", []).is_empty():
		DeepAudio.play("unlock")
	for unlocked in applied.get("unlocked", []):
		if unlocked.has("character"):
			var character: Dictionary = DeepContent.character(str(unlocked.character))
			var title: String = DeepContent.character_title(str(unlocked.character))
			toast("Unlocked: %s" % title, DeepUi.ACCENT, "person")
			Inspector.lapidary(str(unlocked.character))
		if unlocked.has("mine") and int(unlocked.get("hazard", 0)) > 0:
			## A mine opened again on a Hazard tier: worth a word, not a ceremony.
			toast("Hazard %d: %s is open" % [int(unlocked.hazard), DeepContent.mine_name(str(unlocked.mine))], DeepUi.ACCENT, "pick")
		elif unlocked.has("mine"):
			var mine: Dictionary = DeepContent.mine(str(unlocked.mine))
			toast("Unlocked: %s" % str(mine.get("name", "")), DeepUi.ACCENT, "pick")
			Inspector.announce("A new mine", "%s is open.\n\n%s" % [str(mine.get("name", "")), str(mine.get("text", ""))], "pick", DeepUi.ACCENT_HI)
		if unlocked.has("tier"):
			var tier: int = int(unlocked.tier)
			var adds: Dictionary = DeepContent.hazard_tier(tier)
			toast("Unlocked: Hazard %d" % tier, DeepUi.BAD, "skull")
			Inspector.announce("Hazard %d" % tier, "%s Hazard %d is open: every hazard so far, and one more.\n\n%s: %s\n\nEvery tier keeps its own map, starting from the Quarry, and gives up heavier stones." % ["You reached the Rift." if tier == 1 else "You reached the Rift on Hazard %d." % (tier - 1), tier, str(adds.get("name", "")), str(adds.get("text", ""))], "skull", DeepUi.BAD)
	## Every Warden's first-time purse in one toast, so the conquest's still fits beside it.
	var wardens: Array = applied.get("purses", []).filter(func(p: Dictionary) -> bool: return p.has("warden"))
	if not wardens.is_empty():
		var paid: Array = wardens.map(func(p: Dictionary) -> String: return "%s +%d" % [DeepEconomy.warden_name(str(p.mine), int(p.warden)), int(p.gold)])
		toast(("%s, beaten for the first time: +%d gold" % [DeepEconomy.warden_name(str(wardens[0].mine), int(wardens[0].warden)), int(wardens[0].gold)]) if wardens.size() == 1
			else "Wardens beaten for the first time: %s gold" % ", ".join(paid), DeepUi.ACCENT, "crown")
	for purse in applied.get("purses", []):
		if not purse.has("warden"):
			toast("First conquest of %s: +%d gold" % [DeepContent.mine_name(str(purse.mine)), int(purse.gold)], DeepUi.ACCENT, "crown")
	for spare in spares:
		toast("The workshop found you a spare %s." % str(DeepContent.skill(str(spare.get("skill", ""))).get("name", "stone")), DeepUi.ACCENT, "gem")
	## Creatures met for the first time are named once, and wait in the bestiary marked new.
	var first_met: Array = applied.get("first_met", [])
	if not first_met.is_empty():
		var names: Array = first_met.slice(0, 3).map(func(k: Variant) -> String: return str(DeepContent.creature(str(k)).get("name", k)))
		var more: int = first_met.size() - names.size()
		toast("New in the bestiary: %s" % DeepUi.series(names + (["%d more" % more] if more > 0 else [])), HomeScreen.PIP_NEW, "book")
		## The bestiary opens on the first of them next time, not on whatever it was last left at
		## (before a first run that is an unmet "???").
		home._bestiary_pick = ""
		home._bestiary_scroll = -1.0
	var dug: Dictionary = applied.get("daily", {})
	if int(dug.get("paid", 0)) > 0:
		toast("Today's seam: scored %d, +%d gold" % [int(dug.get("score", 0)), int(dug.paid)], DeepUi.ACCENT, "calendar")
	elif not dug.is_empty():
		toast("Today's seam: scored %d. Your best today is %d" % [int(dug.get("score", 0)), int(dug.get("best_score", 0))], DeepUi.MUTED, "calendar")
	if not dug.is_empty():
		## Today's seam is dug: the party hears where this lapidary stands now.
		session.update_member({"daily_state": DeepEconomy.daily_state(profile)})
	return applied

func _back_home() -> void:
	## Leaving the run, telling the party and opening the tab each redrew the workshop; it is
	## drawn once, at the end, while the cage is still covering it.
	_home_held += 1
	session.leave_run()
	## The run changed the purse (the fare, a conquest, the day's seam): the party hears what is in it now.
	session.update_member(_kit(member()))
	Tips.hide_all()
	Lift.ride(self, false, "")
	if _descent != null:
		_descent.visible = false
	home.visible = true
	## Stones on the tray open the coming-home screen on their own (see home.homecoming).
	home.open("descend", false, false)
	_home_held -= 1
	_refresh_home()

# --- the Sparring Pit (X2, December 15, 2026) ------------------------------------------------------
##
## A bout with a creature from the Bestiary (DeepSparring): the loadout as it stands, the real
## battle screen and rules, nothing won or lost. The session plays it like a run that is never
## saved or told to a party; the workshop takes nothing home from it and goes back to the
## Bestiary when it is left, at any moment.

const SparPit = preload("res://view/run/spar_pit.gd")
## Every bout of a sitting its own number, so the battle screen never takes one for the last.
var _spar_bouts: int = 0

func spar(creature_key: String) -> void:
	if session.in_run() and not DeepSparring.is_bout(session.run):
		return
	var why: String = DeepSparring.refusal(profile, creature_key)
	if why.is_empty() and session.in_party():
		why = "the Sparring Pit is for one: leave the party to spar"
	if not why.is_empty():
		toast(why, DeepUi.BAD)
		return
	_spar_bouts += 1
	var where: Dictionary = DeepSparring.place(profile, creature_key)
	var bout: Dictionary = DeepSparring.new_bout(member(), session.local_id, creature_key, where, randi(), _spar_bouts)
	var result: Dictionary = session.start_spar(bout)
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)

func _spar_started() -> void:
	## The bell, the pit's card over the change of screens, the room built behind it, and the
	## way out standing in its corner. No fare, no day's seam, nothing saved.
	Tips.hide_all()
	SparPit.clear(self)
	var bout: int = _spar_bouts
	var cover: Control = SparPit.card(self, session.run)
	DeepAudio.play("spar_bell")
	if not DeepUi.headless():
		await get_tree().process_frame
	await _await_descent()
	if not DeepSparring.is_bout(session.run) or bout != _spar_bouts:
		return
	_descent.bind(session.local_id, session.forecast)
	_descent.show_state(session.run)
	home.visible = false
	_descent.visible = true
	_marks_sent = {}
	SparPit.leave_key(self, spar_leave)
	_place_spar_pieces.call_deferred()
	if cover != null and cover.has_method("reveal"):
		cover.reveal()

func _spar_room() -> Rect2:
	## The part of the screen over the fight's dock and under its strip, in this control's
	## coordinates: where the pit's key and plate stand.
	var whole := Rect2(Vector2.ZERO, size)
	if _descent == null:
		return whole
	var battle: Variant = _descent.get("_battle")
	var top: float = DeepUi.safe_top + (DeepUi.pt(44) if DeepUi.phone else 64.0)
	var strip: Variant = _descent.get("_strip")
	if strip is Control and (strip as Control).is_visible_in_tree():
		top = maxf(top, (strip as Control).get_global_rect().end.y - global_position.y)
	var foot: float = size.y - (battle.dock_height() if battle != null and battle.has_method("dock_height") else 200.0)
	var left: float = DeepUi.safe_left + DeepUi.pt(8) if DeepUi.phone else 24.0
	var right: float = size.x - (DeepUi.safe_right + DeepUi.pt(8) if DeepUi.phone else 24.0)
	return Rect2(left, top, right - left, maxf(0.0, foot - top))

func _place_spar_pieces() -> void:
	if not DeepSparring.is_bout(session.run):
		return
	var room: Rect2 = _spar_room()
	var gap: float = DeepUi.pt(6) if DeepUi.phone else 12.0
	SparPit.place_leave(self, Rect2(room.position, room.size - Vector2(0, gap)))

func _spar_over(summary: Dictionary) -> void:
	## The fight's own title first (won, or fallen), then the bout's plate: Spar again, or back.
	SparPit.hide_leave(self)
	var bout: int = _spar_bouts
	var key: String = str(summary.get("creature", ""))
	var show_plate := func() -> void:
		if bout != _spar_bouts or not DeepSparring.is_bout(session.run):
			return
		SparPit.end_plate(self, summary, func() -> void: spar(key), spar_leave, _spar_room())
	if DeepUi.headless():
		show_plate.call()
		return
	get_tree().create_timer(SparPit.END_AFTER, true, false, true).timeout.connect(show_plate)

func spar_leave() -> void:
	## Out of the pit, whenever the player likes: back to the Bestiary on the creature sparred.
	if not DeepSparring.is_bout(session.run):
		return
	var key: String = str(session.run.spar.get("creature", ""))
	_spar_bouts += 1
	SparPit.clear(self)
	_home_held += 1
	session.paused = false
	session.hurried = false
	session.leave_run()
	Tips.hide_all()
	if _descent != null:
		_descent.visible = false
	home.visible = true
	if not key.is_empty():
		home._bestiary_pick = key
	home.open("bestiary", true, false)
	_home_held -= 1
	_refresh_home()
	SparPit.wipe(self)
	DeepAudio.play("ui_back", {"volume": 0.8})

func toast(text: String, color: Color, glyph: String = "") -> void:
	## A refusal from the rules is a lowercase fragment ("not enough pyrite"); said on its own
	## in a toast it reads as a sentence. Toasts already written as one are left alone.
	if color == DeepUi.BAD and not text.is_empty() and text[0] != text[0].to_upper():
		text = text[0].to_upper() + text.substr(1)
		if not (text.ends_with(".") or text.ends_with("!") or text.ends_with("?") or text.ends_with("…")):
			text += "."
	if glyph.is_empty():
		glyph = "cross_out" if color == DeepUi.BAD else "spark"
	## The run's screen is still being built behind the cage: said once it is up, over the room.
	if _behind_cage:
		get_tree().process_frame.connect(func() -> void: toast(text, color, glyph), CONNECT_ONE_SHOT)
		return
	## Down the mine the run's own toasts know where the bar along the bottom is.
	if _descent != null and _descent.visible:
		_descent.toast(text, color, glyph)
		return
	DeepAudio.play("toast_bad" if color == DeepUi.BAD else "toast", {"volume": 0.7})
	while _toasts.get_child_count() >= 3:
		var oldest: Node = _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", DeepUi.toast_style(color))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_child(box)
	var row := DeepUi.hbox(box, 8)
	DeepUi.icon(row, glyph, 18, color)
	DeepUi.label(row, text, 15, color)
	## A long one wraps inside the screen rather than running past its edges.
	DeepUi.cap_row(row, DeepUi.toast_width())
	DeepUi.pop_in(box, 0.0, 0.8)
	var tween := box.create_tween()
	tween.tween_property(box, "modulate:a", 0.0, 0.6).set_delay(2.6)
	tween.tween_callback(box.queue_free)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F:
			if not session.is_host and session.in_party():
				toast("In a party, fights play at the host's speed.", DeepUi.MUTED, "hourglass")
				return
			## Between the hurry speed and the one chosen in the settings; a chosen speed that is
			## already that fast or faster is flipped to 1× instead.
			var chosen: float = maxf(1.0, float(settings.get("speed", 1.0)))
			var other: float = DeepSession.HURRY_SPEED if chosen < DeepSession.HURRY_SPEED else 1.0
			session.speed = other if is_equal_approx(session.speed, chosen) else chosen
			DeepAudio.play("ui_toggle")
			toast("Speed ×%s" % String.num(session.speed, 2), DeepUi.MUTED, "hourglass")
		KEY_ESCAPE:
			if not Inspector.is_open():
				open_menu()
				get_viewport().set_input_as_handled()

# --- the menu and the settings -----------------------------------------------------------------

func _edit_player_name() -> void:
	open_menu()
	menu.edit_player_name()

func _rename_player(value: String) -> void:
	var player_name: String = value.strip_edges().left(DeepProfile.NAME_LIMIT)
	if player_name.is_empty():
		return
	profile.name = player_name
	settings.player_name = player_name
	saves.save_profile(profile)
	saves.save_settings(settings)
	session.update_member({"name": player_name})
	_refresh_home()

func open_menu() -> void:
	if menu.is_open():
		return
	var context: Dictionary = _menu_context()
	menu.open(settings, context)
	## Alone, the dig waits for you; with a party it cannot.
	if bool(context.in_run) and bool(context.solo):
		session.paused = true
	_flag_menu(true)

func _menu_context() -> Dictionary:
	var in_run: bool = session.in_run() and _in_descent()
	var context: Dictionary = {"in_run": in_run, "host": session.is_host, "solo": session.status == "local", "phase": str(session.run.get("phase", "")),
		"depth": int(session.run.get("depth", 0)), "mine": str(DeepContent.mine(str(session.run.get("mine", ""))).get("name", "The mine")),
		"player_name": str(profile.get("name", DeepProfile.DEFAULT_NAME)),
		## A daily dig keeps nothing, so the menu's abandon words differ; a bout risks nothing.
		"daily": not session.run.get("daily", {}).is_empty(), "spar": in_run and DeepSparring.is_bout(session.run)}
	## A guest whose host's game has gone: the run is waiting on a line that is not there.
	## `host_retry`: the host's address is being tried again every few seconds, and the guest
	## drops straight back into the seat when the run reopens (November 21, 2026).
	if in_run and not session.is_host and session.status == "lost":
		context.host_lost = true
		context.host_retry = session.retrying()
	## The host of a run with a party in it: who is away, and how they get back to it.
	if in_run and session.is_host and session.run.get("players", []).size() > 1:
		context.party = {"status": session.status, "invite_code": session.invite_code, "away": session.away(),
			"lan": DeepSession.lan_address() if session.status == "hosting" and session.invite_code.is_empty() else "",
			## The menu's Lobby page (the owner's L-1 B, December 10, 2026): each player as a plate,
			## and whether a player can be sent home from here (`session.kick` keeps a run's party).
			"members": _party_members(), "can_kick": false}
	return context

func _party_members() -> Array:
	## The run's party as the menu's Lobby page shows it: each player's name, delver, the
	## Birthstone they wear (their picture where the delver has no face), and how they stand.
	var out: Array = []
	for unit in session.run.get("players", []):
		var id: String = str(unit.get("id", ""))
		out.append({"id": id, "name": str(unit.get("name", "")), "character": str(unit.get("character", "")), "stone": DeepStone.birthstone_for(unit),
			"me": id == session.local_id, "away": not bool(unit.get("connected", true)), "down": bool(unit.get("downed", false))})
	return out

func _kick_from_menu(player_id: String) -> void:
	## Send home, from the Lobby page.
	if not session.kick(player_id):
		toast("A run keeps its party: players are sent home from the workshop.", DeepUi.BAD)
	menu.reshow(_menu_context())

func _reopen(kind: String) -> void:
	## A party run picked up again from its checkpoint, opened for the party to come back to.
	var result: Dictionary = session.reopen(kind)
	if not bool(result.get("ok", false)):
		toast(str(result.get("error", "")), DeepUi.BAD)
	else:
		## A party can be playing behind the menu now, so the dig no longer waits on it.
		session.paused = false
	menu.reshow(_menu_context())

func _menu_closed() -> void:
	session.paused = false
	saves.save_settings(settings)
	_flag_menu(false)

## Whether this lapidary has told the party it is in the menu; see `_flag_menu`.
var _menu_flagged: bool = false
## The marks last handed to the run's screen; see `_send_party_marks`.
var _marks_sent: Dictionary = {}

func _flag_menu(open: bool) -> void:
	## In a party run the rest of the party sees who is sitting in the menu (a gear on their seat
	## tab, and in the line saying who the party waits on), so nobody wonders what the party is
	## waiting for (the owner approved, November 21, 2026). Said to the lobby only: the run is
	## not touched. Said again when the menu closes, whether or not the run is still on.
	var wanted: bool = open and session.in_run() and session.in_party() and session.run.get("players", []).size() > 1
	if wanted == _menu_flagged:
		return
	_menu_flagged = wanted
	session.update_member({"in_menu": wanted})

func _send_party_marks() -> void:
	## Who in the run's party is in the menu, handed to the run's screen whenever the lobby
	## changes during a run: {player_id: {"in_menu": bool}} (the co-op contract, November 21,
	## 2026). Someone away is not in a menu: their tab already says they are gone.
	if _descent == null or not session.in_run() or not _descent.has_method("set_party_marks"):
		return
	var marks: Dictionary = {}
	var members: Dictionary = session.lobby.get("members", {})
	for unit in session.run.get("players", []):
		var id: String = str(unit.get("id", ""))
		var record: Variant = members.get(id, {})
		var seated: Dictionary = record if record is Dictionary else {}
		marks[id] = {"in_menu": bool(seated.get("in_menu", false)) and bool(seated.get("connected", true))}
	if marks == _marks_sent:
		return
	_marks_sent = marks
	_descent.call("set_party_marks", marks)

## Whether the run's screen was last told the host is gone; see `_sync_host_lost`.
var _host_lost_shown: bool = false

func _sync_host_lost() -> void:
	## A guest whose host's game went in the middle of a run: the run's screen marks the host's
	## tab away and greys the room (`_descent.set_host_lost`), and the session tries the host's
	## address again every few seconds, dropping the guest straight back into the seat when the
	## run reopens; all of it undone once they are back in, or out of the run (the owner
	## approved, November 21, 2026). Called on every change of the line's status.
	if _descent == null or session == null:
		return
	var lost: bool = not session.is_host and session.in_run() and session.status == "lost"
	if lost and not session.retrying():
		session.retry_host(_joined, member())
	elif not lost:
		session.stop_retrying()
	if lost == _host_lost_shown:
		return
	var back: bool = _host_lost_shown and session.in_run() and session.status == "joined"
	_host_lost_shown = lost
	if _descent != null and _descent.has_method("set_host_lost"):
		_descent.call("set_host_lost", lost)
	if back:
		toast("The host reopened the run: you are back in your seat.", DeepUi.GOOD, "party")
		## The host forgot the menu this lapidary was in when the line dropped: said again.
		if menu.is_open():
			_menu_flagged = false
			_flag_menu(true)

static func msaa_2d_for(quality: int) -> Viewport.MSAA:
	## Graphics: 0 Auto, 1 Low, 2 Medium, 3 High.
	if quality == 1:
		return Viewport.MSAA_DISABLED
	if quality == 2 or DeepUi.phone:
		return Viewport.MSAA_2X
	return Viewport.MSAA_4X

func _apply_settings(starting: bool = false) -> void:
	## Take up the settings: at start, and whenever the menu changes one.
	DeepAudio.levels(settings)
	DeepMusic.levels(settings)
	ScreenFx.calm = bool(settings.get("reduced_motion", false))
	preload("res://view/battle/deadly_marks.gd").set_enabled(bool(settings.get("deadly_marks", true)))
	_apply_run_settings()
	session.speed = maxf(1.0, float(settings.get("speed", 1.0)))
	session.count_pace = clampf(float(settings.get("count", 1.0)), 0.0, 1.0)
	if _descent != null:
		_descent.apply_quality()
		_descent.apply_look()
	## Text size and color marks.
	DeepUi.reading(settings, self)
	if DisplayServer.get_name() == "headless":
		return
	var window: Window = get_window()
	## The Poster look draws its plates, cards, bars and strips as leaning polygons, whose edges
	## stair-step without multisampling (the owner, November 30, 2026): the interface is drawn
	## with 2D MSAA, 4x at Auto and High, 2x at Medium and on a phone, none at Low.
	window.msaa_2d = msaa_2d_for(int(settings.get("quality", 0)))
	var fullscreen: bool = bool(settings.get("fullscreen", false))
	var is_full: bool = window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if fullscreen != is_full and (not starting or fullscreen):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)

func _leave_party() -> void:
	## Walking away, as a guest or by closing a party you host: back to a workshop of your own.
	session.leave_party()
	_joined = {}
	_forget_party_run()
	session.start_local(member())
	if _descent != null:
		_descent.visible = false
	home.visible = true
	home.open("descend")
	_refresh_home()

func _offer_rejoin() -> void:
	## A guest whose game closed in the middle of a party run is asked, as the game starts,
	## whether to go back to it.
	var record: Dictionary = settings.get("party_run", {})
	if record.is_empty() or session.in_run() or menu.is_open():
		return
	open_menu()
	menu.ask_to_rejoin(record)

func _rejoin(record: Dictionary) -> void:
	## Asked once: the run is noted again if it takes this lapidary back. The seat's token goes
	## with the hello, after the game closed under them.
	var token: Variant = record.get("token", "")
	if token is String and not token.is_empty():
		session.seat_token = token
	_forget_party_run()
	if str(record.get("kind", "")) == "steam":
		_join_steam(str(record.get("lobby", "")))
	else:
		_join(str(record.get("address", "")), int(record.get("port", DeepSession.DEFAULT_PORT)))

func _forget_party_run() -> void:
	if not settings.get("party_run", {}).is_empty():
		settings.party_run = {}
		saves.save_settings(settings)

func _quit() -> void:
	_save_touched()
	saves.save_settings(settings)
	get_tree().quit()
