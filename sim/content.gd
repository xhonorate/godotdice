class_name DeepContent
extends RefCounted
## The content pack: every skill, inclusion, die, character, creature, mine and oddity, as data.
##
## The pack is one JSON file. It is loaded once and read everywhere through the accessors
## here, and `validate()` is the same check the studio runs as an author types. A rule the
## build does not know is a validation error, never a crash at the table.

const PATH: String = "res://content/deep_cut.json"
const color_KEYS: Array = ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE"]
## A Rainbow socket shows every color, opal included. Sockets are written as one color
## ("RED"), two colors with a slash ("GREEN/VIOLET", a two-tone socket showing either), or
## "RAINBOW". Down the mine any gem sits in any socket; a socket that shows the gem's color
## lights, and only a lit gem rings Resonance when it fires; the loadout at home only
## sets a gem in a socket that shows it. An older save or pack wrote "ANY" for a Rainbow.
const SOCKET_RAINBOW: String = "RAINBOW"
const SOCKET_ANY: String = SOCKET_RAINBOW
const SOCKET_LEGACY_ANY: String = "ANY"
## A rider sits in no socket at all: it fires in none, and no socket lights for it.
const SOCKET_NONE: String = ""
## Opal is the seventh color, and the only one no socket is ever cut for. An opal skill
## counts as none of the six by itself, so only a Rainbow socket shows it and the loadout
## sets it nowhere else. Nothing in the rock offers one: they come out of a hoard.
const OPAL: String = "OPAL"
## The colors a skill may wear. Sockets and mine leanings still speak only of the six.
const SKILL_COLORS: Array = ["RED", "BLUE", "GREEN", "VIOLET", "GOLD", "WHITE", "OPAL"]
## The cuts a Birthstone may wear. Each is drawn as its own solid, outside the six colors.
const BIRTHSTONE_STYLES: Array = ["shield", "marquise", "step", "briolette", "checkerboard", "heptagon",
	"tower", "spearhead", "cushion", "fan", "dart", "octagon", "pill", "drop", "cameo", "lozenge", "lucky_star", "card"]
const INCLUSION_CLASSES: Array = ["PINPOINT", "LENS", "FEATHER", "FRACTURE", "STAR"]
const RARITIES: Array = ["COMMON", "UNCOMMON", "RARE", "LEGENDARY", "MYTHIC", "TRANSCENDENT"]
## The rarity above Mythic. Nothing rolls one: a Transcendent is only ever made, at an altar,
## and the game keeps it out of every list until the player has made it. See DeepAltar.
const TRANSCENDENT: String = "TRANSCENDENT"
## The cuts a Transcendent may name for itself, each its own solid, outside the six colors
## and outside the Birthstones' too. The two opals keep the cabochon every opal wears.
const TRANSCENDENT_CUTS: Array = ["kite", "pentagon", "hourglass", "keystone", "crown", "plumb", "hexagram", "twin_rhomb", "leaf"]
const CHAMBER_KINDS: Array = ["fight", "elite", "vein", "oddity", "merchant", "smithy", "carver", "well", "altar", "rest_stop", "gemcutter"]
const PASSIVE_KINDS: Array = ["none", "extra_reroll", "first_gem_cut_step", "heal_on_fizzle",
	"heal_resonance_per_unused_reroll", "block_per_hit", "heal_on_poison_tick", "free_flip", "free_reroll_value", "pot_share",
	"all_or_nothing"]
const GIMMICKS: Array = ["", "steal_high_die", "block_from_high", "reflect_zero_resonance", "cloud_socket", "split_on_big_hit",
	"steal_gold", "gift_rerolls", "poison_immune", "bury_socket", "mirror_last_gem", "roll_for_you", "regrow"]
## What a creature is, as well as what it rolls for: the traits it carries into every fight
## (`traits`, a dictionary of trait to amount or true), which a phase may add to or take away.
## The old single `gimmick` is read as one of these. See docs/BESTIARY.md.
const TRAITS: Array = GIMMICKS + ["steadfast", "sturdy", "backlash", "flee", "rising", "escalate", "aura", "spikes",
	"regen_with_escorts", "shielded_by_escorts", "regrow_escorts", "reroll_drain", "reroll_scorch", "punish_straight", "drops_stone",
	"carat_cap", "resonance_damp", "color_strength", "regenerating", "waterlogged", "hydra", "countdown_reset", "taunt",
	"acid_armour", "reroll_all", "numb_low", "numb_high", "numb_small", "set_toll", "jagged",
	"venomous", "molten", "wrathful", "leeching"]
## The named traits (owner, November 18, 2026): one set that the Rift rolls for what it
## remembers, the Champions hazard gives an elite, and a boss takes as it rises. Each is worn
## on the body (view/creatures/creature_wear.gd) and, rolled, goes in the creature's name.
## Jagged joined on November 13, 2026 (W4); Venomous, Molten, Wrathful and Leeching on the 18th.
const REMEMBERED_TRAITS: Array = ["steadfast", "sturdy", "split_on_big_hit", "jagged", "venomous", "molten", "wrathful", "leeching"]
## What each of those is called where a player reads it.
const REMEMBERED_NAMES: Dictionary = {"steadfast": "Steadfast", "sturdy": "Sturdy", "split_on_big_hit": "Splits", "jagged": "Jagged",
	"venomous": "Venomous", "molten": "Molten", "wrathful": "Wrathful", "leeching": "Leeching"}
## What a rolled trait is worth: a Sturdy's share of its health a blow, the health a Jagged
## one costs, a Venomous or Molten one's share of a face's damage, a Wrathful one's Strength a blow.
const REMEMBERED_VALUES: Dictionary = {"steadfast": true, "sturdy": 25, "split_on_big_hit": true, "jagged": 1,
	"venomous": 25, "molten": 25, "wrathful": 1, "leeching": true}
## The status a Venomous or a Molten creature's blows lay as well.
const RIDERS: Dictionary = {"venomous": "poison", "molten": "burn"}

static func trait_name(key: String) -> String:
	return str(REMEMBERED_NAMES.get(key, key.capitalize()))

static func roll_trait(rng: RandomNumberGenerator, has: Array) -> String:
	## One named trait a creature does not already have, or "" when it has them all.
	var pool: Array = REMEMBERED_TRAITS.filter(func(key: String) -> bool: return not has.has(key))
	if pool.is_empty():
		return ""
	return str(DeepRng.pick(rng, pool))

static var _pack: Dictionary = {}
static var _path: String = PATH

static func pack() -> Dictionary:
	if _pack.is_empty():
		_pack = load_file(_path)
	return _pack

static func set_pack(loaded: Dictionary) -> void:
	_pack = loaded

static func use_path(path: String) -> void:
	_path = path
	_pack = {}

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("content pack missing: " + path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("content pack is not a JSON object: " + path)
		return {}
	return parsed

static func section(name: String) -> Dictionary:
	var found: Variant = pack().get(name, {})
	return found if found is Dictionary else {}

static func entry(section_name: String, key: String) -> Dictionary:
	var found: Variant = section(section_name).get(key, {})
	return found if found is Dictionary else {}

static func skill(key: String) -> Dictionary: return entry("skills", key)
static func inclusion(key: String) -> Dictionary: return entry("inclusions", key)
static func die(key: String) -> Dictionary: return entry("dice", key)
static func pattern(key: String) -> Dictionary: return entry("patterns", key.to_upper())
static func etching(key: String) -> Dictionary: return entry("etchings", key.to_upper())
static func material(key: String) -> Dictionary: return entry("materials", key.to_upper())
static func character(key: String) -> Dictionary: return entry("characters", key)

# --- Birthstones ------------------------------------------------------------------------------
##
## Every delver has a first Birthstone (`birthstone`) and may have others bought with gold
## (`variants`, each with a `key` and a `price`). A stone is named by its delver and its key;
## the first one's key is "". One is worn for a whole run and nothing else about the delver
## changes with it (docs/CHARACTERS.md).

static func birthstone_variants(character_key: String) -> Array:
	var listed: Variant = character(character_key).get("variants", [])
	return listed if listed is Array else []

static func birthstone_keys(character_key: String) -> Array:
	## Every Birthstone this delver can wear, the first ("") first, then the variants in order.
	var keys: Array = [""]
	for variant in birthstone_variants(character_key):
		if variant is Dictionary and not str(variant.get("key", "")).is_empty():
			keys.append(str(variant.key))
	return keys

static func birthstone_key(character_key: String, key: String) -> String:
	## The key as this delver knows it: "" for the first stone and for one that is not theirs.
	return key if not key.is_empty() and birthstone_keys(character_key).has(key) else ""

static func birthstone_def(character_key: String, key: String = "") -> Dictionary:
	## The Birthstone itself: the delver's first, or the variant of theirs with this key.
	if not key.is_empty():
		for variant in birthstone_variants(character_key):
			if variant is Dictionary and str(variant.get("key", "")) == key:
				return variant
	var first: Variant = character(character_key).get("birthstone", {})
	return first if first is Dictionary else {}

static func birthstone_price(character_key: String, key: String) -> int:
	## What a variant costs in gold; the first stone costs nothing.
	return int(birthstone_def(character_key, key).get("price", 0)) if not birthstone_key(character_key, key).is_empty() else 0

static func birthstone_owner(key: String) -> String:
	## Whose variant this is, or "".
	if key.is_empty():
		return ""
	for character_key in section("characters"):
		if birthstone_keys(str(character_key)).has(key):
			return str(character_key)
	return ""

static func all_birthstones() -> Array:
	## Every Birthstone in the pack as [delver, key], in unlock order, each delver's first stone first.
	var out: Array = []
	for character_key in characters_in_unlock_order():
		for key in birthstone_keys(str(character_key)):
			out.append([str(character_key), str(key)])
	return out
static func creature(key: String) -> Dictionary: return entry("creatures", key)
static func mine(key: String) -> Dictionary: return entry("mines", key)
static func oddity(key: String) -> Dictionary: return entry("oddities", key)
static func boon(key: String) -> Dictionary: return entry("boons", key)
static func color(key: String) -> Dictionary: return entry("colors", key)

static func is_rainbow(socket: String) -> bool:
	## Whether a socket shows every color (an older save wrote it as ANY).
	return socket == SOCKET_RAINBOW or socket == SOCKET_LEGACY_ANY

static func socket_colors(socket: String) -> Array:
	## The colors a socket shows: one, two for a two-tone socket, or all six for a Rainbow.
	## A rider's no-socket shows none.
	if is_rainbow(socket):
		return color_KEYS.duplicate()
	var out: Array = []
	for part in socket.split("/"):
		var key: String = str(part).strip_edges()
		if key in color_KEYS and not out.has(key):
			out.append(key)
	return out

static func socket_shows_opal(socket: String) -> bool:
	## Only a Rainbow socket shows an opal.
	return is_rainbow(socket)

static func socket_name(socket: String) -> String:
	## What the screens call a socket: "Rainbow", "Red", "Green/Violet".
	if is_rainbow(socket):
		return "Rainbow"
	if socket == SOCKET_NONE:
		return "No socket"
	var names: Array = []
	for key in socket_colors(socket):
		names.append(str(color(key).get("name", key.capitalize())))
	return "/".join(names) if not names.is_empty() else socket.capitalize()

static func socket_is_valid(socket: String) -> bool:
	if is_rainbow(socket):
		return true
	var parts: Array = socket.split("/")
	if parts.size() < 1 or parts.size() > 2:
		return false
	for part in parts:
		if not str(part) in color_KEYS:
			return false
	return parts.size() == 1 or parts[0] != parts[1]

## The Hazard ladder past the Rift (docs/HAZARDS.md), in order: a run on tier N carries the
## first N of them.
static func hazard_tiers() -> Array:
	var found: Variant = pack().get("hazard_tiers", [])
	return found if found is Array else []

static func hazard_max() -> int:
	return mini(int(constant("hazard_max", 20)), hazard_tiers().size())

static func hazard_tier(tier: int) -> Dictionary:
	## The hazard tier `tier` adds (the first is 1), or {} past either end of the ladder.
	var tiers: Array = hazard_tiers()
	return tiers[tier - 1] if tier >= 1 and tier <= tiers.size() and tiers[tier - 1] is Dictionary else {}

static func hazard_keys(tier: int) -> Array:
	## Every hazard a run on this tier carries.
	var out: Array = []
	for index in range(mini(maxi(0, tier), hazard_max())):
		out.append(str(hazard_tiers()[index].get("key", "")))
	return out

static func hazard_param(key: String, name: String, fallback: Variant) -> Variant:
	## One of a hazard's numbers, as the pack writes it.
	for found in hazard_tiers():
		if found is Dictionary and str(found.get("key", "")) == key:
			var params: Variant = found.get("params", {})
			return params.get(name, fallback) if params is Dictionary else fallback
	return fallback

static func constant(name: String, fallback: Variant) -> Variant:
	var constants: Variant = pack().get("constants", {})
	if constants is Dictionary and constants.has(name):
		return constants[name]
	return fallback

static func law(key: String) -> Dictionary:
	## A keystone's law (December 8, 2026, docs/RUN_SHAPE.md "Keystones and laws"): one rule that
	## binds players and creatures alike. {} for none.
	return entry("laws", key)

static func law_number(key: String, name: String, fallback: int) -> int:
	## A number a law is written with (Seep's percent, Rot's share), or the fallback.
	var def: Dictionary = law(key)
	return int(def.get(name, fallback)) if def.has(name) else fallback

static func law_text(key: String) -> String:
	## A law's one sentence, its numbers written in ("{pct}" reads the law's `pct`).
	var def: Dictionary = law(key)
	var text: String = str(def.get("text", ""))
	for field in def:
		if def[field] is float or def[field] is int:
			text = text.replace("{%s}" % str(field), str(int(def[field])))
	return text

static func keystone(mine_key: String) -> Dictionary:
	## The keystone a mine keeps: {name, law}, or {} for a mine with none (the Rift).
	var found: Variant = mine(mine_key).get("keystone", {})
	return found if found is Dictionary else {}

static func cuts() -> Array:
	var found: Variant = pack().get("cuts", [])
	return found if found is Array else []

static func clarities() -> Array:
	var found: Variant = pack().get("clarities", [])
	return found if found is Array else []

static func cut_name(cut: int) -> String:
	var list: Array = cuts()
	if list.is_empty():
		return str(cut)
	return str(list[clampi(cut, 0, list.size() - 1)].get("name", cut))

static func clarity_name(clarity: int) -> String:
	var list: Array = clarities()
	if list.is_empty():
		return str(clarity)
	return str(list[clampi(clarity, 0, list.size() - 1)].get("name", clarity))

static func clarity_entry(clarity: int) -> Dictionary:
	var list: Array = clarities()
	if list.is_empty():
		return {}
	return list[clampi(clarity, 0, list.size() - 1)]

static func clarity_index(key: String) -> int:
	var list: Array = clarities()
	for index in range(list.size()):
		if str(list[index].get("key", "")) == key:
			return index
	return -1

static func clear_index() -> int:
	## Clear is the middle of the clarity ladder: no inclusions and no bonus.
	var found: int = clarity_index("CLEAR")
	return found if found >= 0 else int(clarities().size() / 2)

static func rarity_weight(rarity: String) -> float:
	return float(entry("rarities", rarity).get("weight", 1))

static func rarity_score(rarity: String) -> float:
	return float(entry("rarities", rarity).get("score", 0))

static func is_transcendent(skill_key: String) -> bool:
	return str(skill(skill_key).get("rarity", "")) == TRANSCENDENT

static func transcendents() -> Array:
	## Every Transcendent in the pack, sorted, so a seed reads them in the same order.
	var out: Array = []
	for key in section("skills"):
		if is_transcendent(str(key)):
			out.append(str(key))
	out.sort()
	return out

static func starter_mine() -> String:
	for key in section("mines"):
		if bool(section("mines")[key].get("starter", false)):
			return str(key)
	var keys: Array = section("mines").keys()
	keys.sort()
	return str(keys[0]) if not keys.is_empty() else ""

static func mines_in_order() -> Array:
	## Every mine key, shallowest first: the order they are reached in.
	var keys: Array = section("mines").keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var ta: int = int(mine(a).get("tier", 99))
		var tb: int = int(mine(b).get("tier", 99))
		return ta < tb if ta != tb else a < b)
	return keys

## What marks the words that show an upgrade in a card's text: "Hammer a die **two sizes**
## bigger". The view colours what lies between; anything that shows the words plain reads
## them through `plain`.
const UPGRADE_MARK: String = "**"

static func plain(text: String) -> String:
	## A card's words with the upgrade marks taken out.
	return text.replace(UPGRADE_MARK, "")

static func mine_tier(key: String) -> int:
	return int(mine(key).get("tier", 1))

static func is_endless(key: String) -> bool:
	return bool(mine(key).get("endless", false))

static func mine_bottom(key: String) -> int:
	## The depth of a mine's last floor, where its final boss waits; 0 for one with no bottom.
	return 0 if is_endless(key) else int(mine(key).get("depth", 24))

static func mine_name(key: String) -> String:
	return str(mine(key).get("name", key))

static func starter_character() -> String:
	for key in section("characters"):
		if bool(section("characters")[key].get("starter", false)):
			return str(key)
	var order: Array = characters_in_unlock_order()
	return str(order[0]) if not order.is_empty() else ""

static func characters_in_unlock_order() -> Array:
	## Every character key, the starter first, then by unlock_order, then by name.
	var keys: Array = section("characters").keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var ca: Dictionary = character(a)
		var cb: Dictionary = character(b)
		if bool(ca.get("starter", false)) != bool(cb.get("starter", false)):
			return bool(ca.get("starter", false))
		if int(ca.get("unlock_order", 99)) != int(cb.get("unlock_order", 99)):
			return int(ca.get("unlock_order", 99)) < int(cb.get("unlock_order", 99))
		return a < b)
	return keys

static func character_title(key: String) -> String:
	## "Ardor, the Knight".
	var def: Dictionary = character(key)
	var title: String = str(def.get("title", ""))
	return str(def.get("name", key)) + (", " + title if not title.is_empty() else "")

# --- validation ------------------------------------------------------------------------

static func validate(p: Dictionary = {}) -> Array:
	## Everything wrong with a pack, in the order an author would fix it.
	if p.is_empty():
		p = pack()
	var errors: Array = []
	for required in ["colors", "cuts", "clarities", "rarities", "skills", "inclusions", "dice", "characters", "creatures", "mines"]:
		if not p.has(required):
			errors.append("pack is missing its %s section" % required)
	if not errors.is_empty():
		return errors
	if not p.cuts is Array or p.cuts.size() != DeepPatterns.STEPS:
		errors.append("cuts must list exactly %d grades" % DeepPatterns.STEPS)
	if not p.clarities is Array or p.clarities.size() < 3:
		errors.append("clarities must list at least three grades")
	for key in p.skills:
		errors.append_array(DeepRules.validate_skill(p.skills[key], p).map(func(e: String) -> String: return "skill %s: %s" % [key, e]))
	for key in p.inclusions:
		errors.append_array(DeepRules.validate_inclusion(p.inclusions[key], p).map(func(e: String) -> String: return "inclusion %s: %s" % [key, e]))
	for key in p.dice:
		errors.append_array(_validate_die(p.dice[key]).map(func(e: String) -> String: return "die %s: %s" % [key, e]))
	for key in p.get("patterns", {}):
		if not str(p.patterns[key].get("key", "")) in DeepDice.PATTERNS:
			errors.append("pattern %s: unknown key %s" % [key, str(p.patterns[key].get("key", ""))])
	for key in p.get("etchings", {}):
		if not str(p.etchings[key].get("key", "")) in DeepDice.FACE_KINDS:
			errors.append("etching %s: unknown key %s" % [key, str(p.etchings[key].get("key", ""))])
	for key in p.get("materials", {}):
		var material_def: Dictionary = p.materials[key]
		if not str(material_def.get("key", "")) in DeepDice.MATERIALS:
			errors.append("material %s: unknown key %s" % [key, str(material_def.get("key", ""))])
		if material_def.has("color") and not str(material_def.color) in color_KEYS:
			errors.append("material %s: unknown color %s" % [key, str(material_def.color)])
	var starters: int = 0
	for key in p.characters:
		errors.append_array(_validate_character(p.characters[key], p).map(func(e: String) -> String: return "character %s: %s" % [key, e]))
		if p.characters[key] is Dictionary and bool(p.characters[key].get("starter", false)):
			starters += 1
	if starters != 1:
		errors.append("exactly one character is the starter")
	for key in p.creatures:
		errors.append_array(_validate_creature(p.creatures[key], p).map(func(e: String) -> String: return "creature %s: %s" % [key, e]))
	for key in p.mines:
		errors.append_array(_validate_mine(p.mines[key], p).map(func(e: String) -> String: return "mine %s: %s" % [key, e]))
	for key in p.get("oddities", {}):
		errors.append_array(DeepOddities.validate(p.oddities[key]).map(func(e: String) -> String: return "oddity %s: %s" % [key, e]))
	for key in p.get("boons", {}):
		errors.append_array(DeepBoons.validate(p.boons[key], p).map(func(e: String) -> String: return "boon %s: %s" % [key, e]))
	if p.has("boons"):
		for group in ["stone", "kit", "cost", "reward"]:
			if p.boons.values().filter(func(b: Variant) -> bool: return b is Dictionary and str(b.get("group", "")) == group).is_empty():
				errors.append("boons: no %s stake to offer" % group)
	## The shop's featured Geodes: each a named set of real skills the rock can give.
	var featured: Variant = p.get("geodes", {}).get("featured", []) if p.get("geodes", {}) is Dictionary else null
	if not featured is Array:
		errors.append("geodes: featured must be a list of sets")
	else:
		var keys_seen: Dictionary = {}
		for entry in featured:
			if not entry is Dictionary or str(entry.get("key", "")).is_empty() or str(entry.get("name", "")).is_empty():
				errors.append("geodes: every featured set needs a key and a name")
				continue
			if keys_seen.has(str(entry.key)):
				errors.append("geodes: featured set %s is listed twice" % str(entry.key))
			keys_seen[str(entry.key)] = true
			var listed: Variant = entry.get("skills", [])
			if not listed is Array or listed.size() < 3:
				errors.append("geodes: featured set %s needs at least three skills" % str(entry.key))
				continue
			for skill in listed:
				var def: Variant = p.skills.get(str(skill), null)
				if not def is Dictionary:
					errors.append("geodes: featured set %s names unknown skill %s" % [str(entry.key), str(skill)])
				elif str(def.get("color", "")) == OPAL or str(def.get("rarity", "")) == TRANSCENDENT:
					errors.append("geodes: featured set %s names %s, which no rock gives up" % [str(entry.key), str(skill)])
	## The daily dig's cards: a rail rule, hazards, blessings and twists, enough of each kind
	## for a day's deal (`daily_deal`).
	var daily_mods: Variant = p.get("daily_modifiers", {})
	if daily_mods is Dictionary:
		var counts: Dictionary = {"rail": 0, "hazard": 0, "blessing": 0, "twist": 0}
		for key in daily_mods:
			var mod: Variant = daily_mods[key]
			if not mod is Dictionary or not str(mod.get("kind", "")) in counts or str(mod.get("name", "")).is_empty():
				errors.append("daily modifier %s: needs a name and a kind (rail, hazard, blessing or twist)" % str(key))
				continue
			counts[str(mod.kind)] = int(counts[str(mod.kind)]) + 1
		var deal: Variant = p.get("constants", {}).get("daily_deal", {})
		if not daily_mods.is_empty() and deal is Dictionary:
			for kind in deal:
				if int(counts.get(str(kind), 0)) < int(deal[kind]):
					errors.append("daily modifiers: not enough of kind %s for a day's deal" % str(kind))
	## The lore a player meets (docs/LORE.md): delvers' lines and found lines.
	errors.append_array(DeepLore.validate(p))
	## The Hazard ladder: every tier a key, a name and its words, and no key twice.
	var hazard_list: Variant = p.get("hazard_tiers", [])
	if not hazard_list is Array:
		errors.append("hazard_tiers must be a list")
	else:
		var hazard_seen: Dictionary = {}
		for found in hazard_list:
			if not found is Dictionary or str(found.get("key", "")).is_empty() or str(found.get("name", "")).is_empty() or str(found.get("text", "")).is_empty():
				errors.append("hazard tier: needs a key, a name and its text")
				continue
			if hazard_seen.has(str(found.key)):
				errors.append("hazard tier %s is listed twice" % str(found.key))
			hazard_seen[str(found.key)] = true
	## Gold at home (docs/GOLD.md): every socket bought costs more than the one before it.
	var socket_prices: Variant = p.get("constants", {}).get("socket_unlock_gold", [])
	if not socket_prices is Array:
		errors.append("constants: socket_unlock_gold must be a list of prices")
	else:
		for index in range(socket_prices.size()):
			if int(socket_prices[index]) <= 0 or (index > 0 and int(socket_prices[index]) <= int(socket_prices[index - 1])):
				errors.append("constants: every socket must cost more than the one before it")
				break
	return errors

static func _validate_die(def: Variant) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if not DeepDice.SHAPES.has(str(def.get("shape", ""))):
		errors.append("unknown shape " + str(def.get("shape", "")))
	var faces: Variant = def.get("faces", null)
	if not faces is Array or faces.is_empty():
		errors.append("needs a faces list")
	else:
		for f in faces:
			if f is Dictionary:
				if not str(f.get("kind", "plain")) in DeepDice.FACE_KINDS:
					errors.append("unknown face kind " + str(f.get("kind", "")))
				if int(f.get("value", 0)) < 0:
					errors.append("face values cannot be negative")
			elif not (f is int or f is float) or int(f) < 0:
				errors.append("face values cannot be negative")
	if def.has("top") and (not (def.top is int or def.top is float) or int(def.top) < 1):
		errors.append("top is at least 1")
	return errors

static func validate_die_ref(ref: Variant) -> Array:
	## How a character or a creature names a die: a shape on its own ("D6"), or an object
	## carrying a shape and whatever variations the die was born with.
	var errors: Array = []
	var shape: String = str(ref) if ref is String else str(ref.get("shape", "")) if ref is Dictionary else ""
	if not DeepDice.SHAPES.has(shape):
		errors.append("unknown die shape " + shape)
		return errors
	if not ref is Dictionary:
		return errors
	var pattern: String = str(ref.get("pattern", ""))
	if not pattern.is_empty():
		if not pattern in DeepDice.PATTERNS:
			errors.append("unknown pattern " + pattern)
		elif not DeepDice.pattern_allows(pattern, shape):
			errors.append("a %s cannot take the %s pattern" % [shape.to_lower(), pattern])
	var material: String = str(ref.get("material", ""))
	if not material.is_empty() and not material in DeepDice.MATERIALS:
		errors.append("unknown material " + material)
	for etch in ref.get("etches", []):
		if not etch is Dictionary or not str(etch.get("kind", "")) in DeepDice.FACE_KINDS:
			errors.append("each etching needs a face and a kind")
	return errors

static func _validate_character(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	var sockets: Variant = def.get("sockets", null)
	if not sockets is Array or sockets.size() < 1:
		errors.append("needs at least one socket")
	else:
		var reds: int = 0
		for socket in sockets:
			var s: String = str(socket)
			if not socket_is_valid(s):
				errors.append("unknown socket color " + s)
			if socket_colors(s).has("RED"):
				reds += 1
		if reds == 0:
			errors.append("every character has at least one socket that shows Red")
	if int(def.get("hp", 0)) <= 0:
		errors.append("needs hp")
	var dice: Variant = def.get("dice", null)
	if not dice is Array or dice.size() != 5:
		errors.append("needs exactly five starting dice")
	else:
		for entry_def in dice:
			errors.append_array(validate_die_ref(entry_def))
	var passive: Variant = def.get("passive", {"kind": "none"})
	if not passive is Dictionary or not str(passive.get("kind", "none")) in PASSIVE_KINDS:
		errors.append("unknown passive")
	errors.append_array(validate_birthstone(def.get("birthstone", null)).map(func(e: String) -> String: return "birthstone: " + e))
	## The Birthstones bought with gold: each a Birthstone with a key of its own and a price.
	var variants: Variant = def.get("variants", [])
	if not variants is Array:
		errors.append("variants must be a list")
	else:
		var seen: Array = []
		for index in range(variants.size()):
			var variant: Variant = variants[index]
			var where: String = "variant %d: " % (index + 1)
			errors.append_array(validate_birthstone(variant).map(func(e: String) -> String: return where + e))
			if not variant is Dictionary:
				continue
			var key: String = str(variant.get("key", ""))
			if key.is_empty() or key != key.to_upper() or seen.has(key):
				errors.append(where + "needs a key of its own, in capitals")
			seen.append(key)
			if int(variant.get("price", 0)) <= 0:
				errors.append(where + "needs a price in gold")
	return errors

static func validate_birthstone(def: Variant) -> Array:
	## A Birthstone is a name, a look, and a ladder of tiers, each a trigger and effects in
	## the rule language. Every satisfied tier fires unless one marked exclusive does. One
	## marked penalty costs its owner (High Roller's Bust), and the views light it as a loss.
	if not def is Dictionary:
		return ["every character needs a birthstone"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	if not str(def.get("style", "")) in BIRTHSTONE_STYLES:
		errors.append("unknown style " + str(def.get("style", "")))
	if not str(def.get("hue", "")).is_valid_html_color():
		errors.append("needs a hue")
	var tiers: Variant = def.get("tiers", null)
	if not tiers is Array or tiers.is_empty():
		errors.append("needs at least one tier")
		return errors
	for index in range(tiers.size()):
		var tier: Variant = tiers[index]
		var where: String = "tier %d" % (index + 1)
		if not tier is Dictionary:
			errors.append(where + ": must be an object")
			continue
		if str(tier.get("name", "")).is_empty():
			errors.append(where + ": needs a name")
		## A tier may take the place of others (`eclipses`), each named as the stone names it.
		for other in tier.get("eclipses", []):
			if not tiers.any(func(t: Variant) -> bool: return t is Dictionary and str(t.get("name", "")) == str(other)):
				errors.append(where + ": eclipses a tier this stone does not have: " + str(other))
		errors.append_array(DeepPatterns.validate(tier.get("trigger", null)).map(func(e: String) -> String: return where + ": " + e))
		var effects: Variant = tier.get("effects", null)
		if not effects is Array or effects.is_empty():
			errors.append(where + ": needs at least one effect")
		else:
			for e in range(effects.size()):
				errors.append_array(DeepRules.validate_effect(effects[e], "%s effect %d" % [where, e + 1]))
	return errors

static func _validate_creature(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if int(def.get("hp", 0)) <= 0:
		errors.append("needs hp")
	if int(def.get("threat", 0)) <= 0:
		errors.append("needs a threat cost")
	for entry_def in def.get("dice", []):
		errors.append_array(validate_die_ref(entry_def))
	if def.has("policy"):
		errors.append("enemy moves all fire when eligible; remove the old policy")
	## No dice at all is allowed only to a creature that grows its first one before it rolls
	## (the Infinite Void's Expansion).
	var grows_first: bool = false
	for move in def.get("moves", []):
		if move is Dictionary and str(move.get("trigger", {}).get("kind", "")) == "action_begin":
			for effect in move.get("effects", []):
				if effect is Dictionary and str(effect.get("kind", "")) in ["grow_die", "copy_hand"]:
					grows_first = true
	if (def.get("dice", []).is_empty() and not grows_first) or def.get("dice", []).size() > 4:
		errors.append("needs one to four ordered dice")
	for skill_key in def.get("gems", []):
		if not p.skills.has(str(skill_key)):
			errors.append("holds an unknown gem " + str(skill_key))
	if not str(def.get("gimmick", "")) in GIMMICKS:
		errors.append("unknown gimmick " + str(def.get("gimmick", "")))
	errors.append_array(_validate_traits(def.get("traits", {}), ""))
	for key in def.get("escorts", []):
		if not p.creatures.has(str(key)):
			errors.append("unknown escort " + str(key))
	var echo: Variant = def.get("echo", null)
	if echo != null:
		if not echo is Dictionary or not echo.get("mines", null) is Array or echo.mines.is_empty():
			errors.append("an echo names the mines it copies from")
		else:
			for mine_key in echo.mines:
				if not p.mines.has(str(mine_key)):
					errors.append("echo of an unknown mine " + str(mine_key))
	var moves: Variant = def.get("moves", null)
	if not moves is Array or moves.is_empty():
		errors.append("needs at least one move")
	else:
		for index in range(moves.size()):
			errors.append_array(DeepRules.validate_move(moves[index], p).map(func(e: String) -> String: return "move %d: %s" % [index + 1, e]))
	errors.append_array(_validate_rising(def.get("rising", null), p))
	for phase in def.get("phases", []):
		if not phase is Dictionary or not phase.get("moves", null) is Array:
			errors.append("each phase needs a moves list")
			continue
		errors.append_array(_validate_traits(phase.get("traits", {}), "phase "))
		for index in range(phase.moves.size()):
			errors.append_array(DeepRules.validate_move(phase.moves[index], p).map(func(e: String) -> String: return "phase move %d: %s" % [index + 1, e]))
	return errors

static func _validate_rising(rising: Variant, p: Dictionary) -> Array:
	## A boss that has to be beaten more than once (`rising`, docs/BESTIARY.md): the share of
	## its written health each bar holds, and what it takes each time it gets back up.
	if rising == null:
		return []
	if not rising is Dictionary or not rising.get("rises", null) is Array or rising.rises.is_empty():
		return ["rising needs a list of rises"]
	var errors: Array = []
	if int(rising.get("health_pct", 100)) <= 0:
		errors.append("rising needs a health share above nothing")
	if not str(rising.get("fall", "")) in ["", "dive"]:
		errors.append("unknown way to fall " + str(rising.get("fall", "")))
	for index in range(rising.rises.size()):
		var rise: Variant = rising.rises[index]
		if not rise is Dictionary:
			errors.append("rise %d must be an object" % (index + 1))
			continue
		errors.append_array(_validate_traits(rise.get("traits", {}), "rise %d " % (index + 1)))
		for trait_key in rise.get("traits", {}):
			if not str(trait_key) in REMEMBERED_TRAITS:
				errors.append("rise %d: %s is not a named trait" % [index + 1, str(trait_key)])
		for e in range(rise.get("effects", []).size()):
			errors.append_array(DeepRules.validate_effect(rise.effects[e], "rise %d effect %d" % [index + 1, e + 1], "hero"))
			if str(rise.effects[e].get("kind", "")) == "summon" and not p.creatures.has(str(rise.effects[e].get("creature", ""))):
				errors.append("rise %d calls an unknown creature" % (index + 1))
		if str(rise.get("name", "")).is_empty() and rise.get("traits", {}).is_empty() and int(rise.get("roll", 0)) <= 0:
			errors.append("rise %d needs a name, a trait or a roll" % (index + 1))
	return errors

static func _validate_traits(traits: Variant, where: String) -> Array:
	if not traits is Dictionary:
		return [where + "traits must be an object"]
	var errors: Array = []
	for key in traits:
		if not str(key) in TRAITS:
			errors.append(where + "unknown trait " + str(key))
		var value: Variant = traits[key]
		if str(key) == "aura":
			if not value is Dictionary:
				errors.append(where + "an aura lists statuses with their amounts")
			else:
				for status in value:
					if not str(status) in DeepRules.EFFECT_KINDS:
						errors.append(where + "aura of an unknown status " + str(status))
		elif not (value is bool or value is int or value is float):
			errors.append(where + "trait %s needs a number or true" % str(key))
	return errors

static func _validate_mine(def: Variant, p: Dictionary) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	for key in def.get("skills", []):
		if not p.skills.has(str(key)):
			errors.append("unknown skill " + str(key))
	for key in def.get("inclusions", []):
		if not p.inclusions.has(str(key)):
			errors.append("unknown inclusion " + str(key))
	for entry_def in def.get("dice", []):
		errors.append_array(validate_die_ref(entry_def))
	for key in def.get("wardens", []):
		if not p.creatures.has(str(key)):
			errors.append("unknown warden " + str(key))
		elif not bool(p.creatures[str(key)].get("warden", false)):
			errors.append("%s is not a warden" % str(key))
	if not str(def.get("unmade", "")).is_empty():
		if not p.creatures.has(str(def.unmade)):
			errors.append("unknown unmade warden " + str(def.unmade))
		elif not bool(p.creatures[str(def.unmade)].get("warden", false)):
			errors.append("%s is not a warden" % str(def.unmade))
	if def.get("wardens", []).is_empty():
		errors.append("needs at least one warden")
	## Its keystone, where it keeps one: a name, and a law the pack has written (or none yet).
	if def.has("keystone"):
		var stone: Variant = def.keystone
		if not stone is Dictionary or str(stone.get("name", "")).is_empty():
			errors.append("its keystone needs a name")
		elif not str(stone.get("law", "")).is_empty() and not p.get("laws", {}).has(str(stone.law)):
			errors.append("its keystone names unknown law " + str(stone.law))
	## The smaller Wardens an endless mine remembers between its bosses.
	for key in def.get("remembered_wardens", []):
		if not p.creatures.has(str(key)):
			errors.append("unknown remembered warden " + str(key))
		elif not bool(p.creatures[str(key)].get("warden", false)):
			errors.append("%s is not a warden" % str(key))
	var bands: Variant = def.get("bands", null)
	if not bands is Array or bands.is_empty():
		errors.append("needs at least one creature band")
	else:
		for band in bands:
			if not band is Dictionary or not band.get("creatures", null) is Dictionary or band.creatures.is_empty():
				errors.append("each band needs creatures")
				continue
			for key in band.creatures:
				if not p.creatures.has(str(key)):
					errors.append("unknown creature " + str(key))
	for kind in def.get("chambers", {}):
		if not str(kind) in CHAMBER_KINDS:
			errors.append("unknown chamber kind " + str(kind))
	for key in def.get("batch", []):
		if not p.skills.has(str(key)):
			errors.append("unknown skill in batch " + str(key))
	if not str(def.get("boss", "")).is_empty():
		if not p.creatures.has(str(def.boss)):
			errors.append("unknown boss " + str(def.boss))
		elif not bool(p.creatures[str(def.boss)].get("warden", false)):
			errors.append("%s is not a warden" % str(def.boss))
	if not str(def.get("next", "")).is_empty() and not p.mines.has(str(def.next)):
		errors.append("unknown next mine " + str(def.next))
	if not str(def.get("lapidary", "")).is_empty() and not p.characters.has(str(def.lapidary)):
		errors.append("unknown lapidary " + str(def.lapidary))
	if not bool(def.get("endless", false)) and int(def.get("depth", 0)) <= 0:
		errors.append("needs a depth, or to be endless")
	var carat: Dictionary = def.get("carat", {})
	if not carat.is_empty() and int(carat.get("soft", 0)) > int(carat.get("cap", 0)):
		errors.append("its usual carat is above its cap")
	for color_key in def.get("color_weights", {}):
		if not str(color_key) in color_KEYS:
			errors.append("unknown color " + str(color_key))
	for field in ["start_pyrite", "fare_gold", "insurance_gold", "first_conquest_gold", "geode_gold"]:
		if int(def.get(field, 0)) < 0:
			errors.append("%s cannot be negative" % field)
	## The dice a Bag of Dice holds (the Quarry's since December 7, 2026): chances, in percent, of
	## at least one, two and three sizes off, which can only fall, and the chance of each extra
	## variation.
	var offer: Variant = def.get("start_dice_offer", {})
	if not offer is Dictionary:
		errors.append("start_dice_offer must be an object")
	elif not offer.is_empty():
		var steps: Variant = offer.get("steps", [])
		if not steps is Array or steps.is_empty():
			errors.append("start_dice_offer needs its steps")
		else:
			for index in range(steps.size()):
				if not (steps[index] is int or steps[index] is float) or float(steps[index]) < 0.0 or float(steps[index]) > 100.0:
					errors.append("start_dice_offer steps are percentages")
				elif index > 0 and float(steps[index]) > float(steps[index - 1]):
					errors.append("start_dice_offer steps cannot rise")
		if float(offer.get("variation", 0)) < 0.0 or float(offer.get("variation", 0)) > 100.0:
			errors.append("start_dice_offer variation is a percentage")
	if bool(def.get("starter", false)) and int(def.get("fare_gold", 0)) != 0:
		errors.append("the starter mine is always free to go down")
	return errors
