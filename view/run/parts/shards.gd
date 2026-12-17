extends RefCounted
## Birthstone shards down the mine (December 17, 2026; docs/SHARDS.md, mocks
## build/lore/page11/img/shards_*.jpg): everything a run shows of a sleeping delver's stone.
##
## - A piece found (`sync`, `heard`): the pieces the rules found for this player (`state.shards_found`,
##   an event's `shards`) are given to this player's own profile and saved the moment they arrive
##   (`DeepProfile.take_shards`, which gives nothing twice); each one new rings out where it was found
##   (`ShardMarks.Ring`) and its card waits in line with the run's other news (`show_card`).
## - The shard rock in a vein: its plate (`chip`), its bill once cracked (`bill`, `bill_lines`), and on
##   the phone that bill pinned over it (`sync_tag`). The rock itself is view/battle/vein_face.gd's.
## - The run's end: a row on the haul card for each stone a piece of was found (`end_rows`).
## - The fork's map: the pips of this player's sleepers on their halls' plates (`plate_pips`, used by
##   view/inspect/conquest_sheet.gd).
##
## What is said is static (the words, the rock, the rows, the pips), so the conquest sheet and the
## suites use it without a screen; what needs the screen reaches it through `_screen`.

## The screen this part belongs to (view/run/descent_screen.gd), untyped as the other parts keep it.
var _screen

const ShardMarks = preload("res://view/run/shard_marks.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
## The workshop's drawing of a sleeper's stone in its three pieces (`Roster.ShardStone`: the boss's
## the top, the vein's the foot left, the elite's the foot right), on the piece's card too.
const Roster = preload("res://view/home/roster.gd")

const PORTRAITS: String = "res://view/creatures/portraits/"
const PIECES: int = 3
## Under every piece's card (the owner's words, docs/SHARDS.md).
const KEPT: String = "Kept at the workshop already, even if this run is lost."
const NUMBER_WORDS: Array = ["No", "One", "Two", "Three", "Four", "Five", "Six"]
## How long after a piece comes out of a vein its card may rise (the ring has the room first), and
## how long after a fight's last blow its ring comes up (the creature falls first).
const VEIN_WAIT: float = 0.55
const FIGHT_WAIT: float = 0.9
const CARD_AFTER_RING: float = 2.2
## A press within this long of the card rising is the press that was already on its way, not one
## at the card.
const CARD_GRACE: float = 0.35
## How much of its stage the card's stone (`Roster.ShardStone`) is given.
const STONE_ROOM: float = 0.66

## () -> Dictionary, the profile pieces are given to, and () -> void, how it is saved. Unset, the
## part asks whatever holds the screen (the app) for its `profile` and saves it through its `saves`.
var profile_provider: Callable = Callable()
var saver: Callable = Callable()

## The card up over the room, and the pinned bill over a cracked shard rock on the phone.
var _card: Control = null
var _tag: PanelContainer = null
## What each fight a piece came out of was, by the piece's key (the elite's name and key): said on
## its card and its row at the run's end.
var _foes: Dictionary = {}
## The pieces this screen has already rung for, this run (a state shown twice rings once).
var _rung: Dictionary = {}

func _init(screen) -> void:
	_screen = screen

# --- the profile ----------------------------------------------------------------------------------

func _holder() -> Node:
	var node: Node = _screen.get_parent()
	while node != null:
		if node.get("profile") is Dictionary:
			return node
		node = node.get_parent()
	return null

func profile() -> Variant:
	## The player's own profile, or null where there is none to give a piece to.
	if profile_provider.is_valid():
		return profile_provider.call()
	var holder: Node = _holder()
	return holder.get("profile") if holder != null else null

func _save() -> void:
	if saver.is_valid():
		saver.call()
		return
	var holder: Node = _holder()
	var saves: Variant = holder.get("saves") if holder != null else null
	if saves is Object and (saves as Object).has_method("save_profile"):
		saves.save_profile(holder.get("profile"))

# --- the words --------------------------------------------------------------------------------------

static func name_of(character: String) -> String:
	return str(DeepContent.character(character).get("name", character.capitalize()))

static func whose(character: String) -> String:
	## "Vesper's".
	var named: String = name_of(character)
	return named + ("'" if named.ends_with("s") else "'s")

static func hall_words(mine: String) -> String:
	## "the Seeps" in the middle of a line.
	var named: String = DeepContent.mine_name(mine)
	return "the " + named.substr(4) if named.begins_with("The ") else named

static func title_words(character: String, count: int) -> String:
	## The card's title: "A piece of Vesper's stone", or with the third "Vesper's stone is whole".
	if count >= PIECES:
		return "%s stone is whole" % whose(character)
	return "A piece of %s stone" % whose(character)

static func found_words(count: int, mine: String) -> String:
	## "2 of 3 · found in the Seeps".
	return "%d of %d · found in %s" % [count, PIECES, hall_words(mine)]

static func stone_words(character: String) -> String:
	## "Vesper's Birthstone · Thousand Cuts".
	var stone: Dictionary = DeepStone.birthstone(character)
	var named: String = str(stone.get("name", "")) if not stone.is_empty() else ""
	return "%s Birthstone" % whose(character) + (" · %s" % named if not named.is_empty() else "")

static func next_words(character: String, count: int) -> String:
	## What the pieces found come to: how many more wake them, or that the stone is whole.
	if count >= PIECES:
		return "Wake %s at the workshop, however this run ends." % name_of(character)
	var left: int = PIECES - count
	return "%s more %s %s." % [str(NUMBER_WORDS[left]) if left < NUMBER_WORDS.size() else str(left), "piece wakes" if left == 1 else "pieces wake", DeepContent.character_title(character)]

static func pieces_words(count: int) -> String:
	return "%d of %d pieces" % [count, PIECES]

static func boss_of(mine: String) -> String:
	return str(DeepContent.mine(mine).get("boss", ""))

static func creature_name(key: String) -> String:
	return str(DeepContent.creature(key).get("name", key.capitalize())) if not key.is_empty() else ""

static func lower_the(text: String) -> String:
	## "The Lock-Keeper" in the middle of a line: "the Lock-Keeper".
	return "the " + text.substr(4) if text.begins_with("The ") else text

static func source_words(piece: Dictionary, foe: Dictionary = {}) -> Array:
	## Where a piece came from, for its card: [what, its line, the creature pictured or ""].
	var mine: String = str(piece.get("mine", ""))
	var hall: String = hall_words(mine)
	match str(piece.get("source", "")):
		"boss":
			var boss: String = boss_of(mine)
			return [creature_name(boss) if not boss.is_empty() else "Its boss", "%s boss, beaten for the first time." % Keystones.of_mine(hall.capitalize() if hall.begins_with("the ") else hall), boss]
		"elite":
			var named: String = str(foe.get("name", ""))
			if named.is_empty():
				return ["An elite fight", "Won in %s." % hall, ""]
			return [named, "An elite, beaten in %s." % hall, str(foe.get("key", ""))]
		_:
			return ["A shard rock", "Cracked open in a vein of %s." % hall, ""]

static func from_words(piece: Dictionary, foe: Dictionary = {}) -> String:
	## Where a piece came from, in a few words: "a vein", "the Lock-Keeper", "an elite".
	match str(piece.get("source", "")):
		"boss":
			var boss: String = boss_of(str(piece.get("mine", "")))
			return lower_the(creature_name(boss)) if not boss.is_empty() else "its boss"
		"elite":
			var named: String = str(foe.get("name", ""))
			return lower_the(named) if not named.is_empty() else "an elite"
		_:
			return "a vein"

static func missing_words(source: String) -> String:
	## A piece still to find, on the fork's tip.
	match source:
		"boss": return "its boss beaten for the first time"
		"elite": return "an elite fight won there"
		_: return "a shard rock in one of its veins"

static func card_words(piece: Dictionary, foe: Dictionary = {}) -> Dictionary:
	## Everything a piece's card says, worked out before it is drawn.
	var character: String = str(piece.get("character", ""))
	var count: int = clampi(int(piece.get("count", 1)), 1, PIECES)
	var mine: String = str(piece.get("mine", DeepProfile.shard_hall(character)))
	## The pieces found when this one was (the stone on the card lights them, a piece a source).
	var sources: Array = piece.get("sources", [str(piece.get("source", ""))])
	return {"character": character, "count": count, "source": str(piece.get("source", "")), "sources": sources.duplicate(), "title": title_words(character, count),
		"found": found_words(count, mine), "stone": stone_words(character), "pieces": pieces_words(count), "next": next_words(character, count),
		"from": source_words(piece, foe), "kept": KEPT}

static func tip_words(entry: Dictionary, mine: String) -> Array:
	## The fork's pips said in full: [title, words].
	var character: String = str(entry.get("character", ""))
	var missing: Array = entry.get("missing", [])
	var found: int = clampi(PIECES - missing.size(), 0, PIECES)
	var said: Array = missing.map(func(s: Variant) -> String: return missing_words(str(s)))
	return ["%s stone" % whose(character), "%s sleeps until the stone is whole. Still to find in %s: %s." % [name_of(character), hall_words(mine), DeepUi.series(said)]]

# --- a piece found ------------------------------------------------------------------------------------

static func found_in(run: Dictionary) -> Array:
	## Every piece this run has found, for anyone (`state.shards_found`).
	return DeepDescent.shards_found(run).filter(func(p: Variant) -> bool: return p is Dictionary)

static func mine_of_run(run: Dictionary, player_id: String) -> Array:
	## The pieces this run found for one player, in the order they were found.
	return found_in(run).filter(func(p: Dictionary) -> bool:
		var to: Variant = p.get("to", null)
		return not to is Array or (to as Array).has(player_id))

static func piece_key(piece: Dictionary) -> String:
	return "%s|%s" % [str(piece.get("character", "")), str(piece.get("source", ""))]

static func in_event(event: Variant, out: Array = [], depth: int = 0) -> Array:
	## The pieces an event carries (its `shards`, a `shard` event, the chamber it entered).
	if not event is Dictionary or depth > 3:
		return out
	var said: Dictionary = event
	if str(said.get("kind", "")) == "shard" and said.has("character"):
		out.append(said)
	for listed in [said.get("shards", null)]:
		if listed is Array:
			for piece in listed:
				if piece is Dictionary and (piece as Dictionary).has("character"):
					out.append(piece)
	for inner in ["entered", "settle", "event"]:
		if said.get(inner, null) is Dictionary:
			in_event(said[inner], out, depth + 1)
	return out

func reset() -> void:
	## A run sat down to (the screen's `bind`): nothing of the last one is owed.
	_rung = {}
	_foes = {}
	close_card()
	close_tag()

func heard(event: Dictionary) -> void:
	## An event from the host: the fight it settled is remembered (an elite's piece names it), and
	## any piece it carries for this player is given at once.
	var pieces: Array = in_event(event)
	if pieces.is_empty():
		return
	_take(pieces)

func sync() -> void:
	## Every state the screen is shown: whatever the run has found for this player and the profile
	## does not have yet is given now (`take_shards` gives nothing twice).
	var run: Dictionary = _screen.run
	if run.is_empty():
		return
	var found: Array = found_in(run)
	if not found.is_empty():
		_take(found)
	## Away from the rock (walked on, a fight, a held page) its pinned bill goes; at the rock the
	## vein's page pins it (`sync_tag`).
	if not _at_rock():
		close_tag()

func _take(pieces: Array) -> void:
	var book: Variant = profile()
	if not book is Dictionary:
		return
	var me_id: String = str(_screen.local_id)
	var fresh: Array = DeepProfile.take_shards(book, pieces, me_id)
	if fresh.is_empty():
		return
	_save()
	for piece in fresh:
		## Which pieces of that stone were found once this one was: the profile keeps them in the
		## order found, and this one is its `count`th.
		var had: Variant = book.get("shards", {}).get(str(piece.get("character", "")), [])
		piece.sources = (had as Array).slice(0, int(piece.get("count", 1))) if had is Array else [str(piece.get("source", ""))]
		_found(piece)

func _found(piece: Dictionary) -> void:
	## One piece new to this player: rung where it came out, and its card put in line.
	var run: Dictionary = _screen.run
	var key: String = piece_key(piece)
	if _rung.has(key):
		return
	_rung[key] = true
	var source: String = str(piece.get("source", ""))
	if source in ["boss", "elite"]:
		_foes[key] = _foe_of(source)
	var wait: float = VEIN_WAIT if source == "vein" else FIGHT_WAIT
	var at: Vector2 = _ring_at(piece)
	## Given only as the run ends (a resync, a rejoin): the haul card's row says it, nothing rings.
	if str(run.get("phase", "")) in ["over", "salvage"]:
		return
	_screen._later(wait, func() -> void: ring(piece, at))
	_screen._news.append({"run_id": str(run.get("run_id", "")), "kind": "shard", "piece": piece.duplicate(true), "foe": _foes.get(key, {}),
		"after": Time.get_ticks_msec() + int((wait + CARD_AFTER_RING) * 1000.0)})

func _foe_of(source: String) -> Dictionary:
	## The creature a fight's piece came out of: its boss, or the strongest of an elite fight.
	var fight: Dictionary = _screen._last_battle if _screen._last_battle is Dictionary else {}
	var best: Dictionary = {}
	for foe in fight.get("enemies", []):
		if not foe is Dictionary:
			continue
		if best.is_empty() or (source == "boss" and bool(foe.get("warden", false))) or int(foe.get("max_hp", 0)) > int(best.get("max_hp", 0)):
			best = foe
	return {"name": str(best.get("name", "")), "key": str(best.get("key", ""))} if not best.is_empty() else {}

func foe_of(piece: Dictionary) -> Dictionary:
	return _foes.get(piece_key(piece), {})

# --- the ring -----------------------------------------------------------------------------------------

func _ring_at(piece: Dictionary) -> Vector2:
	## Where a piece rings out, on the screen: its shard rock in a vein, or over the fight's floor.
	var area: Vector2 = _screen.size
	if str(piece.get("source", "")) == "vein" and _screen._stage != null:
		var vein: Dictionary = _screen.run.get("chamber", {}).get("vein", _screen._last_chamber.get("vein", {}))
		for spot in vein.get("spots", []):
			if str(spot.get("kind", "")) == "shard" and str(spot.get("character", piece.get("character", ""))) == str(piece.get("character", "")):
				var box: Rect2 = _screen._stage.pick_rect("spot:%d" % int(spot.get("index", 0)))
				if box.has_area():
					return box.get_center() + _screen._stage.global_position - _screen.global_position - Vector2(0.0, box.size.y * 0.6)
	return Vector2(area.x * 0.5, area.y * 0.4)

func ring(piece: Dictionary, at: Vector2) -> void:
	## The piece hangs where it came out, ringing, and a tag says whose it is.
	if _screen == null or not is_instance_valid(_screen) or not _screen.is_inside_tree():
		return
	var old: Node = _screen.find_child("ShardRing", false, false)
	if old != null:
		old.name = "ShardRingGone"
		old.queue_free()
	var edge: float = DeepUi.pt(64) if DeepUi.phone else 128.0
	var shown := ShardMarks.Ring.new(str(piece.get("character", "")), title_words(str(piece.get("character", "")), 0), at, edge)
	var key: Variant = _screen._way_out_key
	if key is Control and is_instance_valid(key) and (key as Control).is_visible_in_tree():
		var box: Rect2 = (key as Control).get_global_rect()
		shown.avoid.append(Rect2(box.position - _screen.global_position, box.size))
	_screen.add_child(shown)
	shown.set_meta("piece", piece_key(piece))
	DeepAudio.play("crown_chime", {"volume": 0.8})
	DeepAudio.play("flawless_glint", {"volume": 0.7})
	if DeepUi.headless():
		## (No tweens headless: it goes on the clock instead. The screen's `_later` runs at once there.)
		## (By a weak reference: a ring put away before the timer ends would leave the timer a
		## freed capture, which the engine logs as an error.)
		var held: WeakRef = weakref(shown)
		_screen.get_tree().create_timer(ShardMarks.Ring.HOLD).timeout.connect(func() -> void:
			var still: Object = held.get_ref()
			if still != null and is_instance_valid(still):
				(still as Node).queue_free())

# --- the card -----------------------------------------------------------------------------------------

func card() -> Control:
	return _card if _card != null and is_instance_valid(_card) and not bool(_card.get_meta("closing", false)) else null

func close_card() -> void:
	if _card != null and is_instance_valid(_card):
		## Its name goes with it at once: the next card is found by it.
		_card.name = "ShardCardGone"
		_card.set_meta("closing", true)
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DeepUi.headless() or not _card.is_inside_tree():
			_card.visible = false
			_card.queue_free()
		else:
			var held: Control = _card
			var out := held.create_tween()
			out.tween_property(held, "modulate:a", 0.0, 0.14)
			out.tween_callback(held.queue_free)
	_card = null

static func ready_to_tell(item: Dictionary) -> bool:
	## A piece's card waits for its ring to have the room first.
	return Time.get_ticks_msec() >= int(item.get("after", 0))

func show_card(item: Dictionary) -> void:
	## The piece's card over the room (the fanfare frame): put away by Go on, Enter, Space, Escape
	## or a press anywhere.
	close_card()
	Tips.hide_all()
	var piece: Dictionary = item.get("piece", {})
	_card = Card.new(card_words(piece, item.get("foe", {})), close_card)
	_screen.add_child(_card)
	DeepAudio.play("unlock")
	if int(piece.get("count", 0)) >= PIECES:
		DeepAudio.play("grade_peerless", {"volume": 0.7})

class Card extends Control:
	## The piece's card (mocks shards_card_d/p, shards_whole_d/p): ink over the room with rays in the
	## stone's light, the title and its line over an ink plate, and under it Go on. On the plate, the
	## stone in three pieces at the left (the new one glowing), and at the right: whose Birthstone it
	## is, the pips and "2 of 3 pieces", what the pieces come to, where this one came from, and that
	## it is kept. The phone puts the line under the title on the plate as its eyebrow.
	var said: Dictionary = {}
	var done: Callable = Callable()
	var tone: Color = Color.WHITE
	var plate: PanelContainer = null
	var stone: Control = null
	var _age: float = 0.0
	var _rays: Control = null

	func _init(words_said: Dictionary, close: Callable) -> void:
		name = "ShardCard"
		said = words_said
		done = close
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		## Over the strip (5) and a delver's words, under the toasts (20).
		z_index = 10
		var phone: bool = DeepUi.phone
		var character: String = str(said.get("character", ""))
		var count: int = int(said.get("count", 1))
		var sources: Array = said.get("sources", [])
		var whole: bool = count >= PIECES
		var shades: Array = ShardMarks.tones(character)
		tone = shades[0]
		var dim := ColorRect.new()
		dim.name = "Dim"
		dim.color = Color(DeepUi.INK_DEEP, 0.93 if phone else 0.9)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		DeepUi.bleed(dim)
		_rays = Control.new()
		_rays.name = "Rays"
		_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rays.draw.connect(_draw_rays)
		add_child(_rays)
		var centre := CenterContainer.new()
		centre.name = "Centre"
		centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if phone:
			centre.offset_left = DeepUi.safe_left
			centre.offset_right = -DeepUi.safe_right
			centre.offset_bottom = -DeepUi.safe_bottom
		add_child(centre)
		var column := DeepUi.vbox(centre, int(DeepUi.pt(5)) if phone else 14)
		column.name = "Column"
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := DeepUi.facet_name(column, str(said.title), 30 if phone else 50, DeepUi.PAPER, tone.darkened(0.15), HORIZONTAL_ALIGNMENT_CENTER)
		title.name = "Title"
		if not phone:
			var under := DeepUi.label(column, str(said.found), 16, Color("c3cadb"), HORIZONTAL_ALIGNMENT_CENTER)
			under.name = "Found"
		plate = PanelContainer.new()
		plate.name = "Plate"
		var style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		style.line = DeepUi.LINE
		style.line_width = DeepUi.pt(1) if phone else 1.5
		style.content_margin_left = DeepUi.pt(14) if phone else 34.0
		style.content_margin_right = DeepUi.pt(16) if phone else 34.0
		style.content_margin_top = DeepUi.pt(10) if phone else 30.0
		style.content_margin_bottom = DeepUi.pt(10) if phone else 30.0
		plate.add_theme_stylebox_override("panel", style)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(plate)
		var across := DeepUi.hbox(plate, int(DeepUi.pt(16)) if phone else 40)
		across.mouse_filter = Control.MOUSE_FILTER_IGNORE
		## The stone, in its rings of light.
		var edge: float = DeepUi.pt(168) if phone else 380.0
		var stage := Control.new()
		stage.name = "StoneStage"
		stage.custom_minimum_size = Vector2(edge, edge)
		stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.draw.connect(_draw_halo.bind(stage))
		across.add_child(stage)
		## The workshop's own drawing, a piece a source: the same stone the player sees at home.
		## Its picture runs well past its square (the still's art, STONE_ROOM): set at two thirds of the
		## stage, it stands inside the rings and the plate.
		var birth: Dictionary = DeepStone.birthstone(character)
		var square: float = roundf(edge * STONE_ROOM)
		stone = Roster.ShardStone.new(birth, sources, whole, Roster.stone_tone(birth), Vector2(square, square), character)
		stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stone.position = Vector2.ONE * roundf((edge - square) * 0.5)
		stone.size = Vector2(square, square)
		stage.add_child(stone)
		## The words.
		var words := DeepUi.vbox(across, int(DeepUi.pt(4)) if phone else 12)
		words.name = "Words"
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var wide: float = (get_viewport_rect_width() - DeepUi.safe_left - DeepUi.safe_right - edge - DeepUi.pt(66)) if phone else 450.0
		words.custom_minimum_size.x = wide
		var brow := DeepUi.small_label(words, str(said.found) if phone else str(said.stone), DeepUi.GOLD_HI, Color(0, 0, 0, 0), 11 if phone else 13)
		brow.name = "Eyebrow"
		var count_row := DeepUi.hbox(words, int(DeepUi.pt(8)) if phone else 16)
		count_row.name = "Count"
		count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ShardMarks.pips(count_row, character, sources, DeepUi.pt(20) if phone else 36.0, [str(said.get("source", ""))])
		var pieces_said := DeepUi.facet_name(count_row, str(said.pieces), 22 if phone else 34, DeepUi.PAPER, DeepUi.INK_DEEP)
		pieces_said.name = "Pieces"
		pieces_said.uppercase = false
		pieces_said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var next := DeepUi.wrap(words, str(said.next), 13 if phone else 18, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, wide)
		next.name = "Next"
		next.add_theme_font_override("font", DeepUi.bold_font())
		var source: Array = said.get("from", ["", "", ""])
		if not phone:
			_rule(words, "Where it came from", wide)
		var from := DeepUi.hbox(words, int(DeepUi.pt(8)) if phone else 16)
		from.name = "From"
		from.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var art: float = DeepUi.pt(40) if phone else 72.0
		var shot := Panel.new()
		shot.custom_minimum_size = Vector2(art, art)
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shot.add_theme_stylebox_override("panel", DeepUi.flat(DeepUi.SLATE, Color(0, 0, 0, 0), 0, 0))
		shot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		from.add_child(shot)
		var path: String = PORTRAITS + str(source[2]).to_lower() + ".png"
		if not str(source[2]).is_empty() and ResourceLoader.exists(path):
			var face := TextureRect.new()
			face.texture = load(path)
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			shot.add_child(face)
		else:
			var mark := DeepUi.icon(shot, "pick" if str(said.get("source", "")) == "vein" else "skull", art * 0.5, shades[2])
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.position = Vector2(art * 0.25, art * 0.25)
			mark.size = Vector2(art * 0.5, art * 0.5)
		var from_words := DeepUi.vbox(from, 0 if phone else 2)
		from_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		from_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var what := DeepUi.facet_name(from_words, str(source[0]), 15 if phone else 24, shades[2], DeepUi.INK_DEEP)
		what.name = "What"
		what.uppercase = false
		var line := DeepUi.wrap(from_words, str(source[1]), 11 if phone else 15, Color("b9c0d6"), HORIZONTAL_ALIGNMENT_LEFT, wide - art - (DeepUi.pt(8) if phone else 16.0))
		line.name = "FromLine"
		if not phone:
			_rule(words, "Kept", wide)
		var kept := DeepUi.wrap(words, str(said.kept), 13 if phone else 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, wide)
		kept.name = "Kept"
		kept.add_theme_font_override("font", DeepUi.bold_font())
		## Go on: the one green action.
		var foot := DeepUi.hbox(column, 12)
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var go: Button = DeepUi.primary(foot, "check", "Go on", _go_on, 14 if phone else 18)
		go.name = "GoOn"
		## In the display face, leaning, as the mock's: the one way on.
		go.add_theme_font_override("font", DeepUi.display_font())
		DeepUi.set_text_size(go, 17 if phone else 28)
		go.add_theme_constant_override("icon_max_width", int(DeepUi.pt(14)) if phone else 26)
		go.custom_minimum_size = Vector2(DeepUi.pt(160), DeepUi.pt(40)) if phone else Vector2(240.0, 66.0)
		DeepUi.finger_reach(go)

	func get_viewport_rect_width() -> float:
		## The screen's width before the card is in the tree (the phone's canvas is fixed).
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			var shown: Vector2 = tree.root.get_visible_rect().size
			if DeepUi.phone:
				return float(DeepUi.PHONE_CANVAS.x)
			return shown.x
		return 1600.0

	static func _rule(parent: Node, text: String, wide: float) -> void:
		## A small heading with a rule running on after it (the mock's WHERE THE LAST PIECE IS ——).
		var row := DeepUi.hbox(parent, 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size.x = wide
		var said := DeepUi.small_label(row, text, Color("9aa3bd"), Color(0, 0, 0, 0), 12)
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rule := ColorRect.new()
		rule.color = DeepUi.LINE
		rule.custom_minimum_size = Vector2(0, 1.5)
		rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rule)

	func _ready() -> void:
		if DeepUi.headless():
			return
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
		var column: Control = find_child("Column", true, false)
		if column != null:
			DeepUi.pop_in(column, 0.0, 0.9, 0.3)

	func _process(delta: float) -> void:
		_age += delta
		if _rays != null:
			_rays.queue_redraw()

	func stone_centre() -> Vector2:
		## Where the stone stands, in the card's own space: the rays come from it.
		if stone != null and is_instance_valid(stone) and stone.is_inside_tree() and stone.size.x > 0.0:
			return stone.get_global_rect().get_center() - get_global_rect().position
		return size * Vector2(0.38, 0.45)

	func _draw_rays() -> void:
		var centre: Vector2 = stone_centre()
		var reach: float = size.length()
		for i in range(14):
			var angle: float = _age * 0.12 + TAU * float(i) / 14.0
			var width: float = 0.08 + 0.03 * sin(_age * 1.3 + float(i))
			var a := centre + Vector2.from_angle(angle - width) * reach
			var b := centre + Vector2.from_angle(angle + width) * reach
			_rays.draw_colored_polygon(PackedVector2Array([centre, a, b]), Color(tone, 0.07))
		var core: float = (DeepUi.pt(420) if DeepUi.phone else 760.0) * (1.0 + 0.05 * sin(_age * 2.0))
		_rays.draw_texture_rect(DeepUi.glow_texture(), Rect2(centre - Vector2(core, core) * 0.5, Vector2(core, core)), false, Color(tone, 0.22))

	func _draw_halo(stage: Control) -> void:
		## Two rings about the stone, as the mock's, and a glow behind the piece just found. Whole, the
		## workshop's stone rings by itself.
		var mid: Vector2 = stage.size * 0.5
		var r: float = minf(stage.size.x, stage.size.y) * 0.5
		var width: float = maxf(1.5, r * 0.012)
		if int(said.get("count", 1)) >= PIECES:
			return
		var corners: Array = Roster.ShardStone.PIECES.get(str(said.get("source", "")), [])
		if not corners.is_empty():
			var unit := Vector2.ZERO
			for corner in corners:
				unit += corner
			unit /= float(corners.size())
			var reach: float = minf(stage.size.x, stage.size.y) * STONE_ROOM * 0.86
			var at: Vector2 = mid - Vector2(reach, reach) * 0.5 + unit * reach
			var glow: float = reach * 0.75
			stage.draw_texture_rect(DeepUi.glow_texture(), Rect2(at - Vector2(glow, glow) * 0.5, Vector2(glow, glow)), false, Color(tone.lightened(0.3), 0.55))
		stage.draw_arc(mid, r * 0.98, 0.0, TAU, 96, Color(tone.lightened(0.4), 0.3), width, true)
		stage.draw_arc(mid, r * 0.8, 0.0, TAU, 96, Color(tone.lightened(0.4), 0.45), width, true)

	func _go_on() -> void:
		if bool(get_meta("closing", false)):
			return
		if done.is_valid():
			done.call()

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			accept_event()
			if _age >= CARD_GRACE or DeepUi.headless():
				_go_on()

	func _input(event: InputEvent) -> void:
		if bool(get_meta("closing", false)) or not is_visible_in_tree():
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE, KEY_BACK, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				if _age >= CARD_GRACE or DeepUi.headless():
					_go_on()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed:
			_go_on()
			get_viewport().set_input_as_handled()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_on()

# --- the shard rock in a vein -----------------------------------------------------------------------

static func rock(run: Dictionary) -> Dictionary:
	## The shard rock of the vein the party stands at: {spot, character, mine, cracked, left, freed}
	## (`DeepDescent.shard_rock`). {} where the vein has none.
	return DeepDescent.shard_rock(run)

static func cracked_spot(spot: Dictionary) -> bool:
	return bool(spot.get("cracked", false)) or int(spot.get("struck", 0)) > 0

static func stuck(run: Dictionary) -> bool:
	## A shard rock cracked open and its piece not out yet.
	var found: Dictionary = rock(run)
	return not found.is_empty() and bool(found.cracked) and not bool(found.freed)

static func bill(run: Dictionary, unit_id: String) -> Dictionary:
	## What freeing the cracked shard rock costs this player from here, as the key rock's bill is
	## said (`DeepDescent.shard_bill`): {swings, costs, total, pays, floor}. {} until it has cracked,
	## and once its piece is out.
	return DeepDescent.shard_bill(run, unit_id)

static func stuck_words(character: String, left: int) -> String:
	## The vein's line once the shard rock has cracked.
	return "A piece of %s stone is stuck fast in the rock. %s more %s it." % [whose(character), Keystones.count_words(left).capitalize(), "swing frees" if left == 1 else "swings free"]

static func legend_words(character: String) -> String:
	return "The piece of %s stone: every swing at it costs the vein's own price, still climbing. A swing there is never refused: at worst it leaves you at 1 HP." % whose(character)

func chip(box: VBoxContainer, spot: Dictionary) -> bool:
	## What the room's plate says of the shard rock under the pointer. Before its first swing only
	## what it looks like; cracked, whose piece it is and its bill.
	var run: Dictionary = _screen.run
	var unit: Dictionary = _screen.me()
	var character: String = str(spot.get("character", ""))
	if not cracked_spot(spot):
		var title_row := DeepUi.hbox(box, 8)
		DeepUi.icon(title_row, "ore", 20, ShardMarks.tones(character)[2])
		DeepUi.title(title_row, "Glowing rock", 18, ShardMarks.tones(character)[2])
		DeepUi.label(box, "Something in it gives off a light of its own.", 13, DeepUi.MUTED)
		var cost: int = DeepDescent.swing_cost(run, unit)
		DeepUi.stat(box, "heart", "this swing costs %s" % ("nothing" if cost <= 0 else "%d health" % cost), DeepUi.BAD if cost > 0 else DeepUi.GOOD, 12)
		DeepUi.label(box, "Click to strike.", 12, DeepUi.DIM)
		return true
	bill_lines(box, character, bill(run, str(unit.get("id", ""))), true)
	return true

static func bill_lines(box: VBoxContainer, character: String, said: Dictionary, with_hint: bool) -> void:
	## The cracked shard rock's tag: whose piece, how many swings it still wants, what each will cost
	## and the whole of it, and that a swing here is never refused (as the key rock's says).
	var phone: bool = DeepUi.phone
	var title_row := DeepUi.hbox(box, int(DeepUi.pt(4)) if phone else 8)
	ShardMarks.piece(title_row, character, DeepUi.pt(17) if phone else 26.0)
	var named := DeepUi.title(title_row, "A piece of %s stone" % whose(character), 14 if phone else 20, ShardMarks.tones(character)[2])
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if said.is_empty():
		DeepUi.label(box, "Stuck fast in the rock.", 11 if phone else 14, DeepUi.PAPER).add_theme_font_override("font", DeepUi.bold_font())
		return
	var swings: int = int(said.get("swings", 0))
	var stuck_label := DeepUi.label(box, "Stuck fast · %s" % DeepUi.plural(swings, "more swing", "more swings"), 11 if phone else 14, DeepUi.PAPER)
	stuck_label.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.stat(box, "heart", Keystones.bill_words(said), Color("ff9d8f") if int(said.get("total", 0)) > 0 else DeepUi.GOOD, 11 if phone else 13)
	var floored: bool = bool(said.get("floor", false))
	DeepUi.stat(box, "shield", "Freeing it would leave you at 1 HP" if floored else "Never refused: at worst it leaves you at 1 HP", DeepUi.BAD if floored else ShardMarks.tones(character)[2], 11 if phone else 13)
	if with_hint:
		DeepUi.label(box, "Click to strike.", 12, DeepUi.DIM)

func _at_rock() -> bool:
	var run: Dictionary = _screen.run
	return str(run.get("phase", "")) == "chamber" and str(run.get("chamber", {}).get("kind", "")) in DeepDescent.ROCK_ROOMS \
		and not DeepDescent.in_battle(run) and _screen._hold.is_empty() and not _screen._walking

func close_tag() -> void:
	if _tag != null and is_instance_valid(_tag):
		_tag.name = "ShardTagGone"
		_tag.visible = false
		_tag.queue_free()
	_tag = null

func sync_tag() -> void:
	## The phone has no hover: once the shard rock has cracked its bill is pinned over it until the
	## piece is out (as the key rock's is, Keystones.sync_tag).
	var run: Dictionary = _screen.run
	var found: Dictionary = rock(run)
	if not DeepUi.phone or not _at_rock() or found.is_empty() or not bool(found.cracked) or bool(found.freed) or not _screen.is_inside_tree():
		close_tag()
		return
	close_tag()
	var tag := PanelContainer.new()
	tag.name = "ShardTag"
	var style := DeepUi.poster_box(Color("0a0d18"), ShardMarks.tones(str(found.character))[1], DeepUi.pt(3), DeepUi.pt(4), DeepUi.pt(6))
	tag.add_theme_stylebox_override("panel", style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen._body.add_child(tag)
	_tag = tag
	bill_lines(DeepUi.vbox(tag, int(DeepUi.pt(1))), str(found.character), bill(run, str(_screen.local_id)), false)
	_place_tag.call_deferred(int(found.spot), true)

func _place_tag(spot: int, again: bool) -> void:
	## Beside the rock, on the side with more room, clear of the room's line and of the key rock's
	## own bill where both are pinned.
	if _tag == null or not is_instance_valid(_tag):
		return
	var want: Vector2 = _tag.get_combined_minimum_size()
	_tag.size = want
	var body: Control = _screen._body
	var at: Rect2 = _screen._stage.pick_rect("spot:%d" % spot)
	var origin: Vector2 = _screen._stage.global_position - body.global_position
	var centre: Vector2 = at.get_center() + origin
	var floor_height: float = _screen._run_dock.height() if _screen._run_dock.visible else 0.0
	var left_room: float = centre.x - at.size.x * 0.5 - DeepUi.safe_edge_left
	var right_room: float = body.size.x - DeepUi.safe_edge_right - (centre.x + at.size.x * 0.5)
	var under: float = _screen._cross_hint.get_global_rect().end.y - body.global_position.y + DeepUi.pt(3)
	var x: float = centre.x - want.x * 0.5
	var y: float = under
	if under + want.y > centre.y - at.size.y * 0.5:
		x = centre.x + at.size.x * 0.5 + DeepUi.pt(8) if right_room >= want.x + DeepUi.pt(12) and right_room >= left_room * 0.6 else centre.x - at.size.x * 0.5 - DeepUi.pt(8) - want.x
		y = centre.y - want.y - DeepUi.pt(6)
	x = clampf(x, DeepUi.safe_edge_left + DeepUi.pt(4), maxf(DeepUi.safe_edge_left + DeepUi.pt(4), body.size.x - DeepUi.safe_edge_right - want.x - DeepUi.pt(4)))
	y = clampf(y, under, maxf(under, body.size.y - floor_height - want.y - DeepUi.pt(40)))
	## The key rock's bill, pinned too: this one steps below it.
	var key_tag: Node = body.find_child("KeystoneTag", false, false)
	if key_tag is Control and (key_tag as Control).visible:
		var other: Rect2 = Rect2((key_tag as Control).position, (key_tag as Control).size)
		if other.intersects(Rect2(Vector2(x, y), want).grow(DeepUi.pt(3))):
			y = other.end.y + DeepUi.pt(4)
	_tag.position = Vector2(x, y).round()
	if again and _tag.is_inside_tree():
		_place_tag.call_deferred(spot, false)

# --- the run's end ------------------------------------------------------------------------------------

static func end_groups(run: Dictionary, player_id: String) -> Array:
	## The pieces a run found for one player, a stone at a time in the order its first piece was
	## found: [{character, mine, pieces: [records]}].
	var out: Array = []
	for piece in mine_of_run(run, player_id):
		var character: String = str(piece.get("character", ""))
		var group: Dictionary = {}
		for had in out:
			if str(had.character) == character:
				group = had
		if group.is_empty():
			group = {"character": character, "mine": str(piece.get("mine", DeepProfile.shard_hall(character))), "pieces": []}
			out.append(group)
		group.pieces.append(piece)
	return out

static func row_words(group: Dictionary, count: int, lost: bool, foes: Dictionary = {}) -> Array:
	## A stone's row on the haul card: [whose, the line under it]. "A piece of Vesper's stone",
	## "From the Lock-Keeper · 2 of 3 · kept though the run was lost".
	var pieces: Array = group.get("pieces", [])
	var character: String = str(group.get("character", ""))
	var head: String = "A piece of %s stone" % whose(character)
	if pieces.size() > 1:
		head = "%s pieces of %s stone" % [str(NUMBER_WORDS[pieces.size()]) if pieces.size() < NUMBER_WORDS.size() else str(pieces.size()), whose(character)]
	var froms: Array = pieces.map(func(p: Dictionary) -> String: return from_words(p, foes.get(piece_key(p), {})))
	if DeepUi.phone:
		## The phone's narrow card: the count and that they are kept first, where the line is never
		## cut short; where they came from after (the whole line on a hold).
		return [head, "%d of %d · kept · from %s" % [count, PIECES, DeepUi.series(froms)]]
	return [head, "From %s · %d of %d · %s" % [DeepUi.series(froms), count, PIECES, "kept though the run was lost" if lost else "kept"]]

func end_rows(box: VBoxContainer) -> Control:
	## The haul card's rows (mocks shards_end_d/p): a rule, then a stone a row, its pips, whose it
	## is, where its pieces came from, and that they are kept. Nothing found: nothing added.
	var run: Dictionary = _screen.run
	var groups: Array = end_groups(run, str(_screen.local_id))
	if groups.is_empty():
		return null
	var phone: bool = DeepUi.phone
	var book: Variant = profile()
	var lost: bool = str(run.get("outcome", "")) == "fallen"
	var holder := DeepUi.vbox(box, int(DeepUi.pt(2)) if phone else 4)
	holder.name = "ShardRows"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.color = DeepUi.LINE
	rule.custom_minimum_size = Vector2(0, DeepUi.pt(1) if phone else 1.5)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(rule)
	for group in groups:
		var character: String = str(group.character)
		var count: int = DeepProfile.shard_count(book, character) if book is Dictionary else group.pieces.size()
		if book is Dictionary and DeepProfile.unlocked_characters(book).has(character):
			count = PIECES
		count = clampi(maxi(count, group.pieces.size()), 0, PIECES)
		var said: Array = row_words(group, count, lost, _foes)
		var row := DeepUi.hbox(holder, int(DeepUi.pt(6)) if phone else 12)
		row.name = "Shard_%s" % character
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		## A pip a source, the pieces held lit, this run's glowing.
		var held: Array = DeepProfile.shards(book, character) if book is Dictionary else []
		var this_run: Array = group.pieces.map(func(p: Dictionary) -> String: return str(p.get("source", "")))
		if book is Dictionary and DeepProfile.unlocked_characters(book).has(character):
			held = DeepProfile.SHARD_SOURCES.duplicate()
		for source in this_run:
			if not held.has(source):
				held.append(source)
		ShardMarks.pips(row, character, held, DeepUi.pt(13) if phone else 22.0, this_run)
		var lines := DeepUi.vbox(row, 0)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := DeepUi.label(lines, str(said[0]), 12 if phone else 15, DeepUi.PAPER)
		head.name = "Whose"
		head.add_theme_font_override("font", DeepUi.bold_font())
		var line := DeepUi.label(lines, str(said[1]), 11 if phone else 12, Color("b9c0d6"))
		line.name = "Kept"
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.tooltip_text = "%s\n%s" % [said[0], said[1]]
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		Tips.hold(line, Callable())
	return holder

# --- the fork's map ------------------------------------------------------------------------------------

static func wanted_view(run: Dictionary, book: Dictionary) -> Dictionary:
	## The halls on the map with a sleeper of this player's whose pieces lie there: {mine: {character,
	## found, missing}}. None on a day's dig, which gives none, nor for a player with no profile.
	if book.is_empty() or not run.get("daily", {}).is_empty():
		return {}
	var out: Dictionary = {}
	var wanted: Dictionary = DeepProfile.shards_wanted(book)
	for mine in wanted:
		var entry: Dictionary = wanted[mine]
		var missing: Array = entry.get("missing", [])
		if missing.is_empty():
			continue
		out[str(mine)] = {"character": str(entry.get("character", "")), "missing": missing.duplicate(), "found": PIECES - missing.size()}
	return out

static func plate_pips(plate: Control, entry: Dictionary, mine: String, at: Vector2, named: bool, right: bool = false, pip_px: float = -1.0) -> Control:
	## A hall's pips on its plate at `at` (its right end there, `right`): on a dark pill with the
	## sleeper's name on the desk, alone on the phone. Hover it (hold it on the phone) for whose stone
	## it is and what is still to find; a press on it is still a press on the plate.
	var phone: bool = DeepUi.phone
	var character: String = str(entry.get("character", ""))
	var found: int = int(entry.get("found", 0))
	var pill := PanelContainer.new()
	pill.name = "ShardPips"
	pill.set_meta("character", character)
	pill.set_meta("found", found)
	var style := DeepUi.poster_box(Color(DeepUi.INK_DEEP, 0.86) if named else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, DeepUi.pt(2) if phone else 4.0, 0.0)
	style.content_margin_left = DeepUi.pt(3) if phone else 8.0
	style.content_margin_right = DeepUi.pt(3) if phone else 10.0
	style.content_margin_top = DeepUi.pt(2) if phone else 4.0
	style.content_margin_bottom = DeepUi.pt(2) if phone else 4.0
	pill.add_theme_stylebox_override("panel", style)
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := DeepUi.hbox(pill, int(DeepUi.pt(3)) if phone else 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var missing: Array = entry.get("missing", [])
	var held: Array = DeepProfile.SHARD_SOURCES.filter(func(s: String) -> bool: return not missing.has(s))
	var marks: Control = ShardMarks.pips(row, character, held, pip_px if pip_px > 0.0 else (DeepUi.pt(11) if phone else 17.0))
	## Its size worked out from its parts: placed before the plate is on the screen, a container's
	## own measure is not ready yet, and it grew past a narrow plate's edge after.
	var want := Vector2(marks.custom_minimum_size.x + style.content_margin_left + style.content_margin_right, marks.custom_minimum_size.y + style.content_margin_top + style.content_margin_bottom)
	if named:
		var said := DeepUi.label(row, name_of(character).to_upper(), 11 if phone else 12, ShardMarks.tones(character)[2])
		said.name = "Who"
		said.add_theme_font_override("font", DeepUi.caps_font())
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var px: int = said.get_theme_font_size("font_size")
		var face: Font = said.get_theme_font("font")
		want.x += float(row.get_theme_constant("separation")) + ceilf(face.get_string_size(said.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 2.0
		want.y = maxf(want.y, face.get_height(px) + style.content_margin_top + style.content_margin_bottom)
	plate.add_child(pill)
	var size: Vector2 = pill.get_combined_minimum_size().max(want)
	if phone:
		## Held by a finger: as tall as the least a finger wants, the pips in its middle.
		size.y = maxf(size.y, DeepUi.pt(DeepUi.FINGER_LEAST))
		size.x = maxf(size.x, DeepUi.pt(DeepUi.FINGER_LEAST))
	pill.size = size
	pill.position = (at - Vector2(size.x if right else 0.0, 0.0)).round()
	var said_tip: Array = tip_words(entry, mine)
	var tone: Color = ShardMarks.tones(character)[0]
	Tips.attach(pill, func() -> Control: return Plates.words(str(said_tip[0]), str(said_tip[1]), pieces_words(found), tone), {"tone": tone})
	Tips.hold(pill, Callable())
	pill.set_meta("tip_words", "%s\n%s" % [said_tip[0], said_tip[1]])
	## A finger held on the pips opens their card: the press that lets go after it is not a pick.
	pill.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and Tips.held(pill):
			pill.set_meta("tip_held", false)
			pill.accept_event())
	return pill
