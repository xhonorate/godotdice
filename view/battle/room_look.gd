extends RefCounted
## The poster look (November 27, 2026: "re-lit, banded, dotted, inked", lighting B) for what the
## rooms build themselves on top of the fight chamber's rock: the tunnels and their mouths, the
## landing's lift hall, the merchant's stall, the well, the hoard, the altar, the vein, the card
## rooms' furniture, the rockfall. The chamber's own rock, floor, key lamp and rims are the core's
## (chamber.gd, biomes.gd, Lowpoly.cel); this file holds the few rules every room builder shares,
## so a stall in the Furnace and a cage in the Seeps are drawn by the same hand as the room round
## them:
##   - wood and iron are the room's navy (the shadow color), timber a shade lighter than iron, so
##     posts, beams, cages and counters read as ink shapes against the lit floor and walls, never
##     as brown blocks in a gold room;
##   - a prop's own lamp lights the rock in the room's lamp color (biomes.gd `lamp`, `lamp_map`),
##     or, where a mine names none, in its lit color taken toward white;
##   - a glowing prop keeps its glow, mapped through the mine's `glow_map`;
##   - every solid is a cel material (flat bands, no specular), built once per part per room.

const Lowpoly = preload("res://view/battle/lowpoly.gd")

## Navy timber (biomes.gd's Quarry `timber`), the reference all wood is taken to.
const TIMBER := Color("0f1429")
## Iron, darker and colder than timber.
const IRON := Color(0.075, 0.09, 0.16)
## Cloth, near-black navy.
const CLOTH := Color(0.04, 0.05, 0.10)
## The merchant's counter: a slate navy light enough for the room's light to lift it (at timber's
## navy the counter's front stays black under any light: the round-11 study, ROOMS11.md).
const SLATE := Color(0.30, 0.25, 0.42)
## The brown every builder used to build its timber in: its luminance is the "1.0" a piece's
## own shade is measured against.
const BROWN := Color("6a4428")

static func biome_of(node: Node) -> Dictionary:
	## The biome of the room a node stands in: the nearest ancestor holding one (the chamber).
	var at: Node = node
	while at != null:
		var value: Variant = at.get("biome") if "biome" in at else null
		if value is Dictionary and not (value as Dictionary).is_empty():
			return value
		at = at.get_parent()
	return {}

static func mapped(color: Color, map: Dictionary) -> Color:
	## The color a poster map sends this one to (keys are hex, as biomes.gd writes them).
	var hex: String = color.to_html(false)
	return Color(str(map[hex])) if map.has(hex) else color

static func shade_of(built: Color, reference: Color = BROWN) -> float:
	## How light a piece was built against the reference shade, kept within a narrow range, so a
	## beam and a post still differ a little once both are navy.
	return clampf(built.get_luminance() / maxf(reference.get_luminance(), 0.001), 0.75, 1.45)

static func wood(biome: Dictionary, built: Color) -> Color:
	## Timber in the room's own timber color (the Quarry's navy, every other mine the same navy),
	## as light or dark as it was built against the old brown.
	var base: Color = biome.get("timber", TIMBER)
	var k: float = shade_of(built)
	return Color(base.r * k, base.g * k, base.b * k)

static func iron(built: Color) -> Color:
	var k: float = shade_of(built, Color("4a4c52"))
	return Color(IRON.r * k, IRON.g * k, IRON.b * k)

static func lamp(biome: Dictionary, color: Color) -> Color:
	## The color a prop's lamp lights the rock in. The prop itself keeps its own glow.
	if biome.is_empty():
		return color
	if biome.has("lamp"):
		return biome.lamp
	var map: Dictionary = biome.get("lamp_map", {})
	if map.has(color.to_html(false)):
		return mapped(color, map)
	return Color(biome.get("lit", color)).lerp(Color.WHITE, 0.35)

static func lamp_energy(biome: Dictionary) -> float:
	return float(biome.get("lamp_energy", 1.0))

static func glow(biome: Dictionary, color: Color) -> Color:
	return mapped(color, biome.get("glow_map", {}))

static func cel(biome: Dictionary, part: String = "rock", tint: Color = Color.WHITE) -> ShaderMaterial:
	return Lowpoly.cel(biome, part, tint)

static func cel_flat(biome: Dictionary, color: Color, part: String = "rock") -> ShaderMaterial:
	## A cel material for a mesh without vertex colors of its own (a BoxMesh, a CylinderMesh):
	## its color is the tint.
	return Lowpoly.cel(biome, part, color)
