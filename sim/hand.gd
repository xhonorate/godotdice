class_name DeepHand
extends RefCounted
## What a hand of rolls contains, worked out once and read by every trigger and term.
##
## Wild dice join the largest set (ties go to the higher value) and fill the gaps in the
## longest straight. Blank dice are not there, nor dice a Warden has numbed (`numb`). A Twin face
## counts as two dice wherever dice are counted: in sets, and in every count of dice showing
## something (odd, even, low, crowns, held, rerolled, the dice in the hand, and the trigger
## counts DeepPatterns takes with `weigh`). Straights, scales and distinct values count values,
## so a Twin is one there. A Graining's `twinned` held die counts twice in sets only. The
## analysis is a plain dictionary so the rules, the forecast and the tests all read the
## same fields.
##
## `colors` is the gem asking. Every list of die ids here is ordered by how badly a die
## wants to be the one that fires it — a material answering that gem color first, then an
## etched face, then any material at all — so three sixes and a Shiny six spend the Shiny
## one. See `DeepDice.preference`.
##
##   values, total, max_total, high, low, high_pct, held, rerolled, phantoms, dice_count
##   held_ids, rerolled_ids   the dice not thrown again this turn, and the ones that were
##   rerolled_total   what the rerolled dice show, added up (a Twin twice, a wild its top: Fury)
##   groups        [{value, count, dice}] sorted by count then value, wilds included
##   plain_groups  the same sets before any wild joins one
##   best_set      the first group
##   pairs         the groups with count >= 2
##   straight      {length, high, low, dice}
##   odd, even     counts (wilds count for both)
##   odd_values, even_values   how many different values of each parity show (wilds count for both)
##   distinct      number of different values (wilds each count as a new one)
##   low_dice, low_ids     dice in the low half of their size (a wild always is)
##   high_dice, high_ids, high_sum   dice in the high half of their size, and what they show
##                 added up (a wild is none of them: it is already counted low)
##   crowns, crown_ids     dice showing the highest face they have (a wild is always a crown;
##                 a number a gem pushed past the top, or an explosion's total, is not)
##   crown_total   what those crowns add up to (a wild counts its top)
##   high_crown    1 when the highest roll is itself a crown, else 0
##   wilds         die ids of wild rolls; `high` counts a wild as its top
##   wild_tops, wild_total   {die id: top} for the wilds, and those tops added up
##   ids_by_value  {value: [die ids]}, each bucket in preference order
##   bases         {die id: face value} for exploding rolls: what the face says before what it threw again
##   showing       {number: [die ids]} by the number printed on the face each die landed on,
##                 where that differs from what it counts for (Doubled, exploding)
##   sizes         {die id: how many faces a plain die of its shape has}
##   one_ids       the dice whose face shows a 1 (a wild is not one of them)
##   phantom_ids   the dice a gem conjured this turn (counted in `phantoms` as well)
##   twin_ids      the dice on a Twin face, each counted as two (see `weigh`)
##   scale         {length, dice, values, total}: the longest climb across the dice from the
##                 smallest die to the largest, each showing more than the one before (Arpeggio)

static func both_parities(a: Dictionary, times: int) -> void:
	## An Equinox earlier this turn: every die counts as odd and as even, `times` over (a
	## Flawless one counts each twice), for every gem after it.
	if times <= 0:
		return
	var every: int = int(a.get("dice_count", 0)) * times
	a.odd = every
	a.even = every
	a.both_parities = times

static func analyze(hand: Array, colors: Array = []) -> Dictionary:
	var values: Array = []
	var ids_by_value: Dictionary = {}
	var bases: Dictionary = {}
	var counts: Dictionary = {}
	var wilds: Array = []
	var wild_top: int = 0
	var wild_tops: Dictionary = {}
	var wild_total: int = 0
	var rank: Dictionary = {}
	var total: int = 0
	var max_total: int = 0
	var held: int = 0
	var rerolled: int = 0
	var held_ids: Array = []
	var rerolled_ids: Array = []
	var rerolled_total: int = 0
	var phantoms: int = 0
	var phantom_ids: Array = []
	var high: int = 0
	var low: int = 0
	var high_pct: int = 0
	var odd: int = 0
	var even: int = 0
	var low_dice: int = 0
	var low_ids: Array = []
	var high_dice: int = 0
	var high_ids: Array = []
	var high_sum: int = 0
	var crowns: int = 0
	var crown_ids: Array = []
	var crown_total: int = 0
	var crown_values: Dictionary = {}
	var showing: Dictionary = {}
	var sizes: Dictionary = {}
	var one_ids: Array = []
	var notes: Array = []
	var numbed: int = 0
	var twin_ids: Array = []
	for index in range(hand.size()):
		var roll: Dictionary = hand[index]
		var kind: String = str(roll.get("kind", "plain"))
		var value: int = int(roll.get("value", 0))
		var top: int = maxi(1, int(roll.get("top", value)))
		## Low and high are judged against the plain die's size, never its faces: filing,
		## carving or raising a face does not move the line. The halfway point is the standard
		## die's average, (faces + 1) / 2, so 1-3 are low on a d6 and 4-6 high. A roll with no
		## shape (an old fixture) falls back to its top. Crowns and max_total still read top.
		var faces: int = DeepDice.size_of(str(roll.shape)) if roll.has("shape") else top
		var id: String = str(roll.get("die_id", ""))
		## Higher wants it more; the bench order breaks a tie, so a hand reads the same twice.
		rank[id] = DeepDice.preference(roll, colors) * 1000 - index
		sizes[id] = faces
		## A die a Warden has numbed this turn (`numb`, DeepBattle.numb_hand) counts for nothing,
		## the way a blank does, and is not even held or thrown again as far as a gem can tell.
		if roll.has("numb"):
			numbed += 1
			continue
		max_total += top
		## A Twin face is two dice to every count of dice (`weigh`).
		var weight: int = 2 if kind == "twin" else 1
		if kind == "twin":
			twin_ids.append(id)
		if bool(roll.get("phantom", false)):
			phantoms += 1
			phantom_ids.append(id)
		if DeepDice.held_for_patterns(roll):
			held += weight
			held_ids.append(id)
		if int(roll.get("rerolls", 0)) > 0:
			rerolled += weight
			rerolled_ids.append(id)
			## A wild shows its top, a blank nothing; a Twin face is two dice showing it.
			rerolled_total += (top if kind == "wild" else (0 if kind == "blank" else value)) * weight
		if kind == "wild":
			## Any value at all: its top for the high end, and low for a gem that wants low dice.
			wilds.append(id)
			wild_top = maxi(wild_top, top)
			wild_tops[id] = top
			wild_total += top
			total += top
			high_pct = 100
			crowns += 1
			crown_ids.append(id)
			crown_total += top
			low_dice += 1
			low_ids.append(id)
			notes.append({"id": id, "value": top, "size": faces, "index": index})
			continue
		if kind == "blank":
			continue
		notes.append({"id": id, "value": value, "size": faces, "index": index})
		total += value
		if kind == "exploding" and roll.has("base"):
			bases[id] = int(roll.base)
		values.append(value)
		high = maxi(high, value)
		low = value if low == 0 else mini(low, value)
		## Past 100 on a raised or exploded die, which is fine: it is high.
		high_pct = maxi(high_pct, int(value * 100 / faces))
		if value % 2 == 1:
			odd += weight
		else:
			even += weight
		if value * 2 <= faces:
			low_dice += weight
			low_ids.append(id)
		else:
			high_dice += weight
			high_ids.append(id)
			high_sum += value * weight
		## On the highest face it has now (`DeepDice.crowned`): a number pushed past it, or what
		## an exploding face threw again, is not a crown.
		if DeepDice.crowned(roll):
			crowns += weight
			crown_ids.append(id)
			crown_total += value
			crown_values[value] = true
		## A gem may have changed the roll since it was thrown; then what it shows is what it is.
		var shown: int = int(roll.shown) if roll.has("shown") and value == int(roll.get("counted", -1)) else value
		if not showing.has(shown):
			showing[shown] = []
		showing[shown].append(id)
		if shown == 1:
			one_ids.append(id)
		counts[value] = int(counts.get(value, 0)) + (2 if kind == "twin" or bool(roll.get("twinned", false)) else 1)
		if not ids_by_value.has(value):
			ids_by_value[value] = []
		ids_by_value[value].append(id)
	for value in ids_by_value:
		_prefer(ids_by_value[value], rank)
	_prefer(wilds, rank)
	# Sets. The wilds go to the largest group, or make one of their own.
	var best_value: int = 0
	var best_count: int = 0
	for v in counts:
		var c: int = int(counts[v])
		if c > best_count or (c == best_count and int(v) > best_value):
			best_value = int(v)
			best_count = c
	var sets: Dictionary = counts.duplicate()
	if wilds.size() > 0:
		if best_count == 0:
			best_value = wild_top
			sets[wild_top] = wilds.size()
		else:
			sets[best_value] = best_count + wilds.size()
	## The sets the numbers make before any wild joins one: a trigger that wants two sets
	## places the wilds itself (DeepPatterns), since the largest set is not always where they help.
	var plain_groups: Array = []
	for v in counts:
		plain_groups.append({"value": int(v), "count": int(counts[v]), "dice": ids_by_value.get(v, []).duplicate()})
	plain_groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.count != b.count:
			return a.count > b.count
		return a.value > b.value)
	var groups: Array = []
	for v in sets:
		var value: int = int(v)
		var dice: Array = ids_by_value.get(value, []).duplicate()
		if value == best_value and wilds.size() > 0:
			dice.append_array(wilds)
		groups.append({"value": value, "count": int(sets[v]), "dice": dice})
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.count != b.count:
			return a.count > b.count
		return a.value > b.value)
	var pairs: Array = groups.filter(func(g: Dictionary) -> bool: return int(g.count) >= 2)
	var odd_values: int = 0
	var even_values: int = 0
	for v in counts:
		if int(v) % 2 == 1:
			odd_values += 1
		else:
			even_values += 1
	return {"values": values, "wilds": wilds, "wild_tops": wild_tops, "wild_total": wild_total, "rank": rank, "total": total, "max_total": maxi(1, max_total),
		"high": maxi(high, wild_top), "low": low if low > 0 else wild_top, "high_pct": high_pct,
		"held": held, "rerolled": rerolled, "held_ids": held_ids, "rerolled_ids": rerolled_ids, "rerolled_total": rerolled_total, "phantoms": phantoms, "phantom_ids": phantom_ids, "dice_count": hand.size() - numbed + twin_ids.size(),
		"twin_ids": twin_ids,
		"groups": groups, "plain_groups": plain_groups, "best_set": groups[0] if groups.size() > 0 else {"value": 0, "count": 0, "dice": []},
		"pairs": pairs, "straight": _straight(counts.keys(), wilds, ids_by_value, hand.size(), wild_top),
		"odd": odd + wilds.size(), "even": even + wilds.size(), "distinct": counts.size() + wilds.size(),
		"odd_values": odd_values + wilds.size(), "even_values": even_values + wilds.size(),
		"low_dice": low_dice, "low_ids": low_ids, "high_dice": high_dice, "high_ids": high_ids, "high_sum": high_sum, "crowns": crowns, "crown_ids": crown_ids, "crown_total": crown_total,
		"high_crown": 1 if (not wilds.is_empty() and wild_top >= high) or (high > 0 and crown_values.has(high)) else 0,
		"ids_by_value": ids_by_value, "bases": bases, "showing": showing,
		"sizes": sizes, "one_ids": one_ids, "scale": _scale(notes)}

static func _scale(notes: Array) -> Dictionary:
	## The longest climb across the dice from the smallest die to the largest, each showing
	## more than the one before it. Dice of one size keep their bench order. Between two climbs
	## as long, the one that adds up to more. A wild reads as its die's top, as `high` reads it.
	var order: Array = notes.duplicate()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if int(x.size) != int(y.size):
			return int(x.size) < int(y.size)
		return int(x.index) < int(y.index))
	var length: Array = []
	var total: Array = []
	var before: Array = []
	## The climb ending on each die steps up from the best climb ending on a lower value, the
	## first such die on a tie. That best is kept a value at a time (`tops`: value -> index), so a
	## hand is read in dice x distinct values rather than dice x dice: a Refract on a Gemini
	## leaves thousands of phantoms, and the pairwise read took most of a second a gem
	## (November 17, 2026). It picks exactly the dice the pairwise read picked; the browser
	## sim (scaleOf) still reads it pairwise.
	var tops: Dictionary = {}
	for i in range(order.size()):
		var value: int = int(order[i].value)
		length.append(1)
		total.append(value)
		before.append(-1)
		var from: int = -1
		for w in tops:
			if int(w) >= value:
				continue
			var j: int = int(tops[w])
			if from < 0 or int(length[j]) > int(length[from]) or (int(length[j]) == int(length[from]) and (int(total[j]) > int(total[from]) or (int(total[j]) == int(total[from]) and j < from))):
				from = j
		if from >= 0:
			length[i] = int(length[from]) + 1
			total[i] = int(total[from]) + value
			before[i] = from
		var held: int = int(tops.get(value, -1))
		if held < 0 or int(length[i]) > int(length[held]) or (int(length[i]) == int(length[held]) and int(total[i]) > int(total[held])):
			tops[value] = i
	var best: int = -1
	for i in range(order.size()):
		if best < 0 or int(length[i]) > int(length[best]) or (int(length[i]) == int(length[best]) and int(total[i]) > int(total[best])):
			best = i
	var dice: Array = []
	var values: Array = []
	var at: int = best
	while at >= 0:
		dice.push_front(str(order[at].id))
		values.push_front(int(order[at].value))
		at = int(before[at])
	return {"length": dice.size(), "dice": dice, "values": values, "total": int(total[best]) if best >= 0 else 0}

static func weigh(analysis: Dictionary, ids: Array) -> int:
	## How many dice these are to a gem counting them: a Twin face is two.
	var twins: Array = analysis.get("twin_ids", [])
	if twins.is_empty():
		return ids.size()
	var weight: int = 0
	for id in ids:
		weight += 2 if twins.has(id) else 1
	return weight

static func size_steps(analysis: Dictionary, ids: Array) -> int:
	## How many sizes over a d4 these dice are, added up: a d6 is one, a d8 two, a d10 three.
	var steps: int = 0
	for id in ids:
		var faces: int = int(analysis.get("sizes", {}).get(str(id), 4))
		for key in DeepDice.TIERS:
			var size: int = DeepDice.size_of(str(key))
			if size > 4 and size <= faces:
				steps += 1
	return steps

static func _prefer(ids: Array, rank: Dictionary) -> void:
	## The dice that most want to be spent, first.
	ids.sort_custom(func(a: String, b: String) -> bool: return int(rank.get(a, 0)) > int(rank.get(b, 0)))

static func _straight(present_values: Array, wilds: Array, ids_by_value: Dictionary, dice_total: int, wild_top: int = 0) -> Dictionary:
	## The longest run of consecutive values, wilds filling gaps, preferring the highest run
	## of that length. Straights count each value once, so twins do not help here. Faces have
	## no ceiling, so only the runs that could hold a value showing are looked at: a run that
	## is all wilds tops out at the best top among them, the way a wild reads as its die's top.
	var present: Dictionary = {}
	var lowest: int = 0
	var highest: int = 0
	for v in present_values:
		present[int(v)] = true
		lowest = int(v) if lowest == 0 else mini(lowest, int(v))
		highest = maxi(highest, int(v))
	var best: Dictionary = {"length": 0, "high": 0, "low": 0, "dice": []}
	var longest: int = mini(dice_total, present.size() + wilds.size())
	for length in range(longest, 0, -1):
		var found_low: int = -1
		if present.is_empty():
			found_low = maxi(1, wild_top - length + 1)
		## A run needs at least one value showing (it is never all wilds while one shows), so
		## only the lows within a run's length of the values present can work. Between two of
		## them what a run holds stays the same, so the highest low that works is always one
		## just before a value comes in or goes out (or the highest value itself): faces can
		## be far apart, and the lows in between need not each be tried.
		var floor_low: int = maxi(1, lowest - length + 1)
		var lows: Array = [highest] if not present.is_empty() else []
		for v in present:
			lows.append(int(v))
			lows.append(int(v) - length)
		for low in lows:
			if low < floor_low or low > highest or low <= found_low:
				continue
			var held: int = 0
			for v in present:
				if int(v) >= low and int(v) < low + length:
					held += 1
			if length - held <= wilds.size():
				found_low = low
		if found_low > 0:
			var dice: Array = []
			var used_wilds: int = 0
			for v in range(found_low, found_low + length):
				if present.has(v):
					dice.append(str(ids_by_value[v][0]))
				else:
					dice.append(str(wilds[used_wilds]))
					used_wilds += 1
			best = {"length": length, "high": found_low + length - 1, "low": found_low, "dice": dice}
			break
	return best

static func read(analysis: Dictionary, count: int, from_high: bool) -> Dictionary:
	## The N highest (or lowest) dice, as {sum, dice}. Wilds read as the die's top.
	var entries: Array = []
	for v in analysis.get("ids_by_value", {}):
		for id in analysis.ids_by_value[v]:
			entries.append({"value": int(v), "id": str(id)})
	var wild_tops: Dictionary = analysis.get("wild_tops", {})
	for id in analysis.get("wilds", []):
		entries.append({"value": int(wild_tops.get(str(id), analysis.get("high", 0))), "id": str(id)})
	var rank: Dictionary = analysis.get("rank", {})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.value) != int(b.value):
			return a.value > b.value if from_high else a.value < b.value
		return int(rank.get(str(a.id), 0)) > int(rank.get(str(b.id), 0)))
	var sum: int = 0
	var dice: Array = []
	for index in range(mini(count, entries.size())):
		sum += int(entries[index].value)
		dice.append(str(entries[index].id))
	return {"sum": sum, "dice": dice}

static func matching_faces(analysis: Dictionary, predicate: Callable) -> Array:
	## Like `matching`, but an exploding die is judged by the face it landed on rather than by
	## everything that face threw again: a 2 that went off into a 19 is still a 2 to a gem that
	## wants low faces, because a 2 is what an upgrade would raise.
	var bases: Dictionary = analysis.get("bases", {})
	var dice: Array = []
	for v in analysis.get("ids_by_value", {}):
		for id in analysis.ids_by_value[v]:
			if predicate.call(int(bases.get(str(id), v))):
				dice.append(id)
	dice.append_array(analysis.get("wilds", []))
	return dice

static func matching_shown(analysis: Dictionary, predicate: Callable) -> Array:
	## Die ids whose face shows a number the predicate wants, plus every wild: a Doubled 1
	## is showing a 1, whatever it counts for. An analysis
	## made before `showing` existed falls back on the counted values.
	if not analysis.has("showing"):
		return matching(analysis, predicate)
	var dice: Array = []
	for v in analysis.showing:
		if predicate.call(int(v)):
			dice.append_array(analysis.showing[v])
	_prefer(dice, analysis.get("rank", {}))
	dice.append_array(analysis.get("wilds", []))
	return dice

static func matching(analysis: Dictionary, predicate: Callable) -> Array:
	## Die ids whose value satisfies the predicate, plus every wild.
	var dice: Array = []
	for v in analysis.get("ids_by_value", {}):
		if predicate.call(int(v)):
			dice.append_array(analysis.ids_by_value[v])
	dice.append_array(analysis.get("wilds", []))
	return dice
