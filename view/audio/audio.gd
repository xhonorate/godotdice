class_name DeepAudio
extends Node
## The mixer: one small service that every screen shouts a name at.
##
## `DeepAudio.play("pick_strike")` is the whole interface. The service keeps a pool of players
## on its own bus, steals the oldest voice when they are all busy, refuses to start the same
## sound twice inside a few milliseconds (a rail of five gems firing at once would otherwise
## be one loud smear), and wobbles the pitch of anything physical so two dice never land on
## exactly the same note. Sounds given a screen position are played through a 2D voice, which
## pans them: a creature on the left of the arc is hit on the left. The world's sounds go
## through a second bus that hears a little of the place's room (`ROOM_BUS`, steered by
## DeepMusic); the interface and the count stay dry and close (`dry`).
##
## Nothing in the bank exists on disk, so the first ask for a sound has to write it. A worker
## thread bakes the whole bank at boot, in the order the game is likely to need it, while the
## player is still looking at the workshop; anything asked for before its turn comes is baked
## on the spot instead.
##
## With no display there is no service and every call is a no-op, so the headless suites and
## the screenshot tools run in silence.

const BUS: String = "Sfx"
## The world's sounds, in a little of the place's room, on their way to `BUS`.
const ROOM_BUS: String = "SfxRoom"
const FLAT_VOICES: int = 16
const PLACED_VOICES: int = 10
## Two plays of one sound closer together than this are one play.
const GAP: float = 0.035
## Sounds with no pitch of their own get a little life, so two dice never land on exactly the
## same note; everything else rings in tune and is never detuned.
const UNTUNED: PackedStringArray = ["ui_tap", "ui_hover", "ui_back", "die_tumble", "die_settle", "die_pick", "die_drop",
	"dice_lock", "dice_reroll", "die_break", "gem_fizzle", "hit_light", "hit_heavy", "hit_crit", "block", "block_break",
	"enemy_windup", "enemy_strike", "hit_slam", "hit_bite", "hit_claw", "hit_breath", "hit_spit", "hit_lash", "hit_peck",
	"hit_drill", "hit_erupt", "hit_burst", "hit_pull", "hit_drink", "creature_die", "cave_rumble", "ore", "pick_strike",
	"rock_break", "footstep", "rockfall", "crumble", "tunnel", "lift", "buy", "sell", "keep", "chisel", "loupe_spin",
	"reel_lever", "reel_tick", "reel_stop", "geode_crack", "gem_shatter", "flame", "splash", "claw", "poison", "tally",
	"boss_fall", "heartbeat", "knock_dull", "boss_rise", "bones_throw", "roof_creak", "roof_crack", "roof_fall",
	"pet_feed", "pet_throw", "pet_bite", "pet_pounce", "pet_cower", "pet_hurt", "lock_key", "lock_pry", "lock_jam",
	"lock_crack", "map_unfold", "deadly_mark"]
## The count is pitched by the Tally itself, tick by tick up the music's scale (see
## DeepMusic.tonic and the battle screen's Tally); every other sound that rings follows the
## key of the piece playing (`DeepMusic.key_shift`), so a ping is never a tritone off the music.
const COUNTED: PackedStringArray = ["tally_tick", "tick_red", "tick_blue", "tick_green", "tick_violet", "tick_gold", "tick_white",
	"tally_mult", "tally_fuse", "tally_blaze"]
const VARIATION: float = 0.035
## Played dry, out of the room: every control, the count, and the shop's and the reels' small
## mechanics. A click that echoes in a cave sounds hollow, and the count has to stay crisp
## however fast it runs. Anything named `ui_`, `tick_` or `tally` is dry as well.
const DRY: PackedStringArray = ["toast", "toast_bad", "unlock", "die_pick", "dice_lock", "depart", "buy", "sell", "keep",
	"depth_card", "contract_seal", "reel_lever", "reel_tick", "reel_stop", "ping_mark", "preset_switch", "deadly_mark"]
## The sounds of a control being pressed. A click that rebuilds a bar of buttons puts a new
## one under the pointer, and its hover is not news: it is not played this soon after a press.
const PRESSES: PackedStringArray = ["ui_tap", "ui_confirm", "ui_back", "ui_toggle", "ui_tab", "ui_open", "ui_close", "depart"]
const HOVER_AFTER_PRESS: float = 0.35

static var _service: DeepAudio = null
static var _master: float = 0.8
static var _level: float = 0.85
## Rumble, off the settings page: a gamepad (or a phone) shaken along with what is heard.
static var _rumble: bool = true

var _flat: Array = []
var _placed: Array = []
var _stage: CanvasLayer
var _recent: Dictionary = {}
var _pressed: float = -99.0
var _unknown: Dictionary = {}
var _bakery: Thread = null
var _closing: bool = false

static func headless() -> bool:
	return DisplayServer.get_name() == "headless"

static func start(host: Node, settings: Dictionary = {}) -> DeepAudio:
	## Called once by the app shell, so the first click already has a voice to speak with.
	if headless() or host == null:
		return null
	if _service != null and is_instance_valid(_service):
		levels(settings)
		return _service
	var made := DeepAudio.new()
	made.name = "Audio"
	host.add_child(made)
	levels(settings)
	return made

static func service() -> DeepAudio:
	if _service != null and is_instance_valid(_service) and _service.is_inside_tree():
		return _service
	return null

static func levels(settings: Dictionary) -> void:
	## Master and effects, straight off the settings page.
	if settings.has("master_volume"):
		_master = clampf(float(settings.master_volume), 0.0, 1.0)
	if settings.has("sfx_volume"):
		_level = clampf(float(settings.sfx_volume), 0.0, 1.0)
	if settings.has("rumble"):
		_rumble = bool(settings.rumble)
	if headless():
		return
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus < 0:
		return
	var loudness: float = _master * _level
	AudioServer.set_bus_mute(bus, loudness <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(loudness, 0.001)))

static func play(sound: String, opts: Dictionary = {}) -> void:
	## `volume` scales it, `pitch` shifts it, `delay` holds it back, `at` places it on screen,
	## `gap` overrides how soon it may be heard again, `vary` how far its pitch may wander.
	var node: DeepAudio = service()
	if node != null:
		node.emit(sound, opts)

static func play_at(at: Vector2, sound: String, opts: Dictionary = {}) -> void:
	var placed: Dictionary = opts.duplicate()
	placed["at"] = at
	play(sound, placed)

static func from(control: Control, sound: String, opts: Dictionary = {}) -> void:
	## The same, for something the player can see: the sound comes from where it is.
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		play(sound, opts)
		return
	play_at(control.global_position + control.size * 0.5, sound, opts)

# --- haptics (the phone pass, H1 and H2, December 3, 2026) -----------------------------------

## The four buzzes the game knows, as [weak, strong, seconds]: `tick` a tap or a die landing,
## `tap` a gem firing (a multiplier laid on), `thud` a blow taken, `boom` a kill or a boss.
## Every caller asks for one of these by name; a phone feels the stronger motor's figure.
const HAPTICS: Dictionary = {
	"tick": [0.3, 0.0, 0.025],
	"tap": [0.35, 0.45, 0.05],
	"thud": [0.6, 0.9, 0.16],
	"boom": [1.0, 1.0, 0.32],
}
## At most one buzz in this many milliseconds: the count sends one a die and a gem, dozens a
## second in a big hand, and each call on an iPhone starts a new haptic event. The strongest
## asked for inside the gap is the one sent when it is over.
const HAPTIC_GAP_MS: int = 60
## Weaker than this a phone's motor only hums (the owner's iPhone once stayed on a low buzz):
## a phone is not sent it at all.
const HANDHELD_FLOOR: float = 0.25
## Nothing for this long after the game comes back to the front.
const HAPTIC_RESUME_QUIET_MS: int = 500
## Buzzes are noted as they are asked for and written to the log (the iOS file log too) in one
## go, this many at a time and whenever the game is paused, so a stuck buzz can be traced.
const HAPTIC_LOG_BATCH: int = 48

## The last buzz sent: when (ms), until when, how strong.
static var _buzz_at: int = -100000
static var _buzz_until: int = -100000
static var _buzz_power: float = 0.0
## The strongest buzz asked for inside the gap, [weak, strong, seconds], sent when it is over.
static var _buzz_waiting: Array = []
static var _buzz_paused: bool = false
static var _buzz_quiet_until: int = -100000
## Not yet written to the log: [ms, length ms, strength, what].
static var _buzz_log: Array = []
## The tests' hooks: a clock and a phone to fake (-1 asks the engine). While either is faked
## nothing reaches a motor; what would have been sent is kept in `fake_sent` as [ms, length ms,
## strength], a stop as length 0.
static var fake_clock_ms: int = -1
static var fake_handheld: int = -1
static var fake_sent: Array = []

static func tick() -> void:
	## A tap, a die landing.
	haptic("tick")

static func tap() -> void:
	## A gem firing, a multiplier laid on.
	haptic("tap")

static func thud() -> void:
	## A blow taken.
	haptic("thud")

static func boom() -> void:
	## A kill, a boss, the jackpot.
	haptic("boom")

static func button_tick() -> void:
	## A kit button pressed: a tick under the finger, on a phone only (a pad at a desk is not
	## shaken by a mouse's click). Nothing while Vibration is off.
	if handheld():
		tick()

static func haptic(kind: String) -> void:
	var shape: Array = HAPTICS.get(kind, [])
	if shape.size() == 3:
		rumble(float(shape[0]), float(shape[1]), float(shape[2]))

static func handheld() -> bool:
	## A phone or a tablet: the device's own motor buzzes.
	if fake_handheld >= 0:
		return fake_handheld == 1
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

static func _faking() -> bool:
	return fake_handheld >= 0 or fake_clock_ms >= 0

static func _now_ms() -> int:
	return fake_clock_ms if fake_clock_ms >= 0 else Time.get_ticks_msec()

static func rumble(weak: float, strong: float = 0.0, seconds: float = 0.05) -> void:
	## A shake to go with a sound: `weak` is the small, quick motor, `strong` the heavy one.
	## Every connected gamepad takes it, and a phone or tablet buzzes for it; a desk with no pad
	## does nothing. Callers ask by name (`tick`, `tap`, `thud`, `boom`); this is the one way
	## to a motor, and it keeps the motors honest: one buzz in `HAPTIC_GAP_MS`, the strongest
	## asked for in it; nothing too weak for a phone; nothing while the game is in the back or
	## just back from it.
	if not _rumble or (headless() and not _faking()):
		return
	weak = clampf(weak, 0.0, 1.0)
	strong = clampf(strong, 0.0, 1.0)
	var power: float = maxf(weak, strong)
	if power <= 0.0:
		return
	var now: int = _now_ms()
	if _buzz_paused or now < _buzz_quiet_until:
		_note(now, seconds, power, "quiet")
		return
	if handheld() and power < HANDHELD_FLOOR:
		_note(now, seconds, power, "floor")
		return
	_flush_buzz(now)
	if now - _buzz_at >= HAPTIC_GAP_MS:
		_send_buzz(now, weak, strong, seconds)
		return
	## Inside the gap: held back, the strongest only.
	if _buzz_waiting.is_empty() or power > maxf(float(_buzz_waiting[0]), float(_buzz_waiting[1])):
		_buzz_waiting = [weak, strong, seconds]
	var node: DeepAudio = service()
	if node != null:
		node.set_process(true)

static func haptics_due() -> void:
	## Sends the buzz held back in the gap once the gap is over (the service calls it every
	## frame while one waits; the tests call it themselves).
	_flush_buzz(_now_ms())

static func _flush_buzz(now: int) -> void:
	if _buzz_waiting.is_empty() or now - _buzz_at < HAPTIC_GAP_MS:
		return
	var held: Array = _buzz_waiting
	_buzz_waiting = []
	var power: float = maxf(float(held[0]), float(held[1]))
	## One weaker than the buzz still going would only cut it short (a new call replaces the
	## last on Android): it is let go.
	if now < _buzz_until and power <= _buzz_power:
		_note(now, float(held[2]), power, "under")
		return
	_send_buzz(now, float(held[0]), float(held[1]), float(held[2]))

static func _send_buzz(now: int, weak: float, strong: float, seconds: float) -> void:
	var ms: int = maxi(10, int(seconds * 1000.0))
	var power: float = maxf(weak, strong)
	_buzz_at = now
	_buzz_until = now + ms
	_buzz_power = power
	_note(now, seconds, power, "sent")
	if _faking():
		fake_sent.append([now, ms, power])
		return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak, strong, seconds)
	if handheld():
		Input.vibrate_handheld(ms, power)

static func haptics_pause() -> void:
	## The game sent to the back or out of focus (a call, the home screen, another window):
	## nothing waits, the motors are stopped, nothing more until `haptics_resume`, and what was
	## noted is written to the log. Godot has no call that stops a phone's buzz: on Android a
	## new vibration replaces the one running, so a 1 ms one at the least strength is the stop;
	## on iOS each call is its own Core Haptics player that nothing from a script can stop (the
	## system stops the engine when the game goes to the back). Gamepads stop for real.
	var now: int = _now_ms()
	_buzz_waiting = []
	_buzz_paused = true
	_buzz_until = mini(_buzz_until, now)
	_note(now, 0.0, 0.0, "stop")
	if _faking():
		fake_sent.append([now, 0, 0.0])
	elif not headless():
		for pad in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad)
		if handheld() and _rumble:
			Input.vibrate_handheld(1, 0.01)
	haptics_write_log()

static func haptics_resume() -> void:
	## Back at the front: a breath of quiet first, so nothing left over from before lands now.
	if not _buzz_paused:
		return
	_buzz_paused = false
	_buzz_quiet_until = _now_ms() + HAPTIC_RESUME_QUIET_MS

static func haptics_reset() -> void:
	## The tests start each check from nothing.
	_buzz_at = -100000
	_buzz_until = -100000
	_buzz_power = 0.0
	_buzz_waiting = []
	_buzz_paused = false
	_buzz_quiet_until = -100000
	_buzz_log = []
	fake_sent = []

static func haptic_log() -> Array:
	## What is noted and not yet written: [ms, length ms, strength, what].
	return _buzz_log.duplicate(true)

static func _note(now: int, seconds: float, power: float, what: String) -> void:
	_buzz_log.append([now, int(seconds * 1000.0), snappedf(power, 0.01), what])
	if _buzz_log.size() >= HAPTIC_LOG_BATCH:
		haptics_write_log()

static func haptics_write_log() -> void:
	## One line to the log for everything noted since the last: "t ms strength what" each.
	if _buzz_log.is_empty():
		return
	var parts: PackedStringArray = []
	for entry in _buzz_log:
		parts.append("%d %d %.2f %s" % [int(entry[0]), int(entry[1]), float(entry[2]), str(entry[3])])
	_buzz_log = []
	if not _faking():
		print("haptics: ", " | ".join(parts))

static func dry(sound: String) -> bool:
	## Whether a sound is played out of the room (`DRY`).
	return sound.begins_with("ui_") or sound.begins_with("tick_") or sound.begins_with("tally") or DRY.has(sound)

static func reveal_stone(stone: Dictionary) -> void:
	## The ceremony, in sound, wherever a stone is first known: the light falling on it, its
	## grade a breath later, and — once in a long while — the Star, which is the one sound in
	## the game worth learning by ear.
	play("reveal")
	play(DeepSoundBank.grade_sound(str(DeepStone.grade(stone).get("tier", "ROUGH"))), {"delay": 0.42})
	if stone.get("inclusions", []).has("STAR"):
		play("star", {"delay": 0.95})

# --- the service ---------------------------------------------------------------------------

func _ready() -> void:
	_service = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open_bus()
	for i in range(FLAT_VOICES):
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
		_flat.append(voice)
	_stage = CanvasLayer.new()
	_stage.layer = -100
	add_child(_stage)
	for i in range(PLACED_VOICES):
		var voice := AudioStreamPlayer2D.new()
		voice.bus = BUS
		voice.process_mode = Node.PROCESS_MODE_ALWAYS
		## Panning is the point; the falloff over one screen should be slight.
		voice.max_distance = 4000.0
		voice.attenuation = 0.5
		voice.panning_strength = 1.4
		_stage.add_child(voice)
		_placed.append(voice)
	## Awake only while a buzz is held back in the gap (`rumble`).
	set_process(false)
	_bake_in_the_background()

func _process(_delta: float) -> void:
	haptics_due()
	if _buzz_waiting.is_empty():
		set_process(false)

func _exit_tree() -> void:
	_closing = true
	if _bakery != null and _bakery.is_started():
		_bakery.wait_to_finish()
	_bakery = null
	if _service == self:
		_service = null

func _open_bus() -> void:
	## The game's own bus, so one slider moves every sound and nothing else, and the room bus
	## the world's sounds reach it through.
	for entry in [[BUS, "Master"], [ROOM_BUS, BUS]]:
		if AudioServer.get_bus_index(str(entry[0])) >= 0:
			continue
		var at: int = AudioServer.bus_count
		AudioServer.add_bus(at)
		AudioServer.set_bus_name(at, str(entry[0]))
		AudioServer.set_bus_send(at, str(entry[1]))
	DeepAudio.levels({})

func _bake_in_the_background() -> void:
	if OS.get_processor_count() < 2:
		return
	_bakery = Thread.new()
	if _bakery.start(_bake_the_bank, Thread.PRIORITY_LOW) != OK:
		_bakery = null

func _bake_the_bank() -> void:
	for sound in DeepSoundBank.NAMES:
		if _closing:
			return
		DeepSoundBank.stream(str(sound))

# --- playing -------------------------------------------------------------------------------

func emit(sound: String, opts: Dictionary = {}) -> void:
	if _master * _level <= 0.001:
		return
	var delay: float = float(opts.get("delay", 0.0))
	if delay > 0.0 and is_inside_tree():
		var held: Dictionary = opts.duplicate()
		held.erase("delay")
		## On scaled time, so a sound held for a blow still lands with it in a fast fight.
		get_tree().create_timer(delay, true, false, false).timeout.connect(emit.bind(sound, held))
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var gap: float = float(opts.get("gap", GAP))
	if gap > 0.0 and now - float(_recent.get(sound, -99.0)) < gap:
		return
	if sound == "ui_hover" and now - _pressed < HOVER_AFTER_PRESS:
		return
	if PRESSES.has(sound):
		_pressed = now
	## A name the bank has no recipe for (a screen written ahead of its sound) is silence, and
	## said once, not every time it is asked for.
	if not DeepSoundBank.known(sound):
		_warn_unknown(sound)
		return
	## While the bakery is still working, a sound that has not been written yet is skipped
	## rather than baked here: dropping one click in the first second of the game is better
	## than spending a frame writing a chord nobody asked to wait for.
	if _bakery != null and _bakery.is_alive() and not DeepSoundBank.baked(sound):
		return
	var stream: AudioStream = DeepSoundBank.stream(sound)
	if stream == null:
		_warn_unknown(sound)
		return
	_recent[sound] = now
	var wander: float = float(opts.get("vary", VARIATION if UNTUNED.has(sound) else 0.0))
	var keyed: float = 1.0 if UNTUNED.has(sound) or COUNTED.has(sound) else DeepMusic.key_shift()
	var pitch: float = clampf(float(opts.get("pitch", 1.0)) * keyed * (1.0 + randf_range(-wander, wander)), 0.05, 6.0)
	var volume: float = clampf(float(opts.get("volume", 1.0)), 0.0, 4.0)
	if volume <= 0.001:
		return
	var voice: Node = _free_voice(opts.has("at"))
	if voice == null:
		return
	voice.stream = stream
	voice.bus = BUS if DeepAudio.dry(sound) else ROOM_BUS
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(volume)
	if opts.has("at"):
		(voice as AudioStreamPlayer2D).global_position = opts.at
	voice.set_meta("began", now)
	voice.play()

func _warn_unknown(sound: String) -> void:
	if _unknown.has(sound):
		return
	_unknown[sound] = true
	push_warning("DeepAudio: no sound named '%s'" % sound)

func unknown_names() -> Array:
	## The names asked for that the bank has no sound for, each warned about once.
	return _unknown.keys()

func _free_voice(placed: bool) -> Node:
	## A silent voice if there is one, otherwise whichever has been sounding longest.
	var pool: Array = _placed if placed else _flat
	var oldest: Node = null
	var since: float = INF
	for voice in pool:
		if not voice.playing:
			return voice
		var began: float = float(voice.get_meta("began", 0.0))
		if began < since:
			since = began
			oldest = voice
	return oldest
