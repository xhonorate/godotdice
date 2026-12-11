extends RefCounted
## The one way a stone is described anywhere: its picture, its name in its grade's color,
## its four C's as marks, the trigger it needs, what it does, and what is frozen inside it.
## A raw stone shows only what the eye can judge through its rock: a color and a size class.
##
## Pictures are photographs from the thumbnail service, not live 3D: a card costs a texture.
## Pass `live` for the one stone a page is about, and it turns in the light.

const GemView = preload("res://view/gems/gem_view.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Plates = preload("res://view/ui/plates.gd")

const INCLUSION_TONES := {"STAR": Color("ffcf5a"), "FRACTURE": Color("ff7a6b"), "FEATHER": Color("9fd8ff"), "LENS": Color("c58bff"), "PINPOINT": Color("76b6ff")}
const INCLUSION_GLYPHS := {"STAR": "star", "FRACTURE": "split_shield", "FEATHER": "spark", "LENS": "eye", "PINPOINT": "crosshair"}
## An inclusion with a chip of its own, apart from its class (November 16, 2026): the Void
## wears the Hollow's spiral in the Void's blue, not a Fracture's red split shield, so a Void
## gem reads as the different thing it is.
const INCLUSION_OWN_GLYPHS := {"VOID": "widening_spiral"}

static func inclusion_glyph(key: String) -> String:
	if INCLUSION_OWN_GLYPHS.has(key):
		return str(INCLUSION_OWN_GLYPHS[key])
	return str(INCLUSION_GLYPHS.get(str(DeepContent.inclusion(key).get("class", "PINPOINT")), "spark"))

static func inclusion_tone(key: String) -> Color:
	if key == "VOID":
		return DeepUi.VOID
	return INCLUSION_TONES.get(str(DeepContent.inclusion(key).get("class", "PINPOINT")), DeepUi.INFO)
## What the Hollow's mark on a gem means, wherever the gem is shown.
const VOIDED_WORDS := "The Hollow made it Void: it takes no socket, rides one instead, and fires right after that socket's gem. When the run ends it is an ordinary gem again."

static func picture(parent: Node, stone: Dictionary, size: float, live: bool = false) -> Control:
	## A stone's image: a photograph, or for `live` a view that sways in its light.
	if live:
		var view := GemView.new()
		view.custom_minimum_size = Vector2(size, size)
		view.set_drift(true)
		view.configure(stone)
		view.inspectable = true
		parent.add_child(view)
		return view
	var thumb := Thumbs.GemThumb.new(stone, size)
	thumb.tooltip_text = DeepUi.stone_name(stone) + "\nRight-click for details"
	parent.add_child(thumb)
	return thumb

static func grade_entries(stone: Dictionary) -> Array:
	## A stone's carat, Cut and Clarity as [glyph, figure, words, rungs reached, rungs]: the
	## grade a full name spells out ("Fine Pristine 14-carat"), put as marks. Carat is a number
	## (rungs 0); Cut and Clarity are rungs on their ladders, drawn as pips (see `Pips`).
	## Empty for a stone whose grade is not known or not its own to show.
	if not bool(stone.get("appraised", false)) or DeepStone.is_birthstone(stone):
		return []
	var cut: int = int(stone.get("cut", 0))
	var clarity: int = int(stone.get("clarity", 0))
	return [
		["carat", str(int(stone.get("carat", 1))), "%d carats" % int(stone.get("carat", 1)), 0, 0],
		["cut", str(cut + 1), "Cut: %s" % DeepContent.cut_name(cut), cut + 1, DeepContent.cuts().size()],
		["clarity", str(clarity + 1), "Clarity: %s" % DeepContent.clarity_name(clarity), clarity + 1, DeepContent.clarities().size()],
	]

static func grade_marks(parent: Node, stone: Dictionary, size: int = 12, _color: Color = DeepUi.PAPER) -> HBoxContainer:
	## The grade as a row of marks beside a name, where a picture is too small to carry them,
	## drawn the way the vault's tiles draw it (see `TileTags`): one look everywhere, in a run
	## and at home.
	var row := DeepUi.hbox(parent, maxi(6, size / 2))
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var entries: Array = grade_entries(stone)
	if entries.is_empty():
		return row
	var marks := GradeMarks.new(stone, size)
	marks.tooltip_text = "\n".join(entries.map(func(entry: Array) -> String: return str(entry[2])))
	row.add_child(marks)
	return row

class GradeMarks extends Control:
	## A stone's carat, Cut and Clarity in a line, as a vault tile wears them over its picture:
	## the carat on a dark plate, the Cut as five gold bars, the Clarity as violet dots for what
	## is frozen inside, a ring for Clear, or a sparkle for Pristine and Flawless.
	var stone: Dictionary
	var text_size: int = 12
	func _init(new_stone: Dictionary, size_px: int) -> void:
		stone = new_stone
		## On the phone the size is asked in points, as a label's is.
		text_size = maxi(9, (DeepUi.readable(size_px) if DeepUi.phone else size_px) - 1)
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2(_plate_width() + 6.0 + _cut_width() + 6.0 + _clarity_width(), float(text_size) + 5.0)
	func _pip() -> Vector2:
		return Vector2(maxf(4.0, float(text_size) * 0.45), 3.0)
	func _plate_width() -> float:
		return DeepUi.bold_font().get_string_size("%dct" % int(stone.get("carat", 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 8.0
	func _cut_width() -> float:
		return float(DeepContent.cuts().size()) * (_pip().x + 2.0) - 2.0
	func _clarity_width() -> float:
		var clarity: int = int(stone.get("clarity", DeepContent.clear_index()))
		var clear: int = DeepContent.clear_index()
		return float(clear - clarity) * 6.5 if clarity < clear else 11.0
	func _draw() -> void:
		var font: Font = DeepUi.bold_font()
		var mid: float = size.y * 0.5
		var words: String = "%dct" % int(stone.get("carat", 1))
		var plate := Rect2(Vector2(0, mid - (float(text_size) + 4.0) * 0.5), Vector2(_plate_width(), float(text_size) + 4.0))
		draw_colored_polygon(TileTags.leaning(plate), DeepUi.INK)
		draw_string(font, plate.position + Vector2(4, plate.size.y * 0.5 + float(text_size) * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, DeepUi.PAPER)
		var pip: Vector2 = _pip()
		var cut: int = int(stone.get("cut", 0))
		var x: float = plate.end.x + 6.0
		for index in range(DeepContent.cuts().size()):
			draw_rect(Rect2(Vector2(x + float(index) * (pip.x + 2.0), mid - pip.y * 0.5), pip), TileTags.CUT_TONE if index <= cut else Color(1, 1, 1, 0.16))
		x += _cut_width() + 6.0
		var clarity: int = int(stone.get("clarity", DeepContent.clear_index()))
		var clear: int = DeepContent.clear_index()
		if clarity < clear:
			for index in range(clear - clarity):
				draw_circle(Vector2(x + 2.5 + float(index) * 6.5, mid), 2.4, TileTags.INCLUDED)
		elif clarity == clear:
			draw_arc(Vector2(x + 3.0, mid), 2.6, 0, TAU, 12, Color(1, 1, 1, 0.45), 1.2, true)
		else:
			var flawless: bool = clarity >= DeepContent.clarities().size() - 1
			var spark: float = 5.5 if flawless else 4.0
			var heart := Vector2(x + spark, mid)
			var star := PackedVector2Array([heart + Vector2(0, -spark), heart + Vector2(spark * 0.28, -spark * 0.28), heart + Vector2(spark, 0), heart + Vector2(spark * 0.28, spark * 0.28),
				heart + Vector2(0, spark), heart + Vector2(-spark * 0.28, spark * 0.28), heart + Vector2(-spark, 0), heart + Vector2(-spark * 0.28, -spark * 0.28)])
			draw_colored_polygon(star, TileTags.SPARKLE if flawless else TileTags.SPARKLE.lerp(Color.WHITE, 0.4))

class Pips extends Control:
	## A rank on its ladder as a row of dots, the rungs reached filled and the rest hollow: what
	## a bare 1-based number said, read at a glance.
	var filled: int = 0
	var total: int = 5
	var dot: float = 4.0
	var tint: Color = DeepUi.PAPER
	func _init(reached: int, rungs: int, edge: float, color: Color) -> void:
		filled = reached
		total = maxi(1, rungs)
		dot = edge
		tint = color
		custom_minimum_size = Vector2(float(total) * dot + float(total - 1) * dot * 0.4, dot + 2.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var step: float = dot * 1.4
		for index in range(total):
			var centre := Vector2(dot * 0.5 + step * float(index), size.y * 0.5)
			if index < filled:
				draw_circle(centre, dot * 0.5, tint)
			else:
				draw_arc(centre, dot * 0.5 - 0.5, 0.0, TAU, 14, Color(tint, 0.6), 1.0, true)

static func marked_picture(parent: Node, stone: Dictionary, size: float, tooltip: String = "", interactive: bool = true) -> Control:
	## A photograph with its carat, Cut and Clarity laid over it the way a vault tile lays them
	## (`TileTags`): for cards too narrow to spell the grade out. The picture stays live and
	## right-clickable unless `interactive` is off, for a card that takes its own clicks.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(size, size)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## As wide as the picture, centred, in a card wider than it (a name under it): stretched to
	## the card's width, the picture stood at its left under a centred name and the Clarity mark
	## floated off at the card's right edge (the UI audit, December 9, 2026).
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(holder)
	var thumb := Thumbs.GemThumb.new(stone, size)
	if interactive:
		thumb.tooltip_text = (tooltip if not tooltip.is_empty() else DeepUi.stone_name(stone)) + "\nRight-click for details"
	else:
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(thumb)
	if grade_entries(stone).is_empty():
		return holder
	var tags := TileTags.new(stone, size)
	tags.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tags.z_index = 1
	holder.add_child(tags)
	return holder

static func build(parent: Node, stone: Dictionary, opts: Dictionary = {}) -> PanelContainer:
	var size: float = float(opts.get("size", 84))
	var appraised: bool = bool(stone.get("appraised", false)) or bool(opts.get("force_appraised", false))
	var grade: Dictionary = DeepStone.grade(stone)
	var color_key: String = DeepStone.color(stone)
	var hue: Color = DeepUi.color(color_key)
	## The Facet card: a leaning slate plate under a field of the stone's own color, its name
	## written on the field (a Geode's is its rock's). The grade keeps its own color on its pill.
	var field: Color = load("res://view/gems/geode.gd").theme_tone(stone.geode) if DeepStone.is_geode(stone) else hue
	var card := Plates.card(parent, field, 12)
	var head: HBoxContainer = card.get_meta("head")
	var body: VBoxContainer = card.get_meta("body")
	## `vertical` stands the picture over the words, for a stone shown large beside its rivals.
	var row: BoxContainer
	if bool(opts.get("vertical", false)):
		row = DeepUi.vbox(body, 12)
	else:
		row = DeepUi.hbox(body, 14)
	var shown: Dictionary = stone.duplicate(true)
	shown.appraised = appraised
	if bool(opts.get("picture", true)):
		var frame := DeepUi.center(row)
		frame.custom_minimum_size = Vector2(size, size)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		## `lamp`: a raw stone offered as a choice stands in a pool of lamplight in its own color,
		## as the appraisal lamp lights it. Its rock hides the color, and the color is what is
		## being chosen; it keeps its class's size, so a Tiny stone still looks tiny.
		var lit: bool = bool(opts.get("lamp", false)) and not appraised and not DeepStone.is_geode(stone)
		if lit:
			var pool := Control.new()
			pool.custom_minimum_size = Vector2(size, size)
			pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(pool)
			DeepUi.glow(pool, hue, 0.55, 1.45)
		var shot: Control = picture(frame, shown, size, bool(opts.get("live", false)))
		if lit:
			var wash: Color = Color.WHITE.lerp(hue.lightened(0.3), 0.5)
			shot.modulate = Color(wash.r * 1.3, wash.g * 1.3, wash.b * 1.3, 1.0)
			## And the lamp on the rock itself, so a dark lump of blue rock still reads blue.
			var light := Control.new()
			light.custom_minimum_size = Vector2(size, size)
			light.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(light)
			DeepUi.glow(light, hue.lightened(0.2), 0.3, 0.7)
	var text := DeepUi.vbox(row, 5)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var min_width: float = float(opts.get("text_width", 0.0))
	if min_width > 0.0:
		text.custom_minimum_size.x = min_width
	if DeepStone.is_geode(stone):
		## Sealed: not even its size is said. Where its stone comes from is all that is known.
		Plates.card_name(card, DeepStone.raw_name(stone), 18)
		DeepUi.wrap(text, str(load("res://view/gems/geode.gd").geode_line(stone.geode)), 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 300)
		DeepUi.stat(text, "lock", "Sealed · only the workshop can crack it", DeepUi.MUTED, 12, "Carry it up and crack it open at the workshop to see the stone inside.")
		return card
	if not appraised:
		## Its name already says its size ("Tiny green stone"), so the line under it does not
		## say it again: what the class means in carats is on the name.
		var raw_title := Plates.card_name(card, DeepStone.raw_name(stone), 18)
		raw_title.tooltip_text = size_hint(stone)
		raw_title.mouse_filter = Control.MOUSE_FILTER_PASS
		var facts := DeepUi.hbox(text, 12)
		_color_chip(facts, color_key)
		DeepUi.stat(facts, "question", "skill unknown", DeepUi.MUTED, 12, "Appraise it to learn what it does.")
		## Whether anything is frozen inside is the loupe's to say, unless something has
		## already shown it.
		if bool(stone.get("inclusions_revealed", false)) and not stone.get("inclusions", []).is_empty():
			var names := DeepUi.hbox(text, 6)
			for key in stone.inclusions:
				_inclusion_chip(names, str(key))
		return card
	var skill: Dictionary = DeepStone.skill_of(stone)
	Plates.card_name(card, DeepStone.name(stone), 18)
	_grade_badge(head, grade)
	## Its carat, Cut and Clarity on one leaning strip of ink, its color beside it.
	var marks := DeepUi.hbox(text, 8)
	var grades := _strip(marks)
	var held := DeepUi.hbox(grades, 9)
	DeepUi.stat(held, "carat", "%d ct" % int(stone.get("carat", 1)), DeepUi.PAPER, 13, GemIcons.hint("carat"))
	staked_mark(held, stone, "carat")
	DeepUi.stat(held, "cut", DeepContent.cut_name(int(stone.get("cut", 0))), DeepUi.PAPER, 13, GemIcons.hint("cut"))
	staked_mark(held, stone, "cut")
	DeepUi.stat(held, "clarity", DeepContent.clarity_name(int(stone.get("clarity", 3))), DeepUi.PAPER, 13, GemIcons.hint("clarity"))
	staked_mark(held, stone, "clarity")
	_color_chip(marks, color_key, stone)
	var needs := DeepUi.hbox(text, 10)
	var effective: Dictionary = DeepStone.effective(stone, opts.get("context", {}))
	var trigger: Dictionary = skill.get("trigger", {"kind": "always"})
	var described: Dictionary = DeepPatterns.describe(trigger, int(effective.cut_step))
	var need_box := _strip(needs, 6)
	DiceIcons.build(need_box, described, 18, DeepUi.PAPER)
	DeepUi.effect_text(needs, DeepStone.text(stone, opts.get("context", {})), 13, DeepUi.PAPER, true)
	carat_lines(text, stone, opts.get("context", {}))
	if bool(effective.flawless) and skill.get("flawless", null) is Dictionary:
		var flawless := DeepUi.hbox(text, 6)
		DeepUi.icon(flawless, "star", 14, DeepUi.tier_color("PEERLESS"))
		DeepUi.effect_text(flawless, "Flawless: " + DeepStone.flawless_text(stone, opts.get("context", {})), 12, DeepUi.tier_color("PEERLESS")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var carrying: Dictionary = opts.get("context", {}).get("fingerprint", {})
	for key in stone.get("inclusions", []):
		var inclusion: Dictionary = DeepContent.inclusion(str(key))
		var line := DeepUi.hbox(text, 8)
		_inclusion_chip(line, str(key))
		## A Fingerprint on a rail says what it is carrying, and is dimmed when it carries nothing.
		var idle: bool = str(key) == "FINGERPRINT" and not carrying.is_empty() and str(carrying.get("inclusion", "")).is_empty()
		var words: String = DeepStone.fingerprint_line(carrying) if str(key) == "FINGERPRINT" and not carrying.is_empty() else str(inclusion.get("text", ""))
		DeepUi.wrap(line, words, 12, DeepUi.DIM if idle else DeepUi.MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if idle:
			line.modulate.a = 0.6
	var footer := DeepUi.hbox(text, 14)
	if bool(opts.get("provenance", false)) and not stone.get("provenance", {}).is_empty():
		var where: Dictionary = stone.provenance
		var parts: Array = []
		if where.has("mine") and not str(where.mine).is_empty():
			parts.append(str(DeepContent.mine(str(where.mine)).get("name", where.mine)))
		## A Geode or a contract rolls its stone at a depth's luck, not on a floor anyone stood on.
		if str(where.get("source", "")) == "geode":
			parts.append("from a Geode")
		elif str(where.get("source", "")) == "contract":
			parts.append("by contract")
		elif where.has("depth"):
			parts.append("depth %d" % int(where.depth))
		if int(where.get("hazard", 0)) > 0:
			parts.append("Hazard %d" % int(where.hazard))
		if where.has("date"):
			parts.append(str(where.date))
		if not parts.is_empty():
			DeepUi.stat(footer, "map", ", ".join(parts), DeepUi.DIM, 11, "Where it was found")
	if DeepStone.is_voided(stone):
		DeepUi.stat(footer, "widening_spiral", "Void · until the run ends", DeepUi.VOID, 12, VOIDED_WORDS)
	if bool(stone.get("temporary", false)):
		DeepUi.stat(footer, "hourglass", "Temporary · lent for this run only", DeepUi.INFO, 12, "Filled an empty socket at the shaft head. It cannot be sold, kept, or wished on, and it is gone when the run ends.")
	elif DeepStone.is_fragile(stone):
		DeepUi.stat(footer, "split_shield", "Fragile · cannot sell or keep", DeepUi.BAD, 12)
	elif opts.has("value"):
		DeepUi.stat(footer, "coin", "%d" % DeepStone.value(stone), DeepUi.ACCENT, 12, "Worth: what a buyer would pay, in gold")
	return card

static func _strip(parent: Node, pad: int = 7, fill: Color = DeepUi.INK) -> PanelContainer:
	## A leaning strip of ink for marks to sit on (a card's grades, the dice a gem asks for).
	var box := PanelContainer.new()
	## Square cut and leaning, the Poster way (no rounded corner; verify-a, November 30, 2026).
	var style := DeepUi.lean(DeepUi.flat(fill, Color(0, 0, 0, 0), 0, 0), DeepUi.LEAN_STRIP)
	style.content_margin_left = pad
	style.content_margin_right = pad
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(box)
	return box

static func tile_style(tone: Color, picked: bool = false) -> StyleBoxFlat:
	## A tile's plate: opaque slate, leaning, a foot in its grade's color and no outline; the
	## one picked stands on a lighter slate inside a bright edge.
	var style := StyleBoxFlat.new()
	style.bg_color = DeepUi.SLATE_HI if picked else DeepUi.SLATE
	style.border_color = DeepUi.ACCENT_HI if picked else tone
	style.set_border_width_all(3 if picked else 0)
	style.border_width_bottom = 3
	style.set_corner_radius_all(0)
	style.set_content_margin_all(8)
	style.anti_aliasing = true
	return DeepUi.lean(style)

static func tile(parent: Node, stone: Dictionary, size: float = 72.0, caption: bool = true, two_lines: bool = false) -> PanelContainer:
	## A stone as a square tile for grids: picture, short name, and a grade-colored foot.
	## `two_lines` lets a long name go on to a second line rather than be trimmed, with every
	## tile keeping room for two (the end of a run's haul).
	var appraised: bool = bool(stone.get("appraised", false))
	var grade: Dictionary = DeepStone.grade(stone)
	var tone: Color = DeepUi.tier_color(str(grade.tier)) if appraised else DeepUi.color(DeepStone.color(stone))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", tile_style(tone))
	box.set_meta("tone", tone)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	var column := DeepUi.vbox(box, 4)
	var frame := DeepUi.center(column)
	frame.custom_minimum_size = Vector2(size, size)
	var thumb := picture(frame, stone, size * 0.86)
	thumb.tooltip_text = DeepUi.stone_name(stone) + ("\n" + str(grade.name) if appraised else "") + "\nRight-click for details"
	## The picture, for a page that gives the tile a plate or a close look of its own.
	box.set_meta("thumb", thumb)
	## Its carat, Cut and Clarity over the picture, the same on every tile in the game.
	var tags := TileTags.new(stone, size)
	box.add_child(tags)
	box.set_meta("tags", tags)
	if caption:
		var name: String = str(DeepStone.skill_of(stone).get("name", "")) if appraised else ("Geode" if DeepStone.is_geode(stone) else "%s raw" % DeepStone.size_name(int(stone.get("carat", 1))))
		## Its name in the small capitals a label is set in: the display face is too heavy this small.
		var said: Label
		if two_lines:
			said = DeepUi.name_label(column, name, 12, DeepUi.PAPER if appraised else DeepUi.MUTED, size, true)
		else:
			said = DeepUi.fit_label(column, name, 12, DeepUi.PAPER if appraised else DeepUi.MUTED, size)
		said.add_theme_font_override("font", DeepUi.caps_font())
	return box

static func mini(parent: Node, stone: Dictionary, size: float = 56.0, tooltip: String = "") -> Control:
	## Just the picture, for rails and strips. Hover for the name.
	var thumb := Thumbs.GemThumb.new(stone, size)
	thumb.tooltip_text = (tooltip if not tooltip.is_empty() else DeepUi.stone_name(stone)) + "\nRight-click for details"
	parent.add_child(thumb)
	return thumb

static func fires_line(parent: Node, stone: Dictionary, size: int = 12, tone: Color = DeepUi.MUTED, width: float = 0.0, context: Dictionary = {}) -> HBoxContainer:
	## When it fires, at the Cut it stands on: the pictograph and the words, the way a gem's plate
	## and the elite's drop say it. Every reveal shows this under the skill's words (F4), so a
	## result never needs a right-click to be understood.
	var described: Dictionary = DeepPatterns.describe(DeepStone.skill_of(stone).get("trigger", {"kind": "always"}), int(DeepStone.effective(stone, context).cut_step))
	var fires := DeepUi.hbox(parent, 8)
	fires.mouse_filter = Control.MOUSE_FILTER_PASS
	DiceIcons.build(fires, described, DeepUi.glyph_px(size, 3.0) if DeepUi.phone else float(size + 3), tone)
	var said := DeepUi.vbox(fires, 0)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words: String = str(described.get("words", ""))
	var rtl := DeepUi.effect_text(said, words, size, tone, false, width)
	if width <= 0.0:
		## A wrapping rich text in a row that only shrinks has no width of its own and would
		## stand one letter wide: it is given the width its words need, to a line's worth.
		var px: int = DeepUi.readable(size) if DeepUi.phone else size
		var need: float = rtl.get_theme_font("normal_font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 1.06 + 4.0
		rtl.custom_minimum_size.x = minf(need, DeepUi.pt(300) if DeepUi.phone else 440.0)
	return fires

static func skill_lines(parent: Node, stone: Dictionary, size: int = 13, width: float = 0.0, context: Dictionary = {}) -> Array:
	## What it does and when it fires, as two lines under a revealed stone's name: the one shared
	## line every reveal card uses (F4). Returns the two controls.
	var does := DeepUi.effect_text(parent, DeepStone.text(stone, context), size, DeepUi.PAPER, false, width)
	var fires := fires_line(parent, stone, maxi(11, size - 1), DeepUi.MUTED, maxf(0.0, width - float(size) * 3.0), context)
	return [does, fires]

static func carat_lines(parent: Node, stone: Dictionary, context: Dictionary = {}, size: int = 12) -> void:
	## What a heavy stone buys an effect that cannot take a multiplier: more goes at it. What
	## is certain reads green, what is only likely reads in the carat's own gold.
	for line in DeepStone.proc_lines(stone, context):
		DeepUi.stat(parent, "carat", str(line.text), DeepUi.GOOD if bool(line.sure) else DeepUi.ACCENT, size,
			"Carat. An effect that cannot be a fraction happens more often instead of harder.")

static func staked_mark(parent: Node, stone: Dictionary, field: String, size: int = 12) -> void:
	## What the Grubstake did to this stone, marked beside the figure it changed the way a
	## buff is marked in a fight. The rail is a copy of the vault for the length of a run, so
	## every one of these is borrowed: the stone that goes home is the stone that came down.
	## A Polish lasts the run as well (review cards R3 and B1): marked beside the carat.
	if field == "carat" and DeepStone.polished(stone) > 0:
		DeepUi.pill(parent, "buff_wheel", "+%d" % DeepStone.polished(stone), Color("b8f0d8"), size,
			"Polished: +%d carat for this run only. It goes home at its own weight." % DeepStone.polished(stone))
	var moved: int = int(stone.get("staked", {}).get(field, 0))
	if moved == 0:
		return
	var tone: Color = DeepUi.GOOD if moved > 0 else DeepUi.BAD
	var words: String = {"carat": "carat", "cut": "Cut step", "clarity": "Clarity step"}.get(field, field)
	DeepUi.pill(parent, "rise" if moved > 0 else "fall", "%+d" % moved, tone, size,
		"Staked at the shaft head: %+d %s for this run only. It does not come home." % [moved, words])

static func size_stat(parent: Node, stone: Dictionary, size: int = 13, color: Color = DeepUi.PAPER) -> HBoxContainer:
	## A raw stone's weight as the eye judges it through the rock: a class, not a number.
	return DeepUi.stat(parent, "carat", DeepStone.size_name(int(stone.get("carat", 1))), color, size, size_hint(stone))

static func size_hint(stone: Dictionary) -> String:
	## What a raw stone's size class means: a range of carats, never the carat itself.
	var named: Dictionary = DeepStone.size_class(int(stone.get("carat", 1)))
	return "%s: somewhere from %s. Only an appraisal says exactly." % [str(named.name), str(named.range)]

static func _grade_badge(parent: Node, grade: Dictionary) -> void:
	var tone: Color = DeepUi.tier_color(str(grade.tier))
	var badge := DeepUi.pill(parent, "star", str(grade.name), tone, 12, "Grade %d of 100" % int(grade.score))
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

static func _color_chip(parent: Node, color_key: String, stone: Dictionary = {}) -> void:
	var hue: Color = DeepUi.color(color_key)
	var rainbow: bool = DeepUi.is_rainbow(color_key)
	var row := DeepUi.hbox(parent, 5)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	## A gem made from several colors counts as every one of them, and says so: a dot apiece.
	var several: Array = DeepStone.skill_of(stone).get("colors", []) if not stone.is_empty() else []
	if several.size() > 1:
		row.add_theme_constant_override("separation", 2)
		for key in several:
			row.add_child(_Dot.new(DeepUi.color(str(key)), false, str(key)))
		row.tooltip_text = "Counts as %s." % ", ".join(several.map(func(k: Variant) -> String: return str(DeepContent.color(str(k)).get("name", k))))
		DeepUi.label(row, " %d colors" % several.size(), 13, DeepUi.PAPER)
		return
	var name: String = str(DeepContent.color(color_key).get("name", color_key))
	var domain: String = str(DeepContent.color(color_key).get("domain", ""))
	row.tooltip_text = "%s: %s" % [name, domain]
	var dot := _Dot.new(hue, rainbow, color_key)
	row.add_child(dot)
	## An opal is no one color, so neither its dot nor its name is drawn in one.
	if rainbow:
		DeepUi.rainbow_word(row, name, 13)
		return
	DeepUi.label(row, name, 13, hue.lightened(0.2))

static func _inclusion_chip(parent: Node, key: String) -> void:
	var inclusion: Dictionary = DeepContent.inclusion(key)
	var chip := DeepUi.pill(parent, inclusion_glyph(key), str(inclusion.get("name", key)), inclusion_tone(key), 11, str(inclusion.get("text", "")))
	chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

static func _rarity_color(rarity: String) -> Color:
	match rarity:
		"UNCOMMON": return Color("7fd1a8")
		"RARE": return Color("6fa8ff")
		"LEGENDARY": return Color("ffcf5a")
		"MYTHIC": return DeepUi.OPAL_TONE
		"TRANSCENDENT": return DeepUi.TRANSCENDENT_TONE
	return DeepUi.MUTED

static func rarity_tag(parent: Node, rarity: String, size: int = 13, as_pill: bool = true) -> Control:
	## A stone's rarity, said the way every page says it: a Mythic in every color, a
	## Transcendent in moving gold, anything else in its own tone.
	if rarity == DeepContent.TRANSCENDENT:
		var box := PanelContainer.new()
		## A chip's square leaning ends, not a round capsule (verify-a, November 30, 2026).
		var style := DeepUi.flat(DeepUi.SLATE_LOW.lerp(DeepUi.TRANSCENDENT_TONE, 0.2), Color(0, 0, 0, 0), 0, 5)
		style.content_margin_left = 9
		style.content_margin_right = 11
		DeepUi.facet_ends(box, style)
		box.add_theme_stylebox_override("panel", style)
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.tooltip_text = "Transcendent: only made at an altar."
		parent.add_child(box)
		var row := DeepUi.hbox(box, maxi(3, size / 4))
		if as_pill:
			DeepUi.icon(row, "spark", size + 3, DeepUi.TRANSCENDENT_TONE)
		DeepUi.shimmer_word(row, "Transcendent", size)
		return box
	if as_pill:
		return DeepUi.pill(parent, "spark", rarity.capitalize(), _rarity_color(rarity), size, "", is_mythic(rarity))
	return DeepUi.chip(parent, rarity.capitalize(), _rarity_color(rarity), size, is_mythic(rarity))

static func color_words(stone: Dictionary) -> String:
	## The color line a card prints: one color and its domain, or every color a gem made
	## from several counts as.
	var colors: Array = DeepStone.skill_of(stone).get("colors", [])
	if colors.size() > 1:
		return " · ".join(colors.map(func(c: Variant) -> String: return str(DeepContent.color(str(c)).get("name", c))))
	var key: String = DeepStone.color(stone)
	return "%s · %s" % [str(DeepContent.color(key).get("name", key)), str(DeepContent.color(key).get("domain", ""))]

static func is_mythic(rarity: String) -> bool:
	## The one rarity written in every color, because the only stones that wear it are.
	return rarity == "MYTHIC"

class _Dot extends Control:
	var tone: Color
	var rainbow: bool
	## The color it stands for, so it can take that color's shape (Settings > Comfort > Color marks).
	var key: String
	func _init(color: Color, all_of_them: bool = false, color_key: String = "") -> void:
		tone = color
		rainbow = all_of_them
		key = color_key
		custom_minimum_size = Vector2(12, 12)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_to_group(DeepUi.MARKED_GROUP)
	func _draw() -> void:
		if DeepUi.color_marks and not DeepUi.mark_shape(key).is_empty():
			DeepUi.draw_color_mark(self, size * 0.5, size.x * 0.5 + 1.0, key, false)
			return
		draw_circle(size * 0.5, size.x * 0.5, tone.darkened(0.3))
		if rainbow:
			## An opal's dot is the whole wheel, swept round it in wedges.
			var wedges: int = 12
			for i in range(wedges):
				draw_arc(size * 0.5, size.x * 0.25, TAU * float(i) / float(wedges), TAU * float(i + 1) / float(wedges),
					4, DeepUi.rainbow_at(float(i) / float(wedges - 1), 0.62), size.x * 0.22)
		else:
			draw_circle(size * 0.5, size.x * 0.36, tone)
		draw_circle(size * 0.5 - Vector2(2, 2), size.x * 0.12, Color(1, 1, 1, 0.6))

class TileTags extends Control:
	## A stone's carat, Cut and Clarity laid over its tile, wherever a tile is drawn: the carat
	## in the top corner, the Cut as five pips along the foot of the picture and the Clarity
	## beside them, as dots for what is frozen inside it (one to three) or a sparkle for a
	## Pristine or Flawless stone. A stone new in the vault wears a NEW tag and a glow until
	## it is looked at.
	var stone: Dictionary
	var edge: float
	var fresh: bool = false
	const CUT_TONE := Color("ffd76a")
	const INCLUDED := Color("c58bff")
	const SPARKLE := Color("9fe8ff")

	func _init(new_stone: Dictionary, picture: float) -> void:
		stone = new_stone
		edge = picture
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func leaning(rect: Rect2, lean: float = 3.0) -> PackedVector2Array:
		## A small plate as the Facet look cuts one: its top set right of its foot.
		return PackedVector2Array([rect.position + Vector2(lean, 0), Vector2(rect.end.x + lean, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])

	static func badge_px() -> int:
		## The carat badge's words: 11 on a desk, the text floor on the phone (review card X18:
		## "4ct" drew at under 6 points there).
		return DeepUi.min_text() if DeepUi.phone else 11

	func _draw() -> void:
		if not bool(stone.get("appraised", false)) or DeepStone.is_birthstone(stone):
			return
		var font: Font = DeepUi.bold_font()
		## The facet cuts the tile's corners: everything sits inside them.
		var inset: float = 7.0
		var words: String = "%dct" % int(stone.get("carat", 1))
		var px: int = badge_px()
		var width: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var plate := Rect2(Vector2(inset, 3), Vector2(width + 8, float(px) + 4.0))
		draw_colored_polygon(leaning(plate), DeepUi.INK)
		draw_string(font, plate.position + Vector2(4, float(px) * 0.5 + 2.0 + float(px) * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.PAPER)
		## The foot of the picture: Cut pips on the left, the Clarity mark on the right.
		var foot: float = edge - 2.0
		var pip := Vector2(maxf(4.0, edge * 0.07), 3.0)
		var cut: int = int(stone.get("cut", 0))
		for index in range(DeepContent.cuts().size()):
			var at := Vector2(inset + float(index) * (pip.x + 2.0), foot - pip.y)
			draw_rect(Rect2(at, pip), CUT_TONE if index <= cut else Color(1, 1, 1, 0.16))
		var clarity: int = int(stone.get("clarity", DeepContent.clear_index()))
		var clear: int = DeepContent.clear_index()
		var right: float = size.x - inset
		var mid_y: float = foot - pip.y * 0.5
		if clarity < clear:
			for index in range(clear - clarity):
				draw_circle(Vector2(right - 2.5 - float(index) * 6.5, mid_y), 2.4, INCLUDED)
		elif clarity == clear:
			draw_arc(Vector2(right - 3.0, mid_y), 2.6, 0, TAU, 12, Color(1, 1, 1, 0.45), 1.2, true)
		else:
			var flawless: bool = clarity >= DeepContent.clarities().size() - 1
			var spark: float = 5.5 if flawless else 4.0
			var heart := Vector2(right - spark, mid_y - 1.0)
			var star := PackedVector2Array([heart + Vector2(0, -spark), heart + Vector2(spark * 0.28, -spark * 0.28), heart + Vector2(spark, 0), heart + Vector2(spark * 0.28, spark * 0.28),
				heart + Vector2(0, spark), heart + Vector2(-spark * 0.28, spark * 0.28), heart + Vector2(-spark, 0), heart + Vector2(-spark * 0.28, -spark * 0.28)])
			draw_colored_polygon(star, SPARKLE if flawless else SPARKLE.lerp(Color.WHITE, 0.4))
		if fresh:
			var tag: String = "NEW"
			var tag_w: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0
			## Astride the top edge, in the middle: the corners hold the carat and the marks.
			var box := Rect2(Vector2((size.x - tag_w) * 0.5, -7), Vector2(tag_w, 14))
			draw_colored_polygon(leaning(box.grow_individual(2, 0, 0, 0)), PIP_NEW)
			draw_string(font, box.position + Vector2(4, 10.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("04202a"))

const PIP_NEW := Color("7fe0ff")

static func mark_new(tile: PanelContainer, seen: Callable) -> void:
	## A stone new in the vault: a cyan edge round its tile and a NEW tag, both gone the first
	## time the pointer rests on it, which is when `seen` is told.
	var tags: TileTags = tile.get_meta("tags") if tile.has_meta("tags") else null
	if tags == null:
		return
	tags.fresh = true
	tags.queue_redraw()
	var plain: StyleBox = tile.get_theme_stylebox("panel")
	var lit: StyleBoxFlat = (plain as StyleBoxFlat).duplicate() if plain is StyleBoxFlat else DeepUi.flat(DeepUi.SLATE, PIP_NEW, 0, 8)
	lit.border_color = PIP_NEW
	lit.set_border_width_all(3)
	tile.add_theme_stylebox_override("panel", lit)
	tile.mouse_entered.connect(func() -> void:
		if not tags.fresh:
			return
		tags.fresh = false
		tags.queue_redraw()
		tile.add_theme_stylebox_override("panel", plain)
		seen.call(), CONNECT_ONE_SHOT)
