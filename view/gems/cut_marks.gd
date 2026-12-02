extends RefCounted

const GemIcons = preload("res://view/gems/gem_icons.gd")
## What a gem's Cut has done to its numbers, and whether its damage lands as one hit or several,
## written where the card text is read: the gem sheet (Inspector) and the gem's hover plate on
## the rail (Plates). The owner's picks from the gem sheet review (December 2, 2026, artifact db
## `gemsheet1`): A1, a number Cut made better than a Poor stone's is drawn in Cut's gold with
## Cut's mark after it and its ladder on hover; B1, each rung of the Cut ladder ends with that
## number at that Cut; C2, a Multi-hit pill beside the skill's name, only for gems that hit more
## than once (one hit is the plain case and says nothing).

## Cut's gold: the Cut bar on the merchant's counter (CounterMarks.CUT_TONE).
const TONE := Color("ffd76a")
## A multi-hit gem's pill: the damage keyword's coral.
const HIT_TONE := Color("ff7a6b")
## Numbers that cost the gem's owner something: a better Cut asks less of them.
const LOWER_IS_BETTER: Array = ["cost"]
## Marks a raised number inside text on its way to `push`: OPEN key SEP number CLOSE. Control
## characters no card text carries.
const OPEN := "\u0001"
const SEP := "\u0002"
const CLOSE := "\u0003"

# --- A1: the numbers Cut raised -----------------------------------------------------------------

static func value_at(numbers: Dictionary, key: String, cut: int, magnitude: float) -> int:
	## A number as the card writes it at `cut`: its ladder's value, grown by weight when it is
	## written `"scale": "steps"` (DeepRules.fill does the same).
	var n: int = DeepRules.amount(numbers[key], {"cut": cut})
	if numbers[key] is Dictionary and str(numbers[key].get("scale", "")) == "steps":
		n = DeepRules.sat_floor(float(n) * (1.0 + DeepRules.carat_steps(magnitude)))
	return n

static func better(key: String, a: int, b: int) -> bool:
	return a < b if LOWER_IS_BETTER.has(key) else a > b

static func raised(numbers: Dictionary, key: String, cut: int) -> bool:
	## Cut alone made this number better than a Poor stone's (weight is the ×N badge's to say).
	if not numbers.has(key):
		return false
	return better(key, DeepRules.amount(numbers[key], {"cut": cut}), DeepRules.amount(numbers[key], {"cut": 0}))

static func fill(text: String, numbers: Dictionary, cut: int, magnitude: float) -> String:
	## DeepRules.fill, with every number Cut raised wrapped in OPEN key SEP ... CLOSE for `push`.
	if numbers.is_empty() or not text.contains("{"):
		return text
	for key in numbers:
		var n: int = value_at(numbers, str(key), cut, magnitude)
		var said: String = str(n)
		if raised(numbers, str(key), cut):
			said = OPEN + str(key) + SEP + str(n) + CLOSE
		var marker: String = "{%s#" % str(key)
		while text.contains(marker):
			var start: int = text.find(marker)
			var stop: int = text.find("}", start)
			if stop < 0:
				break
			var noun: String = text.substr(start + marker.length(), stop - start - marker.length())
			text = text.substr(0, start) + ("%s %s" % [said, noun if n == 1 else noun + "s"]) + text.substr(stop + 1)
		text = text.replace("{%s}" % str(key), said)
	return text

static func stone_text(stone: Dictionary, context: Dictionary = {}, flawless_line: bool = false) -> String:
	## DeepStone.text (or flawless_text) with the raised numbers marked.
	var skill: Dictionary = DeepStone.skill_of(stone)
	var eff: Dictionary = DeepStone.effective(stone, context)
	var raw: String = str(skill.get("text", ""))
	if flawless_line:
		if not skill.get("flawless", null) is Dictionary:
			return ""
		raw = str(skill.flawless.get("text", ""))
	return fill(raw, skill.get("numbers", {}), int(eff.cut_step), float(eff.magnitude))

static func ladder_words(numbers: Dictionary, key: String, cut: int, magnitude: float) -> String:
	## The hover on a raised number: what Cut did, the number at every Cut, and what weight does after.
	var here: int = value_at(numbers, key, cut, magnitude)
	var poor: int = value_at(numbers, key, 0, magnitude)
	var lower: bool = LOWER_IS_BETTER.has(key)
	var rungs: Array = []
	for rung in range(DeepPatterns.STEPS):
		rungs.append("%s %d" % [DeepContent.cut_name(rung), value_at(numbers, key, rung, magnitude)])
	var head: String = "Cut %s this by %d" % ["lowers" if lower else "raises", absi(here - poor)]
	var tail: String = "Weight does not change a cost." if lower else "Carat then multiplies it."
	if numbers[key] is Dictionary and str(numbers[key].get("scale", "")) == "steps":
		tail = "Weight has grown it too."
	return "%s: %s. %s" % [head, ", ".join(rungs), tail]

static func push(rtl: RichTextLabel, marked: String, numbers: Dictionary, cut: int, magnitude: float, px: int) -> void:
	## Writes text from `fill` into an open RichTextLabel: the plain stretches as
	## DeepUi.push_effect_text colors them, each raised number in Cut's gold with Cut's mark
	## after it and its ladder as the hint (held on a phone: Tips.word_hold reads hints).
	var rest: String = marked
	while true:
		var start: int = rest.find(OPEN)
		if start < 0:
			break
		var sep: int = rest.find(SEP, start)
		var stop: int = rest.find(CLOSE, start)
		if sep < 0 or stop < 0:
			break
		if start > 0:
			DeepUi.push_effect_text(rtl, rest.substr(0, start))
		var key: String = rest.substr(start + 1, sep - start - 1)
		var number: String = rest.substr(sep + 1, stop - sep - 1)
		rtl.push_hint(ladder_words(numbers, key, cut, magnitude))
		rtl.push_color(TONE)
		rtl.add_text(number)
		var edge: int = maxi(7, int(round(float(px) * 0.6)))
		rtl.add_image(GemIcons.texture("cut", GemIcons.baked_size(float(edge) + 1.0)), edge, edge, TONE, INLINE_ALIGNMENT_TOP)
		rtl.pop()
		rtl.pop()
		rest = rest.substr(stop + 1)
	if not rest.is_empty():
		DeepUi.push_effect_text(rtl, rest)

static func effect_text(parent: Node, stone: Dictionary, context: Dictionary, size: int, color: Color, prefix: String = "", flawless_line: bool = false) -> RichTextLabel:
	## DeepUi.effect_text for a stone's own card text (or its Flawless line), with Cut's numbers marked.
	var skill: Dictionary = DeepStone.skill_of(stone)
	var eff: Dictionary = DeepStone.effective(stone, context)
	var rtl := RichTextLabel.new()
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.set_text_size(rtl, size)
	rtl.push_color(color)
	if not prefix.is_empty():
		DeepUi.push_effect_text(rtl, prefix)
	var px: int = rtl.get_theme_font_size(&"normal_font_size")
	push(rtl, stone_text(stone, context, flawless_line), skill.get("numbers", {}), int(eff.cut_step), float(eff.magnitude), px if px > 0 else size)
	rtl.pop_all()
	parent.add_child(rtl)
	if DeepUi.phone or DisplayServer.is_touchscreen_available():
		load("res://view/ui/tips.gd").word_hold(rtl)
	return rtl

# --- B1: the number at each rung of the ladder ----------------------------------------------------

static func ladder_key(skill: Dictionary) -> String:
	## The number the Cut ladder shows on every rung: the first of the card text's numbers that
	## Cut moves at all. "" when Cut moves none (the ladder is the trigger's alone).
	var numbers: Dictionary = skill.get("numbers", {})
	for key in DeepRules.tokens(str(skill.get("text", ""))):
		if not numbers.has(key):
			continue
		var first: int = DeepRules.amount(numbers[key], {"cut": 0})
		for rung in range(1, DeepPatterns.STEPS):
			if DeepRules.amount(numbers[key], {"cut": rung}) != first:
				return str(key)
	return ""

static func rung_words(skill: Dictionary, key: String, value: int) -> String:
	## "35%", "4 damage", "+1", "×3", "40 Pyrite", "2 stacks": the number as its sentence reads it.
	var text: String = str(skill.get("text", ""))
	var plain: String = "{%s}" % key
	var at: int = text.find(plain)
	if at < 0:
		var marker: String = "{%s#" % key
		var noun_at: int = text.find(marker)
		if noun_at >= 0:
			var noun: String = text.substr(noun_at + marker.length(), text.find("}", noun_at) - noun_at - marker.length())
			## Its own words, not a name riding with them: "Dread stack" says "stacks", "extra time" stays.
			noun = " ".join(Array(noun.split(" ")).filter(func(w: String) -> bool: return w == w.to_lower()))
			return "%d %s" % [value, noun if value == 1 else noun + "s"]
		return str(value)
	var after: String = text.substr(at + plain.length())
	if after.begins_with("%"):
		return "%d%%" % value
	if text.substr(maxi(0, at - 5), mini(at, 5)).to_lower() == "plus ":
		return "+%d" % value
	var word: String = after.strip_edges(true, false).split(" ")[0].rstrip(".,;:")
	if word == "times":
		return "×%d" % value
	if word.to_lower() in ["damage", "pyrite", "block", "poison", "heal", "healing", "resonance"]:
		return "%d %s" % [value, word]
	return str(value)

# --- C2: one hit or several -----------------------------------------------------------------------

static func multi_hit(stone: Dictionary, context: Dictionary = {}) -> bool:
	## Its damage lands as several hits: a damage effect that repeats (`repeat`) or hits with
	## each die (`per_die`), on its own or once its Flawless line has changed it.
	var skill: Dictionary = DeepStone.skill_of(stone)
	if _hits_more(skill.get("effects", [])):
		return true
	var flawless: Variant = skill.get("flawless", null)
	if flawless is Dictionary and bool(DeepStone.effective(stone, context).flawless):
		if _hits_more(flawless.get("effects", [])):
			return true
		var effects: Array = skill.get("effects", [])
		for change in flawless.get("modify", []):
			var index: int = int(change.get("effect", 0)) if change is Dictionary else -1
			if index >= 0 and index < effects.size() and str(effects[index].get("kind", "")) == "damage" and (change.has("repeat") or change.has("repeat_add")):
				return true
	return false

static func _hits_more(effects: Array) -> bool:
	for effect in effects:
		if not effect is Dictionary or str(effect.get("kind", "")) != "damage":
			continue
		if effect.has("per_die"):
			return true
		var times: Variant = effect.get("repeat", null)
		if times == null:
			continue
		if (times is int or times is float) and int(times) <= 1:
			continue
		if times is Dictionary and times.has("const") and int(times.const) <= 1:
			continue
		return true
	return false

static func hit_words(stone: Dictionary) -> String:
	## The Multi-hit pill's hover, in the owner's words (December 2, 2026). `hit_per` in the
	## skill's content names what it hits once for ("low die").
	var per: String = str(DeepStone.skill_of(stone).get("hit_per", ""))
	var once: String = "Hits once per %s." % per if not per.is_empty() else "Hits more than once."
	return once + " Strength and on-hit effects apply multiple times."

static func hit_short(stone: Dictionary) -> String:
	## One line for a small plate: "Multi-hit · once per low die".
	var per: String = str(DeepStone.skill_of(stone).get("hit_per", ""))
	return "Multi-hit · once per %s" % per if not per.is_empty() else "Multi-hit"

static func hit_pill(parent: Node, stone: Dictionary, context: Dictionary = {}, size: int = 13) -> Control:
	## The Multi-hit pill beside a skill's name, or nothing for a gem that hits once.
	if not multi_hit(stone, context):
		return null
	var pill: PanelContainer = DeepUi.pill(parent, "hit", "Multi-hit", HIT_TONE, size)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words: String = hit_words(stone)
	var Tips = load("res://view/ui/tips.gd")
	var Plates = load("res://view/ui/plates.gd")
	Tips.attach(pill, func() -> Control: return Plates.words("Multi-hit", words, "", HIT_TONE), {"tone": HIT_TONE, "below": true})
	return pill
