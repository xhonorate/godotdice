extends SceneTree
## The haptics, headless (the phone pass, H1 and H2, December 3, 2026): the four named buzzes,
## one buzz in a 60 ms gap keeping the strongest, nothing too weak for a phone, a stop and a
## breath of quiet around a pause, and every buzz noted for the log. The phone and the clock
## are faked (`DeepAudio.fake_handheld`, `fake_clock_ms`), so nothing reaches a motor.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	DeepAudio.levels({"rumble": true})
	_test_names()
	_test_gap()
	_test_floor()
	_test_pause()
	_test_log()
	_test_switch()
	_test_callers()
	DeepAudio.fake_clock_ms = -1
	DeepAudio.fake_handheld = -1
	DeepAudio.haptics_reset()
	print("Haptics: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _fresh(phone: bool = true, at: int = 1000) -> void:
	DeepAudio.fake_handheld = 1 if phone else 0
	DeepAudio.fake_clock_ms = at
	DeepAudio.haptics_reset()

func _sent() -> Array:
	return DeepAudio.fake_sent.filter(func(s: Array) -> bool: return int(s[1]) > 0)

func _test_names() -> void:
	for kind in ["tick", "tap", "thud", "boom"]:
		check(DeepAudio.HAPTICS.has(kind), "there is a %s" % kind)
	check(DeepAudio.HAPTICS.size() == 4, "four named buzzes, no more")
	var last: float = 0.0
	for kind in ["tick", "tap", "thud", "boom"]:
		var shape: Array = DeepAudio.HAPTICS[kind]
		var power: float = maxf(float(shape[0]), float(shape[1]))
		check(power >= DeepAudio.HANDHELD_FLOOR, "a phone feels a %s (%.2f is over the floor)" % [kind, power])
		check(power >= last, "%s is no weaker than the one before it" % kind)
		check(float(shape[2]) <= 0.4, "a %s is short (%.2f s)" % [kind, float(shape[2])])
		last = power
	## Each name sends its own shape.
	for kind in ["tick", "tap", "thud", "boom"]:
		_fresh()
		match kind:
			"tick": DeepAudio.tick()
			"tap": DeepAudio.tap()
			"thud": DeepAudio.thud()
			"boom": DeepAudio.boom()
		var sent: Array = _sent()
		var shape: Array = DeepAudio.HAPTICS[kind]
		check(sent.size() == 1 and is_equal_approx(float(sent[0][2]), maxf(float(shape[0]), float(shape[1])))
			and int(sent[0][1]) == maxi(10, int(float(shape[2]) * 1000.0)), "DeepAudio.%s() sends its buzz: %s" % [kind, str(sent)])
	## A kit button's tick is the phone's alone.
	_fresh(true)
	DeepAudio.button_tick()
	check(_sent().size() == 1, "a button pressed on a phone ticks")
	_fresh(false)
	DeepAudio.button_tick()
	check(_sent().is_empty(), "a button clicked at a desk does not shake a pad")

func _test_gap() -> void:
	_fresh(true, 1000)
	DeepAudio.tick()
	check(_sent().size() == 1, "the first buzz goes at once")
	## A burst inside the gap: a tick, a thud, a tap. One waits, the strongest.
	DeepAudio.fake_clock_ms = 1010
	DeepAudio.tick()
	DeepAudio.fake_clock_ms = 1020
	DeepAudio.thud()
	DeepAudio.fake_clock_ms = 1030
	DeepAudio.tap()
	DeepAudio.haptics_due()
	check(_sent().size() == 1, "nothing more is sent inside the 60 ms gap")
	DeepAudio.fake_clock_ms = 1000 + DeepAudio.HAPTIC_GAP_MS
	DeepAudio.haptics_due()
	var sent: Array = _sent()
	check(sent.size() == 2 and is_equal_approx(float(sent[1][2]), 0.9) and int(sent[1][0]) == 1060, "at the gap's end the strongest held back is sent, the thud: %s" % str(sent))
	## A hundred ticks over a second: at most one a gap.
	_fresh(true, 5000)
	for i in range(100):
		DeepAudio.fake_clock_ms = 5000 + i * 10
		DeepAudio.tick()
		DeepAudio.haptics_due()
	DeepAudio.fake_clock_ms = 6100
	DeepAudio.haptics_due()
	sent = _sent()
	check(sent.size() <= 1 + int(ceil(1000.0 / float(DeepAudio.HAPTIC_GAP_MS))), "a hundred ticks in a second send no more than one a gap (%d sent)" % sent.size())
	var tight: bool = true
	for i in range(1, sent.size()):
		if int(sent[i][0]) - int(sent[i - 1][0]) < DeepAudio.HAPTIC_GAP_MS:
			tight = false
	check(tight, "no two buzzes closer than the gap")
	## One weaker than a buzz still going is let go rather than cut it short.
	_fresh(true, 9000)
	DeepAudio.boom()
	DeepAudio.fake_clock_ms = 9020
	DeepAudio.tick()
	DeepAudio.fake_clock_ms = 9080
	DeepAudio.haptics_due()
	check(_sent().size() == 1, "a tick under a boom still going is let go")
	check(DeepAudio.haptic_log().any(func(e: Array) -> bool: return str(e[3]) == "under"), "and noted as let go")
	## Once the gap is over a new one goes at once.
	DeepAudio.fake_clock_ms = 9500
	DeepAudio.tap()
	check(_sent().size() == 2, "a buzz after the gap goes at once")

func _test_floor() -> void:
	_fresh(true)
	DeepAudio.rumble(0.16, 0.0, 0.03)
	DeepAudio.rumble(0.0, 0.2, 0.05)
	check(_sent().is_empty(), "a phone is sent nothing under %.2f" % DeepAudio.HANDHELD_FLOOR)
	check(DeepAudio.haptic_log().filter(func(e: Array) -> bool: return str(e[3]) == "floor").size() == 2, "and each is noted as under the floor")
	DeepAudio.rumble(0.25, 0.0, 0.03)
	check(_sent().size() == 1, "the floor itself is felt")
	## A pad has no floor: it is not a phone's motor.
	_fresh(false)
	DeepAudio.rumble(0.16, 0.0, 0.03)
	check(_sent().size() == 1, "a pad still takes a light buzz")

func _test_pause() -> void:
	_fresh(true, 2000)
	DeepAudio.boom()
	DeepAudio.fake_clock_ms = 2010
	DeepAudio.thud()
	DeepAudio.fake_clock_ms = 2020
	DeepAudio.haptics_pause()
	var stops: Array = DeepAudio.fake_sent.filter(func(s: Array) -> bool: return int(s[1]) == 0)
	check(stops.size() == 1, "a pause stops the motors")
	DeepAudio.fake_clock_ms = 2200
	DeepAudio.haptics_due()
	check(_sent().size() == 1, "the buzz held back before the pause is never sent")
	DeepAudio.tap()
	check(_sent().size() == 1, "nothing while paused")
	DeepAudio.fake_clock_ms = 3000
	DeepAudio.haptics_resume()
	DeepAudio.fake_clock_ms = 3000 + DeepAudio.HAPTIC_RESUME_QUIET_MS - 1
	DeepAudio.tap()
	check(_sent().size() == 1, "nothing for %d ms after coming back" % DeepAudio.HAPTIC_RESUME_QUIET_MS)
	DeepAudio.fake_clock_ms = 3000 + DeepAudio.HAPTIC_RESUME_QUIET_MS
	DeepAudio.tap()
	check(_sent().size() == 2, "and then buzzes again")
	## A resume with no pause before it (a focus in at boot) brings no quiet.
	_fresh(true, 4000)
	DeepAudio.haptics_resume()
	DeepAudio.tap()
	check(_sent().size() == 1, "a resume without a pause is no quiet")

func _test_log() -> void:
	_fresh(true, 100)
	DeepAudio.tap()
	var noted: Array = DeepAudio.haptic_log()
	check(noted.size() == 1 and int(noted[0][0]) == 100 and int(noted[0][1]) == 50 and is_equal_approx(float(noted[0][2]), 0.45) and str(noted[0][3]) == "sent",
		"a buzz is noted with its time, length and strength: %s" % str(noted))
	DeepAudio.haptics_pause()
	check(DeepAudio.haptic_log().is_empty(), "a pause writes what was noted to the log")
	DeepAudio.haptics_reset()
	for i in range(DeepAudio.HAPTIC_LOG_BATCH + 5):
		DeepAudio.fake_clock_ms = 10000 + i * 100
		DeepAudio.tick()
	check(DeepAudio.haptic_log().size() < DeepAudio.HAPTIC_LOG_BATCH, "the notes are written in batches, never piling up (%d held)" % DeepAudio.haptic_log().size())

func _test_switch() -> void:
	_fresh(true)
	DeepAudio.levels({"rumble": false})
	DeepAudio.boom()
	check(_sent().is_empty(), "Vibration off: nothing")
	DeepAudio.levels({"rumble": true})
	DeepAudio.boom()
	check(_sent().size() == 1, "Vibration on: a boom")

func _test_callers() -> void:
	## Every caller asks by name: nothing outside the mixer picks its own strengths any more.
	var strays: Array = []
	for path in _scripts("res://view"):
		if path.ends_with("audio/audio.gd"):
			continue
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("DeepAudio.rumble("):
			strays.append(path)
	check(strays.is_empty(), "every buzz is one of the four names: %s" % str(strays))

func _scripts(directory: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(directory)
	if dir == null:
		return out
	for file in dir.get_files():
		if file.ends_with(".gd"):
			out.append(directory.path_join(file))
	for sub in dir.get_directories():
		out.append_array(_scripts(directory.path_join(sub)))
	return out
