// The content pack, read the way sim/content.gd reads it.

export const COLOR_KEYS = ['RED', 'BLUE', 'GREEN', 'VIOLET', 'GOLD', 'WHITE'];
export const SKILL_COLORS = ['RED', 'BLUE', 'GREEN', 'VIOLET', 'GOLD', 'WHITE', 'OPAL'];
export const OPAL = 'OPAL';
// A Rainbow socket shows every color (an older pack wrote it as ANY); "GREEN/VIOLET" is a
// two-tone socket showing either; '' is a rider's no-socket (sim/content.gd).
export const SOCKET_RAINBOW = 'RAINBOW';
export const SOCKET_ANY = SOCKET_RAINBOW;
export const SOCKET_NONE = '';
export const isRainbow = (socket) => socket === SOCKET_RAINBOW || socket === 'ANY';
export function socketColors(socket) {
	if (isRainbow(socket)) return COLOR_KEYS.slice();
	const out = [];
	for (const part of String(socket || '').split('/')) { const key = part.trim(); if (COLOR_KEYS.includes(key) && !out.includes(key)) out.push(key); }
	return out;
}
export const RARITIES = ['COMMON', 'UNCOMMON', 'RARE', 'LEGENDARY', 'MYTHIC', 'TRANSCENDENT'];
export const INCLUSION_CLASSES = ['PINPOINT', 'LENS', 'FEATHER', 'FRACTURE', 'STAR'];
export const CHAMBER_KINDS = ['fight', 'elite', 'vein', 'oddity', 'merchant', 'smithy', 'carver', 'vat', 'well', 'altar', 'rest_stop', 'gemcutter'];
export const GIMMICKS = ['', 'steal_high_die', 'block_from_high', 'reflect_zero_resonance', 'cloud_socket', 'split_on_big_hit',
	'steal_gold', 'gift_rerolls', 'poison_immune', 'bury_socket', 'mirror_last_gem', 'roll_for_you', 'regrow'];
// What a creature is, as well as what it rolls for: the traits it carries into every fight
// (`traits`, trait to amount or true), which a phase may add to or take away. The old single
// `gimmick` is read as one of these.
export const TRAITS = [...GIMMICKS, 'steadfast', 'sturdy', 'backlash', 'flee', 'rising', 'escalate', 'aura', 'spikes',
	'regen_with_escorts', 'shielded_by_escorts', 'regrow_escorts', 'reroll_drain', 'reroll_scorch', 'punish_straight', 'drops_stone',
	'carat_cap', 'resonance_damp', 'color_strength', 'regenerating', 'waterlogged', 'hydra', 'countdown_reset', 'taunt',
	'acid_armour', 'reroll_all', 'numb_low', 'numb_high', 'numb_small', 'set_toll', 'jagged',
	'venomous', 'molten', 'wrathful', 'leeching'];
// The named traits (sim/content.gd, November 18, 2026): one set that the Rift rolls for what it
// remembers, the Champions hazard gives an elite, and a boss takes as it rises. Jagged joined on
// November 13, 2026; Venomous, Molten, Wrathful and Leeching on the 18th.
export const REMEMBERED_TRAITS = ['steadfast', 'sturdy', 'split_on_big_hit', 'jagged', 'venomous', 'molten', 'wrathful', 'leeching'];
// What each of those is called where a player reads it.
export const REMEMBERED_NAMES = { steadfast: 'Steadfast', sturdy: 'Sturdy', split_on_big_hit: 'Splits', jagged: 'Jagged',
	venomous: 'Venomous', molten: 'Molten', wrathful: 'Wrathful', leeching: 'Leeching' };
// What a rolled trait is worth: a Sturdy's share of its health a blow, the health a Jagged one
// costs, a Venomous or Molten one's share of a face's damage, a Wrathful one's Strength a blow.
export const REMEMBERED_VALUES = { steadfast: true, sturdy: 25, split_on_big_hit: true, jagged: 1,
	venomous: 25, molten: 25, wrathful: 1, leeching: true };
// The status a Venomous or a Molten creature's blows lay as well.
export const RIDERS = { venomous: 'poison', molten: 'burn' };

let pack = {};

export function setPack(loaded) { pack = loaded || {}; }
export function getPack() { return pack; }
export function section(name) { const found = pack[name]; return found && typeof found === 'object' && !Array.isArray(found) ? found : {}; }
export function entry(sectionName, key) { const found = section(sectionName)[key]; return found && typeof found === 'object' ? found : {}; }
export function keys(sectionName) { return Object.keys(section(sectionName)).sort(); }

export const skill = (k) => entry('skills', k);
export const inclusion = (k) => entry('inclusions', k);
export const die = (k) => entry('dice', k);
export const pattern = (k) => entry('patterns', String(k).toUpperCase());
export const etching = (k) => entry('etchings', String(k).toUpperCase());
export const material = (k) => entry('materials', String(k).toUpperCase());
export const character = (k) => entry('characters', k);

// --- Birthstones (sim/content.gd) ---------------------------------------------------------------
// Every delver has a first Birthstone (`birthstone`) and may have others bought with gold
// (`variants`, each with a `key` and a `price`). A stone is named by its delver and its key; the
// first one's key is ''.

export function birthstoneVariants(characterKey) {
	const listed = character(characterKey).variants;
	return Array.isArray(listed) ? listed : [];
}

// Every Birthstone this delver can wear, the first ('') first, then the variants in order.
export function birthstoneKeys(characterKey) {
	const out = [''];
	for (const variant of birthstoneVariants(characterKey)) if (variant && typeof variant === 'object' && String(variant.key || '')) out.push(String(variant.key));
	return out;
}

// The key as this delver knows it: '' for the first stone and for one that is not theirs.
export function birthstoneKey(characterKey, key) {
	return key && birthstoneKeys(characterKey).includes(String(key)) ? String(key) : '';
}

// The Birthstone itself: the delver's first, or the variant of theirs with this key.
export function birthstoneDef(characterKey, key = '') {
	if (key) for (const variant of birthstoneVariants(characterKey)) if (variant && typeof variant === 'object' && String(variant.key || '') === String(key)) return variant;
	const first = character(characterKey).birthstone;
	return first && typeof first === 'object' ? first : {};
}

// What a variant costs in gold; the first stone costs nothing.
export function birthstonePrice(characterKey, key) {
	return birthstoneKey(characterKey, key) ? Math.trunc(Number(birthstoneDef(characterKey, key).price ?? 0)) : 0;
}

// Whose variant this is, or ''.
export function birthstoneOwner(key) {
	if (!key) return '';
	for (const characterKey of Object.keys(section('characters'))) if (birthstoneKeys(characterKey).includes(String(key))) return characterKey;
	return '';
}

// Every character key, the starter first, then by unlock_order, then by name.
export function charactersInUnlockOrder() {
	return Object.keys(section('characters')).sort((a, b) => {
		const ca = character(a), cb = character(b);
		if (Boolean(ca.starter) !== Boolean(cb.starter)) return ca.starter ? -1 : 1;
		const oa = Math.trunc(Number(ca.unlock_order ?? 99)), ob = Math.trunc(Number(cb.unlock_order ?? 99));
		if (oa !== ob) return oa - ob;
		return a < b ? -1 : a > b ? 1 : 0;
	});
}

// Every Birthstone in the pack as [delver, key], in unlock order, each delver's first stone first.
export function allBirthstones() {
	const out = [];
	for (const characterKey of charactersInUnlockOrder()) for (const key of birthstoneKeys(characterKey)) out.push([characterKey, key]);
	return out;
}

export const creature = (k) => entry('creatures', k);
export const mine = (k) => entry('mines', k);
export const oddity = (k) => entry('oddities', k);
export const boon = (k) => entry('boons', k);
export const color = (k) => entry('colors', k);

export function constant(name, fallback) {
	const c = pack.constants;
	return c && Object.prototype.hasOwnProperty.call(c, name) ? c[name] : fallback;
}
export function cuts() { return Array.isArray(pack.cuts) ? pack.cuts : []; }
export function clarities() { return Array.isArray(pack.clarities) ? pack.clarities : []; }
export function clarityIndex(key) { return clarities().findIndex((c) => c.key === key); }
export function clearIndex() { const i = clarityIndex('CLEAR'); return i >= 0 ? i : Math.floor(clarities().length / 2); }
export function clarityEntry(index) { const list = clarities(); return list[Math.max(0, Math.min(list.length - 1, index))] || {}; }
export function cutEntry(index) { const list = cuts(); return list[Math.max(0, Math.min(list.length - 1, index))] || {}; }
export function rarityWeight(r) { return Number(entry('rarities', r).weight ?? 1); }
export function rarityScore(r) { return Number(entry('rarities', r).score ?? 0); }
export function colorHex(k) { return `#${color(k).hue || '9aa59a'}`; }
export function colorName(k) { return color(k).name || title(k); }

export function title(value) {
	return String(value ?? '').toLowerCase().split(/[_\s]+/).filter(Boolean).map((w) => w[0].toUpperCase() + w.slice(1)).join(' ');
}

// A trait by the name a player reads (sim/content.gd trait_name).
export function traitName(key) {
	return Object.prototype.hasOwnProperty.call(REMEMBERED_NAMES, key) ? REMEMBERED_NAMES[key] : title(key);
}
