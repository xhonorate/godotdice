class_name DeepOddities
extends RefCounted
## Oddities: the crafting gambles a chamber can hold, and the cards of the rooms where dice
## are worked.
##
## An oddity is a card with two to four choices. Each choice carries an action from the
## fixed list below and shows its odds on the card. A card with a `room` belongs to a chamber
## of that kind (a smithy, a carver) and is never drawn at random. Dice are only ever worked
## here, never bought or swapped: made a size bigger or smaller, their faces raised or lowered. `apply()` resolves one player's choice
## against their own stones and dice; it never touches another player. Every roll comes
## from the oddities RNG stream. Besides the stones it made and the ids it took, a result
## names the stones it changed and the dice it made or changed, so a screen can show them.

const ACTIONS: Array = ["none", "reroll_cut", "reroll_clarity", "push_clarity", "remove_inclusion", "fuse", "geode_buy", "etch", "pattern", "material", "reset",
	"trade_up", "shrine", "idol", "echo_stone", "collector_sell", "collector_buy", "heal", "ore",
	"appraise", "acid_appraise", "tumble", "upsize", "downsize", "temper", "raise_face", "lower_face", "pry", "chips", "wishing_well", "hollow",
	"polish", "chisel", "max_hp",
	## December 15, 2026 (docs/ODDITIES_DEC14.md): Fool's Bones, the Cracked Roof, a Stray, the
	## Jeweled Lock, the Oath Stone, a Delver Coming Up, and the Dead Man's Kit's map.
	"bones", "dig", "take_pile", "stray_free", "stray_treat", "lock_turn", "lock_pry", "oath", "delver_swap", "delver_trade", "map", "kit_all"]
## The carver's chisel (review card M3): the chance in a hundred that it breaks on each cut,
## first cut first, when the card does not say. Past the list's end it always breaks.
const CHISEL_BREAKS: Array = [30, 40, 50, 60, 100]
const SIZES: Array = DeepDice.TIERS
## The fewest dice the Hollow leaves anybody with, unless its card says otherwise.
const HOLLOW_LEAST_DICE: int = 3
## Actions the room has to lay something out before anybody chooses: the Collector's case is
## rolled when the chamber opens, and the Idol's grip is rolled the first time it is pulled.
const OFFERS: Array = ["collector_buy", "geode_buy", "pattern", "etch", "material", "stray_free", "lock_pry", "oath", "delver_swap"]
## Fool's Bones: the six faces in order (the room's piece draws the same marks).
const BONES_FACES: Array = ["stone", "ore", "carat", "die", "max_hp", "void"]
## The finds of a dig under the Cracked Roof, by how many times this delver has dug.
const ROOF_FINDS: Array = ["chips", "raw", "heavy", "read", "choose"]
## The Jeweled Lock's picks: these choices wait for the whole party (DeepDescent).
const LOCK_KINDS: Array = ["lock_turn", "lock_pry"]

static func validate(def: Variant) -> Array:
	if not def is Dictionary:
		return ["must be an object"]
	var errors: Array = []
	if str(def.get("name", "")).is_empty():
		errors.append("needs a name")
	if def.has("room") and not str(def.room) in DeepDescent.CARD_ROOMS:
		errors.append("unknown room " + str(def.room))
	var choices: Variant = def.get("choices", null)
	if not choices is Array or choices.size() < 2 or choices.size() > 4:
		errors.append("needs between two and four choices")
		return errors
	for index in range(choices.size()):
		var choice: Variant = choices[index]
		if not choice is Dictionary:
			errors.append("choice %d must be an object" % (index + 1))
			continue
		if str(choice.get("id", "")).is_empty():
			errors.append("choice %d needs an id" % (index + 1))
		var action: Variant = choice.get("action", null)
		if not action is Dictionary or not str(action.get("kind", "")) in ACTIONS:
			errors.append("choice %d has an unknown action" % (index + 1))
		## Only the better work's words carry upgrade marks (`**`, DeepContent.UPGRADE_MARK).
		for field in ["label", "text"]:
			if str(choice.get(field, "")).contains(DeepContent.UPGRADE_MARK):
				errors.append("choice %d: only improved words carry upgrade marks" % (index + 1))
		## The better work a Smith's Voucher or a lucky bench gives (DeepDescent.room_choices):
		## words and an action of its own, every upgrade mark opened and closed.
		if choice.has("improved"):
			var better: Variant = choice.improved
			if not better is Dictionary or str(better.get("label", "")).is_empty() or str(better.get("text", "")).is_empty():
				errors.append("choice %d: improved needs a label and a text" % (index + 1))
			elif not better.get("action", null) is Dictionary or not str(better.action.get("kind", "")) in ACTIONS:
				errors.append("choice %d: improved has an unknown action" % (index + 1))
			else:
				for field in ["label", "text"]:
					if str(better.get(field, "")).count(DeepContent.UPGRADE_MARK) % 2 != 0:
						errors.append("choice %d: improved %s leaves an upgrade mark open" % [index + 1, field])
	return errors

static func find_stone(player: Dictionary, stone_id: String) -> Dictionary:
	## A stone anywhere the player has it: the bag, a socket, or riding one.
	for stone in player.get("haul", []):
		if str(stone.get("id", "")) == stone_id:
			## A Geode is only carried: nothing down here can be done to one, so none is found.
			return stone if not DeepStone.is_geode(stone) else {}
	for stone in DeepStone.rail_stones(player):
		if str(stone.get("id", "")) == stone_id:
			return stone
	return {}

static func remove_stone(player: Dictionary, stone_id: String) -> bool:
	var haul: Array = player.get("haul", [])
	for index in range(haul.size()):
		if str(haul[index].get("id", "")) == stone_id:
			haul.remove_at(index)
			return true
	var rail: Array = player.get("rail", [])
	for index in range(rail.size()):
		if rail[index] is Dictionary and str(rail[index].get("id", "")) == stone_id:
			rail[index] = null
			return true
	var riders: Array = player.get("riders", [])
	for socket in range(riders.size()):
		if not riders[socket] is Array:
			continue
		for at in range(riders[socket].size()):
			if riders[socket][at] is Dictionary and str(riders[socket][at].get("id", "")) == stone_id:
				riders[socket].remove_at(at)
				return true
	return false

static func replace_stone(player: Dictionary, stone_id: String, with: Dictionary) -> bool:
	## Another stone put exactly where this one sits: its place in the bag, its socket, or its
	## seat riding one; the stone it replaces is gone. False when the player has no such stone.
	var haul: Array = player.get("haul", [])
	for index in range(haul.size()):
		if str(haul[index].get("id", "")) == stone_id:
			haul[index] = with
			return true
	var rail: Array = player.get("rail", [])
	for index in range(rail.size()):
		if rail[index] is Dictionary and str(rail[index].get("id", "")) == stone_id:
			rail[index] = with
			return true
	var riders: Array = player.get("riders", [])
	for socket in range(riders.size()):
		if not riders[socket] is Array:
			continue
		for at in range(riders[socket].size()):
			if riders[socket][at] is Dictionary and str(riders[socket][at].get("id", "")) == stone_id:
				riders[socket][at] = with
				return true
	return false

static func find_die(player: Dictionary, die_id: String) -> Dictionary:
	for die in player.get("dice", []):
		if str(die.get("id", "")) == die_id:
			return die
	for die in player.get("bag_dice", []):
		if str(die.get("id", "")) == die_id:
			return die
	return {}

static func hollow_refusal(stone: Dictionary, player: Dictionary = {}) -> String:
	## Why the Hollow cannot make this stone Void, or "". A gem from the bag goes onto the
	## rail, so it must be one the rail can take: one of each skill (`rail_duplicate`).
	if stone.is_empty() or DeepStone.is_birthstone(stone) or DeepStone.is_geode(stone):
		return "choose one of your gems"
	if not bool(stone.get("appraised", false)):
		return "nobody has appraised it yet"
	if DeepStone.is_slotless(stone):
		return "it takes no socket already"
	if not player.is_empty():
		return DeepDescent.rail_duplicate(player, stone)
	return ""

static func hollow_least(action: Dictionary) -> int:
	return maxi(1, int(action.get("least_dice", HOLLOW_LEAST_DICE)))

static func hollow_host(player: Dictionary, stone: Dictionary) -> int:
	## The socket a gem made Void out of the bag rides: the first with a gem set in it, so it
	## has something to fire after, else the first that will take it; -1 when none will.
	var rail: Array = player.get("rail", [])
	for filled in [true, false]:
		for index in range(rail.size()):
			if (rail[index] is Dictionary) == filled and DeepDescent.socket_refusal(player, stone, index).is_empty():
				return index
	return -1

# --- what a card's work can be done to -------------------------------------------------------
##
## The card's screen greys out a piece of work with nothing to take (descent_screen.gd asks
## these), and the draw at an oddity asks the same of the whole party: a card nobody could do
## a thing at is drawn again, so a room behind "Something odd" is never only a "Leave it".

static func carried(player: Dictionary, loose_only: bool = false) -> Array:
	## Every stone the player has to hand: the bag, then the rail with its riders unless only
	## the loose ones are asked for. Never a sealed Geode: nothing down here can be done to
	## one (read, sold, worked on, thrown in a well).
	var out: Array = player.get("haul", []).filter(func(s: Dictionary) -> bool: return not DeepStone.is_geode(s))
	if not loose_only:
		out.append_array(DeepStone.rail_stones(player))
	return out

static func work_refusal(action: Dictionary, item: Dictionary, player: Dictionary = {}, offer: Dictionary = {}) -> String:
	## Why this die or this stone cannot take this piece of work, or "". A d2 cannot be filed
	## any smaller and a stone nobody has read has no cut to draw again: neither should be
	## offered and then refused. `offer` is what the room laid out (the anvil's pattern).
	match str(action.get("kind", "")):
		"upsize":
			return resize_refusal(item, 1)
		"downsize":
			return resize_refusal(item, -1)
		"raise_face", "chisel":
			## The chisel has no ceiling, and neither does a face: any die with a face takes it.
			return "" if not item.get("faces", []).is_empty() else "it has no faces to raise"
		"polish":
			## Only a gem set in a socket takes the cloth, and not one as heavy as stones come.
			return DeepDescent.polish_refusal(player, item) if not player.is_empty() else ""
		"lower_face":
			for f in item.get("faces", []):
				if str(f.get("kind", "plain")) != "blank" and int(f.get("value", 0)) > 1:
					return ""
			return "every face is already as low as it goes"
		"reroll_cut", "reroll_clarity", "push_clarity", "collector_sell", "tumble", "fuse":
			if str(action.get("kind", "")) == "collector_sell" and DeepStone.known_fragile(item):
				return "fragile stones cannot be sold"
			if not bool(item.get("appraised", false)):
				return "nobody has appraised it yet"
			if DeepStone.knot_held(player, item):
				return "a Knot cannot leave its socket"
			## The oven's own rule (push_clarity): a stone at the end of the ladder has nowhere to go.
			if str(action.get("kind", "")) == "push_clarity":
				var was: int = int(item.get("clarity", DeepContent.clear_index()))
				if DeepForge.stepped_clarity(was, maxi(1, int(action.get("steps", 1)))) == was:
					return "it is as far from Clear as the ladder goes"
			## A recut that only ever comes out better (the Gemcutter's better work) has nothing
			## to give a stone already cut as well as stones are.
			if str(action.get("kind", "")) == "reroll_cut" and bool(action.get("better", false)) and int(item.get("cut", 0)) >= DeepContent.cuts().size() - 1:
				return "its Cut is already as good as they come"
			return ""
		"wishing_well", "trade_up", "echo_stone":
			## These take a stone as it is: rough or read, it makes no difference to them.
			if DeepStone.knot_held(player, item):
				return "a Knot cannot leave its socket"
			## The well's own rule (wishing_well): offered here, it was only refused on "Do it".
			if str(action.get("kind", "")) == "wishing_well" and DeepStone.is_fragile(item):
				return "the well will not take a fragile stone"
			return ""
		"remove_inclusion":
			return "" if not item.get("inclusions", []).is_empty() else "nothing is frozen inside it"
		"appraise":
			return "" if not bool(item.get("appraised", false)) else "it has already been appraised"
		"hollow":
			## Any of the five dice will go down the hole; only a read gem with a socket to give up comes away Void.
			return "" if item.has("faces") else hollow_refusal(item, player)
		"reset":
			## The vat keeps a die's size and its material: one with no pattern and nothing
			## etched on it would come out exactly as it went in.
			if str(item.get("pattern", "")).is_empty() and DeepDice.etchings(item).is_empty():
				return "it is as plain as they come already"
		"pattern":
			## The anvil is set for one pattern, and not every size of die can take it.
			if not bool(action.get("random", false)):
				var pattern: String = str(offer.get("pattern", action.get("pattern", "")))
				if not pattern.is_empty() and not DeepDice.pattern_allows(pattern, str(item.get("shape", "D6"))):
					return "it is the wrong size for this pattern"
	return ""

static func nothing_to_work(needs: String, action: Dictionary, player: Dictionary, offer: Dictionary = {}) -> bool:
	## Whether a piece of work that `needs` something has nothing of the player's it could be
	## done to at all.
	match needs:
		"rail_gem":
			## A gem set in a socket that the work would take (a Polish: not one as heavy as they come).
			var set: Array = player.get("rail", []).filter(func(s: Variant) -> bool: return s is Dictionary)
			return not set.any(func(s: Dictionary) -> bool: return work_refusal(action, s, player, offer).is_empty())
		"die", "die_face", "die_faces", "chisel":
			var dice: Array = player.get("dice", [])
			## A die the work would refuse (a plain one in the vat, a d2 at the file) is not one it could be done to.
			return dice.is_empty() or (not action.is_empty() and not dice.any(func(d: Dictionary) -> bool: return work_refusal(action, d, player, offer).is_empty()))
		"raw_stone", "raw_stones":
			return carried(player, true).filter(func(s: Dictionary) -> bool: return not bool(s.get("appraised", false))).is_empty()
		"ore":
			return int(player.get("ore", 0)) < DeepDescent.WISH_LEAST
		"offer":
			return offer.get("stone", null) == null
		"inclusion":
			return carried(player).filter(func(s: Dictionary) -> bool: return not s.get("inclusions", []).is_empty() and (bool(s.get("appraised", false)) or bool(s.get("inclusions_revealed", false)))).is_empty()
		"two_stones":
			return carried(player).filter(func(s: Dictionary) -> bool: return work_refusal(action, s, player, offer).is_empty()).size() < 2
		"stone":
			## A stone the work would refuse (a fragile one down a well, a Knot) is not one it could be done to.
			return not carried(player).any(func(s: Dictionary) -> bool: return work_refusal(action, s, player, offer).is_empty())
		"gem_and_die":
			return player.get("dice", []).size() <= hollow_least(action) or carried(player).all(func(s: Dictionary) -> bool: return not hollow_refusal(s, player).is_empty())
	return false

static func can_work(card: Dictionary, player: Dictionary, offer: Dictionary) -> bool:
	## Whether the player could do any of the card's work: a choice other than walking away,
	## with something of theirs to do it to and, where it is bought, the pyrite to pay.
	for choice in card.get("choices", []):
		var action: Dictionary = choice.get("action", {})
		var kind: String = str(action.get("kind", "none"))
		if kind == "none":
			continue
		if kind in ["geode_buy", "collector_buy"]:
			if offer.has("stone") and int(player.get("ore", 0)) >= int(offer.get("price", 0)):
				return true
			continue
		var needs: String = str(choice.get("needs", ""))
		if needs.is_empty() or not nothing_to_work(needs, action, player, offer):
			return true
	return false

static func resize_refusal(die: Dictionary, steps: int) -> String:
	## Why this die cannot be made `steps` sizes bigger (smaller when negative), or "".
	var at: int = SIZES.find(str(die.get("shape", "")))
	if at < 0:
		return "that die cannot change size"
	if at + steps >= SIZES.size():
		return "that die is as big as dice come"
	if at + steps < 0:
		return "that die is as small as dice come"
	return ""

static func resize(die: Dictionary, steps: int) -> String:
	## The die, in place, `steps` sizes bigger or smaller: it keeps its id, its material and
	## its own faces, which travel with it as a multiset. Filed down, it loses its highest
	## faces and the rest stay exactly as they were, etchings and worked numbers included: a
	## d4 of 1/1/3/3 files to a d3 of 1/1/3. Hammered up, it keeps every face it had and
	## gains the top faces of the new size (cut to its pattern where the pattern fits the new
	## size, plain otherwise): a plain d6 grows 7 and 8, an Odd d4 grows 5 and 5. The pattern's
	## name stays while the new size can take it. Returns why not, or "".
	var refusal: String = resize_refusal(die, steps)
	if not refusal.is_empty():
		return refusal
	var key: String = str(SIZES[SIZES.find(str(die.shape)) + steps])
	var pattern: String = str(die.get("pattern", ""))
	if not DeepDice.pattern_allows(pattern, key):
		pattern = ""
	var faces: Array = carried_faces(die.get("faces", []), key, pattern)
	var made: Dictionary = DeepDice.make(key, str(die.id), {"pattern": pattern, "faces": faces,
		"material": str(die.get("material", "")), "name": DeepDice.given_name(die)})
	die.clear()
	die.merge(made)
	return ""

static func carried_faces(had: Array, key: String, pattern: String) -> Array:
	## The faces a die takes to its new size `key`: its own, sorted by value (ties keep their
	## order, so an etched face is never swapped for a plain one of the same number), the
	## highest dropped when there are too many, the new size's own top faces added when there
	## are too few.
	var wanted: int = DeepDice.size_of(key)
	var order: Array = range(had.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var va: int = int(had[a].get("value", 0))
		var vb: int = int(had[b].get("value", 0))
		return va < vb if va != vb else a < b)
	var faces: Array = []
	for index in order.slice(0, wanted):
		faces.append(DeepDice.face(int(had[index].get("value", 0)), str(had[index].get("kind", "plain"))))
	if faces.size() < wanted:
		var fresh: Array = DeepDice.pattern_faces(key, pattern)
		fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("value", 0)) < int(b.get("value", 0)))
		faces.append_array(fresh.slice(fresh.size() - (wanted - faces.size())))
	return faces

static func apply(action: Dictionary, player: Dictionary, payload: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	## ctx: mine (Dictionary), depth, run (id), party (int), and for the rooms that lay
	## something out first, `offer` (what the Collector has in her case) and `tries` (how far
	## this player has got with the Idol). Returns {ok, error, message, made: [stones],
	## lost: [ids], changed, dice}, and when a pull did not finish the job, `again` and the
	## `tries` to hand back the next time.
	var kind: String = str(action.get("kind", "none"))
	var out: Dictionary = {"ok": true, "error": "", "message": "", "made": [], "lost": [], "changed": [], "dice": []}
	var mine: Dictionary = ctx.get("mine", {})
	## The player's loadout luck rides on every stone a room gives them: it is folded into
	## the mine's own luck, which every roll below reads (DeepForge.luck).
	if float(ctx.get("luck", 0.0)) != 0.0:
		mine = mine.duplicate()
		mine.luck = int(round(float(DeepForge.mine_luck(mine)) + float(ctx.get("luck", 0.0))))
	var depth: int = int(ctx.get("depth", 1))
	## Work paid in health is refused while the price would take everything left.
	if kind in HP_WORK:
		var hp_why: String = hp_refusal(action, player, ctx.get("tries", {}), payload.get("stone_ids", []).size() if payload.get("stone_ids", []) is Array else 1)
		if not hp_why.is_empty():
			return _refuse(hp_why)
	match kind:
		"none":
			out.message = "You leave it be."
		"reroll_cut":
			## The wheel never makes a cut truer for the asking: it cuts the stone again, and
			## what comes off is a fresh draw from the table this depth rolls on.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose one of your stones")
			if not bool(stone.get("appraised", false)):
				return _refuse("a raw stone has no cut to speak of yet")
			## The Gemcutter's better work (`better`): the draw is from the rungs above the one
			## the stone came in on, so a stone with none above it is turned away.
			var truer: bool = bool(action.get("better", false))
			if truer and int(stone.get("cut", 0)) >= DeepContent.cuts().size() - 1:
				return _refuse("that stone's Cut is already as good as they come")
			if DeepRng.chance(rng, float(action.get("shatter", 4))):
				remove_stone(player, str(stone.id))
				out.lost.append(str(stone.id))
				out.broke = {"field": "cut", "stone": stone.duplicate(true)}
				out.message = "The stone shatters on the wheel."
			else:
				var was: int = int(stone.get("cut", 0))
				var now: int = DeepForge.recut_better(rng, stone, mine, depth, int(action.get("bonus", 0))) if truer else DeepForge.reroll_cut(rng, stone, mine, depth, int(action.get("bonus", 0)))
				out.changed.append(stone.duplicate(true))
				out.verdict = {"field": "cut", "was": was, "now": now, "better": signi(now - was)}
				out.message = "The Cut goes from %s to %s." % [DeepContent.cut_name(was), DeepContent.cut_name(now)]
		"reroll_clarity":
			## The same for what a stone is made of, and since clarity is what it carries
			## frozen inside it, whatever is in there is drawn again with it.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose one of your stones")
			if not bool(stone.get("appraised", false)):
				return _refuse("a raw stone has no clarity to speak of yet")
			if DeepRng.chance(rng, float(action.get("shatter", 4))):
				remove_stone(player, str(stone.id))
				out.lost.append(str(stone.id))
				out.broke = {"field": "clarity", "stone": stone.duplicate(true)}
				out.message = "The stone cracks in the heat."
			else:
				var rolled: Dictionary = DeepForge.reroll_clarity(rng, stone, mine, depth, int(action.get("bonus", 0)))
				out.changed.append(stone.duplicate(true))
				var named: Array = DeepStone.inclusion_names(stone)
				out.verdict = _clarity_verdict(int(rolled.was), int(rolled.clarity))
				out.message = "The Clarity goes from %s to %s." % [DeepContent.clarity_name(int(rolled.was)), DeepContent.clarity_name(int(rolled.clarity))]
				if not named.is_empty():
					out.message += " Inside it now: %s." % ", ".join(named)
		"push_clarity":
			## The oven held hot and long. Clarity is driven one rung further from Clear along
			## the side it already leans, which is as much a gamble as it sounds: an Etched
			## stone comes out Intricate and carrying more, a Pristine one comes out Flawless.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose one of your stones")
			if not bool(stone.get("appraised", false)):
				return _refuse("a raw stone has no clarity to speak of yet")
			var was: int = int(stone.get("clarity", DeepContent.clear_index()))
			if DeepForge.stepped_clarity(was, maxi(1, int(action.get("steps", 1)))) == was:
				return _refuse("that stone is already as far from Clear as the ladder goes")
			if DeepRng.chance(rng, float(action.get("shatter", 4))):
				remove_stone(player, str(stone.id))
				out.lost.append(str(stone.id))
				out.broke = {"field": "clarity", "stone": stone.duplicate(true)}
				out.message = "The stone cracks in the heat."
			else:
				var pushed: Dictionary = DeepForge.step_clarity(rng, stone, mine, maxi(1, int(action.get("steps", 1))))
				out.changed.append(stone.duplicate(true))
				out.verdict = _clarity_verdict(int(pushed.was), int(pushed.clarity))
				var inside: Array = DeepStone.inclusion_names(stone)
				out.message = "It survives the heat. %s becomes %s." % [DeepContent.clarity_name(int(pushed.was)), DeepContent.clarity_name(int(pushed.clarity))]
				if not inside.is_empty():
					out.message += " Inside it now: %s." % ", ".join(inside)
		"remove_inclusion":
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			var key: String = str(payload.get("inclusion", ""))
			if stone.is_empty() or not stone.get("inclusions", []).has(key):
				return _refuse("choose a stone and one of its inclusions")
			stone.inclusions.erase(key)
			out.message = "The acid eats the %s away." % str(DeepContent.inclusion(key).get("name", key))
		"acid_appraise":
			## The racks hold three. The acid eats the matrix off each in turn and takes its
			## price out of you for every one, whatever it finds underneath.
			var ids: Array = payload.get("stone_ids", [])
			if ids.is_empty():
				return _refuse("set at least one raw stone in the racks")
			if ids.size() > maxi(1, int(action.get("most", 3))):
				return _refuse("the racks hold only %d" % maxi(1, int(action.get("most", 3))))
			var each: int = maxi(0, int(action.get("hp", 6)))
			## Every stone is checked before the acid touches any, so a refused rack reads nothing.
			var racked: Array = []
			var seen: Array = []
			for raw_id in ids:
				var stone: Dictionary = find_stone(player, str(raw_id))
				if stone.is_empty() or bool(stone.get("appraised", false)) or seen.has(str(raw_id)):
					return _refuse("the racks take raw stones only")
				seen.append(str(raw_id))
				racked.append(stone)
			var read: Array = []
			for stone in racked:
				stone.appraised = true
				stone.inclusions_revealed = true
				last_in_bag(player, stone)
				read.append(stone.duplicate(true))
			out.changed.append_array(read)
			out.revealed = read.duplicate(true)
			player.hp = maxi(1, int(player.get("hp", 0)) - each * read.size())
			out.message = "The acid strips %d %s clean. You lose %d health." % [
				read.size(), "stone" if read.size() == 1 else "stones", each * read.size()]
		"fuse":
			## The crucible does not add two stones together: one survives it and takes some
			## of the other into itself. Which one is the fire's to decide, not the miner's,
			## and if the colors differed the loser's color is frozen in as a Zoning, so a
			## fused stone always shows where it came from.
			var keep: Dictionary = find_stone(player, str(payload.get("keep_id", "")))
			var feed: Dictionary = find_stone(player, str(payload.get("feed_id", "")))
			if keep.is_empty() or feed.is_empty() or str(keep.id) == str(feed.id):
				return _refuse("choose two different stones")
			## The room's fire is free: its price is the coin flip on which stone survives.
			if DeepRng.chance(rng, 50.0):
				var swap: Dictionary = keep
				keep = feed
				feed = swap
			var fused: Dictionary = fuse_stats(rng, keep, feed, mine, float(action.get("carry", 30)))
			## Whatever a fragile stone gave the fire is fragile too: nothing that cannot leave
			## the mine may be fused into something that can.
			var fragile: bool = DeepStone.is_fragile(keep) or DeepStone.is_fragile(feed)
			var temporary: bool = bool(keep.get("temporary", false)) or bool(feed.get("temporary", false))
			## The same for a copy of a vault stone, which goes home with nobody: the vault keeps
			## the stone itself, so nothing it fed the fire may ride the lift in another stone.
			var lent: bool = bool(keep.get("lent", false)) or bool(feed.get("lent", false))
			keep.merge(fused, true)
			if fragile:
				keep.fragile = true
			if temporary:
				keep.temporary = true
			if lent:
				keep.lent = true
			remove_stone(player, str(feed.id))
			out.lost.append(str(feed.id))
			out.changed.append(keep.duplicate(true))
			out.message = "The stones fuse into one: a %s, %d carats." % [
				str(DeepStone.skill_of(keep).get("name", keep.skill)), int(keep.carat)]
		"echo_stone":
			## The room rings and the rock gives the stone back as another of the same, in its
			## own place (November 5, 2026: it replaces the original, so no twin ever comes of
			## it). Only the skill carries across: the stone that forms is rolled fresh in every
			## other way, which is what makes it a second draw at a skill rather than a copy of
			## a gem, and it comes already read. What the original could not do the echo cannot:
			## a vault copy stays lent, a fragile stone fragile, a temporary one temporary (as a
			## fused stone does), and a Void gem's echo rides where it rode, by the Hollow's mark
			## if the rock froze no Void of its own in it.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose one of your stones")
			var like: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(action.get("bonus", 2)),
				{"run": ctx.get("run", ""), "source": "echo"}, "", [str(stone.get("skill", ""))])
			like.appraised = true
			like.inclusions_revealed = true
			if DeepStone.is_fragile(stone):
				like.fragile = true
			if bool(stone.get("temporary", false)):
				like.temporary = true
			if bool(stone.get("lent", false)):
				like.lent = true
			if not DeepStone.rider_place(player, str(stone.id)).is_empty() and not DeepStone.is_slotless(like):
				like.voided = true
			replace_stone(player, str(stone.id), like)
			out.lost.append(str(stone.id))
			out.changed.append(like.duplicate(true))
			out.message = "The walls ring your %s back as another: the same skill, already appraised, everything else drawn fresh." % [
				str(DeepStone.skill_of(stone).get("name", stone.get("skill", "")))]
		"geode_buy":
			## One Geode, rolled when the room opened so the price on the card is the price paid.
			## It goes into the haul sealed: only the workshop can crack it.
			var offer: Dictionary = ctx.get("offer", {})
			if offer.is_empty() or not offer.has("stone"):
				return _refuse("there is no Geode here")
			var price: int = int(offer.get("price", 0))
			if int(player.get("ore", 0)) < price:
				return _refuse("you have not the pyrite for it")
			player.ore = int(player.ore) - price
			DeepBattle.tally_add(player, "spent", price)
			var bought: Dictionary = (offer.stone as Dictionary).duplicate(true)
			bought.provenance.finder = str(player.get("id", ""))
			player.haul.append(bought)
			out.made.append(bought)
			out.bought = true
			out.message = "You pay %d pyrite for the %s. It goes into your haul, sealed: only the workshop can crack it." % [price, DeepStone.raw_name(bought)]
		"etch" when bool(action.get("top_face", false)):
			## A voucher's better work: the night's etching on the highest face of every die the
			## player carries (the first of them, where two faces are highest).
			var etching: String = str(ctx.get("offer", {}).get("etching", payload.get("etching", action.get("etching", ""))))
			if not etching in DeepDice.FACE_KINDS:
				return _refuse("the needles are set for nothing")
			out.faces = {}
			for die in player.get("dice", []):
				var faces: Array = die.get("faces", [])
				if faces.is_empty():
					continue
				var top: int = 0
				for index in range(faces.size()):
					if int(faces[index].get("value", 0)) > int(faces[top].get("value", 0)):
						top = index
				DeepDice.etch(die, top, etching)
				out.dice.append(die.duplicate(true))
				out.faces[str(die.id)] = top
			if out.dice.is_empty():
				return _refuse("you have no dice to etch")
			out.message = "The etching takes on the top face of every die: %s." % DeepDice.etching_name(etching).to_lower()
		"etch":
			## The needles are set for one etching a night, and a chosen face always takes it.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var at: int = int(payload.get("face", -1))
			var etching: String = str(ctx.get("offer", {}).get("etching", payload.get("etching", action.get("etching", ""))))
			if bool(action.get("random", false)):
				etching = DeepForge.roll_etching(rng)
			if die.is_empty() or at < 0 or at >= die.get("faces", []).size() or not etching in DeepDice.FACE_KINDS:
				return _refuse("choose a die and a face to etch")
			DeepDice.etch(die, at, etching)
			out.dice.append(die.duplicate(true))
			## Which face it was, so the die can be shown turned to it.
			out.faces = {str(die.id): at}
			out.message = "The etching takes. That face is %s now." % DeepDice.etching_name(etching).to_lower()
		"pattern" when bool(action.get("every_die", false)):
			## A voucher's better work: the night's pattern cut into every die the player carries
			## that can take it; a die of the wrong size for it is left as it is.
			var pattern: String = str(ctx.get("offer", {}).get("pattern", payload.get("pattern", action.get("pattern", ""))))
			if not pattern in DeepDice.PATTERNS:
				return _refuse("the anvil is set for nothing")
			for die in player.get("dice", []):
				if not DeepDice.pattern_allows(pattern, str(die.get("shape", "D6"))):
					continue
				var stamped: Dictionary = DeepDice.make(str(die.shape), str(die.id), {"pattern": pattern, "rng": rng,
					"material": str(die.get("material", "")), "etches": DeepDice.etchings(die), "name": DeepDice.given_name(die)})
				die.clear()
				die.merge(stamped)
				out.dice.append(die.duplicate(true))
			if out.dice.is_empty():
				return _refuse("none of your dice is the right size for this pattern")
			out.message = "The pattern is cut into %d of your dice." % out.dice.size()
		"pattern":
			## The anvil is set for one pattern a night, and it is cut across every face.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var pattern: String = str(ctx.get("offer", {}).get("pattern", payload.get("pattern", action.get("pattern", ""))))
			if bool(action.get("random", false)):
				pattern = DeepForge.roll_pattern(rng, str(die.get("shape", "D6")))
			if die.is_empty() or not pattern in DeepDice.PATTERNS:
				return _refuse("choose a die to stamp")
			if not DeepDice.pattern_allows(pattern, str(die.get("shape", "D6"))):
				return _refuse("that die is the wrong size for this pattern")
			var stamped: Dictionary = DeepDice.make(str(die.shape), str(die.id), {"pattern": pattern, "rng": rng,
				"material": str(die.get("material", "")), "etches": DeepDice.etchings(die), "name": DeepDice.given_name(die)})
			die.clear()
			die.merge(stamped)
			out.dice.append(die.duplicate(true))
			out.message = "Your die is now a %s." % DeepDice.describe(die)
		"material":
			## What is in the vat tonight, or whatever goes in after the die does.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var material: String = str(ctx.get("offer", {}).get("material", payload.get("material", action.get("material", ""))))
			if bool(action.get("random", false)):
				material = DeepForge.roll_material(rng)
			if die.is_empty() or not material in DeepDice.MATERIALS:
				return _refuse("choose a die to dip")
			die.material = material
			out.dice.append(die.duplicate(true))
			out.message = "Your die comes out %s." % DeepDice.material_name(material).to_lower()
		"reset":
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			if die.is_empty():
				return _refuse("choose a die to melt down")
			if str(die.get("pattern", "")).is_empty() and DeepDice.etchings(die).is_empty():
				return _refuse("that die is as plain as they come already")
			DeepDice.reset(die)
			out.dice.append(die.duplicate(true))
			out.message = "Your die comes out plain: %s." % DeepDice.describe(die)
		"trade_up":
			## He takes anything and hands back rock. What he gives is heavier than what he
			## took, by as little as nothing and as much as the card promises.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose a stone to trade")
			if DeepStone.knot_held(player, stone):
				return _refuse("a Knot cannot leave its socket")
			var bigger: Dictionary = DeepForge.roll_stone(rng, mine, depth, 0, {"run": ctx.get("run", ""), "source": "prospector"})
			var gained: int = rng.randi_range(int(action.get("carats", 0)), maxi(int(action.get("carats", 0)), int(action.get("carats_max", 2))))
			bigger.carat = mini(int(stone.carat) + gained, DeepStone.carat_max())
			bigger.appraised = false
			bigger.inclusions_revealed = false
			## What he hands back is no more free to leave the mine than what he took, as at the
			## crucible. A vault copy is the vault's loss instead (see DeepDescent `vault_spent`).
			if DeepStone.is_fragile(stone):
				bigger.fragile = true
			if bool(stone.get("temporary", false)):
				bigger.temporary = true
			remove_stone(player, str(stone.id))
			out.lost.append(str(stone.id))
			player.haul.append(bigger)
			out.made.append(bigger)
			out.message = "He takes your stone and hands you a raw one: %d carats." % int(bigger.carat)
		"shrine":
			var pattern: String = str(payload.get("pattern", ""))
			if not pattern in DeepPatterns.KINDS or pattern == "always":
				return _refuse("choose a pattern")
			if not player.has("run_mods"):
				player.run_mods = {}
			player.run_mods.shrine = pattern
			out.message = "Gems that fire on that pattern gain a carat for the rest of the run."
		"idol":
			## The eye is set deep. Between one and five pulls get it out, each costing more
			## blood than the last, and the room remembers how many are left. Its size is the
			## depth's, not a flat promise: an idol near the surface is a small, cracked thing.
			var tries: Dictionary = ctx.get("tries", {})
			var needed: int = int(tries.get("needed", 0))
			if needed <= 0:
				needed = rng.randi_range(1, maxi(1, int(action.get("tries_max", 5))))
			var pulled: int = int(tries.get("done", 0)) + 1
			var cost: int = idol_price(action, pulled - 1)
			player.hp = maxi(1, int(player.get("hp", 0)) - cost)
			out.tries = {"needed": needed, "done": pulled}
			out.hp_lost = cost
			if pulled < needed:
				out.again = true
				out.message = "It won't budge. You lose %d health." % cost
			else:
				var idol: Dictionary = DeepForge.roll_stone(rng, mine, depth, 0, {"run": ctx.get("run", ""), "source": "idol"})
				idol.carat = clampi(int(round(3.0 + DeepForge.luck(mine, depth))) + rng.randi_range(0, 3), 1, DeepForge.carat_cap(mine, depth))
				var etched: int = DeepContent.clarity_index("ETCHED")
				idol.clarity = etched if etched >= 0 else int(idol.clarity)
				idol.inclusions = DeepForge.roll_inclusions(rng, 2, mine, "FRACTURE")
				idol.appraised = true
				idol.inclusions_revealed = true
				player.haul.append(idol)
				out.made.append(idol)
				out.message = "The eye comes loose. You lose %d health. The gem is badly cracked." % cost
		"collector_sell":
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty():
				return _refuse("choose a stone to sell")
			if DeepStone.is_fragile(stone):
				return _refuse("fragile stones cannot be sold")
			var paid: int = DeepStone.value(stone) * int(action.get("mult", 3))
			player.ore = int(player.get("ore", 0)) + paid
			remove_stone(player, str(stone.id))
			out.lost.append(str(stone.id))
			out.message = "She pays you %d pyrite for it." % paid
		"collector_buy":
			## One stone out of her case, rolled when the room opened so the price on the card
			## is the price that is paid.
			var offer: Dictionary = ctx.get("offer", {})
			if offer.is_empty() or not offer.has("stone"):
				return _refuse("her case is empty")
			var price: int = int(offer.get("price", 0))
			if int(player.get("ore", 0)) < price:
				return _refuse("you have not the pyrite for it")
			player.ore = int(player.ore) - price
			DeepBattle.tally_add(player, "spent", price)
			var bought: Dictionary = (offer.stone as Dictionary).duplicate(true)
			bought.appraised = true
			bought.inclusions_revealed = true
			player.haul.append(bought)
			out.made.append(bought)
			out.bought = true
			out.message = "You buy it for %d pyrite: %s." % [price, DeepStone.name(bought)]
		"appraise":
			## One raw stone under the loupe, or as many as the work allows (`most`: the
			## Gemcutter's better work reads three, handed over as `stone_ids`).
			var most: int = maxi(1, int(action.get("most", 1)))
			var ids: Array = (payload.get("stone_ids", []) as Array).duplicate() if payload.get("stone_ids", []) is Array else []
			if ids.is_empty() and not str(payload.get("stone_id", "")).is_empty():
				ids = [str(payload.stone_id)]
			if ids.is_empty():
				return _refuse("choose a raw stone")
			if ids.size() > most:
				return _refuse("the loupe is yours for one stone" if most == 1 else "the loupe is yours for %d stones" % most)
			## Every stone is checked before any is read, so a refused handful reads nothing.
			var raws: Array = []
			var seen: Array = []
			for raw_id in ids:
				var stone: Dictionary = find_stone(player, str(raw_id))
				if stone.is_empty() or bool(stone.get("appraised", false)) or seen.has(str(raw_id)):
					return _refuse("choose a raw stone")
				seen.append(str(raw_id))
				raws.append(stone)
			var names: Array = []
			for stone in raws:
				stone.appraised = true
				stone.inclusions_revealed = true
				last_in_bag(player, stone)
				out.changed.append(stone.duplicate(true))
				names.append(DeepStone.name(stone))
			if raws.size() == 1:
				out.message = "Through the loupe, it's a %s." % str(names[0])
			else:
				## More than one read at a sitting: the screen reads each out in its turn, as it
				## does the Acid Bath's racks (`revealed`).
				out.revealed = out.changed.duplicate(true)
				out.message = "Through the loupe: %s." % _series(names)
		"max_hp":
			## A meal at a Rest Stop's stove (December 7, 2026): more health for the rest of the
			## run, and as much health back, the way Hardy and Iron Constitution give theirs.
			var more: int = maxi(1, int(action.get("amount", 5)))
			player.max_hp = int(player.get("max_hp", 0)) + more
			player.hp = mini(int(player.get("hp", 0)) + more, int(player.max_hp))
			out.max_hp = more
			out.message = "You eat well. %d more max HP until the run ends." % more
		"tumble":
			## The drum keeps the stone's size, cut, clarity and whatever is frozen inside it,
			## and turns out another skill of the same color. A socketed stone never comes out
			## as a skill already set beside it.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if stone.is_empty() or DeepStone.is_birthstone(stone):
				return _refuse("choose one of your stones")
			var color: String = DeepStone.color(stone)
			var beside: Array = []
			var socketed: bool = false
			for other in DeepStone.rail_stones(player):
				if str(other.id) == str(stone.id):
					socketed = true
				else:
					beside.append(str(other.skill))
			var pool: Array = DeepForge.skill_pool(mine).filter(func(k: String) -> bool:
				return str(DeepContent.skill(k).get("color", "")) == color and k != str(stone.skill) and not (socketed and beside.has(k)))
			if pool.is_empty():
				return _refuse("nothing else of that color could come out of the drum")
			var was: String = str(stone.skill)
			stone.skill = DeepForge.roll_skill(rng, mine, pool)
			out.changed.append(stone.duplicate(true))
			if bool(stone.get("appraised", false)):
				## Named going in as well as coming out: "The stone comes out as a Spall" alone
				## never said it had been an Ember, and the change was easy to miss.
				var now: String = str(DeepStone.skill_of(stone).get("name", stone.skill))
				out.message = "%s comes out as %s." % [str(DeepContent.skill(was).get("name", was)), a_or_an(now)]
				out.tumbled = {"from": was, "to": str(stone.skill)}
			else:
				out.message = "The stone's skill has changed. Appraise it to find out what it is now."
		"upsize", "downsize":
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			if die.is_empty():
				return _refuse("choose a die to hammer" if kind == "upsize" else "choose a die to file down")
			## A voucher's better work goes `steps` sizes (two), or as far as the die can go.
			var way: int = 1 if kind == "upsize" else -1
			var steps: int = maxi(1, int(action.get("steps", 1)))
			while steps > 1 and not resize_refusal(die, way * steps).is_empty():
				steps -= 1
			var refusal: String = resize(die, way * steps)
			if not refusal.is_empty():
				return _refuse(refusal)
			out.dice.append(die.duplicate(true))
			## Its material goes with it; a plain die wears its new size's own color (X17: a plain
			## teal d8 came out a blue d10, and read as if its crystal had been lost).
			out.message = "Your die is now a %s.%s" % [DeepDice.describe(die), " Its material comes with it." if not str(die.get("material", "")).is_empty() else " A plain die takes its new size's color."]
		"temper":
			## The lowest face comes up, never past what the die can show; a blank face
			## becomes a number.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			if die.is_empty() or die.get("faces", []).is_empty():
				return _refuse("choose a die to temper")
			var low: int = 0
			for index in range(die.faces.size()):
				if _shown(die.faces[index]) < _shown(die.faces[low]):
					low = index
			var before: int = _shown(die.faces[low])
			var after: int = mini(before + int(action.get("amount", 2)), maxi(DeepDice.top(die), before))
			if after <= before:
				return _refuse("every face of that die is already as high as it goes")
			var kind_was: String = str(die.faces[low].get("kind", "plain"))
			die.faces[low] = DeepDice.face(after, "plain" if kind_was == "blank" else kind_was)
			out.dice.append(die.duplicate(true))
			out.message = "The lowest face comes up from %d to %d." % [before, after]
		"raise_face", "lower_face" when int(action.get("faces", 1)) > 1:
			## A voucher's better work: up to `faces` (three) chosen faces, of one die or of any,
			## each raised (or lowered) by the amount, on the same rules as one face: a raise has
			## no ceiling and turns a blank face into a number; a lower stops at 1 and cannot
			## touch a blank face. Every pick is checked before any is cut, so a bad one cuts none.
			## Payload `picks`: [{die_id, face}], one to `faces` of them, no face twice.
			var raising: bool = kind == "raise_face"
			var picks: Variant = payload.get("picks", [])
			if not picks is Array or picks.is_empty() or picks.size() > int(action.faces):
				return _refuse("choose up to %d faces to %s" % [int(action.faces), "raise" if raising else "lower"])
			var chosen: Array = []
			for entry in picks:
				var die: Dictionary = find_die(player, str(entry.get("die_id", ""))) if entry is Dictionary else {}
				var face: int = int(entry.get("face", -1)) if entry is Dictionary else -1
				if die.is_empty() or face < 0 or face >= die.get("faces", []).size():
					return _refuse("choose a die and a face for each")
				if chosen.any(func(c: Dictionary) -> bool: return str(c.die.id) == str(die.id) and int(c.face) == face):
					return _refuse("each face only once")
				if not raising:
					if str(die.faces[face].get("kind", "plain")) == "blank":
						return _refuse("a blank face has no number to lower")
					if _shown(die.faces[face]) <= 1:
						return _refuse("that face is already a 1")
				chosen.append({"die": die, "face": face})
			var step: int = maxi(1, int(action.get("amount", 1)))
			var said: Array = []
			out.faces = {}
			out.picks = []
			for pick in chosen:
				var die: Dictionary = pick.die
				var face: int = int(pick.face)
				var kind_was: String = str(die.faces[face].get("kind", "plain"))
				var before: int = _shown(die.faces[face])
				if raising:
					die.faces[face] = DeepDice.face(before + step, "plain" if kind_was == "blank" else kind_was)
				else:
					die.faces[face] = DeepDice.face(maxi(1, before - step), kind_was)
				said.append("the %s is now a %s" % [_face_words(DeepDice.face(before, kind_was)), _face_words(die.faces[face])])
				out.faces[str(die.id)] = face
				out.picks.append({"die_id": str(die.id), "face": face})
			for pick in chosen:
				if not out.dice.any(func(d: Dictionary) -> bool: return str(d.id) == str(pick.die.id)):
					out.dice.append(pick.die.duplicate(true))
			var line: String = "; ".join(said)
			out.message = line.left(1).to_upper() + line.substr(1) + "."
		"raise_face":
			## One chosen face comes up, as far as the chisel is asked to take it: nothing
			## holds it to the die's own highest face, and a face has no ceiling at all.
			## A blank face becomes a number.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var face: int = int(payload.get("face", -1))
			if die.is_empty() or face < 0 or face >= die.get("faces", []).size():
				return _refuse("choose a die and a face to raise")
			var before: int = _shown(die.faces[face])
			var after: int = before + maxi(1, int(action.get("amount", 1)))
			if after <= before:
				return _refuse("that face is already as high as a face is cut")
			var kind_was: String = str(die.faces[face].get("kind", "plain"))
			die.faces[face] = DeepDice.face(after, "plain" if kind_was == "blank" else kind_was)
			out.dice.append(die.duplicate(true))
			out.faces = {str(die.id): face}
			out.message = "The %s is now a %s." % [_face_words(DeepDice.face(before, kind_was)), _face_words(die.faces[face])]
		"lower_face":
			## One chosen face comes down by one, never below a 1. Whatever is etched on it
			## stays on it. A blank face has no number to take down.
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var face: int = int(payload.get("face", -1))
			if die.is_empty() or face < 0 or face >= die.get("faces", []).size():
				return _refuse("choose a die and a face to lower")
			var kind_was: String = str(die.faces[face].get("kind", "plain"))
			if kind_was == "blank":
				return _refuse("a blank face has no number to lower")
			var before: int = _shown(die.faces[face])
			var after: int = maxi(1, before - maxi(1, int(action.get("amount", 1))))
			if after >= before:
				return _refuse("that face is already a 1")
			die.faces[face] = DeepDice.face(after, kind_was)
			out.dice.append(die.duplicate(true))
			out.faces = {str(die.id): face}
			out.message = "The %s is now a %s." % [_face_words(DeepDice.face(before, kind_was)), _face_words(die.faces[face])]
		"chisel":
			## The carver's chisel (review card M3): one cut a call, a chosen face raised or
			## lowered by `amount` (payload `way`: 1 up, -1 down) on the same rules as the old
			## raise and lower. After every cut it may break, more likely with each (`breaks`, in a
			## hundred, first cut first). While it holds, the card stays open (`again`) and the cuts
			## are kept in `tries`; broken, or put down (payload `done`), the work ends with them all.
			var tries: Dictionary = ctx.get("tries", {})
			var cuts: Array = (tries.get("cuts", []) as Array).duplicate(true) if tries.get("cuts", []) is Array else []
			if bool(payload.get("done", false)):
				if cuts.is_empty():
					return _refuse("make a cut first, or leave the chisel where it lies")
				_chisel_done(out, player, cuts, false)
				return out
			var die: Dictionary = find_die(player, str(payload.get("die_id", "")))
			var face: int = int(payload.get("face", -1))
			var way: int = 1 if int(payload.get("way", 1)) >= 0 else -1
			if die.is_empty() or face < 0 or face >= die.get("faces", []).size():
				return _refuse("choose a die and a face to cut")
			var kind_was: String = str(die.faces[face].get("kind", "plain"))
			var before: int = _shown(die.faces[face])
			var step: int = maxi(1, int(action.get("amount", 1)))
			if way < 0:
				if kind_was == "blank":
					return _refuse("a blank face has no number to lower")
				if before <= 1:
					return _refuse("that face is already a 1")
				die.faces[face] = DeepDice.face(maxi(1, before - step), kind_was)
			else:
				die.faces[face] = DeepDice.face(before + step, "plain" if kind_was == "blank" else kind_was)
			cuts.append({"die_id": str(die.id), "face": face, "way": way, "from": DeepDice.face(before, kind_was), "to": (die.faces[face] as Dictionary).duplicate()})
			var broke: bool = DeepRng.chance(rng, chisel_odds(action, cuts.size() - 1))
			if broke:
				_chisel_done(out, player, cuts, true)
				return out
			out.again = true
			out.tries = {"chisel": true, "cuts": cuts}
			out.dice.append(die.duplicate(true))
			out.faces = {str(die.id): face}
			out.chisel = {"cuts": cuts.size(), "broke": false, "next": chisel_odds(action, cuts.size())}
			out.message = "The %s is now a %s. The chisel holds." % [_face_words(DeepDice.face(before, kind_was)), _face_words(die.faces[face])]
		"polish":
			## A gem in a socket polished for the rest of the run (a rest stop's cloth, review card
			## B1): its carats come off again as it goes home (DeepStone.unpolish).
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			var refusal: String = DeepDescent.polish_refusal(player, stone)
			if not refusal.is_empty():
				return _refuse(refusal)
			var was: int = int(stone.get("carat", 1))
			DeepStone.polish(stone, maxi(1, int(action.get("carats", 1))))
			out.changed.append(stone.duplicate(true))
			out.polished = {"stone_id": str(stone.id), "from": was, "to": int(stone.carat), "socket": player.get("rail", []).find(stone)}
			out.message = "You polish your %s: %d carats now, until the run ends." % [str(DeepStone.skill_of(stone).get("name", stone.get("skill", ""))), int(stone.carat)]
		"pry":
			var stone: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(action.get("bonus", 4)), {"run": ctx.get("run", ""), "source": "seam"})
			## The big one is never smaller than its `min_size` class, however poor the rock's luck.
			var least: int = DeepStone.size_low(str(action.get("min_size", "")))
			if int(stone.carat) < least:
				stone.carat = least
			player.haul.append(stone)
			out.made.append(stone)
			var cost: int = int(action.get("hp", 8))
			player.hp = maxi(1, int(player.get("hp", 0)) - cost)
			out.message = "It comes loose, but the edge cuts you. You lose %d health." % cost
		"chips":
			for _i in range(maxi(1, int(action.get("count", 2)))):
				var chip: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(action.get("bonus", -2)), {"run": ctx.get("run", ""), "source": "seam"})
				player.haul.append(chip)
				out.made.append(chip)
			out.message = "You pick up the loose stones."
		"heal":
			var gained: int = int(ceil(float(player.get("max_hp", 0)) * float(action.get("pct", 25)) / 100.0))
			var before: int = int(player.get("hp", 0))
			player.hp = mini(int(player.get("max_hp", 0)), before + gained)
			## What was really healed: at full health it said "You recover 20 HP" and healed none.
			var healed: int = int(player.hp) - before
			out.message = ("You recover %d HP." % healed) if healed > 0 else "You rest, but you were already whole."
		"ore":
			## A flat amount, or one that grows with the depth: what is left lying about down
			## here is worth more the further it is from anywhere that would sell it.
			var taken: int = ore_amount(action, depth)
			player.ore = int(player.get("ore", 0)) + taken
			out.message = "You take %d pyrite." % taken
		"wishing_well":
			## The well takes and gives, and all it counts is what went down it. A stone is
			## weighed at its worth — halved while it is still in its rock, half again once it
			## has been read — and pyrite at its face. That one number picks a rung on the
			## ladder of what can come back up, from nothing at all to a stone cut perfect.
			var thrown: float = 0.0
			var said: String = ""
			var spent: int = 0
			if str(action.get("mode", "stone")) == "ore":
				var least: int = int(action.get("least", 10))
				spent = clampi(int(payload.get("ore", 0)), least, int(action.get("most", 1000)))
				if int(player.get("ore", 0)) < spent:
					return _refuse("you have not the pyrite to throw in")
				player.ore = int(player.ore) - spent
				DeepBattle.tally_add(player, "spent", spent)
				thrown = float(spent) * float(ctx.get("well_mult", 1.0))
				said = "%d pyrite goes down into the dark." % spent
			else:
				var offered: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
				if offered.is_empty():
					return _refuse("choose one of your stones")
				if DeepStone.knot_held(player, offered):
					return _refuse("a Knot cannot leave its socket")
				if DeepStone.is_fragile(offered):
					return _refuse("the well will not take a fragile stone")
				thrown = well_worth(offered, float(action.get("raw_mult", 0.5)), float(action.get("read_mult", 1.5))) * float(ctx.get("well_mult", 1.0))
				said = "%s goes down into the water." % (DeepStone.name(offered) if bool(offered.get("appraised", false)) else DeepStone.raw_name(offered))
				remove_stone(player, str(offered.id))
				out.lost.append(str(offered.id))
			var rung: int = well_rung(rng, thrown, int(player.get("hp", 0)) < int(player.get("max_hp", 0)))
			var prize: Dictionary = well_prize(rng, rung, player, mine, depth, str(ctx.get("run", "")))
			out.made.append_array(prize.get("made", []))
			out.well = well_summary(rung, thrown, prize, spent)
			out.message = "%s %s" % [said, str(prize.get("message", ""))]
		"hollow":
			## A die goes down the hole and a gem comes away Void, both until the run ends.
			## The die is one of the five thrown, never one carried in the bag. A gem set in
			## a socket steps off it and rides it instead, first in line, so it fires where
			## it always did and the socket is free for another. A gem from the bag goes
			## straight onto the rail: it rides the first socket with a gem set in it.
			var stone: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			var refusal: String = hollow_refusal(stone, player)
			if not refusal.is_empty():
				return _refuse(refusal)
			var dice: Array = player.get("dice", [])
			var at: int = -1
			for index in range(dice.size()):
				if str(dice[index].get("id", "")) == str(payload.get("die_id", "")):
					at = index
			if at < 0:
				return _refuse("choose one of your dice")
			var least: int = hollow_least(action)
			if dice.size() <= least:
				return _refuse("the Hollow will not leave you fewer than %d dice" % least)
			var fed: Dictionary = dice[at]
			dice.remove_at(at)
			var from_socket: int = -1
			var rail: Array = player.get("rail", [])
			for index in range(rail.size()):
				if rail[index] is Dictionary and str(rail[index].get("id", "")) == str(stone.id):
					from_socket = index
			var bagged: bool = DeepStone.rider_place(player, str(stone.id)).is_empty() and from_socket < 0
			stone.voided = true
			DeepStone.normalize_rail(player)
			if bagged:
				var host: int = hollow_host(player, stone)
				if host >= 0:
					remove_stone(player, str(stone.id))
					DeepStone.normalize_rail(player)
					player.riders[host].append(stone)
			out.changed.append(stone.duplicate(true))
			out.dice_lost = [fed.duplicate(true)]
			## Where everything went, so a screen can show the die going in and the gem coming
			## out onto the rail.
			out.voided = {"stone_id": str(stone.id), "die_index": at, "from_socket": from_socket, "rides": DeepStone.rider_place(player, str(stone.id))}
			out.message = "The Hollow takes a die (%s). %s comes away Void: it takes no socket until the run ends." % [
				DeepDice.describe(fed), str(DeepStone.skill_of(stone).get("name", stone.get("skill", "")))]
		"bones":
			## Fool's Bones (round three R1): one throw of the big die. Every face pays once;
			## a face that has paid is black and takes instead, and both grow with the throws.
			var tries: Dictionary = (ctx.get("tries", {}) as Dictionary).duplicate(true)
			var spent: Array = tries.get("spent", [])
			if spent.size() >= BONES_FACES.size():
				return _refuse("every face is black")
			var n: int = int(tries.get("throws", 0)) + 1
			var face: int = rng.randi_range(0, BONES_FACES.size() - 1)
			var black: bool = spent.has(face)
			var said: String = _bones_face(action, player, face, black, n, rng, mine, depth, ctx, out)
			if not black:
				spent.append(face)
			tries.throws = n
			tries.spent = spent
			var log: Array = tries.get("log", [])
			log.append({"face": face, "black": black, "n": n, "words": said})
			tries.log = log
			out.tries = tries
			out.bones = {"face": face, "black": black, "n": n, "words": said, "spent": spent.duplicate()}
			out.again = spent.size() < BONES_FACES.size()
			out.message = said if out.again else said + " Every face is black now."
		"dig":
			## Under the Cracked Roof (round three R2). The roof is the room's, shared by the
			## party (`ctx.roof`, the chamber's own); the pile is this delver's.
			var tries: Dictionary = (ctx.get("tries", {}) as Dictionary).duplicate(true)
			var roof: Dictionary = ctx.get("roof", {})
			if bool(roof.get("fallen", false)):
				return _refuse("the roof is down")
			var choose: Array = tries.get("choose", [])
			if not choose.is_empty():
				## One gem of three, picked: onto the pile it goes.
				var pick: int = int(payload.get("pick", -1))
				if pick < 0 or pick >= choose.size():
					return _refuse("choose one of the three")
				var pile_now: Array = tries.get("pile", [])
				pile_now.append(choose[pick])
				tries.pile = pile_now
				tries.choose = []
				out.tries = tries
				out.again = true
				out.dug = {"picked": pick, "stone": (choose[pick] as Dictionary).duplicate(true)}
				out.message = "%s goes on the pile." % DeepStone.name(choose[pick])
				return out
			var crown: int = int(roof.get("crown", 0))
			var cracked: Array = roof.get("cracked", [])
			var face: int = rng.randi_range(0, 5)
			out.dug = {"face": face, "crown": face == crown}
			if cracked.has(face):
				roof.fallen = true
				var cost: int = int(action.get("hp", 12))
				player.hp = maxi(1, int(player.get("hp", 0)) - cost)
				out.hp_lost = cost
				var buried: Array = tries.get("pile", [])
				tries.buried = buried.size()
				tries.pile = []
				out.tries = tries
				out.fallen = true
				out.dug.buried = buried.size()
				out.message = "The die lands on a crack and the roof comes down. %s, and you lose %d health." % ["Your pile is buried" if not buried.is_empty() else "Nothing was on the pile", cost]
				return out
			var digs: int = int(tries.get("digs", 0)) + 1
			var found: Array = []
			var stage: String = "choose" if face == crown else str(ROOF_FINDS[mini(digs, ROOF_FINDS.size()) - 1])
			match stage:
				"chips":
					for _i in range(2):
						found.append(DeepForge.roll_stone(rng, mine, depth, -2, {"run": ctx.get("run", ""), "source": "roof"}))
				"raw":
					found.append(DeepForge.roll_stone(rng, mine, depth, 0, {"run": ctx.get("run", ""), "source": "roof"}))
				"heavy":
					var heavy: Dictionary = DeepForge.roll_stone(rng, mine, depth, 2, {"run": ctx.get("run", ""), "source": "roof"})
					heavy.carat = mini(int(heavy.carat) + 3, DeepStone.carat_max())
					found.append(heavy)
				"read":
					var read: Dictionary = DeepForge.roll_stone(rng, mine, depth, 2, {"run": ctx.get("run", ""), "source": "roof"})
					read.cut = mini(int(read.get("cut", 0)) + 1, DeepContent.cuts().size() - 1)
					read.appraised = true
					read.inclusions_revealed = true
					found.append(read)
				"choose":
					tries.choose = _three_gems(rng, mine, depth, str(ctx.get("run", "")), float(action.get("opal_pct", 25)) if face == crown else 0.0)
					out.dug.choose = (tries.choose as Array).duplicate(true)
			var pile: Array = tries.get("pile", [])
			pile.append_array(found)
			tries.pile = pile
			tries.digs = digs
			## One more whole face cracks (never the crown).
			var whole: Array = []
			for index in range(6):
				if index != crown and not cracked.has(index):
					whole.append(index)
			if not whole.is_empty():
				var crack: int = int(whole[rng.randi_range(0, whole.size() - 1)])
				cracked.append(crack)
				roof.cracked = cracked
				out.dug.crack = crack
			out.dug.found = found.duplicate(true)
			out.tries = tries
			out.again = true
			if face == crown:
				out.message = "The die lands on the crown. The best of the seam is under your hands: choose one gem of three."
			elif stage == "choose":
				out.message = "You dig deep. Choose one gem of three for the pile."
			else:
				out.message = "The die holds. You add %s to the pile." % _series(found.map(func(f: Dictionary) -> String: return _lower_first(found_words(f))))
		"take_pile":
			var pile: Array = (ctx.get("tries", {}) as Dictionary).get("pile", [])
			if pile.is_empty():
				return _refuse("the pile is empty")
			for stone in pile:
				var taken: Dictionary = (stone as Dictionary).duplicate(true)
				player.haul.append(taken)
				out.made.append(taken)
			out.message = "You walk off with the pile: %d %s." % [pile.size(), "stone" if pile.size() == 1 else "stones"]
		"stray_free":
			## A Stray (round three R3): the snare's creature is yours for the run. With one at
			## your heel already, it goes free and this one follows you instead.
			var offer: Dictionary = ctx.get("offer", {})
			var key: String = str(offer.get("pet", DeepPets.for_mine(str(mine.get("key", "")))))
			if not str(offer.get("taken_by", "")).is_empty():
				return _refuse("someone has already freed it")
			var at: int = int(payload.get("name_at", offer.get("names_at", 0)))
			var had: Dictionary = player.get("pet", {})
			if not had.is_empty():
				out.pet_gone = had.duplicate(true)
			player.pet = DeepPets.make(key, at, mine, depth)
			out.pet = (player.pet as Dictionary).duplicate(true)
			if had.is_empty():
				out.message = "The snare springs open. %s is yours now." % str(player.pet.name)
			else:
				out.message = "%s goes free, and %s follows you instead." % [str(had.get("name", "Your pet")), str(player.pet.name)]
		"stray_treat":
			var pet: Dictionary = player.get("pet", {})
			if pet.is_empty() or int(pet.get("hp", 0)) <= 0:
				return _refuse("you have no pet to treat")
			out.fed = DeepPets.feed(pet)
			out.pet = pet.duplicate(true)
			out.message = "%s eats the bait. Its die is a %s now." % [str(pet.get("name", "Your pet")), str(pet.die).to_lower()]
		"oath":
			## The Oath Stone (round two R4, option a). The first vow pledges a gem on the rail;
			## a second can be sworn on the same gem before walking on.
			var vows: Array = (ctx.get("offer", {}) as Dictionary).get("vows", [])
			var slot: int = int(action.get("slot", 0))
			if slot < 0 or slot >= vows.size():
				return _refuse("no such vow")
			var vow: String = str(vows[slot])
			var tries: Dictionary = (ctx.get("tries", {}) as Dictionary).duplicate(true)
			if not player.has("run_mods"):
				player.run_mods = {}
			var oath: Dictionary = player.run_mods.get("oath", {})
			if tries.has("oath"):
				if oath.is_empty() or (oath.get("vows", []) as Array).has(vow):
					return _refuse("you have sworn that one")
				oath.vows.append(vow)
				out.oath = oath.duplicate(true)
				out.message = "Two vows on one gem: it gains 2 carats a fight you win keeping both."
				return out
			if not oath.is_empty() and not bool(oath.get("broken", false)) and not bool(oath.get("kept", false)):
				return _refuse("you are already sworn")
			var stone: Dictionary = {}
			for candidate in DeepStone.rail_stones(player):
				if str(candidate.get("id", "")) == str(payload.get("stone_id", "")):
					stone = candidate
			if stone.is_empty():
				return _refuse("pledge a gem on your rail")
			player.run_mods.oath = {"vows": [vow], "stone_id": str(stone.id), "gained": 0, "mine": str(mine.get("key", "")), "broken": false, "kept": false}
			tries.oath = [vow]
			tries.stone_id = str(stone.id)
			out.tries = tries
			out.again = true
			out.oath = (player.run_mods.oath as Dictionary).duplicate(true)
			out.message = "You swear on your %s. Keep the vow and it grows a carat with every fight you win." % str(DeepStone.skill_of(stone).get("name", stone.get("skill", "")))
		"delver_swap":
			var delver: String = str((ctx.get("offer", {}) as Dictionary).get("delver", ""))
			if delver.is_empty():
				return _refuse("nobody is here")
			if not player.get("borrowed", {}).is_empty():
				return _refuse("you already wear another delver's Birthstone")
			player.borrowed = {"character": delver, "mine": str(mine.get("key", "")),
				"own": {"birthstone": (player.get("birthstone", {}) as Dictionary).duplicate(true), "birthstone_key": str(player.get("birthstone_key", "")),
					"birthstone_of": str(player.get("birthstone_of", "")), "passive": (player.get("passive", {"kind": "none"}) as Dictionary).duplicate(true)}}
			DeepBattle.wear(player, delver, "")
			player.passive = (DeepContent.character(delver).get("passive", {"kind": "none"}) as Dictionary).duplicate(true)
			out.borrowed = (player.borrowed as Dictionary).duplicate(true)
			out.message = "You wear %s until this mine's boss falls." % str(player.birthstone.get("name", "their Birthstone"))
		"delver_trade":
			var given: Dictionary = find_stone(player, str(payload.get("stone_id", "")))
			if given.is_empty():
				return _refuse("choose a stone from your bag")
			if DeepStone.is_locked(given):
				return _refuse("a Knot cannot leave its socket")
			remove_stone(player, str(given.id))
			out.lost.append(str(given.id))
			var got: Dictionary = DeepForge.roll_stone(rng, mine, depth, float(action.get("bonus", 2)), {"run": ctx.get("run", ""), "source": "delver"})
			player.haul.append(got)
			out.made.append(got)
			out.message = "You trade blind. Theirs is %s." % found_words(got)
		"map":
			## The Dead Man's Kit's map: the chart lights up (DeepDescent reads `map`).
			out.map = true
			out.message = "His map shows every tunnel left in this mine."
		"kit_all":
			## Everything in the kit, for the health it takes to dig it out: his loupe reads your
			## two heaviest raw stones, his map lights the chart, his purse is yours.
			var cost: int = int(action.get("hp", 6))
			player.hp = maxi(1, int(player.get("hp", 0)) - cost)
			out.hp_lost = cost
			var raws: Array = player.get("haul", []).filter(func(st: Dictionary) -> bool: return not bool(st.get("appraised", false)) and not DeepStone.is_geode(st))
			raws.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("carat", 0)) > int(b.get("carat", 0)))
			var read: Array = []
			for stone in raws.slice(0, maxi(0, int(action.get("most", 2)))):
				stone.appraised = true
				stone.inclusions_revealed = true
				out.changed.append(stone.duplicate(true))
				read.append(DeepStone.name(stone))
			if read.size() > 1:
				out.revealed = out.changed.duplicate(true)
			var taken: int = ore_amount(action, depth)
			player.ore = int(player.get("ore", 0)) + taken
			out.map = true
			out.message = "You dig it all out and lose %d health. %s%d pyrite, and the map." % [cost, ("Through the loupe: %s. " % _series(read)) if not read.is_empty() else "", taken]
		_:
			return _refuse("unknown oddity action")
	return out

# --- Fool's Bones and the Cracked Roof -----------------------------------------------------------

static func bones_value(action: Dictionary, face: int, black: bool, n: int) -> int:
	## The number on a face at throw `n`: what it pays, or what it takes.
	match str(BONES_FACES[face]):
		"stone", "void":
			return n * maxi(1, int(action.get("luck", 1)))
		"ore":
			return mini(100, n * int(action.get("ore_pct", 10))) if black else n * int(action.get("ore", 40))
		"carat":
			return n * maxi(1, int(action.get("carats", 1)))
		"die":
			return n * maxi(1, int(action.get("sizes", 1)))
		"max_hp":
			return n * int(action.get("hp", 10)) if black else n * int(action.get("max_hp", 4))
	return n

static func bones_words(action: Dictionary, face: int, black: bool, n: int) -> String:
	## What a face pays or takes at throw `n`, as a line of the room's ledger.
	var v: int = bones_value(action, face, black, n)
	var s: String = "" if v == 1 else "s"
	match str(BONES_FACES[face]):
		"stone":
			return "lose a raw stone" if black else "a raw stone, luck +%d" % v
		"ore":
			return ("lose %d%% of your pyrite" % v) if black else ("%d pyrite" % v)
		"carat":
			return ("every gem −%d carat%s" % [v, s]) if black else ("+%d carat%s on a rail gem" % [v, s])
		"die":
			return ("your smallest die %d size%s smaller" % [v, s]) if black else ("your biggest die %d size%s bigger" % [v, s])
		"max_hp":
			return ("−%d HP" % v) if black else ("+%d max HP" % v)
		"void":
			return "an appraised gem destroyed" if black else "a Void gem, luck +%d" % v
	return ""

static func _bones_face(action: Dictionary, player: Dictionary, face: int, black: bool, n: int, rng: RandomNumberGenerator, mine: Dictionary, depth: int, ctx: Dictionary, out: Dictionary) -> String:
	## One face of Fool's Bones, landed: what it does, and the words for it.
	var v: int = bones_value(action, face, black, n)
	match str(BONES_FACES[face]):
		"stone":
			if black:
				var raws: Array = player.get("haul", []).filter(func(st: Dictionary) -> bool: return not bool(st.get("appraised", false)) and not DeepStone.is_geode(st))
				if raws.is_empty():
					return "Black: it would take a raw stone, and you carry none."
				var gone: Dictionary = raws[rng.randi_range(0, raws.size() - 1)]
				remove_stone(player, str(gone.id))
				out.lost.append(str(gone.id))
				return "Black: a raw stone (%s) crumbles to dust." % DeepStone.raw_name(gone)
			var lucky: Dictionary = mine.duplicate()
			lucky.luck = DeepForge.mine_luck(mine) + v
			var stone: Dictionary = DeepForge.roll_stone(rng, lucky, depth, 0, {"run": ctx.get("run", ""), "source": "bones"})
			player.haul.append(stone)
			out.made.append(stone)
			return "White: %s." % _lower_first(found_words(stone))
		"ore":
			if black:
				var lost: int = int(player.get("ore", 0)) * v / 100
				player.ore = int(player.get("ore", 0)) - lost
				out.ore_lost = lost
				return "Black: %d pyrite gone (%d%%)." % [lost, v]
			player.ore = int(player.get("ore", 0)) + v
			out.ore_won = v
			return "White: %d pyrite." % v
		"carat":
			var gems: Array = DeepStone.rail_stones(player).filter(func(st: Dictionary) -> bool: return bool(st.get("appraised", false)))
			if black:
				var every: Array = gems.duplicate()
				for stone in player.get("haul", []):
					if bool(stone.get("appraised", false)) and not DeepStone.is_geode(stone):
						every.append(stone)
				var dented: int = 0
				for stone in every:
					if DeepStone.dent(stone, v) > 0:
						dented += 1
						out.changed.append(stone.duplicate(true))
				return ("Black: every gem loses %d carat%s for the run." % [v, "" if v == 1 else "s"]) if dented > 0 else "Black: your gems are as light as they go."
			if gems.is_empty():
				return "White: it would weigh a gem on your rail, and there is none."
			var lucky_gem: Dictionary = gems[rng.randi_range(0, gems.size() - 1)]
			var added: int = DeepStone.polish(lucky_gem, v)
			out.changed.append(lucky_gem.duplicate(true))
			out.polished = {"stone_id": str(lucky_gem.id), "from": int(lucky_gem.carat) - added, "to": int(lucky_gem.carat), "socket": player.get("rail", []).find(lucky_gem)}
			return "White: your %s gains %d carat%s for the run." % [str(DeepStone.skill_of(lucky_gem).get("name", "")), added, "" if added == 1 else "s"]
		"die":
			var dice: Array = player.get("dice", [])
			var way: int = -1 if black else 1
			var pick: Dictionary = {}
			for die in dice:
				var at: int = SIZES.find(str(die.get("shape", "")))
				if at < 0 or (way > 0 and at >= SIZES.size() - 1) or (way < 0 and at <= 0):
					continue
				if pick.is_empty():
					pick = die
					continue
				var best: int = SIZES.find(str(pick.get("shape", "")))
				if (way > 0 and at > best) or (way < 0 and at < best):
					pick = die
			if pick.is_empty():
				return "Black: every die is as small as dice come." if black else "White: every die is as big as dice come."
			var steps: int = v
			while steps > 1 and not resize_refusal(pick, way * steps).is_empty():
				steps -= 1
			var was: String = DeepDice.describe(pick)
			resize(pick, way * steps)
			out.dice.append(pick.duplicate(true))
			return ("Black: your %s files down to a %s." if black else "White: your %s grows into a %s.") % [was, DeepDice.describe(pick)]
		"max_hp":
			if black:
				var before: int = int(player.get("hp", 0))
				player.hp = maxi(1, before - v)
				out.hp_lost = before - int(player.hp)
				return "Black: you lose %d health." % (before - int(player.hp))
			player.max_hp = int(player.get("max_hp", 0)) + v
			player.hp = int(player.get("hp", 0)) + v
			out.max_hp = v
			return "White: +%d max HP for the run." % v
		"void":
			if black:
				var gems: Array = []
				for stone in DeepStone.rail_stones(player):
					gems.append(stone)
				for stone in player.get("haul", []):
					gems.append(stone)
				gems = gems.filter(func(st: Dictionary) -> bool: return bool(st.get("appraised", false)) and not DeepStone.is_geode(st) and not bool(st.get("lent", false)) and not DeepStone.is_locked(st))
				if gems.is_empty():
					return "Black: it would take a gem, and you have none it can reach."
				var lost_gem: Dictionary = gems[rng.randi_range(0, gems.size() - 1)]
				remove_stone(player, str(lost_gem.id))
				DeepStone.normalize_rail(player)
				out.lost.append(str(lost_gem.id))
				out.broke = {"field": "bones", "stone": lost_gem.duplicate(true)}
				return "Black: your %s shatters." % DeepStone.name(lost_gem)
			var lucky: Dictionary = mine.duplicate()
			lucky.luck = DeepForge.mine_luck(mine) + v
			var stone: Dictionary = DeepForge.roll_stone(rng, lucky, depth, 0, {"run": ctx.get("run", ""), "source": "bones"})
			stone.appraised = true
			stone.inclusions_revealed = true
			stone.voided = true
			var host: int = hollow_host(player, stone)
			if host >= 0:
				DeepStone.normalize_rail(player)
				player.riders[host].append(stone)
			else:
				player.haul.append(stone)
			out.made.append(stone)
			return "White: a Void %s." % DeepStone.name(stone)
	return ""

static func _three_gems(rng: RandomNumberGenerator, mine: Dictionary, depth: int, run: String, opal_pct: float) -> Array:
	## One gem of three, appraised, each a different color where the rock allows; one of them
	## an opal `opal_pct` times in a hundred.
	var out: Array = []
	var opals: Array = opal_skills()
	var opal_at: int = rng.randi_range(0, 2) if not opals.is_empty() and DeepRng.chance(rng, opal_pct) else -1
	var colors: Array = []
	for index in range(3):
		var stone: Dictionary = {}
		for _try in range(6):
			stone = DeepForge.roll_stone(rng, mine, depth, 3, {"run": run, "source": "roof"}, "", opals if index == opal_at else [])
			if index == opal_at or not colors.has(str(DeepStone.skill_of(stone).get("color", ""))):
				break
		colors.append(str(DeepStone.skill_of(stone).get("color", "")))
		stone.appraised = true
		stone.inclusions_revealed = true
		out.append(stone)
	return out

static func opal_skills() -> Array:
	## The opals a room can turn up: never a Transcendent.
	return DeepContent.section("skills").keys().filter(func(k: Variant) -> bool:
		var def: Dictionary = DeepContent.skill(str(k))
		return str(def.get("color", "")) == "OPAL" and not bool(def.get("transcendent", false)) and str(def.get("rarity", "")) != "TRANSCENDENT")

static func _lower_first(words: String) -> String:
	return words.substr(0, 1).to_lower() + words.substr(1) if not words.is_empty() else words

static func roof_odds(roof: Dictionary) -> Dictionary:
	## The beam's die as it stands: {cracked, crown, whole} faces of six.
	var cracked: int = (roof.get("cracked", []) as Array).size()
	return {"cracked": cracked, "crown": 1, "whole": maxi(0, 6 - 1 - cracked)}

static func roof_find(digs: int) -> String:
	## What the next dig of a delver who has dug `digs` times finds, in words.
	match str(ROOF_FINDS[mini(digs + 1, ROOF_FINDS.size()) - 1]):
		"chips": return "two small stones"
		"raw": return "a raw stone"
		"heavy": return "a heavy raw stone"
		"read": return "an appraised gem a Cut finer"
	return "one gem of three"

# --- live words: cards whose choices read the room as it stands --------------------------------

static func live_text(key: String, chamber: Dictionary) -> String:
	## A card's own line with its names filled in (the stray, the delver).
	var text: String = str(DeepContent.oddity(key).get("text", ""))
	var offer: Dictionary = chamber.get("offer", {})
	if text.contains("{creature}"):
		text = text.replace("{creature}", DeepPets.name_of(str(offer.get("pet", ""))))
	if text.contains("{delver}"):
		text = text.replace("{delver}", str(DeepContent.character(str(offer.get("delver", ""))).get("name", "A delver")))
	return text

static func live_choice(key: String, choice: Dictionary, chamber: Dictionary, unit: Dictionary, depth: int) -> Dictionary:
	## How one choice reads for this delver right now: {label, text, hidden, shut}. `shut` is
	## why it cannot be taken ("" when it can); `hidden` keeps it off the card altogether.
	var kind: String = str(choice.get("action", {}).get("kind", "none"))
	var tries: Dictionary = chamber.get("tries", {}).get(str(unit.get("id", "")), {})
	var offer: Dictionary = chamber.get("offer", {})
	var out: Dictionary = {"label": str(choice.get("label", "")), "text": choice_text(choice, depth, int(tries.get("done", 0))), "hidden": false, "shut": ""}
	match key:
		"FOOLS_BONES":
			if kind == "bones":
				var n: int = int(tries.get("throws", 0)) + 1
				var black: int = (tries.get("spent", []) as Array).size()
				out.label = "Throw the bones" if n == 1 else "Throw again"
				if n == 1:
					out.text = "Throw 1, and every face pays: **+4 max HP**, **40 pyrite**, **+1 carat** on a rail gem, **a bigger die**, **a raw stone**, or **a Void gem**."
				else:
					out.text = "Throw %d. A white face pays **×%d**. **%d in 6** it lands black." % [n, n, black]
				if black >= BONES_FACES.size():
					out.shut = "Every face is black."
			elif kind == "none" and int(tries.get("throws", 0)) > 0:
				out.label = "Walk away"
		"CRACKED_ROOF":
			var pile: Array = tries.get("pile", [])
			var roof: Dictionary = chamber.get("roof", {})
			var choosing: bool = not (tries.get("choose", []) as Array).is_empty()
			match kind:
				"dig":
					var digs: int = int(tries.get("digs", 0))
					var odds: Dictionary = roof_odds(roof)
					out.label = ["Dig", "Dig again", "Dig a third time", "Dig a fourth time"][mini(digs, 3)] if digs < 4 else "Dig deeper"
					if int(odds.cracked) == 0:
						out.text = "No face is cracked yet, so this dig is safe: **%s**. Then a face of the beam's die cracks." % roof_find(digs)
					else:
						out.text = "The die is thrown first. **%d in 6** the roof falls: the pile is buried, **%d HP**. **1 in 6** the crown: **one gem of three**. Otherwise **%s**." % [int(odds.cracked), int(choice.get("action", {}).get("hp", 12)), roof_find(digs)]
					out.hidden = choosing
					if bool(roof.get("fallen", false)):
						out.shut = "The roof is down."
				"take_pile":
					out.hidden = pile.is_empty() or choosing
					out.text = "Walk off with %s." % _series(pile.map(func(f: Dictionary) -> String: return _lower_first(found_words(f))))
				"none":
					out.hidden = not pile.is_empty() or choosing
		"STRAY":
			var has: bool = not unit.get("pet", {}).is_empty() and int(unit.pet.get("hp", 0)) > 0
			var creature: String = DeepPets.name_of(str(offer.get("pet", "")))
			match kind:
				"stray_free":
					if has:
						out.label = "Take the %s" % creature.to_lower()
						out.text = "**%s goes free**, and the %s follows you instead, starting on **a d4**." % [str(unit.pet.get("name", "Your pet")), creature.to_lower()]
					if not str(offer.get("taken_by", "")).is_empty():
						out.shut = "It already follows someone else."
				"stray_treat":
					out.hidden = not has
					if has:
						var pet: Dictionary = unit.pet
						var grows: String = ("%s to %s" % [str(pet.die).to_lower(), DeepPets.next_die(pet).to_lower()]) if not DeepPets.topped(pet) else "+10% on every number"
						out.label = "Give %s the bait" % str(pet.get("name", "yours"))
						out.text = "Let the %s go. %s eats the bait for free: **%s**, **+%d max HP**, and healed as if it rested." % [creature.to_lower(), str(pet.get("name", "Your pet")), grows, int(DeepPets.section().get("feed_hp", 4))]
				"chips":
					out.hidden = has
		"OATH_STONE":
			if kind == "oath":
				var vows: Array = offer.get("vows", [])
				var slot: int = int(choice.get("action", {}).get("slot", 0))
				var vow_key: String = str(vows[slot]) if slot < vows.size() else ""
				var vow: Dictionary = DeepContent.oddity(key).get("vows", {}).get(vow_key, {})
				out.label = str(vow.get("label", "Swear a vow"))
				var sworn: Array = tries.get("oath", [])
				if not sworn.is_empty():
					out.hidden = sworn.has(vow_key)
					out.label = "Also: %s" % str(vow.get("short", vow.get("label", "")))
					out.text = "%s Two vows: **2 carats** a fight." % str(vow.get("text", ""))
				else:
					out.text = "%s Pledge a gem on your rail: each fight you win keeping it, the gem gains **a carat**. Break it and they're gone." % str(vow.get("text", ""))
			elif kind == "none" and not (tries.get("oath", []) as Array).is_empty():
				out.label = "Walk on"
		"DELVER_UP":
			var who: Dictionary = DeepContent.character(str(offer.get("delver", "")))
			var stone_name: String = str(DeepContent.birthstone_def(str(offer.get("delver", "")), "").get("name", "their Birthstone"))
			out.text = out.text.replace("{delver}", str(who.get("name", "they"))).replace("{birthstone}", stone_name)
			if kind == "delver_swap" and not unit.get("borrowed", {}).is_empty():
				out.shut = "You already wear another delver's Birthstone."
	if out.text.contains("{pet}"):
		out.text = out.text.replace("{pet}", str(unit.get("pet", {}).get("name", "Your pet")))
	return out

# --- what a room lays out before anyone chooses ---------------------------------------------
##
## Most oddities resolve entirely inside `apply()`. Two do not: the Collector has to have
## rolled the stone in her case before the card can name its price, and the Idol has to
## remember, per player, how many pulls are left in it. Both live on the chamber.

static func offer_for(def: Dictionary, rng: RandomNumberGenerator, mine: Dictionary, depth: int, run: String) -> Dictionary:
	## What this card has to have to hand before anybody chooses, or {} for a card that needs
	## nothing. Rolled once, when the room opens, so every player sees the same case.
	for choice in def.get("choices", []):
		var action: Dictionary = choice.get("action", {})
		var kind: String = str(action.get("kind", ""))
		if kind in ["pattern", "etch", "material"] and not bool(action.get("random", false)):
			## What the anvil, the needles and the vat are set for tonight. Rolled once, when
			## the room opens, so every player is offered the same thing.
			match kind:
				"pattern":
					return {"pattern": DeepForge.roll_pattern(rng, "D12")}
				"etch":
					return {"etching": DeepForge.roll_etching(rng)}
				"material":
					return {"material": DeepForge.roll_material(rng)}
		if kind == "geode_buy":
			var found: Dictionary = DeepEconomy.roll_run_geode(rng, str(mine.get("key", "")), {"run": run}, "ge%08x" % rng.randi())
			return {"stone": found, "price": DeepEconomy.run_geode_price(found.geode)}
		match kind:
			"stray_free":
				## The mine's stray, and the name it first answers to.
				var pet_key: String = DeepPets.for_mine(str(mine.get("key", "")))
				return {"pet": pet_key, "names_at": rng.randi_range(0, maxi(0, DeepPets.def(pet_key).get("names", []).size() - 1))}
			"lock_pry":
				## The gem in the lock, drawn as a hoard draws one; one time in five an opal.
				var opals: Array = opal_skills()
				var opal: bool = not opals.is_empty() and DeepRng.chance(rng, float(action.get("opal_pct", 20)))
				var gem: Dictionary = DeepForge.roll_stone(rng, mine, depth, float(action.get("bonus", 4)), {"run": run, "source": "lock"}, "", opals if opal else [])
				gem.appraised = true
				gem.inclusions_revealed = true
				return {"stone": gem}
			"oath":
				## Three vows of the card's five.
				var every: Array = def.get("vows", {}).keys()
				every.sort()
				var drawn: Array = []
				while drawn.size() < 3 and not every.is_empty():
					drawn.append(every.pop_at(rng.randi_range(0, every.size() - 1)))
				return {"vows": drawn}
			"delver_swap":
				## Who climbs past is picked by the descent, which knows the party.
				return {"delver": ""}
		if kind != "collector_buy":
			continue
		var stone: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(action.get("bonus", 4)),
			{"run": run, "source": "collector"})
		stone.appraised = true
		stone.inclusions_revealed = true
		return {"stone": stone, "price": maxi(1, int(round(float(DeepStone.value(stone)) * float(action.get("price_mult", 2)))))}
	return {}

static func ore_amount(action: Dictionary, depth: int) -> int:
	## A flat `amount`, or a `base` that grows by `per_depth` for every depth reached.
	if action.has("base") or action.has("per_depth"):
		return maxi(0, int(action.get("base", 0)) + int(action.get("per_depth", 1)) * maxi(0, depth))
	return int(action.get("amount", 5))

static func choice_text(choice: Dictionary, depth: int, done: int = 0) -> String:
	## A card's words as they stand at this depth: an amount that grows the deeper the party
	## is ("{ore}") is written as the number it comes to here, never as its sum. A price that
	## climbs with each go ("{hp}", the Idol's pull) is what the next go costs after `done`.
	var text: String = str(at_pull(choice, done).get("text", ""))
	if text.contains("{ore}"):
		text = text.replace("{ore}", str(ore_amount(choice.get("action", {}), depth)))
	if text.contains("{hp}"):
		text = text.replace("{hp}", str(idol_price(choice.get("action", {}), done)))
	return text

static func at_pull(choice: Dictionary, done: int) -> Dictionary:
	## A card worked at more than once (the Idol) words each go after the first from its
	## "again" ladder: "Pull harder", "It's still stuck". The last rung stands for any go past it.
	var again: Array = choice.get("again", [])
	if done <= 0 or again.is_empty():
		return choice
	var shown: Dictionary = choice.duplicate()
	shown.merge(again[mini(done, again.size()) - 1], true)
	return shown

static func idol_price(action: Dictionary, done: int) -> int:
	## What the Idol's next pull costs in health after `done` pulls: each dearer than the last.
	return maxi(0, int(action.get("hp", 3)) + int(action.get("hp_step", 2)) * done)

## The work paid for in health: a pry at a seam, an Idol's pull, a stone in the acid.
const HP_WORK: Array = ["idol", "pry", "acid_appraise", "kit_all"]

static func hp_price(action: Dictionary, tries: Dictionary = {}, count: int = 1) -> int:
	## What this work costs in health: the Idol's next pull (after `tries.done`), a pry's cut,
	## or the acid's price for `count` stones. 0 for work paid any other way.
	match str(action.get("kind", "")):
		"idol":
			return idol_price(action, int(tries.get("done", 0)))
		"kit_all":
			return int(action.get("hp", 6))
		"pry":
			return maxi(0, int(action.get("hp", 8)))
		"acid_appraise":
			return maxi(0, int(action.get("hp", 6))) * maxi(1, count)
	return 0

static func hp_refusal(action: Dictionary, player: Dictionary, tries: Dictionary = {}, count: int = 1) -> String:
	## Why the player cannot pay this work's health (owner, November 17, 2026): it is refused
	## while their HP is at or below its price. "" when they can, or it costs none.
	var price: int = hp_price(action, tries, count)
	var hp: int = int(player.get("hp", 0))
	if price <= 0 or hp > price:
		return ""
	return "it costs %d HP and you have %d" % [price, hp]

# --- the chisel -----------------------------------------------------------------------------------
##
## The carver's chisel (review card M3, the owner's idea): faces raised or lowered one cut at a
## time, and after any cut it may break. The plain chisel always makes one cut and never more
## than five (`breaks` 30/40/50/60/100); a lucky bench or a Smith's Voucher hands over the steel
## one, which never breaks in its first three cuts and can last six (0/0/0/30/50/100), so the
## better work is never less than the three faces it used to raise.

static func chisel_breaks(action: Dictionary) -> Array:
	var breaks: Variant = action.get("breaks", CHISEL_BREAKS)
	return breaks if breaks is Array and not (breaks as Array).is_empty() else CHISEL_BREAKS

static func chisel_odds(action: Dictionary, cut: int) -> float:
	## The chance in a hundred that the chisel breaks on cut number `cut` (0 for the first).
	var breaks: Array = chisel_breaks(action)
	return 100.0 if cut >= breaks.size() else clampf(float(breaks[cut]), 0.0, 100.0)

static func chisel_most(action: Dictionary) -> int:
	## The most cuts the chisel can make: its last rung always breaks it.
	var breaks: Array = chisel_breaks(action)
	for index in range(breaks.size()):
		if float(breaks[index]) >= 100.0:
			return index + 1
	return breaks.size() + 1

static func chisel_sure(action: Dictionary) -> int:
	## The cuts the chisel makes before it can break at all (the steel chisel's first three).
	var sure: int = 0
	for odds in chisel_breaks(action):
		if float(odds) > 0.0:
			break
		sure += 1
	return sure

static func _chisel_done(out: Dictionary, player: Dictionary, cuts: Array, broke: bool) -> void:
	## The chisel's work as one result: every die it touched, the last face cut on each, and a
	## line for every cut.
	var said: Array = []
	out.faces = {}
	## Cuts on one face one after another are one change: "the 1 is now a 5", not four lines
	## that read as four faces cut (November 20, 2026).
	var runs: Array = []
	for cut in cuts:
		out.faces[str(cut.get("die_id", ""))] = int(cut.get("face", 0))
		var last: Dictionary = runs.back() if not runs.is_empty() else {}
		if not last.is_empty() and str(last.die) == str(cut.get("die_id", "")) and int(last.face) == int(cut.get("face", -1)):
			last.to = cut.get("to", {})
		else:
			runs.append({"die": str(cut.get("die_id", "")), "face": int(cut.get("face", -1)), "from": cut.get("from", {}), "to": cut.get("to", {})})
	for run_of in runs:
		said.append("the %s is now a %s" % [_face_words(run_of.from), _face_words(run_of.to)])
	for die_id in out.faces:
		var die: Dictionary = find_die(player, str(die_id))
		if not die.is_empty():
			out.dice.append(die.duplicate(true))
	out.chisel = {"cuts": cuts.size(), "broke": broke, "log": cuts.duplicate(true)}
	var line: String = "; ".join(said)
	var head: String = ("The chisel breaks on its %s cut." % _nth(cuts.size())) if broke else ("You put the chisel down after %s." % ("one cut" if cuts.size() == 1 else "%d cuts" % cuts.size()))
	out.message = "%s %s." % [head, line.left(1).to_upper() + line.substr(1)]

static func _nth(count: int) -> String:
	return ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"][clampi(count - 1, 0, 7)]

# --- the crucible -------------------------------------------------------------------------------
## The Crucible room is the one place two stones are fused (a twin down the mine is kept or let
## go, owner, December 9, 2026). Its price is the coin flip on which stone survives.

static func fuse_clarities(a: Dictionary, b: Dictionary) -> Array:
	## The Clarities fusing `a` and `b` can come out at (the owner, November 19, 2026): the one
	## farther from Clear, either way (Etched beats Included, Flawless beats Pristine, anything
	## beats Clear). One on each side of Clear (Pristine and Included) is a coin flip between the
	## two, so the list holds both. Never anything neither stone had.
	var clear: int = DeepContent.clear_index()
	var first: int = int(a.get("clarity", clear))
	var second: int = int(b.get("clarity", clear))
	if first == second:
		return [first]
	var one: int = first - clear
	var two: int = second - clear
	if one * two < 0:
		return [first, second]
	return [first] if absi(one) > absi(two) else [second]

static func fuse_zoning(keep: Dictionary, feed: Dictionary) -> String:
	## The Zoning the fire freezes into the survivor when the two were different colors (the
	## color whose skill lost), or "". Opal counts as no color at all.
	var color: String = str(DeepContent.skill(str(keep.get("skill", ""))).get("color", ""))
	var other: String = str(DeepContent.skill(str(feed.get("skill", ""))).get("color", ""))
	if other.is_empty() or other == color or other == DeepContent.OPAL or color == DeepContent.OPAL:
		return ""
	return zoning_key(other)

static func fuse_pool(keep: Dictionary, feed: Dictionary) -> Array:
	## Every inclusion the two stones bring to the fire, once each, the survivor's first: what
	## the fused stone's inclusions are drawn from. A Zoning of the survivor's own color says
	## nothing on it and is left out, as is the Zoning `fuse_zoning` puts in on its own.
	var color: String = str(DeepContent.skill(str(keep.get("skill", ""))).get("color", ""))
	var frozen: String = fuse_zoning(keep, feed)
	var pool: Array = []
	for stone in [keep, feed]:
		for key in stone.get("inclusions", []):
			var held: String = str(key)
			if pool.has(held) or held == frozen or DeepContent.inclusion(held).is_empty():
				continue
			if DeepForge.zoning_color(DeepContent.inclusion(held)) == color:
				continue
			pool.append(held)
	return pool

static func fuse_stats(rng: RandomNumberGenerator, keep: Dictionary, feed: Dictionary, mine: Dictionary, _carry_pct: float = 0.0) -> Dictionary:
	## What comes out of the fire, as fields to write over `keep`, the stone the fire already
	## chose to survive: its skill comes through. The rest is the best of the pair (the owner,
	## November 19, 2026, replacing the carat gain that made every twin a free carat and the
	## fresh Clarity that turned two Flawless stones into an Intricate one): the heavier weight,
	## no growth; the better Cut, so a Perfect is still only ever found; the Clarity farther from
	## Clear (`fuse_clarities`, a coin flip when they sit either side of it); and as many of the
	## two stones' inclusions as that Clarity holds, drawn at random from both (`fuse_pool`).
	## Two colors in and the one whose skill lost is frozen in as a Zoning first, where the
	## Clarity has room for one. Only a slot the pair cannot fill is rolled fresh from the mine.
	var skill: String = str(keep.get("skill", ""))
	var color: String = str(DeepContent.skill(skill).get("color", ""))
	var choices: Array = fuse_clarities(keep, feed)
	var clarity: int = int(DeepRng.pick(rng, choices)) if choices.size() > 1 else int(choices[0])
	var out: Dictionary = {
		"skill": skill,
		"carat": clampi(maxi(int(keep.get("carat", 1)), int(feed.get("carat", 1))), 1, DeepStone.carat_max()),
		"cut": clampi(maxi(int(keep.get("cut", 0)), int(feed.get("cut", 0))), 0, DeepPatterns.STEPS - 1),
		"clarity": clarity,
		"appraised": true,
		"inclusions_revealed": true,
	}
	var slots: int = DeepStone.inclusion_slots(clarity)
	var inside: Array = []
	var zoning: String = fuse_zoning(keep, feed)
	if not zoning.is_empty() and slots > 0:
		inside.append(zoning)
	for key in DeepRng.shuffled(rng, fuse_pool(keep, feed)):
		if inside.size() >= slots:
			break
		inside.append(str(key))
	if inside.size() < slots:
		for key in DeepForge.roll_inclusions(rng, slots - inside.size(), mine, "", color):
			if not inside.has(str(key)) and inside.size() < slots:
				inside.append(str(key))
	out.inclusions = inside
	return out

static func zoning_key(color: String) -> String:
	## The inclusion that makes a stone count as `color` as well as its own, or "".
	var keys: Array = DeepContent.section("inclusions").keys()
	keys.sort()
	for key in keys:
		if DeepForge.zoning_color(DeepContent.inclusion(str(key))) == color:
			return str(key)
	return ""

# --- the wishing well ----------------------------------------------------------------------------
##
## Everything that goes down the well is weighed into one number of pyrite, and that number
## picks a rung on this ladder. The ladder runs worst to best and never changes; what changes
## is where on it the draw lands. Even a pittance thrown in nearly always brings something
## back, a little more than it cost; a thousand pyrite's worth puts the top of it within easy
## reach. `tier` is how loud the result is, 0 to 4, for the sparks and the noise the screen
## makes of it. A rung's `name` is the ladder's own label, never the result's headline: "A good
## stone" over a tiny one, or "A hundred pyrite" after a throw of 157, said what the rung was
## meant to be rather than what came back (the screen judges it, see well_headline).

const WELL_MOST: float = 1000.0
## Where the smallest offering's bell is centred (rung 1.6, past a single pyrite), and how
## quickly it climbs from there: an offering's share of the most is raised to this power.
const WELL_FLOOR: float = 1.6
const WELL_CLIMB: float = 0.6
const WELL_PRIZES: Array = [
	{"kind": "none", "tier": 0, "name": "Nothing"},
	{"kind": "ore", "amount": 1, "tier": 0, "name": "A single pyrite"},
	{"kind": "raw", "bonus": -4, "tier": 1, "name": "A lesser stone"},
	{"kind": "ore", "amount": 50, "tier": 1, "name": "Fifty pyrite"},
	{"kind": "gem", "bonus": -3, "tier": 1, "name": "A lesser gem"},
	{"kind": "raw", "bonus": 0, "tier": 2, "name": "A fair stone"},
	{"kind": "ore", "amount": 100, "tier": 2, "name": "A hundred pyrite"},
	{"kind": "heal", "max_hp": 5, "tier": 2, "name": "Warm water"},
	{"kind": "gem", "bonus": 1, "tier": 2, "name": "A fair gem"},
	{"kind": "raw", "bonus": 3, "tier": 2, "name": "A good stone"},
	{"kind": "gem", "bonus": 4, "tier": 3, "name": "A good gem"},
	{"kind": "heal", "max_hp": 10, "tier": 3, "name": "Deep water"},
	{"kind": "ore", "amount": 250, "tier": 3, "name": "Two hundred and fifty pyrite"},
	{"kind": "raw", "bonus": 7, "tier": 3, "name": "A great stone"},
	{"kind": "raw", "bonus": 0, "opal": true, "tier": 3, "name": "An opal in its rock"},
	{"kind": "gem", "bonus": 8, "tier": 4, "name": "A great gem"},
	{"kind": "raw", "bonus": 4, "opal": true, "tier": 4, "name": "A good opal in its rock"},
	{"kind": "raw", "bonus": 10, "tier": 4, "name": "An exceptional stone"},
	{"kind": "perfect", "bonus": 0, "tier": 4, "name": "A perfect gem"},
	{"kind": "raw", "bonus": 8, "opal": true, "tier": 4, "name": "A great opal in its rock"},
]

static func well_worth(stone: Dictionary, raw_mult: float, read_mult: float) -> float:
	## What the well reckons a stone at: its worth, halved while it is still in its rock and
	## half again once somebody has read it. Reading a stone before you drop it in is worth
	## three times as much to the well as dropping it rough.
	return float(DeepStone.value(stone)) * (read_mult if bool(stone.get("appraised", false)) else raw_mult)

static func well_rung(rng: RandomNumberGenerator, worth: float, wounded: bool = true) -> int:
	## Which rung of the ladder a draw of this size lands on. The draw is a bell centred where
	## the offering puts it and as wide as the offering is generous. The bell never sits on
	## "Nothing" (a pittance centres between a poor stone and fifty pyrite, and lands on
	## Nothing about once in a hundred), and it climbs fastest for the first coins thrown in,
	## so a modest offering is a real chance; a thousand is a broad reach across the top.
	## At full health (`wounded` false) a heal rung that gives nothing else is not drawn at all:
	## warm water over no wounds was a dead result (X4, November 13, 2026). Both of the ladder's
	## waters now leave more health behind them (`max_hp`, December 7, 2026), so both are drawn
	## whoever throws.
	return maxi(0, DeepRng.weighted_index(rng, well_odds(worth, wounded)))

static func well_odds(worth: float, wounded: bool = true) -> Array:
	## The weight of every rung of the ladder for an offering of this worth, in the ladder's
	## order: what `well_rung` draws from, and what the well's sheet previews (`well_likely`), so
	## the two can never drift apart (owner's note on review card N8, December 6, 2026).
	var share: float = pow(clampf(worth / WELL_MOST, 0.0, 1.0), WELL_CLIMB)
	var top: float = float(WELL_PRIZES.size() - 1)
	var centre: float = WELL_FLOOR + (top - WELL_FLOOR) * share
	var spread: float = 0.8 + 3.2 * share
	var weights: Array = []
	for index in range(WELL_PRIZES.size()):
		var off: float = float(index) - centre
		var dead: bool = not wounded and str(WELL_PRIZES[index].get("kind", "")) == "heal" and int(WELL_PRIZES[index].get("max_hp", 0)) <= 0
		weights.append(0.0 if dead else exp(-(off * off) / (2.0 * spread * spread)))
	return weights

static func well_likely(worth: float, wounded: bool = true, count: int = 3) -> Array:
	## The `count` likeliest rungs for an offering of this worth, likeliest first:
	## [{rung, name, share (0-1)}].
	var weights: Array = well_odds(worth, wounded)
	var total: float = 0.0
	for weight in weights:
		total += float(weight)
	var out: Array = []
	for index in range(weights.size()):
		if float(weights[index]) > 0.0:
			out.append({"rung": index, "name": str(WELL_PRIZES[index].get("name", "")), "share": float(weights[index]) / maxf(total, 0.000001)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.share) > float(b.share) or (is_equal_approx(float(a.share), float(b.share)) and int(a.rung) < int(b.rung)))
	return out.slice(0, count)

static func well_prize(rng: RandomNumberGenerator, rung: int, player: Dictionary, mine: Dictionary, depth: int, run: String) -> Dictionary:
	## The rung made real: pyrite into the purse, a stone into the haul, or every wound
	## closed (and, with the ladder's two waters, more health for the rest of the run).
	## Returns {made: [stones], tier, name, message}.
	var entry: Dictionary = WELL_PRIZES[clampi(rung, 0, WELL_PRIZES.size() - 1)]
	var out: Dictionary = {"made": [], "tier": int(entry.get("tier", 0)), "name": str(entry.get("name", "")), "message": "",
		"kind": str(entry.get("kind", "none")), "ore": 0, "healed": 0, "max_hp": 0}
	var where: Dictionary = {"run": run, "source": "well"}
	match str(entry.get("kind", "none")):
		"none":
			out.message = "Nothing comes back up."
		"ore":
			var amount: int = int(entry.get("amount", 1))
			player.ore = int(player.get("ore", 0)) + amount
			out.ore = amount
			out.message = "%d pyrite comes back up." % amount if amount > 1 else "One pyrite comes back up."
		"heal":
			## The water that comes back up is warm, and every wound it touches closes. Warm
			## water and Deep water leave more health behind as well (`max_hp`, until the run
			## ends): the wounds are counted first, so "HP back" is what was really healed.
			var healed: int = maxi(0, int(player.get("max_hp", 0)) - int(player.get("hp", 0)))
			var more: int = maxi(0, int(entry.get("max_hp", 0)))
			player.max_hp = int(player.get("max_hp", 0)) + more
			player.hp = maxi(int(player.get("hp", 0)), int(player.max_hp))
			out.healed = healed
			out.max_hp = more
			var water: String = str(entry.get("name", "Warm water"))
			if more > 0:
				out.message = ("%s wells up and every wound closes: %d HP back, and %d more max HP until the run ends." % [water, healed, more]) if healed > 0 else "%s wells up: %d more max HP until the run ends." % [water, more]
			else:
				out.message = "Warm water wells up and every wound closes: %d HP back." % healed if healed > 0 else "Warm water wells up, but you have no wounds for it to close."
		"raw":
			var pool: Array = DeepForge.opal_pool() if bool(entry.get("opal", false)) else []
			var stone: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(entry.get("bonus", 0)), where, "", pool)
			stone.appraised = false
			stone.inclusions_revealed = false
			player.haul.append(stone)
			out.made.append(stone)
			out.message = "Something comes back up: %s, still in its rock." % a_or_an(DeepStone.raw_name(stone).to_lower())
		"gem":
			var read: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(entry.get("bonus", 0)), where)
			read.appraised = true
			read.inclusions_revealed = true
			player.haul.append(read)
			out.made.append(read)
			out.message = "Something comes back up, already appraised: %s." % DeepStone.name(read)
		"perfect":
			## Everything about it is drawn the way the rock draws it, and then it is cut
			## perfect and left flawless. There is nothing better the well can do.
			var made: Dictionary = DeepForge.roll_stone(rng, mine, depth, int(entry.get("bonus", 0)), where)
			made.cut = DeepPatterns.STEPS - 1
			var flawless: int = DeepContent.clarity_index("FLAWLESS")
			made.clarity = flawless if flawless >= 0 else int(made.clarity)
			made.inclusions = []
			made.appraised = true
			made.inclusions_revealed = true
			player.haul.append(made)
			out.made.append(made)
			out.message = "A flawless gem comes back up: %s." % DeepStone.name(made)
	return out

static func well_summary(rung: int, worth: float, prize: Dictionary, spent: int = 0) -> Dictionary:
	## What the screen needs to make a noise about a draw: the rung, what went down, and
	## what came back up in pyrite or health as well as in words. `spent` is the pyrite thrown
	## in, 0 when a stone went down instead.
	return {"rung": rung, "worth": int(round(worth)), "tier": int(prize.get("tier", 0)), "name": str(prize.get("name", "")),
		"kind": str(prize.get("kind", "none")), "ore": int(prize.get("ore", 0)), "healed": int(prize.get("healed", 0)),
		"max_hp": int(prize.get("max_hp", 0)), "spent": maxi(0, spent)}

static func well_headline(well: Dictionary, made: Array = []) -> String:
	## The well's answer in a few words, judged against what went down it rather than read off
	## the rung: pyrite back is less or more than the pyrite thrown (or than the well counted a
	## stone at), a stone is named by its real size and grade, and warm water over no wounds
	## says so.
	var spent: int = int(well.get("spent", 0))
	match str(well.get("kind", "none")):
		"none":
			return "Nothing"
		"ore":
			var back: int = int(well.get("ore", 0))
			var thrown: String = "you threw" if spent > 0 else "it was worth"
			if well_short(well):
				return "Less than %s" % thrown
			if back > _well_stake(well):
				return "More than %s" % thrown
			return "Your pyrite back" if spent > 0 else "Its worth in pyrite"
		"heal":
			## The waters that leave more health behind are named for themselves (`max_hp`).
			if int(well.get("max_hp", 0)) > 0:
				return str(well.get("name", "Warm water"))
			return "Every wound closed" if int(well.get("healed", 0)) > 0 else "Warm water, and no wounds"
		"raw", "gem", "perfect":
			for stone in made:
				if stone is Dictionary:
					return found_words(stone)
	return str(well.get("name", "The well answers"))

static func well_short(well: Dictionary) -> bool:
	## Whether the pyrite that came back up is less than what went down: a loss, said quietly
	## whatever rung it landed on.
	return str(well.get("kind", "")) == "ore" and int(well.get("ore", 0)) < _well_stake(well)

static func _well_stake(well: Dictionary) -> int:
	## The pyrite thrown in, or what the well counted a stone at.
	var spent: int = int(well.get("spent", 0))
	return spent if spent > 0 else int(well.get("worth", 0))

static func found_words(stone: Dictionary) -> String:
	## A stone named by what it really is: "A tiny blue stone" still in its rock, "A small
	## Spall" once read, its grade said only from Precious up ("A large Exquisite Barrage"):
	## Rough reads as still in its rock and Fine as plain praise, so neither is said here.
	var words: String = DeepStone.raw_name(stone).to_lower()
	if bool(stone.get("appraised", false)):
		var size: String = str(DeepStone.SIZE_CLASSES[int(DeepStone.size_class(int(stone.get("carat", 1))).index)].name).to_lower()
		var grade: Dictionary = DeepStone.grade(stone)
		var graded: String = (str(grade.name) + " ") if int(grade.get("index", 0)) >= DeepStone.TIERS.find("PRECIOUS") else ""
		words = "%s %s%s" % [size, graded, str(DeepStone.skill_of(stone).get("name", stone.get("skill", "stone")))]
	words = a_or_an(words)
	return words.left(1).to_upper() + words.substr(1)

static func last_in_bag(player: Dictionary, stone: Dictionary) -> void:
	## A stone read down the mine goes to the end of the bag: it is the newest find there, and
	## the twin rule (DeepDescent.check_twins: the later of two is the newcomer) must name it the
	## new one. A raw stone carried a while and read at a bench was "Held", and "Keep the new
	## one" threw it away for the older twin (November 20, 2026).
	var haul: Array = player.get("haul", [])
	var at: int = -1
	for i in range(haul.size()):
		if haul[i] is Dictionary and str(haul[i].get("id", "")) == str(stone.get("id", "")):
			at = i
			break
	if at >= 0 and at < haul.size() - 1:
		var moved: Variant = haul[at]
		haul.remove_at(at)
		haul.append(moved)

static func _series(words: Array) -> String:
	## A list in words with the serial comma, as `DeepUi.series` writes one for the screens.
	if words.size() <= 2:
		return " and ".join(words)
	return "%s, and %s" % [", ".join(words.slice(0, words.size() - 1)), str(words.back())]

static func a_or_an(words: String) -> String:
	## "a Spall", "an Ember".
	return ("an " if not words.is_empty() and "aeiou".contains(words.left(1).to_lower()) else "a ") + words

static func _clarity_verdict(was: int, now: int) -> Dictionary:
	## Which way a clarity moved, judged by how far off Clear it ended: both ends of the
	## ladder are good, so a stone that went from Clear to Etched has improved.
	var clear: int = DeepContent.clear_index()
	return {"field": "clarity", "was": was, "now": now, "better": signi(absi(now - clear) - absi(was - clear))}

static func _shown(f: Dictionary) -> int:
	## What a face counts for when looking for the lowest: a blank shows nothing.
	return 0 if str(f.get("kind", "plain")) == "blank" else int(f.get("value", 0))

static func _face_words(f: Dictionary) -> String:
	## "4", "wild 6", "blank": a face the way a result names it.
	var kind: String = str(f.get("kind", "plain"))
	if kind == "blank":
		return "blank"
	return str(int(f.get("value", 0))) if kind == "plain" else "%s %d" % [kind, int(f.get("value", 0))]

static func _refuse(error: String) -> Dictionary:
	return {"ok": false, "error": error, "message": "", "made": [], "lost": [], "changed": [], "dice": []}
