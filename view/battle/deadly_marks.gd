extends Node
## Deadly-face marks (L, docs/ODDITIES_DEC14.md; the owner's picks of December 14, 2026): every
## face of every creature that would put you down this turn if it lands, marked where its move is
## shown, with no words on the mark. Red when the face does it on its own; amber when it does only
## beside another face (the hover words name that face); a quiet mint mark where your Lifeline
## would catch it. Counted after your rail fires with the hand as it stands
## (`DeepBattle.deadly_faces`), and worked out again whenever the hand, the target or the fight
## changes. Yours only: nothing about the party's other delvers, and only your own rail counts.
##
## The desk: a deadly face's pill on the creature's tag takes a red (or amber) edge and a skull on
## its corner, and its ledger row a strip: a wash of the colour, a bar down its left and a tab
## with the skull hanging off its left edge. The phone: the tag takes one strip after its health
## (it has no pills) and the ledger rows theirs. The words ("Kills you", "Kills you with Bite",
## "Lifeline saves you") are on a hover on the desk and a hold on the phone (Tips). A switch in
## Settings, under Fights beside Fight speed (`deadly_marks`, on by default), turns it all off.
##
## One of these hangs under the battle screen (`sync`), keeping the last reading so a state that
## changes nothing it reads is not worked out again.

const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")

## The Settings switch (`settings.deadly_marks`), on by default; the app sets it (`_apply_settings`).
const DEFAULT_ON: bool = true
static var enabled: bool = DEFAULT_ON

## The marks' colours (the review mock's `--kill`, `--near`), a brighter edge of each, and their marks.
## "pet": a face that would put your pet down (R3D, December 15, 2026), in the pet's gold, where
## it would not put you down too.
const TONES: Dictionary = {"kill": Color("e8233a"), "pair": Color("ffb02e"), "saved": Color("3fb57a"), "pet": Color("f0b44c")}
const EDGES: Dictionary = {"kill": Color("ff5a6a"), "pair": Color("ffc35c"), "saved": Color("6fe3b0"), "pet": Color("ffd27a")}
const GLYPHS: Dictionary = {"kill": "skull", "pair": "skull", "saved": "heart", "pet": "fangs"}
## The ink a mark's glyph is drawn in on its colour.
const ON_TONE: Dictionary = {"kill": Color.WHITE, "pair": Color("1a1405"), "saved": Color("08180f"), "pet": Color("1a1405")}
const RANK: Dictionary = {"saved": 1, "pet": 1, "pair": 2, "kill": 3}
## The sound a turn's first marks make (written by the sound bank; a name it does not know is skipped).
const SOUND: String = "deadly_mark"

static func set_enabled(on: bool) -> void:
	## Settings > Fights > Deadly-face marks (`App._apply_settings`).
	enabled = on

static func read(state: Dictionary, player_id: String, watch_id: String = "") -> Dictionary:
	## The marks for `player_id` (or for `watch_id` on their side), {} with the switch off.
	if not enabled:
		return {}
	return DeepBattle.deadly_faces(state, player_id, watch_id)

static func words(mark: Dictionary, whose: String = "") -> String:
	## A mark's words: "Kills you", "Kills you with Bite", "Lifeline saves you". `whose` names
	## another unit ("Kills Rex").
	var who: String = "you" if whose.is_empty() else whose
	match str(mark.get("kind", "")):
		"kill":
			return "Kills %s" % who
		"saved":
			return "Lifeline saves %s" % who
		"pair":
			return "Kills %s with %s" % [who, partners_words(mark)]
		"pet":
			var pet_name: String = str(mark.get("pet", "your pet"))
			return "Kills %s" % pet_name if str(mark.get("pet_kind", "kill")) != "pair" else "Kills %s with %s" % [pet_name, partners_words(mark)]
	return ""

static func partners_words(mark: Dictionary) -> String:
	## The faces a pair needs beside it, by creature: "Bite" (the same creature's), "the Rail Rat's
	## Bite or Gnaw", several joined with "or".
	var by_unit: Dictionary = {}
	var order: Array = []
	for partner in mark.get("partners", []):
		var unit: String = str(partner.get("unit", ""))
		if not by_unit.has(unit):
			by_unit[unit] = {"name": str(partner.get("name", "")), "moves": []}
			order.append(unit)
		if not by_unit[unit].moves.has(str(partner.get("move", ""))):
			by_unit[unit].moves.append(str(partner.get("move", "")))
	var parts: Array = []
	var own: String = str(mark.get("unit", ""))
	for unit in order:
		var moves: String = DeepUi.series(by_unit[unit].moves, "or")
		var named: String = str(by_unit[unit].name)
		parts.append(moves if unit == own or named.is_empty() else "the %s's %s" % [named, moves])
	return DeepUi.series(parts, "or") if not parts.is_empty() else "another face"

static func worst(marks: Dictionary) -> String:
	## The strongest kind among a creature's marks ("" for none).
	var best: String = ""
	for move in marks:
		var kind: String = str(marks[move].get("kind", ""))
		if int(RANK.get(kind, 0)) > int(RANK.get(best, 0)):
			best = kind
	return best

static func on_plate(box: Control, mark: Variant) -> Control:
	## A move's hover plate with its mark's words under the move's own: the skull (or the heart)
	## in the mark's colour and the words beside it.
	if box == null or not mark is Dictionary or (mark as Dictionary).is_empty():
		return box
	var kind: String = str(mark.get("kind", ""))
	DeepUi.rule(box, Color(TONES.get(kind, DeepUi.BAD), 0.6))
	var line := DeepUi.hbox(box, 6)
	line.name = "DeadlyLine"
	DeepUi.icon(line, str(GLYPHS.get(kind, "skull")), DeepUi.glyph_px(12) if DeepUi.phone else 16.0, EDGES.get(kind, DeepUi.BAD)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(line, words(mark), 13, EDGES.get(kind, DeepUi.BAD))
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return box

static func list_plate(title: String, marks: Dictionary) -> Control:
	## The phone tag's strip, held: every deadly move of the creature with its words.
	var box := Plates.plate(280.0)
	Plates.head(box, title, "", EDGES.get(worst(marks), DeepUi.BAD))
	for move in marks:
		var mark: Dictionary = marks[move]
		var kind: String = str(mark.get("kind", ""))
		var line := DeepUi.hbox(box, int(DeepUi.pt(4)) if DeepUi.phone else 6)
		DeepUi.icon(line, str(GLYPHS.get(kind, "skull")), DeepUi.glyph_px(12) if DeepUi.phone else 16.0, EDGES.get(kind, DeepUi.BAD)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var named := DeepUi.label(line, str(move), 13, DeepUi.PAPER)
		named.add_theme_font_override("font", DeepUi.bold_font())
		named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var said := DeepUi.label(line, "· " + words(mark), 13, EDGES.get(kind, DeepUi.BAD))
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return box

# --- the screen's keeper -------------------------------------------------------------------------

## The battle screen it serves (untyped: a typed reference would compile the screen with it).
var _screen = null
## What the last reading was worked out from, and what it said; the reading under way, worked
## through a few tries a frame (`DeepBattle.deadly_step`), the marks before it staying up until it
## is done so a reroll that changes nothing does not blink them.
var _key: String = ""
var _marks: Dictionary = {}
var _job: Dictionary = {}
## The reader's pet's reading, worked once theirs is done, and folded in where it adds a mark.
var _pet_job: Dictionary = {}
var _pet_name: String = ""
## The fight and turn whose first marks have been heard, and the switch as it was last seen.
var _sounded: String = ""
var _was: bool = DEFAULT_ON
## The tags as they stood when marks were last put on them (`_process`).
var _tags_seen: int = 0
## How long a frame may spend on a reading, in microseconds (desk, phone).
const FRAME_BUDGET: int = 4000
const FRAME_BUDGET_PHONE: int = 6000

static func sync(screen: Node) -> void:
	## Reads the marks for the screen's player and puts them on the tags and the ledger.
	var keeper: Node = screen.get_node_or_null("DeadlyMarks")
	if keeper == null:
		keeper = (load("res://view/battle/deadly_marks.gd") as GDScript).new()
		keeper.name = "DeadlyMarks"
		keeper.set("_screen", screen)
		screen.add_child(keeper)
	keeper.call("_sync")

func _process(_delta: float) -> void:
	## The switch thrown in Settings mid-fight: the marks come or go at once.
	if enabled != _was:
		_was = enabled
		_key = ""
		if _screen != null and is_instance_valid(_screen) and not (_screen.state as Dictionary).is_empty():
			_sync()
	if not _job.is_empty() or not _pet_job.is_empty():
		_work(FRAME_BUDGET_PHONE if DeepUi.phone else FRAME_BUDGET)
	elif not _marks.is_empty() and _screen != null and is_instance_valid(_screen):
		## A tag made since (a fight's tags come the frame after it opens, a creature called in): it
		## takes its marks as it comes.
		var made: int = 0
		for id in _screen._plates:
			var tag: Variant = _screen._plates[id]
			if tag is Object and is_instance_valid(tag):
				made += (tag as Object).get_instance_id() % 1000003
		if made != _tags_seen:
			_tags_seen = made
			_show()

func marks() -> Dictionary:
	## The marks on show now (tests, pictures).
	return _marks

func reading() -> bool:
	## Whether a reading is still being worked through.
	return not _job.is_empty()

func finish() -> void:
	## Works the reading under way to its end now (tests, pictures).
	while not _job.is_empty() or not _pet_job.is_empty():
		_work(0)

func _sync() -> void:
	var state: Dictionary = _screen.state
	var me: Dictionary = _screen.me()
	if enabled and str(state.get("phase", "")) == "planning" and not me.is_empty() and not bool(me.get("downed", false)) and int(me.get("hp", 0)) > 0:
		var key: String = _key_of(state, me)
		if key != _key:
			_key = key
			_job = DeepBattle.deadly_job(state, str(me.get("id", "")))
			_pet_job = {}
			## A slice now and the rest over frames (`finish` reads it to the end at once).
			_work(FRAME_BUDGET_PHONE if DeepUi.phone else FRAME_BUDGET)
	else:
		_key = ""
		_job = {}
		_pet_job = {}
		_marks = {}
	_show()

func _work(budget: int) -> void:
	if not _job.is_empty():
		if DeepBattle.deadly_step(_job, budget):
			_marks = _job.get("out", {})
			_job = {}
			_show()
			## Then the reader's pet, if one stands beside them.
			var pal: Dictionary = DeepBattle.pet_of(_screen.state, str(_screen.local_id))
			if not pal.is_empty() and int(pal.get("hp", 0)) > 0:
				_pet_name = str(pal.get("name", "your pet"))
				_pet_job = DeepBattle.deadly_job(_screen.state, str(_screen.local_id), str(pal.get("id", "")))
		return
	if not _pet_job.is_empty() and DeepBattle.deadly_step(_pet_job, budget):
		var theirs: Dictionary = _pet_job.get("out", {})
		_pet_job = {}
		var merged: Dictionary = _marks.duplicate(true)
		for foe in theirs:
			for move in theirs[foe]:
				var mark: Dictionary = theirs[foe][move]
				if not str(mark.get("kind", "")) in ["kill", "pair"]:
					continue
				if not merged.has(foe):
					merged[foe] = {}
				if (merged[foe] as Dictionary).has(move):
					continue
				var gold: Dictionary = mark.duplicate(true)
				gold.pet_kind = str(mark.kind)
				gold.kind = "pet"
				gold.pet = _pet_name
				merged[foe][move] = gold
		_marks = merged
		_show()

func _show() -> void:
	## The marks on every tag and the ledger; the turn's first marks are heard once, quietly.
	var shown: Dictionary = _marks
	for id in _screen._plates:
		var tag: Variant = _screen._plates[id]
		if tag is Control and is_instance_valid(tag) and tag.has_method("set_deadly"):
			tag.call("set_deadly", shown.get(str(id), {}))
	var ledger: Variant = _screen._enemy_panel
	if ledger is Control and is_instance_valid(ledger) and ledger.has_method("set_deadly"):
		ledger.call("set_deadly", shown)
	if not shown.is_empty():
		var turn_key: String = "%s#%d" % [str(_screen.get("_battle_signature")), int(_screen.state.get("turn", 0))]
		if turn_key != _sounded:
			_sounded = turn_key
			if not DeepUi.headless() and DeepSoundBank.known(SOUND):
				DeepAudio.play(SOUND, {"volume": 0.6})

static func _key_of(state: Dictionary, me: Dictionary) -> String:
	## Everything a reading reads, in one string: the turn, the laws, the hand and the rail as they
	## stand, the delver's health, Block and statuses, and every creature's.
	var parts: Array = [int(state.get("turn", 0)), state.get("laws", []), me.get("hand", []), str(me.get("target", "")), int(me.get("hp", 0)), int(me.get("max_hp", 0)),
		int(me.get("block", 0)), me.get("statuses", {}), me.get("rail", []).map(func(s: Variant) -> String: return str(s.get("id", "")) + ":" + str(s.get("carat", "")) if s is Dictionary else "-"),
		me.get("buried", []), me.get("clouded", []), int(me.get("rerolls", 0)), int(me.get("eligible_turn", 1)), state.get("pets", []).size()]
	for foe in state.get("enemies", []):
		parts.append([str(foe.get("id", "")), int(foe.get("hp", 0)), int(foe.get("block", 0)), foe.get("statuses", {}), foe.get("dice", []).size(),
			int(foe.get("stolen_dice", 0)), int(foe.get("dread_turns", 0)), int(foe.get("dice_upgrade", 0)), bool(foe.get("fallen", false)),
			foe.get("pinned", {}), foe.get("charging", {}), int(foe.get("phase", 0))])
	return str(parts)

# --- the marks themselves ------------------------------------------------------------------------

static func dress_pill(pill: Control, mark: Dictionary) -> void:
	## A move's pill on the desk's tag: its edge and wash in the mark's colour, the glyph on its
	## corner. The pill's hover plate reads the mark from its meta (`on_plate`).
	if pill == null or not is_instance_valid(pill):
		return
	pill.set_meta("deadly", mark)
	var was: Node = pill.get_node_or_null("Deadly")
	if mark.is_empty():
		if was != null:
			was.queue_free()
			pill.remove_child(was)
		return
	var on: PillMark = was as PillMark
	if on == null:
		on = PillMark.new()
		on.name = "Deadly"
		pill.add_child(on)
		if not DeepUi.headless() and pill.is_inside_tree():
			on.modulate.a = 0.0
			on.create_tween().tween_property(on, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	on.kind = str(mark.get("kind", "kill"))
	on.queue_redraw()

static func dress_row(row: Control, mark: Dictionary) -> void:
	## A move's row in the ledger: a wash of the mark's colour, a bar down its left and a tab with
	## its glyph hanging off its left edge. On the phone the row's hold says the words first.
	if row == null or not is_instance_valid(row):
		return
	row.set_meta("deadly", mark)
	row.set_meta("deadly_words", words(mark) if not mark.is_empty() else "")
	var was: Node = row.get_node_or_null("Deadly")
	if mark.is_empty():
		if was != null:
			was.queue_free()
			row.remove_child(was)
		return
	var on: RowMark = was as RowMark
	if on == null:
		on = RowMark.new()
		on.name = "Deadly"
		row.add_child(on)
		if not DeepUi.headless() and row.is_inside_tree():
			on.modulate.a = 0.0
			on.create_tween().tween_property(on, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	on.set_mark(mark)

class PillMark extends Control:
	## Drawn over a pill, out past its content rect to the pill's own edge (a PanelContainer lays
	## its children inside its margins): the wash, the edge (with a glow when it kills), and the
	## glyph in a ring on the top right corner.
	var kind: String = "kill"
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		item_rect_changed.connect(queue_redraw)
	func _draw() -> void:
		var pill: Control = get_parent() as Control
		if pill == null:
			return
		var whole := Rect2(-position, pill.size)
		var style: StyleBox = pill.get_theme_stylebox("panel")
		var outline: PackedVector2Array = (style as DeepUi.PosterBox).shape(whole) if style is DeepUi.PosterBox else PackedVector2Array([whole.position, Vector2(whole.end.x, whole.position.y), whole.end, Vector2(whole.position.x, whole.end.y)])
		var tone: Color = TONES.get(kind, DeepUi.BAD)
		var edge: Color = EDGES.get(kind, DeepUi.BAD)
		draw_colored_polygon(outline, Color(tone, 0.34 if kind == "kill" else 0.16))
		var ring := outline.duplicate()
		ring.append(outline[0])
		if kind == "kill":
			draw_polyline(ring, Color(tone, 0.35), 7.0, true)
		draw_polyline(ring, edge, 2.0, true)
		## The glyph's ring on the top right corner.
		var radius: float = 9.0
		var at := Vector2(whole.end.x - 2.0, whole.position.y + 1.0)
		draw_circle(at, radius + 2.0, DeepUi.INK)
		draw_circle(at, radius, tone)
		var glyph: Texture2D = GemIcons.texture(str(GLYPHS.get(kind, "skull")), GemIcons.baked_size(12.0))
		if glyph != null:
			draw_texture_rect(glyph, Rect2(at - Vector2(6, 6), Vector2(12, 12)), false, ON_TONE.get(kind, Color.WHITE))

class RowMark extends Control:
	## Drawn over a ledger row (its content rect, out to the row's own edge): a wash of the mark's
	## colour fading off to the right and a bar down the left; with a tab off the row's left edge,
	## in the ledger's margin, carrying the glyph. On the desk the tab says the words on a hover.
	var kind: String = "kill"
	var mark: Dictionary = {}
	var tab: Control = null
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab = Control.new()
		tab.name = "Tab"
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE if DeepUi.phone else Control.MOUSE_FILTER_STOP
		tab.draw.connect(_draw_tab)
		add_child(tab)
		if not DeepUi.phone:
			Tips.attach(tab, func() -> Control: return Plates.words(str(mark.get("move", "")), DeadlyWords.of(mark), "", EDGES.get(kind, DeepUi.BAD)), {"tone": EDGES.get(kind, DeepUi.BAD)})
		## Laid out by the row (a lit row's margin moves it without a new size): placed and drawn again.
		item_rect_changed.connect(func() -> void:
			_place()
			queue_redraw())
	func set_mark(value: Dictionary) -> void:
		mark = value
		kind = str(value.get("kind", "kill"))
		_place()
		queue_redraw()
		tab.queue_redraw()
	func _px(desk: float) -> float:
		return DeepUi.pt(desk * 0.5) if DeepUi.phone else desk
	func _place() -> void:
		## The tab: in the ledger's left margin, level with the row's first line.
		var row: Control = get_parent() as Control
		if row == null:
			return
		var tall: float = minf(row.size.y, _px(24.0))
		var wide: float = _px(16.0)
		tab.position = Vector2(-position.x - wide - _px(2.0), -position.y + maxf(0.0, minf(row.size.y * 0.5, _px(20.0)) - tall * 0.5))
		tab.size = Vector2(wide, tall)
	func _draw() -> void:
		var row: Control = get_parent() as Control
		if row == null:
			return
		var whole := Rect2(-position, row.size)
		var tone: Color = TONES.get(kind, DeepUi.BAD)
		var reach: float = whole.size.x * 0.75
		var wash := PackedVector2Array([whole.position, Vector2(whole.position.x + reach, whole.position.y),
			Vector2(whole.position.x + reach, whole.end.y), Vector2(whole.position.x, whole.end.y)])
		var a: float = 0.24 if kind == "kill" else 0.16
		draw_polygon(wash, PackedColorArray([Color(tone, a), Color(tone, 0.0), Color(tone, 0.0), Color(tone, a)]))
		## The bar stands in the ledger's margin, clear of the row's words, the tab hanging off it.
		draw_rect(Rect2(whole.position.x - _px(6.0), whole.position.y + 1.0, _px(4.0), whole.size.y - 1.0), tone)
	func _draw_tab() -> void:
		var r := Rect2(Vector2.ZERO, tab.size)
		var lean: float = r.size.y * 0.2
		var shape := PackedVector2Array([Vector2(lean, 0), Vector2(r.size.x, 0), Vector2(r.size.x - lean, r.size.y), Vector2(0, r.size.y)])
		tab.draw_colored_polygon(shape, TONES.get(kind, DeepUi.BAD))
		var edge: float = minf(r.size.x, r.size.y) * 0.66
		var glyph: Texture2D = GemIcons.texture(str(GLYPHS.get(kind, "skull")), GemIcons.baked_size(edge))
		if glyph != null:
			tab.draw_texture_rect(glyph, Rect2((r.size - Vector2(edge, edge)) * 0.5, Vector2(edge, edge)), false, ON_TONE.get(kind, Color.WHITE))

class DeadlyWords:
	## The words for a mark, from inside the drawn marks (an inner class cannot call the script's
	## own static functions by bare name).
	static func of(mark: Dictionary) -> String:
		var script: GDScript = load("res://view/battle/deadly_marks.gd")
		return str(script.call("words", mark))

class TagStrip extends Control:
	## The phone's tag has no pills: one strip after its health says the creature has a deadly face,
	## in the colour of the worst of them, its glyph on it. A hold on it lists them with their words;
	## a tap on it targets the creature as a tap on the tag does.
	var kind: String = "kill"
	var marks: Dictionary = {}
	var title: String = ""
	signal tapped
	func _init() -> void:
		name = "DeadlyStrip"
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(DeepUi.pt(22.0), DeepUi.pt(13.0))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Tips.attach(self, func() -> Control: return _plate())
		gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				if not Tips.held(self):
					tapped.emit()
				accept_event())
		DeepUi.finger_reach(self)
	func _plate() -> Control:
		var script: GDScript = load("res://view/battle/deadly_marks.gd")
		return script.call("list_plate", title, marks)
	func set_marks(value: Dictionary, named: String) -> void:
		marks = value
		title = named
		var script: GDScript = load("res://view/battle/deadly_marks.gd")
		kind = str(script.call("worst", value))
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var lean: float = r.size.y * 0.3
		var shape := PackedVector2Array([Vector2(lean, 0), Vector2(r.size.x, 0), Vector2(r.size.x - lean, r.size.y), Vector2(0, r.size.y)])
		draw_colored_polygon(shape, TONES.get(kind, DeepUi.BAD))
		var edge: float = r.size.y * 0.78
		var glyph: Texture2D = GemIcons.texture(str(GLYPHS.get(kind, "skull")), GemIcons.baked_size(edge))
		if glyph != null:
			draw_texture_rect(glyph, Rect2((r.size - Vector2(edge, edge)) * 0.5, Vector2(edge, edge)), false, ON_TONE.get(kind, Color.WHITE))
