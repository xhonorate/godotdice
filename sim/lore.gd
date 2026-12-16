class_name DeepLore
extends RefCounted
## The lore a player meets (December 15, 2026; docs/LORE.md section 8). Two kinds of line,
## both in the pack's `lore` section, and each shown once and then kept at home:
##
## - What a delver says (`lore.delvers.<KEY>`), one line for each of five slots: `woken` (the
##   first time they go down), `hall` (in one hall that is not theirs, or at a keystone), `own`
##   (in their own hall, `home`), `gate` (at the Rift's door), and `rift`. A delver may lack a
##   slot (Florin has no `hall` line yet); `slots` lists the ones they have.
## - What is found written down (`lore.found.<PLACE>`): one for each mine above the Rift, one
##   at the gate (`GATE`, a place that is not a mine), and one in the Rift. `{tag, on, text}`:
##   the tag's words in the room, what it is written on, and the words themselves.
##
## What has been heard and found lives on the profile, `profile.lore`:
##   {"heard": {<character>: [<slot>, ...]}, "found": [<place>, ...]}
## Nothing here touches a run or the party: the view asks `due` at each moment for the delver
## this player is, shows the line, and calls `hear`. A profile is one player's memory.

const SLOTS: Array = ["woken", "hall", "own", "gate", "rift"]
const GATE: String = "GATE"
const RIFT: String = "RIFT"

static func section() -> Dictionary:
	return DeepContent.section("lore")

static func delver(character: String) -> Dictionary:
	var found: Variant = section().get("delvers", {}).get(character, {})
	return found if found is Dictionary else {}

static func home(character: String) -> String:
	return str(delver(character).get("home", ""))

static func _hall(character: String) -> Dictionary:
	var found: Variant = delver(character).get("hall", {})
	return found if found is Dictionary else {}

static func line(character: String, slot: String) -> String:
	## The words a delver has for a slot, or "" if they have none.
	if slot == "hall":
		return str(_hall(character).get("text", ""))
	return str(delver(character).get(slot, "")) if slot in SLOTS else ""

static func slots(character: String) -> Array:
	## The slots a delver has words for, in the order they are listed at home.
	var out: Array = []
	for slot in SLOTS:
		if not line(character, slot).is_empty():
			out.append(slot)
	return out

static func title(key: String, fallback: String) -> String:
	return str(section().get("titles", {}).get(key, fallback))

static func where(character: String, slot: String) -> String:
	## What a slot's row is called at home: the place the line is heard.
	match slot:
		"woken":
			return title("woken", "Woken")
		"own":
			return place_name(home(character))
		"gate":
			return title("gate", "The gate")
		"rift":
			return place_name(RIFT)
		"hall":
			var hall: Dictionary = _hall(character)
			if hall.has("mine"):
				return place_name(str(hall.mine))
			if str(hall.get("event", "")) == "keystone":
				return title("keystone", "At a keystone")
			return title("halls", "In the halls")
	return ""

static func place_name(place: String) -> String:
	if place == GATE:
		return title("gate", "The gate")
	return str(DeepContent.mine(place).get("name", place.capitalize()))

static func _book(profile: Dictionary) -> Dictionary:
	## The profile's own record, made or mended in place: a save from before the lore, or one
	## with the field damaged, reads as nothing heard and nothing found.
	if not profile.get("lore", null) is Dictionary:
		profile["lore"] = {}
	var book: Dictionary = profile.lore
	if not book.get("heard", null) is Dictionary:
		book["heard"] = {}
	if not book.get("found", null) is Array:
		book["found"] = []
	return book

static func heard(profile: Dictionary, character: String, slot: String) -> bool:
	var said: Variant = _book(profile).heard.get(character, [])
	return said is Array and (said as Array).has(slot)

static func heard_count(profile: Dictionary, character: String) -> int:
	var count: int = 0
	for slot in slots(character):
		if heard(profile, character, slot):
			count += 1
	return count

static func hear(profile: Dictionary, character: String, slot: String) -> bool:
	## Marks a line heard. True if it was new, so the caller knows to save.
	if line(character, slot).is_empty() or heard(profile, character, slot):
		return false
	var book: Dictionary = _book(profile)
	if not book.heard.get(character, null) is Array:
		book.heard[character] = []
	book.heard[character].append(slot)
	return true

static func due(profile: Dictionary, character: String, moment: Dictionary) -> String:
	## The slot a delver speaks at a moment, or "" for none. One line a moment, the earliest
	## unheard: `{kind: "mine", mine}` on walking into a mine (the Rift is one), `{kind:
	## "keystone"}` when a keystone comes free, `{kind: "gate"}` at the Rift's door.
	match str(moment.get("kind", "")):
		"mine":
			var mine: String = str(moment.get("mine", ""))
			if mine.is_empty():
				return ""
			if _unheard(profile, character, "woken"):
				return "woken"
			if mine == RIFT:
				return "rift" if _unheard(profile, character, "rift") else ""
			if mine == home(character) and _unheard(profile, character, "own"):
				return "own"
			var hall: Dictionary = _hall(character)
			var here: bool = str(hall.get("mine", "")) == mine or (hall.has("below") and str(hall.below) != mine)
			if here and _unheard(profile, character, "hall"):
				return "hall"
		"keystone":
			if str(_hall(character).get("event", "")) == "keystone" and _unheard(profile, character, "hall"):
				return "hall"
		"gate":
			if _unheard(profile, character, "gate"):
				return "gate"
	return ""

static func _unheard(profile: Dictionary, character: String, slot: String) -> bool:
	return not line(character, slot).is_empty() and not heard(profile, character, slot)

static func found_line(place: String) -> Dictionary:
	## `{tag, on, text}` for a place, or {} if nothing is written there.
	var found: Variant = section().get("found", {}).get(place, {})
	return found if found is Dictionary and not str(found.get("text", "")).is_empty() else {}

static func places() -> Array:
	## Every place with a found line, top to bottom: the mines by tier, the gate before the Rift.
	var mines: Array = []
	for key in DeepContent.section("mines"):
		if str(key) != RIFT and not found_line(str(key)).is_empty():
			mines.append(str(key))
	mines.sort_custom(func(a: String, b: String) -> bool:
		return int(DeepContent.mine(a).get("tier", 0)) < int(DeepContent.mine(b).get("tier", 0)))
	for place in [GATE, RIFT]:
		if not found_line(place).is_empty():
			mines.append(place)
	return mines

static func band_places(mine_key: String) -> Array:
	## The found lines kept under a mine's band at home: its own, and the gate's with the Rift's.
	var out: Array = []
	if mine_key == RIFT and not found_line(GATE).is_empty():
		out.append(GATE)
	if not found_line(mine_key).is_empty():
		out.append(mine_key)
	return out

static func found(profile: Dictionary, place: String) -> bool:
	return (_book(profile).found as Array).has(place)

static func found_due(profile: Dictionary, place: String) -> bool:
	## Whether a place still has something to find for this player.
	return not found_line(place).is_empty() and not found(profile, place)

static func find(profile: Dictionary, place: String) -> bool:
	## Marks a place's line found. True if it was new, so the caller knows to save.
	if not found_due(profile, place):
		return false
	_book(profile).found.append(place)
	return true

static func validate(p: Dictionary) -> Array:
	## What the pack's `lore` section must hold to be usable: delvers and homes that exist, a
	## hall line that says where it is heard, and found lines with all three of their parts.
	var errors: Array = []
	var lore: Variant = p.get("lore", {})
	if not lore is Dictionary:
		return ["lore must be a table"]
	var mines: Dictionary = p.get("mines", {})
	var delvers: Variant = lore.get("delvers", {})
	if not delvers is Dictionary:
		errors.append("lore.delvers must be a table")
		delvers = {}
	for key in delvers:
		var entry: Variant = delvers[key]
		if not p.get("characters", {}).has(key):
			errors.append("lore: no character %s" % str(key))
		if not entry is Dictionary:
			errors.append("lore: %s must be a table" % str(key))
			continue
		if not mines.has(str(entry.get("home", ""))):
			errors.append("lore: %s has no home mine" % str(key))
		for slot in SLOTS:
			if slot != "hall" and entry.has(slot) and (not entry[slot] is String or str(entry[slot]).is_empty()):
				errors.append("lore: %s's %s line must be words" % [str(key), slot])
		if entry.has("hall"):
			var hall: Variant = entry.hall
			if not hall is Dictionary or str(hall.get("text", "")).is_empty():
				errors.append("lore: %s's hall line needs its text" % str(key))
			elif hall.has("mine") and not mines.has(str(hall.mine)):
				errors.append("lore: %s's hall line names no mine" % str(key))
			elif hall.has("below") and not mines.has(str(hall.below)):
				errors.append("lore: %s's hall line is below no mine" % str(key))
			elif not hall.has("mine") and not hall.has("below") and str(hall.get("event", "")) != "keystone":
				errors.append("lore: %s's hall line does not say where it is heard" % str(key))
	var found_lines: Variant = lore.get("found", {})
	if not found_lines is Dictionary:
		errors.append("lore.found must be a table")
		found_lines = {}
	for place in found_lines:
		var entry: Variant = found_lines[place]
		if str(place) != GATE and not mines.has(str(place)):
			errors.append("lore: found line in no mine: %s" % str(place))
		if not entry is Dictionary:
			errors.append("lore: found line %s must be a table" % str(place))
			continue
		for part in ["tag", "on", "text"]:
			if str(entry.get(part, "")).is_empty():
				errors.append("lore: found line %s needs its %s" % [str(place), part])
	return errors
