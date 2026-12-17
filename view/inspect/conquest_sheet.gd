## The screen a mine's final boss leaves behind (Inspector.conquest): the run's planned route as a
## map, and the mine chosen beside it (December 3, 2026, review page 5r5HJwDJ823ZDSTSzme9JP round 4,
## docs/RUN_SHAPE.md "The planned route"). The whole route is drawn when the run starts
## (DeepDescent.route_map): the Quarry, two mine II, three mine III (the middle one reached from
## either mine II, each side one only through its own), and the Rift at the foot.
##
## Down the left, the map: a plate a mine, joined by rails. A plate is cleared (solid gold, a
## check, its boss in color), your pick (its own color in a gold frame), on offer, kept open by
## the pick (teal), given up by it (grey, a lock), passed by (grey, stamped) or still to come
## (faded). The places past the choice in hand stand back, so the eye goes to what is chosen now.
## On the right, the title (only CONQUERED is cut), one quiet line of what the kill opened, and
## the mine chosen: its words, its numbers once, the gems found there, its creatures with
## the boss last. A mine further down the route, pointed at, is read there instead.
##
## A gem on the page is in one of three states for the player looking (R2, December 7, 2026):
## in their vault (drawn whole), found before but not kept now (dim, still named and read on
## hover), or Unknown (its cut in shadow, rim-lit in its color, its name and words hidden until
## one is appraised). A gem an open commission wants wears the gold flag and its sum, and the
## plate of the mine whose gem it is says so.
##
## `view` is drawn from the run and the lapidary's profile (`view_of`); `pick` is the mine the
## page reads and the dig button names, `read` a mine pointed at to look at ("" for none).

const StoneCard = preload("res://view/gems/stone_card.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const Shards = preload("res://view/run/parts/shards.gd")

const NUMERALS: Array = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const COUNT_WORDS: Array = ["no", "one", "two", "three", "four", "five", "six"]
const PORTRAITS: String = "res://view/creatures/portraits/"
## A creature not met yet, as the bestiary draws one: its shape and nothing else.
const UNSEEN := Color(0.02, 0.03, 0.07, 0.95)
## A gem never found, the same way: its cut solid ink, lit round its edge in its own color.
const SHADOW_SHADER: String = """shader_type canvas_item;
uniform vec4 rim : source_color = vec4(1.0);
uniform vec4 body : source_color = vec4(0.02, 0.03, 0.07, 1.0);
uniform float reach = 3.0;
void fragment() {
	float inside = step(0.35, texture(TEXTURE, UV).a);
	vec2 px = TEXTURE_PIXEL_SIZE * reach;
	float near = 0.0;
	for (int i = 0; i < 12; i++) {
		float t = float(i) * 0.5235988;
		near = max(near, step(0.35, texture(TEXTURE, UV + vec2(cos(t), sin(t)) * px).a));
	}
	COLOR = mix(vec4(rim.rgb, near * rim.a), body, inside);
}
"""
## How an unfound gem's line reads, its hover card's last words, its tile's name.
const UNKNOWN_WORD: String = "Unknown"
static var _shadow_shader: Shader = null
const FLAVOR := Color("c3cadb")
## A cleared mine's plate: the gold of a conquered thing.
const CLEARED_FILL := Color("6b5520")
const CLEARED_HI := Color("ffd76a")
## Kept open by the pick: the route's teal.
const KEPT := Color("4fd6c0")
## Given up, passed by: the grey of a way not taken.
const GONE_FILL := Color("1a1f2c")
const GONE_TEXT := Color("7d859c")
## How far the places past the choice in hand stand back (owner, December 3, 2026: "a little
## more greyed out or transparent, so it is more clear that they are not what you are selecting").
const FUTURE_FADE: float = 0.55
## Each middle mine said in a few words, on its plate.
const TAGS: Dictionary = {"SEEPS": "Flooded · drags your dice down", "GLASS_VEINS": "Crystal · punishes straights",
	"WARRENS": "Fungus · healing is scarce", "FURNACE": "Burning · hits through block", "GEODE": "Gold-lined · steals pyrite"}
## What each middle mine's gems are known for, on the line over them (the gem map, owner,
## December 7, 2026), so a player learns where to go for a strategy.
const KNOWN_FOR: Dictionary = {"SEEPS": "Low dice and wearing down", "GLASS_VEINS": "Straights and Resonance",
	"WARRENS": "Poison and growth", "FURNACE": "Block that hits back and big dice", "GEODE": "Pyrite, gambles and one huge hit"}
## The order a mine's gems are laid out in, so its spread of colors reads at a glance.
const COLOR_ORDER: Array = ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE"]
const RARITY_ORDER: Array = ["COMMON", "UNCOMMON", "RARE", "LEGENDARY"]
## The desk: the map's area and the page's.
const MAP_SIZE := Vector2(760, 872)
const PAGE_WIDTH: float = 790.0
const PAGE_HEIGHT: float = 596.0
## How many gems the Rift's page shows of those this run has not found.
const RIFT_GEMS: int = 12

static var _stones: Dictionary = {}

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

static func tag_of(key: String) -> String:
	if DeepContent.is_endless(key):
		return "No bottom · every gem can turn up"
	return str(TAGS.get(key, str(DeepContent.mine(key).get("text", "")).get_slice(".", 0)))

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

static func door_words(view: Dictionary) -> String:
	## The Rift's door in a few words: how many of its keystones the party carries, or that it is
	## sealed and what it is short of. "" for a run without keystones.
	var slots: Array = view.get("keystones", [])
	if slots.is_empty():
		return ""
	if bool(view.get("sealed", false)):
		return "Sealed · short of %s" % missing_words(view)
	var held: int = 0
	for slot in slots:
		if str(slot.get("state", "")) == "taken":
			held += 1
	return "%d of %d keystones" % [held, slots.size()]

static func short_words(view: Dictionary) -> String:
	## "One keystone short", "Two keystones short": the sealed door on its own plate, where the
	## names would not fit (the page beside it says them).
	var short: int = view.get("missing", []).size()
	return "%s %s short" % [str(COUNT_WORDS[short]).capitalize() if short < COUNT_WORDS.size() else str(short), "keystone" if short == 1 else "keystones"]

static func missing_words(view: Dictionary) -> String:
	## "The Tide Keystone", "The Tide Keystone and The Root Keystone".
	var names: Array = []
	for key in view.get("missing", []):
		names.append(str(DeepContent.keystone(str(key)).get("name", "a keystone")))
	return DeepUi.series(names)

static func _door(parent: Control, view: Dictionary, at: Vector2, edge: float, gap: float) -> float:
	## The door's sockets in a row at `at`; returns how wide the row is.
	var x: float = 0.0
	var slots: Array = view.get("keystones", [])
	for place in range(slots.size()):
		var mark: TextureRect = Keystones.socket(null, slots[place], edge, place)
		_put(parent, mark, at + Vector2(x, 0), Vector2(edge, edge))
		x += edge + gap
	return maxf(0.0, x - gap)

static func opened_line(view: Dictionary) -> String:
	## What the kill opened, as one quiet line. A boss's fall brings no delver (docs/SHARDS.md: a
	## delver wakes from their whole stone, at home).
	var said: Array = []
	## Beside a sealed door the Rift is not said to be open: the profile's record of it (the
	## third boss's kill opens it there, `DeepProfile.grant_conquest`) is not this run's door.
	var sealed: bool = bool(view.get("sealed", false))
	for entry in view.get("unlocked", []):
		if entry.has("mine"):
			if sealed and DeepContent.is_endless(str(entry.mine)):
				continue
			said.append("%s is open" % DeepContent.mine_name(str(entry.mine)))
		elif entry.has("tier"):
			said.append("Hazard %d is open" % int(entry.tier))
	if int(view.get("purse", 0)) > 0:
		said.append("+%d gold waits at home" % int(view.purse))
	return " · ".join(said)

# --- what the sheet reads ------------------------------------------------------------------------

static func view_of(run: Dictionary, profile: Dictionary, item: Dictionary = {}, me_id: String = "") -> Dictionary:
	## Everything the sheet draws, read off the run at its boss's hall and the lapidary's profile;
	## `item` is what the kill opened (descent_screen.conquered): {opened, unlocked, purse}.
	var mine_key: String = str(run.get("mine", ""))
	var tier: int = DeepDescent.hazard_tier(run)
	var depth: int = int(run.get("depth", 0))
	var offers: Array = DeepDescent.fork_offers(run)
	var been: Array = DeepDescent.visited_mines(run)
	var rift_next: bool = offers.size() == 1 and DeepContent.is_endless(str(offers[0]))
	## The map: the planned route, or for a run not drawn that way the mines it went through and
	## the ones on offer now, each joined to the next.
	var route: Dictionary = DeepDescent.route_map(run) if DeepDescent.on_route(run) else {}
	var tiers: Array = []
	var reach: Dictionary = {}
	if not route.is_empty():
		tiers = route.tiers.duplicate(true)
		reach = route.reach.duplicate(true)
	else:
		for key in been:
			tiers.append([str(key)])
		if not offers.is_empty() and not rift_next:
			tiers.append(offers.duplicate())
		for index in range(tiers.size() - 1):
			for key in tiers[index]:
				reach[str(key)] = tiers[index + 1].duplicate()
	## Passed by: after the last mine every middle mine not gone into (the Rift's Wardens are their
	## bosses); before it, every mine of the map not gone into and out of reach now.
	var passed: Array = DeepDescent.passed_by(run) if rift_next else []
	if not rift_next:
		for index in range(1, tiers.size()):
			for key in tiers[index]:
				if not been.has(str(key)) and not offers.has(str(key)) and index < been.size() + (1 if offers.is_empty() else 0):
					passed.append(str(key))
		## A mine III the mine II taken does not reach is passed by as soon as mine II is taken.
		if been.size() >= 2 and tiers.size() >= 3:
			for key in tiers[2]:
				if not been.has(str(key)) and not offers.has(str(key)) and not passed.has(str(key)):
					passed.append(str(key))
	## How each mine of the map would be met in its place: its length and its stones.
	var shapes: Dictionary = {}
	for index in range(1, tiers.size()):
		for key in tiers[index]:
			var behind: Array = []
			for at in range(index):
				behind.append({"mine": str(been[at]) if at < been.size() else str(tiers[at][0])})
			var shaped: Dictionary = DeepDescent.mine_of(_state_at(run, str(key), behind))
			var band: Dictionary = DeepForge.carat_band(shaped, 1)
			shapes[str(key)] = {"depth": int(shaped.get("depth", 0)), "cap": int(band.get("cap", 0)), "soft": int(band.get("soft", 0)),
				"wardens": shaped.get("warden_depths", []).duplicate(), "slot": index + 1}
	for key in offers:
		if DeepContent.is_endless(str(key)):
			var shaped: Dictionary = DeepDescent.mine_of(_state_at(run, str(key), been.map(func(k: Variant) -> Dictionary: return {"mine": str(k)})))
			var band: Dictionary = DeepForge.carat_band(shaped, 1)
			shapes[str(key)] = {"depth": 0, "cap": int(band.get("cap", 0)), "soft": int(band.get("soft", 0)), "wardens": [], "slot": DeepDescent.run_mines() + 1}
	## Each place's cap as this run meets it, lifted by its Hazard tier the way the mine's own is
	## (a day's dig pays its tier in gold instead), so "up from" compares like with like.
	var caps: Dictionary = {}
	var lifted_by: int = tier if run.get("daily", {}).is_empty() else 0
	for slot in range(1, DeepDescent.run_mines() + 2):
		var tuning: Dictionary = DeepDescent.slot_tuning(slot)
		var cap: int = int(tuning.get("carat", {}).get("cap", 0))
		caps[slot] = mini(cap + DeepForge.hazard_carats(tuning, lifted_by), DeepStone.carat_max()) if cap > 0 else 0
	var met: Array = []
	var looked: Array = []
	for row in tiers:
		looked.append_array(row)
	looked.append_array(offers)
	for key in looked:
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
	var warden_keys: Array = []
	var unseen: Array = []
	if rift_next:
		for key in passed:
			var boss_key: String = str(DeepContent.mine(str(key)).get("boss", ""))
			if not boss_key.is_empty():
				warden_keys.append(boss_key)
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
		"won": DeepDescent.run_won(run), "been": been, "passed": passed, "offers": offers, "read": "",
		"pick": mine_pick if not mine_pick.is_empty() else (str(offers[0]) if not offers.is_empty() else ""),
		"tiers": tiers, "reach": reach, "shapes": shapes, "caps": caps, "met": met, "picks": picks,
		"wardens": wardens, "warden_keys": warden_keys, "unseen": unseen,
		## The Rift's door (docs/RUN_SHAPE.md "Keystones and laws"): its sockets, what it is short
		## of, and whether the won run ends here because of it.
		"keystones": DeepDescent.keystone_slots(run), "missing": DeepDescent.keystones_missing(run),
		"sealed": DeepDescent.keystones_on(run) and DeepDescent.run_won(run) and offers.is_empty() and not DeepDescent.rift_open(run),
		"known_gems": not profile.is_empty(), "kept": profile.get("vault", {}).keys(), "seen": profile.get("seen", []).duplicate(), "wanted": _wanted(profile),
		## This player's sleepers whose pieces lie in a hall on the map (docs/SHARDS.md): their pips.
		"shards": Shards.wanted_view(run, profile)}

static func _wanted(profile: Dictionary) -> Dictionary:
	## The open commissions as {skill: what bringing one home pays} (QX_FORK, December 7, 2026).
	var out: Dictionary = {}
	for commission in DeepEconomy.open_commissions(profile):
		var skill: String = str(commission.get("skill", ""))
		out[skill] = maxi(int(out.get(skill, 0)), DeepEconomy.payout(commission))
	return out

static func gem_state(view: Dictionary, skill: String) -> String:
	## "kept" (in the looker's vault), "found" (appraised once, not kept now) or "unknown".
	if not bool(view.get("known_gems", false)) or view.get("kept", []).has(skill):
		return "kept"
	return "found" if view.get("seen", []).has(skill) else "unknown"

static func wanted_in(view: Dictionary, key: String) -> int:
	## How many open commissions want a gem whose batch is this mine's.
	var owners: Dictionary = DeepForge.batch_owners()
	var count: int = 0
	for skill in view.get("wanted", {}):
		if str(owners.get(str(skill), "")) == key:
			count += 1
	return count

static func _state_at(run: Dictionary, mine_key: String, done: Array) -> Dictionary:
	## The run as it would stand in `mine_key` with `done` behind it: enough of it for the rules
	## to shape the mine and draw its fork (DeepDescent.mine_of, fork_offers).
	var state: Dictionary = {"shape": str(run.get("shape", "branch")), "seed": run.get("seed", 0), "mine": mine_key, "mines_done": done}
	for field in ["slot_from", "hazard", "hazard_mods", "daily"]:
		if run.has(field):
			state[field] = run[field]
	return state

static func state_of(view: Dictionary, key: String) -> String:
	## How a mine stands on the map: here (beaten just now), cleared, pick, offer, open (kept open
	## by the pick), shut (given up by it), passed, next (the Rift, on offer) or future.
	var been: Array = view.get("been", [])
	var offers: Array = view.get("offers", [])
	if key == str(view.get("mine", "")):
		return "here"
	if been.has(key):
		return "cleared"
	if offers.has(key):
		if DeepContent.is_endless(key):
			return "next"
		return "pick" if key == str(view.get("pick", "")) else "offer"
	if view.get("passed", []).has(key):
		return "passed"
	if DeepContent.is_endless(key):
		return "future"
	## A mine one place past the fork in hand: kept open or given up by the mine picked.
	var tiers: Array = view.get("tiers", [])
	var at: int = -1
	for index in range(tiers.size()):
		if tiers[index].has(key):
			at = index
	if at == been.size() + 1 and not offers.is_empty():
		return "open" if view.get("reach", {}).get(str(view.get("pick", "")), []).has(key) else "shut"
	return "future"

static func future(view: Dictionary, key: String) -> bool:
	## A place past the choice in hand: it stands back.
	return state_of(view, key) in ["open", "shut", "future"]

static func cleared_boss(view: Dictionary, key: String) -> bool:
	return state_of(view, key) in ["here", "cleared"]

static func reach_words(view: Dictionary, key: String) -> String:
	## How a mine III is reached: "only through the Seeps", "through either mine".
	var from: Array = []
	for parent in view.get("reach", {}).keys():
		if view.reach[parent].has(key):
			from.append(str(parent))
	if from.size() > 1:
		return "Through either mine"
	if from.size() == 1:
		return "Only through %s" % short_name(str(from[0]))
	return ""

# --- the map -------------------------------------------------------------------------------------

static func map(stage: Control, view: Dictionary, picked: Callable = Callable(), read: Callable = Callable()) -> Control:
	## The route drawn into `stage`: rails underneath, a plate a mine. `picked` is called with a
	## mine on offer when its plate is pressed; `read` with a mine pointed at to look at (or "").
	var phone: bool = DeepUi.phone
	for child in stage.get_children():
		if child.name == "Route":
			stage.remove_child(child)
			child.queue_free()
	var area: Vector2 = stage.custom_minimum_size if stage.custom_minimum_size != Vector2.ZERO else stage.size
	var holder := Control.new()
	holder.name = "Route"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = area
	holder.size = area
	stage.add_child(holder)
	var rails := _Rails.new()
	rails.name = "Rails"
	rails.size = area
	holder.add_child(rails)
	var tiers: Array = view.get("tiers", []).duplicate(true)
	var rift: String = DeepDescent.endless_mine()
	## Rows down the map: the mines' places, then the Rift. Their heights share what the map has.
	var rows: Array = []
	for row in tiers:
		rows.append(row)
	if not rift.is_empty():
		rows.append([rift])
	var heights: Array = []
	for index in range(rows.size()):
		var count: int = rows[index].size()
		var endless: bool = DeepContent.is_endless(str(rows[index][0]))
		if phone:
			heights.append(DeepUi.pt(34) if index == 0 else (DeepUi.pt(44) if endless else DeepUi.pt(54)))
		else:
			heights.append(88.0 if index == 0 else (120.0 if endless else (176.0 if count <= 2 else 216.0)))
	var used: float = 0.0
	for h in heights:
		used += float(h)
	var gap: float = maxf(DeepUi.pt(10) if phone else 28.0, (area.y - used) / maxf(1.0, float(rows.size() - 1)))
	var y: float = 0.0
	var spots: Dictionary = {}
	for index in range(rows.size()):
		var row: Array = rows[index]
		var h: float = float(heights[index])
		var count: int = row.size()
		var space: float = DeepUi.pt(8) if phone else 16.0
		var w: float
		if index == 0:
			w = area.x * 0.5
		elif DeepContent.is_endless(str(row[0])):
			w = area.x * (0.66 if phone else 0.82)
		else:
			w = (area.x - space * float(count - 1)) / float(count)
		var total: float = w * float(count) + space * float(count - 1)
		var x: float = (area.x - total) * 0.5
		for key in row:
			var rect := Rect2(Vector2(x, y), Vector2(w, h))
			spots[str(key)] = rect
			var plate: Control = _plate(view, str(key), index, rect, picked, read)
			holder.add_child(plate)
			x += w + space
		y += h + gap
	## The rails: each mine to the ones it reaches, each mine of the last place to the Rift.
	var lines: Array = []
	var reach: Dictionary = view.get("reach", {})
	for index in range(tiers.size()):
		for key in tiers[index]:
			var next: Array = reach.get(str(key), []) if index < tiers.size() - 1 else ([rift] if not rift.is_empty() else [])
			for to in next:
				if spots.has(str(key)) and spots.has(str(to)):
					lines.append({"from": spots[str(key)], "to": spots[str(to)], "look": _rail_look(view, str(key), str(to))})
	rails.lines = lines
	rails.queue_redraw()
	return holder

static func _rail_look(view: Dictionary, from: String, to: String) -> String:
	## gold: the way the run went; teal: the pick to what it keeps open; violet: on into the Rift;
	## dashed: a way still open but not taken; faint: a way closed.
	var a: String = state_of(view, from)
	var b: String = state_of(view, to)
	var done: Array = ["here", "cleared"]
	if done.has(a) and (done.has(b) or b == "pick"):
		return "gold"
	if done.has(a) and b == "next":
		return "violet"
	if done.has(a) and b == "offer":
		return "dashed"
	if a == "pick" and b == "open":
		return "teal"
	if a == "pick" and b == "future" and DeepContent.is_endless(to):
		return "violet_faint"
	if a in ["passed", "shut"] or b in ["passed", "shut"]:
		return "faint"
	if a == "offer":
		return "dashed"
	if a == "open" and DeepContent.is_endless(to):
		return "violet_faint"
	return "faint"

static func _plate(view: Dictionary, key: String, row: int, rect: Rect2, picked: Callable, read: Callable) -> Control:
	## One mine's plate on the map, laid out by hand inside its rectangle.
	var phone: bool = DeepUi.phone
	var state: String = state_of(view, key)
	var endless: bool = DeepContent.is_endless(key)
	var tone: Color = tone_of(key)
	var plate := Panel.new()
	plate.name = "Mine_" + key
	plate.position = rect.position
	plate.size = rect.size
	plate.custom_minimum_size = rect.size
	plate.clip_contents = false
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	var fill: Color
	var line := Color(0, 0, 0, 0)
	var line_width: float = 0.0
	var shade: Color = DeepUi.INK_DEEP
	match state:
		"here", "cleared":
			fill = CLEARED_FILL
			line = CLEARED_HI
			line_width = DeepUi.pt(1.5) if phone else 3.0
			shade = DeepUi.GOLD_SHADOW
		"pick":
			fill = DeepUi.SLATE.lerp(tone, 0.45)
			line = DeepUi.ACCENT_HI
			line_width = DeepUi.pt(1.5) if phone else 3.0
			shade = tone.darkened(0.7)
		"offer":
			fill = DeepUi.SLATE_LOW.lerp(tone, 0.28)
			line = tone.darkened(0.1)
			line_width = DeepUi.pt(1) if phone else 2.0
			shade = tone.darkened(0.75)
		"open":
			fill = DeepUi.SLATE_LOW.lerp(tone, 0.3)
			line = KEPT
			line_width = DeepUi.pt(1.5) if phone else 3.0
			shade = KEPT.darkened(0.7)
		"next":
			fill = Color("2f2766").lerp(tone, 0.3)
			line = tone.lightened(0.35)
			line_width = DeepUi.pt(1.5) if phone else 3.0
			shade = tone.darkened(0.6)
		"future":
			fill = Color("221c48") if endless else DeepUi.SLATE_LOW.lerp(tone, 0.16)
			line = tone.darkened(0.2)
			line_width = DeepUi.pt(1) if phone else 2.0
		_:
			fill = GONE_FILL
			line = Color("2c3245")
			line_width = DeepUi.pt(1) if phone else 2.0
	var style := DeepUi.poster_box(fill, shade, DeepUi.pt(3) if phone else 7.0, DeepUi.pt(5) if phone else 10.0, 0.0)
	style.dots = true
	style.dot_alpha = 0.35
	style.line = line
	style.line_width = line_width
	plate.add_theme_stylebox_override("panel", style)
	## Past the choice in hand, a plate stands back: greyed and darkened, never see-through.
	if state in ["shut", "future", "passed"]:
		plate.modulate = Color(FUTURE_FADE, FUTURE_FADE + 0.02, FUTURE_FADE + 0.06)
	elif state == "open":
		plate.modulate = Color(0.78, 0.82, 0.84)
	if phone:
		_plate_phone(plate, view, key, row, state)
	else:
		_plate_desk(plate, view, key, row, state)
	if not endless and row >= 1 and not state in ["passed", "shut", "here", "cleared"]:
		_commission_tab(plate, view, key, row)
	## What a press does: a mine on offer is picked; any other mine is read on the page.
	var pickable: bool = state in ["pick", "offer"]
	## The Rift reads only once it is on offer: before, there is nothing of it to show yet.
	var readable: bool = state in ["open", "shut", "future", "passed"] and not endless
	if pickable or readable:
		plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	plate.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if pickable and picked.is_valid() and state != "pick":
				DeepAudio.play("ui_confirm", {"volume": 0.7})
				picked.call(key)
			elif readable and read.is_valid() and not pickable:
				## A tap reads it; a second tap puts the pick back.
				read.call("" if str(view.get("read", "")) == key else key))
	if readable and not pickable and not phone:
		plate.mouse_entered.connect(func() -> void:
			if read.is_valid():
				read.call(key))
		plate.mouse_exited.connect(func() -> void:
			if read.is_valid() and str(view.get("read", "")) == key:
				read.call(""))
	plate.tooltip_text = ""
	return plate

static func _put(parent: Control, child: Control, at: Vector2, size: Vector2 = Vector2.ZERO) -> Control:
	parent.add_child(child)
	child.position = at
	if size != Vector2.ZERO:
		child.size = size
		child.custom_minimum_size = size
	return child

static func _text(parent: Control, text: String, size: int, color: Color, at: Vector2, width: float, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = DeepUi.phone_words(text) if DeepUi.phone else text
	DeepUi.set_text_size(l, size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", DeepUi.bold_font())
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.position = at
	l.size = Vector2(width, 0)
	l.custom_minimum_size.x = width
	return l

static func _caps_text(parent: Control, text: String, size: int, color: Color, at: Vector2, width: float) -> Label:
	var l := _text(parent, text.to_upper(), size, color, at, width)
	l.add_theme_font_override("font", DeepUi.caps_font())
	return l

static func _name_text(parent: Control, text: String, size: int, color: Color, shade: Color, at: Vector2, width: float) -> Label:
	## A mine's name in the display face, leaning over a hard shadow, stepped down to fit `width`.
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", DeepUi.display_font())
	l.add_theme_color_override("font_color", color)
	var px: int = size
	var face: Font = DeepUi.display_font()
	var scale: float = DeepUi.PT if DeepUi.phone else 1.0
	while px > 10 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * scale)).x > width:
		px -= 1
	l.add_theme_font_size_override("font_size", int(px * scale))
	DeepUi.name_look(l, px, shade)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.position = at
	l.size = Vector2(width, 0)
	return l

static func _boss_art(parent: Control, view: Dictionary, key: String, edge: float, at: Vector2, state: String) -> void:
	## The mine's boss at the plate's corner, the pill naming it directly under the picture: in
	## color once beaten (DEFEATED), its shadow while it waits (BOSS).
	var boss_key: String = str(DeepContent.mine(key).get("boss", ""))
	if DeepContent.is_endless(key):
		return
	var shot := TextureRect.new()
	var path: String = PORTRAITS + boss_key.to_lower() + ".png"
	shot.texture = load(path) if ResourceLoader.exists(path) else null
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var beaten: bool = cleared_boss(view, key)
	var known: bool = beaten or view.get("met", []).has(boss_key)
	if not known:
		shot.self_modulate = UNSEEN
	_put(parent, shot, at, Vector2(edge, edge))
	var tag := PanelContainer.new()
	var fill: Color = DeepUi.GOLD_HI if beaten else DeepUi.BAD
	var style := DeepUi.flat(fill, Color(0, 0, 0, 0), 0, 0)
	style.content_margin_left = DeepUi.pt(3) if DeepUi.phone else 6
	style.content_margin_right = DeepUi.pt(3) if DeepUi.phone else 6
	tag.add_theme_stylebox_override("panel", DeepUi.lean(style, DeepUi.LEAN_STRIP))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.name = "BossTag"
	var said := DeepUi.label(tag, "DEFEATED" if beaten else "BOSS", 11 if DeepUi.phone else 12, DeepUi.INK, HORIZONTAL_ALIGNMENT_CENTER)
	said.add_theme_font_override("font", DeepUi.bold_font())
	parent.add_child(tag)
	## Centred under the picture, whatever the pill's width (it settles once its words are measured).
	var lift: float = DeepUi.pt(4) if DeepUi.phone else 6.0
	var place := func() -> void:
		tag.position = Vector2(at.x + (edge - tag.size.x) * 0.5, at.y + edge - lift)
	tag.resized.connect(place)
	tag.reset_size()
	place.call()

static func _strip(parent: Control, text: String, glyph: String, fill: Color, ink: Color, rect: Rect2) -> void:
	## The band along a plate's foot that says what the pick does to it.
	var band := PanelContainer.new()
	var style := DeepUi.flat(fill, Color(0, 0, 0, 0), 0, 0)
	band.add_theme_stylebox_override("panel", DeepUi.lean(style, 0.25))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.name = "Strip"
	var row := DeepUi.hbox(band, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not glyph.is_empty():
		DeepUi.icon(row, glyph, DeepUi.glyph_px(12) if DeepUi.phone else 14.0, ink).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(row, text.to_upper(), 11 if DeepUi.phone else 13, ink)
	said.add_theme_font_override("font", DeepUi.caps_font())
	_put(parent, band, rect.position, rect.size)

static func _stamp(parent: Control, at: Vector2, width: float) -> void:
	## PASSED BY, stamped across a plate where it covers neither name nor tag line.
	var stamp := PanelContainer.new()
	var style := DeepUi.flat(DeepUi.INK, Color("6a7396"), 0, 0, 2)
	stamp.add_theme_stylebox_override("panel", style)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.name = "PassedBy"
	var said := DeepUi.label(stamp, "PASSED BY", 11 if DeepUi.phone else 14, Color("c3cbe0"), HORIZONTAL_ALIGNMENT_CENTER)
	said.add_theme_font_override("font", DeepUi.caps_font())
	var size := Vector2(width, DeepUi.pt(18) if DeepUi.phone else 30.0)
	## Tilted about its middle: turned about its corner, its far end rose 9 pixels into the tag
	## line over it ("Gold-lined · steals pyrite", the UI audit, December 9, 2026).
	stamp.pivot_offset = size * 0.5
	stamp.rotation = deg_to_rad(-3.0)
	_put(parent, stamp, at, size)

static func _seats(parent: Control, view: Dictionary, key: String, at: Vector2) -> float:
	## The party's picks on a plate: a dot in each seat's color. Returns the width used.
	var x: float = 0.0
	for pick in view.get("picks", {}).get(key, []):
		var seat := _Seat.new()
		seat.tone = _seat_tone(int(pick.get("seat", 0)))
		seat.tooltip_text = "%s chose %s" % ["You" if bool(pick.get("me", false)) else str(pick.get("name", "")), DeepContent.mine_name(key)]
		seat.mouse_filter = Control.MOUSE_FILTER_PASS
		var edge: float = DeepUi.pt(10) if DeepUi.phone else 16.0
		_put(parent, seat, at + Vector2(x, 0), Vector2(edge, edge))
		x += edge + 4.0
	return x

static func _plate_desk(plate: Control, view: Dictionary, key: String, row: int, state: String) -> void:
	var size: Vector2 = plate.size
	var tone: Color = tone_of(key)
	var endless: bool = DeepContent.is_endless(key)
	var ink: Color = DeepUi.PAPER if state != "passed" and state != "shut" else GONE_TEXT
	var name_tone: Color = tone.lightened(0.55)
	if state in ["here", "cleared"]:
		name_tone = Color("fff1c8")
	elif state in ["passed", "shut"]:
		name_tone = GONE_TEXT
	if endless:
		## The Rift at the foot of every route: its mark, its name, its few words.
		var mark := _put(plate, _Infinity.new(), Vector2(28, size.y * 0.5 - 30), Vector2(96, 60)) as _Infinity
		mark.tone = Color("e4dcff") if state == "next" else tone.lightened(0.25)
		## The Rift's door (docs/RUN_SHAPE.md "Keystones and laws"): its sockets stand on this
		## plate, filled as each keystone is taken; sealed, it says what it is short of.
		var door: String = door_words(view)
		var sealed: bool = bool(view.get("sealed", false))
		var socket: float = 46.0
		var door_w: float = (float(view.get("keystones", []).size()) * (socket + 8.0) + 26.0) if not door.is_empty() else 0.0
		var words: String = "Open · next" if state == "next" else ("Sealed" if sealed else "Every route ends here")
		_caps_text(plate, words, 13, Color("ff9d8f") if sealed else tone.lightened(0.45), Vector2(150, 16), size.x - 170 - door_w)
		_name_text(plate, DeepContent.mine_name(key), 40, Color("f3f0ff"), tone.darkened(0.55), Vector2(150, 36), size.x - 170 - door_w)
		_text(plate, short_words(view) if sealed else tag_of(key), 15, DeepUi.PAPER, Vector2(150, size.y - 38), size.x - 170 - door_w)
		if not door.is_empty():
			var door_at := Vector2(size.x - door_w, size.y * 0.5 - socket * 0.5 - 8.0)
			_door(plate, view, door_at, socket, 8.0)
			var count := _caps_text(plate, door if not sealed else "sealed", 12, Color("ff9d8f") if sealed else Color("c9c4ff"), door_at + Vector2(0, socket + 4.0), door_w - 26.0)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var big: bool = row <= 1
	var art: float = 96.0 if big else 84.0
	if row == 0:
		art = 62.0
	var art_at := Vector2(size.x - art - 20.0, 6.0)
	_boss_art(plate, view, key, art, art_at, state)
	var text_w: float = size.x - art - 44.0
	var eyebrow: String = ""
	match state:
		"here":
			eyebrow = "Mine %s · cleared" % slot_numeral(row + 1) + (" · you are here" if row == 0 else "")
		"cleared":
			eyebrow = "Mine %s · cleared" % slot_numeral(row + 1)
		"pick":
			eyebrow = "Your pick"
		"offer":
			eyebrow = "Click to pick"
		_:
			eyebrow = reach_words(view, key) if row >= 2 else "Mine %s" % slot_numeral(row + 1)
	var top: float = 14.0
	if row >= 2:
		var reach_said := _caps_text(plate, eyebrow, 13, tone.lightened(0.35) if not state in ["passed", "shut"] else GONE_TEXT, Vector2(18, top), text_w + 6.0)
		reach_said.clip_text = false
		reach_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reach_said.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		if state in ["here", "cleared"]:
			reach_said.text = "MINE %s · CLEARED" % slot_numeral(row + 1)
			reach_said.add_theme_color_override("font_color", DeepUi.ACCENT_HI)
		_seats(plate, view, key, Vector2(18, top + 40))
		## A sleeper's pips under how it is reached, left of its boss.
		_shard_pips(plate, view, key, Vector2(18, art - 6.0), true, false, 15.0)
		_name_text(plate, DeepContent.mine_name(key), 30, name_tone, tone.darkened(0.6), Vector2(18, art + 26.0), size.x - 36.0)
		_text(plate, tag_of(key), 15, ink, Vector2(18, art + 64.0), size.x - 36.0, true)
		_plate_foot(plate, view, key, state, tone)
		return
	var eyebrow_tone: Color = DeepUi.ACCENT_HI if state in ["pick", "here", "cleared"] else (tone.lightened(0.35) if state != "passed" else GONE_TEXT)
	if state in ["here", "cleared"]:
		var check := DeepUi.icon(plate, "check", 16.0, CLEARED_HI)
		check.position = Vector2(20, top + 1)
		_caps_text(plate, eyebrow, 13, eyebrow_tone, Vector2(42, top), text_w - 22)
	else:
		var label := _caps_text(plate, eyebrow, 13, eyebrow_tone, Vector2(20, top), text_w)
		var wide: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_seats(plate, view, key, Vector2(minf(20.0 + wide + 10.0, text_w - 20.0), top + 1))
	if row == 0:
		_name_text(plate, DeepContent.mine_name(key), 34, name_tone, tone.darkened(0.6), Vector2(20, 36), text_w)
		return
	_name_text(plate, DeepContent.mine_name(key), 36, name_tone, tone.darkened(0.6), Vector2(20, 40), text_w)
	_text(plate, tag_of(key), 15, ink, Vector2(20, 92), text_w + 10.0, true)
	if state == "here":
		_caps_text(plate, "You are here", 13, CLEARED_HI, Vector2(20, size.y - 34), text_w)
	elif state in ["pick", "offer"] and view.get("reach", {}).has(key):
		var opens: Array = view.reach[key].map(func(k: Variant) -> String: return DeepContent.mine_name(str(k)).trim_prefix("The "))
		_text(plate, "Opens %s" % " · ".join(opens), 14, tone.lightened(0.4) if state == "pick" else muted_on(tone), Vector2(20, size.y - 38), text_w)
	if state == "passed":
		_stamp(plate, Vector2(20, size.y - 44), 170.0)
	## A sleeper's pips at the plate's foot right, under its boss (the mock shards_route_d).
	_shard_pips(plate, view, key, Vector2(size.x - 18.0, size.y - 42.0), true, true)

static func _commission_tab(plate: Control, view: Dictionary, key: String, row: int) -> void:
	## The gold tab on a mine's plate when an open commission wants one of its gems: "1 commission"
	## on the desk, the flag and the count on the phone, where the boss's picture leaves room.
	var count: int = wanted_in(view, key)
	if count <= 0:
		return
	var phone: bool = DeepUi.phone
	var tab := PanelContainer.new()
	tab.name = "CommissionTab"
	var style := DeepUi.poster_box(DeepUi.GOLD_HI, Color(0, 0, 0, 0), 0.0, DeepUi.pt(2) if phone else 4.0, 0.0)
	style.content_margin_left = DeepUi.pt(4) if phone else 8.0
	style.content_margin_right = DeepUi.pt(5) if phone else 10.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	tab.add_theme_stylebox_override("panel", style)
	tab.mouse_filter = Control.MOUSE_FILTER_PASS
	tab.tooltip_text = "%s for a gem found here" % ("A commission asks" if count == 1 else "%d commissions ask" % count)
	var line := DeepUi.hbox(tab, int(DeepUi.pt(2)) if phone else 5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.icon(line, "flag", DeepUi.glyph_px(11) if phone else 14.0, DeepUi.INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.label(line, str(count) if phone else DeepUi.plural(count, "commission"), 11 if phone else 13, DeepUi.INK)
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(tab)
	var size: Vector2 = tab.get_combined_minimum_size()
	tab.size = size
	if phone:
		## Beside the line of how it stands, short of the boss's picture.
		var art: float = 0.0 if row >= 2 else plate.size.y - (DeepUi.pt(12) if row == 1 else DeepUi.pt(22))
		tab.position = Vector2(plate.size.x - art - size.x - DeepUi.pt(6), DeepUi.pt(4))
	else:
		## Hung on the plate's top edge at its right, over the boss's corner.
		tab.position = Vector2(plate.size.x - size.x - 12.0, -size.y * 0.5)

static func _plate_foot(plate: Control, view: Dictionary, key: String, state: String, tone: Color) -> void:
	## A mine III's foot: what the pick does to it, or the fork's own words.
	var size: Vector2 = plate.size
	var band := Rect2(Vector2(14, size.y - 40), Vector2(size.x - 28, 28))
	match state:
		"open":
			_strip(plate, "Kept open", "check", KEPT.darkened(0.55), KEPT.lightened(0.3), band)
		"shut":
			_strip(plate, "Given up", "lock", Color("10131c"), GONE_TEXT, band)
		"pick":
			_strip(plate, "Your pick", "", DeepUi.ACCENT_HI, DeepUi.INK, band)
		"offer":
			_strip(plate, "Click to pick", "", DeepUi.SLATE_LOW, tone.lightened(0.45), band)
		"passed":
			## In the band the other feet stand in (`band`, 28 tall), a pixel either side.
			_stamp(plate, Vector2(34, size.y - 41), size.x - 68)
		"here":
			_strip(plate, "You are here", "", CLEARED_HI, DeepUi.INK, band)

static func muted_on(tone: Color) -> Color:
	return DeepUi.MUTED.lerp(tone, 0.25)

static func _plate_phone(plate: Control, view: Dictionary, key: String, row: int, state: String) -> void:
	## The phone's plate: a line saying how it stands, and its name; the boss small at the corner.
	var size: Vector2 = plate.size
	var tone: Color = tone_of(key)
	var endless: bool = DeepContent.is_endless(key)
	var pad: float = DeepUi.pt(7)
	var name_tone: Color = tone.lightened(0.55)
	if state in ["here", "cleared"]:
		name_tone = Color("fff1c8")
	elif state in ["passed", "shut"]:
		name_tone = GONE_TEXT
	var named: String = DeepContent.mine_name(key)
	if row >= 2 or endless:
		named = named.trim_prefix("The ")
	if endless:
		var mark := _put(plate, _Infinity.new(), Vector2(pad, size.y * 0.5 - DeepUi.pt(9)), Vector2(DeepUi.pt(30), DeepUi.pt(18))) as _Infinity
		mark.tone = Color("e4dcff") if state == "next" else tone.lightened(0.25)
		var slots: int = view.get("keystones", []).size()
		var sealed: bool = bool(view.get("sealed", false))
		var socket: float = DeepUi.pt(17)
		var door_w: float = float(slots) * (socket + DeepUi.pt(3)) + (DeepUi.pt(6) if slots > 0 else 0.0)
		_name_text(plate, "The Rift", 17, Color("f3f0ff"), tone.darkened(0.55), Vector2(pad + DeepUi.pt(36), DeepUi.pt(5)), size.x - DeepUi.pt(110) - door_w)
		_text(plate, "next" if state == "next" else ("sealed" if sealed else "no bottom"), 11, Color("ff9d8f") if sealed else DeepUi.PAPER, Vector2(size.x - DeepUi.pt(66), DeepUi.pt(9)), DeepUi.pt(60))
		if slots > 0:
			## The door's sockets (docs/RUN_SHAPE.md "Keystones and laws"), before the plate's last word.
			_door(plate, view, Vector2(size.x - DeepUi.pt(70) - door_w, size.y * 0.5 - socket * 0.5), socket, DeepUi.pt(3))
		return
	var art: float = (size.y - DeepUi.pt(12) if row == 1 else size.y - DeepUi.pt(22)) if row > 0 else size.y - DeepUi.pt(4)
	if row == 0:
		_boss_art_small(plate, view, key, art, Vector2(pad, DeepUi.pt(2)))
		_name_text(plate, named, 16, name_tone, tone.darkened(0.6), Vector2(pad + art + DeepUi.pt(4), DeepUi.pt(5)), size.x - art - pad * 2.0 - DeepUi.pt(30))
		_text(plate, "here" if state == "here" else "✓", 11, CLEARED_HI, Vector2(size.x - DeepUi.pt(34), DeepUi.pt(9)), DeepUi.pt(30))
		return
	## A mine III plate on the phone is too narrow for a picture beside its words, unless its boss
	## is beaten (the approved phone board).
	if row >= 2 and not state in ["here", "cleared"]:
		art = 0.0
	else:
		_boss_art_small(plate, view, key, art, Vector2(size.x - art - DeepUi.pt(4), DeepUi.pt(2)))
	var label: String
	var label_tone: Color = tone.lightened(0.4)
	var label_x: float = pad
	match state:
		"here", "cleared":
			label = "✓ here" if state == "here" else "✓ cleared"
			label_tone = CLEARED_HI
		"pick":
			label = "◆ picked"
			label_tone = DeepUi.ACCENT_HI
		"offer":
			label = "tap to pick"
		"open":
			label = "✓ " + _via(view, key)
			label_tone = KEPT.lightened(0.2)
		"shut":
			label = _via(view, key)
			label_tone = GONE_TEXT
			var lock := DeepUi.icon(plate, "lock", DeepUi.glyph_px(11), GONE_TEXT)
			lock.position = Vector2(pad, DeepUi.pt(5))
			label_x += DeepUi.pt(14)
		"passed":
			label = "passed by"
			label_tone = GONE_TEXT
		_:
			label = _via(view, key)
	var line := _text(plate, label, 11, label_tone, Vector2(label_x, DeepUi.pt(4)), size.x - art - label_x - DeepUi.pt(4), true)
	var said_w: float = minf(line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x, line.size.x)
	var after: float = label_x + said_w + DeepUi.pt(4)
	if state in ["pick", "offer"]:
		after += _seats(plate, view, key, Vector2(after, DeepUi.pt(6)))
	## A sleeper's pips after the line (the mock shards_route_p), held by a finger for what they say;
	## on a narrow plate they keep inside it, short of the boss, and the line gives way to them.
	var entry: Dictionary = view.get("shards", {}).get(key, {})
	if not entry.is_empty() and not endless:
		var pill: Control = Shards.plate_pips(plate, entry, key, Vector2.ZERO, false)
		var x: float = minf(after, size.x - art - pill.size.x - DeepUi.pt(1))
		pill.position = Vector2(x, DeepUi.pt(4) + DeepUi.pt(7) - pill.size.y * 0.5).round()
		if x < after:
			var keep: float = maxf(DeepUi.pt(20), x - label_x - DeepUi.pt(1))
			line.custom_minimum_size.x = keep
			line.size.x = keep
	_name_text(plate, named, 17 if row == 1 else 15, name_tone, tone.darkened(0.6), Vector2(pad, size.y * 0.42), size.x - pad * 2.0 - art * 0.4)

static func _shard_pips(plate: Control, view: Dictionary, key: String, at: Vector2, named: bool, right: bool = false, pip_px: float = -1.0) -> void:
	## The pips of this player's sleeper whose pieces lie in this hall (docs/SHARDS.md), if any.
	var entry: Dictionary = view.get("shards", {}).get(key, {})
	if entry.is_empty() or DeepContent.is_endless(key):
		return
	Shards.plate_pips(plate, entry, key, at, named, right, pip_px)

static func _via(view: Dictionary, key: String) -> String:
	## The phone's few words for how a mine III is reached: "via Seeps", "via either".
	var from: Array = []
	for parent in view.get("reach", {}).keys():
		if view.reach[parent].has(key):
			from.append(str(parent))
	if from.size() > 1:
		return "via either"
	if from.size() == 1:
		return "via %s" % DeepContent.mine_name(str(from[0])).trim_prefix("The ")
	return ""

static func _boss_art_small(parent: Control, view: Dictionary, key: String, edge: float, at: Vector2) -> void:
	var boss_key: String = str(DeepContent.mine(key).get("boss", ""))
	var shot := TextureRect.new()
	var path: String = PORTRAITS + boss_key.to_lower() + ".png"
	shot.texture = load(path) if ResourceLoader.exists(path) else null
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not (cleared_boss(view, key) or view.get("met", []).has(boss_key)):
		shot.self_modulate = UNSEEN
	_put(parent, shot, at, Vector2(edge, edge))

static func _seat_tone(seat: int) -> Color:
	var seats: Array = load("res://view/run/shaft_map.gd").SEATS
	return seats[posmod(seat, seats.size())]

class _Seat extends Control:
	## A seat of the party that chose this mine: a dot of the seat's color.
	var tone: Color = Color.WHITE
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color("0b0e14"))
		draw_circle(c, r - 2.0, tone)

class _Infinity extends Control:
	## The Rift's mark, drawn: two loops.
	var tone: Color = Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var points := PackedVector2Array()
		var w: float = size.x * 0.46
		var h: float = size.y * 0.42
		for step in range(65):
			var t: float = TAU * float(step) / 64.0
			var d: float = 1.0 + sin(t) * sin(t)
			points.append(size * 0.5 + Vector2(w * cos(t) / d, h * 2.0 * sin(t) * cos(t) / d))
		draw_polyline(points, tone, maxf(3.0, size.y * 0.16), true)

class _Rails extends Control:
	## The map's rails: a curve from the foot of each plate to the head of each it reaches.
	var lines: Array = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var phone: bool = DeepUi.phone
		for entry in lines:
			var a: Rect2 = entry.from
			var b: Rect2 = entry.to
			var start := Vector2(a.get_center().x, a.end.y - 4.0)
			var finish := Vector2(b.get_center().x, b.position.y + 4.0)
			var bend: float = (finish.y - start.y) * 0.55
			var points := PackedVector2Array()
			for step in range(33):
				var t: float = float(step) / 32.0
				var u: float = 1.0 - t
				points.append(start * u * u * u + (start + Vector2(0, bend)) * 3.0 * u * u * t + (finish - Vector2(0, bend)) * 3.0 * u * t * t + finish * t * t * t)
			var look: String = str(entry.look)
			var width: float = (DeepUi.pt(3.5) if phone else 8.0)
			match look:
				"gold":
					_track(points, DeepUi.GOLD_HI, DeepUi.GOLD_SHADOW, width)
				"teal":
					_track(points, KEPT, KEPT.darkened(0.6), width)
				"violet":
					_track(points, Color("b3a8ff"), Color("3a2f8a"), width)
				"violet_faint":
					_dashed(points, Color("8b7dff", 0.55), width * 0.55, 10.0, 8.0)
				"dashed":
					_dashed(points, Color("aab4d0", 0.6), width * 0.6, 12.0, 9.0)
				_:
					_dashed(points, Color("5a6480", 0.45), width * 0.4, 4.0, 8.0)
	func _track(points: PackedVector2Array, tone: Color, dark: Color, width: float) -> void:
		## A rail: a dark bed, the bright line in it, and ties across it.
		draw_polyline(points, dark, width + 4.0, true)
		draw_polyline(points, tone, width * 0.55, true)
		var walked: float = 0.0
		for index in range(1, points.size()):
			var seg: Vector2 = points[index] - points[index - 1]
			walked += seg.length()
			if walked >= width * 2.0:
				walked = 0.0
				var across: Vector2 = seg.normalized().orthogonal() * (width * 0.75)
				draw_line(points[index] - across, points[index] + across, tone.darkened(0.25), maxf(1.5, width * 0.22), true)
	func _dashed(points: PackedVector2Array, tone: Color, width: float, on: float, off: float) -> void:
		var drawing: bool = true
		var left: float = on
		for index in range(1, points.size()):
			var from: Vector2 = points[index - 1]
			var to: Vector2 = points[index]
			var seg: float = from.distance_to(to)
			var done: float = 0.0
			while done < seg:
				var step: float = minf(left, seg - done)
				var a: Vector2 = from.lerp(to, done / seg)
				var b: Vector2 = from.lerp(to, (done + step) / seg)
				if drawing:
					draw_line(a, b, tone, width, true)
				done += step
				left -= step
				if left <= 0.0:
					drawing = not drawing
					left = on if drawing else off

static func passed_line(view: Dictionary) -> String:
	## What the pick in hand passes by: the other mine on offer and what only it reaches. Their
	## gems will not turn up this run (the Rift has them all).
	if bool(view.get("won", false)):
		## The map stamps them; the page names their bosses as the Rift's Wardens.
		return ""
	var pick: String = str(view.get("pick", ""))
	var gone: Array = view.get("passed", []).duplicate()
	for key in view.get("offers", []):
		if str(key) != pick and not gone.has(str(key)):
			gone.append(str(key))
	var tiers: Array = view.get("tiers", [])
	var been: Array = view.get("been", [])
	if tiers.size() > been.size() + 1:
		for key in tiers[been.size() + 1]:
			if not view.get("reach", {}).get(pick, []).has(str(key)) and not gone.has(str(key)):
				gone.append(str(key))
	if gone.is_empty():
		return ""
	return "Passed by this run: %s" % ", ".join(gone.map(func(k: Variant) -> String: return short_name(str(k))))

# --- the title -----------------------------------------------------------------------------------

static func title(parent: Control, view: Dictionary, size: int) -> Control:
	## "THE QUARRY CONQUERED": the mine's name plain, CONQUERED cut (the logo's slice).
	var row := DeepUi.hbox(parent, int(size * 0.28))
	row.name = "Title"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plain := Label.new()
	plain.text = DeepContent.mine_name(str(view.get("mine", ""))).to_upper()
	plain.add_theme_font_override("font", DeepUi.display_font())
	plain.add_theme_font_size_override("font_size", size)
	plain.material = DeepUi.gold_material(DeepUi.display_font().get_height(size))
	plain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(plain)
	DeepUi.cut_title(row, "CONQUERED", size)
	return row

# --- the page: the mine chosen, or the one pointed at --------------------------------------------

static func _sealed(page: VBoxContainer, view: Dictionary) -> void:
	## The Rift's door one keystone short or more (KS): its sockets, what it is short of, and
	## that the won run ends here. Going home is the only way on.
	var phone: bool = DeepUi.phone
	var tone: Color = tone_of(DeepDescent.endless_mine())
	page.add_theme_constant_override("separation", int(DeepUi.pt(4)) if phone else 10)
	if not phone:
		DeepUi.heading(page, "Below you · the Rift's door", 13, tone.lightened(0.4))
	var named := DeepUi.facet_name(page, "The Rift is sealed", 22 if phone else 50, Color("f3f0ff"), tone.darkened(0.55))
	named.name = "Sealed"
	named.uppercase = false
	var row := DeepUi.hbox(page, int(DeepUi.pt(10)) if phone else 22)
	row.name = "Door"
	var door_slots: Array = view.get("keystones", [])
	for place in range(door_slots.size()):
		var slot: Dictionary = door_slots[place]
		var column := DeepUi.vbox(row, int(DeepUi.pt(1)) if phone else 4)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var mark: TextureRect = Keystones.socket(column, slot, DeepUi.pt(40) if phone else 92.0, place)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var state: String = str(slot.get("state", ""))
		var said: String = str(slot.get("name", "")).trim_prefix("The ")
		var word: String = "taken" if state == "taken" else ("left in the rock" if state == "left" else "not found")
		DeepUi.label(column, said, 11 if phone else 15, DeepUi.PAPER if state == "taken" else Color("ff9d8f"), HORIZONTAL_ALIGNMENT_CENTER).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.label(column, word, 11 if phone else 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var short := DeepUi.wrap(page, "The door wants all three, and the party is short of %s." % missing_words(view), 12 if phone else 17, DeepUi.PAPER)
	short.name = "Short"
	short.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.wrap(page, "The run is won all the same. Ride the lift home.", 12 if phone else 16, DeepUi.MUTED)

static func below(page: VBoxContainer, view: Dictionary) -> void:
	## The mine the party would dig into, or one further down pointed at: its name and words, its
	## numbers (said once, here), the gems found in it, its creatures with the boss last.
	## The Rift's: the gems this run has not found, its creatures and its Wardens.
	DeepUi.clear(page)
	page.add_theme_constant_override("separation", 0)
	var phone: bool = DeepUi.phone
	var reading: String = str(view.get("read", ""))
	var key: String = reading if not reading.is_empty() else str(view.get("pick", ""))
	if key.is_empty():
		if bool(view.get("sealed", false)):
			_sealed(page, view)
			return
		DeepUi.wrap(page, "There is nowhere further down. Ride the lift home.", 12 if phone else 16, DeepUi.PAPER)
		return
	var preview: bool = not reading.is_empty() and reading != str(view.get("pick", ""))
	var mine: Dictionary = DeepContent.mine(key)
	var tone: Color = tone_of(key)
	var endless: bool = DeepContent.is_endless(key)
	var shape: Dictionary = view.get("shapes", {}).get(key, {})
	var slot: int = int(shape.get("slot", int(view.get("slot", 1)) + 1))
	var width: float = floorf(page.custom_minimum_size.x if page.custom_minimum_size.x > 0.0 else (DeepUi.pt(380) if phone else PAGE_WIDTH - 48.0)) - 1.0
	## The head: the eyebrow and the name on the left, the tag line and its sentence on the right.
	var head := DeepUi.hbox(page, int(DeepUi.pt(8)) if phone else 18)
	head.name = "Head"
	var left := DeepUi.vbox(head, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not phone:
		var eyebrow: String
		if endless:
			eyebrow = "Below you · the end of the run" if bool(view.get("won", false)) else "Preview · after mine III"
		elif preview:
			eyebrow = "Preview · mine %s · %s" % [slot_numeral(slot), reach_words(view, key).to_lower()] if not reach_words(view, key).is_empty() else "Preview · mine %s" % slot_numeral(slot)
		else:
			eyebrow = "Mine %s · your pick" % slot_numeral(slot)
		var brow := DeepUi.heading(left, eyebrow, 13, tone.lightened(0.4) if preview or endless else DeepUi.ACCENT_HI)
		brow.name = "Eyebrow"
	var named := DeepUi.facet_name(left, DeepContent.mine_name(key), 24 if phone else 54, Color("f3f0ff") if endless else DeepUi.PAPER, tone.darkened(0.55))
	named.uppercase = false
	named.name = "MineName"
	var words := DeepUi.vbox(head, 2)
	words.custom_minimum_size.x = DeepUi.pt(178) if phone else 350.0
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var tag := DeepUi.label(words, tag_of(key), 13 if phone else 19, tone.lightened(0.35))
	tag.add_theme_font_override("font", DeepUi.bold_font())
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size.x = words.custom_minimum_size.x
	if phone:
		if not endless and view.get("reach", {}).has(key) and not preview:
			var opens: Array = view.reach[key].map(func(k: Variant) -> String: return DeepContent.mine_name(str(k)).trim_prefix("The "))
			DeepUi.label(words, "keeps open %s" % ", ".join(opens), 11, DeepUi.MUTED)
		elif preview and not endless:
			DeepUi.label(words, reach_words(view, key).to_lower(), 11, DeepUi.MUTED)
	else:
		var sentence := DeepUi.wrap(words, str(mine.get("text", "")), 14, FLAVOR)
		sentence.custom_minimum_size.x = words.custom_minimum_size.x
		sentence.max_lines_visible = 4
	DeepUi.gap(page, DeepUi.pt(3) if phone else 8.0)
	## The numbers, said once: this mine's, in its place in the run.
	var facts := DeepUi.wrap(page, numbers_line(view, key), 11 if phone else 15, DeepUi.PAPER)
	facts.name = "Numbers"
	facts.custom_minimum_size.x = width
	DeepUi.gap(page, DeepUi.pt(4) if phone else 10.0)
	var skills: Array = view.get("unseen", []).slice(0, RIFT_GEMS) if endless else by_color(mine.get("batch", []))
	var apart: int = skills.filter(func(k: Variant) -> bool: return gem_state(view, str(k)) == "found").size()
	var unknown: int = skills.filter(func(k: Variant) -> bool: return gem_state(view, str(k)) == "unknown").size()
	if not phone:
		## The line over the gems as it was; how many are not in the vault or unknown at its right,
		## where the hover hint stood (it gives way first, so the page never widens).
		var gems_head := DeepUi.section(page, "", gems_line(key, skills.size()), DeepUi.ACCENT, 13)
		gems_head.name = "GemsHead"
		var counts: String = states_line(apart, unknown)
		var aside := DeepUi.label(gems_head, counts if not counts.is_empty() else "Hover a stone to read it", 13, DeepUi.PAPER if not counts.is_empty() else DeepUi.MUTED)
		aside.name = "GemStates"
		if not counts.is_empty():
			aside.add_theme_font_override("font", DeepUi.bold_font())
		## As wide as its words where the line leaves room, never wider: a long line cuts it short.
		var said_w: float = aside.get_theme_font("font").get_string_size(aside.text, HORIZONTAL_ALIGNMENT_LEFT, -1, aside.get_theme_font_size("font_size")).x
		var head_label: Label = gems_head.get_child(0) as Label
		var head_w: float = head_label.get_combined_minimum_size().x if head_label != null else 0.0
		aside.clip_text = true
		aside.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		aside.custom_minimum_size.x = clampf(width - head_w - 44.0, 1.0, ceilf(said_w) + 2.0)
		aside.size_flags_horizontal = Control.SIZE_SHRINK_END
		aside.tooltip_text = aside.text
		aside.mouse_filter = Control.MOUSE_FILTER_PASS
		DeepUi.gap(page, 6)
	else:
		## The phone keeps its stones alone, under the same line.
		var said := DeepUi.label(page, gems_line(key, skills.size(), apart, unknown), 11, DeepUi.ACCENT)
		said.name = "GemsHead"
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.custom_minimum_size.x = width
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		DeepUi.gap(page, DeepUi.pt(2))
	_gem_grid(page, skills, width, view)
	DeepUi.gap(page, DeepUi.pt(3) if phone else 8.0)
	if not phone:
		var met_any: bool = false
		for creature in _creature_keys(view, key):
			if view.get("met", []).has(str(creature)):
				met_any = true
		var c_head := DeepUi.section(page, "", "Down there" if met_any else "Down there · none met yet", DeepUi.ACCENT, 13)
		c_head.name = "CreaturesHead"
		DeepUi.gap(page, 4)
	_creatures(page, key, view, width)

static func states_line(apart: int, unknown: int) -> String:
	## "2 not in your vault · 5 unknown": how many of the gems shown the looker does not keep.
	var parts: Array = []
	if apart > 0:
		parts.append("%d not in your vault" % apart)
	if unknown > 0:
		parts.append("%d unknown" % unknown)
	return " · ".join(parts)

static func gems_line(key: String, count: int, apart: int = 0, unknown: int = 0) -> String:
	## "Found here · 12 gems · Poison and growth": the line over a mine's gems; the phone puts how
	## many are not kept in it ("· 2 not in your vault · 5 unknown"), the desk at its right.
	var states: String = states_line(apart, unknown)
	states = (" · " + states) if not states.is_empty() else ""
	if DeepContent.is_endless(key):
		return "Every gem can turn up%s · from the mines you passed by" % states
	var line: String = "Found here · %s" % DeepUi.plural(count, "gem") + states
	if KNOWN_FOR.has(key):
		line += " · " + str(KNOWN_FOR[key])
	return line

static func by_color(skills: Array) -> Array:
	## A mine's gems Red, Blue, Green, Violet, Gold, White, each color's commonest first.
	var ranked: Array = []
	for index in skills.size():
		var def: Dictionary = DeepContent.skill(str(skills[index]))
		var color: int = COLOR_ORDER.find(str(def.get("color", "")))
		var rarity: int = RARITY_ORDER.find(str(def.get("rarity", "")))
		var rank: int = (color if color >= 0 else COLOR_ORDER.size()) * 1000 + (rarity if rarity >= 0 else RARITY_ORDER.size()) * 100 + index
		ranked.append([rank, skills[index]])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return ranked.map(func(pair: Array) -> Variant: return pair[1])

static func numbers_line(view: Dictionary, key: String) -> String:
	## "22 depths · Wardens at 8 and 16 · stones up to 11 ct (up from 7) · ×3.4 tougher, ×1.5 harder
	## than the Quarry".
	var shape: Dictionary = view.get("shapes", {}).get(key, {})
	var slot: int = int(shape.get("slot", int(view.get("slot", 1)) + 1))
	var caps: Dictionary = view.get("caps", {})
	var parts: Array = []
	var endless: bool = DeepContent.is_endless(key)
	if endless:
		parts.append("No bottom")
	else:
		var wardens: Array = shape.get("wardens", [])
		parts.append("%d depths" % int(shape.get("depth", 0)) + (" · Wardens at %s" % " and ".join(wardens.map(func(d: Variant) -> String: return str(int(d)))) if not wardens.is_empty() else ""))
	var cap: int = int(shape.get("cap", 0))
	var was: int = int(caps.get(slot - 1, 0))
	if cap > 0:
		parts.append("stones up to %d ct" % cap + (" (up from %d)" % was if was > 0 and was != cap else ""))
	var tuning: Dictionary = DeepDescent.slot_tuning(slot)
	var before: Dictionary = DeepDescent.slot_tuning(slot - 1)
	var hp: float = float(tuning.get("hp_mult", 1.0)) / maxf(0.01, float(before.get("hp_mult", 1.0)))
	var damage: float = float(tuning.get("damage_mult", 1.0)) / maxf(0.01, float(before.get("damage_mult", 1.0)))
	if not endless:
		var than: String = "the Quarry" if slot - 1 == 1 else "mine %s" % slot_numeral(slot - 1)
		parts.append("×%.1f tougher, ×%.1f harder than %s" % [hp, damage, than])
	else:
		parts.append("its creatures grow every depth")
		var wardens: Array = view.get("wardens", [])
		if not wardens.is_empty():
			parts.append("its Wardens are the bosses you passed by")
	return " · ".join(parts)

static func _stone_of(skill_key: String) -> Dictionary:
	## A stone to picture a gem by: Good, Clear, eight carats (the data browser's hero picture).
	if not _stones.has(skill_key):
		var stone: Dictionary = DeepStone.make(skill_key, 8, 2, DeepContent.clear_index(), [], {"source": "preview"}, "preview_%s" % skill_key)
		stone.appraised = true
		stone.inclusions_revealed = true
		_stones[skill_key] = stone
	return _stones[skill_key]

static func _gem_tip(skill_key: String, state: String = "kept", wanted: int = 0) -> Control:
	## A gem's hover card: its name and kind, what it does; for one never found, only its kind.
	var stone: Dictionary = _stone_of(skill_key)
	var def: Dictionary = DeepContent.skill(skill_key)
	var box := Plates.plate(300.0)
	var kind: String = "%s %s" % [str(def.get("rarity", "COMMON")).capitalize(), str(DeepContent.color(str(def.get("color", ""))).get("name", "")).to_lower()]
	var hue: Color = DeepUi.color(str(def.get("color", ""))).lightened(0.25)
	if state == "unknown":
		Plates.head(box, UNKNOWN_WORD, kind, hue)
		DeepUi.wrap(box, "Find it to read it.", 14, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_LEFT, 290.0).add_theme_font_override("font", DeepUi.bold_font())
		DeepUi.wrap(box, "Its name and what it does are written here the first time one is appraised.", 12, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 290.0)
	else:
		Plates.head(box, str(def.get("name", skill_key)), kind, hue)
		StoneCard.skill_lines(box, stone, 13, 290.0)
		if state == "found":
			DeepUi.label(box, "Found before · not in your vault", 12, DeepUi.MUTED).add_theme_font_override("font", DeepUi.bold_font())
	if wanted > 0:
		DeepUi.stat(box, "flag", "A commission pays %d for one brought home" % wanted, DeepUi.GOLD_HI, 12)
	return box

static func _shadow_material(rim: Color) -> ShaderMaterial:
	if _shadow_shader == null:
		_shadow_shader = Shader.new()
		_shadow_shader.code = SHADOW_SHADER
	var material := ShaderMaterial.new()
	material.shader = _shadow_shader
	material.set_shader_parameter("rim", rim)
	material.set_shader_parameter("body", Color(0.0, 0.0, 0.01, 1.0))
	material.set_shader_parameter("reach", 4.0)
	return material

static func _gem_grid(page: VBoxContainer, skills: Array, width: float, view: Dictionary = {}) -> void:
	## The gems found there, as their stones, six to a row. On the desk each has its name
	## and rarity under it; on the phone the stone alone, a hold reading it. A gem in the
	## looker's vault is drawn whole, one found before and let go dim, one never found as its
	## cut in shadow (Unknown); a gem a commission wants wears the gold flag and its sum.
	var phone: bool = DeepUi.phone
	var columns: int = 6
	var grid := GridContainer.new()
	grid.name = "Gems"
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", int(DeepUi.pt(4)) if phone else 8)
	grid.add_theme_constant_override("v_separation", int(DeepUi.pt(2)) if phone else 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(grid)
	var cell_w: float = floorf((width - (DeepUi.pt(4) if phone else 8.0) * float(columns - 1)) / float(columns))
	var edge: float = minf(cell_w, DeepUi.pt(48)) if phone else 84.0
	var wanted: Dictionary = view.get("wanted", {})
	for skill in skills:
		var skill_key: String = str(skill)
		var def: Dictionary = DeepContent.skill(skill_key)
		var rarity: String = str(def.get("rarity", "COMMON"))
		var hue: Color = DeepUi.color(str(def.get("color", "")))
		var state: String = gem_state(view, skill_key)
		var pays: int = int(wanted.get(skill_key, 0))
		var tile := VBoxContainer.new()
		tile.name = "Gem_" + skill_key
		tile.set_meta("gem_state", state)
		tile.add_theme_constant_override("separation", 0)
		tile.custom_minimum_size = Vector2(cell_w, 0)
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(tile)
		## The stone stands in the middle of its cell; the flag hangs at its top right.
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(cell_w, edge)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(holder)
		var at := Vector2((cell_w - edge) * 0.5, 0.0)
		if Thumbs.headless():
			var mark := DeepUi.icon(holder, GemIcons.emblem(skill_key), edge * 0.6, UNSEEN if state == "unknown" else hue)
			mark.position = at + Vector2(edge * 0.2, edge * 0.2)
			if state == "found":
				mark.modulate = Color(1, 1, 1, 0.4)
		elif state == "unknown":
			## Lit from behind in its own color, as an unmet creature is.
			var glow := DeepUi.glow(holder, hue, 0.3, 1.25)
			glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			glow.size = Vector2(edge, edge) * 1.25
			glow.position = at - Vector2(edge, edge) * 0.125
			var shadow := TextureRect.new()
			shadow.name = "Shadow"
			shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shadow.material = _shadow_material(hue.lightened(0.3))
			shadow.position = at
			shadow.size = Vector2(edge, edge)
			holder.add_child(shadow)
			var stone: Dictionary = _stone_of(skill_key)
			var shot: Texture2D = Thumbs.request(Thumbs.gem_key(stone), "gem", {"stone": stone}, func(texture: Texture2D) -> void:
				if is_instance_valid(shadow):
					shadow.texture = texture)
			if shot != null:
				shadow.texture = shot
		else:
			var thumb := Thumbs.GemThumb.new(_stone_of(skill_key), edge)
			thumb.live_on_hover = false
			## The sheet is the only one up: a stone's close look would put it away.
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb.position = at
			thumb.size = Vector2(edge, edge)
			if state == "found":
				thumb.modulate = Color(0.78, 0.8, 0.9, 0.42)
			holder.add_child(thumb)
		if pays > 0:
			var flag := PanelContainer.new()
			flag.name = "CommissionFlag"
			var style := DeepUi.poster_box(DeepUi.GOLD_HI, Color(0, 0, 0, 0), 0.0, DeepUi.pt(2) if phone else 3.0, 0.0)
			style.content_margin_left = DeepUi.pt(2) if phone else 5.0
			style.content_margin_right = DeepUi.pt(3) if phone else 6.0
			style.content_margin_top = 0.0
			style.content_margin_bottom = 0.0
			flag.add_theme_stylebox_override("panel", style)
			flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var line := DeepUi.hbox(flag, int(DeepUi.pt(2)) if phone else 3)
			DeepUi.icon(line, "flag", DeepUi.glyph_px(10) if phone else 12.0, DeepUi.INK)
			var sum := DeepUi.label(line, str(pays), 11 if phone else 12, DeepUi.INK)
			sum.add_theme_font_override("font", DeepUi.bold_font())
			holder.add_child(flag)
			flag.size = flag.get_combined_minimum_size()
			flag.position = Vector2(minf(cell_w - flag.size.x, at.x + edge - flag.size.x * 0.6), 0.0)
		if not phone:
			var named: String = UNKNOWN_WORD if state == "unknown" else str(def.get("name", skill_key))
			DeepUi.fit_label(tile, named, 15, DeepUi.PAPER if state == "kept" else DeepUi.MUTED, cell_w)
			var kind := DeepUi.label(tile, rarity.to_upper(), 11, StoneCard._rarity_color(rarity), HORIZONTAL_ALIGNMENT_CENTER)
			kind.add_theme_font_override("font", DeepUi.caps_font())
			if state == "found":
				kind.modulate = Color(1, 1, 1, 0.7)
		Tips.attach(tile, func() -> Control: return _gem_tip(skill_key, state, pays), {"tone": hue})

static func _creature_keys(view: Dictionary, key: String) -> Array:
	## The creatures shown for a mine: its ordinary ones (up to six), its Wardens, its boss last.
	## The Rift's: six of its own, the bosses passed by as its Wardens, the Infinite Void last.
	var all: Array = DeepBestiary.in_mine(key).filter(func(k: Variant) -> bool: return DeepBestiary.role(str(k)) != "escort")
	var plain: Array = all.filter(func(k: Variant) -> bool: return not DeepBestiary.role(str(k)) in ["warden", "boss", "unmade"]).slice(0, 6)
	var wardens: Array = all.filter(func(k: Variant) -> bool: return DeepBestiary.role(str(k)) == "warden")
	if DeepContent.is_endless(key):
		wardens = view.get("warden_keys", []).duplicate()
	var bosses: Array = all.filter(func(k: Variant) -> bool: return DeepBestiary.role(str(k)) in ["boss", "unmade"])
	return plain + wardens + bosses

static func _creatures(page: VBoxContainer, key: String, view: Dictionary, width: float) -> void:
	## A row of the mine's creatures: shadows until met, the Wardens marked with their depths
	## and the boss last and larger.
	var phone: bool = DeepUi.phone
	var row := DeepUi.hbox(page, int(DeepUi.pt(2)) if phone else 6)
	row.name = "Creatures"
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var keys: Array = _creature_keys(view, key)
	var met: Array = view.get("met", [])
	var endless: bool = DeepContent.is_endless(key)
	var warden_depths: Array = view.get("shapes", {}).get(key, {}).get("wardens", [])
	var count: int = maxi(1, keys.size())
	var tile_w: float = floorf((width - (DeepUi.pt(2) if phone else 6.0) * float(count - 1)) / float(count))
	tile_w = minf(tile_w, DeepUi.pt(48) if phone else 104.0)
	var warden_index: int = 0
	for creature in keys:
		var creature_key: String = str(creature)
		var role: String = DeepBestiary.role(creature_key)
		var warden: bool = role == "warden" or (endless and view.get("warden_keys", []).has(creature_key))
		var boss: bool = role == "unmade" or (role == "boss" and not warden)
		var known: bool = met.has(creature_key)
		var def: Dictionary = DeepContent.creature(creature_key)
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", 0)
		tile.custom_minimum_size = Vector2(tile_w, 0)
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(tile)
		var edge: float = (DeepUi.pt(48) if boss else DeepUi.pt(38)) if phone else (116.0 if boss else 88.0)
		var art := Control.new()
		art.custom_minimum_size = Vector2(minf(tile_w, edge), edge)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		var path: String = PORTRAITS + creature_key.to_lower() + ".png"
		var picture: Texture2D = load(path) if ResourceLoader.exists(path) else null
		## An unmet creature is its shadow, lit from behind in the mine's color so it reads on ink.
		var layers: Array = [[Color(tone_of(key).lightened(0.35), 0.85), 4.0], [UNSEEN, 0.0]] if not known else [[Color.WHITE, 0.0]]
		for layer in layers:
			var shot := TextureRect.new()
			shot.texture = picture
			shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shot.self_modulate = layer[0]
			shot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var grow: float = (DeepUi.pt(1.5) if phone else float(layer[1])) if float(layer[1]) > 0.0 else 0.0
			shot.offset_left = -grow
			shot.offset_top = -grow
			shot.offset_right = grow
			shot.offset_bottom = grow
			art.add_child(shot)
		var tag: String = ""
		if boss:
			tag = "Boss"
		elif warden:
			if endless:
				tag = "Warden"
			else:
				tag = "d%d" % int(warden_depths[warden_index]) if warden_index < warden_depths.size() else "Warden"
				warden_index += 1
		var said: String = str(def.get("name", creature_key)) if known else "???"
		if phone:
			var mark := DeepUi.label(tile, tag if not tag.is_empty() else ("" if not known else said), 11, DeepUi.BAD if boss else (DeepUi.MUTED if warden else DeepUi.PAPER), HORIZONTAL_ALIGNMENT_CENTER)
			mark.clip_text = true
		else:
			var words := said if tag.is_empty() else "%s · %s" % [said, tag if tag.begins_with("d") else tag.to_upper()]
			## A creature not met yet whose line does not fit its tile says only what it is there, as
			## the phone does: "??? · WARDEN" stood cut to "??? · WAR..." (the UI audit, December 9, 2026).
			if not known and not tag.is_empty() and DeepUi.text_face(DeepUi.readable(13)).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(13)).x > tile_w:
				words = tag if tag.begins_with("d") else tag.to_upper()
			DeepUi.fit_label(tile, words, 13, DeepUi.BAD.lightened(0.2) if boss else (DeepUi.PAPER if known else DeepUi.MUTED), tile_w)
		var called: String = {"warden": "A Warden", "boss": "Its final boss", "unmade": "The Rift's own"}.get(role, "A Warden" if warden else "")
		tile.tooltip_text = (str(def.get("name", creature_key)) if known else "Not met yet") + ("\n" + called if not called.is_empty() else "")
