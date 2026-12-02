# The kit (`DeepUi`, view/ui_kit.gd): the promise

(Kept in the repository as `docs/POSTER_KIT.md`. The pictures it names are in the builder's own `build/poster_impl/` folder, which is not part of the repository.)

Written by the kit lane, November 27, 2026. **The names and signatures in part 1 are fixed: they will not change.** Part 2 (what each piece looks like, its states, its phone form, a picture, the mockup class it stands for) is filled in as the pieces are built. Pictures: `build/poster_impl/lanes/kit/shots/`.

Rules for using it:

- Every function below is `static` on `DeepUi` unless it says otherwise. A tone may be passed as a **family name** (`"red"`, `"violet"`, `"gold"`, `"blue"`, `"green"`, `"slate"`, `"coral"`, `"teal"`, `"mint"`, `"white"`), a **gem color key** (`"RED"`, `"BLUE"`, ..., `"OPAL"`), or **any `Color`** (a delver's tint, a mine's tint, a room kind's color); `family()` turns any of them into the full set of tones. A parameter typed `Variant` takes all three; `null` means "no tone" (ink).
- Sizes are asked for as on the desk (canvas pixels at 1600x900); on the phone the kit reads them in points (`readable`, `pt`) and keeps the 11 pt text floor and the 28 pt finger floor itself. No piece needs an `if DeepUi.phone` from its caller to stay legal.
- Every pressable piece answers hover, press, keyboard / pad focus (the paper focus ring) and disabled, and plays the kit's sounds. Its hover never moves its hit area: a lift moves the drawn face, not the control.
- No screen should need a color literal for anything shared. If you reach for one, look in the tokens first; if it is missing, list it under "kit candidates" in your report.

## 1. The promise: names and signatures

### Tokens (constants)

Kept and unchanged: `INK`, `SLATE`, `SLATE_HI`, `LINE`, `LINE_HI`, `PAPER`, `ACCENT` (= gold), `ACCENT_HI` (= gold hi), `GOOD`, `BAD` (= danger), `INFO`, `VOID`, `HP`, `BLOCK`, `ORE`, `RESONANCE`, `OPAL_TONE`, `TRANSCENDENT_TONE`, `TIER_colorS`, `CHAMBER_colorS`, `EFFECT_KEYWORDS`, ...

Moved to the mockups' values (same meaning, see part 2 for every one): `MUTED` (secondary words) becomes `#aab4d0`, `DIM` (labels, quiet marks) becomes `#8a96b6`.

New:

| Name | Value | For |
| --- | --- | --- |
| `INK_DEEP` | `#05070e` | the deepest shadow under ink plates (`--ink-deep`) |
| `SLATE_LO` | `#0f1424` | a sunk well (`--slate-lo`) |
| `GOLD`, `GOLD_HI`, `GOLD_LO`, `GOLD_SHADOW` | `#e2b23a`, `#ffd76a`, `#c79a34`, `#8f6a1c` | gold (`--gold*`) |
| `GO`, `GO_HI`, `GO_LO`, `GO_SHADOW` | `#3fb56b`, `#6fe3b0`, `#33a05d`, `#1d6e40` | the green main action (`--go*`) |
| `DANGER` | `#ff7a6b` | harm, a warning, a foe's number (`--danger`) |
| `CORAL`, `CORAL_HI`, `CORAL_LO`, `CORAL_SHADOW`, `CORAL_TEXT` | `#ff7a6b`, `#ff9a8d`, `#f2665a`, `#b8453c`, `#ffb3a8` | creatures (`--coral-*`) |
| `HP_FILL` | `#6fe3b0` | health on a bar (`--go-hi`) |
| `HP_TRACK` | `#10231c` | an empty health track (`--hp-track`) |
| `HP_WELL` | `#3a1f26` | a creature's empty health track (`--hp-well`) |
| `POISON_VIOLET` | `#b58cff` | poison on a bar, a ring, a badge (`--poison`); `POISON` stays the old green for its callers |
| `BLOCK_HI` | `#a9caff` | block past full health (`--block-hi`) |
| `STUN`, `TRAIT`, `EMBER`, `RANK` | `#ffe27a`, `#c8a8ff`, `#ffb35a`, `#6fe3b0` | chip and socket marks |
| `RES_GREY`, `RES_LAV` | `#59658a`, `#e4cdff` | Resonance at nothing and by five |
| `FIRE` | `[#ffd76a, #ff9a3c, #ff5a4a]` | Resonance past the rail |
| `SEAT_COLORS`, `SEAT_DOWN` | `[#f0b44c, #5fb8ff, #6fdc8c, #e07ad6]`, `#6b7390` | party seats, a downed seat |
| `BONE`, `TEAL_HI`, `TEAL`, `TEAL_LO` | `#f2ead8`, `#c3f1ec`, `#7fd6cf`, `#55b2aa` | the player's dice (`--bone`, `--teal-*`) |
| `VOID_DEEP`, `VOID_FIELD`, `VOID_STAR` | `#060914`, `#111a3a`, `#dfe8ff` | the Void |
| `LIFT` | `3.0` | how far a button's face lifts on hover, in canvas pixels |
| `DEPTH` | `8.0` | a button's hard shadow; plates use `12.0` |
| `CARD_LIFT`, `TAKEN_LIFT` | `8.0`, `18.0` | how far a headed card's face lifts under the pointer, and when taken |
| `DOT_CELL` | `13.0` | the halftone's cell (`poster_dots()` is its texture) |
| `FAMILIES`, `GEM_FAMILIES` | | the named tone families and the gem key to family map behind `family()` |

```gdscript
static func family(tone: Variant) -> Dictionary
## {field, hi, lo, shadow, c1, c2, c3, c4, c5, hl, ink} for a family name, a gem color key or any Color.
## field = the flat color; hi / lo = a lit and a shaded facet of it; shadow = its hard shadow;
## c1 (lightest) .. c5 (deepest) = facet tones; hl = the color as words on ink; ink = what is written on the field.
static func tone_of(tone: Variant) -> Color          ## family(tone).field, or INK for null
```

### Fields, names, strips

```gdscript
static func field(parent: Node, tone: Color, lean_by: float = 18.0, dots: bool = true) -> Field   ## kept
## Field gains: `sliver: float` (a paper sliver this wide off its right edge, 0 none), `family_tone: bool`.
static func facet_name(parent: Node, text: String, size: int = 30, color: Color = PAPER, shade: Color = ACCENT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label   ## kept: THE big leaning name
## On a field: facet_name(p, "HEX", 150, PAPER, INK). On ink: facet_name(p, "Ardor", 60, PAPER, family(tone).shadow).
static func title_strip(parent: Node, text: String, size: int = 32, fill: Color = INK, ink: Color = PAPER) -> PanelContainer
## The ink strip under a giant name ("the Knight"): display face, leaning, words as given (not capitals).
static func facet_strip(parent: Node, text: String, size: int = 14, ink: Color = PAPER, fill: Color = INK, glyph: String = "") -> PanelContainer   ## kept
static func small_label(parent: Node, text: String, color: Color = DIM, slash: Color = Color(0, 0, 0, 0), size: int = 13) -> Label
## The small capital label over a block ("FIRES ON", "CARAT"); `slash` draws the leaning bar before it ("/ WHITE GEM").
```

### Plates and boxes

```gdscript
static func poster_box(fill: Color, shadow: Color = Color(0, 0, 0, 0), depth: float = 0.0, lean_px: float = 0.0, pad: float = 12.0) -> PosterBox
## The one drawn box every new piece is made of (a PosterBox, below): a flat fill, its left and right
## edges leaning `lean_px`, and a hard shadow of `shadow` set `depth` down and right.
class PosterBox extends StyleBox
## @export vars: fill, shadow, depth, lean, sheen (Color; a lighter left share, the green button's),
## sheen_share, dots (bool), line (Color), line_width, face (Vector2; where the face is drawn, for hover and press),
## cut (float; cut corners instead of a lean), ring / ring_gap (an outline ring, the focus), top / top_width, slash.
## Duplicates keep every one of them. (PosterBox is a StyleBox: the return types above were narrowed from StyleBox
## to PosterBox at minute 40, which no caller written against StyleBox can notice.)
static func focus_box(lean_px: float = 0.0, gap: float = 4.0) -> PosterBox   ## the paper focus ring for a Poster piece
static func plate_style(tone: Variant = null, pad: float = 16.0, depth: float = 12.0, fill: Color = INK) -> PosterBox
static func plate(parent: Node, tone: Variant = null, pad: float = 16.0, depth: float = 12.0, fill: Color = INK) -> PanelContainer
## The ink plate: opaque ink, leaning ends, a hard shadow in family(tone).shadow (INK_DEEP for null).
static func sheet_style(pad: float = 0.0) -> PosterBox
## A sheet over the game (Menu, Settings, a confirm): ink inside a thick paper frame, a deep hard shadow.
```

Kept and restyled in place (same signatures, the new colors): `flat`, `raised`, `card`, `ledger`, `panel`, `slab`, `capsule`, `pill`, `chip`, `price_chip`, `button_style`, `ledger_button`, `ledger_primary`, `selected_style`, `choice_card`, `make_choice`, `disable_choice`.

### The headed card

```gdscript
static func headed_card(parent: Node, tone: Variant, kicker: String, title: String, callback: Callable = Callable(), width: float = 0.0) -> HeadedCard
class HeadedCard extends Container
##   var tone: Color                 the head's field color (read; set through set_tone)
##   var kicker_label: Label         the small capital line on the head ("/ WHITE GEM"); hidden when empty
##   var name_label: Label           the name on the head, display face
##   var head_row: HBoxContainer     the head's right end, for a badge ("NEW", a count, a price)
##   var body: VBoxContainer         the card's ink body: put the content here
##   var foot_row: HBoxContainer     the foot strip's row (empty until set_foot or you add to it)
##   var state: String               "rest", "chosen", "taken", "cannot"
##   signal pressed
##   func set_tone(tone: Variant) -> void
##   func set_foot(text: String, glyph: String = "check") -> void       the "TAKE IT  ✓" strip
##   func set_state(state: String, why: String = "") -> void
##       "rest"; "chosen" (lit outline, lifted); "taken" (paper frame, lifted, a TAKEN stamp, the foot gold);
##       "cannot" (the head drained, deaf; `why` is said on the foot: "Too dear", "Locked", "Not yours")
##   func set_stamp(text: String) -> void                               the stamp's words (default "Taken")
##   func set_pressable(on: bool, callback: Callable = Callable()) -> void
##   state "passed" is also understood: another card was taken; this one drained but still pressable ("Take this instead").
```

### Buttons

```gdscript
static func go_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), large: bool = false) -> Button
## THE green main action, one a screen: display capitals, a lighter left share, a hard green shadow;
## hover lifts the face LIFT, press sinks it onto the shadow. Desk 72 tall (large 96); phone 44 pt (large 52 pt).
static func primary(parent: Node, glyph: String, text: String, callback: Callable = Callable(), size: int = 17, tone: Color = GO) -> Button
## Kept; its default tone moves from ACCENT (gold) to GO (green), and it wears the go look. A tone passed in still wins.
static func quiet_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), on_field: bool = false, size: int = 16) -> Button
## The secondary button: a slate slab (ink on a color field), bold words. Desk 48 tall; phone 44 pt.
static func menu_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), danger: bool = false) -> Button
## A big row on a sheet (Settings, Controls, Abandon, Back): navy slab, display-face words, a gold mark;
## `danger` is dark red with coral words.
static func price_button(parent: Node, text: String, sum: int, callback: Callable = Callable(), afford: bool = true, glyph: String = "coin") -> Button
## "Buy ......  ◎ 90": a quiet button, the price at its right end in gold; not afforded, the price goes coral and the button is disabled.
static func priced(b: Button, sum: String, size: int = -1, glyph: String = "coin") -> Button   ## kept
static func way_out(text: String, callback: Callable, back: bool = false, tip: String = "", glyph: String = "") -> Button   ## kept, restyled (ink slab, hard shadow)
static func button / icon_button / gear_button                                              ## kept, restyled through the theme
```

### Tabs, badges, labels, inputs

```gdscript
static func tab_button(parent: Node, glyph: String, text: String, active: bool, callback: Callable, size: int = 14, badge: int = 0, rainbow: bool = false) -> Button   ## kept
## Restyled: off a slate strip with muted words, the open one paper with ink words; a badge > 0 is a round violet count.
static func count_badge(parent: Node, count: int, tone: Color = Color(0, 0, 0, 0), tip: String = "") -> Badge
class Badge extends Control
##   func set_count(count: int) -> void       hidden at 0; "99+" past 99. Default tone VIOLET (family("violet").field).
static func search_box(parent: Node, placeholder: String, changed: Callable = Callable(), word: String = "Find") -> LineEdit
## An ink box with a loupe and "Find" at its head, then the field. `changed` is given the text.
static func pager(...)  ## kept, restyled
## Switch and slider: the theme's CheckButton and HSlider, restyled (gold track and ink knob on; slate track off;
## the slider's taken part gold, its knob a leaning paper bar). `switch_icon`, `slider_knob` kept.
```

### The banner

```gdscript
static func banner(parent: Node, text: String, tone: Variant = "gold", glyph: String = "", line: String = "") -> Banner
class Banner extends Control
##   var name_label: Label     the moment's words, display capitals, ink over a pale shadow
##   var line_label: Label     the sentence under it on an ink strip (hidden when empty)
##   func set_aside(value: String, words: String = "", glyph: String = "") -> void   the ink box at its right end ("+21  PYRITE")
##   func set_line(text: String) -> void
##   func slam(delay: float = 0.0) -> void    arrives: slides in from the left and lands with a small shake
## Desk about 104 tall plus the line; phone 52 pt plus the line. A diamond badge with `glyph` sits at its left end.
```

### The signpost (added after the promise; nothing above changed)

```gdscript
static func signpost(parent: Node, tone: Variant, glyph: String, kicker: String, title: String, callback: Callable = Callable(), point: String = "down") -> Signpost
class Signpost extends Container
##   var kicker_label: Label, name_label: Label, aside_row: HBoxContainer
##   var point: String     "down", "up", "left", "right" or "": where its pointer points
##   var disabled: bool    dimmed and deaf
##   signal pressed
##   func set_aside(value: String, glyph: String = "coin") -> void    a price after the name ("◎ 25") in gold
## landing.png's "A way down / A hard fight", "Ride the lift up", "The well"; merchant.png's "Scales / Sell", "Lens / Appraise 25".
## A square block of its tone with dots and its mark in ink, an ink plate with the kicker (12) and the name (26, display,
## leaning), the tone's hard edge 6 px right and down, the pointer in the tone. Hover lifts the face 4 px; keyboard focus
## draws the paper ring. Phone: the same in points; a tap presses it.
```

### Health bar

```gdscript
static func health_bar(parent: Node, height: float = 14.0, foe: bool = false, shape: String = "lean") -> HealthBar
class HealthBar extends Control
##   func set_health(hp: int, most: int, block: int = 0, poison: int = 0) -> void
##   var foe: bool          coral health on the creature's well; block hatched at the end of the health
##   var shape: String      "lean" (its right end leans with its plate) or "cut" (cut corners)
##   var block_style: String  "ride" (a thin blue strip riding on top, full and thicker past full health; the player's)
##                            or "end" (hatched blue past the end of health; a creature's). Default from `foe`.
## Health is HP_FILL (green); at a quarter or less it goes DANGER and throbs. Poison is the hatched violet
## stretch at the end of the health that it will take. The fill eases to a new value and a pale ghost of
## what was lost trails it. The bar's height includes the riding strip.
```

### Status chips

```gdscript
static func chip_tone(kind: String) -> Color
## "harm" DANGER, "help" GO_HI, "run" GOLD_HI, "trait" TRAIT, "block" BLOCK, "stun" STUN.
static func chip_style(tone: Color, pad_x: float = 8.0, pad_y: float = 2.0) -> PosterBox
## The chip's plate: flat in its tone, leaning 5 px ends, no outline. What is written on it: chip_ink(tone).
static func chip_ink(tone: Color) -> Color
static func draw_turns(item: CanvasItem, rect: Rect2, left: int, tone: Color, most: int = 5) -> void
## The bar of turns left under (or over) a chip: one small leaning segment a turn (at most `most`),
## lit in the tone; `left` < 0 draws the ghost bar of an effect with no clock.
static func status_chip(parent: Node, glyph: String, value: String, tone: Color, turns: int = -1, up: bool = false, line: String = "") -> Control
## A whole chip for any screen but the fight's own rows: the plate, the mark and number in ink, the turns bar;
## `line` is said on hover and on a hold (Tips).
```

### Sheets and tooltips (view/ui/tips.gd, tip_plate.gd, plates.gd)

`Tips.attach`, `Tips.hold`, `Plates.words`, `Plates.head`, `Plates.card`, `TipPlate.facet_style(tone, pad)` keep their signatures. The tooltip plate becomes an ink plate with a hard shadow in its tone and a tone bar along its top.

### Motion

```gdscript
static func slam(control: Control, delay: float = 0.0, from: float = -70.0, seconds: float = 0.36) -> void
## Slides in from `from` pixels to the left as it fades in (the mockups' slam); a banner, a big name, a title strip.
static func wipe(over: Control, tone: Color, seconds: float = 0.5) -> bool
## A flat sweep of `tone` across `over`, left to right and gone: a field re-inking to a new color.
static func pop_in / stagger / pulse / spring / juice / breathe / shake   ## kept
## `pulse` is the pop. `juice` (the hover swell) stays at its grow; a poster piece lifts its face by LIFT instead.
```

## 2. The pieces as built

Pictures of every piece in every state: `build/poster_impl/lanes/kit/shots/gallery_{a,b,c}_{desk,desk_small,phone}.png` (a: fields, names, plates, buttons, tabs, inputs, families; b: banners and headed cards; c: health bars, chips, tooltip plates). `desk_small` is the smallest window's text scale (0.64), where text is at its biggest. Re-shoot with `lanes/kit/shoot.sh <a|b|c> <desk|phone> <1.0|0.64> <name>`.

Which kit call stands for which mockup class:

| Mockup class (boards' HTML) | Kit call |
| --- | --- |
| `--field*`, `--c1..c5`, `--hl`, `§-tone-*`, `ZZ-t-*` | `family(tone)` |
| `.§-big`, `ZZ-name`, `ZZ-cn` | `facet_name(p, text, size, PAPER, INK)` on a field; `(..., PAPER, family(t).shadow)` on ink |
| `.§-title` | `title_strip` |
| `.§-label`, `ZZ-label` (gold slash) | `small_label(p, text, DIM)`, `small_label(p, text, DIM, GOLD)` |
| `.§-card`, `.§-cardwrap/.§-cardsh`, `ZZ-plate`, `ZZ-tagplate` | `plate(p, tone)` / `plate_style(tone)` |
| the pause / settings frame | `sheet_style()` |
| `.§-go`, `.§-go-l`, `ZZ-go`, `ZZ-gobtn` | `go_button(p, glyph, text, cb)`, `go_button(..., true)` |
| `.§-chip`, `.§-chip-ink`, `ZZ-btn` | `quiet_button(p, glyph, text, cb)`, `quiet_button(..., true)` on a field |
| pause rows (Settings, Abandon) | `menu_button(p, glyph, text, cb)`, `menu_button(..., true)` |
| market "Buy  ◎ 90" | `price_button(p, "Buy", 90, cb, afford)` |
| `.§-tabs/.§-tab/.§-tab-on` | `tab_button` |
| `.§-pip` | `count_badge` |
| vault "Find" | `search_box` |
| spoils / merchant / landing / tunnels / market cards | `headed_card` |
| "SPOILS OF THE FIGHT", "A MERCHANT", "THE LANDING" | `banner` + `set_aside` + `slam` |
| landing / merchant signposts ("A way down", "Scales", "Lens", "The well") | `signpost` |
| `bar_vitals`, `ZZ-bvbar`, `ZZ-hbar` | `health_bar` (`foe` for `ZZ-hbar`) |
| `ZZ-chip`, `ZZ-turns`, `ZZ-c-*` | `chip_style(chip_tone(kind))`, `draw_turns`, `status_chip` |
| `:focus-visible` outline | `focus_ring` (StyleBoxFlat pieces), `focus_box` (Poster pieces) |
| `§-slam`, `§-wipe`, `§-up` / `§-fade` | `slam`, `wipe`, `pop_in` |

### Tokens

As in part 1. `family()` returns hand-tuned values for red, violet, gold, blue, green, slate (the shell kit's TONES), coral, teal, mint, white, opal; any other color gets the same relationships computed (hi +12% light, lo 8% dark, shadow 34% dark, c1 68% toward white, c5 62% dark, hl 40% light). A Color equal to a named family's field returns that family. A gem key ("RED") maps through `GEM_FAMILIES`; any other pack color key through `DeepUi.color(key)`. `ink` is INK on anything light (luminance > 0.32), else PAPER. Picture: the last row of gallery_a.

### Fields, names, strips

- `field`: now one flat color with dots every 13 px (it was a light-to-shade sweep; `family_tone = true` brings that back). `sliver = 8.0` draws the paper blade off its right edge. Phone: the same, in canvas pixels.
- `facet_name`: unchanged (leaning display capitals over a hard shadow). Use PAPER over INK on a field, PAPER over the tone's shade on ink.
- `title_strip(p, text, 32)`: ink strip, leaning by a quarter of the text's height, padded 0.7 of it either side; words as given (not capitals), leaning. Sits SHRINK_BEGIN so it is only as wide as its words. Phone: the size in points (32 asked reads 23 pt).
- `small_label`: bold capitals, 2 px between letters, `DIM` by default; with a `slash` color a leaning 7x16 bar before it. At 0.64 it is at the text floor (15).

### Plates

- `plate(p, tone)`: ink, ends leaning 10 px, 12 px hard shadow in `family(tone).shadow` (INK_DEEP for null), 16 px padding. A `PanelContainer`, mouse PASS.
- `sheet_style()`: ink, a 6 px paper frame outside its rect, 14 px INK_DEEP shadow.
- `PosterBox` draws a one pixel feathered edge round every polygon, so leaning edges do not stair.

### Buttons

- `go_button`: desk 72 tall (34 px words), large 96 (44 px words); phone 44 pt (large 52). GO face, a GO/GO_HI sheen over its left 44%, GO_SHADOW 8 px hard shadow, ends leaning 12 px. Hover: face 3 px up-left, a touch lighter, the words go with it. Pressed: the face sinks 6 px onto its shadow. Disabled: dark green, words paper at 62%. Focus: a paper ring 5 px out. The Button keeps its `text` (in capitals) for tests and measuring; the visible words are a child row named "Words" (a Label "Word" wearing `lean_material`), which follows `b.text` if you change it. Sound `ui_confirm`.
- `primary`: still a StyleBoxFlat button (callers cast its styles); now GO by default, a hard shadow in its tone's shade, the face lifting `LIFT` on hover and sinking on press. Passing `DeepUi.ACCENT` keeps it gold.
- `quiet_button`: SLATE (INK `on_field`), lighter (LINE / SLATE_HI) under the pointer, bold words, 48 tall (phone 44 pt), ends leaning 6 px, no shadow. Built on `button` / `icon_button`, so it keeps the hover swell.
- `menu_button`: SLATE_HI row, leaning display words at 30, a gold mark, left-aligned, 66 tall (phone 44 pt); hover lifts. `danger`: a dark red slab, coral words and mark, sound `ui_back`.
- `price_button`: a left-aligned quiet button with `priced`'s tag at its right in GOLD_HI; not afforded, the tag is coral and the button disabled (set `disabled = false` yourself if pressing it should say why).
- `tab_button` (restyled in place): off SLATE with MUTED words, hover LINE with PAPER words, open PAPER with INK words, no shadow. **The count is no longer in the tab's text**: a `Badge` child named "Count" sits at its right end, and the count is also in `b.get_meta("count")`.
- `count_badge`: violet disc, ink digits, 22 px at the desk (text at the floor), a capsule past one digit, "99+" past 99, hidden at 0. Phone: 11 pt digits on an 18 pt disc.
- `search_box`: an ink box 48 tall (phone 40 pt), loupe and "Find", a rule, then the LineEdit (returned; named "Find"); a paper ring round the box while it has focus.
- Switch and slider (the theme's): switch on GOLD track with an INK knob, off LINE track with a pale knob; slider channel SLATE_HI, taken part GOLD (GOLD_HI under the pointer), knob a leaning paper bar with an ink edge (12x28; phone 18x44).
- `selected_style(b)` (in place): with no tone, the paper segment with ink words (settings.png); with a tone, the tinted wash as before. When a row takes the style off again, the ink words go too.
- `way_out`, `pager`, `gear_button`: unchanged shapes; they take the new theme colors.

### The headed card

`headed_card(p, tone, kicker, title, cb, width)`: head band in `family(tone).field` with dots, the kicker (13, with a slash) and the name (34, display, leaning; steps down to 22 to fit, then trims with an ellipsis; `set_title` to rename) in the family's `ink`; `head_row` at the head's right for a badge. Body: 18 px margins (phone 27), `body` a VBox with 8 px gaps. Foot (after `set_foot`): SLATE_HI strip, small capitals at 15 and the mark in the family's `hl`. Hard 8 px shadow in the family's shade. States: hover / keyboard focus lifts the face 8 px (the control stays put); `chosen` lifts and outlines in `hi`; `taken` lifts 18 px, a 4 px paper frame, a "✓ TAKEN" stamp over its top right corner (`set_stamp` to change the word), the foot GOLD_HI with ink words ("Put it back"); `passed` drains the head and dims the body but stays pressable ("Take this instead"); `cannot` drains, dims, goes deaf (no focus, arrow cursor) and says `why` on its foot with a lock. Press: left click on release inside, or `ui_accept`; emits `pressed` and calls the callback; sound `ui_confirm`. Phone: the same, the sizes in points; a tap presses.

### The banner

`banner(p, text, tone, glyph, line)`: a field strip in the tone (dots, ends leaning a fifth of its height, a 10 px hard shadow in its shade); the name at 60 in display capitals in the family's ink over a pale shadow (never trimmed: give it room, or set `name_label` smaller); a diamond badge at its left end (paper edge, ink heart, the glyph in `hl`); `set_aside("+21", "Pyrite", glyph)` adds the ink box at its right end with the number at 50 in `hl`; `line` puts the sentence on an ink strip under it, centred. `slam()` slides it in 70 px from the left (phone 36 pt) as it fades in, then pops the badge. About 104 px tall plus the line; on the phone the name reads about 39 pt.

### The health bar

`health_bar(p, height, foe, shape)`; then `set_health(hp, most, block, poison)` every time anything changes. Player ("ride"): the top quarter of the height is the block strip (BLOCK, width block/most; past full health it is full width, BLOCK_HI, and half again as thick, growing upward past the control's top), then the bar: an ink outline, HP_TRACK inside, HP_FILL health inset 3 px; at a quarter or less DANGER, throbbing between 100% and 72% over 3.2 s; poison is the hatched POISON_VIOLET stretch at the end of the health (as much as it will take); a pale ghost trails a loss. Foe ("end"): HP_WELL track, CORAL health, block hatched blue over the bar's far end. `shape` "lean" (the right end leans with its plate) or "cut" (cut corners). The phone draws `height` half again as tall. No number is drawn on it: put the number beside it (the mockups' 42 px italic health).

### Status chips

`chip_style(tone)`: the plate (flat tone, ends leaning 5 px, 8/10 px side padding, phone 12/15). `chip_ink(tone)`: INK on all but the darkest. `chip_tone("harm"|"help"|"run"|"trait"|"block"|"stun")`. `draw_turns(item, rect, left, tone)`: segments 2.25x as wide as tall with a gap of half the height, centred, at most 5; `left < 0` a dim ghost bar; 0 nothing. `status_chip` is a VBox ("StatusChip") of the plate ("Plate", mark and "Value" in ink at 15) and a 4 px turns bar (phone 3 pt), the bar over it when `up`; `line` wires `Tips.attach` (hover, and a hold on touch) with a `Plates.words` plate, and on the phone the plate's reach grows to a finger's.

### Tooltip plates

`TipPlate.facet_style(tone)` (tips.gd's plates, `Plates.words` and every hover card): an ink plate leaning, a 4 px bar of the tone along its top (LINE_HI when the tone is quiet), now a 7 px hard shadow in the tone's shade (INK_DEEP when quiet).

### Motion

`slam(control, delay, from, seconds)`: position-based for a control you placed yourself; a control in a container is put back by a re-sort at the end (a re-sort in the middle just ends it early). Banners slam through their own layout. `wipe(over, tone)`: a top-level band of `tone` across `over` (safe on a container), freed at the end. Call it in the same frame as the change: it catches what `over` showed the frame before from the viewport and keeps that right of the band, so the old gives way to the new under it; true when it caught it (false falls back to a flat sweep). `LIFT` 3, `CARD_LIFT` 8, `TAKEN_LIFT` 18. Every Poster piece moves its face, never its hit area.

### Defaults that moved (read this if your screen looked right before)

- `MUTED` is brighter (aab4d0) and `DIM` is what MUTED was (8a96b6).
- `primary` is green unless you pass a tone.
- `tab_button`'s count is a badge child, not "Name  3" in its text; the open tab is paper, not gold.
- `field` is flat, its dots finer.
- `selected_style(b)` with no tone is paper with ink words.
- The theme's switch, slider and Button hover changed color; the focus ring is 3 px.
