## The sheet a mine's final boss leaves behind (Inspector.conquest): the run's fork (December
## 2026, docs/RUN_SHAPE.md, review page screens S1 to S3, approved December 1, 2026). What the
## kill opened stands as pills under the title. Down the left, the run so far: the mines beaten,
## those passed by (struck through), the mines on offer for the run's next place as cards to
## choose between, the places still to come and the Rift at the end. Beside it, the mine chosen:
## the gems first found there and how heavy its stones get, the creatures down there, who its
## boss brings to the workshop, and what is risked going on. After the run's last mine the run is
## won and the Rift stands alone on offer: the gems this run has not found, its creatures, its
## Wardens (the bosses of the mines passed by). The two ways out of the hall stand under it.
##
## `view` is drawn from the run and the lapidary's profile (`view_of`):
##   {mine, tier, depth, boss, opened, unlocked, purse, fare, slot, slots, won, done: [{mine,
##   depth}], passed: [mine], offers: [mine], pick, shapes: {mine: {depth, cap, soft}}, was_cap,
##   joins: {mine: character}, met: [creature], picks: {mine: [{name, seat}]}, wardens: [name],
##   unseen: [skill]}
## `pick` is the mine the right column reads and the dig button names; a card pressed changes it.

const StoneCard = preload("res://view/gems/stone_card.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")

const NUMERALS: Array = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const COUNT_WORDS: Array = ["no", "one", "two", "three", "four", "five", "six"]
const PORTRAITS: String = "res://view/creatures/portraits/"
## A creature not met yet, as the bestiary draws one: its shape and nothing else.
const UNSEEN := Color(0.02, 0.03, 0.07, 0.92)
## A delver not at the workshop yet: their face, gone dark.
const UNMET_FACE := Color(0.2, 0.24, 0.36)
## The run's column (the stage) and the page beside it, on the desk.
const ROUTE_WIDTH: float = 400.0
const PAGE_WIDTH: float = 720.0
const PAGE_HEIGHT: float = 560.0
## The phone's run column, in points.
const ROUTE_WIDTH_PT: float = 212.0
const FLAVOR := Color("c3cadb")
## The done rows' gold (the review page's `.node.done`).
const DONE_FILL := Color("4a4031")
const DONE_NAME := Color("f2e3c0")
const DONE_SUB := Color("c9b48a")
## Each middle mine said in a few words, on its card (the review page's taglines).
const TAGS: Dictionary = {"SEEPS": "Flooded · drags your dice down", "GLASS_VEINS": "Crystal · punishes straights",
	"WARRENS": "Fungus · healing is scarce", "FURNACE": "Burning · hits through block", "GEODE": "Gold-lined · steals pyrite"}
## The eight gems that were found only in the Rift before December 2026 and now have a mine of
## their own: marked "Was Rift" on the sheet (review card R6).
const WAS_RIFT: Array = ["THIRST", "LIFELINE", "BLOODLETTING", "BIRTHRIGHT", "HEARTWOOD", "PETRIFY", "FORTIFY", "GRUDGE"]
## How many gems the Rift's page shows of those this run has not found.
const RIFT_GEMS: int = 12
const RIFT_GEMS_PHONE: int = 8

static func numeral(key: String) -> String:
	## A mine's place on the old chain (the delvers' pages and the maps still read it).
	if DeepContent.is_endless(key):
		return "∞"
	var tier: int = DeepContent.mine_tier(key)
	return str(NUMERALS[tier - 1]) if tier >= 1 and tier <= NUMERALS.size() else str(tier)

static func slot_numeral(slot: int) -> String:
	## A place in the run: I, II, III; past the last mine, the Rift's ∞.
	if slot > DeepDescent.run_mines():
		return "∞"
	return str(NUMERALS[slot - 1]) if slot >= 1 and slot <= NUMERALS.size() else str(slot)

static func tone_of(key: String) -> Color:
	return Color(str(DeepContent.mine(key).get("palette", "8a96b6")))

static func short_name(key: String) -> String:
	## "the Seeps" in the middle of a line.
	var named: String = DeepContent.mine_name(key)
	return "the " + named.substr(4) if named.begins_with("The ") else named

static func dig_words(view: Dictionary) -> String:
	## The yellow button's words: the mine it digs into.
	var key: String = str(view.get("pick", ""))
	if key.is_empty():
		return "Dig deeper"
	if DeepContent.is_endless(key):
		return "Descend into %s" % short_name(key)
	return "Dig into %s" % short_name(key)

static func subtitle(view: Dictionary) -> String:
	## "The Drill is dead · mine I of III"; the last mine's: "... · all three mines beaten · the run is won".
	var boss: String = str(view.get("boss", "The boss"))
	var slots: int = int(view.get("slots", DeepDescent.run_mines()))
	if bool(view.get("won", false)):
		return "%s is dead · all %s mines beaten · the run is won" % [boss, COUNT_WORDS[slots] if slots < COUNT_WORDS.size() else str(slots)]
	return "%s is dead · mine %s of %s" % [boss, slot_numeral(int(view.get("slot", 1))), slot_numeral(slots)]

# --- what the sheet reads ------------------------------------------------------------------------

static func view_of(run: Dictionary, profile: Dictionary, item: Dictionary = {}, me_id: String = "") -> Dictionary:
	## Everything the sheet draws, read off the run at its boss's hall and the lapidary's profile;
	## `item` is what the kill opened (descent_screen.conquered): {opened, unlocked, purse}.
	var mine_key: String = str(run.get("mine", ""))
	var tier: int = DeepDescent.hazard_tier(run)
	var depth: int = int(run.get("depth", 0))
	var offers: Array = DeepDescent.fork_offers(run)
	var done: Array = []
	for record in run.get("mines_done", []):
		done.append({"mine": str(record.get("mine", "")), "depth": int(record.get("deepest", 0))})
	done.append({"mine": mine_key, "depth": depth})
	var rift_next: bool = offers.size() == 1 and DeepContent.is_endless(str(offers[0]))
	## Passed by: after the last mine every middle mine not gone into (the Rift's Wardens are
	## their bosses); before it, those offered at a fork and not taken, unless on offer again.
	var passed: Array = DeepDescent.passed_by(run) if rift_next else forks_passed(run).filter(func(k: Variant) -> bool: return not offers.has(str(k)))
	## How each mine on offer would be met in the run's next place: its length and its stones.
	var shapes: Dictionary = {}
	var ahead: Array = run.get("mines_done", []).duplicate(true)
	ahead.append({"mine": mine_key})
	for key in offers:
		var shaped: Dictionary = DeepDescent.mine_of(_state_at(run, str(key), ahead))
		var band: Dictionary = DeepForge.carat_band(shaped, 1)
		shapes[str(key)] = {"depth": 0 if bool(shaped.get("endless", false)) else int(shaped.get("depth", 0)),
			"cap": int(band.get("cap", 0)), "soft": int(band.get("soft", 0)), "skills": shaped.get("skills", [])}
	var here_band: Dictionary = DeepForge.carat_band(DeepDescent.mine_of(run), 1)
	var beaten: Array = DeepProfile.bosses_beaten(profile) if not profile.is_empty() else [mine_key]
	if not beaten.has(mine_key):
		beaten.append(mine_key)
	var joins: Dictionary = {}
	var met: Array = []
	for key in offers:
		joins[str(key)] = joins_after(profile, beaten, str(key))
		for creature in DeepBestiary.in_mine(str(key)):
			if DeepBestiary.known(profile, str(creature)) or int(run.get("bestiary", {}).get(str(creature), {}).get("met", 0)) > 0:
				met.append(str(creature))
	## Who has already named a mine (a party's seats).
	var picks: Dictionary = {}
	var mine_pick: String = ""
	for player in run.get("players", []):
		var via: String = str(player.get("via", ""))
		if str(player.get("choice", "")) != "descend" or not offers.has(via):
			continue
		if not picks.has(via):
			picks[via] = []
		picks[via].append({"name": str(player.get("name", "")), "seat": int(player.get("seat", 0)), "me": str(player.get("id", "")) == me_id})
		if str(player.get("id", "")) == me_id:
			mine_pick = via
	var wardens: Array = []
	var unseen: Array = []
	if rift_next:
		for key in passed:
			var boss_key: String = str(DeepContent.mine(str(key)).get("boss", ""))
			if not boss_key.is_empty():
				wardens.append(str(DeepContent.creature(boss_key).get("name", boss_key)))
		## The gems no mine of this run gave, taken in turn from each mine passed by.
		var pool: Array = DeepDescent.mine_of(run).get("skills", [])
		var batches: Array = passed.map(func(k: Variant) -> Array: return DeepContent.mine(str(k)).get("batch", []).filter(func(s: Variant) -> bool: return not pool.has(str(s))))
		var most: int = 0
		for batch in batches:
			most = maxi(most, batch.size())
		for index in range(most):
			for batch in batches:
				if index < batch.size():
					unseen.append(str(batch[index]))
	var boss_name: String = str(item.get("boss", ""))
	if boss_name.is_empty():
		boss_name = str(DeepContent.creature(DeepDescent.warden_key(run, depth)).get("name", "The boss"))
	return {"mine": mine_key, "tier": tier, "depth": depth, "boss": boss_name, "opened": str(item.get("opened", "")), "unlocked": item.get("unlocked", []),
		"purse": int(item.get("purse", 0)), "fare": DeepDescent.lift_cost(run), "slot": DeepDescent.run_slot(run), "slots": DeepDescent.run_mines(),
		"won": DeepDescent.run_won(run), "done": done, "passed": passed, "offers": offers, "pick": mine_pick if not mine_pick.is_empty() else (str(offers[0]) if not offers.is_empty() else ""),
		"shapes": shapes, "was_cap": int(here_band.get("cap", 0)), "joins": joins, "met": met, "picks": picks, "wardens": wardens, "unseen": unseen}

static func _state_at(run: Dictionary, mine_key: String, done: Array) -> Dictionary:
	## The run as it would stand in `mine_key` with `done` behind it: enough of it for the rules
	## to shape the mine and draw its fork (DeepDescent.mine_of, fork_offers).
	var state: Dictionary = {"shape": str(run.get("shape", "branch")), "seed": run.get("seed", 0), "mine": mine_key, "mines_done": done}
	for field in ["slot_from", "hazard", "hazard_mods", "daily"]:
		if run.has(field):
			state[field] = run[field]
	return state

static func forks_passed(run: Dictionary) -> Array:
	## The mines offered at this run's earlier forks and not taken, in the order they were passed.
	var been: Array = DeepDescent.visited_mines(run)
	var out: Array = []
	if not DeepDescent.branching(run):
		return out
	for at in range(1, been.size()):
		var behind: Array = []
		for index in range(at - 1):
			behind.append({"mine": str(been[index])})
		for key in DeepDescent.fork_offers(_state_at(run, str(been[at - 1]), behind)):
			if not been.has(str(key)) and not out.has(str(key)):
				out.append(str(key))
	return out

static func joins_after(profile: Dictionary, beaten: Array, mine_key: String) -> String:
	## Who comes to the workshop when this mine's boss falls: the next delver due by the number of
	## different mine bosses beaten (DeepProfile.bosses_to_meet), if this boss would be a new one.
	if profile.is_empty() or mine_key.is_empty() or DeepContent.is_endless(mine_key) or beaten.has(mine_key):
		return ""
	var joined: Array = DeepProfile.unlocked_characters(profile) if not profile.is_empty() else []
	for key in DeepContent.characters_in_unlock_order():
		var need: int = DeepProfile.bosses_to_meet(str(key))
		if need > 0 and need <= beaten.size() + 1 and not joined.has(str(key)):
			return str(key)
	return ""

# --- under the title -----------------------------------------------------------------------------

static func header(view: Dictionary, column: Control) -> void:
	## What the kill opened, one pill each, kept whichever way the party goes: the next place's
	## choice or the Rift, a Hazard tier, a delver, the first conquest's gold, the run won. The
	## phone leaves them to the sheets that came before (review page S1 phone).
	if DeepUi.phone:
		return
	var row := DeepUi.hbox(column, 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var size: int = 15
	var tier: int = int(view.get("tier", 0))
	var offers: Array = view.get("offers", [])
	if offers.size() > 1:
		var last: bool = int(view.get("slot", 1)) + 1 >= int(view.get("slots", 3))
		DeepUi.pill(row, "map", "Choose your last mine" if last else "Choose your next mine", DeepUi.ACCENT_HI, size,
			"The mines on offer are drawn for the run. Their gems join the run when the party goes in.")
	for entry in view.get("unlocked", []):
		if entry.has("mine"):
			var opened: String = str(entry.mine)
			DeepUi.pill(row, "infinity" if DeepContent.is_endless(opened) else "lock_open", "%s is open%s" % [DeepContent.mine_name(opened), " on Hazard %d" % tier if tier > 0 else ""],
				tone_of(opened).lightened(0.3), size)
	for entry in view.get("unlocked", []):
		if entry.has("tier"):
			DeepUi.pill(row, "skull", "Hazard %d is open" % int(entry.tier), DeepUi.BAD, size)
	for entry in view.get("unlocked", []):
		if entry.has("character"):
			var who: String = str(entry.character)
			_face_pill(row, who, "%s joined the workshop" % str(DeepContent.character(who).get("name", who)), DeepUi.TRADE, size)
	if int(view.get("purse", 0)) > 0:
		DeepUi.pill(row, "coin", "+%d gold%s" % [int(view.purse), "" if bool(view.get("won", false)) else ", fall or ride"], DeepUi.ACCENT_HI, size,
			"The first conquest's purse waits at the workshop, whether the party rides up or falls.")
	if bool(view.get("won", false)):
		DeepUi.pill(row, "crown", "Run won", DeepUi.GOOD, size, "All %s mines of the run are beaten. Ride up free, or go on into the Rift." % COUNT_WORDS[mini(int(view.get("slots", 3)), COUNT_WORDS.size() - 1)])
	if row.get_child_count() == 0:
		DeepUi.pill(row, "crown", "Beaten before · nothing new opened this time", DeepUi.MUTED, size)

static func _face_pill(parent: Node, character_key: String, text: String, tone: Color, size: int) -> PanelContainer:
	## A pill whose mark is a delver's face, cut like every other pill.
	var box := PanelContainer.new()
	var style := DeepUi.facet_ends(box, DeepUi.flat(DeepUi.SLATE_LOW.lerp(tone, 0.17), Color(0, 0, 0, 0), 20, 3))
	style.content_margin_left = 6
	style.content_margin_right = 11
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	var line := DeepUi.hbox(box, 7)
	_face(line, character_key, 24.0, Color.WHITE)
	DeepUi.label(line, text, size, tone)
	return box

static func _face(parent: Node, character_key: String, edge: float, tint: Color) -> Control:
	var path: String = "res://view/home/delvers/%s/idle.png" % character_key.to_lower()
	if not ResourceLoader.exists(path):
		return DeepUi.icon(parent, "person", edge, tint)
	var face := TextureRect.new()
	face.texture = load(path)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.custom_minimum_size = Vector2(edge, edge)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.self_modulate = tint
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(face)
	return face

# --- the run, down the left ----------------------------------------------------------------------

static func route(stage: Control, view: Dictionary, chosen: Callable = Callable()) -> VBoxContainer:
	## The run so far and what comes next, top to bottom. `chosen` is called with a mine's key
	## when its card is pressed. Returns the column.
	var phone: bool = DeepUi.phone
	for child in stage.get_children():
		if child.name == "Route":
			stage.remove_child(child)
			child.queue_free()
	var rows := DeepUi.vbox(stage, int(DeepUi.pt(4)) if phone else 8)
	rows.name = "Route"
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var slot: int = int(view.get("slot", 1))
	var slots: int = int(view.get("slots", DeepDescent.run_mines()))
	var offers: Array = view.get("offers", [])
	var pick: String = str(view.get("pick", ""))
	var rift_next: bool = offers.size() == 1 and DeepContent.is_endless(str(offers[0]))
	## The head: "Your run", and what the winch wants from here.
	var head := DeepUi.hbox(rows, 8)
	head.custom_minimum_size.y = DeepUi.pt(22) if phone else 36.0
	var title := DeepUi.heading(head, "Your run", 12 if phone else 14, DeepUi.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fare: int = int(view.get("fare", 0))
	var ride: String
	if fare <= 0:
		ride = "Free ride" if phone else "Free ride up: run won" if bool(view.get("won", false)) else "Free ride up"
	else:
		ride = str(fare) if phone else "%d to ride up" % fare
	DeepUi.pill(head, "crown" if fare <= 0 else "ore", ride, DeepUi.ACCENT_HI if fare <= 0 else DeepUi.ORE, 12 if phone else 13,
		"What the winch wants to haul the party up from here." if fare > 0 else "The run is won: the cage up from this hall is free.").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The mines beaten, the last of them the one the party stands at the bottom of.
	var done: Array = view.get("done", [])
	for index in range(done.size()):
		var entry: Dictionary = done[index]
		var key: String = str(entry.get("mine", ""))
		var here: bool = index == done.size() - 1
		var named: String = "%s · %s" % [slot_numeral(index + 1), DeepContent.mine_name(key)]
		var band := _band(rows, DeepUi.pt(28) if phone else 58.0, DONE_FILL)
		var line: HBoxContainer = band.get_child(0)
		if phone:
			var name_label := _caps(line, named, 13, DONE_NAME)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name_label.clip_text = true
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			DeepUi.pill(line, "crown", "", DeepUi.ACCENT_HI, 11, "Conquered").size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			var words := _words(line)
			_caps(words, named, 17, DONE_NAME)
			DeepUi.label(words, "You are here · depth %d" % int(entry.get("depth", 0)) if here else "Beaten", 13, DONE_SUB)
			DeepUi.pill(line, "crown", "Conquered", DeepUi.ACCENT_HI, 13).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## The mines passed by at the forks, struck through: their gems do not turn up this run.
	var passed: Array = view.get("passed", [])
	if not passed.is_empty() and not phone:
		var band := _band(rows, 34.0, Color(DeepUi.SLATE_LOW, 1.0))
		var said := RichTextLabel.new()
		said.bbcode_enabled = true
		said.fit_content = true
		said.scroll_active = false
		said.autowrap_mode = TextServer.AUTOWRAP_OFF
		said.mouse_filter = Control.MOUSE_FILTER_PASS
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		said.custom_minimum_size = Vector2(ROUTE_WIDTH - 60.0, 18)
		said.add_theme_font_size_override("normal_font_size", 13)
		said.add_theme_color_override("default_color", DeepUi.MUTED)
		said.text = "Passed by: [s]%s[/s]" % ", ".join(passed.map(func(k: Variant) -> String: return DeepContent.mine_name(str(k))))
		said.tooltip_text = "Their gems will not turn up this run. The Rift has them all."
		band.get_child(0).add_child(said)
	## The fork: the mines on offer for the run's next place.
	if not offers.is_empty() and not rift_next:
		var depth: int = int(view.get("shapes", {}).get(pick, {}).get("depth", 0))
		if not phone:
			DeepUi.gap(rows, 8.0)
		var fork := DeepUi.section(rows, "", ("Choose mine %s" % slot_numeral(slot + 1)) if phone else ("Choose mine %s · %d depths" % [slot_numeral(slot + 1), depth] if depth > 0 else "Choose mine %s" % slot_numeral(slot + 1)),
			DeepUi.ACCENT, 12 if phone else 13)
		fork.custom_minimum_size.y = DeepUi.pt(12) if phone else 16.0
		for key in offers:
			_offer(rows, view, str(key), str(key) == pick, chosen)
		## The places after this one, chosen later.
		if not phone:
			for later in range(slot + 2, slots + 1):
				DeepUi.gap(rows, 4)
				var dashed := _Dashed.new()
				dashed.custom_minimum_size = Vector2(0, 44)
				dashed.text = "%s · chosen after mine %s" % [slot_numeral(later), slot_numeral(later - 1)]
				rows.add_child(dashed)
	## The Rift at the end: open and chosen once the run is won.
	var rift: String = DeepDescent.endless_mine()
	if not rift.is_empty():
		if rift_next:
			DeepUi.gap(rows, DeepUi.pt(4) if phone else 8.0)
			_offer(rows, view, rift, true, chosen)
		else:
			_rift_row(rows, slots)
	return rows

static func _offer(rows: VBoxContainer, view: Dictionary, key: String, on: bool, chosen: Callable) -> PanelContainer:
	## A mine on offer: a card in its color with a radio mark, its name and its few words; the
	## chosen one brighter and edged. The party's picks stand at its right end as seat marks.
	var phone: bool = DeepUi.phone
	var endless: bool = DeepContent.is_endless(key)
	var tone: Color = tone_of(key)
	var fill: Color = DeepUi.SLATE.lerp(tone, 0.42) if on else DeepUi.SLATE_LOW.lerp(tone, 0.2)
	if endless:
		fill = Color("2f2766").lerp(tone, 0.25) if on else Color("221c48")
	var card := _band(rows, DeepUi.pt(44) if phone else 66.0, fill)
	card.name = "Offer_" + key
	## The chosen card edged in its color, leaning like every band of the column.
	if on:
		var style: DeepUi.PosterBox = card.get_theme_stylebox("panel")
		style.line = tone.lightened(0.35)
		style.line_width = DeepUi.pt(1.5) if phone else 2.0
	var line: HBoxContainer = card.get_child(0)
	var several: bool = view.get("offers", []).size() > 1
	if several:
		var radio := _Radio.new()
		radio.on = on
		radio.custom_minimum_size = Vector2.ONE * (DeepUi.pt(16) if phone else 24.0)
		radio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(radio)
		DeepUi.gap(line, DeepUi.pt(2) if phone else 2.0)
	var words := _words(line)
	var named: String = ("∞ · " + DeepContent.mine_name(key)) if endless else DeepContent.mine_name(key)
	_caps(words, named, 13 if phone else 17, tone.lightened(0.55) if on else tone.lightened(0.35))
	var under: String = "Open · no bottom" if endless else str(TAGS.get(key, "%d depths" % int(view.get("shapes", {}).get(key, {}).get("depth", 0))))
	var said := DeepUi.label(words, under, 11 if phone else 13, Color(DeepUi.PAPER, 0.72))
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for pick in view.get("picks", {}).get(key, []):
		var seat := _Seat.new()
		seat.tone = _seat_tone(int(pick.get("seat", 0)))
		seat.custom_minimum_size = Vector2.ONE * (DeepUi.pt(12) if phone else 16.0)
		seat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seat.tooltip_text = "%s chose %s" % ["You" if bool(pick.get("me", false)) else str(pick.get("name", "")), DeepContent.mine_name(key)]
		seat.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(seat)
	if endless and not phone:
		DeepUi.pill(line, "lock_open", "Open", tone.lightened(0.4), 13).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.tooltip_text = str(DeepContent.mine(key).get("text", ""))
	if several:
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not on and chosen.is_valid():
				DeepAudio.play("ui_confirm", {"volume": 0.7})
				chosen.call(key))
	return card

static func _rift_row(rows: VBoxContainer, slots: int) -> void:
	## The Rift waiting at the end of the run, before it is open.
	var phone: bool = DeepUi.phone
	var rift: String = DeepDescent.endless_mine()
	var tone: Color = tone_of(rift)
	var band := _band(rows, DeepUi.pt(28) if phone else 44.0, Color("221c48"))
	band.name = "RiftRow"
	var line: HBoxContainer = band.get_child(0)
	var after: String = "after %s" % slot_numeral(slots) if phone else "After mine %s" % slot_numeral(slots)
	if phone:
		var named := _caps(line, "∞ · " + DeepContent.mine_name(rift), 13, tone.lightened(0.35))
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.label(line, after, 11, DeepUi.MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		var words := _words(line)
		_caps(words, "∞ · " + DeepContent.mine_name(rift), 15, tone.lightened(0.35))
		DeepUi.label(words, after, 12, DeepUi.MUTED)
	band.tooltip_text = "The Rift opens once the run's last mine is beaten: no bottom, and every gem can turn up there."

static func _band(parent: Node, height: float, fill: Color) -> PanelContainer:
	## One leaning band of the column; its first child is the row its words and marks go in.
	var box := PanelContainer.new()
	var style := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, DeepUi.pt(5) if DeepUi.phone else 10.0, 0.0)
	style.content_margin_left = DeepUi.pt(10) if DeepUi.phone else 22.0
	style.content_margin_right = DeepUi.pt(8) if DeepUi.phone else 14.0
	box.add_theme_stylebox_override("panel", style)
	box.custom_minimum_size.y = height
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var line := DeepUi.hbox(box, int(DeepUi.pt(6)) if DeepUi.phone else 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

static func _words(line: HBoxContainer) -> VBoxContainer:
	var words := DeepUi.vbox(line, 0 if DeepUi.phone else 1)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return words

static func _caps(parent: Node, text: String, size: int, color: Color) -> Label:
	## A name in the capitals face, at any size.
	var l := DeepUi.label(parent, text, size, color)
	l.add_theme_font_override("font", DeepUi.caps_font())
	l.uppercase = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _seat_tone(seat: int) -> Color:
	var seats: Array = load("res://view/run/shaft_map.gd").SEATS
	return seats[posmod(seat, seats.size())]

class _Radio extends Control:
	## The card's radio mark: a ring, filled with a gold dot when its mine is the one chosen.
	var on: bool = false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c, r, Color("0b0e14"))
		draw_arc(c, r, 0.0, TAU, 40, DeepUi.ACCENT_HI if on else DeepUi.MUTED, maxf(1.5, r * 0.18), true)
		if on:
			draw_circle(c, r * 0.5, DeepUi.ACCENT_HI)

class _Seat extends Control:
	## A seat of the party that chose this mine: a dot of the seat's color.
	var tone: Color = Color.WHITE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color("0b0e14"))
		draw_circle(c, r - 2.0, tone)

class _Dashed extends Control:
	## A place in the run still to be chosen: dashed edges and a muted line.
	var text: String = ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var lean: float = 10.0
		var points := [Vector2(lean, 0), Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y), Vector2(lean, 0)]
		for index in range(points.size() - 1):
			draw_dashed_line(points[index], points[index + 1], DeepUi.LINE.lightened(0.15), 1.5, 5.0)
		var px: int = 13
		var face: Font = DeepUi.text_face(px)
		draw_string(face, Vector2(22.0, size.y * 0.5 + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, px, DeepUi.MUTED)

# --- the mine chosen, on the right ---------------------------------------------------------------

static func below(page: VBoxContainer, view: Dictionary) -> void:
	## The mine the party would dig into: its name and words, the gems first found in it (with how
	## big its stones grow in the run's next place), the creatures it keeps, who its boss brings,
	## what is risked going on. The Rift's: the gems not found this run, its creatures, its Wardens.
	DeepUi.clear(page)
	page.add_theme_constant_override("separation", 0)
	var phone: bool = DeepUi.phone
	var width: float = DeepUi.pt(470) if phone else PAGE_WIDTH
	var key: String = str(view.get("pick", ""))
	if key.is_empty():
		DeepUi.wrap(page, "There is nowhere further down. Ride the lift home.", 12 if phone else 16, DeepUi.PAPER).custom_minimum_size.x = width
		return
	var mine: Dictionary = DeepContent.mine(key)
	var tone: Color = tone_of(key)
	var endless: bool = DeepContent.is_endless(key)
	var shape: Dictionary = view.get("shapes", {}).get(key, {})
	var next_slot: String = slot_numeral(int(view.get("slot", 1)) + 1)
	var eyebrow: String
	if endless:
		eyebrow = "Below you · the end of the run" if bool(view.get("won", false)) else "Below you"
	elif phone:
		eyebrow = "Mine %s · %d depths" % [next_slot, int(shape.get("depth", 0))]
	else:
		eyebrow = "Mine %s · your pick" % next_slot
	var brow := DeepUi.heading(page, eyebrow, 12 if phone else 14, tone.lightened(0.35))
	brow.name = "Eyebrow"
	DeepUi.gap(page, DeepUi.pt(1) if phone else 4.0)
	## The mine's name as a Facet name in its own color, over a hard shadow of its shade.
	var named := DeepUi.facet_name(page, DeepContent.mine_name(key), 22 if phone else 40, tone.lightened(0.45), tone.darkened(0.6))
	named.uppercase = false
	named.name = "MineName"
	DeepUi.gap(page, DeepUi.pt(1) if phone else 4.0)
	var text := DeepUi.wrap(page, str(mine.get("text", "")), 12 if phone else 16, FLAVOR)
	text.custom_minimum_size.x = width
	DeepUi.gap(page, DeepUi.pt(5) if phone else 14.0)
	var cap: int = int(shape.get("cap", 0))
	var skills: Array = view.get("unseen", []) if endless else mine.get("batch", [])
	var head := DeepUi.section(page, "", ("Every gem can turn up" if phone else "Every gem can turn up here") if endless else ("First found here" if phone else "First found here · %s" % DeepUi.plural(skills.size(), "gem")),
		DeepUi.ACCENT, 12 if phone else 13)
	head.name = "GemsHead"
	if cap > 0:
		var was: int = int(view.get("was_cap", 0))
		var said: String = ("to %d ct" % cap) if phone else ("Up to %d ct" % cap + (" · up from %d" % was if was > 0 and was != cap and not endless else ""))
		DeepUi.pill(head, "gem", said, DeepUi.ACCENT_HI, 12 if phone else 13,
			"Stones here usually come up to %d carats, and never over %d." % [int(shape.get("soft", cap)), cap]).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if endless:
		head.tooltip_text = "Every gem can turn up in the Rift, these and the ones this run has already found."
	DeepUi.gap(page, DeepUi.pt(3) if phone else 10.0)
	if phone:
		_gem_pills(page, skills.slice(0, RIFT_GEMS_PHONE) if endless else skills)
	else:
		_gem_grid(page, skills.slice(0, RIFT_GEMS) if endless else skills)
		DeepUi.gap(page, 16)
		_creatures(page, key, view)
	if endless:
		var wardens: Array = view.get("wardens", [])
		DeepUi.gap(page, DeepUi.pt(4) if phone else 12.0)
		var said: String = "Wardens: the bosses you passed by." if phone else ("Its Wardens are the bosses of the mines you passed by: %s." % ", ".join(wardens) if not wardens.is_empty() else "Its Wardens are the bosses of the mines.")
		var line := DeepUi.wrap(page, said, 12 if phone else 15, DeepUi.MUTED)
		line.custom_minimum_size.x = width
		line.name = "Wardens"
		if phone and not wardens.is_empty():
			line.tooltip_text = ", ".join(wardens)
		DeepUi.gap(page, DeepUi.pt(3) if phone else 8.0)
		_warning(page, ("The run is won. Fall here and you lose your bag." if phone else "The run is already won. Fall in the Rift and you lose the bag you carry.") if bool(view.get("won", false))
			else "You carry your bag with you. Fall and risk losing everything.")
		return
	var lapidary: String = str(view.get("joins", {}).get(key, ""))
	if not lapidary.is_empty():
		DeepUi.gap(page, DeepUi.pt(4) if phone else 12.0)
		var line := DeepUi.hbox(page, 5)
		line.name = "Joins"
		_face(line, lapidary, DeepUi.pt(14) if phone else 24.0, UNMET_FACE)
		DeepUi.gap(line, 3)
		DeepUi.label(line, "Beat its boss and", 12 if phone else 15, DeepUi.PAPER)
		var who := DeepUi.label(line, str(DeepContent.character(lapidary).get("name", lapidary)), 12 if phone else 15, DeepUi.TRADE)
		who.add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.label(line, "joins." if phone else "joins the workshop.", 12 if phone else 15, DeepUi.PAPER)
	if view.get("offers", []).size() > 1 and not phone:
		DeepUi.gap(page, 8)
		DeepUi.wrap(page, "The gems of the mines you don't take won't turn up this run. The Rift has them all.", 15, DeepUi.MUTED).custom_minimum_size.x = width
	DeepUi.gap(page, DeepUi.pt(3) if phone else 8.0)
	_warning(page, "You carry your bag. Fall and risk losing everything." if phone else "You carry your bag with you. Fall and risk losing everything.")

static func _warning(page: VBoxContainer, text: String) -> void:
	var warning := DeepUi.hbox(page, 8)
	warning.name = "Warning"
	DeepUi.icon(warning, "skull", DeepUi.glyph_px(12) if DeepUi.phone else 16.0, DeepUi.BAD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.label(warning, text, 12 if DeepUi.phone else 15, DeepUi.BAD.lightened(0.2))

static func _skill_tip(skill_key: String) -> String:
	var def: Dictionary = DeepContent.skill(skill_key)
	var rarity: String = str(def.get("rarity", "COMMON"))
	return "%s · %s %s skill%s" % [str(def.get("name", skill_key)), rarity.capitalize(), str(DeepContent.color(str(def.get("color", ""))).get("name", "")).to_lower(),
		"\nFound only in the Rift until now: it has a mine of its own." if WAS_RIFT.has(skill_key) else ""]

static func _was_rift_tag(parent: Node, size: int) -> PanelContainer:
	## "Was Rift": a small gold tag on a gem that has moved out of the Rift into a mine.
	var tag := PanelContainer.new()
	var style := DeepUi.flat(DeepUi.ACCENT, Color(0, 0, 0, 0), 0, 0)
	style.content_margin_left = 4
	style.content_margin_right = 4
	tag.add_theme_stylebox_override("panel", style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.name = "WasRift"
	parent.add_child(tag)
	var said := DeepUi.label(tag, "WAS RIFT", size, DeepUi.INK)
	said.add_theme_font_override("font", DeepUi.bold_font())
	return tag

static func _gem_grid(page: VBoxContainer, skills: Array) -> void:
	## The desk's gems: a leaning slate tile each, four to a row, a bar of the gem's color down its
	## left, its mark, its name and its rarity; a gem that was the Rift's wears a gold tag.
	var columns: int = 4
	var grid := GridContainer.new()
	grid.name = "Gems"
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 9)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(grid)
	var width: float = floorf((PAGE_WIDTH - 8.0 * (columns - 1)) / columns)
	for skill in skills:
		var skill_key: String = str(skill)
		var def: Dictionary = DeepContent.skill(skill_key)
		var color: Color = DeepUi.color(str(def.get("color", "")))
		var rarity: String = str(def.get("rarity", "COMMON"))
		var card := PanelContainer.new()
		var style := DeepUi.lean(DeepUi.flat(DeepUi.SLATE.lerp(color, 0.08), Color(0, 0, 0, 0), 10, 0))
		style.border_color = color
		style.border_width_left = 4
		style.content_margin_left = 12
		style.content_margin_right = 6
		card.add_theme_stylebox_override("panel", style)
		card.custom_minimum_size = Vector2(width, 48)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.tooltip_text = _skill_tip(skill_key)
		grid.add_child(card)
		var line := DeepUi.hbox(card, 9)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(line, GemIcons.emblem(skill_key), 26, color).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var words := DeepUi.vbox(line, -2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var moved: bool = WAS_RIFT.has(skill_key)
		DeepUi.fit_label(words, str(def.get("name", skill_key)), 15, DeepUi.PAPER, width - 56.0, HORIZONTAL_ALIGNMENT_LEFT)
		DeepUi.label(words, rarity.capitalize(), 12, StoneCard._rarity_color(rarity))
		if moved:
			## The tag straddles the tile's top edge at its right end, clear of the name.
			var over := Control.new()
			over.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(over)
			var tag := _was_rift_tag(over, 12)
			tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			tag.position.y = -9.0
			tag.reset_size()
			tag.offset_right = 0.0
			tag.offset_top = -9.0

static func _gem_pills(page: VBoxContainer, skills: Array) -> void:
	## The phone's gems: a name capsule each in the gem's color; a hold reads it.
	var flow := HFlowContainer.new()
	flow.name = "Gems"
	flow.add_theme_constant_override("h_separation", int(DeepUi.pt(4)))
	flow.add_theme_constant_override("v_separation", int(DeepUi.pt(3)))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(flow)
	for skill in skills:
		var skill_key: String = str(skill)
		var def: Dictionary = DeepContent.skill(skill_key)
		var pill := DeepUi.pill(flow, GemIcons.emblem(skill_key), str(def.get("name", skill_key)), DeepUi.color(str(def.get("color", ""))).lightened(0.25), 11, _skill_tip(skill_key))
		if WAS_RIFT.has(skill_key):
			var row: Node = pill.get_child(0)
			_was_rift_tag(row, 11).size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func _creatures(page: VBoxContainer, key: String, view: Dictionary) -> void:
	## The creatures filed under the mine, a few of the ordinary ones and then its boss; the
	## Rift's own. One not met yet is its shadow and no name.
	var endless: bool = DeepContent.is_endless(key)
	var head := DeepUi.section(page, "", "Down there", DeepUi.ACCENT, 13)
	head.name = "CreaturesHead"
	var tuning: Dictionary = DeepDescent.slot_tuning(int(view.get("slot", 1)) + 1)
	var was: Dictionary = DeepDescent.slot_tuning(int(view.get("slot", 1)))
	var hp: float = float(tuning.get("hp_mult", 1.0)) / maxf(0.01, float(was.get("hp_mult", 1.0)))
	var damage: float = float(tuning.get("damage_mult", 1.0)) / maxf(0.01, float(was.get("damage_mult", 1.0)))
	DeepUi.pill(head, "heart", "Rift strength · grows every depth" if endless else "Mine %s strength" % slot_numeral(int(view.get("slot", 1)) + 1), DeepUi.BAD, 13,
		"Its creatures are bred ×%.1f as tough and hit ×%.1f as hard as the last mine's." % [hp, damage]).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.gap(page, 10)
	var all: Array = DeepBestiary.in_mine(key).filter(func(k: Variant) -> bool: return DeepBestiary.role(str(k)) != "escort")
	var keys: Array = []
	if endless:
		keys = all.slice(0, 6)
	else:
		keys = all.filter(func(k: Variant) -> bool: return not DeepBestiary.role(str(k)) in ["warden", "boss", "unmade"]).slice(0, 4)
		keys.append_array(all.filter(func(k: Variant) -> bool: return DeepBestiary.role(str(k)) == "boss"))
	var row := DeepUi.hbox(page, 5)
	row.name = "Creatures"
	var met: Array = view.get("met", [])
	var tile_w: float = 74.0
	for creature in keys:
		var creature_key: String = str(creature)
		var role: String = DeepBestiary.role(creature_key)
		var leader: bool = role in ["warden", "boss", "unmade"]
		var known: bool = met.has(creature_key)
		var def: Dictionary = DeepContent.creature(creature_key)
		var tile := PanelContainer.new()
		## A leaning slate tile; a boss's in coral.
		var style := DeepUi.lean(DeepUi.flat(DeepUi.SLATE.lerp(DeepUi.BAD, 0.16) if leader else DeepUi.SLATE, Color(0, 0, 0, 0), 4, 0))
		style.content_margin_top = 3
		style.content_margin_bottom = 4
		tile.add_theme_stylebox_override("panel", style)
		tile.custom_minimum_size = Vector2(tile_w, 84)
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		var called: String = {"warden": "A Warden", "boss": "Its final boss", "unmade": "The Rift's own"}.get(role, "")
		tile.tooltip_text = (str(def.get("name", creature_key)) if known else "Not met yet") + ("\n" + called if not called.is_empty() else "")
		row.add_child(tile)
		var stack := DeepUi.vbox(tile, 0)
		stack.alignment = BoxContainer.ALIGNMENT_END
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shot := TextureRect.new()
		var path: String = PORTRAITS + creature_key.to_lower() + ".png"
		shot.texture = load(path) if ResourceLoader.exists(path) else null
		shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		shot.custom_minimum_size = Vector2(50, 50)
		shot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		shot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not known:
			shot.self_modulate = UNSEEN
		stack.add_child(shot)
		var tint: Color = DeepUi.BAD.lightened(0.3) if leader else (DeepUi.PAPER if known else DeepUi.MUTED)
		if known:
			var said := DeepUi.fit_label(stack, str(def.get("name", creature_key)), 12, tint, tile_w - 4.0)
			said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			DeepUi.label(stack, "???", 12, tint, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
