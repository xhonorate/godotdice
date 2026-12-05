extends SceneTree
## Stack boundaries, action timing, previews, and host/guest replay for combat statuses.
var checks: int = 0
var failures: Array = []

func _init() -> void:
	ward()
	dread_and_cloud()
	combo_breaker()
	curse_and_marked()
	retain_and_regeneration()
	charged_and_dulled()
	sparkle_cap()
	spikes()
	cleanse_and_content()
	gem_integrations()
	enemy_integrations()
	print("Statuses: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func setup(key: String = "CAVE_TICK", count: int = 1) -> Dictionary:
	var party: Array = []
	for i in range(count):
		var bowl: Array = []
		for j in range(5):
			bowl.append(DeepDice.make("D6", "p%d_d%d" % [i, j]))
		var unit: Dictionary = DeepBattle.make_player("p%d" % i, "Player", "ARDOR", [], bowl)
		## Rainbow sockets: every gem rings, so these fights count Resonance by the gems alone
		## (only a lit gem rings since November 18, 2026; tests/test_battle.gd reads that).
		unit.sockets = unit.sockets.map(func(_socket: Variant) -> String: return "RAINBOW")
		unit.birthstone = {}
		unit.passive = {}
		unit.hp = 1000
		unit.max_hp = 1000
		party.append(unit)
	var rng: Dictionary = DeepRng.streams(123, ["dice", "creatures"])
	var state: Dictionary = DeepBattle.begin(party, [key], {"depth": 1}, rng.dice, rng.creatures)
	var foe: Dictionary = state.enemies[0]
	foe.hp = 1000
	foe.max_hp = 1000
	foe.block = 0
	foe.dice = [DeepDice.make("D6", "e0_d0", {"faces": [DeepDice.face(1)]})]
	return {"state": state, "rng": rng, "foe": foe, "player": state.players[0]}

func land(f: Dictionary, names: Array) -> void:
	## The creature throws one die for each name, and each lands on that one of its moves (an
	## action die whose every face is that move, docs/CREATURE_DICE.md).
	f.foe.dice = []
	for i in range(names.size()):
		var die: Dictionary = DeepDice.make("D6", "e0_d%d" % i, {"faces": [DeepDice.face(1)]})
		DeepCreatures.dress_face(die.faces[0], DeepCreatures.move_in(DeepCreatures.moves_for(f.foe), str(names[i])))
		f.foe.dice.append(die)

func apply(f: Dictionary, kind: String, amount: int, to_enemy: bool = true) -> Array:
	return DeepBattle._apply(f.state, f.player if to_enemy else f.foe,
		{"kind": kind, "amount": amount, "target": "enemy" if to_enemy else "heroes"}, f.rng.dice)

func turn(f: Dictionary) -> Array:
	var out: Array = [DeepBattle.start_resolution(f.state)]
	while DeepBattle.has_steps(f.state) and out.size() < 200:
		var before: Dictionary = f.state.duplicate(true)
		var event: Dictionary = DeepBattle.step(f.state, f.rng.dice, f.rng.creatures)
		var guest: Dictionary = DeepPatch.apply(before, DeepPatch.diff(before, f.state))
		check(JSON.stringify(guest) == JSON.stringify(f.state), "status state patches identically to a guest")
		out.append(event)
	check(out.size() < 200, "status turn terminates")
	return out

func ward() -> void:
	for key in ["THE_FOREMAN", "THE_REGENT", "THE_DRILL"]:
		check(int(DeepCreatures.make(key, "e", 1, 1).statuses.ward) == 1, "%s starts with one Ward" % key)
	check(int(DeepCreatures.make("CAVE_TICK", "e", 1, 1).statuses.ward) == 0, "ordinary enemies have no default Ward")
	for hostile in DeepRules.DEBUFFS:
		var f: Dictionary = setup()
		apply(f, "ward", 2)
		var before_rng: int = f.rng.dice.state
		var blocked: Dictionary = apply(f, str(hostile), 5)[0]
		check(bool(blocked.get("warded", false)) and int(f.foe.statuses.ward) == 1, "Ward rejects one %s application regardless of potency" % hostile)
		check(f.rng.dice.state == before_rng, "a rejected debuff does not roll random choices")
	var f: Dictionary = setup()
	apply(f, "ward", 500)
	check(int(f.foe.statuses.ward) == 99, "enemy Ward caps at 99")
	apply(f, "ward", 101, false)
	check(int(f.player.statuses.ward) == 99, "player Ward caps at 99")
	f.player.statuses.ward = 1
	apply(f, "poison", 2, false)
	apply(f, "poison", 2, false)
	check(int(f.player.statuses.poison) == 2, "later applications land when Ward runs out")
	f.foe.block = 5
	apply(f, "remove_block", 5)
	apply(f, "damage", 5)
	check(int(f.foe.statuses.ward) == 99 and int(f.foe.hp) == 995, "Ward does not block hits or Block removal")
	## A Clouder's Fog and the Foreman's Bury land on a face now; Ward turns either away, and
	## the socket stays open into the next turn.
	for spec in [["CLOUDER", "Fog"], ["THE_FOREMAN", "Bury"]]:
		var fog: Dictionary = setup(str(spec[0]))
		fog.player.rail[0] = DeepStone.make("STRIKE", 1, 4, 3)
		fog.player.rail[1] = DeepStone.make("GUARD", 1, 4, 3)
		fog.player.statuses.ward = 1
		land(fog, [spec[1]])
		var landed: Array = turn(fog).filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "enemy_move" and str(e.get("move", "")) == str(spec[1]))
		check(not landed.is_empty() and landed[0].effects.any(func(e: Dictionary) -> bool: return bool(e.get("warded", false))), "%s's %s lands and is warded" % spec)
		check(fog.player.clouded.is_empty() and fog.player.buried.is_empty() and fog.player.get("fog", []).is_empty() and fog.player.get("rubble", []).is_empty()
			and int(fog.player.statuses.ward) == 0, "Ward blocks %s socket restriction" % spec[0])
	## No creature is written poison-immune now; the trait is still one a fight can pin on one.
	var immune: Dictionary = setup("VEIN_WRAITH")
	immune.foe.traits.poison_immune = true
	immune.foe.statuses.ward = 1
	check(bool(apply(immune, "poison", 2)[0].get("immune", false)) and int(immune.foe.statuses.ward) == 1, "innate immunity does not waste Ward")

func dread_and_cloud() -> void:
	var f: Dictionary = setup()
	apply(f, "dice_dread", 1)
	apply(f, "dice_dread", 1)
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D3", "two Dread stacks lower d6 two tiers")
	DeepCreatures.finish(f.foe)
	check(int(f.foe.dread_turns) == 1 and str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D4", "each completed action restores one tier")
	DeepCreatures.finish(f.foe)
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D6", "Dread fully restores original dice")
	apply(f, "dice_dread", 100)
	check(str(DeepCreatures.effective_dice(f.foe)[0].shape) == "D2", "Dread can exceed tier count without going below d2")
	f = setup()
	apply(f, "clouded", 2)
	var slot: int = int(f.foe.clouded_move)
	var before_rng: int = f.rng.dice.state
	apply(f, "clouded", 1)
	check(int(f.foe.clouded_move) == slot and int(f.foe.statuses.clouded) == 3 and f.rng.dice.state == before_rng, "reapplying Clouded extends one fixed random skill without rerolling")
	var disabled: String = str(f.foe.moves[slot].name)
	## Two dice: one lands on the clouded move, the other on one that is not.
	var other: String = str(f.foe.moves.filter(func(m: Dictionary) -> bool: return str(m.name) != disabled)[0].name)
	land(f, [disabled, other])
	var before: String = JSON.stringify(f.state)
	DeepBattle.forecast(f.state, "p0")
	check(JSON.stringify(f.state) == before and int(f.foe.clouded_move) == slot, "forecast never rerolls or mutates the clouded ability")
	var events: Array = turn(f)
	var moves: Array = events.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "enemy_move")
	check(moves.size() == 1 and str(moves[0].move) == other, "Clouded disables its selected ability while other qualifying abilities still fire")
	check(int(f.foe.statuses.clouded) == 2, "Clouded loses one duration after the complete enemy action")
	f.foe.statuses.stun = 1
	turn(f)
	check(int(f.foe.statuses.clouded) == 1, "Clouded also expires through a stunned action")
	DeepCreatures.finish(f.foe)
	DeepCreatures.prepare(f.foe)
	check(int(f.foe.clouded_move) == -1 and not f.foe.move_states.has("clouded"), "expired Clouded restores the move")

func combo_breaker() -> void:
	## Three actions running lost to Stun: on the third it sheds everything on it and acts after
	## all, in that same enemy turn; through the party's next turn nothing that would stop it
	## acting lands (Poison and Curse do); and on their second turn a Stun lands again.
	var skips: Callable = func(events: Array) -> Array: return events.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "skip")
	var acted: Callable = func(events: Array) -> bool: return events.any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "enemy_roll")
	var first_of: Callable = func(events: Array, kind: String) -> int:
		for at in range(events.size()):
			if str(events[at].get("kind", "")) == kind:
				return at
		return -1
	for key in ["CAVE_TICK", "THE_FOREMAN"]:
		var f: Dictionary = setup(key)
		f.foe.statuses.ward = 0
		apply(f, "stun", 20)
		apply(f, "poison", 5)
		for i in range(2):
			var events: Array = turn(f)
			check(not acted.call(events), "%s misses stunned turn %d" % [key, i + 1])
			var skipped: Array = skips.call(events)
			check(skipped.size() == 1 and not bool(skipped[0].get("combo_breaker", false)) and not skipped[0].has("acts") and str(skipped[0].get("why", "")) == "stun",
				"%s's skip on turn %d is a plain one: no Combo Breaker, no acts (%s)" % [key, i + 1, str(skipped)])
		## The third: the skip event still comes (the screen floats "Combo Breaker" on it), says
		## why, and says the creature acts; its action follows it in the same turn, opened once.
		var third: Array = turn(f)
		var broke: Array = skips.call(third)
		check(broke.size() == 1 and bool(broke[0].get("combo_breaker", false)) and bool(broke[0].get("acts", false)) and str(broke[0].get("why", "")) == "stun",
			"%s's third skip says Combo Breaker, why stun, and that it acts: %s" % [key, str(broke)])
		check(acted.call(third), "%s breaks free and acts on the third turn" % key)
		check(first_of.call(third, "skip") < first_of.call(third, "enemy_begin") and first_of.call(third, "enemy_begin") < first_of.call(third, "enemy_roll")
			and third.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "enemy_begin").size() == 1,
			"%s: the skip, then one opening, then its dice" % key)
		check(int(f.foe.statuses.get("stun", 0)) == 0 and int(f.foe.statuses.get("combo_breaker", 0)) == 1, "the third stun sheds every Stun and leaves Combo Breaker standing through the party's next turn")
		check(int(f.foe.statuses.get("poison", 0)) == 0, "and the Poison on it is shed with them")
		## The party's next turn: every stopper is turned away, and no Ward is spent on it.
		f.foe.statuses.ward = 1
		check(bool(apply(f, "stun", 100)[0].get("resisted", false)) and int(f.foe.statuses.ward) == 1, "Combo Breaker rejects Stun without spending Ward")
		check(bool(apply(f, "die_steal", 5)[0].get("resisted", false)) and int(f.foe.stolen_dice) == 0 and int(f.foe.statuses.ward) == 1, "and Bound")
		check(bool(apply(f, "clouded", 2)[0].get("resisted", false)) and int(f.foe.statuses.get("clouded", 0)) == 0 and int(f.foe.statuses.ward) == 1, "and Clouded")
		check(bool(apply(f, "dice_dread", 2)[0].get("resisted", false)) and int(f.foe.dread_turns) == 0 and int(f.foe.statuses.ward) == 1, "and Dread")
		f.foe.statuses.ward = 0
		apply(f, "poison", 2)
		apply(f, "curse", 1)
		check(int(f.foe.statuses.get("poison", 0)) == 2 and int(f.foe.statuses.get("curse", 0)) == 1, "Poison and Curse land again straight after")
		check(acted.call(turn(f)), "%s acts on the fourth turn" % key)
		check(int(f.foe.statuses.get("combo_breaker", 0)) == 0, "and the immunity is gone before the party's second turn")
		apply(f, "stun", 1)
		check(int(f.foe.statuses.get("stun", 0)) == 1, "Stun lands again once it is")
		check(not acted.call(turn(f)), "and %s misses the fifth turn to it" % key)
	## Three actions lost to Bound proc it too, and so does a mix of Bound and Stun.
	for order in [["bound", "bound", "bound"], ["bound", "stun", "bound"], ["stun", "bound", "stun"]]:
		var name: String = "/".join(order)
		var g: Dictionary = setup()
		g.foe.statuses.ward = 0
		for i in range(3):
			if str(order[i]) == "bound":
				apply(g, "die_steal", g.foe.dice.size())
			else:
				apply(g, "stun", 1)
			var events: Array = turn(g)
			var skipped: Array = skips.call(events)
			check(skipped.size() == 1 and str(skipped[0].get("why", "")) == str(order[i]), "%s: turn %d is skipped to %s" % [name, i + 1, order[i]])
			check(bool(skipped[0].get("combo_breaker", false)) == (i == 2) and skipped[0].has("acts") == (i == 2), "%s procs Combo Breaker on the third turn only (turn %d)" % [name, i + 1])
			check(acted.call(events) == (i == 2), "%s: the first two actions are lost and the third is taken (turn %d)" % [name, i + 1])
		check(int(g.foe.statuses.get("combo_breaker", 0)) == 1 and int(g.foe.stolen_dice) == 0, "%s leaves Combo Breaker standing and no bound dice" % name)
		check(bool(apply(g, "die_steal", 1)[0].get("resisted", false)) and int(g.foe.stolen_dice) == 0, "Bound is resisted while it stands")
		check(bool(apply(g, "stun", 1)[0].get("resisted", false)) and int(g.foe.statuses.get("stun", 0)) == 0, "and so is Stun")
		check(acted.call(turn(g)) and int(g.foe.statuses.get("combo_breaker", 0)) == 0, "%s: the creature acts on the fourth turn, and then the immunity is gone" % name)
		apply(g, "die_steal", g.foe.dice.size())
		check(int(g.foe.stolen_dice) == g.foe.dice.size(), "Bound lands again")
	var f: Dictionary = setup()
	apply(f, "stun", 2)
	turn(f)
	turn(f)
	turn(f)
	apply(f, "stun", 1)
	turn(f)
	check(int(f.foe.skip_streak) == 1 and int(f.foe.statuses.get("combo_breaker", 0)) == 0, "an ordinary action breaks the streak of lost actions")

func curse_and_marked() -> void:
	var f: Dictionary = setup()
	apply(f, "curse", 2)
	apply(f, "curse", 1, false)
	var shown: Array = DeepCreatures.display_moves(f.foe, [{"effects": [{"kind": "damage", "amount": 100}]}])
	check(DeepRules.amount(shown[0].effects[0].amount, {}) == 80, "enemy damage previews use the same ten-percent Curse penalty")
	var hit: Dictionary = apply(f, "damage", 100)[0]
	check(int(hit.raw) == 108, "outgoing and incoming Curse multiply: 100 × .9 × 1.2")
	hit = apply(f, "damage", 100, false)[0]
	check(int(hit.raw) == 88, "Curse works in both directions")
	apply(f, "curse", 9, false)
	hit = apply(f, "damage", 100)[0]
	check(int(hit.raw) == 0 and int(hit.hp_loss) == 0, "ten Curse stacks reduce outgoing damage to zero")
	DeepBattle._tick(f.state)
	check(int(f.player.statuses.curse) == 9 and int(f.foe.statuses.curse) == 1, "Curse loses one stack rather than clearing")
	for stacks in range(11):
		check(DeepRules.outgoing_damage(100, {"curse": stacks}) == 100 - 10 * stacks, "Curse stack %d reduces outgoing damage by exactly 10%% without float rounding loss" % stacks)
	for to_enemy in [true, false]:
		var capped: Dictionary = setup()
		var target: Dictionary = capped.foe if to_enemy else capped.player
		apply(capped, "curse", 7, to_enemy)
		var application: Dictionary = apply(capped, "curse", 8, to_enemy)[0]
		check(int(target.statuses.curse) == 10 and int(application.curse_after) == 10, "Curse additions cap at ten for either side, including the event")
		apply(capped, "curse", 100, to_enemy)
		check(int(target.statuses.curse) == 10, "reapplication discards excess Curse stacks")
		check(int(apply(capped, "damage", 100, to_enemy)[0].raw) == 200, "ten Curse stacks double incoming damage")
		check(int(apply(capped, "damage", 100, not to_enemy)[0].raw) == 0, "capped Curse prevents outgoing hit damage for either side")
		DeepBattle._tick(capped.state)
		check(int(target.statuses.curse) == 9 and int(apply(capped, "damage", 100, not to_enemy)[0].raw) == 10, "decaying from the cap restores exactly ten percent outgoing damage")
		check(int(apply(capped, "damage", 100, to_enemy)[0].raw) == 190, "nine Curse stacks amplify incoming damage by ninety percent")
	f = setup()
	cast(f, "CURSE", true, [1, 1, 1, 1, 1])
	cast(f, "CURSE", true, [1, 1, 1, 1, 1])
	check(int(f.foe.statuses.curse) == 10, "heavy Flawless Curse and repeat firings respect the stack cap")
	f = setup()
	apply(f, "curse", 2)
	apply(f, "marked", 2)
	check(int(apply(f, "damage", 20)[0].raw) == 36, "Curse's 10-percent modifier combines with Marked's 25-percent modifier")
	f = setup()
	apply(f, "marked", 10)
	hit = apply(f, "damage", 20)[0]
	check(int(hit.raw) == 70 and int(hit.marked_spent) == 10, "10 marks make the next hit 350% of normal")
	check(int(f.foe.statuses.marked) == 10 and int(apply(f, "damage", 20)[0].raw) == 70, "the marks stay on for every blow of the gem that spends them")
	DeepBattle._settle_marks(f.state)
	check(not f.foe.statuses.has("marked") and int(apply(f, "damage", 20)[0].raw) == 20, "and come off once that gem is done")
	apply(f, "marked", 1, false)
	f.player.block = 100
	check(int(apply(f, "damage", 20, false)[0].absorbed) == 25, "player Marked is taken even by a fully blocked hit")
	DeepBattle._settle_marks(f.state)
	check(not f.player.statuses.has("marked"), "and spent with it")
	apply(f, "marked", 2)
	apply(f, "poison", 1)
	DeepBattle._tick(f.state)
	check(int(f.foe.statuses.marked) == 2, "Poison and end-of-turn ticks do not consume Marked")
	var multi: Array = DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 20, "repeat": 3}, f.rng.dice)
	check(multi.map(func(e: Dictionary) -> int: return int(e.raw)) == [30, 30, 30], "every hit of a multi-hit attack takes Marked")
	DeepBattle._settle_marks(f.state)
	cast(f, "ETCH", false, [5, 5, 1, 2, 3])
	var marks_on: int = int(f.foe.statuses.get("marked", 0))
	var flurry: Array = cast(f, "FLURRY", false, [5, 5, 1, 2, 3]).get("effects", []).filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "damage")
	check(marks_on > 0 and flurry.size() > 1 and flurry.all(func(e: Dictionary) -> bool: return int(e.get("marked_spent", 0)) == marks_on) and not f.foe.statuses.has("marked"),
		"an Etch before a Flurry marks every one of its blows, and the gem spends the marks (%d marks, %d blows)" % [marks_on, flurry.size()])

func retain_and_regeneration() -> void:
	var f: Dictionary = setup()
	f.player.block = 20
	apply(f, "retain", 4, false)
	apply(f, "retain", 3, false)
	f.foe.block = 20
	apply(f, "retain", 8)
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(int(f.player.block) == 7 and not f.player.statuses.has("retain"), "Retain stacks and is consumed at player Block reset")
	DeepBattle.start_resolution(f.state)
	while DeepBattle.has_steps(f.state):
		var event: Dictionary = DeepBattle.step(f.state, f.rng.dice, f.rng.creatures)
		if str(event.get("kind", "")) == "enemy_begin":
			break
	check(int(f.foe.block) == 8 and not f.foe.statuses.has("retain"), "enemy Retain survives the enemy-side Block reset")
	DeepBattle._reset_defenses(f.foe)
	check(int(f.foe.block) == 0, "Retain does not persist past its one reset")
	apply(f, "retain", 100)
	check(int(f.foe.statuses.retain) == 100, "a creature's Retain grows with it: no 20-point cap")
	apply(f, "retain", 100, false)
	check(int(f.player.statuses.retain) == 100, "a player's Retain has no cap either (the 20 came off Nov 5 2026)")
	f = setup()
	f.foe.hp = 990
	f.player.hp = 990
	apply(f, "regeneration", 120)
	apply(f, "regeneration", 5, false)
	apply(f, "regeneration", 2, false)
	DeepBattle._tick(f.state)
	check(int(f.foe.hp) == 1000 and int(f.foe.statuses.regeneration) == 119, "uncapped enemy Regeneration clamps healing to max HP and decays one")
	check(int(f.player.hp) == 997 and int(f.player.statuses.regeneration) == 6, "player Regeneration adds stacks and heals at turn end")
	f.player.hp = 1
	apply(f, "poison", 2, false)
	DeepBattle._tick(f.state)
	check(int(f.player.hp) == 0 and bool(f.player.downed), "Regeneration cannot rescue a player killed by the preceding Poison tick")

func charged_and_dulled() -> void:
	var f: Dictionary = setup()
	var skills: Dictionary = DeepContent.section("skills")
	skills.TEST_BATTERY = {"name": "Battery test", "color": "WHITE", "trigger": {"kind": "always"}, "effects": [{"kind": "charged", "amount": 3}]}
	f.player.rail[0] = DeepStone.make("TEST_BATTERY", 1, 4, 3)
	DeepBattle.forecast(f.state, "p0")
	check(not f.player.statuses.has("charged"), "previewing a Charged gem cannot grant live stacks")
	var charged_turn: Array = turn(f)
	check(int(f.player.initial_resonance) == 3 and charged_turn.any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "turn_begin" and e.get("charged", []).size() == 1), "a content-authored Charged gem feeds the following turn's battery event")
	skills.erase("TEST_BATTERY")
	f = setup()
	apply(f, "charged", 80, false)
	apply(f, "charged", 45, false)
	var event: Dictionary = DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(int(f.player.resonance) == 125 and int(f.player.initial_resonance) == 125 and not f.player.statuses.has("charged"), "all uncapped Charged stacks become starting Resonance")
	check(event.charged.size() == 1 and int(event.charged[0].amount) == 125, "turn event supplies the Charged animation amount")
	f.player.rail[0] = DeepStone.make("STRIKE", 1, 4, 3)
	for die in f.player.hand:
		die.value = 6
	var forecast: Dictionary = DeepBattle.forecast(f.state, "p0")
	check(int(forecast.totals.resonance) == 126 and int(f.player.resonance) == 125, "forecast starts with the battery without mutating live Resonance")
	var events: Array = turn(f)
	var fired: Array = events.filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "gem_fire")
	check(int(fired[0].resonance) == 126, "rail start preserves battery charge")
	check(int(f.player.resonance) == 0 and int(f.player.initial_resonance) == 0, "the following turn has no charge left")
	f = setup()
	f.player.rail[0] = DeepStone.make("STRIKE", 1, 4, 3)
	f.player.rank_buff.cut = 20
	apply(f, "dulled", 3, false)
	apply(f, "dulled", 2, false)
	var preview: Dictionary = DeepBattle.forecast(f.state, "p0")
	check(int(preview.sockets[0].cut_step) == 0, "five Dulled stacks guarantee Poor even with excess positive Cut bonuses")
	DeepBattle._tick(f.state)
	check(int(f.player.statuses.dulled) == 4, "Dulled loses one stack per turn")
	f.player.statuses.dulled = 1
	var context: Dictionary = DeepBattle.rail_context(f.state, f.player, 0, {})
	check(int(DeepStone.effective(f.player.rail[0], context).cut_step) == 3, "Dulled subtracts after clamping the normal Cut ladder")

func sparkle_cap() -> void:
	var f: Dictionary = setup()
	f.player.sparkle = 99
	f.player.rail[0] = DeepStone.make("PROSPECT", 1, 4, 3)
	DeepBattle.forecast(f.state, "p0")
	check(int(f.player.sparkle) == 99, "forecasting Prospect cannot grant live Sparkle")
	cast(f, "PROSPECT")
	check(int(f.player.sparkle) == 100, "Prospect reaches the 100 Sparkle cap")
	var firing: Dictionary = cast(f, "PROSPECT", true)
	check(int(f.player.sparkle) == 100 and firing.effects.all(func(e: Dictionary) -> bool: return int(e.get("total", 0)) == 100), "heavy Flawless Prospect applications stay capped, including event totals")
	f.player.sparkle = 0
	DeepBattle._self_effect(f.state, f.player, {"kind": "sparkle", "amount": 150}, 0, -1, false, f.rng.dice)
	check(int(f.player.sparkle) == 100, "one large Sparkle grant also respects the cap")
	DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
	check(int(f.player.sparkle) == 100, "Sparkle is retained through turn boundaries")

func spikes() -> void:
	var f: Dictionary = setup()
	apply(f, "spikes", 7)
	f.foe.block = 100
	var hits: Array = DeepBattle._apply(f.state, f.player, {"kind": "damage", "target": "enemy", "amount": 10, "repeat": 3}, f.rng.dice)
	check(int(f.player.hp) == 993 and hits[0].has("spikes") and not hits[1].has("spikes"), "enemy Spikes retaliates once per multi-hit ability, even against blocked hits")
	apply(f, "damage", 10)
	check(int(f.player.hp) == 986, "a separate attack triggers Spikes again")
	apply(f, "spikes", 150, false)
	apply(f, "marked", 10)
	apply(f, "damage", 10, false)
	check(int(f.foe.hp) == 910 and int(f.foe.statuses.marked) == 10, "uncapped player Spikes respects remaining enemy Block, does not consume Marked or recursively retaliate")
	DeepBattle._reset_defenses(f.player)
	check(int(f.player.statuses.get("spikes", 0)) == 150, "Spikes last the fight: the owner's Block reset leaves them")
	var party: Dictionary = setup("CAVE_TICK", 4)
	party.foe.hp = 1
	party.player.statuses.spikes = 5
	var all: Array = apply(party, "damage", 3, false)
	check(all.size() == 4 and party.state.players.all(func(p: Dictionary) -> bool: return int(p.hp) == 997), "a lethal retaliation still lets the triggering party-wide hit reach every player")
	check(str(party.state.outcome) == "victory", "lethal Spikes settles the battle")

func cleanse_and_content() -> void:
	var f: Dictionary = setup()
	f.foe.statuses = {"poison": 1, "stun": 1, "curse": 1, "marked": 1, "dulled": 1, "clouded": 1, "ward": 2, "regeneration": 4}
	f.foe.dread_turns = 2
	apply(f, "cleanse", 8)
	check(int(f.foe.statuses.ward) == 2 and int(f.foe.statuses.regeneration) == 4, "Cleanse leaves beneficial statuses intact")
	check(int(f.foe.dread_turns) == 0 and not f.foe.move_states.has("clouded"), "Cleanse removes new harmful stacks and restores abilities")
	check(DeepContent.validate().is_empty(), "updated content validates")
	check(int(DeepStone.evaluate(DeepStone.make("CURSE", 1, 4, 3), [{"die_id": "one", "value": 1, "kind": "plain", "top": 6}]).effects[0].amount) == 1, "Curse gem uses stacks instead of old percentage amounts")
	for kind in ["ward", "retain", "charged", "marked", "regeneration", "spikes", "dulled", "clouded"]:
		check(DeepRules.validate_effect({"kind": kind, "amount": 1}, "test").is_empty(), "%s is authorable in content" % kind)

func cast(f: Dictionary, key: String, flawless: bool = false, values: Array = [5, 5, 5, 2, 2]) -> Dictionary:
	## A Rainbow socket: the gem rings plain, so these counts are the gems' own.
	f.player.sockets[0] = "RAINBOW"
	f.player.rail[0] = DeepStone.make(key, 5 if flawless else 1, 4, 5 if flawless else 3)
	for i in range(f.player.hand.size()):
		f.player.hand[i].value = int(values[i])
		f.player.hand[i].held = true
	return DeepBattle.resolve_gem(f.state, f.player, 0, {}, f.rng.dice)

func gem_integrations() -> void:
	for key in ["MIST", "ETCH"]:
		check(DeepForge.skill_pool(DeepContent.mine("RIFT")).has(key), "%s is available in the deepest pool" % key)
		var f: Dictionary = setup()
		cast(f, key, false, [1, 2, 3, 4, 5])
		check(int(f.foe.statuses.get("clouded" if key == "MIST" else "marked", 0)) == 0, "%s requires a pair" % key)
		cast(f, key)
		if key == "MIST":
			check(int(f.foe.statuses.clouded) == 1 and f.foe.move_states.count("clouded") == 1, "Mist disables exactly one enemy ability")
			var slot: int = int(f.foe.clouded_move)
			cast(f, key, true)
			check(int(f.foe.statuses.clouded) in [2, 3] and int(f.foe.clouded_move) == slot, "Flawless Mist applies its base duration to every enemy, retaining an existing slot")
		else:
			check(int(f.foe.statuses.marked) == 2, "Etch applies two Marked without spending them")
			check(int(apply(f, "damage", 20)[0].raw) == 30 and int(apply(f, "damage", 20)[0].raw) == 30, "Etch boosts every blow of the gem that spends it")
			DeepBattle._settle_marks(f.state)
			check(int(apply(f, "damage", 20)[0].raw) == 20, "and nothing after that gem")
			cast(f, key, true)
			check(int(f.foe.statuses.marked) in [2, 4], "Flawless Etch lays its two marks, a heavy one's over again")
		f = setup("THE_FOREMAN")
		cast(f, key)
		check(int(f.foe.statuses.ward) == 0 and int(f.foe.statuses.get("clouded" if key == "MIST" else "marked", 0)) == 0, "opening Ward blocks %s" % key)
	## Five carats and Flawless make Bastion's 10 Retain worth 30 (no cap), and Mend's
	## Regeneration three times what its Flawless line reads.
	## Prism (December 1, 2026): 1 Resonance a different number shown, and Flawless Charged
	## equal to the Resonance it just added, so five different numbers make 5 of each.
	for spec in [["AEGIS", "ward", [1, 2]], ["PRISM", "charged", [5]]]:
		var f: Dictionary = setup("CAVE_TICK", 2)
		var values: Array = [1, 2, 3, 4, 5]
		f.player.hp = 900
		cast(f, str(spec[0]), false, values)
		check(int(f.player.statuses.get(str(spec[1]), 0)) == 0, "%s grants its new buff only when Flawless" % spec[0])
		f.player.block = 0
		f.player.resonance = 0
		f.player.previous_fired = false
		f.player.statuses.poison = 1
		var fired: Dictionary = cast(f, str(spec[0]), true, values)
		check(int(f.player.statuses.get(str(spec[1]), 0)) in spec[2], "Flawless %s applies the scaled %s amount" % [spec[0], spec[1]])
		var party_buff: bool = spec[0] in ["AEGIS", "BASTION"]
		check(int(f.state.players[1].statuses.get(str(spec[1]), 0)) == (int(f.player.statuses.get(str(spec[1]), 0)) if party_buff else 0), "%s uses the intended self/party target" % spec[0])
		check(int(f.player.statuses.poison) == 1, "%s does not retain an old cleanse rider" % spec[0])
		match str(spec[0]):
			"ANCHOR": check(int(f.player.block) == 30, "Anchor keeps base held-dice Block and replaces its old bonus with Spikes")
			"MEND": check(int(f.player.block) == 0 and int(f.player.hp) > 900, "Mend keeps direct healing and replaces its old Block rider")
			"PRISM":
				var added: Array = fired.get("effects", []).filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "resonance")
				check(added.size() == 1 and int(added[0].amount) == 5 and int(f.player.resonance) >= 5, "Prism adds 1 Resonance for each of the five different numbers: %s" % str(added))
				var charge: int = int(f.player.statuses.charged)
				var begin: Dictionary = DeepBattle._begin_turn(f.state, f.rng.dice, f.rng.creatures)
				check(int(f.player.initial_resonance) == charge and int(begin.charged[0].amount) == charge, "Flawless Prism feeds the next turn's battery animation")
	var renewal: Dictionary = setup()
	renewal.player.statuses = {"poison": 2, "curse": 2, "marked": 2}
	cast(renewal, "RENEWAL", false, [1, 2, 3, 4, 5])
	check(int(renewal.player.statuses.poison) == 0 and int(renewal.player.statuses.curse) == 1 and int(renewal.player.statuses.marked) == 2, "Renewal cleanses individual stacks in priority order")

func enemy_integrations() -> void:
	## The golem's Fortify keeps every point of its block through the next reset.
	var golem: Dictionary = setup("QUARTZ_GOLEM")
	land(golem, ["Fortify"])
	turn(golem)
	check(int(golem.foe.statuses.retain) >= DeepRules.CEILING, "Fortify keeps all its block through a real enemy turn")
	var hardened: int = int(golem.foe.block)
	DeepBattle._reset_defenses(golem.foe)
	check(hardened >= 10 and int(golem.foe.block) == hardened, "Fortify carries every point of its block through the next enemy reset: %d" % hardened)
	## The Silt Slime's Engulf poisons, and it never mends itself.
	var slime: Dictionary = setup("SILT_SLIME")
	land(slime, ["Engulf"])
	slime.foe.hp = 990
	turn(slime)
	check(int(slime.foe.hp) == 990 and int(slime.foe.statuses.get("regeneration", 0)) == 0, "the Silt Slime does not regenerate")
	check(int(slime.player.statuses.get("poison", 0)) >= 1, "its Engulf poisons")
	## The Glass Wyrm's Sharpen is Strength, not Spikes: it does not coil.
	var wyrm: Dictionary = setup("GLASS_WYRM")
	land(wyrm, ["Sharpen"])
	turn(wyrm)
	check(int(wyrm.foe.statuses.get("spikes", 0)) == 0 and int(wyrm.foe.statuses.get("strength", 0)) == 1, "the Glass Wyrm's Sharpen raises Strength and no Spikes")
	## The Foreman's Shore Up is block it keeps, never Ward or bigger dice.
	var foreman: Dictionary = setup("THE_FOREMAN")
	land(foreman, ["Shore Up", "Shore Up"])
	turn(foreman)
	check(int(foreman.foe.statuses.ward) == 1 and int(foreman.foe.dice_upgrade) == 0, "Shore Up neither replenishes Ward nor upgrades dice")
	check(int(foreman.foe.block) >= 24 and int(foreman.foe.statuses.get("retain", 0)) >= DeepRules.CEILING, "two Shore Ups stack their block and keep it: %d" % int(foreman.foe.block))
	## The Vein Wraith's Wail goes through block for its number, at every player.
	var wail: Dictionary = setup("VEIN_WRAITH", 2)
	land(wail, ["Wail"])
	for unit in wail.state.players:
		unit.block = 30
	var wailed: Array = turn(wail).filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "enemy_move" and str(e.get("move", "")) == "Wail")
	var piercing: int = int(DeepCreatures.move_in(DeepContent.creature("VEIN_WRAITH").moves, "Wail").effects[0].amount)
	check(wailed.size() == 1 and wailed[0].effects.size() == 2 and wailed[0].effects.all(func(e: Dictionary) -> bool: return int(e.get("hp_loss", 0)) == piercing and int(e.get("absorbed", 0)) == 0),
		"a Wail hits every player for %d through block: %s" % [piercing, str(wailed[0].effects if not wailed.is_empty() else [])])
	check(wail.state.players.all(func(p: Dictionary) -> bool: return int(p.statuses.get("marked", 0)) == 0), "it does not mark the party")
	## A fresh Curse (the Amethyst Wyrm's Hex; the Regent's Splinter until November 13, 2026) or Dulled (the Drill's Grind) lasts through the
	## player turn after it, Ward turns it away, and it decays without being reapplied.
	for spec in [["AMETHYST_WYRM", "curse", "Hex", "Mirror"], ["THE_DRILL", "dulled", "Grind", "Bore"]]:
		var key: String = str(spec[0])
		var f: Dictionary = setup(key, 2)
		var kind: String = str(spec[1])
		land(f, [spec[2]])
		f.state.players[1].statuses.ward = 1
		turn(f)
		check(int(f.player.statuses.get(kind, 0)) == 1, "%s's fresh %s survives to the next player turn" % [key, kind])
		check(int(f.state.players[1].statuses.get(kind, 0)) == 0 and int(f.state.players[1].statuses.ward) == 0, "Ward protects one player from %s" % key)
		check(f.player.hand.size() == 5, "%s leaves the player's dice intact" % key)
		f.player.rail[0] = DeepStone.make("STRIKE", 1, 4, 3)
		if kind == "dulled":
			check(int(DeepBattle.forecast(f.state, "p0").sockets[0].cut_step) == 3, "%s reduces the next rail's effective Cut" % key)
		else:
			f.foe.block = 0
			check(int(apply(f, "damage", 20)[0].raw) == 18 and int(apply(f, "damage", 20, false)[0].raw) == 22, "a fresh Curse changes both outgoing and incoming damage by ten percent next turn")
		f.player.rail[0] = null
		# Reapplication must not indefinitely postpone decay of an existing stack.
		turn(f)
		check(int(f.player.statuses.get(kind, 0)) == 1, "%s reapplication still decays one existing stack" % key)
		land(f, [spec[3]])
		turn(f)
		check(int(f.player.statuses.get(kind, 0)) == 0, "%s expires after a full affected turn without reapplication" % kind)
