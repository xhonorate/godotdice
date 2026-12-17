extends RefCounted
## The end of a run (the run screen's last page) and what the run moved forward, moved out of
## view/run/descent_screen.gd so it compiles the first time a run ends instead of with the screen
## (card T4, owner, December 6, 2026). The code is the screen's own, word for word; it reaches the
## screen's state and helpers through `_screen`.

## The screen this part belongs to (view/run/descent_screen.gd), untyped: a typed
## reference would compile the screen again with the part. (Not `s`: the screen names
## hundreds of locals and lambda parameters `s`, and any of them would hide it.)
var _screen

const GemIcons = preload("res://view/gems/gem_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const ShaftMap = preload("res://view/run/shaft_map.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const Roster = preload("res://view/home/roster.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const FallRecap = preload("res://view/run/parts/fall_recap.gd")

func _init(screen) -> void:
	_screen = screen

# --- the end of the run --------------------------------------------------------------------------
##
## The run ends on tabs over the room. Your run is the tally: six totals with what each one
## cost (overkill, damage blocked, overhealing, pyrite spent), the run's highlights, the Crown
## Jewel (the stone on the rail that did the most) and the way down. Party, in a party of two
## or more, is everyone side by side, the stat each one led crowned, the MVP crowned on their
## portrait, and the party compared on one chart. Haul is the lift card as it was: the stones
## coming home and the way to the workshop. A tab's numbers count up the first time it is
## seen; the music plays once, on the first tab.

## The run end's tabs. The haul has no tab of its own (review card A2, November 13, 2026): it
## rides along the foot of Your run, beside the button that opens it at home.
const HAND_WORDS: Dictionary = {"quint": "Five of a kind", "quad": "Four of a kind", "straight": "A straight", "full_house": "A full house",
	"triple": "Three of a kind", "two_pair": "Two pair", "pair": "A pair", "distinct": "All different", "nothing": "Nothing"}
## The order hands rank in, best first, for the one a run is remembered by.
const HAND_RANK: Array = ["quint", "quad", "straight", "full_house", "triple", "two_pair", "pair", "distinct", "nothing"]
## A color a seat, for the party's chart (checked apart under every kind of color vision).
const PARTY_TONES: Array = [Color("3a7fd9"), Color("b9871a"), Color("1f9e78"), Color("d4574c")]
func _show_over_tab(tab: String) -> void:
	_screen._over_tab = tab
	_screen.show_state(_screen.run)

func _best_hand(stats: Dictionary) -> Array:
	## The best hand the run rolled and how often: [words, times], or [] for none.
	var hands: Dictionary = stats.get("hands", {})
	for kind in HAND_RANK:
		if int(hands.get(kind, 0)) > 0:
			return [str(HAND_WORDS.get(kind, kind)), int(hands[kind])]
	return []

func _crown_jewel(unit: Dictionary, stats: Dictionary) -> Dictionary:
	## The stone on the rail at the end that did the most, by points: {stone, tally, points},
	## or nothing when no gem on it fired. The run's end takes fragile stones off the rail
	## (shattered, or a temporary one handed back), so those are looked at too.
	var gems: Dictionary = stats.get("gems", {})
	var best: Dictionary = {}
	for stone in DeepStone.rail_stones(unit) + unit.get("riders", []) + unit.get("shattered", []) + unit.get("handed_back", []):
		if not stone is Dictionary or DeepStone.is_birthstone(stone):
			continue
		var tally: Dictionary = gems.get(str(stone.get("id", "")), {})
		if tally.is_empty() or int(tally.get("fires", 0)) <= 0:
			continue
		var points: int = _screen.points_of(tally, false)
		if best.is_empty() or points > int(best.points) or (points == int(best.points) and int(tally.get("fires", 0)) > int(best.tally.get("fires", 0))):
			best = {"stone": stone, "tally": tally, "points": points}
	## A stone whose skill changed after it did its work (a Restless Rock, a Changing Face) is
	## credited as the skill it fired as most, not the one it ends the run as. A tally kept
	## before the skill was noted has none, and names the stone as it stands.
	if not best.is_empty():
		var fired_as: Dictionary = best.tally.get("as", {})
		var most: String = ""
		for key in fired_as:
			if most.is_empty() or int(fired_as[key]) > int(fired_as[most]):
				most = str(key)
		if not most.is_empty() and most != str(best.stone.get("skill", "")):
			var shown: Dictionary = best.stone.duplicate()
			shown.skill = most
			best.was = best.stone
			best.stone = shown
	return best

func _party_units() -> Array:
	var out: Array = _screen.run.get("players", []).duplicate()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("seat", 0)) < int(y.get("seat", 0)))
	return out

func _party_stats() -> Array:
	## What the party is compared on: [key, words, glyph, tint].
	return [["damage", "Damage dealt", "sword", DeepUi.ACCENT], ["block", "Block gained", "shield", DeepUi.BLOCK], ["healed", "Healed", "heart", DeepUi.HP],
		["slain", "Enemies slain", "skull", DeepUi.BAD], ["ore", "Pyrite dug", "ore", DeepUi.ORE], ["debuffs", "Debuffs applied", "drop", DeepUi.POISON],
		["best_hit", "Biggest hit", "hit", DeepUi.ACCENT_HI], ["best_turn", "Best turn", "flurry_burst", DeepUi.ACCENT_HI]]

func _leads(players: Array) -> Dictionary:
	## Who led each compared stat (by seat on a tie), where anyone did anything at all.
	var out: Dictionary = {}
	for entry in _party_stats():
		var key: String = str(entry[0])
		var best: int = 0
		for unit in players:
			var value: int = _screen.stat_value(_screen.tally_of(unit), key)
			if value > best:
				best = value
				out[key] = str(unit.id)
	return out

func _mvp(players: Array) -> Dictionary:
	## The party's MVP: the most points (see points_of), damage breaking a tie. {id, points}.
	var best: Dictionary = {}
	for unit in players:
		var stats: Dictionary = _screen.tally_of(unit)
		var points: int = _screen.points_of(stats, true)
		if best.is_empty() or points > int(best.points) or (points == int(best.points) and int(stats.damage) > int(best.damage)):
			best = {"id": str(unit.id), "points": points, "damage": int(stats.damage)}
	return best

func _count_up(label: Label, value: int, delay: float) -> void:
	## A number that ticks up from nothing to what it is, the way the seam's gold is paid out.
	## The label keeps the width of its full number while it counts, so nothing shifts.
	if value <= 0:
		return
	label.custom_minimum_size.x = label.get_minimum_size().x
	label.text = "0"
	var tween := label.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void: DeepAudio.play("tally", {"volume": 0.4}))
	tween.tween_method(func(v: float) -> void: label.text = DeepUi.number(int(round(v))), 0.0, float(value), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## The run end's tabs (board QF-Over): This run (the six counts, the Crown Jewel, the haul),
## The way down (the descent's figures down a shaft, and the highlights), and in a party The
## party. The way home stands in one place under every tab.
const OVER_TABS: Array = [["run", "star", "This run"], ["way", "descend", "The way down"], ["party", "party", "The party"]]
## The run end on the desk, in canvas pixels (board QF-Over): its color field's foot at the left
## and the right, the side margins, and the right column (the haul, the way home).
const OVER_BAND: Vector2 = Vector2(306.0, 280.0)
const OVER_SIDE: float = 56.0
const OVER_RIGHT: float = 588.0

func _page_over(content: VBoxContainer) -> void:
	## The end of a run (board QF-Over): a field in the mine's tint across the top with the
	## outcome in the biggest type on the screen, what the run was on an ink strip under it,
	## and the player's picture and name; then the tabs with the run's news beside them, and
	## the tab's pane, the way home always green at its foot right.
	var party: bool = _screen.run.get("players", []).size() > 1
	## A fall's recap (X1, fall_recap.gd): its own tab, and the one a fallen run opens on.
	var fell: bool = FallRecap.shows(_screen.run, _screen.me())
	if _screen._over_seen.is_empty() and fell and FallRecap.FIRST and _screen._over_tab == "run":
		_screen._over_tab = "fall"
	if (_screen._over_tab == "party" and not party) or (_screen._over_tab == "fall" and not fell) or not _screen._over_tab in ["run", "way", "party", "fall"]:
		_screen._over_tab = "run"
	if _screen._over_seen.is_empty():
		DeepAudio.play("defeat" if str(_screen.run.get("outcome", "")) == "fallen" else "victory")
	var animate: bool = not _screen._over_seen.has(_screen._over_tab) and not _screen._headless
	var first: bool = _screen._over_seen.is_empty()
	_screen._over_seen[_screen._over_tab] = true
	var phone: bool = DeepUi.phone
	_over_header(content, first and _screen._fresh)
	DeepUi.gap(content, DeepUi.pt(4) if phone else 30.0)
	var tabs_row := DeepUi.hbox(content, int(DeepUi.pt(6)) if phone else 10)
	tabs_row.name = "OverTabs"
	var tabs := DeepUi.hbox(tabs_row, int(DeepUi.pt(4)) if phone else 8)
	tabs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for entry in ([FallRecap.TAB] if fell else []) + OVER_TABS:
		if str(entry[0]) == "party" and not party:
			continue
		var tab := DeepUi.tab_button(tabs, str(entry[1]), str(entry[2]), _screen._over_tab == str(entry[0]), _show_over_tab.bind(str(entry[0])), 13 if phone else 16)
		tab.custom_minimum_size.y = DeepUi.pt(30) if phone else 48.0
	_news_chips(tabs_row)
	DeepUi.gap(content, DeepUi.pt(2) if phone else 14.0)
	var pane := DeepUi.vbox(content, int(DeepUi.pt(6)) if phone else 0)
	pane.name = "OverPane"
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## The phone's way home has a row of its own at the foot, under a line kept for the run's
	## news ("New in the bestiary: ...", `_place_toasts`), the cards ending above both (mobile
	## pass O1, December 3, 2026: it stood on the Crown Jewel's card with the news under it).
	_screen._over_foot = null
	if phone:
		var news := Control.new()
		news.name = "OverNews"
		news.custom_minimum_size.y = DeepUi.pt(_screen.OVER_NEWS_PT)
		news.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(news)
		_screen._over_foot = DeepUi.hbox(content, int(DeepUi.pt(6)))
		_screen._over_foot.name = "OverFoot"
		_screen._over_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	match _screen._over_tab:
		"fall":
			FallRecap.page(self, pane, animate)
		"party":
			_page_over_party(pane, animate)
		"way":
			_page_over_way(pane, animate)
		_:
			_page_over_run(pane, animate)

func _over_root() -> VBoxContainer:
	## The desk's run end takes the whole screen (the strip stands down for it, `_sync_strip`):
	## ink, the color field across its top (`OverBand`), and a column inside its margins.
	var page := Control.new()
	page.name = "OverPage"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen._page_holder.add_child(page)
	var ground := ColorRect.new()
	ground.color = DeepUi.INK
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(ground)
	var band := OverBand.new(_screen._mine_tone())
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = OVER_BAND.x + 10.0
	page.add_child(band)
	## Past 21:9 its ink and its field run on under the sides (card E3, December 6, 2026).
	DeepUi.bleed(ground)
	DeepUi.bleed(band)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(OVER_SIDE))
	margin.add_theme_constant_override("margin_right", int(OVER_SIDE))
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 32)
	page.add_child(margin)
	var column := DeepUi.vbox(margin, 0)
	column.name = "OverColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen._page_content = column
	return column

func _over_header(content: VBoxContainer, slam: bool) -> void:
	## The field's words: "YOUR RUN" on an ink chip, the outcome as large as the screen allows,
	## what the run was on an ink strip, and at the right the player's picture and name.
	var phone: bool = DeepUi.phone
	var unit: Dictionary = _screen.me()
	var stats: Dictionary = _screen.tally_of(unit)
	var outcome: String = str(_screen.run.get("outcome", ""))
	## An abandoned dig ends as a fall to the sim, but nobody died: it is titled for what it was.
	var named: String = "abandoned" if bool(_screen.run.get("abandoned", false)) else outcome
	var titles: Dictionary = {"extracted": "Extracted", "conquered": "The mine is yours", "fallen": "Fallen", "abandoned": "Abandoned"}
	var glyphs: Dictionary = {"extracted": "lift", "conquered": "crown", "fallen": "skull", "abandoned": "door"}
	var title: String = str(titles.get(named, named.capitalize()))
	var tone: Color = _screen._mine_tone()
	var holder: Container = content
	if phone:
		## The phone's head is one plate in the mine's tint: the words at the left, the player
		## at the right.
		var plate := PanelContainer.new()
		var field := DeepUi.poster_box(tone, DeepUi.family(tone).shadow, DeepUi.pt(3), DeepUi.pt(6), 0.0)
		field.dots = true
		field.content_margin_left = DeepUi.pt(12)
		field.content_margin_right = DeepUi.pt(12)
		field.content_margin_top = DeepUi.pt(5)
		field.content_margin_bottom = DeepUi.pt(5)
		_screen.wear(plate, field)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(plate)
		holder = plate
	var top := DeepUi.hbox(holder, int(DeepUi.pt(10)) if phone else 24)
	top.name = "OverHead"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not phone:
		## As tall as the field, so the tabs stand on the ink under its foot (board: y 330).
		top.custom_minimum_size.y = OVER_BAND.x - 30.0 - 6.0
	var left := DeepUi.vbox(top, int(DeepUi.pt(2)) if phone else 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## "YOUR RUN": the outcome's mark in its color on an ink chip.
	var kick := PanelContainer.new()
	var kick_box := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 6.0, 0.0)
	kick_box.content_margin_left = DeepUi.pt(6) if phone else 12.0
	kick_box.content_margin_right = DeepUi.pt(7) if phone else 14.0
	kick_box.content_margin_top = DeepUi.pt(1) if phone else 6.0
	kick_box.content_margin_bottom = DeepUi.pt(1) if phone else 6.0
	_screen.wear(kick, kick_box)
	kick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	kick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(kick)
	var kick_row := DeepUi.hbox(kick, int(DeepUi.pt(3)) if phone else 8)
	kick_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(kick_row, str(glyphs.get(named, "lift")), DeepUi.pt(10) if phone else 16.0, _screen._over_tone()).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(kick_row, "Today's seam" if not _screen.run.get("daily", {}).is_empty() else "Your run", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 11 if phone else 13).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The outcome: paper capitals in the display face, ink-edged over a hard ink shadow, as large
	## as the field's width lets it be (196 px for "Extracted", less for "The mine is yours").
	## The word leans and wears an ink edge: room at its left for both, so neither is cut.
	var big_room := MarginContainer.new()
	big_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_room.add_theme_constant_override("margin_left", int(DeepUi.pt(7)) if phone else 0)
	left.add_child(big_room)
	var big := DeepUi.label(big_room, title.to_upper(), 30 if phone else 168, DeepUi.PAPER)
	big.name = "OverWord"
	big.add_theme_font_override("font", DeepUi.display_font())
	big.add_theme_color_override("font_outline_color", DeepUi.INK)
	big.add_theme_constant_override("outline_size", int(DeepUi.pt(3)) if phone else 7)
	big.add_theme_color_override("font_shadow_color", DeepUi.INK)
	big.add_theme_constant_override("shadow_offset_x", int(DeepUi.pt(3)) if phone else 11)
	big.add_theme_constant_override("shadow_offset_y", int(DeepUi.pt(3)) if phone else 11)
	big.add_theme_constant_override("shadow_outline_size", int(DeepUi.pt(3)) if phone else 7)
	if not DeepUi.headless():
		big.material = DeepUi.lean_material()
	var room: float = DeepUi.pt(290) if phone else 1060.0
	var px: int = big.get_theme_font_size("font_size")
	var least: int = DeepUi.readable(18 if phone else 72)
	while px > least and DeepUi.display_font().get_string_size(big.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	big.add_theme_font_size_override("font_size", px)
	if not phone:
		## The boards' line height (.82): the word's box no taller than its capitals.
		big.add_theme_constant_override("line_spacing", -int(px * 0.3))
		left.add_theme_constant_override("separation", -int(px * 0.12))
	## What the run was: the mine's name, then the depth, the fights and the turns.
	var sub := PanelContainer.new()
	sub.name = "OverFacts"
	var sub_box := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 9.0, 0.0)
	sub_box.content_margin_left = DeepUi.pt(7) if phone else 22.0
	sub_box.content_margin_right = DeepUi.pt(8) if phone else 24.0
	sub_box.content_margin_top = DeepUi.pt(1) if phone else 4.0
	sub_box.content_margin_bottom = DeepUi.pt(1) if phone else 6.0
	_screen.wear(sub, sub_box)
	sub.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(sub)
	var facts := DeepUi.hbox(sub, int(DeepUi.pt(5)) if phone else 0)
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mine_named := DeepUi.facet_name(facts, DeepContent.mine_name(str(_screen.run.get("mine", ""))), 14 if phone else 32, DeepUi.GOLD_HI, DeepUi.INK)
	mine_named.uppercase = false
	mine_named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part in ["depth %d" % int(_screen.run.get("depth", 0)), DeepUi.plural(int(stats.fights), "fight"), DeepUi.plural(int(stats.turns), "turn")]:
		var dot: Control = _screen.Slant.new(DeepUi.GOLD, 0.0, Vector2(DeepUi.pt(3), DeepUi.pt(3)) if phone else Vector2(7, 7))
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var spot := DeepUi.center(facts)
		spot.custom_minimum_size.x = DeepUi.pt(10) if phone else 30.0
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spot.add_child(dot)
		dot.rotation = PI * 0.25
		var said := DeepUi.label(facts, part, 12 if phone else 21, DeepUi.PAPER)
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not DeepUi.headless():
			said.material = DeepUi.lean_material()
	_over_door(facts, named)
	if slam:
		DeepUi.slam(big, 0.05)
		DeepUi.slam(sub, 0.16)
	_over_who(top, unit)

static func sealed_words(run: Dictionary) -> String:
	## "1 Keystone", "0 Keystones": what a run won over a sealed Rift says on its end page, the
	## keystones it carried (the owner, December 10, 2026, review P-AH A: "instead of 'Rift sealed
	## - X keystones short' just say 'X Keystones'"; the door beside it shows the rest). "" for any
	## other run.
	if not DeepDescent.keystones_on(run) or DeepDescent.rift_open(run):
		return ""
	var held: int = DeepDescent.keystone_slots(run).filter(func(slot: Dictionary) -> bool: return str(slot.get("state", "")) == "taken").size()
	return "%d %s" % [held, "Keystone" if held == 1 else "Keystones"]

func _over_door(facts: Container, named: String) -> void:
	## A run won with the Rift's door still sealed (a keystone left in its rock, or never found):
	## the door's sockets as the run left them, the missing ones in coral, and what it was
	## short of, last on the strip of what the run was.
	var run: Dictionary = _screen.run
	var words: String = sealed_words(run) if named == "conquered" else ""
	if words.is_empty():
		return
	var phone: bool = DeepUi.phone
	var dot: Control = _screen.Slant.new(DeepUi.GOLD, 0.0, Vector2(DeepUi.pt(3), DeepUi.pt(3)) if phone else Vector2(7, 7))
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var spot := DeepUi.center(facts)
	spot.custom_minimum_size.x = DeepUi.pt(10) if phone else 30.0
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.add_child(dot)
	dot.rotation = PI * 0.25
	var door := DeepUi.hbox(facts, int(DeepUi.pt(1)) if phone else 2)
	door.name = "OverDoor"
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slots: Array = DeepDescent.keystone_slots(run)
	for place in range(slots.size()):
		## The run is over: a keystone not carried is one the door never got.
		var slot: Dictionary = (slots[place] as Dictionary).duplicate()
		if str(slot.get("state", "")) != "taken" and not str(slot.get("mine", "")).is_empty():
			slot.state = "left"
		var mark: TextureRect = Keystones.socket(door, slot, DeepUi.pt(13) if phone else 28.0, place)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.label(facts, words, 12 if phone else 21, Color("ff9d8f"))
	said.name = "OverDoorWords"
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not DeepUi.headless():
		said.material = DeepUi.lean_material()

func _over_who(parent: Node, unit: Dictionary) -> Control:
	## The player at the field's right: their picture in a square frame with cut corners (a
	## delver's painting will sit in it as well as their crest), the player's name in the display
	## face and the delver they went down as on an ink strip under it.
	var phone: bool = DeepUi.phone
	var who := DeepUi.hbox(parent, int(DeepUi.pt(6)) if phone else 20)
	who.name = "WhoBlock"
	who.size_flags_vertical = Control.SIZE_SHRINK_END if not phone else Control.SIZE_SHRINK_CENTER
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: float = DeepUi.pt(46) if phone else 164.0
	var face := Roster.Portrait.new(str(unit.get("character", "")), Vector2(edge, edge) * 0.86, false, false, false, DeepStone.birthstone_for(unit))
	face.mood = Roster.resting_mood(unit)
	var frame := PanelContainer.new()
	var frame_box := DeepUi.poster_box(face.tint.lerp(DeepUi.INK, 0.45), DeepUi.family(_screen._mine_tone()).shadow, DeepUi.pt(3) if phone else 8.0, 0.0, edge * 0.07)
	frame_box.cut = DeepUi.pt(5) if phone else 14.0
	frame_box.dots = true
	frame_box.line = DeepUi.INK
	frame_box.line_width = DeepUi.pt(2) if phone else 5.0
	_screen.wear(frame, frame_box)
	frame.custom_minimum_size = Vector2(edge, edge)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_child(frame)
	var middle := DeepUi.center(frame)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(face)
	var words := DeepUi.vbox(who, int(DeepUi.pt(2)) if phone else 10)
	words.alignment = BoxContainer.ALIGNMENT_END if not phone else BoxContainer.ALIGNMENT_CENTER
	words.size_flags_vertical = Control.SIZE_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: Color = DeepUi.on_field(_screen._mine_tone())
	var player := DeepUi.facet_name(words, str(unit.get("name", "")), 16 if phone else 50, ink, _screen._name_shade(_screen._mine_tone()))
	player.uppercase = false
	player.name = "PlayerName"
	player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	player.clip_text = true
	player.custom_minimum_size.x = minf(DeepUi.pt(120) if phone else 300.0, player.get_theme_font("font").get_string_size(player.text, HORIZONTAL_ALIGNMENT_LEFT, -1, player.get_theme_font_size("font_size")).x + 12.0)
	player.tooltip_text = str(unit.get("name", ""))
	var called: String = Roster.unit_named(unit)
	var strip := DeepUi.title_strip(words, called, 11 if phone else 17)
	var dug: Label = strip.get_node("Word")
	dug.name = "DugAs"
	dug.add_theme_font_override("font", DeepUi.bold_font())
	dug.material = null
	dug.set_meta("called", called)
	return who

func _news_chips(parent: Node) -> void:
	## The run's news beside the tabs (board QF-Over): what it moved forward, each on a slate chip,
	## its lead word in its color ("★ New deepest in The Quarry: 5", "+5 in the Bestiary", "Next:
	## the Crabman at the second landing"). Two lines at most beside the tabs on the desk: what
	## does not fit is counted on a last chip that says it all on hover and on a hold.
	if _screen._progress.is_empty():
		DeepUi.spacer(parent)
		return
	var phone: bool = DeepUi.phone
	var flow := HFlowContainer.new()
	flow.name = "ThisRun"
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_END
	flow.add_theme_constant_override("h_separation", int(DeepUi.pt(4)) if phone else 8)
	flow.add_theme_constant_override("v_separation", int(DeepUi.pt(3)) if phone else 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(flow)
	if _screen._fresh:
		DeepUi.pop_in(flow, 0.2, 0.97, 0.24)
	var chips: Array = []
	for part in _screen._progress:
		chips.append(_news_chip(flow, part[0], part[1], str(part[2]), str(part[3]), str(part[4])))
	if phone:
		return
	## The room beside the tabs (the page's width less theirs), filled line by line.
	var tabs: Control = parent.get_child(0) as Control
	var room: float = 1600.0 - OVER_SIDE * 2.0 - (tabs.get_combined_minimum_size().x if tabs != null else 380.0) - 10.0
	var lines: int = 1
	var used: float = 0.0
	var shown: int = 0
	for chip in chips:
		var wide: float = (chip as Control).get_combined_minimum_size().x
		if used > 0.0 and used + 8.0 + wide > room:
			lines += 1
			used = 0.0
		if lines > 2:
			break
		used += (8.0 if used > 0.0 else 0.0) + wide
		shown += 1
	if shown >= chips.size():
		return
	## One chip fewer than fits, to leave the count room on the second line.
	shown = maxi(1, shown - 1)
	var told: Array = []
	for index in range(shown, chips.size()):
		var part: Array = _screen._progress[index]
		told.append("%s%s%s" % [str(part[2]), str(part[3]), str(part[4])])
		(chips[index] as Control).queue_free()
	var more: Control = _news_chip(flow, "add", DeepUi.MUTED, "+%d more" % told.size(), "", "")
	more.mouse_filter = Control.MOUSE_FILTER_STOP
	more.tooltip_text = "\n".join(told)
	Tips.hold(more, func() -> void: _screen.toast("  ·  ".join(told), DeepUi.PAPER, "star", 5.0))

func _news_chip(parent: Node, glyph: String, tone: Color, lead: String, words: String, aside: String) -> PanelContainer:
	## One chip of the run's news: its mark and lead word in its color, the rest in paper.
	var phone: bool = DeepUi.phone
	var chip := PanelContainer.new()
	var box := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 6.0, 0.0)
	box.content_margin_left = DeepUi.pt(6) if phone else 12.0
	box.content_margin_right = DeepUi.pt(7) if phone else 14.0
	box.content_margin_top = DeepUi.pt(2) if phone else 6.0
	box.content_margin_bottom = DeepUi.pt(2) if phone else 6.0
	_screen.wear(chip, box)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var row := DeepUi.hbox(chip, int(DeepUi.pt(3)) if phone else 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(row, glyph, DeepUi.glyph_px(11) if phone else 15.0, tone).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.hbox(row, 0)
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.label(said, lead, 12 if phone else 14, tone).add_theme_font_override("font", DeepUi.bold_font())
	if not words.is_empty():
		DeepUi.label(said, words, 12 if phone else 14, DeepUi.PAPER).add_theme_font_override("font", DeepUi.semibold_font())
	if not aside.is_empty():
		DeepUi.label(said, aside, 11 if phone else 13, DeepUi.MUTED)
	return chip

func _stat_tile(parent: Node, glyph: String, tint: Variant, value: int, words: String, note: String, animate: bool, delay: float) -> PanelContainer:
	## One of the six counts (board QF-Over): a slate tile topped in its own color, the number
	## large and italic over a hard shadow of that color, its mark at the top right, what it is,
	## and under it what it cost. A number too wide for the tile is set smaller, never cut.
	var phone: bool = DeepUi.phone
	var tones: Dictionary = DeepUi.family(tint)
	var tile := PanelContainer.new()
	var box := DeepUi.poster_box(DeepUi.SLATE, tones.shadow, DeepUi.pt(2) if phone else 6.0, DeepUi.pt(3) if phone else 9.0, 0.0)
	box.top = tones.field
	box.top_width = DeepUi.pt(3) if phone else 7.0
	box.content_margin_left = DeepUi.pt(8) if phone else 24.0
	box.content_margin_right = DeepUi.pt(6) if phone else 18.0
	box.content_margin_top = DeepUi.pt(6) if phone else 16.0
	box.content_margin_bottom = DeepUi.pt(5) if phone else 14.0
	_screen.wear(tile, box)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(tile)
	var inner := DeepUi.vbox(tile, int(DeepUi.pt(1)) if phone else 2)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := DeepUi.hbox(inner, 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said: String = DeepUi.number(value)
	var number := DeepUi.label(top, said, 22 if phone else 64, DeepUi.PAPER)
	number.add_theme_font_override("font", DeepUi.bold_font())
	number.add_theme_color_override("font_shadow_color", tones.shadow)
	number.add_theme_constant_override("shadow_offset_x", int(DeepUi.pt(2)) if phone else 4)
	number.add_theme_constant_override("shadow_offset_y", int(DeepUi.pt(2)) if phone else 4)
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not DeepUi.headless():
		number.material = DeepUi.lean_material()
	## The widest the tile leaves it: six tiles across the page's width, less the tile's margins
	## and its mark.
	var room: float = DeepUi.pt(68) if phone else ((1600.0 - OVER_SIDE * 2.0 - 14.0 * 5.0) / 6.0 - 24.0 - 18.0 - 32.0)
	var px: int = number.get_theme_font_size("font_size")
	while px > DeepUi.readable(14 if phone else 30) and DeepUi.bold_font().get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	number.add_theme_font_size_override("font_size", px)
	number.custom_minimum_size.y = (DeepUi.pt(24) if phone else 64.0)
	number.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var mark := DeepUi.icon(top, glyph, DeepUi.glyph_px(12) if phone else 26.0, tones.hl)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var named := DeepUi.label(inner, words, 11 if phone else 17, DeepUi.PAPER)
	named.add_theme_font_override("font", DeepUi.bold_font())
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.clip_text = true
	## The phone's tile keeps to its number and name; what it cost is in the card a hold opens.
	if phone:
		if not note.is_empty():
			tile.tooltip_text = "%s: %s" % [words, note]
			Tips.hold(tile, func() -> void: _screen.toast("%s: %s" % [words, note], tones.hl, glyph))
	else:
		var under := DeepUi.label(inner, note if not note.is_empty() else " ", 14, DeepUi.MUTED)
		under.add_theme_font_override("font", DeepUi.semibold_font())
		under.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		under.clip_text = true
		under.tooltip_text = note
		## A Label ignores the pointer: its whole note (when the tile cuts it short) could never
		## be read (verify-b, November 30, 2026).
		under.mouse_filter = Control.MOUSE_FILTER_PASS
	if animate:
		_count_up(number, value, delay)
		DeepUi.pop_in(tile, delay - 0.1, 0.9, 0.22)
	return tile

# --- what the run moved forward ----------------------------------------------------------------

func _page_over_run(pane: VBoxContainer, animate: bool) -> void:
	## This run (board QF-Over, tab 1): the six counts across, each with what it cost; under them
	## the Crown Jewel at the left and, at the right, the haul over the way home.
	var phone: bool = DeepUi.phone
	var unit: Dictionary = _screen.me()
	var stats: Dictionary = _screen.tally_of(unit)
	var tiles: Container = null
	if phone:
		var grid := GridContainer.new()
		## Six across, as on the desk: two rows of three left the Crown Jewel's card cut at the
		## foot over the way home (mobile pass O1, December 3, 2026).
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", int(DeepUi.pt(5)))
		grid.add_theme_constant_override("v_separation", int(DeepUi.pt(5)))
		pane.add_child(grid)
		tiles = grid
	else:
		tiles = DeepUi.hbox(pane, 14)
		tiles.name = "OverCounts"
	var top_debuff: Array = _screen.top_kind(stats.get("debuffs", {}))
	var wardens: int = int(stats.slain_wardens)
	var sums: Array = [["sword", "red", int(stats.damage), "Damage dealt", "%s overkill" % DeepUi.number(int(stats.overkill)) if int(stats.overkill) > 0 else ""],
		["shield", "blue", int(stats.block), "Block gained", "%s damage blocked" % DeepUi.number(int(stats.blocked)) if int(stats.blocked) > 0 else ""],
		["heart", "mint", int(stats.healed), "Healed in fights", "%s overhealed" % DeepUi.number(int(stats.overheal)) if int(stats.overheal) > 0 else ""],
		["ore", "gold", int(stats.ore), "Pyrite dug", "%s spent" % DeepUi.number(int(stats.spent)) if int(stats.spent) > 0 else ""],
		["skull", "coral", int(stats.slain), "Enemies slain", DeepUi.plural(wardens, "Warden") if wardens > 0 else ""],
		["drop", "violet", _screen.stat_value(stats, "debuffs"), "Debuffs applied", "%s %s" % [DeepUi.number(int(top_debuff[1])), _screen.status_words(str(top_debuff[0]))] if not top_debuff.is_empty() else ""]]
	for index in range(sums.size()):
		var entry: Array = sums[index]
		_stat_tile(tiles, str(entry[0]), entry[1], int(entry[2]), str(entry[3]), str(entry[4]), animate, 0.15 + 0.1 * float(index))
	## Pieces of a sleeper's stone on the haul card (docs/SHARDS.md) take some of the page's air.
	var pieces: bool = not _screen._shards().end_groups(_screen.run, str(_screen.local_id)).is_empty()
	DeepUi.gap(pane, DeepUi.pt(2) if phone else (12.0 if pieces else 24.0))
	var lower := DeepUi.hbox(pane, int(DeepUi.pt(8)) if phone else 40)
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var jewel := _jewel_card(lower, unit, stats)
	if animate:
		DeepUi.pop_in(jewel, 0.7, 0.94, 0.26)
	var right := DeepUi.vbox(lower, int(DeepUi.pt(6)) if phone else (10 if pieces else 20))
	right.custom_minimum_size.x = DeepUi.pt(250) if phone else OVER_RIGHT
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card: Control = _daily_card(right) if not _screen.run.get("daily", {}).is_empty() else _haul_card(right)
	if card != null and animate:
		DeepUi.pop_in(card, 0.8, 0.94, 0.26)
	DeepUi.spacer(right, false)
	_go_home(right)

func _page_over_way(pane: VBoxContainer, animate: bool) -> void:
	## The way down (board QF-Over, tab 2): the descent's figures down a shaft of gold dashes at
	## the left, the deepest lit; the run's highlights at the right over the way home.
	var phone: bool = DeepUi.phone
	var unit: Dictionary = _screen.me()
	var stats: Dictionary = _screen.tally_of(unit)
	var party: bool = _screen.run.get("players", []).size() > 1
	var across: BoxContainer = DeepUi.vbox(pane, int(DeepUi.pt(6))) if phone else DeepUi.hbox(pane, 40)
	across.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := DeepUi.vbox(across, int(DeepUi.pt(3)) if phone else 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DeepUi.small_label(left, "The way down", DeepUi.GOLD_HI, DeepUi.GOLD, 12 if phone else 14)
	var list := WayList.new()
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(list)
	var rows := DeepUi.vbox(list, int(DeepUi.pt(2)) if phone else 6)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var deepest: int = int(_screen.run.get("records", {}).get("deepest", 0))
	var reached_note: String = ("deepest %d" % deepest) if deepest > int(_screen.run.get("depth", 0)) else ""
	## Past the first mine the depth is the new mine's own: "Depth reached 1" after a whole
	## Quarry read as a run that went nowhere (December 5, 2026). Said with the mine's place in
	## the run and the floors dug in every mine.
	var done_mines: Array = _screen.run.get("mines_done", [])
	if not done_mines.is_empty():
		var floors: int = maxi(deepest, int(_screen.run.get("depth", 0)))
		for done in done_mines:
			floors += int(done.get("deepest", 0)) if done is Dictionary else 0
		var place: int = DeepDescent.run_slot(_screen.run)
		var numeral: String = str(ShaftMap.NUMERALS[place - 1]) if place >= 1 and place <= ShaftMap.NUMERALS.size() else str(place)
		reached_note = "in mine %s · %d floors dug in all" % [numeral, floors]
	_way_row(rows, "Depth reached", str(int(_screen.run.get("depth", 0))), reached_note, true)
	var kinds: Array = []
	if int(stats.elites) > 0:
		kinds.append("%d elite" % int(stats.elites))
	if int(stats.wardens) > 0:
		kinds.append(DeepUi.plural(int(stats.wardens), "Warden"))
	_way_row(rows, "Fights", DeepUi.number(int(stats.fights)), " · ".join(kinds))
	var shattered: int = unit.get("shattered", []).size()
	_way_row(rows, "Stones found", DeepUi.number(int(stats.stones)), "%d shattered" % shattered if shattered > 0 else "")
	_way_row(rows, "Turns played", DeepUi.number(int(stats.turns)))
	## "0 of 99" read as a cap of 99 (X8): the total is the rerolls dealt over the run's turns.
	_way_row(rows, "Rerolls used", DeepUi.number(int(stats.rerolls)), ("of %s dealt" % DeepUi.number(int(stats.rerolls_given))) if int(stats.rerolls) > 0 and int(stats.rerolls_given) > 0 else "")
	_way_row(rows, "Birthstone fired", DeepUi.number(int(stats.birthstone)), str(unit.get("birthstone", {}).get("name", "")), false, "times" if int(stats.birthstone) != 1 else "time")
	_way_row(rows, "Peak Resonance", DeepUi.number(int(stats.resonance)))
	if animate:
		DeepUi.stagger(rows.get_children(), 0.1, 0.05)
	var right := DeepUi.vbox(across, int(DeepUi.pt(3)) if phone else 6)
	right.custom_minimum_size.x = 0.0 if phone else OVER_RIGHT
	DeepUi.small_label(right, "Highlights", DeepUi.GOLD_HI, DeepUi.GOLD, 12 if phone else 14)
	var highs := DeepUi.vbox(right, int(DeepUi.pt(3)) if phone else 10)
	var hit: Dictionary = stats.get("best_hit", {})
	if int(hit.get("amount", 0)) > 0:
		var skill: String = str(DeepContent.skill(str(hit.get("skill", ""))).get("name", hit.get("skill", "")))
		_high_row(highs, "red", "Biggest hit", DeepUi.number(int(hit.amount)), "%s%s · depth %d" % [skill, (" on " + str(hit.creature)) if not str(hit.get("creature", "")).is_empty() else "", int(hit.get("depth", 0))])
	else:
		_high_row(highs, "red", "Biggest hit", "–", "No gem landed a blow.")
	var turn: Dictionary = stats.get("best_turn", {})
	if int(turn.get("amount", 0)) > 0:
		_high_row(highs, "gold", "Best turn", DeepUi.number(int(turn.amount)), "%s turn %d · depth %d" % [(str(turn.creature) + ",") if not str(turn.get("creature", "")).is_empty() else "", int(turn.get("turn", 0)), int(turn.get("depth", 0))])
	var hand: Array = _best_hand(stats)
	if not hand.is_empty():
		_high_row(highs, "violet", "Best hand", str(hand[0]), "%s, in %s" % [DeepUi.plural(int(hand[1]), "time"), DeepUi.plural(int(stats.turns), "turn")])
	var downs: String = "never downed" if int(stats.downs) == 0 else "downed %s" % DeepUi.plural(int(stats.downs), "time")
	if party and int(stats.revives) > 0:
		downs += " · picked up %s" % DeepUi.plural(int(stats.revives), "ally", "allies")
	_high_row(highs, "coral", "Taken", DeepUi.number(int(stats.taken)), "damage · " + downs)
	var top_buff: Array = _screen.top_kind(stats.get("buffs", {}))
	if not top_buff.is_empty() and highs.get_child_count() < 4:
		_high_row(highs, "mint", "Buffs given", DeepUi.number(_screen.stat_value(stats, "buffs")), "%s %s, most of all" % [DeepUi.number(int(top_buff[1])), _screen.status_words(str(top_buff[0]))])
	if animate:
		DeepUi.stagger(highs.get_children(), 0.2, 0.06)
	DeepUi.spacer(right, false)
	_go_home(right)

func _way_row(box: VBoxContainer, words: String, value: String, note: String = "", lit: bool = false, unit_word: String = "") -> void:
	## One figure of the way down: a pip on the shaft, what it is and its note, the number large
	## at the right (the deepest in gold).
	var phone: bool = DeepUi.phone
	var row := PanelContainer.new()
	var box_style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
	box_style.content_margin_left = DeepUi.pt(8) if phone else 18.0
	box_style.content_margin_right = DeepUi.pt(10) if phone else 30.0
	box_style.lean = DeepUi.pt(3) if phone else 8.0
	_screen.wear(row, box_style)
	row.custom_minimum_size.y = DeepUi.pt(26) if phone else 56.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("lit", lit)
	box.add_child(row)
	var line := DeepUi.hbox(row, int(DeepUi.pt(5)) if phone else 14)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var named := DeepUi.label(line, words, 13 if phone else 21, DeepUi.PAPER)
	named.add_theme_font_override("font", DeepUi.bold_font())
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(line, note, 11 if phone else 16, DeepUi.MUTED)
	said.add_theme_font_override("font", DeepUi.semibold_font())
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var figure := DeepUi.label(line, value, 18 if phone else 40, DeepUi.GOLD_HI if lit else DeepUi.PAPER)
	figure.add_theme_font_override("font", DeepUi.bold_font())
	figure.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not DeepUi.headless():
		figure.material = DeepUi.lean_material()
	if not unit_word.is_empty():
		DeepUi.label(line, unit_word, 11 if phone else 19, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER

class WayList extends MarginContainer:
	## The way down's rows with the shaft drawn down their left, in a margin of its own: gold
	## dashes, a diamond pip at each row, the first (the depth reached) filled.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("margin_left", int(DeepUi.pt(16)) if DeepUi.phone else 36)
	func _ready() -> void:
		sort_children.connect(queue_redraw)
	func _draw() -> void:
		var rows: Node = get_child(0) if get_child_count() > 0 else null
		if rows == null:
			return
		var phone: bool = DeepUi.phone
		var x: float = DeepUi.pt(8) if phone else 17.0
		var pips: Array = []
		for row in rows.get_children():
			if row is Control:
				pips.append((row as Control).position.y + (rows as Control).position.y + (row as Control).size.y * 0.5)
		if pips.size() < 2:
			return
		var dash: float = DeepUi.pt(5) if phone else 10.0
		var y: float = pips[0]
		while y < pips[pips.size() - 1]:
			draw_rect(Rect2(x - 2.0, y, 4.0, minf(dash, pips[pips.size() - 1] - y)), DeepUi.GOLD)
			y += dash * 1.6
		var half: float = DeepUi.pt(6) if phone else 12.0
		for index in range(pips.size()):
			var at := Vector2(x, pips[index])
			var diamond := PackedVector2Array([at + Vector2(0, -half), at + Vector2(half, 0), at + Vector2(0, half), at + Vector2(-half, 0)])
			draw_colored_polygon(diamond, DeepUi.GOLD_HI if index == 0 else DeepUi.INK)
			var inner := PackedVector2Array([at + Vector2(0, -half * 0.55), at + Vector2(half * 0.55, 0), at + Vector2(0, half * 0.55), at + Vector2(-half * 0.55, 0)])
			if index > 0:
				var ring := diamond.duplicate()
				ring.append(diamond[0])
				draw_polyline(ring, DeepUi.GOLD, half * 0.32, true)
			else:
				draw_colored_polygon(inner, DeepUi.GOLD_HI)

func _high_row(box: VBoxContainer, tone: String, words: String, value: String, note: String) -> void:
	## One highlight: a slate row with a bar of its color down its left, what it is, the number
	## large and italic, and where it happened under it.
	var phone: bool = DeepUi.phone
	var row := PanelContainer.new()
	var style := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 8.0, 0.0)
	style.slash = DeepUi.family(tone).field
	style.content_margin_left = DeepUi.pt(14) if phone else 30.0
	style.content_margin_right = DeepUi.pt(8) if phone else 22.0
	style.content_margin_top = DeepUi.pt(3) if phone else 10.0
	style.content_margin_bottom = DeepUi.pt(3) if phone else 10.0
	_screen.wear(row, style)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var line := DeepUi.hbox(row, int(DeepUi.pt(6)) if phone else 18)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := DeepUi.label(line, words, 12 if phone else 16, DeepUi.MUTED)
	key.add_theme_font_override("font", DeepUi.bold_font())
	key.custom_minimum_size.x = DeepUi.pt(70) if phone else 150.0
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lines := DeepUi.vbox(line, 0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var figure := DeepUi.label(lines, value, 16 if phone else 32, DeepUi.PAPER)
	figure.add_theme_font_override("font", DeepUi.bold_font())
	figure.clip_text = true
	figure.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not DeepUi.headless():
		figure.material = DeepUi.lean_material()
	if not note.is_empty():
		var said := DeepUi.label(lines, note, 11 if phone else 15, DeepUi.MUTED)
		said.add_theme_font_override("font", DeepUi.semibold_font())
		said.clip_text = true
		said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		said.tooltip_text = note
		said.mouse_filter = Control.MOUSE_FILTER_PASS

func _jewel_card(parent: Node, unit: Dictionary, stats: Dictionary) -> Control:
	## The Crown Jewel (board QF-Over): the stone on the rail that did the most, its picture on a
	## field of its own color at the card's left with its carat, and at the right its name large,
	## what it is in full, and what it did: points, times fired, its biggest part of the run's
	## damage (block, healing) with the share, and its biggest hit.
	var phone: bool = DeepUi.phone
	var pick: Dictionary = _crown_jewel(unit, stats)
	var card := PanelContainer.new()
	card.name = "CrownJewel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(card)
	if pick.is_empty():
		var empty := DeepUi.poster_box(DeepUi.SLATE, DeepUi.INK_DEEP, DeepUi.pt(3) if phone else 9.0, DeepUi.pt(4) if phone else 12.0, DeepUi.pt(10) if phone else 28.0)
		_screen.wear(card, empty)
		var none := DeepUi.vbox(card, 8)
		DeepUi.small_label(none, "Crown Jewel", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 12 if phone else 14)
		DeepUi.wrap(none, "No gem on the rail fired this run.", 13 if phone else 19, DeepUi.MUTED)
		return card
	var stone: Dictionary = pick.stone
	var tally: Dictionary = pick.tally
	var key: String = DeepStone.color(stone)
	var tones: Dictionary = DeepUi.family(key if DeepUi.GEM_FAMILIES.has(key) else DeepUi.color(key))
	var face := DeepUi.poster_box(DeepUi.SLATE, tones.shadow, DeepUi.pt(3) if phone else 9.0, DeepUi.pt(4) if phone else 12.0, 0.0)
	_screen.wear(card, face)
	var across := DeepUi.hbox(card, 0)
	across.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The picture's field: the stone's color with its dots, the carat on an ink chip.
	var picture := PanelContainer.new()
	var field := DeepUi.poster_box(tones.field, Color(0, 0, 0, 0), 0.0, DeepUi.pt(4) if phone else 12.0, 0.0)
	field.dots = true
	_screen.wear(picture, field)
	picture.custom_minimum_size = Vector2(DeepUi.pt(78), 0) if phone else Vector2(300, 0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	across.add_child(picture)
	var middle := DeepUi.center(picture)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gem := Thumbs.GemThumb.new(stone, DeepUi.pt(56) if phone else 168.0)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(gem)
	var carat := DeepUi.facet_strip(picture, "%d ct" % int(stone.get("carat", 1)), 11 if phone else 15)
	carat.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	carat.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var words_margin := MarginContainer.new()
	words_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words_margin.add_theme_constant_override("margin_left", int(DeepUi.pt(8)) if phone else 24)
	words_margin.add_theme_constant_override("margin_right", int(DeepUi.pt(8)) if phone else 30)
	words_margin.add_theme_constant_override("margin_top", int(DeepUi.pt(5)) if phone else 18)
	words_margin.add_theme_constant_override("margin_bottom", int(DeepUi.pt(5)) if phone else 16)
	across.add_child(words_margin)
	var words := DeepUi.vbox(words_margin, int(DeepUi.pt(1)) if phone else 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(words, 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(head, "crown", DeepUi.glyph_px(11) if phone else 18.0, DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(head, "Crown Jewel", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 12 if phone else 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var skill_name: String = str(DeepStone.skill_of(stone).get("name", stone.get("skill", "")))
	var named := DeepUi.facet_name(words, skill_name, 20 if phone else 66, DeepUi.PAPER, tones.c3)
	var room: float = DeepUi.pt(200) if phone else 480.0
	var px: int = named.get_theme_font_size("font_size")
	while px > DeepUi.readable(16 if phone else 40) and named.get_theme_font("font").get_string_size(skill_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 2
	named.add_theme_font_size_override("font_size", px)
	var full := DeepUi.label(words, DeepUi.stone_name(stone), 12 if phone else 19, DeepUi.MUTED)
	full.add_theme_font_override("font", DeepUi.semibold_font())
	full.clip_text = true
	full.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	DeepUi.gap(words, DeepUi.pt(3) if phone else 10.0)
	## Its figures: points, times fired, the largest share of the run it carried, its biggest hit.
	var hit: Dictionary = stats.get("best_hit", {})
	var shares: Array = [["Damage", int(tally.get("damage", 0)), int(stats.damage)], ["Block", int(tally.get("block", 0)), int(stats.block)],
		["Healed", int(tally.get("healed", 0)), int(stats.healed)], ["Debuffs", int(tally.get("debuffs", 0)), _screen.stat_value(stats, "debuffs")]]
	shares.sort_custom(func(x: Array, y: Array) -> bool: return int(x[1]) > int(y[1]))
	var figures: Array = [["Points", DeepUi.number(int(pick.points)), ""], ["Fired", DeepUi.number(int(tally.get("fires", 0))), "times" if int(tally.get("fires", 0)) != 1 else "time"]]
	if int(shares[0][1]) > 0:
		var share: int = int(round(100.0 * float(shares[0][1]) / float(maxi(1, int(shares[0][2])))))
		figures.append([str(shares[0][0]), DeepUi.number(int(shares[0][1])), "· %d%%" % share])
	if int(tally.get("best", 0)) > 0:
		figures.append(["Biggest hit", DeepUi.number(int(tally.get("best", 0))), ""])
	var row := DeepUi.hbox(words, 0)
	row.name = "JewelFigures"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(figures.size()):
		var entry: Array = figures[index]
		if index > 0:
			var rule := ColorRect.new()
			rule.color = DeepUi.LINE
			rule.custom_minimum_size = Vector2(2, 0)
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(rule)
		var cell := MarginContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_constant_override("margin_left", 0 if index == 0 else (int(DeepUi.pt(5)) if phone else 14))
		cell.add_theme_constant_override("margin_right", int(DeepUi.pt(5)) if phone else 14)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cell)
		var column := DeepUi.vbox(cell, int(DeepUi.pt(1)) if phone else 6)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.small_label(column, str(entry[0]), DeepUi.DIM, Color(0, 0, 0, 0), 11 if phone else 13)
		var value_row := DeepUi.hbox(column, 4)
		value_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var value := DeepUi.label(value_row, str(entry[1]), 14 if phone else 32, DeepUi.PAPER)
		value.add_theme_font_override("font", DeepUi.bold_font())
		if not DeepUi.headless():
			value.material = DeepUi.lean_material()
		if not str(entry[2]).is_empty():
			var aside := DeepUi.label(value_row, str(entry[2]), 11 if phone else 16, DeepUi.MUTED)
			aside.size_flags_vertical = Control.SIZE_SHRINK_END
	Tips.attach(card, func() -> Control:
		var plate: Control = Plates.gem(stone, {}, [], {}, [], {})
		Plates.footer(plate)
		return plate, {"tone": tones.field, "keep": true})
	_screen._close_look_on_right(card, func() -> void: Inspector.stone(stone))
	return card

func _haul_card(parent: Node) -> Control:
	## What is coming home (board QF-Over's haul card; review card A2, November 13, 2026): how
	## many stones, which kinds they are, and what shattered at the lift (its names on hover and
	## a hold). Nothing either way: no card.
	var phone: bool = DeepUi.phone
	var unit: Dictionary = _screen.me()
	var carried: Array = DeepDescent.coming_home(_screen.run, unit)
	var haul: Array = carried.filter(func(s: Dictionary) -> bool: return not DeepStone.known_fragile(s))
	var lost: Array = unit.get("shattered", []) + carried.filter(func(s: Dictionary) -> bool: return DeepStone.known_fragile(s))
	## Pieces of a sleeper's stone found (docs/SHARDS.md) take rows under the count: the card is
	## set tighter for them, so the way home keeps its place under it.
	var pieces: bool = not _screen._shards().end_groups(_screen.run, str(_screen.local_id)).is_empty()
	var card := PanelContainer.new()
	card.name = "HaulStrip"
	var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.GOLD_SHADOW, DeepUi.pt(3) if phone else 7.0, DeepUi.pt(4) if phone else 10.0, 0.0)
	face.content_margin_left = DeepUi.pt(10) if phone else 30.0
	face.content_margin_right = DeepUi.pt(10) if phone else 30.0
	face.content_margin_top = DeepUi.pt(5) if phone else (12.0 if pieces else 20.0)
	face.content_margin_bottom = DeepUi.pt(5) if phone else (10.0 if pieces else 18.0)
	_screen.wear(card, face)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var lines := DeepUi.vbox(card, int(DeepUi.pt(2)) if phone else (4 if pieces else 10))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(lines, 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(head, "bag", DeepUi.glyph_px(11) if phone else 18.0, DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(head, "The haul", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 12 if phone else 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(head)
	var raw: int = haul.filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false)) and not DeepStone.is_geode(s)).size()
	var geodes: int = haul.filter(func(s: Dictionary) -> bool: return DeepStone.is_geode(s)).size()
	var read: int = haul.size() - raw - geodes
	var kinds: Array = []
	if read > 0:
		kinds.append("%d appraised" % read)
	if raw > 0:
		kinds.append("%d raw" % raw)
	if geodes > 0:
		kinds.append(DeepUi.plural(geodes, "Geode"))
	if not kinds.is_empty():
		DeepUi.label(head, " · ".join(kinds), 11 if phone else 15, DeepUi.MUTED).add_theme_font_override("font", DeepUi.semibold_font())
	var row := DeepUi.hbox(lines, int(DeepUi.pt(5)) if phone else 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count := DeepUi.label(row, str(haul.size()), 24 if phone else (44 if pieces else 64), DeepUi.PAPER)
	count.add_theme_font_override("font", DeepUi.bold_font())
	if not DeepUi.headless():
		count.material = DeepUi.lean_material()
	var coming := DeepUi.label(row, "coming home", 13 if phone else (20 if pieces else 24), DeepUi.MUTED)
	coming.add_theme_font_override("font", DeepUi.bold_font())
	coming.size_flags_vertical = Control.SIZE_SHRINK_END
	DeepUi.spacer(row)
	if not lost.is_empty():
		## What shattered, on a coral chip, saying which on hover and on a hold.
		var shattered := PanelContainer.new()
		shattered.name = "Shattered"
		var chip := DeepUi.poster_box(DeepUi.HP_WELL, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3) if phone else 6.0, 0.0)
		chip.line = DeepUi.CORAL_SHADOW
		chip.line_width = 2.0
		chip.content_margin_left = DeepUi.pt(6) if phone else 14.0
		chip.content_margin_right = DeepUi.pt(7) if phone else 16.0
		chip.content_margin_top = DeepUi.pt(2) if phone else 8.0
		chip.content_margin_bottom = DeepUi.pt(2) if phone else 8.0
		_screen.wear(shattered, chip)
		var names: String = "Fragile gems never leave the mine: %s." % ", ".join(lost.map(func(s: Dictionary) -> String: return DeepUi.stone_name(s)))
		shattered.tooltip_text = names
		shattered.mouse_filter = Control.MOUSE_FILTER_PASS
		shattered.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Tips.hold(shattered, func() -> void: _screen.toast(names, DeepUi.CORAL_TEXT, "split_shield", 4.0))
		row.add_child(shattered)
		var said := DeepUi.hbox(shattered, 6)
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(said, "split_shield", DeepUi.glyph_px(11) if phone else 16.0, DeepUi.CORAL_TEXT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.label(said, "%d shattered" % lost.size(), 12 if phone else 16, DeepUi.CORAL_TEXT).add_theme_font_override("font", DeepUi.bold_font())
	## A row for each stone a piece of was found, kept however the run ended (docs/SHARDS.md).
	_screen._shards().end_rows(lines)
	return card

func _daily_card(parent: Node) -> Control:
	## The day's seam at the lift, in the haul's place: what came up as a score (the stones'
	## worth and the pyrite), and the gold it pays, counted out; what it means under it.
	var phone: bool = DeepUi.phone
	var scored: Dictionary = _screen._daily_result()
	var card := PanelContainer.new()
	card.name = "DailyCard"
	var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.GOLD_SHADOW, DeepUi.pt(3) if phone else 7.0, DeepUi.pt(4) if phone else 10.0, 0.0)
	face.content_margin_left = DeepUi.pt(10) if phone else 28.0
	face.content_margin_right = DeepUi.pt(10) if phone else 28.0
	face.content_margin_top = DeepUi.pt(5) if phone else 16.0
	face.content_margin_bottom = DeepUi.pt(5) if phone else 14.0
	_screen.wear(card, face)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var lines := DeepUi.vbox(card, int(DeepUi.pt(2)) if phone else 6)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.hbox(lines, 8)
	DeepUi.icon(head, "calendar", DeepUi.glyph_px(11) if phone else 18.0, DeepUi.GOLD_HI).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.small_label(head, "Today's seam", DeepUi.GOLD_HI, Color(0, 0, 0, 0), 12 if phone else 14).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := DeepUi.hbox(lines, int(DeepUi.pt(4)) if phone else 10)
	DeepUi.stat(row, "gem", "%d" % int(scored.worth), DeepUi.PAPER, 14 if phone else 18, "The worth of the %s you brought up" % DeepUi.plural(scored.stones.size(), "stone"))
	DeepUi.label(row, "+", 14 if phone else 18, DeepUi.MUTED)
	## Said for who it was: alone, "you"; and an abandoned dig is not a fall.
	var party: bool = _screen.run.get("players", []).size() > 1
	var abandoned: bool = bool(_screen.run.get("abandoned", false))
	DeepUi.stat(row, "ore", "%d" % int(scored.pyrite), DeepUi.GOLD, 14 if phone else 18, "The pyrite you carried up" if not bool(scored.fell) else "%s carries no pyrite up" % ("An abandoned dig" if abandoned else "A fall"))
	DeepUi.label(row, "=", 14 if phone else 18, DeepUi.MUTED)
	var score_label := DeepUi.label(row, "%d" % int(scored.score), 18 if phone else 34, DeepUi.PAPER)
	score_label.tooltip_text = "Your score"
	score_label.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.spacer(row)
	var coin := DeepUi.icon(row, "coin", DeepUi.glyph_px(12) if phone else 24.0, DeepUi.GOLD)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var paid: int = int(scored.paid)
	var gold_label := DeepUi.label(row, "%d gold" % paid, 16 if phone else 30, DeepUi.GOLD_HI if paid > 0 else DeepUi.DIM)
	gold_label.add_theme_font_override("font", DeepUi.bold_font())
	var note: String = "A score of %d is worth %d gold." % [int(scored.score), int(scored.gold)]
	if bool(scored.fell):
		var who: String = ("The dig was abandoned" if party else "You abandoned the dig") if abandoned else ("The party fell" if party else "You fell")
		note = who + ": only the stones the salvage dice saved count. " + note
	if not bool(_screen.daily_best.get("eligible", true)):
		note += " Beat the Quarry to be paid for the daily dig."
	elif int(_screen.daily_best.get("best_gold", 0)) > 0:
		note += (" Your best today paid %d, so this run pays the difference." if paid > 0 else " Your best today paid %d, so this run adds nothing.") % int(_screen.daily_best.best_gold)
	var said := DeepUi.wrap(lines, note, 11 if phone else 14, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(300) if phone else OVER_RIGHT - 56.0)
	said.add_theme_font_override("font", DeepUi.semibold_font())
	if _screen._fresh and not _screen._headless and paid > 0:
		gold_label.text = "0 gold"
		var tween := gold_label.create_tween()
		tween.tween_interval(0.7)
		tween.tween_callback(func() -> void: DeepAudio.play("ore", {"volume": 0.8}))
		tween.tween_method(func(v: float) -> void: gold_label.text = "%d gold" % int(round(v)), 0.0, float(paid), 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			DeepAudio.play("buy", {"volume": 0.7})
			DeepUi.pulse(gold_label, 1.3, 0.4)
			if is_instance_valid(coin) and coin.is_inside_tree():
				DeepUi.burst(_screen, coin.global_position + coin.size * 0.5 - _screen.global_position, DeepUi.GOLD_HI, 30, 220.0, 0.8, 6.0))
	return card

func _go_home(parent: Node) -> void:
	## The way out of the run's end, the one green action (board QF-Over: "Back to the
	## workshop"): straight onto the haul's table at home, or to the workshop when nothing came
	## up (or the day's seam, which keeps nothing). Enter presses it.
	var unit: Dictionary = _screen.me()
	var count: int = DeepDescent.coming_home(_screen.run, unit).filter(func(s: Dictionary) -> bool: return not DeepStone.known_fragile(s)).size()
	var daily: bool = not _screen.run.get("daily", {}).is_empty()
	var words: String = "Back to the workshop"
	var glyph: String = "anvil"
	if count > 0 and not daily:
		words = ("Open the haul · %d" % count) if DeepUi.phone else ("Open the haul · %s" % DeepUi.plural(count, "stone"))
		glyph = "bag"
	## The phone's stands in its own row at the page's foot (`_page_over`, mobile pass O1).
	var holder: Node = _screen._over_foot if DeepUi.phone and _screen._over_foot != null and is_instance_valid(_screen._over_foot) else parent
	var go: Button = _screen._main(DeepUi.go_button(holder, glyph, words, func() -> void: _screen.home_requested.emit(), not DeepUi.phone))
	go.name = "OpenHaul"
	go.size_flags_vertical = Control.SIZE_SHRINK_END
	## Its words say what it does: no plate, its key on its face on the desk (the owner, December
	## 10, 2026, review I-P2 B).
	_screen.key_chip(go, "Enter")

class OverBand extends Control:
	## The run end's color field (board QF-Over): the mine's tint with its dots across the top of
	## the screen, its foot leaning up to the right, a paper rule along that foot.
	var tone: Color
	## Where its foot stands at the left and the right.
	var left: float = 306.0
	var right: float = 280.0
	func _init(field_tone: Color) -> void:
		tone = field_tone
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var w: float = size.x
		var field := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, right), Vector2(0, left)])
		draw_colored_polygon(field, tone)
		## A few broad planes, a shade lighter and darker, as the boards' backdrop cuts the field.
		var tones: Dictionary = DeepUi.family(tone)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.3, 0), Vector2(w * 0.62, 0), Vector2(w * 0.5, left * 0.55)]), Color(tones.hi, 0.55))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.68, 0), Vector2(w, 0), Vector2(w, right * 0.4), Vector2(w * 0.8, right * 0.62)]), Color(tones.lo, 0.6))
		draw_colored_polygon(PackedVector2Array([Vector2(0, left * 0.72), Vector2(w * 0.36, left * 0.66), Vector2(w * 0.5, left * 0.97), Vector2(0, left)]), Color(tones.lo, 0.45))
		var uvs := PackedVector2Array()
		for point in field:
			uvs.append(point / DeepUi.DOT_CELL)
		draw_polygon(field, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, DeepUi.poster_dots())
		var rule: float = 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(0, left), Vector2(w, right), Vector2(w, right + rule), Vector2(0, left + rule)]), DeepUi.PAPER)

func _page_over_party(pane: VBoxContainer, animate: bool) -> void:
	## The party (a run of two or more): every delver side by side, each stat they led crowned,
	## the MVP's column gold and the crown dropping onto them; at the right the MVP named on a
	## gold field with what they led, the party compared on one chart, and the way home.
	var phone: bool = DeepUi.phone
	var players: Array = _party_units()
	var leads: Dictionary = _leads(players)
	var mvp: Dictionary = _mvp(players)
	var across: BoxContainer = DeepUi.vbox(pane, int(DeepUi.pt(6))) if phone else DeepUi.hbox(pane, 40)
	across.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var seats: Array = []
	for index in range(players.size()):
		seats.append({"id": str(players[index].id), "name": str(players[index].get("name", "")), "color": DeepUi.SEAT_COLORS[index % DeepUi.SEAT_COLORS.size()]})
	var rows: Array = []
	for entry in _party_stats().slice(0, 6):
		var values: Dictionary = {}
		for unit in players:
			values[str(unit.id)] = _screen.stat_value(_screen.tally_of(unit), str(entry[0]))
		rows.append({"words": str(entry[1]), "values": values, "leader": str(leads.get(str(entry[0]), ""))})
	var chart := StatChart.new(rows, seats)
	var cols := DeepUi.hbox(across, int(DeepUi.pt(5)) if phone else 14)
	cols.name = "PartyColumns"
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in range(players.size()):
		_party_column(cols, players[index], seats[index].color, leads, str(mvp.get("id", "")), animate, 0.15 + 0.1 * float(index), chart)
	var right := DeepUi.vbox(across, int(DeepUi.pt(6)) if phone else 20)
	right.custom_minimum_size.x = 0.0 if phone else OVER_RIGHT
	## The MVP on a gold field: the crown, "MVP · their name", what they led.
	var crowned: Dictionary = DeepDescent.player(_screen.run, str(mvp.get("id", "")))
	if not crowned.is_empty():
		var band := PanelContainer.new()
		band.name = "MVP"
		var field := DeepUi.poster_box(DeepUi.GOLD, DeepUi.GOLD_SHADOW, DeepUi.pt(3) if phone else 8.0, DeepUi.pt(5) if phone else 14.0, 0.0)
		field.dots = true
		field.content_margin_left = DeepUi.pt(10) if phone else 30.0
		field.content_margin_right = DeepUi.pt(10) if phone else 30.0
		field.content_margin_top = DeepUi.pt(4) if phone else 12.0
		field.content_margin_bottom = DeepUi.pt(4) if phone else 12.0
		_screen.wear(band, field)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.add_child(band)
		var row := DeepUi.hbox(band, 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(row, "crown", DeepUi.glyph_px(14) if phone else 34.0, DeepUi.INK).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var words := DeepUi.vbox(row, 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var said := DeepUi.facet_name(words, "MVP · %s" % str(crowned.get("name", "")), 16 if phone else 30, DeepUi.INK, DeepUi.GOLD_HI)
		said.uppercase = false
		said.clip_text = true
		said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var led: Array = []
		for entry in _party_stats():
			if str(leads.get(str(entry[0]), "")) == str(crowned.id):
				led.append(str(entry[1]).to_lower())
		var line := DeepUi.wrap(words, "%s points%s" % [DeepUi.number(int(mvp.points)), (" · led " + ", ".join(led)) if not led.is_empty() else ""], 11 if phone else 15, DeepUi.INK, HORIZONTAL_ALIGNMENT_LEFT, DeepUi.pt(260) if phone else OVER_RIGHT - 130.0)
		line.add_theme_font_override("font", DeepUi.bold_font())
	if not phone:
		## The chart: one row a stat, one bar a player, the leader crowned; a column hovered lights
		## that player's bars.
		var panel := PanelContainer.new()
		var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.INK_DEEP, 8.0, 10.0, 0.0)
		face.content_margin_left = 22.0
		face.content_margin_right = 22.0
		face.content_margin_top = 14.0
		face.content_margin_bottom = 12.0
		_screen.wear(panel, face)
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(panel)
		var inner := DeepUi.vbox(panel, 6)
		var legend := DeepUi.hbox(inner, 14)
		DeepUi.small_label(legend, "Compared", DeepUi.GOLD_HI, DeepUi.GOLD, 14)
		DeepUi.spacer(legend)
		for seat in seats:
			var mark := DeepUi.hbox(legend, 5)
			var swatch: Control = _screen.Slant.new(seat.color, 3.0, Vector2(14, 12))
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mark.add_child(swatch)
			var who := DeepUi.label(mark, str(seat.name), 13, DeepUi.MUTED)
			## Measured before it clips: a clipping label asks for no width, and every name in the
			## legend stood one pixel wide, unread (UI audit, December 9, 2026).
			var natural: float = who.get_minimum_size().x
			who.clip_text = true
			who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			who.custom_minimum_size.x = minf(80.0, natural)
		chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
		chart.custom_minimum_size = Vector2(420, 150)
		inner.add_child(chart)
		DeepUi.label(inner, "Each row is its own scale. Point at a delver to pick out their bars.", 12, DeepUi.DIM)
		if animate:
			chart.reveal = 0.0
			var tween := chart.create_tween()
			tween.tween_interval(0.3)
			tween.tween_property(chart, "reveal", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		DeepUi.spacer(right, false)
	_go_home(right)

func _party_column(parent: Node, unit: Dictionary, tone: Color, leads: Dictionary, mvp_id: String, animate: bool, delay: float, chart: Control) -> PanelContainer:
	## One delver of the party: their face, the compared stats with a crown on each one they
	## led, and their Crown Jewel. The MVP's column is gold-topped, and the crown drops onto them.
	var phone: bool = DeepUi.phone
	var stats: Dictionary = _screen.tally_of(unit)
	var is_mvp: bool = str(unit.id) == mvp_id
	var col := PanelContainer.new()
	var face := DeepUi.poster_box(DeepUi.SLATE, DeepUi.GOLD_SHADOW if is_mvp else DeepUi.INK_DEEP, DeepUi.pt(2) if phone else 6.0, DeepUi.pt(3) if phone else 8.0, 0.0)
	face.top = DeepUi.GOLD if is_mvp else tone
	face.top_width = (DeepUi.pt(4) if phone else 10.0) if is_mvp else (DeepUi.pt(3) if phone else 6.0)
	face.content_margin_left = DeepUi.pt(6) if phone else 16.0
	face.content_margin_right = DeepUi.pt(6) if phone else 16.0
	face.content_margin_top = DeepUi.pt(7) if phone else 18.0
	face.content_margin_bottom = DeepUi.pt(5) if phone else 14.0
	_screen.wear(col, face)
	parent.add_child(col)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_entered.connect(func() -> void: chart.highlight = str(unit.id))
	col.mouse_exited.connect(func() -> void: chart.highlight = "")
	var inner := DeepUi.vbox(col, int(DeepUi.pt(1)) if phone else 3)
	var holder := Control.new()
	var edge: float = DeepUi.pt(34) if phone else 72.0
	holder.custom_minimum_size = Vector2(edge, edge)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(holder)
	var portrait := Roster.Portrait.new(str(unit.get("character", "")), Vector2(edge, edge), false, false, false, DeepStone.birthstone_for(unit))
	portrait.mood = Roster.resting_mood(unit)
	portrait.ring = tone
	holder.add_child(portrait)
	var named := DeepUi.facet_name(inner, str(unit.get("name", "")), 14 if phone else 22, DeepUi.GOLD_HI if is_mvp else DeepUi.PAPER, tone.darkened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	named.uppercase = false
	named.clip_text = true
	named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.tooltip_text = str(unit.get("name", ""))
	named.mouse_filter = Control.MOUSE_FILTER_PASS
	var calling := DeepUi.label(inner, Roster.unit_named(unit), 11 if phone else 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	calling.clip_text = true
	calling.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not bool(unit.get("connected", true)):
		var gone := DeepUi.pill(inner, "hourglass", "left at depth %d" % int(unit.get("left_depth", _screen.run.get("depth", 0))), DeepUi.DANGER, 11)
		gone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var numbers: Array = []
	for entry in _party_stats():
		var row := DeepUi.hbox(inner, 6)
		var word := DeepUi.label(row, str(entry[1]), 11 if phone else 13, DeepUi.MUTED)
		word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		word.clip_text = true
		word.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var value: int = _screen.stat_value(stats, str(entry[0]))
		var figure := DeepUi.label(row, DeepUi.number(value), 12 if phone else 16, DeepUi.PAPER)
		figure.add_theme_font_override("font", DeepUi.bold_font())
		numbers.append([figure, value])
		if str(leads.get(str(entry[0]), "")) == str(unit.id):
			DeepUi.icon(row, "crown", DeepUi.glyph_px(11) if phone else 14.0, DeepUi.GOLD_HI, "Led the party")
		else:
			DeepUi.gap(row, DeepUi.glyph_px(11) if phone else 14.0)
	var pick: Dictionary = _crown_jewel(unit, stats)
	var jewel := DeepUi.pill(inner, "crown", str(DeepStone.skill_of(pick.stone).get("name", "")) if not pick.is_empty() else "no gem fired", DeepUi.GOLD if not pick.is_empty() else DeepUi.DIM, 11,
		("Crown Jewel: " + DeepUi.stone_name(pick.stone)) if not pick.is_empty() else "")
	jewel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not bool(unit.get("connected", true)):
		col.modulate = Color(1, 1, 1, 0.6)
	if animate:
		for index in range(numbers.size()):
			_count_up(numbers[index][0], int(numbers[index][1]), delay + 0.05 * float(index))
	if is_mvp:
		var crown := DeepUi.icon(holder, "crown", DeepUi.pt(14) if phone else 30.0, DeepUi.GOLD_HI, "MVP")
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rest := Vector2(edge * 0.3, -edge * 0.22)
		crown.position = rest
		if animate:
			crown.modulate.a = 0.0
			crown.position = rest - Vector2(0, 40)
			var tween := crown.create_tween()
			tween.tween_interval(delay + 1.1)
			tween.tween_callback(func() -> void: crown.modulate.a = 1.0)
			tween.tween_property(crown, "position", rest, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tween.tween_callback(func() -> void:
				DeepAudio.play("gleam")
				DeepUi.pulse(crown, 1.3, 0.4)
				if is_instance_valid(crown) and crown.is_inside_tree():
					DeepUi.burst(_screen, crown.global_position + crown.size * 0.5 - _screen.global_position, DeepUi.GOLD_HI, 30, 220.0, 0.8, 6.0))
	return col

# --- the Facet look: this screen's own pieces ---------------------------------------------------

class StatChart extends Control:
	## The party compared: one row a stat, one thin bar a player, each row its own scale, the
	## leader's bar crowned and every bar's number beside it. A hovered delver's bars stay lit
	## while the others fade. `reveal` grows the bars in when the tab first opens.
	var rows: Array = []
	var seats: Array = []
	var highlight: String = "":
		set(value):
			highlight = value
			queue_redraw()
	var reveal: float = 1.0:
		set(value):
			reveal = value
			queue_redraw()
	func _init(stat_rows: Array, party: Array) -> void:
		rows = stat_rows
		seats = party
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if rows.is_empty() or seats.is_empty():
			return
		var font: Font = DeepUi.text_face(12)
		var text_size: int = DeepUi.readable(12)
		var label_width: float = 118.0
		var value_width: float = 76.0
		var row_height: float = size.y / float(rows.size())
		## The bars stand beside the row's name, centred in the row, as many as the party has, and
		## inside it whatever the party's size (UI audit, December 9, 2026: four bars started 20
		## pixels down a 20 pixel row and ran through the rows under it). Each bar says its number
		## where the bars stand a line of words apart; closer, only the leader's (or the pointed-at
		## delver's) is said, at the row's middle.
		var pitch: float = clampf((row_height - 6.0) / float(seats.size()), 3.0, 14.0)
		var bar_height: float = clampf(pitch - 3.0, 2.0, 11.0)
		var each: bool = pitch >= float(text_size) + 1.0
		var span: float = maxf(10.0, size.x - label_width - value_width)
		var crown: Texture2D = GemIcons.texture("crown", 64)
		for index in range(rows.size()):
			var row: Dictionary = rows[index]
			var top: float = row_height * float(index)
			var middle: float = top + (row_height - 3.0) * 0.5
			draw_string(font, Vector2(0, middle + float(text_size) * 0.35), str(row.words), HORIZONTAL_ALIGNMENT_LEFT, label_width - 6.0, text_size, DeepUi.PAPER)
			var most: int = 0
			for seat in seats:
				most = maxi(most, int(row.values.get(str(seat.id), 0)))
			var first: float = middle - pitch * float(seats.size()) * 0.5
			var said_for: String = highlight if not highlight.is_empty() else str(row.get("leader", ""))
			for j in range(seats.size()):
				var seat: Dictionary = seats[j]
				var value: int = int(row.values.get(str(seat.id), 0))
				var y: float = first + float(j) * pitch + (pitch - bar_height) * 0.5
				var width: float = (span * float(value) / float(maxi(1, most))) * reveal
				var lit: bool = highlight.is_empty() or highlight == str(seat.id)
				var tone: Color = seat.color
				if not lit:
					tone.a = 0.3
				draw_rect(Rect2(label_width, y, maxf(2.0, width), bar_height), tone)
				if not each and str(seat.id) != said_for:
					continue
				var words: String = DeepUi.number(value)
				var ink: Color = DeepUi.PAPER if lit else Color(DeepUi.MUTED, 0.5)
				var base: float = (y + bar_height - 1.0) if each else (middle + float(text_size) * 0.35)
				draw_string(font, Vector2(label_width + width + 6.0, base), words, HORIZONTAL_ALIGNMENT_LEFT, value_width, text_size, ink)
				if str(row.get("leader", "")) == str(seat.id) and value > 0:
					var after: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
					var mid: float = (y + bar_height * 0.5) if each else middle
					draw_texture_rect(crown, Rect2(Vector2(label_width + width + 10.0 + after, mid - 6.0), Vector2(12, 12)), false, DeepUi.ACCENT_HI if lit else Color(DeepUi.ACCENT_HI, 0.4))
			if index < rows.size() - 1:
				draw_line(Vector2(0, top + row_height - 3.0), Vector2(size.x, top + row_height - 3.0), Color(DeepUi.LINE, 0.6), 1.0)
