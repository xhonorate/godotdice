class_name DeepSparring
extends RefCounted
## The Sparring Pit (X2, December 15, 2026; docs/ODDITIES_DEC14.md): a bout at home with one
## creature the player has met in the Bestiary, with the loadout they would take down. No
## rewards and no risk: nothing in the profile changes from it, and it can be left at any
## moment.
##
## A bout is an ordinary run state (`DeepDescent.new_run`) standing in one room with one
## fight, played on the real battle screen by the real battle rules, and marked `spar`:
##   state.spar = {creature, mine, depth, kind, boss, outcome ("" while it is fought), turns}
## The session never saves it (`DeepSession._checkpoint`), the workshop never takes anything
## home from it (`App._spar_*`), and when the fight ends the room is not settled
## (`DeepDescent.step` hands the end here instead of to `_settle_fight`): no pay, no spoils,
## no salvage, no hoard, no records. The creature stays where it fell, the fight on screen,
## until the player goes back to the Bestiary or spars again.

const TITLE: String = "The Sparring Pit"

## Whether a bout could be fought with this creature, and why not: "" when it can.
static func refusal(profile: Dictionary, key: String) -> String:
	if DeepContent.creature(key).is_empty():
		return "there is no such creature"
	if not DeepBestiary.known(profile, key):
		return "you have not met it yet: only a creature in your Bestiary can be sparred"
	var character: String = str(profile.get("current_character", DeepContent.starter_character()))
	if not DeepProfile.unlocked_characters(profile).has(character):
		return "pick a delver first"
	return ""

## Where the creature is met as the bout has it: its home mine (the shallowest it turns up in,
## as the Bestiary files it), at the depth it stands there. A Warden at its landing and a
## final boss on the bottom floor, in its hall; any other at the deepest floor of its home
## mine the player has met it on, kept inside the depths it is drawn at (the first of them
## when it was only ever met elsewhere). {mine, depth, kind ("fight" or "warden"), boss}.
static func place(profile: Dictionary, key: String) -> Dictionary:
	var home: String = DeepBestiary.home(key)
	if home.is_empty() or DeepContent.mine(home).is_empty():
		home = DeepContent.starter_mine()
	var out: Dictionary = {"mine": home, "depth": 0, "kind": "fight", "boss": false}
	var spans: Array = []
	for haunt in DeepBestiary.haunts(key):
		if str(haunt.get("mine", "")) != home:
			continue
		match str(haunt.get("kind", "")):
			"boss":
				out.depth = int(haunt.get("depth", 0))
				out.kind = "warden"
				out.boss = true
			"warden":
				if not bool(out.boss):
					out.depth = int(haunt.get("depth", 0))
					out.kind = "warden"
			"unmade":
				if str(out.kind) == "fight":
					out.depth = maxi(1, int(haunt.get("every", 1)))
					out.kind = "warden"
			"remembered":
				if str(out.kind) == "fight":
					out.kind = "warden"
			"band":
				spans.append([int(haunt.get("from", 1)), int(haunt.get("to", 0))])
	if str(out.kind) == "fight" and not spans.is_empty():
		var met: int = int(DeepBestiary.entry(profile, key).get("mines", {}).get(home, 0))
		var best: int = int(spans[0][0])
		for span in spans:
			var low: int = int(span[0])
			var high: int = int(span[1]) if int(span[1]) > 0 else 9999
			if met >= low and met <= high:
				best = met
		out.depth = best
	if int(out.depth) <= 0:
		out.depth = maxi(1, int(DeepBestiary.entry(profile, key).get("mines", {}).get(home, 1)))
	var bottom: int = DeepContent.mine_bottom(home)
	if bottom > 0:
		out.depth = clampi(int(out.depth), 1, bottom)
	return out

## A new bout: the run state, already in the room with the fight laid out. `member` is the
## workshop's own (App.member): who goes down, wearing what, with which rail and dice.
## `bout` numbers the bouts of a sitting, so the battle screen tells one from the last.
static func new_bout(member: Dictionary, player_id: String, key: String, where: Dictionary, seed_value: int, bout: int = 1) -> Dictionary:
	var entry: Dictionary = {"id": player_id, "name": str(member.get("name", DeepProfile.DEFAULT_NAME)), "character": str(member.get("character", DeepContent.starter_character())),
		"rail": member.get("rail", []), "dice": member.get("dice", []), "birthstone": str(member.get("birthstone", "")),
		"sockets": int(member.get("sockets", DeepProfile.starting_rail_cap())), "insured": false, "seen_rise": member.get("seen_rise", [])}
	var mine_key: String = str(where.get("mine", DeepContent.starter_mine()))
	var state: Dictionary = DeepDescent.new_run({"seed": seed_value, "run_id": "spar%08x" % (absi(seed_value) & 0xffffffff), "mine": mine_key,
		"players": [entry], "boons": false, "keystones": false, "hazard": 0})
	var depth: int = maxi(1, int(where.get("depth", 1)))
	state.spar = {"creature": key, "mine": mine_key, "depth": depth, "kind": str(where.get("kind", "fight")), "boss": bool(where.get("boss", false)), "outcome": "", "turns": 0, "bout": bout}
	state.depth = depth
	state.offers = []
	state.phase = "chamber"
	state.chamber = {"depth": depth, "settled": false}
	var streams: Dictionary = DeepDescent.streams_of(state)
	_lay_out(state, streams, key)
	state.rng = DeepRng.save(streams)
	## The battle screen knows a new fight by the run's fight count: every bout its own.
	state.records.fights = maxi(1, bout)
	return state

static func _lay_out(state: Dictionary, streams: Dictionary, key: String) -> void:
	## The fight, as `DeepDescent._start_fight` lays one out for this creature at this place:
	## the mine's breeding at that depth, a Warden's and a boss's own factors where it is one,
	## and nothing a run's cards or Hazard tier would add.
	var mine: Dictionary = DeepDescent.mine_of(state)
	var depth: int = int(state.depth)
	var warden: bool = str(state.spar.kind) == "warden"
	var scale: Dictionary = DeepDescent.creature_scale(mine, depth, not warden)
	if warden:
		scale.hp = float(scale.hp) * float(mine.get("warden_hp", 1.0))
		scale.damage = float(scale.damage) * float(mine.get("warden_damage", 1.0))
	if bool(state.spar.boss):
		scale.hp = float(scale.hp) * float(mine.get("boss_hp", 1.0))
		scale.damage = float(scale.damage) * float(mine.get("boss_damage", 1.0))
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
		fighters.append(fighter)
	var context: Dictionary = {"depth": depth, "threat": depth, "scale": scale, "elite": false, "warden": warden, "remembered": false, "court": -1,
		"chip_pct": DeepDescent.chip_pct(mine, depth), "bars": 0, "seen_rise": state.get("seen_rise", [])}
	var battle: Dictionary = DeepBattle.begin(fighters, [key], context, streams.dice, streams.creatures)
	battle.spar = true
	state.chamber.battle = battle
	state.chamber.kind = "warden" if warden else "fight"

static func is_bout(state: Dictionary) -> bool:
	return state.get("spar", null) is Dictionary

static func settle(state: Dictionary, outcome: String) -> Dictionary:
	## The fight is over. Nothing is paid, taken, salvaged or written down: the bout only notes
	## how it went, and the room stays as it stands (the chamber is not settled), so the fight
	## stays on screen until the player leaves it. What the event carries for the screen.
	var b: Dictionary = state.chamber.get("battle", {})
	state.spar.outcome = outcome
	state.spar.turns = int(b.get("turn", 1))
	return summary(state)

static func over(state: Dictionary) -> bool:
	return is_bout(state) and not str(state.spar.get("outcome", "")).is_empty()

static func summary(state: Dictionary) -> Dictionary:
	## How the bout went, for its plate: {creature, name, outcome, turns, dealt, taken, hp, max_hp}.
	var spar: Dictionary = state.get("spar", {})
	var b: Dictionary = state.get("chamber", {}).get("battle", {})
	var me: Dictionary = b.get("players", [{}])[0] if not b.get("players", []).is_empty() else {}
	var stats: Dictionary = DeepBattle.stats_of(me) if not me.is_empty() else {}
	var foe: Dictionary = b.get("enemies", [{}])[0] if not b.get("enemies", []).is_empty() else {}
	return {"creature": str(spar.get("creature", "")), "name": str(foe.get("name", DeepContent.creature(str(spar.get("creature", ""))).get("name", ""))),
		"outcome": str(spar.get("outcome", "")), "turns": int(spar.get("turns", 0)), "dealt": int(stats.get("damage", 0)), "taken": int(stats.get("taken", 0)),
		"hp": int(me.get("hp", 0)), "max_hp": int(me.get("max_hp", 0)), "mine": str(spar.get("mine", "")), "depth": int(spar.get("depth", 0))}
