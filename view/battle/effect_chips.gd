extends RefCounted
## Every lasting effect on a player or a creature, as a chip: a mark, a number, a color
## that says whether it helps or hurts, and a sentence that says exactly what it does.
##
## The sim keeps these as loose fields (statuses, block, buried sockets, stolen dice, a
## Double Down that came up empty, a Shrine's blessing). This gathers them in one place so
## every screen that shows a unit shows the same effects the same way.

const GemIcons = preload("res://view/gems/gem_icons.gd")
const Tips = preload("res://view/ui/tips.gd")
const Plates = preload("res://view/ui/plates.gd")

const GOOD := Color("6fe3b0")
const BAD := Color("ff7a6b")
## A creature's meddling, as its moves are inked (creature_look.gd INK.meddle).
const MEDDLE := Color("c9a9ff")

## What each creature's trick does, in rules words, with the mark it is shown by.
const GIMMICKS: Dictionary = {
	"steal_high_die": ["die", "Latcher", "Its Latch takes one of your dice away for the next turn."],
	"split_on_big_hit": ["copy", "Splits", "A single blow of 40% of its health or more splits it in two. Many small blows kill it."],
	"block_from_high": ["shield", "Hardens", "Each turn its block rises to match the party's highest die."],
	"steal_gold": ["coin_fall", "Thief", "Steals up to 3 pyrite with every hit, and drops all of it when it dies."],
	"gift_rerolls": ["reroll", "Lantern", "Its light gives you an extra reroll each turn, and every player loses 1 HP whenever anyone rerolls (cannot down a player)."],
	"poison_immune": ["drop", "Unpoisonable", "Poison cannot touch it."],
	"cloud_socket": ["cloud", "Fogger", "Fogs one of your sockets each turn. Hit it to clear the fog."],
	"reflect_zero_resonance": ["prism", "Mirror-hide", "When hit at Resonance 0 or 1, throws half that damage back at every player."],
	"bury_socket": ["rampart", "Buries", "Buries one of your sockets in rubble each turn: that gem cannot fire."],
	"mirror_last_gem": ["copy", "Mirror", "Adds half the party's strongest last turn, up to 6 damage, shared across its dice."],
	"roll_for_you": ["die", "Roller", "On odd turns it rolls your dice for you, and you get no rerolls."],
	"regrow": ["heart", "Regrows", "Heals 3 at the end of every turn."]}

## The traits the deeper mines' creatures carry (docs/BESTIARY.md), in the same words. A
## trait with a number says it with %d; `aura` is spelled out from its statuses.
const TRAITS: Dictionary = {
	"steadfast": ["shield_burst", "Steadfast", "Stun, Bound, and Clouded last half as long on it, and it cannot be stunned two actions in a row."],
	"sturdy": ["rampart", "Sturdy", "No single hit takes more than %d%% of its health off it."],
	"backlash": ["bolt", "Backlash", "While it lives, every gem that fires costs its owner 1 health."],
	"flee": ["hourglass", "Flees", "After its %d%s action it leaves the fight with everything it stole."],
	"rising": ["flame", "Rising", "Deals %d%% more than the action before, every action."],
	"escalate": ["sword", "Escalating", "Its damage goes up by %d for every action it takes in this phase."],
	"spikes": ["caltrop", "Bristling", "Has %d Spikes up every time it acts: anything that hits it is hit back."],
	"regen_with_escorts": ["heart", "Fed", "While any of its escorts stands, it heals %d at the end of every turn."],
	"regenerating": ["heart", "Regenerating", "It heals %d at the end of every turn."],
	"shielded_by_escorts": ["shield", "Shielded", "While any of its escorts stands, it takes %d%% less from every hit."],
	"regrow_escorts": ["copy", "Regrows its escorts", "A dead escort grows back %d actions later, unless all of them die within %d turns of each other."],
	"reroll_drain": ["drop", "Costly light", "Each reroll anyone spends costs every player %d health."],
	"reroll_scorch": ["flame", "Burning light", "Each reroll anyone spends Scorches every player %d."],
	"punish_straight": ["die", "Shatters straights", "Anyone whose hand holds a straight has their highest die locked for the next turn."],
	"drops_stone": ["star", "Hoard", "Drops a raw stone when it dies."],
	"carat_cap": ["gem", "Weighs every gem", "While it stands no gem counts for more than %d carats."],
	"resonance_damp": ["cross_out", "Dampening", "While it lives your gems ring for %d%% less Resonance."],
	"color_strength": ["prism", "Feeds on color", "The first time it sees each color of gem fire, it gains 1 Strength."],
	"waterlogged": ["drop", "Waterlogged", "The first time it dies, it gets back up at half its health."],
	"hydra": ["copy", "Many heads", "Every %d%% of its health you take cuts a head off (one die fewer). As it next acts, every cut head grows back as two, up to six."],
	"countdown_reset": ["hourglass", "Held back", "Any turn the party takes %d%% of its health, its countdown starts again."],
	"taunt": ["magnet", "Gravity", "While it stands, gems aimed at one creature hit it instead. Gems that hit every creature are not bent."],
	"acid_armour": ["drop", "Acid Armor", "Whoever hits it takes %d Poison for every hit."],
	"reroll_all": ["reroll", "Paradox", "Every reroll throws the whole bowl again."],
	## W4 and W3 (November 13, 2026): a blow that costs its thrower, and the Wardens' dice rules,
	## pinned by a face until its next action. Jagged wears its own serrated mark (December 9,
	## 2026): the barb it wore read as Thorns, Spikes and a caltrop.
	"jagged": ["jagged_edge", "Jagged", "Every blow it takes costs whoever threw it %d health. No block stops it, and it never takes your last point."],
	## The named traits of November 18, 2026 (DeepContent.REMEMBERED_TRAITS): what the Rift rolls,
	## a Champion carries and a boss takes as it rises.
	"venomous": ["drop", "Venomous", "Its damaging faces also lay Poison: a quarter of the damage, 5 at most. A face that already lays Poison lays twice as much."],
	"molten": ["flame", "Molten", "Its damaging faces also lay Burn: a quarter of the damage, 5 at most. A face that already lays Burn lays twice as much."],
	"wrathful": ["sword", "Wrathful", "Every blow it takes gives it %d Strength for the fight."],
	"leeching": ["heart", "Leeching", "It heals for the health its blows take off you. What you block does not feed it."],
	"numb_low": ["low", "Low dice out", "Until its next action your dice showing %d or less count for nothing."],
	"numb_high": ["high", "High dice out", "Until its next action your dice showing %d or more count for nothing."],
	"numb_small": ["die", "Small dice out", "Until its next action your smallest dice count for nothing. A bowl all of one size keeps its last die."],
	"set_toll": ["pair", "Mirrored dice", "Until its next action every throw costs you %d health for each die that matches another."],
	"aura": ["cloud", "Aura", "While it lives, every player is %s."]}

## The colour each named trait's chip, phase name and title card are drawn in: the colours its
## look on the body uses (view/creatures/creature_wear.gd TRAIT_COLORS), lifted where one of
## those is too dark to read as text.
const NAMED_TONES: Dictionary = {"steadfast": Color("9aa6c0"), "sturdy": Color("b8b0a6"), "split_on_big_hit": Color("c9a9ff"), "jagged": Color("9fe0ff"),
	"venomous": Color("9ad35a"), "molten": Color("ff8a2a"), "wrathful": Color("ff5a4a"), "leeching": Color("d0344e")}

static func trait_tone(key: String) -> Color:
	return NAMED_TONES.get(key, Color("c8a8ff"))

static func bars_entry(foe: Dictionary) -> Dictionary:
	## A boss that has to be beaten more than once (DeepCreatures.rises_for), once its bars
	## are shown: which bar it is on, and what the next one gives it. {} for anything else.
	var bars: int = int(foe.get("bars", 1))
	var bar: int = int(foe.get("bar", 1))
	if bars <= 1 or not (bool(foe.get("bars_shown", false)) or bar > 1):
		return {}
	var said: String = "Its last phase."
	var rises: Array = foe.get("rises", [])
	if not rises.is_empty():
		var next: Dictionary = rises[0]
		var called: String = str(next.get("name", ""))
		said = "When its health runs out it stays on 1 health, and on its next action it gets back up at full health with everything on it shed. Next, %s: %s" % [
			called if not called.is_empty() else DeepCreatures.bar_title(bar).to_lower(), DeepCreatures.rise_words(next)]
	return entry("trait_bars_%d" % bar, "heart", "Phase %d of %d" % [bar, bars], false, "Phase %d of %d" % [bar, bars], said.strip_edges(), Color("ff8f7a"), -1, "trait")

static func trait_entry(key: String, value: Variant) -> Dictionary:
	## One trait as a chip. Traits the older gimmick table already names use its words.
	if GIMMICKS.has(key):
		var g: Array = GIMMICKS[key]
		return entry("trait_" + key, str(g[0]), str(g[1]), false, str(g[1]), str(g[2]), trait_tone(key), -1, "trait")
	if not TRAITS.has(key):
		return entry("trait_" + key, "spark", key.capitalize(), false, key.capitalize(), "", Color("c8a8ff"), -1, "trait")
	var t: Array = TRAITS[key]
	var text: String = str(t[2])
	var shown: String = ""
	var number: int = int(value) if (value is int or value is float) else 0
	match key:
		"aura":
			var parts: Array = []
			if value is Dictionary:
				for status in value:
					parts.append("%s %d" % [str(status).capitalize(), int(value[status])])
			text = text % (", ".join(parts) if not parts.is_empty() else "afflicted")
		"flee":
			text = text % [number, _ordinal_suffix(number)]
			shown = str(number)
		"regrow_escorts":
			text = text % [number, number]
		"numb_low", "numb_high", "set_toll":
			## A Warden's dice rule says its line or its price, not a bare number (W3).
			text = text % number
			shown = {"numb_low": "≤%d", "numb_high": "≥%d", "set_toll": "−%d"}[key] % number
		_:
			if text.contains("%d"):
				text = text % number
				shown = ("%d%%" % number) if text.contains("%") and key in ["sturdy", "rising", "shielded_by_escorts", "resonance_damp", "hydra", "countdown_reset"] else str(number)
	## On a plate the chip says the trait's name, and its number after it when it has one.
	return entry("trait_" + key, str(t[0]), (str(t[1]) + (" " + shown if not shown.is_empty() else "")), false, str(t[1]), text, trait_tone(key), -1, "trait")

static func _ordinal_suffix(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "th"
	return {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")

## The statuses that count down a stack a turn: their chip wears a bar of the turns it has
## left (DeepUi.capsule chips, docs/UI_REDO.md). Everything else lasts the fight, or until
## something is done about it, and wears a ghost bar so every chip stands on one baseline.
const COUNTS_DOWN: Array = ["poison", "stun", "curse", "dulled", "festering", "scorched", "burn", "regeneration", "dread", "clouded", "reflect", "retain", "combo_breaker"]

static func entry(key: String, glyph: String, value: String, good: bool, title: String, text: String, tone: Color = Color(0, 0, 0, 0), turns: int = -1, span: String = "fight") -> Dictionary:
	## One effect as a chip reads it. `turns` is how many turns it has left (-1 for no clock);
	## `span` is "fight" or "run" (a run-long blessing wears gold).
	return {"key": key, "glyph": glyph, "value": value, "good": good, "title": title, "text": text,
		"tone": tone if tone.a > 0.0 else (GOOD if good else BAD), "turns": turns, "span": span}

static func clocked(chip: Dictionary, turns: int) -> Dictionary:
	chip.turns = turns
	return chip

static func for_player(unit: Dictionary, battle: Dictionary = {}) -> Array:
	var out: Array = []
	if unit.is_empty():
		return out
	if bool(unit.get("downed", false)):
		out.append(entry("downed", "skull", "", false, "Down", "Out of the fight until someone revives you."))
	var block: int = int(unit.get("block", 0))
	if block > 0:
		out.append(entry("block", "shield", DeepUi.number(block), true, "Block", "Soaks %s hit damage. At turn start, Retain can preserve some; the rest falls away." % DeepUi.number(block), DeepUi.BLOCK))
	var statuses: Dictionary = unit.get("statuses", {})
	out.append_array(_statuses(statuses, false, int(battle.get("creature_damage_pct", 100)), unit))
	var buried: int = unit.get("buried", []).size()
	if buried > 0:
		out.append(entry("buried", "rampart", str(buried), false, "Buried", "%s buried in rubble: %s cannot fire until the rubble clears (the count on the socket says when)." % [DeepUi.plural(buried, "socket"), "that gem" if buried == 1 else "those gems"]))
	var clouded: int = unit.get("clouded", []).size()
	if clouded > 0:
		out.append(entry("clouded", "cloud", str(clouded), false, "Clouded", "%s fogged: %s cannot fire until the fog lifts (the count on the socket says when) or you hit the creature that clouded it." % [DeepUi.plural(clouded, "socket"), "that gem" if clouded == 1 else "those gems"]))
	var stolen: int = int(unit.get("stolen_dice", 0))
	if stolen > 0:
		out.append(entry("stolen", "die", "−%d" % stolen, false, "Dice taken", "You roll %s next turn." % DeepUi.plural(stolen, "die fewer", "dice fewer")))
	var gripped: int = unit.get("gripped", {}).size() if unit.get("gripped", null) is Dictionary else 0
	if gripped > 0:
		out.append(entry("gripped", "die", "−%d" % gripped, false, "In a claw", "%s held by a Cave Crayfish: %s out of every throw until the crayfish is hurt." % [DeepUi.plural(gripped, "die", "dice"), "it sits" if gripped == 1 else "they sit"], Color("8fd0e8")))
	var locked: Array = unit.get("hand", []).filter(func(r: Dictionary) -> bool: return bool(r.get("lock_next", false)) or bool(r.get("locked_by_foe", false)))
	if not locked.is_empty():
		var now: bool = locked.any(func(r: Dictionary) -> bool: return bool(r.get("locked_by_foe", false)))
		out.append(entry("locked", "die", str(locked.size()), false, "Locked dice", ("%s came up as last turn and cannot be rerolled." if now else "%s will come up next turn exactly as it shows now, and cannot be rerolled.") % DeepUi.plural(locked.size(), "die", "dice")))
	var dread: int = int(statuses.get("dread", 0))
	if dread > 0:
		out.append(entry("dread", "thorn", str(dread), false, "Dread", "Next turn your whole bowl rolls %s smaller." % DeepUi.plural(dread, "size"), Color(0, 0, 0, 0), dread))
	var fired: int = int(unit.get("fired_count", 0))
	if not battle.is_empty() and DeepBattle.living(battle.get("enemies", [])).any(func(f: Dictionary) -> bool: return DeepCreatures.has_trait(f, "backlash")):
		out.append(entry("backlash", "bolt", "−%d" % fired if str(battle.get("phase", "")) == "resolving" and fired > 0 else "", false, "Backlash",
			"Every gem that fires costs you 1 health while it lives (never your last).", Color("ff8ad8")))
	## A Warden's dice rules this turn (W3): the dice that count for nothing, and a Hall of Mirrors.
	if not battle.is_empty():
		out.append_array(dice_rules(unit, battle))
	## The hot streak High Roller earned last turn, being ridden now.
	var streak: int = clampi(int(unit.get("streak", 0)), 0, 3)
	if streak > 0:
		var named: Array = [["Heating Up", "Last turn's crowns earned a reroll more this turn."], ["Hot Streak", "Last turn's crowns put a Gambler's die in this throw."],
			["On Fire", "Last turn's crowns doubled the Resonance High Roller reads this turn."]][streak - 1]
		out.append(entry("streak", "flame", "×2" if streak >= 3 else "", true, str(named[0]), str(named[1]), Color("ff7a2f")))
	## The Changing Face: the other face from last turn's pays double, and more as the run goes on.
	if str(unit.get("passive", {}).get("kind", "")) == "free_flip" and not str(unit.get("last_face", "")).is_empty():
		var pays: int = 2 + int(unit.get("change", 0))
		var shown: String = "Cruel" if str(unit.last_face) == "odd" else "Kind"
		var other: String = "Kind" if shown == "Cruel" else "Cruel"
		out.append(entry("change", "flip", "×%d" % pays, true, "The Changing Face",
			"Last turn Motley showed the %s Face. The %s Face this turn pays ×%d; the same face again starts over." % [shown, other, pays],
			Color("6fe08a") if other == "Kind" else Color("ff6fae")))
	var gifts: int = int(unit.get("granted_rerolls", 0))
	if gifts > 0:
		out.append(entry("gifts", "reroll", "+%d" % gifts, true, "Extra rerolls", "%s more next turn." % DeepUi.plural(gifts, "reroll")))
	## What the Gambler has riding. It has already left his bank, so the chip says both what
	## winning gives back and what a Bust would cost him.
	var pot: int = int(unit.get("pot", 0))
	if pot > 0:
		out.append(entry("pot", "coins", str(pot), true, "The pot",
			"%d Pyrite on the table. Win the fight and it all comes back; Bust and it is gone, and half of it comes out of you (%d damage)." % [pot, pot / 2],
			DeepUi.ACCENT))
	var amplify: float = float(unit.get("amplify", 1.0))
	if amplify > 1.001:
		out.append(entry("amplify", "bolt", "×%.1f" % amplify, true, "Amplified", "The next gem to fire hits ×%.1f as hard." % amplify))
	var cut_bonus: int = int(unit.get("cut_step_bonus", 0))
	if cut_bonus > 0 and str(battle.get("phase", "")) == "resolving":
		out.append(entry("cut", "cut", "+%d" % cut_bonus, true, "Sharpened", "The next gem is judged %s better." % DeepUi.plural(cut_bonus, "Cut step")))
	if bool(unit.get("nullify_next", false)):
		out.append(entry("nullify", "cross_out", "", false, "Came up empty", "Double Down lost: the next gem does nothing."))
	var quality: int = int(unit.get("quality_bonus", 0))
	if quality > 0:
		out.append(entry("quality", "star", "+%d" % quality, true, "Good Prospects", "Stones found when this fight is won roll at +%.1f luck, and are %d%% likelier to turn up at all." % [float(quality) / 10.0, quality / 2], DeepUi.ACCENT))
	## A gem raised mid-fight is not a chip here: the rail draws the raised ranks on the gem
	## itself, where the player is already looking, and it grows to the carat it now counts as.
	out.append_array(for_run(unit))
	return out

static func rule_move(foe: Dictionary, trait_key: String) -> Dictionary:
	## The creature's move that pins this dice rule (W3: Low Ceiling, Jam, High Water, Hall of
	## Mirrors), for a chip or a badge to name it and wear its face mark.
	for move in DeepCreatures.moves_for(foe):
		for effect in move.get("effects", []):
			if effect is Dictionary and str(effect.get("kind", "")) == "pin_trait" and str(effect.get("trait", "")) == trait_key:
				return move
	return {}

static func dice_rules(unit: Dictionary, battle: Dictionary) -> Array:
	## The rules a Warden or boss holds over the player's dice right now (W3, November 13, 2026),
	## one chip each, named after the face that set it: the dice it numbs, or the toll it takes.
	var out: Array = []
	var rule: Dictionary = DeepBattle.numbing(battle)
	var numbed: Dictionary = {}
	for roll in unit.get("hand", []):
		if roll.has("numb"):
			numbed[str(roll.numb)] = int(numbed.get(str(roll.numb), 0)) + 1
	for part in [["small", "small", "numb_small", "die"], ["low", "low_by", "numb_low", "low"], ["high", "high_by", "numb_high", "high"]]:
		if not rule.has(str(part[0])):
			continue
		var foe: Dictionary = DeepBattle.enemy(battle, str(rule[str(part[1])]))
		var named: String = str(rule_move(foe, str(part[2])).get("name", "Its rule"))
		var count: int = int(numbed.get(str(part[0]), 0))
		var what: String = {"small": "Your smallest dice count for nothing this turn. A bowl all of one size keeps its last die.",
			"low": "Your dice showing %d or less count for nothing this turn. Reroll them to bring them up." % int(rule.get("low", 0)),
			"high": "Your dice showing %d or more count for nothing this turn. Reroll them to bring them down." % int(rule.get("high", 0))}[str(part[0])]
		out.append(entry("numb_" + str(part[0]), str(part[3]), "%d out" % count if count > 0 else "", false, named,
			"%s (%s): %s They count again when it acts, or the moment it falls." % [named, str(foe.get("name", "a Warden")), what], MEDDLE))
	var toll: int = 0
	var toller: Dictionary = {}
	for foe in DeepBattle.living(battle.get("enemies", [])):
		if DeepCreatures.trait_value(foe, "set_toll", 0) > 0:
			toll += DeepCreatures.trait_value(foe, "set_toll", 0)
			toller = foe
	if toll > 0:
		var named: String = str(rule_move(toller, "set_toll").get("name", "Hall of Mirrors"))
		out.append(entry("set_toll", "pair", "−%d" % toll, false, named,
			"%s (%s): every throw this turn costs you %d health for each die that matches another (never your last). Five different values cost nothing." % [named, str(toller.get("name", "a Warden")), toll], MEDDLE))
	return out

static func for_run(unit: Dictionary) -> Array:
	## What a player carries through the whole run, not just one fight.
	var out: Array = []
	var sparkle: int = clampi(int(unit.get("sparkle", 0)), 0, DeepRules.SPARKLE_MAX_STACKS)
	if sparkle > 0:
		out.append(entry("sparkle", "spark", "%d/100" % sparkle, true, "Sparkle", "Your next stone find spends all %d Sparkle to be luckier: +%s luck, %s a point each. Maximum 100; carries between fights." % [sparkle, str(snappedf(float(sparkle) * DeepRules.SPARKLE_LUCK, 0.01)), str(DeepRules.SPARKLE_LUCK)], DeepUi.ACCENT, -1, "run"))
	var shrine: String = str(unit.get("run_mods", {}).get("shrine", ""))
	if not shrine.is_empty():
		out.append(entry("shrine", "star", "+1 ct", true, "Shrine blessing", "For the rest of the run, every gem that fires on %s gains 1 carat." % shrine.replace("_", " "), DeepUi.ACCENT, -1, "run"))
	return out

static func for_enemy(foe: Dictionary, battle: Dictionary = {}) -> Array:
	var out: Array = []
	var block: int = int(foe.get("block", 0))
	if block > 0:
		out.append(entry("block", "shield", DeepUi.number(block), false, "Block", "Soaks %s hit damage. When the enemy side acts, Retain can preserve some; the rest falls away." % DeepUi.number(block), DeepUi.BLOCK))
	## For a creature the colors flip: what helps it is bad for the party.
	for chip in _statuses(foe.get("statuses", {}), true):
		out.append(chip)
	## A boss whose bar has run out: on its last point until it gets back up (DeepBattle._stand).
	if bool(foe.get("fallen", false)):
		out.append(entry("fallen", "heart", "Cannot die this turn", false, "Cannot die this turn", "Its health has run out. Nothing takes its last point now: on its next action it gets back up at full health and sheds everything on it.", Color("e8ebf5")))
	if bool(foe.get("burrowed", false)):
		out.append(entry("burrowed", "rampart", "", true, "Burrowed", "Under the floor: it cannot be targeted until its next action. Your gems hit another creature instead, or wait."))
	var drinking: Array = foe.get("absorb", [])
	if not drinking.is_empty():
		var names: Array = drinking.map(func(c: Variant) -> String: return str(DeepContent.color(str(c)).get("name", str(c).capitalize())))
		var tone: Color = Color("#" + str(DeepContent.color(str(drinking[0])).get("hue", "c8a8ff")))
		out.append(entry("absorb", "prism", " · ".join(names), true, "Drinking " + " and ".join(names),
			"%s gems do it no damage, and what they would give their owner (block, healing, Ward) goes to it instead. It drinks afresh when it next acts." % " and ".join(names), tone))
	var reflect: int = int(foe.get("reflect", 0))
	if reflect > 0:
		out.append(entry("reflect", "prism", "%d%%" % reflect, true, "Refracting", "Until its next action, %d%% of every blow it takes goes back at every player." % reflect, Color("c8b8ff")))
	var mirror: int = int(foe.get("mirror", 0))
	if mirror > 0:
		out.append(entry("mirror", "copy", str(mirror) if mirror > 1 else "", true, "Mirror", "The next blow on it goes back whole at whoever threw it." if mirror == 1 else "The next %d blows on it go back at whoever threw them." % mirror, Color("c8b8ff")))
	var charge: int = DeepCreatures.charge_turns(foe)
	if charge > 0:
		var gathering: Dictionary = foe.get("charging", {})
		var words: String = "Winding up %s: it lets go in %s." % [str(gathering.get("name", "a blow")), DeepUi.plural(charge, "action")]
		if bool(gathering.get("store", false)):
			words += " It throws back everything dealt to it meanwhile (%d so far)." % int(gathering.get("stored", 0))
		if int(gathering.get("guard_pct", 0)) > 0:
			words += " It takes %d%% less while it gathers." % int(gathering.guard_pct)
		if int(gathering.get("cancel_pct", 0)) > 0:
			words += " Taking %d%% of its health off it meanwhile cancels the charge." % int(gathering.cancel_pct)
		out.append(entry("charging", "bolt", str(charge), true, "Charging", words, Color("ffe27a"), charge))
	var empowered: int = int(foe.get("empowered", 0))
	if empowered > 0:
		out.append(entry("empowered", "sword", "+%d%%" % empowered, false, "Empowered", "Its next attack deals %d%% more." % empowered))
	var rally: int = int(foe.get("rally_bonus", 0))
	if rally > 0:
		out.append(entry("rally", "sword", "+%d" % rally, false, "Rallied", "Deals %d more with every blow this turn." % rally))
	var swell: int = int(foe.get("swell", 0))
	if swell > 0:
		out.append(entry("swell", "drop", str(swell), false, "Swollen", "Its burst will poison every player for %d when it dies." % swell, DeepUi.POISON))
	var held: int = foe.get("held_gems", []).size()
	var taken: int = foe.get("held_gems", []).filter(func(h: Dictionary) -> bool: return not str(h.get("unit", "")).is_empty()).size()
	if held > 0:
		var said: String = "%s taken off the party's rails. Kill it to get %s back." % [DeepUi.plural(taken, "gem"), "it" if taken == 1 else "them"] if taken > 0 else ""
		if held > taken:
			said = ("%s of its own. " % DeepUi.plural(held - taken, "gem") + said).strip_edges()
		if DeepCreatures.moves_for(foe).any(func(m: Dictionary) -> bool: return m.get("effects", []).any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "exhibit")):
			said += " It can fire every one of them as its own."
		out.append(entry("held_gems", "gem", str(held), false, "Holding gems", said, DeepUi.ACCENT))
	var flee: int = DeepCreatures.trait_value(foe, "flee", 0)
	if flee > 0:
		var left: int = maxi(0, flee - int(foe.get("turns_acted", 0)))
		out.append(entry("fleeing", "hourglass", str(left), false, "Leaving", "It flies off with everything it stole after %s." % DeepUi.plural(left, "more action"), Color("ffb05a"), left))
	for move in DeepCreatures.moves_for(foe):
		if str(move.get("trigger", {}).get("kind", "")) == "every_nth_turn":
			var wait: int = DeepCreatures.next_nth_in(foe, move)
			out.append(entry("nth_" + str(move.get("name", "")), "hourglass", str(wait), false, str(move.get("name", "")) + " coming", "%s fires in %s." % [str(move.get("name", "")), DeepUi.plural(wait, "action")], Color("ffb05a"), wait))
		elif str(move.get("trigger", {}).get("kind", "")) == "countdown":
			var left: int = DeepCreatures.countdown_in(foe, move)
			var words: String = "%s fires %s." % [str(move.get("name", "")), "on its next action" if left <= 1 else "in %s" % DeepUi.plural(left, "action")]
			if DeepCreatures.has_trait(foe, "countdown_reset"):
				words += " A turn that takes %d%% of its health starts the count again." % DeepCreatures.trait_value(foe, "countdown_reset", 10)
			out.append(entry("count_" + str(move.get("name", "")), "hourglass", str(left), false, str(move.get("name", "")) + " coming", words, Color("ffb05a"), left))
	var cut: int = int(foe.get("heads_cut", 0))
	if cut > 0:
		out.append(entry("heads_cut", "copy", "−%d" % cut, true, "Heads cut", "%s cut off. As it next acts %s grow back: %d new %s." % [DeepUi.plural(cut, "head"), "it will" if cut == 1 else "they will", cut * 2, "head" if cut * 2 == 1 else "heads"], Color("d8a6ef")))
	if bool(foe.get("risen", false)):
		out.append(entry("risen", "drop", "", true, "Risen", "It has already got back up once. The next killing blow keeps it down.", Color("8fd0e8")))
	if not str(foe.get("echo_of", "")).is_empty():
		out.append(entry("echo", "copy", "", false, "Echo", "A Rift echo of %s: its health, dice, and moves over again." % str(DeepContent.creature(str(foe.echo_of)).get("name", foe.echo_of)), Color("c8b8ff")))
	if not str(foe.get("escort_of", "")).is_empty():
		out.append(entry("escort", "copy", "", false, "Escort", "It came with the creature it stands beside.", Color("c8b8ff")))
	if not str(foe.get("champion", "")).is_empty():
		out.append(entry("champion", "star", "", false, "Champion", "A Hazard tier's elite, with a trait of its own: %s." % str(foe.champion), Color("ffb05a")))
	if not str(foe.get("remembered", "")).is_empty():
		out.append(entry("remembered", "crown", "", false, "Remembered", "The Rift remembers it from a mine above, with one trait more: %s." % DeepContent.trait_name(str(foe.remembered)), Color("c8b8ff")))
	var downgrade: int = int(foe.get("dread_turns", 0))
	if downgrade > 0:
		out.append(entry("dread", "thorn", str(downgrade), true, "Dread", "All its dice are %d tiers smaller (minimum d2). One stack wears off after each action phase." % downgrade, Color(0, 0, 0, 0), downgrade))
	var clouded: int = int(foe.get("statuses", {}).get("clouded", 0))
	if clouded > 0:
		var moves: Array = DeepCreatures.moves_for(foe)
		var index: int = mini(int(foe.get("clouded_move", -1)), moves.size() - 1)
		var skill: String = str(moves[index].get("name", "One ability")) if index >= 0 else "One ability"
		out.append(entry("clouded", "cloud", str(clouded), true, "Clouded", "%s is disabled for %s. Reapplication extends its duration." % [skill, DeepUi.plural(clouded, "action phase")], Color(0, 0, 0, 0), clouded))
	var bound: int = int(foe.get("stolen_dice", 0))
	if bound > 0:
		out.append(entry("bound", "broken_chain", "−%d" % bound, true, "Bound", "Its next action rolls %s, even if that leaves none." % DeepUi.plural(bound, "die fewer", "dice fewer")))
	var upgrade: int = int(foe.get("dice_upgrade", 0))
	if upgrade > 0:
		out.append(entry("upgrade", "die", "+%d" % upgrade, false, "Larger dice", "Dice raised %d tiers for this fight (maximum d100)." % upgrade))
	var gold: int = int(foe.get("stolen_gold", 0))
	if gold > 0:
		out.append(entry("gold", "coin_fall", str(gold), false, "Stolen pyrite", "It carries %d of your pyrite. Kill it to get it back." % gold, DeepUi.ORE))
	if bool(foe.get("warden", false)) and int(foe.get("phase", 0)) > 0:
		out.append(entry("phase", "crown", "%d" % (int(foe.phase) + 1), false, "Enraged phase", "Hurt below its threshold, it fights with a new set of moves."))
	## Everything it is, as traits: its old-style trick and the newer kinds alike.
	var traits: Dictionary = DeepCreatures.traits_for(foe) if foe.has("key") else ({str(foe.gimmick): true} if not str(foe.get("gimmick", "")).is_empty() else {})
	var keys: Array = traits.keys()
	keys.sort()
	for key in keys:
		## A Flee is already its own countdown chip above (Leaving, with the actions left).
		if str(key) == "flee":
			continue
		## Waterlogged is spent once it has risen (the Risen chip above says so).
		if str(key) == "waterlogged" and bool(foe.get("risen", false)):
			continue
		if str(key) == "poison_immune" and GIMMICKS.has("poison_immune"):
			out.append(trait_entry("poison_immune", true))
		elif not str(key) in ["gift_rerolls"] or not (traits.has("reroll_drain") or traits.has("reroll_scorch")):
			out.append(trait_entry(str(key), traits[key]))
	return out

static func for_battle(battle: Dictionary) -> Array:
	## The fight itself: the creatures grow vicious if it drags on. Shown as pills beside the
	## count of creatures, so the value is the pill's words, not a bare number: the warning
	## wears the flame it turns into, and the hourglass stays the turn count's own.
	var out: Array = []
	var turn: int = int(battle.get("turn", 1))
	var enrage_turn: int = DeepBattle.enrage_turn(battle)
	var step: int = DeepBattle.enrage_step(battle)
	if turn >= enrage_turn:
		var extra: int = step * (turn - enrage_turn + 1)
		out.append(entry("enrage", "flame", "Enraged +%d" % extra, false, "Enraged", "The fight has dragged on: every creature hit deals %d more damage, and more each turn." % extra))
	elif turn >= enrage_turn - 3:
		out.append(entry("enrage_soon", "flame", "Enrage in %d" % (enrage_turn - turn), false, "Enrage coming", "In %s the creatures enrage and hit harder every turn." % DeepUi.plural(enrage_turn - turn, "turn"), Color("ffb05a")))
	## The deep Rift: a share of every creature blow gets past Block (`DeepDescent.chip_pct`).
	var chip: int = int(battle.get("chip_pct", 0))
	if chip > 0:
		out.append(entry("chip", "shield", "%d%% past Block" % chip, false, "Past Block",
			"Down here %d%% of every creature blow gets past your Block, and more the deeper you go. Block takes the rest." % chip, Color("ff8a6a")))
	return out

static func _statuses(statuses: Dictionary, on_enemy: bool, weight: int = 100, unit: Dictionary = {}) -> Array:
	var out: Array = _status_entries(statuses, on_enemy, weight, unit)
	for chip in out:
		if COUNTS_DOWN.has(str(chip.key)):
			chip.turns = int(statuses.get(str(chip.key), 0))
	return out

static func _status_entries(statuses: Dictionary, on_enemy: bool, weight: int = 100, unit: Dictionary = {}) -> Array:
	## `weight` is what a creature's Poison and Burn carry on a player here (the mine's weight
	## on its blows, `DeepBattle.tick_amount`): the chip shows what the next round hurts for.
	var out: Array = []
	var poison: int = int(statuses.get("poison", 0))
	if poison > 0:
		var hurts: int = poison if on_enemy or unit.is_empty() else DeepBattle.weighed_stacks(unit, "poison", poison, weight)
		var heavier: String = "" if hurts == poison else " (%s stacks; what the creatures put on you is weighted by how hard they hit here)" % DeepUi.number(poison)
		out.append(entry("poison", "drop", DeepUi.number(hurts), on_enemy, "Poison", "Loses %s HP at the end of the turn%s, then a stack less each turn." % [DeepUi.number(hurts), heavier], DeepUi.POISON))
	var stun: int = int(statuses.get("stun", 0))
	if stun > 0:
		out.append(entry("stun", "stun", str(stun), on_enemy, "Stunned", ("Skips its next action phase." if on_enemy else "Your rail does not fire next time it would.") + (" (%d)" % stun if stun > 1 else ""), Color("ffe27a")))
	var curse: int = clampi(int(statuses.get("curse", 0)), 0, DeepRules.CURSE_MAX_STACKS)
	if curse > 0:
		out.append(entry("curse", "eye", str(curse), on_enemy, "Cursed", "Deals %d%% less hit damage (minimum zero) and takes %d%% more. Maximum 10 stacks; loses one at turn end." % [curse * DeepRules.CURSE_PERCENT, curse * DeepRules.CURSE_PERCENT] + (" A new enemy application lasts through your next turn." if not on_enemy else ""), Color("c58bff")))
	## Three turns running it could not act (Stun or Bound, however mixed): it shook everything
	## off and acted at once (the owner, November 5), and nothing that would hold it lands again
	## while the count runs down; at 1 it holds through this turn only.
	var breaker: int = int(statuses.get("combo_breaker", 0))
	if breaker > 0:
		out.append(entry("combo_breaker", "shield_burst", str(breaker), not on_enemy, "Combo Breaker",
			"Three turns in a row it could not act, so it shook off every affliction and broke free. Stun, Bound, Clouded, and Dread cannot land on it %s." % ("this turn" if breaker == 1 else "for %s" % DeepUi.plural(breaker, "more turn")), DeepUi.INFO))
	var reflect: int = int(statuses.get("reflect", 0))
	if reflect > 0:
		var pct: int = clampi(int(statuses.get("reflect_pct", 50)), 0, 100)
		out.append(entry("reflect", "flip", str(reflect), not on_enemy, "Reflect", "%s of the next %s a creature lands goes back at whoever threw it; the rest lands. Falls away at your next turn." % ["All" if pct >= 100 else "%d%%" % pct, DeepUi.plural(reflect, "blow")], Color("dfe6ff")))
	## A Bramble's Thorns: Poison for whoever hits its owner. What a plain Bramble laid comes down
	## as their next turn opens (`timed`); what a Flawless one laid lasts the fight.
	var thorns: int = int(statuses.get("thorns", 0))
	if thorns > 0:
		var held: int = mini(thorns, int(unit.get("timed", {}).get("thorns", 0))) if unit.get("timed", null) is Dictionary else 0
		var lasts: String = "Lasts the fight." if held <= 0 else ("Falls away at your next turn." if held >= thorns else "%s of it falls away at your next turn; the rest lasts the fight." % DeepUi.number(held))
		out.append(entry("thorns", "thorn_wreath", DeepUi.number(thorns), not on_enemy, "Thorns",
			"Whoever hits you gains %s Poison for every hit, blocked hits too. %s" % [DeepUi.number(thorns), lasts], DeepUi.POISON))
	var descriptions: Dictionary = {
		"lifeline": ["pulse", "Lifeline", "Taking lethal damage consumes all stacks and restores %d HP. Lasts this fight.", true],
		"ward": ["shield_burst", "Ward", "Prevents the next %d debuffs from landing. Lasts this fight.", true],
		"retain": ["shield", "Retain", "Preserves up to %d unspent Block at the next Block reset, then is consumed.", true],
		"charged": ["bolt", "Charged Battery", "At next turn start, consumes all stacks to gain %d Resonance.", true],
		"marked": ["eye", "Marked", "Every hit of the next gem or move to land takes +%d%% damage; that gem spends every mark, even if Block soaked its hits.", false],
		"regeneration": ["heart", "Regeneration", "Heals %d HP at turn end after Poison, then loses one stack. Cannot revive a downed player.", true],
		"spikes": ["caltrop", "Spikes", "Retaliates for %d hit damage once per attacking gem or ability, including blocked hits. Lasts the fight.", true],
		"envenom": ["drop", "Envenomed", "Every hit that gets past Block also applies %d Poison. Lasts the fight.", true],
		"dulled": ["cut", "Dulled", "Your gems are judged %d Cut steps lower, down to Poor. Loses one stack at turn end.", false],
		"festering": ["drop", "Festering", "Healing you receive is halved. Counts down 1 each turn (%d left).", false],
		"scorched": ["flame", "Scorched", "Block you gain is halved. Counts down 1 each turn (%d left).", false],
		"burn": ["flame", "Burn", "Hurts %d at the end of the turn, block soaking it first, then one less each turn.", false],
		"strength": ["sword", "Strength", "Deals %d more with every blow. Lasts the fight.", true]}
	for key in descriptions:
		var value: int = int(statuses.get(key, 0))
		if value <= 0:
			continue
		var info: Array = descriptions[key]
		var good: bool = bool(info[3]) != on_enemy
		var timing: String = " A new enemy application lasts through your next turn." if key in ["dulled", "festering", "scorched"] and not on_enemy else ""
		var shown: int = DeepRules.sat_mul(value, 25) if key == "marked" else value
		if key == "burn" and not on_enemy and not unit.is_empty():
			shown = DeepBattle.weighed_stacks(unit, "burn", value, weight)
		var said: String = str(info[2]).replace("%d", "%s") % DeepUi.number(shown) + timing
		## One stack loses one Cut step, not "1 Cut steps" (review card X13).
		if key == "dulled" and shown == 1:
			said = said.replace("1 Cut steps", "1 Cut step")
		if key == "retain" and on_enemy:
			said = "Keeps all its block at the next reset." if value >= DeepRules.CEILING else "Preserves up to %s unspent Block at the next reset, then is consumed." % DeepUi.number(value)
		out.append(entry(str(key), str(info[0]), ("all" if key == "retain" and value >= DeepRules.CEILING else DeepUi.number(shown if key == "burn" else value)), good, str(info[1]), said))
	return out

# --- showing them ------------------------------------------------------------------------------

const DockLook = preload("res://view/battle/dock_look.gd")

class TurnBar extends Control:
	## The turns an effect has left, as a row of small leaning segments under (or over) its chip:
	## one lit segment a turn, five at most (the number on the chip says the rest), each 9 x 4 on
	## the desk as the Poster chips have them. An effect with no clock wears a ghost: one dim bar,
	## so chips with and without a clock share a baseline. Centred under the chip's flat top.
	const SEGMENTS: int = 5
	var lit: int = -1
	var tone: Color = DeepUi.MUTED
	## Dark ghost and unlit segments on a light ground (a delver's slab), pale ones on ink.
	var on_field: bool = false
	func _init(width: float) -> void:
		custom_minimum_size = Vector2(width, DeepUi.pt(2) if DeepUi.phone else 4.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func show_turns(turns: int, color: Color) -> void:
		if turns == lit and color == tone:
			return
		lit = turns
		tone = color
		queue_redraw()
	func _draw() -> void:
		## The kit's turns bar (DeepUi.draw_turns): a leaning segment a turn, a ghost for no clock;
		## on the ink of a tag or a tab the ghost is drawn pale so it still shows.
		if lit < 0 and not on_field:
			draw_rect(Rect2(0.0, size.y * 0.25, size.x, maxf(1.0, size.y * 0.5)), Color(DeepUi.LINE_HI, 0.45))
			return
		DeepUi.draw_turns(self, Rect2(Vector2.ZERO, size), lit, tone, SEGMENTS)
	func _slab(x0: float, x1: float, top: float, foot: float, tilt: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + tilt, top), Vector2(x1 + tilt, top), Vector2(x1, foot), Vector2(x0, foot)]), color)

class Chip extends VBoxContainer:
	## One effect (the Poster chip): a flat leaning plate in its family's color (coral for what
	## hurts, green for what helps, gold for what lasts the run, violet for a creature's trait),
	## the effect's own mark and its number in ink on it, and under it the turns it has left
	## (TurnBar; over it on a creature's tag, `bar_top`). Hover, focus or a held finger brings
	## the sentence. It swells when the number changes, so a new poison stack is seen landing.
	var key: String = ""
	var effect: Dictionary = {}
	var plate: PanelContainer
	var _value: Label
	var _mark: TextureRect
	var _bar: TurnBar
	var _last: String = ""
	var _edge: float = 16.0
	## The mark alone, its number said on the hover plate's title instead.
	var marks_only: bool = false
	## On a delver's slab: an ink edge and a hard ink shadow, so a coral chip still reads on red.
	var on_field: bool = false
	func _init(first: Dictionary, edge: float = 16.0, bar_top: bool = false, icons_only: bool = false, field: bool = false) -> void:
		key = str(first.key)
		_edge = edge
		marks_only = icons_only
		on_field = field
		add_theme_constant_override("separation", int(DeepUi.pt(1)) if DeepUi.phone else (1 if edge < 16.0 else 2))
		alignment = BoxContainer.ALIGNMENT_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS
		plate = PanelContainer.new()
		plate.mouse_filter = Control.MOUSE_FILTER_STOP
		plate.focus_mode = Control.FOCUS_ALL
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(plate)
		## Its sentence is a plate that comes up at once (docs/UI_REDO.md), built from the effect
		## as it stands when shown, and built again while it is up if the effect changes.
		Tips.attach(plate, func() -> Control: return Plates.words(plate_title(), str(effect.get("text", "")), "", family(effect)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(maxf(2.0, edge * 0.25)))
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(row)
		_mark = GemIcons.glyph(row, str(first.glyph), edge, DockLook.INK)
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_value = Label.new()
		_value.add_theme_font_override("font", DeepUi.bold_font())
		_value.add_theme_color_override("font_color", DockLook.INK)
		_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.set_text_size(_value, maxi(11, int(round(edge * 0.9))) if not DeepUi.phone else 11)
		row.add_child(_value)
		_bar = TurnBar.new(edge * 1.6)
		## A small chip (a creature's tag) keeps a thinner bar, so a row stays in its tag's room.
		if not DeepUi.phone and edge < 16.0:
			_bar.custom_minimum_size.y = 3.0
		_bar.on_field = on_field
		_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plate.resized.connect(_fit_bar)
		add_child(_bar)
		if bar_top:
			move_child(_bar, 0)
		show_effect(first, false)
	func _fit_bar() -> void:
		## The bar keeps to the plate's flat top, inside its leaning ends.
		var lean: float = _lean()
		_bar.custom_minimum_size.x = maxf(_edge * 0.8, plate.size.x - lean * 2.0)
	func _lean() -> float:
		return DeepUi.pt(3) if DeepUi.phone else 5.0
	func bar_width() -> float:
		## How wide the turns bar is drawn (tests/test_view.gd: the capsule's flat top).
		return _bar.size.x
	func plate_title() -> String:
		## The hover plate's title: the effect's name, and its number when the chip itself does
		## not show it.
		var title: String = str(effect.get("title", ""))
		var value: String = str(effect.get("value", ""))
		return "%s · %s" % [title, value] if marks_only and not value.is_empty() else title
	static func family(of: Dictionary) -> Color:
		## The chip's color says only whether it helps or hurts (or lasts the run); a creature's
		## trait, what it is rather than what is on it, wears violet; block wears its own blue.
		if str(of.get("key", "")) == "block":
			return DockLook.BLOCK
		match str(of.get("span", "fight")):
			"run": return DockLook.GOLD_HI
			"trait": return DockLook.TRAIT
		return DockLook.HP_FILL if bool(of.get("good", false)) else DockLook.DANGER
	func show_effect(now: Dictionary, animate: bool = true) -> void:
		var fam: Color = family(now)
		var look: String = "%s|%s|%s" % [fam.to_html(), str(now.get("glyph", "")), on_field]
		if str(plate.get_meta("look", "")) != look:
			plate.set_meta("look", look)
			var pad_x: float = (DeepUi.pt(4) if DeepUi.phone else maxf(6.0, _edge * 0.5)) if not marks_only else DeepUi.pt(3) if DeepUi.phone else 5.0
			## The kit's chip plate (DeepUi.chip_style): flat in its family's tone, 5 px leaning ends.
			## On a delver's slab it takes an ink edge and a hard ink shadow, so a coral chip reads on red.
			var style: DeepUi.PosterBox = DeepUi.chip_style(fam, pad_x / (1.5 if DeepUi.phone else 1.0), DeepUi.pt(1) if DeepUi.phone else (1.0 if _edge < 16.0 else 2.0))
			style.lean = _lean()
			if on_field:
				style.shadow = DockLook.INK
				style.depth = DeepUi.pt(1.5) if DeepUi.phone else 3.0
				style.line = DockLook.INK
				style.line_width = 1.5
			plate.add_theme_stylebox_override("panel", style)
			var ink: Color = DeepUi.chip_ink(fam)
			_value.add_theme_color_override("font_color", ink)
			_mark.texture = GemIcons.texture(str(now.glyph), GemIcons.baked_size(_edge * 1.5))
			_mark.modulate = ink
		effect = now
		## An engine tooltip never changes while it is up; the plate is built again in place,
		## so 'In 3 turns' does not stay over a chip that has counted down to 1.
		var said: String = "%s\n%s" % [str(now.title), str(now.text)]
		if str(plate.get_meta("said", "")) != said:
			plate.set_meta("said", said)
			Tips.refresh(plate)
		_bar.show_turns(int(now.get("turns", -1)), fam)
		set_value(str(now.value), animate)
	func set_value(value: String, animate: bool = true) -> void:
		_value.text = value
		_value.visible = not value.is_empty() and not marks_only
		if animate and value != _last:
			DeepUi.pulse(plate, 1.35, 0.4)
		_last = value

class More extends VBoxContainer:
	## The chip that stands for the effects past a row's room: "+N" on paper, and the rest of them
	## on its plate, on a hover, the focus or a held finger.
	var plate: PanelContainer
	var rest: Array = []
	var _said: Label
	func _init(edge: float) -> void:
		add_theme_constant_override("separation", int(DeepUi.pt(1)) if DeepUi.phone else 3)
		mouse_filter = Control.MOUSE_FILTER_PASS
		plate = PanelContainer.new()
		plate.mouse_filter = Control.MOUSE_FILTER_STOP
		plate.focus_mode = Control.FOCUS_ALL
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plate.add_theme_stylebox_override("panel", DockLook.lean_box(DockLook.PAPER, DeepUi.pt(3) if DeepUi.phone else 5.0,
			DeepUi.pt(4) if DeepUi.phone else maxf(6.0, edge * 0.5), DeepUi.pt(1) if DeepUi.phone else 2.0, DockLook.INK, DeepUi.pt(1.5) if DeepUi.phone else 3.0))
		add_child(plate)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size.y = edge
		plate.add_child(row)
		_said = Label.new()
		_said.add_theme_font_override("font", DeepUi.bold_font())
		_said.add_theme_color_override("font_color", DockLook.INK)
		_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.set_text_size(_said, maxi(11, int(round(edge * 0.9))) if not DeepUi.phone else 11)
		row.add_child(_said)
		## The same room under it a chip's turns take, so it stands on their baseline.
		var under := Control.new()
		under.custom_minimum_size = Vector2(1, DeepUi.pt(2) if DeepUi.phone else 4.0)
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(under)
		Tips.attach(plate, func() -> Control: return _plate())
	func show_hidden(left: Array) -> void:
		rest = left
		_said.text = "+%d" % left.size()
		Tips.refresh(plate)
	func _plate() -> Control:
		var box: VBoxContainer = Plates.plate(320.0)
		Plates.head(box, "%s more" % DeepUi.plural(rest.size(), "effect"), "the rest of what is on you", DeepUi.PAPER)
		for effect in rest:
			var row := DeepUi.hbox(box, 8)
			var fam: Color = Chip.family(effect)
			var mark: TextureRect = GemIcons.glyph(row, str(effect.get("glyph", "spark")), 18.0, fam)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var words := DeepUi.vbox(row, 0)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var value: String = str(effect.get("value", ""))
			DeepUi.label(words, str(effect.get("title", "")) + ((" · " + value) if not value.is_empty() else ""), 13, fam)
			DeepUi.effect_text(words, str(effect.get("text", "")), 12, DeepUi.MUTED)
		return box

class Row extends HFlowContainer:
	## A row of chips that keeps its chips between updates, adds new ones with a pop, pulses the
	## ones whose number moved, and lets go of the ones that ended. With `max_rows` it holds no
	## more rows than that in `room` across: what does not fit is one "+N" chip at the end.
	var edge: float = 16.0
	## Each chip's turns over it rather than under it (a creature's tag: the owner, October 30).
	var bar_top: bool = false
	## The chips as their marks alone, their numbers on the hover plate.
	var marks_only: bool = false
	## On a delver's slab (ink edges and shadows on the chips).
	var ink_on: bool = false
	## How many rows it may take (0: as many as it needs), and how wide they may run.
	var max_rows: int = 0
	var room: float = 0.0
	var _chips: Dictionary = {}
	var _more: More = null
	func _init(chip_edge: float = 16.0, turns_on_top: bool = false) -> void:
		edge = chip_edge
		bar_top = turns_on_top
		add_theme_constant_override("h_separation", int(DeepUi.pt(3)) if DeepUi.phone else 6)
		add_theme_constant_override("v_separation", int(DeepUi.pt(2)) if DeepUi.phone else 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_look(chip_edge: float, icons_only: bool) -> void:
		## The chips at another size, or as marks alone: the ones showing are built again at the
		## next `show_effects`, since a chip is drawn at the size it was made.
		if is_equal_approx(chip_edge, edge) and icons_only == marks_only:
			return
		edge = chip_edge
		marks_only = icons_only
		for key in _chips.keys():
			var old: Variant = _chips[key]
			if old is Node and is_instance_valid(old):
				remove_child(old)
				(old as Node).queue_free()
		_chips.clear()
	func one_row_width() -> float:
		## How wide the chips showing stand side by side in one row.
		var total: float = 0.0
		var count: int = 0
		for child in get_children():
			if child is Control and (child as Control).visible and not child.is_queued_for_deletion():
				total += (child as Control).get_combined_minimum_size().x
				count += 1
		return total + float(get_theme_constant("h_separation")) * float(maxi(0, count - 1))
	func chip_for(key: String) -> Control:
		## The chip showing one effect, for something to fly to or from; null if none shows.
		var chip: Variant = _chips.get(key, null)
		return chip if chip is Control and is_instance_valid(chip) and (chip as Control).is_visible_in_tree() else null
	func show_effects(effects: Array) -> void:
		var present: Dictionary = {}
		var index: int = 0
		for effect in effects:
			var key: String = str(effect.key)
			present[key] = true
			var chip: Chip = _chips.get(key, null)
			if chip == null or not is_instance_valid(chip):
				chip = Chip.new(effect, edge, bar_top, marks_only, ink_on)
				add_child(chip)
				_chips[key] = chip
				DeepUi.pop_in(chip, 0.0, 0.5)
			else:
				chip.show_effect(effect)
			move_child(chip, index)
			index += 1
		for key in _chips.keys():
			if not present.has(key):
				var gone: Chip = _chips[key]
				_chips.erase(key)
				if is_instance_valid(gone):
					var tween := gone.create_tween()
					tween.tween_property(gone, "modulate:a", 0.0, 0.2)
					tween.tween_callback(gone.queue_free)
		_cap(effects)
	func _cap(effects: Array) -> void:
		## Past `max_rows` rows the rest fold into one "+N" chip at the end of the last row.
		if max_rows <= 0 or room <= 0.0:
			if _more != null and is_instance_valid(_more):
				_more.visible = false
			for chip in _chips.values():
				if is_instance_valid(chip):
					(chip as Control).visible = true
			return
		var gap: float = float(get_theme_constant("h_separation"))
		var widths: Array = []
		for effect in effects:
			var chip: Chip = _chips.get(str(effect.key), null)
			widths.append(chip.get_combined_minimum_size().x if chip != null and is_instance_valid(chip) else 0.0)
		var shown: int = _fits(widths, gap, 0.0)
		if shown < effects.size():
			if _more == null or not is_instance_valid(_more):
				_more = More.new(edge)
				add_child(_more)
			## Room for the "+N" itself at the end of the last row.
			var more_w: float = DeepUi.pt(30) if DeepUi.phone else 46.0
			shown = _fits(widths, gap, more_w + gap)
			_more.show_hidden(effects.slice(shown))
			_more.visible = true
			move_child(_more, get_child_count() - 1)
		elif _more != null and is_instance_valid(_more):
			_more.visible = false
		for k in range(effects.size()):
			var chip: Chip = _chips.get(str(effects[k].key), null)
			if chip != null and is_instance_valid(chip):
				chip.visible = k < shown
	func _fits(widths: Array, gap: float, reserve: float) -> int:
		## How many chips, in order, stand in `max_rows` rows of `room`, keeping `reserve` free at
		## the end of the last row.
		var rows: int = 1
		var x: float = 0.0
		for k in range(widths.size()):
			var w: float = float(widths[k])
			var at: float = w if x <= 0.0 else x + gap + w
			var row: int = rows
			if at > room:
				row = rows + 1
				at = w
			if row > max_rows:
				return k
			if row == max_rows and reserve > 0.0 and at + reserve > room:
				return k
			rows = row
			x = at
		return widths.size()
