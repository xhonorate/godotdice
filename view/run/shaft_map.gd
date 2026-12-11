extends Control
## The lantern map: the way down as the party knows it.
##
## Above the party, the trail it walked, one mark per depth. Below it, the current floor and
## two floors ahead, drawn from the larger chart held by the sim. The ways from the party's
## chamber are live and can be clicked to vote. The lantern reveals hidden mouths on the next
## floor for ore; deeper chambers stay off the chart until the party reaches them.

signal vote(offer_id: String)
signal light

const GemIcons = preload("res://view/gems/gem_icons.gd")
const WardenPlate = preload("res://view/run/warden_plate.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const ConquestSheet = preload("res://view/inspect/conquest_sheet.gd")

const STEP := 84.0
const NODE := 16.0
const GUTTER := 38.0
const TOP := 66.0
const FOOT := 58.0
## A Warden's hall is its own mark, this far below its landing: the party comes to the landing
## first, and the hall stands between it and the way on down.
const HALL := 0.5
const SEATS: Array = [Color("f0b44c"), Color("5fb8ff"), Color("6fdc8c"), Color("e07ad6")]
const GLINT_GLYPHS: Dictionary = {"hostile": "eye", "glittering": "star", "strange": "swirl", "dark": "question"}
## The plate a panel lying along one side of the run's screen wears: the chart on the left and
## the bag column on the right (run_dock.gd) share it (the owner, November 6, 2026): the Ledger
## plate (opaque, a 3 px border in dim gold, corners cut straight across) with its shadow
## thrown toward the room, `toward` -1 for a panel on the right edge, 1 for one on the left.
## `pad` is the room inside it, for a container that holds its content in it. `shadow` false
## leaves the shadow off, for a panel that clips what it draws to its own rect (the chart):
## clipped, a shadow only shows as dark smudges in the cut corners.
const SIDE_LINE := DeepUi.ACCENT_DIM
const SIDE_CUT: int = 14
const SIDE_BORDER: int = 3

static func side_plate(toward: float, pad: int = 12, shadow: bool = true) -> StyleBoxFlat:
	var plate: StyleBoxFlat = DeepUi.ledger(DeepUi.LEDGER_FILL, SIDE_LINE, SIDE_CUT, pad, SIDE_BORDER, 5)
	plate.shadow_color = Color(DeepUi.LEDGER_SHADOW, 0.6)
	plate.shadow_size = 14 if shadow else 0
	plate.shadow_offset = Vector2(5.0 * signf(toward), 2.0)
	return plate

const GLINT_TONES: Dictionary = {"hostile": Color("ff5a4a"), "glittering": Color("ffd257"), "strange": Color("b58cff"), "dark": Color("6d7688")}
const GLINT_WORDS: Dictionary = {
	"hostile": "Something's moving down there.",
	"glittering": "Something glitters down there.",
	"strange": "Something strange waits down there.",
	"dark": "A dark tunnel. Light the way to see what's there.",
}

var run: Dictionary = {}:
	set(value):
		run = value
		_run_serial += 1
var local_id: String = ""
## An offer the page is pointing at (a hovered tunnel card): its way ahead is picked out.
var focus: String = "":
	set(value):
		if value != focus:
			focus = value
			_mark()
var _hover: String = ""
var _shown: float = 0.0
## How far the reader has scrolled the map by hand, in depths; any move by the party resets it.
var _nudge: float = 0.0
## A press on the map, where it began and the nudge then, so a drag scrolls from there.
var _drag_from: Vector2 = Vector2(-1.0, -1.0)
var _drag_nudge: float = 0.0
var _dragged: bool = false
## How far a press may move, in pixels, and still be a click on a mouth.
const DRAG_SLIP: float = 8.0
var _step: float = STEP
var _clock: float = 0.0
var _lamp: Button
## Zoomed out (the owner, November 17, 2026): every mine as a band down the shaft, the run's
## way through them lit and the party's lantern where it stands, instead of the stretch.
var zoomed: bool = false
var _zoom: Button
## Two layers: the rock, the depths, the trail and the ways between chambers are painted on
## the still layer only when something changes; the chambers, the glints, the sparks and the
## lantern are painted every frame on top. Painting everything every frame cost two
## milliseconds a frame.
var _back: Control
var _canvas: CanvasItem
var _painted: Vector2 = Vector2(-1, -1)
var _static_spots: Array = []
var _live_spots: Array = []
var _spots: Array = []
var _flows: Array = []
## The chart as last laid out (`_layout`): where each chamber sits, what the party can reach
## from where it stands, and what each chamber draws and says. Worked out again only when the
## run, the view or the pointer moves; the live layer only animates what is already placed.
var _run_serial: int = 0
var _layout_key: Array = []
var _laid: Dictionary = {}
## Over the hall of the Warden (or the final boss) the stretch ends at: pointing at it, or a
## finger held on it, brings up its name, face and two signature moves (review card W2).
var _hall_hot: Control
## Where the hall was drawn last frame and how deep it stands, or a depth of -1 for none.
var _hall_drawn: Dictionary = {"depth": -1}
## The header's line naming the Warden ahead ("The Foreman · depth 8"), there from the
## stretch's first floor even while its hall is still below the chart's edge, and its hot spot.
var _head_hot: Control
var _head_drawn: Dictionary = {"depth": -1}
## The Warden's baked faces, by creature key, read once.
var _faces: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size = Vector2(300, 320)
	_back = Control.new()
	_back.show_behind_parent = true
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_paint_back)
	## The halftone over the head band tiles.
	_back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(_back)
	_lamp = DeepUi.icon_button(self, "lantern", "Light the way", func() -> void: light.emit(), 13, DeepUi.ACCENT)
	_lamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)
	_lamp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lamp.visible = false
	## The zoom key, in the header's top right: every mine, or back to this stretch.
	_zoom = DeepUi.icon_button(self, "map", "All mines", toggle_zoom, 11 if DeepUi.phone else 12, DeepUi.ACCENT)
	_zoom.name = "Zoom"
	_zoom.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	_zoom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	## An ink key on the gold head band (board tunnels_chart's "All mines"), its mark in gold.
	DeepUi.ledger_button(_zoom, DeepUi.INK, DeepUi.LEDGER_LINE, 6)
	Tips.attach(_zoom, func() -> Control: return Plates.words("This stretch" if zoomed else "All mines",
		"Back to the stretch you are in, and the ways on from here." if zoomed else ("Zoom out: the run's route, the mines beaten, the one underfoot, and the forks still ahead." if _routed() else "Zoom out: every mine down the shaft, the way the party came, and where it stands now."), "lantern" if zoomed else "map", DeepUi.ACCENT))
	_hall_hot = Control.new()
	_hall_hot.name = "WardenHot"
	_hall_hot.visible = false
	_hall_hot.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_hall_hot)
	Tips.attach(_hall_hot, func() -> Control: return _warden_plate(int(_hall_drawn.get("depth", -1))), {"tone": DeepUi.CHAMBER_colorS.warden})
	_head_hot = Control.new()
	_head_hot.name = "WardenLineHot"
	_head_hot.visible = false
	_head_hot.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_head_hot)
	Tips.attach(_head_hot, func() -> Control: return _warden_plate(int(_head_drawn.get("depth", -1))), {"tone": DeepUi.CHAMBER_colorS.warden, "below": true})

func show_run(state: Dictionary) -> void:
	var first: bool = run.is_empty()
	if first and zoomed:
		## A new run opens on its own stretch.
		zoomed = false
	run = state
	_sync_zoom()
	## Keep the party and the next floor in view; the older trail stays above when scrolled back.
	var goal: float = float(run.get("depth", 0))
	if not is_equal_approx(goal, _shown):
		_nudge = 0.0
	if first or DisplayServer.get_name() == "headless":
		_shown = goal
	elif not is_equal_approx(goal, _shown):
		var tween := create_tween()
		tween.tween_property(self, "_shown", goal, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_sync_lamp()
	_mark()
	queue_redraw()

func _mark() -> void:
	if _back != null:
		_back.queue_redraw()

func toggle_zoom() -> void:
	## Out to every mine, or back in to the stretch the party stands in.
	zoomed = not zoomed
	_hover = ""
	_nudge = 0.0
	DeepAudio.play("ui_open" if zoomed else "ui_close", {"volume": 0.6})
	_sync_zoom()
	_sync_lamp()
	_mark()
	queue_redraw()

func _sync_zoom() -> void:
	if _zoom == null:
		return
	_zoom.text = "This stretch" if zoomed else "All mines"
	_zoom.icon = GemIcons.texture("lantern" if zoomed else "map", GemIcons.baked_size(18.0))
	## On the phone the chart is drawn larger (descent_screen.gd CHART_SCALE): the key is sized
	## in the chart's own pixels so it is a finger's height once drawn.
	if DeepUi.phone:
		_zoom.custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST) / maxf(1.0, scale.y)
	_zoom.visible = not run.is_empty()

func _sync_lamp() -> void:
	var map: Dictionary = run.get("map", {})
	var phase: String = str(run.get("phase", ""))
	var target_depth: int = mini(int(run.get("depth", 0)) + 1, int(map.get("to", 0)))
	var open: bool = not map.is_empty() and phase in ["tunnels", "landing"] and DeepDescent.needs_light(run) and not zoomed
	_lamp.visible = open
	if not open:
		return
	var unit: Dictionary = DeepDescent.player(run, local_id)
	var cost: int = DeepDescent.lantern_cost()
	_lamp.text = "Light the way  ·  %d pyrite" % cost
	_lamp.disabled = int(unit.get("ore", 0)) < cost
	_lamp.tooltip_text = "Reveal every chamber on the next floor at depth %d, including dark mouths. Costs %d pyrite." % [target_depth, cost]

func _process(delta: float) -> void:
	_clock += delta
	if is_visible_in_tree():
		queue_redraw()
		if not _painted.is_equal_approx(Vector2(_shown, _off())):
			_mark()
	_place_hall_hot()

func _place_hall_hot() -> void:
	## The hall's hot spot follows the hall as the chart scrolls; it goes with it.
	if _hall_hot == null:
		return
	var depth: int = int(_hall_drawn.get("depth", -1))
	var at: Vector2 = _hall_drawn.get("at", Vector2.ZERO)
	var shown: bool = depth > 0 and is_visible_in_tree() and _fade(at.y) > 0.3
	if shown:
		var edge: float = 40.0
		_hall_hot.size = Vector2(edge, edge)
		_hall_hot.position = at - Vector2(edge, edge) * 0.5
	if _hall_hot.visible != shown:
		_hall_hot.visible = shown
	var line: bool = int(_head_drawn.get("depth", -1)) > 0 and is_visible_in_tree()
	if line:
		var rect: Rect2 = _head_drawn.get("rect", Rect2())
		_head_hot.position = rect.position
		_head_hot.size = rect.size
	if _head_hot.visible != line:
		_head_hot.visible = line

func _warden_ahead() -> int:
	## The depth of the Warden (or the final boss) the party is to meet next on this stretch:
	## the hall under the landing it stands at, or the one under the landing it ends at. -1 for none.
	var map: Dictionary = _map()
	if map.is_empty():
		return -1
	var from: int = int(map.get("from", 0))
	if from > 0 and DeepDescent.run_is_warden(run, from) and not _hall_beaten(from):
		return from
	var to: int = int(map.get("to", 0))
	if to > 0 and DeepDescent.run_is_warden(run, to) and not _hall_beaten(to):
		return to
	return -1

func _warden_plate(depth: int) -> Control:
	## The Warden's plate: its face, its name, what it guards, its two signature moves.
	if depth <= 0 or run.is_empty():
		return null
	var key: String = DeepDescent.warden_key(run, depth)
	if key.is_empty():
		return null
	var plate: Control = Plates.plate(300.0)
	WardenPlate.fill(plate, key, run, depth, 276.0)
	if _hall_beaten(depth):
		DeepUi.label(plate, "Beaten.", 12, DeepUi.GOOD)
	return plate

func _warden_face(key: String) -> Texture2D:
	if not _faces.has(key):
		_faces[key] = WardenPlate.portrait(key) if DisplayServer.get_name() != "headless" else null
	return _faces[key]

# --- layout -----------------------------------------------------------------------------------

func _bottom() -> float:
	return size.y - (FOOT if _lamp != null and _lamp.visible else ((LEGEND_ROOM + LEGEND_ROW * float(_legend_rows - 1)) if _legend_shown() else 16.0))

## How many rows the legend took when it was last drawn (one, or two when its marks did not fit
## one: the well and the vein went unnamed past the fourth, December 5, 2026).
var _legend_rows: int = 1
## The step from one row of the legend to the next.
const LEGEND_ROW: float = 24.0

func _legend_shown() -> bool:
	## The legend stands at the foot of the stretch when the lamp's key does not, and on the phone
	## only where the panel is tall enough to spare it a row.
	return not zoomed and not run.is_empty() and not run.get("map", {}).is_empty() and (_lamp == null or not _lamp.visible) and size.y >= 360.0

func _draw_legend(kinds: Array) -> void:
	## What each tile's color and mark is, for the kinds on this stretch (board tunnels_chart):
	## a small tile and its word each, left to right, as many as the panel's width holds.
	if not _legend_shown() or kinds.is_empty():
		return
	var font: Font = DeepUi.semibold_font()
	var px: int = _text(12)
	## Every mark drawn is named: what does not fit one row goes on a second (the panel's foot
	## makes room for it on the next frame: `_bottom`).
	var rows: int = 1
	var probe_x: float = _left_at(size.y) + 16.0
	for kind in kinds:
		var probe_w: float = 18.0 + 6.0 + font.get_string_size(str(LEGEND_WORDS.get(kind, str(kind).capitalize())), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if probe_x + probe_w > _right_at(size.y) - EDGE - 10.0 and probe_x > _left_at(size.y) + 16.0:
			rows = 2
			probe_x = _left_at(size.y) + 16.0
		probe_x += probe_w + 14.0
	if rows != _legend_rows:
		_legend_rows = rows
		_mark()
	var row: int = 0
	var y: float = size.y - EDGE - LEGEND_ROOM * 0.5 - LEGEND_ROW * float(_legend_rows - 1)
	var x: float = _left_at(y) + 16.0
	var right: float = _right_at(y) - EDGE - 10.0
	for kind in kinds:
		var said: String = str(LEGEND_WORDS.get(kind, str(kind).capitalize()))
		var wide: float = 18.0 + 6.0 + font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if x + wide > right:
			if row + 1 >= _legend_rows:
				break
			row += 1
			y += LEGEND_ROW
			x = _left_at(y) + 16.0
			right = _right_at(y) - EDGE - 10.0
		var tile := Vector2(x + 9.0, y)
		var tone: Color = DeepUi.CHAMBER_colorS.get(kind, DeepUi.MUTED) if kind != "hidden" else UNSEEN
		_canvas.draw_colored_polygon(_diamond(tile, 10.0), tone)
		_glyph("question" if kind == "hidden" else str(DeepUi.CHAMBER_GLYPHS.get(kind, "arch")), tile, 11.0, DeepUi.PAPER if kind == "hidden" else DeepUi.INK)
		_canvas.draw_string(font, Vector2(x + 24.0, _baseline(font, y, px)), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.PAPER)
		x += wide + 14.0

func _centre_y() -> float:
	## The head of the stretch sits high in the panel: the map is mostly about what lies ahead.
	return TOP + 58.0

func _fit_step() -> void:
	## Fit the current floor and one below it in the chart; then where it rests (`_rest`).
	_step = clampf((_bottom() - _centre_y() - 20.0) / 1.55, 62.0, 124.0)
	_rest = 0.0
	_fit_reach()

## How far the chart stands scrolled before the reader scrolls it, in depths (`_fit_reach`).
var _rest: float = 0.0
## How far under the panel's top a floor stands to clear the header's lines (the lantern's
## "sees to 3" over the party's mark), how far over its foot to be read whole (a floor's marks
## fade over the last 34 pixels: `_fade`), and the least a floor may be squeezed to.
const BAND_TOP: float = 50.0
const BAND_FOOT: float = 34.0
const STEP_LEAST: float = 50.0

func _fit_reach() -> void:
	## Where the chart rests: the party's floor high in the panel, as it always stood, unless the
	## floors its lantern sees would run off the foot. Then the floors close up (to STEP_LEAST at
	## the most) and the chart stands scrolled so the party's floor is just under the header and
	## the last floor seen just over the foot; where even that cannot fit, the next floor stands in
	## the middle (November 21, 2026: the phone's chart opened on rows 1 and 2 though it said
	## "sees to 3"). The desk's panel holds them all as it always did.
	var map: Dictionary = _map()
	if map.is_empty() or zoomed or run.is_empty() or _step <= 0.0:
		return
	var depth: int = int(run.get("depth", 0))
	var to: int = int(map.get("to", depth))
	var last: int = mini(maxi(depth + DeepDescent.lantern_reach(run), DeepDescent.lit_to(run)), to)
	if last <= depth:
		return
	var top: float = TOP + BAND_TOP
	var foot: float = _bottom() - BAND_FOOT
	if _centre_y() + float(last - depth) * _step <= foot:
		return
	var squeeze: float = (foot - top) / float(last - depth)
	if squeeze >= STEP_LEAST:
		_step = minf(_step, squeeze)
		_rest = (_centre_y() - top) / _step
		return
	## The next floor in the middle of what the panel shows.
	_rest = 1.0 - ((top + foot) * 0.5 - _centre_y()) / _step

func _off() -> float:
	## The whole scroll: where the chart rests, and what the reader added by hand.
	return _nudge + _rest

func opened() -> void:
	## The chart folded out: it opens where it rests, whatever the reader scrolled it to last
	## time (November 21, 2026).
	_nudge = 0.0
	_mark()
	queue_redraw()

func _y(depth: float) -> float:
	return _centre_y() + (depth - _shown - _off()) * _step

func _x(lane: float) -> float:
	return GUTTER + 12.0 + lane * (size.x - GUTTER - 34.0)

func _fade(y: float) -> float:
	return clampf(minf(y - TOP, _bottom() - y) / 34.0, 0.0, 1.0)

func _map() -> Dictionary:
	return run.get("map", {})

func _here() -> String:
	## The charted chamber the party stands in, or "" at the head of the stretch.
	var map: Dictionary = _map()
	var at: String = str(map.get("at", ""))
	var node: Dictionary = map.get("nodes", {}).get(at, {})
	if node.is_empty() or int(node.depth) != int(run.get("depth", 0)):
		return ""
	return at

func _offers() -> Array:
	## The ways on that can be taken from the chart: the tunnels offered, or at a landing's
	## crossroads its ways down (a Warden landing's one way is into its hall). A landing's
	## mouths are chosen from the chart as they are in the room (the owner, November 17, 2026:
	## clicking the chart at a landing did nothing).
	var phase: String = str(run.get("phase", ""))
	if phase == "tunnels":
		return run.get("offers", [])
	if phase != "landing" or not DeepDescent.at_crossroads(run) or DeepDescent.in_boss_hall(run):
		return []
	var landing: Dictionary = run.get("landing", {})
	if bool(landing.get("warden_next", false)) and not bool(landing.get("cleared", false)):
		return [ {"id": "warden", "kind": "warden", "hidden": false}]
	var map: Dictionary = _map()
	if map.is_empty() or int(map.get("from", -1)) != int(run.get("depth", 0)):
		return []
	var out: Array = []
	for id in DeepDescent.row_of(map, int(run.get("depth", 0)) + 1):
		var node: Dictionary = map.get("nodes", {}).get(str(id), {})
		if not node.is_empty():
			out.append({"id": str(id), "kind": str(node.get("kind", "fight")), "hidden": bool(node.get("hidden", false))})
	return out

func _voted(unit: Dictionary) -> String:
	## The way a player has picked, as the chart marks it: their vote at the tunnels, or at a
	## landing the mouth they chose to go down by (the only one, when there is one).
	if str(run.get("phase", "")) != "landing":
		return str(unit.get("vote", ""))
	if str(unit.get("choice", "")) != "descend":
		return ""
	var via: String = str(unit.get("via", ""))
	var offers: Array = _offers()
	if via.is_empty() and offers.size() == 1:
		return str(offers[0].id)
	return via

func _is_offer(id: String) -> bool:
	for offer in _offers():
		if str(offer.id) == id:
			return true
	return false

func _ahead_of(ids: Array) -> Dictionary:
	## Every chamber that can still be reached through any of these.
	var map: Dictionary = _map()
	var seen: Dictionary = {}
	var queue: Array = ids.duplicate()
	while not queue.is_empty():
		var id: String = str(queue.pop_back())
		if seen.has(id):
			continue
		seen[id] = true
		for child in map.get("nodes", {}).get(id, {}).get("next", []):
			queue.append(str(child))
	return seen

func _positions() -> Dictionary:
	## Where each charted chamber sits, plus "head" for where the stretch begins.
	var map: Dictionary = _map()
	var out: Dictionary = {}
	for id in map.get("nodes", {}):
		var node: Dictionary = map.nodes[id]
		out[id] = Vector2(_x(float(node.get("x", 0.5))), _y(float(node.depth)))
	out["head"] = Vector2(_x(_trail_lane(int(map.get("from", 0)))), _y(float(map.get("from", 0))))
	## The Warden's hall below the landing the stretch starts from, and below the one it ends at.
	if int(map.get("from", 0)) > 0 and DeepDescent.run_is_warden(run, int(map.get("from", 0))):
		out["hall"] = out.head + Vector2(0, HALL * _step)
	if out.has("landing") and DeepDescent.run_is_warden(run, int(map.get("to", 0))):
		out["hall_below"] = out.landing + Vector2(0, HALL * _step)
	return out

func _hall_beaten(depth: int) -> bool:
	return DeepPatch.holds(run.get("records", {}).get("wardens", []), depth)

func _in_hall() -> bool:
	## The party has gone on from the landing into its Warden's hall: fighting there, or past
	## it with the Warden dead.
	var from: int = int(_map().get("from", 0))
	if from <= 0 or int(run.get("depth", 0)) != from or not _here().is_empty() or not DeepDescent.run_is_warden(run, from):
		return false
	return _hall_beaten(from) or str(run.get("phase", "")) == "chamber"

func _hall_words(depth: int) -> String:
	var boss: bool = DeepDescent.run_is_boss(run, depth)
	var key: String = DeepDescent.warden_key(run, depth)
	var words: String = "Depth %d: %s, past the landing." % [depth, "the final boss's hall" if boss else "a Warden's hall"]
	if not key.is_empty():
		words += " " + WardenPlate.short_line(key) + "."
	if _hall_beaten(depth):
		return words + (" The boss is dead." if boss else " Its Warden is dead.")
	return words + (" The boss guards the bottom of the mine." if boss else " Its Warden guards the way on down.")

func _trail_lane(depth: int) -> float:
	for entry in run.get("path", []):
		if int(entry.get("depth", -1)) == depth:
			return float(entry.get("x", 0.5))
	return 0.5

# --- input ------------------------------------------------------------------------------------

func _spot_at(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = INF
	for spot in _live_spots + _static_spots:
		var distance: float = at.distance_to(spot.at)
		## A plate of the route answers anywhere on it, after anything smaller on it (a crown).
		if spot.has("rect"):
			distance = 50.0 if (spot.rect as Rect2).has_point(at) else INF
		elif distance > float(spot.radius) + 6.0:
			continue
		if distance < best_distance:
			best = spot
			best_distance = distance
	return best

func _offer_at(at: Vector2) -> String:
	## The way on under a click or a tap: the nearest offered chamber whose ring (and a finger's
	## room round it, wider on the phone) the point is in. Only the offers are looked at, so a
	## chamber's or the party's hover spot beside one never takes the click from it.
	if zoomed:
		return ""
	var reach: float = (DeepUi.pt(12) / maxf(1.0, scale.x)) if DeepUi.phone else 8.0
	var best: String = ""
	var best_distance: float = INF
	for spot in _live_spots + _static_spots:
		if str(spot.get("offer", "")).is_empty():
			continue
		var distance: float = at.distance_to(spot.at)
		if distance <= float(spot.radius) + reach and distance < best_distance:
			best = str(spot.offer)
			best_distance = distance
	return best

func _slip() -> float:
	## How far a press may move and still be a click: a finger wanders further than a mouse.
	return (DeepUi.pt(10) / maxf(1.0, scale.x)) if DeepUi.phone else DRAG_SLIP

func _get_tooltip(at_position: Vector2) -> String:
	return str(_spot_at(at_position).get("text", ""))

func _gui_input(event: InputEvent) -> void:
	if zoomed:
		## Every mine fits the panel: nothing to scroll, nothing to choose.
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		## The wheel looks back up the trail, or further down the shaft.
		var way: float = -0.5 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.5
		_nudge = clampf(_nudge + way, -_shown - _rest, 3.0)
		_mark()
		accept_event()
		return
	if event is InputEventMouseMotion:
		if _drag_from.x >= 0.0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			## Dragged up or down (a finger, or the mouse held): the map scrolls with it.
			var pulled: float = (event.position.y - _drag_from.y) / maxf(1.0, _step)
			if absf(event.position.y - _drag_from.y) > _slip():
				_dragged = true
			if _dragged:
				_nudge = clampf(_drag_nudge - pulled, -_shown - _rest, 3.0)
				_mark()
			accept_event()
			return
		var hovered: String = _offer_at(event.position)
		if hovered != _hover:
			_hover = hovered
			_mark()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hover.is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_from = event.position
			_drag_nudge = _nudge
			_dragged = false
			if not _offer_at(event.position).is_empty():
				accept_event()
			return
		## The vote is cast on the release, so a drag that began on a mouth is only a drag.
		var was_drag: bool = _dragged
		_drag_from = Vector2(-1.0, -1.0)
		_dragged = false
		if was_drag:
			accept_event()
			return
		var offer: String = _offer_at(event.position)
		if not offer.is_empty():
			vote.emit(offer)
			accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and not _hover.is_empty():
		_hover = ""
		_mark()

# --- the Facet look ------------------------------------------------------------------------------
##
## The chart in the Facet look (the owner's board X-Tunnels, November 2026): a slate panel whose
## ends lean, a bar of the mine's own tint along its top, its title a leaning display name, its
## rows numbered on ink strips, every chamber a leaning diamond in its kind's color with its mark
## in ink, and the ways between them straight hard lines. `side_plate` stays as it was: it is the
## bag column's plate too (run_dock.gd).

## How far the panel's top is set right of its foot, as a share of its height, and how far a
## chamber's diamond leans, as a share of its half.
const PANEL_LEAN: float = 0.027
const NODE_LEAN: float = 0.2
## The head band's height (the title's field) and the tint's hard edge along the right and foot.
const HEAD_BAND: float = 50.0
const EDGE: float = 6.0
## The legend's row at the foot (board tunnels_chart: "Fight, Hard fight, Oddity, Rest, Unknown").
const LEGEND_ROOM: float = 36.0
const LEGEND_WORDS: Dictionary = {"fight": "Fight", "elite": "Hard fight", "oddity": "Oddity", "rest_stop": "Rest", "vein": "Vein",
	"motherlode": "Motherlode", "merchant": "Merchant", "smithy": "Smithy", "carver": "Carver", "well": "Well", "vat": "Vat",
	"altar": "Altar", "landing": "Landing", "warden": "Warden", "hidden": "Unknown", "gemcutter": "Gemcutter"}
## The mine's tint along the panel's top, in pixels.
const TOP_BAR: float = 5.0
## The chart's slate for a chamber not seen yet, and the dim ways.
const UNSEEN := Color("2c3858")

func _tint() -> Color:
	## The mine's own tint, as the run's strip wears it (descent_screen.gd `_mine_tone`): its
	## palette color lifted to a flat, bright block. The Quarry's is gold.
	var raw := Color(str(DeepContent.mine(str(run.get("mine", ""))).get("palette", "c9a26b")))
	return Color.from_hsv(raw.h, clampf(raw.s * 1.45, 0.0, 0.76), maxf(raw.v, 0.89))

func _left_at(y: float) -> float:
	## Where the panel's leaning left end stands at this height.
	return size.y * PANEL_LEAN * (1.0 - clampf(y / maxf(1.0, size.y), 0.0, 1.0))

func _right_at(y: float) -> float:
	return size.x - size.y * PANEL_LEAN * clampf(y / maxf(1.0, size.y), 0.0, 1.0)

func _band(top: float, foot: float) -> PackedVector2Array:
	## The panel across between two heights, its ends leaning as the panel's do.
	return PackedVector2Array([Vector2(_left_at(top), top), Vector2(_right_at(top), top), Vector2(_right_at(foot), foot), Vector2(_left_at(foot), foot)])

func _diamond(at: Vector2, half: float) -> PackedVector2Array:
	## A chamber's tile (Poster, board tunnels_chart): a square leaning as the display face does,
	## its top slid right of its foot. As wide as the diamond it replaced was tall, near enough.
	var s: float = half * 0.8
	var slide: float = s * NODE_LEAN * 0.6
	return PackedVector2Array([at + Vector2(-s + slide, -s), at + Vector2(s + slide, -s), at + Vector2(s - slide, s), at + Vector2(-s - slide, s)])

func _shadowed(points: PackedVector2Array, tone: Color, fade: float, depth: float = 4.0) -> void:
	## A tile over its hard shadow, the tone's own shade set down and right.
	var under := PackedVector2Array()
	for point in points:
		under.append(point + Vector2(depth, depth))
	_canvas.draw_colored_polygon(under, Color(DeepUi.family(tone).shadow, fade))
	_canvas.draw_colored_polygon(points, Color(tone, fade))

func _dots_over(points: PackedVector2Array, fade: float = 1.0) -> void:
	## The poster's halftone over a field.
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(point / DeepUi.DOT_CELL)
	_canvas.draw_colored_polygon(points, Color(1, 1, 1, fade), uvs, DeepUi.poster_dots())

func _lean_box(box: Rect2, slide: float) -> PackedVector2Array:
	## A leaning strip over `box`: its top edge set right of its foot by `slide`.
	var half: float = slide * 0.5
	return PackedVector2Array([box.position + Vector2(half, 0.0), Vector2(box.end.x + half, box.position.y), box.end - Vector2(half, 0.0), Vector2(box.position.x - half, box.end.y)])

func _lean_from(base_y: float) -> void:
	## Everything drawn after this leans the way a Facet name does, pivoting on `base_y`.
	_canvas.draw_set_transform_matrix(Transform2D(Vector2(1.0, 0.0), Vector2(-DeepUi.LEAN_NAME, 1.0), Vector2(DeepUi.LEAN_NAME * base_y, 0.0)))

func _upright() -> void:
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _facet_words(text: String, base: Vector2, px: int, ink: Color, shade: Color) -> void:
	## A Facet name, drawn: the display face in capitals, leaning, over a hard shadow.
	var font: Font = DeepUi.display_font()
	var depth: float = maxf(2.0, round(float(px) * 0.085))
	_lean_from(base.y)
	_canvas.draw_string(font, base + Vector2(depth, depth), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, shade)
	_canvas.draw_string(font, base, text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	_upright()

func _fit_px(font: Font, text: String, px: int, room: float) -> int:
	## The largest size up to `px` at which `text` fits `room` across.
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if wide <= room or wide <= 0.0:
		return px
	return maxi(8, int(floor(float(px) * room / wide)))

func _baseline(font: Font, middle: float, px: int) -> float:
	## The baseline that stands a line of capitals or figures in the middle of `middle`.
	return middle + (font.get_ascent(px) - font.get_descent(px)) * 0.5 - float(px) * 0.06

# --- drawing ----------------------------------------------------------------------------------

func _glyph(name: String, centre: Vector2, edge: float, tint: Color) -> void:
	var texture: Texture2D = GemIcons.texture(name, GemIcons.baked_size(edge * 1.5))
	_canvas.draw_texture_rect(texture, Rect2(centre - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false, tint)

func _glow(at: Vector2, extent: Vector2, tint: Color) -> void:
	_canvas.draw_texture_rect(DeepUi.glow_texture(), Rect2(at - extent * 0.5, extent), false, tint)

func _curve(a: Vector2, b: Vector2) -> PackedVector2Array:
	## A way between two chambers: a straight hard line (Facet), cut in steps so it can fade at
	## the chart's edges and carry its sparks.
	var out := PackedVector2Array()
	for i in range(11):
		out.append(a.lerp(b, float(i) / 10.0))
	return out

func _stroke(points: PackedVector2Array, tint: Color, width: float) -> void:
	var colors := PackedColorArray()
	for point in points:
		colors.append(Color(tint, tint.a * _fade(point.y)))
	_canvas.draw_polyline_colors(points, colors, width, true)

func _flow(points: PackedVector2Array, tint: Color, offset: float) -> void:
	## Sparks running down a way the party can take.
	for k in range(3):
		var t: float = fmod(_clock * 0.45 + float(k) / 3.0 + offset, 1.0)
		var at: Vector2 = points[0].lerp(points[points.size() - 1], t)
		_canvas.draw_colored_polygon(_diamond(at, 3.2), Color(tint, 0.9 * _fade(at.y) * sin(t * PI)))

func _paint_back() -> void:
	## The still layer: the panel, the depths, the trail, the ways and the fog.
	_canvas = _back
	_static_spots.clear()
	_spots = _static_spots
	_flows.clear()
	_painted = Vector2(_shown, _off())
	## The Poster panel (board tunnels_chart): an ink plate over a hard edge of the mine's tint
	## along its right and foot, its head a band of the tint with dots under the title.
	_canvas.draw_colored_polygon(_band(0.0, size.y), _tint())
	var e: float = EDGE
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(_left_at(0.0), 0.0), Vector2(_right_at(0.0) - e, 0.0),
		Vector2(_right_at(size.y - e) - e, size.y - e), Vector2(_left_at(size.y - e), size.y - e)]), DeepUi.INK)
	var head: PackedVector2Array = PackedVector2Array([Vector2(_left_at(0.0), 0.0), Vector2(_right_at(0.0), 0.0),
		Vector2(_right_at(HEAD_BAND), HEAD_BAND), Vector2(_left_at(HEAD_BAND), HEAD_BAND)])
	_canvas.draw_colored_polygon(head, _tint())
	_dots_over(head)
	if run.is_empty():
		return
	if zoomed:
		if _routed():
			_paint_route()
		else:
			_paint_mines()
		return
	_fit_step()
	var map: Dictionary = _map()
	var laid: Dictionary = _layout(map)
	var positions: Dictionary = laid.positions
	_draw_depths()
	_draw_trail(positions)
	if not map.is_empty():
		_stretch_ways(map, positions, laid.facts)

func _draw() -> void:
	## The live layer, every frame.
	_canvas = self
	_live_spots.clear()
	_spots = _live_spots
	_hall_drawn = {"depth": -1}
	if run.is_empty():
		return
	if zoomed:
		_head_drawn = {"depth": -1}
		if _routed():
			_draw_route_live()
		else:
			_draw_mines_live()
		_draw_header({}, int(run.get("depth", 0)))
		return
	_fit_step()
	var map: Dictionary = _map()
	if map.is_empty():
		_draw_loose_offers()
	else:
		var laid: Dictionary = _layout(map)
		## The foot's band first, so a floor standing low over it is drawn whole on it.
		_draw_more_below(map)
		_stretch_chambers(map, laid.positions, laid.facts, laid.chambers)
		var kinds: Array = []
		for entry in laid.chambers:
			var kind: String = str(entry.get("kind", "")) if str(entry.draw) == "offer" else (str(entry.get("tone", "")) if str(entry.draw) == "seen" else "hidden")
			if not kind.is_empty() and kind != "hidden" and not kinds.has(kind):
				kinds.append(kind)
		if laid.chambers.any(func(entry: Dictionary) -> bool: return str(entry.draw) in ["unknown", "glint"] or str(entry.get("kind", "")) == "hidden"):
			kinds.append("hidden")
		_draw_legend(kinds)
	_draw_header(map, int(run.get("depth", 0)))

func _draw_more_below(map: Dictionary) -> void:
	## The cue that the chart runs on past its foot: the rock darkens into the panel's edge and a
	## small chevron breathes there while charted floors lie below it, and goes once the reader
	## has scrolled down to them (November 21, 2026: the phone's chart hid its third row with
	## nothing to say it scrolled).
	var to: int = int(map.get("to", 0))
	var deepest: float = float(to) + (HALL if DeepDescent.run_is_warden(run, to) and not _hall_beaten(to) else 0.0)
	var foot: float = _bottom()
	if _y(deepest) <= foot - 6.0:
		return
	## Facet: an ink band across the panel's foot (its ends leaning with the panel's), and the
	## mine's tint in the chevron on it.
	var top: float = foot - 22.0
	_canvas.draw_colored_polygon(_band(top, foot), DeepUi.INK)
	var glow: float = 0.65 + 0.35 * sin(_clock * 3.2)
	for k in range(2):
		var at := Vector2(size.x * 0.5, foot - 13.0 + float(k) * 6.0)
		_canvas.draw_polyline(PackedVector2Array([at + Vector2(-7.0, -3.5), at + Vector2(0.0, 3.5), at + Vector2(7.0, -3.5)]),
			Color(_tint(), glow * (1.0 if k == 0 else 0.6)), 2.6, true)

func _layout(map: Dictionary) -> Dictionary:
	## {positions, facts, chambers}, kept while nothing they are worked out from has changed.
	var key: Array = [_run_serial, _shown, _off(), size, _step, _hover, focus, local_id]
	if key != _layout_key:
		var positions: Dictionary = _positions()
		var facts: Dictionary = {} if map.is_empty() else _facts(map, positions)
		_laid = {"positions": positions, "facts": facts, "chambers": [] if map.is_empty() else _plan_chambers(map, positions, facts)}
		_layout_key = key
	return _laid

func _facts(map: Dictionary, positions: Dictionary) -> Dictionary:
	## Where the party is on the stretch and what it can still reach from there.
	var nodes: Dictionary = map.get("nodes", {})
	var here: String = _here()
	var visited: Dictionary = {}
	for entry in run.get("path", []):
		if int(entry.get("depth", 0)) > int(map.from) and not str(entry.get("id", "")).is_empty():
			visited[str(entry.id)] = true
	var ways: Array = DeepDescent.row_of(map, int(map.from) + 1) if here.is_empty() else nodes[here].next
	var picked: String = _hover if not _hover.is_empty() else focus
	var start: Vector2 = positions.hall if _in_hall() else positions.head
	return {"here": here, "here_at": positions.get(here, start) if not here.is_empty() else start, "visited": visited,
		"ways": ways, "ahead": _ahead_of(ways), "picked": picked,
		"lit_way": _ahead_of([picked]) if not picked.is_empty() and nodes.has(picked) else {},
		"choosing": not _offers().is_empty() and not _is_offer("warden")}

func _text(points: int) -> int:
	## A reading size for the chart: the screen's, less what the phone's scale on the chart adds
	## (descent_screen.gd CHART_SCALE).
	return maxi(8, int(round(float(DeepUi.readable(points)) / maxf(1.0, scale.x))))

func _caps(points: int) -> int:
	return maxi(8, int(round(float(DeepUi.caps_size(points)) / maxf(1.0, scale.x))))

func _draw_header(map: Dictionary, depth: int) -> void:
	var key_w: float = _zoom.size.x + 16.0 if _zoom != null and _zoom.visible else 0.0
	## The title: a Facet name, paper over a hard shadow in the mine's tint, as large as fits
	## beside the zoom key.
	var title: String = "Every mine" if zoomed else "The way down"
	var room: float = maxf(60.0, size.x - 34.0 - key_w)
	## On the head band: the title in ink over the band's own light (board tunnels_chart).
	var title_px: int = _fit_px(DeepUi.display_font(), title.to_upper(), _text(26), room)
	_facet_words(title, Vector2(20, HEAD_BAND * 0.5 + float(title_px) * 0.36), title_px, DeepUi.on_field(_tint()), _tint().lightened(0.42))
	var small: int = _text(12)
	if map.is_empty() or zoomed:
		return
	var lit: bool = DeepDescent.lit_to(run) >= mini(depth + 1, int(map.to))
	var reach: int = DeepDescent.lit_to(run) if lit else mini(depth + DeepDescent.lantern_reach(run), int(map.to))
	var words: String = "lit to %d" % reach if lit else "sees to %d" % reach
	var flicker: float = 0.85 + 0.15 * sin(_clock * 9.0) * sin(_clock * 4.3)
	## How far the lamp sees, as a dashed gold line across the chart under the last floor it
	## shows, the lantern and its words at the line's right end (board tunnels_chart).
	var line_y: float = _y(float(reach) + 0.45)
	## Where the reach's strip starts when it stands on the head's row (INF when it does not).
	var strip_left: float = INF
	if reach < int(map.to) and line_y > HEAD_BAND + 10.0 and line_y < _bottom() - 4.0:
		var fade: float = _fade(line_y)
		var font: Font = DeepUi.bold_font()
		var px: int = _text(12)
		var width: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var mark: float = float(px) * 1.15
		var words_x: float = _right_at(line_y) - EDGE - 12.0 - width
		var x: float = GUTTER + 8.0
		while x < words_x - mark - 14.0:
			_canvas.draw_line(Vector2(x, line_y), Vector2(minf(x + 8.0, words_x - mark - 14.0), line_y), Color(DeepUi.GOLD, 0.9 * fade), 2.0)
			x += 14.0
		_glyph("lantern", Vector2(words_x - mark * 0.5 - 6.0, line_y), mark, Color(DeepUi.GOLD_HI, fade * flicker))
		_canvas.draw_string(font, Vector2(words_x, _baseline(font, line_y, px)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(DeepUi.GOLD_HI, fade))
		_spots.append({"at": Vector2(words_x + width * 0.5, line_y), "radius": maxf(14.0, float(px)),
			"text": "The next floor is lit, including its dark mouths." if lit else "Your lantern shows two floors ahead."})
	else:
		## The line is past the panel's foot (the phone's short chart, scrolled up): the reach is
		## said on an ink strip under the head band's right end instead.
		var font: Font = DeepUi.caps_font()
		var px: int = _caps(12)
		var shown: String = words.to_upper()
		var width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var mark: float = float(px) * 1.15
		var tall: float = float(px) * 1.5
		var strip := Rect2(Vector2(_right_at(HEAD_BAND) - EDGE - width - mark - 30.0, HEAD_BAND + 6.0), Vector2(width + mark + 20.0, tall))
		strip_left = strip.position.x
		_canvas.draw_colored_polygon(_lean_box(strip, tall * DeepUi.LEAN_STRIP), DeepUi.GOLD)
		_glyph("lantern", Vector2(strip.position.x + 8.0 + mark * 0.5, strip.get_center().y), mark, Color(DeepUi.INK, flicker))
		_canvas.draw_string(font, Vector2(strip.position.x + 13.0 + mark, _baseline(font, strip.get_center().y, px)), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.INK)
		_spots.append({"at": strip.get_center(), "radius": maxf(14.0, strip.size.y * 0.7),
			"text": "The next floor is lit, including its dark mouths." if lit else "Your lantern shows two floors ahead."})
	## The Warden this stretch leads to, named from its first floor (review card W2).
	var ahead: int = _warden_ahead()
	_head_drawn = {"depth": -1}
	if ahead > 0:
		var key: String = DeepDescent.warden_key(run, ahead)
		var guard: String = str(DeepContent.creature(key).get("name", "")) if not key.is_empty() else ""
		if not guard.is_empty():
			var said: String = "%s · depth %d" % [guard, ahead]
			var tone_w: Color = DeepUi.CHAMBER_colorS.warden
			var face: Font = DeepUi.text_face(small)
			## Clear of the reach's strip on the same row (UI audit, December 9, 2026: on the phone's
			## short chart "The Crabman · depth 8" ran into "SEES TO 3"): the depth goes first, then
			## the name is trimmed.
			var room_w: float = minf(size.x - 56.0, strip_left - 38.0 - 8.0)
			## And clear of the zoom key where it hangs down past the head band onto this row (the
			## phone's key is a finger tall: it stood over the top of "depth 8").
			if _zoom != null and _zoom.visible and _zoom.position.y + _zoom.size.y > 52.0:
				room_w = minf(room_w, _zoom.position.x - 38.0 - 8.0)
			if face.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > room_w:
				said = guard
			while said.length() > 2 and face.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > room_w:
				said = said.left(said.length() - 2) + "…"
			_glyph("crown", Vector2(26, 62), 14.0, tone_w)
			_canvas.draw_string(face, Vector2(38, 67), said, HORIZONTAL_ALIGNMENT_LEFT, room_w, small, tone_w.lightened(0.2))
			var said_w: float = minf(room_w, face.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x)
			_head_drawn = {"depth": ahead, "rect": Rect2(Vector2(16, 52), Vector2(said_w + 28, 22))}

func _draw_depths() -> void:
	## Depth numbers down the gutter, and a faint rule across the rock at each.
	var first: int = maxi(0, int(floor(_shown + _off() - (_centre_y() - TOP) / _step)) - 1)
	var last: int = int(ceil(_shown + _off() + (_bottom() - _centre_y()) / _step)) + 1
	var depth: int = int(run.get("depth", 0))
	var bottom: int = DeepDescent.bottom_of(run)
	## What the lantern (or a lit stretch) shows: rows past it are numbered dim.
	var seen_to: int = maxi(depth + DeepDescent.lantern_reach(run), DeepDescent.lit_to(run))
	var font: Font = DeepUi.display_font()
	var px: int = _text(17)
	for d in range(first, last + 1):
		var y: float = _y(float(d))
		var fade: float = _fade(y)
		if fade <= 0.0:
			continue
		## A rule across the rock at each floor, and its number on an ink strip in the gutter
		## (Facet): paper as far as the lantern sees, dim past it.
		_canvas.draw_line(Vector2(GUTTER - 2.0, y), Vector2(_right_at(y) - 10.0, y), Color(DeepUi.SLATE_HI, fade), 2.0)
		if d > 0:
			var said: String = str(d)
			var wide: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var tall: float = float(px) * 1.3
			var strip := Rect2(Vector2(_left_at(y) + 5.0, y - tall * 0.5), Vector2(wide + 12.0, tall))
			_canvas.draw_colored_polygon(_lean_box(strip, tall * DeepUi.LEAN_STRIP), Color(DeepUi.INK, fade))
			var tone: Color = DeepUi.PAPER if d <= seen_to else DeepUi.MUTED
			_lean_from(y)
			_canvas.draw_string(font, Vector2(strip.position.x + 6.0, _baseline(font, y, px)), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tone, fade))
			_upright()
		if bottom > 0 and d == bottom + 1:
			var below: String = DeepDescent.next_mine(run)
			## Low under the last floor, clear of the boss's hall halfway down to it. At the run's
			## fork the mine below is the party's choice, not a fixed one (docs/RUN_SHAPE.md).
			var fork: bool = DeepDescent.fork_offers(run).size() > 1
			var words: String = ("A FORK BELOW: CHOOSE MINE %s" % (NUMERALS[DeepDescent.run_slot(run)] if DeepDescent.run_slot(run) < NUMERALS.size() else "")) if fork 				else (("%s BELOW" % DeepContent.mine_name(below).to_upper()) if not below.is_empty() else "THE BOTTOM")
			var tint: Color = DeepUi.ACCENT if fork else (Color(str(DeepContent.mine(below).get("palette", "b58cff"))) if not below.is_empty() else DeepUi.DIM)
			_canvas.draw_string(DeepUi.caps_font(), Vector2(GUTTER, y - _step * 0.22 + 4), words, HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(11), Color(tint, fade))

func _medallion(at: Vector2, radius: float, kind: String, strength: float, ring: Color = Color(0, 0, 0, 0), mark: String = "") -> void:
	## A chamber drawn in its kind's color, wearing its kind's mark unless `mark` says otherwise.
	## Facet: a leaning diamond of the kind's own color, its mark in ink; a chamber out of reach
	## (a low `strength`) is the same diamond sunk toward the slate, not see-through.
	var tone: Color = DeepUi.CHAMBER_colorS.get(kind, DeepUi.MUTED)
	var fade: float = _fade(at.y)
	if fade <= 0.0:
		return
	var half: float = radius * 1.4
	var sunk: float = clampf((1.0 - strength) * 0.95, 0.0, 0.8)
	if ring.a > 0.0:
		## Picked by you: a frame of the ring's color round it, an ink gap between.
		_canvas.draw_colored_polygon(_diamond(at, half + 7.0), Color(ring, fade))
		_canvas.draw_colored_polygon(_diamond(at, half + 3.0), Color(DeepUi.INK, fade))
	## Poster: the tile over its hard shadow; one out of reach sinks toward the ink, shadow and all.
	_shadowed(_diamond(at, half), tone.lerp(DeepUi.SLATE, sunk), fade, maxf(2.0, round(half * 0.18)))
	## A dark mouth wears the "?" its tunnel shows in the room, not an arch (review card X15).
	var glyph: String = mark if not mark.is_empty() else ("question" if kind == "hidden" else str(DeepUi.CHAMBER_GLYPHS.get(kind, "arch")))
	_glyph(glyph, at, half * 0.95, Color(DeepUi.INK, fade * (1.0 - sunk * 0.5)))

func _face(kind: String, oddity: String, entered: bool) -> Dictionary:
	## How a chamber is drawn: {tone (the kind whose color it takes), mark, words}. An oddity
	## the party has been into shows its own card's mark, still in the oddity's violet, so the
	## chart says what it was and that it was a surprise.
	if entered and kind == "oddity" and not oddity.is_empty():
		return {"tone": "oddity", "mark": str(DeepUi.ODDITY_GLYPHS.get(oddity, "swirl")),
			"words": "%s, an oddity" % str(DeepContent.oddity(oddity).get("name", "something odd"))}
	return {"tone": kind, "mark": "question" if kind == "hidden" else str(DeepUi.CHAMBER_GLYPHS.get(kind, "arch")), "words": _kind_words(kind)}

func _draw_trail(positions: Dictionary) -> void:
	## The way the party came, above the stretch it is in now.
	var from: int = int(_map().get("from", run.get("depth", 0)))
	var points: Array = [ {"at": Vector2(_x(0.5), _y(0.0)), "kind": "workshop", "depth": 0}]
	for entry in run.get("path", []):
		var d: int = int(entry.get("depth", 0))
		if d <= from:
			points.append({"at": Vector2(_x(float(entry.get("x", 0.5))), _y(float(d))), "kind": str(entry.get("kind", "fight")), "depth": d,
				"hidden": bool(entry.get("hidden", false)), "oddity": str(entry.get("oddity", ""))})
			if str(entry.get("kind", "")) == "landing" and DeepDescent.run_is_warden(run, d):
				points.append({"at": points.back().at + Vector2(0, HALL * _step), "kind": "hall", "depth": d})
	for i in range(points.size() - 1):
		## The way into a hall whose Warden still stands is not walked yet.
		var ahead: bool = str(points[i + 1].kind) == "hall" and not _hall_beaten(int(points[i + 1].depth))
		_stroke(_curve(points[i].at, points[i + 1].at), DeepUi.CHAMBER_colorS.warden.darkened(0.3) if ahead else _tint(), 3.0 if ahead else 4.0)
	for point in points:
		var at: Vector2 = point.at
		if _fade(at.y) <= 0.0:
			continue
		if str(point.kind) == "workshop":
			## The workshop up top: a diamond of the mine's tint with the anvil in ink.
			_canvas.draw_colored_polygon(_diamond(at, 16.0), Color(_tint(), _fade(at.y)))
			_glyph("anvil", at, 17.0, Color(DeepUi.INK, _fade(at.y)))
			var above: Array = run.get("mines_done", [])
			var said: String = "The workshop. The lift comes back here."
			if not above.is_empty():
				said = "The way down from %s. The lift still runs all the way up to the workshop." % DeepContent.mine_name(str(above.back().get("mine", "")))
			_spots.append({"at": at, "radius": 14.0, "text": said})
			continue
		var kind: String = str(point.kind)
		if kind == "hall":
			## A hall whose Warden still stands is drawn live, with the stretch below it.
			if _hall_beaten(int(point.depth)):
				_medallion(at, 12.0, "warden", 0.85)
				_spots.append({"at": at, "radius": 12.0, "text": _hall_words(int(point.depth))})
			continue
		var face: Dictionary = _face(kind, str(point.get("oddity", "")), true)
		_medallion(at, 12.0, str(face.tone), 0.85, Color(0, 0, 0, 0), str(face.mark))
		var words: String = "Depth %d: %s" % [int(point.depth), "a dark mouth, and then a fight" if bool(point.get("hidden", false)) and kind == "hidden" else str(face.words)]
		_spots.append({"at": at, "radius": 12.0, "text": words})

func _draw_loose_offers() -> void:
	## A run from before the way was charted: the offers, spread across the rock.
	var offers: Array = _offers()
	var from := Vector2(_x(_trail_lane(int(run.depth))), _y(float(run.depth)))
	for index in range(offers.size()):
		var offer: Dictionary = offers[index]
		var at := Vector2(_x((float(index) + 0.5) / float(offers.size())), _y(float(run.depth) + 1.0))
		var kind: String = "hidden" if bool(offer.get("hidden", false)) else str(offer.get("kind", "fight"))
		_stroke(_curve(from, at), DeepUi.CHAMBER_colorS.get(kind, DeepUi.MUTED), 4.0)
		_medallion(at, 17.0, kind, 1.0)
		_spots.append({"at": at, "radius": 17.0, "text": "Take this tunnel", "offer": str(offer.id)})
	var path: Array = run.get("path", [])
	var last_kind: String = str((path.back() as Dictionary).get("kind", "fight")) if not path.is_empty() and path.back() is Dictionary else "landing"
	_draw_party(from, str(DeepUi.CHAMBER_GLYPHS.get(last_kind, "lift")))

func _stretch_ways(map: Dictionary, positions: Dictionary, facts: Dictionary) -> void:
	var nodes: Dictionary = map.get("nodes", {})
	var here: String = facts.here
	var visited: Dictionary = facts.visited
	var ahead: Dictionary = facts.ahead
	var lit_way: Dictionary = facts.lit_way
	var picked: String = facts.picked
	## The ways between chambers, drawn as far as the lantern (or a lit stretch) shows.
	var visible_depth: int = mini(int(map.get("to", 0)), maxi(int(run.get("depth", 0)) + DeepDescent.lantern_reach(run), DeepDescent.lit_to(run)))
	## Every way is drawn, down to the landing: the ones past the lantern only as faint lines
	## between unknown chambers, so the shape of what is below can be read but not its rooms.
	var sources: Array = ["head"] if here.is_empty() else []
	for node_id in nodes:
		sources.append(node_id)
	for id in sources:
		var children: Array = DeepDescent.row_of(map, int(map.from) + 1) if id == "head" else nodes[id].next
		## Below a Warden's landing the ways down start from its hall.
		var a: Vector2 = positions.get("hall", positions.head) if id == "head" else positions[id]
		for child in children:
			var b: Vector2 = positions.get(str(child), Vector2.ZERO)
			var line: PackedVector2Array = _curve(a, b)
			var child_depth: int = int(map.get("to", 0)) if str(child) == "landing" else int(nodes.get(str(child), {}).get("depth", 0))
			## Facet: straight hard lines, lit in the color of where they lead, slate otherwise.
			if child_depth > visible_depth:
				_stroke(line, Color(UNSEEN, 0.55), 2.0)
				continue
			var from_here: bool = (id == "head" and here.is_empty()) or id == here
			var taken: bool = visited.has(str(child)) and (id == "head" or visited.has(str(id)))
			var node: Dictionary = nodes.get(str(child), {})
			var kind: String = "landing" if str(child) == "landing" else (str(node.get("kind", "fight")) if DeepDescent.revealed(run, node) else "hidden")
			var tone: Color = DeepUi.CHAMBER_colorS.get(kind, DeepUi.PAPER)
			if taken:
				_stroke(line, _tint(), 4.0)
			elif from_here and bool(facts.choosing):
				var hot: bool = picked == str(child)
				_stroke(line, tone if hot else tone.darkened(0.18), 6.0 if hot else 4.0)
				_flows.append({"line": line, "tone": tone.lightened(0.45), "offset": float(str(child).hash() % 97) / 97.0})
			elif ahead.has(str(id)) and ahead.has(str(child)):
				var on_way: bool = lit_way.has(str(id)) and lit_way.has(str(child))
				_stroke(line, tone if on_way else Color(UNSEEN, 1.0 if lit_way.is_empty() else 0.6), 4.0 if on_way else 3.0)
			else:
				_stroke(line, Color(UNSEEN, 0.4), 2.0)
	## Fog below what the lantern shows, inside the panel's leaning ends.
	if not bool(map.get("lit", false)):
		var fog_top: float = _fog_top()
		var fog_full: float = fog_top + _step * 0.7
		if fog_top < _bottom():
			var shade := DeepUi.INK
			var poly: PackedVector2Array = _band(fog_top, fog_full)
			_canvas.draw_polygon(poly, PackedColorArray([Color(shade, 0.0), Color(shade, 0.0), Color(shade, 0.7), Color(shade, 0.7)]))
			if fog_full < size.y:
				_canvas.draw_colored_polygon(_band(fog_full, size.y), Color(shade, 0.7))

func _fog_top() -> float:
	return _y(float(int(run.get("depth", 0)) + DeepDescent.lantern_reach(run)) + 0.45)

func _plan_chambers(map: Dictionary, positions: Dictionary, facts: Dictionary) -> Array:
	## What each chamber on the stretch draws and says, all but how it moves: one entry each,
	## with the hover spot it puts down (an offered chamber's spot bobs with it, so it has none).
	var out: Array = []
	var nodes: Dictionary = map.get("nodes", {})
	var here: String = facts.here
	var visited: Dictionary = facts.visited
	var ahead: Dictionary = facts.ahead
	var lit_way: Dictionary = facts.lit_way
	var picked: String = facts.picked
	var choosing: bool = facts.choosing
	var seen_to: int = mini(int(map.get("to", 0)), int(run.get("depth", 0)) + DeepDescent.lantern_reach(run))
	var my_vote: String = _voted(DeepDescent.player(run, local_id))
	for id in nodes:
		if id == "landing":
			continue
		var node: Dictionary = nodes[id]
		var at: Vector2 = positions[id]
		if _fade(at.y) <= 0.0:
			continue
		if int(node.get("depth", 0)) > seen_to:
			## Past the lantern: a chamber is there, and nothing more is known of it.
			out.append({"draw": "unknown", "at": at, "spot": {"at": at, "radius": 12.0, "text": "Depth %d: not seen yet. The lantern shows two floors ahead." % int(node.depth)}})
			continue
		var offered: bool = choosing and _is_offer(id)
		var strength: float = 1.0 if (offered or ahead.has(id) or visited.has(id) or id == here) else 0.28
		if not lit_way.is_empty() and ahead.has(id) and not lit_way.has(id) and not offered:
			strength = 0.55
		var seen: bool = DeepDescent.revealed(run, node) or visited.has(id)
		if offered:
			var kind: String = str(node.kind) if seen else "hidden"
			var hot: bool = picked == id
			out.append({"draw": "offer", "id": id, "at": at, "kind": kind, "tone": DeepUi.CHAMBER_colorS.get(kind, DeepUi.MUTED), "mine": my_vote == id,
				"hot": hot, "radius": 19.0 if hot else 17.0,
				"text": "Depth %d: %s. %s to take this tunnel." % [int(node.depth), _kind_words(kind), "Tap" if DeepUi.phone else "Click"]})
			continue
		var entry: Dictionary = {"at": at, "strength": strength}
		var words: String = ""
		if seen:
			var face: Dictionary = _face(str(node.kind), str(node.get("oddity", "")), visited.has(id) or id == here)
			entry.merge({"draw": "seen", "radius": 14.0 if id != here else 15.0, "tone": str(face.tone), "mark": str(face.mark)})
			words = "Depth %d: %s" % [int(node.depth), str(face.words)]
		else:
			entry.merge({"draw": "glint", "glint": DeepDescent.glint(node)})
			words = "Depth %d: %s" % [int(node.depth), str(GLINT_WORDS.get(DeepDescent.glint(node), ""))]
		if not ahead.has(id) and not visited.has(id) and id != here:
			words += " (out of reach now)"
		entry.spot = {"at": at, "radius": 14.0, "text": words}
		out.append(entry)
	return out

func _stretch_chambers(map: Dictionary, positions: Dictionary, facts: Dictionary, chambers: Array) -> void:
	var here: String = facts.here
	var here_at: Vector2 = facts.here_at
	var ahead: Dictionary = facts.ahead
	## Sparks running down the ways the party can take.
	for flow in _flows:
		_flow(flow.line, flow.tone, float(flow.offset))
	## Wisps drifting through the fog.
	if not bool(map.get("lit", false)):
		var fog_top: float = _fog_top()
		for k in range(5):
			var drift: float = fmod(_clock * (8.0 + float(k) * 3.0) + float(k) * 97.0, size.x + 160.0) - 80.0
			var wisp_y: float = fog_top + _step * (0.5 + 0.35 * float(k))
			if wisp_y < _bottom():
				_glow(Vector2(drift, wisp_y), Vector2(170, 34), Color(0.55, 0.6, 0.7, 0.05 * _fade(wisp_y)))
	## The chambers, as `_plan_chambers` laid them out.
	for entry in chambers:
		var at: Vector2 = entry.at
		match str(entry.draw):
			"unknown":
				_draw_unknown(at)
			"offer":
				## A way on: its diamond at full color, held still (a target never moves). The one
				## pointed at stands larger and breathes brighter; the one you picked wears an edge
				## of the accent.
				var mine: bool = entry.mine
				var hot: bool = entry.hot
				var radius: float = entry.radius
				if hot:
					var breath: float = 0.5 + 0.5 * sin(_clock * 7.8)
					var tone: Color = DeepUi.CHAMBER_colorS.get(str(entry.kind), DeepUi.MUTED)
					_canvas.draw_colored_polygon(_diamond(at, radius * 1.4 + 3.0), Color(tone.lightened(0.5), 0.35 * breath * _fade(at.y)))
				_medallion(at, radius, str(entry.kind), 1.0, DeepUi.PAPER if mine else Color(0, 0, 0, 0))
				_draw_voters(str(entry.id), at, radius * 1.4)
				_spots.append({"at": at, "radius": radius, "text": entry.text, "offer": entry.id})
				continue
			"seen":
				_medallion(at, float(entry.radius), str(entry.tone), float(entry.strength), Color(0, 0, 0, 0), str(entry.mark))
			_:
				_draw_glint(at, str(entry.glint), float(entry.strength))
		_spots.append(entry.spot)
	if int(map.get("to", 0)) <= int(run.get("depth", 0)) + 1:
		_draw_landing(map, positions, ahead.has("landing") or here.is_empty())
	elif positions.has("landing"):
		## The landing is always known to be there, even before the lantern reaches it.
		_draw_landing(map, positions, false)
	## The hall below the landing the stretch starts from, while its Warden stands.
	if positions.has("hall") and not _hall_beaten(int(map.get("from", 0))):
		_draw_hall(positions.hall, int(map.get("from", 0)), true)
		var hall_spot: Dictionary = {"at": positions.hall, "radius": 15.0, "text": _hall_words(int(map.get("from", 0)))}
		if _is_offer("warden"):
			## A Warden's landing has one way down, into the hall: the chart takes it too.
			hall_spot.offer = "warden"
			hall_spot.radius = 18.0
			hall_spot.text += " %s to go down to it." % ("Tap" if DeepUi.phone else "Click")
			var pulse: float = 1.0 + 0.08 * sin(_clock * 3.0)
			_canvas.draw_arc(positions.hall, 22.0 * pulse, 0, TAU, 40, Color(DeepUi.CHAMBER_colorS.warden, 0.8 * _fade(positions.hall.y)), 3.0, true)
			_draw_voters("warden", positions.hall, 18.0)
		_spots.append(hall_spot)
	## The party's diamond wears the mark of where it stands.
	var mark: String = "lift" if int(map.get("from", 0)) > 0 else "anvil"
	if not here.is_empty():
		var node: Dictionary = map.get("nodes", {}).get(here, {})
		mark = str(_face(str(node.get("kind", "fight")), str(node.get("oddity", "")), true).mark)
	elif _in_hall():
		mark = "crown"
	_draw_party(here_at, mark)

# --- every mine (zoomed out) -----------------------------------------------------------------

## The bands' status words, by what the run is to each mine.
const NUMERALS: Array = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const MINE_STATUS: Dictionary = {"done": "BEATEN", "here": "HERE", "ahead": "AHEAD", "off": "NOT THIS RUN"}

func _mine_bands() -> Array:
	## One band per mine, shallowest first, filling the panel under its header:
	## {key, rect, state ("done", "here", "ahead", "off"), bottom, landings, wardens, beaten,
	## boss, deepest}. `done` is a mine this run has beaten and pushed on from, `here` the one
	## it is in, `ahead` the mines it can still push on into, `off` the rest (above where the
	## run began, or off its way).
	var done: Dictionary = {}
	for record in run.get("mines_done", []):
		if record is Dictionary:
			done[str(record.get("mine", ""))] = record
	var here: String = str(run.get("mine", ""))
	var ahead: Dictionary = {}
	if DeepDescent.branching(run):
		## A run that chooses its mines at forks: any middle mine it has not been in, while a fork
		## is still to come, and the Rift at the end. Past the last fork, only the Rift.
		if DeepDescent.run_slot(run) < DeepDescent.run_mines():
			for key in DeepDescent.middle_mines():
				if not done.has(str(key)) and str(key) != here:
					ahead[str(key)] = true
		if not DeepDescent.endless_mine().is_empty() and DeepDescent.endless_mine() != here:
			ahead[DeepDescent.endless_mine()] = true
	else:
		var next: String = str(DeepContent.mine(here).get("next", ""))
		while not next.is_empty() and not ahead.has(next) and next != here:
			ahead[next] = true
			next = str(DeepContent.mine(next).get("next", ""))
	var keys: Array = DeepContent.mines_in_order()
	var top: float = TOP + 2.0
	var foot: float = size.y - 16.0
	var band_h: float = (foot - top) / float(maxi(1, keys.size()))
	var out: Array = []
	for index in range(keys.size()):
		var key: String = str(keys[index])
		var state: String = "done" if done.has(key) else ("here" if key == here else ("ahead" if ahead.has(key) else "off"))
		var entry: Dictionary = {"key": key, "state": state, "rect": Rect2(Vector2(SIDE_BORDER, top + band_h * float(index)), Vector2(size.x - SIDE_BORDER * 2.0, band_h))}
		var bottom: int = DeepContent.mine_bottom(key)
		var landings: Array = []
		var wardens: Array = DeepContent.mine(key).get("warden_depths", []).duplicate()
		if bottom > 0:
			wardens.append(bottom)
			## A landing stands only before a Warden or the boss (December 9, 2026): no plain
			## lifts between them (`DeepDescent.plan_shaft`).
			for d in wardens:
				if int(d) < bottom:
					landings.append(int(d))
		var beaten: Array = []
		var boss: bool = false
		var deepest: int = 0
		if state == "here":
			var schedule: Dictionary = run.get("schedule", {})
			bottom = DeepDescent.bottom_of(run)
			if not schedule.get("landings", []).is_empty():
				landings = schedule.landings.filter(func(d: Variant) -> bool: return int(d) < bottom or bottom <= 0)
			if not schedule.get("wardens", []).is_empty():
				wardens = schedule.wardens.duplicate()
			beaten = run.get("records", {}).get("wardens", [])
			boss = bool(run.get("records", {}).get("boss", false))
			deepest = int(run.get("depth", 0))
		elif state == "done":
			var record: Dictionary = done[key]
			beaten = record.get("wardens", [])
			boss = bool(record.get("boss", false))
			deepest = int(record.get("deepest", bottom))
			## Its place in a run that branches (DeepDescent.mine_record).
			entry.slot = int(record.get("slot", 0))
		entry.merge({"bottom": bottom, "landings": landings, "wardens": wardens, "beaten": beaten, "boss": boss, "deepest": deepest})
		out.append(entry)
	return out

func _track(entry: Dictionary) -> Dictionary:
	## Where a band's depth track runs: {from, to, y}, and the x of a depth along it.
	var rect: Rect2 = entry.rect
	var from_x: float = float(SIDE_BORDER) + 30.0
	return {"from": from_x, "to": rect.end.x - 18.0, "y": rect.end.y - minf(16.0, rect.size.y * 0.22)}

func _track_x(entry: Dictionary, track: Dictionary, depth: float) -> float:
	var bottom: int = int(entry.bottom)
	## A mine with no bottom is drawn to 48 floors, fading on past them.
	var span: float = float(bottom) if bottom > 0 else 48.0
	return lerpf(float(track.from), float(track.to), clampf(depth / span, 0.0, 1.0))

func _paint_mines() -> void:
	## The still layer, zoomed out: every mine a band of its own rock, the shaft through the
	## mines this run has walked, each band's depth track with its lifts and crowns, and the
	## words that say where the run is in it. Everything is written on it, nothing waits on a
	## hover, so it reads the same under a finger.
	var bands: Array = _mine_bands()
	## The shaft down the left edge, the numerals in a column of their own beside it, the names
	## after the widest numeral.
	var shaft_x: float = float(SIDE_BORDER) + 8.0
	var numeral_x: float = shaft_x + 9.0
	var name_size: int = _text(14)
	var name_x: float = numeral_x + DeepUi.caps_font().get_string_size("VIII", HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(11)).x + 8.0
	for entry in bands:
		var rect: Rect2 = entry.rect
		var key: String = str(entry.key)
		var state: String = str(entry.state)
		var mine: Dictionary = DeepContent.mine(key)
		var tone: Color = Color(str(mine.get("palette", "c9a26b")))
		var biome: Dictionary = Biomes.for_depth(key, 1)
		var walked: bool = state in ["done", "here"]
		## `Biomes.for_depth` hands its colors back resolved, so the rock is a Color already.
		var rock_raw: Variant = biome.get("rock", Color("3a3552"))
		var rock: Color = (rock_raw if rock_raw is Color else Color(str(rock_raw))).darkened(0.45 if walked else (0.62 if state == "ahead" else 0.78))
		## Each band its own rock, across the panel between its leaning ends; the one the party is
		## in edged in the accent, square (Facet).
		_canvas.draw_colored_polygon(_band(rect.position.y, rect.end.y), rock)
		_canvas.draw_line(Vector2(_left_at(rect.position.y), rect.position.y), Vector2(_right_at(rect.position.y), rect.position.y), DeepUi.INK, 2.0)
		if state == "here":
			var edge: PackedVector2Array = _band(rect.position.y + 3.0, rect.end.y - 2.0)
			edge[0].x += 3.0
			edge[3].x += 3.0
			edge[1].x -= 3.0
			edge[2].x -= 3.0
			edge.append(edge[0])
			_canvas.draw_polyline(edge, DeepUi.ACCENT, 2.0)
		## The shaft: lit through every mine walked, down to the party in the one it is in;
		## faint through the mines still ahead.
		var track: Dictionary = _track(entry)
		if walked:
			var low: float = rect.end.y if state == "done" else float(track.y)
			_canvas.draw_line(Vector2(shaft_x, rect.position.y), Vector2(shaft_x, low), Color(DeepUi.ACCENT, 0.75), 3.0)
			if state == "here":
				_canvas.draw_line(Vector2(shaft_x, low), Vector2(float(_track_x(entry, track, float(entry.deepest))), low), Color(DeepUi.ACCENT, 0.5), 2.0)
		elif state == "ahead":
			_canvas.draw_line(Vector2(shaft_x, rect.position.y), Vector2(shaft_x, rect.end.y), Color(DeepUi.LINE_HI, 0.35), 2.0)
		## Its numeral and name, and what the run is to it.
		var faded: float = 1.0 if walked else (0.75 if state == "ahead" else 0.45)
		var name_y: float = rect.position.y + minf(22.0, rect.size.y * 0.45)
		var tier: int = int(mine.get("tier", 0))
		var numeral: String = "∞" if DeepContent.is_endless(key) else (str(NUMERALS[tier - 1]) if tier >= 1 and tier <= NUMERALS.size() else str(tier))
		## A run that chooses its mines at forks numbers a mine by its place in this run, and only
		## once it has been in it: the mines' own order (I to VI, all "AHEAD") read as a six-mine
		## chain in a run of three (December 5, 2026).
		var forking: bool = DeepDescent.branching(run) and not DeepContent.is_endless(key)
		if forking:
			var place: int = DeepDescent.run_slot(run) if state == "here" else (int(entry.get("slot", 0)) if state == "done" else 0)
			numeral = str(NUMERALS[place - 1]) if place >= 1 and place <= NUMERALS.size() else ""
		_canvas.draw_string(DeepUi.caps_font(), Vector2(numeral_x, name_y), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(11), Color(tone, faded))
		var status: String = str(MINE_STATUS.get(state, ""))
		if state == "here":
			status = "HERE · DEPTH %d" % int(run.get("depth", 0))
		elif state == "done" and not bool(entry.boss):
			status = "LEFT"
		elif state == "ahead" and forking:
			## Not a mine the run will go through, but one a fork still to come may offer.
			status = "A FORK MAY OFFER IT"
		var status_w: float = DeepUi.caps_font().get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(10)).x
		_canvas.draw_string(DeepUi.text_face(name_size), Vector2(name_x, name_y), str(mine.get("name", key)), HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, rect.end.x - name_x - status_w - 22.0), name_size,
			Color(DeepUi.PAPER if walked else DeepUi.MUTED, faded))
		_canvas.draw_string(DeepUi.caps_font(), Vector2(rect.end.x - status_w - 10.0, name_y), status, HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(10),
			DeepUi.ACCENT if state == "here" else (DeepUi.GOOD if state == "done" else Color(tone, faded)))
		_static_spots.append({"at": Vector2(name_x + 40.0, name_y - 5.0), "radius": 22.0, "text": _mine_words(entry)})
		## The depth track: how far down the run has been, its lifts and its crowns.
		var y: float = float(track.y)
		_canvas.draw_line(Vector2(float(track.from), y), Vector2(float(track.to), y), Color(0, 0, 0, 0.6), 5.0)
		_canvas.draw_line(Vector2(float(track.from), y), Vector2(float(track.to), y), Color(DeepUi.LINE_HI, 0.3 * faded), 1.5)
		if int(entry.deepest) > 0:
			_canvas.draw_line(Vector2(float(track.from), y), Vector2(_track_x(entry, track, float(entry.deepest)), y), Color(DeepUi.ACCENT, 0.9), 3.0)
		if int(entry.bottom) <= 0:
			## No bottom: the track fades on into the dark.
			for k in range(6):
				var x: float = lerpf(float(track.to) - 60.0, float(track.to), float(k) / 5.0)
				_canvas.draw_circle(Vector2(x, y), 1.6, Color(DeepUi.MUTED, faded * (1.0 - float(k) / 6.0)))
		for d in entry.landings:
			var lx: float = _track_x(entry, track, float(d))
			_canvas.draw_line(Vector2(lx, y - 4.0), Vector2(lx, y + 4.0), Color(DeepUi.CHAMBER_colorS.get("landing", DeepUi.GOOD), 0.75 * faded), 1.5)
		for d in entry.wardens:
			var depth: int = int(d)
			var last: bool = int(entry.bottom) > 0 and depth == int(entry.bottom)
			var won: bool = bool(entry.boss) if last else entry.beaten.any(func(b: Variant) -> bool: return absi(int(b) - depth) <= (0 if state == "here" else 1))
			var cx: float = _track_x(entry, track, float(depth))
			var edge: float = 13.0 if last else 10.0
			_canvas.draw_circle(Vector2(cx, y), edge * 0.62, Color(0.03, 0.03, 0.05, 0.9 * faded))
			_glyph("crown", Vector2(cx, y), edge, Color(DeepUi.ACCENT if won else DeepUi.CHAMBER_colorS.warden, (1.0 if won else 0.85) * faded))
			var who: String = "the final boss" if last else "a Warden"
			_static_spots.append({"at": Vector2(cx, y), "radius": edge * 0.7, "text": "%s, depth %d: %s%s." % [str(mine.get("name", key)), depth, who, " (beaten)" if won else ""]})

func _mine_words(entry: Dictionary) -> String:
	var name: String = DeepContent.mine_name(str(entry.key))
	match str(entry.state):
		"done":
			return "%s: beaten and left behind on the way down." % name if bool(entry.boss) else "%s: the run came through it." % name
		"here":
			return "%s: the party is at depth %d." % [name, int(run.get("depth", 0))]
		"ahead":
			if DeepDescent.branching(run) and not DeepContent.is_endless(str(entry.key)):
				return "%s: one a fork below may offer. Beat this mine's final boss and choose it there." % name
			return "%s: below this mine. Beat its final boss and push on to reach it." % name
	return "%s: not on this run's way down." % name

func _draw_mines_live() -> void:
	## The live layer, zoomed out: the party's lantern where it stands in its mine.
	for entry in _mine_bands():
		if str(entry.state) != "here":
			continue
		var track: Dictionary = _track(entry)
		var at := Vector2(_track_x(entry, track, float(run.get("depth", 0))), float(track.y))
		var flicker: float = 0.85 + 0.15 * sin(_clock * 9.0) * sin(_clock * 4.3)
		## The party: a small diamond of the accent on a paper edge, the lantern over it.
		_canvas.draw_colored_polygon(_diamond(at, 10.0), DeepUi.PAPER)
		_canvas.draw_colored_polygon(_diamond(at, 7.5), DeepUi.ACCENT)
		_glyph("lantern", at + Vector2(0, -19), 12.0, Color(DeepUi.ACCENT_HI, flicker))
		_spots.append({"at": at, "radius": 12.0, "text": "The party is here: depth %d of %s." % [int(run.get("depth", 0)), DeepContent.mine_name(str(entry.key))]})

# --- every mine, as the run's route (December 9, 2026) -------------------------------------------
##
## Zoomed out on a run that chooses its mines at forks (every run since December 2026; the owner:
## "the All mines view needs to be updated for the new paradigm of branching mine selection"): the
## run's planned route as the next-mine screen draws it (DeepDescent.route_map, ConquestSheet.map):
## a row a place in the run, the Quarry at the top, the two mine II under it, the three mine III,
## the Rift at the foot; each mine a plate, joined by rails to the mines it leads to. The way the
## run went is a gold track, the ways still open dashed, the ways shut faint. The mine underfoot
## carries its depth track and the party's lantern; a beaten mine its check and its track walked;
## one still to come says what it is to the run ("NEXT FORK", "VIA THE SEEPS"); one the run can no
## longer reach is greyed under a lock. Everything is written on it, so a finger reads it too.

## What each plate says under its name, on the desk and (shorter) on the phone.
const ROUTE_WORDS: Dictionary = {"done": "BEATEN", "next": "NEXT FORK", "passed": "PASSED BY", "shut": "OUT OF REACH", "rift": "AHEAD", "sealed": "SEALED"}
const ROUTE_WORDS_PHONE: Dictionary = {"done": "BEATEN", "next": "NEXT", "later": "LATER", "passed": "PASSED", "shut": "CLOSED", "rift": "AHEAD", "sealed": "SEALED"}

var _route_key: Array = []
var _route_laid: Dictionary = {}

func _routed() -> bool:
	## A run that chooses its mines at forks shows its route; one from before them keeps the
	## shaft of every mine in a row (`_paint_mines`).
	return DeepDescent.branching(run)

func _route_plan() -> Dictionary:
	## {rows, reach, states, rects, here, here_row}: the route as this run stands on it, and where
	## each mine's plate goes in the panel. Worked out again when the run or the panel changes.
	var key: Array = [_run_serial, size]
	if key == _route_key:
		return _route_laid
	_route_key = key
	var here: String = str(run.get("mine", ""))
	var been: Array = DeepDescent.visited_mines(run)
	var rift: String = DeepDescent.endless_mine()
	var offers: Array = [] if DeepContent.is_endless(here) else DeepDescent.fork_offers(run)
	var rows: Array = []
	var reach: Dictionary = {}
	## The planned route; for a run not drawn that way (one off it, or set down deeper for a test)
	## the mines it went through and the ones its next fork offers, each joined to the next.
	var map: Dictionary = DeepDescent.route_map(run) if DeepDescent.on_route(run) else {}
	if not map.is_empty():
		for row in map.tiers:
			rows.append((row as Array).duplicate())
		reach = map.reach.duplicate(true)
	else:
		for mine in been:
			if not DeepContent.is_endless(str(mine)):
				rows.append([str(mine)])
		if not offers.is_empty() and not DeepContent.is_endless(str(offers[0])):
			rows.append(offers.duplicate())
		for index in range(rows.size() - 1):
			for from in rows[index]:
				reach[str(from)] = rows[index + 1].duplicate()
	## A mine the route names no ways from (the Quarry: both mine II lie under it) leads to the
	## whole next row; every mine of the last row leads to the Rift.
	for index in range(rows.size() - 1):
		for from in rows[index]:
			if not reach.has(str(from)):
				reach[str(from)] = rows[index + 1].duplicate()
	if not rift.is_empty() and not rows.is_empty():
		for from in rows[rows.size() - 1]:
			reach[str(from)] = [rift]
		rows.append([rift])
	## What the party can still get to from where it stands.
	var reachable: Dictionary = {}
	var frontier: Array = [here]
	while not frontier.is_empty():
		var at: String = str(frontier.pop_back())
		for to in reach.get(at, []):
			if not reachable.has(str(to)):
				reachable[str(to)] = true
				frontier.append(str(to))
	var here_row: int = 0
	for index in range(rows.size()):
		if rows[index].has(here):
			here_row = index
	var states: Dictionary = {}
	for index in range(rows.size()):
		for mine in rows[index]:
			var named: String = str(mine)
			var state: String = "shut"
			if named == here:
				state = "here"
			elif been.has(named):
				state = "done"
			elif DeepContent.is_endless(named):
				state = "sealed" if DeepDescent.rift_lost(run) else "rift"
			elif offers.has(named):
				state = "next"
			elif reachable.has(named):
				state = "later"
			elif index <= here_row:
				state = "passed"
			states[named] = state
	## The plates: a row a place, numbered down a column at the left; a row of one mine (the
	## Quarry, the Rift) narrower than the panel, a row of several shares it.
	var phone: bool = DeepUi.phone
	var top: float = TOP + (8.0 if phone else 14.0)
	var foot: float = size.y - EDGE - (10.0 if phone else 16.0)
	var count: int = maxi(1, rows.size())
	var gap: float = clampf((foot - top) * 0.07, 10.0 if phone else 14.0, 30.0)
	var row_h: float = minf((foot - top - gap * float(count - 1)) / float(count), 70.0 if phone else 100.0)
	var used: float = row_h * float(count) + gap * float(count - 1)
	var y: float = top + maxf(0.0, (foot - top - used) * 0.5)
	var column: float = DeepUi.caps_font().get_string_size("III", HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(13)).x + (14.0 if phone else 18.0)
	var rects: Dictionary = {}
	var numerals: Array = []
	for index in range(rows.size()):
		var row: Array = rows[index]
		var left: float = _left_at(y) + column
		var right: float = _right_at(y + row_h) - EDGE - (6.0 if phone else 10.0)
		var across: float = right - left
		var space: float = 6.0 if phone else 9.0
		var wide: float = across * 0.62 if row.size() == 1 else (across - space * float(row.size() - 1)) / float(row.size())
		var x: float = left + (across - wide * float(row.size()) - space * float(row.size() - 1)) * 0.5
		for mine in row:
			rects[str(mine)] = Rect2(Vector2(x, y), Vector2(wide, row_h))
			x += wide + space
		numerals.append({"y": y + row_h * 0.5, "text": "∞" if DeepContent.is_endless(str(row[0])) else ConquestSheet.slot_numeral(index + 1), "row": index})
		y += row_h + gap
	_route_laid = {"rows": rows, "reach": reach, "states": states, "rects": rects, "here": here, "here_row": here_row, "numerals": numerals}
	## A row whose plates cannot all say their line the desk's long way says it the short way, all
	## of it alike ("LATER" beside "VIA THE SEEPS" read as two different things).
	var short: Dictionary = {}
	if not phone:
		var caps: Font = DeepUi.caps_font()
		for index in range(rows.size()):
			for mine in rows[index]:
				var rect: Rect2 = rects[str(mine)]
				var state: String = str(states.get(str(mine), ""))
				var room: float = rect.size.x - _route_pad(rect) * 2.0 - (float(_caps(11)) + 4.0 if state in ["done", "shut", "sealed"] else 0.0)
				if caps.get_string_size(_route_said(_route_laid, str(mine), state), HORIZONTAL_ALIGNMENT_LEFT, -1, _caps(9)).x > room:
					short[index] = true
	_route_laid.short = short
	return _route_laid

func _route_pad(rect: Rect2) -> float:
	## How far a plate's words stand in from its leaning ends.
	return (6.0 if DeepUi.phone else 7.0) + rect.size.y * 0.05

func _route_track(mine: String, state: String) -> Dictionary:
	## How deep a mine of the route goes and how far the run went in it: {bottom, landings,
	## wardens, beaten, boss, deepest}, for the one underfoot and the ones beaten.
	var every: int = DeepDescent.landing_every()
	if state == "here":
		var bottom: int = DeepDescent.bottom_of(run)
		var schedule: Dictionary = run.get("schedule", {})
		var landings: Array = []
		var wardens: Array = []
		if bottom > 0:
			for d in range(every, bottom, every):
				landings.append(d)
		if not schedule.get("landings", []).is_empty():
			landings = schedule.landings.filter(func(d: Variant) -> bool: return int(d) < bottom or bottom <= 0)
		if not schedule.get("wardens", []).is_empty():
			wardens = schedule.wardens.duplicate()
		return {"bottom": bottom, "landings": landings, "wardens": wardens, "beaten": run.get("records", {}).get("wardens", []),
			"boss": bool(run.get("records", {}).get("boss", false)), "deepest": int(run.get("depth", 0))}
	for record in run.get("mines_done", []):
		if record is Dictionary and str(record.get("mine", "")) == mine:
			var tuning: Dictionary = DeepDescent.slot_tuning(int(record.get("slot", 1)))
			var bottom: int = int(tuning.get("depth", DeepContent.mine_bottom(mine)))
			## Its lifts stood before its Wardens (docs/MINES.md, December 9, 2026): the crowns
			## mark them.
			var landings: Array = []
			var wardens: Array = tuning.get("warden_depths", DeepContent.mine(mine).get("warden_depths", [])).duplicate()
			if bottom > 0 and not wardens.has(bottom):
				wardens.append(bottom)
			return {"bottom": bottom, "landings": landings, "wardens": wardens, "beaten": record.get("wardens", []),
				"boss": bool(record.get("boss", false)), "deepest": int(record.get("deepest", bottom))}
	return {}

func _route_via(plan: Dictionary, mine: String) -> String:
	## The mine II a mine further down is reached through: "the Seeps", or "either" for both.
	var from: Array = []
	for parent in plan.reach.keys():
		if plan.reach[parent].has(mine) and not DeepContent.is_endless(str(parent)):
			from.append(str(parent))
	if from.size() > 1:
		return "either"
	return DeepContent.mine_name(str(from[0])).trim_prefix("The ") if from.size() == 1 else ""

func _route_said(plan: Dictionary, mine: String, state: String) -> String:
	## A plate's line under its name.
	if state == "here":
		var tight: bool = DeepUi.phone
		for index in plan.get("short", {}).keys():
			if plan.rows[int(index)].has(mine):
				tight = true
		return "HERE · %d" % int(run.get("depth", 0)) if tight else "HERE · DEPTH %d" % int(run.get("depth", 0))
	var short: bool = DeepUi.phone
	for index in plan.get("short", {}).keys():
		if plan.rows[int(index)].has(mine):
			short = true
	if state == "later":
		var via: String = _route_via(plan, mine)
		return "LATER" if short or via.is_empty() else "VIA %s" % via.to_upper()
	return str((ROUTE_WORDS_PHONE if short else ROUTE_WORDS).get(state, ""))

func _route_tip(plan: Dictionary, mine: String, state: String) -> String:
	## What pointing at a plate (or holding it) says.
	var named: String = DeepContent.mine_name(mine)
	var place: String = DeepContent.mine_name(str(plan.here))
	match state:
		"here":
			return "%s: the party is here, at depth %d." % [named, int(run.get("depth", 0))]
		"done":
			return "%s: beaten on the way down." % named
		"next":
			return "%s: on offer at the next fork, once %s's final boss falls." % [named, place]
		"later":
			var via: String = _route_via(plan, mine)
			return "%s: a fork further down offers it, %s." % [named, "through either mine before it" if via == "either" else "only through %s" % ("the " + via if not via.begins_with("The") else via)]
		"passed":
			return "%s: passed by. The run went another way." % named
		"shut":
			return "%s: out of reach. The way to it was the mine the run passed by." % named
		"rift":
			return "The Rift: after the last mine's final boss. It has no bottom."
		"sealed":
			return "The Rift: sealed for this run. A keystone was left behind."
	return named

func _route_look(plan: Dictionary, from: String, to: String) -> String:
	## A rail's look: walked (the way the run went), open (a way it can still take), or faint.
	var a: String = str(plan.states.get(from, ""))
	var b: String = str(plan.states.get(to, ""))
	var walked: Array = ["done", "here"]
	if a in walked and b in walked:
		return "walked"
	if a in ["here", "next", "later"] and b in ["next", "later", "rift"]:
		return "open"
	return "faint"

func _rail_points(a: Rect2, b: Rect2) -> PackedVector2Array:
	## A rail from the foot of one plate to the head of the next, eased in and out as the next-mine
	## screen's are (ConquestSheet `_Rails`).
	var start := Vector2(a.get_center().x, a.end.y - 2.0)
	var finish := Vector2(b.get_center().x, b.position.y + 2.0)
	var bend: float = (finish.y - start.y) * 0.55
	var points := PackedVector2Array()
	for step in range(25):
		var t: float = float(step) / 24.0
		var u: float = 1.0 - t
		points.append(start * u * u * u + (start + Vector2(0, bend)) * 3.0 * u * u * t + (finish - Vector2(0, bend)) * 3.0 * u * t * t + finish * t * t * t)
	return points

func _dashes(points: PackedVector2Array, tone: Color, width: float, on: float, off: float) -> void:
	var drawing: bool = true
	var left: float = on
	for index in range(1, points.size()):
		var from: Vector2 = points[index - 1]
		var to: Vector2 = points[index]
		var seg: float = from.distance_to(to)
		var done: float = 0.0
		while done < seg:
			var step: float = minf(left, seg - done)
			if drawing:
				_canvas.draw_line(from.lerp(to, done / seg), from.lerp(to, (done + step) / seg), tone, width, true)
			done += step
			left -= step
			if left <= 0.0:
				drawing = not drawing
				left = on if drawing else off

func _paint_route() -> void:
	## The still layer, zoomed out on a run's route: the rails, then the plates over their ends.
	var plan: Dictionary = _route_plan()
	var phone: bool = DeepUi.phone
	var width: float = 4.0 if phone else 6.0
	var rift: String = DeepDescent.endless_mine()
	for from in plan.reach.keys():
		for to in plan.reach[from]:
			if not plan.rects.has(str(from)) or not plan.rects.has(str(to)):
				continue
			var points: PackedVector2Array = _rail_points(plan.rects[str(from)], plan.rects[str(to)])
			var into_rift: bool = str(to) == rift
			match _route_look(plan, str(from), str(to)):
				"walked":
					## A track: a dark bed, the bright line in it, and ties across it.
					var tone: Color = Color("b3a8ff") if into_rift else DeepUi.GOLD_HI
					_canvas.draw_polyline(points, Color("3a2f8a") if into_rift else DeepUi.GOLD_SHADOW, width + 3.0, true)
					_canvas.draw_polyline(points, tone, width * 0.55, true)
					var walked: float = 0.0
					for index in range(1, points.size()):
						var seg: Vector2 = points[index] - points[index - 1]
						walked += seg.length()
						if walked >= width * 2.2:
							walked = 0.0
							var across: Vector2 = seg.normalized().orthogonal() * (width * 0.75)
							_canvas.draw_line(points[index] - across, points[index] + across, tone.darkened(0.25), maxf(1.5, width * 0.25), true)
				"open":
					_dashes(points, Color("8b7dff", 0.75) if into_rift else Color("c3cbe4", 0.7), width * 0.5, 9.0, 7.0)
				_:
					_dashes(points, Color("5a6480", 0.45), maxf(1.5, width * 0.3), 3.0, 7.0)
	## The places' numerals down the left.
	for entry in plan.numerals:
		var said: String = str(entry.text)
		var font: Font = DeepUi.caps_font()
		var px: int = _caps(13)
		var lit: bool = int(entry.row) <= int(plan.here_row)
		_canvas.draw_string(font, Vector2(_left_at(float(entry.y)) + (8.0 if phone else 10.0), _baseline(font, float(entry.y), px)), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			DeepUi.ACCENT if int(entry.row) == int(plan.here_row) else (DeepUi.PAPER if lit else DeepUi.MUTED))
	for mine in plan.rects.keys():
		_route_plate(plan, str(mine))

func _route_plate(plan: Dictionary, mine: String) -> void:
	## One mine's plate on the route: its fill and frame say how the run stands to it, its name
	## and line are written on it, a beaten one and the one underfoot carry their depth track.
	var phone: bool = DeepUi.phone
	var state: String = str(plan.states.get(mine, ""))
	var rect: Rect2 = plan.rects[mine]
	var tone: Color = ConquestSheet.tone_of(mine)
	var fill: Color = ConquestSheet.GONE_FILL
	var line: Color = Color("2c3245")
	var line_w: float = 1.5
	var name_ink: Color = ConquestSheet.GONE_TEXT
	var said_ink: Color = ConquestSheet.GONE_TEXT
	match state:
		"done":
			fill = ConquestSheet.CLEARED_FILL
			line = ConquestSheet.CLEARED_HI
			line_w = 2.0
			name_ink = Color("fff1c8")
			said_ink = ConquestSheet.CLEARED_HI
		"here":
			fill = DeepUi.SLATE.lerp(tone, 0.42)
			line = DeepUi.ACCENT
			line_w = 3.0
			name_ink = DeepUi.PAPER
			said_ink = DeepUi.ACCENT
		"next":
			fill = DeepUi.SLATE_LOW.lerp(tone, 0.3)
			line = tone.lightened(0.15)
			line_w = 2.0
			name_ink = tone.lightened(0.6)
			said_ink = tone.lightened(0.4)
		"later":
			fill = DeepUi.SLATE_LOW.lerp(tone, 0.16)
			line = tone.darkened(0.25)
			name_ink = tone.lightened(0.35).lerp(DeepUi.MUTED, 0.3)
			said_ink = DeepUi.MUTED
		"rift":
			fill = Color("2f2766").lerp(tone, 0.3)
			line = tone.lightened(0.3)
			line_w = 2.0
			name_ink = Color("e4dcff")
			said_ink = Color("c9c4ff")
		"sealed":
			said_ink = Color("ff9d8f")
	var lean: float = rect.size.y * 0.1
	var plate: PackedVector2Array = _lean_box(rect, lean)
	var under := PackedVector2Array()
	for point in plate:
		under.append(point + Vector2(3.0, 3.0))
	_canvas.draw_colored_polygon(under, DeepUi.INK_DEEP)
	_canvas.draw_colored_polygon(plate, fill)
	if state in ["done", "here", "next", "rift"]:
		_dots_over(plate, 0.3)
	var ring: PackedVector2Array = plate.duplicate()
	ring.append(plate[0])
	_canvas.draw_polyline(ring, line, line_w, true)
	## Its name and its line, inside the lean; a mark at the right of the line.
	var pad: float = _route_pad(rect)
	var room: float = rect.size.x - pad * 2.0
	var named: String = DeepContent.mine_name(mine)
	if plan.rows.any(func(row: Array) -> bool: return row.has(mine) and row.size() >= 2):
		named = named.trim_prefix("The ")
	var face: Font = DeepUi.bold_font()
	var name_px: int = _fit_px(face, named, _text(11) if phone else _text(14), room)
	var caps: Font = DeepUi.caps_font()
	var said: String = _route_said(plan, mine, state)
	var mark: String = {"done": "check", "shut": "lock", "sealed": "lock"}.get(state, "")
	var mark_w: float = float(_caps(11)) + 4.0 if not mark.is_empty() else 0.0
	var said_px: int = _fit_px(caps, said, _caps(11) if phone else _caps(10), room - mark_w)
	said_px = maxi(said_px, _caps(9) if not phone else said_px)
	var track: Dictionary = _route_track(mine, state) if state in ["done", "here"] else {}
	var endless_here: bool = state == "here" and DeepContent.is_endless(mine)
	var tracked: bool = (not track.is_empty() or endless_here) and (state == "here" or not phone) and rect.size.y >= (40.0 if phone else 56.0)
	## The phone's plate is a name and one line tall: the mine underfoot gives its line to the
	## track, where the lantern says where the party is (and its frame that it is here).
	if phone and tracked:
		said = ""
	## The words stand at the top when a track runs along the foot, in the middle without one.
	var block: float = float(name_px) * 1.05 + float(said_px) * 1.2
	var first: float = rect.position.y + pad * 0.6 + float(name_px) * 0.95 if tracked else rect.get_center().y - block * 0.5 + float(name_px) * 0.9
	var x0: float = rect.position.x + pad
	_canvas.draw_string(face, Vector2(x0, first), named, HORIZONTAL_ALIGNMENT_LEFT, room, name_px, name_ink)
	var second: float = first + float(said_px) * 1.35
	if not said.is_empty():
		if not mark.is_empty():
			_glyph(mark, Vector2(x0 + float(_caps(11)) * 0.5, second - float(said_px) * 0.35), float(_caps(11)), said_ink)
		_canvas.draw_string(caps, Vector2(x0 + mark_w, second), said, HORIZONTAL_ALIGNMENT_LEFT, room - mark_w, said_px, said_ink)
	_static_spots.append({"rect": rect, "at": rect.get_center(), "radius": 0.0, "text": _route_tip(plan, mine, state)})
	if not tracked:
		return
	## The depth track along its foot: lifts as ticks, Wardens and the boss as crowns, lit as far
	## down as the run went.
	var ty: float = rect.end.y - (7.0 if phone else 11.0)
	var tx0: float = rect.position.x + pad
	var tx1: float = rect.end.x - pad - lean * 0.5
	_canvas.draw_line(Vector2(tx0, ty), Vector2(tx1, ty), Color(0, 0, 0, 0.6), 4.0)
	_canvas.draw_line(Vector2(tx0, ty), Vector2(tx1, ty), Color(DeepUi.LINE_HI, 0.35), 1.5)
	if endless_here:
		## No bottom: the track fades on into the dark.
		for k in range(6):
			_canvas.draw_circle(Vector2(lerpf(tx1 - 40.0, tx1, float(k) / 5.0), ty), 1.6, Color(DeepUi.MUTED, 1.0 - float(k) / 6.0))
		return
	var bottom: int = maxi(1, int(track.bottom))
	var at_x := func(depth: float) -> float: return lerpf(tx0, tx1, clampf(depth / float(bottom), 0.0, 1.0))
	if int(track.deepest) > 0:
		_canvas.draw_line(Vector2(tx0, ty), Vector2(at_x.call(float(track.deepest)), ty), Color(DeepUi.GOLD_HI if state == "done" else DeepUi.ACCENT, 0.9), 2.5)
	for d in track.landings:
		var lx: float = at_x.call(float(d))
		_canvas.draw_line(Vector2(lx, ty - 3.5), Vector2(lx, ty + 3.5), Color(DeepUi.CHAMBER_colorS.get("landing", DeepUi.GOOD), 0.75), 1.5)
	for d in track.wardens:
		var depth: int = int(d)
		var last: bool = depth == bottom
		var won: bool = bool(track.boss) if last else track.beaten.any(func(b: Variant) -> bool: return absi(int(b) - depth) <= (0 if state == "here" else 1))
		var cx: float = at_x.call(float(depth))
		var edge: float = (9.0 if last else 7.5) if phone else (12.0 if last else 9.5)
		_canvas.draw_circle(Vector2(cx, ty), edge * 0.62, Color(0.03, 0.03, 0.05, 0.9))
		_glyph("crown", Vector2(cx, ty), edge, Color(DeepUi.ACCENT if won else DeepUi.CHAMBER_colorS.warden, 1.0 if won else 0.85))
		_static_spots.append({"at": Vector2(cx, ty), "radius": edge * 0.7, "text": "%s, depth %d: %s%s." % [DeepContent.mine_name(mine), depth, "the final boss" if last else "a Warden", " (beaten)" if won else ""]})

func _draw_route_live() -> void:
	## The live layer on the route: the party's lantern on the track of the mine it is in, and
	## sparks running down the ways it can still take from there.
	var plan: Dictionary = _route_plan()
	var here: String = str(plan.here)
	if not plan.rects.has(here):
		return
	var phone: bool = DeepUi.phone
	var rect: Rect2 = plan.rects[here]
	for to in plan.reach.get(here, []):
		if plan.rects.has(str(to)) and _route_look(plan, here, str(to)) == "open":
			var points: PackedVector2Array = _rail_points(rect, plan.rects[str(to)])
			for k in range(2):
				var t: float = fmod(_clock * 0.35 + float(k) * 0.5, 1.0)
				var at: Vector2 = points[int(t * float(points.size() - 1))]
				_canvas.draw_colored_polygon(_diamond(at, 3.0 if phone else 3.6), Color(DeepUi.ACCENT, 0.85 * sin(t * PI)))
	var lean: float = rect.size.y * 0.1
	var pad: float = _route_pad(rect)
	if rect.size.y < (40.0 if phone else 56.0):
		return
	var ty: float = rect.end.y - (7.0 if phone else 11.0)
	var tx0: float = rect.position.x + pad
	var tx1: float = rect.end.x - pad - lean * 0.5
	var bottom: int = DeepDescent.bottom_of(run)
	var depth: int = int(run.get("depth", 0))
	var at := Vector2(lerpf(tx0, tx1, clampf(float(depth) / float(bottom if bottom > 0 else 48), 0.0, 1.0)), ty)
	var flicker: float = 0.85 + 0.15 * sin(_clock * 9.0) * sin(_clock * 4.3)
	_canvas.draw_colored_polygon(_diamond(at, 8.0 if phone else 10.0), DeepUi.PAPER)
	_canvas.draw_colored_polygon(_diamond(at, 6.0 if phone else 7.5), DeepUi.ACCENT)
	_glyph("lantern", at + Vector2(0, -12.0 if phone else -16.0), 10.0 if phone else 12.0, Color(DeepUi.ACCENT_HI, flicker))
	_spots.append({"at": at, "radius": 12.0, "text": "The party is here: depth %d of %s." % [depth, DeepContent.mine_name(here)]})

func _kind_words(kind: String) -> String:
	match kind:
		"fight": return "a fight"
		"elite": return "an elite: a harder fight, a better stone or more max HP"
		"vein": return "a pyrite vein to strike"
		"motherlode": return "a motherlode: a vein with rich seams besides"
		"oddity": return "an oddity"
		"merchant": return "a merchant: buy stones, sell, and appraise"
		"smithy": return "a smithy: a die a size bigger or smaller"
		"carver": return "a carver: raise, lower, or etch a die face"
		"hidden": return "a dark mouth: anything could be down there"
		"well": return "a wishing well: throw something precious down it"
		"vat": return "a vat: dip a die in a new material, or melt it plain"
		"altar": return "an altar: five gems given up for one"
		"rest_stop": return "a rest stop: heal, or cook a meal for more max HP"
		"gemcutter": return "a gemcutter: recut, fire, or appraise a stone"
		"landing": return "a landing"
	return kind

func _draw_glint(at: Vector2, glint: String, strength: float) -> void:
	var tone: Color = GLINT_TONES.get(glint, DeepUi.MUTED)
	var fade: float = _fade(at.y) * strength
	var twinkle: float = 0.5 + 0.5 * sin(_clock * (2.2 + float(int(at.x) % 5) * 0.4) + at.x * 0.13)
	## Facet: a slate diamond, its glint's mark in the glint's color.
	_canvas.draw_colored_polygon(_diamond(at, 16.0), Color(UNSEEN.lerp(DeepUi.SLATE, clampf(1.0 - strength, 0.0, 0.7)), _fade(at.y)))
	if glint == "dark":
		_glyph("question", at, 15.0, Color(tone.lightened(0.3), 0.7 * fade))
		return
	_glyph(str(GLINT_GLYPHS.get(glint, "question")), at, 16.0, Color(tone, (0.45 + 0.55 * twinkle) * fade))
	if glint == "glittering" and twinkle > 0.8:
		var spark: Vector2 = at + Vector2(7, -7)
		var arm: float = 5.0 * (twinkle - 0.8) / 0.2
		_canvas.draw_line(spark - Vector2(arm, 0), spark + Vector2(arm, 0), Color(1, 0.95, 0.8, fade), 1.2, true)
		_canvas.draw_line(spark - Vector2(0, arm), spark + Vector2(0, arm), Color(1, 0.95, 0.8, fade), 1.2, true)

func _draw_voters(id: String, at: Vector2, radius: float) -> void:
	## Everyone who has picked this way, you included, in their own seat's color: the same
	## orbs the mouth in the room hangs over its arch.
	var count: int = 0
	for other in run.get("players", []):
		if _voted(other) == id:
			var dot: Vector2 = at + Vector2(radius + 7.0, -radius * 0.55 + float(count) * 10.0)
			_canvas.draw_colored_polygon(_diamond(dot, 6.0), Color(DeepUi.INK, _fade(at.y)))
			_canvas.draw_colored_polygon(_diamond(dot, 4.2), Color(SEATS[int(other.get("seat", 0)) % SEATS.size()], _fade(at.y)))
			count += 1

func _draw_landing(map: Dictionary, positions: Dictionary, reachable: bool) -> void:
	var at: Vector2 = positions.landing
	var landing: int = int(map.get("to", 0))
	if positions.has("hall_below"):
		## Its Warden's hall, below it: the landing comes first, then the hall, then the way on.
		_stroke(_curve(at, positions.hall_below), Color(DeepUi.CHAMBER_colorS.warden, 0.55 if reachable else 0.3), 2.0)
		_draw_hall(positions.hall_below, landing, reachable)
		_spots.append({"at": positions.hall_below, "radius": 15.0, "text": _hall_words(landing)})
	var fade: float = _fade(at.y)
	var tone: Color = DeepUi.CHAMBER_colorS.landing
	if fade <= 0.0:
		return
	## Facet: the landing's diamond in its teal with the lift in ink, sunk toward the slate while
	## it cannot be reached yet; its word on an ink strip beside it.
	var half: float = 25.0
	_canvas.draw_colored_polygon(_diamond(at, half), Color(tone if reachable else tone.lerp(DeepUi.SLATE, 0.5), fade))
	_glyph("lift", at, half * 0.95, Color(DeepUi.INK, fade))
	var font: Font = DeepUi.caps_font()
	var px: int = _caps(11)
	var wide: float = font.get_string_size("LANDING", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var tall: float = float(px) * 1.45
	var strip := Rect2(at + Vector2(half + 6.0, -tall * 0.5), Vector2(wide + 14.0, tall))
	_canvas.draw_colored_polygon(_lean_box(strip, tall * DeepUi.LEAN_STRIP), Color(DeepUi.INK, fade))
	_canvas.draw_string(font, Vector2(strip.position.x + 7.0, _baseline(font, at.y, px)), "LANDING", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tone, fade))
	var words: String = "Depth %d: a landing with a lift. Rest, appraise, or use the well, then go up or down." % landing
	if positions.has("hall_below"):
		words += " The %s waits past it." % ("final boss" if DeepDescent.run_is_boss(run, landing) else "Warden")
	var spot: Dictionary = {"at": at, "radius": 19.0, "text": words}
	if _is_offer("landing"):
		## The last step of a stretch: the landing itself is the way on.
		spot.offer = "landing"
		spot.text = words + (" Tap to go down to it." if DeepUi.phone else " Click to go down to it.")
		var pulse: float = 0.5 + 0.5 * sin(_clock * 3.0)
		var edge: PackedVector2Array = _diamond(at, half + 5.0 + 2.0 * pulse)
		edge.append(edge[0])
		_canvas.draw_polyline(edge, Color(tone, (0.55 + 0.4 * pulse) * fade), 3.0)
	_spots.append(spot)

func _draw_hall(at: Vector2, depth: int, reachable: bool) -> void:
	## A Warden's hall whose Warden still stands: a crown in a threatening glow.
	var fade: float = _fade(at.y)
	if fade <= 0.0:
		return
	var tone: Color = DeepUi.CHAMBER_colorS.warden
	var threat: float = 54.0 + 8.0 * sin(_clock * 2.0)
	_glow(at, Vector2(threat, threat), Color(tone, (0.3 if reachable else 0.18) * fade))
	## Named and faced from the stretch's first floor (review card W2): its own picture in the
	## ring, a small crown on the ring, and its name beside it where "WARDEN" used to be.
	var key: String = DeepDescent.warden_key(run, depth)
	var face: Texture2D = _warden_face(key) if not key.is_empty() else null
	var radius: float = 17.0 if face != null else 15.0
	_canvas.draw_circle(at, radius, Color(tone.darkened(0.65), 0.97 * fade))
	if face != null:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for index in range(32):
			var unit := Vector2(cos(TAU * float(index) / 32.0), sin(TAU * float(index) / 32.0))
			points.append(at + unit * (radius - 1.0))
			uvs.append(Vector2(0.5, 0.5) + unit * 0.5)
		_canvas.draw_colored_polygon(points, Color(1, 1, 1, fade), uvs, face)
	_canvas.draw_arc(at, radius, 0, TAU, 32, Color(tone, (0.95 if reachable else 0.5) * fade), 2.2, true)
	if face != null:
		var badge: Vector2 = at + Vector2(radius * 0.72, -radius * 0.72)
		_canvas.draw_circle(badge, 6.5, Color(tone.darkened(0.6), fade))
		_glyph("crown", badge, 9.0, Color(tone.lightened(0.35), fade))
	else:
		_glyph("crown", at, 17.0, Color(tone.lightened(0.3), fade))
	var named: String = str(DeepContent.creature(key).get("name", "")).to_upper() if not key.is_empty() else ""
	if named.is_empty():
		named = "BOSS" if DeepDescent.run_is_boss(run, depth) else "WARDEN"
	## Its name on an ink strip beside the ring (Facet), cut short where the panel ends.
	var font: Font = DeepUi.caps_font()
	var px: int = _caps(11)
	var room: float = maxf(40.0, _right_at(at.y) - at.x - radius - 26.0)
	var wide: float = minf(room, font.get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var tall: float = float(px) * 1.45
	var strip := Rect2(at + Vector2(radius + 6.0, -tall * 0.5), Vector2(wide + 14.0, tall))
	_canvas.draw_colored_polygon(_lean_box(strip, tall * DeepUi.LEAN_STRIP), Color(DeepUi.INK, fade))
	_canvas.draw_string(font, Vector2(strip.position.x + 7.0, _baseline(font, at.y, px)), named, HORIZONTAL_ALIGNMENT_LEFT, room, px, Color(tone.lightened(0.15), fade))
	if reachable or int(_hall_drawn.get("depth", -1)) < 0:
		_hall_drawn = {"depth": depth, "at": at}

## Where the party stands (Facet): the largest diamond on the chart, the accent on a paper edge
## with a slate gap between, half this wide.
const PARTY_HALF: float = 31.0

func _draw_party(at: Vector2, mark: String = "") -> void:
	## Where the party stands: its diamond, wearing the mark of the chamber it is in, and the
	## lantern hung over it, flickering.
	var fade: float = _fade(at.y)
	if fade <= 0.0:
		return
	var flicker: float = 0.85 + 0.15 * sin(_clock * 9.0) * sin(_clock * 4.3)
	## Poster (board tunnels_chart): the gold tile over its hard shadow, and "YOU ARE HERE" on a
	## gold strip beside it (on its left where the panel's right edge would cut it).
	var half: float = PARTY_HALF - 6.0
	_shadowed(_diamond(at, half), DeepUi.GOLD, fade, 5.0)
	if not mark.is_empty():
		_glyph(mark, at, half * 0.9, Color(DeepUi.INK, fade))
	var lamp: Vector2 = at + Vector2(half * NODE_LEAN, -half - 9.0)
	_glyph("lantern", lamp, 15.0, Color(DeepUi.GOLD_HI, fade * flicker))
	var font: Font = DeepUi._spaced_caps()
	var px: int = _caps(11)
	var said: String = "YOU ARE HERE"
	var wide: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0
	var tall: float = float(px) * 1.6
	var x: float = at.x + half + 12.0
	if x + wide > _right_at(at.y) - EDGE - 4.0:
		x = at.x - half - 12.0 - wide
	var y: float = at.y - half + 2.0
	## Never over another chamber of the row: beside the party on the side clear of them, or
	## else under the party's tile, between the rows (UI audit, December 9, 2026, lane P, P-al:
	## on the phone's narrow chart it stood on the chamber left of the party; over the lantern it
	## went under the head band).
	var right_x: float = at.x + half + 12.0
	var left_x: float = at.x - half - 12.0 - wide
	var fits := func(at_x: float, at_y: float) -> bool:
		if at_x < _left_at(at_y) + 2.0 or at_x + wide > _right_at(at_y) - EDGE - 4.0:
			return false
		var box := Rect2(Vector2(at_x, at_y), Vector2(wide, tall))
		for spot in _spots:
			var c: Vector2 = spot.get("at", Vector2.INF)
			var r: float = float(spot.get("radius", 0.0))
			if c.distance_to(at) < 1.0:
				continue
			if box.grow(r).has_point(c):
				return false
		return true
	if not fits.call(x, y):
		if fits.call(right_x, y):
			x = right_x
		elif fits.call(left_x, y):
			x = left_x
		else:
			x = clampf(at.x - wide * 0.5, _left_at(at.y) + 2.0, _right_at(at.y) - EDGE - 4.0 - wide)
			y = at.y + half + 6.0
	if x >= _left_at(y) + 2.0:
		var strip := Rect2(Vector2(x, y), Vector2(wide, tall))
		_canvas.draw_colored_polygon(_lean_box(strip, tall * DeepUi.LEAN_STRIP), Color(DeepUi.GOLD, fade))
		_canvas.draw_string(font, Vector2(strip.position.x + 8.0, _baseline(font, strip.get_center().y, px)), said, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(DeepUi.INK, fade))
	_spots.append({"at": at, "radius": 18.0, "text": "The party is here."})

func _draw_unknown(at: Vector2) -> void:
	## A chamber below the lantern's reach: a slate diamond with a question in it.
	var fade: float = _fade(at.y)
	if fade <= 0.0:
		return
	var half: float = 17.0
	_canvas.draw_colored_polygon(_diamond(at, half), Color(UNSEEN, fade))
	var font: Font = DeepUi.display_font()
	var px: int = int(round(half * 1.05))
	var wide: float = font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_canvas.draw_string(font, Vector2(at.x - wide * 0.5, _baseline(font, at.y, px)), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(DeepUi.PAPER, 0.85 * fade))
