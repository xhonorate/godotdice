# Dice: patterns, etchings and materials

Decided September 29, 2026. This replaces the hard-coded variant dice (`EVEN_D6`,
`SPLIT_D12`, `WILD_D6`, …) and the engraving system with three orthogonal axes that
apply to any die of any size.

**This reverses a previous decision.** `README.md` and `docs/REIMAGINING.md:255` say
"Dice are never bought or swapped in the mine, only worked. [Decided September 22,
2026]". Dice are now sold at merchants and swapped, size for size. Both lines must be
rewritten; this document is the authority.

## 1. A die is four things

```
{ id, shape, pattern, faces: [{value, kind}], material, top? }
```

| Axis         | What it changes                       | Count on one die         |
| ------------ | ------------------------------------- | ------------------------ |
| **Shape**    | how many faces (d2 … d100)            | always exactly one       |
| **Pattern**  | which numbers sit on those faces      | at most one              |
| **Etching**  | one face's special behaviour          | any number, one per face |
| **Material** | the whole die, every face, every roll | at most one              |

A die's pattern is baked into its face list when it is made; it is recorded as `pattern`
for display and pricing, but nothing reads it at roll time. Etchings are the face `kind`.
Material is a die-level string. color comes from material only (§7).

**Engravings are deleted.** `always_held` becomes the **Sticky** etching, `twin` becomes
the **Twin** etching, `steady` becomes the **Iron** material, and `keen` is dropped — a
pattern does the same job better. The `engravings` content section,
`DeepDice.ENGRAVINGS` and every `roll.engraving` read go away.

## 2. Patterns

Patterns only move numbers. They never add an etching or a material. Legality is by
shape; a pattern is never offered for a die that cannot take it.

| Pattern       | Rule                                                                 | Legal on               | Rarity   |
| ------------- | -------------------------------------------------------------------- | ---------------------- | -------- |
| **Even**      | for `i` in 1…n/2: the value `2i`, twice                              | d4+ (even-sided)       | UNCOMMON |
| **Odd**       | for `i` in 1…n/2: the value `2i-1`, twice                            | d4+ (even-sided)       | UNCOMMON |
| **Split**     | drop the `2t` middlemost values, add `t` more copies of 1 and of `n` | d6+                    | UNCOMMON |
| **Gambler's** | every face showing 6 or 8 becomes 7                                  | d6–d12 only            | UNCOMMON |
| **Paired**    | pick `n/2` distinct values from 1…n at random; each appears twice    | d6+                    | UNCOMMON |
| **Stretched** | face `i` shows `2i`, so the die tops out at `2n`                     | d4+ (a d100 reads 200) | RARE     |
| **Shallow**   | face `i` shows `ceil(i/2)`; `top` stays `n`                          | d6+                    | UNCOMMON |

**Split's `t`:** 1 for d6–d16, 2 for d20–d30, 3 for d40+. The face count is unchanged,
because `2t` values leave and `2t` copies arrive.

- d6, t=1 → `1,1,2,5,6,6`
- d12, t=1 → `1,1,2,3,4,5,8,9,10,11,12,12` (identical to today's `SPLIT_D12`)
- d20, t=2 → three 1s, three 20s, and 9–12 gone
- d40, t=3 → four 1s, four 40s, and 18–23 gone

**Gambler's** only touches literal 6s and 8s, which is why it stops at d12: on a d20 it
would change two faces out of twenty and mean nothing.

**Shallow** is the Phial generalised: a d6 becomes `1,1,2,2,3,3` and keeps `top: 6`, so
none of its faces is a crown; every face it can show reads as a low die because it is
still a d6 (§4). Rue's Phial becomes a Shallow d6, which
raises its average from 1.67 to 2.0 — a deliberate simplification, tunable by authoring
her die's faces directly if the 0.33 matters.

**Considered and not included:** Crowned (lowest face becomes a second copy of the top).

## 3. Etchings

An etching marks one face. A die may carry several, on different faces. The face `kind`
stays the storage. **`gem` and `mirror` are removed.**

| Etching       | Effect                                                            | Rarity      |
| ------------- | ----------------------------------------------------------------- | ----------- |
| **Wild**      | counts as any value for patterns, and as the die's top for totals | RARE        |
| **Exploding** | rolls again and adds, up to 3 chains                              | RARE        |
| **Shiny**     | +1 Resonance for every gem it helps activate; stacks with itself  | RARE        |
| **Golden**    | +2 pyrite whenever it is rolled or rerolled                       | UNCOMMON    |
| **Tally**     | +1 to this face, permanently, every time it is landed on          | RARE        |
| **Sticky**    | the face carries into the next turn instead of being rerolled     | UNCOMMON    |
| **Twin**      | counts as two dice for every gem that counts dice: sets, dice showing a number or more (Renown), odd/even, low dice, crowns; one value for straights and distinct | RARE        |
| **Doubled**   | the face's value counts double in every calculation               | RARE        |
| **Locked**    | once shown, the die cannot be rerolled for the rest of the fight  | detrimental |
| **Blank**     | no value, no pattern, nothing                                     | detrimental |

**Sticky, precisely:** a Sticky face that is showing at the end of a turn is _not_
rerolled by the new turn's opening roll — the die keeps that face while the other four
are thrown fresh. The player may still spend a reroll on it deliberately. Because it was
never rerolled it also satisfies `held` triggers for free, which is what the old
`always_held` engraving did.

**Tally has no cap**, and neither does any face (October 8, 2026). It raises the stored face value, so it
also raises the die's `top` (§4), which feeds totals and crowns. It does not move the
low/high line: a Tally d6 sitting at 14 still reads its 1–3 as low and its 4–6 as high,
since low and high are judged against the die's size (§4). It ticks up as the face is
landed on, with its own little animation.

**Doubled** doubles the face's _effective_ value, so a Doubled 6 on a d6 reads as 12,
tops the die at 12, and pairs with other 12s rather than with other 6s. Good for totals,
`at_least` and crowns; bad for sets and straights.

_Name alternatives for Tally, if it reads wrong: Waxing, Notch, Hunger._

## 4. Value and `top`

**Stored mutations** change the face itself and last the run: Tally, Blood's kills, a
carver raising a face, an enemy grinding a face down.

**Roll-time modifiers** are computed each throw and never written back: Doubled's ×2,
Iron's and Cloud's second throw, Exploding's chain, Blank's zero.

`top` is the highest **effective** value any face of the die can show — printed value
plus stored mutations, then Doubled, with no ceiling. A pattern may override it
(Shallow keeps the shape's own `n`, which is the whole point of the Phial) as a floor: a face
worked past it is the top from then on (December 9, 2026). Crowns and `max_total` read `top`.

**A crown is a die on the highest face it has now** (`DeepDice.crowned`, December 9, 2026): the
face it landed on equals `top`. A wild always is, a blank never. An exploding face is judged by
the face itself (`base`), not what it threw again; a number a gem pushed past `top` is no crown;
a die grown, shrunk or worked mid-turn is read against its new `top` (`DeepDice.refaced`,
`DeepBattle._retop`, and a Sticky face carried into the next turn).

**Low and high dice read the die's size, not `top`** (November 5, 2026). The line is the
standard die's average, `(faces + 1) / 2`: a die is low when `value * 2 <= faces` (1–3 on a
d6, 1–2 on a d4, only the 1 on a d3) and high above it, and `high_pct` is
`value * 100 / faces` (a 6 on a d6 is 100; a raised or exploded die can pass 100). Filing,
carving or raising faces never moves the line: a d6 ground down to 1–3 still counts its 3
as low and would count a 4 as high, and a Tally d6 sitting at 14 does not make its 4–6
faces low. A wild keeps its special reading (low, a crown, `high_pct` 100).

## 5. The material strength bonus

A material's colored bonus is **not** carat. It is a separate multiplier on the gem's
magnitude, applied on top of carat and clarity, and **it stacks multiplicatively**:

```
boost = 1.5 ^ (matching dice among the dice that fired this gem)
```

One Ruby on a red gem is ×1.5, two ×2.25, three ×3.38, four ×5.06, five ×7.59. The top of
that curve is enormous on purpose — five matching materials on one color is a whole run
spent building it, and it should read like one. Watch it in play before touching it (§15).

The boost multiplies `eff.magnitude` inside `DeepStone.evaluate` _after_ the trigger has
named its dice, and it feeds `DeepRules.carat_procs` too, so whole-number effects
(rerolls, stuns, phantom dice) get more goes rather than a fraction of one. It is
reported on the evaluation as `die_boost`, so the battle log and the forecast can show
it.

## 6. Materials

Rare by design: a material is the biggest single thing that can happen to a die.

| Material                                                     | Effect                                                                                                                           | Rarity    |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------- | --------- |
| **Ruby / Sapphire / Emerald / Amethyst / Citrine / Diamond** | +50% strength to gems of RED / BLUE / GREEN / VIOLET / GOLD / WHITE it helps activate                                            | UNCOMMON  |
| **Opal**                                                     | +50% strength to _any_ gem it helps activate                                                                                     | LEGENDARY |
| **Glass**                                                    | +50% to any gem it helps activate; **10% per roll to shatter and be destroyed**                                                  | RARE      |
| **Crystal**                                                  | +1 Resonance on every roll and every reroll, no limit                                                                            | RARE      |
| **Iron**                                                     | thrown twice, keeps the lower face (a tie keeps the first)                                                                       | UNCOMMON  |
| **Cloud**                                                    | thrown twice, keeps the higher face (a tie keeps the first)                                                                      | UNCOMMON  |
| **Copper**                                                   | +2 pyrite on every roll and every reroll                                                                                         | UNCOMMON  |
| **Granite**                                                  | immune to every enemy die effect: etch, lock, destroy, grind, downgrade                                                          | COMMON    |
| **Blood**                                                    | −2 HP whenever it is **rerolled** (never on the opening roll); the showing face gains +1 permanently whenever an enemy unit dies | RARE      |

Notes:

- **Citrine** covers the GOLD color, which the first draft missed. The game has six
  colors plus OPAL: RED, BLUE, GREEN, VIOLET, GOLD, WHITE.
- **Copper** is the money material (it was Fool's Gold until December 3, 2026: same effect, a new
  name and look, kept apart from Citrine's gold; a save's Fool's Gold dice read as Copper).
- **Iron** keeps the lower of two throws and **Cloud** the higher (swapped December 3, 2026:
  heavy iron sinks, light cloud floats). The Iron Bowl daily is now a hazard and Overcast a blessing.
- **Glass** rolls its 10% on the opening roll as well as on rerolls, so a Glass die is
  expected to survive about three turns. That is the price of a colorless +50%.
- **Granite** is the answer to the enemy abilities in §11; it is common on purpose.
- **Blood** damage never takes a player below 1 HP, matching `hp_cost`.
- "Ghost" is deliberately not used as a name: `phantom_high` already owns that word.
- Materials are the only thing that colors a die (§7).

## 7. color

- Material sets the die's body and edge color.
- No material → the die keeps its **shape** palette (d4 amber, d6 bone, d8 teal, …).
- Patterns and etchings never change the body color. An etched face is marked on the
  face itself, as today.

`DIE_PALETTE` in `view/dice/dice_icons.gd` stops being keyed by variant key: the shape
keys stay, every variant key goes, and a material table is added.

### How each material looks on the solid (December 3, 2026)

Every die is drawn in the Poster style: the rounded d6, the flat rest, flat tones with no lamp,
the ink edge and the hard shadow. A die made of a material is the same flat die with its material
drawn on in flat, hard-edged shapes (`MATERIAL_SHADER` and `MATERIALS` in
`view/dice/dice_style.gd`, one shader for all of them). The owner picked every look over six
review rounds on the page JaLX4Dq7RBw1mGTUvGmWAV (its db `mat1`..`mat6`); the November looks
(`gem_cut.gd`, lit and see-through) are gone.

| Material | Look |
| --- | --- |
| Ruby, Sapphire, Emerald, Amethyst, Citrine | A gem cut flat: a calm table under the numeral and a ring of facets, each one flat tone by how it faces the light, so they flip as the die turns; the gem cards' white sparkle on the crown. Citrine is a deep gold so its numerals are white like the other gems'. |
| Diamond | Pale ice cut into triangles radiating from the middle, toned by the light, round a small calm table; white numerals ringed in ink. |
| Opal | Soft spectral color over the whole die, each zone darker at its rim and pale at its core, shifting as it turns, under a polished cabochon's curved glare and a sparkle; white numerals ringed in ink. |
| Glass | Pale aqua with a lighter inset rim for its thickness and two white glare bars across the corner toward the light. |
| Crystal | Pale lilac with glass's rim and a flat spectrum band through it that slides as it turns. |
| Iron | A steel plate: hard comic-metal bands, an inset groove and a rivet in each corner. |
| Copper | Warm copper with metal bands and green verdigris creeping in from the edges. |
| Cloud | Round puffs melted into one billowing surface through the whole die, in three flat tones (white, pale blue, deeper blue), no outlines. |
| Granite | Charcoal with flecks of black, cream and feldspar pink, fewer behind the numeral. |
| Blood | Oxblood with darker pools and a hard white wet glint; it swells as a kill feeds it. |
| none | Flat, in the shape's palette (the Poster dice, below). |

Blood also bleeds (`view/dice/blood_fx.gd`). Thrown again (it costs its owner 2 HP), a ribbon
of blood arcs from the die into the owner's health ring and splashes there. When it feeds on
a kill (its face climbs), a thread of blood runs from where the creature fell into the die,
which flares and pulses. Both are drawn in 2D on a layer the die makes for the effect and frees
after, and they run on the fight's clock, so hurrying a turn hurries them. Only the reader's
own dice on screen play them: a teammate's reroll draws nothing over the reader's dock.

Numerals are cut larger than their faces alone would give them, one height for every numeral on a
die (`Style.NUMERAL_SCALE`, below).

### The Poster dice (November 27, 2026)

The owner's pick from the Poster redesign is the flat "B+C" dice with the crease between kinds. The studies are in
`build/look_study_nov26/` (DICE.md, DICE2.md, DICE3.md).

A plain die and a creature's action die are drawn flat by `view/dice/dice_style.gd`. A die made of a material keeps
its look above.

- **Flat tones** (`FACES_SHADER`, unshaded): a face is exactly its own color where it looks at the reader, toward
  paper as it turns to the upper left, toward its own shade (its color squared × 0.82) as it turns away. There is
  no lamp, no highlight and no gradient across a flat face.
  - The palette is worn as true color (`DIE_PALETTE`; the d6 is the mockup's paper `f2ead8`, the d8 its teal
    `7fd6cf`), so the solid and its flat picture (`DiceIcons.Face`) are one color.
  - A flat die's faces are one color, with no shade a face.
- **A face per pixel.** Each pixel takes the face whose plane it lies nearest. Since December 9, 2026 every die is
  found this way, the d100's hundred faces included (`MAX_FACES` 100; each face is two vec4 uniforms in the faces
  shader and five in the materials', so a hundred stay inside the smallest uniform block a renderer allows, and no
  array is held per pixel); the coin from its two faces alone (`Style.shader_planes`), so its rim splits between
  them like any rounded edge. Every material is drawn face by face on every shape.
  - On a rounded edge the split runs down the middle of the bevel, antialiased over a pixel. At a corner the
    splits meet in a Y.
  - A face turned away hands its sliver of a rounded edge to the face it borders, so nothing fringes the outline.
- **The crease.** Where faces of two kinds meet, each side darkens into its own shade over about 0.05 of a plane
  unit. A kind is a creature face's move kind or a plain face's etching (`Style.groups_of`). Two faces of one kind
  meet with no crease.
- **Rounded solids** (`Style.solid_mesh`, `DiceGeometry.rounded`, 8 bands an edge). The face planes do not move,
  so numerals and rolls are unchanged. The d6 is rounded at 0.17. Since December 7, 2026 every solid whose faces
  touch one sphere is rounded too (`Style.ROUND_SHARE`, a share of the solid's middle-to-face distance): the d4
  and d8 as far as the d6 (0.294), the d10, d12 and d16 0.15, the d20 0.12, so their faces keep room for larger
  numerals. Material and creature dice ride along.
  - December 9, 2026, the rest of the ladder: the d3 as far as the d6 (0.294 of its sides' distance; its tips stand
    farther out, so it is rounded by moving each plane in and growing the solid back out, `DiceGeometry.inset`, and
    framed by its farthest corner), the d24 to the d100 as the d20 (0.12, four bands an edge, `Style.round_bands`),
    and the coin turned on a lathe, its rim rounded into its two faces at 0.08 (`Style.COIN_ROUND`), as wide as before.
- **Numerals**: Barlow Bold, ink `0a0d18` on a light face.
  - Every face is written. Each numeral, and each mark on an action die, is as strong as its face looks at the
    reader (`DiceView.numeral_strength`): full on the rolled face (facing 0.98), fading smoothly to nothing at
    facing 0.25, where it would be a squashed sliver along the outline, on a gentle curve (power 0.6). At rest a
    d20's neighbours stand at about 80%, a d12's 55%, a d8's 45%; the d4's other faces point away and the d6's
    lip is past the edge, so those two look as approved. Nothing pops in or out as a die turns.
  - Cut larger than the face alone gives (`Style.NUMERAL_SCALE`): ×1.2 d3 and d4, ×1.32 d8, ×1.3 d10 and d12, ×1.6
    d16, ×1.82 d20, ×1.7 d24, ×1.75 d30, ×1.8 d40 and up (the phone: ×2.05 d16, ×1.95 d20, ×1.85 d24, ×2.15 d30, its
    d16's and d30's two digits narrowed to 78% and 80% across, `NUMERAL_NARROW_PHONE`, to stay clear of their
    neighbours at that size).
  - One height a die (`Style.numeral_size`): a numeral is fitted for as many digits as the die's face count
    has, at most two (`numeral_digits`), so a d20's 9 is cut as tall as its 19 and a d100's 7 as tall as its 99;
    its 100 is narrowed across to stand in two digits' room (`numeral_squeeze`, `numeral_place`), and so is a flat
    face's (`DiceIcons.Face.narrowed`). A face worked past the die's own digits (a Tally d6 at 12) runs smaller
    to fit.
  - It sits where its face touches the sphere inside the solid (`Style.face_middle`): the middle of the face seen
    square on. Only the d10's and d16's kites differ from their corners' average.
  - At these sizes the d12's and d20's rolled numerals clear the text floor on the desk and the phone (the d20 on
    the phone by a hair), and since December 9, 2026 the d16's, d24's and d30's too, and the d40's on the desk. The
    white readout over the die is only for a die whose rolled numeral still falls under the floor where it is drawn
    (the d40 on the phone, the d50 and up), not for every d24 and up as it was.
  - Marks are drawn after their shadows (`render_priority`).
  - The owner's picks over five rounds on the review page 3VWHQYqUjp239WDuuHzw6B (db `shapes1`..`shapes5`): A
    (rounded, today's colors), 2A (every face written), 3A (the gentle fade), 4B (larger numerals, flatter d10 to
    d20), 5A (one height a die). Renders and the in-memory mock patch: `build/dice_shapes_dec7/`.
- **The rest**: a flat die is seen nearly square on, tipped about the horizontal only (`FLAT_TILT`, -0.2 for a d6,
  so a lip of the face below shows; `FLAT_TILT_ROUND`, -0.12 for the rest). A die of a material keeps `TILT` /
  `OCTA_TILT`: square on, the close lamp's highlight lands on a polished face's numeral. Use
  `DiceView.tilt_for(shape, material)`.
- **Framing**: the camera is sized from each shape's rest silhouette (`rest_extent`) so a die at rest fills `fill`
  (0.68) of its cell. The old 2.55 camera filled about 0.52. A holder may set `fill` before the die is built.
  - Rounding pulls a solid's corners in, so a rounded die other than the d6 is framed closer by
    `Style.rest_fill` to stand as large as its sharp solid did; the nearly round d10 and up 3% larger.
  - A view that can be thrown or turned (`live` or `interactive`) is drawn ROOM (1.5) times its cell, centred, the
    camera widened to match: the die is the same size and its hop never runs off its picture.
  - A still picture (a thumbnail's photograph) has no room.
- **Edge and shadow.**
  - `_shell` wears an even ink edge (`EDGE_SHADER`), 2% of the cell and at least a pixel. It was the solid scaled
    1.055, thicker at the corners.
  - `_drop` is the hard shadow: the solid again in ink `04060c`, 0.075 view units right and down. It goes to
    (0.13, 0.17) while the die is held (`selected`), eased.
- **Props**: `Style.prop(die)` builds the same flat die as a room prop (numerals on every face, an edge, no shadow)
  for a holder that shows a die in a 3D room.

Cost (desk, five dice and a creature die rolling every 0.8 s, RTX 5080): 0.029 to 0.031 ms GPU and 0.078 to 0.086 ms
CPU a die viewport, against the shipped 0.032 to 0.036 and 0.093 to 0.101. The unshaded faces and the lost studio
reflection pay for the room's larger view and the extra shadow pass.

`tests/test_dice_looks.gd` checks the rests, the framing and the throw's room, the palette, the rounded solids
(inside their planes, touching every one, light, and each thrown die clear of its picture), the numerals' one
height, scale and place, the fade by angle, the kinds the crease runs between, the per-pixel faces (and the
fallback), the edge's width, and which dice are flat.

## 8. Which die gets used

For anything that cares _which_ die activated a gem — Shiny, every colored material,
Glass, Opal — the hand must prefer the die that matters. One shared comparator, used
everywhere a trigger names dice (`groups`, `ids_by_value`, `DeepHand.read`,
`DeepHand.matching`, and `DeepPatterns.evaluate`'s set and straight paths):

1. a material matching **this gem's** color (Opal and Glass match every color)
2. a beneficial etching on the showing face (Shiny, Golden, Tally, Doubled)
3. any material at all
4. everything else

Ties keep the bench order, so the sort is stable and a hand reads the same way twice.

This needs the gem's colors inside the trigger context. `DeepPatterns.evaluate` has no
idea what stone is asking; `DeepStone.evaluate` does. Pass `colors` down through the same
context dictionary that already carries `resonance` and `pyrite`.

## 9. Destruction and replacement

**A destroyed die** — Glass shattering, or an enemy breaking one — is gone for the rest
of the turn. **At the start of the next turn it returns as that character's starting die
for that slot**, plain: base numbers, no etchings, no material. A player never rolls
fewer than five dice for longer than one turn.

**A destroyed gem** follows the same shape: it is replaced by the initial gem that hero
had in that socket, **one turn later**. The socket is empty for that turn.

## 10. Where dice come from

### Merchants

Every merchant offers **one die per player, privately**. The whole stall is now
per-player — stones included — so two players at the same merchant see different stock.
`state.chamber.stock` becomes a map keyed by unit id.

A merchant die's **size is drawn from the sizes that player currently has equipped**, so
Vesper is only ever offered a d4 or a d20 until she works one.

A merchant die always carries **one or two** of the three axes — never none, never all
three:

- 60% one axis, 40% two.
- Axis weights: pattern 45, etching 35, material 20.

**Price** is the shape's base price times a multiplier per variation, rounded:

| Variation                           | Multiplier                    |
| ----------------------------------- | ----------------------------- |
| Pattern                             | ×1.25 (Stretched ×1.4)        |
| Beneficial etching                  | ×1.5                          |
| Detrimental etching (blank, locked) | ×0.6                          |
| Material                            | ×2.0 (Glass ×1.75, Opal ×3.0) |

Examples: Ruby d20 = 22 × 2.0 = **44**. Split d6 = 10 × 1.25 = **13**. Shiny Even d8 =
12 × 1.25 × 1.5 = **23**. Blank Paired d10 = 14 × 1.25 × 0.6 = **11**.

**Buying swaps.** A bought die replaces one of the player's own dice **of the same number
of faces**. The die it replaces is discarded for the rest of the run.

### Rooms

No new chamber kinds beyond one. The map is already thin at weight 5.

| Room                        | Cards                                                                                                                                                                                  |
| --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Smithy** (existing)       | hammer a die bigger / file it smaller, **plus** **stamp**: the anvil is set for one pattern a night, and it is cut across every face of the die you choose                             |
| **Carver** (existing)       | raise a face / lower a face, **plus** **etch**: the needles are set for one etching a night — choose a die and a face; it bites 60%, cracks the die's best face 10%, or nothing        |
| **The Vat** (new, weight 4) | **dip** a die in what is in the vat tonight, **dip it blind** for a material rolled after you choose, or **melt it down** — standard numbers, every etching cleared, the material kept |

A card holds at most four choices, which is why melting lives in the Vat rather than the
smithy: it is the room where a die is remade, and the heat leaving the material alone is
the rule that makes it worth doing.

"Random, rolled after you choose" is the gamble in all three rooms: the player commits,
then the RNG speaks.

## 11. Enemy abilities

Rare, and mostly elites and wardens. Everything here is **run-scoped** — dice reset to
the character's own five at the start of the next run — and everything here is blocked by
**Granite**.

| Ability         | Detail                                                             | Who              |
| --------------- | ------------------------------------------------------------------ | ---------------- |
| `mar_die`       | put a **blank** or **locked** etching on `amount` random faces     | elite            |
| `grind_die`     | −1 to `amount` face values, permanently, floor 1                   | elite            |
| `lock_die`      | one die cannot be rerolled for the rest of this fight              | elite            |
| `break_die`     | destroy a die; it returns next turn per §9, and never the last one | elite and warden |
| `downgrade_die` | one size smaller, never below **d4**                               | warden           |
| `break_gem`     | destroy a gem; it returns next turn per §9, and never the last one | warden           |

They are ordinary effect kinds, written in a creature's moves like any other, and they
are all debuffs, so a Ward stops them exactly as it stops poison.

## 12. Persistence

Unchanged and deliberate: **every variation lasts the run only.** `DeepProfile.loadout`
rebuilds each character's five dice from their content defaults, so a bought Ruby d8 does
not come home. The key check at `sim/profile.gd:257` must change from comparing `key` to
comparing `shape`, because variant keys no longer exist.

## 13. Content changes

- **Delete** the `engravings` section.
- **Delete** every variant die entry: `PAIRED_D6`, `ODD_D6`, `EVEN_D6`, `SEVENS_D8`,
  `SPLIT_D12`, `WILD_D6`, `EXPLODING_D6`, `LOCKED_D8`, `MIRROR_D6`, `HOLLOW_D10`,
  `GEM_D8`, `PHIAL`, `GAMBLERS_D6`. Keep `D2`…`D100` as the base shapes.
- **Add** `patterns`, `etchings` and `materials` sections, each entry carrying `name`,
  `key`, `rarity`, `text`, and for patterns its legal size range.
- **Characters' `dice` become objects**, not keys:
  - Florin: five × `{"shape": "D6", "pattern": "gamblers"}`
  - Rue: `{"shape": "D6", "pattern": "shallow", "top": 6}` in place of `PHIAL`
  - everyone else: `{"shape": "D6"}` and friends
- A mine's `dice` pool becomes a **size** pool plus variation weights.

## 14. Code map

| File                                           | Work                                                                                                                                                                                                     |
| ---------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sim/dice.gd`                                  | new face kinds; delete `gem`, `mirror`, `_resolve_mirrors`, `resolve_mirrors`, `ENGRAVINGS`; material effects in `roll_one`; Sticky carry-over in `roll_hand`; `top` from effective values               |
| `sim/patterns.gd`                              | pattern-generation functions; delete the `gem_face` short-circuit; die preference in the set and straight paths; colors in the context                                                                   |
| `sim/hand.gd`                                  | delete `gem_face`; `twin` reads the etching, not the engraving; preference-ordered `ids_by_value` and `groups`                                                                                           |
| `sim/stone.gd`                                 | `die_boost` from the dice that fired, applied to magnitude and procs                                                                                                                                     |
| `sim/battle.gd`                                | `_pay_dues` after every throw; `break_die` / `break_gem` and `_regrow` at the turn's start; `_blood_feeds` where a creature dies; `_spoil` for the elite abilities; the `resolve_mirrors` calls are gone |
| `sim/forge.gd`                                 | `roll_die` builds shape + 1–2 variations instead of picking a content key; pricing                                                                                                                       |
| `sim/descent.gd`                               | per-player stalls; the die offer; the Vat chamber and its weight                                                                                                                                         |
| `sim/oddities.gd`                              | pattern, reset, etch and material actions; `resize` keeps material and carries the die's own faces (highest dropped filing down, the new size's top faces added hammering up)                           |
| `sim/content.gd`                               | validate the three new sections; drop engraving validation                                                                                                                                               |
| `sim/profile.gd`                               | loadout matches on `shape`                                                                                                                                                                               |
| `view/dice/dice_icons.gd`                      | palette by shape + material; marks for the new etchings                                                                                                                                                  |
| `view/gems/gem_mesh.gd` and the 3D die view    | material body color and finish                                                                                                                                                                           |
| `tools/data-browser/js/sim/*.js`               | the JS mirror of `hand`, `patterns`, `forge` and `rules` needs every one of these changes                                                                                                                |
| `README.md`, `docs/REIMAGINING.md`, `Buffs.md` | rewrite the "never bought or swapped" line and the engraving table                                                                                                                                       |

## 15. What the screen is told

Every payout is reported so the view can play it where it happened, and nothing is left
for the interface to work out for itself:

- `turn_begin` carries each hand's `dues` (`resonance`, `pyrite`, `hp`, `climbed`,
  `shattered`) and whatever `regrown` came back with it.
- `reroll` carries the same `dues` for the dice actually thrown.
- `gem_fire` carries `die_boost` and the `materials` that earned it.

The battle screen plays them on their own beats — Crystal rings the Resonance count,
Copper and a Golden face send coins arcing into the purse, Blood takes its price off
the health bar, a Tally face climbs with a mark, and Glass breaks — and the 3D die wears
its material (§7).

## 16. Numbers to tune first

1. Glass's 10% per roll — expected life about three turns.
2. The +50% strength step, and whether multiplicative stacking wants a ceiling — five
   matching dice on one gem is ×7.59.
3. Crystal's +1 per roll: up to 3 Resonance a turn from one die, about a gem's worth.
4. Material weight in the merchant axis roll (20 of 100) and the ×2.0 price.
5. Copper at +2 pyrite, against 10.5 pyrite per depth per player for the lift.
