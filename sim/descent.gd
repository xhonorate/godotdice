class_name DeepDescent
extends RefCounted
## A run: the shaft, its chambers and landings, and everything the party carries.
##
## The host owns one run state and drives it with `command()` for every player action and
## `step()` while a fight resolves. Every change returns an event for the screens. The
## shape of a run:
##
##   grubstake (each player takes one stake from the workshop) ─▶
##   tunnels ─pick─▶ chamber (fight | elite | vein | oddity | merchant | smithy | carver | gemcutter | motherlode) ─▶ tunnels …
##   every LANDING_EVERY depths: landing (a respite each: rest, appraise or the well; then up or down)
##   at warden depths the landing's gate is a warden fight; the hoard follows a win
##   the mine's last floor is its final boss: after the hoard, the lift or on into the next mine
##   a wipe → salvage → over (fallen);  the lift → over (extracted | conquered)
##
## Every mine but the last has a bottom. A party that beats a mine's final boss may push on
## into the mine below it with everything it carries: the depth starts again from the top of
## the new mine, but the creatures there are bred for a little deeper (`heat`), and the lift
## fare counts every floor the party has come down since the workshop (`carried`).
##
## Players keep their own haul and ore. Tunnels and the lift are votes. The bench (setting
## stones, swapping dice, giving things away) is open whenever there is no fight on.

const PHASES: Array = ["grubstake", "tunnels", "chamber", "landing", "hoard", "salvage", "over"]
const VEIN_SPOTS: int = 6
## The rock does not run out: the arm does. The first swing at an outcrop is free and every
## one after it costs a point more than the last, so a vein is worked until it stops being
## worth the blood — and clearing one out costs a great deal of it. How many swings a spot
## takes before it gives anything up depends on what is in it: dull rock comes away in one,
## a bright seam can take four.
const VEIN_HP_BASE: int = 1
## A hazardous vug charges this on top of every swing.
const VUG_HP: int = 2
const VEIN_HARDNESS: Dictionary = {"rich": [1, 2], "bright": [3, 4], "glint": [2, 3], "ore": [1, 2], "dull": [1, 1], "nothing": [1, 1]}
## A motherlode: the vein's six spots and a few rich seams besides, shared like the rest of
## the rock. A rich seam is a fine stone all but loose: a swing or two breaks it out, and it
## comes out with the pack's `rich_seam_luck` behind it (a bright seam's stone has 3). How
## many a motherlode has is the pack's `motherlode_rich` band; these are what the pack
## falls back on.
const MOTHERLODE_RICH: Array = [3, 5]
const RICH_LUCK: int = 6
## The rooms whose rock is struck with a pick.
const ROCK_ROOMS: Array = ["vein", "vug", "motherlode"]
const HOARD_OFFERS: int = 3
const MERCHANT_STONES: int = 3
## A merchant also keeps one die for each player, in a size that player already carries.
const MERCHANT_DICE: int = 1
## Where dice are worked: a smithy makes one a size bigger or smaller and stamps patterns, a
## carver recuts and etches its faces. Each is a chamber holding one fixed card. The Vat, which
## changes what a die is made of, is an oddity card drawn like any other. Whole dice are bought
## at a merchant, and only swapped size for size.
const DICE_ROOMS: Array = ["smithy", "carver"]
## Where gems are worked (December 7, 2026): a gemcutter recuts a stone, fires it, or reads raw
## ones. It took the Cutter's Wheel's and the Annealing Oven's work off the oddity deck, where a
## run often met neither. It is on the chart at random like a smithy, about half as often
## (each mine's `chambers` weight), and a mine that has charted none for a while puts one on
## its next stretch (`_chart`, `GEMCUTTER_GAP`).
const GEM_ROOMS: Array = ["gemcutter"]
## The rooms whose card has better work to give (a choice's `improved`): a lucky room gives it
## to the whole party, a Smith's Voucher to whoever spends one (`bench_upgrade`).
const BENCH_ROOMS: Array = ["smithy", "carver", "gemcutter"]
## Every room that holds one fixed card of its own rather than one drawn at random.
const CARD_ROOMS: Array = ["smithy", "carver", "well", "rest_stop", "gemcutter"]
## The floors a mine may go without a gemcutter on its chart before the next stretch is given
## one. The top of a mine counts as half the gap already gone, so a mine with none by its
## eighth floor has one in the stretch under that landing.
const GEMCUTTER_GAP: int = 16
## The oddity cards a day of Midas keeps out of the draw, along with its smithies and carvers.
const DICE_CARDS: Array = ["VAT"]
const RESPITES: Array = ["rest", "appraise", "wish"]
## What a player who is down cannot do: anything a room, a stall, a hoard or the way on offers.
const DOWNED_CANNOT: Array = ["oddity", "buy", "sell", "appraise", "restock", "pick_hoard", "trade_offer", "trade_accept", "choose", "light", "strike", "respite", "altar", "keystone", "rift_key", "pet_feed"]
## What a player with a twin stone to settle may still do.
const TWIN_ALLOWED: Array = ["twin", "abandon", "ready", "light", "station"]
## Where a player can be seen standing at a landing while they make up their mind: "" in the
## middle of the room, at the fire, the bench, the well or the cage, or trading with someone.
const STATIONS: Array = ["", "rest", "appraise", "wish", "up", "trade"]
## What a landing's well will take, and the most of it.
const WISH_LEAST: int = 10
const WISH_MOST: int = 1000

# --- setup -------------------------------------------------------------------------------

static func new_run(config: Dictionary) -> Dictionary:
	## config: seed (int), mine (key), run_id, boons (bool, default true),
	##   players: [{id, name, character, rail: [stones|null], dice: [die instances], last_depth, last_outcome,
	##   last_warden_unbeaten (see DeepBoons.standing), sockets (how many the lapidary has open; three by default), insured (bool),
	##   birthstone (the key of the variant Birthstone they wear; "" or left out for their first),
	##   shards_wanted (DeepProfile.shards_wanted: the Birthstone pieces they still lack, by hall)}]
	var seed_value: int = int(config.get("seed", randi()))
	var mine_key: String = str(config.get("mine", DeepContent.starter_mine()))
	var mine_def: Dictionary = DeepContent.mine(mine_key)
	var state: Dictionary = {"run_id": str(config.get("run_id", "run%08x" % seed_value)), "seed": seed_value, "mine": mine_key, "from_mine": mine_key,
		"depth": 0, "phase": "tunnels", "outcome": "", "players": [], "offers": [], "chamber": {}, "landing": {},
		"hoard": {}, "salvage": {}, "aftermath": {}, "used_oddities": [], "path": [], "records": {"deepest": 0, "wardens": [], "boss": false, "stones_found": 0, "fights": 0},
		"heat": 0, "carried": 0, "mines_done": [], "rng": {}, "seq": 0, "next_id": 1, "bestiary": {}}
	var streams: Dictionary = DeepRng.streams(seed_value)
	## The daily dig (DeepEconomy.daily_config): the day's seam, its lapidary, the rail and dice
	## its rail rule lends every seat, and its hazard, blessing and twist.
	var daily: Dictionary = config.get("daily", {})
	if not daily.is_empty():
		state.daily = daily.duplicate(true)
	## The Hazard tier (docs/HAZARDS.md): every hazard up to it, fixed for the run when it
	## sets out, so a ladder rewritten later never changes a run under way.
	var tier: int = clampi(int(config.get("hazard", 0)), 0, DeepContent.hazard_max())
	if tier > 0:
		state.hazard = tier
		state.hazard_mods = DeepContent.hazard_keys(tier)
	## The run's shape (December 2026, docs/RUN_SHAPE.md): the Quarry, then two mines chosen at
	## forks, then the Rift, each mine tuned by its place in the run (`run_slot`). A run saved
	## before it has no `shape` and keeps going down the old chain, every mine as written.
	## `slot_from` is for a run set down in a later mine than the first (the balance runs and
	## tests): which place in the run that mine stands for. Players always start at the top.
	state.shape = "branch"
	## Keystones (December 8, 2026, docs/RUN_SHAPE.md "Keystones and laws"): a run has them only
	## if it sets out with them, by the pack's `keystones_on` or the config's own `keystones`.
	## One saved before, or set out with the switch off, goes down to the Rift as runs always did.
	if bool(config.get("keystones", DeepContent.constant("keystones_on", false))):
		state.keystones = {}
	var slot_from: int = int(config.get("slot", 0))
	if slot_from <= 0:
		slot_from = 1 if mine_key == DeepContent.starter_mine() else (run_mines() + 1 if bool(mine_def.get("endless", false)) else 2)
	if slot_from > 1:
		state.slot_from = slot_from - 1
	state.schedule = plan_shaft(streams.tunnels, mine_of(state))
	## Every lapidary goes down with the sockets they have opened filled from the vault. A Draft
	## day still drafts its temporary stones; the daily dig lends every socket and a set of dice.
	## Deep starts are gone (owner, December 1, 2026: every run starts at the Quarry); a run
	## set down deeper for a test plays that mine as its `slot_from` place, with no deep cards.
	var temps: RandomNumberGenerator = DeepRng.streams(seed_value, ["temps"]).temps
	var seat: int = 0
	## The bosses anyone going down has watched get back up (their Bestiary's `risen`): their
	## bars are shown from the start. One met for the first time shows a single bar until it rises.
	state.seen_rise = []
	for entry in config.get("players", []):
		for key in entry.get("seen_rise", []):
			if key is String and not state.seen_rise.has(key):
				state.seen_rise.append(key)
	## The rail goes down as copies of the vault's stones, and the vault keeps the stones
	## themselves: a copy is marked lent, and wherever it ends up it never comes home.
	state.marks_lent = true
	## Two players by the same name go down by their seat numbers, so every line that names one says which.
	var shown: Array = DeepProfile.seat_names(config.get("players", []).map(func(each: Dictionary) -> String: return str(each.get("name", DeepProfile.DEFAULT_NAME))))
	for entry in config.get("players", []):
		var open: int = int(entry.get("sockets", DeepContent.constant("starting_rail_cap", 3)))
		var rail: Array = entry.get("rail", []).duplicate(true)
		for index in range(open, rail.size()):
			rail[index] = null
		## Narrow Shaft: only the first few stones go down, left to right; the day lends its own rail.
		if daily.is_empty():
			for index in left_behind(rail, open, rail_limit(tier)):
				rail[index] = null
		var brought: int = 0
		for stone in rail:
			if stone is Dictionary:
				stone.lent = true
				brought += 1
		var unit: Dictionary = DeepBattle.make_player(str(entry.get("id", "p%d" % seat)), str(shown[seat]), str(entry.get("character", DeepContent.starter_character())),
			rail, entry.get("dice", []), -1, [], str(entry.get("birthstone", "")))
		## Travelling light or heavy: every stone fewer than three on the rail is luck on
		## every stone the mine gives this player, every stone more is luck off it.
		unit.merge({"seat": seat, "haul": [], "bag_dice": [], "ore": int(mine_def.get("start_pyrite", 0)), "vote": "", "seen": [],
			"loadout_stones": brought, "loadout_luck": loadout_luck(brought),
			"choice": "", "respite": "", "ready": false, "strikes": 0, "mining": false, "oddity_choice": "", "stake": "", "last_depth": int(entry.get("last_depth", 0)),
			"last_outcome": str(entry.get("last_outcome", "")), "last_warden_unbeaten": bool(entry.get("last_warden_unbeaten", false)), "insured": bool(entry.get("insured", false)), "temps": [],
			"altar_done": "", "vault_spent": [], "transcended": [],
			"stats": DeepBattle.fresh_stats()}, true)
		## The pieces of sleeping delvers' Birthstones this player still lacks, by hall
		## (docs/SHARDS.md): from their own profile, or a guest's join data. The day's seam
		## gives none.
		unit.shards_wanted = DeepProfile.clean_shards_wanted(entry.get("shards_wanted", {})) if daily.is_empty() else {}
		state.players.append(unit)
		if not daily.is_empty():
			## What the day's rail rule puts in the bag (a Sealed Tray, a Big Haul), and for a
			## Draft a pick of three for every socket, taken at the shaft head.
			unit.haul = entry.get("bag", []).duplicate(true)
			if str(daily.get("rail", "")) == "DRAFT":
				unit.temps = _temporary_offers(state, unit, temps)
			_dress_for_the_day(state, unit, mine_def)
		_dress_for_the_hazard(state, unit, not daily.is_empty())
		_head_start(unit, mine_key)
		seat += 1
	_unique_rails(state)
	state.rng = DeepRng.save(streams)
	if bool(config.get("boons", true)) and not DeepContent.section("boons").is_empty():
		_offer_grubstake(state, streams)
	else:
		## No shaft head to stand at: every temporary socket takes the first of its three, and
		## every die stays as it is.
		for unit in state.players:
			for offer in unit.temps:
				_set_temporary(unit, offer, 0)
			for offer in unit.get("dice_offers", []):
				offer.kept = true
		_offer_tunnels(state, streams)
	state.rng = DeepRng.save(streams)
	return state

## What each of the day's dice cards does to every die, by card: an etching on its highest or
## lowest face, or the material the whole die is made of.
const DAILY_TOP_FACE: Dictionary = {"BLANK_FACES": "blank", "FIREWORKS": "exploding"}
const DAILY_LOW_FACE: Dictionary = {"GOLDEN_FACES": "golden", "TALLY_MARKS": "tally"}
const DAILY_MATERIAL: Dictionary = {"GLASS_BOWL": "glass", "IRON_BOWL": "iron", "OVERCAST": "cloud", "RINGING_BOWL": "crystal", "BLOOD_DICE": "blood"}

static func _dress_for_the_day(state: Dictionary, unit: Dictionary, _mine_def: Dictionary) -> void:
	## What the day's cards do to a lapidary before the first step down.
	if not unit.has("run_mods"):
		unit.run_mods = {}
	if has_mod(state, "HARDY"):
		unit.max_hp = int(ceil(float(unit.max_hp) * 1.25))
		unit.hp = int(unit.max_hp)
	if has_mod(state, "GLASS_LUNGS"):
		unit.max_hp = maxi(1, int(unit.max_hp) / 2)
		unit.hp = int(unit.max_hp)
	if has_mod(state, "DEEP_POCKETS"):
		unit.ore = int(unit.get("ore", 0)) + 100
	if has_mod(state, "STEADY_HANDS"):
		unit.run_mods.extra_rerolls = {"amount": 1, "until_depth": landing_every()}
	if has_mod(state, "SHAKY_HANDS"):
		unit.run_mods.reroll_shift = -1
	if has_mod(state, "SHORT_HANDED"):
		unit.run_mods.short_handed = true
	if has_mod(state, "SECOND_WIND"):
		unit.run_mods.second_wind = 1
	if has_mod(state, "COLORBLIND"):
		unit.sockets = unit.get("sockets", []).map(func(_s: Variant) -> String: return DeepContent.SOCKET_ANY)
	var borrowed: String = str(state.daily.get("birthstone", ""))
	if has_mod(state, "BORROWED_BIRTHSTONE") and not borrowed.is_empty():
		## The battle fires the Birthstone it is handed; the screens draw the one it names. The
		## day lends any of the other delver's three (`birthstone_key`), owned or not.
		DeepBattle.wear(unit, borrowed, str(state.daily.get("birthstone_key", "")))
	if has_mod(state, "EXTRA_DIE"):
		unit.dice.append(DeepDice.make("D6", "daily_extra_%s" % str(unit.id)))
	var biggest: Dictionary = {}
	for die in unit.get("dice", []):
		if has_mod(state, "BIG_BONES"):
			DeepOddities.resize(die, 1)
		if has_mod(state, "SMALL_BONES"):
			DeepOddities.resize(die, -1)
		if has_mod(state, "GAMBLERS_BOWL") and DeepDice.pattern_allows("gamblers", str(die.get("shape", ""))) and str(die.get("pattern", "")) != "gamblers":
			var made: Dictionary = DeepDice.make(str(die.shape), str(die.id), {"pattern": "gamblers", "material": str(die.get("material", "")), "name": DeepDice.given_name(die)})
			die.clear()
			die.merge(made)
		var faces: Array = die.get("faces", [])
		if faces.is_empty():
			continue
		var high: int = 0
		var low: int = 0
		for index in range(faces.size()):
			if int(faces[index].get("value", 0)) > int(faces[high].get("value", 0)):
				high = index
			if int(faces[index].get("value", 0)) < int(faces[low].get("value", 0)):
				low = index
		for key in DAILY_TOP_FACE:
			if has_mod(state, str(key)):
				DeepDice.etch(die, high, str(DAILY_TOP_FACE[key]))
		for key in DAILY_LOW_FACE:
			if has_mod(state, str(key)) and low != high:
				DeepDice.etch(die, low, str(DAILY_LOW_FACE[key]))
		for key in DAILY_MATERIAL:
			if has_mod(state, str(key)):
				die.material = str(DAILY_MATERIAL[key])
		if biggest.is_empty() or DeepDice.top(die) > DeepDice.top(biggest):
			biggest = die
	if has_mod(state, "WILD_CARD") and not biggest.is_empty():
		## The wild face goes on the lowest face that carries nothing else.
		var faces: Array = biggest.get("faces", [])
		var lowest: int = -1
		for index in range(faces.size()):
			if str(faces[index].get("kind", "plain")) != "plain":
				continue
			if lowest < 0 or int(faces[index].get("value", 0)) < int(faces[lowest].get("value", 0)):
				lowest = index
		if lowest >= 0:
			DeepDice.etch(biggest, lowest, "wild")

static func _dress_for_the_hazard(state: Dictionary, unit: Dictionary, daily: bool) -> void:
	## What the Hazard tier (and a day's Bad Air) does to a lapidary before the first step
	## down. Narrow Shaft has already cut the rail, in `new_run`.
	if not unit.has("run_mods"):
		unit.run_mods = {}
	var short: int = 25 * mod_count(state, "BAD_AIR")
	if short > 0:
		unit.hp = maxi(1, int(ceil(float(unit.max_hp) * float(100 - mini(95, short)) / 100.0)))
	if has_mod(state, "COLD_START"):
		unit.run_mods.first_turn_rerolls = int(DeepContent.hazard_param("COLD_START", "rerolls", -1)) * mod_count(state, "COLD_START")
	if has_mod(state, "FESTERING_AIR"):
		unit.run_mods.heal_cut = clampi(-int(DeepContent.hazard_param("FESTERING_AIR", "heal_pct", -20)) * mod_count(state, "FESTERING_AIR"), 0, 100)
	## Dull Vault judges what came down from the vault, never what the day lends.
	if has_mod(state, "DULL_VAULT") and not daily:
		unit.run_mods.dull_vault = int(DeepContent.hazard_param("DULL_VAULT", "cut", 1))

# --- the grubstake -----------------------------------------------------------------------

static func _offer_grubstake(state: Dictionary, streams: Dictionary) -> void:
	## Before the first tunnels, every player is shown their stakes and takes one.
	state.phase = "grubstake"
	state.offers = []
	state.grubstake = {"offers": {}, "chosen": {}}
	for unit in state.players:
		unit.stake = ""
		state.grubstake.offers[str(unit.id)] = DeepBoons.offer(state, unit, streams.boons)

static func _take_stake(state: Dictionary, unit: Dictionary, offer_id: String, payload: Dictionary) -> Dictionary:
	if not str(unit.get("stake", "")).is_empty():
		return _refuse("you have taken your stake")
	if temporary_left(unit) > 0:
		return _refuse("choose your temporary stones first")
	if dice_offers_left(unit) > 0:
		return _refuse("answer for your dice first")
	var chosen: Dictionary = {}
	for offer in state.get("grubstake", {}).get("offers", {}).get(str(unit.id), []):
		if str(offer.get("id", "")) == offer_id:
			chosen = offer
	if chosen.is_empty():
		return _refuse("no such stake")
	var streams: Dictionary = streams_of(state)
	var result: Dictionary = DeepBoons.apply(state, unit, chosen, payload, streams.boons)
	if not result.ok:
		return _refuse(str(result.error))
	state.rng = DeepRng.save(streams)
	unit.stake = offer_id
	for _made in result.get("made", []):
		unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
		state.records.stones_found = int(state.records.stones_found) + 1
	state.grubstake.chosen[str(unit.id)] = {"offer": offer_id, "boons": chosen.get("boons", []).duplicate(), "message": str(result.message),
		"made": result.get("made", []).duplicate(true), "dice": result.get("dice", []).duplicate(true), "changed": result.get("changed", []).duplicate(true)}
	var event: Dictionary = _event(state, "staked", {"unit": unit.id, "offer": offer_id, "boons": chosen.get("boons", []).duplicate(),
		"message": str(result.message), "made": result.get("made", []).duplicate(true), "dice": result.get("dice", []).duplicate(true),
		"changed": result.get("changed", []).duplicate(true), "pick": bool(result.get("pick", false))})
	## A deep start's card says what came of it (docs/DEEP_START.md): which dice were swapped,
	## the material taken, the vouchers now held; and that it was a deep or a better card.
	for extra in ["swapped", "material", "vouchers"]:
		if result.has(extra):
			event[extra] = result[extra]
			state.grubstake.chosen[str(unit.id)][extra] = result[extra]
	for flag in ["deep", "upgraded"]:
		if bool(chosen.get(flag, false)):
			event[flag] = true
			event.k = int(chosen.get("k", 0))
	if _close_grubstake(state):
		event.finished = true
	return {"ok": true, "event": event}

static func _close_grubstake(state: Dictionary) -> bool:
	## The shaft head lets the party go once everyone still in it has taken a stake.
	for other in living(state):
		if str(other.get("stake", "")).is_empty():
			return false
	## Charting the first stretch draws on the tunnels stream, so the streams it drew from are
	## the ones saved: a fresh copy saved instead would hand the same numbers out again later.
	var streams: Dictionary = streams_of(state)
	_offer_tunnels(state, streams)
	state.rng = DeepRng.save(streams)
	return true

static func streams_of(state: Dictionary) -> Dictionary:
	return DeepRng.restore(state.get("rng", {}))

# --- temporary stones ------------------------------------------------------------------------
##
## Below the Quarry a lapidary's sockets do not go down empty: neither the shut ones nor one
## bought and left without a vault stone, which would otherwise be worse than not buying it.
## Each is offered three temporary stones in the colors it shows (a Rainbow socket, three colors),
## already read, and the one taken is set there at the shaft head, before the stakes. A temporary stone is fragile: it
## cannot be kept, sold, turned in or thrown down a well, and it is gone when the run ends.

static func _temporary_offers(state: Dictionary, unit: Dictionary, rng: RandomNumberGenerator) -> Array:
	var mine: Dictionary = mine_of(state)
	var sockets: Array = DeepContent.character(str(unit.get("character", ""))).get("sockets", [])
	var depth: int = int(DeepContent.constant("temporary_depth", 20))
	## A rail holds one stone of each skill: none is offered that is set already, nor one
	## offered for another socket, so whichever a player takes still fits (`rail_duplicate`).
	var held: Array = DeepStone.rail_stones(unit).map(func(s: Dictionary) -> String: return str(s.get("skill", "")))
	var pool: Array = DeepForge.skill_pool(mine).filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) != DeepContent.OPAL and not held.has(k))
	var offered: Array = []
	var offers: Array = []
	for index in range(sockets.size()):
		if index < unit.rail.size() and unit.rail[index] is Dictionary:
			continue
		var socket: String = str(sockets[index])
		## A plain socket offers its own color three times, a two-tone socket both of its
		## colors and one of them again, a Rainbow three different colors.
		var shown: Array = DeepContent.socket_colors(socket)
		var colors: Array = [shown[0], shown[0], shown[0]] if shown.size() == 1 else []
		if shown.size() == 2:
			colors = [shown[0], shown[1], shown[rng.randi_range(0, 1)]]
		if DeepContent.is_rainbow(socket):
			## Only colors with a skill not yet offered: Florin's two Gold sockets take six of
			## a mine's seven Gold skills, and an Any socket drawing Gold after them could only
			## offer a stone the rail would then refuse beside the one already taken.
			var left: Array = DeepContent.color_KEYS.filter(func(c: String) -> bool: return _unoffered(pool, offered, c).size() > 0)
			if left.size() < 3:
				left = DeepContent.color_KEYS.duplicate()
			colors = []
			for _i in range(3):
				var drawn: String = str(left[rng.randi_range(0, left.size() - 1)])
				left.erase(drawn)
				colors.append(drawn)
		var picks: Array = []
		for color in colors:
			var of_color: Array = _unoffered(pool, offered, str(color))
			if of_color.is_empty():
				## The color has run dry (six Gold sockets want eighteen cards from a mine's seven
				## Gold skills): another color the socket shows if it has one left, or else a skill
				## of any color that no socket has been offered yet, which sits there unlit, so every
				## socket can be filled and no card strands another (the owner approved, November
				## 21, 2026). Only once every color has run dry does a skill offered elsewhere come
				## round again, and the guard and Leave it empty (`temporary_refusal`,
				## `temporary_all_refused`) see the draft through.
				for lit in shown:
					of_color.append_array(_unoffered(pool, offered, str(lit)))
				if of_color.is_empty():
					of_color = _unoffered_any(pool, offered)
			if of_color.is_empty():
				of_color = pool.filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == str(color))
			var stone: Dictionary = _temporary_stone(state, unit, mine, depth, rng, of_color if not of_color.is_empty() else pool, picks + offered)
			picks.append(stone)
			offered.append(stone)
		offers.append({"index": index, "socket": socket, "picks": picks, "chosen": - 1})
	return offers

static func _unoffered(pool: Array, offered: Array, color: String) -> Array:
	## The pool's skills of one color that no socket has been offered yet.
	return pool.filter(func(k: String) -> bool:
		return str(DeepContent.skill(k).get("color", "")) == color and not offered.any(func(s: Dictionary) -> bool: return str(s.get("skill", "")) == k))

static func _unoffered_any(pool: Array, offered: Array) -> Array:
	## The pool's skills of any color that no socket has been offered yet (November 21, 2026).
	return pool.filter(func(k: String) -> bool: return not offered.any(func(s: Dictionary) -> bool: return str(s.get("skill", "")) == k))

static func _temporary_stone(state: Dictionary, unit: Dictionary, mine: Dictionary, depth: int, rng: RandomNumberGenerator, pool: Array, beside: Array) -> Dictionary:
	## One temporary stone, of a skill the others offered for its socket are not, if the
	## pool runs to it. Never Void: a Void stone would leave its socket for a ride.
	##
	## A temporary stone has to stand comparison with the vault: a player who could just bring
	## their own stones is choosing between one they picked and one they are lent. So it comes
	## out of the rock at the bottom of the mine's luck, with `temporary_luck` on top, and the
	## wheel spins again (a little kinder each time, as a Royal Flush's find does) until it is
	## at least `temporary_min_tier`.
	var fresh: Array = pool.filter(func(k: String) -> bool: return not beside.any(func(s: Dictionary) -> bool: return str(s.get("skill", "")) == k))
	var bonus: float = float(DeepContent.constant("temporary_luck", 4))
	var wanted: int = DeepStone.TIERS.find(str(DeepContent.constant("temporary_min_tier", "PRECIOUS")))
	var provenance: Dictionary = {"run": str(state.get("run_id", "")), "source": "temporary", "finder": str(unit.get("id", ""))}
	var stone_id: String = _id(state, "tmp")
	var stone: Dictionary = {}
	for attempt in range(12):
		var drawn: Dictionary = DeepForge.roll_stone(rng, mine, depth, bonus + attempt * 2.0, provenance, stone_id, fresh if not fresh.is_empty() else pool)
		if DeepStone.is_fragile(drawn):
			continue
		if stone.is_empty() or int(DeepStone.grade(drawn).score) > int(DeepStone.grade(stone).score):
			stone = drawn
		if DeepStone.TIERS.find(str(DeepStone.grade(stone).tier)) >= wanted:
			break
	if stone.is_empty():
		stone = DeepForge.roll_stone(rng, mine, depth, bonus, provenance, stone_id, fresh if not fresh.is_empty() else pool)
	stone.inclusions = stone.inclusions.filter(func(k: Variant) -> bool:
		return not DeepContent.inclusion(str(k)).get("modifiers", []).any(func(m: Dictionary) -> bool: return str(m.get("kind", "")) == "fragile"))
	stone.appraised = true
	stone.inclusions_revealed = true
	stone.fragile = true
	stone.temporary = true
	return stone

static func temporary_left(unit: Dictionary) -> int:
	## How many of a player's empty sockets still wait for their temporary stone (one left
	## empty because the rail refused all its cards waits no more).
	return unit.get("temps", []).filter(func(o: Dictionary) -> bool: return _temp_open(o)).size()

static func _temp_open(offer: Dictionary) -> bool:
	return int(offer.get("chosen", -1)) < 0 and not bool(offer.get("left_empty", false))

static func temporary_all_refused(unit: Dictionary, index: int) -> bool:
	## Whether the rail refuses every card offered for this socket (each a skill it holds):
	## then it may be left empty, the one way on (November 20, 2026). A colour that runs dry
	## (six Gold sockets, a mine's seven Gold skills) can deal a socket three such cards.
	for candidate in unit.get("temps", []):
		if int(candidate.get("index", -1)) == index and _temp_open(candidate):
			return (candidate.get("picks", []) as Array).all(func(card: Dictionary) -> bool: return not rail_duplicate(unit, card, index).is_empty())
	return false

static func _set_temporary(unit: Dictionary, offer: Dictionary, pick: int) -> Dictionary:
	var stone: Dictionary = offer.picks[pick].duplicate(true)
	var index: int = int(offer.index)
	while unit.rail.size() <= index:
		unit.rail.append(null)
	unit.rail[index] = stone
	offer.chosen = pick
	return stone

static func _take_temporary(state: Dictionary, unit: Dictionary, index: int, pick: int) -> Dictionary:
	var offer: Dictionary = {}
	for candidate in unit.get("temps", []):
		if int(candidate.get("index", -1)) == index:
			offer = candidate
	if offer.is_empty():
		return _refuse("that socket takes no temporary stone")
	if not _temp_open(offer):
		return _refuse("that socket has its temporary stone")
	if pick == -1:
		if not temporary_all_refused(unit, index):
			return _refuse("one of its stones can still go in that socket")
		offer.left_empty = true
		return {"ok": true, "event": _event(state, "temporary", {"unit": unit.id, "index": index, "stone": {}, "left": temporary_left(unit)})}
	if pick < 0 or pick >= offer.get("picks", []).size():
		return _refuse("no such stone")
	var twin: String = rail_duplicate(unit, offer.picks[pick], index)
	if not twin.is_empty():
		return _refuse(twin)
	var blocked: String = temporary_refusal(unit, index, pick)
	if not blocked.is_empty():
		return _refuse(blocked)
	var stone: Dictionary = _set_temporary(unit, offer, pick)
	return {"ok": true, "event": _event(state, "temporary", {"unit": unit.id, "index": index, "stone": stone.duplicate(true), "left": temporary_left(unit)})}

static func temporary_refusal(unit: Dictionary, index: int, pick: int) -> String:
	## A rail of many sockets of one color is offered the same few skills more than once, and a
	## pick that took the last skill some later socket could use left that socket with three
	## cards it refuses and no way back (a Daily Draft for Florin's six Gold sockets, November
	## 20, 2026). Such a pick is refused, with the socket it would strand named, while another
	## order still fills every socket. "" when the pick is fine.
	var offer: Dictionary = {}
	for candidate in unit.get("temps", []):
		if int(candidate.get("index", -1)) == index:
			offer = candidate
	if offer.is_empty() or pick < 0 or pick >= offer.get("picks", []).size():
		return ""
	var held: Array = DeepStone.rail_stones(unit).map(func(s: Dictionary) -> String: return str(s.get("skill", "")))
	var open: Array = unit.get("temps", []).filter(func(o: Dictionary) -> bool: return _temp_open(o) and int(o.get("index", -1)) != index)
	var taking: String = str(offer.picks[pick].get("skill", ""))
	if _draft_way(open, held + [taking]):
		return ""
	var whole: Array = unit.get("temps", []).filter(func(o: Dictionary) -> bool: return _temp_open(o))
	if not _draft_way(whole, held):
		return ""
	var stuck: int = _draft_stuck(open, held + [taking])
	if stuck >= 0:
		return "take that and socket %d is left with nothing it can hold: pick another" % (stuck + 1)
	return "take that and a later socket is left with nothing it can hold: pick another"

static func _draft_way(offers: Array, held: Array) -> bool:
	## Whether every one of these sockets can still be given one of its cards, no skill twice
	## and none the rail holds. Seven sockets of three cards at most: a plain search is quick.
	if offers.is_empty():
		return true
	for card in offers[0].get("picks", []):
		var skill: String = str(card.get("skill", ""))
		if held.has(skill):
			continue
		if _draft_way(offers.slice(1), held + [skill]):
			return true
	return false

static func _draft_stuck(offers: Array, held: Array) -> int:
	## The first socket left with no card it could hold, for the refusal to name.
	for offer in offers:
		if (offer.get("picks", []) as Array).all(func(card: Dictionary) -> bool: return held.has(str(card.get("skill", "")))):
			return int(offer.get("index", -1))
	return -1

# --- dice reworked for a deeper start ------------------------------------------------------
##
## A party fighting down to a deep mine passes smithies, carvers and vats on the way. One that
## starts there may take a Bag of Dice at the shaft head (`DeepBoons._bag_dice`): dice like its
## own, reworked as those benches would have. Until November 2026 every die was offered three
## swaps here instead (`dice_offers`); a run saved in the middle of that still answers them
## (`_take_dice_offer`). A die's size strays from its own and variations are cut into it by
## the mine (`start_dice_offer`): `steps` are the chances, in percent, of a die being at least
## one, two and three sizes off, and `variation` the chance of each pattern, etching or
## material being cut into a die on top of whatever it must have. Like everything else done to
## a die down the mine, a swap stays down there: the bowl at home is untouched.

const DICE_OFFER_AXES: Array = ["pattern", "etching", "material"]
## How many times a die is drawn again when it comes out the same as one already offered.
const DICE_OFFER_TRIES: int = 6

static func birthstone_head_start(unit: Dictionary, mine_key: String) -> Dictionary:
	## What a Birthstone that grows all run opens a run in this mine with: a Renown its
	## Trophies, a Bloodroot its max health, each so much (a percent, the stone's `head_start`)
	## for every floor of the mines the party did not fight down through. A little under what a
	## walk down would have grown, so walking still pays best and nobody has to (docs/DEEP_START.md).
	var floors: int = 0
	for key in skipped_mines(mine_key):
		floors += DeepContent.mine_bottom(str(key))
	var out: Dictionary = {}
	var rates: Variant = unit.get("birthstone", {}).get("head_start", {})
	if floors <= 0 or not rates is Dictionary:
		return out
	for what in rates:
		var given: int = floors * int(rates[what]) / 100
		if given > 0:
			out[str(what)] = given
	return out

static func _head_start(unit: Dictionary, mine_key: String) -> void:
	var given: Dictionary = birthstone_head_start(unit, mine_key)
	if given.is_empty():
		return
	if int(given.get("trophies", 0)) > 0:
		var counts: Dictionary = unit.get("run_counts", {})
		counts[DeepBattle.TROPHIES] = int(counts.get(DeepBattle.TROPHIES, 0)) + int(given.trophies)
		unit.run_counts = counts
	if int(given.get("max_hp", 0)) > 0:
		unit.max_hp = int(unit.max_hp) + int(given.max_hp)
		unit.hp = int(unit.max_hp)
	## For the shaft head to say (`descent_screen`).
	unit.head_start = given

## How many mines below the first a run starts: 0 in the starter mine, 1 in the Seeps and so
## on, read off the content's mine order (`DeepContent.mines_in_order`).
static func mines_skipped(mine_key: String) -> int:
	return skipped_mines(mine_key).size()

static func skipped_mines(mine_key: String) -> Array:
	## The mines a party starting in this one did not fight down through, shallowest first.
	var order: Array = DeepContent.mines_in_order()
	var at: int = order.find(mine_key)
	var start: int = maxi(0, order.find(DeepContent.starter_mine()))
	if at <= start:
		return []
	return order.slice(start, at)

static func _offer_steps(rng: RandomNumberGenerator, tuning: Dictionary) -> int:
	## How many sizes a side die strays: one draw read against the chances of at least one,
	## two and three sizes.
	var drawn: float = rng.randf() * 100.0
	var steps: int = 0
	for chance in tuning.get("steps", [30, 1]):
		if drawn < float(chance):
			steps += 1
	return steps

static func _offered_die(original: Dictionary, steps: int, tuning: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## One die to swap `original` for: `steps` sizes off (as far as dice go), with variations
	## cut into it. A die of the same size always gets at least one, so no offer is the die
	## itself.
	var die: Dictionary = original.duplicate(true)
	var at: int = DeepOddities.SIZES.find(str(die.get("shape", "D6")))
	if at >= 0 and steps != 0:
		var wanted: int = clampi(at + steps, 0, DeepOddities.SIZES.size() - 1) - at
		if wanted != 0:
			DeepOddities.resize(die, wanted)
	var varied: int = 0
	for axis in DICE_OFFER_AXES:
		if DeepRng.chance(rng, float(tuning.get("variation", 15))) and _vary_offer(die, axis, rng):
			varied += 1
	if varied == 0 and str(die.get("shape", "")) == str(original.get("shape", "")):
		var axes: Array = DICE_OFFER_AXES.duplicate()
		while not axes.is_empty():
			var axis: String = str(axes.pop_at(rng.randi_range(0, axes.size() - 1)))
			if _vary_offer(die, axis, rng):
				break
	return die

static func _vary_offer(die: Dictionary, axis: String, rng: RandomNumberGenerator) -> bool:
	## One variation cut into an offered die, always a change: a pattern it does not have, an
	## etching on a plain face, a material other than its own. Whether it took.
	match axis:
		"pattern":
			var shape: String = str(die.get("shape", "D6"))
			for _try in range(DICE_OFFER_TRIES):
				var pattern: String = DeepForge.roll_pattern(rng, shape)
				if pattern.is_empty() or pattern == str(die.get("pattern", "")):
					continue
				var stamped: Dictionary = DeepDice.make(shape, str(die.id), {"pattern": pattern, "rng": rng,
					"material": str(die.get("material", "")), "etches": DeepDice.etchings(die), "name": DeepDice.given_name(die)})
				die.clear()
				die.merge(stamped)
				return true
		"etching":
			var plain: Array = []
			for index in range(die.get("faces", []).size()):
				if str(die.faces[index].get("kind", "plain")) == "plain":
					plain.append(index)
			var etching: String = DeepForge.roll_etching(rng)
			if not plain.is_empty() and not etching.is_empty():
				DeepDice.etch(die, int(DeepRng.pick(rng, plain)), etching)
				return true
		"material":
			for _try in range(DICE_OFFER_TRIES):
				var material: String = DeepForge.roll_material(rng)
				if not material.is_empty() and material != str(die.get("material", "")):
					die.material = material
					return true
	return false

static func same_die(a: Dictionary, b: Dictionary) -> bool:
	## Two dice that would throw the same: one shape, pattern and material, and face for face
	## the same numbers and etchings.
	if str(a.get("shape", "")) != str(b.get("shape", "")) or str(a.get("pattern", "")) != str(b.get("pattern", "")) or str(a.get("material", "")) != str(b.get("material", "")):
		return false
	var mine: Array = a.get("faces", [])
	var theirs: Array = b.get("faces", [])
	if mine.size() != theirs.size():
		return false
	for index in range(mine.size()):
		if int(mine[index].get("value", 0)) != int(theirs[index].get("value", 0)) or str(mine[index].get("kind", "plain")) != str(theirs[index].get("kind", "plain")):
			return false
	return true

static func dice_offers_left(unit: Dictionary) -> int:
	## How many of a player's dice still wait for an answer at the shaft head.
	return unit.get("dice_offers", []).filter(func(o: Dictionary) -> bool: return int(o.get("chosen", -1)) < 0 and not bool(o.get("kept", false))).size()

static func _take_dice_offer(state: Dictionary, unit: Dictionary, index: int, pick: int) -> Dictionary:
	## `pick` -1 keeps the die as it is; 0 to 2 swaps it for that one.
	if temporary_left(unit) > 0:
		return _refuse("choose your temporary stones first")
	var offer: Dictionary = {}
	for candidate in unit.get("dice_offers", []):
		if int(candidate.get("index", -1)) == index:
			offer = candidate
	if offer.is_empty():
		return _refuse("that die is offered nothing")
	if int(offer.get("chosen", -1)) >= 0 or bool(offer.get("kept", false)):
		return _refuse("you have answered for that die")
	if pick < -1 or pick >= offer.get("picks", []).size():
		return _refuse("no such die")
	var at: int = -1
	for slot in range(unit.dice.size()):
		if str(unit.dice[slot].get("id", "")) == str(offer.die_id):
			at = slot
	if at < 0:
		return _refuse("that die is gone")
	if pick < 0:
		offer.kept = true
	else:
		unit.dice[at] = offer.picks[pick].duplicate(true)
		offer.chosen = pick
	return {"ok": true, "event": _event(state, "dice_offer", {"unit": unit.id, "index": index, "pick": pick, "die": unit.dice[at].duplicate(true), "left": dice_offers_left(unit)})}

# --- the run's shape: three mines, chosen at forks (docs/RUN_SHAPE.md) ----------------------

## Shaped mines already worked out, by mine, place in the run and the mines visited: a shaped
## mine is read many times an action and never changes while those three stand.
static var _shaped: Dictionary = {}

static func run_mines() -> int:
	## How many mines a run goes through before the Rift: the Quarry and the ones chosen.
	return maxi(1, int(DeepContent.constant("run_mines", 3)))

static func branching(state: Dictionary) -> bool:
	## A run that chooses its mines at forks (every run since December 2026). One saved before
	## goes on down the old chain.
	return str(state.get("shape", "")) == "branch"

static func run_slot(state: Dictionary) -> int:
	## Which place in the run the mine the party is in stands: 1 for the first, run_mines() + 1
	## for the Rift. A run set down deeper for a test counts from its `slot_from`.
	return int(state.get("slot_from", 0)) + state.get("mines_done", []).size() + 1

static func slot_tuning(slot: int) -> Dictionary:
	## What a place in the run sets for whichever mine stands there (`run_slots`): its length,
	## Warden depths, creature strength, carats, luck (and how far a Hazard tier lifts them, and
	## in the Rift how they climb with each Warden) and purses. The last entry stands for every
	## place past the list.
	var slots: Array = DeepContent.constant("run_slots", [])
	if slots.is_empty():
		return {}
	var entry: Variant = slots[clampi(slot - 1, 0, slots.size() - 1)]
	return entry if entry is Dictionary else {}

static func visited_mines(state: Dictionary) -> Array:
	## The mines this run has been in, the one it is in last.
	var out: Array = state.get("mines_done", []).map(func(m: Dictionary) -> String: return str(m.get("mine", "")))
	out.append(str(state.get("mine", "")))
	return out

static func middle_mines() -> Array:
	## The mines a fork can offer: every one but the first and the endless.
	return DeepContent.mines_in_order().filter(func(k: Variant) -> bool: return str(k) != DeepContent.starter_mine() and not DeepContent.is_endless(str(k)))

static func endless_mine() -> String:
	for key in DeepContent.mines_in_order():
		if DeepContent.is_endless(str(key)):
			return str(key)
	return ""

static func passed_by(state: Dictionary) -> Array:
	## The middle mines this run did not go into (once it is past its last fork).
	var been: Array = visited_mines(state)
	return middle_mines().filter(func(k: Variant) -> bool: return not been.has(str(k)))

static func shaped_mine(state: Dictionary, def: Dictionary) -> Dictionary:
	## The mine as this run meets it: its own creatures, look and rooms, with what its place in
	## the run sets (`slot_tuning`) laid over it. Its creature bands are stretched to its new
	## length. Its gems are the run's: the first mine's, those of every mine this run has
	## entered, and anything no mine has in its batch; in the Rift, every gem. The Rift's
	## Wardens are the bosses of the mines the run passed by, then every boss in turn.
	var slot: int = run_slot(state)
	var been: Array = visited_mines(state)
	var key: String = "%s|%d|%s" % [str(def.get("key", state.get("mine", ""))), slot, ",".join(been)]
	if _shaped.has(key):
		return _shaped[key]
	var mine: Dictionary = def.duplicate(true)
	var tuning: Dictionary = slot_tuning(slot)
	var endless: bool = bool(def.get("endless", false))
	for field in ["hp_mult", "damage_mult", "warden_hp", "warden_damage", "boss_hp", "boss_damage", "carat", "luck", "first_conquest_gold", "geode_gold", "chip_pct",
			"hazard_carats", "carat_per_warden", "luck_per_warden"]:
		if tuning.has(field):
			mine[field] = tuning[field].duplicate(true) if tuning[field] is Dictionary or tuning[field] is Array else tuning[field]
	if not endless:
		var written: int = maxi(1, int(def.get("depth", 24)))
		var depth: int = int(tuning.get("depth", written))
		mine.depth = depth
		if tuning.has("warden_depths"):
			mine.warden_depths = tuning.warden_depths.duplicate()
		var bands: Array = []
		for band in def.get("bands", []):
			var stretched: Dictionary = band.duplicate(true)
			stretched.from_depth = maxi(1, int(round(float(int(band.get("from_depth", 1)) - 1) * float(depth) / float(written))) + 1)
			bands.append(stretched)
		mine.bands = bands
		## Where the way goes from the bottom of this mine: a fork (decided there) or, past the
		## last of them, the Rift.
		mine.next = endless_mine() if slot >= run_mines() else ""
	else:
		var wardens: Array = []
		for passed in passed_by(state):
			var boss: String = str(DeepContent.mine(str(passed)).get("boss", ""))
			if not boss.is_empty() and not wardens.has(boss):
				wardens.append(boss)
		for listed in def.get("wardens", []):
			if not wardens.has(str(listed)):
				wardens.append(str(listed))
		mine.wardens = wardens
	var owner: Dictionary = DeepForge.batch_owners()
	var pool: Array = []
	for skill in DeepContent.section("skills").keys():
		if DeepContent.is_transcendent(str(skill)):
			continue
		var home: String = str(owner.get(str(skill), ""))
		if endless or home.is_empty() or home == DeepContent.starter_mine() or been.has(home):
			pool.append(str(skill))
	pool.sort()
	mine.skills = pool
	if _shaped.size() > 64:
		_shaped.clear()
	_shaped[key] = mine
	return mine

static func route_map(state: Dictionary) -> Dictionary:
	## The run's planned route (December 3, 2026, docs/RUN_SHAPE.md "The planned route"): the whole
	## map is drawn from the run's seed when it starts, so the first fork already shows where each
	## choice leads. Mine II offers two; mine III offers three, the middle one reached from either
	## mine II, each side one only through the mine II above it; every way ends in the Rift.
	## {tiers: [[first], [a, b], [left, middle, right]], reach: {a: [left, middle], b: [middle, right]}},
	## or {} for a run that is not drawn this way (one from before forks, one set down deeper for
	## a test, a pack without five middle mines or with a run that is not three mines long).
	if not branching(state) or int(state.get("slot_from", 0)) > 0 or run_mines() != 3:
		return {}
	var middle: Array = middle_mines()
	if middle.size() < 5:
		return {}
	var draw := RandomNumberGenerator.new()
	draw.seed = hash("route:%d" % int(state.get("seed", 0)))
	for index in range(middle.size() - 1, 0, -1):
		var other: int = draw.randi_range(0, index)
		var held: Variant = middle[index]
		middle[index] = middle[other]
		middle[other] = held
	## The two mine II stand shallowest first (the order the forks have always shown them in);
	## the mine III each keeps to itself stands on its side.
	var order: Array = DeepContent.mines_in_order()
	var second: Array = [str(middle[0]), str(middle[1])]
	second.sort_custom(func(a: String, b: String) -> bool: return order.find(a) < order.find(b))
	var left: String = str(middle[2])
	var centre: String = str(middle[3])
	var right: String = str(middle[4])
	var first: Array = state.get("mines_done", []).map(func(m: Dictionary) -> String: return str(m.get("mine", "")))
	var start: String = str(first[0]) if not first.is_empty() else str(state.get("mine", DeepContent.starter_mine()))
	return {"tiers": [[start], second, [left, centre, right]], "reach": {second[0]: [left, centre], second[1]: [centre, right]}}

static func on_route(state: Dictionary) -> bool:
	## Whether the run has kept to its planned route so far (a run saved before the route was
	## drawn may have gone another way, and goes on by the old draw).
	var map: Dictionary = route_map(state)
	if map.is_empty():
		return false
	var been: Array = visited_mines(state)
	if been.size() >= 2 and not map.tiers[1].has(str(been[1])):
		return false
	if been.size() >= 3 and not map.reach.get(str(been[1]), []).has(str(been[2])):
		return false
	return true

static func fork_offers(state: Dictionary) -> Array:
	## The mines on offer from the bottom of this one: on the planned route (`route_map`) the two
	## mine II, then the two mine III the mine II taken reaches; past the last fork the Rift alone.
	## A run off the route draws `fork_offers` of the middle mines it has not been in from the
	## run's seed. Either way a day's dig shows everyone the same. An endless mine has no bottom
	## and no fork. A run from before forks goes on down its mine's `next`.
	var mine: Dictionary = mine_of(state)
	if bool(mine.get("endless", false)):
		return []
	if not branching(state):
		return [str(mine.next)] if not str(mine.get("next", "")).is_empty() else []
	if run_slot(state) >= run_mines():
		## The Rift's door wants every keystone of the mines above it (`rift_open`): one short,
		## there is no way down, and the won run ends at this boss's hall.
		if not rift_open(state):
			return []
		return [endless_mine()] if not endless_mine().is_empty() else []
	var been: Array = visited_mines(state)
	if on_route(state):
		var map: Dictionary = route_map(state)
		if been.size() == 1:
			return map.tiers[1].duplicate()
		if been.size() == 2:
			return map.reach.get(str(been[1]), []).duplicate()
	var left: Array = middle_mines().filter(func(k: Variant) -> bool: return not been.has(str(k)))
	var draw := RandomNumberGenerator.new()
	draw.seed = hash("fork:%d:%d:%s" % [int(state.get("seed", 0)), run_slot(state), ",".join(been)])
	for index in range(left.size() - 1, 0, -1):
		var other: int = draw.randi_range(0, index)
		var held: Variant = left[index]
		left[index] = left[other]
		left[other] = held
	var offered: Array = left.slice(0, maxi(1, int(DeepContent.constant("fork_offers", 2))))
	var order: Array = DeepContent.mines_in_order()
	offered.sort_custom(func(a: Variant, b: Variant) -> bool: return order.find(str(a)) < order.find(str(b)))
	return offered

static func run_won(state: Dictionary) -> bool:
	## The last mine of the run has fallen: whatever comes next, the run is won.
	if not branching(state):
		return false
	if run_slot(state) > run_mines():
		return true
	return run_slot(state) == run_mines() and bool(state.get("records", {}).get("boss", false))

static func mine_of(state: Dictionary) -> Dictionary:
	var mine: Dictionary = DeepContent.mine(str(state.get("mine", "")))
	if not mine.has("key"):
		mine = mine.duplicate()
		mine.key = str(state.get("mine", ""))
	if branching(state):
		mine = shaped_mine(state, mine)
	var hazard: int = int(state.get("hazard", 0))
	if state.get("daily", {}).is_empty() and hazard <= 0:
		return mine
	## The day's cards and the Hazard tier's that change the rock itself: what it gives up,
	## how it is laid out. A Hazard tier's rock gives up heavier stones (DeepForge.carat_band),
	## except on the day's seam, where the tier multiplies the gold instead.
	mine = mine.duplicate(true)
	if hazard > 0 and state.get("daily", {}).is_empty():
		mine.hazard = hazard
	if has_mod(state, "RICH_SEAMS"):
		mine.luck = DeepForge.mine_luck(mine) + 1
	if has_mod(state, "HEAVY_ROCK") and mine.get("carat", {}) is Dictionary and not mine.get("carat", {}).is_empty():
		var band: Dictionary = mine.carat.duplicate()
		band.soft = int(band.get("soft", DeepStone.carat_max())) + 2
		band.cap = int(band.get("cap", DeepStone.carat_max())) + 2
		mine.carat = band
	var drought: String = str(state.get("daily", {}).get("drought", ""))
	if has_mod(state, "DROUGHT") and not drought.is_empty():
		var weights: Dictionary = mine.get("color_weights", {}).duplicate()
		weights[drought] = 0
		mine.color_weights = weights
	if has_mod(state, "CLEAR_WATER"):
		mine.clarity_rule = "clear"
	if has_mod(state, "FLAWED"):
		mine.clarity_rule = "flawed"
	if has_mod(state, "VOID_SEASON"):
		mine.inclusion_bias = {"VOID": 10.0}
	if has_mod(state, "LAMPLIGHT"):
		mine.read_on_find = true
	if has_mod(state, "MOTHERLODE"):
		mine.motherlode_pct = float(mine.get("motherlode_pct", 3)) * 6.0
	var chambers: Dictionary = mine.get("chambers", {"fight": 48, "elite": 12, "vein": 18, "oddity": 19, "merchant": 8, "smithy": 6, "carver": 6, "well": 5, "rest_stop": 3, "gemcutter": 3}).duplicate()
	## Big Game doubles the elites and Prowlers adds half again; together they add up.
	var elites: float = 1.0 + float(mod_count(state, "BIG_GAME")) + float(DeepContent.hazard_param("PROWLERS", "elite_mult", 0.5)) * float(mod_count(state, "PROWLERS"))
	if elites != 1.0:
		chambers.elite = float(chambers.get("elite", 12)) * elites
	if has_mod(state, "STRANGE_DAY"):
		chambers.oddity = float(chambers.get("oddity", 19)) * 3.0
		chambers.fight = float(chambers.get("fight", 48)) * 0.6
		chambers.elite = float(chambers.get("elite", 12)) * 0.6
	if has_mod(state, "MIDAS"):
		for room in DICE_ROOMS:
			chambers.erase(room)
	mine.chambers = chambers
	return mine

static func has_mod(state: Dictionary, key: String) -> bool:
	## Whether this run carries a rule: one of the day's cards (its hazard, blessing, twist or
	## rail rule) or one of its Hazard tier's.
	return mod_count(state, key) > 0

static func mod_count(state: Dictionary, key: String) -> int:
	## How many times a rule is in force. A rule both the day and the Hazard tier carry counts
	## twice wherever it can add up: two Cursed Runs lock two faces after every Warden.
	var count: int = 0
	var daily: Dictionary = state.get("daily", {})
	if not daily.is_empty() and (daily.get("mods", []).has(key) or str(daily.get("rail", "")) == key):
		count += 1
	if state.get("hazard_mods", []).has(key):
		count += 1
	return count

static func hazard_tier(state: Dictionary) -> int:
	## The run's Hazard tier, 0 for none.
	return int(state.get("hazard", 0))

static func player(state: Dictionary, id: String) -> Dictionary:
	return DeepBattle.player(state, id)

static func living(state: Dictionary) -> Array:
	return state.players.filter(func(p: Dictionary) -> bool: return not bool(p.get("downed", false)) and bool(p.get("connected", true)))

static func landing_every() -> int:
	return maxi(2, int(DeepContent.constant("landing_every", 4)))

static func is_landing(depth: int) -> bool:
	## Where a landing could stand if nobody rolled for it: on the beat a Warden's landing is
	## counted on. A landing is only ever where a Warden or a boss waits (`run_is_landing`).
	return depth > 0 and depth % landing_every() == 0

static func plan_shaft(rng: RandomNumberGenerator, mine: Dictionary = {}) -> Dictionary:
	## Where this run's lifts and Wardens actually stand in a mine. The written depths are
	## only roughly where they are: every landing wanders a floor either way and its Warden
	## goes with it, so nobody can count steps to the next one. That is the whole point — not
	## knowing how far the next lift is makes the lantern, and the ore that lights the way,
	## worth having. The bottom of the mine never moves: its final boss is on the last floor.
	## Every landing has a Warden or the boss past it: there is no landing between them.
	## An endless mine plans nothing: a lift every fourth floor, each with a Warden past it.
	if mine.is_empty():
		mine = DeepContent.mine(DeepContent.starter_mine())
	if bool(mine.get("endless", false)):
		return {"landings": [], "wardens": [], "boss": 0}
	var every: int = landing_every()
	var bottom: int = int(mine.get("depth", 24))
	var landings: Array = []
	var at: int = 0
	var index: int = 0
	while at < bottom:
		index += 1
		var nominal: int = index * every
		if nominal >= bottom:
			landings.append(bottom)
			break
		landings.append(clampi(nominal + rng.randi_range(-1, 1), at + 2, bottom - 2))
		at = int(landings[landings.size() - 1])
	## A Warden guards a landing, so the written Warden depths are read as which landing they
	## are: the second, the fourth, the last, wherever those have ended up.
	var wardens: Array = []
	for written in mine.get("warden_depths", []):
		var which: int = int(round(float(written) / float(every))) - 1
		if which >= 0 and which < landings.size() - 1 and not wardens.has(int(landings[which])):
			wardens.append(int(landings[which]))
	wardens.append(bottom)
	## Only the landings before a Warden and before the boss are kept (owner, December 9, 2026:
	## "the only ones should be the guaranteed landings before wardens/bosses"). The plain ones
	## between them are laid out and dropped, so the draws, and every landing kept, stand where
	## they always did.
	landings = landings.filter(func(at: Variant) -> bool: return wardens.has(int(at)))
	return {"landings": landings, "wardens": wardens, "boss": bottom}

static func run_is_landing(state: Dictionary, depth: int) -> bool:
	## Past the bottom of the charted shaft — the Endless — the plain every-fourth rule is
	## back, because nothing down there was planned in advance. Every one of those has a Warden
	## past it too: the Rift's bosses every eighth floor and the Wardens it remembers halfway
	## between them (`stands_between`), so the Rift has no landing without one either.
	var listed: Array = state.get("schedule", {}).get("landings", [])
	if listed.is_empty() or depth > int(listed[listed.size() - 1]):
		return is_landing(depth)
	return DeepPatch.holds(listed, depth)

static func run_is_warden(state: Dictionary, depth: int) -> bool:
	## A Warden or the final boss stands at this landing.
	if bool(mine_of(state).get("endless", false)):
		return is_warden_depth(depth, str(state.get("mine", "")))
	var listed: Array = state.get("schedule", {}).get("wardens", [])
	if listed.is_empty():
		return is_warden_depth(depth, str(state.get("mine", "")))
	return DeepPatch.holds(listed, depth)

static func run_is_boss(state: Dictionary, depth: int) -> bool:
	## The mine's last floor, where its final boss waits.
	var bottom: int = bottom_of(state)
	return bottom > 0 and depth == bottom

static func is_third_warden(state: Dictionary, depth: int) -> bool:
	## The last guard of a mine: its final boss, after the two Wardens. The Rift has no bottom,
	## so its Wardens count off in threes instead.
	var mine: Dictionary = mine_of(state)
	if bool(mine.get("endless", false)):
		return depth > 0 and depth % warden_every(mine) == 0 and (depth / warden_every(mine)) % 3 == 0
	return run_is_boss(state, depth)

static func bottom_of(state: Dictionary) -> int:
	## The last floor of the mine the party is in, or 0 in a mine with no bottom. A run saved
	## before mines had bosses keeps the bottom it was planned with: its last landing.
	var schedule: Dictionary = state.get("schedule", {})
	if schedule.has("boss"):
		return int(schedule.boss)
	var landings: Array = schedule.get("landings", [])
	return int(landings.back()) if not landings.is_empty() else DeepContent.mine_bottom(str(state.get("mine", "")))

static func next_landing(state: Dictionary, depth: int) -> int:
	## The next lift down from here, as this run laid them out.
	for at in state.get("schedule", {}).get("landings", []):
		if int(at) > depth:
			return int(at)
	var every: int = landing_every()
	return (depth / every + 1) * every

static func warden_every(mine: Dictionary) -> int:
	return maxi(1, int(mine.get("warden_every", DeepContent.constant("endless_warden_every", 8))))

static func is_warden_depth(depth: int, mine_key: String = "") -> bool:
	## Where a mine's Wardens and final boss stand as written, before any run moves them.
	var key: String = mine_key if not mine_key.is_empty() else DeepContent.starter_mine()
	var mine: Dictionary = DeepContent.mine(key)
	if depth <= 0:
		return false
	if bool(mine.get("endless", false)):
		return depth % warden_every(mine) == 0 or stands_between(mine, depth)
	for d in mine.get("warden_depths", []):
		if int(d) == depth:
			return true
	return depth == DeepContent.mine_bottom(key)

static func stands_between(mine: Dictionary, depth: int) -> bool:
	## The Rift's smaller Wardens (owner, November 18, 2026): one of the Wardens of the mines
	## above, remembered with one trait, at the landing halfway between two of its bosses.
	var every: int = warden_every(mine)
	return bool(mine.get("endless", false)) and not mine.get("remembered_wardens", []).is_empty() and every % 2 == 0 and depth > 0 and depth % every == every / 2

static func warden_key(state: Dictionary, depth: int) -> String:
	## Who guards this landing: the mine's Wardens in order, and at the bottom its final boss.
	## In an endless mine the Wardens take their turns, one every eighth floor.
	var mine: Dictionary = mine_of(state)
	var wardens: Array = mine.get("wardens", [])
	if run_is_boss(state, depth) and not str(mine.get("boss", "")).is_empty():
		return str(mine.boss)
	if wardens.is_empty():
		return str(mine.get("boss", ""))
	if stands_between(mine, depth):
		var between: Array = mine.remembered_wardens
		return str(between[(depth / warden_every(mine)) % between.size()])
	if bool(mine.get("endless", false)):
		## The Rift remembers the bosses above it, in order, and every so often (the fifth
		## Warden, the tenth) something of its own stands there instead.
		var nth: int = maxi(1, depth / warden_every(mine))
		var unmade_every: int = int(mine.get("unmade_every", 0))
		if not str(mine.get("unmade", "")).is_empty() and unmade_every > 0 and nth % unmade_every == 0:
			return str(mine.unmade)
		var skipped: int = (nth - 1) / unmade_every if unmade_every > 0 else 0
		return str(wardens[(nth - 1 - skipped) % wardens.size()])
	var listed: Array = state.get("schedule", {}).get("wardens", mine.get("warden_depths", []))
	var index: int = -1
	for i in range(listed.size()):
		if int(listed[i]) == depth:
			index = i
	if index < 0:
		index = wardens.size() - 1
	return str(wardens[mini(index, wardens.size() - 1)])

static func _id(state: Dictionary, prefix: String) -> String:
	## Unique within the run and tagged with it: the vault keeps the ids its stones were found
	## with, and a stone set from it must never share one with a stone found this time down,
	## or moving one of the two would carry off the other with it.
	state.next_id = int(state.get("next_id", 1)) + 1
	return "%s%d_%s" % [prefix, state.next_id, str(state.get("run_id", "")).right(4)]

static func _unique_rails(state: Dictionary) -> void:
	## Stones come down from the vault with the ids they were found with, and older runs
	## handed the same few out again, so two set stones can arrive sharing one. Every stone
	## after the first to carry an id is given a fresh one.
	var seen: Dictionary = {}
	for unit in state.players:
		for stone in DeepStone.rail_stones(unit):
			var id: String = str(stone.get("id", ""))
			if id.is_empty() or seen.has(id):
				stone.id = _id(state, "st")
			seen[str(stone.id)] = true

# --- tunnels -----------------------------------------------------------------------------
##
## Each stretch between landings is charted when the party reaches its head: a lattice of
## chambers, two mouths wide at the top and fanning out a mouth wider every depth, each
## chamber leading on to the two nearest below it so the ways split and rejoin without ever
## crossing. The tunnels offered are the ways on from where the party stands. The lantern
## shows what lies LANTERN_REACH depths ahead: the mouths say what the next floor holds, so
## the chart's worth is the floor past them. A dark mouth
## shows nothing until the party reaches it or pays ore to light that floor. Every stretch holds a merchant somewhere
## below its first depth, and a smithy or a carver on its last.

const MAP_WIDEST: int = 4
const LANTERN_REACH: int = 2
const GLINTS: Dictionary = {"fight": "hostile", "elite": "hostile", "warden": "hostile", "vein": "glittering", "motherlode": "glittering", "oddity": "strange",
	"merchant": "strange", "smithy": "strange", "carver": "strange", "vat": "strange", "well": "strange", "altar": "strange", "rest_stop": "strange", "gemcutter": "strange"}

static func _offer_tunnels(state: Dictionary, streams: Dictionary) -> void:
	## A Rift keystone nobody said a word for stays in the hall the party walks out of.
	if not rift_key(state).is_empty():
		var waiting: String = str(rift_key(state).get("mine", ""))
		state.keystones[waiting] = {"state": "left", "by": "", "depth": int(state.depth), "rift": true}
		state.erase("rift_key")
	state.phase = "tunnels"
	state.chamber = {}
	var next_depth: int = int(state.depth) + 1
	for unit in state.players:
		unit.vote = ""
		unit.ready = false
	if run_is_landing(state, next_depth):
		state.offers = [ {"id": "landing", "kind": "landing", "hidden": false}]
		return
	var map: Dictionary = state.get("map", {})
	if map.is_empty() or next_depth <= int(map.get("from", 0)) or next_depth >= int(map.get("to", 0)):
		_chart(state, streams)
		map = state.map
	var ids: Array = []
	var here: Dictionary = map.nodes.get(str(map.get("at", "")), {})
	if not here.is_empty() and int(here.depth) == int(state.depth):
		ids = here.next
	else:
		ids = row_of(map, next_depth)
	var offers: Array = []
	for id in ids:
		var node: Dictionary = map.nodes[str(id)]
		offers.append({"id": str(node.id), "kind": str(node.kind), "hidden": bool(node.hidden)})
	state.offers = offers

static func _chart(state: Dictionary, streams: Dictionary) -> void:
	## Chart the stretch from here down to the next landing.
	var from: int = int(state.depth)
	var to: int = from + 1
	while not run_is_landing(state, to):
		to += 1
	var mine: Dictionary = mine_of(state)
	var weights: Dictionary = mine.get("chambers", {"fight": 48, "elite": 12, "vein": 18, "oddity": 19, "merchant": 8, "smithy": 6, "carver": 6, "well": 5, "rest_stop": 3, "gemcutter": 3})
	var rng: RandomNumberGenerator = streams.tunnels
	var nodes: Dictionary = {}
	var rows: Array = []
	## On a day of One Road every floor has one chamber and the way down is a single line.
	var one_road: bool = has_mod(state, "ONE_ROAD")
	var width: int = 1 if one_road else 2
	## An altar is rarer than anything else on the map: never in the first stretch of a mine,
	## and never two in one stretch, however many rows it has. On a day of Altar Lights every
	## stretch has one, the first included.
	var altar_lights: bool = has_mod(state, "ALTAR_LIGHTS")
	var stretch_once: Array = [] if from > 0 or altar_lights else ["altar"]
	## Elites wait until the third floor down, the second under Prowlers.
	var elite_from: int = int(DeepContent.hazard_param("PROWLERS", "elite_from", 2)) if has_mod(state, "PROWLERS") else 3
	## Dark Mouths hides more of each floor, but never all of it.
	var dark_mouths: bool = has_mod(state, "DARK_MOUTHS")
	var dark_pct: float = float(DeepContent.hazard_param("DARK_MOUTHS", "pct", 35)) if dark_mouths else 22.0
	for depth in range(from + 1, to):
		var row: Array = []
		var once: Array = []
		var darks: int = 0
		var dark_most: int = mini(int(DeepContent.hazard_param("DARK_MOUTHS", "most", 2)), maxi(1, width - 1)) if dark_mouths else 1
		for index in range(width):
			var table: Dictionary = weights.duplicate()
			if depth < elite_from:
				table.erase("elite")
			## Nobody has ore to spend on the first step down, and on a day of Closed Stalls
			## nobody is trading at all.
			if depth <= 1 or has_mod(state, "CLOSED_STALLS"):
				table.erase("merchant")
			for kept in once + stretch_once:
				table.erase(kept)
			var kind: String = DeepRng.weighted_key(rng, table)
			if kind.is_empty():
				kind = "fight"
			if kind == "vein" and DeepRng.chance(rng, float(mine.get("motherlode_pct", 3))):
				kind = "motherlode"
			if kind in ["elite", "oddity", "merchant"] or kind in CARD_ROOMS:
				once.append(kind)
			if kind == "altar":
				stretch_once.append(kind)
			## Lanes spread evenly across the rock with a little wander, never out of order.
			var lane: float = (float(index) + 0.5) / float(width) + rng.randf_range(-0.28, 0.28) / float(width)
			var id: String = "n%d_%d" % [depth, index]
			## At most one dark mouth a depth: the lantern always has something to show.
			var hidden: bool = depth > 1 and darks < dark_most and DeepRng.chance(rng, dark_pct)
			if hidden:
				darks += 1
			nodes[id] = {"id": id, "depth": depth, "x": snappedf(clampf(lane, 0.06, 0.94), 0.001), "kind": kind, "hidden": hidden, "next": []}
			row.append(id)
		rows.append(row)
		if not one_road:
			width = mini(width + 1, MAP_WIDEST)
	## Gauntlet: the floor just before the landing is all elites. The fix-ups below keep to
	## the floors above it.
	var gauntlet: bool = has_mod(state, "GAUNTLET") and not rows.is_empty()
	if gauntlet:
		for id in rows[rows.size() - 1]:
			nodes[str(id)].kind = "elite"
	var open_rows: int = rows.size() - (1 if gauntlet else 0)
	## The top of a mine opens on a fight on every way down (review card M1, November 2026): a
	## run used to open on an oven, a stall it could not buy from and a landing with nothing to
	## do. `_first_fights` below keeps a second one within reach of each.
	var mine_top: bool = from == 0 and open_rows > 0
	if mine_top:
		for id in rows[0]:
			nodes[str(id)].kind = "fight"
	## A stretch with no merchant in it gets one: the second depth down trades a fight or a
	## vein for a stall.
	var stalls: Array = nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) == "merchant")
	var stall_row: int = mini(1, open_rows - 1)
	if stalls.is_empty() and rows.size() >= 2 and stall_row >= 0 and not has_mod(state, "CLOSED_STALLS"):
		var swappable: Array = rows[stall_row].filter(func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "vein"])
		if not swappable.is_empty():
			nodes[str(DeepRng.pick(rng, swappable))].kind = "merchant"
	## Nor one with nowhere to work dice: the last depth trades a fight or a vein for a smithy
	## or a carver.
	var benches: Array = nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) in DICE_ROOMS)
	if benches.is_empty() and open_rows > 0 and not has_mod(state, "MIDAS"):
		var last: Array = rows[open_rows - 1].filter(func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "vein"])
		if not last.is_empty():
			nodes[str(DeepRng.pick(rng, last))].kind = str(DeepRng.pick(rng, DICE_ROOMS))
	## Nor a mine with nowhere to work gems. A gemcutter is charted at random like a smithy, and
	## rarer; where a mine has shown none for `GEMCUTTER_GAP` floors (half that at its top), the
	## stretch trades a fight or a vein for one, on its last depth where it can and the nearest
	## depth above where it cannot. Every way from the landing reaches a stretch's last depth.
	var cut_key: String = "%s|%d" % [str(state.get("mine", "")), run_slot(state)]
	var cut_seen: Dictionary = state.get("gemcutters", {})
	var cut_last: int = int(cut_seen.get("depth", -GEMCUTTER_GAP / 2)) if str(cut_seen.get("mine", "")) == cut_key else -GEMCUTTER_GAP / 2
	var cutters: Array = nodes.values().filter(func(n: Dictionary) -> bool: return str(n.kind) in GEM_ROOMS)
	if cutters.is_empty() and from > 0 and from - cut_last >= GEMCUTTER_GAP and float(weights.get("gemcutter", 0)) > 0.0:
		for r in range(open_rows - 1, -1, -1):
			var spare: Array = rows[r].filter(func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "vein"])
			if spare.is_empty():
				continue
			var turned: Dictionary = nodes[str(DeepRng.pick(rng, spare))]
			turned.kind = str(GEM_ROOMS[0])
			cutters = [turned]
			break
	for node in cutters:
		cut_last = maxi(cut_last, int(node.depth))
	state.gemcutters = {"mine": cut_key, "depth": cut_last}
	if altar_lights and not rows.is_empty() and not nodes.values().any(func(n: Dictionary) -> bool: return str(n.kind) == "altar"):
		var middle: Array = rows[rows.size() / 2].filter(func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "vein", "oddity"])
		if not middle.is_empty():
			nodes[str(DeepRng.pick(rng, middle))].kind = "altar"
	## Each chamber leads to a window of the row below; neighbouring windows share an end,
	## so the ways fork and rejoin but never cross.
	for r in range(rows.size() - 1):
		var above: Array = rows[r]
		var below: Array = rows[r + 1]
		var m: int = above.size()
		var n: int = below.size()
		var reach: int = 0
		for i in range(m):
			var lo: int = maxi(reach, int(floor(float(i * (n - 1)) / float(m))))
			var hi: int = maxi(lo, int(ceil(float((i + 1) * (n - 1)) / float(m))))
			for j in range(lo, mini(hi, n - 1) + 1):
				nodes[str(above[i])].next.append(str(below[j]))
			reach = hi
	if mine_top:
		_first_fights(nodes, rows, rng)
	## A mine whose keystone is still in its rock charts a plain vein, in the light, in every
	## stretch that has room for one (KR_VEIN): the key rock lies only in a plain vein. A short
	## stretch can be all stall, bench and the fights the top of a mine needs; if the mine has
	## shown none by its last stretch, that one makes room whatever it has to turn.
	if keystone_due(state):
		var veins_key: String = "%s|%d" % [str(state.get("mine", "")), run_slot(state)]
		var had: bool = str(state.get("key_veins", "")) == veins_key
		if _chart_vein(nodes, rows, open_rows, mine_top, rng, run_is_boss(state, to) and not had):
			state.key_veins = veins_key
	if not rows.is_empty():
		for id in rows[rows.size() - 1]:
			nodes[str(id)].next.append("landing")
	nodes["landing"] = {"id": "landing", "depth": to, "x": 0.5, "kind": "landing", "hidden": false, "next": [], "warden": run_is_warden(state, to)}
	state.map = {"from": from, "to": to, "nodes": nodes, "rows": rows, "at": "", "lit_to": from}

## The floors under a mine's first in which every way down must meet another fight.
const FIRST_FIGHT_BY: int = 3

static func _first_fights(nodes: Dictionary, rows: Array, rng: RandomNumberGenerator) -> void:
	## Every chamber on a mine's first floor reaches another fight by its third floor: where a
	## way has none, one chamber it reaches on the second floor (else the third) becomes a fight.
	## The stretch's merchant and its bench are never the one turned.
	## Where every reached chamber is one of those (a short stretch's second floor can hold the
	## stall and the bench side by side), the one it reaches changes places with another
	## chamber on its floor and becomes the fight. A few passes, since a change made for one
	## way could in principle take the fight another way relied on.
	var fighting := func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "elite"]
	var kept := func(id: Variant) -> bool:
		var kind: String = str(nodes[str(id)].kind)
		return kind in ["merchant", "altar"] or kind in DICE_ROOMS or kind in GEM_ROOMS
	for _pass in range(3):
		var changed: bool = false
		for start in rows[0]:
			var reach: Array = []
			var ahead: Array = [str(start)]
			var reached_rows: Array = []
			for _floor in range(1, mini(FIRST_FIGHT_BY, rows.size())):
				var next: Array = []
				for id in ahead:
					for child in nodes[str(id)].next:
						if nodes.has(str(child)) and not next.has(str(child)):
							next.append(str(child))
				reached_rows.append(next)
				reach.append_array(next)
				ahead = next
			if reach.is_empty() or reach.any(fighting):
				continue
			changed = true
			var done: bool = false
			for row in reached_rows:
				var open: Array = row.filter(func(id: Variant) -> bool: return not kept.call(id))
				if not open.is_empty():
					nodes[str(DeepRng.pick(rng, open))].kind = "fight"
					done = true
					break
			if done:
				continue
			var first: Array = reached_rows[0]
			var turned: String = str(DeepRng.pick(rng, first))
			var row_index: int = int(nodes[turned].depth) - int(nodes[str(rows[0][0])].depth)
			var others: Array = rows[row_index].filter(func(id: Variant) -> bool: return not first.has(str(id)) and not kept.call(id))
			if not others.is_empty():
				nodes[str(DeepRng.pick(rng, others))].kind = str(nodes[turned].kind)
			nodes[turned].kind = "fight"
		if not changed:
			break

static func _first_fights_hold(nodes: Dictionary, rows: Array) -> bool:
	## Whether every chamber on the first floor still reaches a fight by its third (what
	## `_first_fights` makes sure of), read without changing anything.
	if rows.is_empty():
		return true
	for start in rows[0]:
		var reach: Array = []
		var ahead: Array = [str(start)]
		for _floor in range(1, mini(FIRST_FIGHT_BY, rows.size())):
			var next: Array = []
			for id in ahead:
				for child in nodes[str(id)].next:
					if nodes.has(str(child)) and not next.has(str(child)):
						next.append(str(child))
			reach.append_array(next)
			ahead = next
		if not reach.is_empty() and not reach.any(func(id: Variant) -> bool: return str(nodes[str(id)].kind) in ["fight", "elite"]):
			return false
	return true

static func _chart_vein(nodes: Dictionary, rows: Array, open_rows: int, mine_top: bool, rng: RandomNumberGenerator, force: bool = false) -> bool:
	## Sees to it that the stretch shows a plain vein (not a motherlode, not a dark mouth), and
	## says whether it does. One that is charted but dark is lit; where there is none, a fight
	## becomes one (else an oddity or an elite), never on a mine's first floor and never where
	## it would leave a way down from the top with no second fight (`_first_fights`). A stretch
	## with nothing to turn goes without, unless it must (`force`: the mine's last, with none
	## shown yet): then a room gives way, the well or the fire before a bench, a bench before
	## the stall.
	var veins: Array = []
	for r in range(open_rows):
		for id in rows[r]:
			if str(nodes[str(id)].kind) == "vein":
				veins.append(str(id))
	if not veins.is_empty():
		if veins.all(func(id: String) -> bool: return bool(nodes[id].hidden)):
			nodes[veins[0]].hidden = false
		return true
	var first: int = 1 if mine_top else 0
	var order: Array = [["fight"], ["oddity"], ["elite"]]
	if force:
		order.append_array([["well", "rest_stop"], GEM_ROOMS, DICE_ROOMS, ["merchant"], ["altar"]])
	for kinds in order:
		var spare: Array = []
		for r in range(first, open_rows):
			for id in rows[r]:
				if str(nodes[str(id)].kind) in kinds:
					spare.append(str(id))
		while not spare.is_empty():
			var at: int = rng.randi_range(0, spare.size() - 1)
			var turned: Dictionary = nodes[str(spare[at])]
			var was: String = str(turned.kind)
			turned.kind = "vein"
			if not mine_top or _first_fights_hold(nodes, rows):
				turned.hidden = false
				return true
			turned.kind = was
			spare.remove_at(at)
	return false

static func row_of(map: Dictionary, depth: int) -> Array:
	var index: int = depth - int(map.get("from", 0)) - 1
	var rows: Array = map.get("rows", [])
	if index >= 0 and index < rows.size():
		return rows[index]
	if depth == int(map.get("to", -1)):
		return ["landing"]
	return []

static func revealed(state: Dictionary, node: Dictionary) -> bool:
	## Whether the party can see what a charted chamber holds.
	if str(node.get("kind", "")) == "landing":
		return true
	if int(node.get("depth", 0)) <= lit_to(state):
		return true
	if bool(node.get("hidden", false)):
		return false
	return int(node.get("depth", 0)) <= int(state.depth) + lantern_reach(state)

static func lantern_reach(state: Dictionary) -> int:
	## How many floors ahead the lantern shows: one fewer on a day of Short Wick.
	return LANTERN_REACH - (1 if has_mod(state, "SHORT_WICK") else 0)

static func lit_to(state: Dictionary) -> int:
	var map: Dictionary = state.get("map", {})
	var lit_to: int = int(map.get("lit_to", int(map.get("from", 0))))
	if bool(map.get("lit", false)):
		lit_to = maxi(lit_to, int(map.get("from", 0)) + 1)
	return lit_to

static func needs_light(state: Dictionary) -> bool:
	var map: Dictionary = state.get("map", {})
	if map.is_empty():
		return false
	var target_depth: int = mini(int(state.get("depth", 0)) + 1, int(map.get("to", 0)))
	if target_depth <= lit_to(state):
		return false
	for id in row_of(map, target_depth):
		var node: Dictionary = map.get("nodes", {}).get(str(id), {})
		if bool(node.get("hidden", false)):
			return true
	return false

static func glint(node: Dictionary) -> String:
	## What an unlit chamber gives away: "hostile", "glittering", "strange", or "dark" for a dark mouth.
	if bool(node.get("hidden", false)):
		return "dark"
	return str(GLINTS.get(str(node.get("kind", "")), "strange"))

static func lantern_cost() -> int:
	return int(DeepContent.constant("lantern_ore_cost", 10))

static func _light(state: Dictionary, unit: Dictionary) -> Dictionary:
	if not str(state.phase) in ["tunnels", "landing"]:
		return _refuse("there is no way ahead to light")
	var map: Dictionary = state.get("map", {})
	if map.is_empty() or int(map.get("to", 0)) <= int(state.depth):
		return _refuse("the way ahead is not charted yet")
	var target_depth: int = mini(int(state.depth) + 1, int(map.get("to", 0)))
	if lit_to(state) >= target_depth:
		return _refuse("the next floor is already lit")
	if not needs_light(state):
		return _refuse("there are no dark mouths on the next floor")
	if int(unit.get("ore", 0)) < lantern_cost():
		return _refuse("not enough pyrite")
	unit.ore = int(unit.ore) - lantern_cost()
	DeepBattle.tally_add(unit, "spent", lantern_cost())
	map.lit_to = target_depth
	return {"ok": true, "event": _event(state, "lit", {"unit": unit.id, "method": "ore", "to": target_depth})}

static func _close_vote(state: Dictionary, said: Dictionary = {}) -> Dictionary:
	## Once everyone still in the party has voted, a way is drawn and the party goes down it.
	## Returns the chamber's own event, or {} while someone has yet to vote. A vote that was not
	## all one way is written into `said` as its `toss` (see `_split_vote`): a split party used
	## to walk off down the drawn way without a word on who wanted what, or why it won.
	for other in living(state):
		if str(other.get("vote", "")).is_empty():
			return {}
	var streams: Dictionary = streams_of(state)
	var winner: String = _tally(state, streams.tunnels)
	state.rng = DeepRng.save(streams)
	for candidate in state.offers:
		if str(candidate.id) == winner:
			var toss: Dictionary = _split_vote(state, winner)
			if not toss.is_empty():
				said.toss = toss
			streams = streams_of(state)
			var entered: Dictionary = _enter(state, candidate, streams)
			state.rng = DeepRng.save(streams)
			return entered
	return {}

static func _tally(state: Dictionary, rng: RandomNumberGenerator) -> String:
	## Every vote is a ticket in a hat and one is drawn: more votes make a way likelier, and
	## a split party is a coin toss rather than the host's say.
	var tickets: Array = []
	for unit in living(state):
		if not str(unit.get("vote", "")).is_empty():
			tickets.append(str(unit.vote))
	return "" if tickets.is_empty() else str(tickets[rng.randi_range(0, tickets.size() - 1)])

static func _split_vote(state: Dictionary, winner: String) -> Dictionary:
	## How a vote that was not all one way was settled, for the party to see before it walks:
	## {votes: {player: way}, won, kinds: {way: what the party could see down it}, how}. `how`
	## is "toss" when two ways had the same number of votes, "draw" when the hat held more
	## tickets for one. {} when everyone chose alike. Read before the party goes in: the way
	## won is shown for what it is, the others only as far as the lantern showed them.
	var votes: Dictionary = {}
	var counts: Dictionary = {}
	for unit in living(state):
		var way: String = str(unit.get("vote", ""))
		votes[str(unit.id)] = way
		counts[way] = int(counts.get(way, 0)) + 1
	if counts.size() < 2:
		return {}
	var nodes: Dictionary = state.get("map", {}).get("nodes", {})
	var kinds: Dictionary = {}
	for offer in state.offers:
		if not counts.has(str(offer.id)):
			continue
		var node: Dictionary = nodes.get(str(offer.id), {})
		var seen: bool = str(offer.id) == winner or (revealed(state, node) if not node.is_empty() else not bool(offer.get("hidden", false)))
		var kind: String = "oddity" if str(offer.kind) == "vat" else str(offer.kind)
		kinds[str(offer.id)] = kind if seen else "hidden"
	var even: bool = counts.size() == 2 and int(counts.values()[0]) == int(counts.values()[1])
	return {"votes": votes, "won": winner, "kinds": kinds, "how": "toss" if even else "draw"}

static func _enter(state: Dictionary, offer: Dictionary, streams: Dictionary) -> Dictionary:
	state.depth = int(state.depth) + 1
	state.records.deepest = maxi(int(state.records.deepest), int(state.depth))
	state.offers = []
	state.aftermath = {}
	_drop_spoils(state)
	var kind: String = str(offer.get("kind", "fight"))
	## A chart saved before the Vat joined the oddities still has vats on it: each is an oddity.
	if kind == "vat":
		kind = "oddity"
	## A day of Bleeding: every floor down costs a little health, never the last of it.
	if has_mod(state, "BLEEDING"):
		for unit in living(state):
			unit.hp = maxi(1, int(unit.hp) - 2)
	## The way the party came, one entry per depth, for the shaft map.
	if not state.has("path"):
		state.path = []
	var map: Dictionary = state.get("map", {})
	var node: Dictionary = map.get("nodes", {}).get(str(offer.get("id", "")), {})
	var lane: float = float(node.get("x", 0.5))
	if not node.is_empty():
		map.at = str(node.id)
	state.path.append({"depth": int(state.depth), "kind": kind, "hidden": bool(offer.get("hidden", false)), "x": lane, "id": str(node.get("id", ""))})
	if kind == "landing":
		return _arrive_landing(state, streams)
	state.phase = "chamber"
	state.chamber = {"kind": kind, "depth": state.depth, "settled": false}
	match kind:
		"fight", "elite":
			return _start_fight(state, streams, kind == "elite", "")
		"vein":
			_dig_vein(state, streams, false)
		"motherlode":
			_dig_vein(state, streams, false, true)
		"merchant":
			_open_stall(state, streams)
		"altar":
			_open_altar(state)
		"oddity", "smithy", "carver", "well", "rest_stop", "gemcutter":
			var key: String = room_card(kind)
			var laid: Dictionary = {}
			if kind == "oddity":
				var pool: Array = oddity_pool(state)
				var fresh: Array = pool.filter(func(k: Variant) -> bool: return not state.used_oddities.has(str(k)))
				if fresh.is_empty():
					fresh = pool
				## A card nobody in the party could do anything at (an acid bath with no raw stone
				## and nothing frozen in a read one, a Geode dearer than every purse) is put back
				## and another drawn, so the room is never only a "Leave it". The last card left
				## stays, whatever it is.
				var party: Array = living(state)
				while true:
					## A card's `weight` (1 when it has none) is how often it turns up: the Hollow is rare.
					var weights: Array = fresh.map(func(k: Variant) -> float: return float(DeepContent.oddity(str(k)).get("weight", 1.0)))
					key = str(fresh[maxi(0, DeepRng.weighted_index(streams.oddities, weights))])
					laid = DeepOddities.offer_for(DeepContent.oddity(key), streams.oddities, mine_of(state), int(state.depth), str(state.run_id))
					var card: Dictionary = DeepContent.oddity(key)
					if fresh.size() <= 1 or party.is_empty() or party.any(func(p: Dictionary) -> bool: return DeepOddities.can_work(card, p, laid)):
						break
					fresh = fresh.filter(func(k: Variant) -> bool: return str(k) != key)
				state.used_oddities.append(key)
				## Once the party has been in, the chart and the trail show which card it was.
				state.path.back().oddity = key
				if not node.is_empty():
					node.oddity = key
			state.chamber.oddity = key
			state.chamber.results = {}
			## What the card has to have to hand before anybody chooses (the Collector's case),
			## and what it remembers about each player while they work at it (the Idol's grip).
			## A drawn card's was laid out when it was drawn.
			if kind != "oddity":
				laid = DeepOddities.offer_for(DeepContent.oddity(key), streams.oddities, mine_of(state), int(state.depth), str(state.run_id))
			state.chamber.offer = laid
			_set_up_room(state, key, streams)
			state.chamber.tries = {}
			for unit in state.players:
				unit.oddity_choice = ""
			## A lucky bench (November 2026): one smithy or carver in twenty (`bench_upgrade_chance`)
			## does its better work for the whole party, free (`lucky`). Otherwise a Smith's
			## Voucher (a deep start's card): every player still standing who holds one spends it
			## on this visit, whether or not they take any work, and is shown the room's better
			## work (`room_choices`). Who did is on the chamber (`vouchered`). A lucky room spends
			## nobody's voucher. See `bench_upgrade`. A gemcutter is lucky, and takes a voucher,
			## the same way (owner, December 7, 2026).
			if kind in BENCH_ROOMS:
				state.chamber.lucky = bench_lucky(state, kind, str(offer.get("id", "")))
				var vouchered: Array = []
				if not bool(state.chamber.lucky):
					for unit in living(state):
						if int(unit.get("vouchers", 0)) > 0:
							unit.vouchers = int(unit.vouchers) - 1
							vouchered.append(str(unit.id))
				state.chamber.vouchered = vouchered
	return _event(state, "enter_chamber", {"depth": state.depth, "chamber": state.chamber.duplicate(true)})

# --- fights ------------------------------------------------------------------------------

static func _start_fight(state: Dictionary, streams: Dictionary, elite: bool, warden: String) -> Dictionary:
	var mine: Dictionary = mine_of(state)
	## Old Blood breeds every creature further down than the floor it stands on.
	var threat: int = int(state.depth) + int(state.get("heat", 0)) + int(DeepContent.hazard_param("OLD_BLOOD", "heat", 10)) * mod_count(state, "OLD_BLOOD")
	## A brute fight (December 2026, review card R5): one creature, or two of a kind, bred
	## stronger, in place of a pack. Only ordinary fights, and only in a run that branches.
	var brute: bool = warden.is_empty() and not elite and branching(state) and DeepRng.chance(streams.creatures, float(DeepContent.constant("brute_pct", 0)))
	var keys: Array = [warden] if not warden.is_empty() else DeepForge.encounter(streams.creatures, mine, threat, elite, brute)
	## Crown's Court: the boss above the Rift fights beside one of the bosses the Rift remembers.
	var court: int = -1
	if not warden.is_empty() and has_mod(state, "CROWNS_COURT") and warden == str(mine.get("boss", "")) and DeepContent.is_endless(str(mine.get("next", ""))):
		var remembered_bosses: Array = DeepContent.mine(str(mine.next)).get("wardens", []).filter(func(k: Variant) -> bool: return str(k) != warden)
		if not remembered_bosses.is_empty():
			court = keys.size()
			keys.append(str(DeepRng.pick(streams.creatures, remembered_bosses)))
	## Escorts: every Warden and boss brings a creature from the deepest band of its mine, if
	## the row has room beside whatever it brings of its own.
	if not warden.is_empty() and has_mod(state, "ESCORTS"):
		var standing: int = 0
		for key in keys:
			standing += 1 + DeepContent.creature(str(key)).get("escorts", []).size()
		var escort: String = _deep_creature(mine, streams.creatures)
		if not escort.is_empty() and standing < DeepBattle.max_creatures():
			keys.append(escort)
	## Swarms: one creature more in every ordinary fight, the group's health shared out
	## between them once the fight is laid out.
	var swarm: bool = warden.is_empty() and has_mod(state, "SWARMS") and not keys.is_empty() and keys.size() < DeepBattle.max_creatures()
	if swarm:
		keys.append(keys[streams.creatures.randi_range(0, keys.size() - 1)])
	var absorbed: Array = _absorb(state, streams.stones)
	var fighters: Array = []
	for unit in state.players:
		var fighter: Dictionary = unit.duplicate(true)
		fighter.gold = 0
		fighter.quality_bonus = 0
		fighter.stone_drops = 0
		fighter.placer_drops = 0
		fighter.placer_elite_drops = 0
		fighter.pot = 0
		fighter.gem_buffs = {}
		fighter.rank_buff = {"carat": 0, "cut": 0}
		fighter.pyrite_delta = 0
		## A vow to travel light: the smallest die sits the fight out, and comes back after it.
		if (_oath_of(unit).get("vows", []) as Array).has("light") and fighter.get("dice", []).size() > 1:
			var smallest: int = 0
			for index in range(fighter.dice.size()):
				if DeepDice.SHAPES.get(str(fighter.dice[index].get("shape", "D6")), 6) < DeepDice.SHAPES.get(str(fighter.dice[smallest].get("shape", "D6")), 6):
					smallest = index
			fighter.set_aside = fighter.dice[smallest].duplicate(true)
			fighter.dice.remove_at(smallest)
		fighters.append(fighter)
	## An endless mine's Wardens are remembered bosses: each comes back with one trait more.
	var remembered: bool = not warden.is_empty() and bool(mine.get("endless", false)) and warden != str(mine.get("unmade", ""))
	var scale: Dictionary = creature_scale(mine, int(state.depth), warden.is_empty() and not elite)
	## The day's cards and the Hazard tier's on creatures: Hard Rock breeds them a quarter
	## tougher and Thick Hides a fifth; Warden's Wrath makes Wardens and bosses half again as
	## tough and Warden's Pride a fifth. Health added like this adds up rather than
	## multiplying. Sharp Claws makes them a quarter fiercer.
	var tougher: float = 0.25 * float(mod_count(state, "HARD_ROCK")) + float(DeepContent.hazard_param("THICK_HIDES", "hp", 0.2)) * float(mod_count(state, "THICK_HIDES"))
	if not warden.is_empty():
		tougher += 0.5 * float(mod_count(state, "WARDENS_WRATH")) + float(DeepContent.hazard_param("WARDENS_PRIDE", "hp", 0.2)) * float(mod_count(state, "WARDENS_PRIDE"))
	if tougher > 0.0:
		scale.hp = float(scale.hp) * (1.0 + tougher)
	if has_mod(state, "SHARP_CLAWS"):
		scale.damage = float(scale.damage) * 1.25
	if brute:
		scale.hp = float(scale.hp) * float(DeepContent.constant("brute_hp", 1.0))
		scale.damage = float(scale.damage) * float(DeepContent.constant("brute_damage", 1.0))
	## A mine's final boss as its place in the run has it (`boss_hp`, `boss_damage` in `run_slots`):
	## each boss was made for one depth of the old chain and now stands wherever its mine is.
	if not warden.is_empty():
		scale.hp = float(scale.hp) * float(mine.get("warden_hp", 1.0))
		scale.damage = float(scale.damage) * float(mine.get("warden_damage", 1.0))
	if not warden.is_empty() and warden == str(mine.get("boss", "")):
		scale.hp = float(scale.hp) * float(mine.get("boss_hp", 1.0))
		scale.damage = float(scale.damage) * float(mine.get("boss_damage", 1.0))
	## The Rift's bosses (a remembered final boss every eighth floor; not the smaller Wardens
	## between them) take its place's boss factors the same way (difficulty pass R6, December
	## 2026): its first one stands about where the third mine's boss did.
	if remembered and not stands_between(mine, int(state.depth)):
		scale.hp = float(scale.hp) * float(mine.get("boss_hp", 1.0))
		scale.damage = float(scale.damage) * float(mine.get("boss_damage", 1.0))
	## Pressure Cooker: creatures toughen faster with every floor down.
	if has_mod(state, "PRESSURE_COOKER"):
		scale.depth_hp = float(DeepContent.hazard_param("PRESSURE_COOKER", "hp_per_depth", 0.07))
		scale.damage_every = int(DeepContent.hazard_param("PRESSURE_COOKER", "damage_every", 3))
	var context: Dictionary = {"depth": int(state.depth), "threat": threat, "scale": scale, "elite": elite, "warden": not warden.is_empty(), "remembered": remembered, "court": court,
		"chip_pct": chip_pct(mine, int(state.depth)),
		## A boss the Rift remembers has three bars, whatever it had upstairs; and whoever
		## the party has watched get back up shows its bars from the start.
		"bars": int(DeepContent.constant("rift_bars", 3)) if remembered else 0, "seen_rise": state.get("seen_rise", [])}
	## The laws of the keystones the party carries bind this fight, both sides (`DeepBattle.law`).
	var laws: Array = party_laws(state)
	if not laws.is_empty():
		context.laws = laws
	## Early Enrage: the creatures enrage sooner and harder.
	if has_mod(state, "EARLY_ENRAGE"):
		var early: int = mod_count(state, "EARLY_ENRAGE")
		context.enrage_turn = maxi(1, int(DeepContent.constant("enrage_turn", 7)) + int(DeepContent.hazard_param("EARLY_ENRAGE", "turn", -1)) * early)
		context.enrage_damage = int(DeepContent.constant("enrage_damage", 2)) + int(DeepContent.hazard_param("EARLY_ENRAGE", "damage", 1)) * early
	## Second Wind: a lapidary who has not yet gone down once goes into every fight ready to
	## get back up.
	for fighter in fighters:
		if int(fighter.get("run_mods", {}).get("second_wind", 0)) > 0:
			fighter.statuses = fighter.get("statuses", {}).duplicate()
			fighter.statuses.lifeline = maxi(int(fighter.statuses.get("lifeline", 0)), int(ceil(float(fighter.max_hp) / 2.0)))
	var battle: Dictionary = DeepBattle.begin(fighters, keys, context, streams.dice, streams.creatures)
	_pets_into_fight(state, battle)
	_dress_the_fight(state, battle, warden.is_empty(), swarm)
	_harden_the_fight(state, battle, elite, streams.creatures)
	## Soft Rock: a staked player's first fights open against creatures already cracked.
	var soft: bool = false
	for unit in state.players:
		if int(unit.get("run_mods", {}).get("soft_rock", 0)) > 0 and not bool(unit.get("downed", false)):
			unit.run_mods.soft_rock = int(unit.run_mods.soft_rock) - 1
			soft = true
	if soft:
		for foe in battle.enemies:
			foe.hp = maxi(1, int(foe.hp) / 2)
	state.chamber.battle = battle
	state.chamber.kind = "warden" if not warden.is_empty() else ("elite" if elite else "fight")
	if brute:
		state.chamber.brute = true
	state.records.fights = int(state.records.fights) + 1
	DeepBestiary.met(state, battle.enemies)
	return _event(state, "battle_begin", {"depth": state.depth, "creatures": keys, "elite": elite, "warden": warden, "soft_rock": soft, "absorbed": absorbed, "brute": brute})

static func _dress_the_fight(state: Dictionary, battle: Dictionary, ordinary: bool, swarm: bool) -> void:
	## What the day's cards do to a fight once it is laid out.
	if state.get("daily", {}).is_empty():
		return
	var foes: Array = battle.get("enemies", [])
	if ordinary and swarm and foes.size() > 1:
		## The extra creature's share comes out of everyone's health.
		var share: float = float(foes.size() - 1) / float(foes.size())
		for foe in foes:
			foe.max_hp = maxi(1, int(round(float(foe.max_hp) * share)))
			foe.hp = mini(int(foe.hp), int(foe.max_hp))
			foe.hp_scale = float(foe.get("hp_scale", 1.0)) * share
	if ordinary and has_mod(state, "LONE_BEASTS") and foes.size() > 1:
		## The strongest stays, with the whole group's health; the rest never arrive.
		var total: int = 0
		var lead: Dictionary = foes[0]
		for foe in foes:
			total += int(foe.max_hp)
			if int(foe.max_hp) > int(lead.max_hp):
				lead = foe
		lead.hp_scale = float(lead.get("hp_scale", 1.0)) * float(total) / float(maxi(1, int(lead.max_hp)))
		lead.max_hp = total
		lead.hp = total
		lead.escorts = []
		battle.enemies = [lead]
	if has_mod(state, "TORPOR"):
		for foe in battle.enemies:
			foe.statuses.stun = maxi(1, int(foe.statuses.get("stun", 0)))
	if has_mod(state, "PLATED"):
		for fighter in battle.players:
			fighter.block = int(fighter.get("block", 0)) + 6

## What a Champion may be, and what the creature is shown as: the named traits the Rift rolls
## (DeepContent.REMEMBERED_TRAITS; owner, November 18, 2026) and three of its own. The
## Champion is called after it ("Molten Slag Hound") and wears its look.
const CHAMPION_TRAITS: Dictionary = {"steadfast": "Steadfast", "sturdy": "Sturdy", "split_on_big_hit": "Splits", "jagged": "Jagged",
	"venomous": "Venomous", "molten": "Molten", "wrathful": "Wrathful", "leeching": "Leeching",
	"spikes": "Spiked", "regenerating": "Regenerating", "warded": "Warded"}

static func _harden_the_fight(state: Dictionary, battle: Dictionary, elite: bool, rng: RandomNumberGenerator) -> void:
	## What the Hazard tier does to a fight once it is laid out.
	if hazard_tier(state) <= 0:
		return
	var foes: Array = battle.get("enemies", [])
	## Warden's Pride: Wardens and bosses come in behind more Ward.
	if has_mod(state, "WARDENS_PRIDE"):
		for foe in foes:
			if bool(foe.get("warden", false)):
				foe.statuses.ward = int(foe.statuses.get("ward", 0)) + int(DeepContent.hazard_param("WARDENS_PRIDE", "ward", 1)) * mod_count(state, "WARDENS_PRIDE")
	## Bigger Teeth: every creature rolls bigger dice, for the whole fight.
	if has_mod(state, "BIGGER_TEETH"):
		for foe in foes:
			foe.dice_upgrade = int(foe.get("dice_upgrade", 0)) + int(DeepContent.hazard_param("BIGGER_TEETH", "sizes", 1)) * mod_count(state, "BIGGER_TEETH")
	## Champions: the strongest creature in an elite fight has a trait of its own.
	if elite and has_mod(state, "CHAMPIONS") and not foes.is_empty():
		var lead: Dictionary = foes[0]
		for foe in foes:
			if int(foe.max_hp) > int(lead.max_hp):
				lead = foe
		var picked: String = str(DeepRng.pick(rng, CHAMPION_TRAITS.keys()))
		if not lead.has("traits"):
			lead.traits = {}
		match picked:
			"spikes":
				var spikes: int = int(DeepContent.hazard_param("CHAMPIONS", "spikes", 3))
				lead.traits.spikes = spikes
				lead.statuses.spikes = maxi(int(lead.statuses.get("spikes", 0)), spikes)
			"regenerating":
				lead.traits.regenerating = maxi(1, int(round(float(lead.max_hp) * float(DeepContent.hazard_param("CHAMPIONS", "regen_pct", 4)) / 100.0)))
			"warded":
				lead.statuses.ward = maxi(int(lead.statuses.get("ward", 0)), int(DeepContent.hazard_param("CHAMPIONS", "ward", 2)))
			_:
				lead.traits[picked] = DeepContent.REMEMBERED_VALUES.get(picked, true)
		lead.champion = str(CHAMPION_TRAITS[picked])
		lead.champion_trait = picked
		lead.name = DeepCreatures.titled(str(lead.get("name", "")), str(CHAMPION_TRAITS[picked]))
		## Its moves as that trait throws them (a Molten one's Burn), written before the first turn.
		DeepCreatures.prepare(lead)
		DeepCreatures.refresh_bonuses(lead, battle)

static func _deep_creature(mine: Dictionary, rng: RandomNumberGenerator) -> String:
	## A creature from the deepest band of a mine, never a Warden and never one that only
	## comes when called.
	var bands: Array = mine.get("bands", [])
	if bands.is_empty():
		return ""
	var band: Dictionary = bands[bands.size() - 1]
	var table: Dictionary = {}
	for key in band.get("creatures", {}):
		var def: Dictionary = DeepContent.creature(str(key))
		if bool(def.get("warden", false)) or bool(def.get("summon_only", false)):
			continue
		table[str(key)] = float(band.creatures[key])
	return DeepRng.weighted_key(rng, table)

static func creature_scale(mine: Dictionary, depth: int, hallway: bool = false) -> Dictionary:
	## How much tougher a mine breeds its creatures than the Quarry does. An endless mine
	## keeps compounding: its growth is per Warden's worth of floors, counted smoothly.
	## A hallway fight (an ordinary one: no elite, Warden or boss) hits harder and falls
	## sooner (`hallway_damage`, `hallway_hp`; W5, November 13, 2026), so it takes 2 to 4
	## turns and costs health instead of dragging on for nothing.
	var hp: float = float(mine.get("hp_mult", 1.0))
	var damage: float = float(mine.get("damage_mult", 1.0))
	if hallway:
		hp *= float(DeepContent.constant("hallway_hp", 1.0))
		damage *= float(DeepContent.constant("hallway_damage", 1.0))
	if bool(mine.get("endless", false)):
		var growth: Dictionary = mine.get("growth", {})
		var spans: float = float(maxi(0, depth - 1)) / float(warden_every(mine))
		hp *= pow(float(growth.get("hp", 1.0)), spans)
		damage *= pow(float(growth.get("damage", 1.0)), spans)
		## The growth itself grows (difficulty pass R7, December 2026): every span a tenth
		## steeper than the one before, so no rail outruns the Rift for ever.
		hp *= pow(float(growth.get("hp_accel", 1.0)), spans * spans / 2.0)
		damage *= pow(float(growth.get("damage_accel", 1.0)), spans * spans / 2.0)
	return {"hp": hp, "damage": damage}

static func chip_pct(mine: Dictionary, depth: int) -> int:
	## The share of every creature blow that gets past a delver's Block here (difficulty pass,
	## December 2026): a place's own `chip_pct` (none upstairs), and in an endless mine
	## `growth.chip` more for every Warden's worth of floors, counted smoothly, up to all of it.
	var chip: float = float(mine.get("chip_pct", 0))
	if bool(mine.get("endless", false)):
		chip += float(mine.get("growth", {}).get("chip", 0)) * float(maxi(0, depth - 1)) / float(warden_every(mine))
	return clampi(int(chip), 0, 100)

static func in_battle(state: Dictionary) -> bool:
	return str(state.get("phase", "")) == "chamber" and state.get("chamber", {}).get("battle", null) is Dictionary and not bool(state.chamber.get("settled", false))

static func battle(state: Dictionary) -> Dictionary:
	return state.chamber.battle if in_battle(state) else {}

static func step(state: Dictionary) -> Dictionary:
	## Advance a resolving fight by one step, and settle the chamber when the fight ends.
	if not in_battle(state):
		return {}
	var streams: Dictionary = streams_of(state)
	var b: Dictionary = state.chamber.battle
	var event: Dictionary = DeepBattle.step(b, streams.dice, streams.creatures)
	state.rng = DeepRng.save(streams)
	if event.is_empty():
		return {}
	_sync_fighters(state)
	var wrapped: Dictionary = _event(state, "battle", {"battle": event})
	if str(event.kind) == "battle_over":
		## A bout in the Sparring Pit pays, takes and settles nothing (DeepSparring.settle).
		if DeepSparring.is_bout(state):
			wrapped.spar = DeepSparring.settle(state, str(b.outcome))
		else:
			wrapped.settle = _settle_fight(state, str(b.outcome))
			## A piece of a Birthstone the fight gave rides on the event itself (`shards`).
			if wrapped.settle.has("shards"):
				wrapped.shards = wrapped.settle.shards.duplicate(true)
	return wrapped

static func _sync_fighters(state: Dictionary) -> void:
	## HP, block and what the fight earned flow back to the run's players as it goes.
	var b: Dictionary = state.chamber.get("battle", {})
	for fighter in b.get("players", []):
		var unit: Dictionary = player(state, str(fighter.id))
		if unit.is_empty():
			continue
		unit.hp = int(fighter.hp)
		unit.max_hp = int(fighter.max_hp)
		unit.dice = fighter.dice.duplicate(true)
		unit.haul = fighter.get("haul", []).duplicate(true)
		unit.downed = bool(fighter.get("downed", false))
		unit.run_counts = fighter.get("run_counts", {}).duplicate()
		unit.stats = DeepBattle.stats_of(fighter).duplicate(true)

static func _settle_fight(state: Dictionary, outcome: String) -> Dictionary:
	var streams: Dictionary = streams_of(state)
	var b: Dictionary = state.chamber.battle
	var kind: String = str(state.chamber.kind)
	state.chamber.settled = true
	var settle: Dictionary = {"outcome": outcome, "kind": kind, "rewards": {}}
	DeepBestiary.settled(state, b.enemies, outcome)
	## Whoever got back up in this fight shows its bars for the rest of the run.
	if not state.get("seen_rise", null) is Array:
		state.seen_rise = []
	for key in b.get("rose", []):
		if not state.seen_rise.has(str(key)):
			state.seen_rise.append(str(key))
	for fighter in b.players:
		var unit: Dictionary = player(state, str(fighter.id))
		## Max HP a Flawless Green Seam raised lasted the fight.
		unit.max_hp = maxi(1, int(fighter.max_hp) - int(fighter.get("fight_max_hp", 0)))
		unit.hp = mini(int(fighter.hp), int(unit.max_hp))
		_carry_enriched(unit, fighter)
		## What the creatures did to the bowl for the fight ends with it.
		unit.dice = DeepBattle.dice_after_fight(fighter)
		if fighter.get("set_aside", {}) is Dictionary and not (fighter.get("set_aside", {}) as Dictionary).is_empty():
			unit.dice.append((fighter.set_aside as Dictionary).duplicate(true))
		var sworn: Dictionary = _oath_after_fight(state, unit, fighter, outcome, int(b.get("turn", 1)))
		if not sworn.is_empty():
			if not settle.has("oath"):
				settle.oath = {}
			settle.oath[str(unit.id)] = sworn
		## How often each gem has fired this run (Hone, Hardening) goes on with the run.
		unit.run_counts = fighter.get("run_counts", {}).duplicate()
		unit.haul = fighter.get("haul", []).duplicate(true)
		unit.downed = bool(fighter.get("downed", false))
		## The turn that put them down, for the death recap on the run's end page (X1).
		if fighter.get("fall", null) is Dictionary:
			unit.fall = fighter.fall.duplicate(true)
		unit.block = 0
		unit.statuses = {}
		## The fight's tally comes back to the run with the fighter (see DeepBattle.fresh_stats).
		unit.stats = DeepBattle.stats_of(fighter).duplicate(true)
		unit.stats.fights = int(unit.stats.get("fights", 0)) + 1
		if kind == "elite":
			unit.stats.elites = int(unit.stats.get("elites", 0)) + 1
		elif kind == "warden":
			unit.stats.wardens = int(unit.stats.get("wardens", 0)) + 1
		unit.sparkle = clampi(int(fighter.get("sparkle", 0)), 0, DeepRules.SPARKLE_MAX_STACKS)
		unit.hand = []
		var spending: int = int(fighter.get("pyrite_delta", 0))
		if outcome == "victory":
			## Everything the Gambler had on the table comes back to him for winning the hand.
			## Lose the fight and it stays on it: staking already took it out of the bank, and
			## nothing here puts it back.
			spending += int(fighter.get("pot", 0))
			## A Gambler's Bust can leave the fight's ore in the red; the pit never charges more than it paid.
			## Lean Seams pays less for every fight and drops fewer stones.
			var lean: int = mod_count(state, "LEAN_SEAMS")
			var base_pay: int = int(DeepContent.constant("ore_per_fight", 20)) + int(DeepContent.hazard_param("LEAN_SEAMS", "pyrite", -5)) * lean + int(state.depth)
			var ore: int = maxi(0, base_pay + int(fighter.get("gold", 0)))
			## The fight's own pay, without the pyrite the player's gems and dice made in it: the
			## spoils' pyrite card is a share of this alone (owner, November 17, 2026).
			base_pay = maxi(0, base_pay)
			if kind == "elite":
				ore *= 2
				base_pay *= 2
			if kind == "warden":
				ore *= 3
				base_pay *= 3
			if has_mod(state, "MIDAS"):
				ore *= 2
				base_pay *= 2
			## What the pit paid, before what the fight itself spent or took (a Wager, a Bust, a
			## Snatch): that is what flies to the purse, which showed the spending leave as it happened.
			var earned: int = ore
			# Prices and refunds stay exact, even in elite/warden encounters.
			ore += spending
			unit.ore = maxi(0, int(unit.ore) + ore)
			## The tally counts the pay (and anything the fight put in) as dug and what it took
			## out as spent, so Pyrite dug never runs below nought.
			unit.stats.ore = int(unit.stats.get("ore", 0)) + earned + maxi(0, spending)
			DeepBattle.tally_add(unit, "spent", maxi(0, -spending))
			var reward: Dictionary = {"ore": ore, "earned": earned, "stones": []}
			## A won fight's stone is no longer dropped into the bag: it is one of the spoils'
			## three cards, read, beside a die's work and more pyrite (`_offer_spoils`). Whether
			## the stone card is there is the old drop's roll (an elite's always is).
			var stone_card: bool = false
			if kind != "warden":
				var drops: Dictionary = DeepContent.constant("stone_drop_pct", {"fight": 55, "elite": 100})
				var chance: float = float(drops.get(kind, 55)) + float(fighter.get("quality_bonus", 0)) / 2.0
				if kind == "fight":
					chance += float(DeepContent.hazard_param("LEAN_SEAMS", "stone_pct", -10)) * float(lean)
				stone_card = DeepRng.chance(streams.stones, chance)
			## A Royal Flush drops a stone of its own, Exquisite or better, warden or not.
			for _drop in range(int(fighter.get("stone_drops", 0))):
				reward.stones.append(_find_stone(state, unit, streams, 8, "birthstone", "EXQUISITE"))
			## A Hoard Mimic's belly: a raw stone for whoever opened it.
			for _drop in range(int(fighter.get("raw_drops", 0))):
				reward.stones.append(_find_stone(state, unit, streams, 2, "mimic"))
			## What a Placer turned up from the creatures that fell: the mine's own luck, or an
			## elite's for a Flawless stone.
			for _drop in range(int(fighter.get("placer_drops", 0))):
				reward.stones.append(_find_stone(state, unit, streams, 0, "placer"))
			for _drop in range(int(fighter.get("placer_elite_drops", 0))):
				reward.stones.append(_find_stone(state, unit, streams, int(DeepContent.constant("elite_stone_luck", 3)), "placer"))
			## The spoils: a pick of three for everyone still standing (the fallen are carried).
			if kind != "warden" and not bool(unit.get("downed", false)):
				reward.spoils = _offer_spoils(state, unit, streams, kind == "elite", stone_card, earned, int(fighter.get("quality_bonus", 0)), reward.stones.size(), base_pay)
			settle.rewards[unit.id] = reward
		else:
			# Unbanked fight earnings are lost; bank-funded spending is still paid.
			unit.ore = maxi(0, int(unit.ore) + mini(0, spending))
			DeepBattle.tally_add(unit, "spent", maxi(0, -spending))
		## Second Wind is spent the first time it gets a lapidary back up.
		if bool(fighter.get("lifeline_used", false)) and int(unit.get("run_mods", {}).get("second_wind", 0)) > 0:
			unit.run_mods.second_wind = 0
		## Plated: every fight ends a little harder on the body.
		if has_mod(state, "PLATED") and outcome != "defeat":
			unit.max_hp = maxi(1, int(unit.max_hp) - 1)
			unit.hp = mini(int(unit.hp), int(unit.max_hp))
	## Cursed Run: every Warden beaten locks a face on one of each lapidary's dice, and a face
	## more for each Cursed Run the run carries (the day's and the Hazard tier's).
	if outcome == "victory" and kind == "warden" and has_mod(state, "CURSED_RUN"):
		settle.cursed = {}
		for unit in living(state):
			var dice: Array = unit.get("dice", [])
			if dice.is_empty():
				continue
			for _curse in range(mod_count(state, "CURSED_RUN")):
				var die: Dictionary = dice[streams.stones.randi_range(0, dice.size() - 1)]
				var open: Array = []
				for index in range(die.get("faces", []).size()):
					if str(die.faces[index].get("kind", "plain")) != "locked":
						open.append(index)
				if not open.is_empty() and DeepDice.etch(die, int(open[streams.stones.randi_range(0, open.size() - 1)]), "locked"):
					settle.cursed[str(unit.id)] = str(die.get("id", ""))
	_pets_out_of_fight(state, b, outcome, settle)
	state.rng = DeepRng.save(streams)
	## A read drop whose skill the player already holds is a twin to settle (see `check_twins`).
	var twins: Array = []
	for unit in state.players:
		var ask: Dictionary = check_twins(state, unit)
		if not ask.is_empty():
			twins.append(ask)
	if not twins.is_empty():
		settle.twins = twins
	if outcome == "defeat":
		_start_salvage(state)
		settle.salvage = state.salvage.duplicate(true)
		return settle
	## A delver's hall's final boss, or an elite won there, may give a piece of their Birthstone.
	var piece: Dictionary = _fight_shard(state, kind)
	if not piece.is_empty():
		settle.shards = [piece]
	if kind == "warden":
		state.records.wardens.append(int(state.depth))
		if run_is_boss(state, int(state.depth)):
			state.records.boss = true
		if is_third_warden(state, int(state.depth)):
			var after_boss: Dictionary = _mine_boss_down(state)
			if not after_boss.is_empty():
				settle.boss_down = after_boss
		state.landing.cleared = true
		state.landing.warden_next = false
		_offer_hoard(state)
		settle.hoard = true
		var fought: String = ""
		for foe in b.get("enemies", []):
			if bool(foe.get("warden", false)) and fought.is_empty():
				fought = str(foe.get("key", ""))
		var cracked: String = _rift_key_offer(state, fought)
		if not cracked.is_empty():
			settle.rift_key = cracked
		return settle
	state.aftermath = settle.rewards.duplicate(true)
	var onward: Dictionary = streams_of(state)
	_offer_tunnels(state, onward)
	state.rng = DeepRng.save(onward)
	return settle

# --- spoils ------------------------------------------------------------------------------------
##
## A won fight (not a Warden's: that has its hoard) pays its pyrite and then lays out the spoils
## for each player still standing (November 2026, review cards R1 and R4): three cards in a row,
## one taken or all skipped. Skipping keeps only the pyrite the fight already paid.
##
##   a stone, read: skill, carat, cut and trigger on the card. It is there when the fight's old
##     stone drop would have been (`stone_drop_pct`), and always after `spoils_pity` fights in a
##     row that gave this player no stone. An elite's is always there, a grade better
##     (`elite_stone_luck`), and of a color the player has set on the rail (review card B1).
##   a die's work, named in full so one click does it: a face of a die comes up or down by
##     `spoils_temper` (its lowest up: temper; its highest up: hone; its lowest down: soften;
##     its highest down: blunt), a die a size bigger or smaller, or a die dipped in a material.
##     With no stone card, a second piece of work of another kind takes its place. Work that
##     takes a die down (November 16, 2026: the spoils only ever raised a face or grew a die)
##     is for the rail that reads low: it is drawn `spoils_low_weight` (3) times as often when
##     a set gem's trigger reads the low end of the hand (`_rail_reads_low`), and still now
##     and then for anyone, so a low build can be begun on it.
##   pyrite: `spoils_pyrite_pct` of the fight's base pay (`ore_per_fight` + depth, by the fight's
##     kind and Midas; never the pyrite the player's gems and dice made in it), on top of it.
##
## The offer is `state.spoils[player id]` = {cards, elite, paid, dropped}. A vote down a tunnel
## with the offer still open skips it, and so does the party moving on (`_drop_spoils`).

const SPOILS_WORK: Array = ["temper", "hone", "soften", "blunt", "upsize", "downsize", "material"]
## How often each piece of work is drawn against the others: raising and growing most, a dip
## less, work that takes a die down least unless the rail reads low.
const SPOILS_WORK_WEIGHT: Dictionary = {"temper": 3.0, "hone": 2.0, "upsize": 3.0, "material": 2.0, "soften": 1.0, "blunt": 1.0, "downsize": 1.0}
const SPOILS_LOW_WORK: Array = ["soften", "blunt", "downsize"]
## A trigger that reads the low end of the hand, by kind, or an `always` read "low".
const LOW_TRIGGER_KINDS: Array = ["at_most", "below", "low_count", "total_pct_at_most", "total_at_most", "crowns_at_most", "all_odd"]

static func _offer_spoils(state: Dictionary, unit: Dictionary, streams: Dictionary, elite: bool, stone_card: bool, paid: int, quality: int, dropped: int, base: int = -1) -> Dictionary:
	var rng: RandomNumberGenerator = streams.stones
	var pity: int = int(DeepContent.constant("spoils_pity", 2))
	var cards: Array = []
	if stone_card or elite or (pity > 0 and int(unit.get("spoils_dry", 0)) >= pity):
		var bonus: int = (int(DeepContent.constant("elite_stone_luck", 3)) if elite else 0) + quality / 10
		var pool: Array = spoils_pool(state, unit) if elite else []
		var stone: Dictionary = _roll_find(state, unit, streams, bonus, "elite" if elite else "fight", "", pool)
		_reveal(stone)
		cards.append({"kind": "stone", "stone": stone})
	var works: Array = SPOILS_WORK.duplicate()
	var low_weight: float = maxf(1.0, float(DeepContent.constant("spoils_low_weight", 3))) if _rail_reads_low(unit) else 1.0
	while cards.size() < 2 and not works.is_empty():
		var work: String = _draw_work(works, rng, low_weight)
		works.erase(work)
		var card: Dictionary = _spoils_work(unit, work, rng)
		if not card.is_empty():
			cards.append(card)
	## A share of the fight's base pay (`base`), never of the pyrite gems and dice made in it.
	var extra: int = int(ceil(float(maxi(0, paid if base < 0 else base)) * float(DeepContent.constant("spoils_pyrite_pct", 150)) / 100.0 / 5.0)) * 5
	## An elite's last card is more health for the rest of the run in place of more pyrite
	## (December 7, 2026): health spent on the harder fight buys health that stays.
	var more: int = elite_max_hp(state) if elite else 0
	if more > 0:
		cards.append({"kind": "max_hp", "max_hp": more})
	else:
		cards.append({"kind": "ore", "ore": maxi(5, extra)})
	var offer: Dictionary = {"cards": cards, "elite": elite, "paid": paid, "dropped": dropped}
	if not state.has("spoils"):
		state.spoils = {}
	state.spoils[str(unit.id)] = offer
	return offer.duplicate(true)

static func elite_max_hp(state: Dictionary) -> int:
	## The max HP an elite's spoils offer where the party stands (`elite_max_hp`, a number for
	## each place in the run: 4, 6, 8, and 10 in the Rift). The last number stands for every
	## place past the list; 0 (or no list) puts the pyrite card back.
	var by_place: Variant = DeepContent.constant("elite_max_hp", [])
	if not by_place is Array:
		return maxi(0, int(by_place)) if (by_place is int or by_place is float) else 0
	if by_place.is_empty():
		return 0
	return maxi(0, int(by_place[clampi(run_slot(state) - 1, 0, by_place.size() - 1)]))

static func spoils_pool(state: Dictionary, unit: Dictionary) -> Array:
	## The skills an elite's stone may be: the mine's, of a color the player has set on the rail
	## (a Birthstone, an opal and a Void gem name no color of their own), or all of them when
	## nothing on the rail says one.
	var colors: Array = []
	for stone in DeepStone.rail_stones(unit):
		if not stone is Dictionary or DeepStone.is_birthstone(stone) or DeepStone.is_opal(stone) or DeepStone.is_geode(stone):
			continue
		var color: String = DeepStone.color(stone)
		if not colors.has(color):
			colors.append(color)
	var all: Array = DeepForge.skill_pool(mine_of(state))
	var pool: Array = all.filter(func(k: String) -> bool:
		var skill: Dictionary = DeepContent.skill(k)
		return colors.has(str(skill.get("color", ""))) and not DeepContent.is_transcendent(k))
	return pool

static func _draw_work(works: Array, rng: RandomNumberGenerator, low_weight: float) -> String:
	## One piece of work drawn from `works` by weight, the low works `low_weight` times theirs.
	var total: float = 0.0
	for work in works:
		total += float(SPOILS_WORK_WEIGHT.get(work, 1.0)) * (low_weight if SPOILS_LOW_WORK.has(work) else 1.0)
	var roll: float = rng.randf() * total
	for work in works:
		roll -= float(SPOILS_WORK_WEIGHT.get(work, 1.0)) * (low_weight if SPOILS_LOW_WORK.has(work) else 1.0)
		if roll < 0.0:
			return str(work)
	return str(works[works.size() - 1])

static func _rail_reads_low(unit: Dictionary) -> bool:
	## True when a gem set on the rail wants the low end of the hand: a trigger of a low kind,
	## or an `always` that reads "low" at the stone's own Cut.
	for stone in DeepStone.rail_stones(unit):
		if not stone is Dictionary or DeepStone.is_geode(stone):
			continue
		var trigger: Dictionary = DeepStone.skill_of(stone).get("trigger", {})
		var kind: String = str(trigger.get("kind", "always"))
		if LOW_TRIGGER_KINDS.has(kind):
			return true
		if kind == "always" and DeepPatterns.read_side(trigger, int(DeepStone.effective(stone, {}).get("cut_step", 0))) == "low":
			return true
	return false

static func _spoils_work(unit: Dictionary, work: String, rng: RandomNumberGenerator) -> Dictionary:
	## One piece of work on one of the player's dice, chosen now so the card can say exactly
	## what it does: {kind: "die", work, die_id, die (as it is), after (as it would be), ...}.
	## {} when no die could take it.
	var dice: Array = unit.get("dice", [])
	var fits: Array = []
	match work:
		"temper", "soften":
			## The die whose lowest face is lowest of all, so the work lands where it shows most.
			## Softening needs a numbered face above 1 to take down.
			var least: int = 1 << 30
			for die in dice:
				if die.get("faces", []).is_empty():
					continue
				if work == "soften" and _lowest_numbered(die) < 0:
					continue
				var low: int = _lowest_face(die) if work == "temper" else _shown_value(die.faces[_lowest_numbered(die)])
				if low < least:
					least = low
					fits = [die]
				elif low == least:
					fits.append(die)
		"hone", "blunt":
			## The die whose highest face is highest of all. Blunting needs it above 1.
			var most: int = -1
			for die in dice:
				if die.get("faces", []).is_empty():
					continue
				var high: int = _shown_value(die.faces[_highest_face(die)])
				if work == "blunt" and high <= 1:
					continue
				if high > most:
					most = high
					fits = [die]
				elif high == most:
					fits.append(die)
		"upsize", "downsize":
			## The smallest die that can grow, or the biggest that can be filed down.
			var way: int = 1 if work == "upsize" else -1
			var best: int = (1 << 30) if work == "upsize" else -1
			for die in dice:
				if not DeepOddities.resize_refusal(die, way).is_empty():
					continue
				var size: int = DeepOddities.SIZES.find(str(die.get("shape", "")))
				if (size < best) if work == "upsize" else (size > best):
					best = size
					fits = [die]
				elif size == best:
					fits.append(die)
		"material":
			fits = dice.filter(func(d: Dictionary) -> bool: return str(d.get("material", "")).is_empty())
	if fits.is_empty():
		return {}
	var die: Dictionary = fits[rng.randi_range(0, fits.size() - 1)]
	var card: Dictionary = {"kind": "die", "work": work, "die_id": str(die.get("id", "")), "die": die.duplicate(true)}
	if work == "material":
		card.material = DeepForge.roll_material(rng)
		if not str(card.material) in DeepDice.MATERIALS:
			return {}
	var after: Dictionary = die.duplicate(true)
	var face: int = _spoils_apply(after, card)
	if face == -2:
		return {}
	card.after = after
	if face >= 0:
		card.face = face
	return card

static func _lowest_face(die: Dictionary) -> int:
	var low: int = 1 << 30
	for f in die.get("faces", []):
		low = mini(low, 0 if str(f.get("kind", "plain")) == "blank" else int(f.get("value", 0)))
	return low

static func _lowest_numbered(die: Dictionary) -> int:
	## The index of the lowest face that has a number above 1 to take down (a blank has none,
	## a 1 is as low as a face goes), or -1.
	var at: int = -1
	var faces: Array = die.get("faces", [])
	for index in range(faces.size()):
		if str(faces[index].get("kind", "plain")) == "blank" or _shown_value(faces[index]) <= 1:
			continue
		if at < 0 or _shown_value(faces[index]) < _shown_value(faces[at]):
			at = index
	return at

static func _highest_face(die: Dictionary) -> int:
	## The index of the highest face (the first of equals).
	var at: int = 0
	var faces: Array = die.get("faces", [])
	for index in range(faces.size()):
		if _shown_value(faces[index]) > _shown_value(faces[at]):
			at = index
	return at

static func _spoils_apply(die: Dictionary, card: Dictionary) -> int:
	## Does a die card's work to `die` in place. Returns the face it worked on (-1 for work on
	## the whole die), or -2 when the die cannot take it.
	var step: int = maxi(1, int(DeepContent.constant("spoils_temper", 2)))
	match str(card.get("work", "")):
		"temper":
			var faces: Array = die.get("faces", [])
			if faces.is_empty():
				return -2
			var low: int = 0
			for index in range(faces.size()):
				if _shown_value(faces[index]) < _shown_value(faces[low]):
					low = index
			var kind_was: String = str(faces[low].get("kind", "plain"))
			faces[low] = DeepDice.face(_shown_value(faces[low]) + step, "plain" if kind_was == "blank" else kind_was)
			return low
		"hone":
			## The highest face comes up further, with no ceiling, as the carver's raise has none.
			var faces: Array = die.get("faces", [])
			if faces.is_empty():
				return -2
			var high: int = _highest_face(die)
			var kind_was: String = str(faces[high].get("kind", "plain"))
			faces[high] = DeepDice.face(_shown_value(faces[high]) + step, "plain" if kind_was == "blank" else kind_was)
			return high
		"soften", "blunt":
			## A numbered face comes down, never below a 1; what is etched on it stays.
			var faces: Array = die.get("faces", [])
			var at: int = _lowest_numbered(die) if str(card.work) == "soften" else (_highest_face(die) if not faces.is_empty() else -1)
			if at < 0 or str(faces[at].get("kind", "plain")) == "blank" or _shown_value(faces[at]) <= 1:
				return -2
			faces[at] = DeepDice.face(maxi(1, _shown_value(faces[at]) - step), str(faces[at].get("kind", "plain")))
			return at
		"upsize":
			return -1 if DeepOddities.resize(die, 1).is_empty() else -2
		"downsize":
			return -1 if DeepOddities.resize(die, -1).is_empty() else -2
		"material":
			die.material = str(card.get("material", ""))
			return -1
	return -2

static func _shown_value(f: Dictionary) -> int:
	return 0 if str(f.get("kind", "plain")) == "blank" else int(f.get("value", 0))

static func spoils_of(state: Dictionary, unit_id: String) -> Dictionary:
	## This player's spoils still to take or skip, or {}.
	var offer: Variant = state.get("spoils", {}).get(unit_id, {})
	return offer if offer is Dictionary else {}

static func _take_spoils(state: Dictionary, unit: Dictionary, pick: int) -> Dictionary:
	## One card taken (`pick` its index), or every card skipped (-1).
	var offer: Dictionary = spoils_of(state, str(unit.id))
	if offer.is_empty():
		return _refuse("there are no spoils to take")
	var cards: Array = offer.get("cards", [])
	if pick >= cards.size():
		return _refuse("no such card")
	var fields: Dictionary = {"unit": unit.id, "pick": pick, "skipped": pick < 0}
	var stone_taken: bool = false
	if pick >= 0:
		var card: Dictionary = cards[pick]
		fields.card = card.duplicate(true)
		match str(card.get("kind", "")):
			"stone":
				var stone: Dictionary = (card.stone as Dictionary).duplicate(true)
				unit.haul.append(stone)
				## The Sparkle the stone was found with is spent now it is taken.
				unit.sparkle = 0
				unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
				state.records.stones_found = int(state.records.stones_found) + 1
				fields.stone = stone.duplicate(true)
				stone_taken = true
			"die":
				var die: Dictionary = DeepOddities.find_die(unit, str(card.get("die_id", "")))
				if die.is_empty():
					return _refuse("that die is no longer yours")
				var face: int = _spoils_apply(die, card)
				if face == -2:
					return _refuse("that die cannot take the work any more")
				fields.die = die.duplicate(true)
				if face >= 0:
					fields.face = face
			"ore":
				var ore: int = int(card.get("ore", 0))
				unit.ore = int(unit.get("ore", 0)) + ore
				unit.stats.ore = int(unit.stats.get("ore", 0)) + ore
				fields.ore = ore
			"max_hp":
				## More health until the run ends, and as much health back with it.
				var more: int = maxi(0, int(card.get("max_hp", 0)))
				unit.max_hp = int(unit.get("max_hp", 0)) + more
				unit.hp = mini(int(unit.get("hp", 0)) + more, int(unit.max_hp))
				fields.max_hp = more
	_close_spoils(state, unit, stone_taken)
	return {"ok": true, "event": _event(state, "spoils_taken", fields)}

static func _close_spoils(state: Dictionary, unit: Dictionary, stone_taken: bool) -> void:
	## The offer goes, and the dry spell is counted: fights in a row that gave this player no
	## stone, by card or by any other drop.
	var offer: Dictionary = spoils_of(state, str(unit.id))
	if stone_taken or int(offer.get("dropped", 0)) > 0:
		unit.spoils_dry = 0
	else:
		unit.spoils_dry = int(unit.get("spoils_dry", 0)) + 1
	state.get("spoils", {}).erase(str(unit.id))

static func _drop_spoils(state: Dictionary) -> void:
	## The party has moved on: whatever spoils were left open are skipped.
	for unit in state.players:
		if not spoils_of(state, str(unit.id)).is_empty():
			_close_spoils(state, unit, false)
	state.spoils = {}

static func loadout_luck(stones: int) -> float:
	## What a loadout does to the luck of every stone the mine gives a player: `loadout_luck_per_stone`
	## (2) for every stone fewer than `loadout_luck_base` (3) on the rail at the shaft head,
	## and as much off for every stone more. Three stones is the mine as it is; an empty
	## rail is +6, six stones is -6. The map shows a gold star per empty socket and a dark
	## one per stone over three.
	var per: float = float(DeepContent.constant("loadout_luck_per_stone", 2))
	var base: int = int(DeepContent.constant("loadout_luck_base", 3))
	return per * float(base - stones)

static func rail_limit(tier: int) -> int:
	## How many of a loadout's stones go down on a Hazard tier: Narrow Shaft lets only the first
	## few through, left to right. -1 when the tier lets them all down.
	if not DeepContent.hazard_keys(tier).has("NARROW_SHAFT"):
		return -1
	return int(DeepContent.hazard_param("NARROW_SHAFT", "stones", 3))

static func left_behind(rail: Array, open: int, limit: int) -> Array:
	## The sockets (of the first `open`) whose stones stay home under that limit: every stone set
	## past the first `limit`, counting left to right. Empty sockets do not count. [] for no limit.
	var out: Array = []
	if limit < 0:
		return out
	var kept: int = 0
	for index in range(mini(open, rail.size())):
		if not rail[index] is Dictionary:
			continue
		if kept < limit:
			kept += 1
		else:
			out.append(index)
	return out

static func _find_stone(state: Dictionary, unit: Dictionary, streams: Dictionary, bonus: int, source: String, min_tier: String = "") -> Dictionary:
	## One raw stone into a player's haul. All stored Sparkle is spent on this find, at
	## SPARKLE_LUCK a point of luck apiece, so a full hundred stacks is worth eight points,
	## and the player's loadout luck (`loadout_luck`) rides on every find.
	## `min_tier` names the lowest grade that will do: the wheel spins again, a dozen times
	## at most, until it lands.
	var stone: Dictionary = _roll_find(state, unit, streams, bonus, source, min_tier)
	unit.sparkle = 0
	unit.haul.append(stone)
	unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
	state.records.stones_found = int(state.records.stones_found) + 1
	return stone

static func _roll_find(state: Dictionary, unit: Dictionary, streams: Dictionary, bonus: int, source: String, min_tier: String = "", pool: Array = []) -> Dictionary:
	## The stone a find would be, with the player's Sparkle and loadout luck behind it, and
	## nothing spent or carried yet: `_find_stone` puts it in the bag, a fight's spoils lay it
	## on a card (`_offer_spoils`). `pool` narrows the skills it may be.
	var extra: float = float(bonus) + float(clampi(int(unit.get("sparkle", 0)), 0, DeepRules.SPARKLE_MAX_STACKS)) * DeepRules.SPARKLE_LUCK + float(unit.get("loadout_luck", 0.0))
	var provenance: Dictionary = {"run": str(state.run_id), "source": source, "finder": str(unit.id), "seat": int(unit.get("seat", 0))}
	var stone: Dictionary = DeepForge.roll_stone(streams.stones, mine_of(state), int(state.depth), extra, provenance, _id(state, "st"), pool)
	if not min_tier.is_empty():
		var wanted: int = DeepStone.TIERS.find(min_tier)
		var tries: int = 0
		while tries < 12 and DeepStone.TIERS.find(str(DeepStone.grade(stone).tier)) < wanted:
			tries += 1
			var again: Dictionary = DeepForge.roll_stone(streams.stones, mine_of(state), int(state.depth), extra + tries * 4, provenance, str(stone.id), pool)
			if int(DeepStone.grade(again).score) >= int(DeepStone.grade(stone).score):
				stone = again
	return stone

# --- veins -------------------------------------------------------------------------------

static func swing_cost(state: Dictionary, unit: Dictionary) -> int:
	## What this player's next blow costs in the room they are standing in. On a day of
	## Brittle Picks every blow costs twice the health.
	return swing_cost_at(state, int(unit.get("strikes", 0)))

static func swing_cost_at(state: Dictionary, swings: int) -> int:
	## What a blow costs in the room the party is in for someone who has already swung `swings`
	## times there: `swing_cost` for the next blow, and a key rock's bill for the ones after.
	var vein: Dictionary = state.get("chamber", {}).get("vein", {})
	## Heavy Rock: half as much again.
	var brittle: float = 2.0 if has_mod(state, "BRITTLE_PICKS") else (1.5 if has_mod(state, "HEAVY_ROCK") else 1.0)
	return int(ceil(float(strike_cost(swings, bool(vein.get("hazard", false)))) * brittle))

static func strike_cost(swings: int, hazard: bool) -> int:
	## What the next swing costs, given how many have already been taken at this outcrop: the
	## first is free and each one after it costs a point more, so the question is never
	## whether to swing but how many more times.
	return maxi(0, swings) * VEIN_HP_BASE + (VUG_HP if hazard else 0)

static func spot_hardness(rng: RandomNumberGenerator, kind: String, glint: String) -> int:
	## How many swings the rock over a find takes before it gives it up.
	var band: Array = VEIN_HARDNESS.get(glint if kind == "stone" else kind, [1, 1])
	return rng.randi_range(int(band[0]), int(band[1]))

static func _dig_vein(state: Dictionary, streams: Dictionary, hazard: bool, motherlode: bool = false) -> void:
	## The six spots of a vein, and in a motherlode a few rich seams besides them: a fine
	## stone in each, barely held, for whoever's pick gets there first.
	var rng: RandomNumberGenerator = streams.tunnels
	var spots: Array = []
	for index in range(VEIN_SPOTS):
		var kind: String = DeepRng.weighted_key(rng, {"stone": 42 if not hazard else 60, "ore": 38, "nothing": 20 if not hazard else 10})
		var glint: String = "dull"
		if kind == "stone":
			glint = "bright" if DeepRng.chance(rng, 35.0) else "glint"
		spots.append({"index": index, "kind": kind, "glint": glint, "taken": "", "result": {},
			"hardness": spot_hardness(rng, kind, glint), "struck": 0})
	var band: Array = DeepContent.constant("motherlode_rich", MOTHERLODE_RICH)
	var rich: int = rng.randi_range(int(band[0]), int(band[1])) if motherlode else 0
	for _seam in range(rich):
		spots.append({"index": spots.size(), "kind": "stone", "glint": "rich", "taken": "", "result": {},
			"hardness": spot_hardness(rng, "stone", "rich"), "struck": 0})
	## The key rock (docs/RUN_SHAPE.md "Keystones and laws"): while this mine's keystone is
	## neither taken nor left, one of a plain vein's six rocks holds it and gives nothing else.
	## The first swing cracks it and shows the keystone; so many more free it (`keystone_swings`).
	if not motherlode and not hazard and keystone_due(state):
		var odds: Dictionary = DeepContent.constant("keystone_swings", KEYSTONE_SWINGS)
		var weights: Dictionary = {}
		for more in odds:
			weights[str(more)] = float(odds[more])
		var after: int = maxi(1, int(DeepRng.weighted_key(rng, weights)))
		var at: int = rng.randi_range(0, VEIN_SPOTS - 1)
		spots[at] = {"index": at, "kind": "keystone", "glint": "key", "taken": "", "result": {}, "hardness": 1 + after, "struck": 0,
			"mine": str(state.get("mine", "")), "cracked": false}
	## The shard rock (docs/SHARDS.md): while anyone in the party lacks the vein's piece of this
	## hall's delver, a plain vein may hold it in one of its other rocks.
	if not motherlode and not hazard:
		_lay_shard_rock(state, spots)
	state.chamber.vein = {"spots": spots, "hazard": hazard, "rich": rich}
	for unit in state.players:
		unit.strikes = 0
		unit.mining = not bool(unit.get("downed", false))

static func _vein_settles(state: Dictionary) -> bool:
	## The outcrop is done with when nobody is still swinging at it, or when there is nothing
	## left in it to swing at.
	## A keystone freed here waits on the party's word first (`_decide_keystone`).
	if not keystone_pending(state).is_empty():
		return false
	var spots: Array = state.chamber.get("vein", {}).get("spots", [])
	var open: bool = false
	for s in spots:
		if str(s.get("taken", "")).is_empty():
			open = true
	if not open:
		return true
	for other in living(state):
		if bool(other.get("mining", false)):
			return false
	return true

static func _settle_vein(state: Dictionary, event: Dictionary) -> Dictionary:
	if not _vein_settles(state):
		return {"ok": true, "event": event}
	_close_chamber(state)
	event.finished = true
	return {"ok": true, "event": event}

static func _close_chamber(state: Dictionary) -> void:
	## The room is done with: the ways on open. Charting draws on the tunnels stream, so the
	## streams it drew from are saved.
	state.chamber.settled = true
	var streams: Dictionary = streams_of(state)
	_offer_tunnels(state, streams)
	state.rng = DeepRng.save(streams)

static func _stop_mining(state: Dictionary, unit: Dictionary) -> Dictionary:
	if str(state.chamber.get("kind", "")) not in ROCK_ROOMS or not state.chamber.has("vein"):
		return _refuse("there is no rock to walk away from")
	if not bool(unit.get("mining", false)):
		return _refuse("you have already put the pick down")
	unit.mining = false
	return _settle_vein(state, _event(state, "vein_done", {"unit": unit.id, "swings": int(unit.get("strikes", 0))}))

static func _strike(state: Dictionary, unit: Dictionary, spot_index: int) -> Dictionary:
	if str(state.chamber.get("kind", "")) not in ROCK_ROOMS or not state.chamber.has("vein"):
		return _refuse("there is no rock to strike here")
	if not bool(unit.get("mining", false)):
		return _refuse("you have put the pick down")
	var spots: Array = state.chamber.vein.spots
	if spot_index < 0 or spot_index >= spots.size():
		return _refuse("no such spot")
	var spot: Dictionary = spots[spot_index]
	if not str(spot.get("taken", "")).is_empty():
		return _refuse("someone already struck there")
	if not keystone_pending(state).is_empty():
		return _refuse("the keystone first: take it or leave it in the rock")
	var hazard: bool = bool(state.chamber.vein.get("hazard", false))
	var cost: int = swing_cost(state, unit)
	## A swing at the key rock is never refused (KR_SWING2): it costs the vein's own climbing
	## price like any other, takes what it can, and leaves whoever swung on 1 health. A swing at
	## a shard rock is the same (docs/SHARDS.md).
	var keyed: bool = str(spot.get("kind", "")) in ["keystone", "shard"]
	if keyed:
		cost = mini(cost, maxi(0, int(unit.hp) - 1))
	elif int(unit.hp) - cost <= 0:
		return _refuse("another swing would finish you")
	var streams: Dictionary = streams_of(state)
	unit.strikes = int(unit.get("strikes", 0)) + 1
	unit.hp = maxi(1, int(unit.hp) - cost)
	spot.struck = int(spot.get("struck", 0)) + 1
	var through: bool = int(spot.struck) >= int(spot.get("hardness", 1))
	var fields: Dictionary = {"unit": unit.id, "spot": spot_index, "struck": int(spot.struck),
		"hardness": int(spot.get("hardness", 1)), "hp_cost": cost, "swings": int(unit.strikes),
		"next_cost": swing_cost(state, unit), "through": through, "result": {}}
	if str(spot.get("kind", "")) == "shard":
		return _strike_shard_rock(state, unit, spot, fields, streams)
	if keyed:
		return _strike_key_rock(state, unit, spot, fields, streams)
	if not through:
		## The pick bites and the rock holds: nothing comes out of it yet.
		state.rng = DeepRng.save(streams)
		return {"ok": true, "event": _event(state, "vein_strike", fields)}
	spot.taken = str(unit.id)
	var result: Dictionary = {"kind": str(spot.kind)}
	match str(spot.kind):
		"stone":
			var luck: int = int(DeepContent.constant("rich_seam_luck", RICH_LUCK)) if str(spot.glint) == "rich" else (3 if str(spot.glint) == "bright" else 0)
			var source: String = "motherlode" if str(state.chamber.get("kind", "")) == "motherlode" else "vein"
			result.stone = _find_stone(state, unit, streams, luck, source)
		"ore":
			var ore: int = 4 + int(state.depth) + streams.tunnels.randi_range(0, 4)
			if has_mod(state, "MIDAS"):
				ore *= 2
			unit.ore = int(unit.ore) + ore
			unit.stats.ore = int(unit.stats.get("ore", 0)) + ore
			result.ore = ore
	spot.result = result
	state.rng = DeepRng.save(streams)
	fields.result = result.duplicate(true)
	return _settle_vein(state, _event(state, "vein_strike", fields))

# --- keystones ---------------------------------------------------------------------------
##
## Three keystones open the Rift (December 8, 2026, docs/RUN_SHAPE.md "Keystones and laws"):
## the Quarry's and those of the two mines chosen at the forks. Each lies in one rock of its
## mine's plain veins. Freed, the party takes it or leaves it in the rock, once. Taken, it is
## everyone's, and its law binds every fight from then on, players and creatures alike
## (`party_laws`, read by `_start_fight`). With all of them the way down from the last boss
## opens; one short, the won run ends in that boss's hall (`fork_offers`).
##
## A run has keystones only if it set out with them (`state.keystones`, see `new_run`).
## `state.keystones` is {mine: {state, by, depth}}: "cracked" (seen in a rock), "freed" (out,
## waiting on the party's word), "taken" or "left"; a mine not in it has its keystone unseen.

## How many more swings a cracked key rock takes, and how likely each is, in 100.
const KEYSTONE_SWINGS: Dictionary = {"3": 45, "4": 35, "5": 15, "6": 5}

static func keystones_on(state: Dictionary) -> bool:
	return state.get("keystones", null) is Dictionary

static func keystone_state(state: Dictionary, mine_key: String) -> String:
	## "" (in the rock, unseen), "cracked", "freed", "taken" or "left"; "" too for a run
	## without keystones.
	if not keystones_on(state):
		return ""
	var held: Variant = state.keystones.get(mine_key, {})
	return str(held.get("state", "")) if held is Dictionary else ""

static func keystone_of(state: Dictionary, mine_key: String) -> Dictionary:
	## A mine's keystone as the run has it: {mine, name, law, state, by, depth}. {} where the
	## run has no keystones or the mine keeps none (the Rift).
	var def: Dictionary = DeepContent.keystone(mine_key)
	if not keystones_on(state) or def.is_empty():
		return {}
	var out: Dictionary = {"mine": mine_key, "name": str(def.get("name", "")), "law": str(def.get("law", "")), "state": "", "by": "", "depth": 0}
	var held: Variant = state.keystones.get(mine_key, {})
	if held is Dictionary:
		out.state = str(held.get("state", ""))
		out.by = str(held.get("by", ""))
		out.depth = int(held.get("depth", 0))
	return out

static func keystone_due(state: Dictionary) -> bool:
	## Whether the mine the party is in still has its keystone in the rock: neither taken nor left.
	var mine_key: String = str(state.get("mine", ""))
	if not keystones_on(state) or DeepContent.keystone(mine_key).is_empty():
		return false
	return not keystone_state(state, mine_key) in ["freed", "taken", "left"]

static func keystone_slots(state: Dictionary) -> Array:
	## The Rift's door as the run has filled it: an entry for every mine above the Rift, in the
	## order the run goes through them. A mine the run has been in is its `keystone_of`; a
	## place whose mine is not chosen yet has an empty `mine`. [] for a run without keystones.
	if not keystones_on(state):
		return []
	var out: Array = []
	for key in visited_mines(state):
		var held: Dictionary = keystone_of(state, str(key))
		if not held.is_empty():
			out.append(held)
	var places: int = run_mines() - int(state.get("slot_from", 0))
	while out.size() < places:
		out.append({"mine": "", "name": "", "law": "", "state": "", "by": "", "depth": 0})
	return out

static func party_keystones(state: Dictionary) -> Array:
	## The mines whose keystones the party carries, in the order the run went through them.
	var out: Array = []
	for held in keystone_slots(state):
		if str(held.get("state", "")) == "taken":
			out.append(str(held.mine))
	return out

static func party_laws(state: Dictionary) -> Array:
	## The laws that bind every fight from here on: one for each keystone carried whose law
	## the pack has written, the Rift's remembered ones included (`carried_keystones`). Each is
	## the party's and the creatures' alike (`DeepBattle.law`).
	var out: Array = []
	for mine_key in carried_keystones(state):
		var law: String = str(DeepContent.keystone(str(mine_key)).get("law", ""))
		if not DeepContent.law(law).is_empty() and not out.has(law):
			out.append(law)
	return out

static func carried_keystones(state: Dictionary) -> Array:
	## Every keystone the party carries: the door's (`party_keystones`), then those the Rift's
	## bosses gave up (K3, December 15, 2026), in the order they were taken.
	var out: Array = party_keystones(state)
	if not keystones_on(state):
		return out
	var extra: Array = []
	for mine_key in state.keystones:
		var held: Variant = state.keystones[mine_key]
		if held is Dictionary and bool(held.get("rift", false)) and str(held.get("state", "")) == "taken" and not out.has(str(mine_key)):
			extra.append([int(held.get("order", 0)), str(mine_key)])
	extra.sort()
	for entry in extra:
		out.append(entry[1])
	return out

# --- the Rift's remembered keystones (K3, December 15, 2026) ------------------------------------
##
## The Rift's bosses are the bosses of the mines the run passed by. When one falls, its mine's
## keystone cracks out of its hide and waits in the hall: the party takes it (one more law),
## swaps it in for one it carries (whose law ends), or leaves it. Carrying more pays nothing
## of itself: a law is its own reason (the owner's option c). The party says as at a key rock.

static func _rift_key_offer(state: Dictionary, warden: String) -> String:
	if not keystones_on(state) or not bool(mine_of(state).get("endless", false)) or warden.is_empty():
		return ""
	for passed in passed_by(state):
		var mine_key: String = str(passed)
		if str(DeepContent.mine(mine_key).get("boss", "")) == warden and not DeepContent.keystone(mine_key).is_empty() and keystone_state(state, mine_key) != "taken":
			state.rift_key = {"mine": mine_key, "warden": warden, "votes": {}}
			return mine_key
	return ""

static func rift_key(state: Dictionary) -> Dictionary:
	var offer: Variant = state.get("rift_key", {})
	return offer if offer is Dictionary else {}

static func _decide_rift_key(state: Dictionary, unit: Dictionary, choice: String, swap: String) -> Dictionary:
	var offer: Dictionary = rift_key(state)
	if offer.is_empty():
		return _refuse("no keystone waits on the party here")
	if not choice in ["take", "swap", "leave"]:
		return _refuse("take it, swap it in, or leave it")
	if choice == "swap" and not carried_keystones(state).has(swap):
		return _refuse("swap it for a keystone the party carries")
	offer.votes[str(unit.id)] = choice if choice != "swap" else "swap:" + swap
	var event: Dictionary = _event(state, "rift_key", {"unit": unit.id, "choice": choice, "swap": swap, "mine": str(offer.mine)})
	var decided: Dictionary = _close_rift_key(state)
	if not decided.is_empty():
		event.decided = decided
	return {"ok": true, "event": event}

static func _close_rift_key(state: Dictionary) -> Dictionary:
	var offer: Dictionary = rift_key(state)
	if offer.is_empty():
		return {}
	var tally: Dictionary = {}
	for other in living(state):
		var said: String = str(offer.votes.get(str(other.id), ""))
		if said.is_empty():
			return {}
		tally[said] = int(tally.get(said, 0)) + 1
	if tally.is_empty():
		tally["take"] = 1
	var most: int = 0
	var best: Array = []
	for said in tally:
		if int(tally[said]) > most:
			most = int(tally[said])
			best = [str(said)]
		elif int(tally[said]) == most:
			best.append(str(said))
	best.sort()
	var won: String = str(best[0])
	if best.size() > 1:
		var coin: Dictionary = streams_of(state)
		won = str(best[coin.tunnels.randi_range(0, best.size() - 1)])
		state.rng = DeepRng.save(coin)
	var mine_key: String = str(offer.mine)
	var order: int = carried_keystones(state).size() + 1
	var out: Dictionary = {"mine": mine_key, "name": str(DeepContent.keystone(mine_key).get("name", "")), "law": str(DeepContent.keystone(mine_key).get("law", "")), "won": won, "votes": offer.votes.duplicate()}
	if won.begins_with("swap:"):
		var gone: String = won.trim_prefix("swap:")
		var was: Dictionary = state.keystones.get(gone, {})
		state.keystones[gone] = {"state": "swapped", "by": str(was.get("by", "")), "depth": int(was.get("depth", 0)), "rift": bool(was.get("rift", false))}
		out.swapped = gone
		won = "take"
	if won == "take":
		state.keystones[mine_key] = {"state": "taken", "by": "", "depth": int(state.depth), "rift": true, "order": order}
	else:
		state.keystones[mine_key] = {"state": "left", "by": "", "depth": int(state.depth), "rift": true}
	out.taken = won == "take"
	state.erase("rift_key")
	return out

static func keystones_missing(state: Dictionary) -> Array:
	## The mines of this run so far whose keystone the party does not carry: what the Rift's
	## door is short of. [] without keystones.
	var out: Array = []
	for held in keystone_slots(state):
		if not str(held.get("mine", "")).is_empty() and str(held.get("state", "")) != "taken":
			out.append(str(held.mine))
	return out

static func rift_open(state: Dictionary) -> bool:
	## Whether nothing stands between this run and the Rift so far: every mine it has been in
	## has given up its keystone. Always, for a run without keystones. Asked at the last boss's
	## hall it is whether the way down is open.
	return keystones_missing(state).is_empty()

static func rift_lost(state: Dictionary) -> bool:
	## Whether the Rift can no longer be opened this run: a keystone was left in its rock, a
	## mine was left behind with its keystone still in it, or this mine's boss is dead over one.
	if not keystones_on(state):
		return false
	var here: String = str(state.get("mine", ""))
	for held in keystone_slots(state):
		var key: String = str(held.get("mine", ""))
		var is_at: String = str(held.get("state", ""))
		if key.is_empty() or is_at == "taken":
			continue
		if is_at == "left" or key != here or bool(state.get("records", {}).get("boss", false)):
			return true
	return false

static func keystone_pending(state: Dictionary) -> Dictionary:
	## The keystone freed in this vein and waiting on the party's word: {mine, spot, by, votes:
	## {player: "take" | "leave"}}. {} for none.
	var vein: Variant = state.get("chamber", {}).get("vein", {})
	var found: Variant = vein.get("keystone", {}) if vein is Dictionary else {}
	return found if found is Dictionary else {}

static func key_rock(state: Dictionary) -> Dictionary:
	## The key rock of the vein the party stands at: {spot, mine, cracked, left, freed}. `left`
	## is the swings it still wants, known once it has cracked (-1 before). {} where the vein
	## has none.
	var vein: Variant = state.get("chamber", {}).get("vein", {})
	for spot in (vein.get("spots", []) if vein is Dictionary else []):
		if str(spot.get("kind", "")) == "keystone":
			var cracked: bool = bool(spot.get("cracked", false))
			return {"spot": int(spot.get("index", 0)), "mine": str(spot.get("mine", "")), "cracked": cracked,
				"left": maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0))) if cracked else -1,
				"freed": not str(spot.get("taken", "")).is_empty()}
	return {}

static func keystone_bill(state: Dictionary, unit_id: String) -> Dictionary:
	## What freeing the cracked key rock costs this player from here, said the moment it cracks:
	## {swings, costs: [each swing's price], total, pays, floor}. `pays` is what it would really
	## take of them and `floor` whether that leaves them on 1 health (a swing at the key rock is
	## never refused). {} until it has cracked, and once it is out.
	return _rock_bill(state, unit_id, key_rock(state))

static func _rock_bill(state: Dictionary, unit_id: String, rock: Dictionary) -> Dictionary:
	## What freeing a cracked rock that never refuses a swing (the key rock, a shard rock) costs
	## this player from here. See `keystone_bill`.
	var unit: Dictionary = player(state, unit_id)
	if rock.is_empty() or unit.is_empty() or not bool(rock.cracked) or bool(rock.freed):
		return {}
	var costs: Array = []
	var total: int = 0
	for ahead in range(int(rock.left)):
		var cost: int = swing_cost_at(state, int(unit.get("strikes", 0)) + ahead)
		costs.append(cost)
		total += cost
	var room: int = maxi(0, int(unit.get("hp", 0)) - 1)
	return {"swings": int(rock.left), "costs": costs, "total": total, "pays": mini(total, room), "floor": total > room}

static func keystone_move(state: Dictionary, unit_id: String, keep: int = 1) -> Dictionary:
	## What a walker of the run (the balance bot, a tool, a test) sends about this vein's keystone
	## before anything else: its word on one that waits ("take"), or the next swing at the key
	## rock, which it knows by looking (a walker reads the state; a player reads the violet glow).
	## `keep` is the least health it wants left once the keystone is out: it only starts, or goes
	## on, while the rest of the bill leaves it that much. {} for nothing to do about one.
	if not keystones_on(state) or str(state.get("phase", "")) != "chamber" or in_battle(state):
		return {}
	var unit: Dictionary = player(state, unit_id)
	if unit.is_empty() or bool(unit.get("downed", false)):
		return {}
	var pending: Dictionary = keystone_pending(state)
	if not pending.is_empty():
		return {} if pending.get("votes", {}).has(unit_id) else {"kind": "keystone", "choice": "take"}
	if not bool(unit.get("mining", false)):
		return {}
	for spot in state.get("chamber", {}).get("vein", {}).get("spots", []):
		if str(spot.get("kind", "")) != "keystone" or not str(spot.get("taken", "")).is_empty():
			continue
		var total: int = 0
		for ahead in range(maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0)))):
			total += swing_cost_at(state, int(unit.get("strikes", 0)) + ahead)
		if int(unit.get("hp", 0)) - total >= maxi(1, keep):
			return {"kind": "strike", "spot": int(spot.get("index", 0))}
	return {}

static func _strike_key_rock(state: Dictionary, unit: Dictionary, spot: Dictionary, fields: Dictionary, streams: Dictionary) -> Dictionary:
	## A swing at the key rock, already paid for. The first cracks it and shows the keystone;
	## the last frees it, and the party is asked whether to take it (`_decide_keystone`).
	var mine_key: String = str(spot.get("mine", state.get("mine", "")))
	var first: bool = not bool(spot.get("cracked", false))
	spot.cracked = true
	var left: int = maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0)))
	state.rng = DeepRng.save(streams)
	if left > 0:
		if keystone_state(state, mine_key).is_empty():
			state.keystones[mine_key] = {"state": "cracked", "by": str(unit.id), "depth": int(state.depth)}
		fields.keystone = {"mine": mine_key, "cracked": first, "left": left}
		return {"ok": true, "event": _event(state, "vein_strike", fields)}
	spot.taken = str(unit.id)
	spot.result = {"kind": "keystone", "mine": mine_key}
	state.keystones[mine_key] = {"state": "freed", "by": str(unit.id), "depth": int(state.depth)}
	state.chamber.vein.keystone = {"mine": mine_key, "spot": int(spot.get("index", 0)), "by": str(unit.id), "votes": {}}
	fields.result = spot.result.duplicate(true)
	fields.keystone = {"mine": mine_key, "freed": true, "left": 0}
	return {"ok": true, "event": _event(state, "vein_strike", fields)}

static func _decide_keystone(state: Dictionary, unit: Dictionary, choice: String) -> Dictionary:
	## The party's word on a freed keystone (KR_KEEP): take it, or leave it in the rock. Asked
	## once, at the rock; everyone still standing says, and may change their word until the
	## last has spoken.
	var pending: Dictionary = keystone_pending(state)
	if pending.is_empty():
		return _refuse("no keystone waits on the party here")
	if not choice in ["take", "leave"]:
		return _refuse("take the keystone or leave it in the rock")
	pending.votes[str(unit.id)] = choice
	var event: Dictionary = _event(state, "keystone", {"unit": unit.id, "choice": choice, "mine": str(pending.mine)})
	var decided: Dictionary = _close_keystone(state)
	if not decided.is_empty():
		event.decided = decided
	return _settle_vein(state, event)

static func _close_keystone(state: Dictionary) -> Dictionary:
	## Once everyone still in the party has said, the keystone goes the way most of them chose;
	## a tie is a coin toss, as at a fork. Returns {mine, name, law, taken, votes, toss}, or {}
	## while someone has yet to say (or nothing waits). Taken, it is the whole party's and its
	## law binds from the next fight; left, this mine shows no more key rocks and the Rift
	## stays shut.
	var pending: Dictionary = keystone_pending(state)
	if pending.is_empty():
		return {}
	var party: Array = living(state)
	var votes: Dictionary = {}
	var takes: int = 0
	var leaves: int = 0
	for other in party:
		var said: String = str(pending.votes.get(str(other.id), ""))
		if said.is_empty():
			return {}
		votes[str(other.id)] = said
	## Nobody left standing to say (whoever freed it has gone, the rest are carried): the words
	## already given decide, and with none given it is taken. It was paid for.
	if party.is_empty():
		for id in pending.votes:
			votes[str(id)] = str(pending.votes[id])
		if votes.is_empty():
			takes = 1
	for id in votes:
		if str(votes[id]) == "take":
			takes += 1
		else:
			leaves += 1
	var take: bool = takes > leaves
	var toss: Dictionary = {}
	if takes == leaves:
		var coin: Dictionary = streams_of(state)
		take = coin.tunnels.randi_range(0, 1) == 0
		state.rng = DeepRng.save(coin)
		toss = {"votes": votes, "won": "take" if take else "leave", "how": "toss", "below": "keystone"}
	elif takes > 0 and leaves > 0:
		toss = {"votes": votes, "won": "take" if take else "leave", "how": "vote", "below": "keystone"}
	var mine_key: String = str(pending.mine)
	state.keystones[mine_key] = {"state": "taken" if take else "left", "by": str(pending.get("by", "")), "depth": int(state.depth)}
	state.chamber.vein.erase("keystone")
	var def: Dictionary = DeepContent.keystone(mine_key)
	var out: Dictionary = {"mine": mine_key, "name": str(def.get("name", "")), "law": str(def.get("law", "")), "taken": take, "votes": votes}
	if not toss.is_empty():
		out.toss = toss
	return out

# --- Birthstone shards (docs/SHARDS.md) ------------------------------------------------------
##
## A sleeping delver's Birthstone is three pieces, all in their own hall (the mine whose
## `lapidary` they are): the hall's final boss gives one the first time it falls, a shard rock
## in one of its plain veins one, and an elite won there one. Each player brings the pieces
## they still lack (`players[i].shards_wanted`, DeepProfile.shards_wanted); a piece is only
## looked for while somebody in the party lacks it, and found, it goes to everyone who does,
## standing or fallen. The day's seam brings nobody's (it gives none) and the Rift is nobody's hall.
##
## Every roll draws on a stream of its own (`state.shard_rng`), made the first time one is
## needed: a run where nobody lacks a piece draws nothing more than it ever did, and one where
## somebody does finds the same rock, fights and dice as without.
##
## A piece found is recorded in `state.shards_found` and rides on the event that found it as
## `event.shards`: [{kind: "shard", character, source, mine, to: [player ids], depth}]. Every
## client gives its own player's to its own profile (DeepProfile.take_shards).

## The pack's `shard_vein_chance`, `shard_elite_chance` and `shard_swings`, if it has none.
const SHARD_VEIN_CHANCE: float = 25.0
const SHARD_ELITE_CHANCE: float = 33.3
const SHARD_SWINGS: Dictionary = {"1": 40, "2": 40, "3": 20}

static func hall_delver(state: Dictionary) -> String:
	## The delver whose hall the party is in, whose pieces lie here: "" in a mine that is
	## nobody's (the Quarry, the Rift) and on the day's seam.
	if not state.get("daily", {}).is_empty():
		return ""
	return str(DeepContent.mine(str(state.get("mine", ""))).get("lapidary", ""))

static func shard_wanted(state: Dictionary, source: String, unit_id: String = "") -> bool:
	## Whether anyone in the party (or the one player named) still lacks this hall's piece from
	## this source (DeepProfile.SHARD_SOURCES).
	var character: String = hall_delver(state)
	if character.is_empty():
		return false
	var mine_key: String = str(state.get("mine", ""))
	for unit in state.get("players", []):
		if not unit_id.is_empty() and str(unit.get("id", "")) != unit_id:
			continue
		var wanted: Variant = unit.get("shards_wanted", {})
		var entry: Variant = wanted.get(mine_key, {}) if wanted is Dictionary else {}
		if entry is Dictionary and str(entry.get("character", "")) == character and entry.get("missing", []) is Array and (entry.missing as Array).has(source):
			return true
	return false

static func shards_found(state: Dictionary) -> Array:
	## Every piece this run has found, in the order found: {kind: "shard", character, source,
	## mine, to, depth}. What each client gives its own player from (DeepProfile.take_shards).
	var found: Variant = state.get("shards_found", [])
	return found if found is Array else []

static func _shard_rng(state: Dictionary) -> RandomNumberGenerator:
	var saved: Variant = state.get("shard_rng", null)
	if saved is Dictionary:
		return DeepRng.restore({"shards": saved}).shards
	return DeepRng.streams(int(state.get("seed", 0)), ["shards"]).shards

static func _keep_shard_rng(state: Dictionary, rng: RandomNumberGenerator) -> void:
	state.shard_rng = DeepRng.save({"shards": rng}).shards

static func _find_shard(state: Dictionary, source: String) -> Dictionary:
	## This hall's piece from this source, found: it goes to every player who lacks it, standing
	## or fallen, and none of them looks for it again this run. Returns the piece as recorded,
	## or {} if nobody lacked it.
	var character: String = hall_delver(state)
	if character.is_empty():
		return {}
	var mine_key: String = str(state.get("mine", ""))
	var to: Array = []
	for unit in state.get("players", []):
		var wanted: Variant = unit.get("shards_wanted", {})
		var entry: Variant = wanted.get(mine_key, {}) if wanted is Dictionary else {}
		if not entry is Dictionary or str(entry.get("character", "")) != character or not entry.get("missing", []) is Array or not (entry.missing as Array).has(source):
			continue
		to.append(str(unit.id))
		var missing: Array = (entry.missing as Array).filter(func(s: Variant) -> bool: return str(s) != source)
		if missing.is_empty():
			wanted.erase(mine_key)
		else:
			entry.missing = missing
	if to.is_empty():
		return {}
	var piece: Dictionary = {"kind": "shard", "character": character, "source": source, "mine": mine_key, "to": to, "depth": int(state.get("depth", 0))}
	if not state.get("shards_found", null) is Array:
		state.shards_found = []
	state.shards_found.append(piece)
	return piece.duplicate(true)

static func _fight_shard(state: Dictionary, kind: String) -> Dictionary:
	## A fight won in a delver's hall: its final boss gives the boss's piece to whoever lacks
	## it, and an elite gives the elite's piece one time in three (`shard_elite_chance`), rolled
	## once for the party and only while somebody lacks it. The found piece, or {}.
	if kind == "warden" and run_is_boss(state, int(state.get("depth", 0))) and not bool(mine_of(state).get("endless", false)):
		return _find_shard(state, "boss")
	if kind != "elite" or not shard_wanted(state, "elite"):
		return {}
	var rng: RandomNumberGenerator = _shard_rng(state)
	var hit: bool = DeepRng.chance(rng, float(DeepContent.constant("shard_elite_chance", SHARD_ELITE_CHANCE)))
	_keep_shard_rng(state, rng)
	return _find_shard(state, "elite") if hit else {}

static func _lay_shard_rock(state: Dictionary, spots: Array) -> void:
	## A plain vein in a delver's hall, while somebody lacks its piece: one time in four
	## (`shard_vein_chance`) one of its rocks is the shard rock, never the key rock. It glows in
	## the stone's color (glint `shard`). The first swing cracks it, and `shard_swings` more free
	## it, each at the striker's own vein price; a swing at it is never refused (`_strike`).
	if not shard_wanted(state, "vein"):
		return
	var rng: RandomNumberGenerator = _shard_rng(state)
	if DeepRng.chance(rng, float(DeepContent.constant("shard_vein_chance", SHARD_VEIN_CHANCE))):
		var odds: Variant = DeepContent.constant("shard_swings", SHARD_SWINGS)
		if not odds is Dictionary or (odds as Dictionary).is_empty():
			odds = SHARD_SWINGS
		var weights: Dictionary = {}
		for more in odds:
			weights[str(more)] = float(odds[more])
		var after: int = maxi(1, int(DeepRng.weighted_key(rng, weights)))
		var free: Array = []
		for spot in spots:
			if int(spot.get("index", 0)) < VEIN_SPOTS and str(spot.get("kind", "")) != "keystone":
				free.append(int(spot.index))
		if not free.is_empty():
			var at: int = int(free[rng.randi_range(0, free.size() - 1)])
			spots[at] = {"index": at, "kind": "shard", "glint": "shard", "taken": "", "result": {}, "hardness": 1 + after, "struck": 0,
				"character": hall_delver(state), "mine": str(state.get("mine", "")), "cracked": false}
	_keep_shard_rng(state, rng)

static func shard_rock(state: Dictionary) -> Dictionary:
	## The shard rock of the vein the party stands at: {spot, character, mine, cracked, left,
	## freed}, `left` the swings it still wants once it has cracked (-1 before). {} where the
	## vein has none.
	var vein: Variant = state.get("chamber", {}).get("vein", {})
	for spot in (vein.get("spots", []) if vein is Dictionary else []):
		if str(spot.get("kind", "")) == "shard":
			var cracked: bool = bool(spot.get("cracked", false))
			return {"spot": int(spot.get("index", 0)), "character": str(spot.get("character", "")), "mine": str(spot.get("mine", "")), "cracked": cracked,
				"left": maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0))) if cracked else -1,
				"freed": not str(spot.get("taken", "")).is_empty()}
	return {}

static func shard_bill(state: Dictionary, unit_id: String) -> Dictionary:
	## What freeing the cracked shard rock costs this player from here, as `keystone_bill` says it.
	return _rock_bill(state, unit_id, shard_rock(state))

static func shard_move(state: Dictionary, unit_id: String, keep: int = 1) -> Dictionary:
	## The next swing at this vein's shard rock for a walker of the run (the balance bot, a tool,
	## a test), while the rest of its bill leaves `keep` health; {} for nothing to do about one.
	if str(state.get("phase", "")) != "chamber" or in_battle(state) or not keystone_pending(state).is_empty():
		return {}
	var unit: Dictionary = player(state, unit_id)
	var rock: Dictionary = shard_rock(state)
	if unit.is_empty() or bool(unit.get("downed", false)) or not bool(unit.get("mining", false)) or rock.is_empty() or bool(rock.freed):
		return {}
	var spot: Dictionary = state.chamber.vein.spots[int(rock.spot)]
	var total: int = 0
	for ahead in range(maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0)))):
		total += swing_cost_at(state, int(unit.get("strikes", 0)) + ahead)
	if int(unit.get("hp", 0)) - total >= maxi(1, keep):
		return {"kind": "strike", "spot": int(rock.spot)}
	return {}

static func _strike_shard_rock(state: Dictionary, unit: Dictionary, spot: Dictionary, fields: Dictionary, streams: Dictionary) -> Dictionary:
	## A swing at the shard rock, already paid for. The first cracks it and shows the piece; the
	## last frees it, and the vein's piece goes to everyone in the party who lacks it.
	var character: String = str(spot.get("character", ""))
	var mine_key: String = str(spot.get("mine", state.get("mine", "")))
	var first: bool = not bool(spot.get("cracked", false))
	spot.cracked = true
	var left: int = maxi(0, int(spot.get("hardness", 1)) - int(spot.get("struck", 0)))
	state.rng = DeepRng.save(streams)
	if left > 0:
		fields.shard = {"character": character, "mine": mine_key, "cracked": first, "left": left}
		return {"ok": true, "event": _event(state, "vein_strike", fields)}
	spot.taken = str(unit.id)
	spot.result = {"kind": "shard", "character": character, "mine": mine_key}
	fields.result = spot.result.duplicate(true)
	var piece: Dictionary = _find_shard(state, "vein")
	fields.shard = {"character": character, "mine": mine_key, "freed": true, "left": 0, "to": piece.get("to", []).duplicate()}
	if not piece.is_empty():
		fields.shards = [piece]
	return _settle_vein(state, _event(state, "vein_strike", fields))

# --- oddities, smithies and carvers -------------------------------------------------------
##
## An oddity is a card drawn at random; a smithy and a carver are rooms that always hold the
## same card. Each player makes one choice from the card, and the tunnels open once all have.

static func oddity_pool(state: Dictionary) -> Array:
	## The cards an oddity can turn out to be: never one that belongs to a room of its own, and
	## on a day of Midas never the Vat.
	var pool: Array = DeepContent.section("oddities").keys().filter(func(k: Variant) -> bool: return str(DeepContent.oddity(str(k)).get("room", "")).is_empty())
	if has_mod(state, "MIDAS"):
		pool = pool.filter(func(k: Variant) -> bool: return not str(k) in DICE_CARDS)
	## The day's seam keeps nothing, so a Geode bought there is never cracked: it only scores
	## its stone's worth, well under the pyrite it costs. The card that sells one stays out of
	## the day's draw rather than promise a workshop it never reaches.
	if not state.get("daily", {}).is_empty():
		pool = pool.filter(func(k: Variant) -> bool: return not DeepContent.oddity(str(k)).get("choices", []).any(
			func(c: Dictionary) -> bool: return str(c.get("action", {}).get("kind", "")) == "geode_buy"))
	## A card that needs a party (the Jeweled Lock) is never drawn for one delver alone.
	if living(state).size() < 2:
		pool = pool.filter(func(k: Variant) -> bool: return not bool(DeepContent.oddity(str(k)).get("party", false)))
	pool.sort()
	return pool

static func room_card(kind: String) -> String:
	## The card a room of this kind always holds, or "" when it holds none of its own.
	var keys: Array = DeepContent.section("oddities").keys()
	keys.sort()
	for key in keys:
		if str(DeepContent.oddity(str(key)).get("room", "")) == kind:
			return str(key)
	return ""

static func bench_lucky(state: Dictionary, kind: String, room: String) -> bool:
	## Whether this smithy, carver or gemcutter is a lucky one: drawn from a stream of its own, named for
	## the run's seed, the mine, the floor and the room, so the same room is always as lucky
	## whoever asks, a reload or a rejoin never draws it again, and no other stream moves.
	var name: String = "bench:%s:%d:%s:%s" % [str(state.get("mine", "")), int(state.get("depth", 0)), kind, room]
	var rng: RandomNumberGenerator = DeepRng.streams(int(state.get("seed", 0)), [name])[name]
	return rng.randf() < float(DeepContent.constant("bench_upgrade_chance", 0.05))

static func bench_upgrade(state: Dictionary, unit_id: String) -> String:
	## Why this player is shown the better work in the room they stand in: "luck" (a lucky
	## bench, the whole party), "voucher" (they spent a Smith's Voucher on this visit), or ""
	## (the plain work, and every room that is not one of `BENCH_ROOMS`).
	var chamber: Dictionary = state.get("chamber", {})
	if not str(chamber.get("kind", "")) in BENCH_ROOMS:
		return ""
	if bool(chamber.get("lucky", false)):
		return "luck"
	if chamber.get("vouchered", []).has(unit_id):
		return "voucher"
	return ""

static func room_choices(state: Dictionary, unit_id: String) -> Array:
	## The choices one player is shown at the card in the room they stand in: the card's own,
	## except that a player shown the better work (`bench_upgrade`: a lucky bench, or a Smith's
	## Voucher spent on this visit) is shown each choice's `improved` version in its place, with
	## the same id and flagged `improved: true`. Its label and text mark the words that show the
	## upgrade with `**` (`DeepContent.plain` takes them out). What `_choose_oddity` looks a
	## choice up in, so the view and the rules always agree. [] when there is no card here.
	var chamber: Dictionary = state.get("chamber", {})
	var key: String = str(chamber.get("oddity", ""))
	if key.is_empty():
		return []
	var better: bool = not bench_upgrade(state, unit_id).is_empty()
	var out: Array = []
	## A run saved in the room of a card that has since left the pack (the Cutter's Wheel and
	## the Annealing Oven, December 7, 2026) finds the room bare: there is only the way on.
	if DeepContent.oddity(key).get("choices", []).is_empty():
		return [{"id": "pass", "label": "Leave it", "text": "Whatever stood here is gone.", "action": {"kind": "none"}}]
	for choice in DeepContent.oddity(key).get("choices", []):
		var shown: Dictionary = choice.duplicate(true)
		## The plain choice is shown without its better version riding on it.
		shown.erase("improved")
		if better and choice.get("improved", null) is Dictionary:
			shown = choice.improved.duplicate(true)
			shown.id = str(choice.get("id", ""))
			shown.improved = true
		out.append(shown)
	return out

static func _choose_oddity(state: Dictionary, unit: Dictionary, choice_id: String, payload: Dictionary) -> Dictionary:
	if not str(state.chamber.get("kind", "")) in ["oddity"] + CARD_ROOMS or str(state.chamber.get("oddity", "")).is_empty():
		return _refuse("there is no oddity here")
	if not str(unit.get("oddity_choice", "")).is_empty():
		return _refuse("you have already chosen")
	var choice: Dictionary = {}
	for candidate in room_choices(state, str(unit.id)):
		if str(candidate.get("id", "")) == choice_id:
			choice = candidate
	if choice.is_empty():
		return _refuse("no such choice")
	## A chisel in hand (review card M3) is put down before anything else is taken up: walking
	## away puts it down with every cut it made, and no other work starts meanwhile.
	var holding: Dictionary = state.chamber.get("tries", {}).get(str(unit.id), {})
	if bool(holding.get("chisel", false)) and not holding.get("cuts", []).is_empty() and choice_id != str(holding.get("choice", choice_id)):
		if str(choice.get("action", {}).get("kind", "none")) != "none":
			return _refuse("put the chisel down first")
		for candidate in room_choices(state, str(unit.id)):
			if str(candidate.get("id", "")) == str(holding.choice):
				choice = candidate
		choice_id = str(holding.choice)
		payload = {"done": true}
	var streams: Dictionary = streams_of(state)
	var work_kind: String = str(choice.get("action", {}).get("kind", "none"))
	if work_kind in DeepOddities.LOCK_KINDS:
		return _pick_lock(state, unit, choice_id, work_kind, streams)
	## The stone handed over, looked at before the card takes it: a vault copy traded, sold or
	## thrown down the well for something is the vault's loss, as at the altar.
	var given: Dictionary = DeepOddities.find_stone(unit, str(payload.get("stone_id", "")))
	var result: Dictionary = DeepOddities.apply(choice.get("action", {"kind": "none"}), unit, payload, streams.oddities,
		{"mine": mine_of(state), "depth": int(state.depth), "run": str(state.run_id), "party": state.players.size(),
		"luck": float(unit.get("loadout_luck", 0.0)),
		"offer": state.chamber.get("offer", {}), "tries": state.chamber.get("tries", {}).get(str(unit.id), {}),
		"well_mult": 1.5 if has_mod(state, "BRIGHT_WELL") else 1.0, "roof": state.chamber.get("roof", {})})
	if not result.ok:
		return _refuse(str(result.error))
	state.rng = DeepRng.save(streams)
	if result.has("tries"):
		if not state.chamber.has("tries"):
			state.chamber.tries = {}
		state.chamber.tries[str(unit.id)] = result.tries
		if bool(result.tries.get("chisel", false)):
			state.chamber.tries[str(unit.id)].choice = choice_id
	if bool(result.get("again", false)):
		## The work is not done and the room is not finished with them: no choice is recorded,
		## so the card comes back up with the same hand on it. A chisel's cut names the die
		## and the face it cut, so the screen can show it.
		## A throw of Fool's Bones or a dig under the Cracked Roof does its work as it goes.
		for made in result.get("made", []):
			unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
			state.records.stones_found = int(state.records.stones_found) + 1
		var again: Dictionary = _event(state, "oddity_result", {"unit": unit.id, "choice": choice_id, "message": str(result.message),
			"made": result.get("made", []).duplicate(true), "lost": result.get("lost", []), "changed": result.get("changed", []).duplicate(true),
			"dice": result.get("dice", []).duplicate(true), "again": true, "tries": result.tries.duplicate(true)})
		for extra in ["faces", "chisel", "bones", "dug", "oath", "hp_lost", "polished", "broke", "max_hp", "ore_won", "ore_lost", "pet", "fed"]:
			if result.has(extra):
				again[extra] = result[extra]
		return {"ok": true, "event": again}
	## The chisel is out of their hand once its work is recorded.
	if result.has("chisel") and state.chamber.get("tries", {}).has(str(unit.id)):
		state.chamber.tries.erase(str(unit.id))
	unit.oddity_choice = choice_id
	for made in result.get("made", []):
		unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
		state.records.stones_found = int(state.records.stones_found) + 1
	state.chamber.results[unit.id] = {"choice": choice_id, "message": str(result.message), "made": result.get("made", []), "lost": result.get("lost", []),
		"changed": result.get("changed", []), "dice": result.get("dice", [])}
	var event: Dictionary = _event(state, "oddity_result", {"unit": unit.id, "choice": choice_id, "message": str(result.message),
		"made": result.get("made", []).duplicate(true), "lost": result.get("lost", []), "changed": result.get("changed", []).duplicate(true),
		"dice": result.get("dice", []).duplicate(true)})
	if bool(choice.get("improved", false)):
		event.improved = true
		event.upgrade = bench_upgrade(state, str(unit.id))
		state.chamber.results[unit.id].improved = true
	for extra in ["verdict", "well", "revealed", "hp_lost", "bought", "broke", "dice_lost", "voided", "tumbled", "faces", "picks", "chisel", "polished", "max_hp",
			"bones", "dug", "fallen", "pet", "pet_gone", "fed", "oath", "borrowed", "map", "ore_won", "ore_lost"]:
		if result.has(extra):
			event[extra] = result[extra]
			state.chamber.results[unit.id][extra] = result[extra]
	if str(choice.get("action", {}).get("kind", "")) in ["trade_up", "wishing_well", "collector_sell", "delver_trade"] and not given.is_empty() and result.get("lost", []).has(str(given.get("id", ""))):
		var spent: String = _spend_lent(state, unit, given)
		if not spent.is_empty():
			event.vault_spent = [spent]
	_after_oddity(state, unit, choice, result, event, streams)
	state.rng = DeepRng.save(streams)
	if _close_oddity(state):
		event.finished = true
	return {"ok": true, "event": event}

static func _close_oddity(state: Dictionary) -> bool:
	## The card is put away once everyone still in the party has made their choice from it.
	for other in living(state):
		if str(other.get("oddity_choice", "")).is_empty():
			return false
	_close_chamber(state)
	return true

# --- the bench -------------------------------------------------------------------------------
##
## Setting stones, reordering dice and handing stones to an ally happen whenever there is no
## fight on: in the tunnels, in a chamber before or after its business, at a landing.

static func bench_open(state: Dictionary) -> bool:
	return not str(state.get("phase", "")) in ["over", "salvage"] and not in_battle(state)

static func socket_refusal(unit: Dictionary, stone: Dictionary, index: int) -> String:
	## Why this stone cannot go in this socket, or "" when it can. The bench asks the same
	## question to light the sockets a dragged stone would fit.
	##
	## Down the mine any stone sits in any socket (October 29, 2026): a socket's colors only
	## say which stones light it and ring Resonance there (`DeepStone.shows`), and only the
	## loadout at home keeps a stone out of a socket that does not show it. A Void gem takes
	## no socket at all: it rides one, any one, beside whatever is set there, and fires right
	## after it; so the only things that can refuse it are its weight and a Knot holding it
	## where it is. A rail holds one stone of each skill, riders included (see `rail_duplicate`).
	var rail: Array = unit.get("rail", [])
	if index < 0 or index >= rail.size():
		return "no such socket"
	if stone.is_empty():
		return "no such stone"
	if not bool(stone.get("appraised", false)):
		return "an unappraised stone cannot be set"
	var riding: bool = DeepStone.is_slotless(stone)
	var character: Dictionary = DeepContent.character(str(unit.get("character", "")))
	var carat_cap: int = int(character.get("carat_max", 0))
	if carat_cap > 0 and int(stone.get("carat", 1)) > carat_cap:
		return "%s takes nothing heavier than %d carats" % [str(character.get("name", "this character")), carat_cap]
	for other in DeepStone.rail_stones(unit):
		if str(other.id) == str(stone.id) and DeepStone.is_locked(other):
			return "a Knot cannot leave its socket"
	var current: Variant = rail[index]
	if not riding and current is Dictionary and str(current.id) != str(stone.id) and DeepStone.is_locked(current):
		return "a Knot cannot leave its socket"
	return rail_duplicate(unit, stone, -1 if riding else index)

static func rail_duplicate(unit: Dictionary, stone: Dictionary, displaced: int = -1) -> String:
	## Why this stone cannot join the rail: another of its skill is already on it, set or
	## riding. Two of one gem on a rail feed each other into numbers nothing can answer, so a
	## rail holds one of each. A stone already on the rail only moves about it and is never
	## refused; nor is one that takes the place of (`displaced`, a socket) the one it matches.
	## A rail set before this rule, or a day's One Trick, keeps what it was given.
	if stone.is_empty():
		return ""
	var skill: String = str(stone.get("skill", ""))
	var on_rail: Array = DeepStone.rail_stones(unit)
	if on_rail.any(func(s: Dictionary) -> bool: return str(s.get("id", "")) == str(stone.get("id", ""))):
		return ""
	var rail: Array = unit.get("rail", [])
	var leaving: String = str(rail[displaced].get("id", "")) if displaced >= 0 and displaced < rail.size() and rail[displaced] is Dictionary else ""
	for other in on_rail:
		if str(other.get("skill", "")) == skill and str(other.get("id", "")) != leaving:
			return "the rail already holds a %s" % str(DeepContent.skill(skill).get("name", skill))
	return ""

static func _rail_event(state: Dictionary, unit: Dictionary) -> Dictionary:
	return {"ok": true, "event": _event(state, "rail_changed", {"unit": unit.id, "rail": unit.rail.duplicate(true), "riders": unit.get("riders", []).duplicate(true)})}

# --- twins: one stone of each skill ----------------------------------------------------------

static func check_twins(state: Dictionary, unit: Dictionary) -> Dictionary:
	## Nobody carries two of one gem (October 29, 2026): a read stone in the bag whose skill
	## the player already holds, on the rail, riding, or earlier in the bag, is a twin, and
	## the later one is the newcomer. The player settles it with the `twin` command before
	## anything else: which of the two stays (`_twin`). One at a time: the next is asked once
	## this one is settled. The rail itself may hold what it was given (a day's One Trick):
	## only the bag is read. Returns the event that asks, or {} when there is nothing to ask or
	## one is already being asked.
	if not unit.get("twin", {}).is_empty():
		return {}
	var held: Dictionary = {}
	for stone in DeepStone.rail_stones(unit):
		if stone is Dictionary and not str(stone.get("skill", "")).is_empty():
			held[str(stone.skill)] = stone
	for stone in unit.get("haul", []):
		if not stone is Dictionary or DeepStone.is_geode(stone) or not bool(stone.get("appraised", false)):
			continue
		var skill: String = str(stone.get("skill", ""))
		if skill.is_empty():
			continue
		if held.has(skill) and str(held[skill].get("id", "")) != str(stone.get("id", "")):
			var other: Dictionary = held[skill]
			unit.twin = {"stone": str(stone.get("id", "")), "other": str(other.get("id", ""))}
			return _event(state, "twin", {"unit": unit.id, "stone": stone.duplicate(true), "other": other.duplicate(true)})
		held[skill] = stone
	return {}

static func twin_sale(state: Dictionary, unit: Dictionary, stone: Dictionary) -> int:
	## What the stone a twin lets go of fetches: at a stall, what the scales pay for it
	## (`sale_price`). Anywhere else it is thrown away, as is one the scales refuse (fragile, or
	## held by a Knot) and a copy of a vault stone (selling one spends the vault's own).
	if stone.is_empty() or not at_stall(state) or DeepStone.is_fragile(stone) or DeepStone.knot_held(unit, stone) or is_lent(state, stone):
		return 0
	return sale_price(state, stone)

static func _twin(state: Dictionary, unit: Dictionary, choice: String) -> Dictionary:
	## Settling a twin: which of the two stays. `swap` keeps the newcomer, put where the held
	## stone was (its socket, its line of riders, or the bag); `toss` keeps the held stone.
	## The one let go is sold at a stall (`twin_sale`) and thrown away anywhere else. A twin is
	## never fused: that is the Crucible room's alone (owner, December 9, 2026: fusing every
	## twin for a fee farmed upgrades onto the gems already held and made a new find worth less).
	var pending: Dictionary = unit.get("twin", {})
	if pending.is_empty():
		return _refuse("you hold no twin to settle")
	var stone: Dictionary = DeepOddities.find_stone(unit, str(pending.get("stone", "")))
	var other: Dictionary = DeepOddities.find_stone(unit, str(pending.get("other", "")))
	if stone.is_empty() or other.is_empty():
		unit.erase("twin")
		return _refuse("that twin is already gone")
	var fields: Dictionary = {"unit": unit.id, "choice": choice, "stone": stone.duplicate(true), "other": other.duplicate(true)}
	if not choice in ["swap", "toss"]:
		return _refuse("keep one of the two: the new one (swap) or yours (toss)")
	if choice == "swap" and DeepStone.knot_held(unit, other):
		return _refuse("a Knot cannot leave its socket")
	var dropped: Dictionary = other if choice == "swap" else stone
	## Priced before it leaves: what the scales pay reads where it stands.
	var paid: int = twin_sale(state, unit, dropped)
	match choice:
		"toss":
			DeepOddities.remove_stone(unit, str(stone.id))
		"swap":
			var socket: int = -1
			for i in range(unit.rail.size()):
				if unit.rail[i] is Dictionary and str(unit.rail[i].get("id", "")) == str(other.id):
					socket = i
			var place: Dictionary = DeepStone.rider_place(unit, str(other.id))
			DeepOddities.remove_stone(unit, str(stone.id))
			DeepOddities.remove_stone(unit, str(other.id))
			DeepStone.normalize_rail(unit)
			if socket >= 0 and not DeepStone.is_slotless(stone):
				unit.rail[socket] = stone
			elif (socket >= 0 or not place.is_empty()) and DeepStone.is_slotless(stone):
				var host: int = socket if socket >= 0 else int(place.get("socket", 0))
				unit.riders[host].append(stone)
			else:
				unit.haul.append(stone)
			fields.socket = socket
	fields.dropped = str(dropped.id)
	if paid > 0:
		unit.ore = int(unit.get("ore", 0)) + paid
		fields.sold = paid
		fields.ore = unit.ore
	unit.erase("twin")
	DeepStone.normalize_rail(unit)
	return {"ok": true, "event": _event(state, "twin_settled", fields)}

static func _socket(state: Dictionary, unit: Dictionary, stone_id: String, index: int, at: int = -1) -> Dictionary:
	## Set a stone in a socket, or, for a Void gem, ride one: into that socket's line of
	## riders at `at`, or at the end of it when `at` is not given.
	var stone: Dictionary = DeepOddities.find_stone(unit, stone_id)
	var refusal: String = socket_refusal(unit, stone, index)
	if not refusal.is_empty():
		return _refuse(refusal)
	## A stone that leaves the bag also leaves the trading table. Clear both acceptances in
	## this successful rail change, so the cancellation reaches every player's mirror.
	if str(trade_offer_of(state, str(unit.id)).get("stone", "")) == stone_id:
		_trade_withdraw(state, unit)
	if DeepStone.is_slotless(stone):
		## Out of the bag, or off whatever it rode before; a move earlier in its own line
		## lands before the gem it was dropped on, not after it.
		var was: Dictionary = DeepStone.rider_place(unit, stone_id)
		var before: int = DeepStone.riders_of(unit, index).size()
		DeepOddities.remove_stone(unit, stone_id)
		DeepStone.normalize_rail(unit)
		var line: Array = unit.riders[index]
		var to: int = line.size() if at < 0 else clampi(at, 0, before)
		if at >= 0 and not was.is_empty() and int(was.socket) == index and int(was.at) < to:
			to -= 1
		line.insert(clampi(to, 0, line.size()), stone)
		return _rail_event(state, unit)
	var current: Variant = unit.rail[index]
	## Take the stone out of wherever it was.
	var from_socket: int = -1
	for i in range(unit.rail.size()):
		if unit.rail[i] is Dictionary and str(unit.rail[i].id) == stone_id:
			from_socket = i
	if from_socket >= 0:
		## Two sockets simply swap: whatever was here goes to where the stone came from.
		unit.rail[from_socket] = current
	else:
		for i in range(unit.haul.size()):
			if str(unit.haul[i].id) == stone_id:
				unit.haul.remove_at(i)
				break
		if current is Dictionary:
			unit.haul.append(current)
	unit.rail[index] = stone
	var done: Dictionary = _rail_event(state, unit)
	## What moved, for the screen to say: the socket that took the stone, the one it came from
	## (-1 for the bag), and whatever it put out of its place (to the bag, or to that socket).
	done.event.placed = {"socket": index, "from": from_socket, "stone": stone.duplicate(true), "out": current.duplicate(true) if current is Dictionary else {}}
	return done

static func _unsocket(state: Dictionary, unit: Dictionary, index: int, stone_id: String = "") -> Dictionary:
	## A stone off the rail and into the bag: the gem in socket `index`, or, by id, any
	## stone on the rail, riding or set.
	if not stone_id.is_empty():
		var place: Dictionary = DeepStone.rider_place(unit, stone_id)
		if not place.is_empty():
			var rider: Dictionary = unit.riders[int(place.socket)][int(place.at)]
			if DeepStone.is_locked(rider):
				return _refuse("a Knot cannot leave its socket")
			unit.riders[int(place.socket)].remove_at(int(place.at))
			unit.haul.append(rider)
			return _rail_event(state, unit)
		index = -1
		for i in range(unit.rail.size()):
			if unit.rail[i] is Dictionary and str(unit.rail[i].id) == stone_id:
				index = i
	if index < 0 or index >= unit.rail.size() or not unit.rail[index] is Dictionary:
		return _refuse("nothing there")
	if DeepStone.is_locked(unit.rail[index]):
		return _refuse("a Knot cannot leave its socket")
	unit.haul.append(unit.rail[index])
	unit.rail[index] = null
	return _rail_event(state, unit)

static func _swap_die(state: Dictionary, unit: Dictionary, index: int, die_id: String) -> Dictionary:
	## Two of the five change places. They are the five a player came down with: dice are
	## worked at a smithy or a carver, never swapped for others.
	if index < 0 or index >= unit.dice.size():
		return _refuse("no such die slot")
	for i in range(unit.dice.size()):
		if str(unit.dice[i].id) == die_id:
			if i == index:
				return _refuse("that die is already there")
			var here: Dictionary = unit.dice[index]
			unit.dice[index] = unit.dice[i]
			unit.dice[i] = here
			return {"ok": true, "event": _event(state, "dice_changed", {"unit": unit.id, "dice": unit.dice.duplicate(true)})}
	return _refuse("only your own five dice change places")

# --- trading ----------------------------------------------------------------------------------
##
## The one way a stone changes hands at a landing, in a party: one lapidary offers a stone from
## their bag (or one set on their rail, which comes off it) to one other, by name (from that
## player's tab), and the other answers with a stone of their own offered back. When both have said yes to the pair, the two stones swap.
## Nothing stands in the room for it, so nobody has to walk anywhere to trade and anyone can
## see who is trading with whom on the tabs. Several pairs can be trading at once. Trading is
## free: it is not the landing's respite. But each lapidary trades once a landing: one swap,
## and they are done until the next one. Until both have accepted either may take their stone
## back, or change it, which takes back both acceptances.

static func can_trade(state: Dictionary) -> bool:
	## Trading happens only where there is someone to trade with, and only at a landing that
	## has its respites: a Warden's hall has none.
	return state.get("players", []).size() > 1 and _has_respites(state)

static func has_traded(state: Dictionary, unit_id: String) -> bool:
	## This lapidary has made their one trade at this landing.
	return not state.get("landing", {}).get("trades", {}).get(unit_id, []).is_empty()

static func trade_table(state: Dictionary) -> Dictionary:
	## Every open offer as {unit: {stone, to}}, and who has said yes to their pair.
	var table: Dictionary = state.get("landing", {}).get("trade", {"offers": {}, "accepted": []})
	return {"offers": _trade_offers(table.get("offers", {})), "accepted": table.get("accepted", []).duplicate()}

static func _trade_offers(raw: Dictionary) -> Dictionary:
	## Offers as {unit: {stone, to}}. A table saved before offers named their partner held a
	## bare stone id for each of two seats, each across from the other.
	var out: Dictionary = {}
	for id in raw:
		var offer: Variant = raw[id]
		if offer is Dictionary:
			out[str(id)] = (offer as Dictionary).duplicate()
			continue
		var across: String = ""
		for other in raw:
			if str(other) != str(id):
				across = str(other)
		out[str(id)] = {"stone": str(offer), "to": across}
	return out

static func trade_offer_of(state: Dictionary, unit_id: String) -> Dictionary:
	## What this player has offered, {stone, to}, or {}.
	return trade_table(state).offers.get(unit_id, {})

static func trade_partner(state: Dictionary, unit_id: String) -> String:
	## Whom this player is trading with: someone they have offered a stone to who has offered
	## one back. "" while either side is still empty.
	var to: String = str(trade_offer_of(state, unit_id).get("to", ""))
	if to.is_empty() or str(trade_offer_of(state, to).get("to", "")) != unit_id:
		return ""
	return to

static func offers_to(state: Dictionary, unit_id: String) -> Array:
	## Who has offered this player a stone, by id.
	var out: Array = []
	var offers: Dictionary = trade_table(state).offers
	for id in offers:
		if str(offers[id].get("to", "")) == unit_id:
			out.append(str(id))
	return out

static func can_trade_with(state: Dictionary, unit_id: String, other_id: String) -> bool:
	## Whether these two could trade here now: both standing, both on the line, neither done.
	if unit_id == other_id or not can_trade(state):
		return false
	var other: Dictionary = player(state, other_id)
	return not other.is_empty() and living(state).has(other) and not has_traded(state, unit_id) and not has_traded(state, other_id)

static func _set_trade(state: Dictionary, offers: Dictionary, accepted: Array) -> void:
	state.landing.trade = {"offers": offers, "accepted": accepted}

static func _trade_offer(state: Dictionary, unit: Dictionary, stone_id: String, to: String = "") -> Dictionary:
	var id: String = str(unit.id)
	if has_traded(state, id):
		return _refuse("you have made your trade at this landing")
	var stone: Dictionary = {}
	for held in unit.get("haul", []):
		if str(held.get("id", "")) == stone_id:
			stone = held
	## A gem set on the rail, or riding a socket, comes off the rail onto the table (November
	## 16, 2026): what its owner could drag to the bag first, done in one.
	var worn: bool = false
	if stone.is_empty():
		for held in DeepStone.rail_stones(unit):
			if held is Dictionary and str(held.get("id", "")) == stone_id:
				stone = held
				worn = true
	if stone.is_empty():
		return _refuse("only a stone of your own can be offered")
	if worn and DeepStone.is_locked(stone):
		return _refuse("a Knot cannot leave its socket")
	if bool(state.get("marks_lent", false)) and is_lent(state, stone):
		## It would go home with neither of them: the vault it came from keeps the stone itself.
		return _refuse("that is a copy of a stone in your vault: only stones found down here change hands")
	if DeepStone.is_geode(stone):
		return _refuse("a Geode cannot change hands until the workshop has cracked it")
	if to.is_empty():
		## Named by nobody: the one who is asking, or the only one there is to ask.
		var asking: Array = offers_to(state, id).filter(func(o: String) -> bool: return can_trade_with(state, id, o))
		var free: Array = living(state).map(func(p: Dictionary) -> String: return str(p.id)).filter(func(o: String) -> bool: return can_trade_with(state, id, o))
		if asking.size() == 1:
			to = str(asking[0])
		elif free.size() == 1:
			to = str(free[0])
		else:
			return _refuse("choose who to trade with")
	if not can_trade_with(state, id, to):
		var other: Dictionary = player(state, to)
		return _refuse(("%s cannot trade with you here" % str(other.get("name", ""))) if not other.is_empty() else "there is nobody of that name to trade with")
	if worn:
		var off: Dictionary = _unsocket(state, unit, -1, stone_id)
		if not bool(off.get("ok", false)):
			return off
	var table: Dictionary = trade_table(state)
	var offers: Dictionary = table.offers
	var was: String = str(offers.get(id, {}).get("to", ""))
	offers[id] = {"stone": stone_id, "to": to}
	## A changed offer takes back the yes of both pairs it touches: the old one and the new one.
	var accepted: Array = table.accepted.filter(func(a: Variant) -> bool: return not str(a) in [id, was, to])
	_set_trade(state, offers, accepted)
	return {"ok": true, "event": _event(state, "trade_offer", {"unit": unit.id, "to": to, "stone": stone.duplicate(true), "unsocketed": worn})}

static func _trade_withdraw(state: Dictionary, unit: Dictionary) -> Dictionary:
	var id: String = str(unit.id)
	var table: Dictionary = trade_table(state)
	var offers: Dictionary = table.offers
	if not offers.has(id):
		return _refuse("you have offered nothing")
	var was: String = str(offers[id].get("to", ""))
	offers.erase(id)
	_set_trade(state, offers, table.accepted.filter(func(a: Variant) -> bool: return not str(a) in [id, was]))
	return {"ok": true, "event": _event(state, "trade_withdraw", {"unit": unit.id, "to": was})}

static func _trade_accept(state: Dictionary, unit: Dictionary) -> Dictionary:
	var id: String = str(unit.id)
	var table: Dictionary = trade_table(state)
	var offers: Dictionary = table.offers
	var partner_id: String = trade_partner(state, id)
	if partner_id.is_empty():
		return _refuse("a trade wants a stone from each of you")
	if has_traded(state, id) or has_traded(state, partner_id):
		return _refuse("one trade each at a landing")
	var partner: Dictionary = player(state, partner_id)
	## Validate before accepting or removing either stone. Refusals send no state patch, so
	## even a stale offer from an older checkpoint must leave the whole run untouched.
	var mine_id: String = str(offers[id].get("stone", ""))
	var theirs_id: String = str(offers[partner_id].get("stone", ""))
	if not unit.get("haul", []).any(func(s: Dictionary) -> bool: return str(s.get("id", "")) == mine_id) \
			or not partner.get("haul", []).any(func(s: Dictionary) -> bool: return str(s.get("id", "")) == theirs_id):
		return _refuse("a stone on offer is no longer in its bag")
	var accepted: Array = table.accepted
	if not accepted.has(id):
		accepted.append(id)
	_set_trade(state, offers, accepted)
	if not accepted.has(partner_id):
		return {"ok": true, "event": _event(state, "trade_accept", {"unit": unit.id, "to": partner_id})}
	## Both have said yes: the stones change hands.
	var mine: Dictionary = _take_from_haul(unit, mine_id)
	var theirs: Dictionary = _take_from_haul(partner, theirs_id)
	unit.haul.append(theirs)
	partner.haul.append(mine)
	## What each of them did here, for the landing to say back to them.
	if not state.landing.has("trades"):
		state.landing.trades = {}
	for pair in [[unit, theirs, mine], [partner, mine, theirs]]:
		var said: Array = state.landing.trades.get(str(pair[0].id), [])
		said.append("You traded %s for %s." % [_said(pair[2]), _said(pair[1])])
		state.landing.trades[str(pair[0].id)] = said
	## Both are done trading here: their offers go, and so does anything still offered to them.
	for done in [unit, partner]:
		if str(done.get("station", "")) == "trade":
			done.station = ""
	var left: Dictionary = {}
	for other in offers:
		if not str(other) in [id, partner_id] and not str(offers[other].get("to", "")) in [id, partner_id]:
			left[str(other)] = offers[other]
	_set_trade(state, left, accepted.filter(func(a: Variant) -> bool: return left.has(str(a))))
	return {"ok": true, "event": _event(state, "traded", {"units": [unit.id, partner.id], "stones": {id: mine.duplicate(true), partner_id: theirs.duplicate(true)}})}

static func _said(stone: Dictionary) -> String:
	return DeepStone.name(stone) if bool(stone.get("appraised", false)) else DeepStone.raw_name(stone)

static func _take_from_haul(unit: Dictionary, stone_id: String) -> Dictionary:
	for i in range(unit.get("haul", []).size()):
		if str(unit.haul[i].get("id", "")) == stone_id:
			var stone: Dictionary = unit.haul[i]
			unit.haul.remove_at(i)
			return stone
	return {}

# --- merchants -------------------------------------------------------------------------------
##
## A merchant is a chamber of its own: a stall of appraised stones, a die of their own size,
## a pair of hands that buys an appraised stone for half its worth, and a lens that appraises
## a raw one for ore, dearer each time the same player asks at the same stall. Nothing is
## shared: every player is shown their own stock, so four people at one stall see four
## different stalls. Each leaves when done; the tunnels open once everyone has.

static func _open_stall(state: Dictionary, streams: Dictionary) -> void:
	var mine: Dictionary = mine_of(state)
	var stock: Dictionary = {}
	for unit in state.players:
		stock[str(unit.id)] = _stall_goods(state, unit, streams, mine)
	state.chamber.stock = stock
	state.chamber.appraisals = {}
	## How often each player has had the counter restocked here (review card S1): each
	## Restock costs more than the last, by a growing step (`restock_cost`).
	state.chamber.restocks = {}
	for unit in state.players:
		unit.ready = false

static func _stall_goods(state: Dictionary, unit: Dictionary, streams: Dictionary, mine: Dictionary) -> Array:
	## One player's goods: three read stones and a die. The merchant knows who is coming
	## (November 5, 2026): nothing a player already holds is laid out for them, and the first
	## stone is for what their Birthstone wants or a color their sockets show (`_stall_pools`).
	## Their loadout luck rides on each, as on every stone the mine gives them. A Restock draws
	## the same way, from the same stream, so it still shops for the player's need.
	## Now and then a stone is a lucky find (review card S1, round 3): rolled with far more
	## luck than this depth gives and a carat or two heavier (`stall_lucky_pct`, `_luck`,
	## `_carats`), marked `lucky` on the goods, and priced on its worth like everything else
	## on the counter. A Void can come out of the rock here as it can anywhere down the mine
	## (the inclusion roll), and is laid out like any other stone.
	var theirs: Array = []
	var pools: Array = _stall_pools(unit, mine, branching(state))
	## Never two of one gem on a counter (owner, November 30, 2026): each stone after the
	## first is drawn from what is not laid out yet, while anything is left.
	var laid: Array = []
	for i in range(MERCHANT_STONES):
		var stone_id: String = _id(state, "st")
		var luck: float = 2.0 + float(unit.get("loadout_luck", 0.0))
		var odds: RandomNumberGenerator = stall_luck_rng(state, stone_id)
		var lucky: bool = DeepRng.chance(odds, float(DeepContent.constant("stall_lucky_pct", 8.0)))
		if lucky:
			luck += float(DeepContent.constant("stall_lucky_luck", 12.0))
		var pool: Array = pools[0] if i == 0 else pools[1]
		var fresh: Array = pool.filter(func(k: Variant) -> bool: return not laid.has(str(k)))
		if not fresh.is_empty():
			pool = fresh
		var stone: Dictionary = DeepForge.roll_stone(streams.stones, mine, int(state.depth), luck,
			{"run": str(state.run_id), "source": "merchant"}, stone_id, pool)
		laid.append(str(stone.get("skill", "")))
		if lucky:
			_lucky_find(stone, odds, mine, int(state.depth), luck)
		_reveal(stone)
		## Market Day: everything at half price.
		var goods: Dictionary = {"id": _id(state, "item"), "kind": "stone", "stone": stone, "price": DeepStone.value(stone) * (1 if has_mod(state, "MARKET_DAY") else 2), "sold": ""}
		if lucky:
			goods.lucky = true
		theirs.append(goods)
	## And one die, in a size they already carry: a die they could not swap in is no offer.
	for _i in range(MERCHANT_DICE):
		var sizes: Array = unit.get("dice", []).map(func(d: Dictionary) -> String: return str(d.get("shape", "")))
		var die: Dictionary = DeepForge.roll_die(streams.stones, mine, int(state.depth), _id(state, "die"), sizes)
		theirs.append({"id": _id(state, "item"), "kind": "die", "die": die, "price": DeepForge.die_price(die) / (2 if has_mod(state, "MARKET_DAY") else 1), "sold": ""})
	return theirs

static func _lucky_find(stone: Dictionary, odds: RandomNumberGenerator, mine: Dictionary, depth: int, luck: float) -> void:
	## What makes a lucky find stand out beside the rest of the counter: luck alone only
	## leans the ladders, so it is also a carat or two heavier (never past the mine's cap
	## here), never cut Poor or Fair, and never the plain middle of the Clarity ladder
	## (Included or Clear): one that came out there is drawn again from its top, Pristine or
	## Flawless, by the same lucky table. A rock that keeps every stone flawed keeps this one so.
	var heavier: int = odds.randi_range(1, maxi(1, int(DeepContent.constant("stall_lucky_carats", 2))))
	stone.carat = clampi(int(stone.carat) + heavier, 1, maxi(int(stone.carat), DeepForge.carat_cap(mine, depth)))
	var q: float = DeepForge.luck(mine, depth, luck)
	if int(stone.get("cut", 0)) < 2:
		var cuts: Array = DeepForge.cut_weights(q)
		for index in range(mini(2, cuts.size())):
			cuts[index] = 0.0
		stone.cut = maxi(2, DeepRng.weighted_index(odds, cuts))
	var clear: int = DeepContent.clear_index()
	var clarity: int = int(stone.get("clarity", clear))
	if clarity >= clear - 1 and clarity <= clear and str(mine.get("clarity_rule", "")) != "flawed":
		var table: Array = DeepForge.clarity_weights(q)
		for index in range(mini(clear + 1, table.size())):
			table[index] = 0.0
		stone.clarity = maxi(clear + 1, DeepRng.weighted_index(odds, table))
		stone.inclusions = []

static func stall_luck_rng(state: Dictionary, stone_id: String) -> RandomNumberGenerator:
	## Whether a stall stone is a lucky find, and how much heavier, is drawn apart from the run's
	## streams, from the run and the stone's own id: the ordinary goods come out of the rock
	## exactly as they always have.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("stall_luck:%s:%s" % [str(state.get("run_id", "")), stone_id])
	return rng

static func restock_cost(state: Dictionary, unit_id: String) -> int:
	## What this player's next Restock costs at this stall: round(15 + 5x + 5x²) for x
	## Restocks already bought here (owner, November 17, 2026, was 15 more each time): 15, 25,
	## 45, 75, 115, ..., with no last one. `restock_base`, `restock_step`, `restock_square`.
	return restock_price_at(int(state.get("chamber", {}).get("restocks", {}).get(unit_id, 0)))

static func restock_price_at(used: int) -> int:
	## The price of a Restock after `used` of them at this stall.
	var x: float = float(maxi(0, used))
	return int(round(float(DeepContent.constant("restock_base", 15)) + float(DeepContent.constant("restock_step", 5)) * x + float(DeepContent.constant("restock_square", 5)) * x * x))

static func polish_refusal(unit: Dictionary, stone: Dictionary) -> String:
	## Why this gem cannot be polished at a rest stop (review card B1), or "": only a gem set
	## in a socket takes the cloth (a Void gem riding one, a loose stone and the Birthstone do
	## not), and not one already as heavy as a stone can be.
	if stone.is_empty():
		return "choose a gem on your rail"
	var set: bool = false
	for held in unit.get("rail", []):
		if held is Dictionary and str(held.get("id", "")) == str(stone.get("id", "")):
			set = true
	if not set:
		return "only a gem set in a socket can be polished"
	if int(stone.get("carat", 1)) >= DeepStone.carat_max():
		return "it is as heavy as a stone can be"
	return ""

static func _restock(state: Dictionary, unit: Dictionary) -> Dictionary:
	## The merchant clears the counter and lays out new goods, for this player only (review
	## card S1). Whatever was bought stays bought; nothing unsold is kept back.
	var cost: int = restock_cost(state, str(unit.id))
	if int(unit.get("ore", 0)) < cost:
		return _refuse("not enough pyrite")
	unit.ore = int(unit.ore) - cost
	DeepBattle.tally_add(unit, "spent", cost)
	if not state.chamber.has("restocks"):
		state.chamber.restocks = {}
	state.chamber.restocks[str(unit.id)] = int(state.chamber.restocks.get(str(unit.id), 0)) + 1
	var streams: Dictionary = streams_of(state)
	var fresh: Array = _stall_goods(state, unit, streams, mine_of(state))
	state.rng = DeepRng.save(streams)
	if not state.chamber.get("stock", {}) is Dictionary:
		## An older save's one shared list becomes everyone's own.
		var shared: Array = state.chamber.get("stock", [])
		state.chamber.stock = {}
		for other in state.players:
			state.chamber.stock[str(other.id)] = shared.duplicate(true)
	state.chamber.stock[str(unit.id)] = fresh
	return {"ok": true, "event": _event(state, "restocked", {"unit": unit.id, "paid": cost, "ore": unit.ore, "stock": fresh.duplicate(true),
		"next": restock_cost(state, str(unit.id))})}

static func _held_skills(unit: Dictionary) -> Array:
	## Every skill a player holds anywhere: set in a socket, riding one, or in the bag, read or
	## still in its rock. A Geode is no stone yet and holds none.
	var out: Array = []
	for stone in DeepStone.rail_stones(unit) + unit.get("haul", []):
		if stone is Dictionary and not DeepStone.is_geode(stone) and not str(stone.get("skill", "")).is_empty() and not out.has(str(stone.skill)):
			out.append(str(stone.skill))
	return out

static func carried_skills(unit: Dictionary) -> Array:
	## Every gem a player knows they carry: set in a socket, riding one, or read in the bag
	## (what `check_twins` would call a twin's match). A raw stone is not counted: nobody knows
	## what is inside it yet. A Geode is no stone yet and holds none.
	var out: Array = []
	for stone in DeepStone.rail_stones(unit):
		if stone is Dictionary and not str(stone.get("skill", "")).is_empty() and not out.has(str(stone.skill)):
			out.append(str(stone.skill))
	for stone in unit.get("haul", []):
		if not stone is Dictionary or DeepStone.is_geode(stone) or not bool(stone.get("appraised", false)):
			continue
		if not str(stone.get("skill", "")).is_empty() and not out.has(str(stone.skill)):
			out.append(str(stone.skill))
	return out

static func without_carried(mine: Dictionary, pool: Array, carried: Array) -> Array:
	## The skills a find is rolled from with every gem the player carries taken out (`pool`
	## empty: whatever the rock holds). The Grubstake's stone and the Warden's and boss's hoards
	## never hand over a gem already on the rail or read in the bag: a twin there was an offer
	## of nothing (owner, December 6, 2026, review card V2). The
	## merchant's counter still shows owned gems. Where every skill the rock would give is
	## carried, the pool comes back as it was and the roll is today's. Only which skill comes
	## out changes, never how many draws the roll takes, so a seed replays the same for the
	## same choices.
	if carried.is_empty():
		return pool
	var base: Array = pool if not pool.is_empty() else DeepForge.skill_pool(mine)
	var open: Array = base.filter(func(k: Variant) -> bool: return not carried.has(str(k)))
	if open.size() == base.size():
		return pool
	## Only skills this roll could really give: an opal weighs nothing in the rock's own table,
	## and a pool left holding nothing but those would hand one out.
	var table: Dictionary = DeepForge.skill_table(mine, base)
	if not open.any(func(k: Variant) -> bool: return float(table.get(str(k), 0.0)) > 0.0):
		return pool
	return open

static func _stall_pools(unit: Dictionary, mine: Dictionary, owned_too: bool = false) -> Array:
	## What a stall rolls for one player: [the first stone's skills, every other stone's]. No
	## stone is laid out of a skill the player holds anywhere (`_held_skills`), nor an opal
	## (nothing sells one); with every skill of the mine held, the rock is drawn as it comes
	## (an empty pool, `DeepForge.roll_stone`). The first stone is narrowed further, to the
	## skills carrying a tag the player's Birthstone wants (`wants` on the character), or
	## with none of those left, to the colors their sockets show (a two-tone socket both of
	## its colors, a Rainbow none in particular); with none of those either, it is drawn as
	## the rest are.
	## Since December 2026 (`owned_too`, a run that branches) the counter draws from the run's
	## whole pool, gems the player holds included: a copy bought is a twin, kept in place of
	## the one held (which then sells on the spot, `twin_sale`) or let go, and the counter no
	## longer shows the one gem missing over and over (owner, November 30, 2026).
	var held: Array = [] if owned_too else _held_skills(unit)
	var pool: Array = DeepForge.skill_pool(mine).filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) != DeepContent.OPAL and not held.has(k))
	if pool.is_empty():
		return [[], []]
	var character: Dictionary = DeepContent.character(str(unit.get("character", "")))
	var wants: Array = character.get("wants", [])
	var first: Array = pool.filter(func(k: String) -> bool: return DeepContent.skill(k).get("tags", []).any(func(tag: Variant) -> bool: return wants.has(str(tag))))
	if first.is_empty():
		var shown: Array = []
		for socket in character.get("sockets", []):
			if DeepContent.is_rainbow(str(socket)):
				continue
			for color in DeepContent.socket_colors(str(socket)):
				if not shown.has(str(color)):
					shown.append(str(color))
		first = pool.filter(func(k: String) -> bool: return shown.has(str(DeepContent.skill(k).get("color", ""))))
	return [first if not first.is_empty() else pool, pool]

static func stall_stock(state: Dictionary, unit_id: String) -> Array:
	## What this player is shown at this stall. Older saves kept one shared list.
	var stock: Variant = state.get("chamber", {}).get("stock", {})
	if stock is Dictionary:
		return stock.get(unit_id, [])
	return stock if stock is Array else []

static func at_stall(state: Dictionary) -> bool:
	return str(state.get("phase", "")) == "chamber" and str(state.get("chamber", {}).get("kind", "")) == "merchant" and not bool(state.chamber.get("settled", false))

static func appraise_cost(state: Dictionary, unit_id: String) -> int:
	## What the lens costs this player at this stall: dearer every time they ask.
	var uses: int = int(state.get("chamber", {}).get("appraisals", {}).get(unit_id, 0))
	return int(DeepContent.constant("appraise_ore_cost", 25)) + uses * int(DeepContent.constant("appraise_cost_step", 50))

static func _reveal(stone: Dictionary) -> void:
	stone.appraised = true
	stone.inclusions_revealed = true

static func _raw_in_haul(unit: Dictionary, stone_id: String) -> Dictionary:
	for stone in unit.get("haul", []):
		if str(stone.get("id", "")) == stone_id:
			return stone if not bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone) else {}
	return {}

static func _appraise(state: Dictionary, unit: Dictionary, stone_id: String) -> Dictionary:
	var stone: Dictionary = DeepOddities.find_stone(unit, stone_id)
	if stone.is_empty():
		return _refuse("no such stone")
	if bool(stone.get("appraised", false)):
		return _refuse("it is already appraised")
	var cost: int = appraise_cost(state, str(unit.id))
	if int(unit.get("ore", 0)) < cost:
		return _refuse("not enough pyrite")
	unit.ore = int(unit.ore) - cost
	DeepBattle.tally_add(unit, "spent", cost)
	state.chamber.appraisals[str(unit.id)] = int(state.chamber.appraisals.get(str(unit.id), 0)) + 1
	_reveal(stone)
	DeepOddities.last_in_bag(unit, stone)
	return {"ok": true, "event": _event(state, "appraised", {"unit": unit.id, "stone": stone.duplicate(true), "method": "ore", "paid": cost,
		"next": appraise_cost(state, str(unit.id))})}

static func _buy(state: Dictionary, unit: Dictionary, item_id: String, payload: Dictionary = {}) -> Dictionary:
	var item: Dictionary = {}
	for candidate in stall_stock(state, str(unit.id)):
		if str(candidate.id) == item_id:
			item = candidate
	if item.is_empty():
		return _refuse("no such item")
	if not str(item.get("sold", "")).is_empty():
		return _refuse("already sold")
	if int(unit.get("ore", 0)) < int(item.price):
		return _refuse("not enough pyrite")
	if str(item.get("kind", "stone")) == "die":
		## A die is swapped, never added: the bowl is always five, and only a die of the same
		## number of faces can take another one place.
		var swap_id: String = str(payload.get("die_id", ""))
		var at: int = -1
		for index in range(unit.get("dice", []).size()):
			if str(unit.dice[index].get("id", "")) == swap_id:
				at = index
		if at < 0:
			return _refuse("choose one of your own dice to trade in")
		if str(unit.dice[at].get("shape", "")) != str(item.die.get("shape", "")):
			return _refuse("a die is only swapped for one of the same size")
		unit.ore = int(unit.ore) - int(item.price)
		DeepBattle.tally_add(unit, "spent", int(item.price))
		item.sold = str(unit.id)
		var bought: Dictionary = item.die.duplicate(true)
		var gone: Dictionary = unit.dice[at]
		unit.dice[at] = bought
		return {"ok": true, "event": _event(state, "bought", {"unit": unit.id, "item": item.duplicate(true), "ore": unit.ore,
			"die": bought.duplicate(true), "traded": gone.duplicate(true), "dice": unit.dice.duplicate(true)})}
	unit.ore = int(unit.ore) - int(item.price)
	DeepBattle.tally_add(unit, "spent", int(item.price))
	item.sold = str(unit.id)
	var stone: Dictionary = item.stone.duplicate(true)
	stone.provenance.finder = str(unit.id)
	unit.haul.append(stone)
	return {"ok": true, "event": _event(state, "bought", {"unit": unit.id, "item": item.duplicate(true), "ore": unit.ore})}

static func sale_price(state: Dictionary, stone: Dictionary) -> int:
	## What the scales here pay for a stone: half its worth once read (DeepStone.sell_value). A
	## stone nobody has read still sells: the buyer pays for its size class and nothing else,
	## which is always the worse end of what it might have been worth. Collector's Day: the
	## stalls pay a stone's full worth.
	var paid: int = DeepStone.sell_value(stone)
	if has_mod(state, "COLLECTORS_DAY"):
		paid = maxi(paid, DeepStone.value(stone))
	return paid

static func _sell(state: Dictionary, unit: Dictionary, stone_id: String) -> Dictionary:
	var stone: Dictionary = DeepOddities.find_stone(unit, stone_id)
	if stone.is_empty():
		return _refuse("no such stone")
	if DeepStone.is_fragile(stone):
		return _refuse("fragile stones cannot be sold")
	if DeepStone.knot_held(unit, stone):
		return _refuse("a Knot cannot leave its socket")
	var paid: int = sale_price(state, stone)
	DeepOddities.remove_stone(unit, stone_id)
	unit.ore = int(unit.ore) + paid
	var fields: Dictionary = {"unit": unit.id, "stone_id": stone_id, "ore": unit.ore, "paid": paid}
	var spent: String = _spend_lent(state, unit, stone)
	if not spent.is_empty():
		fields.vault_spent = [spent]
	return {"ok": true, "event": _event(state, "sold", fields)}

static func _leave_stall(state: Dictionary, unit: Dictionary) -> Dictionary:
	if bool(unit.get("ready", false)):
		return _refuse("you have already left the stall")
	unit.ready = true
	var event: Dictionary = _event(state, "left_stall", {"unit": unit.id})
	if _close_stall(state):
		event.finished = true
	return {"ok": true, "event": event}

static func _close_stall(state: Dictionary) -> bool:
	## The stall packs up once everyone still in the party has walked away from it.
	for other in living(state):
		if not bool(other.get("ready", false)):
			return false
	_close_chamber(state)
	return true

# --- the altar -------------------------------------------------------------------------------
##
## Five sockets on a pentagram, one circle for each player. Five gems from the bag or the rail
## go on it; if the circle knows the set it lights, and pressing it gives the five up for one
## better gem (see DeepAltar). Each player makes one thing here at most, and the room waits
## until everyone has walked on, so the circle's answer is never cut short. A gem the rail
## brought from the vault can be given up too, and then the vault loses it as well: the run
## writes it down (`vault_spent`) and the profile takes it out when the run is over.

static func _spend_lent(state: Dictionary, unit: Dictionary, stone: Dictionary) -> String:
	## A vault copy given up anywhere else for something of worth (the Prospector, a well, a
	## sale) is written down the same way. Returns the skill written down, or "".
	if not bool(state.get("marks_lent", false)) or not is_lent(state, stone):
		return ""
	var skill: String = str(stone.get("skill", ""))
	if not unit.has("vault_spent"):
		unit.vault_spent = []
	if not unit.vault_spent.has(skill):
		unit.vault_spent.append(skill)
	return skill

static func _open_altar(state: Dictionary) -> void:
	state.chamber.altar = {}
	for unit in state.players:
		unit.altar_done = ""

static func at_altar(state: Dictionary) -> bool:
	return str(state.get("phase", "")) == "chamber" and str(state.get("chamber", {}).get("kind", "")) == "altar" and not bool(state.chamber.get("settled", false))

static func _offer_at_altar(state: Dictionary, unit: Dictionary, stone_ids: Variant) -> Dictionary:
	if not str(unit.get("altar_done", "")).is_empty():
		return _refuse("you have already been to the altar")
	if not stone_ids is Array or stone_ids.size() != DeepAltar.SOCKETS:
		return _refuse("the altar takes five gems")
	var stones: Array = []
	var ids: Array = []
	for raw_id in stone_ids:
		var id: String = str(raw_id)
		if ids.has(id):
			return _refuse("one gem cannot fill two sockets")
		ids.append(id)
		var stone: Dictionary = DeepOddities.find_stone(unit, id)
		var refusal: String = DeepAltar.refusal(stone, unit)
		if not refusal.is_empty():
			return _refuse(refusal)
		stones.append(stone)
	var recipe: Dictionary = DeepAltar.recipe_for(stones)
	if recipe.is_empty():
		return _refuse("the circle stays cold")
	var streams: Dictionary = streams_of(state)
	var provenance: Dictionary = {"run": str(state.run_id), "mine": str(state.get("mine", "")), "finder": str(unit.id), "seat": int(unit.get("seat", 0))}
	var made: Dictionary = DeepAltar.make(streams.stones, stones, recipe, mine_of(state), provenance, _id(state, "st"))
	made.provenance.depth = int(state.depth)
	state.rng = DeepRng.save(streams)
	var spent: Array = []
	for stone in stones:
		if is_lent(state, stone):
			spent.append(str(stone.get("skill", "")))
		DeepOddities.remove_stone(unit, str(stone.id))
	DeepStone.normalize_rail(unit)
	if not unit.has("vault_spent"):
		unit.vault_spent = []
	for skill in spent:
		if not unit.vault_spent.has(skill):
			unit.vault_spent.append(skill)
	unit.haul.append(made)
	unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
	state.records.stones_found = int(state.records.stones_found) + 1
	var transcendent: bool = DeepStone.is_transcendent(made)
	if transcendent:
		if not unit.has("transcended"):
			unit.transcended = []
		if not unit.transcended.has(str(made.skill)):
			unit.transcended.append(str(made.skill))
	unit.altar_done = "made"
	state.chamber.altar[str(unit.id)] = {"made": made.duplicate(true), "transcendent": transcendent, "offered": ids.duplicate()}
	return {"ok": true, "event": _event(state, "altar_made", {"unit": unit.id, "made": made.duplicate(true), "offered": ids.duplicate(),
		"transcendent": transcendent, "vault_spent": spent})}

static func _leave_altar(state: Dictionary, unit: Dictionary) -> Dictionary:
	if str(unit.get("altar_done", "")) == "left":
		return _refuse("you have already left the altar")
	unit.altar_done = "left"
	var event: Dictionary = _event(state, "altar_left", {"unit": unit.id})
	if _close_altar(state):
		event.finished = true
	return {"ok": true, "event": event}

static func _close_altar(state: Dictionary) -> bool:
	## The circle goes dark once everyone still in the party has walked on from it.
	for other in living(state):
		if str(other.get("altar_done", "")) != "left":
			return false
	_close_chamber(state)
	return true

static func _carry_enriched(unit: Dictionary, fighter: Dictionary) -> void:
	## What a Flawless Enrich did for good comes home from the fight: its neighbours' carats, and
	## the socket it left empty. A fighter's rail is laid flat and a copy, so it is told here.
	var enriched: Dictionary = fighter.get("enriched", {})
	var shattered: Array = fighter.get("shattered", [])
	if enriched.is_empty() and shattered.is_empty():
		return
	var rail: Array = unit.get("rail", [])
	for index in range(rail.size()):
		if not rail[index] is Dictionary:
			continue
		var id: String = str(rail[index].get("id", ""))
		if enriched.has(id):
			rail[index].carat = int(rail[index].get("carat", 1)) + int(enriched[id])
		if shattered.has(id):
			rail[index] = null
	for line in unit.get("riders", []):
		if not line is Array:
			continue
		for at in range(line.size() - 1, -1, -1):
			var rider: Variant = line[at]
			if not rider is Dictionary:
				continue
			var id: String = str(rider.get("id", ""))
			if enriched.has(id):
				rider.carat = int(rider.get("carat", 1)) + int(enriched[id])
			if shattered.has(id):
				line.remove_at(at)

static func _absorb(state: Dictionary, rng: RandomNumberGenerator) -> Array:
	## Every Black Opal set on a rail takes a gem from its owner's bag as the fight opens: the
	## gem is gone for good and its skill is the Black Opal's until the run ends. A Flawless
	## one gains a carat for it. Only gems already read, and never a Birthstone or a Transcendent.
	var out: Array = []
	for unit in living(state):
		for stone in DeepStone.rail_stones(unit):
			if not stone is Dictionary:
				continue
			var hunger: int = int(DeepStone.skill_of(stone).get("absorbs", 0))
			if hunger <= 0:
				continue
			for _bite in range(hunger):
				var prey: Array = unit.get("haul", []).filter(func(s: Dictionary) -> bool:
					return bool(s.get("appraised", false)) and not DeepStone.is_birthstone(s) and not DeepStone.is_transcendent(s))
				if prey.is_empty():
					break
				var taken: Dictionary = prey[rng.randi_range(0, prey.size() - 1)]
				_take_from_haul(unit, str(taken.id))
				if not stone.has("absorbed"):
					stone.absorbed = []
				stone.absorbed.append(str(taken.skill))
				## A Flawless one is a carat heavier for every gem it takes, for the rest of the run.
				var fed: bool = DeepStone.is_flawless(stone)
				if fed:
					stone.carat = int(stone.get("carat", 1)) + 1
				out.append({"unit": str(unit.id), "stone_id": str(stone.id), "skill": str(taken.skill), "taken": taken.duplicate(true), "fed": fed})
	return out

# --- landings --------------------------------------------------------------------------------
##
## A landing is solid ground and a lift. Each player takes one respite there: rest (a share
## of their health back), appraise (one raw stone from the haul, free), or the well (a stone
## or a measure of pyrite thrown down it, for whatever it cares to send back). Then the party
## votes: up the lift with everything, or on down. A Warden's hall is the one landing with
## none of it: no fire, no bench, no well and no cage was ever sunk there. The hoard is shared out and
## the only way on is down, to the next lift.

static func _arrive_landing(state: Dictionary, streams: Dictionary) -> Dictionary:
	state.phase = "landing"
	state.chamber = {}
	for unit in state.players:
		unit.choice = ""
		unit.via = ""
		unit.respite = ""
		unit.station = ""
		unit.ready = false
		if bool(unit.get("downed", false)):
			unit.downed = false
			unit.hp = maxi(int(unit.hp), int(ceil(float(unit.max_hp) * 0.25)))
	state.landing = {"depth": int(state.depth), "warden_next": run_is_warden(state, int(state.depth)), "cleared": false, "respites": {}}
	_dress_the_landing(state, streams)
	## The stretch below is charted now, so the landing can show the way on.
	_chart(state, streams)
	return _event(state, "landing", {"depth": state.depth, "landing": state.landing.duplicate(true)})

static func _dress_the_landing(state: Dictionary, streams: Dictionary) -> void:
	## What the day's cards do as the party reaches a landing: a toll taken, lungs filled again,
	## and the rail's stones turning into other skills of their colors.
	if state.get("daily", {}).is_empty():
		return
	if has_mod(state, "TOLLS"):
		var tolls: Dictionary = {}
		for unit in state.players:
			var toll: int = int(unit.get("ore", 0)) / 4
			if toll > 0:
				unit.ore = int(unit.ore) - toll
				DeepBattle.tally_add(unit, "spent", toll)
				tolls[str(unit.id)] = toll
		state.landing.tolls = tolls
	if has_mod(state, "GLASS_LUNGS"):
		for unit in living(state):
			unit.hp = int(unit.max_hp)
	if has_mod(state, "RESTLESS_ROCK"):
		var mine: Dictionary = mine_of(state)
		var changed: Dictionary = {}
		for unit in state.players:
			for stone in DeepStone.rail_stones(unit):
				if not stone is Dictionary or DeepStone.is_birthstone(stone) or DeepStone.is_opal(stone):
					continue
				var color: String = DeepStone.color(stone)
				var beside: Array = DeepStone.rail_stones(unit).map(func(s: Variant) -> String: return str(s.get("skill", "")) if s is Dictionary else "")
				var pool: Array = DeepForge.skill_pool(mine).filter(func(k: String) -> bool:
					return str(DeepContent.skill(k).get("color", "")) == color and not beside.has(k) and not DeepContent.is_transcendent(k))
				if pool.is_empty():
					continue
				## What it was as well as what it is now: the landing says each change aloud
				## and flashes the socket, where it used to happen without a word.
				var was: String = str(stone.skill)
				stone.skill = DeepForge.roll_skill(streams.stones, mine, pool)
				changed[str(stone.id)] = {"from": was, "to": str(stone.skill), "unit": str(unit.id)}
		state.landing.restless = changed

static func _has_respites(state: Dictionary) -> bool:
	## A Warden's hall has the hoard and nothing else: nothing to rest at and no cage.
	return not bool(state.get("landing", {}).get("cleared", false))

static func needs_respite(state: Dictionary, unit: Dictionary) -> bool:
	## No Bench forbids resting, but never requires spending a stone or pyrite to leave.
	## A daily rail is fragile, so an empty bag and purse may offer no respite at all.
	## A landing where neither rest nor appraisal would do anything waives it (review card M2,
	## November 2026; the well no longer keeps it owed, November 21, 2026): see `respite_waived`.
	return _has_respites(state) and str(unit.get("respite", "")).is_empty() and not has_mod(state, "NO_BENCH") and not respite_waived(state, unit)

static func respite_waived(state: Dictionary, unit: Dictionary) -> bool:
	## Nothing a respite is needed for: no health to heal and no raw stone in the bag to read.
	## The well is never a reason to keep the cage shut on someone: what it takes (a stone or a
	## coin) is the player's to throw if they like, so a whole player with nothing to read has
	## the respite counted as taken and is not waited on (the owner approved, November 21, 2026;
	## until then a stone the well would take kept it owed, so leaving cost a stone or pyrite).
	## The well stays open to them meanwhile, as on a No Bench day.
	if rest_amount(unit, state) > 0 and not has_mod(state, "NIGHT_TERRORS"):
		return false
	if has_mod(state, "NIGHT_TERRORS") and int(unit.get("hp", 0)) < int(unit.get("max_hp", 0)):
		return false
	for stone in unit.get("haul", []):
		if stone is Dictionary and not bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone):
			return false
	return true

## A landing has two beats. First the camp: everyone takes their respite at the fire, the bench
## or the well, each in their own time, and can trade meanwhile. Then the crossroads, once the
## last of the party is done: one question for the whole party, up in the cage or down by one
## of the mouths. Nobody chooses the way on while someone is still at the fire, so everyone
## is always at the same beat and can see what the rest are doing.

static func camp_done(state: Dictionary, unit: Dictionary) -> bool:
	## Done at the camp: their respite taken, or none owed today.
	return not needs_respite(state, unit)

static func camp_waiting(state: Dictionary) -> Array:
	## Who the party waits on before the crossroads, standing and on the line.
	return living(state).filter(func(p: Dictionary) -> bool: return not camp_done(state, p))

static func at_crossroads(state: Dictionary) -> bool:
	## The party has done with the camp and is choosing the way on.
	return str(state.get("phase", "")) == "landing" and camp_waiting(state).is_empty()

static func lift_asked_by(state: Dictionary) -> String:
	## Who asked the party to ride up, while that is still the question, or "".
	var by: String = str(state.get("landing", {}).get("lift_by", ""))
	if by.is_empty() or str(player(state, by).get("choice", "")) != "lift":
		## Asked by someone who has since changed their mind: whoever still wants the cage.
		for other in living(state):
			if str(other.get("choice", "")) == "lift":
				return str(other.id)
		return ""
	return by

static func rest_amount(unit: Dictionary, state: Dictionary = {}) -> int:
	## What resting gives back: a share of the most health, never past it. Short Rest takes
	## some of the share away and Festering Air cuts what is left, like every other heal.
	var pct: int = int(DeepContent.constant("rest_pct", 35)) + int(DeepContent.hazard_param("SHORT_REST", "rest_pct", -10)) * mod_count(state, "SHORT_REST")
	var share: int = int(ceil(float(unit.get("max_hp", 0)) * float(maxi(0, pct)) / 100.0))
	var cut: int = int(unit.get("run_mods", {}).get("heal_cut", 0))
	if cut > 0:
		share = share * (100 - cut) / 100
	return clampi(int(unit.get("max_hp", 0)) - int(unit.get("hp", 0)), 0, share)

static func can_wish(stone: Dictionary, unit: Dictionary = {}) -> bool:
	## What the landing's well will take: any stone that is yours to give up. A birthstone is
	## not — it came down with you and it goes back up with you — a Knot set in a socket will
	## not leave it (one loose in the bag goes like any stone; `unit` is whose it is), and a fragile stone (a temporary one, a Void, a staked find) was never yours to
	## turn into anything that could come home.
	return not DeepStone.is_birthstone(stone) and not DeepStone.knot_held(unit, stone) and not DeepStone.is_fragile(stone) and not DeepStone.is_geode(stone)

static func _respite(state: Dictionary, unit: Dictionary, choice: String, stone_id: String, ore: int = 0) -> Dictionary:
	if not str(unit.get("respite", "")).is_empty():
		return _refuse("you have taken your respite")
	var fields: Dictionary = {"unit": unit.id, "choice": choice}
	match choice:
		"rest":
			if has_mod(state, "NO_BENCH"):
				return _refuse("you cannot rest at a landing today")
			var gained: int = rest_amount(unit, state)
			if has_mod(state, "NIGHT_TERRORS"):
				## Night Terrors: a full night's sleep, and something left behind in it.
				gained = maxi(0, int(unit.max_hp) - int(unit.hp))
				var lost: int = maxi(1, int(round(float(unit.max_hp) * 0.1)))
				unit.max_hp = maxi(1, int(unit.max_hp) - lost)
				fields.max_hp_lost = lost
			unit.hp = mini(int(unit.hp) + gained, int(unit.max_hp))
			fields.healed = gained
			if not unit.get("pet", {}).is_empty() and int(unit.get("max_hp", 0)) > 0:
				var pet_healed: int = DeepPets.rest_heal(unit.pet, 100.0 * float(maxi(gained, rest_amount(unit, state))) / float(unit.max_hp))
				if pet_healed > 0:
					fields.pet_healed = pet_healed
			if gained > 0:
				_oath_heal(state, unit, fields)
			fields.message = ("You rest by the fire and recover %d health." % gained) if gained > 0 else "You rest by the fire. You were already whole."
		"appraise":
			var stone: Dictionary = _raw_in_haul(unit, stone_id)
			if stone.is_empty():
				return _refuse("choose a raw stone from your haul")
			_reveal(stone)
			DeepOddities.last_in_bag(unit, stone)
			fields.stone = stone.duplicate(true)
			fields.message = "You appraise the stone under the lift's lamp."
		"wish":
			## A well was sunk beside every landing, and it is the same well as the one in the
			## shaft: it weighs what goes down it and answers in kind.
			var streams: Dictionary = streams_of(state)
			var worth: float = 0.0
			var said: String = ""
			var spent: int = 0
			if stone_id.is_empty():
				spent = clampi(ore, WISH_LEAST, WISH_MOST)
				if int(unit.get("ore", 0)) < spent:
					return _refuse("you have not the pyrite to throw in")
				unit.ore = int(unit.ore) - spent
				DeepBattle.tally_add(unit, "spent", spent)
				worth = float(spent)
				said = "%d pyrite goes down into the dark." % spent
			else:
				var stone: Dictionary = DeepOddities.find_stone(unit, stone_id)
				if stone.is_empty() or not can_wish(stone, unit):
					return _refuse("choose a stone you can part with")
				worth = DeepOddities.well_worth(stone, 0.5, 1.5)
				said = "%s goes down into the water." % (DeepStone.name(stone) if bool(stone.get("appraised", false)) else DeepStone.raw_name(stone))
				fields.stone = stone.duplicate(true)
				DeepOddities.remove_stone(unit, stone_id)
				var lent_skill: String = _spend_lent(state, unit, stone)
				if not lent_skill.is_empty():
					fields.vault_spent = [lent_skill]
			if has_mod(state, "BRIGHT_WELL"):
				worth *= 1.5
			var rung: int = DeepOddities.well_rung(streams.oddities, worth, int(unit.get("hp", 0)) < int(unit.get("max_hp", 0)))
			var prize: Dictionary = DeepOddities.well_prize(streams.oddities, rung, unit, mine_of(state), int(state.depth), str(state.run_id))
			state.rng = DeepRng.save(streams)
			for made in prize.get("made", []):
				unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
				state.records.stones_found = int(state.records.stones_found) + 1
			fields.made = prize.get("made", []).duplicate(true)
			fields.well = DeepOddities.well_summary(rung, worth, prize, spent)
			fields.message = "%s %s" % [said, str(prize.get("message", ""))]
		_:
			return _refuse("rest, appraise, or the well")
	## Only a successful respite changes an offer: refusals send no patch to the party.
	## A stone read or spent is no longer the stone the other side said yes to.
	if not stone_id.is_empty() and str(trade_offer_of(state, str(unit.id)).get("stone", "")) == stone_id:
		_trade_withdraw(state, unit)
	unit.respite = choice
	unit.station = ""
	state.landing.respites[str(unit.id)] = fields.duplicate(true)
	return {"ok": true, "event": _event(state, "respite", fields)}

static func lift_cost(state: Dictionary) -> int:
	## What the winch wants to haul the party up from this depth: so much a depth, a share for
	## every living body in the cage. Riding up early is cheap; riding up loaded is not. The
	## rope runs all the way back to the workshop, so a party that has pushed on from one mine
	## into the next pays for every floor of the mines above as well.
	if has_mod(state, "GREASED_WINCH"):
		return 0
	## A run won (the last mine's boss dead): the cage up from its hall is free.
	if run_won(state) and in_boss_hall(state):
		return 0
	var floors: int = int(state.get("depth", 1)) + int(state.get("carried", 0))
	var tight: float = 2.0 if has_mod(state, "TIGHT_WINCH") else 1.0
	return roundi(float(DeepContent.constant("lift_ore_per_depth", 10.5)) * maxi(1, floors) * maxi(1, living(state).size()) * tight)

static func is_conquered(state: Dictionary) -> bool:
	## A mine is yours if its final boss is dead and you got out with the news: this mine's,
	## or one the party came down through on the way.
	if bool(state.get("records", {}).get("boss", false)):
		return true
	for done in state.get("mines_done", []):
		if bool(done.get("boss", false)):
			return true
	return false

static func in_boss_hall(state: Dictionary) -> bool:
	## The final boss is dead and the party stands in its hall: the one hall with a cage in it,
	## and the one with a way on into the next mine.
	var landing: Dictionary = state.get("landing", {})
	return bool(landing.get("cleared", false)) and run_is_boss(state, int(landing.get("depth", -1))) and int(landing.get("depth", -1)) == int(state.get("depth", 0))

static func next_mine(state: Dictionary) -> String:
	## The mine below this one's bottom: the first on offer at the fork (`fork_offers`), "" for
	## none. Which of them the party goes into is its choice at the boss's hall.
	var offers: Array = fork_offers(state)
	return str(offers[0]) if not offers.is_empty() else ""

static func _party_ore(state: Dictionary) -> int:
	var total: int = 0
	for unit in living(state):
		total += int(unit.get("ore", 0))
	return total

static func _pay_for_lift(state: Dictionary) -> Dictionary:
	## An even share each, and whatever a light pocket cannot cover comes off whoever still has
	## it. The cage only has to be paid for once, not evenly.
	var riders: Array = living(state)
	var owed: int = lift_cost(state)
	var paid: Dictionary = {}
	var share: int = owed / maxi(1, riders.size())
	for unit in riders:
		var take: int = mini(int(unit.get("ore", 0)), mini(share, owed))
		unit.ore = int(unit.ore) - take
		DeepBattle.tally_add(unit, "spent", take)
		paid[str(unit.id)] = take
		owed -= take
	for unit in riders:
		if owed <= 0:
			break
		var take: int = mini(int(unit.get("ore", 0)), owed)
		unit.ore = int(unit.ore) - take
		DeepBattle.tally_add(unit, "spent", take)
		paid[str(unit.id)] = int(paid.get(str(unit.id), 0)) + take
		owed -= take
	return paid

static func _choose_at_landing(state: Dictionary, unit: Dictionary, choice: String, via: String = "") -> Dictionary:
	## The crossroads, the landing's second beat: up in the cage or down a mouth, asked of the
	## whole party once everyone has taken their respite. Riding up is asked of the party by
	## whoever chooses it first, and everyone answers it: the cage, or a way down. A Warden's
	## hall has no cage in it at all: whatever came out of the hoard has to be carried down to
	## the next landing before it can be ridden home.
	if not choice in ["lift", "descend"]:
		return _refuse("lift or descend")
	var landing: Dictionary = state.get("landing", {})
	var boss_hall: bool = in_boss_hall(state)
	var hall: bool = bool(landing.get("cleared", false)) and not boss_hall
	if choice == "lift" and hall:
		return _refuse("no cage was ever sunk into a Warden's hall: the way on is down")
	if choice == "lift" and has_mod(state, "LAST_LIFT") and not boss_hall and not bool(landing.get("warden_next", false)):
		return _refuse("today the lift only runs from Warden landings and boss halls")
	if choice == "descend" and boss_hall and next_mine(state).is_empty():
		var short: Array = keystones_missing(state)
		if not short.is_empty() and run_slot(state) >= run_mines():
			return _refuse("the Rift is sealed: the party is short of %s. The only way is up" % DeepOddities._series(short.map(func(k: Variant) -> String: return str(DeepContent.keystone(str(k)).get("name", "a keystone")))))
		return _refuse("this is the bottom of the mine: the only way is up")
	## The fork (December 2026): from a boss's hall the way down is into one of the mines on
	## offer, and each player says which by `via`. With one on offer it goes without saying.
	if choice == "descend" and boss_hall:
		var offers: Array = fork_offers(state)
		if offers.size() == 1 and via.is_empty():
			via = str(offers[0])
		if not offers.has(via):
			return _refuse("choose which mine to go down into: %s" % ", ".join(offers.map(func(k: Variant) -> String: return DeepContent.mine_name(str(k)))))
	if needs_respite(state, unit):
		return _refuse("take your respite first: the fire, the bench, or the well")
	if not at_crossroads(state):
		var names: Array = camp_waiting(state).map(func(p: Dictionary) -> String: return str(p.get("name", "")))
		return _refuse("the party is still at the camp: waiting for %s" % ", ".join(names))
	if choice == "lift" and _party_ore(state) < lift_cost(state):
		return _refuse("the winch wants %d pyrite to lift the party from this depth" % lift_cost(state))
	unit.choice = choice
	unit.station = ""
	## Which of the mouths they went down by, if they chose one: only that mouth shows them.
	unit.via = via if choice == "descend" else ""
	## The first to choose the cage asks the party; when nobody wants it any more, nobody is.
	if choice == "lift" and lift_asked_by(state) == str(unit.id):
		state.landing.lift_by = str(unit.id)
	elif lift_asked_by(state).is_empty():
		state.landing.erase("lift_by")
	var event: Dictionary = _event(state, "landing_choice", {"unit": unit.id, "choice": choice, "via": str(unit.via), "lift_by": lift_asked_by(state)})
	_close_landing(state, event)
	return {"ok": true, "event": event}

static func _close_landing(state: Dictionary, event: Dictionary) -> bool:
	## Once everyone still in the party has said up or down, the party goes the way most of
	## them chose, and `event` says where. A tie is a coin toss, as a split vote at the tunnels
	## is, and never the first seat's say; `event.toss` says who wanted what and which won.
	var lifts: int = 0
	var descends: int = 0
	var party: Array = living(state)
	if party.is_empty():
		return false
	for other in party:
		match str(other.get("choice", "")):
			"": return false
			"lift": lifts += 1
			"descend": descends += 1
	var ride: bool = lifts > descends
	var toss: Dictionary = {}
	if lifts == descends:
		var coin: Dictionary = streams_of(state)
		ride = coin.tunnels.randi_range(0, 1) == 0
		state.rng = DeepRng.save(coin)
		var votes: Dictionary = {}
		for other in party:
			votes[str(other.id)] = str(other.choice)
		## What going down meant here, for the words: the Warden's hall, the final boss's, the
		## mine below a beaten boss, or only the tunnels on.
		var below: String = "tunnels"
		if in_boss_hall(state):
			below = "next_mine"
		elif bool(state.get("landing", {}).get("warden_next", false)):
			below = "boss" if run_is_boss(state, int(state.depth)) else "warden"
		toss = {"votes": votes, "won": "lift" if ride else "descend", "how": "toss", "below": below}
	if ride and _party_ore(state) < lift_cost(state):
		## The winch was affordable when the lift was chosen, but the purse has shrunk since:
		## someone took their pyrite down a well, or left the party with it. Nobody rides on
		## credit. Whoever chose the cage chooses again, and is told why.
		for other in party:
			if str(other.get("choice", "")) == "lift":
				other.choice = ""
		state.landing.erase("lift_by")
		event.lift_short = {"cost": lift_cost(state), "have": _party_ore(state)}
		return false
	if not toss.is_empty():
		event.toss = toss
	var streams: Dictionary = streams_of(state)
	if ride:
		event.paid = _pay_for_lift(state)
		_finish(state, "conquered" if is_conquered(state) else "extracted")
		event.finished = str(state.outcome)
	elif in_boss_hall(state):
		var chosen: Dictionary = _fork_choice(state, streams, party)
		if not chosen.get("toss", {}).is_empty():
			event.fork_toss = chosen.toss
		event.next_mine = _push_on(state, streams, str(chosen.mine))
		event.into = str(state.mine)
		state.rng = DeepRng.save(streams)
		event.tunnels = true
	elif bool(state.landing.get("warden_next", false)):
		state.phase = "chamber"
		state.chamber = {"kind": "warden", "depth": state.depth, "settled": false}
		var opened: Dictionary = _start_fight(state, streams, false, warden_key(state, int(state.depth)))
		state.rng = DeepRng.save(streams)
		event.battle = opened
	else:
		_offer_tunnels(state, streams)
		state.rng = DeepRng.save(streams)
		event.tunnels = true
	return true

static func _fork_choice(state: Dictionary, streams: Dictionary, party: Array) -> Dictionary:
	## Which mine the party goes into from a boss's hall: the one most of those going down
	## named, a tie a coin toss among the tied (never the first seat's say). {mine, toss}.
	var offers: Array = fork_offers(state)
	var counts: Dictionary = {}
	var votes: Dictionary = {}
	for other in party:
		var named: String = str(other.get("via", ""))
		if str(other.get("choice", "")) == "descend" and offers.has(named):
			counts[named] = int(counts.get(named, 0)) + 1
			votes[str(other.id)] = named
	if counts.is_empty():
		return {"mine": str(offers[0]) if not offers.is_empty() else "", "toss": {}}
	var most: int = counts.values().max()
	var tied: Array = offers.filter(func(k: Variant) -> bool: return int(counts.get(str(k), 0)) == most)
	if tied.size() == 1:
		return {"mine": str(tied[0]), "toss": {}}
	var won: String = str(tied[streams.tunnels.randi_range(0, tied.size() - 1)])
	return {"mine": won, "toss": {"votes": votes, "won": won, "how": "toss", "below": "fork"}}

static func _push_on(state: Dictionary, streams: Dictionary, into: String = "") -> String:
	## Down out of a beaten mine and into the one below it. Everything carried comes along —
	## the rail, the haul, the purse, the wounds — and nothing is banked: a fall down here
	## loses both mines' finds. The new mine starts from its own top floor, its creatures
	## bred a little deeper for every mine the party has pushed through. Returns the mine left.
	var leaving: String = str(state.mine)
	_mine_boss_down(state)
	state.mines_done.append(mine_record(state))
	state.carried = int(state.get("carried", 0)) + int(state.depth)
	state.heat = int(state.get("heat", 0)) + int(DeepContent.constant("chain_heat", 2))
	state.mine = into if not into.is_empty() else next_mine(state)
	state.depth = 0
	state.records.deepest = 0
	state.records.wardens = []
	state.records.boss = false
	state.path = []
	state.map = {}
	state.landing = {}
	state.schedule = plan_shaft(streams.tunnels, mine_of(state))
	for unit in state.players:
		unit.choice = ""
		unit.respite = ""
	_offer_tunnels(state, streams)
	return leaving

static func mine_record(state: Dictionary) -> Dictionary:
	## What the party did in the mine it is in: how deep, which Wardens, and the boss.
	var records: Dictionary = state.get("records", {})
	var out: Dictionary = {"mine": str(state.get("mine", "")), "deepest": int(records.get("deepest", 0)), "wardens": records.get("wardens", []).duplicate(),
		"boss": bool(records.get("boss", false))}
	## Its place in a run that branches: the last mine of a run opens the Rift.
	if branching(state):
		out.slot = run_slot(state)
	return out

# --- hoard, salvage, endings ---------------------------------------------------------------

static func _offer_hoard(state: Dictionary) -> void:
	## Three stones on their pedestals, each a different color, so no pedestal is just a smaller
	## copy of another. Now and then an opal takes the middle one: the only thing in the mine
	## that no vein and no drop ever offers, and not every Warden holds one. The plain stones come
	## out of the hoard read, so the pick is made for the rail; the opal stays in its rock, a
	## color and a size class, and the loupe settles it afterwards. The opal is the rare color,
	## not the rich one: it comes out of the rock with less luck behind it than the others, so
	## it is generally the smaller, rougher stone.
	var streams: Dictionary = streams_of(state)
	state.phase = "hoard"
	state.hoard = {}
	var opals: Array = DeepForge.opal_pool()
	var opal_pct: float = float(DeepContent.constant("opal_hoard_pct", 100))
	## Thin Hoards: only some of them hold an opal at all.
	for _thin in range(mod_count(state, "THIN_HOARDS")):
		opal_pct *= float(DeepContent.hazard_param("THIN_HOARDS", "opal_pct", 50)) / 100.0
	var luck: float = float(DeepContent.constant("hoard_luck", 5))
	var opal_luck: float = float(DeepContent.constant("opal_hoard_luck", 0))
	## The third Warden's hoard (the mine's boss) trades its last plain pedestal for a Geode.
	var geode_chance: float = float(DeepContent.constant("hoard_geode_pct", 100)) if is_third_warden(state, int(state.depth)) else 0.0
	for unit in state.players:
		## Whoever went down in the fight is carried past the pedestals: the hoard is for those
		## still standing, and the one on the floor gets back up at the next landing.
		if bool(unit.get("downed", false)):
			continue
		var offers: Array = []
		## A day of Generous Hoards puts a fourth pedestal in every hall.
		var pedestals: int = maxi(1, HOARD_OFFERS + (1 if has_mod(state, "GENEROUS_HOARDS") else 0) + (1 if has_mod(state, "WARDENS_WRATH") else 0)
			+ int(DeepContent.hazard_param("THIN_HOARDS", "pedestals", -1)) * mod_count(state, "THIN_HOARDS"))
		## The last pedestal, or the one before it when the last is the opal's: never the opal's own.
		var geode_at: int = -1
		if pedestals >= 2 and geode_chance > 0.0 and DeepRng.chance(streams.stones, geode_chance):
			geode_at = pedestals - 1 if pedestals - 1 != HOARD_OFFERS / 2 else pedestals - 2
		## One color a pedestal, drawn fresh for each player. A mine with fewer colors than
		## pedestals lets the last ones take anything its rock holds.
		var colors: Array = DeepBoons._pick_colors(streams.stones, mine_of(state), pedestals)
		var next_color: int = 0
		## No pedestal holds a gem this player already carries (`without_carried`).
		var carried: Array = carried_skills(unit)
		for index in range(pedestals):
			if index == geode_at:
				offers.append(DeepEconomy.roll_run_geode(streams.stones, str(state.mine), {"run": str(state.run_id), "finder": str(unit.id), "seat": int(unit.get("seat", 0))}, _id(state, "ge")))
				continue
			var opal: bool = index == HOARD_OFFERS / 2 and not opals.is_empty() and DeepRng.chance(streams.stones, opal_pct)
			var pool: Array = opals
			if not opal:
				pool = []
				if next_color < colors.size():
					var color: String = str(colors[next_color])
					pool = DeepForge.skill_pool(mine_of(state)).filter(func(k: String) -> bool: return str(DeepContent.skill(k).get("color", "")) == color)
				next_color += 1
			pool = without_carried(mine_of(state), pool, carried)
			var stone: Dictionary = DeepForge.roll_stone(streams.stones, mine_of(state), int(state.depth), (opal_luck if opal else luck) + float(unit.get("loadout_luck", 0.0)), {"run": str(state.run_id), "source": "hoard", "finder": str(unit.id)}, _id(state, "st"), pool)
			## The hoard is read (November 2026, review card R2): skill, carat, cut and trigger on
			## every pedestal, so the pick is a choice for the rail. Every pedestal but the
			## opal's: an opal stays in its rock, the hoard's one gamble.
			stone.appraised = not opal
			stone.inclusions_revealed = not opal
			offers.append(stone)
		state.hoard[unit.id] = {"offers": offers, "chosen": ""}
	state.rng = DeepRng.save(streams)

static func _pick_hoard(state: Dictionary, unit: Dictionary, stone_id: String) -> Dictionary:
	if str(state.phase) != "hoard":
		return _refuse("there is no hoard to pick from")
	if not state.hoard.has(str(unit.id)):
		return _refuse("you were down when the hoard was opened")
	var mine_hoard: Dictionary = state.hoard.get(str(unit.id), {})
	if not str(mine_hoard.get("chosen", "")).is_empty():
		return _refuse("you have chosen")
	for stone in mine_hoard.get("offers", []):
		if str(stone.id) == stone_id:
			mine_hoard.chosen = stone_id
			## A read stone goes into the bag ready to set; the opal goes in its rock like any
			## other raw find, and a stall or a landing opens it.
			var raw: bool = not bool(stone.get("appraised", false))
			unit.haul.append(stone)
			unit.stats.stones = int(unit.stats.get("stones", 0)) + 1
			var event: Dictionary = _event(state, "hoard_pick", {"unit": unit.id, "stone": stone.duplicate(true), "raw": raw})
			if _close_hoard(state):
				event.landing = true
			return {"ok": true, "event": event}
	return _refuse("no such stone in the hoard")

static func _close_hoard(state: Dictionary) -> bool:
	## The pedestals are left behind once everyone still here has taken their stone. Nobody
	## who was down when it opened has any to take. (A keystone a Rift boss gave up waits on
	## through the landing, and is left behind if the party walks on without a word.)
	for other in state.players:
		if not state.hoard.has(str(other.id)):
			continue
		if str(state.hoard.get(str(other.id), {}).get("chosen", "")).is_empty() and bool(other.get("connected", true)):
			return false
	state.phase = "landing"
	for other in state.players:
		other.choice = ""
		other.via = ""
	return true

static func _start_salvage(state: Dictionary) -> void:
	## A wipe. Every raw stone rolls a die by its grade and only the top face brings it home.
	var streams: Dictionary = streams_of(state)
	var dice: Dictionary = DeepContent.constant("salvage_dice", {"ROUGH": 4, "FINE": 6, "PRECIOUS": 8, "EXQUISITE": 10, "PEERLESS": 12})
	state.phase = "salvage"
	state.salvage = {}
	for unit in state.players:
		_shatter_fragile(unit)
		var rolls: Array = []
		var kept: Array = []
		## Insurance bought at the workshop throws every die twice and keeps the better throw.
		var insured: bool = bool(unit.get("insured", false))
		for stone in unit.haul:
			## A copy of a vault stone was never going home, and the vault's own is safe: there
			## is nothing to roll for, and nothing to show as lost.
			if bool(state.get("marks_lent", false)) and is_lent(state, stone):
				kept.append(stone)
				continue
			var tier: String = DeepStone.grade(stone).tier
			var sides: int = int(dice.get(tier, 6))
			var roll: int = streams.salvage.randi_range(1, sides)
			var first: int = roll
			var second: int = 0
			if insured:
				second = streams.salvage.randi_range(1, sides)
				roll = maxi(first, second)
			var survives: bool = roll == sides
			var entry: Dictionary = {"stone": stone.duplicate(true), "sides": sides, "roll": roll, "kept": survives, "tier": tier}
			if insured:
				entry.insured = true
				entry.first = first
				entry.second = second
			rolls.append(entry)
			if survives:
				kept.append(stone)
		unit.haul = kept
		unit.ready = false
		state.salvage[unit.id] = {"rolls": rolls}
	state.rng = DeepRng.save(streams)

static func _saw(state: Dictionary) -> void:
	## Every skill each player has come to know this run, written down as it happens. A stone
	## read under a lens is known from that moment whatever becomes of it, so one sold at a
	## stall, given away, left in a socket or lost to a wipe still counts towards the vault's
	## record of what the player has laid eyes on. Swept rather than hooked into each of the
	## dozen ways a stone changes hands, so nothing can be added later that forgets to call it.
	for unit in state.get("players", []):
		if not unit.has("seen"):
			unit.seen = []
		for stone in unit.get("haul", []) + DeepStone.rail_stones(unit):
			if not stone is Dictionary or not bool(stone.get("appraised", false)) or DeepStone.is_birthstone(stone):
				continue
			var skill: String = str(stone.get("skill", ""))
			if not skill.is_empty() and not unit.seen.has(skill):
				unit.seen.append(skill)

static func _shatter_fragile(unit: Dictionary) -> void:
	## Unread stones keep their secret until the workshop's loupe reveals it.
	if not unit.has("shattered"):
		unit.shattered = []
	for stone in unit.get("haul", []).duplicate() + DeepStone.rail_stones(unit):
		if stone is Dictionary and DeepStone.known_fragile(stone):
			if bool(stone.get("appraised", false)):
				if not unit.has("seen"):
					unit.seen = []
				if not unit.seen.has(str(stone.skill)):
					unit.seen.append(str(stone.skill))
			## A temporary stone was only ever lent for the run: it goes back without being
			## counted among the losses.
			if not bool(stone.get("temporary", false)):
				unit.shattered.append(stone.duplicate(true))
			else:
				## Not a loss, but the run's summary still remembers it (the Crown Jewel).
				if not unit.has("handed_back"):
					unit.handed_back = []
				unit.handed_back.append(stone.duplicate(true))
			DeepOddities.remove_stone(unit, str(stone.id))
	DeepStone.normalize_rail(unit)

static func _finish(state: Dictionary, outcome: String) -> void:
	if state.has("spoils"):
		_drop_spoils(state)
	_saw(state)
	for unit in state.players:
		_shatter_fragile(unit)
	state.phase = "over"
	state.outcome = outcome
	state.offers = []

static func is_lent(state: Dictionary, stone: Dictionary) -> bool:
	## A copy of one of the vault's stones, set on the rail when the run began. A run begun
	## before copies were marked tells them by where they were found: not on this run.
	if bool(state.get("marks_lent", false)):
		return bool(stone.get("lent", false))
	return str(stone.get("provenance", {}).get("run", "")) != str(state.get("run_id", ""))

static func coming_home(state: Dictionary, unit: Dictionary) -> Array:
	## Every stone a player found on this run and still carries comes home: the bag, and
	## whatever they set on the rail or let ride it along the way. A copy of a vault stone
	## never does, wherever it ended up: the vault has the stone itself. A run begun before
	## copies were marked brings its whole bag home, as it always did.
	var marked: bool = bool(state.get("marks_lent", false))
	var out: Array = []
	for stone in unit.get("haul", []):
		if stone is Dictionary and not (marked and is_lent(state, stone)):
			out.append(stone)
	for stone in DeepStone.rail_stones(unit):
		if stone is Dictionary and not is_lent(state, stone):
			out.append(stone)
	return out

static func results(state: Dictionary) -> Dictionary:
	## What each player takes home: the stones they found (`home`: the bag and whatever they
	## set on the rail), the dice, and what is left in the pocket (the day's seam scores it;
	## pyrite is never weighed into gold).
	_saw(state)
	var mines: Array = state.get("mines_done", []).duplicate(true)
	mines.append(mine_record(state))
	var out: Dictionary = {"run_id": str(state.run_id), "mine": str(state.mine), "from_mine": str(state.get("from_mine", state.mine)), "outcome": str(state.outcome),
		"depth": int(state.depth), "deepest": int(state.records.deepest), "wardens": state.records.wardens.duplicate(), "mines": mines, "players": {}}
	if not state.get("daily", {}).is_empty():
		out.daily = state.daily.duplicate(true)
	if hazard_tier(state) > 0:
		out.hazard = hazard_tier(state)
	## The seed it was dug on and how it ended, for the ledger's past runs (K5).
	out.seed = int(state.get("seed", 0))
	out.cause = run_cause(state)
	## The Rift's door as the run left it, where the run had keystones.
	if keystones_on(state):
		out.keystones = keystone_slots(state)
	## The creatures the party met, for every player's bestiary.
	out.bestiary = state.get("bestiary", {}).duplicate(true)
	## The pieces of Birthstones each player found, in the order found: {character, source, mine}
	## (docs/SHARDS.md). Each was kept the moment it was found; settling gives them again.
	out.shards = {}
	for unit in state.players:
		out.shards[str(unit.id)] = []
	for piece in shards_found(state):
		for id in piece.get("to", []):
			if out.shards.has(str(id)):
				out.shards[str(id)].append({"character": str(piece.get("character", "")), "source": str(piece.get("source", "")), "mine": str(piece.get("mine", ""))})
	for unit in state.players:
		## A Polish lasts the run: what goes home goes home at its own weight.
		var home: Array = coming_home(state, unit).map(func(s: Dictionary) -> Dictionary: return DeepStone.unpolish(s.duplicate(true)))
		out.players[str(unit.id)] = {"haul": unit.haul.duplicate(true), "home": home, "dice": unit.bag_dice.duplicate(true), "stats": unit.stats.duplicate(true),
			"rail": unit.rail.duplicate(true), "riders": unit.get("riders", []).duplicate(true), "seen": unit.get("seen", []).duplicate(), "shattered": unit.get("shattered", []).duplicate(true),
			"ore": int(unit.get("ore", 0)), "insured": bool(unit.get("insured", false)),
			"name": str(unit.get("name", "")), "character": str(unit.get("character", "")), "seat": int(unit.get("seat", 0)),
			## The Birthstone they wore, for the records kept by stone: their own variant's key, ""
			## for their first, and nothing at all when the day lent them another delver's.
			"birthstone": str(unit.get("birthstone_key", "")), "birthstone_of": str(unit.get("birthstone_of", "")),
			"connected": bool(unit.get("connected", true)), "left_depth": int(unit.get("left_depth", -1)),
			"vault_spent": unit.get("vault_spent", []).duplicate(), "transcended": unit.get("transcended", []).duplicate()}
	return out

static func run_cause(state: Dictionary) -> String:
	## How a run ended, in a few words for the ledger (K5): "Fell to The Foreman, turn 15",
	## "Gave up the dig at depth 6", "Rode up at depth 9", "Conquered The Quarry".
	var depth: int = int(state.get("depth", 0))
	match str(state.get("outcome", "")):
		"fallen":
			if bool(state.get("abandoned", false)):
				return "Gave up the dig at depth %d" % depth
			var fight: Variant = state.get("chamber", {}).get("battle", null)
			if fight is Dictionary:
				var standing: Array = fight.get("enemies", []).filter(func(e: Dictionary) -> bool: return int(e.get("hp", 0)) > 0)
				if not standing.is_empty():
					var more: int = standing.size() - 1
					return "Fell to %s%s, turn %d" % [str(standing[0].get("name", "a creature")), (" and %d more" % more) if more > 0 else "", int(fight.get("turn", 0))]
			return "Fell at depth %d" % depth
		"conquered":
			return "Conquered %s" % DeepContent.mine_name(str(state.get("mine", "")))
		"extracted":
			return "Rode up at depth %d" % depth
	return ""

# --- commands ----------------------------------------------------------------------------

static func command(state: Dictionary, player_id: String, cmd: Dictionary) -> Dictionary:
	## What everyone can already see is noted before anything moves (see `_saw`). A command
	## that is then refused takes the note back with it: a refusal is never sent to the party,
	## and the host's run would have changed under every guest's mirror without a word, so a
	## guest summing up the run from its mirror missed the skills noted that way.
	var noted: Dictionary = {}
	for unit in state.get("players", []):
		noted[str(unit.get("id", ""))] = unit.get("seen", []).size() if unit.has("seen") else -1
	var result: Dictionary = _command(state, player_id, cmd)
	if bool(result.get("ok", false)):
		var twins: Array = []
		for unit in state.get("players", []):
			DeepStone.normalize_rail(unit)
			var ask: Dictionary = check_twins(state, unit)
			if not ask.is_empty():
				twins.append(ask)
		if not twins.is_empty() and result.get("event", null) is Dictionary:
			result.event.twins = twins
	else:
		for unit in state.get("players", []):
			var was: int = int(noted.get(str(unit.get("id", "")), -1))
			if was < 0:
				unit.erase("seen")
			elif unit.get("seen", []).size() > was:
				unit.seen.resize(was)
	return result

static func _command(state: Dictionary, player_id: String, cmd: Dictionary) -> Dictionary:
	## Every player action. Returns {ok, error} or {ok, event}.
	var unit: Dictionary = player(state, player_id)
	if unit.is_empty():
		return _refuse("no such player")
	## Before anything moves, note what everyone can already see. See `_saw`.
	_saw(state)
	var kind: String = str(cmd.get("kind", ""))
	var phase: String = str(state.get("phase", ""))
	if phase == "over":
		return _refuse("the run is over")
	## The fallen are carried, not consulted: nothing a room offers is theirs to take until a
	## landing has them back on their feet. Their own bench and the chart are still theirs.
	## A twin in the bag is settled before anything else: one of the two is kept.
	if not unit.get("twin", {}).is_empty() and not kind in TWIN_ALLOWED:
		return _refuse("settle your twin stone first: keep one of the two")
	if bool(unit.get("downed", false)) and kind in DOWNED_CANNOT:
		return _refuse("you are down: the party carries you to the next landing")
	match kind:
		"stake":
			if phase != "grubstake":
				return _refuse("the stakes are taken at the shaft head")
			return _take_stake(state, unit, str(cmd.get("offer", "")), cmd.get("payload", {}))
		"temporary":
			if phase != "grubstake":
				return _refuse("temporary stones are taken at the shaft head")
			return _take_temporary(state, unit, int(cmd.get("index", -1)), int(cmd.get("pick", -1)))
		"dice_offer":
			if phase != "grubstake":
				return _refuse("dice are swapped at the shaft head")
			return _take_dice_offer(state, unit, int(cmd.get("index", -1)), int(cmd.get("pick", -1)))
		"vote_tunnel":
			if phase != "tunnels":
				return _refuse("no tunnels to choose")
			if bool(unit.get("downed", false)):
				return _refuse("the fallen do not choose the way")
			var offer: Dictionary = {}
			for candidate in state.offers:
				if str(candidate.id) == str(cmd.get("offer", "")):
					offer = candidate
			if offer.is_empty():
				return _refuse("no such tunnel")
			## Spoils still open are skipped by walking on: the fight's pyrite is already paid.
			var skipped: bool = not spoils_of(state, str(unit.id)).is_empty()
			if skipped:
				_close_spoils(state, unit, false)
			unit.vote = str(offer.id)
			var event: Dictionary = _event(state, "vote", {"unit": unit.id, "offer": offer.id})
			if skipped:
				event.spoils_skipped = true
			var entered: Dictionary = _close_vote(state, event)
			if not entered.is_empty():
				event.entered = entered
			return {"ok": true, "event": event}
		"reroll", "lock", "unlock", "target", "flip", "ping":
			if not in_battle(state):
				return _refuse("no fight here")
			var streams: Dictionary = streams_of(state)
			var result: Dictionary = DeepBattle.command(state.chamber.battle, player_id, cmd, streams.dice)
			state.rng = DeepRng.save(streams)
			if not result.ok:
				return result
			var event: Dictionary = _event(state, "battle", {"battle": result.event})
			if DeepBattle.ready_to_resolve(state.chamber.battle):
				event.resolution = DeepBattle.start_resolution(state.chamber.battle)
			return {"ok": true, "event": event}
		"spoils":
			if phase != "tunnels":
				return _refuse("the spoils are taken after a fight, before the way on")
			return _take_spoils(state, unit, int(cmd.get("pick", -1)))
		"stop_mining":
			if phase != "chamber":
				return _refuse("there is no rock to walk away from")
			return _stop_mining(state, unit)
		"strike":
			if phase != "chamber":
				return _refuse("no rock here")
			return _strike(state, unit, int(cmd.get("spot", -1)))
		"keystone":
			if phase != "chamber":
				return _refuse("no keystone waits on the party here")
			return _decide_keystone(state, unit, str(cmd.get("choice", "")))
		"pet_feed":
			return _feed_pet(state, unit, str(cmd.get("stone_id", "")))
		"pet_name":
			return _rename_pet(state, unit)
		"oddity":
			if phase != "chamber":
				return _refuse("no oddity here")
			return _choose_oddity(state, unit, str(cmd.get("choice", "")), cmd.get("payload", {}))
		"altar":
			if not at_altar(state):
				return _refuse("there is no altar here")
			return _offer_at_altar(state, unit, cmd.get("stone_ids", []))
		"altar_leave":
			if not at_altar(state):
				return _refuse("there is no altar here")
			return _leave_altar(state, unit)
		"appraise":
			if not at_stall(state):
				return _refuse("stones are appraised at a merchant, or once at a landing")
			return _appraise(state, unit, str(cmd.get("stone_id", "")))
		"give":
			## Stones change hands only by trade now, one for one, at a landing's table.
			return _refuse("stones change hands only at a landing's trading table")
		"socket", "unsocket", "swap_die":
			if not bench_open(state):
				return _refuse("the bench waits until the fight is over")
			match kind:
				"socket": return _socket(state, unit, str(cmd.get("stone_id", "")), int(cmd.get("index", -1)), int(cmd.get("at", -1)))
				"unsocket": return _unsocket(state, unit, int(cmd.get("index", -1)), str(cmd.get("stone_id", "")))
			return _swap_die(state, unit, int(cmd.get("index", -1)), str(cmd.get("die_id", "")))
		"buy", "sell", "leave", "restock":
			if not at_stall(state):
				return _refuse("there is no merchant here")
			match kind:
				"buy": return _buy(state, unit, str(cmd.get("item_id", "")), cmd)
				"sell": return _sell(state, unit, str(cmd.get("stone_id", "")))
				"restock": return _restock(state, unit)
			return _leave_stall(state, unit)
		"respite":
			if phase != "landing":
				return _refuse("a respite is taken at a landing")
			return _respite(state, unit, str(cmd.get("choice", "")), str(cmd.get("stone_id", "")), int(cmd.get("ore", 0)))
		"trade_offer", "trade_withdraw", "trade_accept":
			if phase != "landing" or not can_trade(state):
				return _refuse("stones change hands at the trading table of a landing, in a party")
			match kind:
				"trade_offer": return _trade_offer(state, unit, str(cmd.get("stone_id", "")), str(cmd.get("to", "")))
				"trade_withdraw": return _trade_withdraw(state, unit)
			return _trade_accept(state, unit)
		"station":
			## Where this player stands while they make up their mind, for the rest to see.
			## Nothing changes but that.
			if phase != "landing":
				return _refuse("there is nowhere to stand but here")
			var at: String = str(cmd.get("at", ""))
			if not at in STATIONS:
				return _refuse("there is no such place at the landing")
			unit.station = at
			return {"ok": true, "event": _event(state, "station", {"unit": unit.id, "at": at})}
		"choose":
			if phase != "landing":
				return _refuse("the lift is at the landing")
			return _choose_at_landing(state, unit, str(cmd.get("choice", "")), str(cmd.get("via", "")))
		"pick_hoard":
			return _pick_hoard(state, unit, str(cmd.get("stone_id", "")))
		"rift_key":
			return _decide_rift_key(state, unit, str(cmd.get("choice", "")), str(cmd.get("swap", "")))
		"twin":
			return _twin(state, unit, str(cmd.get("choice", "")))
		"light":
			return _light(state, unit)
		"abandon":
			## Giving up the dig counts as a fall: every raw stone rolls its salvage die.
			if phase == "salvage":
				return _refuse("the dig is already lost")
			_start_salvage(state)
			state.abandoned = true
			state.offers = []
			state.chamber = {}
			return {"ok": true, "event": _event(state, "abandoned", {"unit": unit.id, "depth": int(state.depth)})}
		"ready":
			if phase != "salvage":
				return _refuse("nothing to acknowledge")
			unit.ready = true
			var event: Dictionary = _event(state, "ready", {"unit": unit.id})
			if _close_salvage(state):
				event.finished = "fallen"
			return {"ok": true, "event": event}
		"unready":
			return _unready(state, unit)
	return _refuse("unknown command " + kind)

static func _unready(state: Dictionary, unit: Dictionary, dry: bool = false) -> Dictionary:
	## Done before the rest of the party, and not done after all (the owner, November 17,
	## 2026): whoever pressed on early (left a stall, chose a way, put the pick down, walked on
	## from an altar or a card) takes it back while the party still waits on someone, and goes on
	## where they were. Only the wait is taken back: a stone bought, a respite taken or a card's
	## work done stays done. A room the whole party had left has already closed, so there is
	## nothing to take back from it. `dry` only asks whether it could be (see `can_unready`).
	if bool(unit.get("downed", false)):
		return _refuse("you are down: the party carries you to the next landing")
	var what: String = ""
	match str(state.get("phase", "")):
		"tunnels":
			if str(unit.get("vote", "")).is_empty():
				return _refuse("you have not chosen a way yet")
			what = "vote"
			if not dry:
				unit.vote = ""
		"landing":
			if not at_crossroads(state) or str(unit.get("choice", "")).is_empty():
				return _refuse("you have not chosen up or down yet")
			what = "landing"
			if not dry:
				unit.choice = ""
				unit.via = ""
				## Whoever asked for the cage and no longer wants it asks nobody any more.
				var by: String = lift_asked_by(state)
				if by.is_empty():
					state.landing.erase("lift_by")
				else:
					state.landing.lift_by = by
		"chamber":
			var chamber: Dictionary = state.get("chamber", {})
			var kind: String = str(chamber.get("kind", ""))
			if bool(chamber.get("settled", false)) or in_battle(state):
				return _refuse("there is nothing to go back to")
			if kind == "merchant":
				if not bool(unit.get("ready", false)):
					return _refuse("you are still at the stall")
				what = "stall"
				if not dry:
					unit.ready = false
			elif kind == "altar":
				if str(unit.get("altar_done", "")) != "left":
					return _refuse("you are still at the altar")
				what = "altar"
				if not dry:
					unit.altar_done = "made" if chamber.get("altar", {}).has(str(unit.id)) else ""
			elif kind in ROCK_ROOMS and chamber.has("vein"):
				if bool(unit.get("mining", false)):
					return _refuse("you are still at the rock")
				what = "vein"
				if not dry:
					unit.mining = true
			elif kind in ["oddity"] + CARD_ROOMS:
				var chosen: String = str(unit.get("oddity_choice", ""))
				if chosen.is_empty():
					return _refuse("you have not chosen yet")
				## Only walking away is taken back; work the card did is done.
				var walked: bool = false
				for candidate in room_choices(state, str(unit.id)):
					if str(candidate.get("id", "")) == chosen:
						walked = str(candidate.get("action", {}).get("kind", "none")) == "none"
				var result: Dictionary = chamber.get("results", {}).get(str(unit.id), {})
				if not walked or not result.get("made", []).is_empty() or not result.get("lost", []).is_empty():
					return _refuse("that work is done")
				what = "oddity"
				if not dry:
					unit.oddity_choice = ""
					chamber.get("results", {}).erase(str(unit.id))
			else:
				return _refuse("there is nothing to go back to")
		_:
			return _refuse("there is nothing to go back to")
	if dry:
		return {"ok": true, "what": what}
	return {"ok": true, "event": _event(state, "unready", {"unit": unit.id, "what": what})}

static func can_unready(state: Dictionary, unit_id: String) -> String:
	## What this player pressed on early and could take back now ("vote", "landing", "stall",
	## "altar", "vein", "oddity"), or "": what the screen asks before it offers "Not yet". Only
	## in a party, where someone else is still being waited on (alone, pressing on moves the
	## party at once). The command's own checks, run without changing anything.
	var unit: Dictionary = player(state, unit_id)
	if unit.is_empty() or living(state).size() < 2 or str(state.get("phase", "")) == "over":
		return ""
	if not unit.get("twin", {}).is_empty():
		return ""
	var asked: Dictionary = _unready(state, unit, true)
	return str(asked.get("what", "")) if bool(asked.get("ok", false)) else ""

static func forget_votes(state: Dictionary) -> void:
	## A run picked up again from its checkpoint starts every choice afresh: the ways voted for
	## and the cage or mouth chosen at a landing were the party's before it broke up, not now,
	## and kept they named a way for someone who had not chosen it yet, or sent the party down
	## it the moment the host was alone in the run again.
	for unit in state.get("players", []):
		unit.vote = ""
		if str(state.get("phase", "")) == "landing":
			unit.choice = ""
			unit.via = ""
			unit.station = ""
	if str(state.get("phase", "")) == "landing" and state.get("landing", {}) is Dictionary:
		state.landing.erase("lift_by")
	## A freed keystone's word is asked again of whoever is here now.
	var waiting: Dictionary = keystone_pending(state)
	if not waiting.is_empty():
		waiting.votes = {}

static func _close_salvage(state: Dictionary) -> bool:
	## The reckoning is over once everyone still here has read theirs.
	for other in state.players:
		if not bool(other.get("ready", false)) and bool(other.get("connected", true)):
			return false
	_finish(state, "fallen")
	return true

static func settle_absent(state: Dictionary) -> Dictionary:
	## Every gate that waits on the whole party is checked when somebody acts. A player who
	## drops out while the rest are already waiting on them never acts again, so whoever
	## takes them out of the party checks the gate once more here: if everyone still in it
	## has done what it waits on, the party moves on without them. Returns the event that
	## says so, or {} while someone present has yet to act. A fight is the session's to start
	## resolving, so a fight in progress is left alone. Each gate counts whom it always has:
	## after a wipe everyone is down, and the reckoning still waits only on those present.
	if not state.get("players", []).any(func(p: Dictionary) -> bool: return bool(p.get("connected", true))):
		return {}
	var fields: Dictionary = {}
	match str(state.get("phase", "")):
		"grubstake":
			if _close_grubstake(state):
				fields.finished = true
		"tunnels":
			var entered: Dictionary = _close_vote(state, fields)
			if not entered.is_empty():
				fields.entered = entered
		"chamber":
			var chamber: Dictionary = state.get("chamber", {})
			if in_battle(state) or bool(chamber.get("settled", false)):
				return {}
			var kind: String = str(chamber.get("kind", ""))
			if kind in ROCK_ROOMS and chamber.has("vein"):
				## A freed keystone waiting on someone who has gone: the rest have said.
				var decided: Dictionary = _close_keystone(state)
				if not decided.is_empty():
					fields.keystone = decided
				if _vein_settles(state):
					_close_chamber(state)
					fields.finished = true
			elif kind in ["oddity"] + CARD_ROOMS:
				if not str(chamber.get("oddity", "")).is_empty() and _close_oddity(state):
					fields.finished = true
			elif kind == "merchant":
				if _close_stall(state):
					fields.finished = true
			elif kind == "altar":
				if _close_altar(state):
					fields.finished = true
		"landing":
			_close_landing(state, fields)
		"hoard":
			if _close_hoard(state):
				fields.landing = true
		"salvage":
			if _close_salvage(state):
				fields.finished = "fallen"
	if fields.is_empty():
		return {}
	return _event(state, "moved_on", fields)

static func set_connected(state: Dictionary, player_id: String, connected: bool) -> void:
	var unit: Dictionary = player(state, player_id)
	if not unit.is_empty():
		var was: bool = bool(unit.get("connected", true))
		unit.connected = connected
		## Where they left the party, for the stats at the lift; back, and it is forgotten.
		if connected:
			unit.erase("left_depth")
			## What went on while they were away, for the one line they are told on coming back.
			if not was and unit.has("away"):
				unit.back = _while_away(state, unit)
			unit.erase("away")
		else:
			unit.left_depth = int(state.get("depth", 0))
			if was:
				unit.away = {"depth": int(state.get("depth", 0)), "fights": int(state.get("records", {}).get("fights", 0)),
					"turn": int(battle(state).get("turn", -1)) if in_battle(state) else -1, "hp": _hp_now(state, unit)}
			unit.erase("back")
		## Someone gone cannot hold a trade open for the rest of the landing: their offer goes,
		## and so does anything offered to them. The session publishes this withdrawal with the
		## player's changed presence.
		if not connected and str(state.get("phase", "")) == "landing":
			if trade_table(state).offers.has(player_id):
				_trade_withdraw(state, unit)
			for asker in offers_to(state, player_id):
				_trade_withdraw(state, player(state, asker))
			unit.station = ""
		if in_battle(state):
			var fighter: Dictionary = DeepBattle.player(state.chamber.battle, player_id)
			if not fighter.is_empty():
				fighter.connected = connected

static func _hp_now(state: Dictionary, unit: Dictionary) -> int:
	## A player's health as it stands: the fight's own count while one is on, since the run's
	## is only brought up to date when the fight ends.
	if in_battle(state):
		var fighter: Dictionary = DeepBattle.player(state.chamber.battle, str(unit.get("id", "")))
		if not fighter.is_empty():
			return int(fighter.get("hp", 0))
	return int(unit.get("hp", 0))

static func _while_away(state: Dictionary, unit: Dictionary) -> Dictionary:
	## What happened to an away seat between `unit.away` and now: {turns, fights, floors, taken,
	## downed, in_fight}. `turns` counts only within the fight they left in; one begun since is
	## a fight; `in_fight` says they left in the middle of one.
	var away: Dictionary = unit.get("away", {})
	var fights: int = int(state.get("records", {}).get("fights", 0))
	var same_fight: bool = in_battle(state) and int(away.get("turn", -1)) >= 0 and fights == int(away.get("fights", 0))
	var downed: bool = bool(unit.get("downed", false))
	if in_battle(state):
		downed = downed or bool(DeepBattle.player(state.chamber.battle, str(unit.get("id", ""))).get("downed", false))
	return {"turns": maxi(0, int(battle(state).get("turn", 0)) - int(away.get("turn", 0))) if same_fight else 0,
		"fights": maxi(0, fights - int(away.get("fights", 0))), "floors": maxi(0, int(state.get("depth", 0)) - int(away.get("depth", 0))),
		"taken": maxi(0, int(away.get("hp", 0)) - _hp_now(state, unit)), "downed": downed, "in_fight": int(away.get("turn", -1)) >= 0,
		"seq": int(state.get("seq", 0))}

static func _event(state: Dictionary, kind: String, fields: Dictionary) -> Dictionary:
	state.seq = int(state.get("seq", 0)) + 1
	var event: Dictionary = {"kind": kind, "seq": state.seq, "phase": str(state.phase), "depth": int(state.depth)}
	event.merge(fields, true)
	return event

static func _refuse(error: String) -> Dictionary:
	return {"ok": false, "error": error}

# --- December 15, 2026 rooms: the Cracked Roof, the Jeweled Lock, a Stray, the Oath, a Delver ----
##
## docs/ODDITIES_DEC14.md. What these cards do to one delver is DeepOddities.apply's; what they
## do to the room or the party is here.

static func _set_up_room(state: Dictionary, key: String, streams: Dictionary) -> void:
	## What a card lays out for the whole room when the party walks in.
	match key:
		"CRACKED_ROOF":
			## The beam's die: one face wears a crown, and no face is cracked yet.
			state.chamber.roof = {"cracked": [], "crown": streams.oddities.randi_range(0, 5), "fallen": false}
		"JEWELED_LOCK":
			state.chamber.lock = {}
		"DELVER_UP":
			state.chamber.offer.delver = _who_climbs(state, streams.oddities)

static func _who_climbs(state: Dictionary, rng: RandomNumberGenerator) -> String:
	## A delver nobody in the party is playing, climbing out past them.
	var playing: Array = state.players.map(func(u: Dictionary) -> String: return str(u.get("character", "")))
	var others: Array = DeepContent.section("characters").keys().filter(func(k: Variant) -> bool: return not playing.has(str(k)) and not DeepContent.birthstone_def(str(k), "").is_empty())
	others.sort()
	if others.is_empty():
		return ""
	return str(others[rng.randi_range(0, others.size() - 1)])

static func _pick_lock(state: Dictionary, unit: Dictionary, choice_id: String, kind: String, streams: Dictionary) -> Dictionary:
	## The Jeweled Lock: a pick made in secret. Nothing happens until everyone still standing
	## has picked (or walked away); then the keys turn together (`_resolve_lock`).
	if not state.chamber.has("lock"):
		state.chamber.lock = {}
	state.chamber.lock[str(unit.id)] = kind
	unit.oddity_choice = choice_id
	var said: String = "You have chosen. The keys wait for the rest of you."
	state.chamber.results[unit.id] = {"choice": choice_id, "message": said, "made": [], "lost": [], "changed": [], "dice": [], "secret": true}
	var event: Dictionary = _event(state, "oddity_result", {"unit": unit.id, "choice": choice_id, "message": said, "made": [], "lost": [], "changed": [], "dice": [], "secret": true})
	var opened: Dictionary = _resolve_lock(state, streams)
	if not opened.is_empty():
		event.lock = opened
	if _close_oddity(state):
		event.finished = true
	return {"ok": true, "event": event}

static func _resolve_lock(state: Dictionary, streams: Dictionary) -> Dictionary:
	## Once every delver still standing has picked or walked away: the box opens for keys that
	## all turned, jams for a lone pryer, or cracks its gem when two pry.
	if str(state.chamber.get("oddity", "")) != "JEWELED_LOCK" or state.chamber.has("lock_done"):
		return {}
	for other in living(state):
		if str(other.get("oddity_choice", "")).is_empty():
			return {}
	var picks: Dictionary = state.chamber.get("lock", {})
	var turned: Array = []
	var pried: Array = []
	for id in picks:
		if str(picks[id]) == "lock_pry":
			pried.append(str(id))
		else:
			turned.append(str(id))
	turned.sort()
	pried.sort()
	var card: Dictionary = DeepContent.oddity("JEWELED_LOCK")
	var turn_action: Dictionary = {}
	var pry_action: Dictionary = {}
	for choice in card.get("choices", []):
		match str(choice.get("action", {}).get("kind", "")):
			"lock_turn": turn_action = choice.action
			"lock_pry": pry_action = choice.action
	var out: Dictionary = {"turned": turned, "pried": pried, "outcome": "left", "gains": {}}
	var gem: Dictionary = state.chamber.get("offer", {}).get("stone", {})
	if pried.size() == 1:
		out.outcome = "pried"
		out.by = pried[0]
		var thief: Dictionary = player(state, pried[0])
		if not thief.is_empty() and not gem.is_empty():
			var taken: Dictionary = gem.duplicate(true)
			thief.haul.append(taken)
			thief.stats.stones = int(thief.stats.get("stones", 0)) + 1
			state.records.stones_found = int(state.records.stones_found) + 1
			out.gains[pried[0]] = {"made": [taken.duplicate(true)]}
	elif pried.size() >= 2:
		out.outcome = "cracked"
		var cost: int = int(pry_action.get("hp", 10))
		for id in pried:
			var hurt: Dictionary = player(state, id)
			if hurt.is_empty():
				continue
			var before: int = int(hurt.hp)
			hurt.hp = maxi(1, before - cost)
			out.gains[id] = {"hp_lost": before - int(hurt.hp)}
	elif not turned.is_empty():
		out.outcome = "opened"
		var pay: int = DeepOddities.ore_amount(turn_action, int(state.depth))
		for id in turned:
			var opener: Dictionary = player(state, id)
			if opener.is_empty():
				continue
			var raw: Dictionary = _find_stone(state, opener, streams, 0, "lock")
			opener.haul.append(raw)
			opener.ore = int(opener.get("ore", 0)) + pay
			opener.stats.stones = int(opener.stats.get("stones", 0)) + 1
			state.records.stones_found = int(state.records.stones_found) + 1
			out.gains[id] = {"made": [raw.duplicate(true)], "ore": pay}
	state.rng = DeepRng.save(streams)
	var words: Dictionary = {"opened": "Every key turns together. The lid lifts: a raw stone and %d pyrite each." % DeepOddities.ore_amount(turn_action, int(state.depth)),
		"pried": "%s pries the gem out of the lock, and the box jams shut for everyone else." % str(player(state, str(out.get("by", ""))).get("name", "Someone")),
		"cracked": "%d of you pry at once. The gem cracks in its setting, and the springs bite." % pried.size(),
		"left": "Nobody turns a key. The box stays shut."}
	out.message = str(words[out.outcome])
	for id in state.chamber.get("results", {}):
		var result: Dictionary = state.chamber.results[id]
		if bool(result.get("secret", false)):
			result.message = out.message
			result.erase("secret")
			var gained: Dictionary = out.gains.get(str(id), {})
			result.made = gained.get("made", [])
	state.chamber.lock_done = out
	return out

static func _after_oddity(state: Dictionary, unit: Dictionary, choice: Dictionary, result: Dictionary, event: Dictionary, streams: Dictionary) -> void:
	## What a card's choice did to the room and the party beyond the delver who made it.
	var kind: String = str(choice.get("action", {}).get("kind", "none"))
	## The roof comes down on everyone still digging under it.
	if bool(result.get("fallen", false)):
		var cost: int = int(choice.get("action", {}).get("hp", 12))
		var buried: Array = []
		for other in living(state):
			if str(other.id) == str(unit.id) or not str(other.get("oddity_choice", "")).is_empty():
				continue
			var theirs: Dictionary = state.chamber.get("tries", {}).get(str(other.id), {})
			var hurt: int = 0
			if int(theirs.get("digs", 0)) > 0:
				var before: int = int(other.hp)
				other.hp = maxi(1, before - cost)
				hurt = before - int(other.hp)
			buried.append({"unit": str(other.id), "stones": (theirs.get("pile", []) as Array).size(), "hp_lost": hurt})
			if state.chamber.get("tries", {}).has(str(other.id)):
				state.chamber.tries[str(other.id)].pile = []
			other.oddity_choice = "pass"
			state.chamber.results[other.id] = {"choice": "pass", "message": "The roof comes down. %s" % ("Your pile is buried." if hurt > 0 else "You get clear."),
				"made": [], "lost": [], "changed": [], "dice": [], "hp_lost": hurt}
		event.buried = buried
	## The Dead Man's map: every dark tunnel left in this mine is lit.
	if bool(result.get("map", false)):
		var map: Dictionary = state.get("map", {})
		if not map.is_empty():
			map.lit_to = maxi(int(map.get("lit_to", 0)), int(map.get("to", 0)))
			event.lit_to = int(map.lit_to)
	## One stray to a room: once it follows someone it is not in the snare for anybody else.
	if kind == "stray_free":
		state.chamber.offer.taken_by = str(unit.id)
	## A rest at a Rest Stop rests the pet beside its delver.
	if kind == "heal" and not unit.get("pet", {}).is_empty():
		var healed: int = DeepPets.rest_heal(unit.pet, float(choice.get("action", {}).get("pct", 25)))
		if healed > 0:
			event.pet_healed = healed
	if kind == "heal":
		_oath_heal(state, unit, event)
	## Someone walking away from the Jeweled Lock may be the last pick it was waiting on.
	var opened: Dictionary = _resolve_lock(state, streams)
	if not opened.is_empty():
		event.lock = opened

# --- pets on the run -----------------------------------------------------------------------

static func _feed_pet(state: Dictionary, unit: Dictionary, stone_id: String) -> Dictionary:
	if not bench_open(state):
		return _refuse("not in the middle of a fight")
	var stone: Dictionary = {}
	for carried in unit.get("haul", []):
		if str(carried.get("id", "")) == stone_id:
			stone = carried
	var why: String = DeepPets.feed_refusal(unit, stone)
	if not why.is_empty():
		return _refuse(why)
	DeepOddities.remove_stone(unit, stone_id)
	var fed: Dictionary = DeepPets.feed(unit.pet)
	return {"ok": true, "event": _event(state, "pet_fed", {"unit": unit.id, "stone": stone.duplicate(true), "fed": fed, "pet": (unit.pet as Dictionary).duplicate(true)})}

static func _rename_pet(state: Dictionary, unit: Dictionary) -> Dictionary:
	## Another of the names its kind answers to (a tap on its name).
	var pet: Dictionary = unit.get("pet", {})
	if pet.is_empty():
		return _refuse("you have no pet")
	pet.names_at = int(pet.get("names_at", 0)) + 1
	pet.name = DeepPets.pet_name(str(pet.key), int(pet.names_at))
	return {"ok": true, "event": _event(state, "pet_named", {"unit": unit.id, "name": str(pet.name)})}

static func _pets_into_fight(state: Dictionary, battle: Dictionary) -> void:
	## Every delver's pet stands beside them, its health and numbers in step with this floor.
	var pets: Array = []
	for unit in state.players:
		var pet: Dictionary = unit.get("pet", {})
		if pet.is_empty() or bool(unit.get("downed", false)):
			continue
		DeepPets.rescale(pet, mine_of(state), int(state.depth))
		var fighter: Dictionary = DeepPets.fighter(unit)
		if not fighter.is_empty():
			## It fires at whatever its delver is pointed at.
			var owner: Dictionary = DeepBattle.player(battle, str(unit.id))
			fighter.target = str(owner.get("target", ""))
			pets.append(fighter)
	battle.pets = pets

static func _pets_out_of_fight(state: Dictionary, battle: Dictionary, outcome: String, settle: Dictionary) -> void:
	var gone: Array = []
	for fighter in battle.get("pets", []):
		var owner: Dictionary = player(state, str(fighter.get("owner", "")))
		if owner.is_empty():
			continue
		var back: Dictionary = DeepPets.settle(owner, fighter, int(state.depth), mine_of(state), outcome == "victory")
		if back.is_empty():
			continue
		if bool(back.get("fell", false)):
			gone.append({"unit": str(owner.id), "pet": (owner.pets_lost.back() as Dictionary).duplicate(true)})
			continue
		## What it fetched in the fight comes with the spoils.
		if int(back.get("ore", 0)) > 0:
			owner.ore = int(owner.get("ore", 0)) + int(back.ore)
		for _dig in range(int(back.get("stones", 0))):
			var streams: Dictionary = streams_of(state)
			owner.haul.append(_find_stone(state, owner, streams, 0, "pet"))
			state.rng = DeepRng.save(streams)
		if int(back.get("ore", 0)) > 0 or int(back.get("stones", 0)) > 0:
			if not settle.has("pets"):
				settle.pets = {}
			settle.pets[str(owner.id)] = {"ore": int(back.get("ore", 0)), "stones": int(back.get("stones", 0)), "name": str(back.get("name", ""))}
	if not gone.is_empty():
		settle.pets_fell = gone

# --- the Oath Stone --------------------------------------------------------------------------

static func _oath_of(unit: Dictionary) -> Dictionary:
	## This delver's oath while it binds: sworn, unbroken, not yet kept to the boss.
	var oath: Dictionary = unit.get("run_mods", {}).get("oath", {})
	if oath.is_empty() or bool(oath.get("broken", false)) or bool(oath.get("kept", false)):
		return {}
	return oath

static func _break_oath(state: Dictionary, unit: Dictionary, why: String) -> Dictionary:
	## The vow is broken: the gem loses every carat it gave.
	var oath: Dictionary = _oath_of(unit)
	if oath.is_empty():
		return {}
	oath.broken = true
	oath.why = why
	var stone: Dictionary = DeepOddities.find_stone(unit, str(oath.get("stone_id", "")))
	var lost: int = 0
	if not stone.is_empty() and int(oath.get("gained", 0)) > 0:
		lost = DeepStone.dent(stone, int(oath.gained))
	return {"unit": str(unit.id), "why": why, "lost": lost, "stone_id": str(oath.get("stone_id", ""))}

static func _oath_heal(state: Dictionary, unit: Dictionary, event: Dictionary) -> void:
	if (_oath_of(unit).get("vows", []) as Array).has("no_healing"):
		event.oath_broken = _break_oath(state, unit, "no_healing")

static func _oath_after_fight(state: Dictionary, unit: Dictionary, fighter: Dictionary, outcome: String, turns: int) -> Dictionary:
	## A fight under an oath: broken by what the fight saw, else a carat (a vow) for a win.
	var oath: Dictionary = _oath_of(unit)
	if oath.is_empty():
		return {}
	var vows: Array = oath.get("vows", [])
	var why: String = str(fighter.get("oath_break", ""))
	if why.is_empty() and vows.has("quick") and outcome == "victory" and turns > 3:
		why = "quick"
	if not why.is_empty() and vows.has(why):
		return _break_oath(state, unit, why)
	if outcome != "victory":
		return {}
	var stone: Dictionary = DeepOddities.find_stone(unit, str(oath.get("stone_id", "")))
	if stone.is_empty():
		return {}
	var gained: int = DeepStone.polish(stone, vows.size())
	oath.gained = int(oath.get("gained", 0)) + gained
	return {"unit": str(unit.id), "gained": gained, "total": int(oath.gained), "stone_id": str(oath.stone_id)}

static func _mine_boss_down(state: Dictionary) -> Dictionary:
	## This mine's boss has fallen: an oath kept to here keeps its carats for the run, and a
	## borrowed Birthstone goes back to its delver.
	var out: Dictionary = {}
	for unit in state.players:
		var oath: Dictionary = _oath_of(unit)
		if not oath.is_empty():
			oath.kept = true
			out[str(unit.id)] = {"oath_kept": int(oath.get("gained", 0))}
		if _give_back(unit):
			if not out.has(str(unit.id)):
				out[str(unit.id)] = {}
			out[str(unit.id)].birthstone_back = true
	return out

static func _give_back(unit: Dictionary) -> bool:
	## A Birthstone worn since a Delver Coming Up goes back, and the delver's own comes home.
	var borrowed: Dictionary = unit.get("borrowed", {})
	if borrowed.is_empty():
		return false
	var own: Dictionary = borrowed.get("own", {})
	unit.birthstone = (own.get("birthstone", {}) as Dictionary).duplicate(true)
	unit.birthstone_key = str(own.get("birthstone_key", ""))
	if str(own.get("birthstone_of", "")).is_empty():
		unit.erase("birthstone_of")
	else:
		unit.birthstone_of = str(own.birthstone_of)
	unit.passive = (own.get("passive", {"kind": "none"}) as Dictionary).duplicate(true)
	unit.erase("borrowed")
	return true
