extends Control
## The laws at work in a fight (docs/RUN_SHAPE.md, "The laws' effects"): one effect a law, the
## same whether it lands on a delver or on a creature, in its keystone's color, played at the
## moment the thing happens (the hit landing, the tick, the echo), with the law's pill pulsing
## at that same moment.
##
##   MOMENTUM  a streak runs from the wound back to whoever landed the hit, and the Drill's hex
##             rings once round them as their Strength ticks up.
##   SEEP      a waterline rises across the whole room once; every bar drains at its crest,
##             with drips off each bar.
##   ROT       the Poison share tears off the hit's number as spores and sinks into the target.
##   HOT_IRON  the stopped blow flares on the Block, and cinders fly back onto the attacker
##             with the Burn.
##   SHATTER   the broken Block bursts into glass, and the hit's number splits and doubles.
##   FINALE    a held beat, the Crown over whoever landed the biggest hit, and that hit again.
##
## The sim says what each law did in `laws` notes on the blow or the tick it acted on
## (`DeepBattle._law_note`); `hit`, `seep` and `finale` play them. A note is played once,
## whoever asks, and one that no landing ever showed still has its pill pulse (`expect`).
##
## Everything is drawn by this one control (and the water by one more, under the tags and the
## dock): no particles of its own, so there is no process material to keep or to warm. What it
## throws into the room goes through the fight's kit (BattleFx), whose materials are kept and
## warmed already. Nothing here adds time to the fight: every piece is over inside the beat
## the sim already reserves, and a faster fight plays them on its faster clock.

const KeystoneMarks = preload("res://view/run/keystone_marks.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")

## How long after a hit a second one on the same unit still adds to the same word
## ("+1 Strength" becoming "+3 Strength" under a Barrage), in real milliseconds.
const COUNT_MS: int = 700
## The held beat before a Finale's echo lands, inside the sim's `finale` step.
const FINALE_BEAT: float = 0.32
## How long after the next event opens a note nobody showed is given up on.
const SWEEP: float = 0.6
## The most notes remembered as shown.
const REMEMBERED: int = 256

## The fight's screen (view/battle/battle_screen.gd).
var screen: Variant = null
## The waterline, a control of its own so it can stand under the tags and the dock.
var water: Water = Water.new()
## What is being drawn now.
var pieces: Array = []
## Every note already shown.
var played: Array = []
## Effects played since the fight began: law -> {"foe": n, "hero": n}, by whose side the
## law's unit is on. And the pills pulsed, and the notes no landing showed.
var fired: Dictionary = {}
var pulsed: Dictionary = {}
var missed: Dictionary = {}

var _owed: Array = []
var _counts: Dictionary = {}
## Which fight this is: a beat of an effect set going before `clear` does nothing after it.
var _fight: int = 0

func _init() -> void:
	name = "LawFx"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 48
	set_process(false)

func _process(delta: float) -> void:
	advance(delta)

# --- what the screen asks for --------------------------------------------------------------------

func hit(blow: Dictionary, target_id: String, number: Rect2 = Rect2()) -> void:
	## A blow has landed on `target_id`: every law that acted on it is shown now. `number` is
	## where the screen put the blow's own number (over a creature's tag, say); without it a law
	## that works on the number starts where the unit's numbers are said.
	var notes: Variant = blow.get("laws", null)
	if not notes is Array:
		return
	for note in notes:
		if note is Dictionary and not _seen(note):
			_show(note, blow, target_id, number)

func seep(ticks: Array, crest: float, land: Callable) -> void:
	## Seep: one waterline for the whole room, `crest` seconds to its top; `land` is called
	## there (the screen moves every bar then), and each bar drips.
	var notes: int = 0
	for tick in ticks:
		for note in tick.get("laws", []) if tick is Dictionary else []:
			if note is Dictionary and not _seen(note):
				_remember(note)
				_count("SEEP", str(note.get("unit", "")))
				notes += 1
	var shown: bool = not quiet()
	if shown:
		water.rise(crest, tone("SEEP"), light("SEEP"), ScreenFx.calm)
	var fight: int = _fight
	screen._later_do(crest, func() -> void:
		land.call()
		if fight != _fight:
			return
		if notes > 0:
			_pulse("SEEP")
		if not shown or quiet():
			return
		DeepAudio.play("splash", {"volume": 0.5, "gap": 0.2})
		for tick in ticks:
			var spot: Dictionary = screen.law_spot(str(tick.get("unit", "")))
			if spot.is_empty():
				continue
			_drips(spot.bar, tone("SEEP"), light("SEEP"))
			if (spot.world as Vector3).is_finite() and screen._fx != null:
				screen._fx.splash(spot.world, light("SEEP"), 6 if ScreenFx.calm else 14, 2.4, 0.6))

func finale(event: Dictionary, land: Callable) -> void:
	## Finale: the Crown over whoever landed the side's biggest hit, a held beat, then `land`
	## (the screen lands the echo there, harder than the hit it echoes) under the law's name.
	var blow: Dictionary = event.get("hit", {}) if event.get("hit", null) is Dictionary else {}
	var by: String = str(event.get("unit", ""))
	var target: String = str(event.get("target", ""))
	for note in blow.get("laws", []):
		if note is Dictionary and str(note.get("law", "")) == "FINALE" and not _seen(note):
			_remember(note)
			_count("FINALE", by)
			_pulse("FINALE")
	var shown: bool = not quiet()
	if shown:
		var from: Dictionary = screen.law_spot(by)
		var to: Dictionary = screen.law_spot(target)
		if not from.is_empty():
			var edge: float = clampf(float(from.reach) * 1.7, 96.0 * _k(), 150.0 * _k())
			_add({"kind": "crown", "life": 0.8, "at": (from.at as Vector2) - Vector2(0, float(from.reach) * 0.9 + edge * 0.4),
				"edge": edge, "tone": tone("FINALE"), "light": light("FINALE"), "mark": KeystoneMarks.texture("GEODE", "held", 128)})
			_add({"kind": "ring", "life": 0.45, "at": from.at, "r0": float(from.reach) * 0.5, "r1": float(from.reach) * 1.5,
				"wide": 6.0 * _k(), "tone": tone("FINALE")})
			DeepAudio.play("star", {"volume": 0.5, "pitch": 0.85, "gap": 0.1})
		if not from.is_empty() and not to.is_empty():
			_streak(from.at, to.at, "FINALE", 0.18, 8.0, FINALE_BEAT - 0.18)
	var fight: int = _fight
	screen._later_do(FINALE_BEAT, func() -> void:
		land.call()
		if not shown or quiet() or fight != _fight:
			return
		var said: String = Keystones.law_name("FINALE")
		var size: int = _size(30)
		var at: Vector2 = screen.law_word_at(target, said, size)
		if at.is_finite():
			DeepUi.float_text(self, at, said, word("FINALE"), size, 56.0 * _k(), 1.25)
		var struck: Dictionary = screen.law_spot(target)
		if not struck.is_empty():
			_add({"kind": "ring", "life": 0.5, "at": struck.at, "r0": float(struck.reach) * 0.4, "r1": float(struck.reach) * 2.1,
				"wide": 7.0 * _k(), "tone": tone("FINALE")})
			_shards(struck.at, float(struck.reach), "FINALE", 6 if ScreenFx.calm else 12))

func expect(event: Dictionary) -> void:
	## An event opens: its notes are owed a showing, and whatever the event before it left
	## unshown (a blow no landing played: a sheet over the fight, a rail thrown away) is given
	## up on once this one is under way, its pill pulsing all the same.
	var late: Array = _owed
	_owed = []
	_gather(event, _owed)
	if late.is_empty():
		return
	_later(SWEEP, func() -> void:
		for note in late:
			if not _seen(note):
				_remember(note)
				var law: String = str(note.get("law", ""))
				missed[law] = int(missed.get(law, 0)) + 1
				_pulse(law))

func clear() -> void:
	## The fight is over, or another begins: nothing of this one is left, and no beat of an
	## effect still on its way plays into the next.
	_fight += 1
	pieces.clear()
	played.clear()
	_owed.clear()
	_counts.clear()
	fired.clear()
	pulsed.clear()
	missed.clear()
	for child in get_children():
		child.queue_free()
	water.stop()
	set_process(false)
	queue_redraw()

func live() -> int:
	## Everything of an effect still standing: pieces being drawn, words, the water.
	var words: int = 0
	for child in get_children():
		if not child.is_queued_for_deletion():
			words += 1
	return pieces.size() + words + (1 if water.on else 0)

func warm(laws: Array) -> void:
	## The fight's laws are known: the one drawing an effect needs is made now, with the
	## pills, not on the frame the Crown first flashes.
	if laws.has("FINALE") and not DeepUi.headless():
		KeystoneMarks.texture("GEODE", "held", 128)

func quiet() -> bool:
	## Whether an effect is counted and pulsed but not drawn: no window, a sheet over the
	## fight, or a turn hurried past what the eye can take (`_flourish_ok`).
	return screen == null or not is_inside_tree() or bool(screen._headless) or bool(screen._covered) or not bool(screen._flourish_ok())

static func tone(law: String) -> Color:
	return KeystoneMarks.tone(Keystones.mine_of_law(law))

static func light(law: String) -> Color:
	return KeystoneMarks.light(Keystones.mine_of_law(law))

static func word(law: String) -> Color:
	## The color a law's words are said in: its keystone's, lit enough to read over the room.
	return tone(law).lerp(light(law), 0.45)

## The ink under every stroke, so a law's color reads on a floor of the same color (the
## Drill's gold on the Quarry's sand).
const UNDER := Color(0.03, 0.03, 0.07, 0.6)

# --- one note ------------------------------------------------------------------------------------

func _show(note: Dictionary, blow: Dictionary, target_id: String, number: Rect2) -> void:
	var law: String = str(note.get("law", ""))
	_remember(note)
	if law == "FINALE" or law == "SEEP":
		## Each has a beat of its own (`finale`, `seep`); a note met here was not played there.
		_count(law, str(note.get("unit", "")))
		_pulse(law)
		return
	_count(law, str(note.get("unit", "")))
	_pulse(law)
	if quiet():
		return
	match law:
		"MOMENTUM": _momentum(note, target_id)
		"ROT": _rot(note, target_id, number)
		"HOT_IRON": _cinders(note)
		"SHATTER": _shatter(note, number)

func _momentum(note: Dictionary, target_id: String) -> void:
	var gainer: String = str(note.get("unit", ""))
	var to: Dictionary = screen.law_spot(gainer)
	if to.is_empty():
		return
	var from: Dictionary = screen.law_spot(target_id)
	var gain: int = int(note.get("amount", 0))
	var flight: float = 0.24 if not from.is_empty() else 0.0
	if not from.is_empty():
		_streak(from.at, to.at, "MOMENTUM", flight, 9.0)
	_later(flight, func() -> void:
		var at: Dictionary = screen.law_spot(gainer)
		if at.is_empty() or quiet():
			return
		_add({"kind": "hex", "life": 0.55, "at": at.at, "r0": float(at.reach) * 0.6, "r1": float(at.reach) * 1.45,
			"wide": 9.0 * _k(), "tone": tone("MOMENTUM"), "light": light("MOMENTUM")})
		_say(gainer, "MOMENTUM", gain, "+%s Strength", word("MOMENTUM"), 22)
		DeepAudio.play("tally_tick", {"volume": 0.45, "pitch": 0.8, "gap": 0.05})
		var creature: Variant = screen._creature(gainer)
		if creature != null and is_instance_valid(creature):
			creature.bulk_up())

func _rot(note: Dictionary, target_id: String, number: Rect2) -> void:
	var id: String = str(note.get("unit", target_id))
	var spot: Dictionary = screen.law_spot(id)
	if spot.is_empty():
		return
	var warded: bool = bool(note.get("warded", false))
	var share: int = int(note.get("amount", 0))
	## Off the number, out, and (unless a Ward turned it) back into the body.
	var motes: Array = []
	for i in range(5 if ScreenFx.calm else 11):
		var angle: float = randf_range(-PI, 0.0) if i % 3 != 0 else randf_range(0.0, PI)
		motes.append({"dir": Vector2.from_angle(angle), "far": randf_range(30.0, 66.0) * _k(), "size": randf_range(3.2, 5.6) * _k(), "delay": randf_range(0.0, 0.08)})
	_add({"kind": "spores", "life": 0.7, "from": number.get_center() if number.size.x > 0.0 else spot.num, "to": spot.at, "sinks": not warded, "motes": motes, "tone": tone("ROT"), "light": light("ROT")})
	if (spot.world as Vector3).is_finite() and screen._fx != null and not warded:
		screen._fx.bubbles(spot.world, tone("ROT"), 4 if ScreenFx.calm else 9, 0.45, 0.8)
	## The number reads as the hit first; the Poison is said a breath after it, over it.
	_later(0.12, func() -> void:
		if quiet():
			return
		if warded:
			var at: Vector2 = screen.law_word_at(id, "Ward blocked", _size(15))
			if at.is_finite():
				DeepUi.float_text(self, at, "Ward blocked", DeepUi.INFO, _size(15))
			return
		_say(id, "ROT", share, "+%s Poison", word("ROT"), 22)
		DeepAudio.play("poison", {"volume": 0.35, "gap": 0.08}))

func _cinders(note: Dictionary) -> void:
	var burned: String = str(note.get("unit", ""))
	var blocker: String = str(note.get("by", ""))
	var from: Dictionary = screen.law_spot(blocker)
	var to: Dictionary = screen.law_spot(burned)
	var warded: bool = bool(note.get("warded", false))
	var burn: int = int(note.get("amount", 0))
	var flight: float = 0.0
	if not from.is_empty():
		## The stopped blow's sparks, on the Block.
		_add({"kind": "flare", "life": 0.4, "at": from.at, "reach": float(from.reach), "rays": 6 if ScreenFx.calm else 10,
			"turn": randf() * TAU, "tone": tone("HOT_IRON"), "light": light("HOT_IRON")})
		if (from.guard as Vector3).is_finite() and screen._fx != null:
			screen._fx.sparks(from.guard, tone("HOT_IRON"), 8 if ScreenFx.calm else 18, 3.6, 0.4, 0.05)
		DeepAudio.play("flame", {"volume": 0.35, "gap": 0.08})
	if not from.is_empty() and not to.is_empty():
		flight = 0.34
		var motes: Array = []
		for i in range(4 if ScreenFx.calm else 8):
			var bow: Vector2 = ((from.at as Vector2) + (to.at as Vector2)) * 0.5 + Vector2(randf_range(-70.0, 70.0), randf_range(-120.0, -30.0)) * _k()
			motes.append({"bend": bow, "delay": randf_range(0.0, 0.1), "size": randf_range(2.4, 4.2) * _k()})
		_add({"kind": "cinders", "life": flight + 0.1, "flight": flight, "from": from.at, "to": to.at, "motes": motes, "tone": tone("HOT_IRON"), "light": light("HOT_IRON")})
	_later(flight, func() -> void:
		if quiet():
			return
		var at: Dictionary = screen.law_spot(burned)
		if at.is_empty():
			return
		if warded:
			var where: Vector2 = screen.law_word_at(burned, "Ward blocked", _size(15))
			if where.is_finite():
				DeepUi.float_text(self, where, "Ward blocked", DeepUi.INFO, _size(15))
			return
		_add({"kind": "ring", "life": 0.4, "at": at.at, "r0": float(at.reach) * 0.3, "r1": float(at.reach) * 1.05, "wide": 6.0 * _k(), "tone": tone("HOT_IRON")})
		_add({"kind": "flare", "life": 0.3, "at": at.at, "reach": float(at.reach) * 0.8, "rays": 5 if ScreenFx.calm else 8,
			"turn": randf() * TAU, "tone": tone("HOT_IRON"), "light": light("HOT_IRON")})
		if (at.world as Vector3).is_finite() and screen._fx != null and not ScreenFx.calm:
			screen._fx.flames(at.world, 0.32, 0.5)
		_say(burned, "HOT_IRON", burn, "+%s Burn", word("HOT_IRON"), 22))

func _shatter(note: Dictionary, number: Rect2) -> void:
	var id: String = str(note.get("unit", ""))
	var spot: Dictionary = screen.law_spot(id)
	if spot.is_empty():
		return
	_shards(spot.at, float(spot.reach), "SHATTER", 7 if ScreenFx.calm else 14)
	_add({"kind": "ring", "life": 0.34, "at": spot.at, "r0": float(spot.reach) * 0.3, "r1": float(spot.reach) * 1.3, "wide": 6.0 * _k(), "tone": tone("SHATTER")})
	if (spot.guard as Vector3).is_finite() and screen._fx != null:
		screen._fx.shards(spot.guard, tone("SHATTER"), 5 if ScreenFx.calm else 11, 3.2, 0.11, 0.8)
	DeepAudio.play("gem_shatter", {"volume": 0.45, "gap": 0.08})
	## The number splits: the half it would have been, twice, flying apart under the law's
	## name and what it multiplies by. (The whole number is the hit's own, said as ever.)
	var extra: int = int(note.get("amount", 0))
	var times: int = maxi(2, DeepContent.law_number("SHATTER", "times", 2))
	var half: int = extra / maxi(1, times - 1)
	var size: int = _size(22)
	if half > 0 and not DeepRules.infinite(half):
		## One each side of the number, clear of it, and off outward.
		var box: Rect2 = number if number.size.x > 0.0 else Rect2((spot.num as Vector2) - Vector2(float(spot.reach) * 0.5, 0), Vector2(float(spot.reach), float(size) * 1.3))
		for side in [-1.0, 1.0]:
			var ghost: Label = _word(Vector2.ZERO, "−" + DeepUi.number(half), word("SHATTER"), size)
			var wide: Vector2 = ghost.get_minimum_size()
			ghost.position = Vector2(box.end.x + 8.0 * _k() if side > 0.0 else box.position.x - 8.0 * _k() - wide.x, box.get_center().y - wide.y * 0.5)
			ghost.modulate.a = 0.95
			var tween := ghost.create_tween().set_parallel(true)
			tween.tween_property(ghost, "position:x", ghost.position.x + side * 46.0 * _k(), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(ghost, "position:y", ghost.position.y - 22.0 * _k(), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(ghost, "rotation", side * 0.16, 0.5)
			tween.tween_property(ghost, "modulate:a", 0.0, 0.2).set_delay(0.34)
			tween.chain().tween_callback(ghost.queue_free)
	_later(0.1, func() -> void:
		if quiet():
			return
		var said: String = "%s ×%d" % [Keystones.law_name("SHATTER"), times]
		var at: Vector2 = screen.law_word_at(id, said, _size(22))
		if at.is_finite():
			DeepUi.float_text(self, at, said, word("SHATTER"), _size(22), 50.0 * _k(), 1.1))

# --- the pieces ----------------------------------------------------------------------------------

func _later(seconds: float, work: Callable) -> void:
	## A later beat of an effect, on the screen's clock; dropped if the fight has gone by then.
	var fight: int = _fight
	screen._later_do(seconds, func() -> void:
		if fight == _fight:
			work.call())

func _k() -> float:
	## How big a piece is drawn: the desk's pixels, or the phone's points a little under par.
	return DeepUi.pt(0.72) if DeepUi.phone else 1.0

func _size(desk: int) -> int:
	return maxi(int(round(float(desk) * _k())), DeepUi.min_text()) if DeepUi.phone else desk

func _add(piece: Dictionary) -> void:
	piece.age = 0.0
	pieces.append(piece)
	set_process(true)
	queue_redraw()

func _streak(from: Vector2, to: Vector2, law: String, seconds: float, wide: float, delay: float = 0.0) -> void:
	var across: Vector2 = to - from
	var bow: Vector2 = (from + to) * 0.5 + across.orthogonal().normalized() * minf(across.length() * 0.18, 90.0 * _k()) * (1.0 if across.x >= 0.0 else -1.0)
	_add({"kind": "streak", "life": maxf(0.05, seconds), "delay": delay, "from": from, "to": to, "bend": bow, "wide": wide * _k(), "tone": tone(law), "light": light(law)})

func _shards(at: Vector2, reach: float, law: String, count: int) -> void:
	var motes: Array = []
	for i in range(count):
		var dir: Vector2 = Vector2.from_angle(randf() * TAU)
		var size: float = randf_range(8.0, 17.0) * _k()
		motes.append({"dir": dir, "speed": randf_range(0.9, 2.2) * maxf(reach, 30.0 * _k()), "spin": randf_range(-9.0, 9.0), "turn": randf() * TAU,
			"shape": [Vector2(size, 0), Vector2(-size * 0.6, size * randf_range(0.35, 0.6)), Vector2(-size * 0.4, -size * randf_range(0.3, 0.55))]})
	_add({"kind": "shards", "life": 0.6, "at": at, "fall": 260.0 * _k(), "motes": motes, "tone": tone(law), "light": light(law)})

func _drips(bar: Rect2, color: Color, lit: Color) -> void:
	var motes: Array = []
	## Off the bar's lower edge; a bar that stands at the foot of the screen (the reader's own,
	## on the dock) drips down its face instead.
	var from: float = bar.end.y - 2.0
	if from > size.y - 70.0 * _k():
		from = bar.position.y + bar.size.y * 0.3
	for i in range(3 if ScreenFx.calm else 6):
		motes.append({"x": bar.position.x + bar.size.x * randf_range(0.12, 0.88), "delay": randf_range(0.0, 0.22), "long": randf_range(10.0, 18.0) * _k(), "fall": randf_range(44.0, 80.0) * _k()})
	_add({"kind": "drips", "life": 0.85, "y": from, "motes": motes, "tone": color, "light": lit})

func _word(at: Vector2, text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", DeepUi.title_font(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(DeepUi.INK, 0.95))
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 2
	add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x * 0.5, 0)
	l.pivot_offset = l.get_minimum_size() * 0.5
	return l

func _say(id: String, law: String, amount: int, form: String, color: Color, desk_size: int) -> void:
	## What a law gave or laid on a unit, counted up in one word while the hits keep coming.
	var key: String = law + ":" + id
	var now: int = Time.get_ticks_msec()
	var held: Dictionary = _counts.get(key, {})
	var total: int = amount
	var label: Label = null
	var size: int = _size(desk_size)
	if not held.is_empty() and is_instance_valid(held.get("label", null)) and not (held.label as Label).is_queued_for_deletion() and now - int(held.get("at", 0)) < COUNT_MS:
		label = held.label
		total = DeepRules.sat_add(int(held.get("total", 0)), amount)
		if held.get("tween", null) is Tween and (held.tween as Tween).is_valid():
			(held.tween as Tween).kill()
		var middle: float = label.position.x + label.get_minimum_size().x * 0.5
		label.text = form % DeepUi.number(total)
		label.position.x = middle - label.get_minimum_size().x * 0.5
		label.pivot_offset = label.get_minimum_size() * 0.5
	else:
		var text: String = form % DeepUi.number(total)
		var at: Vector2 = screen.law_word_at(id, text, size)
		if not at.is_finite():
			return
		label = _word(at, text, color, size)
	label.modulate.a = 1.0
	label.scale = Vector2.ONE * 1.3
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y - 30.0 * _k(), 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)
	_counts[key] = {"label": label, "total": total, "at": now, "tween": tween}

func advance(delta: float) -> void:
	## Every piece a step older; the ones that are over go.
	var kept: Array = []
	for piece in pieces:
		piece.age = float(piece.age) + delta
		if _t(piece) < 1.0:
			kept.append(piece)
	pieces = kept
	if pieces.is_empty():
		set_process(false)
	queue_redraw()

static func _t(piece: Dictionary) -> float:
	## How far through its life a piece is (under 0 while it waits its turn).
	return (float(piece.age) - float(piece.get("delay", 0.0))) / maxf(0.01, float(piece.life))

static func _bez(from: Vector2, bend: Vector2, to: Vector2, t: float) -> Vector2:
	return from.lerp(bend, t).lerp(bend.lerp(to, t), t)

func _glow(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(DeepUi.glow_texture(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)

func _draw() -> void:
	for piece in pieces:
		var t: float = _t(piece)
		if t < 0.0 or t >= 1.0:
			continue
		match str(piece.kind):
			"streak": _draw_streak(piece, t)
			"hex": _draw_hex(piece, t)
			"ring": _draw_ring(piece, t)
			"flare": _draw_flare(piece, t)
			"spores": _draw_spores(piece)
			"cinders": _draw_cinders(piece)
			"shards": _draw_shards(piece, t)
			"drips": _draw_drips(piece)
			"crown": _draw_crown(piece, t)

func _draw_streak(piece: Dictionary, t: float) -> void:
	var head: float = 1.0 - pow(1.0 - t, 2.0)
	var tail: float = maxf(0.0, head - 0.45)
	var path := PackedVector2Array()
	for i in range(10):
		path.append(_bez(piece.from, piece.bend, piece.to, lerpf(tail, head, float(i) / 9.0)))
	for i in range(1, 10):
		var f: float = float(i) / 9.0
		draw_line(path[i - 1], path[i], Color(UNDER, UNDER.a * f), maxf(2.0, float(piece.wide) * f + 4.0 * _k()), true)
	for i in range(1, 10):
		var f: float = float(i) / 9.0
		draw_line(path[i - 1], path[i], Color((piece.tone as Color).lerp(piece.light, f), 0.25 + 0.75 * f), maxf(1.0, float(piece.wide) * f), true)
	var last: Vector2 = path[9]
	_glow(last, float(piece.wide) * 3.6, Color(piece.light, 0.95))
	draw_circle(last, float(piece.wide) * 0.75, Color(1, 1, 1, 0.97))

func _draw_hex(piece: Dictionary, t: float) -> void:
	var grow: float = 1.0 - pow(1.0 - t, 3.0)
	var r: float = lerpf(float(piece.r0), float(piece.r1), grow)
	var a: float = pow(1.0 - t, 1.2)
	var turn: float = -PI * 0.5 + grow * PI / 6.0
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(7):
		var dir: Vector2 = Vector2.from_angle(turn + TAU * float(i) / 6.0)
		outer.append((piece.at as Vector2) + dir * r)
		inner.append((piece.at as Vector2) + dir * r * 0.8)
	_glow(piece.at, r * 1.5, Color(piece.tone, 0.45 * a))
	## A wash of its color inside as it opens, gone by the time it is round them.
	if t < 0.45:
		var wash := PackedVector2Array(outer)
		wash.resize(6)
		draw_colored_polygon(wash, Color(piece.tone, 0.3 * (1.0 - t / 0.45)))
	var wide: float = maxf(2.0, float(piece.wide) * (1.0 - 0.5 * t))
	draw_polyline(outer, Color(UNDER, UNDER.a * a), wide + 5.0 * _k(), true)
	draw_polyline(outer, Color(piece.tone, a), wide, true)
	draw_polyline(inner, Color(piece.light, a * 0.9), maxf(1.5, wide * 0.35), true)

func _draw_ring(piece: Dictionary, t: float) -> void:
	var grow: float = 1.0 - pow(1.0 - t, 2.5)
	var r: float = lerpf(float(piece.r0), float(piece.r1), grow)
	var a: float = pow(1.0 - t, 1.4)
	var wide: float = maxf(1.5, float(piece.wide) * (1.0 - 0.6 * t))
	draw_arc(piece.at, r, 0.0, TAU, 48, Color(UNDER, UNDER.a * a), wide + 4.0 * _k(), true)
	draw_arc(piece.at, r, 0.0, TAU, 48, Color(piece.tone, a), wide, true)

func _draw_flare(piece: Dictionary, t: float) -> void:
	## A spiked burst in the law's color over its ink, a lit heart to it, opening as it goes.
	var grow: float = 1.0 - pow(1.0 - t, 2.0)
	var a: float = 1.0 - t * t
	var reach: float = float(piece.reach)
	var points: int = int(piece.rays) * 2
	_glow(piece.at, reach * (0.9 + 0.6 * grow), Color(piece.tone, 0.9 * a))
	var star := PackedVector2Array()
	var heart := PackedVector2Array()
	for i in range(points):
		var dir: Vector2 = Vector2.from_angle(float(piece.turn) + TAU * float(i) / float(points))
		var far: float = reach * ((0.5 + 0.7 * grow) * (1.0 if i % 4 == 0 else 0.78) if i % 2 == 0 else 0.2 + 0.2 * grow)
		star.append((piece.at as Vector2) + dir * far)
		heart.append((piece.at as Vector2) + dir * far * 0.5)
	var edge := PackedVector2Array(star)
	edge.append(star[0])
	draw_polyline(edge, Color(UNDER, UNDER.a * a), 5.0 * _k(), true)
	draw_colored_polygon(star, Color(piece.tone, 0.92 * a))
	draw_colored_polygon(heart, Color((piece.light as Color).lerp(Color("fff2c4"), 0.5), a))

func _draw_spores(piece: Dictionary) -> void:
	for mote in piece.motes:
		var t: float = (float(piece.age) - float(mote.delay)) / float(piece.life)
		if t < 0.0 or t >= 1.0:
			continue
		var out: Vector2 = (piece.from as Vector2) + (mote.dir as Vector2) * float(mote.far)
		var at: Vector2 = out
		var size: float = float(mote.size)
		var a: float = 1.0
		if t < 0.38:
			var burst: float = 1.0 - pow(1.0 - t / 0.38, 2.0)
			at = (piece.from as Vector2).lerp(out, burst)
		elif bool(piece.sinks):
			var sink: float = pow((t - 0.38) / 0.62, 2.0)
			at = out.lerp(piece.to, sink)
			size *= 1.0 - 0.55 * sink
			a = 1.0 if t < 0.88 else (1.0 - t) / 0.12
		else:
			## A Ward turned it: the spores hang and thin out where they burst.
			at = out + (mote.dir as Vector2) * 10.0 * _k() * (t - 0.38)
			a = 1.0 - (t - 0.38) / 0.62
		_glow(at, size * 2.8, Color(piece.tone, 0.6 * a))
		draw_circle(at, size + 1.5 * _k(), Color(UNDER, UNDER.a * a))
		draw_circle(at, size, Color(piece.tone, a))
		draw_circle(at - Vector2(size, size) * 0.25, size * 0.4, Color(piece.light, a))

func _draw_cinders(piece: Dictionary) -> void:
	for mote in piece.motes:
		var t: float = (float(piece.age) - float(mote.delay)) / maxf(0.05, float(piece.flight))
		if t < 0.0 or t >= 1.0:
			continue
		var eased: float = t * t * (3.0 - 2.0 * t)
		var at: Vector2 = _bez(piece.from, mote.bend, piece.to, eased)
		var behind: Vector2 = _bez(piece.from, mote.bend, piece.to, maxf(0.0, eased - 0.12))
		var size: float = float(mote.size)
		draw_line(behind, at, Color(UNDER, UNDER.a * 0.8), size * 1.2 + 3.0 * _k(), true)
		draw_line(behind, at, Color(piece.tone, 0.8), maxf(1.5, size * 1.2), true)
		_glow(at, size * 3.6, Color(piece.tone, 0.9))
		draw_circle(at, size, Color((piece.light as Color).lerp(Color("fff2c4"), 0.6), 1.0))

func _draw_shards(piece: Dictionary, t: float) -> void:
	var a: float = 1.0 - t * t
	var flown: float = 1.0 - pow(1.0 - t, 2.0)
	for mote in piece.motes:
		var at: Vector2 = (piece.at as Vector2) + (mote.dir as Vector2) * float(mote.speed) * flown + Vector2(0, float(piece.fall) * t * t)
		var turn: float = float(mote.turn) + float(mote.spin) * t
		var shape := PackedVector2Array()
		for corner in mote.shape:
			shape.append(at + (corner as Vector2).rotated(turn))
		shape.append(shape[0])
		draw_polyline(shape, Color(UNDER, UNDER.a * a), 5.0 * _k(), true)
		shape.resize(3)
		draw_colored_polygon(shape, Color(piece.tone, 0.95 * a))
		## One lit edge, as a facet catches the light.
		draw_line(shape[0], shape[1], Color(piece.light, a), 2.0 * _k(), true)

func _draw_drips(piece: Dictionary) -> void:
	for mote in piece.motes:
		var t: float = (float(piece.age) - float(mote.delay)) / (float(piece.life) - 0.22)
		if t < 0.0 or t >= 1.0:
			continue
		## It swells on the bar's edge, lets go, and falls.
		var hang: float = minf(1.0, t / 0.3)
		var fall: float = pow(maxf(0.0, (t - 0.3) / 0.7), 2.0) * float(mote.fall)
		var a: float = 1.0 if t < 0.7 else (1.0 - t) / 0.3
		var top := Vector2(float(mote.x), float(piece.y) + fall)
		var long: float = float(mote.long) * hang
		var wide: float = 4.2 * _k()
		draw_line(top, top + Vector2(0, long), Color(UNDER, UNDER.a * a), wide + 3.0 * _k(), true)
		draw_circle(top + Vector2(0, long), wide * 0.95 + 1.5 * _k(), Color(UNDER, UNDER.a * a))
		draw_line(top, top + Vector2(0, long), Color(piece.tone, 0.9 * a), wide, true)
		draw_circle(top + Vector2(0, long), wide * 0.95, Color(piece.light, a))

func _draw_crown(piece: Dictionary, t: float) -> void:
	var pop: float = lerpf(0.3, 1.2, t / 0.2) if t < 0.2 else lerpf(1.2, 1.0, minf(1.0, (t - 0.2) / 0.15))
	var a: float = 1.0 if t < 0.62 else (1.0 - t) / 0.38
	var edge: float = float(piece.edge) * pop
	var at: Vector2 = piece.at
	_glow(at, edge * 1.5, Color(piece.tone, 0.6 * a))
	for i in range(8):
		var dir: Vector2 = Vector2.from_angle(-PI * 0.5 + TAU * float(i) / 8.0 + 0.2 * t)
		draw_line(at + dir * edge * 0.62, at + dir * edge * (0.8 + 0.55 * minf(1.0, t / 0.4)), Color(piece.light, 0.8 * a), maxf(1.0, 3.0 * _k()), true)
	var mark: Texture2D = piece.get("mark", null)
	if mark != null:
		draw_texture_rect(mark, Rect2(at - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false, Color(1, 1, 1, a))

# --- the book ------------------------------------------------------------------------------------

func _seen(note: Dictionary) -> bool:
	for known in played:
		if is_same(known, note):
			return true
	return false

func _remember(note: Dictionary) -> void:
	played.append(note)
	if played.size() > REMEMBERED:
		played = played.slice(played.size() - REMEMBERED / 2)

func _count(law: String, unit_id: String) -> void:
	var side: String = "hero" if screen != null and bool(screen._is_player(unit_id)) else "foe"
	if not fired.has(law):
		fired[law] = {"foe": 0, "hero": 0}
	fired[law][side] = int(fired[law][side]) + 1

func _pulse(law: String) -> void:
	pulsed[law] = int(pulsed.get(law, 0)) + 1
	if screen != null:
		Keystones.pulse(screen.law_pill(law))

func _gather(found: Variant, out: Array, deep: int = 0) -> void:
	## Every note inside an event, wherever the sim left it.
	if deep > 6:
		return
	if found is Dictionary:
		var notes: Variant = found.get("laws", null)
		if notes is Array:
			for note in notes:
				if note is Dictionary and note.has("law"):
					out.append(note)
		for key in found:
			if found[key] is Dictionary or found[key] is Array:
				_gather(found[key], out, deep + 1)
	elif found is Array:
		for item in found:
			if item is Dictionary or item is Array:
				_gather(item, out, deep + 1)

# --- the water -----------------------------------------------------------------------------------

class Water extends Control:
	## Seep's waterline: it rises across the room once, crests as the bars drain, and falls away.
	var on: bool = false
	var age: float = 0.0
	var crest: float = 0.35
	var life: float = 1.1
	var tone: Color = Color.WHITE
	var light: Color = Color.WHITE
	var plain: bool = false
	## How far up the screen the crest stands (a share of its height from the top).
	const TOP: float = 0.44

	func _init() -> void:
		name = "LawWater"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func rise(seconds: float, color: Color, lit: Color, calm: bool) -> void:
		on = true
		age = 0.0
		crest = maxf(0.1, seconds)
		life = crest + 0.7
		tone = color
		light = lit
		plain = calm
		set_process(true)
		queue_redraw()

	func stop() -> void:
		on = false
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		age += delta
		if age >= life:
			stop()
			return
		queue_redraw()

	func _draw() -> void:
		if not on or size.x <= 0.0:
			return
		var up: float = 1.0 - pow(1.0 - minf(1.0, age / crest), 2.0)
		var after: float = maxf(0.0, age - crest) / maxf(0.01, life - crest)
		var a: float = minf(1.0, age / 0.08) * (1.0 - after * after)
		var level: float = lerpf(size.y + 12.0, size.y * TOP, up) + size.y * 0.1 * after * after
		var swell: float = (5.0 if plain else 9.0) * (1.0 if not DeepUi.phone else DeepUi.pt(0.72))
		var top := PackedVector2Array()
		var x: float = 0.0
		var step: float = maxf(16.0, size.x / 72.0)
		while x < size.x + step:
			top.append(Vector2(x, level + sin(x * 0.011 + age * 7.0) * swell + sin(x * 0.027 - age * 4.0) * swell * 0.4))
			x += step
		if not plain:
			## The body of it, lightest at the line and gone by the floor.
			for i in range(top.size() - 1):
				if top[i].y > size.y - 2.0 or top[i + 1].y > size.y - 2.0:
					continue
				var quad := PackedVector2Array([top[i], top[i + 1], Vector2(top[i + 1].x, size.y), Vector2(top[i].x, size.y)])
				draw_polygon(quad, PackedColorArray([Color(tone, 0.34 * a), Color(tone, 0.34 * a), Color(tone, 0.07 * a), Color(tone, 0.07 * a)]))
		draw_polyline(top, Color(light, 0.95 * a), 3.0 if not DeepUi.phone else DeepUi.pt(2.0), true)
		var under := PackedVector2Array()
		for point in top:
			under.append(point + Vector2(0, swell * 1.6))
		draw_polyline(under, Color(tone, 0.5 * a), 1.5 if not DeepUi.phone else DeepUi.pt(1.0), true)
