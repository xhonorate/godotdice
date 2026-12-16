class_name DeepStone
extends RefCounted
## A stone: one instance of a skill with its four C's, its inclusions and its history.
##
##   {id, skill, carat, cut, clarity, inclusions: [keys], appraised, inclusions_revealed,
##    provenance: {mine, depth, run, date}, favourite}
##
## Cut is an index 0..4 (Poor to Perfect) and clarity an index into the pack's clarity
## ladder (Intricate to Flawless). color is never stored: it is the skill's, plus whatever
## an inclusion adds. `evaluate()` is the whole of what a stone does to a hand, used by the
## battle, the forecast and the tests alike.

const colorS: Array = ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE"]
const TIERS: Array = ["ROUGH", "FINE", "PRECIOUS", "EXQUISITE", "PEERLESS"]
const TIER_NAMES: Dictionary = {"ROUGH": "Rough", "FINE": "Fine", "PRECIOUS": "Precious", "EXQUISITE": "Exquisite", "PEERLESS": "Peerless"}
const INCLUSION_SCORE: Dictionary = {"COMMON": 2.0, "UNCOMMON": 4.0, "RARE": 7.0, "LEGENDARY": 15.0}
const RARITY_VALUE: Dictionary = {"COMMON": 1.0, "UNCOMMON": 1.5, "RARE": 2.5, "LEGENDARY": 4.0, "MYTHIC": 8.0, "TRANSCENDENT": 16.0}

static func make(skill: String, carat: int, cut: int, clarity: int, inclusions: Array = [], provenance: Dictionary = {}, id: String = "") -> Dictionary:
	return {"id": id, "skill": skill, "carat": carat, "cut": cut, "clarity": clarity, "inclusions": inclusions.duplicate(),
		"appraised": false, "inclusions_revealed": false, "provenance": provenance.duplicate(), "favourite": false}

static func skill_of(stone: Dictionary) -> Dictionary:
	return DeepContent.skill(str(stone.get("skill", "")))

static func carat_max() -> int:
	return int(DeepContent.constant("carat_max", 24))

static func carat_multiplier(carat: float) -> float:
	## The magnitude multiplier for a carat count: 1x at the smallest stone (no bonus), then
	## +0.25x per carat up to 19, then the ramp steepens to +1x per carat from 20 on, so the
	## biggest stones spike. Extends past the table for carat_mult and carat_bonus effects
	## that can push the effective carat past carat_max().
	if carat < 20.0:
		return 1.0 + (carat - 1.0) * 0.25
	return carat - 14.0

static func is_flawless(stone: Dictionary) -> bool:
	return bool(DeepContent.clarity_entry(int(stone.get("clarity", 0))).get("flawless_line", false))

static func inclusion_slots(clarity: int) -> int:
	return int(DeepContent.clarity_entry(clarity).get("inclusions", 0))

static func color(stone: Dictionary) -> String:
	## A sealed Geode has no color to give away: the one its name already says, or plain white.
	if is_geode(stone):
		return str(stone.geode.get("theme", "WHITE")) if str(stone.geode.get("kind", "")) == "color" else "WHITE"
	return str(skill_of(stone).get("color", "WHITE"))

static func is_opal(stone: Dictionary) -> bool:
	## An opal: the seventh color, and none of the six. Only a hoard offers one, and no
	## socket is cut for one: it goes in an ANY socket unless a Zoning says otherwise.
	return color(stone) == DeepContent.OPAL

static func is_transcendent(stone: Dictionary) -> bool:
	## Made at an altar and nowhere else. See DeepAltar.
	return str(skill_of(stone).get("rarity", "")) == DeepContent.TRANSCENDENT

static func out_of_reach(stone: Dictionary) -> bool:
	## What a gem that copies or replays never touches: an opal, or a Transcendent, which
	## counts as one here (owner, November 17, 2026). A Seam, Matrix or Rainbow Seam replay
	## leaves it, an Echo never copies it, a Doublet never wears it and a Gemini never fires it.
	return is_opal(stone) or is_transcendent(stone)

static func colors(stone: Dictionary, socket: String = "") -> Array:
	## Every color the stone counts as: its skill's (all of them, for a gem made from several),
	## any color Zoning, and the socket's own color for an Alexandrite. An opal is only "OPAL"
	## by itself: it answers to none of the six unless something frozen inside it says so.
	var out: Array = [color(stone)]
	for also in skill_of(stone).get("colors", []):
		if not out.has(str(also)):
			out.append(str(also))
	for m in modifiers(stone):
		match str(m.get("kind", "")):
			"color_also":
				if not out.has(str(m.color)):
					out.append(str(m.color))
			"alexandrite":
				## It takes the color of the socket it sits in: both of a two-tone socket's.
				for shown in DeepContent.socket_colors(socket):
					if not DeepContent.is_rainbow(socket) and not out.has(shown):
						out.append(shown)
	return out

static func shows(stone: Dictionary, socket: String) -> bool:
	## Whether this socket shows one of the stone's colors: a Rainbow shows every stone, an
	## opal is shown by nothing else, and a two-tone socket shows either of its colors. This
	## is what lights a socket in a fight, so the gem rings Resonance there, and the only
	## thing the loadout at home asks before setting a stone. Down the mine any stone sits
	## in any socket (DeepDescent.socket_refusal), lit or not.
	return shown_by(colors(stone, socket), socket)

static func shown_by(stone_colors: Array, socket: String) -> bool:
	## `shows`, for colors already worked out (a fight's `ev.colors`).
	if DeepContent.is_rainbow(socket):
		return true
	for shown in DeepContent.socket_colors(socket):
		if stone_colors.has(shown):
			return true
	return false

static func fits(stone: Dictionary, socket: String) -> bool:
	## Whether the loadout may set this stone here: the socket shows it. Kept under its old
	## name for the home screens and the daily rails; a fight never asks it.
	return shows(stone, socket)

static func modifiers(stone: Dictionary) -> Array:
	## Every modifier of every inclusion, each tagged with the inclusion it came from, and of the
	## one a Fingerprint is carrying in a fight (`copied`, see `fingerprinted`).
	## The tagged modifiers are shared between calls and read-only: read them, never change them.
	var out: Array = []
	var keys: Array = stone.get("inclusions", []).duplicate()
	if not str(stone.get("copied", "")).is_empty():
		keys.append(str(stone.copied))
	for key in keys:
		out.append_array(_tagged_modifiers(str(key)))
	return out

## Each inclusion's modifiers, tagged once per content pack rather than copied on every call.
static var _tagged: Dictionary = {}
static var _tagged_from: Dictionary = {}

static func _tagged_modifiers(key: String) -> Array:
	var listed: Dictionary = DeepContent.section("inclusions")
	if not is_same(listed, _tagged_from):
		_tagged = {}
		_tagged_from = listed
	if not _tagged.has(key):
		var tagged: Array = []
		for m in DeepContent.inclusion(key).get("modifiers", []):
			if m is Dictionary:
				var one: Dictionary = m.duplicate(true)
				one.inclusion = key
				one.make_read_only()
				tagged.append(one)
		_tagged[key] = tagged
	return _tagged[key]

## Inclusions a Fingerprint never takes up: another Fingerprint, which would only point further
## along, and a Void, which would carry the gem off its socket in the middle of a fight.
const FINGERPRINT_SKIPS: Array = ["FINGERPRINT", "VOID"]

static func fingerprint_source(rail: Array, index: int) -> Dictionary:
	## What a Fingerprint at `index` of a rail carries, read off the gem before it in the rail:
	## {inclusion, from}, `from` being that gem. `inclusion` is empty when there is nothing to
	## carry (the first socket, an empty one before it, a gem with no other inclusion), and the
	## whole answer is {} for a stone with no Fingerprint at all.
	if index < 0 or index >= rail.size() or not rail[index] is Dictionary:
		return {}
	if not rail[index].get("inclusions", []).has("FINGERPRINT"):
		return {}
	var before: Variant = rail[index - 1] if index > 0 else null
	if not before is Dictionary:
		return {"inclusion": "", "from": {}}
	for key in before.get("inclusions", []):
		if not str(key) in FINGERPRINT_SKIPS:
			return {"inclusion": str(key), "from": before}
	return {"inclusion": "", "from": before}

static func fingerprint_words(rail: Array, index: int) -> Dictionary:
	## What a Fingerprint is carrying, for a page to say: {inclusion, from}, `from` the name of
	## the gem it copies (empty when there is no gem before it), or {} for a stone without one.
	var source: Dictionary = fingerprint_source(rail, index)
	if source.is_empty():
		return {}
	var from: Dictionary = source.get("from", {})
	return {"inclusion": str(source.inclusion), "from": str(skill_of(from).get("name", "")) if not from.is_empty() else ""}

static func fingerprint_line(words: Dictionary) -> String:
	## A Fingerprint's own line on a page, once its rail is known: what it carries and from whom.
	if str(words.get("inclusion", "")).is_empty():
		if str(words.get("from", "")).is_empty():
			return "Carrying nothing: there is no gem before it."
		return "Carrying nothing: %s has no inclusion to give." % str(words.from)
	var carried: Dictionary = DeepContent.inclusion(str(words.inclusion))
	return "Carrying %s from %s. %s" % [str(carried.get("name", words.inclusion)), str(words.from), str(carried.get("text", ""))]

static func fingerprinted(rail: Array, index: int, stone: Dictionary) -> Dictionary:
	## `stone` as it fights from `index` of this rail: carrying the inclusion its Fingerprint
	## copies, on a copy, so the rail itself never changes. Anything else is itself.
	var source: Dictionary = fingerprint_source(rail, index)
	if str(source.get("inclusion", "")).is_empty():
		return stone
	var copy: Dictionary = stone.duplicate()
	copy.copied = str(source.inclusion)
	return copy

static func has_modifier(mods: Array, kind: String) -> bool:
	for m in mods:
		if str(m.get("kind", "")) == kind:
			return true
	return false

static func modifier_sum(mods: Array, kind: String, field: String = "amount") -> int:
	var sum: int = 0
	for m in mods:
		if str(m.get("kind", "")) == kind:
			sum += int(m.get(field, 0))
	return sum

static func is_locked(stone: Dictionary) -> bool:
	return has_modifier(modifiers(stone), "locked")

static func knot_held(unit: Dictionary, stone: Dictionary) -> bool:
	## A Knot set in one of this player's sockets (or riding one): it cannot leave it during a
	## run. A Knot loose in the bag is free to be offered, sold, thrown in a well or laid on an
	## altar like any stone (owner, November 17, 2026). With no player to ask, any Knot holds.
	if not is_locked(stone):
		return false
	if unit.is_empty():
		return true
	var id: String = str(stone.get("id", ""))
	for held in rail_stones(unit):
		if str(held.get("id", "")) == id:
			return true
	return false

static func is_slotless(stone: Dictionary) -> bool:
	return is_voided(stone) or has_modifier(modifiers(stone), "slotless")

static func is_voided(stone: Dictionary) -> bool:
	## A gem the Hollow made Void for the rest of a run: it rides a socket like any Void gem,
	## but nothing is frozen in it, so it is not Fragile and the mark comes off at home.
	return bool(stone.get("voided", false))

static func unstake(stone: Dictionary) -> Dictionary:
	## A stone with the Grubstake's mark on it, put back the way it went down. The rail a run
	## is played with is a copy of the vault's stones, and a stake may lift a copy's carat,
	## its Cut or its Clarity for the length of that run; but a stone taken out of its socket
	## and carried up in the haul is the workshop's own stone again, so everything a stake
	## lent it comes off at the shaft head. Nothing in the mine may make a kept stone better.
	if not stone.has("staked"):
		return stone
	var was: Dictionary = stone.staked.get("was", {})
	for field in ["carat", "cut", "clarity"]:
		if was.has(field):
			stone[field] = int(was[field])
	if was.has("inclusions"):
		stone.inclusions = (was.inclusions as Array).duplicate()
	stone.erase("staked")
	return stone

static func polished(stone: Dictionary) -> int:
	## The carats a Polish put on this stone for the rest of the run (a rest stop's cloth:
	## review card B1). They count in every fight and every number the
	## run shows, and come off as the stone goes home (`unpolish`).
	return int(stone.get("polished", 0))

static func polish(stone: Dictionary, carats: int = 1) -> int:
	## `carats` more on the stone for the rest of the run, never past the heaviest a stone can
	## be. Returns the carats it really took (0 for a stone already as heavy as they come).
	var before: int = int(stone.get("carat", 1))
	var after: int = mini(before + maxi(0, carats), carat_max())
	if after <= before:
		return 0
	stone.carat = after
	stone.polished = polished(stone) + (after - before)
	return after - before

static func dent(stone: Dictionary, carats: int = 1) -> int:
	## `carats` fewer on the stone for the rest of the run (a black face of Fool's Bones,
	## December 15, 2026), never below one carat: kept as a Polish below nought, so the
	## stone goes home at its own weight (`unpolish`). Returns the carats it really lost.
	var before: int = int(stone.get("carat", 1))
	var after: int = maxi(1, before - maxi(0, carats))
	if after >= before:
		return 0
	stone.carat = after
	stone.polished = polished(stone) - (before - after)
	return before - after

static func unpolish(stone: Dictionary) -> Dictionary:
	## The stone as it goes home: a Polish lasts the run, so its carats come off (never below
	## one carat). The mark goes with them, so a second call changes nothing. A dent (a Polish
	## below nought) comes back off the same way.
	var lent: int = polished(stone)
	if lent > 0:
		stone.carat = maxi(1, int(stone.get("carat", 1)) - lent)
	elif lent < 0:
		stone.carat = mini(carat_max(), int(stone.get("carat", 1)) - lent)
	stone.erase("polished")
	return stone

static func is_fragile(stone: Dictionary) -> bool:
	## A stone that cannot leave the mine: one with a Void frozen in it, or one staked out
	## at the shaft head on the understanding that it was never going to come home.
	return bool(stone.get("fragile", false)) or has_modifier(modifiers(stone), "fragile")

static func known_fragile(stone: Dictionary) -> bool:
	return is_fragile(stone) and (bool(stone.get("appraised", false)) or bool(stone.get("inclusions_revealed", false)))

static func socket_count(unit: Dictionary) -> int:
	## How many sockets the unit's setting has. A fighter's `sockets` is laid flat with its
	## rail (see `flatten_rail`), so the character's own list is asked first.
	var character: Dictionary = DeepContent.character(str(unit.get("character", "")))
	if character.has("sockets"):
		return character.sockets.size()
	if unit.has("sockets"):
		return unit.sockets.size()
	return unit.get("rail", []).size()

static func riders_of(unit: Dictionary, socket: int) -> Array:
	## The Void gems riding a socket, in the order they fire after the socket's own gem.
	var riders: Array = unit.get("riders", [])
	if socket < 0 or socket >= riders.size() or not riders[socket] is Array:
		return []
	return riders[socket]

static func rider_count(unit: Dictionary) -> int:
	var total: int = 0
	for line in unit.get("riders", []):
		if line is Array:
			total += line.size()
	return total

static func rider_place(unit: Dictionary, stone_id: String) -> Dictionary:
	## Where a Void gem rides: {socket, at}, or {} when it is not riding anything.
	var riders: Array = unit.get("riders", [])
	for socket in range(riders.size()):
		if not riders[socket] is Array:
			continue
		for at in range(riders[socket].size()):
			var rider: Variant = riders[socket][at]
			if rider is Dictionary and str(rider.get("id", "")) == stone_id:
				return {"socket": socket, "at": at}
	return {}

static func rail_stones(unit: Dictionary) -> Array:
	## Every stone on the rail in the order it fires: each socket's own gem, then the Void
	## gems riding it. A fighter's rail is already laid flat and holds them all.
	var out: Array = []
	var rail: Array = unit.get("rail", [])
	var flat: bool = unit.has("places")
	for index in range(rail.size()):
		if rail[index] is Dictionary:
			out.append(rail[index])
		if not flat:
			for rider in riders_of(unit, index):
				if rider is Dictionary:
					out.append(rider)
	return out

static func normalize_rail(unit: Dictionary) -> void:
	## The rail is one place per socket, and `riders` one line per socket of the Void gems
	## riding it. A Void gem never occupies a socket: if working a stone adds Void it steps
	## off its socket and rides it instead, first in line, so it fires where it always did;
	## if Void is worked away, a rider takes the socket it rode when that socket is empty
	## and cut for it, and goes back to the bag otherwise. Nothing past the sockets stays.
	if unit.has("places"):
		return
	var count: int = socket_count(unit)
	var rail: Array = unit.get("rail", [])
	var riders: Variant = unit.get("riders", [])
	var sockets: Array = unit.get("sockets", [])
	var lines: Array = []
	for index in range(count):
		lines.append(riders[index].duplicate() if riders is Array and index < riders.size() and riders[index] is Array else [])
	var loose: Array = []
	var main: Array = []
	for index in range(count):
		main.append(rail[index] if index < rail.size() else null)
	## Anything past the sockets: a Void gem rides the last socket, anything else is loose.
	if riders is Array:
		for index in range(count, riders.size()):
			if riders[index] is Array and count > 0:
				lines[count - 1].append_array(riders[index])
	for index in range(count, rail.size()):
		if rail[index] is Dictionary:
			if is_slotless(rail[index]) and count > 0:
				lines[count - 1].append(rail[index])
			else:
				loose.append(rail[index])
	for index in range(count):
		if main[index] is Dictionary and is_slotless(main[index]):
			lines[index].push_front(main[index])
			main[index] = null
	for index in range(count):
		var kept: Array = []
		var _color: String = str(sockets[index]) if index < sockets.size() else DeepContent.SOCKET_RAINBOW
		for rider in lines[index]:
			if not rider is Dictionary:
				continue
			if is_slotless(rider):
				kept.append(rider)
			elif main[index] == null:
				main[index] = rider
			else:
				loose.append(rider)
		lines[index] = kept
	unit.rail = main
	unit.riders = lines
	var colors: Array = sockets.slice(0, count)
	while colors.size() < count:
		colors.append(DeepContent.SOCKET_ANY)
	unit.sockets = colors
	if not loose.is_empty():
		if not unit.has("haul"):
			unit.haul = []
		unit.haul.append_array(loose)

static func flatten_rail(unit: Dictionary) -> void:
	## A fighter's rail is the order its gems fire in, laid flat: each socket's own gem and
	## then the Void gems riding it. `places[i]` says where entry i stands, {socket, rider}
	## with rider -1 for the socket's own gem, and `sockets[i]` the color it fires in: a
	## rider sits in no socket, so it fires in none (SOCKET_NONE) and no socket lights for
	## it. Everything a fight does by index (the
	## firing order, neighbours, what was buried, what fired) works on this flat rail, and
	## the screens fold it back onto the sockets with `places`. Done once, as a fight begins.
	if unit.has("places"):
		return
	normalize_rail(unit)
	var rail: Array = unit.get("rail", [])
	var sockets: Array = unit.get("sockets", [])
	var flat: Array = []
	var colors: Array = []
	var places: Array = []
	for index in range(rail.size()):
		flat.append(rail[index])
		colors.append(str(sockets[index]) if index < sockets.size() else DeepContent.SOCKET_ANY)
		places.append({"socket": index, "rider": - 1})
		var line: Array = riders_of(unit, index)
		for at in range(line.size()):
			flat.append(line[at])
			colors.append(DeepContent.SOCKET_NONE)
			places.append({"socket": index, "rider": at})
	unit.rail = flat
	unit.sockets = colors
	unit.places = places
	unit.erase("riders")

static func ride_rail(unit: Dictionary, at: int, stone: Dictionary) -> void:
	## Put a stone into a rail already laid flat, riding the socket of whatever it lands
	## behind. Only a fight does this — an Echo's Void copy — and only on its own rail, so
	## the sockets themselves never move: the newcomer joins the line of riders on the one
	## it stands behind, and every line is numbered again so the screens fold it back onto
	## the right socket.
	var rail: Array = unit.get("rail", [])
	if not unit.has("places") or at < 1 or at > rail.size():
		return
	var places: Array = unit.places
	rail.insert(at, stone)
	unit.sockets.insert(at, DeepContent.SOCKET_NONE)
	places.insert(at, {"socket": int(places[at - 1].get("socket", 0)), "rider": 0})
	var lines: Dictionary = {}
	for place in places:
		var host: int = int(place.get("socket", 0))
		if int(place.get("rider", -1)) < 0:
			continue
		place.rider = int(lines.get(host, 0))
		lines[host] = int(place.rider) + 1

static func leave_rail(unit: Dictionary, at: int) -> void:
	## A rider taken back off a rail laid flat (an Echo's copy, when its turn is over): the
	## sockets never move, and every line of riders is numbered again.
	var rail: Array = unit.get("rail", [])
	if not unit.has("places") or at < 0 or at >= rail.size():
		return
	var places: Array = unit.places
	rail.remove_at(at)
	unit.sockets.remove_at(at)
	places.remove_at(at)
	var lines: Dictionary = {}
	for place in places:
		var host: int = int(place.get("socket", 0))
		if int(place.get("rider", -1)) < 0:
			continue
		place.rider = int(lines.get(host, 0))
		lines[host] = int(place.rider) + 1

static func flat_index(unit: Dictionary, socket: int, rider: int = -1) -> int:
	## Where a socket's own gem (rider -1), or the rider at `rider` in its line, stands in a
	## fighter's flat rail; -1 when nothing stands there. A rail not yet laid flat is its own.
	var places: Array = unit.get("places", [])
	if places.is_empty():
		return socket if rider < 0 else -1
	for index in range(places.size()):
		if int(places[index].get("socket", -1)) == socket and int(places[index].get("rider", -1)) == rider:
			return index
	return -1

static func place_of(unit: Dictionary, index: int) -> Dictionary:
	## Which socket entry `index` of a fighter's flat rail stands in, and whether it rides.
	var places: Array = unit.get("places", [])
	if index >= 0 and index < places.size():
		return {"socket": int(places[index].get("socket", index)), "rider": int(places[index].get("rider", -1))}
	return {"socket": index, "rider": - 1}

# --- the Birthstone -------------------------------------------------------------------------

static func birthstone_for(unit: Dictionary) -> Dictionary:
	## The Birthstone a unit carries: the one of its own lapidary's it wears (`birthstone_key`),
	## or the one a daily dig lends it (`birthstone_of`).
	return birthstone(str(unit.get("birthstone_of", unit.get("character", ""))), str(unit.get("birthstone_key", "")))

static func birthstone(character_key: String, key: String = "") -> Dictionary:
	## A character's Birthstone as a stone the views can draw and name: fixed ranks, its own
	## cut, tint and emblem, no skill and no inclusions. Never socketed, never in a vault.
	## `key` names one of the delver's variants; "" (or a key that is not theirs) is their first.
	## It is always the heaviest a stone can be, because it is the one stone nobody found:
	## its weight buys it nothing in a fight (a tier resolves at magnitude 1.0) and is there
	## so it sits in the rail at the size the character's own stone ought to be.
	var worn: String = DeepContent.birthstone_key(character_key, key)
	var def: Dictionary = DeepContent.birthstone_def(character_key, worn)
	if def.is_empty():
		return {}
	## Each stone has an id of its own: the picture cache keys on it, and two of a delver's
	## stones differ in more than it reads (their second hue, their emblem).
	return {"id": "birthstone_" + character_key + ("_" + worn if not worn.is_empty() else ""), "birthstone": true, "character": character_key, "variant": worn, "skill": "",
		"name": str(def.get("name", "Birthstone")), "style": str(def.get("style", "shield")), "hue": str(def.get("hue", "ffffff")), "hue2": str(def.get("hue2", "")),
		"emblem": str(def.get("emblem", "gem")), "carat": carat_max(), "cut": 4, "clarity": 4, "inclusions": [], "appraised": true,
		"text": str(def.get("text", "")), "tiers": def.get("tiers", []).duplicate(true), "price": DeepContent.birthstone_price(character_key, worn),
		"keywords": def.get("keywords", {}).duplicate(true)}

static func wearing(stone: Dictionary, other: Dictionary) -> Dictionary:
	## This stone with another's skill on it: what a Doublet is. The four C's, the
	## inclusions and the id stay the stone's own, so a heavy Doublet fires a light gem's
	## skill at its own weight — and a Flawless one reads that skill's Flawless line.
	var copy: Dictionary = stone.duplicate(true)
	copy.skill = str(other.get("skill", ""))
	copy.worn_from = str(other.get("id", ""))
	return copy

static func reference_stone(skill: String) -> Dictionary:
	## A skill as a stone with nothing added: one carat, the poorest cut, perfectly clear and
	## with nothing frozen inside it. Its magnitude is exactly 1.0 and it fires on the bottom
	## rung of its ladder, so every number on its page is the number the pack wrote. It is
	## what the vault shows for a gem the player has seen and does not own — a page about the
	## skill, never a stone anybody has.
	var out: Dictionary = make(skill, 1, 0, DeepContent.clear_index(), [], {"source": "reference"}, "reference_" + skill)
	out.appraised = true
	out.inclusions_revealed = true
	return out

static func is_birthstone(stone: Dictionary) -> bool:
	return bool(stone.get("birthstone", false))

static func haul_tab(stone: Dictionary) -> String:
	## Which part of the haul a stone sits in: "geodes", "gems" (read) or "raw" (still in its rock).
	if is_geode(stone):
		return "geodes"
	return "gems" if bool(stone.get("appraised", false)) else "raw"

static func is_geode(stone: Variant) -> bool:
	## A Geode brought up from a mine: a stone still sealed in its rock, with the recipe of
	## the Geode it is in under `geode`. Down the mine it can only be carried and thrown
	## away; the workshop cracks it, which makes it an ordinary stone and takes the
	## recipe off it.
	return stone is Dictionary and stone.get("geode", null) is Dictionary and not (stone.geode as Dictionary).is_empty()

# --- names and worth -------------------------------------------------------------------

static func name(stone: Dictionary) -> String:
	## "Perfect Flawless 14-carat Barrage": the way a jeweller says it.
	if is_birthstone(stone):
		return str(stone.get("name", "Birthstone"))
	var skill: Dictionary = skill_of(stone)
	return "%s %s %d-carat %s" % [DeepContent.cut_name(int(stone.get("cut", 0))), DeepContent.clarity_name(int(stone.get("clarity", 0))),
		int(stone.get("carat", 1)), str(skill.get("name", stone.get("skill", "stone")))]

static func raw_name(stone: Dictionary) -> String:
	## What an unappraised stone is called: roughly how big and what color, nothing more.
	## Its carat is never said exactly until a loupe has been put to it.
	if is_geode(stone):
		return DeepEconomy.geode_name(stone.geode)
	var color_name: String = str(DeepContent.color(color(stone)).get("name", color(stone)))
	var size: Dictionary = size_class(int(stone.get("carat", 1)))
	## A name that is a thing of its own ("pebble") is said after the color, as one would.
	if bool(size.get("noun", false)):
		return "%s %s" % [color_name, str(size.name).to_lower()]
	return "%s %s stone" % [str(size.name), color_name.to_lower()]

## How big a raw stone looks, half-buried in its rock: a class, never the carat itself.
## `low` is the smallest carat in the class; each class runs up to the next one's `low`.
## The smallest class is named in two (`split`): under `below` carats it is a Pebble, so the
## finds of a shallow mine, nearly all of them this class, still tell a light stone from a
## heavier one. It stays one class all the same: drawn at one size, sold rough at one price.
const SIZE_CLASSES: Array = [
	{"key": "TINY", "name": "Tiny", "low": 1, "shown": 3, "split": {"name": "Pebble", "below": 3, "noun": true}},
	{"key": "SMALL", "name": "Small", "low": 5, "shown": 7},
	{"key": "MEDIUM", "name": "Medium", "low": 10, "shown": 12},
	{"key": "LARGE", "name": "Large", "low": 15, "shown": 17},
	{"key": "HUGE", "name": "Huge", "low": 20, "shown": 24}]

static func size_class(carat: int) -> Dictionary:
	## The class a carat falls in, with `index` into SIZE_CLASSES and a readable `range`.
	var found: int = 0
	for index in range(SIZE_CLASSES.size()):
		if carat >= int(SIZE_CLASSES[index].low):
			found = index
	var entry: Dictionary = SIZE_CLASSES[found].duplicate()
	entry.index = found
	var high: int = int(SIZE_CLASSES[found + 1].low) - 1 if found + 1 < SIZE_CLASSES.size() else -1
	entry.range = ("%d to %d carats" % [int(entry.low), high]) if high > 0 else ("%d carats or more" % int(entry.low))
	## A split class: only its name and its range change. `low` stays the class's own, since
	## the rough price is set by it.
	var split: Dictionary = entry.get("split", {})
	entry.erase("split")
	if not split.is_empty():
		var below: int = int(split.below)
		if carat < below:
			entry.name = str(split.name)
			entry.noun = bool(split.get("noun", false))
			entry.range = "%d to %d carats" % [int(entry.low), below - 1]
		else:
			entry.range = "%d to %d carats" % [below, high]
	return entry

static func size_low(key: String) -> int:
	## The fewest carats a size class ("SMALL") holds; 0 for no class at all.
	for entry in SIZE_CLASSES:
		if str(entry.key) == key:
			return int(entry.low)
	return 0

static func size_name(carat: int) -> String:
	return str(size_class(carat).name)

static func shown_carat(stone: Dictionary) -> int:
	## The carat a stone is drawn at. A raw stone is drawn at its class's size, so two stones
	## of one class look alike and the picture never says more than the name does.
	var carat: int = int(stone.get("carat", 1))
	if stone.has("appraised") and not bool(stone.appraised):
		return mini(int(size_class(carat).shown), carat_max())
	return carat

static func grade_breakdown(stone: Dictionary) -> Dictionary:
	## What each of the four C's (and what is frozen inside, and the skill's own rarity)
	## contributes to the grade, out of 45/20/20/15/8. `grade()` sums these to its score.
	var carat_pts: float = float(int(stone.get("carat", 1))) / float(carat_max()) * 45.0
	var cut_pts: float = float(int(stone.get("cut", 0))) / float(DeepPatterns.STEPS - 1) * 20.0
	## Clarity is scored by how far it sits from Clear on its own side of the ladder, so a
	## Flawless and an Intricate stone both earn the full 20: a perfect-stats stone and a
	## perfect-chaos stone are both jackpots.
	var clear: int = DeepContent.clear_index()
	var clarity_index: int = int(stone.get("clarity", clear))
	var reach: int = maxi(1, (DeepContent.clarities().size() - 1 - clear) if clarity_index > clear else clear)
	var clarity_pts: float = float(absi(clarity_index - clear)) / float(reach) * 20.0
	var inclusion_pts: float = 0.0
	for key in counted_inclusions(stone):
		inclusion_pts += float(INCLUSION_SCORE.get(str(DeepContent.inclusion(str(key)).get("rarity", "COMMON")), 2.0))
	inclusion_pts = minf(15.0, inclusion_pts)
	## A Flawless stone has nothing frozen inside to want: it earns the inclusions' 15 in full,
	## so it never grades under an Included stone of the same carat and cut, and a Flawless
	## Perfect stone of the most carats grades 100.
	if is_flawless(stone):
		inclusion_pts = 15.0
	var skill_pts: float = DeepContent.rarity_score(str(skill_of(stone).get("rarity", "COMMON"))) / 28.0 * 8.0
	return {"carat_pts": carat_pts, "cut_pts": cut_pts, "clarity_pts": clarity_pts, "inclusion_pts": inclusion_pts,
		"skill_pts": skill_pts, "total": carat_pts + cut_pts + clarity_pts + inclusion_pts + skill_pts}

static func grade(stone: Dictionary) -> Dictionary:
	## The number the slot machine shows. 0 to 100, in five tiers.
	var breakdown: Dictionary = grade_breakdown(stone)
	var score: int = clampi(int(round(float(breakdown.total))), 0, 100)
	var thresholds: Dictionary = DeepContent.constant("grade_thresholds", {"FINE": 30, "PRECIOUS": 55, "EXQUISITE": 72, "PEERLESS": 85})
	var tier: String = "ROUGH"
	for candidate in ["FINE", "PRECIOUS", "EXQUISITE", "PEERLESS"]:
		if score >= int(thresholds.get(candidate, 999)):
			tier = candidate
	return {"score": score, "tier": tier, "name": TIER_NAMES[tier], "index": TIERS.find(tier), "breakdown": breakdown}

static func value(stone: Dictionary) -> int:
	## Sell price in gold. Flawless is worth what the far end of the ladder is (Intricate), as
	## the grade scores both ends in full: a stone fired Flawless never loses worth (K7).
	var clear: int = DeepContent.clear_index()
	var base: float = 10.0 + float(int(stone.get("carat", 1))) * 4.0
	base *= 1.0 + float(int(stone.get("cut", 0))) * 0.25
	var away: int = absi(int(stone.get("clarity", clear)) - clear)
	if is_flawless(stone):
		away = maxi(away, clear)
	base *= 1.0 + 0.3 * float(away)
	base *= float(RARITY_VALUE.get(str(skill_of(stone).get("rarity", "COMMON")), 1.0))
	for key in counted_inclusions(stone):
		base *= 1.0 + float(INCLUSION_SCORE.get(str(DeepContent.inclusion(str(key)).get("rarity", "COMMON")), 2.0)) / 20.0
	return maxi(1, int(round(base)))

static func rough_value(stone: Dictionary) -> int:
	## What a buyer gives for a stone nobody has read: he can see its color and judge its
	## size class through the rock, and nothing else, so he pays for the class and takes the
	## rest of the risk. Always well under what the same stone is worth once it is known.
	if is_geode(stone):
		return DeepEconomy.geode_rough(stone)
	var entry: Dictionary = size_class(int(stone.get("carat", 1)))
	var by_size: float = 6.0 + float(entry.low) * 2.2
	return maxi(1, int(round(by_size)))

static func sell_value(stone: Dictionary) -> int:
	## What the merchant's scales pay for it: half its worth once it has been read, and only
	## what its size class is worth while it is still in its rock. The one place that price
	## is worked out, so the number the scales promise is the number the sale pays.
	return value(stone) / 2 if bool(stone.get("appraised", false)) else rough_value(stone)

static func counted_inclusions(stone: Dictionary) -> Array:
	## What a stone's grade and worth count as frozen inside it: its inclusions, and on a Flawless
	## stone those the fire burnt out of it on the way (`burnt`, set by DeepForge.reroll_clarity).
	## Flawless never lowers a stone's grade or worth: it counts at least what it took (K7).
	var held: Array = stone.get("inclusions", []).duplicate()
	if is_flawless(stone):
		held.append_array(stone.get("burnt", []))
	return held

static func inclusion_names(stone: Dictionary) -> Array:
	var out: Array = []
	for key in stone.get("inclusions", []):
		out.append(str(DeepContent.inclusion(str(key)).get("name", key)))
	return out

# --- what the stone does ---------------------------------------------------------------

static func effective(stone: Dictionary, c: Dictionary = {}) -> Dictionary:
	## The ranks the stone really has once its inclusions and its place in the rail speak.
	## `c` may carry carat_bonus (Capstone, Halo), cut_step_bonus (Feather, passives),
	## amplify (Double Down, amplify_next), depth (Fluorescence) and carat_cap (an Assayer).
	var mods: Array = modifiers(stone)
	var clarity: int = clampi(int(stone.get("clarity", 0)) + int(c.get("clarity_bonus", 0)), 0, DeepContent.clarities().size() - 1)
	var clarity_entry: Dictionary = DeepContent.clarity_entry(clarity)
	var carat: int = int(stone.get("carat", 1)) + modifier_sum(mods, "carat") + int(c.get("carat_bonus", 0))
	var depth: int = int(c.get("depth", 0))
	var carat_mult: float = 1.0
	var magnitude_mult: float = 1.0
	var cut_step: int = int(stone.get("cut", 0))
	for m in mods:
		match str(m.get("kind", "")):
			"carat_per_depth":
				if depth > int(m.get("below", 0)):
					carat += (depth - int(m.get("below", 0))) * int(m.get("amount", 1))
			"carat_mult":
				carat_mult *= float(m.get("amount", 1.0))
			"magnitude":
				magnitude_mult *= float(m.get("amount", 1.0))
			"cut_override":
				cut_step = int(m.get("value", 0))
	cut_step += int(clarity_entry.get("cut_step", 0)) + modifier_sum(mods, "cut_step") + int(c.get("cut_step_bonus", 0))
	var dulled: int = maxi(0, int(c.get("dulled", 0)))
	if dulled > 0:
		cut_step = maxi(0, mini(DeepPatterns.STEPS - 1, cut_step) - dulled)
	## An Assayer in the room weighs every gem at no more than its limit, however it got there.
	var weight: float = float(carat) * carat_mult
	var carat_cap: int = int(c.get("carat_cap", 0))
	if carat_cap > 0:
		carat = mini(carat, carat_cap)
		weight = minf(weight, float(carat_cap))
	var magnitude: float = carat_multiplier(weight) * float(clarity_entry.get("magnitude", 1.0)) * magnitude_mult * float(c.get("amplify", 1.0))
	return {"clarity": clarity, "flawless": bool(clarity_entry.get("flawless_line", false)), "carat": carat, "cut_step": maxi(0, cut_step), "magnitude": magnitude, "modifiers": mods,
		"resonance_mult": float(clarity_entry.get("resonance_mult", 1.0)),
		## The magnitude taken apart, factor by factor, for a screen that counts it out.
		"parts": {"weight": weight, "carat": carat_multiplier(weight), "clarity": float(clarity_entry.get("magnitude", 1.0)),
			"inclusions": magnitude_mult, "amplify": float(c.get("amplify", 1.0))}}

## How a number of goes is said out loud, and what the next one after it is called.
const TIMES_OVER: Array = ["once", "twice", "three times", "four times", "five times", "six times",
	"seven times", "eight times", "nine times", "ten times"]
const NEXT_TIME: Array = ["", "a second", "a third", "a fourth", "a fifth", "a sixth", "a seventh",
	"an eighth", "a ninth", "a tenth", "an eleventh"]

static func procs(stone: Dictionary, c: Dictionary = {}) -> Dictionary:
	## How many times over a whole-number effect of this stone happens, and the chance of
	## one more: the carat curve read as procs. Only the effects that cannot take a
	## multiplier use it, so a Cascade on a heavy stone grants more rerolls rather than a
	## fraction of one. See `DeepRules.carat_procs`.
	return DeepRules.carat_procs(float(effective(stone, c).magnitude))

static func procs_matter(stone: Dictionary) -> bool:
	## Whether this skill has anything procs could apply to: an effect that takes no
	## multiplier and was not written flat on purpose. A Strike swells with weight instead
	## and must never be told it fires twice.
	var skill: Dictionary = skill_of(stone)
	var defs: Array = skill.get("effects", []).duplicate(true)
	if is_flawless(stone) and skill.get("flawless", null) is Dictionary:
		defs.append_array(skill.flawless.get("effects", []))
	for def in defs:
		if def is Dictionary and not def.has("scale") and not str(def.get("kind", "damage")) in DeepRules.SCALED_BY_DEFAULT:
			return true
	return false

static func magnitude_matters(stone: Dictionary) -> bool:
	## Whether the carat multiplier is worth saying out loud: something this skill does is
	## scaled by it. A skill made only of whole-number effects takes procs instead, and a
	## "x3.4" written next to its text would be a number that touches nothing.
	if is_birthstone(stone):
		return false
	var skill: Dictionary = skill_of(stone)
	var defs: Array = skill.get("effects", []).duplicate(true)
	if is_flawless(stone) and skill.get("flawless", null) is Dictionary:
		defs.append_array(skill.flawless.get("effects", []))
	for def in defs:
		if not def is Dictionary:
			continue
		var kind: String = str(def.get("kind", "damage"))
		if str(def.get("scale", "carat" if kind in DeepRules.SCALED_BY_DEFAULT else "none")) == "carat":
			return true
	return false

static func proc_lines(stone: Dictionary, c: Dictionary = {}) -> Array:
	## What weight buys a stone whose effect cannot be a fraction, in words: one line for
	## what is certain, one for what is only likely. A stone light enough to do its one
	## thing once says nothing at all.
	if is_birthstone(stone) or not procs_matter(stone):
		return []
	var p: Dictionary = procs(stone, c)
	var times: int = int(p.procs)
	var chance: int = int(p.chance)
	var out: Array = []
	if times > 1:
		var spoken: String = str(TIMES_OVER[mini(times - 1, TIMES_OVER.size() - 1)])
		out.append({"sure": true, "text": "%s%s over, for its weight." % [spoken.substr(0, 1).to_upper(), spoken.substr(1)]})
	if chance > 0:
		out.append({"sure": false, "text": "%d%% chance of %s." % [chance, "twice over" if times == 1 else str(NEXT_TIME[mini(times, NEXT_TIME.size() - 1)])]})
	return out

static func weight_carried(stone: Dictionary) -> bool:
	## A gem whose weight rides on the skills it fires rather than on a number of its own: a
	## Black Opal plays every skill it absorbed as a stone at its own four C's.
	for def in skill_of(stone).get("effects", []):
		if def is Dictionary and str(def.get("kind", "")) == "absorbed":
			return true
	return false

static func weight_note(stone: Dictionary, c: Dictionary = {}) -> String:
	## What weight does for a Transcendent, in words, where no multiplier or proc line says it:
	## a Gemini, a Certainty and a Black Opal's own effect count exactly (see test_stones), so a
	## heavy one says so instead of looking as if its bonus were missing. Empty for any other gem.
	if is_birthstone(stone) or not is_transcendent(stone):
		return ""
	if weight_carried(stone):
		var mult: float = float(effective(stone, c).magnitude)
		var shown: String = ("%.2f" % mult).rstrip("0").rstrip(".")
		return "Every skill it absorbed fires at its weight: ×%s, or more goes where a number cannot be a fraction." % shown
	if magnitude_matters(stone) or procs_matter(stone):
		return ""
	return "Its weight changes nothing it does: what it counts is exact."

static func text(stone: Dictionary, c: Dictionary = {}) -> String:
	## The skill's card text with this stone's Cut (and, for a multiplier, its weight) written into it.
	var skill: Dictionary = skill_of(stone)
	var eff: Dictionary = effective(stone, c)
	return DeepRules.fill(str(skill.get("text", "")), skill.get("numbers", {}), int(eff.cut_step), float(eff.magnitude))

static func flawless_text(stone: Dictionary, c: Dictionary = {}) -> String:
	var skill: Dictionary = skill_of(stone)
	if not skill.get("flawless", null) is Dictionary:
		return ""
	var eff: Dictionary = effective(stone, c)
	return DeepRules.fill(str(skill.flawless.get("text", "")), skill.get("numbers", {}), int(eff.cut_step), float(eff.magnitude))

static func apply_lens(hand: Array, mode: String) -> Array:
	var out: Array = hand.duplicate(true)
	match mode:
		"low_as_high":
			var low_index: int = -1
			var high: int = 0
			for index in range(out.size()):
				var roll: Dictionary = out[index]
				if str(roll.get("kind", "plain")) in ["wild", "blank"]:
					continue
				high = maxi(high, int(roll.value))
				if low_index < 0 or int(roll.value) < int(out[low_index].value):
					low_index = index
			if low_index >= 0:
				out[low_index].value = high
		"ones_wild":
			for roll in out:
				if int(roll.get("value", 0)) == 1 and str(roll.get("kind", "plain")) == "plain":
					roll.kind = "wild"
		"held_twice":
			for roll in out:
				if DeepDice.held_for_patterns(roll):
					roll.twinned = true
	return out

static func apply_flawless(defs: Array, flawless: Dictionary) -> Array:
	var out: Array = defs.duplicate(true)
	for change in flawless.get("modify", []):
		if not change is Dictionary:
			continue
		var index: int = int(change.get("effect", 0))
		if index < 0 or index >= out.size():
			continue
		var def: Dictionary = out[index]
		for field in DeepRules.EFFECT_OPTIONS + ["amount", "repeat"]:
			if change.has(field):
				def[field] = change[field]
		if change.has("target"):
			def.target = str(change.target)
		if change.has("kind"):
			def.kind = str(change.kind)
		if change.has("scale"):
			def.scale = str(change.scale)
		if change.has("mult"):
			def.amount = {"op": "*", "args": [def.get("amount", {"const": 0}), {"const": int(change.mult)}]}
		if change.has("add"):
			def.amount = {"op": "+", "args": [def.get("amount", {"const": 0}), {"const": int(change.add)}]}
		if change.has("repeat_add"):
			def.repeat = {"op": "+", "args": [def.get("repeat", {"const": 1}), {"const": int(change.repeat_add)}]}
		if change.has("splash"):
			def.splash = int(change.splash)
	for extra in flawless.get("effects", []):
		if extra is Dictionary:
			## Marked as the line's own, so the screen can play it after the gem's.
			var added: Dictionary = extra.duplicate(true)
			added.flawless = true
			out.append(added)
	return out

static func flawless_now(unit: Dictionary, stone: Dictionary) -> bool:
	## Whether a stone on this rail is Flawless at this moment: by its own clarity, or by what a
	## Polish has raised it to this fight.
	if is_flawless(stone):
		return true
	var raised: int = int(unit.get("gem_buffs", {}).get(str(stone.get("id", "")), {}).get("clarity", 0))
	return raised > 0 and int(stone.get("clarity", 0)) + raised >= DeepContent.clarity_index("FLAWLESS")

static func rolls_of(hand: Array, ids: Array) -> Array:
	## The rolls behind a list of die ids, each one only once however often it was named.
	var out: Array = []
	var seen: Dictionary = {}
	for id in ids:
		if seen.has(str(id)):
			continue
		for roll in hand:
			if str(roll.get("die_id", "")) == str(id):
				seen[str(id)] = true
				out.append(roll)
				break
	return out

static func evaluate(stone: Dictionary, hand: Array, c: Dictionary = {}) -> Dictionary:
	## What this stone does to this hand. `c` is the rail context: unit, resonance,
	## previous_fired, previous_amount, amplify, cut_step_bonus, carat_bonus, depth, turn,
	## party, socket, retrigger, force_fire. Pure: nothing is changed.
	var skill: Dictionary = skill_of(stone)
	if skill.is_empty():
		return {"active": false, "reason": "unknown skill", "dice": [], "effects": [], "fires": 0}
	var eff: Dictionary = effective(stone, c)
	var mods: Array = eff.modifiers
	var working: Array = hand
	for m in mods:
		if str(m.get("kind", "")) == "lens":
			working = apply_lens(working, str(m.get("mode", "")))
	## The hand is read for this gem in particular: the dice that would do it the most good
	## come first in everything the trigger picks from.
	var wearing: Array = colors(stone, str(c.get("socket", "")))
	var a: Dictionary = DeepHand.analyze(working, wearing)
	DeepHand.both_parities(a, int(c.get("unit", {}).get("parity_both", 0)))
	var trigger: Dictionary = skill.get("trigger", {"kind": "always"})
	var trig: Dictionary = DeepPatterns.evaluate(trigger, eff.cut_step, a, {"resonance": int(c.get("resonance", 0)), "pyrite": DeepRules.pyrite(c.get("unit", {})), "fizzles": int(c.get("fizzles", 0)), "kills": int(c.get("kills", 0))})
	if not trig.active and (has_modifier(mods, "always_fires") or bool(c.get("force_fire", false))):
		trig.active = true
		trig.forced = true
		trig.dice = DeepHand.matching(a, func(_v: int) -> bool: return true)
		trig.value = int(a.get("best_set", {}).get("value", a.get("high", 0)))
		trig.count = maxi(1, int(a.get("best_set", {}).get("count", 1)))
		trig.erase("reason")
	for m in mods:
		if str(m.get("kind", "")) == "fizzle_on_value" and trig.active:
			var forbidden: int = int(m.get("value", 1))
			if not DeepHand.matching(a, func(v: int) -> bool: return v == forbidden).is_empty() and a.get("ids_by_value", {}).has(forbidden):
				trig.active = false
				trig.reason = "%s: a %d showed." % [str(DeepContent.inclusion(str(m.inclusion)).get("name", "Fracture")), forbidden]
	var result: Dictionary = {"active": bool(trig.active), "reason": str(trig.get("reason", "")), "dice": trig.get("dice", []),
		"trigger": trig, "cut_step": eff.cut_step, "carat": eff.carat, "magnitude": eff.magnitude, "analysis": a,
		"effects": [], "fires": 1 if trig.active else 0, "hp_cost": 0, "resonance_gain": 0,
		"next_cut_step": modifier_sum(mods, "next_cut_step"),
		"colors": wearing, "skill": str(stone.get("skill", "")), "stone_id": str(stone.get("id", "")), "die_boost": 1.0}
	if not trig.active:
		return result
	## What the dice themselves are made of. A material that answers to this gem color is
	## half again as strong, and they multiply: two Rubies on a red gem is 2.25x.
	var fired: Array = rolls_of(working, trig.get("dice", []))
	var boost: float = DeepDice.strength(fired, wearing)
	var magnitude: float = eff.magnitude * boost
	result.die_boost = boost
	result.magnitude = magnitude
	result.parts = eff.parts
	## What each die it read showed, as this gem saw it (through a lens, if it wears one).
	result.read = fired.map(func(r: Dictionary) -> Dictionary: return {"id": str(r.get("die_id", "")), "value": int(r.get("value", 0)), "material": str(r.get("material", ""))})
	var tc: Dictionary = {"a": a, "trig": trig, "unit": c.get("unit", {}), "resonance": int(c.get("resonance", 0)),
		"previous_amount": int(c.get("previous_amount", 0)), "carat": eff.carat, "cut": eff.cut_step,
		"clarity": int(eff.clarity), "enemy_poison": int(c.get("enemy_poison", 0)), "fizzles": int(c.get("fizzles", 0)), "depth": int(c.get("depth", 0)), "turn": int(c.get("turn", 0)), "party": int(c.get("party", 1)),
		"run_fires": int(c.get("run_fires", 0)), "run_kills": int(c.get("run_kills", 0)), "run_breaks": int(c.get("run_breaks", 0))}
	var defs: Array = skill.get("effects", []).duplicate(true)
	## A Flawless line may ask for a condition (`when`): out of it, the stone is only heavy and
	## bright. `x` is the line's own multiplier, kept apart so the count can lay it down last.
	var line: Dictionary = skill.get("flawless", {}) if bool(eff.flawless) and skill.get("flawless", null) is Dictionary else {}
	var line_on: bool = not line.is_empty() and (not line.has("when") or DeepRules.amount(line.when, tc) != 0)
	var flawless_x: int = maxi(1, int(line.get("x", 1))) if line_on else 1
	if line_on:
		defs = apply_flawless(defs, line)
	for def in defs:
		if def is Dictionary:
			var doubled: bool = flawless_x > 1 and not bool(def.get("flawless", false))
			## The line's x goes on with the carat, so the floor is taken once over the whole figure.
			var by_weight: bool = doubled and str(def.get("scale", "carat" if str(def.get("kind", "damage")) in DeepRules.SCALED_BY_DEFAULT else "none")) == "carat"
			var resolved: Dictionary = DeepRules.resolve_effect(def, tc, magnitude * flawless_x if by_weight else magnitude)
			if doubled and not by_weight:
				resolved.amount = DeepRules.sat_mul(int(resolved.amount), flawless_x)
			## A Flawless Stake's most it may stake grows with the carat curve alone (100 at one
			## carat, 1,000 at twenty-four); what each Pyrite buys stays a flat percent.
			if def.has("all_in"):
				resolved.stake_cap = DeepRules.sat_floor(float(int(def.all_in)) * float(eff.parts.get("carat", 1.0)))
			result.effects.append(resolved)
	if line_on:
		result.flawless = {"on": true, "x": flawless_x, "quiet": bool(line.get("quiet", false)), "note_kills": bool(line.get("note_kills", false))}
		if flawless_x > 1:
			result.parts = eff.parts.duplicate()
			result.parts.flawless = flawless_x
	var per_die: int = modifier_sum(mods, "per_die_damage")
	if per_die > 0:
		for effect in result.effects:
			if str(effect.kind) == "damage":
				effect.amount += per_die * trig.get("dice", []).size()
	for m in mods:
		if str(m.get("kind", "")) == "rider":
			for def in m.get("effects", []):
				if def is Dictionary:
					var rider: Dictionary = DeepRules.resolve_effect(def, tc, magnitude)
					rider.inclusion = str(m.inclusion)
					result.effects.append(rider)
	result.hp_cost = modifier_sum(mods, "hp_cost")
	## Clarity is what a stone gives back to the rail: a Pristine stone rings twice as loud
	## as it fires, a Flawless one three times.
	## A Shiny face rings once more for every gem it helped light.
	result.resonance_gain = int(round(float(1 + modifier_sum(mods, "resonance_bonus") + DeepDice.shiny_count(fired)) * float(eff.resonance_mult)))
	if not bool(c.get("retrigger", false)):
		if has_modifier(mods, "fires_twice"):
			result.fires += 1
		if has_modifier(mods, "retrigger_if_previous_fired") and bool(c.get("previous_fired", false)):
			result.fires += 1
	return result

static func total_amount(evaluation: Dictionary, kinds: Array = ["damage", "block", "heal"]) -> int:
	## The headline number of an evaluation: what Echo repeats and the forecast sums.
	## An amount written as a share of what each target has (`of_target`, a Shelter's block) or of
	## what its owner holds (`of_status`, a Bash's Block) is a percentage until it lands, not a
	## number, so it is left out.
	var total: int = 0
	for effect in evaluation.get("effects", []):
		if str(effect.kind) in kinds and not effect.has("of_target") and not effect.has("of_status"):
			## A Barrage's hits each count for what they land (`DeepRules.effect_total`).
			total += DeepRules.effect_total(effect)
	return total

static func sealed(stone: Dictionary) -> Dictionary:
	## A raw stone as a guest sees it: size and color, nothing that a loupe would tell.
	var copy: Dictionary = stone.duplicate(true)
	if not bool(copy.get("appraised", false)):
		copy.cut = -1
		copy.clarity = -1
		if not bool(copy.get("inclusions_revealed", false)):
			copy.inclusions = []
	return copy
