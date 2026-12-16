extends RefCounted
## The death recap (X1, docs/ODDITIES_DEC14.md; approved December 14, 2026): when you fall, the
## run's end page names the blow that did it, and the turn that put you down line by line (what
## hit you, how much, what your Block soaked, the ticks), from what the fight kept as it happened
## (`unit.fall`, DeepBattle `_hurt_line`). A pet that fell this run is listed with it
## (`unit.pets_lost`, `_pets_lost`).
##
## It is the run end's tab "The fall" (run_end.gd), shown on a fall only, and the tab a fallen run
## opens on (`FIRST`). On the desk the turn's lines stand down the left and the blow's card at the
## right over the way home; on the phone the same, in points. Neither scrolls: lines of the same
## blow in a row are one line (a storm of three hits, "×3"), and past `ROWS_MOST` the rest are
## summed on one last line.

const Tips = preload("res://view/ui/tips.gd")

## The tab: its key, mark and words, and whether a fallen run opens on it.
const TAB: Array = ["fall", "skull", "The fall"]
const FIRST: bool = true
## The most lines the turn shows before the rest are summed on one (desk, phone).
const ROWS_MOST: int = 6
const ROWS_MOST_PHONE: int = 4
## The tick kinds, as the recap names them.
const TICK_WORDS: Dictionary = {"poison": "Poison", "burn": "Burn", "seep": "Seep"}
const TICK_GLYPHS: Dictionary = {"poison": "drop", "burn": "flame", "seep": "drop"}

static func shows(run: Dictionary, unit: Dictionary) -> bool:
	## Whether the run's end has a fall to tell: a fall (not an abandoned dig) with the turn kept,
	## or a pet lost on the way.
	if str(run.get("outcome", "")) != "fallen" or bool(run.get("abandoned", false)):
		return false
	return unit.get("fall", null) is Dictionary and not (unit.fall as Dictionary).is_empty() or not unit.get("pets_lost", []).is_empty()

static func blow_words(line: Dictionary) -> String:
	## What a line was, in words: "Quartz Golem's Crush", "Poison", "Bloodletting's price".
	var kind: String = str(line.get("kind", "blow"))
	if TICK_WORDS.has(kind):
		return str(TICK_WORDS[kind])
	if kind == "price":
		return "%s's price" % str(line.get("name", "Your gem"))
	var who: String = str(line.get("name", ""))
	var move: String = str(line.get("move", ""))
	if who.is_empty():
		return move if not move.is_empty() else "A blow"
	return "%s's %s" % [who, move] if not move.is_empty() else who

static func lines_of(fall: Dictionary) -> Array:
	## The turn's lines with a run of the same blow made one: {line (the last of them), count,
	## thrown, soaked, loss, killer}.
	var out: Array = []
	var raw: Array = fall.get("lines", [])
	for index in range(raw.size()):
		var line: Dictionary = raw[index]
		var key: String = "%s|%s|%s" % [str(line.get("kind", "")), str(line.get("by", "")), str(line.get("move", ""))]
		var last: Dictionary = out.back() if not out.is_empty() else {}
		if not last.is_empty() and str(last.key) == key and not bool(last.killer):
			last.count = int(last.count) + 1
			last.thrown = int(last.thrown) + int(line.get("thrown", 0))
			last.soaked = int(last.soaked) + int(line.get("soaked", 0))
			last.loss = int(last.loss) + int(line.get("loss", 0))
			last.line = line
			last.killer = index == raw.size() - 1
			continue
		out.append({"key": key, "line": line, "count": 1, "thrown": int(line.get("thrown", 0)), "soaked": int(line.get("soaked", 0)),
			"loss": int(line.get("loss", 0)), "killer": index == raw.size() - 1})
	return out

static func rest_words(entry: Dictionary) -> String:
	## The summed line's words: "3 more blows and 1 tick", "2 more ticks".
	var parts: Array = []
	if int(entry.get("blows", 0)) > 0:
		parts.append(DeepUi.plural(int(entry.blows), "more blow"))
	if int(entry.get("ticks", 0)) > 0:
		parts.append(DeepUi.plural(int(entry.ticks), "more tick" if parts.is_empty() else "tick"))
	return DeepUi.series(parts) if not parts.is_empty() else "%d more" % int(entry.get("count", 0))

static func aside_of(entry: Dictionary) -> String:
	## What a line's number does not say: the Block that soaked it, a Lifeline, a law.
	var parts: Array = []
	if int(entry.soaked) > 0:
		parts.append("%s soaked by Block" % DeepUi.number(int(entry.soaked)) if int(entry.loss) > 0 else "all soaked by Block")
	var line: Dictionary = entry.line
	if int(line.get("lifeline", 0)) > 0:
		parts.append("your Lifeline caught it")
	for law in line.get("laws", []):
		var named: String = str(DeepContent.law(str(law)).get("name", str(law).capitalize()))
		if not parts.has(named):
			parts.append(named)
	if str(line.get("kind", "")) in TICK_WORDS:
		parts.append("at the turn's end")
	return " · ".join(parts)

# --- the page ------------------------------------------------------------------------------------

static func page(end, pane: VBoxContainer, animate: bool) -> void:
	## The tab's pane: the turn down the left, the blow's card (and any pet lost) at the right over
	## the way home. `end` is the run end's part (run_end.gd), for its screen and its way home.
	var screen = end._screen
	var phone: bool = DeepUi.phone
	var unit: Dictionary = screen.me()
	var fall: Dictionary = unit.get("fall", {}) if unit.get("fall", null) is Dictionary else {}
	var across := DeepUi.hbox(pane, int(DeepUi.pt(8)) if phone else 40)
	across.name = "FallRecap"
	across.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(across, int(DeepUi.pt(2)) if phone else 6)
	left.name = "FallTurn"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := DeepUi.hbox(left, int(DeepUi.pt(4)) if phone else 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(head, "Your last turn", DeepUi.GOLD_HI, DeepUi.GOLD, 12 if phone else 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not fall.is_empty():
		var said: String = "turn %d" % int(fall.get("turn", 0))
		if int(fall.get("hp_from", 0)) > 0:
			said += " · you began it on %s health" % DeepUi.number(int(fall.hp_from))
		var began := DeepUi.label(head, said, 11 if phone else 15, DeepUi.MUTED)
		began.add_theme_font_override("font", DeepUi.semibold_font())
		began.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rows := DeepUi.vbox(left, int(DeepUi.pt(2)) if phone else 6)
	rows.name = "FallLines"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var entries: Array = lines_of(fall)
	var most: int = ROWS_MOST_PHONE if phone else ROWS_MOST
	if entries.size() > most:
		## The rest summed on one line, before the blow that ended it (always shown last).
		var killer: Dictionary = entries.back()
		var kept: Array = entries.slice(0, most - 2)
		var rest: Array = entries.slice(most - 2, entries.size() - 1)
		var summed: Dictionary = {"key": "rest", "line": {"kind": "rest"}, "count": 0, "thrown": 0, "soaked": 0, "loss": 0, "killer": false, "blows": 0, "ticks": 0}
		for entry in rest:
			summed.count = int(summed.count) + int(entry.count)
			if TICK_WORDS.has(str(entry.line.get("kind", ""))):
				summed.ticks = int(summed.ticks) + int(entry.count)
			else:
				summed.blows = int(summed.blows) + int(entry.count)
			summed.soaked = int(summed.soaked) + int(entry.soaked)
			summed.loss = int(summed.loss) + int(entry.loss)
		kept.append(summed)
		kept.append(killer)
		entries = kept
	if entries.is_empty():
		DeepUi.wrap(left, "Nothing was kept of the turn that put you down.", 12 if phone else 16, DeepUi.MUTED)
	for entry in entries:
		_line_row(end, rows, entry)
	if animate:
		DeepUi.stagger(rows.get_children(), 0.15, 0.06)
	var right := DeepUi.vbox(across, int(DeepUi.pt(6)) if phone else 20)
	right.name = "FallSide"
	right.custom_minimum_size.x = DeepUi.pt(250) if phone else end.OVER_RIGHT
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not fall.is_empty():
		var card: Control = _blow_card(end, right, fall)
		if animate:
			DeepUi.pop_in(card, 0.5, 0.94, 0.26)
	_pets_lost(end, right, unit)
	DeepUi.spacer(right, false)
	end._go_home(right)

static func _line_row(end, box: VBoxContainer, entry: Dictionary) -> void:
	## One line of the turn: its mark, what it was (×n for a run of the same blow), what its number
	## does not say, and the health it took, large at the right. The blow that ended it in coral.
	var screen = end._screen
	var phone: bool = DeepUi.phone
	var line: Dictionary = entry.line
	var kind: String = str(line.get("kind", "blow"))
	var killer: bool = bool(entry.killer)
	var row := PanelContainer.new()
	row.name = "FallLine" if not killer else "FallBlow"
	var style := DeepUi.poster_box(DeepUi.HP_WELL if killer else DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 8.0, 0.0)
	style.slash = DeepUi.CORAL if killer else Color(0, 0, 0, 0)
	style.content_margin_left = DeepUi.pt(10) if phone else 22.0
	style.content_margin_right = DeepUi.pt(10) if phone else 26.0
	screen.wear(row, style)
	row.custom_minimum_size.y = DeepUi.pt(24) if phone else 52.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var across := DeepUi.hbox(row, int(DeepUi.pt(5)) if phone else 14)
	across.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph: String = "skull" if killer else ("sword" if kind == "blow" else str(TICK_GLYPHS.get(kind, "heart" if kind == "price" else "hit")))
	var tint: Color = DeepUi.CORAL_TEXT if killer else (DeepUi.POISON if kind == "poison" else DeepUi.MUTED)
	DeepUi.icon(across, glyph, DeepUi.glyph_px(12) if phone else 22.0, tint).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var what: String = blow_words(line) if kind != "rest" else rest_words(entry)
	if int(entry.count) > 1 and kind != "rest":
		what += " ×%d" % int(entry.count)
	var named := DeepUi.label(across, what, 13 if phone else 20, DeepUi.PAPER)
	named.name = "What"
	named.add_theme_font_override("font", DeepUi.bold_font())
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## As wide as its words, up to half the row (a long name is cut short with an ellipsis): the
	## aside beside it takes what is left.
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var wide: float = named.get_theme_font("font").get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, named.get_theme_font_size("font_size")).x + 4.0
	named.custom_minimum_size.x = minf(wide, DeepUi.pt(170) if phone else 520.0)
	named.tooltip_text = what
	named.mouse_filter = Control.MOUSE_FILTER_PASS
	var aside := DeepUi.label(across, aside_of(entry) if kind != "rest" else "", 11 if phone else 15, DeepUi.MUTED)
	aside.add_theme_font_override("font", DeepUi.semibold_font())
	aside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	aside.clip_text = true
	aside.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not aside.text.is_empty():
		aside.tooltip_text = aside.text
		aside.mouse_filter = Control.MOUSE_FILTER_PASS
	var figure := DeepUi.label(across, DeepUi.number(int(entry.loss)), 17 if phone else 34, DeepUi.CORAL_TEXT if killer else DeepUi.PAPER)
	figure.name = "Loss"
	figure.add_theme_font_override("font", DeepUi.bold_font())
	figure.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not DeepUi.headless():
		figure.material = DeepUi.lean_material()
	DeepUi.label(across, "health", 11 if phone else 16, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _blow_card(end, parent: Node, fall: Dictionary) -> Control:
	## The blow that ended it: who threw it in the display face, the move, what it took and what
	## your Block soaked of it, and where.
	var screen = end._screen
	var phone: bool = DeepUi.phone
	var blow: Dictionary = fall.get("blow", {})
	var kind: String = str(blow.get("kind", "blow"))
	var card := PanelContainer.new()
	card.name = "FellTo"
	var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.CORAL_SHADOW, DeepUi.pt(3) if phone else 9.0, DeepUi.pt(4) if phone else 12.0, 0.0)
	face.content_margin_left = DeepUi.pt(10) if phone else 30.0
	face.content_margin_right = DeepUi.pt(10) if phone else 30.0
	face.content_margin_top = DeepUi.pt(5) if phone else 18.0
	face.content_margin_bottom = DeepUi.pt(6) if phone else 18.0
	screen.wear(card, face)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var lines := DeepUi.vbox(card, int(DeepUi.pt(1)) if phone else 4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(lines, 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(head, "skull", DeepUi.glyph_px(11) if phone else 18.0, DeepUi.CORAL_TEXT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(head, "The blow that felled you", DeepUi.CORAL_TEXT, Color(0, 0, 0, 0), 12 if phone else 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var who: String = str(blow.get("name", ""))
	var big: String = who
	var small: String = str(blow.get("move", ""))
	if TICK_WORDS.has(kind):
		big = str(TICK_WORDS[kind])
		small = "at the end of the turn"
	elif kind == "price":
		big = str(blow.get("name", "Your gem"))
		small = "the price of its blow"
	elif big.is_empty():
		big = small if not small.is_empty() else "A blow"
		small = ""
	var named := DeepUi.facet_name(lines, big, 18 if phone else 54, DeepUi.PAPER, DeepUi.CORAL_SHADOW)
	named.name = "FellToName"
	named.uppercase = false
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var room: float = DeepUi.pt(225) if phone else float(end.OVER_RIGHT) - 70.0
	var px: int = named.get_theme_font_size("font_size")
	while px > DeepUi.readable(14 if phone else 30) and named.get_theme_font("font").get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	named.add_theme_font_size_override("font_size", px)
	var row := DeepUi.hbox(lines, int(DeepUi.pt(5)) if phone else 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not small.is_empty():
		var move := DeepUi.label(row, small, 13 if phone else 24, DeepUi.CORAL_TEXT)
		move.name = "FellToMove"
		move.add_theme_font_override("font", DeepUi.bold_font())
		move.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		move.clip_text = true
		move.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		DeepUi.spacer(row)
	var amount := DeepUi.label(row, DeepUi.number(int(blow.get("loss", 0))), 20 if phone else 46, DeepUi.PAPER)
	amount.name = "FellToAmount"
	amount.add_theme_font_override("font", DeepUi.bold_font())
	amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not DeepUi.headless():
		amount.material = DeepUi.lean_material()
	DeepUi.label(row, "damage", 11 if phone else 18, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_END
	var notes: Array = []
	if int(blow.get("soaked", 0)) > 0:
		notes.append("%s soaked by your Block" % DeepUi.number(int(blow.soaked)))
	if int(blow.get("thrown", 0)) > int(blow.get("loss", 0)) + int(blow.get("soaked", 0)):
		notes.append("%s thrown" % DeepUi.number(int(blow.thrown)))
	notes.append("depth %d" % int(fall.get("depth", 0)))
	var note := DeepUi.label(lines, " · ".join(notes), 11 if phone else 15, DeepUi.MUTED)
	note.add_theme_font_override("font", DeepUi.semibold_font())
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return card

static func _pets_lost(end, parent: Node, unit: Dictionary) -> void:
	## The pets that fell this run (R3, `unit.pets_lost`, the lead's pets build): each by name, with
	## where it was found and how long it stood with you, as far as its record says.
	var lost: Array = unit.get("pets_lost", [])
	if lost.is_empty():
		return
	var screen = end._screen
	var phone: bool = DeepUi.phone
	var card := PanelContainer.new()
	card.name = "PetsLost"
	var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.GOLD_SHADOW, DeepUi.pt(3) if phone else 7.0, DeepUi.pt(4) if phone else 10.0, 0.0)
	face.content_margin_left = DeepUi.pt(10) if phone else 30.0
	face.content_margin_right = DeepUi.pt(10) if phone else 30.0
	face.content_margin_top = DeepUi.pt(4) if phone else 14.0
	face.content_margin_bottom = DeepUi.pt(4) if phone else 14.0
	screen.wear(card, face)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var lines := DeepUi.vbox(card, int(DeepUi.pt(1)) if phone else 4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(lines, "Lost on the way", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 12 if phone else 14)
	for pet in lost.slice(0, 2):
		if not pet is Dictionary:
			continue
		var row := DeepUi.hbox(lines, int(DeepUi.pt(4)) if phone else 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var named := DeepUi.label(row, str(pet.get("name", "Your pet")), 13 if phone else 20, DeepUi.PAPER)
		named.add_theme_font_override("font", DeepUi.bold_font())
		var facts: Array = []
		if not str(pet.get("found_mine", "")).is_empty():
			facts.append("found in %s" % DeepContent.mine_name(str(pet.found_mine)))
		if int(pet.get("fights", 0)) > 0:
			facts.append(DeepUi.plural(int(pet.fights), "fight"))
		var aside := DeepUi.label(row, " · ".join(facts), 11 if phone else 15, DeepUi.MUTED)
		aside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		aside.clip_text = true
		aside.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		aside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if lost.size() > 2:
		DeepUi.label(lines, "and %d more" % (lost.size() - 2), 11 if phone else 15, DeepUi.MUTED)

static func sample_fall() -> Dictionary:
	## A long, wordy turn that ended in a fall, for the fit tests and pictures: every kind of line,
	## a storm of hits, the laws, Block soaked and a Lifeline spent.
	var lines: Array = [
		{"kind": "blow", "by": "e1", "name": "The Remembered Mirror Regent", "move": "Shard Volley", "thrown": 9, "soaked": 9, "loss": 0, "hp_after": 41},
		{"kind": "blow", "by": "e1", "name": "The Remembered Mirror Regent", "move": "Shard Volley", "thrown": 9, "soaked": 3, "loss": 6, "hp_after": 35, "laws": ["SHATTER"]},
		{"kind": "blow", "by": "e1", "name": "The Remembered Mirror Regent", "move": "Shard Volley", "thrown": 9, "soaked": 0, "loss": 9, "hp_after": 26},
		{"kind": "blow", "by": "e2", "name": "Rail Rat", "move": "Bite", "thrown": 4, "soaked": 0, "loss": 4, "hp_after": 22},
		{"kind": "price", "name": "Bloodletting", "loss": 3, "hp_after": 19},
		{"kind": "blow", "by": "e3", "name": "Amethyst Wyrm", "move": "Amethyst Breath", "thrown": 18, "soaked": 0, "loss": 18, "hp_after": 1, "lifeline": 1},
		{"kind": "blow", "by": "e2", "name": "Rail Rat", "move": "Gnaw", "thrown": 2, "soaked": 0, "loss": 1, "hp_after": 0, "laws": ["ROT"]},
		{"kind": "poison", "loss": 0, "hp_after": 0},
		{"kind": "blow", "by": "e0", "name": "The Remembered Kiln Dragon", "move": "Lavafall", "thrown": 123456, "soaked": 0, "loss": 12, "hp_after": 0}]
	return {"turn": 14, "depth": 23, "hp_from": 41, "blow": lines.back(), "lines": lines}
