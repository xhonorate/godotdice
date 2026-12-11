extends RefCounted
## The flat language of dice and patterns: die palettes, face-on silhouettes, the little
## face controls a requirement is drawn with, and the pictograph row for a trigger.
##
## `DeepPatterns.describe()` says what a trigger needs; this turns that into a mark, a
## label and, where it helps, a strip of example faces. Nothing here evaluates a hand.

const GemIcons = preload("res://view/gems/gem_icons.gd")

const NEED_TONE := Color("e6e9f0")
const MATCH_TONE := Color("ffcf7a")
const OTHER_TONE := Color("76b6ff")
const RUN_TONE := Color("6fe3b0")
const PLAIN_TONE := Color("d8dce6")
const LEAD_TONE := Color("8f9fb5")

## Every shape's body and edge color, and every material's. The 3D view reads both, so a
## solid and its icon never disagree. color is the one thing a material always changes:
## a plain die wears its size, and a die made of something wears what it is made of.
## Since the Poster dice (November 27, 2026) the solid wears these exactly, as true colors (a plain
## die's were read as linear before and came out a pastel of them), so the solid and its flat
## picture are one color; the d6's paper and the d8's teal are the mockup's.
const DIE_PALETTE := {
	"D2": ["e0bc70", "77603b"], "D3": ["91d0de", "38566f"],
	"D4": ["d9a05b", "6d4a20"], "D6": ["f2ead8", "7c7565"], "D8": ["7fd6cf", "235e5a"],
	"D10": ["6fa8ff", "27467f"], "D12": ["b98bff", "4a2f7a"], "D20": ["ff8672", "7a2b26"],
	"D16": ["db8bc4", "70355f"], "D24": ["efb471", "86542e"], "D30": ["82d39b", "326544"],
	"D40": ["78cce4", "305e78"], "D50": ["a4b8ef", "47577b"], "D60": ["d8a5ed", "6d437f"], "D100": ["f4d98c", "89703c"]}

## What a material looks like, if the pack does not say. The pack is read first.
const MATERIAL_PALETTE := {
	"ruby": ["c81f3c", "520613"], "sapphire": ["2a5fe0", "0c1f63"], "emerald": ["16a056", "05452a"],
	"amethyst": ["8044d0", "2f1063"], "citrine": ["b8780f", "4e2a03"], "diamond": ["b9d2ef", "6d8bb6"],
	"opal": ["ece9f4", "6f6a9a"], "glass": ["a6e2ec", "4f8e9e"], "crystal": ["e2d8ff", "7a68b5"],
	"iron": ["9aa7b8", "3c4656"], "cloud": ["d3ddef", "a3b2d6"], "copper": ["c8693a", "6b2c12"], "granite": ["6b665f", "302c29"],
	"blood": ["961a2a", "3a0409"]}

## What a special face is tinted toward on the solid, and the mark drawn on it.
const FACE_KINDS := {
	"wild": {"tint": "ffffff", "text": "★"}, "exploding": {"tint": "ff7a3c", "text": "!"},
	"shiny": {"tint": "ffe9a8", "text": "✦"}, "golden": {"tint": "e6c65a", "text": "¤"},
	"tally": {"tint": "9ce0b0", "text": "↑"}, "sticky": {"tint": "c8b08a", "text": "▣"},
	"twin": {"tint": "b98bff", "text": "‖"}, "doubled": {"tint": "ff9dd2", "text": "²"},
	"locked": {"tint": "6f7c92", "text": "⌂"}, "blank": {"tint": "3a4150", "text": ""}}

## The face-on silhouette of each solid, in unit space, with where its numeral sits.
const SILHOUETTES := {
	"D3": {"points": [Vector2(0.50, 0.02), Vector2(0.83, 0.24), Vector2(0.83, 0.76), Vector2(0.50, 0.98), Vector2(0.17, 0.76), Vector2(0.17, 0.24)], "font": 0.50, "middle": 0.50},
	"D4": {"points": [Vector2(0.50, 0.04), Vector2(0.97, 0.92), Vector2(0.03, 0.92)], "font": 0.40, "middle": 0.64},
	"D6": {"points": [Vector2(0.07, 0.07), Vector2(0.93, 0.07), Vector2(0.93, 0.93), Vector2(0.07, 0.93)], "font": 0.58, "middle": 0.50},
	"D8": {"points": [Vector2(0.50, 0.02), Vector2(0.97, 0.50), Vector2(0.50, 0.98), Vector2(0.03, 0.50)], "font": 0.46, "middle": 0.52},
	"D10": {"points": [Vector2(0.50, 0.02), Vector2(0.96, 0.36), Vector2(0.50, 0.98), Vector2(0.04, 0.36)], "font": 0.44, "middle": 0.48},
	"D12": {"points": [Vector2(0.50, 0.02), Vector2(0.97, 0.36), Vector2(0.79, 0.95), Vector2(0.21, 0.95), Vector2(0.03, 0.36)], "font": 0.48, "middle": 0.56},
	"D16": {"points": [Vector2(0.50, 0.02), Vector2(0.98, 0.43), Vector2(0.50, 0.98), Vector2(0.02, 0.43)], "font": 0.44, "middle": 0.50},
	"D24": {"points": [Vector2(0.50, 0.02), Vector2(0.96, 0.32), Vector2(0.83, 0.88), Vector2(0.25, 0.97), Vector2(0.04, 0.40)], "font": 0.48, "middle": 0.53},
	"D30": {"points": [Vector2(0.50, 0.02), Vector2(0.97, 0.50), Vector2(0.50, 0.98), Vector2(0.03, 0.50)], "font": 0.46, "middle": 0.52},
	"D20": {"points": [Vector2(0.50, 0.02), Vector2(0.95, 0.27), Vector2(0.95, 0.73), Vector2(0.50, 0.98), Vector2(0.05, 0.73), Vector2(0.05, 0.27)], "font": 0.50, "middle": 0.52}}

static func palette(key: String) -> Dictionary:
	var entry: Array = DIE_PALETTE.get(key.to_upper(), [])
	if entry.is_empty():
		return {"body": Color("d8dce6"), "edge": Color("545c6b")}
	return {"body": Color(str(entry[0])), "edge": Color(str(entry[1]))}

static func material_palette(material: String) -> Dictionary:
	## What the pack says a material looks like, or the shipped fallback.
	var def: Dictionary = DeepContent.material(material)
	var hue: String = str(def.get("hue", ""))
	var edge: String = str(def.get("edge", ""))
	if hue.is_valid_html_color() and edge.is_valid_html_color():
		return {"body": Color(hue), "edge": Color(edge)}
	var entry: Array = MATERIAL_PALETTE.get(material, [])
	if entry.is_empty():
		return {}
	return {"body": Color(str(entry[0])), "edge": Color(str(entry[1]))}

static func die_palette(die: Dictionary) -> Dictionary:
	## A die wears its material, or the color of its size when it is made of nothing in
	## particular. A roll carries both, so this reads a roll as happily as a die.
	var material: String = str(die.get("material", ""))
	if not material.is_empty():
		var made: Dictionary = material_palette(material)
		if not made.is_empty():
			return made
	return palette(str(die.get("shape", "D6")))

static func face_kind_tint(kind: String) -> Color:
	return Color(str(FACE_KINDS.get(kind, {}).get("tint", "ffffff")))

static func face_text(value: int, kind: String = "plain") -> String:
	## What a face shows: its number, and the mark of whatever is etched into it. Only a
	## blank face shows nothing at all, and only a wild shows its mark instead of a number.
	if kind == "blank":
		return ""
	if kind == "wild":
		return str(FACE_KINDS.wild.text)
	var mark: String = str(FACE_KINDS.get(kind, {}).get("text", ""))
	return str(value) + mark

static func silhouette(shape: String) -> Dictionary:
	var key := shape.to_upper()
	if key in ["D2", "D40", "D50", "D60", "D100"]:
		var points: Array = []
		var corners := 24 if key == "D2" else 10
		for i in corners:
			var angle := TAU * float(i) / corners - PI * 0.5
			points.append(Vector2(0.5, 0.5) + Vector2(cos(angle), sin(angle)) * 0.47)
		return {"shape": key, "points": points, "font": 0.50, "middle": 0.50}
	var outline: Dictionary = SILHOUETTES.get(key, SILHOUETTES["D6"])
	return {"shape": key if SILHOUETTES.has(key) else "D6", "points": outline.points, "font": outline.font, "middle": outline.middle}

static func face(edge: float, value: int, tone: Color, shape := "D6", filled := false, text: String = "") -> Face:
	return Face.new(edge, value, tone, silhouette(shape), filled, text)

static func readable_face(edge: float, value: int, tone: Color, shape := "D6", filled := false, text: String = "") -> Face:
	## A face whose number (or a die's size, "d4") is set no smaller than the text floor
	## (`DeepUi.min_text`), like every label: the face is drawn larger than `edge` when that is
	## what it takes to hold it inside its own outline. A d4's triangle grows the most.
	var drawn := Face.new(edge, value, tone, silhouette(shape), filled, text)
	drawn.readable = true
	var fitted: float = drawn.edge_to_hold(edge)
	drawn.custom_minimum_size = Vector2(fitted, fitted)
	return drawn

static func picker_face(edge: float, value: int, tone: Color, shape := "D6", filled := false, text: String = "") -> Face:
	## A face in a picker (the carver's), drawn at exactly `edge`, small as that may be (a
	## d30's at 19 px): its number is set at a share of the face's box rather than of its
	## outline, shrunk only while it would run out of the box, and drawn with a dark edge so it
	## reads where it crosses the outline. Two digits on a 19 px diamond are 11 px, where a
	## plain face's are 7.
	var drawn := Face.new(edge, value, tone, silhouette(shape), filled, text)
	drawn.picker = true
	return drawn

## What `fit_edge` worked out, by face, text and floor: a d100's plate asks a hundred times.
static var _fitted: Dictionary = {}

static func fit_edge(edge: float, shape: String, text: String) -> float:
	## How big a readable face of `shape` must be drawn to hold `text`, from `edge` up. A row
	## of faces sized to the largest of these keeps one size whatever each one shows.
	var key: String = "%s|%s|%d|%d" % [shape, text, int(edge), DeepUi.min_text()]
	if _fitted.has(key):
		return float(_fitted[key])
	var probe := Face.new(edge, 0, Color.WHITE, silhouette(shape), false, text)
	probe.readable = true
	var fitted: float = probe.edge_to_hold(edge)
	probe.free()
	_fitted[key] = fitted
	return fitted

class Face extends Control:
	## One die face drawn flat: the solid's own silhouette with its value on it.
	var value := 1
	var tone := Color("d8dce6")
	var shape := "D6"
	var text := ""
	## Kept to the text floor (`readable_face`): its number is never drawn under it.
	var readable := false
	## In a picker (`picker_face`): its number is sized to the face's box, not its outline.
	var picker := false
	## The smallest a picker's number is ever set.
	const PICKER_FLOOR: int = 8
	var _points: Array = []
	var _font_scale := 0.58
	var _middle := 0.5
	var _fill := Color("d8dce6")
	var _edge := Color("d8dce6")
	var _ink := Color("d8dce6")

	func _init(edge: float, face_value: int, face_tone: Color, outline: Dictionary, filled := false, label: String = "") -> void:
		value = face_value
		tone = face_tone
		text = label if not label.is_empty() else str(face_value)
		shape = str(outline.get("shape", "D6"))
		_points = outline.points
		_font_scale = float(outline.font)
		_middle = float(outline.middle)
		if filled:
			_fill = tone
			_edge = tone.darkened(0.45)
			## The solid's numeral ink (dice_style.gd NUMERAL_INK), so a flat face reads as the die.
			_ink = Color("0a0d18") if tone.get_luminance() > 0.45 else Color("f4f7fb")
		else:
			_fill = Color(tone, 0.18)
			_edge = Color(tone, 0.9)
			_ink = tone
		custom_minimum_size = Vector2(edge, edge)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var outline := PackedVector2Array()
		for point in _points:
			outline.append(Vector2(point) * size)
		draw_colored_polygon(outline, _fill)
		var loop := outline.duplicate()
		loop.append(outline[0])
		draw_polyline(loop, _edge, maxf(1.0, size.x * 0.055), true)
		if text.is_empty():
			return
		var font: Font = DeepUi.bold_font()
		var font_size := text_size(size.y)
		var squeeze: float = narrowed(font_size)
		var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var baseline := size.y * _middle + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		var at := Vector2((size.x - measured.x * squeeze) * 0.5, baseline)
		## A number longer than two characters (a d100's 100) is set as tall as two and narrowed
		## across to stand in their room, as the solid cuts it (dice_style.gd `numeral_squeeze`).
		draw_set_transform(at, 0.0, Vector2(squeeze, 1.0))
		if picker:
			## Sized to the box, the number may cross the outline: a dark edge keeps it whole.
			var rim: Color = Color(0.03, 0.04, 0.06, 0.92) if _ink.get_luminance() > 0.45 else Color(_fill, 0.9)
			draw_string_outline(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, rim)
		draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func narrowed(font_size: int) -> float:
		## How narrow its text is drawn across: 1, or for more than two characters (a picker's
		## aside) as narrow as it takes to stand in two digits' room at `font_size`.
		if picker or text.length() <= 2:
			return 1.0
		var font: Font = DeepUi.bold_font()
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var room: float = font.get_string_size("00", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		return minf(1.0, room / maxf(1.0, wide))

	func text_size(edge: float) -> int:
		## The size its text is drawn at on a face `edge` tall: a share of the face, less for a
		## longer number, and on a readable face never under the floor. A picker's face starts
		## from a number six tenths of the face (two digits as large as one) and steps
		## down a point at a time only while it is wider than the face's box less a pixel a
		## side, never under `PICKER_FLOOR`.
		if picker:
			var font: Font = DeepUi.bold_font()
			var want: int = maxi(PICKER_FLOOR, int(edge * 0.6))
			while want > PICKER_FLOOR and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x > edge - 2.0:
				want -= 1
			return want
		## Sized for two characters at most: a longer number is narrowed instead (`narrowed`), so a
		## d100's 100 stands as tall as its 60.
		var scale: float = _font_scale * minf(1.0, 1.4 / maxf(1.0, mini(text.length(), 2)))
		var drawn: int = maxi(7, int(edge * scale))
		return maxi(drawn, DeepUi.min_text()) if readable else drawn

	func holds(edge: float) -> bool:
		## Whether its text, at the size it is drawn on a face `edge` tall, stays inside the
		## outline: the outline must be as wide as the text at both its top and its foot.
		return holds_at(edge, text_size(edge))

	func holds_at(edge: float, font_size: int) -> bool:
		## `holds`, for text set at a given size.
		if text.is_empty():
			return true
		var font: Font = DeepUi.bold_font()
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * narrowed(font_size) + 1.0
		var foot: float = edge * _middle + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		## Digits and a "d" stand about this much of the size over the baseline.
		var top: float = foot - float(font_size) * 0.72
		return _across(top, edge) >= wide and _across(foot, edge) >= wide and top >= 0.0 and foot <= edge

	func edge_to_hold(edge: float) -> float:
		## The smallest edge from `edge` up (to twice it) whose outline holds its text.
		var at: float = edge
		while at < edge * 2.0 and not holds(at):
			at += 1.0
		return at

	func _across(y: float, edge: float) -> float:
		## How wide the outline is `y` down a face `edge` tall.
		var low: float = INF
		var high: float = -INF
		for i in range(_points.size()):
			var a: Vector2 = Vector2(_points[i]) * edge
			var b: Vector2 = Vector2(_points[(i + 1) % _points.size()]) * edge
			if is_equal_approx(a.y, b.y) or (a.y - y) * (b.y - y) > 0.0:
				continue
			var x: float = lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
			low = minf(low, x)
			high = maxf(high, x)
		return high - low if high > low else 0.0

# --- triggers as pictographs ------------------------------------------------------------

static func glyph_for(described: Dictionary) -> String:
	## The mark a described trigger is drawn with, from the glyphs `gem_icons.gd` knows.
	match str(described.get("mark", described.get("kind", ""))):
		"read_high": return "high"
		"read_low": return "low"
		"pair": return "pair"
		"two_pair": return "two_pairs"
		"triple": return "triple"
		"quad", "quint": return "quad"
		"full_house": return "full_house"
		"straight": return "straight%d" % clampi(int(described.get("need", 3)), 3, 5)
		"odd": return "odd"
		"even": return "even"
		## Equinox's: as many odd dice as even ones, drawn with its own half-day, half-night disc.
		"balanced": return "day_night"
		"distinct": return "distinct"
		"value": return _drawn("one_die", "face") if _reads_ones(described) else "face"
		"at_most", "below": return "low"
		"pyrite", "fizzles": return "coin"
		"at_least", "high_pct_at_least": return "peak"
		"total_pct_at_least": return "total_high"
		"total_pct_at_most": return "total_low"
		"held": return "lock"
		"rerolled": return "reroll"
		"resonance": return "resonance"
		"low_count": return "low"
		"crowns", "crowns_at_most": return "peak"
		"skip_straight": return "even"
		"distinct_dominant": return "distinct"
		## What the variant Birthstones read (November 2026): dice showing 6 or more, a total
		## under a number or inside a window, a scale, every die a Face, colors fired, a set.
		"high_count": return _drawn("high_die", "peak")
		"total_at_most": return "total_low"
		"total_window": return _drawn("total_window", "sum")
		"scale": return _drawn("scale5" if int(described.get("need", 3)) >= 5 else "scale3", "run")
		"all_faces": return "face"
		"colors": return _drawn("patch_solid", "gem")
		"set":
			var size: int = int(described.get("need", 2))
			return "quad" if size >= 4 else ("triple" if size == 3 else "pair")
	return "carat"

static func _drawn(glyph: String, fallback: String) -> String:
	## A mark by its name, or the nearest older one where the drawing is not there.
	return glyph if GemIcons.known(glyph) else fallback

static func _reads_ones(described: Dictionary) -> bool:
	## Whether a described `value` trigger asks for dice showing 1 and nothing else.
	var label: String = str(described.get("label", ""))
	return label == "1" or label.begins_with("1 ")

static func build(parent: Node, described: Dictionary, edge: float, tint: Color = NEED_TONE, tooltip: String = "") -> HBoxContainer:
	## The mark and its label as one hoverable row.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", maxi(2, int(edge * 0.2)))
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = tooltip if not tooltip.is_empty() else str(described.get("words", ""))
	parent.add_child(row)
	var mark: String = glyph_for(described)
	var glyph := GemIcons.glyph(row, mark, edge, tint, row.tooltip_text)
	glyph.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := str(described.get("label", ""))
	## A die drawn showing its 1 says the 1 itself: only how many is left to write.
	if mark == "one_die":
		label = label.trim_prefix("1").strip_edges()
	if not label.is_empty():
		var words := Label.new()
		words.text = label
		## Kept to the text floor like any label ("+2", "4+", "≤3" under a socket were 9 px).
		DeepUi.set_text_size(words, int(edge * 0.62))
		words.add_theme_color_override("font_color", tint)
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(words)
	return row

# --- a Birthstone whose tiers count more of one die -------------------------------------

## Tier kinds that only ask for more of one kind of die, and the die each is drawn with:
## matching dice for a set, a die on its top face for a crown. `ladder_mark` reads a whole
## trigger, since some only count when they ask for the right thing (a `value` of 1s).
const LADDER_DICE := {"pair": "die", "triple": "die", "quad": "die", "quint": "die", "set": "die", "crowns": "crown_die",
	"even": "even_die", "high_count": "high_die", "value": "one_die", "colors": "patch"}

static func ladder_mark(trigger: Dictionary) -> String:
	## The die a trigger counts, or "" when it counts none: matching dice, crowns, even dice
	## (Rampart), dice showing 6 or more (Renown), dice showing 1 (Ill Omen, Bloodroot's Tap),
	## colors that have fired (Patchwork, drawn as patches).
	var kind: String = str(trigger.get("kind", ""))
	var mark: String = str(LADDER_DICE.get(kind, ""))
	if mark.is_empty() or not GemIcons.known(mark):
		return ""
	if kind == "value":
		var wanted: Array = trigger.get("values", [])
		return mark if wanted.size() == 1 and int(wanted[0]) == 1 else ""
	return mark

static func ladder_die(tiers: Array) -> String:
	## The die a Birthstone's tiers climb with, or "" when they do not: two or more tiers
	## must count the same die, so they read as one row of five dice instead of marks that
	## run out of shapes. Where the tiers count two kinds (Bloodroot's sets and its 1s) the kind
	## with the most rungs is the ladder; any other tier (High Roller's Bust, Bloodroot's Tap)
	## keeps its own mark beside it.
	var rungs: Dictionary = {}
	var seen: Array = []
	for tier in tiers:
		var mark: String = ladder_mark(tier.get("trigger", {}))
		if mark.is_empty():
			continue
		if not rungs.has(mark):
			seen.append(mark)
		rungs[mark] = int(rungs.get(mark, 0)) + 1
	var die: String = ""
	for mark in seen:
		if int(rungs[mark]) >= 2 and (die.is_empty() or int(rungs[mark]) > int(rungs[die])):
			die = str(mark)
	return die

static func ladder_span(die: String) -> int:
	## How many marks a ladder is drawn with: five dice, or the six colors.
	return 6 if die == "patch" else 5

static func ladder_rung(tier: Dictionary, die: String) -> int:
	## How many of `die` this tier needs, or 0 when it is not a rung of that ladder.
	var trigger: Dictionary = tier.get("trigger", {})
	var kind: String = str(trigger.get("kind", ""))
	if die.is_empty() or ladder_mark(trigger) != die:
		return 0
	if DeepPatterns.SET_SIZES.has(kind):
		return int(DeepPatterns.SET_SIZES[kind])
	if kind == "set":
		return clampi(int(DeepPatterns.describe(trigger, 0).get("need", 2)), 2, 5)
	return clampi(int(DeepPatterns.describe(trigger, 0).get("need", 0)), 1, ladder_span(die))

static func ladder_lit(tier: Dictionary, die: String, entry: Dictionary) -> int:
	## How many of the ladder's marks a firing tier lights: every die it counted, never fewer
	## than it needs. A set that stops at a size (the Bandit's two of a kind) lights no more
	## than that, however many pairs paid; colors light what the rail has fired (`counted`).
	var rung: int = ladder_rung(tier, die)
	if rung <= 0:
		return 0
	var trigger: Dictionary = tier.get("trigger", {})
	var counted: int = entry.get("dice", []).size()
	match str(trigger.get("kind", "")):
		"colors":
			counted = int(entry.get("counted", 0))
		"set":
			var most: int = int(trigger.get("max", 0))
			counted = mini(counted, most) if most > 0 else counted
	return clampi(maxi(rung, counted), rung, ladder_span(die))

## Tier kinds that ask for more of one number (a longer run, a lower total), and the mark the
## row of their numbers is led by.
const LADDER_NUMBERS := {"straight": "straight5", "total_at_most": "total_low", "total_window": "total_window", "scale": "scale3"}

static func ladder_numbers(tiers: Array) -> String:
	## The trigger kind a Birthstone's tiers count a number with, or "" when they do not: two
	## or more tiers asking for more of one thing read as its mark and their numbers in a row
	## ("3 4 5", "16 12 9"), lit as the hand reaches each, instead of the same mark three times.
	var seen: Dictionary = {}
	for tier in tiers:
		var kind: String = str(tier.get("trigger", {}).get("kind", ""))
		if LADDER_NUMBERS.has(kind):
			seen[kind] = int(seen.get(kind, 0)) + 1
			if int(seen[kind]) >= 2:
				return kind
	return ""

static func ladder_number(tier: Dictionary, family: String) -> String:
	## What a tier of a numbers row is written as, or "" when it is not one of them.
	var trigger: Dictionary = tier.get("trigger", {})
	if family.is_empty() or str(trigger.get("kind", "")) != family:
		return ""
	var need: int = int(DeepPatterns.describe(trigger, 0).get("need", 0))
	if family == "total_window" and int(trigger.get("max", -1)) < 0:
		return "%d+" % need
	return str(need)

static func build_numbers(parent: Node, tiers: Array, family: String, lit: Array, edge: float, on: Color, off: Color, bad: Color) -> HBoxContainer:
	## A numbers row: the family's mark, then each tier's number, lit (`lit[index]`) as the
	## hand reaches it, a penalty's in `bad`.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", maxi(2, int(edge * 0.28)))
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	var any: bool = false
	for index in range(tiers.size()):
		any = any or (index < lit.size() and bool(lit[index]) and not ladder_number(tiers[index], family).is_empty())
	var mark: String = _drawn(str(LADDER_NUMBERS.get(family, "sum")), "sum")
	GemIcons.glyph(row, mark, edge, on if any else off)
	for index in range(tiers.size()):
		var said: String = ladder_number(tiers[index], family)
		if said.is_empty():
			continue
		var words := Label.new()
		words.text = said
		DeepUi.set_text_size(words, int(edge * 0.8))
		words.add_theme_font_override("font", DeepUi.bold_font())
		var active: bool = index < lit.size() and bool(lit[index])
		words.add_theme_color_override("font_color", (bad if bool(tiers[index].get("penalty", false)) else on) if active else off)
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		words.tooltip_text = "%s: %s" % [str(tiers[index].get("name", "")), str(tiers[index].get("text", ""))]
		row.add_child(words)
	return row

static func build_ladder(parent: Node, tiers: Array, die: String, lit: int, edge: float, on: Color, off: Color, notes: Array = [], dark_tip: String = "") -> HBoxContainer:
	## Five dice, the first `lit` of them solid: the dice the hand has that count, or the
	## number a tier needs. Each die names, on hover, the smallest tier that reaches it.
	## (Six patches for a ladder of colors.)
	##
	## `dark_tip` is what the dice that stayed dark have to say for themselves — a High
	## Roller's Bust, which is a tier about the crowns that are missing and so belongs on the
	## dice rather than on a mark of its own beside them. Pass `off` in red to show it biting.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	for count in range(1, ladder_span(die) + 1):
		var reached: int = -1
		for index in range(tiers.size()):
			var needs: int = ladder_rung(tiers[index], die)
			if needs >= count and (reached < 0 or needs < ladder_rung(tiers[reached], die)):
				reached = index
		var tooltip: String = ""
		if reached >= 0:
			tooltip = "%s: %s" % [str(tiers[reached].get("name", "")), str(tiers[reached].get("text", ""))]
			var note: String = str(notes[reached]) if reached < notes.size() else ""
			if not note.is_empty():
				tooltip += "\n" + note
		if count > lit and not dark_tip.is_empty():
			tooltip = dark_tip if tooltip.is_empty() else dark_tip + "\n" + tooltip
		GemIcons.glyph(row, die + "_solid" if count <= lit else die, edge, on if count <= lit else off, tooltip)
	return row

static func ladder_penalty(tiers: Array, die: String) -> int:
	## The tier a ladder speaks for without drawing a rung of its own: a penalty about the
	## dice that did not come (High Roller's Bust, which asks for no crown at all). Returns
	## its index, or -1. Such a tier is folded into the five dice instead of standing beside
	## them, so the row stays five dice wide and reads as one thing.
	for index in range(tiers.size()):
		if die.is_empty() or not bool(tiers[index].get("penalty", false)):
			continue
		if ladder_rung(tiers[index], die) > 0:
			continue
		if str(tiers[index].get("trigger", {}).get("kind", "")) == "crowns_at_most" and die == "crown_die":
			return index
	return -1

static func strip(described: Dictionary) -> Dictionary:
	## Example faces that would satisfy the trigger: [value, tone] pairs, with a lead symbol.
	var kind := str(described.get("kind", "always"))
	var need := int(described.get("need", 0))
	match kind:
		"pair": return _spec(_same(2, maxi(need, 4)), "", described.words)
		"two_pair": return _spec(_same(2, maxi(need, 2)) + _same(2, maxi(need + 3, 5), OTHER_TONE), "", described.words)
		"triple": return _spec(_same(3, maxi(need, 5)), "", described.words)
		"quad": return _spec(_same(4, maxi(need, 5)), "", described.words)
		"quint": return _spec(_same(5, maxi(need, 5)), "", described.words)
		"full_house": return _spec(_same(3, maxi(need, 5)) + _same(2, 2, OTHER_TONE), "", described.words)
		"straight": return _spec(_run(clampi(need, 1, 5)), "", described.words)
		"odd":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([1 + index * 2, RUN_TONE])
			return _spec(faces, "", described.words)
		"even":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([2 + index * 2, RUN_TONE])
			return _spec(faces, "", described.words)
		"balanced":
			return _spec([[1, RUN_TONE], [2, OTHER_TONE], [3, RUN_TONE], [4, OTHER_TONE]], "≈", described.words)
		"distinct":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([[3, 1, 6, 2, 5][index], PLAIN_TONE])
			return _spec(faces, "≠", described.words)
		"value":
			return _spec([[int(str(described.get("label", "7")).get_slice("/", 0).get_slice(" ", 0)), MATCH_TONE]], "", described.words)
		"at_most": return _spec([[need, MATCH_TONE]], "≤", described.words)
		"at_least": return _spec([[need, MATCH_TONE]], "≥", described.words)
		"total_pct_at_least": return _spec([], "Σ ≥ %d%%" % need, described.words)
		"total_pct_at_most": return _spec([], "Σ ≤ %d%%" % need, described.words)
		"high_pct_at_least": return _spec([], "▲ ≥ %d%%" % need, described.words)
		"held": return _spec([], "held ×%d" % need, described.words)
		"rerolled": return _spec([], "rerolled ×%d" % need, described.words)
		"low_count":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([[1, 2, 1, 3, 2][index], MATCH_TONE])
			return _spec(faces, "▼", described.words)
		"crowns":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([6, MATCH_TONE])
			return _spec(faces, "▲", described.words)
		"crowns_at_most": return _spec([], "no ▲", described.words)
		"skip_straight":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([2 + index * 2, RUN_TONE])
			return _spec(faces, "≠", described.words)
		"distinct_dominant":
			var faces: Array = []
			for index in range(clampi(need, 1, 5) - 1):
				faces.append([index + 1, PLAIN_TONE])
			faces.append([20, MATCH_TONE])
			return _spec(faces, "≠", described.words)
		"resonance": return _spec([], "resonance %d" % need, described.words)
		"high_count":
			var floor_value: int = int(str(described.get("label", "6")).get_slice("+", 0))
			return _spec(_same(clampi(need, 1, 5), maxi(1, floor_value)), "≥", described.words)
		"total_at_most": return _spec([], "Σ ≤ %d" % need, described.words)
		"total_window":
			var said: String = str(described.get("label", ""))
			return _spec([], "Σ %s" % (said.replace("=", "= ").replace("≥", "≥ ") if not said.is_empty() else str(need)), described.words)
		"scale":
			var faces: Array = []
			for index in range(clampi(need, 1, 5)):
				faces.append([[2, 3, 5, 7, 9][index], RUN_TONE])
			return _spec(faces, "▲", described.words)
		"all_faces": return _spec([], "every die ▲ or 1", described.words)
		"colors": return _spec([], "%d colors" % need, described.words)
		"set": return _spec(_same(clampi(need, 2, 5), 4), "", described.words)
	return _spec([], "EVERY HAND", described.words)

static func build_strip(parent: Node, spec: Dictionary, edge: float, tooltip: String = "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", maxi(2, int(edge * 0.16)))
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = tooltip if not tooltip.is_empty() else str(spec.get("note", ""))
	parent.add_child(row)
	var lead := str(spec.get("lead", ""))
	if not lead.is_empty():
		var label := Label.new()
		label.text = lead
		DeepUi.set_text_size(label, int(edge * 0.55))
		label.add_theme_color_override("font_color", LEAD_TONE)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
	for entry in spec.get("faces", []):
		row.add_child(readable_face(edge, int(entry[0]), Color(entry[1])))
	return row

static func _spec(faces: Array, lead: String, note: String) -> Dictionary:
	return {"faces": faces, "lead": lead, "note": note}

static func _same(count: int, value: int, tone: Color = MATCH_TONE) -> Array:
	var faces: Array = []
	for _i in range(count):
		faces.append([value, tone])
	return faces

static func _run(length: int) -> Array:
	var faces: Array = []
	for i in range(length):
		faces.append([i + 1, RUN_TONE])
	return faces
