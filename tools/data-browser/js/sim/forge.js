// Where stones, dice and encounters come out of the rock: a port of sim/forge.gd, plus the
// exact distributions behind its rolls so the browser can chart odds without sampling.

import * as C from './content.js';
import * as Dice from './dice.js';
import * as Stone from './stone.js';
import { roundi, satFloor } from './numbers.js';

export const DEFAULT_CLASS_WEIGHTS = { PINPOINT: 10, LENS: 6, FEATHER: 4, FRACTURE: 3, STAR: 0.3 };
export const JACKPOT_PERCENT = 2;
export const LUCK_PER_DEPTH = 0.5;
// A mine's carat band (sim/forge.gd): luck levels off below the usual top, each carat past it
// holds BAND_KEEP_PERCENT of the time, and nothing comes out over the cap.
export const BAND_SPREAD = 1.2;
export const BAND_LUCK_SPAN = 8;
export const BAND_KEEP_PERCENT = 35;
export const HOME_BATCH_WEIGHT = 2;
export const LUCK_DEPTH_CAP = 10;

export const mineLuck = (mine) => Number(mine.luck ?? mine.quality ?? 0);
export const quality = (depth, bonus = 0) => Math.min(depth * LUCK_PER_DEPTH, LUCK_DEPTH_CAP) + bonus;
// A Hazard tier's rock rolls kinder for every tier (docs/HAZARDS.md); the tier rides on the
// mine as `hazard`, the way sim/descent.gd mine_of hands it to the forge.
export const hazardOf = (mine) => Math.max(0, Math.trunc(Number(mine?.hazard ?? 0)));
// How many of an endless mine's Wardens stand above this depth: what its band and its luck climb by.
export const wardensAbove = (mine, depth) => Math.trunc(Math.max(0, depth - 1) / Math.max(1, Math.trunc(Number(mine.warden_every ?? 8))));
// The Rift in a run (its place's `luck_per_warden`) has no shallows: its first floor rolls with the
// whole of depth's share, and every Warden above adds more.
export function luck(mine, depth, bonus = 0) {
	const base = mineLuck(mine) + bonus + Number(C.constant('hazard_luck', 0.25)) * hazardOf(mine);
	if (mine.endless && mine.luck_per_warden != null) return LUCK_DEPTH_CAP + wardensAbove(mine, depth) * Number(mine.luck_per_warden) + base;
	return quality(depth, base);
}
export const hazardMax = () => Math.min(Math.trunc(Number(C.constant('hazard_max', 20))), Array.isArray(C.getPack().hazard_tiers) ? C.getPack().hazard_tiers.length : 0);

// A mine as a Hazard tier's rock: what the map and the expedition read off it.
export function atHazard(mine, tier) {
	if (!(tier > 0)) return mine;
	return { ...mine, hazard: Math.trunc(tier) };
}

// How far a Hazard tier lifts a mine's carat band. In a run the mine's place sets it (its
// `hazard_carats` at Hazard 20, `run_slots`); a mine read outside a run takes the pack's
// `hazard_carats` at the top of the ladder, all of it for the Hollow and the Rift and a sixth of
// it a mine further up.
export function hazardCarats(mine, tier = -1) {
	const hazard = tier >= 0 ? Math.trunc(tier) : hazardOf(mine);
	if (hazard <= 0) return 0;
	if (mine.hazard_carats != null) return Math.round(Number(mine.hazard_carats) * hazard / Math.max(1, hazardMax()));
	const share = Math.max(1, Math.min(6, Math.trunc(Number(mine.tier ?? 1)))) / 6;
	return Math.round(Number(C.constant('hazard_carats', 7)) * hazard / Math.max(1, hazardMax()) * share);
}

export function caratParams(q) {
	return { mean: Math.max(1, 1.5 + q * 0.5), deviation: Math.max(1, 1.6 + q * 0.08) };
}

function normalCdf(x) {
	// Abramowitz-Stegun 7.1.26, good to ~1e-7.
	const sign = x < 0 ? -1 : 1;
	const z = Math.abs(x) / Math.SQRT2;
	const t = 1 / (1 + 0.3275911 * z);
	const erf = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-z * z);
	return 0.5 * (1 + sign * erf);
}

// {soft, cap} for a mine at a depth, or null for a mine that writes no band. An endless
// mine's band climbs with every Warden stationed above the depth.
export function caratBand(mine, depth) {
	const band = mine.carat || null;
	if (!band) return null;
	let soft = Number(band.soft ?? Stone.caratMax());
	let cap = Number(band.cap ?? Stone.caratMax());
	if (mine.endless) {
		const climbed = wardensAbove(mine, depth) * Number(mine.carat_per_warden ?? 0);
		soft += climbed;
		cap += climbed;
	}
	// A Hazard tier lifts the band, and past its usual top a stone keeps growing toward the
	// cap (`pressure`, a percent a carat).
	const lift = hazardCarats(mine);
	soft += lift;
	cap += lift;
	cap = Math.max(1, Math.min(cap, Stone.caratMax()));
	const out = { soft: Math.max(1, Math.min(soft, cap)), cap };
	const hazard = hazardOf(mine);
	if (hazard > 0) out.pressure = Number(C.constant('hazard_pressure_pct', 3.25)) * hazard;
	return out;
}

function rawCarats(mean, deviation, max) {
	// A rounded normal with a 2% jackpot of +1..2, before any clamping: [{k, p}].
	const lowK = Math.floor(mean - 8 * deviation) - 1;
	const highK = Math.ceil(mean + 8 * deviation) + 1;
	const out = new Map();
	const add = (k, p) => out.set(k, (out.get(k) || 0) + p);
	for (let k = lowK; k <= highK; k++) {
		let p = normalCdf((k + 0.5 - mean) / deviation) - normalCdf((k - 0.5 - mean) / deviation);
		if (k === lowK) p = normalCdf((k + 0.5 - mean) / deviation);
		if (k === highK) p = 1 - normalCdf((k - 0.5 - mean) / deviation);
		if (p <= 0) continue;
		add(k, p * (1 - JACKPOT_PERCENT / 100));
		for (let bonus = 1; bonus <= 2; bonus++) add(k + bonus, (p * (JACKPOT_PERCENT / 100)) / 2);
	}
	return out;
}

// The exact chance of each carat count at luck q, inside a mine's band when it has one.
export function caratDistribution(q, band = null) {
	const max = Stone.caratMax();
	if (band) {
		const top = Math.max(1.5, band.soft - 0.5);
		const mean = 1.5 + (top - 1.5) * (1 - Math.exp(-Math.max(q, 0) / BAND_LUCK_SPAN));
		const out = new Array(max + 1).fill(0);
		const keep = BAND_KEEP_PERCENT / 100;
		for (const [k, p] of rawCarats(mean, BAND_SPREAD, max)) {
			if (k <= band.soft) { out[Math.max(1, Math.min(band.cap, k))] += p; continue; }
			// Each carat past the soft line holds with `keep`; the first that does not stops it.
			let reach = band.soft;
			let still = p;
			while (reach < k) {
				out[Math.min(band.cap, reach)] += still * (1 - keep);
				still *= keep;
				reach += 1;
			}
			out[Math.min(band.cap, k)] += still;
		}
		// A Hazard tier's pressure: a stone at the usual top or over keeps growing toward the cap.
		const pressure = Number(band.pressure || 0) / 100;
		if (pressure > 0) for (let k = Math.max(1, band.soft); k < band.cap; k++) { out[k + 1] += out[k] * pressure; out[k] *= 1 - pressure; }
		const sum = out.reduce((a, b) => a + b, 0);
		return out.map((p) => p / sum);
	}
	const { mean, deviation } = caratParams(q);
	const out = new Array(max + 1).fill(0);
	const clamp = (k) => Math.max(1, Math.min(max, k));
	for (const [k, p] of rawCarats(mean, deviation, max)) out[clamp(k)] += p;
	const sum = out.reduce((a, b) => a + b, 0);
	return out.map((p) => p / sum);
}

export function cutWeights(q) {
	return C.cuts().map((cut, index) => Number(cut.weight ?? 1) * Math.max(0.08, 1 + q * 0.06 * (index - 2)));
}
export function clarityWeights(q) {
	const clear = C.clearIndex();
	return C.clarities().map((clarity, index) => { const d = Math.abs(index - clear); return Number(clarity.weight ?? 1) * Math.max(0.06, 1 + q * 0.025 * d * d); });
}
export const normalize = (weights) => { const s = weights.reduce((a, b) => a + b, 0) || 1; return weights.map((w) => w / s); };

// What the rock here can hold: a list the mine writes in full, or else its own batch and the
// batches of every mine above it. A skill in no batch is in every pool.
export function batchTiers() {
	const out = {};
	for (const key of C.keys('mines')) {
		const def = C.mine(key);
		for (const skill of def.batch || []) out[skill] = Number(def.tier ?? 1);
	}
	return out;
}
export function skillPool(mine) {
	const listed = mine.skills || [];
	if (listed.length) return listed.map(String);
	const keys = C.keys('skills');
	const batched = batchTiers();
	if (!Object.keys(batched).length) return keys;
	const tier = Number(mine.tier ?? 1);
	return keys.filter((k) => !(k in batched) || batched[k] <= tier);
}
export function inclusionPool(mine) {
	const listed = mine.inclusions || [];
	return listed.length ? listed.map(String) : C.keys('inclusions');
}

// {skill: weight} for the rock's ordinary table. Opals weigh nothing here.
export function skillTable(mine, pool = []) {
	const keys = pool.length ? pool : skillPool(mine);
	const colorWeights = mine.color_weights || {};
	const table = {};
	for (const key of keys) {
		const skill = C.skill(key);
		if (!Object.keys(skill).length) continue;
		let weight = C.rarityWeight(skill.rarity || 'COMMON');
		weight *= Number(colorWeights[skill.color] ?? 100) / 100;
		if ((mine.batch || []).includes(key)) weight *= HOME_BATCH_WEIGHT;
		table[key] = weight;
	}
	let total = 0;
	for (const k in table) total += table[k];
	if (total <= 0) for (const k in table) table[k] = 1;
	return table;
}

export function zoningColor(def) {
	for (const m of def.modifiers || []) if (m && m.kind === 'color_also') return String(m.color || '');
	return '';
}

// The weight each inclusion carries in the draw, after the class defaults and the own-color rule.
export function inclusionWeights(mine, ownColor = '', forcedClass = '') {
	const table = {};
	for (const key of inclusionPool(mine)) {
		const def = C.inclusion(key);
		if (!Object.keys(def).length) continue;
		const cls = String(def.class || 'PINPOINT');
		if (forcedClass && cls !== forcedClass) continue;
		if (ownColor && zoningColor(def) === ownColor) continue;
		table[key] = Number(def.weight ?? DEFAULT_CLASS_WEIGHTS[cls] ?? 1);
	}
	return table;
}

// The exact chance each inclusion ends up in a stone with `slots` slots: sequential draws
// without replacement from the weighted table.
export function inclusionOdds(slots, mine, ownColor = '') {
	const table = inclusionWeights(mine, ownColor);
	const keys = Object.keys(table);
	const odds = Object.fromEntries(keys.map((k) => [k, 0]));
	if (slots <= 0 || !keys.length) return odds;
	const walk = (taken, probability, depth) => {
		if (depth >= slots) return;
		let total = 0;
		for (const k of keys) if (!taken.has(k)) total += table[k];
		if (total <= 0) return;
		for (const k of keys) {
			if (taken.has(k)) continue;
			const p = (probability * table[k]) / total;
			odds[k] += p;
			if (depth + 1 < slots) { taken.add(k); walk(taken, p, depth + 1); taken.delete(k); }
		}
	};
	walk(new Set(), 1, 0);
	return odds;
}

export function rollCarat(rng, q, band = null) {
	if (!band) {
		const { mean, deviation } = caratParams(q);
		let carat = Math.round(rng.randfn(mean, deviation));
		if (rng.chance(JACKPOT_PERCENT)) carat += rng.randiRange(1, 2);
		return Math.max(1, Math.min(carat, Stone.caratMax()));
	}
	const top = Math.max(1.5, band.soft - 0.5);
	const mean = 1.5 + (top - 1.5) * (1 - Math.exp(-Math.max(q, 0) / BAND_LUCK_SPAN));
	let drawn = Math.round(rng.randfn(mean, BAND_SPREAD));
	if (rng.chance(JACKPOT_PERCENT)) drawn += rng.randiRange(1, 2);
	if (drawn > band.soft) {
		let held = band.soft;
		while (held < drawn && rng.chance(BAND_KEEP_PERCENT)) held += 1;
		drawn = held;
	}
	drawn = Math.max(1, Math.min(drawn, band.cap));
	// A Hazard tier's pressure: a stone that reached the usual top keeps growing toward the cap.
	const pressure = Number(band.pressure || 0);
	if (pressure > 0 && drawn >= band.soft) while (drawn < band.cap && rng.chance(pressure)) drawn += 1;
	return drawn;
}
export const rollCut = (rng, q) => Math.max(0, rng.weightedIndex(cutWeights(q)));
export const rollClarity = (rng, q) => Math.max(0, rng.weightedIndex(clarityWeights(q)));

export function rollInclusions(rng, count, mine, forcedClass = '', ownColor = '') {
	const out = [];
	const pool = inclusionPool(mine);
	for (let slot = 0; slot < count; slot++) {
		const table = {};
		for (const key of pool) {
			if (out.includes(key)) continue;
			const def = C.inclusion(key);
			if (!Object.keys(def).length) continue;
			const cls = String(def.class || 'PINPOINT');
			if (forcedClass && cls !== forcedClass) continue;
			if (ownColor && zoningColor(def) === ownColor) continue;
			table[key] = Number(def.weight ?? DEFAULT_CLASS_WEIGHTS[cls] ?? 1);
		}
		const picked = rng.weightedKey(table);
		if (!picked) break;
		out.push(picked);
	}
	return out;
}

export function rollStone(rng, mine, depth, bonus = 0, pool = []) {
	const q = luck(mine, depth, bonus);
	const skill = rng.weightedKey(skillTable(mine, pool));
	const carat = rollCarat(rng, q, caratBand(mine, depth));
	const cut = rollCut(rng, q);
	const clarity = rollClarity(rng, q);
	const inclusions = rollInclusions(rng, Stone.inclusionSlots(clarity), mine, '', String(C.skill(skill).color || ''));
	return Stone.make(skill, carat, cut, clarity, inclusions);
}

// A die is a shape and one or two variations, never none and never all three.
export const ONE_AXIS_PERCENT = 60;
export const AXIS_WEIGHTS = { pattern: 45, etching: 35, material: 20 };
export const PATTERN_MULT = 1.25;
export const ETCH_MULT = 1.5;
export const BANE_MULT = 0.6;
export const MATERIAL_MULT = 2;
export const PATTERN_PRICE = { stretched: 1.4 };
export const MATERIAL_PRICE = { glass: 1.75, opal: 3 };
// How much likelier a second variation gets the deeper the die is found.
export const secondAxisChance = (mine, depth) => luck(mine, depth);

export function dieTable(mine, shapes = []) {
	const narrowed = shapes.filter((k) => Dice.SHAPES[String(k)]);
	const pool = narrowed.length ? narrowed.map(String) : shapePool(mine);
	const table = {};
	for (const key of pool) { const def = C.die(key); table[key] = Object.keys(def).length ? C.rarityWeight(def.rarity || 'COMMON') : 1; }
	return table;
}

export function shapePool(mine) {
	const pool = (mine.dice || []).map(String).filter((k) => Dice.SHAPES[k]);
	return pool.length ? pool : Dice.TIERS.slice();
}

function rarityTable(section, allow = null) {
	const table = {};
	for (const key of C.keys(section)) {
		const def = C.entry(section, key);
		const written = String(def.key || '');
		if (!written || (allow && !allow(written, def))) continue;
		table[written] = C.rarityWeight(def.rarity || 'COMMON');
	}
	return table;
}

export const patternTable = (shape) => rarityTable('patterns', (key) => Dice.patternAllows(key, shape));
export const etchingTable = (bane = false) => rarityTable('etchings', (_key, def) => Boolean(def.bane) === bane);
export const materialTable = () => rarityTable('materials');

export function rollPattern(rng, shape) {
	const table = patternTable(shape);
	return Object.keys(table).length ? rng.weightedKey(table) : '';
}

export function rollEtching(rng, bane = false) {
	const table = etchingTable(bane);
	return Object.keys(table).length ? rng.weightedKey(table) : '';
}

export function rollMaterial(rng) {
	const table = materialTable();
	return Object.keys(table).length ? rng.weightedKey(table) : '';
}

export function rollAxes(rng) {
	const wanted = rng.randf() * 100 < ONE_AXIS_PERCENT ? 1 : 2;
	const table = { ...AXIS_WEIGHTS };
	const picked = [];
	while (picked.length < wanted && Object.keys(table).length) {
		const axis = rng.weightedKey(table);
		picked.push(axis);
		delete table[axis];
	}
	return picked;
}

export function vary(die, axes, rng) {
	for (const axis of axes) {
		if (axis === 'pattern') {
			const pattern = rollPattern(rng, die.shape);
			if (pattern) {
				const made = Dice.make(die.shape, die.id, { pattern, rng, material: die.material || '', etches: Dice.etchings(die) });
				for (const key of Object.keys(die)) delete die[key];
				Object.assign(die, made);
			}
		} else if (axis === 'etching') {
			const kind = rollEtching(rng);
			if (kind && (die.faces || []).length) Dice.etch(die, rng.randiRange(0, die.faces.length - 1), kind);
		} else if (axis === 'material') {
			die.material = rollMaterial(rng);
		}
	}
	return die;
}

export function rollDie(rng, mine, depth, id = 'die', shapes = []) {
	const shape = rng.weightedKey(dieTable(mine, shapes));
	const die = Dice.make(shape, id, { rng });
	const axes = rollAxes(rng);
	if (axes.length === 1 && rng.randf() * 100 < secondAxisChance(mine, depth)) {
		for (const extra of rollAxes(rng)) if (!axes.includes(extra)) { axes.push(extra); break; }
	}
	return vary(die, axes, rng);
}

export function diePrice(die) {
	let base = Number(C.die(String(die.shape || 'D6')).price ?? 10);
	if (die.pattern) base *= Number(PATTERN_PRICE[die.pattern] ?? PATTERN_MULT);
	for (const entry of Dice.etchings(die)) base *= Dice.BANE_FACES.includes(entry.kind) ? BANE_MULT : ETCH_MULT;
	if (die.material) base *= Number(MATERIAL_PRICE[die.material] ?? MATERIAL_MULT);
	return Math.max(1, Math.round(base));
}

export function bandFor(mine, depth) {
	let chosen = null;
	for (const band of mine.bands || []) if (Number(band.from_depth ?? 1) <= depth) chosen = band;
	if (!chosen && (mine.bands || []).length) chosen = mine.bands[0];
	return chosen || { creatures: {} };
}

// A party meets the same number a lone delver does: each creature is bred tougher for it
// instead (creatureHp), so `party` no longer moves the budget. An elite fight has half again.
export function encounterBudget(depth, _party = 1, elite = false) {
	let budget = 3 + depth * 0.6;
	if (elite) budget *= 1.5;
	return budget;
}
export const ENCOUNTER_MOST = 3;

// Since December 2026 (docs/RUN_SHAPE.md, review card R5): at most two kinds of creature in a
// fight (`fight_kinds`), up to `pack_most` of them; a brute fight (decided by the caller) is one
// creature, or two of a kind when the budget runs to it, bred stronger where it is laid out.
export function encounter(rng, mine, depth, party, elite = false, brute = false) {
	const band = bandFor(mine, depth);
	const table = {};
	for (const key in band.creatures || {}) table[key] = Number(band.creatures[key]);
	if (!Object.keys(table).length) return [];
	let budget = encounterBudget(depth, party, elite);
	if (brute) {
		const key = rng.weightedKey(table);
		const threat = Number(C.creature(key).threat ?? 1);
		return threat * 2 <= budget * Number(C.constant('brute_pair_budget', 0.75)) ? [key, key] : [key];
	}
	const most = Math.max(1, Number(C.constant('pack_most', ENCOUNTER_MOST)));
	const kindsMost = Math.max(1, Number(C.constant('fight_kinds', 2)));
	const picked = [];
	const kinds = [];
	let guard = 0;
	while (picked.length < most && guard < 20) {
		guard += 1;
		let key = rng.weightedKey(table);
		if (kinds.length >= kindsMost && !kinds.includes(key)) {
			const narrowed = {};
			for (const kind of kinds) narrowed[kind] = table[kind];
			key = rng.weightedKey(narrowed);
		}
		const threat = Number(C.creature(key).threat ?? 1);
		if (!picked.length || threat <= budget) {
			picked.push(key);
			if (!kinds.includes(key)) kinds.push(key);
			budget -= threat;
		} else break;
	}
	return picked;
}

// How much tougher a mine breeds its creatures than the Quarry (sim/descent.gd creature_scale).
// A hallway fight (no elite, Warden or boss) hits harder and falls sooner (W5, November 13, 2026).
export function creatureScale(mine, depth, hallway = false) {
	let hp = Number(mine?.hp_mult ?? 1);
	let damage = Number(mine?.damage_mult ?? 1);
	if (hallway) {
		hp *= Number(C.constant('hallway_hp', 1));
		damage *= Number(C.constant('hallway_damage', 1));
	}
	if (mine?.endless) {
		const spans = Math.max(0, depth - 1) / Math.max(1, Number(mine.warden_every ?? 8));
		hp *= Math.pow(Number(mine.growth?.hp ?? 1), spans);
		damage *= Math.pow(Number(mine.growth?.damage ?? 1), spans);
		// The growth itself grows (sim/descent.gd creature_scale, difficulty pass R7).
		hp *= Math.pow(Number(mine.growth?.hp_accel ?? 1), (spans * spans) / 2);
		damage *= Math.pow(Number(mine.growth?.damage_accel ?? 1), (spans * spans) / 2);
	}
	return { hp, damage };
}

// The share of a creature's blow that gets past Block at a depth (sim/descent.gd chip_pct).
export function chipPct(mine, depth) {
	let chip = Number(mine?.chip_pct ?? 0);
	if (mine?.endless) chip += Number(mine.growth?.chip ?? 0) * Math.max(0, depth - 1) / Math.max(1, Number(mine.warden_every ?? 8));
	return Math.max(0, Math.min(100, Math.trunc(chip)));
}

// The factor a creature's health is bred with (sim/creatures.gd make): its block, heals and
// Regeneration carry the same one (DeepCreatures.health_pct).
export function creatureHealthScale(depth, party, mine = null) {
	let scale = 1 + Number(C.constant('depth_hp_scale', 0.05)) * Math.max(0, depth - 1);
	// A lone delver's health for every player on the run (sim/creatures.gd make).
	scale *= Math.max(1, Math.trunc(party));
	scale *= creatureScale(mine, depth).hp;
	return scale;
}

export function creatureHp(def, depth, party, mine = null) {
	return Math.max(1, satFloor(Math.round(Number(def.hp ?? 10) * creatureHealthScale(depth, party, mine))));
}

// A creature's flat damage bonus at a depth: depth ÷ depth_damage_every, spread over its dice.
export function creatureDamageBonus(def, depth) {
	const count = Math.max(1, (def.dice || []).length);
	return Math.trunc(Math.trunc(depth / Math.max(1, Number(C.constant('depth_damage_every', 4)))) / count);
}

// Chamber weights at a depth, after the depth rules: no elite through depth 2, no merchant at depth 1.
export function chamberTable(mine, depth) {
	const weights = { ...(mine.chambers || { fight: 48, elite: 12, vein: 18, oddity: 14, merchant: 8, smithy: 6, carver: 6, well: 5, rest_stop: 3, gemcutter: 3 }) };
	if (depth <= 2) delete weights.elite;
	if (depth <= 1) delete weights.merchant;
	return weights;
}

// Ore paid out for a won fight, before gold effects: ore_per_fight + depth, doubled for an
// elite and tripled for a Warden.
export function fightOre(depth, kind = 'fight') {
	let ore = Number(C.constant('ore_per_fight', 6)) + depth;
	if (kind === 'elite') ore *= 2;
	if (kind === 'warden') ore *= 3;
	return ore;
}

// What the winch wants to haul the party up (sim/descent.gd lift_cost): so much a floor, a
// share for every living rider. A party that pushed on from one mine into the next pays for the
// floors of the mines above as well (`carried`). Tight Winch doubles it, Greased Winch waives it.
export function liftCost(depth, riders, { carried = 0, tight = false, greased = false } = {}) {
	if (greased) return 0;
	const floors = Math.trunc(depth) + Math.trunc(carried);
	return roundi(Number(C.constant('lift_ore_per_depth', 10.5)) * Math.max(1, floors) * Math.max(1, Math.trunc(riders)) * (tight ? 2 : 1));
}
export const isLanding = (depth) => depth > 0 && depth % Number(C.constant('landing_every', 4)) === 0;
// The last floor of a mine, where its final boss waits; 0 for one with no bottom.
export const mineBottom = (mine) => (mine?.endless ? 0 : Number(mine?.depth ?? 24));
// Who guards the nth Warden hall of an endless mine (sim/descent.gd warden_key): the Wardens in
// turn, and every `unmade_every`th one the mine's own Infinite Void instead, the cycle skipping that slot.
export function endlessWarden(mine, nth) {
	const wardens = mine?.wardens || [];
	if (!wardens.length) return String(mine?.boss || '');
	const every = Number(mine?.unmade_every ?? 0);
	if (mine?.unmade && every > 0 && nth % every === 0) return String(mine.unmade);
	const skipped = every > 0 ? Math.floor((nth - 1) / every) : 0;
	return String(wardens[(nth - 1 - skipped) % wardens.length]);
}

// Who guards a landing at a depth as written: a mine's Wardens in order, its final boss at the
// bottom, and in an endless mine the rotation above.
export function wardenFor(mine, depth) {
	const wardens = mine?.wardens || [];
	if (!mine?.endless && mine?.boss && depth === mineBottom(mine)) return String(mine.boss);
	if (!wardens.length) return String(mine?.boss || '');
	// The Rift's smaller Wardens, at the landing halfway between two of its bosses (sim/descent.gd stands_between).
	if (standsBetween(mine, depth)) return String(mine.remembered_wardens[Math.floor(depth / wardenEvery(mine)) % mine.remembered_wardens.length]);
	if (mine.endless) return endlessWarden(mine, Math.max(1, Math.floor(depth / wardenEvery(mine))));
	const listed = mine.warden_depths || [];
	let index = listed.indexOf(depth);
	if (index < 0) index = wardens.length - 1;
	return String(wardens[Math.min(index, wardens.length - 1)]);
}

const wardenEvery = (mine) => Math.max(1, Number(mine?.warden_every ?? C.constant('endless_warden_every', 8)));

export function standsBetween(mine, depth) {
	const every = wardenEvery(mine);
	return Boolean(mine?.endless) && (mine.remembered_wardens || []).length > 0 && every % 2 === 0 && depth > 0 && depth % every === every / 2;
}

export function isWarden(depth, mine = null) {
	if (depth <= 0) return false;
	if (mine?.endless) return depth % wardenEvery(mine) === 0 || standsBetween(mine, depth);
	if ((mine?.warden_depths || []).includes(depth)) return true;
	return depth === mineBottom(mine);
}
