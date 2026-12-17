extends RefCounted
## The lore a player meets down the mine (December 15, 2026; docs/LORE.md section 8). The lines,
## and what a profile has met of them, are the sim's (`DeepLore`, sim/lore.gd); this part is where
## a run shows them, on the desk and on the phone:
##
## - What a delver says: an ink plate rising from their corner of the dock (`SayPlate`), its
##   tail at their face, up for `SAY_HOLD` seconds or until the next press anywhere, which it
##   never takes. Three moments: the first room of a mine the party is seen walking into (the
##   Rift is one), a keystone taken, and the hall with the Rift's door.
## - What is found written down: a paper tag standing in the room (`tag`), which opens a paper
##   note over the room (`Note`). One in each mine's first room, one in the door's hall.
##
## Only the delver this player plays speaks, and both are met into this player's own profile:
## nothing is sent, and nothing is kept in the run. The screen hands the part every state it is
## shown (`sync`); a helper node (`Watch`) gives it each frame and the next press.

## The screen this part belongs to (view/run/descent_screen.gd), untyped as the other parts keep it.
var _screen

const Roster = preload("res://view/home/roster.gd")

## Paper, for what is found written down: a tag and a note are things in the room, not panels of
## the game's. The kit has no token for it (the mockups' #efe6cf), nor for the ink written on it,
## the brown of a note's small line, or the shadow under both.
const PAPER_NOTE := Color("efe6cf")
const NOTE_INK := Color("1b1f2e")
const NOTE_BROWN := Color("7a6a44")
const NOTE_SHADOW := Color(0.02, 0.027, 0.051, 0.85)
## How far a note lies off the level.
const NOTE_TURN: float = -1.3
## How long a delver's words stay up with no press, how soon after they rise a press may put
## them away (the press that brought them up is not that press), and how fast they come and go.
const SAY_HOLD: float = 6.0
const SAY_GRACE: float = 0.3
const SAY_IN: float = 0.16
const SAY_OUT: float = 0.26
## The widest the plate stands and the least, desk (canvas pixels) then phone (points): the
## mockups' 452 and 560 on their 1440 boards. A short line's plate is only as wide as its words.
const SAY_WIDE: Vector2 = Vector2(502.0, 331.0)
const SAY_LEAST: Vector2 = Vector2(200.0, 130.0)
## Its tail: across its root, and how far it reaches.
const TAIL: Vector2 = Vector2(24.0, 14.0)
const TAIL_PT: Vector2 = Vector2(13.0, 7.5)
## Where the tag stands in the room, from the room's top left: desk (canvas pixels) and phone
## (points). The mockups' left side of the room, a third of the way down the screen.
const TAG_SPOT: Vector2 = Vector2(107.0, 275.0)
const TAG_SPOT_PT: Vector2 = Vector2(57.0, 121.0)
## How long the party stands still in a room before its tag comes up.
const TAG_WAIT: float = 0.35
## How far down the screen a note's middle lies.
const NOTE_AT: float = 0.42

## () -> Dictionary, the profile the lines are met into, and () -> void, how it is saved. Unset,
## the part asks whatever holds the screen (the app) for its `profile` and saves it through its
## `saves`, as the app does after any change down the mine.
var profile_provider: Callable = Callable()
var saver: Callable = Callable()

## The run and the mine the party was last seen in, and whether it was seen walking into the
## mine it is in (`sync`).
var _run_seen: String = ""
var _mine_seen: String = ""
var _arriving: bool = false
## Where the party stands, as a key: what stands in a room goes when it changes.
var _room: String = ""
## The moments already asked after this run, by key, and the one still waiting to be said.
var _asked: Dictionary = {}
var _due: Dictionary = {}
## The mine whose keystone is out and waiting on the party's word.
var _key_wait: String = ""
var _watch: Watch = null
var _plate: SayPlate = null
var _plate_age: float = 0.0
var _plate_going: float = -1.0
var _tag: Button = null
## How long the party has stood still in the room with the tag, and when its place was last
## worked out afresh.
var _tag_age: float = 0.0
var _tag_laid: float = -1.0
var _note: Note = null

func _init(screen) -> void:
	_screen = screen

# --- the profile ----------------------------------------------------------------------------------

func _holder() -> Node:
	## Whoever holds the screen and a profile: the app.
	var node: Node = _screen.get_parent()
	while node != null:
		if node.get("profile") is Dictionary:
			return node
		node = node.get_parent()
	return null

func _profile() -> Variant:
	## The player's own profile, or null where there is none to meet a line into.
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

# --- where the party stands ------------------------------------------------------------------------

func reset() -> void:
	## A run sat down to (the screen's `bind`): nothing of the last one stands or is owed.
	_run_seen = ""
	_mine_seen = ""
	_arriving = false
	_asked = {}
	_key_wait = ""
	_leave("")

func sync() -> void:
	## Every state the screen is shown: which room the party stands in, what is owed there, and
	## what no longer belongs. Saying a line waits for the room to be the player's (`tick`).
	var run: Dictionary = _screen.run
	var phase: String = str(run.get("phase", ""))
	if run.is_empty() or phase in ["over", "salvage"] or DeepSparring.is_bout(run):
		_key_wait = ""
		_leave("")
		return
	if _watch == null or not is_instance_valid(_watch):
		_watch = Watch.new()
		_watch.name = "LoreWatch"
		_watch.ticked = tick
		_watch.pressed = _pressed
		_screen.add_child(_watch)
	var id: String = str(run.get("run_id", ""))
	var mine: String = str(run.get("mine", ""))
	var depth: int = int(run.get("depth", 0))
	var head: bool = depth == 0 and phase in ["grubstake", "tunnels"]
	## A mine's first room speaks only to a party the screen saw walk into it: from the shaft
	## head's stakes, down from the mine above, or in a run that opens on it. A run picked up
	## again in a first room has been there before, and one picked up further down never is.
	if id != _run_seen or mine != _mine_seen:
		_arriving = head and (id == _run_seen or phase == "grubstake" or int(run.get("seq", 0)) == 0)
		_run_seen = id
		_mine_seen = mine
	elif not head:
		_arriving = false
	## The boss's hall is one room from its hoard to its ways out; every other phase is its own.
	var room: String = "%s|%s|%s|%d" % [id, mine, "hall" if phase in ["hoard", "landing"] else phase, depth]
	if room != _room:
		_leave(room)
	var place: String = ""
	if head and phase == "tunnels":
		## The first crossroads of a mine: its found line, and a word from whoever walked in.
		place = mine
		if _arriving:
			_ask({"kind": "mine", "mine": mine}, "mine|" + room)
	elif phase in ["hoard", "landing"] and not DeepContent.is_endless(mine) and not DeepDescent.in_battle(run) and _screen._place_of(run).has("door"):
		## The hall with the Rift's door, from the moment its boss is dead: the tag stands by the
		## pedestals already, the word waits for the hall to be the player's.
		place = DeepLore.GATE
		if phase == "landing":
			_ask({"kind": "gate"}, "gate|" + room)
	## A keystone out of its rock waits on the party's word under its card, which takes the
	## middle of the room; whoever cut it speaks once the card has gone and the party holds it.
	var freed: String = str(DeepDescent.keystone_pending(run).get("mine", ""))
	if not freed.is_empty():
		_key_wait = freed
	elif not _key_wait.is_empty():
		if DeepDescent.keystone_state(run, _key_wait) == "taken":
			_ask({"kind": "keystone"}, "key|%s|%s" % [id, _key_wait])
		_key_wait = ""
	_sync_tag(place)

func _ask(moment: Dictionary, key: String) -> void:
	## A moment comes once a run: asked again (the same state shown twice), it is not owed again.
	if _asked.has(key):
		return
	_asked[key] = true
	_due = moment

func _leave(room: String) -> void:
	## The party stands somewhere else: what belonged to the last room goes with it. A line not
	## said by then is not said late, and a tag never pressed is simply not found this run.
	_room = room
	_due = {}
	_drop_plate()
	_close_tag()
	close_note()

func _room_free() -> bool:
	## Whether the room is the player's to look round in: nobody walking or fighting, no scene,
	## no page held up, and nothing standing over it (the bench, a close look, the ask, an
	## appraisal, a beaten mine's sheet, the Hollow's rite, a stone held up over the dock).
	var run: Dictionary = _screen.run
	if run.is_empty() or not _screen.is_visible_in_tree() or _screen._walking or _screen.rift_playing() or DeepDescent.in_battle(run) or not _screen._hold.is_empty():
		return false
	## The gate's still over the screen (view/ui/stills.gd): the delver's Rift line waits for it.
	if load("res://view/ui/stills.gd").showing():
		return false
	if _screen._keys_covered() or note_open() or not DeepDescent.keystone_pending(run).is_empty():
		return false
	for held in [_screen._twin_plate, _screen._find_plate]:
		if held != null and is_instance_valid(held) and (held as Control).is_visible_in_tree():
			return false
	return _screen._run_dock != null and _screen._run_dock.visible

func _head_up() -> bool:
	## The room's head has come up: the party has walked in and stands where it can act.
	var head: Control = _screen._crossroads
	return head != null and head.visible and head.modulate.a > 0.95 and _screen._landing_view.is_empty()

func holds_news() -> bool:
	## Whether a sheet the screen would put up by itself (a beaten mine's, a delver met) waits: a
	## delver has a word first, or is saying it, or a note is being read.
	return not _due.is_empty() or plate() != null or note_open()

# --- each frame, and the next press -----------------------------------------------------------------

func tick(delta: float) -> void:
	if _screen == null or not is_instance_valid(_screen) or not _screen.is_inside_tree():
		return
	if not _screen.is_visible_in_tree():
		## Back in the workshop: nothing is said or placed on a screen nobody sees.
		_drop_plate()
		return
	var free: bool = _room_free()
	if not _due.is_empty() and free and _head_up():
		_speak()
	if plate() != null:
		if not free:
			## A fight, a sheet: the words go at once and do not come back.
			_drop_plate()
		else:
			_plate_age += delta
			if _plate_going < 0.0 and _plate_age >= SAY_HOLD:
				_plate_going = 0.0
			if _plate_going >= 0.0:
				_plate_going += delta
				if _plate_going >= SAY_OUT:
					_drop_plate()
			if plate() != null:
				_plate.modulate.a = clampf(_plate_age / SAY_IN, 0.0, 1.0) if _plate_going < 0.0 else clampf(1.0 - _plate_going / SAY_OUT, 0.0, 1.0)
				_place_plate()
	if tag() != null and _screen._crossroads.visible:
		## It comes up once the party stands still in the room and the room's head is up, and
		## takes no press until it can be seen. While it waits its place is worked out afresh (a
		## few times, and once more as it shows); after, it keeps its place unless something of
		## the room's comes to stand on it.
		var stage: Control = _screen._stage
		var still: bool = _screen._crossroads.modulate.a > 0.6 and not (stage != null and is_instance_valid(stage) and (stage.strolling() or stage.walking()))
		var shown: bool = _tag_age > TAG_WAIT
		if still:
			_tag_age += delta
		_tag.modulate.a = clampf((_tag_age - TAG_WAIT) / 0.22, 0.0, 1.0)
		_tag.mouse_filter = Control.MOUSE_FILTER_STOP if free and still and _tag_age > TAG_WAIT else Control.MOUSE_FILTER_IGNORE
		if still:
			var afresh: bool = (not shown and _tag_age > TAG_WAIT) or (_tag_age <= TAG_WAIT and (_tag_laid < 0.0 or _tag_age - _tag_laid >= 0.12))
			if afresh:
				_tag_laid = _tag_age
			_place_tag(afresh)
	if note_open():
		_note.place()

func _pressed() -> void:
	## The player's next press, wherever it lands: a delver's words step out for it.
	if plate() != null and _plate_going < 0.0 and _plate_age >= SAY_GRACE:
		_plate_going = 0.0

# --- a delver's words -------------------------------------------------------------------------------

func plate() -> SayPlate:
	return _plate if _plate != null and is_instance_valid(_plate) else null

func _speak() -> void:
	## The moment has come: the line this player's delver has for it, if one is still unheard,
	## said once and kept. Whoever is down says nothing, and the moment passes.
	if _screen._run_dock.speaker().is_empty():
		## The dock is not drawn yet: the moment keeps until there is a corner to speak from.
		return
	var moment: Dictionary = _due
	_due = {}
	var unit: Dictionary = _screen.me()
	var who: String = str(unit.get("character", ""))
	var book: Variant = _profile()
	if book == null or who.is_empty() or bool(unit.get("downed", false)):
		return
	var slot: String = DeepLore.due(book, who, moment)
	if slot.is_empty():
		return
	say(who, DeepLore.line(who, slot))
	if DeepLore.hear(book, who, slot):
		_save()

func say(who: String, line: String) -> void:
	## The plate itself, over the dock's left end. Nothing but the delver's name and the line.
	_drop_plate()
	var spot: Dictionary = _screen._run_dock.speaker()
	if spot.is_empty() or line.is_empty():
		return
	## In the delver's own color as their page at home has it (the Birthstone they wear, lit to the
	## kit's level: a stone near black would not show on ink).
	_plate = SayPlate.new(str(DeepContent.character(who).get("name", who.capitalize())), line, Roster.field_tone(DeepStone.birthstone_for(_screen.me())))
	_plate.set_meta("who", who)
	_plate_age = 0.0
	_plate_going = -1.0
	_plate.modulate.a = 0.0
	_screen.add_child(_plate)
	_place_plate()
	DeepAudio.play("toast", {"volume": 0.5})
	## A toast as wide as the room would lie across it: the toasts step aside for it meanwhile.
	_screen._place_toasts()

func _drop_plate() -> void:
	if _plate != null and is_instance_valid(_plate):
		## Its name goes with it at once: the next plate is found by it.
		_plate.name = "LoreSayGone"
		_plate.visible = false
		_plate.queue_free()
		_plate = null
		if _screen != null and is_instance_valid(_screen) and _screen.is_inside_tree():
			_screen._place_toasts()
	_plate = null

func plate_rect() -> Rect2:
	## Where the plate stands on the screen, its tail and its shadow with it; nothing while down.
	return plate().reach() if plate() != null and _plate.visible else Rect2()

func _place_plate() -> void:
	## Just over the dock where the speaker's block is, the tail at their face. Alone, and on
	## the phone, it stands over the dock's left end (over a party's row of tabs there), the tail
	## down at the face (the reader's own tab). A party's tabs on the desk stack up from the
	## dock's left end: it stands beside the stack, the tail out of its side at the reader's own.
	var spot: Dictionary = _screen._run_dock.speaker()
	if spot.is_empty():
		_drop_plate()
		return
	var phone: bool = DeepUi.phone
	var origin: Vector2 = _screen.global_position
	_plate.fit()
	var size: Vector2 = _plate.box.size
	var tail: Vector2 = DeepUi.pt(1.0) * TAIL_PT if phone else TAIL
	var gap: float = DeepUi.pt(1) if phone else 2.0
	var edge: float = DeepUi.pt(5) if phone else 10.0
	var tabs: Array = spot.get("tabs", [])
	var left: float = 18.0
	var at: Vector2
	if not tabs.is_empty() and not phone:
		var right: float = 0.0
		for box in tabs:
			right = maxf(right, (box as Rect2).end.x)
		var own: Rect2 = spot.tab
		var foot: float = minf(own.end.y, float(spot.top) - gap)
		at = Vector2(right + gap + tail.y, foot - size.y)
		_plate.set_tail(true, clampf(own.get_center().y - at.y, tail.x * 0.5 + edge, size.y - tail.x * 0.5 - edge * 0.5))
	else:
		var aim: Rect2 = spot.tab_face if not tabs.is_empty() else spot.face
		## Whatever stands on the dock's left end under it: what the delver carries through the
		## run, a pet's chip, a party's row of tabs.
		var stands: Array = tabs + [spot.stand]
		var pet: Node = _screen.find_child("PetChip", false, false)
		if pet is Control and (pet as Control).is_visible_in_tree():
			stands.append((pet as Control).get_global_rect())
		var top: float = float(spot.top)
		var across: float = left + size.x + _plate.depth()
		for box in stands:
			if (box as Rect2).has_area() and (box as Rect2).position.x < across:
				top = minf(top, (box as Rect2).position.y)
		at = Vector2(left, top - gap - tail.y - size.y)
		if phone:
			## Where the mockups have it, level with a party's row of tabs; right of the camera
			## island where that reaches down beside it.
			var inset: float = DeepUi.inset_at(at.y, at.y + size.y, true)
			at.x = DeepUi.pt(9.5) if inset <= DeepUi.safe_edge_left + 0.5 else inset + DeepUi.pt(2)
		_plate.set_tail(false, clampf(aim.get_center().x - at.x, tail.x * 0.5 + edge, size.x - tail.x * 0.5 - edge))
	_plate.position = (at - origin).round()

# --- a found line: its tag in the room ---------------------------------------------------------------

func tag() -> Button:
	return _tag if _tag != null and is_instance_valid(_tag) else null

func _close_tag() -> void:
	if _tag != null and is_instance_valid(_tag):
		## Its name goes with it at once: the next tag is found by it.
		_tag.name = "LoreTagGone"
		_tag.visible = false
		_tag.queue_free()
	_tag = null

func _sync_tag(place: String) -> void:
	## The paper tag of the place the party stands in, while its line is still to find.
	var book: Variant = _profile()
	if place.is_empty() or book == null or note_open() or not DeepLore.found_due(book, place):
		_close_tag()
		return
	var phase: String = str(_screen.run.get("phase", ""))
	if tag() != null and str(_tag.get_meta("place", "")) == place:
		if str(_tag.get_meta("phase", "")) != phase:
			## The same hall laid out anew (its pedestals done, its ways out up): the tag steps
			## out while the party moves and comes up again where the hall now leaves it room.
			_tag.set_meta("phase", phase)
			_tag_age = 0.0
			_tag_laid = -1.0
			_tag.modulate.a = 0.0
		return
	_close_tag()
	var phone: bool = DeepUi.phone
	## Paper with ink words in the display face, its ends leaning as the tunnels' tags lean, over
	## a hard shadow: the kit's Poster button, so it lifts under the pointer, sinks onto its
	## shadow when pressed and wears the paper ring under the keyboard, as they do.
	var styles: Dictionary = DeepUi._face_styles(PAPER_NOTE, Color(0, 0, 0, 0), NOTE_SHADOW, DeepUi.pt(3) if phone else 5.5, DeepUi.pt(4) if phone else 8.0,
		DeepUi.pt(12) if phone else 22.0, 0.0, DeepUi.LIFT + 1.0)
	_tag = DeepUi._poster_button(_screen._crossroads, "", str(DeepLore.found_line(place).get("tag", "")), open_note.bind(place), 15 if phone else 24,
		DeepUi.display_font(), NOTE_INK, NOTE_INK, DeepUi.pt(31) if phone else 51.0, styles, true)
	_tag.name = "LoreTag"
	_tag.set_meta("place", place)
	_tag.set_meta("phase", phase)
	_tag.set_meta("sound", "ui_open")
	DeepUi.finger_reach(_tag)
	_tag_age = 0.0
	_tag_laid = -1.0
	_tag.modulate.a = 0.0
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_tag(true)

func _tag_side(right: bool, size: Vector2, at_y: float) -> float:
	## Where the tag's left edge stands at one side of the room: the mockups' margin, inside the
	## phone's safe edge at its height, and clear of the chart (left) or the bag (right) while
	## either lies open down that side.
	var phone: bool = DeepUi.phone
	var room: Control = _screen._crossroads
	var margin: float = DeepUi.pt(TAG_SPOT_PT.x) if phone else TAG_SPOT.x
	var gap: float = DeepUi.pt(8) if phone else 16.0
	var top: float = at_y + room.global_position.y
	if not right:
		var x: float = maxf(margin, DeepUi.inset_at(top, top + size.y, true) + DeepUi.pt(4)) if phone else margin
		if _screen._chart_open and _screen._map_margin.visible:
			x = maxf(x, _screen._map_margin.get_global_rect().end.x - room.global_position.x + gap)
		return x
	var edge: float = maxf(margin, DeepUi.inset_at(top, top + size.y, false) + DeepUi.pt(4)) if phone else margin
	if _screen._run_dock.visible and _screen._run_dock.column_width() > 0.0:
		edge = maxf(edge, _screen._run_dock.column_width() + gap)
	return room.size.x - edge - size.x

func _tag_blocks(soft: bool) -> Array:
	## What the tag must not stand on, in the room's own measures: the room's head and the lines
	## under it, every tag of the room's (a tunnel's, a station's, the door's), a page's cards,
	## its corner key and a delver's words. `soft` adds what it had better not cover: the things
	## in the room that are pressed (a mouth, the cage, the door).
	var room: Control = _screen._crossroads
	var stage: Control = _screen._stage
	var out: Array = []
	var staged: Array = []
	if stage != null and is_instance_valid(stage):
		staged = stage.tag_rects() + stage.tags_clear
		if soft:
			for id in stage.pick_ids():
				staged.append(stage.pick_rect(str(id)))
			for index in range(stage.room.exits.size() if stage.has_room() else 0):
				staged.append(stage.mouth_rect(index))
		for box in staged:
			if (box as Rect2).has_area():
				out.append(Rect2((box as Rect2).position + stage.global_position - room.global_position, (box as Rect2).size))
	var paged: Array = _screen._page_things()
	if _screen._way_out_key != null and is_instance_valid(_screen._way_out_key) and _screen._way_out_key.is_visible_in_tree():
		paged.append(_screen._way_out_key.get_global_rect())
	## And a delver's words, where they rise that high (a long line over a pet's chip on the phone).
	paged.append(plate_rect())
	for box in paged:
		if (box as Rect2).has_area():
			out.append(Rect2((box as Rect2).position - room.global_position, (box as Rect2).size))
	return out

func _place_tag(afresh: bool) -> void:
	## At the room's side, a third of the way down the screen: the left, as the mockups have it,
	## or the right in the door's hall, where the cage stands at the left. Where something of the
	## room's stands on that spot it steps up or down to the nearest clear one (the other side of
	## the room failing that), never down onto the dock or a delver's words over it.
	var phone: bool = DeepUi.phone
	var room: Control = _screen._crossroads
	_tag.reset_size()
	var size: Vector2 = _tag.size
	var cast: Vector2 = Vector2.ONE * (DeepUi.pt(3) if phone else 5.5)
	var hard: Array = _tag_blocks(false)
	if not afresh:
		var stands := Rect2(_tag.position, size + cast)
		if not hard.any(func(box: Rect2) -> bool: return box.intersects(stands)):
			return
	var want: float = DeepUi.pt(TAG_SPOT_PT.y) if phone else TAG_SPOT.y
	var gap: float = DeepUi.pt(5) if phone else 10.0
	var spot: Dictionary = _screen._run_dock.speaker() if _screen._run_dock.visible else {}
	var foot: float = (float(spot.top) - room.global_position.y) if not spot.is_empty() else room.size.y
	## A delver's words take the room over the dock's left end, a party's tabs with them.
	var said: float = foot - (_screen._run_dock._tabs_lift() if phone else _screen._run_dock.left_rise()) - (DeepUi.pt(80) if phone else 140.0)
	var said_to: float = (DeepUi.pt(SAY_WIDE.y + 14.0) if phone else SAY_WIDE.x + 230.0)
	var right_first: bool = str(_tag.get_meta("place", "")) == DeepLore.GATE
	var best := Vector2(_tag_side(right_first, size, want), want)
	## The nearest clear spot to where it belongs, the far side of the room counted as a good
	## step further off; first clear of everything, and failing that of what it must not cover.
	var far: float = DeepUi.pt(45) if phone else 90.0
	for blocks in [hard + _tag_blocks(true), hard]:
		var grown: Array = blocks.map(func(box: Rect2) -> Rect2: return box.grow(gap))
		var nearest: float = INF
		for right in [right_first, not right_first]:
			var x: float = _tag_side(right, size, want)
			var least: float = DeepUi.pt(3) if phone else 6.0
			var most: float = (said if x < said_to else foot - gap) - size.y - cast.y
			var tries: Array = [want]
			for box in grown:
				tries.append((box as Rect2).end.y)
				tries.append((box as Rect2).position.y - size.y - cast.y)
			for y in tries:
				var cost: float = absf(float(y) - want) + (0.0 if right == right_first else far)
				if float(y) < least or float(y) > most or cost >= nearest:
					continue
				var here := Rect2(Vector2(x, float(y)), size + cast)
				if not grown.any(func(box: Rect2) -> bool: return box.intersects(here)):
					nearest = cost
					best = Vector2(x, float(y))
		if nearest < INF:
			break
	_tag.position = best.round()

# --- a found line: its note, open ---------------------------------------------------------------------

func note_open() -> bool:
	return _note != null and is_instance_valid(_note) and not _note.closing

func open_note(place: String) -> void:
	## The tag pressed: the note over the room, and the line found and kept from here on. Each
	## player finds for their own profile; the run goes on under it for everyone else.
	var found: Dictionary = DeepLore.found_line(place)
	if found.is_empty():
		return
	close_note()
	_note = Note.new(found)
	_note.set_meta("place", place)
	_screen.add_child(_note)
	_note.place()
	var book: Variant = _profile()
	if book != null and DeepLore.find(book, place):
		_save()
	## Found, the tag has done its work; and the delver's words are not read through the veil.
	_close_tag()
	_drop_plate()

func close_note() -> void:
	if _note != null and is_instance_valid(_note):
		_note.close()
	_note = null

# --- the pieces --------------------------------------------------------------------------------------

class Lines:
	## How a line of words is set, for the plate and the note alike.
	static func width(text: String, font: Font, px: int, most: float) -> float:
		## Its own width where it fits in `most`. Past that it wraps, a little narrower than
		## `most` if that keeps a lone short word from ending up on a line of its own (as many
		## lines, the last one a fifth of the width or more).
		var natural: float = ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 2.0
		if natural <= most:
			return natural
		var laid := TextParagraph.new()
		laid.add_string(text, font, px)
		laid.width = most
		var lines: int = laid.get_line_count()
		var wide: float = most
		while wide > most * 0.78:
			laid.width = wide
			if laid.get_line_count() != lines:
				break
			if laid.get_line_size(lines - 1).x >= wide * 0.2:
				return wide
			wide -= 8.0
		return most

class Watch extends Node:
	## The part's clock and its ear: every frame, and every press before anything takes it. It
	## takes none itself, so the press that puts a delver's words away still does its own work.
	var ticked: Callable = Callable()
	var pressed: Callable = Callable()

	func _process(delta: float) -> void:
		if ticked.is_valid():
			ticked.call(delta)

	func _input(event: InputEvent) -> void:
		var press: bool = (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]) \
			or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed)
		if press and pressed.is_valid():
			pressed.call()

class SayPlate extends Control:
	## A delver's words: an ink plate with a bar of their color along its top, their name in small
	## capitals in that color's light tone, the line under it in paper, a hard shadow as the kit's
	## plates have, and a tail at whoever said it: down from its foot (`tail_at` from its left) or
	## out of its left side (`side`, `tail_at` from its top). Deaf to the pointer, every part of it.
	var box: PanelContainer
	var who: Label
	var words: Label
	var side: bool = false
	var tail_at: float = 0.0
	var _tail: Control

	func _init(name_said: String, line: String, tone: Color) -> void:
		name = "LoreSay"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var phone: bool = DeepUi.phone
		var tones: Dictionary = DeepUi.family(tone)
		var style := DeepUi.poster_box(DeepUi.INK, DeepUi.INK_DEEP, DeepUi.pt(3) if phone else 5.5, 0.0, 0.0)
		style.top = tones.field
		style.top_width = DeepUi.pt(2.5) if phone else 4.0
		style.content_margin_left = DeepUi.pt(9.5) if phone else 18.0
		style.content_margin_right = DeepUi.pt(9.5) if phone else 18.0
		style.content_margin_top = style.top_width + (DeepUi.pt(5) if phone else 11.0)
		style.content_margin_bottom = DeepUi.pt(6.5) if phone else 13.0
		box = PanelContainer.new()
		box.name = "Plate"
		box.add_theme_stylebox_override("panel", style)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)
		var lines := DeepUi.vbox(box, int(DeepUi.pt(1)) if phone else 3)
		who = DeepUi.small_label(lines, name_said, tones.hl, Color(0, 0, 0, 0), 11 if phone else 13)
		who.name = "Who"
		words = DeepUi.label(lines, "", 11 if phone else 18, DeepUi.PAPER)
		words.name = "Words"
		words.text = line
		words.add_theme_font_override("font", DeepUi.semibold_font())
		## As wide as its words, up to the mockups' plate; past that they wrap.
		var px: int = words.get_theme_font_size("font_size")
		words.add_theme_constant_override("line_spacing", maxi(0, int(round(float(px) * (1.26 if phone else 1.31) - DeepUi.semibold_font().get_height(px)))))
		var most: float = (DeepUi.pt(SAY_WIDE.y) if phone else SAY_WIDE.x) - style.content_margin_left - style.content_margin_right
		var least: float = (DeepUi.pt(SAY_LEAST.y) if phone else SAY_LEAST.x) - style.content_margin_left - style.content_margin_right
		var wide: float = Lines.width(line, DeepUi.semibold_font(), px, most)
		if DeepUi.semibold_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = maxf(wide, least)
		_tail = Control.new()
		_tail.name = "Tail"
		_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tail.draw.connect(_draw_tail)
		add_child(_tail)

	func tail_size() -> Vector2:
		return DeepUi.pt(1.0) * TAIL_PT if DeepUi.phone else TAIL

	func depth() -> float:
		return (box.get_theme_stylebox("panel") as DeepUi.PosterBox).depth

	func fit() -> void:
		## The plate at the size its words want (a wrapped line's height follows its width a
		## frame late: asked again every frame it is up).
		box.reset_size()
		size = box.size

	func set_tail(on_side: bool, at: float) -> void:
		if on_side != side or not is_equal_approx(at, tail_at):
			side = on_side
			tail_at = at
			_tail.queue_redraw()

	func _draw_tail() -> void:
		## Drawn after the plate, so its root lies over the plate's shadow as the mockups have it.
		var tail: Vector2 = tail_size()
		var points: PackedVector2Array
		if side:
			points = PackedVector2Array([Vector2(1.0, tail_at - tail.x * 0.5), Vector2(1.0, tail_at + tail.x * 0.5), Vector2(-tail.y, tail_at)])
		else:
			points = PackedVector2Array([Vector2(tail_at - tail.x * 0.5, box.size.y - 1.0), Vector2(tail_at + tail.x * 0.5, box.size.y - 1.0), Vector2(tail_at, box.size.y + tail.y)])
		_tail.draw_colored_polygon(points, DeepUi.INK)

	func tip() -> Vector2:
		## Where the tail points, on the screen.
		var tail: Vector2 = tail_size()
		return global_position + (Vector2(-tail.y, tail_at) if side else Vector2(tail_at, box.size.y + tail.y))

	func reach() -> Rect2:
		## Everything it draws, on the screen: the plate, its shadow and its tail.
		var out := Rect2(global_position, box.size + Vector2.ONE * depth())
		return out.expand(tip())

class Note extends Control:
	## A found line, open over the room: a veil over everything under it, and on it a sheet of
	## paper lying a little crooked, what it was written on in small brown capitals over its words
	## in ink. A press anywhere, Escape (a pad's or a phone's back), Enter or Space puts it away;
	## while it is up the keyboard is its own, and nothing under it is pressed through it.
	signal closed
	var paper: PanelContainer
	var veil: ColorRect
	var closing: bool = false

	func _init(found: Dictionary) -> void:
		name = "LoreNote"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		## Over the strip (5), under the toasts (20).
		z_index = 10
		var phone: bool = DeepUi.phone
		veil = ColorRect.new()
		veil.name = "Veil"
		veil.color = Color(DeepUi.INK_DEEP, 0.5)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(veil)
		## In a window wider than 21:9 the veil runs on under the sides, as the room does.
		DeepUi.bleed(veil)
		paper = PanelContainer.new()
		paper.name = "Paper"
		var style := DeepUi.poster_box(PAPER_NOTE, NOTE_SHADOW, DeepUi.pt(3.5) if phone else 7.5, 0.0, 0.0)
		style.content_margin_left = DeepUi.pt(9.5) if phone else 22.0
		style.content_margin_right = DeepUi.pt(9.5) if phone else 22.0
		style.content_margin_top = DeepUi.pt(6) if phone else 15.0
		style.content_margin_bottom = DeepUi.pt(7) if phone else 17.0
		paper.add_theme_stylebox_override("panel", style)
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(paper)
		var lines := DeepUi.vbox(paper, int(DeepUi.pt(2)) if phone else 5)
		var on := DeepUi.small_label(lines, "", NOTE_BROWN, Color(0, 0, 0, 0), 11 if phone else 14)
		on.name = "On"
		on.text = str(found.get("on", ""))
		var words := DeepUi.label(lines, "", 11 if phone else 20, NOTE_INK)
		words.name = "Words"
		words.text = str(found.get("text", ""))
		words.add_theme_font_override("font", DeepUi.semibold_font())
		var px: int = words.get_theme_font_size("font_size")
		words.add_theme_constant_override("line_spacing", maxi(0, int(round(float(px) * (1.26 if phone else 1.31) - DeepUi.semibold_font().get_height(px)))))
		## As wide as its words, up to the mockups' sheet (560 at 1.12 and 600 on their boards).
		var most: float = (DeepUi.pt(355) if phone else 697.0) - style.content_margin_left - style.content_margin_right
		var wide: float = Lines.width(words.text, DeepUi.semibold_font(), px, most)
		if DeepUi.semibold_font().get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = wide
		paper.rotation_degrees = NOTE_TURN

	func _ready() -> void:
		if not DeepUi.headless():
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.14)

	func place() -> void:
		## The sheet in the middle of the screen, a little above its centre, turned about its own.
		paper.reset_size()
		paper.pivot_offset = paper.size * 0.5
		var want: Vector2 = Vector2(size.x * 0.5, size.y * NOTE_AT) - paper.size * 0.5
		paper.position = Vector2(clampf(want.x, 12.0, maxf(12.0, size.x - paper.size.x - 12.0)), maxf(want.y, 12.0)).round()

	func close() -> void:
		if closing:
			return
		closing = true
		## Its name goes with it at once: the next note is found by it.
		name = "LoreNoteGone"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process_input(false)
		DeepAudio.play("ui_close", {"volume": 0.6})
		closed.emit()
		if DeepUi.headless() or not is_inside_tree():
			visible = false
			queue_free()
			return
		var out := create_tween()
		out.tween_property(self, "modulate:a", 0.0, 0.12)
		out.tween_callback(queue_free)

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			accept_event()
			close()

	func _input(event: InputEvent) -> void:
		if closing or not is_visible_in_tree():
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE, KEY_BACK, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				close()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed:
			close()
			get_viewport().set_input_as_handled()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST and not closing:
			close()
