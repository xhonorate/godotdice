class_name DeepPets
extends RefCounted
## Pets (December 15, 2026; docs/ODDITIES_DEC14.md R3): a stray freed from a snare in an
## oddity room, kept for the whole run, fighting beside its delver with a die of its own.
##
## A pet lives on the run's player as `unit.pet` (one at a time):
##   {key, name, names_at, die, feeds, hp, max_hp, base_hp, found_mine, found_depth,
##    fights, damage, hits, scale}
## `die` is a DeepDice tier ("D4" .. "D20"). `base_hp` is its health at the Quarry's scale;
## `max_hp` is what it has where it stands now (`rescale` keeps it in step with the mine, the
## way a creature's health is), and `hp` moves with it. A pet that falls goes to
## `unit.pets_lost` with where and how it went, and `unit.pet` is cleared.
##
## In a fight it is a unit of its own in `state.pets` (DeepBattle): `side` "player" so the
## blows it throws land as a delver's do, `is_pet` so the rest of the fight knows it is not
## one, `owner` the delver's id. Every number on its die is the content's (Quarry scale)
## times `scale`: the mine's creature damage over the Quarry's, and +10% for every stone fed
## past the d20 (`feed_growth`).

const LADDER: Array = ["D4", "D6", "D8", "D10", "D12", "D16", "D20"]
## What a pet may be given by a gem or a creature: the rest of the fight's effects are for
## delvers (dice, rails, gems) and pass it by.
const TAKES: Array = ["damage", "lose_hp", "poison", "burn", "curse", "marked", "block", "heal", "regeneration", "retain", "ward", "thorns", "spikes"]

static func section() -> Dictionary:
	return DeepContent.section("pets")

static func roster() -> Dictionary:
	return section().get("roster", {})

static func def(key: String) -> Dictionary:
	var found: Variant = roster().get(key, {})
	return found if found is Dictionary else {}

static func move(key: String) -> Dictionary:
	var found: Variant = section().get("moves", {}).get(key, {})
	return found if found is Dictionary else {}

static func for_mine(mine_key: String) -> String:
	## The stray a mine's snare holds: the roster's pet whose `mine` this is, else the Quarry's.
	var fallback: String = ""
	for key in roster():
		if fallback.is_empty():
			fallback = str(key)
		if str(roster()[key].get("mine", "")) == mine_key:
			return str(key)
	return fallback

static func name_of(key: String) -> String:
	return str(def(key).get("name", key.capitalize()))

static func pet_name(key: String, at: int) -> String:
	## The `at`-th of the names a stray of this kind answers to, round and round.
	var names: Array = def(key).get("names", [])
	if names.is_empty():
		return name_of(key)
	return str(names[posmod(at, names.size())])

# --- growing and scaling ------------------------------------------------------------------

static func quarry_damage() -> float:
	return maxf(0.01, float(DeepContent.mine("QUARRY").get("damage_mult", 1.0)))

static func mine_scale(mine: Dictionary, depth: int) -> float:
	## How much harder a pet hits, and how much more health it has, here than in the Quarry:
	## the same as the creatures it fights.
	return maxf(1.0, float(DeepDescent.creature_scale(mine, depth).get("damage", 1.0)) / quarry_damage())

static func growth(pet: Dictionary) -> float:
	## +10% on every number for each stone fed past the top of the ladder.
	var past: int = maxi(0, int(pet.get("feeds", 0)) - (LADDER.size() - 1))
	return 1.0 + float(past) * float(section().get("feed_growth", 10)) / 100.0

static func make(key: String, name_at: int, mine: Dictionary, depth: int) -> Dictionary:
	var base: int = int(def(key).get("hp", 14))
	var pet: Dictionary = {"key": key, "name": pet_name(key, name_at), "names_at": name_at, "die": "D4", "feeds": 0,
		"base_hp": base, "found_mine": str(mine.get("key", "")), "found_depth": depth, "fights": 0, "damage": 0, "hits": 0, "scale": 1.0}
	pet.max_hp = base
	pet.hp = base
	rescale(pet, mine, depth)
	return pet

static func rescale(pet: Dictionary, mine: Dictionary, depth: int) -> void:
	## Health and numbers in step with where the pet stands: its health keeps its share.
	var scale: float = mine_scale(mine, depth)
	var was_max: int = maxi(1, int(pet.get("max_hp", 1)))
	var share: float = float(pet.get("hp", was_max)) / float(was_max)
	pet.scale = scale
	pet.max_hp = maxi(1, int(round(float(pet.get("base_hp", 14)) * scale)))
	pet.hp = clampi(int(ceil(share * float(pet.max_hp))), 1 if int(pet.get("hp", 1)) > 0 else 0, int(pet.max_hp))

static func next_die(pet: Dictionary) -> String:
	var at: int = LADDER.find(str(pet.get("die", "D4")))
	return str(LADDER[mini(at + 1, LADDER.size() - 1)]) if at >= 0 else "D6"

static func topped(pet: Dictionary) -> bool:
	return str(pet.get("die", "")) == LADDER.back()

static func rest_heal(pet: Dictionary, pct: float) -> int:
	## What a rest gives a delver, as a share of their health, it gives the pet.
	if pet.is_empty() or int(pet.get("hp", 0)) <= 0:
		return 0
	var before: int = int(pet.hp)
	pet.hp = mini(int(pet.max_hp), before + int(ceil(float(pet.max_hp) * pct / 100.0)))
	return int(pet.hp) - before

static func feed(pet: Dictionary) -> Dictionary:
	## One stone eaten: a die size up (past the d20, +10% on every number), more health, and
	## healed as much as a rest heals. Returns what changed, for the screen.
	var was_die: String = str(pet.get("die", "D4"))
	var was_max: int = int(pet.get("max_hp", 1))
	var more: int = int(section().get("feed_hp", 4))
	pet.feeds = int(pet.get("feeds", 0)) + 1
	if not topped(pet):
		pet.die = next_die(pet)
	pet.base_hp = int(pet.get("base_hp", 14)) + more
	var scale: float = float(pet.get("scale", 1.0))
	pet.max_hp = maxi(1, int(round(float(pet.base_hp) * scale)))
	pet.hp = int(pet.get("hp", 0)) + (int(pet.max_hp) - was_max)
	var healed: int = rest_heal(pet, float(section().get("feed_heal_pct", 25)))
	return {"die_from": was_die, "die_to": str(pet.die), "max_hp": int(pet.max_hp) - was_max, "healed": healed, "grew": topped(pet) and was_die == str(pet.die)}

static func feed_refusal(unit: Dictionary, stone: Dictionary) -> String:
	if unit.get("pet", {}).is_empty():
		return "you have no pet to feed"
	if int(unit.pet.get("hp", 0)) <= 0:
		return "your pet has fallen"
	if stone.is_empty():
		return "choose a stone"
	if DeepStone.is_geode(stone):
		return "a Geode is too big a bite"
	if bool(stone.get("lent", false)):
		return "a stone lent from the Vault goes home"
	if DeepStone.is_locked(stone):
		return "a Knot cannot leave its socket"
	return ""

# --- its die ------------------------------------------------------------------------------

static func faces(pet: Dictionary) -> Array:
	## The moves on its die, face by face: content's ladder for its size, with "OWN" and "BIG"
	## standing for its own move and its big one.
	var listed: Array = section().get("dice", {}).get(str(pet.get("die", "D4")), [])
	var d: Dictionary = def(str(pet.get("key", "")))
	var out: Array = []
	for name in listed:
		match str(name):
			"OWN":
				out.append(d.get("own", {}).duplicate(true))
			"BIG":
				out.append(d.get("big", {}).duplicate(true))
			_:
				var m: Dictionary = move(str(name)).duplicate(true)
				m.key = str(name)
				out.append(m)
	return out

static func amount(pet: Dictionary, move_def: Dictionary, field: String = "amount") -> int:
	## A move's number where the pet stands now.
	var base: float = float(move_def.get(field, 0))
	if base <= 0.0:
		return 0
	return maxi(1, int(round(base * float(pet.get("scale", 1.0)) * growth(pet))))

static func face_words(pet: Dictionary, move_def: Dictionary) -> String:
	## "Bite · 4 damage", with its numbers as they stand.
	var text: String = str(move_def.get("text", ""))
	for field in ["amount", "block", "thorns", "then", "share"]:
		var token: String = "{%s}" % field
		if text.contains(token):
			text = text.replace(token, str(move_def.get(field, 0)) if field == "share" else str(amount(pet, move_def, field)))
	return text

static func counted(pet: Dictionary) -> Array:
	## Its faces as {move, count}, each move once, in the order they first come up.
	var out: Array = []
	var seen: Dictionary = {}
	for face in faces(pet):
		var key: String = str(face.get("key", face.get("name", "")))
		if seen.has(key):
			out[int(seen[key])].count = int(out[int(seen[key])].count) + 1
			continue
		seen[key] = out.size()
		out.append({"move": face, "count": 1})
	return out

static func new_on(pet: Dictionary, die: String) -> Array:
	## The moves a die of this size has that the pet's die does not, by name.
	var have: Array = section().get("dice", {}).get(str(pet.get("die", "D4")), [])
	var then: Array = section().get("dice", {}).get(die, [])
	var out: Array = []
	var d: Dictionary = def(str(pet.get("key", "")))
	for name in then:
		if have.has(name) or out.has(name):
			continue
		out.append(name)
	return out.map(func(n: Variant) -> String:
		match str(n):
			"OWN": return str(d.get("own", {}).get("name", "its own move"))
			"BIG": return str(d.get("big", {}).get("name", "its big move"))
		return str(move(str(n)).get("name", str(n))))

# --- in a fight ---------------------------------------------------------------------------

static func fighter(owner: Dictionary) -> Dictionary:
	## The pet as a unit of the fight, from its owner on the run.
	var pet: Dictionary = owner.get("pet", {})
	if pet.is_empty() or int(pet.get("hp", 0)) <= 0:
		return {}
	return {"id": "pet:%s" % str(owner.id), "side": "player", "is_pet": true, "owner": str(owner.id), "key": str(pet.key), "name": str(pet.get("name", "")),
		"hp": int(pet.hp), "max_hp": int(pet.max_hp), "block": 0, "statuses": {}, "die": str(pet.get("die", "D4")), "feeds": int(pet.get("feeds", 0)),
		"scale": float(pet.get("scale", 1.0)), "face": -1, "hidden": false, "fetched": 0, "dug": 0, "dealt": 0, "hits": 0,
		"rail": [], "hand": [], "dice": [], "target": "", "stats": DeepBattle.fresh_stats(), "hurt_by": {}}

static func settle(owner: Dictionary, unit: Dictionary, depth: int, mine: Dictionary, won: bool) -> Dictionary:
	## The fight's pet back onto the run: its health, what it dealt and took, what it fetched,
	## and whether it fell. Returns {fell, ore, stones (count)}.
	var pet: Dictionary = owner.get("pet", {})
	if pet.is_empty() or unit.is_empty():
		return {}
	pet.hp = maxi(0, int(unit.get("hp", 0)))
	pet.fights = int(pet.get("fights", 0)) + 1
	pet.damage = int(pet.get("damage", 0)) + int(unit.get("dealt", 0))
	pet.hits = int(pet.get("hits", 0)) + int(unit.get("hits", 0))
	var out: Dictionary = {"fell": false, "ore": 0, "stones": 0, "name": str(pet.get("name", ""))}
	if won and int(pet.hp) > 0:
		out.ore = int(unit.get("fetched", 0))
		out.stones = int(unit.get("dug", 0))
	if int(pet.hp) <= 0:
		out.fell = true
		var gone: Dictionary = pet.duplicate(true)
		gone.fell_mine = str(mine.get("key", ""))
		gone.fell_depth = depth
		if not owner.has("pets_lost"):
			owner.pets_lost = []
		owner.pets_lost.append(gone)
		owner.pet = {}
	return out
