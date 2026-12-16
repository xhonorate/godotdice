extends RefCounted
## The one plate form every instant tooltip in a run is built in (docs/UI_REDO.md): a title
## line, small capitals for a section, keyword-colored rules text, and for a gem the strip
## that lights the dice in the hand that meet it. Built fresh on every hover (see tips.gd),
## so what it says is always what the fight says now.

const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Tips = preload("res://view/ui/tips.gd")
const CutMarks = preload("res://view/gems/cut_marks.gd")

const WIDTH: float = 330.0
const FOOTER: String = "Right-click · everything"
## How big a die plate draws each face: its numbers are kept to the text floor.
const FACE_MARK: float = 30.0

static func head(box: Control, title: String, small: String, tone: Color = DeepUi.PAPER) -> HBoxContainer:
	## The title line: the name in the display face, leaning, over a hard shadow of its own color
	## in the dark, and after it what kind of thing it is, in small capitals.
	var row := DeepUi.hbox(box, 8)
	var name_label := DeepUi.facet_name(row, title, 17, tone, tone.darkened(0.62))
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var room: float = box.custom_minimum_size.x if box.custom_minimum_size.x > 0.0 else WIDTH
	if not small.is_empty():
		var kind := DeepUi.label(row, small.to_upper(), 11, DeepUi.MUTED)
		kind.add_theme_font_override("font", DeepUi.bold_font())
		kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		## The display face in capitals runs wider than the words did: where the name and its kind
		## no longer share the plate's width, the kind goes under the name.
		if _text_wide(name_label) + 8.0 + _text_wide(kind) > room:
			row.remove_child(kind)
			box.add_child(kind)
	## A name wider than the plate on its own wraps inside it.
	if _text_wide(name_label) > room:
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.custom_minimum_size.x = maxf(80.0, room)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

static func _text_wide(l: Label) -> float:
	## How wide a label's words stand on one line, read off its own face and size (its minimum
	## size is not known until the frame it is laid out in), with its shadow's offset.
	var font: Font = l.get_theme_font(&"font")
	var px: int = l.get_theme_font_size(&"font_size")
	var said: String = l.text.to_upper() if l.uppercase else l.text
	return font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + float(l.get_theme_constant(&"shadow_offset_x"))

static func section(box: Control, words: String) -> Label:
	var l := DeepUi.heading(box, words, 10, Color("ffc247"))
	return l

static func footer(box: Control, words: String = FOOTER) -> void:
	## The phone's card has a Details button of its own: no line about it.
	if DeepUi.phone:
		return
	DeepUi.label(box, DeepUi.touch_words(words), 10, DeepUi.DIM)

static func plate(width: float = WIDTH) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.x = width
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	return box

# --- gems --------------------------------------------------------------------------------------

## A polished gem's line and mark (a rest stop's Polish, review card B1): a pale jade.
const POLISHED := Color("b8f0d8")

static func gem_small(stone: Dictionary, context: Dictionary = {}) -> String:
	## "RED · 6 ct · GOOD": its color, its weight as the rail counts it, and its cut as judged.
	var eff: Dictionary = DeepStone.effective(stone, context)
	var parts: Array = [str(DeepContent.color(DeepStone.color(stone)).get("name", DeepStone.color(stone)))]
	parts.append("%d ct" % int(eff.carat))
	parts.append(DeepContent.cut_name(mini(int(eff.cut_step), DeepPatterns.STEPS - 1)))
	if DeepStone.is_slotless(stone):
		parts.append("Void")
	return " · ".join(parts)

static func is_growth(stone: Dictionary) -> bool:
	## A gem that grows with every firing of the run (Hone, Hardening): its skill counts its own
	## firings (`run_fires`, DeepRules) somewhere in what it does.
	var skill: Dictionary = DeepStone.skill_of(stone)
	return str(skill.get("effects", [])).contains("run_fires") or str(skill.get("flawless", {})).contains("run_fires")

static func gem(stone: Dictionary, context: Dictionary, hand: Array, entry: Dictionary, dice: Array, opts: Dictionary = {}) -> Control:
	## A gem on the rail: what it is, when it fires at its own cut, what it does, and whether
	## this hand fires it. `entry` is the forecast's socket entry ({} when none applies);
	## `hand` the rolls and `dice` the dice they came from. `opts.riders` lays out the Void
	## gems riding this socket in firing order; `opts.rider_of` says this is one of them.
	var box := plate()
	var skill: Dictionary = DeepStone.skill_of(stone)
	var tone: Color = DeepUi.color(DeepStone.color(stone))
	head(box, str(skill.get("name", stone.get("skill", "Stone"))), gem_small(stone, context), tone.lightened(0.3))
	var eff: Dictionary = DeepStone.effective(stone, context)
	if DeepStone.is_birthstone(stone):
		DeepUi.label(box, "%s, your Birthstone" % str(stone.get("name", "")), 12, DeepUi.MUTED)
	## When it fires: the pictograph and the words for the rung this stone stands on. The
	## other rungs are the inspector's.
	var trigger: Dictionary = skill.get("trigger", {"kind": "always"})
	var described: Dictionary = entry.get("trigger", DeepPatterns.describe(trigger, int(eff.cut_step)))
	var fires := DeepUi.hbox(box, 8)
	## On the phone the pictograph is drawn in points, beside words in points: at 16 canvas pixels
	## it stood at 8 points, half the height of the words after it (the UI audit, December 9, 2026).
	var pictograph: HBoxContainer = DiceIcons.build(fires, described, DeepUi.pt(12) if DeepUi.phone else 16.0, DeepUi.PAPER)
	if DeepUi.phone:
		for said_count in pictograph.get_children():
			if said_count is Label:
				DeepUi.set_text_size(said_count, 12)
	var said := DeepUi.vbox(fires, 0)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.effect_text(said, str(described.get("words", "")), 12, DeepUi.PAPER)
	DeepUi.rule(box, DeepUi.LEDGER_LINE).custom_minimum_size = Vector2(0, 2)
	## Cut's raised numbers in its gold, as on the gem sheet (A1, December 2, 2026); a gem that
	## hits several times, splashes, works on the next gem or grows says so under its text.
	CutMarks.effect_text(box, stone, context, 13, DeepUi.PAPER)
	for t in CutMarks.traits(stone, context):
		DeepUi.stat(box, str(t.glyph), str(t.short), t.tone, 11)
	if bool(eff.flawless) and skill.get("flawless", null) is Dictionary:
		var flawless := DeepUi.hbox(box, 6)
		DeepUi.icon(flawless, "star", 13, DeepUi.tier_color("PEERLESS"))
		var flawless_said := DeepUi.vbox(flawless, 0)
		flawless_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CutMarks.effect_text(flawless_said, stone, context, 12, DeepUi.tier_color("PEERLESS"), "Flawless: ", true)
	## A growth gem's card says what it does for its count; the count itself is said here.
	var fired: int = int(context.get("run_fires", 0))
	if fired > 0 and is_growth(stone):
		DeepUi.label(box, "Fired %s this run." % DeepUi.plural(fired, "time"), 12, DeepUi.MUTED)
	_weight_line(box, stone, context, eff)
	## A Polish (a rest stop's cloth) lasts the run: said, so the weight it
	## stands at is not taken for its own (review cards R3 and B1).
	if DeepStone.polished(stone) > 0:
		DeepUi.stat(box, "buff_wheel", "Polished: +%d carat until the run ends" % DeepStone.polished(stone), POLISHED, 11)
	for line in DeepStone.proc_lines(stone, context):
		DeepUi.stat(box, "carat", str(line.text), DeepUi.GOOD if bool(line.sure) else DeepUi.MUTED, 11)
	if opts.has("riders"):
		_rider_row(box, stone, opts.riders, int(opts.get("socket", 0)), bool(opts.get("rider_of", false)))
	## What an opal cannot reach beside or behind it (opals never copy opals).
	for line in opts.get("cant", []):
		DeepUi.stat(box, "broken_chain", str(line), DeepUi.ACCENT, 12)
	if not str(opts.get("note", "")).is_empty():
		DeepUi.stat(box, "cross_out", str(opts.note), DeepUi.BAD, 12)
	## Set in a socket that does not show its color: it fires, but rings no Resonance there.
	if bool(opts.get("unlit", false)):
		DeepUi.stat(box, "resonance", "Unlit here: it rings no Resonance.", DeepUi.MUTED, 12)
	if not hand.is_empty() and not entry.is_empty():
		## The trigger's own words are what the sim gives as the reason when the hand simply
		## does not meet it (DeepPatterns.words), at the rung this stone stands on.
		_this_hand(box, hand, dice, entry, [str(described.get("words", "")), DeepPatterns.words(trigger, int(eff.cut_step))])
	return box

static func carried_like(unit: Dictionary, stone: Dictionary) -> Dictionary:
	## The read stone of `stone`'s skill that `unit` carries, on the rail first and then in the bag;
	## {} when there is none.
	var skill: String = str(stone.get("skill", ""))
	if skill.is_empty():
		return {}
	for held in DeepStone.rail_stones(unit) + unit.get("haul", []):
		if held is Dictionary and str(held.get("skill", "")) == skill and str(held.get("id", "")) != str(stone.get("id", "")) \
				and bool(held.get("appraised", true)) and not DeepStone.is_birthstone(held) and not DeepStone.is_geode(held):
			return held
	return {}

static func versus_row(parent: Node, stone: Dictionary, unit: Dictionary, size: int = 12) -> Control:
	## A ware against the one of its skill you carry (the owner's P-AA, December 10, 2026): its
	## Carat, Cut and Clarity each with an arrow up in green or down in coral against yours, and
	## one the same as yours left out. Clarity is up for the one farther from Clear, as the grade
	## counts it. Nothing for a stone not read, when you carry none of its skill, or when all
	## three are the same.
	if not bool(stone.get("appraised", false)):
		return null
	var mine: Dictionary = carried_like(unit, stone)
	if mine.is_empty():
		return null
	var theirs: Dictionary = DeepStone.grade(stone).get("breakdown", {})
	var ours: Dictionary = DeepStone.grade(mine).get("breakdown", {})
	var against: Array = [["Carat", signi(int(stone.get("carat", 1)) - int(mine.get("carat", 1)))],
		["Cut", signi(int(stone.get("cut", 0)) - int(mine.get("cut", 0)))],
		["Clarity", signf(float(theirs.get("clarity_pts", 0.0)) - float(ours.get("clarity_pts", 0.0)))]]
	if against.all(func(pair: Array) -> bool: return int(pair[1]) == 0):
		return null
	var row := HFlowContainer.new()
	row.name = "Versus"
	row.add_theme_constant_override("h_separation", int(DeepUi.pt(5)) if DeepUi.phone else 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	DeepUi.label(row, "Against yours", size, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for pair in against:
		var way: int = int(pair[1])
		if way == 0:
			continue
		var tone: Color = DeepUi.GOOD if way > 0 else DeepUi.BAD
		var cell := DeepUi.hbox(row, 2)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(cell, "rise" if way > 0 else "fall", DeepUi.glyph_px(size), tone).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var said := DeepUi.label(cell, str(pair[0]), size, tone)
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row

static func _weight_line(box: Control, stone: Dictionary, context: Dictionary, eff: Dictionary) -> void:
	## What the stone's weight multiplies what it lands by, as one underlined figure; rest the
	## pointer on it and the working opens beside the plate (tips.gd). It is the amount that is
	## multiplied, not the card's numbers: "reads your lowest 2 dice" never becomes 2.5.
	if not DeepStone.magnitude_matters(stone):
		return
	var magnitude: float = float(eff.magnitude)
	var rtl := RichTextLabel.new()
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_STOP
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.set_text_size(rtl, 12)
	rtl.push_color(DeepUi.MUTED)
	rtl.add_text("What it lands is ")
	rtl.push_color(Color("ffd77a"))
	rtl.push_font(DeepUi.bold_font())
	rtl.push_meta("weight", RichTextLabel.META_UNDERLINE_ALWAYS)
	rtl.add_text("×%s" % _times(magnitude))
	rtl.pop()
	rtl.pop()
	rtl.pop()
	rtl.add_text(" for its weight.")
	rtl.pop_all()
	box.add_child(rtl)
	var parts: Dictionary = eff.get("parts", {})
	rtl.meta_hover_started.connect(func(_meta: Variant) -> void:
		Tips.show_sub(rtl, func() -> Control: return working(stone, parts, magnitude)))
	rtl.meta_hover_ended.connect(func(_meta: Variant) -> void: Tips.hide_sub())

static func _times(value: float) -> String:
	var text: String = "%.2f" % value
	return text.rstrip("0").rstrip(".") if text.contains(".") else text

static func working(stone: Dictionary, parts: Dictionary, magnitude: float) -> Control:
	## The working behind a multiplied number: each factor and where it comes from, and the
	## total on a gold plate.
	var box := plate(230.0)
	box.add_theme_constant_override("separation", 3)
	var rows: Array = []
	var weight: float = float(parts.get("weight", stone.get("carat", 1)))
	rows.append(["Carat", "%s ct" % _times(weight), "×%s" % _times(float(parts.get("carat", 1.0)))])
	if not is_equal_approx(float(parts.get("clarity", 1.0)), 1.0):
		rows.append(["Clarity", DeepContent.clarity_name(int(stone.get("clarity", 0))), "×%s" % _times(float(parts.get("clarity", 1.0)))])
	if not is_equal_approx(float(parts.get("inclusions", 1.0)), 1.0):
		rows.append(["Inclusions", "", "×%s" % _times(float(parts.get("inclusions", 1.0)))])
	if not is_equal_approx(float(parts.get("amplify", 1.0)), 1.0):
		rows.append(["Amplified", "this gem only", "×%s" % _times(float(parts.get("amplify", 1.0)))])
	for row in rows:
		var line := DeepUi.hbox(box, 10)
		var words := DeepUi.vbox(line, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.label(words, str(row[0]), 13, DeepUi.PAPER)
		if not str(row[1]).is_empty():
			DeepUi.label(words, str(row[1]), 11, DeepUi.MUTED)
		var value := DeepUi.label(line, str(row[2]), 15, Color.WHITE)
		value.add_theme_font_override("font", DeepUi.bold_font())
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.rule(box, DeepUi.LEDGER_LINE)
	var total := DeepUi.hbox(box, 10)
	var total_words := DeepUi.label(total, "Multiplier", 13, Color("ffd77a"))
	total_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gold := PanelContainer.new()
	gold.add_theme_stylebox_override("panel", DeepUi.capsule(gold, Color("ffc247"), Color("ffc247"), 1, 12, 1))
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	total.add_child(gold)
	var figure := DeepUi.label(gold, "×%s" % _times(magnitude), 15, Color("1a1406"))
	figure.add_theme_font_override("font", DeepUi.bold_font())
	return box

static func _rider_row(box: Control, stone: Dictionary, riders: Array, socket: int, rider_of: bool) -> void:
	## The Void gems riding a socket, in the order they fire: the socket's own gem first, then
	## each rider, then an empty ring where the next would go.
	section(box, "Rides socket %d" % (socket + 1) if rider_of else "Riders · fire after it in this order")
	var row := DeepUi.hbox(box, 6)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var first: Dictionary = riders[0] if rider_of and not riders.is_empty() else stone
	var line: Array = riders.slice(1) if rider_of else riders
	## A rider first in line (its socket has no gem of its own) is the one ringed as here.
	_rider_mark(row, first, not rider_of or str(first.get("id", "")) == str(stone.get("id", "")))
	for rider in line:
		DeepUi.label(row, "›", 12, DeepUi.DIM)
		_rider_mark(row, rider, rider_of and str(rider.get("id", "")) == str(stone.get("id", "")))
	DeepUi.label(row, "›", 12, DeepUi.DIM)
	var empty := Control.new()
	empty.custom_minimum_size = Vector2(26, 26)
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.draw.connect(func() -> void:
		for arc in range(6):
			var angle: float = TAU * float(arc) / 6.0
			empty.draw_arc(Vector2(13, 13), 11.0, angle, angle + TAU / 9.0, 8, Color(DeepUi.INFO, 0.5), 1.5, true))
	row.add_child(empty)

static func _rider_mark(row: Control, rider: Dictionary, here: bool) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(26, 26)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	if here:
		var ring := Control.new()
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.draw.connect(func() -> void: ring.draw_arc(Vector2(13, 13), 12.5, 0.0, TAU, 32, Color("ffc247"), 2.0, true))
		holder.add_child(ring)
	var thumb := Thumbs.GemThumb.new(rider, 22)
	thumb.position = Vector2(2, 2)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.live_on_hover = false
	holder.add_child(thumb)

static func outcome(entry: Dictionary) -> Array:
	## What a firing gem lands, as [text, color] pairs by kind, biggest first: 12 damage, 6
	## block, 3 healing, 2 poison, 5 pyrite, Resonance. Damage that lands in several blows says
	## so, "24 damage (3 × 8)": a creature that splits or caps a single blow reads each blow,
	## not the total (F8, November 13, 2026).
	var sums: Dictionary = {}
	var blows: Array = []
	for effect in entry.get("effects", []):
		if not effect is Dictionary:
			continue
		var kind: String = str(effect.get("kind", ""))
		var amount: int = int(effect.get("raw", effect.get("amount", 0))) if kind == "damage" else int(effect.get("amount", 0))
		if kind in ["appraise", "invert_previous"]:
			for hit in effect.get("hits", []):
				sums["damage"] = int(sums.get("damage", 0)) + int(hit.get("raw", hit.get("amount", 0)))
				blows.append(int(hit.get("raw", hit.get("amount", 0))))
			continue
		if kind == "damage" and amount > 0:
			blows.append(amount)
		if kind in ["arpeggio", "prize", "quilt"]:
			## A Birthstone's notes, prizes and gifts, each by what it was.
			for hit in effect.get("hits", []):
				var what: String = str(hit.get("kind", ""))
				if what in ["damage", "block", "heal", "poison", "gold"]:
					sums[what] = int(sums.get(what, 0)) + (int(hit.get("raw", hit.get("amount", 0))) if what == "damage" else int(hit.get("amount", 0)))
			continue
		if kind in ["damage", "block", "heal", "poison", "gold", "amplify", "reroll", "phantom", "stun"]:
			sums[kind] = int(sums.get(kind, 0)) + amount
	var out: Array = []
	var looks: Dictionary = {"damage": ["%s damage", DeepUi.EFFECT_KEYWORDS.damage.color], "block": ["+%s block", DeepUi.EFFECT_KEYWORDS.block.color],
		"heal": ["+%s healing", DeepUi.EFFECT_KEYWORDS.heal.color], "poison": ["%s poison", DeepUi.EFFECT_KEYWORDS.poison.color],
		"gold": ["+%s pyrite", DeepUi.ORE], "reroll": ["+%s reroll", DeepUi.INFO], "phantom": ["%s phantom", DeepUi.INFO], "stun": ["%s stun", Color("ffe27a")]}
	for kind in ["damage", "block", "heal", "poison", "gold", "reroll", "phantom", "stun"]:
		if int(sums.get(kind, 0)) > 0:
			var said: String = str(looks[kind][0]) % DeepUi.number(int(sums[kind]))
			if kind == "damage" and blows.size() > 1:
				said += " " + blow_words(blows)
			out.append([said, looks[kind][1]])
	return out

static func blow_words(blows: Array) -> String:
	## "(3 × 8)" for three blows of 8, "(3 blows)" when they differ.
	for each in blows:
		if int(each) != int(blows[0]):
			return "(%d blows)" % blows.size()
	return "(%d × %s)" % [blows.size(), DeepUi.number(int(blows[0]))]

static func badge(entry: Dictionary) -> Array:
	## The one figure a lit socket wears: [text, color], or ["", _] for a gem whose work has no
	## number (its FIRES tag says enough).
	for effect in entry.get("effects", []):
		if effect is Dictionary and str(effect.get("kind", "")) == "amplify" and float(effect.get("amount", 1.0)) > 1.0:
			return ["×%s" % _times(float(effect.amount)), DeepUi.ACCENT_HI]
	var parts: Array = outcome(entry)
	if parts.is_empty():
		return ["", DeepUi.PAPER]
	var first: Array = parts[0]
	## The plain total ("24"), even when it lands in several blows: the plate says how it
	## splits, "24 damage (3 × 8)" (owner, round 3 of F8, November 16, 2026).
	return [str(first[0]).split(" ")[0], first[1]]

static func birth_badge(tiers: Array, defs: Array) -> Array:
	## The figure a Birthstone wears while the hand is planned, like a gem's: the Resonance
	## the rail would bring it, times what the lit tier multiplies that by (its own three, the
	## crowns showing), times the blows it throws. "7×9" is Thousand Cuts' 7 Resonance thrown
	## nine times, off a 9 on the high die. With more than one tier lit, the one that lands
	## most. ["", _] when nothing with a number fires, or only a penalty does (a Bust).
	## `tiers` are the forecast's, each with the count the rules made of it; `defs` the
	## Birthstone's own, which say which tier is a penalty.
	var best: Array = ["", DeepUi.PAPER]
	var most: int = -1
	for index in range(tiers.size()):
		var tier: Dictionary = tiers[index] if tiers[index] is Dictionary else {}
		if not bool(tier.get("active", false)) or (index < defs.size() and bool(defs[index].get("penalty", false))):
			continue
		var count: Dictionary = tier.get("count", {})
		if not count.has("amount"):
			continue
		var factors: Array = []
		if count.has("res"):
			factors.append(int(count.res))
			if int(count.get("coef", 1)) != 1:
				factors.append(int(count.coef))
		else:
			factors.append(int(count.get("base", count.amount)))
		var repeat: int = maxi(1, int(count.get("repeat", 1)))
		if repeat > 1:
			factors.append(repeat)
		var lands: int = DeepRules.sat_mul(int(count.amount), repeat)
		if lands <= most:
			continue
		most = lands
		var kind: String = str(count.get("kind", "damage"))
		var tone: Color = DeepUi.EFFECT_KEYWORDS[kind].color if DeepUi.EFFECT_KEYWORDS.has(kind) else DeepUi.PAPER
		best = ["×".join(PackedStringArray(factors.map(func(f: int) -> String: return DeepUi.number(f)))), tone]
	return best

static func _this_hand(box: Control, hand: Array, dice: Array, entry: Dictionary, asks: Array = []) -> void:
	## The strip: the hand's dice as small faces, the ones this gem reads lit, and what lands.
	## `asks` is the gem's own trigger said in words: a fizzle for no more reason than that is
	## "Fizzles" alone, since the words are already on the plate.
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", DeepUi.flat(Color("1c2232"), Color(0, 0, 0, 0), 5, 6))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(strip)
	var row := DeepUi.hbox(strip, 6)
	var read: Array = entry.get("dice", []).map(func(d: Variant) -> String: return str(d))
	var active: bool = bool(entry.get("active", false))
	var by_id: Dictionary = {}
	for die in dice:
		by_id[str(die.get("id", ""))] = die
	## The hand's numbers at the text floor, every face at the size the widest one needs.
	var edge: float = 18.0
	for roll in hand:
		if not bool(roll.get("phantom", false)):
			edge = maxf(edge, DiceIcons.fit_edge(18.0, str(by_id.get(str(roll.get("die_id", "")), {}).get("shape", roll.get("shape", "D6"))),
				DiceIcons.face_text(int(roll.get("value", 0)), str(roll.get("kind", "plain")))))
	for roll in hand:
		if bool(roll.get("phantom", false)):
			continue
		var id: String = str(roll.get("die_id", ""))
		var lit: bool = active and read.has(id)
		var shape: String = str(by_id.get(id, {}).get("shape", roll.get("shape", "D6")))
		row.add_child(DiceIcons.readable_face(edge, int(roll.get("value", 0)), Color.WHITE if lit else DeepUi.LINE_HI, shape, lit,
			DiceIcons.face_text(int(roll.get("value", 0)), str(roll.get("kind", "plain")))))
	var words := DeepUi.vbox(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if active:
		var lands: Array = outcome(entry)
		var rtl := RichTextLabel.new()
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.set_text_size(rtl, 12)
		rtl.push_font(DeepUi.bold_font())
		rtl.push_color(Color("ffd77a"))
		rtl.add_text("Fires" + (" ×%d" % int(entry.get("fires", 1)) if int(entry.get("fires", 1)) > 1 else ""))
		rtl.pop()
		for i in range(lands.size()):
			rtl.push_color(DeepUi.MUTED)
			rtl.add_text(" · ")
			rtl.pop()
			rtl.push_color(Color(lands[i][1]))
			rtl.add_text(str(lands[i][0]))
			rtl.pop()
		rtl.pop_all()
		words.add_child(rtl)
	else:
		## Buried, clouded, short of Pyrite or health, a Double Down come up empty: those are
		## worth their words. The hand not meeting the trigger is not.
		var why: String = str(entry.get("reason", ""))
		DeepUi.wrap(words, "Fizzles" if why.is_empty() or asks.has(why) else "Fizzles: " + why, 12, DeepUi.MUTED)

# --- a Birthstone that grows all run -----------------------------------------------------------
##
## A Renown keeps Trophies for the run and a Bloodroot's Tap grows its wearer's max health for
## it; either (a stone with a head start) opens a deep start with what the mines it skipped
## would have grown. All of it is said on the stone's sheet and on its tip and nowhere else, as
## a growth gem's count is: no counter on the dock (the owner, November 12). `unit` is the
## delver down the mine, wearing the stone.

static func trophy_blow(unit: Dictionary) -> String:
	## The tier a Trophy sharpens ("Lance"), or "" when the unit's Birthstone takes none.
	for tier in unit.get("birthstone", {}).get("tiers", []):
		for effect in tier.get("effects", []):
			if effect is Dictionary and bool(effect.get("trophy", false)):
				return str(tier.get("name", ""))
	return ""

static func trophy_worth(unit: Dictionary) -> int:
	## What one Trophy adds to the blow it sharpens, read off the stone: the number beside the
	## `trophies` term in its amount ("plus 1 for every Trophy" is the term alone).
	for tier in unit.get("birthstone", {}).get("tiers", []):
		for effect in tier.get("effects", []):
			if effect is Dictionary and bool(effect.get("trophy", false)):
				var worth: int = _per_trophy(effect.get("amount", 0))
				if worth > 0:
					return worth
	return 1

static func _per_trophy(expr: Variant) -> int:
	if expr is Dictionary:
		if str(expr.get("term", "")) == "trophies":
			return 1
		var args: Array = expr.get("args", [])
		if str(expr.get("op", "")) == "*" and args.size() == 2:
			for index in [0, 1]:
				if args[index] is Dictionary and str(args[index].get("term", "")) == "trophies" and (args[1 - index] is int or args[1 - index] is float):
					return int(args[1 - index])
		for arg in args:
			var found: int = _per_trophy(arg)
			if found > 0:
				return found
	return 0

static func growth_tier(unit: Dictionary) -> String:
	## The tier that grows its wearer's max health for the rest of the run (a Bloodroot's
	## "Tap"), or "" when the unit's Birthstone has none. Health lent for one fight is not growth.
	for tier in unit.get("birthstone", {}).get("tiers", []):
		for effect in tier.get("effects", []):
			if effect is Dictionary and str(effect.get("kind", "")) == "max_hp" and not bool(effect.get("for_fight", false)):
				return str(tier.get("name", ""))
	return ""

static func birth_tally(unit: Dictionary) -> int:
	## The number the stone keeps for the run: a Renown's Trophies, the max health a Bloodroot
	## has grown (`DeepBattle.GROWN`). 0 for a stone that keeps none.
	if not trophy_blow(unit).is_empty():
		return DeepBattle.trophies(unit)
	if not growth_tier(unit).is_empty():
		return int(unit.get("run_counts", {}).get(DeepBattle.GROWN, 0))
	return 0

static func birth_count(unit: Dictionary) -> String:
	## What the stone has come to this run: "Trophies 14 · Lance deals Resonance + 14", or
	## "Grown +9 max health this run". "" for a stone that keeps no count.
	var kept: int = birth_tally(unit)
	var blow: String = trophy_blow(unit)
	if not blow.is_empty():
		if kept <= 0:
			return "No Trophies yet · a kill with %s takes one" % blow
		return "Trophies %s · %s deals Resonance + %s" % [DeepUi.number(kept), blow, DeepUi.number(kept * trophy_worth(unit))]
	var grows: String = growth_tier(unit)
	if not grows.is_empty():
		if kept <= 0:
			return "No max health grown yet · %s grows it" % grows
		return "Grown +%s max health this run" % DeepUi.number(kept)
	return ""

static func head_start_words(given: Dictionary) -> String:
	## What a head start gave (`DeepDescent.birthstone_head_start`): "12 Trophies", "+105 max health".
	var parts: Array = []
	if int(given.get("trophies", 0)) > 0:
		parts.append(DeepUi.plural(int(given.trophies), "Trophy", "Trophies"))
	if int(given.get("max_hp", 0)) > 0:
		parts.append("+%d max health" % int(given.max_hp))
	return " and ".join(parts)

static func birth_opens(stone_name: String, given: Dictionary) -> String:
	## Said before a deep start sets out and at its shaft head: "Renown opens with 12 Trophies."
	var words: String = head_start_words(given)
	return "" if words.is_empty() else "%s opens with %s." % [stone_name, words]

static func birth_opened(unit: Dictionary) -> String:
	## Said on the stone's sheet and tip for the rest of that run: "Opened with 12 Trophies from
	## the mines above". "" when the run started at the top, or the stone has no head start.
	var given: Variant = unit.get("head_start", {})
	var words: String = head_start_words(given) if given is Dictionary else ""
	return "" if words.is_empty() else "Opened with %s from the mines above" % words

static func birth_notes(box: Control, unit: Dictionary, size: int = 12) -> void:
	## Both lines on a tip or a sheet, under the stone's own words: the count lit, the head
	## start quiet. Nothing for a stone that keeps no count and opened with nothing.
	var count: String = birth_count(unit)
	if not count.is_empty():
		var row := DeepUi.stat(box, "crown" if not trophy_blow(unit).is_empty() else "heart", count, DeepUi.GOOD if birth_tally(unit) > 0 else DeepUi.MUTED, size)
		row.name = "BirthCount"
		## Wrapped under its mark on a narrow plate rather than widening it.
		var said: Label = row.get_node("Value")
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var opened: String = birth_opened(unit)
	if not opened.is_empty():
		DeepUi.wrap(box, opened, maxi(11, size - 1), DeepUi.DIM).name = "BirthOpened"

# --- dice --------------------------------------------------------------------------------------

static func die(item: Dictionary, roll: Dictionary = {}, opts: Dictionary = {}) -> Control:
	## A die in the tray: what it is, what it rolled, its faces with the one it landed on lit,
	## and whatever is cut into it. `opts.note` is a line about this turn (locked, lent, a
	## phantom's source).
	var box := plate(300.0)
	var tone: Color = DiceIcons.die_palette(item).body
	var landed: int = int(roll.get("face", -1)) if not roll.is_empty() else -1
	## Rolled, the head says the number it counts as ("d8 ROLLED 3"); the lit face below says
	## which face that is. A lit diamond in a row of eight was the only sign of it.
	var rolled: bool = landed >= 0 and roll.has("value")
	var top := head(box, DeepDice.describe(item), "rolled" if rolled else "%d faces" % item.get("faces", []).size(), tone.lightened(0.2))
	if rolled:
		var number := DeepUi.label(top, DiceIcons.face_text(int(roll.get("value", 0)), str(roll.get("kind", "plain"))), 15, Color.WHITE)
		number.add_theme_font_override("font", DeepUi.bold_font())
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation", 3)
	faces.add_theme_constant_override("v_separation", 3)
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(faces)
	var list: Array = item.get("faces", [])
	var shape: String = str(item.get("shape", "D6"))
	## One size for every face, the one the widest number needs.
	var edge: float = FACE_MARK
	for face in list:
		edge = maxf(edge, DiceIcons.fit_edge(FACE_MARK, shape, DiceIcons.face_text(int(face.get("value", 0)), str(face.get("kind", "plain")))))
	for index in range(list.size()):
		var face: Dictionary = list[index]
		var here: bool = index == landed
		faces.add_child(DiceIcons.readable_face(edge, int(face.get("value", 0)), Color.WHITE if here else tone, shape, here,
			DiceIcons.face_text(int(face.get("value", 0)), str(face.get("kind", "plain")))))
	var material: String = str(item.get("material", ""))
	var pattern: String = str(item.get("pattern", ""))
	var lines: Array = []
	if not material.is_empty():
		lines.append([DeepDice.material_name(material), str(DeepContent.material(material).get("text", ""))])
	if not pattern.is_empty():
		lines.append([DeepDice.pattern_name(pattern), str(DeepContent.pattern(pattern).get("text", ""))])
	for entry in DeepDice.etchings(item):
		lines.append([DeepDice.etching_name(str(entry.kind)), str(DeepContent.etching(str(entry.kind)).get("text", ""))])
	if not lines.is_empty():
		section(box, "Cut into it")
		for line in lines:
			var rtl := DeepUi.effect_text(box, "%s: %s" % [str(line[0]), str(line[1])], 12, DeepUi.PAPER)
			rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ghosts: Array = opts.get("phantoms", [])
	if not ghosts.is_empty():
		section(box, "%s behind it" % DeepUi.plural(ghosts.size(), "phantom"))
		var ghost_row := DeepUi.hbox(box, 6)
		ghost_faces(ghost_row, ghosts, str(item.get("shape", "D6")))
		## The words under the faces once they take the row's width (a few numbers with ×N
		## under them), beside them for one or two.
		var ghost_words := DeepUi.vbox(ghost_row if ghost_row.get_child_count() <= 2 else box, 0)
		ghost_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ghost_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.wrap(ghost_words, "Copies made by a Refract: each counts for every gem after the one that made it, then fades.", 11, DeepUi.MUTED)
	var note: String = str(opts.get("note", ""))
	if not note.is_empty():
		DeepUi.stat(box, str(opts.get("note_glyph", "spark")), note, Color(opts.get("note_tone", DeepUi.INFO)), 12)
	return box

## The most faces a plate lays out for a die's phantoms; past it the rest are one "+N".
const GHOST_FACES: int = 4

static func ghost_faces(parent: Control, ghosts: Array, shape: String) -> void:
	## A die's phantoms as their faces, one mark a number with "×N" under a run of the same:
	## a Refract on a Gemini can leave thousands behind one die, and a mark each made a plate
	## wider than the screen, which stood over the pointer and flickered (November 17, 2026).
	var counts: Dictionary = {}
	var order: Array = []
	for ghost in ghosts:
		var value: int = int(ghost.get("value", 0)) if ghost is Dictionary else 0
		if not counts.has(value):
			counts[value] = 0
			order.append(value)
		counts[value] = int(counts[value]) + 1
	var shown: int = mini(order.size(), GHOST_FACES if order.size() > GHOST_FACES + 1 else order.size())
	var rest: int = 0
	for index in range(order.size()):
		var value: int = int(order[index])
		if index >= shown:
			rest += int(counts[value])
			continue
		var cell := DeepUi.vbox(parent, 0)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(DiceIcons.readable_face(22, value, DeepUi.INFO, shape, true, str(value)))
		if int(counts[value]) > 1:
			DeepUi.label(cell, "×" + DeepUi.number(int(counts[value])), 11, DeepUi.INFO, HORIZONTAL_ALIGNMENT_CENTER)
	if rest > 0:
		var more := DeepUi.label(parent, "+" + DeepUi.number(rest), 12, DeepUi.INFO)
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func phantom(ghosts: Array, source: Dictionary) -> Control:
	## A Refract's phantoms behind the die they copy: each one, and what it is.
	var box := plate(300.0)
	head(box, "%s behind this die" % DeepUi.plural(ghosts.size(), "phantom"), "copies", DeepUi.INFO)
	var row := DeepUi.hbox(box, 6)
	ghost_faces(row, ghosts, str(source.get("shape", "D6")))
	DeepUi.wrap(box, "Copies of your %s, made by a Refract. Each counts for every gem after the one that made it this turn, then fades." % DeepDice.describe(source), 12, DeepUi.MUTED)
	return box

# --- chips and words ---------------------------------------------------------------------------

static func words(title: String, text: String, small: String = "", tone: Color = DeepUi.PAPER) -> Control:
	## A plate for a chip or a button: a title and a sentence.
	var box := plate(280.0)
	head(box, title, small, tone)
	DeepUi.effect_text(box, text, 12, DeepUi.PAPER)
	return box

# --- a delver's passive ----------------------------------------------------------------------------

static func passive(unit: Dictionary, battle: Dictionary = {}, mine: bool = true) -> Control:
	## The plate over the tag on a delver's slab (view/battle/passive_tag.gd): the passive's name,
	## what it does, and in a fight a gold line with what it is worth this moment.
	var what: Dictionary = unit.get("passive", {})
	if str(what.get("text", "")).is_empty():
		return null
	var who: String = str(DeepContent.character(str(unit.get("character", ""))).get("name", ""))
	var box := plate(280.0)
	head(box, str(what.get("name", "Passive")), "%s's passive" % who if not who.is_empty() else "Passive")
	DeepUi.effect_text(box, str(what.text), 12, DeepUi.PAPER)
	var now: String = passive_now(unit, battle, mine)
	if not now.is_empty():
		DeepUi.rule(box)
		DeepUi.effect_text(box, "Now: " + now, 12, DeepUi.ACCENT_HI)
	return box

static func passive_now(unit: Dictionary, battle: Dictionary, mine: bool = true) -> String:
	## What a passive is worth this moment, in a line ("" outside a fight, or with nothing to say).
	if battle.is_empty() or str(battle.get("phase", "")) == "over" or bool(unit.get("downed", false)):
		return ""
	match str(unit.get("passive", {}).get("kind", "")):
		"heal_resonance_per_unused_reroll":
			var left: int = int(unit.get("rerolls", 0))
			if left <= 0:
				return "no rerolls left, so no heal."
			return "%s left: heals %s Resonance." % [DeepUi.plural(left, "reroll"), ("your" if mine else "their") if left == 1 else "%d×" % left]
		"block_per_hit":
			var ring: int = int(unit.get("resonance", 0))
			return "%s block a hit at Resonance %s." % [DeepUi.number(maxi(1, ring / 2)), DeepUi.number(ring)]
		"extra_reroll":
			var extra: int = int(unit.passive.get("amount", 1))
			var most: int = maxi(int(unit.get("rerolls_max", 0)), int(unit.get("rerolls", 0)))
			return "%s this turn, %d of them from %s." % [DeepUi.plural(most, "reroll"), extra, str(unit.passive.get("name", "this"))] if most > extra else ""
		"heal_on_poison_tick":
			var sick: int = battle.get("enemies", []).filter(func(foe: Dictionary) -> bool:
				return int(foe.get("hp", 0)) > 0 and int(foe.get("statuses", {}).get("poison", 0)) > 0).size()
			return "no creature is poisoned." if sick == 0 else ("1 creature is poisoned." if sick == 1 else "%d creatures are poisoned." % sick)
		"free_flip":
			return "ready to use." if int(unit.get("flips", 0)) > 0 else "used. Back next turn."
		"all_or_nothing":
			var crowns: int = unit.get("hand", []).filter(func(roll: Dictionary) -> bool: return DeepDice.crowned(roll)).size()
			return "%s in this hand." % (DeepUi.plural(crowns, "crown") if crowns > 0 else "no crowns")
	return ""

# --- grade ---------------------------------------------------------------------------------------

static func grade(stone: Dictionary, footer_words: String = "") -> Control:
	## Where a stone's grade comes from, a row for each part out of what it can give
	## (DeepStone.grade_breakdown): carat 45, cut 20, clarity 20, inclusions 15, rarity 8.
	## It is what explains a heavy Perfect Clear stone grading under a lighter Included one.
	var graded: Dictionary = DeepStone.grade(stone)
	var parts: Dictionary = graded.get("breakdown", {})
	var tone: Color = DeepUi.tier_color(str(graded.tier))
	var box := plate(310.0)
	head(box, "Grade %d of 100" % int(graded.score), "%s · %s" % [DeepUi.skill_name(stone), str(graded.name)], tone)
	DeepUi.label(box, "Where its points come from", 12, DeepUi.MUTED)
	var clear: bool = int(stone.get("clarity", DeepContent.clear_index())) == DeepContent.clear_index()
	## A stone fired Flawless counts what the heat took (DeepStone.counted_inclusions, K7).
	var held: int = DeepStone.counted_inclusions(stone).size()
	var rarity: String = str(DeepStone.skill_of(stone).get("rarity", "COMMON"))
	var rows: Array = [
		["Carat", "%d ct" % int(stone.get("carat", 1)), float(parts.get("carat_pts", 0.0)), 45.0, DeepUi.MUTED],
		["Cut", DeepContent.cut_name(int(stone.get("cut", 0))), float(parts.get("cut_pts", 0.0)), 20.0, DeepUi.MUTED],
		["Clarity", DeepContent.clarity_name(int(stone.get("clarity", 0))), float(parts.get("clarity_pts", 0.0)), 20.0, DeepUi.BAD if clear else DeepUi.MUTED],
		["Inclusions", "Flawless" if DeepStone.is_flawless(stone) else ("none" if held == 0 else str(held)), float(parts.get("inclusion_pts", 0.0)), 15.0, DeepUi.MUTED],
		["Rarity", rarity.capitalize(), float(parts.get("skill_pts", 0.0)), 8.0, DeepUi.MUTED]]
	for row in rows:
		var line := DeepUi.hbox(box, 8)
		var part := DeepUi.label(line, str(row[0]), 13, DeepUi.PAPER)
		part.custom_minimum_size.x = 76
		var value := DeepUi.label(line, str(row[1]), 12, row[4])
		value.custom_minimum_size.x = 64
		var points: int = int(round(float(row[2])))
		var meter := DeepUi.bar(line, 5.0, Color("ffc247"), Color(DeepUi.LINE, 0.7))
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meter.set_values(clampf(float(row[2]) / float(row[3]), 0.0, 1.0))
		var said := DeepUi.label(line, "%d of %d" % [mini(points, int(row[3])), int(row[3])], 12, Color.WHITE if points > 0 else DeepUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		said.custom_minimum_size.x = 56
		if points > 0:
			said.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.rule(box, DeepUi.LEDGER_LINE)
	DeepUi.wrap(box, "Clarity scores how far it sits from Clear, either way. Clear itself scores 0.", 11, DeepUi.MUTED)
	if not footer_words.is_empty():
		footer(box, footer_words)
	return box

# --- the Facet look, drawn by hand ---------------------------------------------------------------
##
## The kit's own plates (a StyleBoxFlat) lean a little and stop there. The sheets that open over
## the game want more of the Facet look than a style box draws: a color field across a sheet's
## head, a bar in more than one color along a card's top, a paper sliver off a slanted edge, a
## slab that slides inside a hit area that stays put. `Back` draws all of that behind any
## control, from that control's own size.

## How far a plate's top is set right of its foot, as a share of its height: a sheet or a card,
## and a slab that is pressed. A card leans by a fixed few pixels instead (`CARD_LEAN`), less
## than the room kept before its name, so the name on the field clears the slanted edge however
## tall the card grows (leaning by a share of its height, a tall card's edge ran over the name).
const SLOPE_PLATE: float = 0.05
const CARD_LEAN: float = 10.0
const SLOPE_SLAB: float = 0.23
## The wheel a Rainbow socket's bar runs through.
const WHEEL: Array = [Color("ff8f8f"), Color("ffd76a"), Color("a4f5c6"), Color("a6ccff"), Color("d6bcff")]

static func mine_tone(mine_key: String) -> Color:
	## A mine's own tint as a Facet color field wears it: the color its rock is tinted with,
	## lifted to a flat, bright block, the way the run's strip lifts it (descent_screen.gd
	## `_mine_tone`). The Quarry's is gold.
	var raw := Color(str(DeepContent.mine(mine_key).get("palette", "c9a26b")))
	return Color.from_hsv(raw.h, clampf(raw.s * 1.45, 0.0, 0.76), maxf(raw.v, 0.89))

static func socket_bar(socket: String) -> Array:
	## The colors of the bar on a socket's card: its own, a two-tone's two, or the whole wheel.
	if DeepContent.is_rainbow(socket):
		return WHEEL
	var out: Array = []
	for key in DeepContent.socket_colors(socket):
		out.append(DeepUi.color(str(key)))
	return out if not out.is_empty() else [DeepUi.LINE_HI]

class Back extends Node2D:
	## A leaning plate drawn behind the control it is given to (`Plates.back`): everything else
	## the control holds stands on it. Its shape follows the control's size.
	var fill: Color = DeepUi.INK
	## How far the top is set right of the foot, as a share of the height; or, where `lean_px`
	## is not negative, by that many pixels whatever the height (a card whose words must clear
	## its slanted edge at the top, however tall it grows).
	var slope: float = 0.05
	var lean_px: float = -1.0
	## A color field `band` pixels tall across the head, in `tone`.
	var band: float = 0.0
	var tone: Color = DeepUi.ACCENT
	## The bar along the top edge: one color, a pair side by side, or more run together.
	var bar: Array = []
	var bar_width: float = 5.0
	## A leaning bar down the left edge.
	var side: Color = Color(0, 0, 0, 0)
	var side_width: float = 6.0
	## An outline just inside the edge (the one picked, the keyboard's focus).
	var edge: Color = Color(0, 0, 0, 0)
	var edge_width: float = 3.0
	## A paper sliver standing off the left edge, this wide.
	var sliver: float = 0.0
	## A hard shadow: the plate again, set off by this much.
	var shadow: Vector2 = Vector2.ZERO
	var shadow_tone: Color = Color(DeepUi.LEDGER_SHADOW, 0.8)
	## Pale halftone dots over the whole plate (a tray), this strong.
	var dots: float = 0.0
	## Slid sideways inside the control, and kept narrower than it by `room` so it has
	## somewhere to slide to (a menu's slab under the pointer).
	var slide: float = 0.0
	var room: float = 0.0
	## Kept clear at each side of the control, for a plate drawn inside its control's edges.
	var inset: Vector2 = Vector2.ZERO

	static var _pale_dots: ImageTexture = null

	static func pale_dots() -> ImageTexture:
		## The kit's halftone again in paper, for a dark tray: one faint dot in a 16 pixel square.
		if _pale_dots == null:
			var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
			image.fill(Color(DeepUi.PAPER, 0.0))
			for y in 16:
				for x in 16:
					var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(8, 8))
					image.set_pixel(x, y, Color(DeepUi.PAPER, clampf(2.4 - d, 0.0, 1.0)))
			_pale_dots = ImageTexture.create_from_image(image)
		return _pale_dots

	func _init() -> void:
		show_behind_parent = true
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		var host := get_parent() as Control
		if host != null and not host.resized.is_connected(queue_redraw):
			host.resized.connect(queue_redraw)

	func put(values: Dictionary) -> Back:
		## Sets several of its properties at once and draws again.
		for key in values:
			set(str(key), values[key])
		queue_redraw()
		return self

	func outline() -> PackedVector2Array:
		var host := get_parent() as Control
		if host == null:
			return PackedVector2Array()
		var w: float = host.size.x - room - inset.x * 2.0
		var h: float = host.size.y - inset.y * 2.0
		var lean: float = lean_px if lean_px >= 0.0 else h * slope
		var o := Vector2(slide + inset.x, inset.y)
		return PackedVector2Array([o + Vector2(lean, 0), o + Vector2(w, 0), o + Vector2(w - lean, h), o + Vector2(0, h)])

	func _cut(points: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
		## The part of the plate between two heights, its ends following the plate's lean.
		var h: float = maxf(points[3].y - points[0].y, 1.0)
		var a: float = clampf(from / h, 0.0, 1.0)
		var b: float = clampf(to / h, 0.0, 1.0)
		return PackedVector2Array([points[0].lerp(points[3], a), points[1].lerp(points[2], a), points[1].lerp(points[2], b), points[0].lerp(points[3], b)])

	func _draw() -> void:
		var points := outline()
		if points.size() < 4 or points[1].x - points[3].x < 2.0 or points[3].y - points[0].y < 2.0:
			return
		var h: float = points[3].y - points[0].y
		if shadow != Vector2.ZERO:
			var cast := PackedVector2Array()
			for point in points:
				cast.append(point + shadow)
			draw_colored_polygon(cast, shadow_tone)
		if sliver > 0.0:
			var gap: float = sliver + 2.0
			draw_colored_polygon(PackedVector2Array([points[0] - Vector2(gap + sliver, 0), points[0] - Vector2(gap, 0), points[3] - Vector2(gap, 0), points[3] - Vector2(gap + sliver, 0)]), DeepUi.PAPER)
		if fill.a > 0.0:
			draw_colored_polygon(points, fill)
			## A soft line over the slanted edges, which a bare polygon leaves stepped.
			var closed := PackedVector2Array(points)
			closed.append(points[0])
			draw_polyline(closed, fill, 1.0, true)
		if dots > 0.0:
			var uvs := PackedVector2Array()
			for point in points:
				uvs.append(point / 16.0)
			var faint := Color(1, 1, 1, dots)
			draw_polygon(points, PackedColorArray([faint, faint, faint, faint]), uvs, pale_dots())
		if band > 0.0:
			var head := _cut(points, 0.0, band)
			var shades: Array = DeepUi.tones(tone)
			draw_polygon(head, PackedColorArray([shades[0], shades[1], shades[2], shades[1]]))
			var head_uvs := PackedVector2Array()
			for point in head:
				head_uvs.append(point / 16.0)
			draw_polygon(head, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), head_uvs, DeepUi.halftone())
		if not bar.is_empty():
			var strip := _cut(points, 0.0, bar_width)
			if bar.size() == 1:
				draw_colored_polygon(strip, bar[0])
			elif bar.size() == 2:
				## A two-tone socket: its two colors side by side, cut on the plate's own lean.
				var top_mid: Vector2 = strip[0].lerp(strip[1], 0.5)
				var foot_mid: Vector2 = strip[3].lerp(strip[2], 0.5)
				draw_colored_polygon(PackedVector2Array([strip[0], top_mid, foot_mid, strip[3]]), bar[0])
				draw_colored_polygon(PackedVector2Array([top_mid, strip[1], strip[2], foot_mid]), bar[1])
			else:
				var last: int = bar.size() - 1
				for index in range(last):
					var a: float = float(index) / float(last)
					var b: float = float(index + 1) / float(last)
					draw_polygon(PackedVector2Array([strip[0].lerp(strip[1], a), strip[0].lerp(strip[1], b), strip[3].lerp(strip[2], b), strip[3].lerp(strip[2], a)]),
						PackedColorArray([bar[index], bar[index + 1], bar[index + 1], bar[index]]))
		if side.a > 0.0:
			draw_colored_polygon(PackedVector2Array([points[0], points[0] + Vector2(side_width, 0), points[3] + Vector2(side_width, 0), points[3]]), side)
		if edge.a > 0.0:
			## Drawn inside the plate, so a picked card is no bigger than the one beside it.
			var half: float = edge_width * 0.5
			var lean: float = points[0].x - points[3].x
			var ring := PackedVector2Array([points[0] + Vector2(half + lean * half / h, half), points[1] + Vector2(-half, half),
				points[2] + Vector2(-half - lean * half / h, -half), points[3] + Vector2(half, -half)])
			ring.append(ring[0])
			draw_polyline(ring, edge, edge_width, true)

static func back(control: Control, values: Dictionary = {}) -> Back:
	## Gives a control a hand-drawn Facet plate to stand on (see `Back`): the control's own style
	## box should be empty, or its fill will cover it.
	var under := Back.new()
	under.name = "Back"
	control.add_child(under)
	control.move_child(under, 0)
	return under.put(values)

static func card(parent: Node, tone: Color, pad: int = 12, fill: Color = DeepUi.SLATE, slope: float = DeepUi.LEAN_PLATE) -> PanelContainer:
	## A card in the Facet look: a leaning slate plate whose head is a field of `tone`, the color
	## of whatever the card is about, with that thing's name written on it (`card_name`). Its
	## metas: `head`, the row on the field; `body`, the column under it; `back`, the plate.
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", bare())
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	var under := back(box, {"fill": fill, "slope": slope, "lean_px": CARD_LEAN, "tone": tone, "band": 1.0})
	var frame := DeepUi.vbox(box, 0)
	var top := MarginContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("margin_left", maxi(pad + 4, int(CARD_LEAN) + 6))
	top.add_theme_constant_override("margin_right", pad)
	top.add_theme_constant_override("margin_top", maxi(4, pad / 2 - 1))
	top.add_theme_constant_override("margin_bottom", maxi(4, pad / 2 - 1))
	frame.add_child(top)
	var head := DeepUi.hbox(top, 8)
	## The field is as tall as what is written on it, however its name wraps.
	top.resized.connect(func() -> void: under.put({"band": top.size.y}))
	var room := MarginContainer.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "bottom"]:
		room.add_theme_constant_override("margin_" + side, pad)
	room.add_theme_constant_override("margin_top", maxi(6, pad - 2))
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(room)
	var body := DeepUi.vbox(room, 8)
	box.set_meta("head", head)
	box.set_meta("body", body)
	box.set_meta("back", under)
	return box

static func card_name(card_box: Control, text: String, size: int = 18, wraps: bool = true) -> Label:
	## The name on a card's field (`card`): a Facet name in ink, or in paper where the field
	## is too dark for ink, over a hard shadow of the other.
	var under: Back = card_box.get_meta("back")
	var ink: Color = DeepUi.on_field(under.tone)
	var said := DeepUi.facet_name(card_box.get_meta("head"), text, size, ink, Color(DeepUi.PAPER if ink == DeepUi.INK else DeepUi.INK, 0.55))
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if wraps:
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return said

static func fit_name(parent: Node, text: String, size: int, color: Color, width: float, shade: Color = Color(0, 0, 0, 0), least: int = 13) -> Label:
	## A name in the display face, capitals, leaning, stepped down until it fits `width` (and
	## trimmed at `least`, where the face stops reading). With a `shade` it stands over a hard
	## shadow as a Facet name does; without one it is the bare leaning name a small card wears.
	var l := DeepUi.label(parent, text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	return name_fitted(l, size, width, shade, least)

static func name_fitted(l: Label, size: int, width: float, shade: Color = Color(0, 0, 0, 0), least: int = 13) -> Label:
	## Dresses a label that is already there as `fit_name` makes one.
	var said: String = l.text.to_upper()
	var asked: int = size
	while asked > least:
		var px: int = DeepUi.readable(asked) if DeepUi.phone else asked
		if DeepUi.title_font(px).get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 1.04 <= width:
			break
		asked -= 1
	DeepUi.set_text_size(l, asked)
	l.uppercase = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", DeepUi.title_font(DeepUi.readable(asked) if DeepUi.phone else asked))
	l.custom_minimum_size.x = width
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if shade.a > 0.0:
		DeepUi.name_look(l, asked, shade)
	elif not DeepUi.headless():
		l.material = DeepUi.lean_material()
	return l

class Meter extends Control:
	## A number as a leaning bar: ink behind, its color filled to its share, the figure on it.
	var share: float = 1.0
	var tone: Color = DeepUi.GOOD
	var back: Color = DeepUi.INK
	var text: String = ""
	var ink: Color = DeepUi.INK

	func _init(height: float = 20.0) -> void:
		custom_minimum_size = Vector2(60, height)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(new_share: float, new_text: String = "") -> void:
		share = clampf(new_share, 0.0, 1.0)
		text = new_text
		queue_redraw()

	func _draw() -> void:
		var lean: float = minf(size.y * 0.3, 8.0)
		draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y)]), back)
		var w: float = (size.x - lean) * share
		if w > 1.0:
			draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(lean + w, 0), Vector2(w, size.y), Vector2(0, size.y)]), tone)
		if not text.is_empty() and size.y >= 12.0:
			var font: Font = DeepUi.bold_font()
			var px: int = int(size.y * 0.72)
			var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var at := Vector2((size.x - wide) * 0.5, size.y * 0.5 + font.get_ascent(px) * 0.5 - font.get_descent(px) * 0.5)
			## Ink where the figure sits on the fill, paper where the bar under it is empty.
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink if share >= 0.5 else DeepUi.PAPER)

static func meter(parent: Node, share: float, text: String = "", tone: Color = DeepUi.GOOD, height: float = 20.0, back_tone: Color = DeepUi.INK) -> Meter:
	var m := Meter.new(height)
	m.tone = tone
	m.back = back_tone
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(m)
	m.put(share, text)
	return m

static func strip_tab(b: Button, active: bool, fill_on: Color = DeepUi.INK, ink_on: Color = DeepUi.PAPER, fill_off: Color = Color(DeepUi.INK, 0.6), ink_off: Color = DeepUi.PAPER) -> Button:
	## Dresses a kit tab as a leaning strip where the kit's own (the accent, or nothing) would
	## not read: on a color field, the open tab is ink and the rest ink seen through.
	var fill: Color = fill_on if active else fill_off
	var ink: Color = ink_on if active else ink_off
	var normal := DeepUi.button_style(fill, Color(0, 0, 0, 0), 10)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal if active else DeepUi.button_style(Color(fill_on, 0.85), Color(0, 0, 0, 0), 10))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, ink)
	return b

static func pan(tone: Color, pad: int = 14, fill: Color = DeepUi.SLATE, bar: int = 5) -> StyleBoxFlat:
	## A panel's plate in the Facet look: opaque slate, its ends leaning, and nothing of an
	## outline but a bar of `tone` along its top. (The kit's `card` keeps a colored line all the
	## way round; this is the mockups' panel.)
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = tone
	box.border_width_top = bar if tone.a > 0.0 else 0
	box.set_corner_radius_all(0)
	box.set_content_margin_all(pad)
	box.content_margin_top = pad + (bar if tone.a > 0.0 else 0)
	box.anti_aliasing = true
	return DeepUi.lean(box)

static func bare(pad_x: float = 0.0, pad_y: float = 0.0) -> StyleBoxEmpty:
	## An empty style box that only pads: what a panel standing on a `Back` wears.
	var box := StyleBoxEmpty.new()
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box
