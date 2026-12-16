class_name DeepPresets
extends RefCounted
## Loadout presets (X3, December 15, 2026; docs/ODDITIES_DEC14.md): up to three socket setups
## saved for each delver, switched in one press at home.
##
## A preset is what the loadout itself keeps: which stone (by skill: the vault holds one of
## each) sits in which open socket, and the Birthstone worn. The dice are the delver's own five
## and never change, so a preset has none. Kept in the profile as
##   characters.<key>.presets = [ {rail: [skill | null, ...], birthstone: key, saved: unix}, ... ]
## three entries, an empty dictionary for an empty slot. A profile from before presets has no
## such field and reads as three empty slots; nothing is written until one is saved.
##
## Switching goes through the loadout's own door (`DeepProfile.set_rail`): a stone is only set
## where the socket shows it (`DeepStone.fits`), within the delver's carat cap, one opal or
## Transcendent at most, in a socket that is open, and only while the vault still holds a stone
## of that skill. Whatever cannot be set is left empty and said (`apply`'s `missing` and
## `refused`); the preset itself is kept as it was saved, so a stone of that skill found later
## fills it again.

const SLOTS: int = 3

static func all(profile: Dictionary, character_key: String) -> Array:
	## The delver's three slots, each a preset or {} for an empty one. Read only: a damaged or
	## missing field reads as empty slots.
	var record: Variant = profile.get("characters", {}).get(character_key, {})
	var kept: Variant = record.get("presets", []) if record is Dictionary else []
	var out: Array = []
	for slot in range(SLOTS):
		var entry: Variant = kept[slot] if kept is Array and slot < (kept as Array).size() else {}
		out.append(_clean(entry))
	return out

static func at(profile: Dictionary, character_key: String, slot: int) -> Dictionary:
	if slot < 0 or slot >= SLOTS:
		return {}
	return all(profile, character_key)[slot]

static func is_empty_slot(profile: Dictionary, character_key: String, slot: int) -> bool:
	return at(profile, character_key, slot).is_empty()

static func _clean(entry: Variant) -> Dictionary:
	## A preset as it may be read: {rail: [String | null], birthstone: String, saved: int}, or {}.
	if not entry is Dictionary or not (entry as Dictionary).get("rail", null) is Array:
		return {}
	var rail: Array = []
	for skill in entry.rail:
		rail.append(str(skill) if skill is String and not str(skill).is_empty() else null)
	return {"rail": rail, "birthstone": str(entry.get("birthstone", "")) if entry.get("birthstone", "") is String else "", "saved": int(entry.get("saved", 0))}

static func stones(preset: Dictionary) -> int:
	## How many stones a preset sets.
	var count: int = 0
	for skill in preset.get("rail", []):
		if skill is String:
			count += 1
	return count

static func save_refusal(profile: Dictionary, character_key: String, slot: int) -> String:
	## Why the loadout as it stands cannot be saved into this slot, or "".
	var record: Variant = profile.get("characters", {}).get(character_key, {})
	if not record is Dictionary or not bool(record.get("unlocked", false)):
		return "that delver has not joined the workshop"
	if slot < 0 or slot >= SLOTS:
		return "there is no such preset"
	if stones(current(profile, character_key)) == 0:
		return "set a stone first: there is nothing to save"
	return ""

static func current(profile: Dictionary, character_key: String) -> Dictionary:
	## The loadout as it stands, as a preset would keep it: the open sockets' stones (only
	## those the vault still holds) and the Birthstone worn.
	var record: Dictionary = profile.get("characters", {}).get(character_key, {})
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	var rail: Array = []
	var held: Array = record.get("rail", []) if record.get("rail", []) is Array else []
	for index in range(sockets.size()):
		var skill: Variant = held[index] if index < held.size() else null
		var set_here: bool = skill is String and DeepProfile.fillable_socket(profile, character_key, index) and not DeepProfile.owned(profile, str(skill)).is_empty()
		rail.append(str(skill) if set_here else null)
	return {"rail": rail, "birthstone": DeepProfile.worn_birthstone(profile, character_key)}

static func save(profile: Dictionary, character_key: String, slot: int) -> String:
	## Keeps the loadout as it stands in this slot, over whatever it held. Returns why not, or "".
	var why: String = save_refusal(profile, character_key, slot)
	if not why.is_empty():
		return why
	var record: Dictionary = profile.characters[character_key]
	var kept: Array = all(profile, character_key)
	var preset: Dictionary = current(profile, character_key)
	preset.saved = int(Time.get_unix_time_from_system())
	kept[slot] = preset
	record.presets = kept
	return ""

static func missing(profile: Dictionary, character_key: String, slot: int) -> Array:
	## The skills a preset sets that the vault no longer holds (sold, given up, lost).
	var out: Array = []
	for skill in at(profile, character_key, slot).get("rail", []):
		if skill is String and DeepProfile.owned(profile, str(skill)).is_empty():
			out.append(str(skill))
	return out

static func in_use(profile: Dictionary, character_key: String) -> int:
	## The slot whose preset is exactly the loadout as it stands (its stones in their sockets
	## and its Birthstone), or -1. The first, if two are alike.
	## A stone the vault no longer holds counts as the empty socket it now leaves, so a preset
	## switched to with a stone missing still reads as the one in use.
	var now: Dictionary = current(profile, character_key)
	for slot in range(SLOTS):
		var preset: Dictionary = at(profile, character_key, slot)
		if preset.is_empty():
			continue
		var held: Array = preset.rail.map(func(skill: Variant) -> Variant:
			return skill if skill is String and not DeepProfile.owned(profile, str(skill)).is_empty() else null)
		if _same_rail(held, now.rail) and str(preset.birthstone) == str(now.birthstone):
			return slot
	return -1

static func _same_rail(a: Array, b: Array) -> bool:
	for index in range(maxi(a.size(), b.size())):
		var left: Variant = a[index] if index < a.size() else null
		var right: Variant = b[index] if index < b.size() else null
		if (left is String) != (right is String) or (left is String and str(left) != str(right)):
			return false
	return true

static func apply(profile: Dictionary, character_key: String, slot: int) -> Dictionary:
	## Puts the preset on the delver: every open socket emptied, then each of its stones set
	## through the loadout's own rules, and its Birthstone worn if they own it. What cannot be
	## set is left empty. {ok, error, set: [socket indices set], changed: [socket indices whose
	## stone is not what it was], missing: [skills no longer held], refused: [{skill, socket,
	## why}], birthstone: bool (the Birthstone changed)}.
	var out: Dictionary = {"ok": false, "error": "", "set": [], "changed": [], "missing": [], "refused": [], "birthstone": false}
	var record: Variant = profile.get("characters", {}).get(character_key, {})
	if not record is Dictionary or not bool(record.get("unlocked", false)):
		out.error = "that delver has not joined the workshop"
		return out
	var preset: Dictionary = at(profile, character_key, slot)
	if preset.is_empty():
		out.error = "that preset is empty: save the sockets into it first"
		return out
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	var before: Array = (record.get("rail", []) as Array).duplicate() if record.get("rail", []) is Array else []
	for index in range(sockets.size()):
		if DeepProfile.fillable_socket(profile, character_key, index):
			DeepProfile.set_rail(profile, character_key, index, null)
	var placed: Dictionary = {}
	for index in range(mini(preset.rail.size(), sockets.size())):
		var skill: Variant = preset.rail[index]
		if not skill is String:
			continue
		if placed.has(str(skill)):
			## (Never two of one stone on a rail: a hand-edited preset keeps its first.)
			continue
		if DeepProfile.owned(profile, str(skill)).is_empty():
			out.missing.append(str(skill))
			continue
		var why: String = DeepProfile.set_rail(profile, character_key, index, str(skill))
		if why.is_empty():
			placed[str(skill)] = true
			out.set.append(index)
		else:
			out.refused.append({"skill": str(skill), "socket": index, "why": why})
	var after: Array = profile.characters[character_key].get("rail", [])
	for index in range(sockets.size()):
		var was: Variant = before[index] if index < before.size() else null
		var now: Variant = after[index] if index < after.size() else null
		if str(was) != str(now) and (was is String or now is String):
			out.changed.append(index)
	var wear: String = str(preset.get("birthstone", ""))
	if wear != DeepProfile.worn_birthstone(profile, character_key) and DeepProfile.owns_birthstone(profile, character_key, wear):
		if DeepProfile.wear_birthstone(profile, character_key, wear).is_empty():
			out.birthstone = true
	out.ok = true
	return out
