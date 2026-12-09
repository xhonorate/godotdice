class_name DeepEconomy
extends RefCounted
## Gold at home: what the workshop charges and pays between runs (docs/GOLD.md). The fare
## down to a deeper mine and the insurance on a haul, sockets bought for a lapidary for good,
## a purse for the first conquest of each mine, the commissions, the shop's Geodes, the bench's
## three machines (the Wheel, the Oven and the Flux), and the daily dig everyone plays from the
## same seed.
## Pyrite is never weighed into gold: it can be dug without end, so it stays down the mine.
##
## Every price is read from the pack. Nothing here makes a kept stone better: gold buys a
## way down, protection, sockets and new chances at stones; a commission pays for a stone
## brought home, and the Flux gambles a stone's weight against the stone itself.

# --- the day --------------------------------------------------------------------------------

static func today() -> String:
	## The day everything daily turns over on: the calendar day in UTC, the same for every
	## player wherever they are.
	return Time.get_date_string_from_system(true)

static func seconds_to_tomorrow() -> int:
	var now: Dictionary = Time.get_datetime_dict_from_system(true)
	return maxi(1, 86400 - (int(now.hour) * 3600 + int(now.minute) * 60 + int(now.second)))

static func roll_day(profile: Dictionary, date: String = "") -> bool:
	## Turns the workshop over to a new day: every commission still open is replaced and every
	## slot filled yesterday gets a new one. A day already begun only tops up empty slots (a
	## profile that had no mine to draw a skill from yet).
	## True if anything changed.
	if date.is_empty():
		date = today()
	if not profile.get("daily", null) is Dictionary:
		profile.daily = {}
	var daily: Dictionary = profile.daily
	var changed: bool = false
	if str(daily.get("date", "")) != date:
		## A new day starts clean: yesterday's services (the Wheel, the Oven, the Flux, the
		## restock) are free to use again, and the Market has not been looked at.
		daily.clear()
		daily.date = date
		daily.commissions = []
		daily.seq = 0
		daily.shelf = []
		daily.case = []
		changed = true
	if not daily.get("commissions", null) is Array:
		daily.commissions = []
	while daily.commissions.size() < commission_slots():
		var made: Dictionary = _new_commission(profile, date, _taken(daily.commissions))
		if made.is_empty():
			break
		daily.commissions.append(made)
		changed = true
	## The shop's shelf is stocked once a day: a profile from before the shop gets today's on
	## the spot, and so does one with no mine open yet once it has one.
	if not daily.get("shelf", null) is Array or daily.shelf.is_empty():
		daily.shelf = _roll_daily_geode(profile, date, 1 if bool(daily.get("restocked", false)) else 0)
		changed = changed or not daily.shelf.is_empty()
	## A shelf stocked before the week's Geode had a place of its own held three of the day's;
	## only the first (a mine's, bought or not) stays as today's.
	elif daily.shelf.size() > 1:
		daily.shelf = daily.shelf.slice(0, 1)
		changed = true
	## The case of cut and read stones, three a day.
	if not daily.get("case", null) is Array or daily.case.is_empty():
		daily.case = _roll_case(profile, date, 1 if bool(daily.get("restocked", false)) else 0)
		changed = changed or not daily.case.is_empty()
	## The week's Geode turns over once a week, the same day for everyone.
	if not profile.get("weekly", null) is Dictionary:
		profile.weekly = {}
	if int(profile.weekly.get("week", -1)) != week_number(date):
		profile.weekly = {"week": week_number(date), "geode": _roll_weekly_geode(profile, date)}
		changed = true
	elif profile.weekly.get("geode", {}).is_empty():
		profile.weekly.geode = _roll_weekly_geode(profile, date)
		changed = changed or not profile.weekly.geode.is_empty()
	return changed

# --- the way down -----------------------------------------------------------------------------

static func fare(mine_key: String) -> int:
	## What the cage costs to lower a lapidary to the top of a mine. The Quarry is free.
	return maxi(0, int(DeepContent.mine(mine_key).get("fare_gold", 0)))

static func insurance(mine_key: String) -> int:
	## What it costs to have every salvage die thrown twice if the dig is lost.
	return maxi(0, int(DeepContent.mine(mine_key).get("insurance_gold", 0)))

static func departure(mine_key: String, insured: bool) -> int:
	return fare(mine_key) + (insurance(mine_key) if insured else 0)

static func fresh_run(run: Dictionary) -> bool:
	## A run nobody has set foot in yet: still at the shaft head or the first mouths.
	return int(run.get("depth", 0)) == 0 and run.get("path", []).is_empty() and str(run.get("phase", "")) in ["grubstake", "tunnels"]

static func charge_departure(profile: Dictionary, run: Dictionary, player_id: String) -> Dictionary:
	## Takes this player's fare (and insurance, if they bought it) once per run. Each machine
	## bills its own profile when the run reaches it. A run picked up again from a checkpoint
	## was paid for when it began, and one already under way is never billed.
	var unit: Dictionary = DeepDescent.player(run, player_id)
	var run_id: String = str(run.get("run_id", ""))
	if unit.is_empty() or run_id.is_empty() or str(profile.get("charged_run", "")) == run_id:
		return {}
	profile.charged_run = run_id
	## The daily dig costs nothing to go down: the seam, the lapidary and the rail are lent.
	if not fresh_run(run) or not run.get("daily", {}).is_empty():
		return {}
	var mine_key: String = str(run.get("from_mine", run.get("mine", "")))
	var owed_fare: int = fare(mine_key)
	var owed_insurance: int = insurance(mine_key) if bool(unit.get("insured", false)) else 0
	var paid: int = mini(int(profile.get("gold", 0)), owed_fare + owed_insurance)
	profile.gold = int(profile.get("gold", 0)) - paid
	return {"fare": owed_fare, "insurance": owed_insurance, "paid": paid}

# --- sockets ----------------------------------------------------------------------------------

static func socket_price(profile: Dictionary, character_key: String) -> int:
	## What this lapidary's next socket costs, or -1 when every socket is already open. Each
	## costs more than the last; a socket past the end of the written prices costs four times
	## the one before it.
	var total: int = DeepContent.character(character_key).get("sockets", []).size()
	var open: int = DeepProfile.open_sockets(profile, character_key)
	if open >= total:
		return -1
	var prices: Array = DeepContent.constant("socket_unlock_gold", [300, 1200, 4800])
	var step: int = maxi(0, open - DeepProfile.starting_rail_cap())
	if prices.is_empty():
		return -1
	if step < prices.size():
		return int(prices[step])
	return int(prices.back()) * int(pow(4.0, float(step - prices.size() + 1)))

static func unlock_socket(profile: Dictionary, character_key: String) -> Dictionary:
	## Buys this lapidary's next socket, for good.
	var record: Dictionary = profile.get("characters", {}).get(character_key, {})
	if record.is_empty() or not bool(record.get("unlocked", false)):
		return {"ok": false, "error": "that delver has not joined the workshop"}
	var price: int = socket_price(profile, character_key)
	if price < 0:
		return {"ok": false, "error": "every socket is already open"}
	if int(profile.get("gold", 0)) < price:
		return {"ok": false, "error": "the next socket costs %d gold" % price}
	profile.gold = int(profile.gold) - price
	record.sockets = DeepProfile.open_sockets(profile, character_key) + 1
	return {"ok": true, "paid": price, "sockets": int(record.sockets)}

# --- Birthstones ------------------------------------------------------------------------------

static func unlock_birthstone(profile: Dictionary, character_key: String, key: String) -> Dictionary:
	## Buys one of this delver's variant Birthstones, for good. It is theirs to wear from then
	## on (`DeepProfile.wear_birthstone`); buying it does not put it on.
	var record: Dictionary = profile.get("characters", {}).get(character_key, {})
	if record.is_empty() or not bool(record.get("unlocked", false)):
		return {"ok": false, "error": "that delver has not joined the workshop"}
	if key.is_empty() or DeepContent.birthstone_key(character_key, key).is_empty():
		return {"ok": false, "error": "that is not one of their Birthstones"}
	if DeepProfile.owns_birthstone(profile, character_key, key):
		return {"ok": false, "error": "that Birthstone is already theirs"}
	var price: int = DeepContent.birthstone_price(character_key, key)
	if int(profile.get("gold", 0)) < price:
		return {"ok": false, "error": "%s costs %d gold" % [str(DeepContent.birthstone_def(character_key, key).get("name", "that Birthstone")), price]}
	profile.gold = int(profile.get("gold", 0)) - price
	if not record.get("birthstones", null) is Array:
		record.birthstones = []
	record.birthstones.append(key)
	return {"ok": true, "paid": price, "key": key}

# --- coming up --------------------------------------------------------------------------------

static func conquest_purse(mine_key: String) -> int:
	## The one-off purse for beating a mine's final boss the first time.
	return maxi(0, int(DeepContent.mine(mine_key).get("first_conquest_gold", 0)))

## What each of a mine's Wardens pays the first time it falls, as a share of the mine's
## first-conquest purse: a third for the first Warden, half for the second (50 and 75 gold in
## the Quarry). A share rather than a price of its own, so a deeper mine's Wardens pay more in
## step with its bottom. Once each, ever, like the conquest purse: never a loop (GOLD.md 7).
const WARDEN_PURSE_SHARES: Array = [1.0 / 3.0, 0.5]

static func warden_index(mine_key: String, depth: int) -> int:
	## Which of a mine's Wardens stands at this depth, or -1. A run's landings wander a floor
	## either way of the written depth, and its Warden with them. The final boss is not one of
	## them, and the Rift's Wardens, every few floors without end, are none of them either.
	var depths: Array = DeepContent.mine(mine_key).get("warden_depths", [])
	for index in range(depths.size()):
		if absi(int(depths[index]) - depth) <= 1:
			return index
	return -1

static func warden_purse(mine_key: String, index: int) -> int:
	## The one-off purse for beating this Warden of a mine the first time (by its place in the
	## mine's `warden_depths`), rounded to 5 gold. 0 for no such Warden.
	if index < 0 or index >= DeepContent.mine(mine_key).get("warden_depths", []).size():
		return 0
	var share: float = float(WARDEN_PURSE_SHARES[mini(index, WARDEN_PURSE_SHARES.size() - 1)])
	return int(round(float(conquest_purse(mine_key)) * share / 5.0)) * 5

static func warden_name(mine_key: String, index: int) -> String:
	## The Warden a purse is for, by name ("The Foreman").
	var wardens: Array = DeepContent.mine(mine_key).get("wardens", [])
	if index < 0 or index >= wardens.size():
		return "a Warden"
	return str(DeepContent.creature(str(wardens[index])).get("name", "a Warden"))

# --- commissions ------------------------------------------------------------------------------
##
## Three a day, each a stone wanted: a skill, and now and then a carat, a Cut, a Clarity or an
## inclusion it must have. A commission is filled by bringing such a stone home from a mine
## (owner, December 7-8, 2026, review dec7mocks1-3; Todo K6, N7): when the haul is settled, the
## best-paying open commission each stone meets pays its price, and the stone goes the way its
## card says (kept or sold) like any other. Nothing is handed over and the vault is never looked
## at: a stone already kept, or one bought at the Market (the case, a Geode), never fills one. The Market's restock brings three new ones, paid or not; there is no swap of one.

const NEEDS: Array = ["carat", "cut", "pure", "included"]

static func commission_slots() -> int:
	return maxi(0, int(DeepContent.constant("commission_slots", 3)))

static func commission_pool(profile: Dictionary) -> Array:
	## Every skill the rock of an open mine can hold, opals aside: what a commission may ask
	## for, whether or not the player has ever seen one.
	var found: Dictionary = {}
	for key in DeepProfile.unlocked_mines(profile):
		for skill in DeepForge.skill_pool(DeepContent.mine(str(key))):
			if str(DeepContent.skill(str(skill)).get("color", "")) != DeepContent.OPAL:
				found[str(skill)] = true
	var out: Array = found.keys()
	out.sort()
	return out

static func where_found(skill: String) -> Array:
	## The mines whose rock holds a skill: the mine whose batch it is in and every mine below.
	var tier: int = int(DeepForge.batch_tiers().get(skill, 1))
	return DeepContent.mines_in_order().filter(func(k: Variant) -> bool: return DeepContent.mine_tier(str(k)) >= tier)

static func _taken(list: Array) -> Array:
	return list.map(func(c: Dictionary) -> String: return str(c.get("skill", "")))

static func _new_commission(profile: Dictionary, date: String, taken: Array) -> Dictionary:
	## One commission, drawn from a stream of its own for this player and this day, so a day
	## always offers the same ones however often the game is opened.
	var pool: Array = commission_pool(profile).filter(func(k: String) -> bool: return not taken.has(k))
	if pool.is_empty():
		pool = commission_pool(profile)
	if pool.is_empty():
		return {}
	var daily: Dictionary = profile.daily
	daily.seq = int(daily.get("seq", 0)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:%d" % [str(profile.get("id", "")), date, int(daily.seq)])
	var skill: String = str(pool[rng.randi_range(0, pool.size() - 1)])
	var need: Dictionary = {}
	if rng.randf() * 100.0 < float(DeepContent.constant("commission_requirement_pct", 50)):
		var kind: String = str(NEEDS[rng.randi_range(0, NEEDS.size() - 1)])
		match kind:
			"carat":
				var band: Dictionary = DeepForge.carat_band(DeepContent.mine(str(where_found(skill)[0])), 1)
				var soft: int = int(band.get("soft", 5))
				need = {"kind": "carat", "value": rng.randi_range(maxi(2, soft - 2), maxi(2, soft))}
			"cut":
				need = {"kind": "cut", "value": rng.randi_range(1, 3)}
			"pure":
				need = {"kind": "pure", "value": DeepContent.clear_index() + 1}
			"included":
				need = {"kind": "included", "value": 1}
	return {"id": "c%s_%d" % [date.replace("-", ""), int(daily.seq)], "skill": skill, "need": need, "reward": base_reward(skill, need), "done": false}

static func weakest(skill: String, need: Dictionary) -> Dictionary:
	## The least stone that would meet a commission: what its price is reckoned from.
	var clear: int = DeepContent.clear_index()
	var carat: int = 3
	var cut: int = 1
	var clarity: int = clear
	match str(need.get("kind", "")):
		"carat": carat = int(need.value)
		"cut": cut = int(need.value)
		"pure": clarity = int(need.value)
		"included": clarity = clear - 1
	return DeepStone.make(skill, carat, cut, clarity, [], {}, "weakest")

static func base_reward(skill: String, need: Dictionary) -> int:
	## A commission pays well over what the least stone that meets it would sell for.
	var worth: float = float(DeepStone.value(weakest(skill, need))) * float(DeepContent.constant("commission_payout_mult", 2.5))
	return maxi(5, int(round(worth / 5.0)) * 5)

static func payout(commission: Dictionary, _stone: Dictionary = {}) -> int:
	## What a commission pays: its price. The stone stays the player's to keep or sell.
	return int(commission.get("reward", 0))

static func from_the_mine(stone: Dictionary) -> bool:
	## Whether a stone came up from a mine on a run (found, dug, salvaged, a mine's own Geode),
	## the only stones a commission counts. A stone bought at the Market, an old contract's, or
	## one lent for the daily dig carries no run.
	var provenance: Variant = stone.get("provenance", {})
	return provenance is Dictionary and not str((provenance as Dictionary).get("run", "")).is_empty()

static func meets(commission: Dictionary, stone: Dictionary) -> bool:
	## Whether a stone fills a commission: read, sound, of its skill, up to what it asks, and
	## brought up from a mine.
	if bool(commission.get("done", false)) or stone.is_empty():
		return false
	if not bool(stone.get("appraised", false)) or DeepStone.is_fragile(stone) or DeepStone.is_birthstone(stone):
		return false
	if str(stone.get("skill", "")) != str(commission.get("skill", "")) or not from_the_mine(stone):
		return false
	return meets_need(commission.get("need", {}), stone)

static func meets_need(need: Dictionary, stone: Dictionary) -> bool:
	## Only what a commission asks beyond its skill: a carat, a Cut, a Clarity, an inclusion.
	match str(need.get("kind", "")):
		"carat": return int(stone.get("carat", 0)) >= int(need.value)
		"cut": return int(stone.get("cut", 0)) >= int(need.value)
		"pure": return int(stone.get("clarity", 0)) >= int(need.value)
		"included": return not stone.get("inclusions", []).is_empty()
	return true

static func need_text(need: Dictionary) -> String:
	match str(need.get("kind", "")):
		"carat": return "%d carats or more" % int(need.value)
		"cut": return "%s cut or better" % DeepContent.cut_name(int(need.value))
		"pure": return "%s or purer" % DeepContent.clarity_name(int(need.value))
		"included": return "with at least one inclusion"
	return ""

static func open_commissions(profile: Dictionary) -> Array:
	return profile.get("daily", {}).get("commissions", []).filter(func(c: Dictionary) -> bool: return not bool(c.get("done", false)))

static func commission_for(profile: Dictionary, stone: Dictionary) -> Dictionary:
	## The best-paying open commission this stone meets, or {}.
	var best: Dictionary = {}
	for commission in open_commissions(profile):
		if meets(commission, stone) and (best.is_empty() or payout(commission) > payout(best)):
			best = commission
	return best

static func wants_skill(profile: Dictionary, skill: String) -> Dictionary:
	## The best-paying open commission for a skill whatever it asks beyond it, or {}: what the
	## fork sheet flags on a mine's gem (QX_FORK).
	var best: Dictionary = {}
	for commission in open_commissions(profile):
		if str(commission.get("skill", "")) == skill and (best.is_empty() or payout(commission) > payout(best)):
			best = commission
	return best

static func haul_commissions(profile: Dictionary, stones: Array) -> Dictionary:
	## Which stone of a haul fills which open commission: {stone id: commission}. The best-paying
	## commissions are filled first, each by one stone, and a stone fills one commission at most.
	var list: Array = open_commissions(profile)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return payout(a) > payout(b))
	var out: Dictionary = {}
	for commission in list:
		var pick: Dictionary = {}
		for stone in stones:
			if out.has(str(stone.get("id", ""))) or not meets(commission, stone):
				continue
			## The least of the stones that meet it, so a finer one is left for a dearer ask.
			if pick.is_empty() or DeepProfile.better_stone(pick, stone):
				pick = stone
		if not pick.is_empty():
			out[str(pick.get("id", ""))] = commission
	return out

static func fill_commissions(profile: Dictionary, stones: Array) -> Array:
	## Pays every open commission a stone of this haul fills, and marks it done. Returns what was
	## paid: [{stone, paid, skill, need}]. The stones themselves are not touched.
	var out: Array = []
	var claims: Dictionary = haul_commissions(profile, stones)
	for stone in stones:
		var commission: Dictionary = claims.get(str(stone.get("id", "")), {})
		if commission.is_empty():
			continue
		var paid: int = payout(commission)
		profile.gold = int(profile.get("gold", 0)) + paid
		commission.done = true
		commission.paid = paid
		if profile.has("records"):
			profile.records.commissions = int(profile.records.get("commissions", 0)) + 1
		out.append({"stone": stone.duplicate(true), "paid": paid, "skill": str(commission.get("skill", "")), "need": commission.get("need", {}).duplicate()})
	return out

static func ready_count(profile: Dictionary) -> int:
	## How many open commissions a read stone waiting on the tray would fill when it is settled.
	var waiting: Array = profile.get("tray", []).filter(func(s: Dictionary) -> bool: return bool(s.get("appraised", false)))
	return haul_commissions(profile, waiting).size()

static func renew_commissions(profile: Dictionary) -> void:
	## Three new commissions in place of today's, paid or not (the restock), each for a skill
	## other than the ones they replace where the rock allows.
	if not profile.get("daily", null) is Dictionary:
		return
	var date: String = str(profile.daily.get("date", today()))
	var before: Array = _taken(profile.daily.get("commissions", []))
	profile.daily.commissions = []
	while profile.daily.commissions.size() < commission_slots():
		var made: Dictionary = _new_commission(profile, date, before + _taken(profile.daily.commissions))
		if made.is_empty():
			break
		profile.daily.commissions.append(made)

# --- the market: geodes ------------------------------------------------------------------------
##
## Two Geodes on the shelf (docs/GOLD.md §3.3): today's, which is one open mine's rock or one
## color from the deepest open mine (the day decides which), and the week's, the featured set,
## heavier and better cut and priced to match. Each holds one stone, rolled with the shelf,
## finer than the rock usually gives. Buying one cracks it at once and puts the stone on the
## tray already read, so the cracking is only the showing: quitting half-way loses nothing.

const GEODE_KINDS: Array = ["mine", "color", "featured"]
## A Geode's odds, worked out once a session per recipe: the skills it can hold and how
## likely each is, how its stones grade, and what one is worth on average.
static var _odds: Dictionary = {}

static func shelf(profile: Dictionary) -> Array:
	## Today's Geode and the week's, in that order.
	var out: Array = profile.get("daily", {}).get("shelf", []).duplicate()
	var weekly: Dictionary = profile.get("weekly", {}).get("geode", {})
	if not weekly.is_empty():
		out.append(weekly)
	return out

static func geode_luck() -> float:
	return float(DeepContent.constant("geode_luck", 4))

static func geode_opal_pct() -> float:
	return float(DeepContent.constant("geode_opal_pct", 1))

static func featured_sets() -> Array:
	var found: Variant = DeepContent.section("geodes").get("featured", [])
	return found if found is Array else []

static func day_number(date: String) -> int:
	## Days since the first of January 1970 for a "YYYY-MM-DD" day, the count the weekly
	## featured set and the daily dig turn over on.
	return int(floor(float(Time.get_unix_time_from_datetime_string(date + "T00:00:00")) / 86400.0))

static func week_number(date: String) -> int:
	return day_number(date) / 7

static func featured_set(date: String) -> Dictionary:
	## The week's featured set: the sets take turns, a week each, the same for everyone.
	var sets: Array = featured_sets()
	if sets.is_empty():
		return {}
	return sets[posmod(week_number(date), sets.size())]

static func featured_days_left(date: String) -> int:
	## How many days the week's featured set has left on the shelf, today included.
	return 7 - posmod(day_number(date), 7)

static func _featured(key: String) -> Dictionary:
	for entry in featured_sets():
		if entry is Dictionary and str(entry.get("key", "")) == key:
			return entry
	return {}

static func geode_mine(geode: Dictionary) -> Dictionary:
	var key: String = str(geode.get("mine", DeepContent.starter_mine()))
	var mine: Dictionary = DeepContent.mine(key).duplicate()
	mine.key = key
	return mine

static func geode_pool(geode: Dictionary) -> Array:
	## The skills a Geode can hold, opals aside: its mine's rock, narrowed to one color for a
	## Color Geode and to the week's set for the featured one.
	var pool: Array = DeepForge.skill_pool(geode_mine(geode)).filter(func(k: String) -> bool:
		return str(DeepContent.skill(k).get("color", "")) != DeepContent.OPAL and not DeepContent.is_transcendent(k))
	var theme: String = str(geode.get("theme", ""))
	match str(geode.get("kind", "mine")):
		"color":
			pool = pool.filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == theme)
		"featured":
			var listed: Array = _featured(theme).get("skills", [])
			pool = pool.filter(func(k: String) -> bool: return listed.has(k))
	return pool

static func geode_band(geode: Dictionary) -> Dictionary:
	## The carats a Geode's stone can weigh: from its mine's usual top to past the mine's cap.
	## The week's Geode starts a carat or more above that.
	var band: Dictionary = DeepForge.carat_band(geode_mine(geode), 1)
	var high: int = mini(int(band.get("cap", 7)) + int(DeepContent.constant("geode_carat_over_cap", 2)), DeepStone.carat_max())
	var low: int = mini(int(band.get("soft", 5)) + (int(DeepContent.constant("geode_week_carat", 1)) if bool(geode.get("weekly", false)) else 0), high)
	return {"low": low, "high": maxi(low, high), "cap": int(band.get("cap", 7))}

static func roll_geode_carat(rng: RandomNumberGenerator, band: Dictionary) -> int:
	## The mine's usual top at the least, and each carat past it half as likely as the one before.
	var carat: int = int(band.get("low", 1))
	var keep: float = float(DeepContent.constant("geode_carat_keep", 50))
	while carat < int(band.get("high", carat)) and DeepRng.chance(rng, keep):
		carat += 1
	return carat

static func roll_geode_stone(rng: RandomNumberGenerator, geode: Dictionary, stone_id: String) -> Dictionary:
	## One stone out of a Geode: the skill from its pool (or, rarely, an opal), cut and
	## cleared at the bottom of its mine with the Geode's luck on top, never Void, and as
	## heavy as `geode_band` allows. The week's Geode is never cut worse than Keen.
	return _roll_geode_stone(rng, geode, _geode_rock(geode), stone_id)

static func _geode_rock(geode: Dictionary) -> Dictionary:
	## What every stone out of this Geode is rolled from, worked out once for a run of them.
	return {"mine": geode_mine(geode), "pool": geode_pool(geode), "opals": DeepForge.opal_pool(), "band": geode_band(geode)}

static func _roll_geode_stone(rng: RandomNumberGenerator, geode: Dictionary, rock: Dictionary, stone_id: String) -> Dictionary:
	var mine: Dictionary = rock.mine
	var opals: Array = rock.opals
	var opal: bool = DeepRng.chance(rng, geode_opal_pct()) and not opals.is_empty()
	var pool: Array = opals if opal else rock.pool
	var provenance: Dictionary = {"source": "geode", "geode": str(geode.get("kind", "mine")), "mine": str(mine.key)}
	var stone: Dictionary = {}
	for _try in range(12):
		stone = DeepForge.roll_stone(rng, mine, 20, geode_luck(), provenance, stone_id, pool)
		if not DeepStone.is_fragile(stone):
			break
	## Void never forms outside a run: it grows into another inclusion (DeepForge.unvoid).
	DeepForge.unvoid(stone)
	stone.carat = roll_geode_carat(rng, rock.band)
	if bool(geode.get("weekly", false)):
		stone.cut = maxi(int(stone.get("cut", 0)), int(DeepContent.constant("geode_week_min_cut", 3)))
	return stone

static func _sound(inclusions: Array) -> Array:
	## What is frozen inside, less anything that would make the stone too fragile to leave
	## the bench: a Void stone shatters at home.
	return inclusions.filter(func(k: Variant) -> bool:
		return not DeepContent.inclusion(str(k)).get("modifiers", []).any(func(m: Variant) -> bool: return m is Dictionary and str(m.get("kind", "")) == "fragile"))

static func geode_odds(geode: Dictionary) -> Dictionary:
	## What a Geode can hold and how likely each thing is: every skill with its share, the opal
	## chance, the share of each grade (by sampling the Geode four hundred times), the carats,
	## and what one is worth on average. Every gamble shows its odds.
	var key: String = "%s:%s:%s:%s" % [str(geode.get("kind", "")), str(geode.get("theme", "")), str(geode.get("mine", "")), "w" if bool(geode.get("weekly", false)) else "d"]
	if _odds.has(key):
		return _odds[key]
	var mine: Dictionary = geode_mine(geode)
	var table: Dictionary = DeepForge.skill_table(mine, geode_pool(geode))
	var total: float = 0.0
	for skill in table:
		total += float(table[skill])
	var opal_share: float = geode_opal_pct() / 100.0 if not DeepForge.opal_pool().is_empty() else 0.0
	var skills: Array = []
	for skill in table:
		skills.append([str(skill), (1.0 - opal_share) * float(table[skill]) / maxf(total, 0.0001)])
	skills.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]) if not is_equal_approx(float(a[1]), float(b[1])) else str(a[0]) < str(b[0]))
	var tiers: Dictionary = {}
	for tier in DeepStone.TIERS:
		tiers[tier] = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("odds:" + key)
	var samples: int = 400
	var worth: float = 0.0
	var rock: Dictionary = _geode_rock(geode)
	for _i in range(samples):
		var stone: Dictionary = _roll_geode_stone(rng, geode, rock, "odds")
		tiers[str(DeepStone.grade(stone).tier)] += 1.0 / float(samples)
		worth += float(DeepStone.value(stone))
	var band: Dictionary = geode_band(geode)
	var out: Dictionary = {"skills": skills, "opals": DeepForge.opal_pool(), "opal": opal_share, "tiers": tiers,
		"worth": worth / float(samples), "carat": [int(band.low), int(band.high)], "cap": int(band.cap)}
	_odds[key] = out
	return out

static func geode_price(geode: Dictionary) -> int:
	## Well over what a Geode's stone sells for on average (`geode_price_mult` of it, more for
	## the week's), so cracking Geodes to sell what is inside always loses gold, and never
	## under the mine's own floor. Rounded to ten.
	var mult: float = float(DeepContent.constant("geode_price_mult", 1.75))
	if bool(geode.get("weekly", false)):
		mult *= float(DeepContent.constant("geode_week_price_mult", 1.2))
	var worth: float = float(geode_odds(geode).worth) * mult
	var floor_price: int = int(DeepContent.mine(str(geode.get("mine", ""))).get("geode_gold", 0))
	return maxi(floor_price, int(ceil(worth / 10.0)) * 10)

## --- Geodes found down a mine ---------------------------------------------------------------
##
## A Warden's last hoard and the odd Geode in a chamber put one in the haul: a stone still
## sealed in its rock, carrying the recipe of the Geode it is in (`geode`, see
## `DeepStone.is_geode`). It is worth more than a stone of the rock but cannot be read, set or
## put to work down there; it comes home and is cracked at the tray (`DeepProfile.appraise`).

static func geode_name(geode: Dictionary) -> String:
	var theme: String = str(geode.get("theme", ""))
	match str(geode.get("kind", "mine")):
		"color":
			return "%s Geode" % str(DeepContent.color(theme).get("name", theme.capitalize()))
		"featured":
			for entry in featured_sets():
				if str(entry.get("key", "")) == theme:
					return str(entry.get("name", "The week's Geode"))
			return "The week's Geode"
	return "%s Geode" % DeepContent.mine_name(theme).trim_prefix("The ")

static func roll_run_geode(rng: RandomNumberGenerator, mine_key: String, provenance: Dictionary, stone_id: String) -> Dictionary:
	## A Geode from the mine the party is in, as a stone for the haul: the rock's own, or one
	## color of it, the way a day's Geode on the Market is. What is inside is rolled now and
	## stays sealed until the workshop.
	var geode: Dictionary
	if rng.randi_range(0, 1) == 0:
		geode = {"kind": "mine", "theme": mine_key, "mine": mine_key}
	else:
		geode = {"kind": "color", "theme": str(DeepContent.color_KEYS[rng.randi_range(0, DeepContent.color_KEYS.size() - 1)]), "mine": mine_key}
	geode.id = stone_id
	var stone: Dictionary = roll_geode_stone(rng, geode, stone_id)
	stone.provenance.merge(provenance, true)
	stone.appraised = false
	stone.inclusions_revealed = false
	stone.geode = geode
	return stone

static func geode_rough(stone: Dictionary) -> int:
	## What a buyer gives for a Geode nobody has cracked: a share of what the stones in this
	## kind of Geode fetch on average, the same however heavy this one's stone is.
	var worth: float = float(geode_odds(stone.get("geode", {})).get("worth", 0.0))
	return maxi(6, int(round(worth * float(DeepContent.constant("geode_rough_share", 0.3)))))

static func run_geode_price(geode: Dictionary) -> int:
	## What a Geode in a chamber costs in pyrite: its price on the Market's shelf, in the
	## currency of the mine.
	return maxi(10, int(ceil(float(geode_price(geode)) * float(DeepContent.constant("geode_run_price_mult", 1.0)) / 10.0)) * 10)

static func _roll_daily_geode(profile: Dictionary, date: String, salt: int) -> Array:
	## Today's Geode: one open mine's rock or one color from the deepest open mine, whichever
	## the day picks. The same however often the game is opened; a restock (`salt`) rolls anew.
	var open: Array = DeepProfile.unlocked_mines(profile)
	if open.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:shelf:%d" % [str(profile.get("id", "")), date, salt])
	var deepest: String = str(open.back())
	var geode: Dictionary
	if rng.randi_range(0, 1) == 0:
		var any_mine: String = str(open[rng.randi_range(0, open.size() - 1)])
		geode = {"kind": "mine", "theme": any_mine, "mine": any_mine}
	else:
		geode = {"kind": "color", "theme": str(DeepContent.color_KEYS[rng.randi_range(0, DeepContent.color_KEYS.size() - 1)]), "mine": deepest}
	geode.id = "g%s_%d" % [date.replace("-", ""), salt]
	geode.stone = roll_geode_stone(rng, geode, "%s_%s" % [str(profile.get("id", "")).right(4), geode.id])
	geode.price = geode_price(geode)
	geode.bought = false
	return [geode]

static func _roll_weekly_geode(profile: Dictionary, date: String) -> Dictionary:
	## The week's Geode: the featured set from the deepest open mine's rock (or that mine's own
	## Geode when too little of the set is in reach), heavier and better cut than today's.
	var open: Array = DeepProfile.unlocked_mines(profile)
	if open.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:week" % [str(profile.get("id", "")), week_number(date)])
	var deepest: String = str(open.back())
	var featured: Dictionary = featured_set(date)
	var geode: Dictionary = {"kind": "featured", "theme": str(featured.get("key", "")), "mine": deepest, "weekly": true}
	if featured.is_empty() or geode_pool(geode).size() < 3:
		geode = {"kind": "mine", "theme": deepest, "mine": deepest, "weekly": true}
	geode.id = "w%d" % week_number(date)
	geode.stone = roll_geode_stone(rng, geode, "%s_%s" % [str(profile.get("id", "")).right(4), geode.id])
	geode.price = geode_price(geode)
	geode.bought = false
	return geode

static func open_geode(profile: Dictionary, geode_id: String) -> Dictionary:
	## Buys a Geode off the shelf and cracks it: the gold is taken, the stone goes on the tray
	## already read, and the Geode stays on the shelf, open, until it is restocked.
	var geode: Dictionary = {}
	for candidate in shelf(profile):
		if str(candidate.get("id", "")) == geode_id:
			geode = candidate
	if geode.is_empty():
		return {"ok": false, "error": "no such Geode on the shelf"}
	if bool(geode.get("bought", false)):
		return {"ok": false, "error": "that Geode is already open"}
	var price: int = int(geode.get("price", 0))
	if int(profile.get("gold", 0)) < price:
		return {"ok": false, "error": "that Geode costs %d gold" % price}
	profile.gold = int(profile.gold) - price
	geode.bought = true
	var stone: Dictionary = geode.get("stone", {}).duplicate(true)
	stone.appraised = true
	stone.inclusions_revealed = true
	if not stone.get("provenance", null) is Dictionary:
		stone.provenance = {}
	stone.provenance.date = today()
	profile.tray.append(stone)
	DeepProfile.saw(profile, str(stone.get("skill", "")))
	if profile.has("records"):
		profile.records.geodes = int(profile.records.get("geodes", 0)) + 1
	return {"ok": true, "paid": price, "stone": stone, "geode": geode}

# --- the market: cut and read stones ------------------------------------------------------------
##
## Three stones a day, already cut and read: skill, carat, Cut, Clarity and inclusions all on
## show. Never an opal or a Transcendent, never fragile. There is no gamble in them, so they
## cost more than a Geode's stone of the same worth would (`case_price_mult` of what one sells
## for). Bought, a stone goes into the vault in place of the one of its skill already kept,
## which is let go for nothing.

const CASE_SIZE: int = 3

static func case_stones(profile: Dictionary) -> Array:
	return profile.get("daily", {}).get("case", [])

static func case_price(stone: Dictionary) -> int:
	return maxi(int(DeepContent.constant("case_gold_min", 30)), int(ceil(float(DeepStone.value(stone)) * float(DeepContent.constant("case_price_mult", 2.5)) / 10.0)) * 10)

static func _roll_case(profile: Dictionary, date: String, salt: int) -> Array:
	var open: Array = DeepProfile.unlocked_mines(profile)
	if open.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:case:%d" % [str(profile.get("id", "")), date, salt])
	var out: Array = []
	var taken: Array = []
	for index in range(CASE_SIZE):
		var key: String = str(open[rng.randi_range(0, open.size() - 1)])
		var mine: Dictionary = DeepContent.mine(key).duplicate()
		mine.key = key
		var bottom: int = DeepContent.mine_bottom(key)
		if bottom <= 0:
			bottom = 24
		var pool: Array = DeepForge.skill_pool(mine).filter(func(k: String) -> bool:
			return str(DeepContent.skill(k).get("color", "")) != DeepContent.OPAL and not DeepContent.is_transcendent(k) and not taken.has(k))
		if pool.is_empty():
			continue
		var stone: Dictionary = {}
		var id: String = "c%s_%d_%d" % [date.replace("-", ""), salt, index]
		for _try in range(12):
			stone = DeepForge.roll_stone(rng, mine, rng.randi_range(maxi(1, bottom / 2), bottom), float(DeepContent.constant("case_luck", 2)),
				{"source": "market", "mine": key}, "%s_%s" % [str(profile.get("id", "")).right(4), id], pool)
			if not DeepStone.is_fragile(stone):
				break
		DeepForge.unvoid(stone)
		stone.appraised = true
		stone.inclusions_revealed = true
		taken.append(str(stone.get("skill", "")))
		out.append({"id": id, "stone": stone, "price": case_price(stone), "bought": false})
	return out

static func buy_case(profile: Dictionary, case_id: String) -> Dictionary:
	## Buys a stone out of the case: into the vault, in place of the one of its skill already kept.
	var entry: Dictionary = {}
	for candidate in case_stones(profile):
		if str(candidate.get("id", "")) == case_id:
			entry = candidate
	if entry.is_empty():
		return {"ok": false, "error": "no such stone in the case"}
	if bool(entry.get("bought", false)):
		return {"ok": false, "error": "that stone is sold"}
	var price: int = int(entry.get("price", 0))
	if int(profile.get("gold", 0)) < price:
		return {"ok": false, "error": "that stone costs %d gold" % price}
	profile.gold = int(profile.gold) - price
	entry.bought = true
	var stone: Dictionary = entry.stone.duplicate(true)
	stone.id = DeepProfile._id(profile, "st")
	if not stone.get("provenance", null) is Dictionary:
		stone.provenance = {}
	stone.provenance.date = today()
	var kept: Dictionary = DeepProfile.keep(profile, stone)
	return {"ok": true, "paid": price, "stone": stone, "replaced": kept.get("replaced", {})}

# --- the market: the Wheel, the Oven and the Flux --------------------------------------------------
##
## Once a day each, a vault stone can be put back on the wheel (its Cut drawn again) or into the
## oven (its Clarity, and so what is frozen inside it, drawn again). It is the mine's own
## gamble, run at home at the luck of the stone's own mine and depth: the result is always
## different from what went in, better or worse, and one stone in `rework_break_pct` hundred
## does not come back at all. The price follows what the stone is worth.
##
## The Flux (owner, December 8, 2026, review dec7mocks3-4, in place of the trade-up contract)
## works a stone's weight the other way: it never goes down. The stone gains a carat, now and then
## two or three, or it shatters, and the heavier it is the likelier that is: 8% at 1 carat, rising
## evenly to 80% at 23 (`flux_break_low`, `flux_break_high`). Never past 24 carats. Its Cut, its
## Clarity and its skill stay. Same price, once a day, and again after a restock.

const REWORKS: Array = ["cut", "clarity", "carat"]
## Which page of the Market each machine is, by what it works.
const MACHINE_VIEWS: Dictionary = {"cut": "wheel", "clarity": "oven", "carat": "flux"}

static func rework_price(stone: Dictionary) -> int:
	return maxi(int(DeepContent.constant("rework_gold_min", 25)), int(ceil(float(DeepStone.value(stone)) * float(DeepContent.constant("rework_price_mult", 0.5)) / 5.0)) * 5)

static func rework_break_pct() -> float:
	return float(DeepContent.constant("rework_break_pct", 4))

static func flux_break_pct(carat: int) -> float:
	## The Flux's risk for a stone of this weight: from `flux_break_low` at 1 carat to
	## `flux_break_high` at 23, evenly between.
	var low: float = float(DeepContent.constant("flux_break_low", 8))
	var high: float = float(DeepContent.constant("flux_break_high", 80))
	var top: int = maxi(2, DeepStone.carat_max() - 1)
	return lerpf(low, high, clampf(float(clampi(carat, 1, top) - 1) / float(top - 1), 0.0, 1.0))

static func flux_growth() -> Array:
	## How much a stone that comes through the Flux gains: [[carats, weight], ...], one carat
	## most often, two now and then, three rarely.
	var weights: Array = DeepContent.constant("flux_growth", [75, 20, 5])
	var out: Array = []
	for index in range(weights.size()):
		out.append([index + 1, float(weights[index])])
	return out

static func machine_break_pct(stone: Dictionary, kind: String) -> float:
	## The chance a stone does not come back from a machine, in percent.
	return flux_break_pct(int(stone.get("carat", 1))) if kind == "carat" else rework_break_pct()

static func rework_used(profile: Dictionary, kind: String) -> bool:
	## Whether the day's go at the Wheel (or the Oven, or the Flux) is spent. The Market's restock
	## opens it again (K8, November 16, 2026: no dearer second goes; the restock is the price of
	## another).
	var daily: Dictionary = profile.get("daily", {})
	return bool(daily.get("rework_" + kind, false)) or int(daily.get("rework_%s_goes" % kind, 0)) > 0

static func machine_name(kind: String) -> String:
	return {"cut": "Wheel", "clarity": "Oven", "carat": "Flux"}.get(kind, "Wheel")

static func rework_refusal(profile: Dictionary, skill: String, kind: String) -> String:
	## Why a vault stone cannot go on the Wheel, into the Oven or the Flux, or "".
	if not kind in REWORKS:
		return "no such service"
	if rework_used(profile, kind):
		return "The %s has been used today. %s" % [machine_name(kind), "It opens again tomorrow." if restocked_today(profile) else "A restock at the counter opens it again."]
	var stone: Dictionary = DeepProfile.owned(profile, skill)
	if stone.is_empty():
		return "Only stones in your vault can be reworked."
	if DeepStone.is_birthstone(stone) or DeepContent.is_transcendent(skill):
		return "That stone cannot be reworked."
	if kind == "carat" and int(stone.get("carat", 1)) >= DeepStone.carat_max():
		return "It is as heavy as a stone can be."
	if int(profile.get("gold", 0)) < rework_price(stone):
		return "That costs %d gold." % rework_price(stone)
	return ""

static func _rework_ground(stone: Dictionary) -> Array:
	## The mine and depth a stone was found at, which its reroll draws at the luck of.
	var provenance: Dictionary = stone.get("provenance", {}) if stone.get("provenance", null) is Dictionary else {}
	var key: String = str(provenance.get("mine", DeepContent.starter_mine()))
	if DeepContent.mine(key).is_empty():
		key = DeepContent.starter_mine()
	var mine: Dictionary = DeepContent.mine(key).duplicate()
	mine.key = key
	return [mine, maxi(1, int(provenance.get("depth", 10)))]

static func rework_odds(stone: Dictionary, kind: String) -> Array:
	## What a machine could make of this stone: [value, share] for every Cut or Clarity rung (never
	## the one it is on), or every weight the Flux could leave it at, and last ["break", share]
	## for the stone lost.
	var out: Array = []
	if kind == "carat":
		var carat: int = int(stone.get("carat", 1))
		var lost: float = flux_break_pct(carat) / 100.0
		var growth: Array = flux_growth()
		var sum: float = 0.0
		for entry in growth:
			sum += float(entry[1])
		var shares: Dictionary = {}
		for entry in growth:
			var to: int = mini(DeepStone.carat_max(), carat + int(entry[0]))
			shares[to] = float(shares.get(to, 0.0)) + (1.0 - lost) * float(entry[1]) / maxf(sum, 0.0001)
		var weights: Array = shares.keys()
		weights.sort()
		for to in weights:
			out.append([int(to), float(shares[to])])
		out.append(["break", lost])
		return out
	var ground: Array = _rework_ground(stone)
	var q: float = DeepForge.luck(ground[0], int(ground[1]), 0.0)
	var current: int = int(stone.get("cut" if kind == "cut" else "clarity", 0))
	var weights: Array = DeepForge.cut_weights(q, current) if kind == "cut" else DeepForge.clarity_weights(q, current)
	var total: float = 0.0
	for w in weights:
		total += float(w)
	var whole: float = 1.0 - rework_break_pct() / 100.0
	for index in range(weights.size()):
		if float(weights[index]) > 0.0:
			out.append([index, whole * float(weights[index]) / maxf(total, 0.0001)])
	out.append(["break", rework_break_pct() / 100.0])
	return out

static func rework(profile: Dictionary, skill: String, kind: String, rng: RandomNumberGenerator = null) -> Dictionary:
	## Puts a vault stone on the Wheel ("cut"), into the Oven ("clarity") or the Flux ("carat").
	## Returns {ok, broke, was, now, stone, paid}. A broken stone is gone from the vault and every
	## loadout.
	var refusal: String = rework_refusal(profile, skill, kind)
	if not refusal.is_empty():
		return {"ok": false, "error": refusal}
	var stone: Dictionary = profile.vault[skill]
	var paid: int = rework_price(stone)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	profile.gold = int(profile.gold) - paid
	if not profile.get("daily", null) is Dictionary:
		profile.daily = {}
	profile.daily["rework_" + kind] = true
	var was: int = int(stone.get(kind, 0))
	if DeepRng.chance(rng, machine_break_pct(stone, kind)):
		var lost: Dictionary = stone.duplicate(true)
		DeepProfile.lose(profile, skill)
		return {"ok": true, "broke": true, "was": was, "now": was, "stone": lost, "paid": paid}
	if kind == "carat":
		var table: Dictionary = {}
		for entry in flux_growth():
			table[str(entry[0])] = float(entry[1])
		var gained: int = int(DeepRng.weighted_key(rng, table))
		stone.carat = mini(DeepStone.carat_max(), was + maxi(1, gained))
	else:
		var ground: Array = _rework_ground(stone)
		if kind == "cut":
			DeepForge.reroll_cut(rng, stone, ground[0], int(ground[1]))
		else:
			DeepForge.reroll_clarity(rng, stone, ground[0], int(ground[1]))
			DeepForge.unvoid(stone)
	if not stone.get("provenance", null) is Dictionary:
		stone.provenance = {}
	stone.provenance.reworked = int(stone.provenance.get("reworked", 0)) + 1
	DeepProfile.regrade(profile, stone)
	return {"ok": true, "broke": false, "was": was, "now": int(stone.get(kind, 0)), "stone": stone.duplicate(true), "paid": paid}

# --- the market: restocking ----------------------------------------------------------------------

static func restock_price() -> int:
	return int(DeepContent.constant("restock_gold", 100))

static func restocked_today(profile: Dictionary) -> bool:
	return bool(profile.get("daily", {}).get("restocked", false))

static func restock(profile: Dictionary) -> Dictionary:
	## Once a day, for gold: a new Geode of the day, three new cut stones and three new
	## commissions (paid ones too; owner, December 7, 2026), and the Wheel and the Oven open
	## again if today's go was spent (K8, November 16, 2026), and so does the Flux. The week's
	## Geode stays as it is.
	if restocked_today(profile):
		return {"ok": false, "error": "The market has been restocked today."}
	if int(profile.get("gold", 0)) < restock_price():
		return {"ok": false, "error": "A restock costs %d gold." % restock_price()}
	var date: String = str(profile.get("daily", {}).get("date", today()))
	profile.gold = int(profile.gold) - restock_price()
	profile.daily.restocked = true
	profile.daily.shelf = _roll_daily_geode(profile, date, 1)
	profile.daily.case = _roll_case(profile, date, 1)
	renew_commissions(profile)
	for kind in REWORKS:
		profile.daily.erase("rework_" + kind)
		profile.daily.erase("rework_%s_goes" % kind)
	profile.daily.erase("geode_again")
	return {"ok": true, "paid": restock_price()}

# --- contracts ---------------------------------------------------------------------------------
## The trade-up contract (five stones of one grade in, one of the next grade out) was taken out on
## December 8, 2026 (owner, review dec7mocks2-4: every input was a last copy, and none of the
## replacements tried read well); the Flux took its row on the bench. Stones a contract made
## keep their provenance ("by contract"), and the ledger keeps its count.

# --- the daily dig -----------------------------------------------------------------------------
##
## One seam a day, the same for every player on the same build (docs/GOLD.md §4.2): the seed
## comes from the day and the pack, so nobody needs a server to agree on it. The dig always
## starts at the top of the Quarry and goes on down through every mine into the Rift for as
## long as the party wants. The seed deals the day's cards (a rail rule, a hazard, a blessing
## and a twist, never two cards of one group) and one lapidary for the whole party. Nothing
## found comes home: what each player brings up is scored (their pyrite and the worth of their
## stones) and the score is paid in gold. A later attempt the same day pays only the gold its
## score adds to the day's best.

## Raised whenever what a seed means changes, so two builds that would play a day's seam
## differently never claim to be playing the same one.
const DAILY_RULES: int = 2
## The kinds of card a day is dealt, in the order they are dealt.
const DAILY_KINDS: Array = ["rail", "hazard", "blessing", "twist"]
## How many stones the rail rules that fill the bag put in it.
const SEALED_TRAY_STONES: int = 12
const BIG_HAUL_STONES: int = 15

static func daily_seed(date: String) -> int:
	return hash("deep-cut-daily:%s:%s:%d" % [date, str(DeepContent.pack().get("version", 1)), DAILY_RULES])

static func daily_modifiers(kind: String = "") -> Array:
	## The card keys of one kind ("rail", "hazard", "blessing" or "twist"), sorted, or every one.
	var out: Array = []
	for key in DeepContent.section("daily_modifiers"):
		if kind.is_empty() or str(DeepContent.entry("daily_modifiers", str(key)).get("kind", "")) == kind:
			out.append(str(key))
	out.sort()
	return out

static func daily_mod(key: String) -> Dictionary:
	return DeepContent.entry("daily_modifiers", key)

static func daily_plan(date: String = "") -> Dictionary:
	## What the day's seed decides: {date, seed, mine (the starter mine), lapidary (one for the
	## whole party), rail (the rail rule), mods (the hazard, blessing and twist)}, and what some
	## cards need decided with them: `drought` (the color the rock holds back), `dice` (the bowl
	## on a day of Strangers' Dice), `birthstone` (whose Birthstone is borrowed) and `trick` (the
	## one skill of a One Trick rail).
	if date.is_empty():
		date = today()
	var rng := RandomNumberGenerator.new()
	rng.seed = daily_seed(date)
	var lapidaries: Array = DeepContent.characters_in_unlock_order()
	var lapidary: String = str(lapidaries[rng.randi_range(0, lapidaries.size() - 1)]) if not lapidaries.is_empty() else DeepContent.starter_character()
	var deal: Dictionary = DeepContent.constant("daily_deal", {"rail": 1, "hazard": 1, "blessing": 1, "twist": 1})
	var dealt: Dictionary = {}
	var groups: Array = []
	for kind in DAILY_KINDS:
		var picks: Array = []
		for _n in range(int(deal.get(kind, 0))):
			## Two cards of one group never share a day: they would cancel out or stack into
			## something nobody could dig.
			var table: Dictionary = {}
			for key in daily_modifiers(kind):
				var group: String = str(daily_mod(key).get("group", ""))
				if picks.has(key) or (not group.is_empty() and groups.has(group)):
					continue
				table[key] = maxf(0.0, float(daily_mod(key).get("weight", 1)))
			var picked: String = DeepRng.weighted_key(rng, table)
			if picked.is_empty():
				break
			picks.append(picked)
			var group: String = str(daily_mod(picked).get("group", ""))
			if not group.is_empty():
				groups.append(group)
		dealt[kind] = picks
	var rail: String = str(dealt.rail[0]) if not dealt.get("rail", []).is_empty() else "LENT_RAIL"
	var mods: Array = dealt.get("hazard", []) + dealt.get("blessing", []) + dealt.get("twist", [])
	var plan: Dictionary = {"date": date, "seed": daily_seed(date), "mine": DeepContent.starter_mine(), "lapidary": lapidary, "rail": rail, "mods": mods}
	if mods.has("DROUGHT"):
		plan.drought = str(DeepContent.color_KEYS[rng.randi_range(0, DeepContent.color_KEYS.size() - 1)])
	if mods.has("STRANGERS_DICE"):
		var refs: Array = []
		for key in lapidaries:
			refs.append_array(DeepContent.character(str(key)).get("dice", []))
		var count: int = DeepContent.character(lapidary).get("dice", []).size()
		plan.dice = DeepRng.shuffled(rng, refs).slice(0, maxi(1, count))
	if mods.has("BORROWED_BIRTHSTONE"):
		var others: Array = lapidaries.filter(func(k: Variant) -> bool: return str(k) != lapidary)
		plan.birthstone = str(others[rng.randi_range(0, others.size() - 1)]) if not others.is_empty() else lapidary
	if rail == "ONE_TRICK":
		plan.trick = _trick_skill(rng, lapidary, str(plan.mine))
	## The day's Birthstone: one of the lapidary's three (`worn`), lent whether or not anyone
	## owns it, and on a Borrowed Birthstone day one of the lender's three (`birthstone_key`).
	## Drawn from numbers of their own, so the rest of the day's plan is what it was before
	## there were variants.
	var stones := RandomNumberGenerator.new()
	stones.seed = hash("%s birthstone" % date)
	var own: Array = DeepContent.birthstone_keys(lapidary)
	plan.worn = str(own[stones.randi_range(0, own.size() - 1)])
	if plan.has("birthstone"):
		var lent: Array = DeepContent.birthstone_keys(str(plan.birthstone))
		plan.birthstone_key = str(lent[stones.randi_range(0, lent.size() - 1)])
	return plan

static func _trick_skill(rng: RandomNumberGenerator, lapidary: String, mine_key: String) -> String:
	## The skill a One Trick rail is made of: of the color that fills the most of the lapidary's
	## sockets (a Rainbow socket shows every color, a two-tone socket either of its two),
	## drawn the way the rock draws them.
	var sockets: Array = DeepContent.character(lapidary).get("sockets", [])
	var best: Array = []
	var most: int = -1
	for color in DeepContent.color_KEYS:
		var fits: int = sockets.filter(func(s: Variant) -> bool: return DeepContent.socket_colors(str(s)).has(str(color))).size()
		if fits > most:
			most = fits
			best = [str(color)]
		elif fits == most:
			best.append(str(color))
	var color: String = str(best[rng.randi_range(0, best.size() - 1)]) if not best.is_empty() else "RED"
	var mine: Dictionary = DeepContent.mine(mine_key).duplicate()
	mine.key = mine_key
	var pool: Array = _lent_pool(mine).filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == color)
	return DeepForge.roll_skill(rng, mine, pool) if not pool.is_empty() else ""

static func daily_lapidary(plan: Dictionary, _seat: int = 0) -> String:
	## Everyone in the party goes down as the day's one lapidary.
	return str(plan.get("lapidary", DeepContent.starter_character()))

static func _lent_pool(mine: Dictionary) -> Array:
	return DeepForge.skill_pool(mine).filter(func(k: String) -> bool:
		return str(DeepContent.skill(k).get("color", "")) != DeepContent.OPAL and not DeepContent.is_transcendent(k))

static func _lent_stone(rng: RandomNumberGenerator, mine: Dictionary, pool: Array, id: String, min_tier: String = "", read: bool = true) -> Dictionary:
	## One stone the day lends: rolled at the bottom of the mine's luck the way a temporary
	## stone is, drawn again until it reaches `min_tier` (Precious unless said otherwise), never
	## fragile in itself, and marked as a loan: fragile, temporary and lent, so it shatters
	## quietly at the end and never scores.
	var depth: int = int(DeepContent.constant("temporary_depth", 20))
	var luck: float = float(DeepContent.constant("temporary_luck", 4))
	var wanted: int = DeepStone.TIERS.find(min_tier if not min_tier.is_empty() else str(DeepContent.constant("temporary_min_tier", "PRECIOUS")))
	var stone: Dictionary = {}
	for attempt in range(16):
		stone = DeepForge.roll_stone(rng, mine, depth, luck + float(attempt) * 2.0, {"source": "daily", "mine": str(mine.get("key", ""))}, id, pool)
		if not DeepStone.is_fragile(stone) and DeepStone.TIERS.find(str(DeepStone.grade(stone).tier)) >= wanted:
			break
	stone.inclusions = _sound(stone.get("inclusions", []))
	stone.appraised = read
	stone.inclusions_revealed = read
	stone.fragile = true
	stone.temporary = true
	stone.lent = true
	return stone

static func daily_rail(plan: Dictionary, character: String, seat: int) -> Array:
	## The rail the day lends a seat, socket by socket (null for an empty one), by the day's rail
	## rule: a lent stone of its color in every socket, the day's one skill wherever it fits, or
	## nothing at all for the rules that fill the bag or offer a draft instead. An Heirloom or a
	## Borrowed Opal is set on top of whatever the rule left.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:rail:%d" % [int(plan.get("seed", 0)), seat])
	var mine_key: String = str(plan.get("mine", DeepContent.starter_mine()))
	var mine: Dictionary = DeepContent.mine(mine_key).duplicate()
	mine.key = mine_key
	var pool: Array = _lent_pool(mine)
	var sockets: Array = DeepContent.character(character).get("sockets", [])
	var rail: Array = []
	rail.resize(sockets.size())
	var rule: String = str(plan.get("rail", "LENT_RAIL"))
	var used: Array = []
	for index in range(sockets.size()):
		var socket: String = str(sockets[index])
		var color: String = _socket_color_draw(rng, socket)
		match rule:
			"LENT_RAIL":
				var of_color: Array = pool.filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == color)
				var fresh: Array = of_color.filter(func(k: String) -> bool: return not used.has(k))
				var choices: Array = fresh if not fresh.is_empty() else (of_color if not of_color.is_empty() else pool)
				rail[index] = _lent_stone(rng, mine, choices, "daily_%d_%d" % [seat, index])
				used.append(str(rail[index].skill))
			"ONE_TRICK":
				var trick: String = str(plan.get("trick", ""))
				if not trick.is_empty() and DeepStone.fits(DeepStone.make(trick, 1, 0, DeepContent.clear_index(), [], {}, "probe"), socket):
					rail[index] = _lent_stone(rng, mine, [trick], "daily_%d_%d" % [seat, index])
	var mods: Array = plan.get("mods", [])
	var any_sockets: Array = []
	for index in range(sockets.size()):
		if DeepContent.is_rainbow(str(sockets[index])):
			any_sockets.append(index)
	## A Borrowed Opal takes the last Rainbow socket; an Heirloom goes in another Rainbow, or
	## failing that any other socket (in the socket's own color), so the two never share one
	## and the opal does not take the Heirloom's place on a rail with one Rainbow (Florin's).
	var opal_at: int = int(any_sockets[any_sockets.size() - 1]) if mods.has("BORROWED_OPAL") and not any_sockets.is_empty() and not DeepForge.opal_pool().is_empty() else -1
	if mods.has("HEIRLOOM") and not sockets.is_empty():
		var at: int = -1
		for index in any_sockets + range(sockets.size()):
			if int(index) != opal_at:
				at = int(index)
				break
		at = maxi(at, 0)
		var socket: String = str(sockets[at])
		var color: String = _socket_color_draw(rng, socket)
		var of_color: Array = pool.filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == color)
		rail[at] = _heirloom(rng, mine, of_color if not of_color.is_empty() else pool, "daily_%d_heirloom" % seat)
	if mods.has("BORROWED_OPAL") and not any_sockets.is_empty() and not DeepForge.opal_pool().is_empty():
		var at: int = int(any_sockets[any_sockets.size() - 1])
		rail[at] = _lent_stone(rng, mine, DeepForge.opal_pool(), "daily_%d_opal" % seat, "ROUGH")
	return rail

static func _socket_color_draw(rng: RandomNumberGenerator, socket: String) -> String:
	## One of the colors a socket shows, drawn at random: its own for a plain socket, either
	## for a two-tone one, any of the six for a Rainbow.
	var shown: Array = DeepContent.socket_colors(socket)
	if shown.is_empty():
		shown = DeepContent.color_KEYS.duplicate()
	return str(shown[rng.randi_range(0, shown.size() - 1)])

static func _heirloom(rng: RandomNumberGenerator, mine: Dictionary, pool: Array, id: String) -> Dictionary:
	## An Heirloom: no rock near the top gives up an Exquisite stone, so it is made rather than
	## rolled. A Perfect, Flawless stone of a skill the rock holds, as heavy as Exquisite needs.
	var skill: String = DeepForge.roll_skill(rng, mine, pool)
	var stone: Dictionary = DeepStone.make(skill, 12, DeepPatterns.STEPS - 1, DeepContent.clarities().size() - 1, [], {"source": "daily", "mine": str(mine.get("key", ""))}, id)
	var wanted: int = DeepStone.TIERS.find("EXQUISITE")
	while DeepStone.TIERS.find(str(DeepStone.grade(stone).tier)) < wanted and int(stone.carat) < DeepStone.carat_max():
		stone.carat = int(stone.carat) + 1
	stone.appraised = true
	stone.inclusions_revealed = true
	stone.fragile = true
	stone.temporary = true
	stone.lent = true
	return stone

static func daily_bag(plan: Dictionary, character: String, seat: int) -> Array:
	## What the day puts in a seat's bag before the first floor: a dozen read stones on a day of
	## the Sealed Tray, in the colors of the lapidary's sockets so every socket has a choice; a
	## bag full of raw stones on a day of the Big Haul. All of them lent: none ever scores.
	var rule: String = str(plan.get("rail", ""))
	if not rule in ["SEALED_TRAY", "BIG_HAUL"]:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:bag:%d" % [int(plan.get("seed", 0)), seat])
	var mine_key: String = str(plan.get("mine", DeepContent.starter_mine()))
	var mine: Dictionary = DeepContent.mine(mine_key).duplicate()
	mine.key = mine_key
	var pool: Array = _lent_pool(mine)
	var sockets: Array = DeepContent.character(character).get("sockets", [])
	var out: Array = []
	var used: Array = []
	var count: int = SEALED_TRAY_STONES if rule == "SEALED_TRAY" else BIG_HAUL_STONES
	for index in range(count):
		if rule == "BIG_HAUL":
			## Stones as the rock gives them, a little way down: raw, to be read on the way.
			var stone: Dictionary = DeepForge.roll_stone(rng, mine, 12, 2.0, {"source": "daily", "mine": mine_key}, "daily_%d_bag%d" % [seat, index], pool)
			stone.inclusions = _sound(stone.get("inclusions", []))
			stone.appraised = false
			stone.inclusions_revealed = false
			stone.fragile = true
			stone.temporary = true
			stone.lent = true
			out.append(stone)
			continue
		var socket: String = str(sockets[index % sockets.size()]) if not sockets.is_empty() else DeepContent.SOCKET_RAINBOW
		var color: String = _socket_color_draw(rng, socket)
		var of_color: Array = pool.filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == color)
		var fresh: Array = of_color.filter(func(k: String) -> bool: return not used.has(k))
		var choices: Array = fresh if not fresh.is_empty() else (of_color if not of_color.is_empty() else pool)
		var lent: Dictionary = _lent_stone(rng, mine, choices, "daily_%d_bag%d" % [seat, index], "FINE")
		used.append(str(lent.skill))
		out.append(lent)
	return out

static func daily_dice(plan: Dictionary, character: String, seat: int) -> Array:
	## The bowl a seat goes down with: the lapidary's own dice, or on a day of Strangers' Dice
	## the day's draw from every lapidary's.
	var refs: Array = plan.get("dice", DeepContent.character(character).get("dice", []))
	var dice: Array = []
	for index in range(refs.size()):
		dice.append(DeepForge.die_from(refs[index], "daily_d%d_%d" % [seat, index]))
	return dice

static func daily_config(date: String, players: Array, run_id: String = "") -> Dictionary:
	## The run a party digs today: `players` are lobby members in seat order ({id, name, ...}).
	## Everyone goes down as the day's lapidary, with what the day's rail rule lends and the
	## day's dice, nothing of their own.
	var plan: Dictionary = daily_plan(date)
	var character: String = daily_lapidary(plan)
	var seated: Array = []
	for seat in range(players.size()):
		var member: Dictionary = players[seat]
		seated.append({"id": str(member.get("id", "p%d" % seat)), "name": str(member.get("name", DeepProfile.DEFAULT_NAME)), "character": character,
			"rail": daily_rail(plan, character, seat), "dice": daily_dice(plan, character, seat), "bag": daily_bag(plan, character, seat),
			"sockets": DeepContent.character(character).get("sockets", []).size(), "insured": false, "last_depth": 0, "last_outcome": "",
			"birthstone": str(plan.get("worn", ""))})
	if run_id.is_empty():
		run_id = "daily%s%06x" % [date.replace("-", ""), randi() & 0xffffff]
	var daily: Dictionary = {"date": date, "rail": str(plan.rail), "mods": plan.mods.duplicate()}
	for key in ["drought", "birthstone", "birthstone_key", "worn", "trick"]:
		if plan.has(key):
			daily[key] = plan[key]
	return {"seed": int(plan.seed), "run_id": run_id, "mine": str(plan.mine), "players": seated, "daily": daily}

static func daily_eligible(profile: Dictionary) -> bool:
	## The daily seam pays lapidaries who have beaten the first mine at least once.
	return bool(profile.get("mines", {}).get(DeepContent.starter_mine(), {}).get("boss", false))

static func dig(profile: Dictionary) -> Dictionary:
	## This player's record of their last day at the seam:
	## {date, best_score, best_gold, runs, run_id}.
	var found: Variant = profile.get("dig", {})
	return found if found is Dictionary else {}

static func daily_best(profile: Dictionary, date: String = "") -> Dictionary:
	## The day's best so far: {score, gold, runs}, all nought before the first attempt.
	var record: Dictionary = dig(profile)
	if str(record.get("date", "")) != (date if not date.is_empty() else today()):
		return {"score": 0, "gold": 0, "runs": 0}
	return {"score": int(record.get("best_score", 0)), "gold": int(record.get("best_gold", 0)), "runs": int(record.get("runs", 0))}

static func daily_reach(profile: Dictionary, date: String = "") -> Dictionary:
	## How far this player has dug the day's seam, over every attempt today: a record for each
	## mine reached, {unlocked, deepest, wardens, boss}, the way a mine's own records read.
	## Empty before the first attempt.
	var record: Dictionary = dig(profile)
	if str(record.get("date", "")) != (date if not date.is_empty() else today()):
		return {}
	var found: Variant = record.get("mines", {})
	return found if found is Dictionary else {}

static func note_daily_reach(profile: Dictionary, date: String, visited: Array) -> void:
	## Adds a finished attempt's mines to the day's reach: the deepest of each attempt, every
	## Warden beaten in any of them, the boss if it fell in one.
	var record: Dictionary = dig(profile)
	if str(record.get("date", "")) != date:
		return
	if not record.get("mines", null) is Dictionary:
		record.mines = {}
	for entry in visited:
		var key: String = str(entry.get("mine", ""))
		if key.is_empty():
			continue
		var reached: Dictionary = record.mines.get(key, {"unlocked": true, "deepest": 0, "wardens": [], "boss": false})
		reached.deepest = maxi(int(reached.get("deepest", 0)), int(entry.get("deepest", 0)))
		for depth in entry.get("wardens", []):
			if not DeepPatch.holds(reached.wardens, int(depth)):
				reached.wardens.append(int(depth))
		reached.boss = bool(reached.get("boss", false)) or bool(entry.get("boss", false))
		record.mines[key] = reached
	profile.dig = record

static func daily_played(profile: Dictionary, date: String = "") -> bool:
	return int(daily_best(profile, date).runs) > 0

static func daily_state(profile: Dictionary, date: String = "") -> String:
	## "locked" (the Quarry not beaten yet: digging pays nothing), "played" (dug at least once
	## today: another attempt pays only what it adds to the best), or "fresh". What a lobby is
	## told, so the party knows where everyone stands.
	if not daily_eligible(profile):
		return "locked"
	return "played" if daily_played(profile, date) else "fresh"

static func begin_daily(profile: Dictionary, run: Dictionary) -> Dictionary:
	## Each machine notes its own player's attempt when a daily run reaches it, and says what it
	## is up against: {date, again (this run was already noted), eligible, best_score, best_gold}.
	var daily: Dictionary = run.get("daily", {})
	var run_id: String = str(run.get("run_id", ""))
	if daily.is_empty() or run_id.is_empty():
		return {}
	var date: String = str(daily.get("date", ""))
	var record: Dictionary = dig(profile).duplicate()
	if str(record.get("date", "")) != date:
		record = {"date": date, "best_score": 0, "best_gold": 0, "runs": 0, "run_id": ""}
	var again: bool = str(record.get("run_id", "")) == run_id
	if not again:
		record.runs = int(record.get("runs", 0)) + 1
		record.run_id = run_id
	profile.dig = record
	return {"date": date, "again": again, "eligible": daily_eligible(profile), "best_score": int(record.get("best_score", 0)), "best_gold": int(record.get("best_gold", 0))}

static func daily_score(result: Dictionary, player_id: String) -> Dictionary:
	## What one player brought up from the day's seam: the worth of every stone of theirs that
	## came up (never a lent one, never a fragile one) and, unless the party fell, the pyrite in
	## their pocket. A fall scores only what the salvage dice saved.
	var brought: Dictionary = result.get("players", {}).get(player_id, {})
	var fell: bool = str(result.get("outcome", "")) == "fallen"
	var stones: Array = []
	var worth: int = 0
	for stone in brought.get("home", brought.get("haul", [])):
		if not stone is Dictionary or DeepStone.is_fragile(stone) or bool(stone.get("lent", false)):
			continue
		stones.append(stone)
		worth += DeepStone.value(stone)
	var pyrite: int = 0 if fell else maxi(0, int(brought.get("ore", 0)))
	return {"stones": stones, "worth": worth, "pyrite": pyrite, "score": worth + pyrite, "fell": fell}

static func daily_payout(score: int) -> int:
	## The gold a score is worth: `daily_score_rate` of it, and half that rate past
	## `daily_score_knee`, so a very deep run still pays well without paying without end.
	var rate: float = float(DeepContent.constant("daily_score_rate", 0.5))
	var knee: int = int(DeepContent.constant("daily_score_knee", 1000))
	var points: int = maxi(0, score)
	return int(floor(float(mini(points, knee)) * rate + float(maxi(0, points - knee)) * rate * 0.5))

## How many days of daily bests the Ledger keeps.
const DAILY_BESTS_KEPT: int = 30

static func _note_daily_best(profile: Dictionary, date: String, score: int, gold: int) -> void:
	## The Ledger's record of the day's best: one entry a day, the latest month of them, and
	## the best score of all.
	if not profile.has("records"):
		return
	var bests: Array = profile.records.get("daily_bests", []).filter(func(e: Variant) -> bool: return e is Dictionary and str(e.get("date", "")) != date)
	bests.append({"date": date, "score": score, "gold": gold})
	bests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.date) < str(b.date))
	profile.records.daily_bests = bests.slice(maxi(0, bests.size() - DAILY_BESTS_KEPT))
	profile.records.best_daily = maxi(int(profile.records.get("best_daily", 0)), score)

static func daily_gold_mult(tier: int) -> float:
	## What a Hazard tier multiplies the day's gold by: half again at tier 10, twice at 20.
	return 1.0 + float(DeepContent.constant("hazard_daily_gold", 0.05)) * float(clampi(tier, 0, DeepContent.hazard_max()))

static func daily_gold(score: int, tier: int = 0) -> int:
	## The gold a score is worth on a Hazard tier.
	return int(floor(float(daily_payout(score)) * daily_gold_mult(tier)))

## The day's par lines (K4, November 13, 2026): bronze, silver and gold scores the seam is
## measured by, each paying its gold the first time the day's best reaches it. Every day's seam
## sets its own, within a fifth either way of the base lines, drawn from its date.
const DAILY_MEDALS: Array = ["BRONZE", "SILVER", "GOLD"]
const DAILY_MEDAL_NAMES: Dictionary = {"BRONZE": "Bronze", "SILVER": "Silver", "GOLD": "Gold"}

static func daily_par(date: String = "") -> Array:
	## [{medal, score, gold}] for the day's seam, bronze first.
	if date.is_empty():
		date = today()
	var base: Dictionary = DeepContent.constant("daily_par", {"BRONZE": 80, "SILVER": 140, "GOLD": 220})
	var pays: Dictionary = DeepContent.constant("daily_par_gold", {"BRONZE": 20, "SILVER": 40, "GOLD": 80})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("deep-cut-daily-par:%s" % date)
	var swing: float = rng.randf_range(0.8, 1.2)
	var out: Array = []
	for medal in DAILY_MEDALS:
		out.append({"medal": medal, "score": maxi(5, int(round(float(base.get(medal, 100)) * swing / 5.0)) * 5), "gold": int(pays.get(medal, 0))})
	return out

static func daily_medal(date: String, score: int) -> String:
	## The best par line a score reaches on that day's seam, or "".
	var reached: String = ""
	for line in daily_par(date):
		if score >= int(line.score):
			reached = str(line.medal)
	return reached

static func daily_streak(profile: Dictionary, date: String = "") -> int:
	## Days in a row with the day's seam dug, up to today (or to yesterday, while today is still
	## open to dig): the Ledger's daily bests and today's record.
	if date.is_empty():
		date = today()
	var days: Dictionary = {}
	for entry in profile.get("records", {}).get("daily_bests", []):
		if entry is Dictionary:
			days[str(entry.get("date", ""))] = true
	if daily_played(profile, date):
		days[date] = true
	var at: int = Time.get_unix_time_from_datetime_string(date)
	if not days.has(date):
		at -= 86400
	var count: int = 0
	while days.has(Time.get_date_string_from_unix_time(at)) and count < 3650:
		count += 1
		at -= 86400
	return count

static func daily_recent(profile: Dictionary, count: int = 7) -> Array:
	## The last days dug, newest first: [{date, score, gold, medal}].
	var bests: Array = profile.get("records", {}).get("daily_bests", []).filter(func(e: Variant) -> bool: return e is Dictionary)
	var out: Array = []
	for index in range(bests.size() - 1, maxi(-1, bests.size() - 1 - count), -1):
		var entry: Dictionary = bests[index]
		out.append({"date": str(entry.get("date", "")), "score": int(entry.get("score", 0)), "gold": int(entry.get("gold", 0)), "medal": daily_medal(str(entry.get("date", "")), int(entry.get("score", 0)))})
	return out

static func settle_daily(profile: Dictionary, scored: Dictionary, date: String, tier: int = 0) -> Dictionary:
	## Pays a finished attempt at the day's seam: the gold its score is worth on its Hazard
	## tier, less what the day's best already paid, to a lapidary who may be paid at all. The
	## best is kept as gold paid, so a deeper run and a higher tier both pay only what they
	## add. The best score is raised when the score beats it. Returns the score's parts with
	## {gold, paid, best_score, best_gold, improved, eligible}.
	var record: Dictionary = dig(profile).duplicate()
	if str(record.get("date", "")) != date:
		record = {"date": date, "best_score": 0, "best_gold": 0, "runs": 1, "run_id": ""}
	var out: Dictionary = scored.duplicate()
	var gold: int = daily_gold(int(scored.get("score", 0)), tier)
	var best_gold: int = int(record.get("best_gold", 0))
	var eligible: bool = daily_eligible(profile)
	var paid: int = maxi(0, gold - best_gold) if eligible else 0
	var improved: bool = int(scored.get("score", 0)) > int(record.get("best_score", 0))
	if improved:
		record.best_score = int(scored.get("score", 0))
	## A higher tier can pay more for the same score, so the Ledger hears of either.
	if improved or gold > best_gold:
		_note_daily_best(profile, date, int(record.best_score), maxi(best_gold, gold))
	record.best_gold = maxi(best_gold, gold)
	## Every par line the day's best now reaches pays its gold once (K4).
	var medals: Array = []
	var medal_gold: int = 0
	if not record.get("medals", null) is Array:
		record.medals = []
	for line in daily_par(date):
		if int(record.best_score) >= int(line.score) and not record.medals.has(str(line.medal)):
			record.medals.append(str(line.medal))
			medals.append(str(line.medal))
			if eligible:
				medal_gold += int(line.gold)
	profile.dig = record
	profile.gold = int(profile.get("gold", 0)) + paid + medal_gold
	out.merge({"gold": gold, "paid": paid, "best_score": int(record.best_score), "best_gold": int(record.best_gold), "improved": improved, "eligible": eligible,
		"medals": medals, "medal_gold": medal_gold}, true)
	return out
