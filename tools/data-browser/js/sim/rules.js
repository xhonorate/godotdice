// The rule language: a port of sim/rules.gd. Amounts are arithmetic over the hand, effects
// are whole numbers, and a stone's magnitude scales the kinds that can take a multiplier.

import * as Hand from './hand.js';
import * as C from './content.js';
import { I, sat, satAdd, satMul, satFloor } from './numbers.js';

export const OPS = ['+', '-', '*', 'min', 'max', 'floor_div', 'pct', 'if', 'ge', 'eq'];
export const TERMS = ['rolled', 'value', 'second', 'count', 'high', 'low', 'total', 'max_total', 'missing', 'odd', 'even',
	'distinct', 'held', 'rerolled', 'dice', 'count_value', 'count_at_most', 'count_at_least', 'run_high', 'run_length',
	'set_value', 'set_count', 'sum_low', 'sum_high', 'high_dice', 'high_sum', 'block', 'block_lost', 'healed', 'dealt', 'hp', 'max_hp', 'hp_missing', 'gold',
	'resonance', 'previous_amount', 'carat', 'cut', 'clarity', 'depth', 'turn', 'party', 'crowns', 'high_crown', 'low_dice', 'pyrite', 'pot', 'enemy_poison', 'fizzles',
	'swell', 'held_gems', 'biggest_hit', 'party_heaviest_carat', 'party_best_turn', 'party_richest', 'turns_acted', 'living_players', 'strength', 'pairs', 'even_read',
	'crown_total', 'run_fires', 'fight_resonance', 'pair_count', 'pairs_total', 'rerolls_left', 'run_kills', 'run_breaks', 'healed_all', 'self_dots',
	// What the variant Birthstones read (sim/rules.gd): the dice that match another, a Renown's
	// Trophies, the owner's Envenomed, the sizes over a d4 of the dice on a crown or on a 1, the 1s
	// a Bloodroot has counted this fight, the Curse on whoever is aimed at, the colors fired.
	'matched', 'trophies', 'envenom', 'crown_steps', 'one_steps', 'fight_ones', 'fresh_ones', 'target_curse', 'colors',
	// What the dice rerolled this turn show, added up (Fury).
	'rerolled_total'];
// What a count_at_least may count among (`of`; sim/rules.gd COUNT_OF).
export const COUNT_OF = ['even', 'odd', 'held', 'rerolled'];
export const RANKS = ['carat', 'cut', 'clarity'];
export const EFFECT_KINDS = ['damage', 'block', 'heal', 'gold', 'poison', 'stun', 'remove_block', 'cleanse', 'revive',
	'curse', 'amplify_next', 'cut_step_next', 'raise_low', 'raise_high', 'set_match', 'flip_high', 'flip_low',
	'phantom_high', 'grant_reroll', 'retrigger_previous', 'dice_dread', 'die_steal', 'quality_bonus',
	'sparkle', 'coin_flip', 'resonance', 'replay_color', 'replay_fizzled', 'rank_buff', 'repeat_next', 'void_copy',
	'replay_rail', 'tick_poison', 'stone_drop', 'pot', 'dice_upgrade', 'ward', 'retain', 'charged', 'marked',
	'regeneration', 'spikes', 'dulled', 'clouded', 'lifeline', 'max_hp', 'max_hp_loss', 'damage_curse', 'detonate', 'wager', 'stake', 'upgrade_faces', 'gem_rank', 'appraise',
	'fire_neighbours', 'force_after', 'absorbed',
	// Zenith and Nadir step the faces the dice show, a Mosaic draws its goes at random from its
	// table, an Equinox has every die count odd and even (sim/rules.gd; fight.js).
	'ratchet', 'mosaic', 'both_parities',
	'mar_die', 'grind_die', 'lock_die', 'break_die', 'downgrade_die', 'break_gem',
	'summon', 'purge', 'burrow', 'festering', 'scorched', 'burn', 'strength', 'die_lock', 'steal_gold',
	'empower_next', 'rally', 'grow_die', 'swell', 'hold_gem', 'bury_socket', 'exhibit', 'charge',
	'reflect', 'mirror', 'absorb_color', 'blank_face', 'roll_again', 'end_action',
	'phantom_low', 'phantom_step', 'phantom_roll', 'rethrow', 'gild', 'soak', 'each_after', 'on_block', 'envenom', 'gather_poison', 'poison_tick',
	'grow_poison', 'fire_birthstone', 'spectrum', 'stone_chance', 'double_resonance', 'keep_phantoms',
	'bonus_die', 'double_resonance_next', 'lose_pyrite', 'reflect_blows', 'invert_previous',
	'copy_hand', 'grip_die', 'lose_die', 'hasten', 'swap_gems', 'random_debuff', 'lose_hp',
	'regen_tick', 'strength_guard', 'poison_safe', 'envenom_thorns', 'gild_block', 'carry_rerolls', 'mortar', 'graft_pairs', 'restart_rail', 'enrich_forever',
	// The variant Birthstones' own, Birthstone-only (sim/rules.gd; fight.js birthstoneEffect).
	'arpeggio', 'prize', 'quilt', 'second_act', 'grow_dice', 'fight_count', 'thorns'];
// What a random debuff (a Hex) may draw, and what an `of_target` amount reads off each target (sim/rules.gd).
export const RANDOM_DEBUFFS = ['clouded', 'die_steal', 'dice_dread', 'marked', 'stun'];
export const OF_TARGET = ['hp_missing', 'afflictions', 'block'];
// What a Mosaic may draw: the six things the six colors do.
export const MOSAIC_EFFECTS = ['damage', 'block', 'poison', 'heal', 'gold', 'resonance'];
// The creature-only kinds: a skill or an inclusion may not use them.
export const CREATURE_KINDS = ['summon', 'purge', 'burrow', 'festering', 'scorched', 'burn', 'die_lock', 'steal_gold',
	'empower_next', 'rally', 'grow_die', 'swell', 'hold_gem', 'bury_socket', 'exhibit', 'charge',
	'reflect', 'mirror', 'absorb_color', 'blank_face', 'roll_again', 'end_action',
	'copy_hand', 'grip_die', 'lose_die', 'hasten', 'swap_gems'];
// What a Flawless line sets once and for all: a switch, with nothing in it to swell or to go again.
export const ONE_SHOT_KINDS = ['strength_guard', 'mortar', 'poison_safe', 'envenom_thorns', 'restart_rail', 'enrich_forever', 'carry_rerolls', 'graft_pairs'];
export const SCALED_BY_DEFAULT = ['damage', 'block', 'heal', 'gold', 'poison', 'remove_block', 'retain', 'regeneration', 'spikes', 'lifeline', 'wager', 'detonate', 'lose_hp'];
export const DEBUFFS = ['poison', 'stun', 'curse', 'dice_dread', 'die_steal', 'clouded', 'dulled', 'marked', 'max_hp_loss', 'gather_poison', 'grow_poison',
	'mar_die', 'grind_die', 'lock_die', 'break_die', 'downgrade_die', 'break_gem',
	'festering', 'scorched', 'burn', 'die_lock', 'blank_face', 'hold_gem', 'bury_socket', 'grip_die', 'swap_gems'];
export const HOSTILE = ['damage', 'damage_curse', 'detonate', 'wager', 'poison', 'stun', 'remove_block', 'curse', 'dice_dread', 'die_steal', 'clouded', 'dulled', 'marked', 'max_hp_loss',
	'gather_poison', 'poison_tick', 'grow_poison',
	'mar_die', 'grind_die', 'lock_die', 'break_die', 'downgrade_die', 'break_gem',
	'festering', 'scorched', 'burn', 'die_lock', 'blank_face', 'steal_gold', 'hold_gem', 'bury_socket', 'grip_die', 'swap_gems', 'random_debuff', 'lose_hp'];
// What a creature's hostile effect means by "the enemy": these are turned on the party.
export const ENEMY_SIDE_TARGETS = ['enemy', 'enemies', 'spread', 'enemy_behind', 'enemy_adjacent', 'enemy_weakest', 'enemy_random', 'hero', 'heroes'];
export const HERO_PICKS = ['hero_least_block', 'hero_most_hp', 'hero_most_gold', 'hero_top_damage', 'hero_top_dealt', 'hero_marked', 'hero_rerolled'];
export const TARGETS = ['self', 'ally_low', 'allies', 'allies_other', 'enemy', 'enemies', 'spread', 'enemy_behind', 'enemy_adjacent', 'enemy_weakest', 'enemy_random', 'downed_ally', 'hero', 'heroes', ...HERO_PICKS];
export const EFFECT_OPTIONS = ['chain_on_kill', 'missing_hp_bonus', 'from_result', 'remove_all', 'revive_block', 'scope', 'all_faces', 'refund_mult', 'poison_splash', 'pot_mode',
	'piercing', 'split_party', 'pick', 'creature', 'pct', 'permanent', 'shape', 'cap', 'turns', 'cancel_pct', 'guard_pct', 'store', 'release',
	'hurt', 'add', 'flat', 'stones', 'of_status', 'gift', 'overflow', 'resonance_cap', 'shows', 'every_gem', 'elite', 'best_of', 'shrink', 'both_ends',
	'of', 'pattern', 'keep_all', 'least',
	// A phantom_step's way: "up" (the default) or "down".
	'dir',
	// A ratchet's direction, and a mosaic's effects by Cut and how fast its goes climb.
	'step', 'table', 'climb',
	// A creature's etch that only runs when the etchings before it found no face (sim/rules.gd);
	// the list a random debuff draws from; a share of what each target has (`of_target`).
	'fallback', 'from', 'of_target', 'for_fight',
	// A Flawless line (sim/stone.gd apply_flawless): `flawless` marks an effect the line added,
	// `flawless_overflow` a heal whose overflow is the line's; the rest are the small rule changes the lines ask for.
	'flawless', 'flawless_overflow', 'ring_past_block', 'min_procs', 'gain_pct', 'keeps', 'grow', 'count_phantoms', 'let_ride', 'twin_bonus',
	'best_read', 'overflow_carat', 'lit_double', 'every', 'all_in', 'each', 'stolen_phantoms', 'grow_self', 'plague',
	// The variant Birthstones': a kill that is a Trophy, max health that comes empty, and `until`
	// "next_turn", a status its owner holds up only until their next turn opens.
	'trophy', 'empty', 'until',
	// Barrage's: a hit for each die in the straight (sim/rules.gd resolve_effect).
	'per_die'];
// How an effect that works on one die or one gem chooses it, and how an absorb_color picks its color.
export const PICKS = ['high', 'low', 'random', 'heaviest', 'hardest', 'best', 'usable', 'showing', 'all'];
export const ABSORB_PICKS = ['random', 'most_used'];
export const POT_MODES = ['ante', 'double', 'all', 'lose'];
export const FROM_RESULTS = ['damage', 'gold', 'block', 'removed', 'stolen', 'resonance', 'healed'];
export const MAX_REPEAT = 1000;
export const MAX_PROCS = 10;
export const CURSE_MAX_STACKS = 10;
export const CURSE_PERCENT = 10;

export function pyrite(unit) { return Math.max(0, (I(unit.ore)) + (I(unit.gold)) + (I(unit.pyrite_delta))); }

export function amount(expr, c) {
	if (typeof expr === 'number') return Math.trunc(expr);
	if (!expr || typeof expr !== 'object') return 0;
	if ('const' in expr) return Math.trunc(expr.const);
	if ('term' in expr) return term(String(expr.term), expr, c);
	if ('rank' in expr) return I(c[String(expr.rank)]);
	if ('ladder' in expr) {
		const ladder = expr.ladder;
		if (!ladder.length) return 0;
		return Math.trunc(ladder[Math.max(0, Math.min(I(c.cut), ladder.length - 1))]);
	}
	const op = String(expr.op || '+');
	const values = (expr.args || []).map((a) => amount(a, c));
	if (!values.length) return 0;
	switch (op) {
		case 'if': return values[0] !== 0 ? I(values[1]) : I(values[2]);
		case 'ge': return values[0] >= values[1] ? 1 : 0;
		case 'eq': return values[0] === values[1] ? 1 : 0;
		case '+': return values.reduce((s, v) => satAdd(s, v), 0);
		case '-': return values.slice(1).reduce((s, v) => satAdd(s, -v), values[0]);
		case '*': return values.reduce((s, v) => satMul(s, v), 1);
		case 'min': return Math.min(...values);
		case 'max': return Math.max(...values);
		case 'floor_div': return values.length > 1 ? Math.trunc(values[0] / Math.max(1, values[1])) : values[0];
		case 'pct': return values.length > 1 ? satFloor((values[0] * values[1]) / 100) : values[0];
	}
	return 0;
}

// The dice showing `floor` or more, a Twin twice and every wild among them; `of` keeps only the
// even or odd ones (a wild is both), or the held or rerolled ones. After an Equinox every die is
// of either parity, that many times over (sim/rules.gd count_at_least).
export function countAtLeast(a, floor, of = '') {
	const parity = of === 'even' || of === 'odd';
	if (parity && I(a.both_parities) > 0) return Hand.weigh(a, Hand.matching(a, (v) => v >= floor)) * I(a.both_parities);
	let dice;
	if (parity) {
		const odd = of === 'odd';
		dice = Hand.matching(a, (v) => v >= floor && (v % 2 === 1) === odd);
	} else {
		dice = Hand.matching(a, (v) => v >= floor);
		if (of === 'held' || of === 'rerolled') {
			const among = a[`${of}_ids`] || [];
			dice = dice.filter((id) => among.includes(id));
		}
	}
	return Hand.weigh(a, dice);
}

export function term(name, node, c) {
	const a = c.a || {};
	const trig = c.trig || {};
	const unit = c.unit || {};
	switch (name) {
		case 'rolled': return I(c.rolled);
		case 'value': return I(trig.value);
		case 'second': return I(trig.second);
		case 'count': return I(trig.count);
		case 'high': case 'low': case 'total': case 'max_total': case 'odd': case 'even': case 'distinct': case 'held': case 'rerolled': case 'crowns': case 'high_crown': case 'low_dice': case 'high_dice': case 'high_sum':
			return I(a[name]);
		case 'missing': return Math.max(0, (I(a.max_total)) - (I(a.total)));
		case 'even_read': {
			// The even dice among the ones the trigger read (a Miasma's handful of highest).
			const evens = Hand.matching(a, (v) => v % 2 === 0);
			return Hand.weigh(a, (trig.dice || []).filter((id) => evens.includes(id)));
		}
		case 'pairs': {
			// Every pair whose value clears the trigger's rung: four or five alike are two, so is a full house.
			const floorPair = trig.forced ? 0 : (I(trig.need));
			let pairs = 0;
			for (const group of a.groups || []) if ((I(group.value)) >= floorPair) pairs += Math.trunc((I(group.count)) / 2);
			return pairs;
		}
		case 'pair_count': {
			// Every pair in the hand, rung or no rung: four or five alike are two, a full house two.
			let found = 0;
			for (const group of a.groups || []) found += Math.trunc((I(group.count)) / 2);
			return found;
		}
		case 'pairs_total': {
			// Those pairs' values added up: 4,4,2,2 is 6, and 3,3,3,3 is 6.
			let added = 0;
			for (const group of a.groups || []) added = satAdd(added, satMul(I(group.value), Math.trunc((I(group.count)) / 2)));
			return added;
		}
		case 'rerolls_left': return I(unit.rerolls);
		case 'run_kills': return I(c.run_kills);
		case 'run_breaks': return I(c.run_breaks);
		case 'healed_all': return satAdd(I(unit.healed), I(unit.overhealed));
		case 'self_dots': return I((unit.statuses || {}).poison) + I((unit.statuses || {}).burn);
		case 'matched': {
			// Every die in a set of two or more: the dice that match another.
			let matched = 0;
			for (const group of a.groups || []) if (I(group.count) >= 2) matched += Hand.weigh(a, group.dice || []);
			return matched;
		}
		case 'trophies': return I((unit.run_counts || {})['birthstone:trophies']);
		case 'envenom': return I((unit.statuses || {}).envenom);
		case 'crown_steps': return Hand.sizeSteps(a, a.crown_ids || []);
		case 'one_steps': return Hand.sizeSteps(a, a.one_ids || []);
		case 'fight_ones': return I(unit.fight_ones);
		case 'fresh_ones': return I(unit.fresh_ones);
		case 'target_curse': return I(((c.target_unit || {}).statuses || {}).curse);
		case 'colors': return I(c.colors);
		case 'dice': return I(a.dice_count);
		case 'count_value': { const w = I(node.value); return Hand.weigh(a, Hand.matching(a, (v) => v === w)); }
		case 'count_at_most': { const w = I(node.value); return Hand.weigh(a, Hand.matching(a, (v) => v <= w)); }
		case 'count_at_least': return countAtLeast(a, I(node.value), String(node.of || ''));
		case 'rerolled_total': return I(a.rerolled_total);
		case 'run_high': return I((a.straight || {}).high);
		case 'run_length': return I((a.straight || {}).length);
		case 'set_value': return I((a.best_set || {}).value);
		case 'set_count': return I((a.best_set || {}).count);
		case 'sum_low': return Hand.read(a, Math.max(1, I(node.value) || 1), false).sum;
		case 'sum_high': return Hand.read(a, Math.max(1, I(node.value) || 1), true).sum;
		case 'block': return I(unit.block);
		case 'block_lost': return I(unit.block_lost);
		case 'healed': return I(unit.healed);
		case 'dealt': return I(unit.dealt);
		case 'hp': return I(unit.hp);
		case 'max_hp': return I(unit.max_hp);
		case 'hp_missing': return Math.max(0, (I(unit.max_hp)) - (I(unit.hp)));
		case 'gold': return I(unit.gold);
		case 'pyrite': return pyrite(unit);
		case 'pot': return I(unit.pot);
		case 'enemy_poison': return I(c.enemy_poison);
		case 'fizzles': return I(c.fizzles);
		// What a creature reads off itself and off the fight (sim/creatures.gd context).
		case 'swell': return I(unit.swell);
		case 'held_gems': return (unit.held_gems || []).length;
		case 'biggest_hit': return I(unit.biggest_hit);
		case 'turns_acted': return I(unit.turns_acted);
		case 'party_heaviest_carat': return I(c.party_heaviest_carat);
		case 'party_best_turn': return I(c.party_best_turn);
		case 'party_richest': return I(c.party_richest);
		case 'strength': return I((unit.statuses || {}).strength);
		case 'crown_total': return I(a.crown_total);
		// How often this stone has fired this run, and what the rail has rung this fight.
		case 'run_fires': return I(c.run_fires);
		case 'fight_resonance': return (I(unit.fight_resonance)) + (I(c.resonance));
		case 'living_players': return Math.max(1, I((c.living_players ?? c.party ?? 1)));
		case 'resonance': return I(c.resonance);
		case 'previous_amount': return I(c.previous_amount);
		case 'carat': case 'cut': case 'clarity': case 'depth': case 'turn': case 'party': return I(c[name]);
	}
	return 0;
}

// A skill's card text with its Cut-dependent numbers written in; a number written
// `"scale": "steps"` grows with the stone's weight as its effect does (see caratSteps).
export function fill(text, numbers, cutStep, magnitude = 1) {
	if (!numbers || !Object.keys(numbers).length || !text.includes('{')) return text;
	const c = { cut: cutStep };
	let out = text;
	for (const key of Object.keys(numbers)) {
		let n = amount(numbers[key], c);
		if (numbers[key] && numbers[key].scale === 'steps') n = satFloor(n * (1 + caratSteps(magnitude)));
		const marker = `{${key}#`;
		while (out.includes(marker)) {
			const start = out.indexOf(marker);
			const stop = out.indexOf('}', start);
			if (stop < 0) break;
			const noun = out.slice(start + marker.length, stop);
			out = out.slice(0, start) + `${n} ${n === 1 ? noun : noun + 's'}` + out.slice(stop + 1);
		}
		out = out.split(`{${key}}`).join(String(n));
	}
	return out;
}

// The carat curve less its first step, divided by three (sim/rules.gd carat_steps): what a
// whole-number effect reads as procs, and what a multiplier written `scale: "steps"` grows by.
export const caratSteps = (magnitude) => Math.max(0, (magnitude - 1) / 3);

// How a whole-number effect answers to weight: extra goes, and the chance of one more.
export function caratProcs(magnitude) {
	const steps = Math.min(caratSteps(magnitude), MAX_PROCS);
	let whole = Math.floor(steps);
	let chance = Math.round((steps - whole) * 100);
	if (chance >= 100) { whole += 1; chance = 0; }
	const procs = Math.max(1, Math.min(1 + whole, MAX_PROCS));
	return { procs, chance: procs >= MAX_PROCS ? 0 : chance };
}

export function defaultTarget(kind, hostileSide = 'enemy') {
	if (HOSTILE.includes(kind)) return hostileSide;
	if (kind === 'revive') return 'downed_ally';
	return 'self';
}

export function resolveEffect(def, c, magnitude, hostileSide = 'enemy') {
	const kind = String(def.kind || 'damage');
	let raw = amount(def.amount ?? { const: 0 }, c);
	const scale = String(def.scale ?? (SCALED_BY_DEFAULT.includes(kind) ? 'carat' : 'none'));
	const weight = scale === 'carat' ? magnitude : scale === 'steps' ? 1 + caratSteps(magnitude) : 1;
	let final = scale === 'carat' || scale === 'steps' ? satFloor(raw * weight) : raw;
	if ('share' in def) {
		// A share of the amount, taken after carat so nothing small is rounded away; never below one.
		const share = Math.max(0, amount(def.share, c));
		final = satFloor(raw * weight * share / 100);
		if (raw > 0 && share > 0) final = Math.max(1, final);
		raw = satFloor(raw * share / 100);
	}
	let repeat = Math.max(0, Math.min(amount(def.repeat ?? { const: 1 }, c), MAX_REPEAT));
	// Barrage: a hit for each die in the straight, that die's number in the run plus the amount,
	// weighed one hit at a time; the amount is their average (sim/rules.gd resolve_effect).
	const perDie = String(def.per_die || '') === 'straight';
	const hits = [];
	let hitsRaw = 0;
	if (perDie) {
		const run = (c.a || {}).straight || {};
		let added = 0;
		for (let index = 0; index < Math.min((run.dice || []).length, MAX_REPEAT); index++) {
			const each = satAdd(I(run.low) + index, raw);
			const landed = scale === 'carat' || scale === 'steps' ? satFloor(each * weight) : each;
			hits.push(landed);
			added = satAdd(added, landed);
			hitsRaw = satAdd(hitsRaw, each);
		}
		repeat = hits.length;
		final = Math.trunc(added / Math.max(1, hits.length));
		raw = Math.trunc(hitsRaw / Math.max(1, hits.length));
	}
	const proc = scale === 'carat' || 'scale' in def ? { procs: 1, chance: 0 } : caratProcs(magnitude);
	// No cap short of the ceiling.
	const out = { kind, target: String(def.target || defaultTarget(kind, hostileSide)), amount: sat(final),
		raw, repeat, scaled: scale === 'carat', procs: proc.procs, proc_chance: proc.chance, dice: ((c.trig || {}).dice || []).slice() };
	if (perDie) { out.per_hit = hits; out.per_hit_ref = out.amount; out.per_hit_raw = hitsRaw; }
	// A Mosaic works out each go itself: it needs the stone's weight and Cut to do it.
	if (kind === 'mosaic') { out.weight = magnitude; out.cut_step = I(c.cut); }
	// A face raised by one proc is judged again by the next, against the line the trigger drew.
	if (kind === 'upgrade_faces') {
		const trig = c.trig || {};
		if (['below', 'at_most'].includes(trig.kind) && !trig.forced) out.line = { kind: trig.kind, need: I(trig.need) };
	}
	if ('cost' in def) out.cost = Math.max(0, amount(def.cost, c));
	if ('hp_cost' in def) out.hp_cost = Math.max(0, amount(def.hp_cost, c));
	for (const field of [...EFFECT_OPTIONS, 'splash', 'once', 'win_mult', 'lose_mult', 'text', 'color', 'rank']) if (field in def) out[field] = def[field];
	return out;
}

// What one go of an effect lands: a Barrage (`per_die`) hits with each die of its straight in turn,
// and whatever changed the amount since changes every hit in proportion (sim/rules.gd hit_amount).
export function hitAmount(effect, count) {
	const hits = effect.per_hit || [];
	if (!hits.length) return I(effect.amount);
	const each = I(hits[count % hits.length]);
	const ref = I(effect.per_hit_ref);
	if (ref <= 0 || I(effect.amount) === ref) return each;
	return satFloor(each * I(effect.amount) / ref);
}

// Every go of an effect added up: its amount times its repeats, or a Barrage's hits each.
export function effectTotal(effect) {
	const times = Math.max(1, I(effect.repeat));
	if (!(effect.per_hit || []).length) return I(effect.amount) * times;
	let total = 0;
	for (let index = 0; index < times; index++) total = satAdd(total, hitAmount(effect, index));
	return total;
}

// What the numbers in a rule mean, in words, for a table cell.
export function amountWords(expr, cutStep = null) {
	if (typeof expr === 'number') return String(Math.trunc(expr));
	if (!expr || typeof expr !== 'object') return '0';
	if ('const' in expr) return String(expr.const);
	if ('term' in expr) {
		if (expr.term === 'count_at_least' && expr.of) return `${expr.of} dice showing ${expr.value}+`;
		const names = { rerolled_total: 'the rerolled dice added up', rolled: 'rolled value', value: 'matched value', second: 'second value', count: 'dice matched', high: 'highest die', low: 'lowest die', total: 'dice total',
			sum_low: `sum of lowest ${expr.value || 1}`, sum_high: `sum of highest ${expr.value || 1}`, block: 'current block', block_lost: 'block lost', healed: 'healing done',
			enemy_poison: 'enemy poison', fizzles: 'unpaid fizzles', resonance: 'Resonance', pyrite: 'pyrite', odd: 'odd dice', even: 'even dice', distinct: 'distinct values', held: 'held dice', rerolled: 'rerolled dice',
			swell: 'its swelling', held_gems: 'gems it holds', biggest_hit: 'hardest hit on it this turn', party_heaviest_carat: "heaviest gem's carats",
			party_best_turn: "the party's best turn", party_richest: 'the richest purse', strength: 'its Strength', turns_acted: 'actions taken', living_players: 'players standing', pot: 'the pot', dealt: 'damage dealt', hp: 'health', max_hp: 'max health', hp_missing: 'missing health',
			pair_count: 'pairs', pairs_total: 'the pairs added up', rerolls_left: 'rerolls unused', run_kills: 'kills this run', run_breaks: 'times your Block broke', healed_all: 'healing done, past full too', self_dots: 'your Poison and Burn',
			matched: 'dice that match another', trophies: 'Trophies', envenom: 'your Envenomed', crown_steps: 'sizes over a d4 of your crowns', one_steps: 'sizes over a d4 of your 1s',
			high_dice: 'dice in the high half', high_sum: 'the high dice added up', low_dice: 'dice in the low half',
			fight_ones: '1s counted this fight', fresh_ones: '1s new this turn', target_curse: 'Curse on the target', colors: 'colors fired' };
		return names[expr.term] || expr.term;
	}
	if ('rank' in expr) return expr.rank;
	if ('ladder' in expr) return cutStep === null ? `[${expr.ladder.join(' · ')}]` : String(expr.ladder[Math.max(0, Math.min(cutStep, expr.ladder.length - 1))]);
	const parts = (expr.args || []).map((a) => amountWords(a, cutStep));
	const op = expr.op || '+';
	if (op === 'pct') return `${parts[1]}% of ${parts[0]}`;
	if (op === 'floor_div') return `${parts[0]} ÷ ${parts[1]}`;
	if (op === '*') return parts.join(' × ');
	return parts.join(` ${op} `);
}

// Whom a creature's effect lands on, in words (sim/creatures.gd TARGET_WORDS).
export const TARGET_WORDS = { heroes: 'all players', hero: 'all players', self: 'itself', allies: 'every creature', allies_other: 'every other creature',
	hero_least_block: 'the player with the least block', hero_most_hp: 'the player with the most health', hero_most_gold: 'the richest player',
	hero_top_damage: 'whoever hurt it most this turn', hero_top_dealt: 'whoever dealt the most last turn', hero_marked: 'every Marked player',
	spread: 'spread round the party' };
export function targetWords(effect, fallback = 'all players') { return TARGET_WORDS[String(effect.target || 'heroes')] || fallback; }
// The targets worth saying out loud after a label: a creature picking one player, or its own side.
const NAMED_TARGETS = ['allies_other', ...HERO_PICKS];
const FROM_WORDS = { damage: 'damage just dealt', gold: 'pyrite just gained', block: 'block just gained', removed: 'block just removed', stolen: 'pyrite stolen', healed: 'health just restored' };
const diceWords = (n) => `${n} ${n === 1 ? 'die' : 'dice'}`;

export function effectWords(effect, cutStep = null) {
	let n = amountWords(effect.amount ?? 0, cutStep);
	if (effect.from_result) n = `${n}% of the ${FROM_WORDS[effect.from_result] || effect.from_result}`;
	if (effect.of_target === 'hp_missing') n = `${n}% of the health each is missing`;
	else if (effect.of_target === 'afflictions') n = `${Number.isFinite(Number(n)) ? Number(n) / 100 : `${n}%`} for each different affliction on it`;
	const kind = String(effect.kind || '');
	const target = String(effect.target || '');
	const rep = effect.repeat !== undefined ? ` × ${amountWords(effect.repeat, cutStep)}` : '';
	const count = typeof effect.amount === 'number' ? effect.amount : Number((effect.amount || {}).const ?? NaN);
	const pick = String(effect.pick || 'random');
	const atHeroes = ['hero', 'heroes', ...HERO_PICKS].includes(target);
	let damage = `${n} damage${rep}`;
	if (effect.split_party) damage = `${n} damage${rep}, split across the party (rounded up)`;
	if (effect.piercing) damage += ' · ignores block';
	if (effect.flat) damage += ' · plus its Strength, nothing more';
	if (target === 'spread') damage += ' · spread round the party';
	const drunk = String(effect.color || 'random') === 'most_used' ? 'the color the party uses most' : 'a color';
	const showing = pick === 'showing';
	const labels = {
		damage, block: `${n} block${rep}`, heal: `heal ${n}${rep}`, gold: atHeroes ? `drops ${n} pyrite` : `${n} pyrite`, poison: `${n} poison${rep}`, stun: target === 'self' ? `stuns itself · ${n} turn` : `stun ${n}`, remove_block: effect.remove_all ? 'removes all your block' : `remove ${n} block`,
		cleanse: n === '99' ? 'sheds every affliction on it' : `cleanse ${n}`, curse: `${n} Curse`, ward: `${n} Ward`, retain: `retain ${n} block`, charged: `${n} Charged`, regeneration: `${n} Regeneration`, spikes: `${n} Spikes`,
		random_debuff: `${n} of ${(effect.from || []).length ? effect.from.map((k) => ({ clouded: 'Clouded', die_steal: 'Bound', dice_dread: 'Dread', marked: 'Marked', stun: 'Stun' }[k] || k)).join(', ') : 'a debuff'}, drawn at random each go`,
		lose_hp: effect.of_target === 'afflictions' ? `loses health: ${n}${rep} · no block soaks it` : `loses ${n} health${rep} · no block soaks it`,
		marked: `${n} Marked`, dulled: `${n} Dulled`, clouded: atHeroes || !target ? 'cloud a socket' : `Clouded for ${n} actions · one random ability disabled`, die_steal: `suppress ${n} die`, dice_dread: `${n} Dread`,
		dice_upgrade: `dice +${n} tier${effect.cap ? ` (${String(effect.cap).toLowerCase()} at most)` : ''}`,
		max_hp_loss: `−${n} max HP`, lifeline: `${n} Lifeline`, detonate: `${n} damage per poison consumed`, wager: `wager: ${n} damage`, stake: `stake: amplify next`,
		coin_flip: `${n}% coin flip`, sparkle: `${n} Sparkle`, quality_bonus: `stones +${n}% better`, appraise: `appraise ${effect.stones ?? 1} raw stone, ${n}% of its worth as damage`, upgrade_faces: `raise matched faces by ${n}`,
		phantom_high: `${n} phantom of the highest die`, gem_rank: `+${n} ${effect.rank || 'rank'}`, set_match: 'join a die to the strongest set', grant_reroll: `${n} extra reroll`,
		retrigger_previous: `repeat the previous gem at ${n}%`, resonance: `+${n} Resonance`, replay_color: `replay every ${effect.color ? effect.color.toLowerCase() : ''} gem`,
		rank_buff: `+${n} ${effect.rank || 'rank'} to every gem`, replay_fizzled: `fire ${n} dark gem`, repeat_next: `next gem fires ${n} more`, damage_curse: `damage = ${n}% of Curse stacks`,
		void_copy: `${n} Void copy of the last gem that fired`,
		phantom_roll: effect.of === 'largest' ? `roll ${n} phantom copy of your largest die` : `roll ${n} phantom ${String(effect.shape || 'D6').toLowerCase()}`,
		bonus_die: `a ${effect.pattern === 'gamblers' ? "Gambler's " : ''}${String(effect.shape || 'D6').toLowerCase()} joins next turn's throw`,
		double_resonance_next: 'double Resonance next turn', lose_pyrite: `lose ${n} pyrite`,
		reflect_blows: `reflect ${effect.pct ?? 50}% of the next ${n === '1' ? 'blow' : `${n} blows`} back at the thrower`,
		amplify_next: `amplify next gem ${n}%`, revive: 'revive an ally', max_hp: `+${n} max HP`,
		// What Flawless lines add (sim/rules.gd).
		regen_tick: 'Regeneration ticks now', strength_guard: 'Strength adds to Block, for the fight', poison_safe: 'own Poison hurts nothing this turn', envenom_thorns: 'Spikes and reflections carry Envenom',
		gild_block: `every hit blocked this turn pays ${n} pyrite`, carry_rerolls: "next turn's unused rerolls carry on", mortar: 'retained Block lands as the next turn opens', graft_pairs: 'the lower pair takes the higher pair\'s number',
		restart_rail: `with ${n} gems dark, the dice are thrown again and the rail starts over`, enrich_forever: `neighbours +${n} carat for good · this gem is destroyed`,
		// The variant Birthstones' own (sim/rules.gd).
		envenom: `${n} Envenomed`, arpeggio: `each die in the scale adds its number to Resonance, then deals ${n}% of Resonance to every creature`,
		prize: n === '1' ? 'every set pays its Prize' : `every set pays its Prize ${n} times`, quilt: `every color that fired gives its gift, worth ${n}`,
		second_act: 'every die is thrown again and the whole rail plays once more', grow_dice: `every die ${n === '1' ? 'a size' : `${n} sizes`} bigger for the fight`,
		fight_count: `counts ${n} more 1s this fight`,
		// The Transcendents' own (sim/rules.gd).
		ratchet: `${Number(effect.step ?? 1) < 0 ? 'every low die shows 1 less' : 'every high die shows 1 more'}${effect.permanent ? ', for good' : ' for the fight'}`,
		mosaic: `${n} random ${n === '1' ? 'effect' : 'effects'}, each stronger than the last`,
		both_parities: n === '1' ? 'every die counts as odd and even this turn' : `every die counts as odd and even this turn, ${n} times over`,
		// Elites only, and rare.
		mar_die: 'mars a face of one of your dice (blank or locked)',
		grind_die: showing ? `every face your dice show loses 1${effect.permanent ? ', for good' : ' for the fight'}` : `your ${pick === 'high' ? 'highest die' : 'die'} loses 1 from its top face${effect.permanent ? ' for good' : ' for the fight'}`,
		lock_die: 'locks one of your dice this turn',
		break_die: effect.permanent ? 'destroys one of your dice for the rest of the fight' : 'breaks one of your dice · it grows back next turn',
		downgrade_die: pick === 'all' ? 'every one of your dice shrinks a size for the fight' : `your ${pick === 'high' ? 'highest die' : 'die'} shrinks a size for the fight`,
		blank_face: 'the face one of your dice shows is blank for the rest of the fight',
		break_gem: `melts one of your gems${effect.permanent ? ' for the rest of the fight' : ' until next turn'}`,
		// Creature-only, what the deeper mines fight with (sim/creatures.gd effect_words).
		summon: n === '1' ? `${summonedName(effect)} joins the fight` : `${n} ${summonedName(effect)}s join the fight`,
		purge: `sheds ${n}% of its poison`,
		burrow: 'burrows · cannot be targeted until its next action',
		absorb_color: `drinks ${drunk}${effect.add ? ' as well' : ''} · those gems do it no damage, and what they would give their owner goes to it`,
		reflect: `until its next action, ${n}% of every blow on it goes back to every player`,
		mirror: n === '1' ? 'the next blow on it hits whoever threw it instead' : `the next ${n} blows on it hit whoever threw them instead`,
		festering: `${n} Festering · healing halved`,
		scorched: `${n} Scorched · block gained halved`,
		burn: `${n} Burn · hurts at the end of each turn, block soaks it, one less each turn`,
		strength: `${n} Strength · ${n} more on every blow, for the fight`,
		roll_again: 'throws this die once more',
		end_action: 'its action ends here',
		exhibit: 'fires every gem it holds, as its own',
		die_lock: `locks your ${pick === 'high' ? 'highest die' : pick === 'low' ? 'lowest die' : diceWords(Number.isFinite(count) ? count : 1)} · it comes up the same and cannot be rerolled next turn`,
		// One player picked (the Magpie robs the richest; the target is named after the label), or every player.
		steal_gold: (HERO_PICKS.includes(target) ? (effect.pct ? `takes ${n}% of their pyrite` : `takes ${n} pyrite`) : (effect.pct ? `takes ${n}% of each player's pyrite` : `takes ${n} pyrite from each player`)) + (effect.least > 0 ? `, at least ${effect.least}` : '') + (effect.hurt ? (HERO_PICKS.includes(target) ? ' · and hits them for what it took' : ' · and hits each for what it took') : ''),
		empower_next: `its next attack deals ${n}% more`,
		rally: `every creature deals ${n} more this turn`,
		grow_die: `grows another head: +1 ${String(effect.shape || 'D6').toLowerCase()} (${effect.cap ?? 5} at most)`,
		swell: `swells by ${n} · its burst grows`,
		hold_gem: `takes ${{ hardest: 'the gem that hit it hardest this turn', usable: 'the finest gem it can fire itself' }[String(effect.pick || 'hardest')] || "the party's highest-grade gem"} off a rail until it dies`,
		bury_socket: 'buries the socket holding your heaviest gem',
		charge: chargeWords(effect, cutStep),
	};
	let words = labels[kind] || `${kind.replace(/_/g, ' ')} ${n}`;
	// A creature that names one player, or every other creature, says so.
	if (NAMED_TARGETS.includes(target) && kind !== 'summon') words += ` · ${TARGET_WORDS[target]}`;
	else if (target === 'self' && HOSTILE.includes(kind) && kind !== 'stun' && !CREATURE_KINDS.includes(kind)) words += ' · itself';
	return words;
}

function summonedName(effect) {
	const key = String(effect.creature || '');
	return C.creature(key).name || (key ? C.title(key) : 'creature');
}

function chargeWords(effect, cutStep) {
	const turns = Number(effect.turns ?? 2);
	const winding = effect.store ? 'all the damage it was dealt meanwhile, back at every player' : (effect.release || []).map((e) => effectWords(e, cutStep)).join(' and ');
	let words = `charges for ${turns} ${turns === 1 ? 'action' : 'actions'}, then: ${winding}`;
	if (Number(effect.guard_pct ?? 0) > 0) words += ` · takes ${effect.guard_pct}% less meanwhile`;
	if (Number(effect.cancel_pct ?? 0) > 0) words += ` · losing ${effect.cancel_pct}% of its health meanwhile cancels it`;
	return words;
}
