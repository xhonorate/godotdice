class_name DeepUi
extends RefCounted
## The frame everything sits in: deep blue slate cut like a stone (every panel and button has
## its corners faceted off rather than rounded), one warm accent, one line weight, one display
## face for titles. Stones, dice and beams glow; the kit itself stays calm but never still:
## panels ease in, buttons answer the pointer, numbers roll rather than jump.

const GemIcons = preload("res://view/gems/gem_icons.gd")

const INK := Color("0a0d18")
const SLATE := Color("131a2c")
const SLATE_HI := Color("1b2440")
const SLATE_LOW := Color("0d1222")
const GLASS := Color(0.07, 0.09, 0.16, 0.88)
const LINE := Color("2c3858")
const LINE_HI := Color("465783")
const PAPER := Color("e8edf9")
## Secondary words and quiet labels, at the Poster mockups' values (November 27, 2026; they were
## 8a96b6 and 59658a): the owner liked "the bold colors, large text", and the old pair sank into ink.
const MUTED := Color("aab4d0")
const DIM := Color("8a96b6")
## The facet: every corner the kit draws is cut straight across instead of rounded.
## StyleBoxFlat draws a corner of one segment as a chamfer.
const FACET_DETAIL: int = 1
## The Facet look (November 23, 2026; now docs/POSTER.md): how far a plate, a button, a strip and a
## name lean. The first three are StyleBoxFlat.skew.x (a share of the box's own height); the
## last is the slope the name's shader shears it by.
const LEAN_PLATE: float = 0.03
const LEAN_BUTTON: float = 0.16
const LEAN_STRIP: float = 0.2
const LEAN_NAME: float = 0.14
## How much of a capsule's height stays as a flat facet at each end (`facet_ends`).
const END_FACET: float = 0.4
const ACCENT := Color("e2b23a")
const ACCENT_HI := Color("ffd76a")
const ACCENT_DIM := Color("8a6d2a")
const GOOD := Color("6fe3b0")
const BAD := Color("ff7a6b")
const INFO := Color("76b6ff")
## The Void's own tone (November 16, 2026): a pale starlight blue for the marks that say a gem
## is Void (its inclusion chip, the Hollow's "until the run ends", the dashed ring), apart
## from INFO, which any note wears.
const VOID := Color("b9c6ff")
const HP := Color("3fb56b")
const HP_LOST := Color("5a2a2a")
const BLOCK := Color("6fa8ff")
const POISON := Color("9ad35a")
const ORE := Color("e8a94f")
## A way-out key's outline under the pointer (`way_out`): brighter than LINE_HI, short of white.
const WAY_OUT_LIT := Color("9aa9d3")
## A pale lavender: Resonance's mark and, on its own, a fallback for anywhere its word can't
## be shown letter by letter (see EFFECT_KEYWORDS' "rainbow" flag, which is how the word itself
## is colored — flat text this close to PAPER's near-white would simply vanish into it).
const RESONANCE := Color("e4cdff")
## Opal's stand-in wherever one flat color has to be picked: a border, a background, a
## dot. The pack gives an opal a near-white body hue, which is right for the stone and
## wrong for the interface — beside a White gem the two would be the same pale wash. This
## is the middle of the rainbow its word and its mark are drawn with, and nobody else's.
const OPAL_TONE := Color("8ff0dc")
## Gold: the color the Transcendent rarity starts and ends its sweep on. See `shimmer_word`.
const TRANSCENDENT_TONE := Color("ffd98a")
const TIER_colorS := {"ROUGH": Color("9aa3b2"), "FINE": Color("7fd1a8"), "PRECIOUS": Color("6fa8ff"), "EXQUISITE": Color("c58bff"), "PEERLESS": Color("ffcf5a")}
## The stems an effect's own text is picked out by, wherever it is read as prose: "Damage",
## "damages" and "damaged" all catch on "damage". Keyed lowercase; matched case-insensitively,
## colored as the case it was found in. Poison here is violet on purpose, not POISON's sickly
## status-bar green: that constant is a live gameplay reading, this one is just the word.
## Resonance is nobody's one color, so instead of "color" it carries "rainbow": each of its
## letters gets its own pale hue off the wheel, and its own mark rides right after it.
## Flawless wears the Peerless tier's gold (TIER_colorS), the colour its line is read in.
const EFFECT_KEYWORDS: Dictionary = {"damage": {"color": Color("ff7a6b")}, "block": {"color": Color("6fa8ff")},
	"heal": {"color": Color("3fb56b")}, "poison": {"color": Color("b58cff")}, "ore": {"color": Color("e8a94f")},
	"resonance": {"color": RESONANCE, "icon": "resonance", "rainbow": true},
	"opal": {"color": OPAL_TONE, "rainbow": true},
	"flawless": {"color": Color("ffcf5a")}}
## Shared keyword definitions, shown only when hovering a highlighted word.
const KEYWORD_HINTS: Dictionary = {
 "resonance": "Builds as your gems fire from sockets that match their color, and powers your Birthstone. When a gem fires after another gem of the same color, they Harmonize to produce 1 extra. Resonance resets each turn.",
 "ward": "Blocks debuffs. One stack is consumed to prevent one debuff from landing. Lasts for the fight duration.",
 "retain": "When Block resets on next turn, keep this much of it.",
 "charge": "Your next turn starts with this much Resonance.",
 "regeneration": "Heals this much at the end of turn, then loses one stack.",
 "spikes": "When attacked, reflect this much damage back at the attacker once per attack. Lasts for the fight duration.",
 "thorns": "Whoever hits you gains this much Poison for every hit, blocked hits too. From a Bramble they fall away at your next turn; from a Flawless one they last the fight.",
 "strength": "Each stack adds 1 damage to every hit its owner deals. Lasts the fight.",
 "bound": "Suppresses one die per stack for the next action.",
 "clouded": "On a creature: one of its moves, picked at random, can't be used until it wears off. Clouding it again makes that longer. On you: a socket can't fire until you hit the creature that fogged it.",
 "curse": "Reduce damage dealt and increase damage taken by 10% per stack, up to 100% at 10 stacks. One stack falls off each turn.",
 "marked": "Every hit of the next gem, Birthstone, or creature's move to land on it deals +25% per stack; the marks are spent once that gem is done, even if Block soaked its hits. No cap.",
 "dread": "Each stack makes the creature's dice a size smaller, preventing them from rolling certain abilities. A stack wears off after each of its actions.",
 "dulled": "Each stack reduces effective Cut by one step, to a minimum Poor. One stack falls off each turn.",
 "lifeline": "The next time you would be downed by lethal damage, instead consume all stacks and restore that much HP. Lasts for the fight duration.",
 "cleanse": "Removes the stated number of debuff stacks, starting with Poison, then Stun, Curse, Marked, Dulled, Clouded, and Dread.",
 "sparkle": "The next stone find consumes every stack for +1 luck each. Maximum 100. Carries between fights.",
 "block": "Absorbs damage before HP. Resets at the start of every turn. Poison bypasses Block.",
 "poison": "Loses HP equal to its stacks at turn end, then loses one stack. Bypasses Block.",
 "pyrite": "Currency used in the mines. Earned through combat, veins, and gems. Spent at merchant stalls, the well, or to pay the lift fare.",
 "opal": "Opals never work with one another: a Seam, Matrix, or Echo never repeats, wakes, or copies an opal, and a Doublet skips past opals to copy the gem behind them.",
 "fizzle": "A gem fizzles when it stays dark: its trigger is not met, or its socket is buried or clouded. Resonance carries on past it.",
 "carat": "The gem's weight and overall strength. Multiplies effect values or gives a chance to fire multiple times, depending on the gem. Carats gained in a fight last for the fight duration.",
 "cut": "Poor, Fair, Good, Keen, Perfect: a better Cut fires on an easier hand and hits harder. Cut gained in a fight lasts that fight.",
 "clarity": "The gem's internal purity. Included gems can take on additional properties. Pristine gems ring double Resonance. Flawless ring triple, gain 1.5x magnitude, and a unique Flawless effect.",
 "phantom": "An extra temporary die read by later gems.",
 "reflect": "Splits the next blow a creature lands on you: part goes straight back at whoever threw it, the rest lands. One blow a stack; they fall away at your next turn.",
 "crown": "A die showing its own top face. On Gambler's dice, the 7.",
 "void": "Takes no socket: rides beside a socketed gem and fires right after it.",
 "changing face": "Puck's Motley: a face different from last turn's pays double, and one more for every turn running the faces keep changing (×2, ×3, ×4). The same face twice, or a turn with no face, starts over.",
 "turn over": "The die lands on the face underneath: its mirror face (a 2 on a d6 to its 5), always of the other parity, or the nearest face of the other parity it has.",
 "break": "A broken die leaves your bowl. Next turn a plain die takes its place for good, without its material, pattern, or etchings. A die broken for the fight is back as it was once the fight ends. Granite can't break.",
 "amplif": "Increases the next evaluated gem's magnitude. Consumed even if that gem fizzles.",
 "inverted": "Turned around: damage becomes Block and Block becomes damage; healing becomes Poison and Poison becomes healing; Regeneration becomes Poison; Spikes and Marked swap; Strength and Curse swap; Retain counts as Block.",
 "permanent": "Lasts for the current run, including later fights. Does not alter your stored collection.",
 "stun": "Each stack skips an action. A creature that misses three actions in a row breaks free, and can't be stunned again until the turn after.",
 ## The variant Birthstones' own words (November 2026).
 "troph": "Renown takes a Trophy for every creature its Lance kills. Kept for the rest of the run; each one adds 1 damage to every Lance.",
 "prize": "One-Armed Bandit, by the number matched: 1s heal 8× Resonance, 2s give 8× Resonance Block, 3s poison for 8× Resonance, 4s pay 8× Resonance pyrite, 5s deal 16× Resonance, 7s deal 32× Resonance. Any other number deals Resonance times its points over 3.",
 "happy face": "A die showing its crown, its own top face. Sleight turns it into a Sad Face.",
 "sad face": "A die showing 1. Sleight turns it into a Happy Face.",
 "a scale": "The longest climb across your dice from the smallest die to the largest, each showing more than the one before it.",
 "the scale": "The longest climb across your dice from the smallest die to the largest, each showing more than the one before it.",
 "perfect scale": "All five dice in the scale: each die, from the smallest to the largest, showing more than the one before it.",
 "envenom": "Every hit its owner lands that gets past Block also applies 1 Poison a stack. Lasts the fight.",
 ## The second five Transcendents (November 18, 2026).
 "half of its size": "A die's low half is 1 to half its size, the high half the rest: 1-3 and 4-6 on a d6, 1-10 and 11-20 on a d20. A raised face does not move the line.",
 "random effect": "Mosaic: one of damage, Block, Poison, healing, Pyrite, or Resonance, drawn at random, the same one perhaps twice. The first is 1x, the next 2x, and so on; Cut raises every number, and carat all but Resonance."
}
## The mark each chamber kind is drawn with, anywhere a chamber is shown.
## An oddity wears the swirl; the question mark is a dark mouth's alone.
const CHAMBER_GLYPHS: Dictionary = {"fight": "sword", "elite": "skull", "vein": "pick", "oddity": "swirl", "motherlode": "gem",
	"merchant": "purse", "smithy": "anvil", "carver": "face", "landing": "lift", "warden": "crown", "vug": "pick", "hidden": "arch",
	"well": "drop", "vat": "flask", "altar": "altar", "rest_stop": "heart", "gemcutter": "gem_saw"}
const CHAMBER_colorS: Dictionary = {"fight": Color("ff8a70"), "elite": Color("ff5f7a"), "vein": Color("ffc56a"), "oddity": Color("b58cff"),
	"motherlode": Color("ffe07a"), "merchant": Color("5fd4c8"), "smithy": Color("8fb8ff"), "carver": Color("f2a0d0"), "landing": Color("7fd1a8"),
	"warden": Color("ff4d5e"), "vug": Color("ffc56a"), "hidden": Color("8792a6"), "well": Color("6fd8e8"), "vat": Color("b9e769"), "altar": Color("d7a6ff"),
	"rest_stop": Color("8fe388"), "gemcutter": Color("ffa64d")}
## Each oddity card's own mark: the face of its room, and what its room on the chart wears
## once the party has been in. A card that is a room of its own wears that room's mark.
const ODDITY_GLYPHS: Dictionary = {"GEMCUTTER": "gem_saw", "ACID_BATH": "dissolving_rock", "CRUCIBLE": "bolted_gem", "GEODE": "geode",
	"SHRINE": "shrine_gate", "IDOL": "squat_idol", "ECHO_CHAMBER": "rough_copy", "COLLECTOR": "cushioned_gem",
	"LOUPE_CABINET": "loupe", "FIELD_MEDIC": "heart", "TUMBLER": "reroll", "SMITHY": "anvil", "CARVER": "face",
	"WISHING_WELL": "drop", "VAT": "flask", "HOLLOW": "void_gem",
	## December 15, 2026 (docs/ODDITIES_DEC14.md). The Cracked Roof took the Glittering Seam's
	## place and its mark; a Delver Coming Up the Old Prospector's lantern.
	"FOOLS_BONES": "tumbling_dice", "CRACKED_ROOF": "gem_cavity", "STRAY": "fangs", "JEWELED_LOCK": "chest",
	"OATH_STONE": "contract", "DELVER_UP": "pick_lantern"}

static var _display: Font = null
static var _caps: Font = null
static var _gold: Shader = null
static var _bold: Font = null
static var _body: Font = null
static var _semibold: Font = null
## How many screen pixels one canvas pixel is drawn at: 1.0 at 1600 wide, 0.8 at 1280.
## The app sets it whenever the window changes size (`rescale`).
static var text_scale: float = 1.0
## Settings > Comfort > Text size: Large lifts the smallest text to MAX_TEXT_FLOOR on any
## window, the size a small window already sets it at. The app sets it (`reading`).
static var text_large: bool = false
## Settings > Comfort > Color marks: each color also drawn as the shape its stones are cut in,
## for a player who cannot tell the hues apart. The app sets it (`reading`).
static var color_marks: bool = false

# --- very wide windows -----------------------------------------------------------------------------
## Past 21:9 the page stops growing sideways (card E3, owner, December 6, 2026): the canvas is
## 900 tall and as wide as the window's shape makes it (`canvas_items`, aspect `expand`), and at
## 2000x700 a page had 2570 canvas pixels to spread over, the Descend page sitting left with 770
## empty on its right and the fight's rail 800 from its dice. The app lays its screens in the
## middle WIDEST_ASPECT of the canvas (`page_width`) and sets `wide_side`, the canvas left over at
## each side; what is a backdrop (the workshop's cave, the run's room, a band's ink, a dim) runs
## on under the sides (`bleed`, `bleed_box`). The phone is never capped.
const WIDEST_ASPECT: float = 21.0 / 9.0
static var wide_side: float = 0.0
## Nodes told (`wide_changed`) when `wide_side` changes.
const WIDE_GROUP: StringName = &"wide_pages"
## What bleeds, held weakly: [WeakRef to a Control or StyleBox, how far it reached past its own
## edge before (its offsets, or its expand margins)].
static var _bleeds: Array = []

static func page_width(canvas: Vector2) -> float:
	## How wide a page lays itself out on a canvas of `canvas` (canvas pixels): the canvas, or
	## WIDEST_ASPECT of its height where the window is wider than that.
	if phone:
		return canvas.x
	return minf(canvas.x, maxf(1600.0, floor(canvas.y * WIDEST_ASPECT)))

static func page_size(node: CanvasItem) -> Vector2:
	## The room a page has (`page_width` of the canvas across, the canvas down): what a screen
	## laid out from the viewport's size uses in its place, so it keeps inside the page.
	if node == null or not node.is_inside_tree():
		return Vector2(PHONE_CANVAS) if phone else Vector2(1600, 900)
	var canvas: Vector2 = node.get_viewport_rect().size
	return Vector2(page_width(canvas), canvas.y)

static func page_left(node: CanvasItem) -> float:
	## Where the page starts across the canvas (0 unless the window is wider than WIDEST_ASPECT):
	## for something laid out on the whole canvas (a sheet's layer) that should keep to the page.
	if node == null or not node.is_inside_tree():
		return 0.0
	var canvas: Vector2 = node.get_viewport_rect().size
	return floor((canvas.x - page_width(canvas)) * 0.5)

static func bleed(control: Control) -> void:
	## A backdrop inside a page (a dim, the room) that runs on under the sides: its left and right
	## offsets reach `wide_side` further out, now and whenever the app changes it.
	if control == null or phone:
		return
	_forget_gone()
	_bleeds.append([weakref(control), Vector2(control.offset_left, control.offset_right)])
	_bleed_one(_bleeds.back())

static func _forget_gone() -> void:
	## Pages drawn again and again leave their old bleeds behind: let go of the freed ones now
	## and then.
	if _bleeds.size() < 64:
		return
	_bleeds = _bleeds.filter(func(entry: Array) -> bool: return (entry[0] as WeakRef).get_ref() != null)

static func bleed_box(box: StyleBoxFlat) -> void:
	## A band's plate (the strip's ink, the dock's) that runs on under the sides: its left and
	## right expand margins reach `wide_side` further out.
	if box == null or phone:
		return
	_forget_gone()
	_bleeds.append([weakref(box), Vector2(box.get_expand_margin(SIDE_LEFT), box.get_expand_margin(SIDE_RIGHT))])
	_bleed_one(_bleeds.back())

static func set_wide_side(side: float) -> void:
	## The app's word that the canvas left at each side of the page changed: everything that
	## bleeds reaches as far.
	side = 0.0 if phone else maxf(0.0, side)
	if is_equal_approx(side, wide_side):
		return
	wide_side = side
	var kept: Array = []
	for entry in _bleeds:
		if _bleed_one(entry):
			kept.append(entry)
	_bleeds = kept
	## Whatever lays a backdrop by hand (the workshop's cave) lays it again.
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(WIDE_GROUP, &"wide_changed")

static func _bleed_one(entry: Array) -> bool:
	var thing: Variant = (entry[0] as WeakRef).get_ref()
	var base: Vector2 = entry[1]
	if thing is Control:
		(thing as Control).offset_left = base.x - wide_side
		(thing as Control).offset_right = base.y + wide_side
		return true
	if thing is StyleBoxFlat:
		(thing as StyleBoxFlat).set_expand_margin(SIDE_LEFT, base.x + wide_side)
		(thing as StyleBoxFlat).set_expand_margin(SIDE_RIGHT, base.y + wide_side)
		return true
	return false

# --- the phone form ------------------------------------------------------------------------------
## The phone form (November 7, 2026; docs/PHONE_UI.md): the game laid out for a phone held
## sideways. The canvas is PHONE_CANVAS, an iPhone 15 or 16 on its side (852x393 points) at two
## canvas pixels a point, and every text size a caller asks for is read in points there: 13 is
## drawn 26 canvas pixels tall, and no word is drawn under PHONE_LEAST points. Picked once, at
## start (`detect_phone`); every phone layout is a branch on `phone`, and the desktop's own is
## left exactly as it was.
static var phone: bool = false
const PT: float = 2.0
const PHONE_CANVAS := Vector2i(1704, 786)
const PHONE_LEAST: int = 11
## The parts of the screen the phone keeps (its corners and camera island at the sides, the home
## bar at the foot), in canvas pixels. The app sets them from the display (`fit_safe_area`).
## Three insets since December 3, 2026 (review E1): the island only reaches into a band about
## 126 points tall in the middle of one side, so only that band keeps the full inset; above and
## below it, and the whole of the other side, keep 18 points for the rounded corners.
## `safe_left` and `safe_right` are the clear for something that may stand at any height: the
## island's side its full inset, the far side the edge's. `safe_edge_left` and `safe_edge_right`
## are the clear outside the band (the strip, the dock, the workshop's rail); `inset_at` answers
## for a thing at a given height.
static var safe_left: float = 0.0
static var safe_right: float = 0.0
static var safe_top: float = 0.0
static var safe_bottom: float = 0.0
static var safe_edge_left: float = 0.0
static var safe_edge_right: float = 0.0
## Which side the camera island is on, and the band of the canvas (y, canvas pixels) it reaches
## into. iOS reports the same inset at both sides held sideways, so the side cannot be read from
## the display: the game holds one landscape (no sensor), the island is taken to be on the right (Godot holds an
## iPhone in UIInterfaceOrientationLandscapeLeft: the home side left, the island right),
## and the project setting `deep_cut/phone/island_side` ("left" or "right") or the environment's
## DEEPCUT_ISLAND says otherwise. A display that reports one side deeper than the other (Android)
## is believed.
static var island_left: bool = false
static var island_top: float = 0.0
static var island_bottom: float = 0.0
## The phone form forced on a desktop window (for testing) keeps an iPhone's: 59 points beside
## the island, 18 elsewhere at the sides, 10 at the foot (E2: the home bar's swipe is deferred,
## `display/window/ios/suppress_ui_gesture`, so the foot needs no more than a finger's room).
const PHONE_SAFE_SIDE: float = 118.0
const PHONE_SAFE_EDGE: float = 36.0
const PHONE_SAFE_FOOT: float = 20.0
## The island's band, centred on the side's height: the island is about 126 points tall held
## sideways, and a few points either side of it are kept as well.
const PHONE_ISLAND_BAND: float = 280.0
## Anything a finger presses is at least this tall and wide, in canvas pixels (44 points).
const TOUCH: float = 88.0
## The least a button stands either way on the phone, in points (a tab's and the strip's).
const FINGER_LEAST: float = 28.0
## The phone's three button tiers (review B1, December 3, 2026), in points: smaller to look at,
## the same to hit (each reaches to 44 points, `finger_reach`, where its neighbours allow).
## Primary: the one main action a screen (`go_button`, a menu's rows, a corner key), 32 tall with
## 14 point capitals (asked as 15: `phone_points`). Secondary (`quiet_button`): 28 tall, 13 point
## words. Icon (`gear_button`, an icon-only key): 28 square.
const PHONE_PRIMARY_TALL: float = 32.0
const PHONE_PRIMARY_TEXT: int = 15
const PHONE_SECONDARY_TALL: float = 28.0
const PHONE_SECONDARY_TEXT: int = 13
const PHONE_ICON: float = 28.0

static func pt(points: float) -> float:
	## Points to canvas pixels, on the phone.
	return points * PT

static func glyph_px(size: int, extra: float = 0.0) -> float:
	## How large a mark beside text of `size` is drawn: `size` plus `extra` canvas pixels on the
	## desktop; on the phone, where `size` is in points, the text's own pixels plus `extra` points.
	if phone:
		return float(readable(size)) + extra * PT
	return float(size) + extra

static func gap_px(pixels: float) -> int:
	## A gap the desktop sets in canvas pixels, as the phone draws it: half again as wide.
	return int(round(pixels * 1.5)) if phone else int(pixels)

static func on_phone(desktop: Variant, phone_value: Variant) -> Variant:
	## The desktop's value, or the phone's on the phone.
	return phone_value if phone else desktop

static func detect_phone() -> bool:
	## The phone form: a phone (iOS or Android, a screen under 7.5 inches across), or any
	## window started with `--phone` (or DEEPCUT_FORM=phone), which is how it is tested on a
	## desk. A tablet keeps the desktop's layout, with touch.
	var asked: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if asked.has("--phone") or OS.get_environment("DEEPCUT_FORM") == "phone":
		return true
	if asked.has("--desktop") or OS.get_environment("DEEPCUT_FORM") == "desktop":
		return false
	if not (OS.has_feature("ios") or OS.has_feature("android")):
		return false
	var pixels: Vector2 = Vector2(DisplayServer.screen_get_size())
	var dpi: int = DisplayServer.screen_get_dpi()
	if dpi <= 0 or pixels.x <= 0.0:
		return true
	return pixels.length() / float(dpi) < 7.5

static func fit_safe_area(window: Window) -> void:
	## The phone's safe area in canvas pixels, from the display's (screen pixels) and the
	## canvas's scale. A desk window in the phone form takes an iPhone's insets.
	if not phone or window == null:
		safe_left = 0.0
		safe_right = 0.0
		safe_top = 0.0
		safe_bottom = 0.0
		safe_edge_left = 0.0
		safe_edge_right = 0.0
		island_top = 0.0
		island_bottom = 0.0
		return
	var canvas: Vector2 = window.get_visible_rect().size
	if not (OS.has_feature("ios") or OS.has_feature("android")):
		desk_insets(canvas.y if canvas.y > 0.0 else float(PHONE_CANVAS.y))
		return
	if canvas.y > 0.0:
		island_top = roundf((canvas.y - PHONE_ISLAND_BAND) * 0.5)
		island_bottom = island_top + PHONE_ISLAND_BAND
	var screen: Vector2 = Vector2(window.size)
	if canvas.x <= 0.0 or screen.x <= 0.0:
		return
	var scale: float = screen.x / canvas.x
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var whole: Vector2 = Vector2(DisplayServer.screen_get_size())
	if safe.size.x <= 0 or whole.x <= 0.0:
		return
	var left: float = float(safe.position.x) / scale
	var right: float = maxf(0.0, whole.x - float(safe.end.x)) / scale
	safe_top = float(safe.position.y) / scale
	safe_bottom = maxf(0.0, whole.y - float(safe.end.y)) / scale
	## The home bar's swipe is deferred (`suppress_ui_gesture`, on by default): a first swipe up
	## only wakes the bar, so the foot keeps a finger's room, not the whole bar's (E2).
	if safe_bottom > 0.0 and bool(ProjectSettings.get_setting("display/window/ios/suppress_ui_gesture", true)):
		safe_bottom = minf(safe_bottom, PHONE_SAFE_FOOT)
	## One side deeper than the other is believed; the same at both (iOS) is the assumed side.
	if absf(left - right) > 2.0:
		island_left = left > right
	else:
		island_left = assumed_island_left()
	var deep: float = maxf(maxf(left, right), PHONE_SAFE_EDGE)
	var shallow: float = minf(left, right) if absf(left - right) > 2.0 else 0.0
	_set_sides(deep, maxf(PHONE_SAFE_EDGE, shallow), maxf(PHONE_SAFE_EDGE, shallow))

static func desk_insets(canvas_height: float = 786.0) -> void:
	## An iPhone's insets on a desk window in the phone form (and in the suites): 59 points beside
	## the island in its band, 18 elsewhere at the sides, 10 at the foot.
	island_left = assumed_island_left()
	island_top = roundf((canvas_height - PHONE_ISLAND_BAND) * 0.5)
	island_bottom = island_top + PHONE_ISLAND_BAND
	_set_sides(PHONE_SAFE_SIDE, PHONE_SAFE_EDGE, PHONE_SAFE_EDGE)
	safe_top = 0.0
	safe_bottom = PHONE_SAFE_FOOT

static func _set_sides(band: float, edge: float, far: float) -> void:
	## The island's side keeps `band` beside it and `edge` above and below; the far side `far`.
	safe_edge_left = edge if island_left else far
	safe_edge_right = far if island_left else edge
	safe_left = band if island_left else far
	safe_right = far if island_left else band

static func assumed_island_left() -> bool:
	## Which side the island is taken to be on where the display cannot say (E1): the environment's
	## DEEPCUT_ISLAND, else the project setting `deep_cut/phone/island_side`, else the right.
	var asked: String = OS.get_environment("DEEPCUT_ISLAND").strip_edges().to_lower()
	if asked.is_empty():
		asked = str(ProjectSettings.get_setting("deep_cut/phone/island_side", "right")).strip_edges().to_lower()
	return asked != "right"

static func inset_at(top: float, bottom: float, left: bool) -> float:
	## The clear at one side of the phone for something spanning canvas y `top` to `bottom`: the
	## island's full inset where it meets the island's band on the island's side, the edge's
	## elsewhere. 0 off the phone.
	if not phone:
		return 0.0
	var edge: float = safe_edge_left if left else safe_edge_right
	var full: float = safe_left if left else safe_right
	if left != island_left or bottom <= island_top or top >= island_bottom:
		return edge
	return full

static func island_rect(canvas: Vector2) -> Rect2:
	## The part of the canvas the island's band keeps clear (its full inset, its height).
	if not phone:
		return Rect2()
	var deep: float = safe_left if island_left else safe_right
	return Rect2(0.0 if island_left else canvas.x - deep, island_top, deep, island_bottom - island_top)

static func safe_overlay_wanted() -> bool:
	## The safe-area overlay (E1's device check): DEEPCUT_SAFE_OVERLAY=1, or the project setting
	## `deep_cut/phone/safe_overlay` on in the build. Off by default.
	var asked: String = OS.get_environment("DEEPCUT_SAFE_OVERLAY").strip_edges()
	if not asked.is_empty():
		return asked != "0"
	return bool(ProjectSettings.get_setting("deep_cut/phone/safe_overlay", false))

static func add_safe_overlay(window: Window) -> void:
	## Over everything, when asked for: the display's own safe rect, the screen's orientation and
	## the side the island is taken to be on, with the three insets the game keeps, so the owner
	## can see on the iPhone whether the island is where the game thinks it is.
	if window == null or not safe_overlay_wanted() or window.has_node("SafeOverlay"):
		return
	var layer := CanvasLayer.new()
	layer.name = "SafeOverlay"
	layer.layer = 128
	var view := SafeOverlay.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(view)
	window.add_child.call_deferred(layer)

class SafeOverlay extends Control:
	## Draws the reported safe rect (cyan), the game's insets (green: the edges; yellow: the
	## island's band at its full inset), and a line of what the display says.
	var _wait: float = 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.5
			queue_redraw()
	func _draw() -> void:
		var canvas: Vector2 = get_viewport_rect().size
		var window: Window = get_window()
		var screen: Vector2 = Vector2(window.size) if window != null else canvas
		var scale: float = screen.x / canvas.x if canvas.x > 0.0 else 1.0
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var whole: Vector2i = DisplayServer.screen_get_size()
		var safe_canvas := Rect2(Vector2(safe.position) / scale, Vector2(safe.size) / scale)
		draw_rect(safe_canvas, Color(0.2, 0.9, 1.0, 0.9), false, 3.0)
		var edge_l: float = DeepUi.safe_edge_left
		var edge_r: float = canvas.x - DeepUi.safe_edge_right
		draw_line(Vector2(edge_l, 0), Vector2(edge_l, canvas.y), Color(0.3, 1.0, 0.4, 0.9), 3.0)
		draw_line(Vector2(edge_r, 0), Vector2(edge_r, canvas.y), Color(0.3, 1.0, 0.4, 0.9), 3.0)
		draw_line(Vector2(0, canvas.y - DeepUi.safe_bottom), Vector2(canvas.x, canvas.y - DeepUi.safe_bottom), Color(0.3, 1.0, 0.4, 0.9), 3.0)
		var band: Rect2 = DeepUi.island_rect(canvas)
		draw_rect(band, Color(1.0, 0.85, 0.2, 0.28))
		draw_rect(band, Color(1.0, 0.85, 0.2, 0.95), false, 3.0)
		var names: Dictionary = {DisplayServer.SCREEN_LANDSCAPE: "landscape", DisplayServer.SCREEN_PORTRAIT: "portrait",
			DisplayServer.SCREEN_REVERSE_LANDSCAPE: "reverse landscape", DisplayServer.SCREEN_REVERSE_PORTRAIT: "reverse portrait",
			DisplayServer.SCREEN_SENSOR_LANDSCAPE: "sensor landscape", DisplayServer.SCREEN_SENSOR_PORTRAIT: "sensor portrait", DisplayServer.SCREEN_SENSOR: "sensor"}
		var orient: int = DisplayServer.screen_get_orientation()
		var lines: Array = [
			"screen %dx%d px  window %dx%d  canvas %dx%d  scale %.2f" % [whole.x, whole.y, int(screen.x), int(screen.y), int(canvas.x), int(canvas.y), scale],
			"display safe rect: x %d y %d w %d h %d (px)  -> left %d right %d top %d foot %d" % [safe.position.x, safe.position.y, safe.size.x, safe.size.y,
				safe.position.x, whole.x - safe.end.x, safe.position.y, whole.y - safe.end.y],
			"orientation: %s (%d)  island taken on the %s" % [str(names.get(orient, "?")), orient, "LEFT" if DeepUi.island_left else "RIGHT"],
			"game insets (pt): left %.0f right %.0f  edges %.0f / %.0f  foot %.0f  band y %.0f-%.0f" % [DeepUi.safe_left / DeepUi.PT, DeepUi.safe_right / DeepUi.PT,
				DeepUi.safe_edge_left / DeepUi.PT, DeepUi.safe_edge_right / DeepUi.PT, DeepUi.safe_bottom / DeepUi.PT, DeepUi.island_top / DeepUi.PT, DeepUi.island_bottom / DeepUi.PT]]
		var font: Font = ThemeDB.fallback_font
		var px: int = 22
		var at := Vector2(canvas.x * 0.5 - 520.0, canvas.y * 0.5 - 60.0)
		draw_rect(Rect2(at - Vector2(10, 28), Vector2(1040, 28.0 * lines.size() + 16.0)), Color(0, 0, 0, 0.72))
		for line in lines:
			draw_string(font, at, str(line), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
			at.y += 28.0

static func phone_bar(line: Color = LEDGER_LINE, top: bool = true, pad: float = 6.0) -> StyleBoxFlat:
	## A bar from edge to edge of a phone (the dock along the foot, the strip along the top):
	## opaque, one 2 point line on its inner edge, its content clear of the corners and the home
	## bar. A bar never reaches the island's band, so its sides keep the edge's inset, not the
	## island's (E1). `pad` is the room inside it, in points.
	var box := StyleBoxFlat.new()
	box.bg_color = LEDGER_FILL
	box.border_color = line
	if top:
		box.border_width_top = int(pt(2))
	else:
		box.border_width_bottom = int(pt(2))
	box.content_margin_left = safe_edge_left + pt(pad)
	box.content_margin_right = safe_edge_right + pt(pad)
	box.content_margin_top = pt(pad)
	box.content_margin_bottom = (safe_bottom if top else 0.0) + pt(pad)
	return box

static var _glow: GradientTexture2D = null
static var _dot: GradientTexture2D = null
static var _keyword_regex: RegEx = null

static func color(key: String) -> Color:
	## A color family's hue from the pack, except Opal's: see OPAL_TONE.
	if key == DeepContent.OPAL:
		return OPAL_TONE
	var hue: String = str(DeepContent.color(key).get("hue", ""))
	return Color(hue) if not hue.is_empty() else PAPER

static func rainbow_at(t: float, saturation: float = 0.32) -> Color:
	return GemIcons.rainbow_at(t, saturation)

static func is_rainbow(color_key: String) -> bool:
	## Whether a gem color has to be drawn as all of them. Only the opals.
	return color_key == DeepContent.OPAL

static func socket_tone(socket: String, rainbow_tone: Color = MUTED) -> Color:
	## The hue a socket is drawn in: its color, the first of a two-tone socket's two, or
	## `rainbow_tone` for a Rainbow socket (its ring draws every color itself).
	if DeepContent.is_rainbow(socket):
		return rainbow_tone
	var shown: Array = DeepContent.socket_colors(socket)
	return color(str(shown[0])) if not shown.is_empty() else PAPER

static func tier_color(tier: String) -> Color:
	return TIER_colorS.get(tier, PAPER)

static func headless() -> bool:
	return DisplayServer.get_name() == "headless"

static func display_font() -> Font:
	## The one display face: Jaro (shipped with the game, SIL Open Font License), the face of
	## the store page's title, set at a display optical size with a little air between the
	## letters. A system face stands in if the file is missing. The shipped copy has its V and v
	## redrawn (licenses/Jaro-OFL.txt): the original's flat-footed V read as U ("Uictory").
	if _display == null:
		var face := FontVariation.new()
		var shipped: Variant = load("res://view/fonts/Jaro.ttf") if ResourceLoader.exists("res://view/fonts/Jaro.ttf") else null
		if shipped is Font:
			face.base_font = shipped
			face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("opsz"): 36}
		else:
			var system := SystemFont.new()
			system.font_names = PackedStringArray(["Jaro", "Impact", "Arial Black", "sans-serif"])
			system.font_weight = 700
			face.base_font = system
		face.spacing_glyph = 1
		_display = face
	return _display

## Titles this size or smaller are set in `caps_font()`: Jaro is too heavy to read at label size.
const SMALL_TITLE := 14

static func caps_font() -> Font:
	## The face for small titles and labels: Barlow Bold (shipped with the game, SIL Open Font
	## License) with its small capitals on, so lowercase reads as small capitals, with a little
	## air between them. No serif face is used anywhere (owner, November 19, 2026; was Cinzel).
	if _caps == null:
		var face := FontVariation.new()
		face.base_font = bold_font()
		face.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("smcp"): 1}
		face.spacing_glyph = 1
		_caps = face
	return _caps

static func title_font(font_size: int) -> Font:
	## The display face for a title of this size: Jaro, or Barlow small capitals once it is label-sized.
	return caps_font() if font_size <= SMALL_TITLE else display_font()

static func cut_title(parent: Node, text: String, font_size: int) -> Control:
	## The game's name drawn the way the store page draws it: Jaro in gold, cut on a shallow
	## diagonal (from two thirds down on the left to two fifths down on the right), the top
	## half slipped up and to the right, and the whole word turned 0.6 degrees back so it
	## does not seem to lean.
	var font: Font = display_font()
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var h: float = font.get_height(font_size)
	var pad: float = font_size * 0.2
	var box := Control.new()
	box.custom_minimum_size = Vector2(w + font_size * 0.12, h)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(box)
	var turn := Node2D.new()
	turn.position = Vector2(w, h) * 0.5
	turn.rotation = deg_to_rad(-0.6)
	box.add_child(turn)
	var left: float = h * 0.66
	var right: float = h * 0.40
	var halves: Array = [
		[PackedVector2Array([Vector2(-pad, -pad), Vector2(w + pad, -pad), Vector2(w + pad, right), Vector2(-pad, left)]), Vector2(0.03, -0.035) * font_size],
		[PackedVector2Array([Vector2(-pad, left), Vector2(w + pad, right), Vector2(w + pad, h + pad), Vector2(-pad, h + pad)]), Vector2.ZERO],
	]
	for half in halves:
		## Each half is the word masked by its side of the cut; the mask moves with its half.
		var mask := Polygon2D.new()
		mask.polygon = half[0]
		mask.position = -Vector2(w, h) * 0.5 + half[1]
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		mask.antialiased = true
		turn.add_child(mask)
		var word := Label.new()
		word.text = text
		word.add_theme_font_override("font", font)
		word.add_theme_font_size_override("font_size", font_size)
		word.material = gold_material(h)
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.add_child(word)
	## The cut itself: a thin bright line over the word, brightest in the middle.
	## A strip of quads rather than a Line2D, which draws nothing beside the clipping masks.
	var line := Polygon2D.new()
	var half_width: float = maxf(0.6, font_size * 0.007)
	var stops: Array = [[-0.04, 0.0], [0.25, 0.8], [0.5, 1.0], [0.75, 0.8], [1.04, 0.0]]
	var top_edge := PackedVector2Array()
	var bottom_edge := PackedVector2Array()
	var shades := PackedColorArray()
	for stop in stops:
		var at := Vector2(w * float(stop[0]), lerpf(left, right, float(stop[0])))
		top_edge.append(at - Vector2(0, half_width))
		bottom_edge.append(at + Vector2(0, half_width))
		shades.append(Color(1, 0.97, 0.85, float(stop[1])))
	bottom_edge.reverse()
	var back := shades.duplicate()
	back.reverse()
	line.polygon = top_edge + bottom_edge
	line.vertex_colors = shades + back
	line.position = -Vector2(w, h) * 0.5
	line.antialiased = true
	turn.add_child(line)
	return box

static func gold_material(height: float) -> ShaderMaterial:
	## Paints whatever it is on with the store page's gold, light at the top and deep at the
	## bottom of a box `height` tall.
	if _gold == null:
		_gold = Shader.new()
		_gold.code = """shader_type canvas_item;
uniform float height = 20.0;
varying float y;
void vertex() { y = VERTEX.y; }
void fragment() {
	float t = clamp(y / height, 0.0, 1.0);
	vec3 a = vec3(1.0, 0.945, 0.722), b = vec3(1.0, 0.843, 0.416), c = vec3(0.886, 0.698, 0.227), d = vec3(0.655, 0.490, 0.133);
	vec3 gold = t < 0.3 ? mix(a, b, t / 0.3) : (t < 0.62 ? mix(b, c, (t - 0.3) / 0.32) : mix(c, d, (t - 0.62) / 0.38));
	COLOR = vec4(gold, COLOR.a);
}"""
	var material := ShaderMaterial.new()
	material.shader = _gold
	material.set_shader_parameter("height", height)
	return material

static func release_fonts() -> void:
	## Lets go of the faces before the engine shuts down. A font kept in a static variable
	## past the end of the scene tree is freed after the text server is gone, which crashes
	## the game on its way out.
	_display = null
	_caps = null
	_gold = null
	_body = null
	_semibold = null
	_bold = null
	## The same goes for the shared textures: the glows and the drawn switches.
	_glow = null
	_dot = null
	_lean_material = null
	_halftone = null
	_poster_dots = null
	_caps_spaced = null
	_switches.clear()
	_knobs.clear()
	_shared_theme = null

static func body_font() -> Font:
	## The face everything else is set in: Barlow, shipped with the game (SIL Open Font
	## License), a little narrow so long lines fit; the engine's own face if it is missing.
	if _body == null:
		var shipped: Variant = load("res://view/fonts/Barlow-Regular.ttf") if ResourceLoader.exists("res://view/fonts/Barlow-Regular.ttf") else null
		_body = _spaced(shipped if shipped is Font else ThemeDB.fallback_font)
	return _body

static func _spaced(face: Font) -> Font:
	## One more pixel between words: Barlow's space is narrow, and before a "(" it read as none
	## ("reroll(or click it)"). The owner approved it on the hardening page (P19, November 21, 2026).
	var spaced := FontVariation.new()
	spaced.base_font = face
	spaced.spacing_space = 1
	return spaced

static func semibold_font() -> Font:
	## Barlow SemiBold, the face small text is set in: Regular's strokes are thinner than a
	## screen pixel once the window draws the game smaller, and break up into jagged bits.
	if _semibold == null:
		var shipped: Variant = load("res://view/fonts/Barlow-SemiBold.ttf") if ResourceLoader.exists("res://view/fonts/Barlow-SemiBold.ttf") else null
		_semibold = _spaced(shipped) if shipped is Font else body_font()
	return _semibold

static func bold_font() -> Font:
	## Barlow's bold, for body text that must catch the eye before anything else on the page:
	## an effect's text, a value the player is meant to read.
	if _bold == null:
		var shipped: Variant = load("res://view/fonts/Barlow-Bold.ttf") if ResourceLoader.exists("res://view/fonts/Barlow-Bold.ttf") else null
		if shipped is Font:
			_bold = shipped
		else:
			var system := SystemFont.new()
			system.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "Arial", "DejaVu Sans", "sans-serif"])
			system.font_weight = 700
			_bold = system
	return _bold

static func glow_texture() -> GradientTexture2D:
	## A soft radial light, shared by every halo, beam and 2D particle.
	if _glow == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.35, Color(1, 1, 1, 0.45))
		_glow = GradientTexture2D.new()
		_glow.gradient = gradient
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	return _glow

static func dot_texture() -> GradientTexture2D:
	## A small hard-edged dot for sparks.
	if _dot == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.6, Color(1, 1, 1, 0.9))
		_dot = GradientTexture2D.new()
		_dot.gradient = gradient
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 32
		_dot.height = 32
	return _dot

static func flat(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 8, pad: int = 12, width: int = 1) -> StyleBoxFlat:
	## The Facet look: a plate has square corners and no outline of its own. A quiet line (the
	## slate outlines the kit used to draw) is dropped; a line with a color to it (the accent, a
	## stone's own, a warning) is kept as an edge, and so is the line of a box with no fill,
	## which is all there is of it. `radius` is kept for the callers and rounds nothing.
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	var edged: bool = is_loud(border) or (bg.a < 0.05 and border.a > 0.0)
	box.set_border_width_all(width if edged else 0)
	box.set_corner_radius_all(0)
	box.set_content_margin_all(pad)
	box.anti_aliasing = true
	return box

static func is_loud(line: Color) -> bool:
	## Whether a line says something (a color, or white) rather than only edging a plate.
	if line.a < 0.5:
		return false
	return line.v >= 0.6 or line.s >= 0.6

static func facet(box: StyleBoxFlat) -> StyleBoxFlat:
	## Kept for its callers: corners are square in the Facet look and nothing is cut.
	return box

static func lean(box: StyleBoxFlat, by: float = LEAN_PLATE) -> StyleBoxFlat:
	## Leans a plate the Facet way: its top edge slid right, its foot left.
	box.skew = Vector2(by, 0.0)
	return box

static func top_bar(box: StyleBoxFlat, width: int = 2) -> StyleBoxFlat:
	## A plate that keeps a colored edge wears it heavier along the top: the Facet's color bar.
	if box.border_width_top > 0:
		box.border_width_top = maxi(width + 3, 5)
	return box

static func slab(fill: Color, line: Color, pad: int = 10, shadow: int = 3) -> StyleBoxFlat:
	## A button's plate: a leaning slab with a hard shadow under it.
	return lean(drop_shadow(flat(fill, line, 8, pad, 2), shadow), LEAN_BUTTON)

## The in-run look (docs/UI_REDO.md): opaque plates with a heavy outline and a soft drop shadow.
const LEDGER_FILL := Color("11141d")
const LEDGER_LINE := Color("2f3752")
const LEDGER_SHADOW := Color("05070c")
const LEDGER_CUT: int = 12
## How dark a plate's drop shadow is at its heart.
const DROP_ALPHA: float = 0.55

static func drop_shadow(box: StyleBoxFlat, depth: float, strength: float = DROP_ALPHA) -> StyleBoxFlat:
	## A plate's drop shadow, `depth` pixels deep: it falls mostly down, a little right, and
	## fades out over a wide feather. The engine's shadow is the box again, offset, solid inside
	## and feathered `shadow_size` wide round it, so a one-pixel feather drew a black slab and a
	## see-through fill shows the solid heart through it: only an opaque plate gets one.
	if depth <= 0.0 or box.bg_color.a < 0.95:
		box.shadow_size = 0
		return box
	## The Facet look: a hard shadow, the plate again a little down and to the right.
	box.shadow_color = Color(LEDGER_SHADOW, clampf(strength + 0.25, 0.0, 0.9))
	box.shadow_size = 1
	box.shadow_offset = Vector2(depth, depth)
	return box

static func ledger(fill: Color = LEDGER_FILL, line: Color = LEDGER_LINE, cut: int = LEDGER_CUT, pad: int = 12, width: int = 3, shadow: int = 4) -> StyleBoxFlat:
	## A Ledger plate: opaque, every corner cut straight across by `cut`, outlined `width`
	## wide, with a soft drop shadow `shadow` pixels deep.
	return lean(top_bar(drop_shadow(flat(fill, line, cut, pad, width), shadow), width))

static func capsule(control: Control, fill: Color, line: Color, width: int = 2, pad_x: int = 10, pad_y: int = 3) -> StyleBoxFlat:
	## A capsule with flat ends: its corners cut as `facet_ends` cuts a pill's, leaving a
	## facet of the height at each end rather than a point (the shape the workshop's pills
	## have). The status chips, the dock's badges and the ask's name capsule are all this.
	var box := lean(flat(fill, line, 20, pad_y, width), LEAN_STRIP)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	return box

static func ledger_button(b: Button, fill: Color = SLATE_HI, line: Color = LEDGER_LINE, pad: int = 10, text: Color = PAPER) -> Button:
	## Dresses a button in the Ledger look: chamfered, outlined, a soft shadow under it, and
	## on hover the outline lights; pressed, the fill goes to the accent.
	var normal := slab(fill, line, pad, 3)
	normal.content_margin_left = pad + 6
	normal.content_margin_right = pad + 6
	var hover := slab(fill.lightened(0.12), LINE_HI, pad, 3)
	hover.content_margin_left = pad + 6
	hover.content_margin_right = pad + 6
	var pressed := slab(ACCENT_DIM, ACCENT, pad, 1)
	pressed.content_margin_left = pad + 6
	pressed.content_margin_right = pad + 6
	var disabled := slab(Color(fill, 0.4), Color(line, 0.4), pad, 0)
	disabled.content_margin_left = pad + 6
	disabled.content_margin_right = pad + 6
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	## A disabled label reads at about 60% (owner, P10, November 21, 2026; it was 40%).
	b.add_theme_color_override("font_disabled_color", Color(text, 0.62))
	b.add_theme_color_override("icon_disabled_color", Color(text, 0.62))
	b.add_theme_font_override("font", bold_font())
	return b

static func ledger_primary(b: Button, tone: Color = ACCENT) -> Button:
	## The one call to action on a Ledger plate: filled with the accent, ink on it, the same
	## soft shadow, and no glow.
	var normal := slab(tone, tone.lightened(0.3), 10, 3)
	var hover := slab(tone.lightened(0.15), Color.WHITE, 10, 3)
	var pressed := slab(tone.darkened(0.25), tone, 10, 1)
	var disabled := slab(Color(tone.darkened(0.5), 0.5), Color(tone, 0.3), 10, 0)
	for box in [normal, hover, pressed, disabled]:
		box.content_margin_left = 18
		box.content_margin_right = 18
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(key, INK)
	## Disabled, the fill goes dark: its words go light, at about 60%, rather than ink on the
	## dark fill, which could not be read (P10, November 21, 2026).
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.62))
	b.add_theme_color_override("icon_disabled_color", Color(PAPER, 0.62))
	b.add_theme_font_override("font", bold_font())
	return b

static func end_corner(height: float) -> int:
	## The corner a capsule this tall is cut at, leaving a flat facet `END_FACET` of its height
	## at each end. A corner of half the height or more closes each end to a point, and a
	## point cuts across the mark and the digits sitting just inside it.
	return maxi(2, roundi(height * (1.0 - END_FACET) * 0.5))

static func facet_ends(control: Control, box: StyleBoxFlat) -> StyleBoxFlat:
	## Keeps a capsule's ends flat at whatever height it is laid out at: its corners are cut at
	## the radius it was given or `end_corner` of its height, whichever is smaller.
	## In the Facet look a capsule is a strip and its ends lean; nothing is cut any more.
	if is_zero_approx(box.skew.x):
		lean(box, LEAN_STRIP)
	return box

static func raised(bg: Color, border: Color, radius: int = 10, pad: int = 12, shadow: float = 0.45) -> StyleBoxFlat:
	## A panel that sits on the page, in the Ledger look (docs/UI_REDO.md): a 2 px outline and
	## a soft drop shadow. A panel meant to be a panel (nearly opaque) is made fully so; a faint
	## tint (a lit choice, a mark) keeps its own see-through fill and so casts no shadow.
	var fill: Color = bg
	if fill.a >= 0.8:
		fill.a = 1.0 if fill.a >= 0.95 else maxf(fill.a, 0.96)
	var box := flat(fill, border, radius, pad, 2)
	if shadow > 0.0:
		drop_shadow(box, clampf(float(radius) / 3.0, 2.0, 4.0), clampf(0.25 + shadow * 0.6, 0.0, 0.8))
	return lean(top_bar(box, 2))

static func button_style(bg: Color, border: Color, pad: int = 10) -> StyleBoxFlat:
	## Every button in the game: chamfered, a 2 px outline and the Ledger's soft drop shadow.
	var box := flat(bg, border, 8, pad, 2)
	box.content_margin_left = pad + 6
	box.content_margin_right = pad + 6
	box.content_margin_top = pad - 2
	box.content_margin_bottom = pad - 2
	return lean(drop_shadow(box, 3), LEAN_BUTTON)

static func focus_ring(cut: int = 10, gap: float = 4.0) -> StyleBoxFlat:
	## Where the keyboard is: a 2 px paper-white outline `gap` pixels outside the control. Gold
	## means lit or chosen everywhere in the kit (a primary button, an "on" switch, the picked
	## option), so a gold ring vanished into them; white never does. The engine only draws it
	## for keyboard and pad focus, not after a click.
	## The Poster look: 3 pixels of paper, as the mockups' `:focus-visible` outline.
	var box := flat(Color(0, 0, 0, 0), Color(PAPER, 0.95), cut, 0, 3)
	box.set_expand_margin_all(gap)
	return lean(box, LEAN_BUTTON)

static func theme(scale: float = 1.0) -> Theme:
	var t := Theme.new()
	t.default_font_size = readable(13) if phone else int(15 * scale)
	t.default_font = text_face(t.default_font_size)
	t.set_stylebox("panel", "Panel", flat(SLATE, LINE, 10, 14))
	t.set_stylebox("panel", "PanelContainer", flat(SLATE, LINE, 10, 14))
	t.set_stylebox("normal", "Button", button_style(SLATE_HI, LINE))
	t.set_stylebox("hover", "Button", button_style(LINE, LINE_HI))
	t.set_stylebox("pressed", "Button", button_style(ACCENT_DIM, ACCENT))
	t.set_stylebox("disabled", "Button", button_style(SLATE_LOW, Color(LINE, 0.5)))
	t.set_stylebox("focus", "Button", focus_ring())
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", INK)
	## About 60% of the normal text, not the dim slate that vanished on a dark button (P10,
	## November 21, 2026).
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_color("icon_normal_color", "Button", PAPER)
	t.set_color("icon_hover_color", "Button", Color.WHITE)
	t.set_color("icon_pressed_color", "Button", INK)
	t.set_color("icon_disabled_color", "Button", MUTED)
	t.set_constant("h_separation", "Button", 8)
	t.set_color("font_color", "Label", PAPER)
	t.set_stylebox("normal", "LineEdit", flat(SLATE_LOW, LINE, 8, 9))
	t.set_stylebox("focus", "LineEdit", flat(SLATE_LOW, ACCENT_DIM, 8, 9))
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_stylebox("normal", "OptionButton", button_style(SLATE_HI, LINE))
	t.set_stylebox("hover", "OptionButton", button_style(Color("252f41"), LINE_HI))
	t.set_stylebox("pressed", "OptionButton", button_style(SLATE_HI, ACCENT))
	t.set_stylebox("panel", "PopupMenu", flat(INK, LINE, 8, 6))
	t.set_stylebox("hover", "PopupMenu", flat(ACCENT_DIM, Color(0, 0, 0, 0), 6, 4))
	t.set_stylebox("panel", "TooltipPanel", ledger(LEDGER_FILL, LEDGER_LINE, 8, 9, 2, 3))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_font("font", "TooltipLabel", semibold_font())
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, flat(Color(1, 1, 1, 0.03), Color(0, 0, 0, 0), 4, 0))
		t.set_stylebox("grabber", bar, flat(Color(LINE_HI, 0.8), Color(0, 0, 0, 0), 4, 3))
		t.set_stylebox("grabber_highlight", bar, flat(ACCENT_DIM, Color(0, 0, 0, 0), 4, 3))
		t.set_stylebox("grabber_pressed", bar, flat(ACCENT, Color(0, 0, 0, 0), 4, 3))
	## The engine's slider is a hairline track with a small knob, drawn for a light page: on
	## these panels the track vanishes and all that is left is a dot nobody takes for a slider.
	## Here the track is a slate channel, the part already taken is lit gold, and the knob is
	## big enough to see and grab.
	## The Poster look (settings.png): a flat slate channel, the part taken flat gold, the knob a
	## leaning paper bar.
	var channel := flat(SLATE_HI, Color(0, 0, 0, 0), 0, 0)
	channel.content_margin_top = 5
	channel.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", channel)
	var taken := flat(GOLD, Color(0, 0, 0, 0), 0, 0)
	taken.content_margin_top = 5
	taken.content_margin_bottom = 5
	t.set_stylebox("grabber_area", "HSlider", taken)
	var taken_hot := flat(GOLD_HI, Color(0, 0, 0, 0), 0, 0)
	taken_hot.content_margin_top = 5
	taken_hot.content_margin_bottom = 5
	t.set_stylebox("grabber_area_highlight", "HSlider", taken_hot)
	t.set_icon("grabber", "HSlider", slider_knob(false))
	t.set_icon("grabber_highlight", "HSlider", slider_knob(true))
	t.set_icon("grabber_disabled", "HSlider", slider_knob(false, true))
	## The engine's own switch is drawn for a light page: off, its track is a dark grey that
	## vanishes into these panels and the setting stops looking like something to click.
	for entry in [["checked", true, false], ["unchecked", false, false], ["checked_disabled", true, true], ["unchecked_disabled", false, true],
			["checked_mirrored", true, false], ["unchecked_mirrored", false, false], ["checked_disabled_mirrored", true, true], ["unchecked_disabled_mirrored", false, true]]:
		t.set_icon(str(entry[0]), "CheckButton", switch_icon(bool(entry[1]), bool(entry[2]), str(entry[0]).ends_with("mirrored")))
	return t

static var _switches: Dictionary = {}
static var _knobs: Dictionary = {}
static var _shared_theme: Theme = null
const THEMED_GROUP: StringName = &"deep_themed"

static func shared_theme() -> Theme:
	## One theme for the whole game, built once and again only when `rescale` moves the text
	## face, so opening a sheet does not draw some forty boxes all over again.
	if _shared_theme == null:
		_shared_theme = theme()
	return _shared_theme

static func use_theme(control: Control) -> void:
	## Gives a sheet the shared theme and keeps it on the newest one after a rescale.
	control.theme = shared_theme()
	if not control.is_in_group(THEMED_GROUP):
		control.add_to_group(THEMED_GROUP)

static func slider_knob(hot: bool, disabled: bool = false) -> Texture2D:
	## A slider's knob: a round paper button ringed in gold, lit brighter under the pointer.
	## The Poster look (settings.png): a leaning paper bar with an ink edge, white under the
	## pointer; the phone's is a thumb's size.
	var key: String = "%s%s%s" % [hot, disabled, phone]
	if _knobs.has(key):
		return _knobs[key]
	var w: int = 18 if phone else 12
	var h: int = 44 if phone else 28
	var tilt: float = float(h) * 0.12
	var image := Image.create(w + int(ceilf(tilt)) + 2, h, false, Image.FORMAT_RGBA8)
	var face: Color = Color.WHITE if hot else PAPER
	for y in range(h):
		## The bar's left edge at this row: slid right toward the top.
		var left: float = 1.0 + tilt * (1.0 - (float(y) + 0.5) / float(h))
		for x in range(image.get_width()):
			var px: float = float(x) + 0.5
			var cover: float = clampf(px - left + 0.5, 0.0, 1.0) * clampf(left + float(w) - px + 0.5, 0.0, 1.0)
			if cover <= 0.0:
				continue
			var edge_in: float = minf(minf(px - left, left + float(w) - px), minf(float(y) + 0.5, float(h) - float(y) - 0.5))
			var pixel: Color = INK.lerp(face, clampf(edge_in - 1.5, 0.0, 1.0))
			pixel.a = cover * (0.5 if disabled else 1.0)
			image.set_pixel(x, y, pixel)
	var texture := ImageTexture.create_from_image(image)
	_knobs[key] = texture
	return texture

static func switch_icon(on: bool, disabled: bool = false, mirrored: bool = false) -> Texture2D:
	## A toggle's track and knob: a lit gold track with the knob at its far end when on, an
	## outlined slate track with the knob at its near end when off. Drawn once per look.
	var key: String = "%s%s%s" % [on, disabled, mirrored]
	if _switches.has(key):
		return _switches[key]
	## The phone's switch is drawn larger, a thumb's size; the desk's stays as it was.
	var w: int = 74 if phone else 46
	var h: int = 42 if phone else 26
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var radius: float = float(h) * 0.5 - 1.0
	var ends: Array = [Vector2(radius + 1.0, h * 0.5), Vector2(w - radius - 1.0, h * 0.5)]
	## The Poster look (settings.png): on, a gold track and an ink knob; off, a slate track and a
	## pale knob. No edge of a different color.
	var track: Color = GOLD if on else LINE
	var edge: Color = track
	var knob_tone: Color = INK if on else Color("a9b0c4")
	var knob_at: Vector2 = ends[1] if on != mirrored else ends[0]
	var fade: float = 0.45 if disabled else 1.0
	for y in range(h):
		for x in range(w):
			var p := Vector2(x + 0.5, y + 0.5)
			## Distance to the track's spine, so the track is a capsule with an edge 1.5 px wide.
			var along: float = clampf(p.x, ends[0].x, ends[1].x)
			var from_spine: float = p.distance_to(Vector2(along, h * 0.5))
			var cover: float = clampf(radius + 0.5 - from_spine, 0.0, 1.0)
			if cover <= 0.0:
				continue
			var inner: float = clampf(radius - 1.5 + 0.5 - from_spine, 0.0, 1.0)
			var pixel: Color = edge.lerp(track, inner)
			var knob: float = clampf(radius - 3.5 + 0.5 - p.distance_to(knob_at), 0.0, 1.0)
			pixel = pixel.lerp(knob_tone, knob)
			pixel.a = cover * fade * (pixel.a if knob <= 0.0 else 1.0)
			image.set_pixel(x, y, pixel)
	var texture := ImageTexture.create_from_image(image)
	_switches[key] = texture
	return texture

# --- builders ------------------------------------------------------------------------------

static func vbox(parent: Node, separation: int = 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box

static func hbox(parent: Node, separation: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box

static func center(parent: Node) -> CenterContainer:
	var box := CenterContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box

static func margin(parent: Node, sides: int = 16, top: int = -1) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "bottom"]:
		box.add_theme_constant_override("margin_" + side, sides)
	box.add_theme_constant_override("margin_top", sides if top < 0 else top)
	parent.add_child(box)
	return box

static func panel(parent: Node, bg: Color = SLATE, border: Color = LINE, radius: int = 10, pad: int = 14) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", flat(bg, border, radius, pad))
	parent.add_child(box)
	return box

static func card(parent: Node, border: Color = LINE, pad: int = 14, bg: Color = GLASS) -> PanelContainer:
	## A raised card: the unit every page is built from.
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", raised(bg, border, 12, pad))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	return box

## The smallest any text is set, whatever a caller asks. A page that no longer fits at this
## size is split into pages, never set smaller.
const MIN_TEXT: int = 12
## The same floor in screen pixels: a smaller window draws the whole game smaller (0.8 at
## 1280 wide), so the floor in canvas pixels rises until the smallest text still lands on at
## least this many real ones. It stops rising at MAX_TEXT_FLOOR, which is as far as the
## tightest pages can grow before they no longer fit.
const READABLE_PX: float = 12.0
const MAX_TEXT_FLOOR: int = 15
## Text drawn under this many screen pixels is set in SemiBold instead of Regular.
const SEMIBOLD_UNDER_PX: float = 13.0
## Every label, button and effect text whose size goes through `set_text_size`, so a change
## of window size can set it again (`rescale`).
const TEXT_GROUP: StringName = &"deep_text"

static var _click_regex: RegEx = null

static func phone_words(text: String) -> String:
	## The phone's words for the mouse's (board sys-touch): a tap for a click, a hold for a
	## right-click, a double-tap for a double-click. The desk's words are left as they are.
	if not phone or text.is_empty() or text.findn("click") < 0:
		return text
	var out: String = text.replace("Shift+right-click", "hold").replace("Right-click or hold", "Hold").replace("Right-click", "Hold").replace("right-click", "hold")
	out = out.replace("Double-click", "Double-tap").replace("double-click", "double-tap")
	if _click_regex == null:
		_click_regex = RegEx.new()
		_click_regex.compile("(?<![A-Za-z-])([Cc])lick(ing|ed|s)?\\b")
	var said: String = ""
	var at: int = 0
	for found in _click_regex.search_all(out):
		said += out.substr(at, found.get_start() - at)
		var ending: String = found.get_string(2)
		said += ("T" if found.get_string(1) == "C" else "t") + "ap" + {"ing": "ping", "ed": "ped", "s": "s"}.get(ending, "")
		at = found.get_end()
	return said + out.substr(at)

static func touch_words(text: String) -> String:
	## Words for the screen the game is on: a phone has no right button, so what a right-click
	## does there is done by a finger held on the thing (Tips.hold), and the words say so.
	if phone:
		return phone_words(text)
	if not DisplayServer.is_touchscreen_available():
		return text
	return text.replace("Shift+right-click", "hold").replace("Right-click or hold", "Hold").replace("Right-click", "Hold").replace("right-click", "hold")

static func min_text() -> int:
	## The smallest text, in canvas pixels, at the current window size. Large text sets it at
	## the most every page is checked to fit (tests/test_fit.gd runs there), never past it.
	## On the phone, PHONE_LEAST points.
	if phone:
		return int(PHONE_LEAST * PT)
	if text_large:
		return MAX_TEXT_FLOOR
	return clampi(ceili(READABLE_PX / maxf(text_scale, 0.01) - 0.05), MIN_TEXT, MAX_TEXT_FLOOR)

static func readable(size: int) -> int:
	## `size`, raised to the floor if it is under it. On the phone `size` is read in points,
	## and past body size it grows at half the pace (`phone_points`): a desktop title of 34
	## reads at 24 points, a heading of 19 at 16, body text of 13 at 13.
	if phone:
		return maxi(int(round(phone_points(size) * PT)), min_text())
	return maxi(size, min_text())

static func phone_points(size: float) -> float:
	## A text size as the phone sets it, in points: as asked up to 13, then half as fast.
	return size if size <= 13.0 else 13.0 + (size - 13.0) * 0.55

static func text_face(size: int) -> Font:
	## Regular for text big enough on screen, SemiBold for text that would break up.
	if phone:
		return body_font()
	return semibold_font() if float(size) * text_scale < SEMIBOLD_UNDER_PX else body_font()

static func caps_size(size: int) -> int:
	## The floor for words set in capitals (`caps_font`), which stand a cap-height tall
	## everywhere and read at two pixels less than lowercase.
	if phone:
		return maxi(int(round(phone_points(size) * PT)), min_text() - 2)
	return maxi(size, min_text() - 2)

static func set_text_size(control: Control, size: int) -> void:
	## Sets a control's text size (raised to the floor) and its face, and keeps both up to date
	## when the window changes size. A face the caller set afterwards (bold, display) is kept.
	control.set_meta(&"text_asked", size)
	if not control.is_in_group(TEXT_GROUP):
		control.add_to_group(TEXT_GROUP)
	_apply_text_size(control)

static func _apply_text_size(control: Control) -> void:
	var rich: bool = control is RichTextLabel
	var size_name: StringName = &"normal_font_size" if rich else &"font_size"
	var face_name: StringName = &"normal_font" if rich else &"font"
	## A size the caller set by hand since (a count that grows) becomes the size asked for.
	if control.has_meta(&"text_set") and control.get_theme_font_size(size_name) != int(control.get_meta(&"text_set")):
		## On the phone a size is asked for in points: one set by hand in pixels is read back as such.
		control.set_meta(&"text_asked", int(round(control.get_theme_font_size(size_name) / PT)) if phone else control.get_theme_font_size(size_name))
	var size: int = readable(int(control.get_meta(&"text_asked", MIN_TEXT)))
	control.add_theme_font_size_override(size_name, size)
	control.set_meta(&"text_set", size)
	if control.has_theme_font_override(face_name):
		var face: Font = control.get_theme_font(face_name)
		if face != body_font() and face != semibold_font():
			return
	control.add_theme_font_override(face_name, text_face(size))

static func rescale(root: Control) -> void:
	## Called when the window changes size: works out the new draw scale and, if the floor or
	## the small-text face moved with it, sets every registered text again.
	var window: Window = root.get_window()
	var canvas: Vector2 = root.get_viewport_rect().size
	if window == null or canvas.x <= 0.0 or window.size.x <= 0:
		return
	var was_floor: int = min_text()
	var was_face: Font = text_face(15)
	text_scale = float(window.size.x) / canvas.x
	if min_text() == was_floor and text_face(15) == was_face:
		return
	_retext(root)

static func _retext(root: Control) -> void:
	## A new theme, and every registered text set again at the floor as it now stands.
	_shared_theme = theme()
	root.theme = _shared_theme
	for node in root.get_tree().get_nodes_in_group(THEMED_GROUP):
		(node as Control).theme = _shared_theme
	for node in root.get_tree().get_nodes_in_group(TEXT_GROUP):
		_apply_text_size(node as Control)

static func reading(settings: Dictionary, root: Control) -> void:
	## Takes up the reading settings (Settings > Comfort): text size and color marks. Whatever
	## is on screen follows at once: the text is set again, every mark drawn again.
	## The phone sets its own text, in points: the Text size setting is the desktop's.
	var large: bool = float(settings.get("text_size", 0.0)) > 0.5 and not phone
	var marks: bool = bool(settings.get("color_marks", false))
	if marks != color_marks:
		color_marks = marks
		if root.is_inside_tree():
			root.get_tree().call_group(MARKED_GROUP, "queue_redraw")
	if large != text_large:
		text_large = large
		if root.is_inside_tree():
			_retext(root)

# --- color marks ---------------------------------------------------------------------------------

## Everything that draws a color's mark, drawn again when the setting is switched.
const MARKED_GROUP: StringName = &"deep_color_marked"
static var _mark_shapes: Dictionary = {}

static func mark_shape(color_key: String) -> PackedVector2Array:
	## A color's mark: the outline its stones are cut in (GemMesh.silhouette), flat, y down,
	## longest reach 1. Red a trilliant, Blue a princess, Green a heart, Violet a pear, Gold a
	## rose, White a round, Opal an oval: the shapes the stones already wear, so a mark on a
	## socket matches the stone that goes in it. Empty for anything that is not a color.
	if not _mark_shapes.has(color_key):
		var shape := PackedVector2Array()
		if DeepContent.color(color_key).has("cut"):
			for point in load("res://view/gems/gem_mesh.gd").silhouette(color_key):
				shape.append(Vector2(point.x, -point.y))
		_mark_shapes[color_key] = shape
	return _mark_shapes[color_key]

static func draw_color_mark(item: CanvasItem, centre: Vector2, radius: float, color_key: String, backed: bool = true, always: bool = false, alpha: float = 1.0) -> void:
	## Draws `color_key`'s mark into `item` while the marks are on (or `always`): the shape
	## filled in its hue (an opal's in every hue), on a dark disc when `backed` so it reads
	## over a stone or a lit socket.
	if not (color_marks or always):
		return
	var shape: PackedVector2Array = mark_shape(color_key)
	if shape.size() < 3:
		return
	if backed:
		item.draw_circle(centre, radius, Color(LEDGER_SHADOW, 0.92 * alpha))
		item.draw_arc(centre, radius - 0.5, 0.0, TAU, 24, Color(PAPER, 0.45 * alpha), 1.0, true)
	var reach: float = radius * (0.68 if backed else 1.0)
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var hue: Color = color(color_key).lightened(0.1)
	for index in range(shape.size()):
		points.append(centre + shape[index] * reach)
		var tone: Color = rainbow_at(float(index) / float(shape.size() - 1), 0.62) if is_rainbow(color_key) else hue
		tones.append(Color(tone, alpha))
	item.draw_polygon(points, tones)
	points.append(points[0])
	item.draw_polyline(points, Color(hue.lightened(0.45), 0.9 * alpha), 1.0, true)

class ColorMark extends Control:
	## A color's mark as a control of its own, for a legend (`always`) or a corner of something
	## colored (drawn only while the marks are on).
	var key: String = ""
	var always: bool = false
	func _init(color_key: String, edge: float, always_drawn: bool = false) -> void:
		key = color_key
		always = always_drawn
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_to_group(DeepUi.MARKED_GROUP)
	func _draw() -> void:
		DeepUi.draw_color_mark(self, size * 0.5, minf(size.x, size.y) * 0.5, key, true, always)

static func corner_mark(control: Control, color_key: String, edge: float = 16.0) -> Control:
	## A color's mark pinned to the foot of `control`'s right-hand corner, shown only while
	## the marks are on.
	var mark := ColorMark.new(color_key, edge)
	mark.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mark.offset_left = -edge
	mark.offset_top = -edge
	mark.offset_right = 0.0
	mark.offset_bottom = 0.0
	control.add_child(mark)
	return mark

# --- reach -----------------------------------------------------------------------------------------

static func reach(control: Control, grow: Vector2) -> Control:
	## Lets a small control take clicks a little past its edges (`grow` on each side) without
	## changing how it looks or where it sits: an invisible box over it that passes every
	## click, hover and tooltip on to it. Where another key's reach meets it, a press goes to
	## the nearer face (`ReachPad`), so two reaches never both answer one place.
	var old: Node = control.get_node_or_null("Reach")
	if old is ReachPad:
		(old as ReachPad).set_grow(grow)
		return old as Control
	var pad := ReachPad.new()
	pad.name = "Reach"
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.set_grow(grow)
	control.add_child(pad)
	control.add_to_group(&"finger_keys")
	return pad

static func finger_reach(control: Control, least: float = 44.0) -> Control:
	## A phone key's hit box taken to `least` points either way however small it is drawn (review
	## B1): a reach that grows with the key's own size, shared with its neighbours by distance.
	## Nothing off the phone.
	if not phone:
		return null
	var pad: ReachPad = reach(control, Vector2.ZERO) as ReachPad
	pad.least = pt(least)
	if not control.resized.is_connected(pad.fit):
		control.resized.connect(pad.fit)
	pad.fit()
	return pad

class ReachPad extends Control:
	## A key's reach past its face (`DeepUi.reach`). It answers a press only where its key's face is
	## the nearest of every key with a reach (the group `finger_keys`), so neighbours' reaches
	## split the gap between them instead of overlapping. `least`, when set, keeps the whole box at
	## least that big either way as the key changes size.
	var grow: Vector2 = Vector2.ZERO
	var least: float = 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func set_grow(value: Vector2) -> void:
		grow = value
		offset_left = -grow.x
		offset_top = -grow.y
		offset_right = grow.x
		offset_bottom = grow.y
	func fit() -> void:
		var key: Control = get_parent() as Control
		if key == null or least <= 0.0:
			return
		var face: Vector2 = key.size if key.size != Vector2.ZERO else key.get_combined_minimum_size()
		set_grow(Vector2(maxf(0.0, (least - face.x) * 0.5), maxf(0.0, (least - face.y) * 0.5)))
	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		return claims(get_global_transform() * point)
	func claims(at: Vector2) -> bool:
		## Whether a press at `at` (global) is this key's: on its face, or nearer its face than any
		## other key's that has a reach (ties to the older key).
		var key: Control = get_parent() as Control
		if key == null:
			return false
		var face: Rect2 = key.get_global_rect()
		if face.has_point(at):
			return true
		if not get_global_rect().has_point(at):
			return false
		var mine: float = DeepUi.rect_distance(face, at)
		for other in key.get_tree().get_nodes_in_group(&"finger_keys"):
			if other == key or not (other is Control) or not (other as Control).is_visible_in_tree() or (other as Control).get_viewport() != key.get_viewport():
				continue
			var theirs: float = DeepUi.rect_distance((other as Control).get_global_rect(), at)
			if theirs < mine or (theirs == mine and other.get_instance_id() < key.get_instance_id()):
				return false
		return true

static func rect_distance(rect: Rect2, at: Vector2) -> float:
	## How far a point stands from a rectangle (0 inside it).
	var dx: float = maxf(maxf(rect.position.x - at.x, 0.0), at.x - rect.end.x)
	var dy: float = maxf(maxf(rect.position.y - at.y, 0.0), at.y - rect.end.y)
	return Vector2(dx, dy).length()

static func label(parent: Node, text: String, size: int = 15, color: Color = PAPER, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = phone_words(text) if phone else text
	set_text_size(l, size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	## Centred down the label's own box. A label in a row is stretched to the row's height,
	## and text drawn from the top of that box sits a few pixels above the mark beside it —
	## which is every misaligned word on every strip and dock in the game.
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func fit_label(parent: Node, text: String, size: int, color: Color, width: float, align: int = HORIZONTAL_ALIGNMENT_CENTER, floor_size: int = MIN_TEXT) -> Label:
	## A label that steps its font down until the whole text fits `width`, so a long name is
	## smaller rather than cut off. Past the floor size (never under MIN_TEXT) it trims with an
	## ellipsis instead of going unreadable: "Lucky Se…", not a centred "ucky Sever" cut at both ends.
	var l := label(parent, text, size, color, align)
	if phone:
		## On the phone a size is asked for in points: stepped down a point at a time.
		var asked: int = size
		while asked > floor_size and readable(asked) > min_text() and text_face(readable(asked)).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, readable(asked)).x > width:
			asked -= 1
		set_text_size(l, asked)
		l.custom_minimum_size.x = width
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		return l
	var fitted: int = readable(size)
	var least: int = readable(floor_size)
	while fitted > least and text_face(fitted).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
		fitted -= 1
	set_text_size(l, fitted)
	l.custom_minimum_size.x = width
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

static func name_label(parent: Node, text: String, size: int, color: Color, width: float, keep_two: bool = false) -> Label:
	## A name stepped down to fit `width` as `fit_label` does, but where even its floor is too
	## wide it goes on to a second line instead of being trimmed ("Pebble raw", not "Pebble r…";
	## November 9, 2026). `keep_two` keeps two lines' room either way, so a grid stays level.
	var l := fit_label(parent, text, size, color, width)
	var font: Font = l.get_theme_font("font")
	var px: int = l.get_theme_font_size("font_size")
	var lines: int = 1
	if font != null and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		l.clip_text = false
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		lines = 2
	if keep_two:
		lines = 2
	l.custom_minimum_size.y = ceilf(l.get_line_height() * float(lines) + float(l.get_theme_constant("line_spacing")) * float(lines - 1))
	return l

static func skill_name(stone: Dictionary) -> String:
	## Just the skill ("Strike"): the grade words are drawn as marks on the picture instead.
	if DeepStone.is_geode(stone):
		return DeepStone.raw_name(stone)
	if not bool(stone.get("appraised", false)):
		return "%s raw" % DeepStone.size_name(int(stone.get("carat", 1)))
	if DeepStone.is_birthstone(stone):
		return str(stone.get("name", "Birthstone"))
	return str(DeepStone.skill_of(stone).get("name", stone.get("skill", "stone")))

static func wrap(parent: Node, text: String, size: int = 13, color: Color = MUTED, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0) -> Label:
	var l := label(parent, text, size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	return l

static func _keyword_pattern() -> RegEx:
	if _keyword_regex == null:
		_keyword_regex = RegEx.new()
		_keyword_regex.compile("(?i)\\b(%s)\\w*" % "|".join(EFFECT_KEYWORDS.keys() + KEYWORD_HINTS.keys()))
	return _keyword_regex

static func push_effect_text(rtl: RichTextLabel, text: String) -> void:
	## Writes `text` into an already-open RichTextLabel, coloring damage/block/heal/poison/
	## ore/resonance stems (see EFFECT_KEYWORDS) as it goes — Resonance also gets its mark
	## inline — and leaving everything else at whatever color the caller already pushed.
	## Splits the work from `effect_text()` below so a caller that wants to keep writing to
	## the label after (a multiplier, a badge) can.
	var cursor: int = 0
	for m in _keyword_pattern().search_all(text):
		if m.get_start() > cursor:
			rtl.add_text(text.substr(cursor, m.get_start() - cursor))
		var word: String = m.get_string()
		var stem: String = word.to_lower()
		var entry: Dictionary = {}
		for key in EFFECT_KEYWORDS:
			if stem.begins_with(key):
				entry = EFFECT_KEYWORDS[key]
				break
		var hint: String = ""
		for key in KEYWORD_HINTS:
			if stem.begins_with(key):
				hint = str(KEYWORD_HINTS[key])
				break
		if not hint.is_empty():
			rtl.push_hint(hint)
		var tone: Color = entry.get("color", INFO if not hint.is_empty() else PAPER)
		if bool(entry.get("rainbow", false)):
			var span: int = maxi(1, word.length() - 1)
			for i in range(word.length()):
				rtl.push_color(rainbow_at(float(i) / float(span)))
				rtl.add_text(word[i])
				rtl.pop()
		else:
			rtl.push_color(tone)
			rtl.add_text(word)
			rtl.pop()
		var icon: String = str(entry.get("icon", ""))
		if not icon.is_empty():
			rtl.add_text(" ")
			rtl.add_image(GemIcons.texture(icon, GemIcons.baked_size(14.0)), 13, 13, tone)
		if not hint.is_empty():
			rtl.pop()
		cursor = m.get_end()
	if cursor < text.length():
		rtl.add_text(text.substr(cursor))

static func effect_text(parent: Node, text: String, size: int = 13, color: Color = PAPER, bold: bool = false, width: float = 0.0) -> RichTextLabel:
	## A `wrap()` for a skill's own effect text, with its keywords picked out in color.
	var rtl := RichTextLabel.new()
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if width > 0.0:
		rtl.custom_minimum_size.x = width
	set_text_size(rtl, size)
	if bold:
		rtl.push_font(bold_font())
	rtl.push_color(color)
	push_effect_text(rtl, text)
	rtl.pop_all()
	parent.add_child(rtl)
	## A finger has no hover: held on a keyword, the words say what it means (Tips.word_hold).
	if phone or DisplayServer.is_touchscreen_available():
		load("res://view/ui/tips.gd").word_hold(rtl)
	return rtl

static func cap_row(row: HBoxContainer, most: float) -> void:
	## Holds a row of words (a toast, a line of marks and words) to `most` pixels across: past it,
	## its longest words wrap onto more lines instead of running off the screen (November 10,
	## 2026: the well's long answer ran past both edges of the phone).
	var excess: float = row.get_combined_minimum_size().x - most
	if excess <= 0.0:
		return
	var widest: Label = null
	for child in row.get_children():
		if child is Label and (widest == null or (child as Label).get_combined_minimum_size().x > widest.get_combined_minimum_size().x):
			widest = child as Label
	if widest == null:
		return
	var across: float = widest.get_combined_minimum_size().x
	widest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	widest.custom_minimum_size.x = maxf(80.0, across - excess)

static func toast_width() -> float:
	## The widest a toast stands: well inside the screen, the phone's safe edges kept.
	var tree := Engine.get_main_loop() as SceneTree
	var across: float = tree.root.get_visible_rect().size.x if tree != null and tree.root != null else 1600.0
	return minf(pt(560) if phone else 820.0, across - safe_left - safe_right - pt(40))

static func title(parent: Node, text: String, size: int = 26, color: Color = PAPER, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	## A display-face title with a soft shadow, for the name of a place or a moment.
	var l := label(parent, text, size, color, align)
	l.add_theme_font_override("font", title_font(size))
	if size <= SMALL_TITLE:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_offset_x", 0)
		return l
	## The Facet look: the display face leans, over a hard shadow set down and to the right.
	return name_look(l, size, Color(0.02, 0.03, 0.06, 0.9))

static func heading(parent: Node, text: String, size: int = 13, color: Color = ACCENT) -> Label:
	var l := label(parent, text.to_upper(), size, color)
	l.add_theme_font_override("font", title_font(size))
	l.add_theme_constant_override("line_spacing", 0)
	return l

static func section(parent: Node, glyph: String, text: String, color: Color = ACCENT, size: int = 14) -> HBoxContainer:
	## A section header: its mark, its name in capitals, and a rule running out to the edge.
	## Mark, name and rule all take only the height they need and centre on the row, so the
	## three line up on one another whatever font metrics the name's face brings with it.
	var row := hbox(parent, gap_px(8))
	if not glyph.is_empty():
		icon(row, glyph, glyph_px(size, 4), color).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := heading(row, text, size, color)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := ColorRect.new()
	line.color = Color(color, 0.25)
	line.custom_minimum_size = Vector2(20, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	return row

static func icon(parent: Node, glyph: String, size: float = 18.0, tint: Color = PAPER, tooltip: String = "", rainbow: bool = false) -> TextureRect:
	return GemIcons.glyph(parent, glyph, size, tint, tooltip, rainbow)

static func rainbow_word(parent: Node, text: String, size: int = 13, saturation: float = 0.42) -> HBoxContainer:
	## A word no single color can carry, set letter by letter off the wheel. One label a
	## letter rather than one rich label: a RichTextLabel in a row of sized siblings needs
	## a width told to it or it draws nothing at all, and a word this short would rather
	## lose a little kerning than its existence.
	var row := hbox(parent, 0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var span: int = maxi(1, text.length() - 1)
	for i in range(text.length()):
		var letter := label(row, text[i], size, rainbow_at(float(i) / float(span), saturation))
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row

static func shimmer_word(parent: Node, text: String, size: int = 13) -> HBoxContainer:
	## The one word written in moving gold and every color: Transcendent, the rarity no roll
	## gives. The letters chase a slow sweep along the word, so it reads alive even standing still.
	var row := Shimmer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	for i in range(text.length()):
		var letter := label(row, text[i], size, TRANSCENDENT_TONE)
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.paint(0.0)
	return row

static func stat(parent: Node, glyph: String, text: String, color: Color = PAPER, size: int = 15, tooltip: String = "", rainbow: bool = false) -> HBoxContainer:
	## A mark and a number, read as one thing: the way every quantity is shown.
	var row := hbox(parent, maxi(3, size / 4) * (2 if phone else 1))
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.tooltip_text = tooltip
	var mark := icon(row, glyph, glyph_px(size, 3), color, tooltip, rainbow)
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
	if rainbow:
		## Never named "Value": that name means a Label something rewrites in place, and a
		## word set letter by letter is a row of them.
		rainbow_word(row, text, size)
		return row
	if text.is_empty():
		## A mark with no number beside it yet: no gap after it and nothing pushing it over,
		## or it sits off-centre in whatever holds it. The label itself stays, empty and of
		## no width, because a row whose number is written later looks it up by name.
		row.add_theme_constant_override("separation", 0)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
	var value := label(row, text, size, color)
	value.name = "Value"
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row

static func pill(parent: Node, glyph: String, text: String, color: Color, size: int = 13, tooltip: String = "", rainbow: bool = false) -> PanelContainer:
	## A stat in a faceted capsule, for headers and strips.
	var box := PanelContainer.new()
	## The outline is mixed down onto the dark rather than laid over it at less than full
	## alpha: where a capsule's ends turn, the ring doubles back on itself inside one pixel
	## and a see-through outline reads heavier there than it does down the sides.
	## Its ends are cut flat (`facet_ends`) rather than to a point, which bit into the mark
	## and the last digit; a short pill takes a smaller corner still and roomier sides.
	var short: bool = not rainbow and text.length() <= 3
	var style := flat(SLATE_LOW.lerp(color, 0.17), Color(0, 0, 0, 0), 8 if short else 20, 5)
	facet_ends(box, style)
	## A pill with nothing but a mark in it is padded evenly, so the mark sits in its middle.
	style.content_margin_left = 9 if not text.is_empty() or rainbow else 8
	style.content_margin_right = 11 if not text.is_empty() or rainbow else 8
	if short:
		style.content_margin_left = 8 if text.is_empty() else 10
		style.content_margin_right = 8 if text.is_empty() else 10
		style.content_margin_top = 6
		style.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = tooltip
	parent.add_child(box)
	stat(box, glyph, text, color, size, tooltip, rainbow)
	return box

static func you_badge(parent: Node) -> PanelContainer:
	## "YOU" in a small gold capsule beside a name, as the seat tabs mark their own: a
	## "(you)" after the name ran into it in the bold face ("Player(you)").
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", capsule(badge, ACCENT, ACCENT, 1, 7, 0))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(badge)
	var you := label(badge, "YOU", 10, INK)
	you.add_theme_font_override("font", caps_font())
	return badge

static func button(parent: Node, text: String, callback: Callable = Callable(), size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	set_text_size(b, size)
	## On the phone no button is under a finger's least either way (tests/test_fit_phone.gd);
	## a caller's own size, set after, stands over it.
	if phone:
		b.custom_minimum_size = Vector2(pt(FINGER_LEAST), pt(FINGER_LEAST))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void: DeepAudio.play(str(b.get_meta("sound", "ui_tap"))))
	if callback.is_valid():
		b.pressed.connect(callback)
	parent.add_child(b)
	juice(b)
	return b

static func voice(control: Control, sound: String) -> Control:
	## What this control says when it is pressed. Everything says `ui_tap` unless told otherwise.
	control.set_meta("sound", sound)
	return control

static func icon_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), size: int = 15, tint: Color = PAPER, rainbow: bool = false) -> Button:
	## A button that says what it does with a mark as well as a word. A rainbow mark
	## carries its own color, so the tint above it has to be white or it flattens.
	var b := button(parent, text, callback, size)
	var edge: float = glyph_px(size, 5)
	b.icon = GemIcons.texture(glyph, GemIcons.baked_size(edge * 1.5), rainbow)
	b.add_theme_constant_override("icon_max_width", int(edge))
	b.add_theme_color_override("icon_normal_color", Color.WHITE if rainbow else tint)
	b.add_theme_color_override("icon_hover_color", Color.WHITE if rainbow else tint.lightened(0.25))
	b.expand_icon = false
	return b

static func gear_button(parent: Node, callback: Callable) -> Button:
	## The way into the game menu, for anyone who does not know about Esc.
	var b := icon_button(parent, "gear", "", callback, 17, MUTED)
	b.set_meta("sound", "ui_open")
	b.tooltip_text = "Menu (Esc)"
	b.add_theme_stylebox_override("normal", button_style(Color(0, 0, 0, 0), Color(LINE, 0.7), 8))
	## On the phone the Icon tier (review B1): 28 points drawn, reaching to 44.
	b.custom_minimum_size = Vector2(pt(PHONE_ICON), pt(PHONE_ICON)) if phone else Vector2(42, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	finger_reach(b)
	return b

static func primary(parent: Node, glyph: String, text: String, callback: Callable = Callable(), size: int = 17, tone: Color = GO) -> Button:
	## The one call to action on a page. The Poster look (November 27, 2026): green by default (the
	## owner: one green main action a screen; it was the gold accent), flat, a hard shadow in its
	## tone's shade; under the pointer its face lifts LIFT off the shadow and the words go with it,
	## pressed it sinks onto it. A tone passed in still wins. For the mockups' big leaning capitals
	## use `go_button`.
	## On the phone the Primary tier (review B1): 32 points tall, 14 point words at most.
	if phone:
		size = mini(size, PHONE_PRIMARY_TEXT)
	var b := icon_button(parent, glyph, text, callback, size, INK)
	b.set_meta("sound", "ui_confirm")
	if phone:
		b.custom_minimum_size.y = pt(PHONE_PRIMARY_TALL)
		finger_reach(b)
	if size > SMALL_TITLE:
		b.add_theme_font_override("font", display_font())
	var shade: Color = family(tone).shadow
	var face := func(fill: Color, shift: float, depth: float) -> StyleBoxFlat:
		var box := button_style(fill, Color(0, 0, 0, 0), 14)
		box.shadow_color = shade
		box.shadow_size = 1 if depth > 0.0 else 0
		box.shadow_offset = Vector2(depth, depth) - Vector2(shift, shift)
		## The face moves by `shift` (up and left when negative) and the words with it; the shadow stays.
		box.expand_margin_left = -shift
		box.expand_margin_right = shift
		box.expand_margin_top = -shift
		box.expand_margin_bottom = shift
		box.content_margin_left += shift
		box.content_margin_right -= shift
		box.content_margin_top += shift
		box.content_margin_bottom -= shift
		return box
	var normal: StyleBoxFlat = face.call(tone, 0.0, 6.0)
	var hover: StyleBoxFlat = face.call(tone.lightened(0.08), -LIFT, 6.0)
	var pressed: StyleBoxFlat = face.call(tone.darkened(0.08), 4.0, 6.0)
	var disabled := button_style(Color(tone.darkened(0.6), 0.6), Color(tone, 0.25), 14)
	disabled.shadow_size = 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(key, INK)
	## Disabled, the fill goes dark: light words at about 60%, not ink on it ("Ride up · 32",
	## "Sign the contract" could not be read; P10, November 21, 2026).
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.62))
	b.add_theme_color_override("icon_disabled_color", Color(PAPER, 0.62))
	return b

## A button that sells something: its own fill, never the accent, so the coin on it reads.
const TRADE := Color("b99cff")

static func coin_safe(tone: Color, instead: Color = INFO) -> Color:
	## A fill a coin can sit on: any tone but a yellow one (the accent, a Peerless gold), which
	## the coin would melt into.
	var yellow: bool = tone.s > 0.35 and tone.h > 0.09 and tone.h < 0.19
	return instead if yellow else tone

static func price_chip(parent: Node, sum: String, size: int = 13, tone: Color = ACCENT_HI, boxed: bool = true, glyph: String = "coin") -> PanelContainer:
	## A sum of gold as every button shows one: the coin, then the number. Gold is never written
	## out as a word on a button. `boxed` sets it in a dark capsule (no outline) for a fill that
	## is not the button's own; on a button it is bare and takes the button's text color. A sum
	## of pyrite is the same tag with the nugget (`glyph` "ore") in place of the coin.
	var chip := PanelContainer.new()
	var style := facet_ends(chip, flat(Color(INK, 0.62) if boxed else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 0))
	style.content_margin_left = 6
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.name = "Price"
	parent.add_child(chip)
	var row := stat(chip, glyph, sum, tone, size)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in row.get_children():
		(part as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return chip

static func priced(b: Button, sum: String, size: int = -1, glyph: String = "coin") -> Button:
	## Sets a price tag (`price_chip`) at the right end of a button built with its own mark and
	## words, and widens the button's right margin to make room for it. The tag dims with the
	## button when it is disabled. `sum` is the number as shown: "240", or "+38" for a payout.
	tap_only(b)
	var words_row: Node = b.get_node_or_null("Words")
	if words_row is HBoxContainer and words_row.get_node_or_null("Word") is Label:
		## A Poster button (go_button, menu_button) draws none of its own text: its words are a row
		## of their own riding the face. The tag joins that row after the words, in their color,
		## and follows them when the button is disabled (the tag read from the button's own text
		## color was invisible: verify-a, November 30, 2026; the Market's go_price did this first).
		var word: Label = words_row.get_node("Word")
		var asked: int = size if size > 0 else maxi(12, roundi(float(word.get_meta(&"text_asked", 30)) * 0.88))
		gap(words_row, gap_px(6))
		var coin := icon(words_row, glyph, glyph_px(asked, 0), word.get_theme_color("font_color"))
		coin.name = "PriceMark"
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said := label(words_row, sum, asked, word.get_theme_color("font_color"))
		said.name = "Price"
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		said.add_theme_font_override("font", bold_font())
		if not headless():
			said.material = lean_material()
		b.draw.connect(func() -> void:
			var tone: Color = word.get_theme_color("font_color")
			if said.get_theme_color("font_color") != tone:
				said.add_theme_color_override("font_color", tone)
				coin.modulate = tone)
		return b
	var font_size: int = size if size > 0 else ((int(b.get_meta(&"text_asked", 15)) - 2) if phone else readable(b.get_theme_font_size("font_size") - 2))
	var chip := price_chip(b, sum, font_size, b.get_theme_color("font_color"), false, glyph)
	var gap: float = 10.0
	var room: float = chip.get_combined_minimum_size().x + gap
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var box: StyleBox = b.get_theme_stylebox(state)
		if box == null:
			continue
		var wider: StyleBox = box.duplicate()
		wider.content_margin_right = maxf(0.0, box.get_margin(SIDE_RIGHT)) + room
		b.add_theme_stylebox_override(state, wider)
	## Also run on every draw of the button, since that is the one thing a change to
	## `disabled` is sure to cause; nothing is set that has not changed.
	var place := func() -> void:
		var want: Vector2 = chip.get_combined_minimum_size()
		var at := Vector2(b.size.x - want.x - gap, (b.size.y - want.y) * 0.5).round()
		if chip.size != want:
			chip.size = want
		if chip.position != at:
			chip.position = at
		var alpha: float = 0.5 if b.disabled else 1.0
		if chip.modulate.a != alpha:
			chip.modulate.a = alpha
	b.resized.connect(place)
	b.draw.connect(place)
	chip.minimum_size_changed.connect(place)
	place.call()
	return b

static func tap_only(b: Button) -> void:
	## A key with a price on it (every `priced` one, and any other key that spends) pays on a
	## finger's tap only: a hold brings up what it says (its plate, Tips) and its lift pays
	## nothing (holding "Light the way" spent 10 pyrite, December 5, 2026). What is connected to
	## `pressed` by then (the key's own action, its sound) runs only for a press shorter than
	## the hold. The desk's mouse is not held to it.
	if bool(b.get_meta(&"tap_only", false)) or not (phone or DisplayServer.is_touchscreen_available()):
		return
	b.set_meta(&"tap_only", true)
	var tips: GDScript = load("res://view/ui/tips.gd")
	if not bool(b.get_meta("tip_wired", false)):
		tips.hold(b, Callable())
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			b.set_meta(&"tap_down" if (event as InputEventMouseButton).pressed else &"tap_up", Time.get_ticks_msec()))
	var hold_ms: int = roundi(float(tips.LONG_PRESS) * 1000.0)
	for link in b.pressed.get_connections():
		var call: Callable = link.callable
		b.pressed.disconnect(call)
		b.pressed.connect(func() -> void:
			var up: int = int(b.get_meta(&"tap_up", -100000))
			var held: bool = Time.get_ticks_msec() - up < 120 and up - int(b.get_meta(&"tap_down", up)) >= hold_ms
			if not held and call.is_valid():
				call.call(), int(link.flags) & ~CONNECT_ONE_SHOT)

static func choice_card(parent: Node, tone: Color, callback: Callable, pad: int = 16) -> PanelContainer:
	## An option that is a whole card rather than a card with a button on it: it lights in its
	## tone under the pointer, dips on press and acts on release. What goes inside should
	## let the mouse through (labels and containers do).
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", raised(GLASS, Color(tone, 0.4), 12, pad))
	parent.add_child(box)
	make_choice(box, tone, callback)
	return box

static func make_choice(box: PanelContainer, tone: Color, callback: Callable) -> void:
	## Turns a card already built (a stone's card, say) into a choice card, keeping its own
	## look at rest.
	var rest: StyleBox = box.get_theme_stylebox("panel")
	## Lit in place, with the resting box's own margins: a Poster card swapped for a generic box
	## lost its colored head band and grew by the new box's margins, so the whole page jumped
	## ~16 px under the pointer (UI audit, December 9, 2026: the pick stake's stones, the
	## landing's appraise cards). The ring is drawn outside the face and changes no size.
	var lit: StyleBox
	if rest is PosterBox:
		var poster: PosterBox = rest.duplicate()
		poster.fill = poster.fill.lerp(Color(tone, poster.fill.a), 0.14)
		poster.line = tone.lightened(0.25)
		poster.ring = 3.0
		poster.ring_gap = 2.0
		lit = poster
	elif rest is StyleBoxFlat:
		var flat: StyleBoxFlat = rest.duplicate()
		## A wider border must not grow the box: keep the content margins it rests with.
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			flat.set_content_margin(side, rest.get_margin(side))
		flat.bg_color = flat.bg_color.lerp(Color(tone, flat.bg_color.a), 0.14)
		flat.border_color = tone.lightened(0.25)
		flat.set_border_width_all(3)
		lit = flat
	else:
		var glass: StyleBoxFlat = raised(GLASS, tone, 12, 16)
		glass.bg_color = glass.bg_color.lerp(Color(tone, glass.bg_color.a), 0.14)
		glass.border_color = tone.lightened(0.25)
		glass.set_border_width_all(3)
		lit = glass
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.focus_mode = Control.FOCUS_ALL
	box.set_meta("choice", true)
	juice(box, 1.03)
	var light := func(on: bool) -> void:
		box.add_theme_stylebox_override("panel", lit if on and not bool(box.get_meta("disabled", false)) else rest)
	box.mouse_entered.connect(light.bind(true))
	box.mouse_exited.connect(light.bind(false))
	box.focus_entered.connect(light.bind(true))
	box.focus_exited.connect(light.bind(false))
	var act := func() -> void:
		if bool(box.get_meta("disabled", false)):
			return
		DeepAudio.play("ui_confirm")
		callback.call()
	box.gui_input.connect(func(event: InputEvent) -> void:
		if bool(box.get_meta("disabled", false)):
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			box.accept_event()
			var tween := box.create_tween()
			tween.tween_property(box, "scale", Vector2.ONE * (0.97 if event.pressed else 1.03), 0.06 if event.pressed else 0.1)
			if not event.pressed and Rect2(Vector2.ZERO, box.size).has_point(event.position):
				act.call()
		elif event.is_action_pressed("ui_accept"):
			box.accept_event()
			act.call())

static func disable_choice(box: Control) -> void:
	## A choice card with nothing it could be done to: shown, but dimmed and deaf.
	box.set_meta("disabled", true)
	box.mouse_default_cursor_shape = Control.CURSOR_ARROW
	box.focus_mode = Control.FOCUS_NONE
	## Dimmed through self and children rather than `modulate`, which an entrance tween owns.
	## The plate is darkened rather than made see-through: a shrine's mark behind it showed
	## through a dimmed card (November 9, 2026).
	box.self_modulate = Color(0.62, 0.62, 0.66, 1.0)
	for child in box.get_children():
		if child is CanvasItem:
			(child as CanvasItem).modulate.a = 0.55

## Every corner key's one size (review B3, December 3, 2026): the phone's in points (the Primary
## tier's height, B1), the desk's in canvas pixels.
const WAY_OUT_PHONE := Vector2(150, 32)
const WAY_OUT_SIZE := Vector2(240, 50)

static func way_out(text: String, callback: Callable, back: bool = false, tip: String = "", glyph: String = "", go: bool = false, sized: bool = true) -> Button:
	## The way out of a page (the owner's pick, November 9, 2026, docs/UI_REDO.md): a key with
	## its words on it, for a corner of the room rather than the end of a row of choices. On,
	## it is an arch (the tunnel) and an arrow that steps on under the pointer; back, an arrow
	## back, a lantern (the landing) and, on the desk, the Esc that does the same. Not the
	## pager's bare chevrons, so it never reads as another page turn. `tip` is said on hover:
	## the whole of a way back whose key only says "Back". `glyph` stands in for the lantern or
	## the arch where the way leads somewhere else (the workshop's pages back to their tab).
	## `go` is the key for going on once a choice is made (the spoils' Onward): the same key in
	## the go color, nothing else changed (B3).
	var b := Button.new()
	b.name = "WayOut"
	b.set_meta("way_out", text)
	b.set_meta("back", back)
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	## Lit at rest: the slate key every button is cut as, its outline a step brighter than a
	## card's, and brighter again under the pointer.
	var ink: Color = INK if go else PAPER
	var mark_tone: Color = INK if go else ORE
	var arrow_tone: Color = INK if go else MUTED
	if go:
		b.set_meta(&"go", true)
		ledger_button(b, GO, GO_HI, 0, INK)
		b.add_theme_stylebox_override("hover", slab(GO.lightened(0.1), GO_HI, 0, 3))
	else:
		ledger_button(b, SLATE_HI, LINE_HI, 0)
		b.add_theme_stylebox_override("hover", slab(SLATE_HI.lightened(0.14), WAY_OUT_LIT, 0, 3))
	b.add_theme_stylebox_override("focus", focus_ring(8))
	var row := HBoxContainer.new()
	row.name = "Words"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(pt(4)) if phone else 9)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(row)
	## The arrow stands in a slot of its own, so it can step on and back without the row
	## moving under it.
	var edge: float = pt(12) if phone else 15.0
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(edge, edge)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var arrow := _way_mark("prev" if back else "next", edge, arrow_tone)
	slot.add_child(arrow)
	var mark := _way_mark(glyph if not glyph.is_empty() else ("lantern" if back else "arch"), pt(17) if phone else 24.0, mark_tone)
	if back:
		row.add_child(slot)
		row.add_child(mark)
	else:
		row.add_child(mark)
	var words := label(row, text, 13 if phone else 17, ink)
	words.add_theme_font_override("font", bold_font())
	if not back:
		row.add_child(slot)
	elif not phone:
		## Esc goes back to the landing as this does (descent_screen.gd `_unhandled_key_input`).
		var cap := PanelContainer.new()
		var cap_style := flat(Color(0, 0, 0, 0), DIM, 4, 0, 2)
		cap_style.border_width_bottom = 3
		cap_style.content_margin_left = 6
		cap_style.content_margin_right = 6
		cap_style.content_margin_top = 1
		cap_style.content_margin_bottom = 0
		cap.add_theme_stylebox_override("panel", cap_style)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cap)
		label(cap, "Esc", 12, MUTED.lightened(0.15))
	## One size for every corner key (review B3, December 3, 2026): WAY_OUT_SIZE (the phone's in
	## points), whatever it says, so a corner never changes width when its key does (Skip to
	## Onward). Words too long for it step down to the floor, then end in an ellipsis (the whole
	## of them on the hold and the tooltip). On the phone it is drawn at the Primary tier's
	## height and reaches to 44 points (B1).
	var key_size: Vector2 = Vector2(pt(WAY_OUT_PHONE.x), pt(WAY_OUT_PHONE.y)) if phone else WAY_OUT_SIZE
	if tip.is_empty():
		b.tooltip_text = text
	var asked_size: int = 13 if phone else 17
	var least_size: int = PHONE_LEAST if phone else MIN_TEXT
	var pad: float = pt(8) if phone else 16.0
	var others: float = 0.0
	var parts: int = 0
	for part in row.get_children():
		if part != words:
			others += (part as Control).get_combined_minimum_size().x
			parts += 1
	others += float(row.get_theme_constant("separation")) * float(parts) + pad * 2.0
	var room: float = key_size.x - others
	var face: Font = bold_font()
	while asked_size > least_size and face.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, readable(asked_size)).x > room:
		asked_size -= 1
	set_text_size(words, asked_size)
	if face.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, readable(asked_size)).x > room:
		words.clip_text = true
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.custom_minimum_size.x = maxf(0.0, room)
	if not sized:
		## A way back at the top of a workshop page is not a corner key: as wide as it says.
		key_size.x = minf(key_size.x, ceilf(others + face.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, readable(asked_size)).x))
	b.custom_minimum_size = key_size
	if phone:
		finger_reach(b)
	b.pressed.connect(func() -> void: DeepAudio.play(str(b.get_meta("sound", "ui_back" if back else "ui_tap"))))
	if callback.is_valid():
		b.pressed.connect(callback)
	juice(b, 1.04)
	## Under the pointer the marks light and the arrow keeps stepping the way it would take you.
	var nudge: Array = [null]
	b.mouse_entered.connect(func() -> void:
		arrow.modulate = INK if go else PAPER
		mark.modulate = INK if go else ORE.lightened(0.3)
		if headless():
			return
		var tween := arrow.create_tween().set_loops()
		tween.tween_property(arrow, "position:x", -5.0 if back else 5.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(arrow, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		nudge[0] = tween)
	b.mouse_exited.connect(func() -> void:
		arrow.modulate = arrow_tone
		mark.modulate = mark_tone
		if nudge[0] != null and (nudge[0] as Tween).is_valid():
			(nudge[0] as Tween).kill()
		nudge[0] = null
		arrow.position.x = 0.0)
	return b

static func _way_mark(glyph: String, edge: float, tint: Color) -> TextureRect:
	## One of a way-out key's marks: white, tinted by its modulate so hover can light it.
	var mark := TextureRect.new()
	mark.texture = GemIcons.texture(glyph, GemIcons.baked_size(edge * 1.5))
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size = Vector2(edge, edge)
	mark.size = Vector2(edge, edge)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.modulate = tint
	return mark

static func tab_button(parent: Node, glyph: String, text: String, active: bool, callback: Callable, size: int = 14, badge: int = 0, rainbow: bool = false) -> Button:
	## A tab: plain at rest, and when it is the one open, a faint gold wash over a gold rule
	## along its foot, the facet's way of marking a choice.
	var b := icon_button(parent, glyph, text, callback, size, INK if active else MUTED, rainbow)
	b.set_meta("sound", "ui_tab")
	## Which tab of its row is open, for a sideways flick to turn to the next (Swipe.turn_tabs).
	b.set_meta("tab_on", active)
	## The Poster look (the mockups' `.§-tab`): a leaning slate strip with muted words, lit under
	## the pointer; the open tab paper with ink words. No shadow.
	var tab_style := func(fill: Color) -> StyleBoxFlat:
		var box := lean(flat(fill, Color(0, 0, 0, 0), 0, 10), LEAN_BUTTON)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		return box
	if active:
		var on: StyleBoxFlat = tab_style.call(PAPER)
		b.add_theme_stylebox_override("normal", on)
		b.add_theme_stylebox_override("hover", on)
		b.add_theme_stylebox_override("pressed", on)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(key, INK)
	else:
		b.add_theme_stylebox_override("normal", tab_style.call(SLATE))
		b.add_theme_stylebox_override("hover", tab_style.call(LINE))
		b.add_theme_stylebox_override("pressed", tab_style.call(LINE))
		b.add_theme_color_override("font_color", MUTED)
		b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_stylebox_override("disabled", tab_style.call(Color(SLATE, 0.6)))
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	if badge > 0:
		## The count: a round violet badge at the tab's right end (`count_badge`), room made for it.
		## A tab's badge is the compact one, and it sits in the tab's own right padding, so a tab
		## with a count is no wider than it was with "Name  3" in its words (tests/test_fit.gd).
		var pip := count_badge(b, 0, Color(0, 0, 0, 0), "")
		pip.ratio = 1.3
		pip.set_count(badge)
		pip.name = "Count"
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_meta("count", badge)
		var room: float = pip.custom_minimum_size.x - 4.0
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			var box: StyleBox = b.get_theme_stylebox(state)
			if box == null:
				continue
			var wider: StyleBox = box.duplicate()
			wider.content_margin_right = maxf(0.0, box.get_margin(SIDE_RIGHT)) + room
			b.add_theme_stylebox_override(state, wider)
		var place := func() -> void:
			var want: Vector2 = pip.custom_minimum_size
			var at := Vector2(b.size.x - want.x - 6.0, (b.size.y - want.y) * 0.5).round()
			if pip.size != want:
				pip.size = want
			if pip.position != at:
				pip.position = at
		b.resized.connect(place)
		place.call()
	return b

## The haul is kept in three tabs: stones read and ready to set, stones still in their rock,
## and Geodes, which only the workshop can crack. [key, name, glyph, what it holds].
const HAUL_TABS: Array = [["gems", "Appraised", "gem", "Appraised stones, ready to set"],
	["raw", "Raw", "pick", "Stones still in their rock: appraise them at a stall or a landing"],
	["geodes", "Geodes", "geode", "Sealed Geodes: only the workshop can crack them"]]

static func haul_tab(stone: Dictionary) -> String:
	return DeepStone.haul_tab(stone)

static func haul_of(haul: Array, tab: String) -> Array:
	## The stones of a haul that belong under one tab, in the order they were found.
	return haul.filter(func(s: Dictionary) -> bool: return DeepStone.haul_tab(s) == tab)

static func haul_tabs(parent: Node, haul: Array, current: String, choose: Callable, size: int = 14) -> HBoxContainer:
	## The tabs themselves, each with the number of stones in it. `choose` is given the key.
	var row := hbox(parent, 4)
	for entry in HAUL_TABS:
		var key: String = str(entry[0])
		var count: int = haul_of(haul, key).size()
		var tab := tab_button(row, str(entry[2]), str(entry[1]), current == key, func() -> void: choose.call(key), size, count)
		tab.tooltip_text = str(entry[3])
	return row

static func pager(parent: Node, page: int, pages: int, turn: Callable, size: int = 13) -> HBoxContainer:
	## Back and forth through a list longer than its page: "<  2 of 5  >". Pages never
	## scroll; a long list is turned like a book. `turn` is given the page to show.
	var row := hbox(parent, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := icon_button(row, "prev", "", func() -> void: turn.call(page - 1), size, PAPER)
	back.disabled = page <= 0
	back.tooltip_text = "Previous page"
	var where := label(row, "%d of %d" % [page + 1, pages], size, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	where.custom_minimum_size.x = 60
	var ahead := icon_button(row, "next", "", func() -> void: turn.call(page + 1), size, PAPER)
	ahead.disabled = page >= pages - 1
	ahead.tooltip_text = "Next page"
	return row

static func pages(count: int, per_page: int) -> int:
	return maxi(1, ceili(float(count) / float(maxi(1, per_page))))

static func page_of(items: Array, page: int, per_page: int) -> Array:
	## The items on one page, with the page held inside the list's range.
	var last: int = pages(items.size(), per_page) - 1
	var at: int = clampi(page, 0, last)
	return items.slice(at * per_page, (at + 1) * per_page)

static func selected_style(button: Button, tone: Color = ACCENT) -> void:
	## The picked one of a row of choices. Asked for plainly (the accent), the Poster look's: paper
	## with ink words, as an open tab (settings.png's Auto / High / Medium). A tone of its own keeps
	## the tinted wash and its outline, which says what the tone means.
	if tone == ACCENT:
		var paper := button_style(PAPER, Color(0, 0, 0, 0), 10)
		paper.shadow_size = 0
		button.add_theme_stylebox_override("normal", paper)
		button.add_theme_stylebox_override("hover", paper)
		var keys: Array = ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]
		for key in keys:
			button.add_theme_color_override(key, INK)
		## A row that lights another one takes this one's styles off (game_menu.gd `_choice`): the
		## ink words go with them, or they would be ink on slate.
		button.set_meta(&"selected_paper", paper)
		if not button.has_meta(&"selected_watch"):
			button.set_meta(&"selected_watch", true)
			button.draw.connect(func() -> void:
				if button.has_meta(&"selected_paper") and button.get_theme_stylebox("normal") != button.get_meta(&"selected_paper"):
					button.remove_meta(&"selected_paper")
					for key in keys:
						button.remove_theme_color_override(key))
		return
	var on := button_style(Color(tone, 0.22), tone, 10)
	button.add_theme_stylebox_override("normal", on)
	button.add_theme_stylebox_override("hover", on)

static func spacer(parent: Node, horizontal: bool = true) -> Control:
	var c := Control.new()
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

static func gap(parent: Node, pixels: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(pixels, pixels)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

static func rule(parent: Node, color: Color = LINE) -> Control:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

static func chip(parent: Node, text: String, color: Color, size: int = 12, rainbow: bool = false) -> PanelContainer:
	var box := PanelContainer.new()
	var style := lean(flat(SLATE_LOW.lerp(color, 0.2), Color(0, 0, 0, 0), 6, 5), LEAN_STRIP)
	style.content_margin_left = gap_px(7)
	style.content_margin_right = gap_px(7)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	if rainbow:
		rainbow_word(box, text, size)
		return box
	label(box, text, size, color)
	return box

# --- motion ----------------------------------------------------------------------------------

## A kit button under a finger or a pressed mouse (review H3, December 3, 2026): this small, and
## this much darker, until it is let go.
const PRESS_SCALE: float = 0.96
const PRESS_SHADE := Color(0.84, 0.84, 0.86, 1.0)

static func _juice_to(control: Control, to: float, seconds: float, spring_back: bool = false) -> void:
	## One scale tween a control at a time: a hover's swell still running fought the press's dip
	## and won, so a finger's press (which hovers as it lands) showed nothing until the lift.
	var running: Variant = control.get_meta(&"juice_tween") if control.has_meta(&"juice_tween") else null
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	if headless():
		control.scale = Vector2.ONE * to
		return
	var tween := control.create_tween()
	var step := tween.tween_property(control, "scale", Vector2.ONE * to, seconds)
	if spring_back:
		step.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	control.set_meta(&"juice_tween", tween)

static func juice(control: Control, grow: float = 1.035) -> void:
	## The pointer is answered: a control swells a touch on hover (the desk's; a finger does not
	## hover) and, a button, dips and darkens the moment it is pressed, springing back when let go.
	control.resized.connect(func() -> void: control.pivot_offset = control.size * 0.5)
	control.mouse_entered.connect(func() -> void:
		if (control is BaseButton and (control as BaseButton).disabled) or bool(control.get_meta("disabled", false)):
			return
		DeepAudio.play("ui_hover", {"volume": 0.5, "gap": 0.07})
		if not phone and not control.has_meta(&"juice_down"):
			_juice_to(control, grow, 0.12, true))
	control.mouse_exited.connect(func() -> void:
		if control.has_meta(&"juice_down"):
			return
		_juice_to(control, 1.0, 0.16))
	if control is BaseButton:
		press_feel(control as BaseButton, grow)

static func press_feel(b: BaseButton, grow: float = 1.0) -> void:
	## H3: the press shows under the finger, not at the lift: PRESS_SCALE and PRESS_SHADE while
	## held, then a spring back (to the hover's swell on the desk while the pointer is still on it).
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		if not b.has_meta(&"juice_down"):
			b.set_meta(&"juice_down", b.self_modulate)
		b.self_modulate = (b.get_meta(&"juice_down") as Color) * PRESS_SHADE
		## H2 (feel lane): a tick under the finger on a phone, when Vibration is on.
		DeepAudio.button_tick()
		_juice_to(b, PRESS_SCALE, 0.05))
	b.button_up.connect(func() -> void:
		if b.has_meta(&"juice_down"):
			b.self_modulate = b.get_meta(&"juice_down")
			b.remove_meta(&"juice_down")
		var back: float = grow if not phone and b.is_hovered() and not b.disabled else 1.0
		_juice_to(b, back, 0.18, true))

static func pop_in(control: Control, delay: float = 0.0, from_scale: float = 0.94, seconds: float = 0.32) -> void:
	## Eases a freshly built control into view. Scale and alpha only, so containers keep
	## ownership of where it sits.
	if headless():
		return
	control.modulate.a = 0.0
	control.scale = Vector2.ONE * from_scale
	var set_pivot := func() -> void: control.pivot_offset = control.size * 0.5
	control.resized.connect(set_pivot)
	var tween := control.create_tween()
	tween.set_parallel(true)
	tween.tween_property(control, "modulate:a", 1.0, seconds).set_delay(delay)
	tween.tween_property(control, "scale", Vector2.ONE, seconds + 0.08).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func stagger(nodes: Array, start: float = 0.0, step: float = 0.05, from_scale: float = 0.94) -> void:
	var at: float = start
	for node in nodes:
		if node is Control:
			pop_in(node, at, from_scale)
			at += step

static func pulse(control: Control, strength: float = 1.12, seconds: float = 0.35) -> void:
	if headless() or not is_instance_valid(control):
		return
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * strength, seconds * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, seconds * 0.65).set_ease(Tween.EASE_IN_OUT)

static func spring(control: Control, kick: float = 0.2, twist: float = 0.0, seconds: float = 0.5) -> void:
	## A jolt that rings out like something on a spring: the control is thrown `kick` larger at
	## once (smaller, if negative) and turned up to `twist` degrees one way or the other, then
	## swings back and forth through rest, each swing smaller, and settles where it was. What
	## a gem firing, a die counting or a number landing is drawn with: a pulse eases, this
	## snaps. Scale and rotation only, so a container keeps ownership of where it sits, and a
	## second jolt before the first has settled takes over from it rather than fighting it.
	if headless() or control == null or not is_instance_valid(control):
		return
	var running: Variant = control.get_meta("spring") if control.has_meta("spring") else null
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	control.pivot_offset = control.size * 0.5
	var lean: float = deg_to_rad(twist) * (1.0 if randf() < 0.5 else -1.0)
	var tween := control.create_tween()
	control.set_meta("spring", tween)
	## About two and a half swings over the time, dying away fast enough that the last of
	## them is felt more than seen.
	tween.tween_method(func(t: float) -> void:
		var ring: float = exp(-5.0 * t)
		## Kept on the centre as it goes: a control built this frame has no size yet.
		control.pivot_offset = control.size * 0.5
		control.scale = Vector2.ONE * (1.0 + kick * ring * cos(t * TAU * 2.4))
		control.rotation = lean * ring * sin(t * TAU * 2.4), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		control.scale = Vector2.ONE
		control.rotation = 0.0)

static func breathe(control: Control, low: float = 0.72, seconds: float = 1.6) -> Tween:
	## A slow, endless fade between full and `low`, for things waiting on the player.
	if headless():
		return null
	var tween := control.create_tween().set_loops()
	tween.tween_property(control, "modulate:a", low, seconds * 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(control, "modulate:a", 1.0, seconds * 0.5).set_trans(Tween.TRANS_SINE)
	return tween

static func shake(control: Control, strength: float = 6.0, seconds: float = 0.3) -> void:
	if headless() or not is_instance_valid(control):
		return
	var tween := control.create_tween()
	var steps := 6
	for i in range(steps):
		var falloff := 1.0 - float(i) / float(steps)
		tween.tween_property(control, "rotation", deg_to_rad(randf_range(-1.0, 1.0) * strength * 0.4 * falloff), seconds / float(steps))
	tween.tween_property(control, "rotation", 0.0, 0.05)

# --- gauges ----------------------------------------------------------------------------------

class Shimmer extends HBoxContainer:
	## A word whose letters run from gold through the wheel and back, slowly, for ever.
	var _clock: float = 0.0
	## Letters are set in white once and tinted through self_modulate, so a frame of the sweep
	## does not restyle every letter (and reshape its text).
	var _whitened: int = 0
	func paint(clock: float) -> void:
		var count: int = maxi(1, get_child_count())
		var whiten: bool = _whitened != get_child_count()
		for i in range(get_child_count()):
			var letter: Variant = get_child(i)
			if not letter is Label:
				continue
			if whiten:
				(letter as Label).add_theme_color_override("font_color", Color.WHITE)
			var t: float = fposmod(float(i) / float(count) * 0.6 - clock * 0.12, 1.0)
			## Gold for the first stretch of every sweep, then the wheel, then gold again.
			var tone: Color = DeepUi.TRANSCENDENT_TONE.lerp(DeepUi.rainbow_at(t, 0.55), smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.75, 1.0, t)))
			(letter as Label).self_modulate = tone
		_whitened = get_child_count()
	func _process(delta: float) -> void:
		_clock += delta
		if is_visible_in_tree():
			paint(_clock)

class Bar extends Control:
	## A gauge that moves like one: the fill eases to its new share, a pale ghost of what was
	## lost trails behind it, a flash marks each change, and block rides along the bottom.
	var ratio: float = 1.0
	var fill: Color = DeepUi.HP
	var back: Color = DeepUi.HP_LOST
	var overlay: float = 0.0
	var overlay_color: Color = DeepUi.BLOCK
	var text: String = ""
	var glyph: String = ""
	var rounded: bool = true
	## A player's health: below half the fill eases to amber, below a quarter on to red, so who
	## is in trouble reads off the bar before anyone reads its number. See `health_tone`.
	var warn: bool = false
	## Block drawn as a cap past the end of health, hatched, and a blow hatched in red over the
	## health it would take (docs/UI_REDO.md); off, block rides along the bottom as a strip.
	var cap: bool = false
	## A share of the bar shown pulsing at the end of the fill: what is about to be lost.
	var preview: float = 0.0:
		set(value):
			if not is_equal_approx(value, preview):
				preview = value
				set_process(true)
	var _shown: float = -1.0
	var _ghost: float = 1.0
	var _flash: float = 0.0
	var _flash_color: Color = Color.WHITE
	var _clock: float = 0.0
	var _shown_overlay: float = 0.0
	## Kept and reshaped rather than made new on every redraw: a moving bar redraws each frame.
	var _fill_box: StyleBoxFlat = StyleBoxFlat.new()
	var _outline: StyleBoxFlat = StyleBoxFlat.new()
	func _init(height: float = 10.0) -> void:
		custom_minimum_size = Vector2(60, height)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fill_box.anti_aliasing = true
		_outline.bg_color = Color(0, 0, 0, 0)
		_outline.border_color = Color(0, 0, 0, 0.55)
		_outline.set_border_width_all(1)
	func set_values(new_ratio: float, new_text: String = "", new_overlay: float = 0.0) -> void:
		new_ratio = clampf(new_ratio, 0.0, 1.0)
		if _shown < 0.0 or not is_inside_tree() or DeepUi.headless():
			_shown = new_ratio
			_ghost = new_ratio
		elif not is_equal_approx(new_ratio, ratio):
			_flash = 1.0
			_flash_color = Color(1, 0.35, 0.3) if new_ratio < ratio else Color(0.6, 1, 0.7)
			if new_ratio > _ghost:
				_ghost = new_ratio
		ratio = new_ratio
		text = new_text
		overlay = clampf(new_overlay, 0.0, 1.0)
		set_process(true)
		queue_redraw()
	func _process(delta: float) -> void:
		_clock += delta
		var settled := true
		if not is_equal_approx(_shown, ratio):
			_shown = move_toward(_shown, ratio, maxf(0.4, absf(ratio - _shown) * 6.0) * delta)
			settled = false
		if _ghost > _shown:
			if _clock > 0.35:
				_ghost = move_toward(_ghost, _shown, 0.55 * delta)
			settled = false
		else:
			_ghost = _shown
			_clock = 0.0
		if not is_equal_approx(_shown_overlay, overlay):
			_shown_overlay = move_toward(_shown_overlay, overlay, 2.5 * delta)
			settled = false
		if _flash > 0.0:
			_flash = maxf(0.0, _flash - delta * 3.0)
			settled = false
		if preview > 0.0:
			settled = false
		queue_redraw()
		if settled:
			_clock = 0.0
			set_process(false)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var radius: float = minf(size.y * 0.5, 5.0) if rounded else 0.0
		_box(r, back.darkened(0.2), radius)
		if _ghost > _shown:
			_box(Rect2(Vector2.ZERO, Vector2(size.x * _ghost, size.y)), Color(1, 0.92, 0.8, 0.55), radius)
		if _shown > 0.001:
			_box(Rect2(Vector2.ZERO, Vector2(size.x * _shown, size.y)), DeepUi.health_tone(_shown, fill) if warn else fill, radius)
			_box(Rect2(Vector2(1, 1), Vector2(maxf(0.0, size.x * _shown - 2.0), size.y * 0.38)), Color(1, 1, 1, 0.16), radius * 0.6)
		if preview > 0.0 and _shown > 0.001:
			var cut: float = minf(preview, _shown)
			var pulse: float = 0.45 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
			var taking := Rect2(Vector2(size.x * (_shown - cut), 0), Vector2(size.x * cut, size.y))
			if cap:
				_box(taking, Color(1.0, 0.35, 0.3, pulse * 0.5), 0.0)
				_hatch(taking, Color(1.0, 0.45, 0.4, pulse))
			else:
				_box(taking, Color(1, 0.95, 0.85, pulse), 0.0)
		if _shown_overlay > 0.0:
			if cap:
				## Block past the end of health: it is what a blow has to get through first.
				var from: float = size.x * _shown
				var span: float = minf(size.x * _shown_overlay, size.x - from)
				if span > 0.5:
					var guard := Rect2(Vector2(from, 0), Vector2(span, size.y))
					_box(guard, Color(overlay_color, 0.5), 0.0)
					_hatch(guard, Color(overlay_color.lightened(0.3), 0.9))
			else:
				var h: float = maxf(3.0, size.y * 0.32)
				_box(Rect2(Vector2(0, size.y - h), Vector2(size.x * _shown_overlay, h)), overlay_color, radius * 0.5)
		if _flash > 0.0:
			_box(r, Color(_flash_color, 0.35 * _flash), radius)
		_outline.set_corner_radius_all(int(radius))
		draw_style_box(_outline, r)
		if not text.is_empty() and size.y >= 12.0:
			## Bold and lightly outlined: at this size a heavy outline swallows the glyphs and
			## the number reads as a dark smudge on the fill.
			var font: Font = DeepUi.bold_font()
			var font_size := int(size.y * 0.78)
			var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var at := Vector2((size.x - measured.x) * 0.5, size.y * 0.5 + font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.5)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, clampi(roundi(font_size / 5.5), 2, 3), Color(0, 0, 0, 0.8))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
	func _hatch(rect: Rect2, color: Color) -> void:
		## Diagonal lines across a rect, clipped to it.
		var h: float = rect.size.y
		var x: float = rect.position.x - h
		while x < rect.end.x:
			var a := Vector2(x, rect.end.y)
			var b := Vector2(x + h, rect.position.y)
			var t0: float = maxf(0.0, (rect.position.x - x) / h)
			var t1: float = minf(1.0, (rect.end.x - x) / h)
			if t1 > t0:
				draw_line(a.lerp(b, t0), a.lerp(b, t1), color, 1.5, true)
			x += 5.0
	func _box(rect: Rect2, color: Color, radius: float) -> void:
		if rect.size.x <= 0.5:
			return
		if radius <= 0.5:
			draw_rect(rect, color)
			return
		## One box, reshaped for each layer: a style box is drawn the moment it is called, so
		## changing it for the next layer leaves the last one as it was.
		_fill_box.bg_color = color
		_fill_box.set_corner_radius_all(int(minf(radius, rect.size.x * 0.5)))
		draw_style_box(_fill_box, rect)

static func health_tone(share: float, healthy: Color = HP) -> Color:
	## Health at a glance: its own green while there is plenty of it, easing to amber by a
	## quarter and to red by a tenth.
	const AMBER := Color("e8b04a")
	const LAST_RED := Color("e5533d")
	if share >= 0.5:
		return healthy
	if share >= 0.25:
		return healthy.lerp(AMBER, (0.5 - share) / 0.25)
	return AMBER.lerp(LAST_RED, clampf((0.25 - share) / 0.15, 0.0, 1.0))

static func bar(parent: Node, height: float = 10.0, fill: Color = HP, back: Color = HP_LOST) -> Bar:
	var b := Bar.new(height)
	b.fill = fill
	b.back = back
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

# --- flourishes ------------------------------------------------------------------------------

## The mark for a count that reached the ceiling (DeepRules.CEILING), where counting stops.
const INFINITY_MARK := "∞"

static func number(value: int) -> String:
	## A fight's count as the player reads it: as it is below a million, shortened past that
	## (1.2M, 34B, 560T), and the ceiling, where counting stops, as Infinite.
	if DeepRules.infinite(value):
		return INFINITY_MARK if value > 0 else "−" + INFINITY_MARK
	var size: int = absi(value)
	if size < 1000000:
		return str(value)
	for step in [[1000000000000, "T"], [1000000000, "B"], [1000000, "M"]]:
		if size < int(step[0]):
			continue
		var shown: float = float(size) / float(step[0])
		var text: String = ("%.2f" if shown < 10.0 else "%.1f" if shown < 100.0 else "%.0f") % shown
		if text.contains("."):
			text = text.rstrip("0").trim_suffix(".")
		return ("−" if value < 0 else "") + text + str(step[1])
	return str(value)

static func float_text(parent: Control, at: Vector2, text: String, color: Color, size: int = 22, rise: float = 46.0, seconds: float = 0.9) -> Label:
	## A number that pops, rises and fades where something happened. Bigger numbers pop harder.
	## On the phone it keeps the text floor (review card X18: "The rock holds · 1 more" and a
	## socket's "6 ct" drew at 8 points).
	if phone:
		size = maxi(size, min_text())
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", title_font(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(INK, 0.95))
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 50
	parent.add_child(l)
	var width: float = l.get_minimum_size().x
	l.position = at - Vector2(width * 0.5, 0)
	l.pivot_offset = l.get_minimum_size() * 0.5
	l.scale = Vector2.ONE * 0.4
	var drift: float = randf_range(-18.0, 18.0)
	var tween := parent.create_tween()
	tween.set_parallel(true)
	tween.tween_property(l, "scale", Vector2.ONE * 1.18, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "scale", Vector2.ONE, 0.18).set_delay(0.12)
	tween.tween_property(l, "position:y", at.y - rise, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "position:x", l.position.x + drift, seconds)
	tween.tween_property(l, "modulate:a", 0.0, seconds * 0.45).set_delay(seconds * 0.55)
	tween.chain().tween_callback(l.queue_free)
	return l

static func burst(parent: Control, at: Vector2, color: Color, amount: int = 16, speed: float = 160.0, seconds: float = 0.6, size: float = 5.0, z: int = 60) -> void:
	## A spray of sparks in 2D, gone when it is done.
	if headless() or parent == null or not parent.is_inside_tree():
		return
	var sparks := CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	## Never more than a few hundred, however big the number a burst was sized from.
	sparks.amount = clampi(amount, 1, 600)
	sparks.lifetime = seconds
	sparks.texture = dot_texture()
	sparks.spread = 180.0
	sparks.direction = Vector2.UP
	sparks.initial_velocity_min = speed * 0.45
	sparks.initial_velocity_max = speed
	sparks.gravity = Vector2(0, 260)
	sparks.damping_min = 40.0
	sparks.damping_max = 90.0
	sparks.scale_amount_min = size / 32.0 * 0.6
	sparks.scale_amount_max = size / 32.0 * 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(color.lightened(0.5), 1.0))
	fade.set_color(1, Color(color, 0.0))
	sparks.color_ramp = fade
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = add
	sparks.position = at
	sparks.z_index = z
	parent.add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)

static func glow(parent: Control, color: Color, strength: float = 0.5, scale: float = 1.0) -> TextureRect:
	## A soft light behind whatever is placed after it in the same parent.
	var light := TextureRect.new()
	light.texture = glow_texture()
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.stretch_mode = TextureRect.STRETCH_SCALE
	light.modulate = Color(color, strength)
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = add
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(light)
	if scale != 1.0:
		light.set_anchor_and_offset(SIDE_LEFT, 0.5 - scale * 0.5, 0)
		light.set_anchor_and_offset(SIDE_RIGHT, 0.5 + scale * 0.5, 0)
		light.set_anchor_and_offset(SIDE_TOP, 0.5 - scale * 0.5, 0)
		light.set_anchor_and_offset(SIDE_BOTTOM, 0.5 + scale * 0.5, 0)
	return light

static func held(shown: Control) -> Control:
	## A drag preview hangs off the pointer by its middle. Godot pins one by its top left
	## corner, which makes everything picked up jump down and to the right as it is lifted.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: Vector2 = shown.custom_minimum_size if shown.custom_minimum_size != Vector2.ZERO else shown.size
	shown.position = - edge * 0.5
	holder.add_child(shown)
	return holder

static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

static func stone_marks(item: Dictionary) -> String:
	## Everything about one stone or one die that a card draws, as one string. A thing worked
	## on down the mine keeps its id, so a view that rebuilds on the id alone would go on
	## drawing the one that was there before.
	## A die dipped in a vat or stamped at an anvil changes only its material or its pattern,
	## so both are in it too; and a stone out of the Tumbler changes only its skill.
	var out: String = "%s%s%s%s|%s|%s|%s|%s" % [str(item.get("id", "")), str(item.get("shape", "")), str(item.get("engraving", "")),
		"a" if bool(item.get("appraised", false)) else "", str(item.get("material", "")), str(item.get("pattern", "")), str(item.get("name", "")),
		str(item.get("skill", ""))]
	for face in item.get("faces", []):
		out += "%d%s," % [int(face.get("value", 0)), str(face.get("kind", ""))]
	if item.has("cut"):
		out += "/%d/%d/%d/%s" % [int(item.get("carat", 0)), int(item.get("cut", 0)), int(item.get("clarity", 0)), str(item.get("inclusions", []))]
	return out

static func stone_name(stone: Dictionary) -> String:
	return DeepStone.name(stone) if bool(stone.get("appraised", false)) else DeepStone.raw_name(stone)

static func plural(count: int, word: String, many: String = "") -> String:
	return "%d %s" % [count, word if count == 1 else (many if not many.is_empty() else word + "s")]

static func series(items: Array, conjunction: String = "and") -> String:
	## A list in words with the serial comma (owner, December 7, 2026): "Mira", "Mira and Bo",
	## "Mira, Bo, and Cy". Every list built from parts goes through here.
	var words: Array = items.map(func(item: Variant) -> String: return str(item))
	if words.size() <= 1:
		return "".join(words)
	if words.size() == 2:
		return "%s %s %s" % [words[0], conjunction, words[1]]
	return "%s, %s %s" % [", ".join(words.slice(0, words.size() - 1)), conjunction, words.back()]

# --- the Facet look (the Poster look grew from it; docs/POSTER.md) ------------------------------

static var _lean_material: ShaderMaterial = null
static var _halftone: ImageTexture = null

static func lean_material() -> ShaderMaterial:
	## Shears whatever wears it the way a Facet name leans: every point slid left by a share of
	## how far down it is. One material for the whole game.
	if _lean_material == null:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item;\nvoid vertex() {\n\tVERTEX.x -= (VERTEX.y - 14.0) * %s;\n}\n" % str(LEAN_NAME)
		_lean_material = ShaderMaterial.new()
		_lean_material.shader = shader
	return _lean_material

static func lean_watch(node: Node) -> void:
	## Every label the tree takes in is looked at once it is dressed (a frame later): one that
	## leans and clips its text gets room for its lean (`lean_room`). Connected to the tree's
	## node_added by the app.
	if node is Label and not headless():
		_lean_check.call_deferred(node)

static func _lean_check(l: Variant) -> void:
	if not is_instance_valid(l) or not l is Label:
		return
	var label: Label = l
	if label.material != _lean_material or _lean_material == null or not label.clip_text:
		return
	lean_room(label)
	if not label.has_meta(&"lean_watched"):
		label.set_meta(&"lean_watched", true)
		## A label stepped down to fit (or up) needs its room measured again.
		label.theme_changed.connect(lean_room.bind(label))
		label.resized.connect(lean_room.bind(label))

static func lean_room(label: Label) -> void:
	## A leaning label slides each glyph left by a share of how far down it stands (the shader in
	## `lean_material`), so a tall one's feet stand left of its own box; clipping its text there
	## cut them off (the owner's workshop review U8, December 2, 2026: the profile's numbers, the
	## big page names). Its box keeps that much room on its left.
	if not is_instance_valid(label) or headless():
		return
	var font: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	if font == null or px <= 0:
		return
	var height: float = font.get_height(px)
	var top: float = maxf(0.0, (label.size.y - height) * 0.5)
	var feet: float = top + font.get_ascent(px) + font.get_descent(px) * 0.3
	var room: float = ceilf(maxf(0.0, (feet - 14.0) * LEAN_NAME))
	if room < 3.0:
		room = 0.0
	if is_equal_approx(float(label.get_meta(&"lean_room", -1.0)), room):
		return
	var base: StyleBox = label.get_meta(&"lean_base") if label.has_meta(&"lean_base") else label.get_theme_stylebox(&"normal")
	if not label.has_meta(&"lean_base"):
		label.set_meta(&"lean_base", base)
	label.set_meta(&"lean_room", room)
	var box: StyleBox = base.duplicate() if base != null else StyleBoxEmpty.new()
	box.content_margin_left = maxf(0.0, base.content_margin_left if base != null else 0.0) + room
	label.add_theme_stylebox_override(&"normal", box)

static func name_look(l: Label, size: int, shade: Color) -> Label:
	## Dresses a label as a Facet name: leaning, over a hard shadow `shade` set down and right.
	var depth: int = maxi(2, roundi(float(size) * 0.085 * (PT if phone else 1.0)))
	l.add_theme_color_override("font_shadow_color", shade)
	l.add_theme_constant_override("shadow_offset_x", depth)
	l.add_theme_constant_override("shadow_offset_y", depth)
	l.add_theme_constant_override("shadow_outline_size", 0)
	if not headless():
		l.material = lean_material()
	return l

static func tones(tone: Color) -> Array:
	## A color field's three tones: lit, itself, and in shade.
	return [tone.lightened(0.38), tone, tone.darkened(0.22)]

static func on_field(tone: Color) -> Color:
	## What is written on a field of `tone`: ink on anything light enough, paper on the rest.
	return INK if tone.get_luminance() > 0.32 else PAPER

static func halftone() -> ImageTexture:
	## The dots laid over a color field: one faint ink dot in a 16 pixel square, tiled.
	if _halftone == null:
		var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		image.fill(Color(INK, 0.0))
		for y in 16:
			for x in 16:
				var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(8, 8))
				image.set_pixel(x, y, Color(INK, 0.17 * clampf(2.4 - d, 0.0, 1.0)))
		_halftone = ImageTexture.create_from_image(image)
	return _halftone

class Field extends Control:
	## A Facet color field: a leaning block of one color, lit at its top left and in shade at
	## its bottom right, with halftone dots over it. `lean` is how far, in pixels, its top is
	## set right of its foot at each end that leans.
	var tone: Color = Color("e2b23a"):
		set(value):
			tone = value
			queue_redraw()
	var lean: float = 18.0
	var lean_left: bool = true
	var lean_right: bool = true
	var dots: bool = true
	## The Poster look (November 27, 2026): a field is one flat color with dots, as the mockups'
	## `--field`. `family_tone` draws the old light-to-shade sweep instead (its family's hi to lo).
	var family_tone: bool = false:
		set(value):
			family_tone = value
			queue_redraw()
	## A paper sliver this wide off the field's right edge, leaning with it, a gap of its own width
	## out (the mockups' white blade beside the menu column and the dock's slab). 0 for none.
	var sliver: float = 0.0:
		set(value):
			sliver = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func outline() -> PackedVector2Array:
		## (A field narrower than its leans would cross itself and fail to draw.)
		var most: float = maxf(0.0, (size.x - 1.0) / (2.0 if lean_left and lean_right else 1.0))
		var left: float = minf(lean, most) if lean_left else 0.0
		var right: float = minf(lean, most) if lean_right else 0.0
		return PackedVector2Array([Vector2(left, 0), Vector2(size.x, 0), Vector2(size.x - right, size.y), Vector2(0, size.y)])

	func _draw() -> void:
		if size.x < 2.0 or size.y < 2.0:
			return
		var points := outline()
		if family_tone:
			var shades: Dictionary = DeepUi.family(tone)
			draw_polygon(points, PackedColorArray([shades.hi, tone, shades.lo, tone]))
		else:
			draw_colored_polygon(points, tone)
		if dots:
			var uvs := PackedVector2Array()
			for point in points:
				uvs.append(point / DeepUi.DOT_CELL)
			draw_polygon(points, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, DeepUi.poster_dots())
		if sliver > 0.0:
			var right: float = lean if lean_right else 0.0
			var x: float = size.x + sliver
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + sliver, 0), Vector2(x + sliver - right, size.y), Vector2(x - right, size.y)]), DeepUi.PAPER)

static func field(parent: Node, tone: Color, lean_by: float = 18.0, dots: bool = true) -> Field:
	## A Facet color field under whatever is laid over it (see `Field`).
	var f := Field.new()
	f.tone = tone
	f.lean = lean_by
	f.dots = dots
	parent.add_child(f)
	return f

static func facet_name(parent: Node, text: String, size: int = 30, color: Color = PAPER, shade: Color = ACCENT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	## A Facet name: the display face in capitals, leaning, over a hard shadow of `shade`. On a
	## color field pass ink for `color` and a pale paper for `shade`.
	var l := label(parent, text, size, color, align)
	l.uppercase = true
	l.add_theme_font_override("font", display_font())
	return name_look(l, size, shade)

static func facet_strip(parent: Node, text: String, size: int = 14, ink: Color = PAPER, fill: Color = INK, glyph: String = "") -> PanelContainer:
	## A word on a leaning strip: the Facet's label. A mark may stand before the word.
	var box := PanelContainer.new()
	var style := lean(flat(fill, Color(0, 0, 0, 0), 0, 3), LEAN_STRIP)
	style.content_margin_left = gap_px(11)
	style.content_margin_right = gap_px(11)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var row := hbox(box, gap_px(6))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not glyph.is_empty():
		icon(row, glyph, glyph_px(size, 2), ink).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var word := label(row, text, size, ink)
	word.name = "Word"
	word.uppercase = true
	word.add_theme_font_override("font", title_font(size))
	return box

# --- the Poster look (docs/POSTER.md) ------------------------------------------------------------
## November 27, 2026: the owner's approved redesign (build/poster_impl/DECISIONS.md, KIT.md). Flat
## bold color fields with halftone dots, opaque ink plates with hard shadows, big leaning display
## type, one green main action a screen. The tokens are the mockups' own (shell.py and ingame.py
## TOKENS in build/ui_final_nov26/work/R10); `family` gives the tones a page or a card takes, for a
## named family, a gem's color or any color at all.

const INK_DEEP := Color("05070e")
const SLATE_LO := Color("0f1424")
const GOLD := Color("e2b23a")
const GOLD_HI := Color("ffd76a")
const GOLD_LO := Color("c79a34")
const GOLD_SHADOW := Color("8f6a1c")
## The green main action: one a screen.
const GO := Color("3fb56b")
const GO_HI := Color("6fe3b0")
const GO_LO := Color("33a05d")
const GO_SHADOW := Color("1d6e40")
const DANGER := Color("ff7a6b")
## Creatures: a foe is coral.
const CORAL := Color("ff7a6b")
const CORAL_HI := Color("ff9a8d")
const CORAL_LO := Color("f2665a")
const CORAL_SHADOW := Color("b8453c")
const CORAL_TEXT := Color("ffb3a8")
## Health on a bar, the empty track under it, a creature's empty track.
const HP_FILL := Color("6fe3b0")
const HP_TRACK := Color("10231c")
const HP_WELL := Color("3a1f26")
## Poison as the bars and badges draw it (the ring's violet). POISON keeps its old green for its callers.
const POISON_VIOLET := Color("b58cff")
const BLOCK_HI := Color("a9caff")
const STUN := Color("ffe27a")
const TRAIT := Color("c8a8ff")
const EMBER := Color("ffb35a")
const RANK := Color("6fe3b0")
## Resonance at nothing and by five, and the fire past the rail.
const RES_GREY := Color("59658a")
const RES_LAV := Color("e4cdff")
const FIRE: Array = [Color("ffd76a"), Color("ff9a3c"), Color("ff5a4a")]
## The party's seats (view/run/shaft_map.gd SEATS), and a downed one.
const SEAT_COLORS: Array = [Color("f0b44c"), Color("5fb8ff"), Color("6fdc8c"), Color("e07ad6")]
const SEAT_DOWN := Color("6b7390")
## The player's dice: bone d6, teal d8.
const BONE := Color("f2ead8")
const TEAL_HI := Color("c3f1ec")
const TEAL := Color("7fd6cf")
const TEAL_LO := Color("55b2aa")
const VOID_DEEP := Color("060914")
const VOID_FIELD := Color("111a3a")
const VOID_STAR := Color("dfe8ff")
## How far a button's face lifts on hover, and a headed card's (canvas pixels). The face moves,
## never the control: what is under the pointer stays under it.
const LIFT: float = 3.0
const CARD_LIFT: float = 8.0
const TAKEN_LIFT: float = 18.0
## A button's hard shadow; plates take 12.
const DEPTH: float = 8.0
## The halftone's cell, as the mockups draw it (one dot every 13 pixels).
const DOT_CELL: float = 13.0

## The tone families the mockups name. field = the flat color; hi / lo = a lit and a shaded facet
## of it; shadow = its hard shadow; c = five facet tones from lightest to deepest; hl = the color
## as words on ink.
const FAMILIES: Dictionary = {
	"red": {"field": Color("e4515b"), "hi": Color("f2666e"), "lo": Color("d3434f"), "shadow": Color("a82e3d"),
		"c": [Color("ffc6c8"), Color("fb8790"), Color("d33a4b"), Color("9a2136"), Color("5c1022")], "hl": Color("ff9aa0")},
	"violet": {"field": Color("8f5bf0"), "hi": Color("a679f6"), "lo": Color("7643dc"), "shadow": Color("4c27a0"),
		"c": [Color("e4d6ff"), Color("b893fb"), Color("6c3dd0"), Color("48239a"), Color("281161")], "hl": Color("c4a8ff")},
	"gold": {"field": Color("e2b23a"), "hi": Color("f0c457"), "lo": Color("cf9e2c"), "shadow": Color("8f6a1c"),
		"c": [Color("fff1c4"), Color("f7d37a"), Color("b5831f"), Color("86621a"), Color("50380b")], "hl": Color("ffd76a")},
	"blue": {"field": Color("3f8cff"), "hi": Color("5a9dff"), "lo": Color("2f76e6"), "shadow": Color("1f4fa8"),
		"c": [Color("d3e6ff"), Color("89b9ff"), Color("2a68d6"), Color("1c4aa3"), Color("0f2c69")], "hl": Color("9cc4ff")},
	"green": {"field": Color("3fb56b"), "hi": Color("57c97f"), "lo": Color("33a05d"), "shadow": Color("1d6e40"),
		"c": [Color("c9f2d8"), Color("7fdca0"), Color("2c8f52"), Color("1f6b3d"), Color("103f24")], "hl": Color("8fe8b0")},
	"slate": {"field": Color("3a4870"), "hi": Color("46578a"), "lo": Color("303c5e"), "shadow": Color("1b2440"),
		"c": [Color("b7c2e2"), Color("6d7fae"), Color("2c3858"), Color("1e2742"), Color("121829")], "hl": Color("aab4d0")},
	"coral": {"field": Color("ff7a6b"), "hi": Color("ff9a8d"), "lo": Color("f2665a"), "shadow": Color("b8453c"),
		"c": [Color("ffd6d0"), Color("ffb3a8"), Color("e0564b"), Color("8f3029"), Color("4f1612")], "hl": Color("ffb3a8")},
	"teal": {"field": Color("7fd6cf"), "hi": Color("a3e6e0"), "lo": Color("55b2aa"), "shadow": Color("2f7f78"),
		"c": [Color("e1f8f5"), Color("c3f1ec"), Color("4aa39b"), Color("2c6e69"), Color("143c39")], "hl": Color("c3f1ec")},
	"mint": {"field": Color("6fe3b0"), "hi": Color("8ff0c4"), "lo": Color("57c99a"), "shadow": Color("2d8a5e"),
		"c": [Color("d6f8e8"), Color("a4f2cc"), Color("46b585"), Color("2a7a55"), Color("12432d")], "hl": Color("a4f2cc")},
	"white": {"field": Color("c3cbe0"), "hi": Color("e3e8f4"), "lo": Color("aeb8d2"), "shadow": Color("5d6888"),
		"c": [Color("f4f7ff"), Color("e3e8f4"), Color("9aa5c2"), Color("5d6888"), Color("2f3650")], "hl": Color("f4f7ff")},
	"opal": {"field": Color("dcd6ef"), "hi": Color("f4f1fb"), "lo": Color("bfb5dd"), "shadow": Color("6c6390"),
		"c": [Color("fbf9ff"), Color("f4f1fb"), Color("aba0cf"), Color("6c6390"), Color("3a3452")], "hl": Color("efe9ff")},
}
## A gem's color key to the family its card and field take.
const GEM_FAMILIES: Dictionary = {"RED": "red", "BLUE": "blue", "GREEN": "green", "VIOLET": "violet", "WHITE": "white", "GOLD": "gold", "OPAL": "opal"}

static var _families: Dictionary = {}
static var _poster_dots: ImageTexture = null
static var _caps_spaced: Font = null

static func family(tone: Variant) -> Dictionary:
	## The tones a page, a card or a banner takes (KIT.md): {field, hi, lo, shadow, c1..c5, hl, ink}
	## for a family name ("red", "teal", ...), a gem's color key ("RED", "OPAL", ...) or any Color
	## (a delver's tint, a mine's, a room kind's). `ink` is what is written on the field. null is
	## no tone: ink.
	var key: String = "~ink"
	if tone is String or tone is StringName:
		var named: String = str(tone)
		key = str(GEM_FAMILIES.get(named, named.to_lower()))
		if not FAMILIES.has(key):
			return family(color(named))
	elif tone is Color:
		var shade: Color = tone
		key = "#" + shade.to_html(false)
		for name in FAMILIES:
			if (FAMILIES[name].field as Color).is_equal_approx(Color(shade, 1.0)):
				key = name
				break
	if _families.has(key):
		return _families[key]
	var out: Dictionary = {}
	if key == "~ink":
		out = {"field": INK, "hi": SLATE, "lo": INK_DEEP, "shadow": INK_DEEP, "c1": Color("b7c2e2"), "c2": Color("6d7fae"), "c3": LINE,
			"c4": SLATE_HI, "c5": INK_DEEP, "hl": PAPER}
	elif FAMILIES.has(key):
		var named: Dictionary = FAMILIES[key]
		out = {"field": named.field, "hi": named.hi, "lo": named.lo, "shadow": named.shadow, "hl": named.hl}
		for i in range(5):
			out["c%d" % (i + 1)] = named.c[i]
	else:
		## Any other color, its tones worked out the way the named families' run.
		var c: Color = tone
		c.a = 1.0
		out = {"field": c, "hi": c.lightened(0.12), "lo": c.darkened(0.08), "shadow": c.darkened(0.34), "c1": c.lerp(Color.WHITE, 0.68),
			"c2": c.lightened(0.32), "c3": c.darkened(0.1), "c4": c.darkened(0.36), "c5": c.darkened(0.62), "hl": c.lightened(0.4)}
	out["ink"] = on_field(out.field)
	_families[key] = out
	return out

static func tone_of(tone: Variant) -> Color:
	## A tone's flat color (family(tone).field), or ink for none.
	return INK if tone == null else (family(tone).field as Color)

static func poster_dots() -> ImageTexture:
	## The mockups' halftone: one ink dot (about 2 pixels across, 20%) in a 13 pixel square, tiled.
	if _poster_dots == null:
		var cell: int = int(DOT_CELL)
		var image := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
		image.fill(Color(INK, 0.0))
		var middle := Vector2(cell, cell) * 0.5
		for y in cell:
			for x in cell:
				var d: float = Vector2(x + 0.5, y + 0.5).distance_to(middle)
				image.set_pixel(x, y, Color(INK, 0.2 * clampf(2.4 - d, 0.0, 1.0)))
		_poster_dots = ImageTexture.create_from_image(image)
	return _poster_dots

static func _spaced_caps() -> Font:
	## Barlow Bold with air between the letters: the small capital labels ("FIRES ON", "TAKE IT").
	if _caps_spaced == null:
		var face := FontVariation.new()
		face.base_font = bold_font()
		face.spacing_glyph = 2
		_caps_spaced = face
	return _caps_spaced

class PosterBox extends StyleBox:
	## The Poster look's one drawn box (KIT.md): a flat face whose left and right edges lean
	## `lean` pixels (its top slid right), or whose corners are cut by `cut`; a hard shadow of
	## `shadow` `depth` pixels down and right; and as a piece asks, a lighter left share (`sheen`,
	## the green button's), halftone dots, an outline behind it (`line`), a ring round it (`ring`,
	## the focus), a bar of color along its top or a leaning slash at its left. `face` moves the
	## face, never the shadow, for hover and press. Every setting survives `duplicate()`.
	@export var fill: Color = Color("0a0d18")
	@export var shadow: Color = Color(0, 0, 0, 0)
	@export var depth: float = 0.0
	@export var lean: float = 0.0
	@export var cut: float = 0.0
	@export var sheen: Color = Color(0, 0, 0, 0)
	@export var sheen_share: float = 0.44
	@export var dots: bool = false
	@export var dot_alpha: float = 1.0
	@export var line: Color = Color(0, 0, 0, 0)
	@export var line_width: float = 0.0
	@export var ring: float = 0.0
	@export var ring_gap: float = 4.0
	@export var top: Color = Color(0, 0, 0, 0)
	@export var top_width: float = 0.0
	@export var slash: Color = Color(0, 0, 0, 0)
	@export var face: Vector2 = Vector2.ZERO

	func shape(r: Rect2) -> PackedVector2Array:
		## The face's outline in `r`.
		if cut > 0.0:
			var c: float = minf(cut, minf(r.size.x, r.size.y) * 0.5)
			return PackedVector2Array([Vector2(r.position.x + c, r.position.y), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
				Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c),
				Vector2(r.position.x, r.position.y + c)])
		var l: float = minf(lean, r.size.x * 0.25)
		return PackedVector2Array([Vector2(r.position.x + l, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - l, r.end.y), Vector2(r.position.x, r.end.y)])

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		if rect.size.x < 1.0 or rect.size.y < 1.0:
			return
		if depth > 0.0 and shadow.a > 0.0:
			_poly(to_canvas_item, shape(Rect2(rect.position + Vector2(depth, depth), rect.size)), shadow)
		var r := Rect2(rect.position + face, rect.size)
		if line_width > 0.0 and line.a > 0.0 and ring <= 0.0:
			_poly(to_canvas_item, shape(r.grow(line_width)), line)
		if fill.a > 0.0:
			_poly(to_canvas_item, shape(r), fill)
		if sheen.a > 0.0:
			var share: float = r.size.x * sheen_share
			var l: float = minf(lean, r.size.x * 0.25)
			_poly(to_canvas_item, PackedVector2Array([Vector2(r.position.x + l, r.position.y), Vector2(r.position.x + share, r.position.y),
				Vector2(r.position.x + share * 0.72, r.end.y), Vector2(r.position.x, r.end.y)]), sheen)
		if dots:
			var points: PackedVector2Array = shape(r)
			var uvs := PackedVector2Array()
			for point in points:
				uvs.append((point - r.position) / DeepUi.DOT_CELL)
			var tones := PackedColorArray()
			tones.resize(points.size())
			tones.fill(Color(1, 1, 1, dot_alpha))
			RenderingServer.canvas_item_set_default_texture_repeat(to_canvas_item, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED)
			RenderingServer.canvas_item_add_polygon(to_canvas_item, points, tones, uvs, DeepUi.poster_dots().get_rid())
		if top_width > 0.0 and top.a > 0.0:
			var t: float = minf(top_width, r.size.y)
			var l2: float = minf(lean, r.size.x * 0.25)
			var drop: float = l2 * t / r.size.y
			_poly(to_canvas_item, PackedVector2Array([Vector2(r.position.x + l2, r.position.y), Vector2(r.end.x, r.position.y),
				Vector2(r.end.x - drop, r.position.y + t), Vector2(r.position.x + l2 - drop, r.position.y + t)]), top)
		if slash.a > 0.0:
			## The leaning bar before a small label (the mockups' `.ZZ-label::before`): 7 by 16 at 13 pixel words.
			var h: float = clampf(r.size.y * 0.66, 8.0, 40.0)
			var w: float = h * 0.44
			var y0: float = r.position.y + (r.size.y - h) * 0.5
			_poly(to_canvas_item, PackedVector2Array([Vector2(r.position.x + w * 0.57, y0), Vector2(r.position.x + w, y0),
				Vector2(r.position.x + w * 0.43, y0 + h), Vector2(r.position.x, y0 + h)]), slash)
		if ring > 0.0 and line.a > 0.0:
			var round_points: PackedVector2Array = shape(r.grow(ring_gap + ring * 0.5))
			round_points.append(round_points[0])
			RenderingServer.canvas_item_add_polyline(to_canvas_item, round_points, PackedColorArray([line]), ring, true)

	func _poly(item: RID, points: PackedVector2Array, color: Color) -> void:
		RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([color]))
		## A one pixel feather along the edges: polygons are not smoothed, and a leaning edge stairs.
		var edge := points.duplicate()
		edge.append(points[0])
		RenderingServer.canvas_item_add_polyline(item, edge, PackedColorArray([Color(color, color.a * 0.6)]), 1.0, true)

static func poster_box(fill: Color, shadow: Color = Color(0, 0, 0, 0), depth: float = 0.0, lean_px: float = 0.0, pad: float = 12.0) -> PosterBox:
	## The one drawn box every Poster piece is made of (PosterBox): a flat fill, its left and right
	## edges leaning `lean_px`, and a hard shadow of `shadow` set `depth` down and right.
	var box := PosterBox.new()
	box.fill = fill
	box.shadow = shadow
	box.depth = depth
	box.lean = lean_px
	box.set_content_margin_all(pad)
	return box

static func plate_style(tone: Variant = null, pad: float = 16.0, depth: float = 12.0, fill: Color = INK) -> PosterBox:
	## The ink plate (the mockups' `.§-card`, `ZZ-plate`): opaque, leaning ends, a hard shadow in
	## its tone's shade (the deepest ink for none).
	return poster_box(fill, INK_DEEP if tone == null else (family(tone).shadow as Color), depth, 10.0, pad)

static func toast_style(tone: Color) -> PosterBox:
	## A toast's plate (the workshop's and the run's): the ink plate made small, opaque because it
	## is read over a busy room, with a hard shadow in the toast's own color, so a refusal reads
	## coral and a gain gold before the words do.
	var box := poster_box(INK, family(tone).shadow as Color, 5.0, 8.0, 8.0)
	box.content_margin_left = 16
	box.content_margin_right = 18
	return box

static func plate(parent: Node, tone: Variant = null, pad: float = 16.0, depth: float = 12.0, fill: Color = INK) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", plate_style(tone, pad, depth, fill))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	return box

static func sheet_style(pad: float = 0.0) -> PosterBox:
	## A sheet over the game (the Menu, Settings, a question): ink inside a thick paper frame.
	var box := poster_box(INK, INK_DEEP, 14.0, 0.0, pad)
	box.line = PAPER
	box.line_width = 6.0
	return box

static func focus_box(lean_px: float = 0.0, gap: float = 4.0) -> PosterBox:
	## The keyboard's ring for a Poster piece: 3 pixels of paper `gap` outside its face.
	var box := PosterBox.new()
	box.fill = Color(0, 0, 0, 0)
	box.line = PAPER
	box.ring = 3.0
	box.ring_gap = gap
	box.lean = lean_px
	return box

static func title_strip(parent: Node, text: String, size: int = 32, fill: Color = INK, ink: Color = PAPER) -> PanelContainer:
	## The ink strip under a giant name ("the Knight", "Fair Flawless 3-carat"): the display face,
	## leaning, its words as given.
	var px: float = float(readable(size))
	var box := PanelContainer.new()
	var style := poster_box(fill, Color(0, 0, 0, 0), 0.0, roundf(px * 0.24), 0.0)
	style.content_margin_left = roundf(px * 0.7)
	style.content_margin_right = roundf(px * 0.7)
	style.content_margin_top = roundf(px * 0.1)
	style.content_margin_bottom = roundf(px * 0.14)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(box)
	var word := label(box, text, size, ink)
	word.name = "Word"
	word.add_theme_font_override("font", display_font())
	if not headless():
		word.material = lean_material()
	return box

static func small_label(parent: Node, text: String, color: Color = DIM, slash: Color = Color(0, 0, 0, 0), size: int = 13) -> Label:
	## The small capital label over a block ("FIRES ON", "CARAT"): bold capitals with air between
	## them. `slash` sets the leaning bar before it in that color ("/ WHITE GEM").
	var l := label(parent, text, size, color)
	l.uppercase = true
	l.add_theme_font_override("font", _spaced_caps())
	if slash.a > 0.0:
		var style := PosterBox.new()
		style.fill = Color(0, 0, 0, 0)
		style.slash = slash
		style.content_margin_left = roundf(float(readable(size)) * 1.1)
		l.add_theme_stylebox_override("normal", style)
	return l

# --- Poster buttons --------------------------------------------------------------------------------

static func _face_styles(fill: Color, sheen: Color, shadow: Color, depth: float, lean_px: float, pad_x: float, pad_y: float, lift: float) -> Dictionary:
	## A Poster button's states: at rest; under the pointer its face lighter and lifted `lift` up
	## and left off its shadow (the words go with it); pressed, sunk onto its shadow; disabled, dark.
	var out: Dictionary = {}
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := poster_box(fill, shadow, depth, lean_px, 0.0)
		box.sheen = sheen
		var shift := Vector2.ZERO
		match state:
			"hover":
				box.fill = fill.lightened(0.07)
				if sheen.a > 0.0:
					box.sheen = sheen.lightened(0.07)
				shift = Vector2(-lift, -lift)
			"pressed":
				shift = Vector2(depth, depth) * 0.75 if depth > 0.0 else Vector2(0, 1)
				box.fill = fill.darkened(0.06)
			"disabled":
				box.fill = fill.darkened(0.55) if fill.get_luminance() > 0.12 else fill
				box.sheen = Color(0, 0, 0, 0)
				box.shadow = Color(INK_DEEP, 0.8) if depth > 0.0 else Color(0, 0, 0, 0)
				box.depth = depth * 0.5
		box.face = shift
		box.content_margin_left = pad_x + shift.x
		box.content_margin_right = pad_x - shift.x
		box.content_margin_top = pad_y + shift.y
		box.content_margin_bottom = pad_y - shift.y
		out[state] = box
	out["hover_pressed"] = out["pressed"]
	out["focus"] = focus_box(lean_px, 5.0)
	return out

static func _wear(b: Button, styles: Dictionary) -> void:
	for state in styles:
		b.add_theme_stylebox_override(str(state), styles[state])

static func _poster_button(parent: Node, glyph: String, text: String, callback: Callable, size: int, face: Font, ink: Color, mark_tone: Color,
		height: float, styles: Dictionary, centred: bool) -> Button:
	## A Poster button whose words lean: the button keeps its text (for the engine's measure, for
	## tests, for a screen reader) but draws none, and a row of mark and leaning words over it
	## follows the face up on hover and down on press.
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_text_size(b, size)
	b.add_theme_font_override("font", face)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	_wear(b, styles)
	var pad: float = (styles["normal"] as StyleBox).content_margin_left
	var row := HBoxContainer.new()
	row.name = "Words"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER if centred else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", gap_px(14))
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(row)
	var mark: TextureRect = null
	if not glyph.is_empty():
		mark = icon(row, glyph, glyph_px(size, -float(size) * 0.15), mark_tone)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := label(row, text, size, ink)
	words.name = "Word"
	words.add_theme_font_override("font", face)
	if face == display_font() and not headless():
		words.material = lean_material()
	var base := Vector2(0.0 if centred else pad, 0.0)
	var fit := func() -> void:
		b.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + pad * 2.0 + (0.0 if centred else pad), height)
	row.minimum_size_changed.connect(fit)
	fit.call()
	row.position = base
	## Each draw: the row follows the face, the words follow the button's text and its state.
	b.draw.connect(func() -> void:
		var at: Vector2 = base
		var mode: int = b.get_draw_mode()
		if mode == BaseButton.DRAW_HOVER:
			at += (styles["hover"] as PosterBox).face
		elif mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED:
			at += (styles["pressed"] as PosterBox).face
		if row.position != at:
			row.position = at
		if words.text != b.text:
			words.text = b.text
		var tone: Color = Color(PAPER, 0.62) if b.disabled else ink
		if words.get_theme_color("font_color") != tone:
			words.add_theme_color_override("font_color", tone)
			if mark != null:
				mark.modulate = Color(PAPER, 0.62) if b.disabled else mark_tone)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			DeepAudio.play("ui_hover", {"volume": 0.5, "gap": 0.07}))
	b.pressed.connect(func() -> void: DeepAudio.play(str(b.get_meta("sound", "ui_tap"))))
	if callback.is_valid():
		b.pressed.connect(callback)
	## H3: the press shows under the finger (its face's sink alone was too slight to see).
	press_feel(b)
	parent.add_child(b)
	return b

static func go_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), large: bool = false) -> Button:
	## THE green main action, one a screen (the mockups' `.§-go`, `ZZ-gobtn`): display capitals,
	## leaning, ink on green with a lighter left share and a hard green shadow. Its face lifts on
	## hover and sinks onto its shadow on press. Desk 72 tall (large 96); on the phone the Primary
	## tier (review B1, December 3, 2026): 32 points tall with 14 point capitals, large or not,
	## its reach taking the hit box to 44 points.
	var size: int = PHONE_PRIMARY_TEXT if phone else (44 if large else 34)
	var height: float = pt(PHONE_PRIMARY_TALL) if phone else (96.0 if large else 72.0)
	var styles := _face_styles(GO, GO.lerp(GO_HI, 0.55), GO_SHADOW, DEPTH * 0.5 if phone else DEPTH, 8.0 if phone else 12.0, pt(12) if phone else gap_px(28), 0.0, LIFT)
	var b := _poster_button(parent, glyph, text.to_upper(), callback, size, display_font(), INK, INK, height, styles, true)
	finger_reach(b)
	b.name = "Go"
	b.set_meta("sound", "ui_confirm")
	## Read by a row that puts an ink plate under the main action on a color field (the shell's
	## panel_actions).
	b.set_meta(&"go", true)
	return b

static func quiet_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), on_field: bool = false, size: int = 16) -> Button:
	## The secondary button (the mockups' `.§-chip`): a slate slab, ink on a color field (`on_field`),
	## bold words, lighter under the pointer. Desk 48 tall; on the phone the Secondary tier (review
	## B1): 28 points tall with 13 point words (an icon alone 28 square), reaching to 44.
	if phone:
		size = PHONE_SECONDARY_TEXT
	var b := icon_button(parent, glyph, text, callback, size, PAPER) if not glyph.is_empty() else button(parent, text, callback, size)
	b.add_theme_font_override("font", bold_font())
	var fill: Color = INK if on_field else SLATE
	## A mark alone on the phone is the Icon tier: its slab hugs the mark, 28 points square.
	var icon_only: bool = phone and text.is_empty() and not glyph.is_empty()
	var styles := _face_styles(fill, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 4.0 if icon_only else 6.0, pt(3) if icon_only else gap_px(16), 0.0, 0.0)
	if icon_only:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(styles["hover"] as PosterBox).fill = SLATE_HI if on_field else LINE
	(styles["pressed"] as PosterBox).fill = SLATE_HI if on_field else LINE
	(styles["disabled"] as PosterBox).fill = Color(fill, 0.7)
	_wear(b, styles)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", PAPER)
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.5))
	b.custom_minimum_size = Vector2(pt(PHONE_SECONDARY_TALL), pt(PHONE_SECONDARY_TALL)) if phone else Vector2(48, 48)
	finger_reach(b)
	return b

static func quiet_look(b: Button, lean_px: float = 6.0) -> Button:
	## Dresses a button made elsewhere as `quiet_button` is dressed (a slate slab, lighter under the
	## pointer, the paper focus ring), for keys that were the old Ledger key (verify-a, November 30,
	## 2026: the phone's Birthstone keys and the stone browser's phone toolbar).
	var styles := _face_styles(SLATE, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, lean_px, gap_px(12), 0.0, 0.0)
	(styles["hover"] as PosterBox).fill = LINE
	(styles["pressed"] as PosterBox).fill = LINE
	(styles["disabled"] as PosterBox).fill = Color(SLATE, 0.7)
	_wear(b, styles)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.5))
	return b

static func drop_key(row: Node, words: String, tip: String) -> Button:
	## The Poster drop-down's key (the Vault's "Sort: Grade"): a leaning slate key, bold words, the
	## chevron at its right end; `drop_list` opens its list. Moved here from the stone browser when
	## the loadout's and the bench's pickers took it too (verify-a, November 30, 2026).
	var b := quiet_button(row, "", words, Callable(), false, 15)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = tip
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, 40) if not phone else Vector2(0, pt(PHONE_SECONDARY_TALL))
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var style: StyleBox = b.get_theme_stylebox(state)
		if style != null:
			var wider: StyleBox = style.duplicate()
			wider.content_margin_left = 14
			wider.content_margin_right = 30
			b.add_theme_stylebox_override(state, wider)
	var mark := DropChevron.new()
	mark.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	mark.offset_left = -26
	mark.offset_right = -10
	b.add_child(mark)
	return b

static func drop_list(b: Button, offered: Array, current: String, pick: Callable, layer_name: String = "DropMenu", plate_name: String = "Drops", prefix: String = "Drop_") -> void:
	## A drop-down's list: [key, words] on an ink plate under the key, over everything on the
	## screen. A press on one hands its key to `pick`; a press anywhere else puts the list away;
	## it goes with the key. The open one is paper with ink words (`selected_style`'s plain look).
	var view: Viewport = b.get_viewport()
	if view == null:
		return
	var layer := Control.new()
	layer.name = layer_name
	layer.theme = theme()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	view.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			layer.queue_free())
	## Bound to the list's own method, not a lambda holding it: once the list has gone (a pick, a
	## press outside) the engine drops this connection, so the key's rebuild calls nothing.
	b.tree_exiting.connect(layer.queue_free, CONNECT_ONE_SHOT)
	var plate := PanelContainer.new()
	plate.name = plate_name
	plate.add_theme_stylebox_override("panel", plate_style(null, 4.0, 8.0))
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(plate)
	var list := vbox(plate, 0)
	for entry in offered:
		var key: String = str(entry[0])
		var on: bool = key == current
		var item := button(list, str(entry[1]), func() -> void:
			if is_instance_valid(layer):
				layer.queue_free()
			pick.call(key), 13)
		item.name = prefix + key
		item.focus_mode = Control.FOCUS_NONE
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var rest := poster_box(PAPER if on else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 4.0, 0.0)
		var lit := poster_box(SLATE_HI, Color(0, 0, 0, 0), 0.0, 4.0, 0.0)
		for style in [rest, lit]:
			style.content_margin_left = 10
			style.content_margin_right = 10
			style.content_margin_top = 4
			style.content_margin_bottom = 4
		for state in ["normal", "focus", "disabled"]:
			item.add_theme_stylebox_override(state, rest)
		for state in ["hover", "pressed", "hover_pressed"]:
			item.add_theme_stylebox_override(state, lit)
		item.add_theme_color_override("font_color", INK if on else PAPER)
		item.add_theme_color_override("font_hover_color", Color.WHITE)
		item.add_theme_font_override("font", bold_font())
	## Under the key and at least as wide; over it where the screen has no room under it.
	var at: Rect2 = b.get_global_rect()
	var want: Vector2 = plate.get_combined_minimum_size()
	want.x = maxf(want.x, at.size.x)
	plate.size = want
	var screen: Vector2 = layer.get_viewport_rect().size
	var y: float = at.end.y + 4.0
	if y + want.y > screen.y:
		y = at.position.y - want.y - 4.0
	plate.position = Vector2(clampf(at.position.x, 0.0, maxf(0.0, screen.x - want.x)), maxf(0.0, y)).round()
	if not headless():
		pop_in(plate, 0.0, 0.97, 0.12)

class DropChevron extends Control:
	## The mark on a drop-down's key: a small V pointing down to the list it opens.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var centre: Vector2 = size * 0.5
		draw_polyline(PackedVector2Array([centre + Vector2(-4.5, -2.0), centre + Vector2(0.0, 2.5), centre + Vector2(4.5, -2.0)]), DeepUi.MUTED, 2.0, true)

static func menu_button(parent: Node, glyph: String, text: String, callback: Callable = Callable(), danger: bool = false) -> Button:
	## A big row on a sheet (Settings, Controls, Abandon, Back): a navy slab, leaning display words,
	## a gold mark; `danger` is a dark red slab with coral words. Desk 66 tall; phone 44 pt.
	var fill: Color = INK.lerp(DANGER, 0.2) if danger else SLATE_HI
	var styles := _face_styles(fill, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 10.0, gap_px(30), 0.0, LIFT)
	(styles["hover"] as PosterBox).fill = INK.lerp(DANGER, 0.3) if danger else LINE
	## On the phone a Primary-tier row (review B1, B2): 32 points tall, 14 point words, reaching to 44.
	var b := _poster_button(parent, glyph, text, callback, PHONE_PRIMARY_TEXT if phone else 30, display_font(), DANGER if danger else PAPER, DANGER if danger else GOLD_HI,
		pt(PHONE_PRIMARY_TALL) if phone else 66.0, styles, false)
	finger_reach(b)
	b.name = "MenuRow"
	if danger:
		b.set_meta("sound", "ui_back")
	return b

static func price_button(parent: Node, text: String, sum: int, callback: Callable = Callable(), afford: bool = true, glyph: String = "coin") -> Button:
	## "Buy .......... ◎ 90": a quiet button with the price at its right end in gold. Not afforded,
	## the price is coral and the button cannot be pressed.
	var b := quiet_button(parent, "", text, callback)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_color_override("font_color", GOLD_HI if afford else DANGER)
	priced(b, str(sum), -1, glyph)
	b.add_theme_color_override("font_color", PAPER)
	b.disabled = not afford
	return b

# --- badges, search ---------------------------------------------------------------------------------

class Badge extends Control:
	## A round count (the mockups' `.§-pip`): ink digits on a gold disc (one language for every
	## count of things to do, the owner's workshop review U2), a capsule past one digit, "99+"
	## past 99, gone at nothing.
	var count: int = 0
	var tone: Color = Color("ffd76a")
	## How tall the disc is for its digits: 1.7 alone (the mockups' 22 pixel pip), 1.4 on a tab.
	var ratio: float = 1.7
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func set_count(value: int) -> void:
		count = value
		visible = value > 0
		_fit()
		queue_redraw()
	func words() -> String:
		return "99+" if count > 99 else str(count)
	func _px() -> int:
		return DeepUi.min_text() if DeepUi.phone else DeepUi.readable(13)
	func _fit() -> void:
		var px: int = _px()
		var edge: float = roundf(float(px) * ratio)
		var wide: float = DeepUi.bold_font().get_string_size(words(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		custom_minimum_size = Vector2(maxf(edge, wide + edge * 0.45), edge)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_ENTER_TREE:
			_fit()
	func _draw() -> void:
		var h: float = size.y
		var r: float = h * 0.5
		if size.x <= h + 0.5:
			draw_circle(size * 0.5, r, tone, true, -1.0, true)
		else:
			draw_circle(Vector2(r, r), r, tone, true, -1.0, true)
			draw_circle(Vector2(size.x - r, r), r, tone, true, -1.0, true)
			draw_rect(Rect2(r, 0, size.x - h, h), tone)
		var font: Font = DeepUi.bold_font()
		var px: int = _px()
		var text: String = words()
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var base: float = (h + font.get_ascent(px) - font.get_descent(px)) * 0.5
		draw_string(font, Vector2((size.x - wide) * 0.5, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DeepUi.on_field(tone))

static func count_badge(parent: Node, count: int, tone: Color = Color(0, 0, 0, 0), tip: String = "") -> Badge:
	## The round count badge alone: put it in a row, on a tab, beside a place's name.
	var b := Badge.new()
	if tone.a > 0.0:
		b.tone = tone
	b.tooltip_text = tip
	parent.add_child(b)
	b.set_count(count)
	return b

static func search_box(parent: Node, placeholder: String, changed: Callable = Callable(), word: String = "Find") -> LineEdit:
	## The search box (the Vault's "Find"): an ink box, a loupe and `word` at its head, then the
	## field. `changed` is given the text as it changes.
	var box := PanelContainer.new()
	var rest := poster_box(INK, Color(0, 0, 0, 0), 0.0, 8.0, 0.0)
	rest.content_margin_left = gap_px(14)
	rest.content_margin_right = gap_px(10)
	var lit: PosterBox = rest.duplicate()
	lit.line = PAPER
	lit.ring = 2.0
	lit.ring_gap = 0.0
	box.add_theme_stylebox_override("panel", rest)
	box.custom_minimum_size.y = pt(40) if phone else 48.0
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(box)
	var row := hbox(box, gap_px(10))
	icon(row, "loupe", glyph_px(16, 3), PAPER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	label(row, word, 16, PAPER).add_theme_font_override("font", bold_font())
	var rule := ColorRect.new()
	rule.color = LINE
	rule.custom_minimum_size = Vector2(2, 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)
	var edit := LineEdit.new()
	edit.name = "Find"
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.clear_button_enabled = true
	set_text_size(edit, 15)
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = gap_px(4)
	edit.add_theme_stylebox_override("normal", bare)
	edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	edit.add_theme_color_override("font_placeholder_color", MUTED)
	edit.add_theme_color_override("font_color", PAPER)
	edit.add_theme_color_override("caret_color", GOLD_HI)
	row.add_child(edit)
	edit.focus_entered.connect(func() -> void: box.add_theme_stylebox_override("panel", lit))
	edit.focus_exited.connect(func() -> void: box.add_theme_stylebox_override("panel", rest))
	if changed.is_valid():
		edit.text_changed.connect(changed)
	return edit

# --- the headed card -------------------------------------------------------------------------------

class HeadedCard extends Container:
	## The headed card (KIT.md; the Spoils board's idea): a head band in its own color with a
	## kicker and a name on it, over an ink body, a foot strip for what pressing it does, and a
	## hard shadow in the head's shade. Spoils, the merchant, the landing, the tunnels, the market
	## and the bag all choose with it. Under the pointer its face lifts (CARD_LIFT) off its shadow;
	## the control itself never moves, so what was under the pointer stays under it.
	signal pressed
	var tone: Color = Color("e2b23a")
	var kicker_label: Label
	var name_label: Label
	var head_row: HBoxContainer
	var body: VBoxContainer
	var foot_row: HBoxContainer
	var state: String = "rest"
	var _family: Dictionary = {}
	var _face: VBoxContainer
	var _head: PanelContainer
	var _kicker_box: DeepUi.PosterBox
	var _inside: MarginContainer
	var _foot: PanelContainer
	var _foot_word: Label
	var _foot_mark: TextureRect = null
	var _foot_text: String = ""
	var _foot_glyph: String = "check"
	## The foot strip stands at rest too, empty (`keep_foot_room`), so filling it moves nothing.
	var _keep_foot: bool = false
	## The sizes the name steps between to fit its head (`_fit_name`): a small card asks less.
	var name_most: int = 34
	var name_least: int = 22
	## The foot as the card's commit (`set_foot_actions`): a key across it and a small put-back.
	var _foot_take: Button = null
	var _foot_back: Button = null
	var _foot_rule: ColorRect = null
	var _stamp: PanelContainer
	var _stamp_word: Label
	var _lift: float = 0.0
	var _hover: bool = false
	var _down: bool = false
	var _key_focus: bool = false
	var _why: String = ""
	var _callback: Callable
	var _tween: Tween = null

	func _init(card_tone: Variant = "gold", kicker: String = "", title: String = "", callback: Callable = Callable()) -> void:
		_callback = callback
		mouse_filter = Control.MOUSE_FILTER_STOP
		_face = VBoxContainer.new()
		_face.name = "Face"
		_face.add_theme_constant_override("separation", 0)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_face)
		_head = PanelContainer.new()
		_head.name = "Head"
		_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.add_child(_head)
		var head_line := DeepUi.hbox(_head, DeepUi.gap_px(10))
		var words := DeepUi.vbox(head_line, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kicker_label = DeepUi.small_label(words, kicker, DeepUi.INK, DeepUi.INK, 13)
		kicker_label.name = "Kicker"
		kicker_label.visible = not kicker.is_empty()
		_kicker_box = kicker_label.get_theme_stylebox("normal") as DeepUi.PosterBox
		name_label = DeepUi.label(words, title, 34, DeepUi.INK)
		name_label.name = "Name"
		name_label.add_theme_font_override("font", DeepUi.display_font())
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		## Heads in a row stay level when one name steps down to fit.
		name_label.custom_minimum_size.y = ceilf(DeepUi.display_font().get_height(DeepUi.readable(34)))
		if not DeepUi.headless():
			name_label.material = DeepUi.lean_material()
		head_row = DeepUi.hbox(head_line, DeepUi.gap_px(6))
		head_row.name = "HeadRow"
		head_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_inside = DeepUi.margin(_face, DeepUi.gap_px(18), DeepUi.gap_px(14))
		_inside.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body = DeepUi.vbox(_inside, DeepUi.gap_px(8))
		body.name = "Body"
		_foot = PanelContainer.new()
		_foot.name = "Foot"
		_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foot.visible = false
		_face.add_child(_foot)
		foot_row = DeepUi.hbox(_foot, DeepUi.gap_px(8))
		_foot_word = DeepUi.small_label(foot_row, "", DeepUi.PAPER, Color(0, 0, 0, 0), 15)
		_foot_word.name = "FootWord"
		_foot_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stamp = PanelContainer.new()
		_stamp.name = "Stamp"
		_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamp.visible = false
		_stamp.add_theme_stylebox_override("panel", DeepUi.poster_box(DeepUi.PAPER, DeepUi.INK, 4.0, 8.0, 0.0))
		var stamp_row := DeepUi.hbox(_stamp, DeepUi.gap_px(8))
		DeepUi.icon(stamp_row, "check", DeepUi.glyph_px(17 if DeepUi.phone else 20, 0), DeepUi.INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamp_word = DeepUi.label(stamp_row, "TAKEN", 17 if DeepUi.phone else 22, DeepUi.INK)
		_stamp_word.add_theme_font_override("font", DeepUi.display_font())
		if not DeepUi.headless():
			_stamp_word.material = DeepUi.lean_material()
		var stamp_style := _stamp.get_theme_stylebox("panel")
		stamp_style.content_margin_left = DeepUi.gap_px(14)
		stamp_style.content_margin_right = DeepUi.gap_px(16)
		stamp_style.content_margin_top = DeepUi.gap_px(2)
		stamp_style.content_margin_bottom = DeepUi.gap_px(2)
		add_child(_stamp)
		set_tone(card_tone)
		_take_input()
		## A long name steps down to fit the head before it is trimmed.
		resized.connect(_fit_name)
		name_label.item_rect_changed.connect(_fit_name)
		mouse_entered.connect(func() -> void:
			_hover = true
			if _pressable():
				DeepAudio.play("ui_hover", {"volume": 0.5, "gap": 0.07})
			_relift())
		mouse_exited.connect(func() -> void:
			_hover = false
			_down = false
			_relift())
		focus_entered.connect(func() -> void:
			_key_focus = not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			_relift())
		focus_exited.connect(func() -> void:
			_key_focus = false
			_relift())

	func set_tone(card_tone: Variant) -> void:
		## The head's field color (any tone `DeepUi.family` reads).
		_family = DeepUi.family(card_tone)
		tone = _family.field
		var head_style := DeepUi.poster_box(tone, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		head_style.dots = true
		head_style.content_margin_left = DeepUi.gap_px(18)
		head_style.content_margin_right = DeepUi.gap_px(14)
		head_style.content_margin_top = DeepUi.gap_px(10)
		head_style.content_margin_bottom = DeepUi.gap_px(6)
		_head.add_theme_stylebox_override("panel", head_style)
		var ink: Color = _family.ink
		kicker_label.add_theme_color_override("font_color", Color(ink, 0.82))
		if _kicker_box != null:
			_kicker_box.slash = ink
		name_label.add_theme_color_override("font_color", ink)
		_restyle()

	func set_foot(text: String, glyph: String = "check") -> void:
		## The foot strip: what pressing the card does ("Take it") and its mark.
		_foot_text = text
		_foot_glyph = glyph
		_restyle()

	func keep_foot_room(on: bool = true) -> void:
		## The foot strip stands even while it says nothing, as tall as its keys will be: a foot
		## that fills later (a chosen spoils card's "Take it") moves nothing on the card or its row
		## (mobile pass R1, December 3, 2026).
		_keep_foot = on
		_restyle()

	func foot_height() -> float:
		## How tall the foot's keys stand: a finger's on the phone, the desk's small key.
		return DeepUi.pt(32) if DeepUi.phone else 40.0

	func set_foot_actions(take: Callable, back: Callable = Callable(), words: String = "Take it") -> Button:
		## The foot as the card's commit (mobile pass R2): a key across it ("Take it ✓") and a small
		## ↺ at its end that puts the choice back. Empty callables take them away again. Returns
		## the take key (the page's Enter presses it), or null.
		if _foot_take == null:
			_foot_take = _foot_key(words, "check")
			_foot_take.name = "FootTake"
			_foot_take.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_foot_take.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_foot_take.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_foot_take.pressed.connect(func() -> void:
				var call: Callable = _foot_take.get_meta("act", Callable())
				if call.is_valid():
					call.call())
			## A thin rule between the two, so the ↺ does not read as part of Take it ✓.
			var rule := ColorRect.new()
			rule.name = "FootRule"
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rule.custom_minimum_size = Vector2(2.0, foot_height() * 0.6)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rule.color = Color(DeepUi.INK, 0.35)
			foot_row.add_child(rule)
			_foot_rule = rule
			_foot_back = _foot_key("", "reroll")
			_foot_back.name = "FootBack"
			_foot_back.tooltip_text = "Put it back"
			_foot_back.custom_minimum_size.x = foot_height()
			_foot_back.pressed.connect(func() -> void:
				var call: Callable = _foot_back.get_meta("act", Callable())
				if call.is_valid():
					call.call())
		_foot_take.text = words
		_foot_take.set_meta("act", take)
		_foot_back.set_meta("act", back)
		_foot_take.visible = take.is_valid()
		_foot_back.visible = back.is_valid()
		_foot_rule.visible = take.is_valid() and back.is_valid()
		_restyle()
		_relift()
		return _foot_take if take.is_valid() else null

	func _foot_key(words: String, glyph: String) -> Button:
		## A key on the foot strip: no plate of its own (the strip is its face), the foot's words.
		var key := Button.new()
		key.text = words
		key.focus_mode = Control.FOCUS_NONE
		key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		key.custom_minimum_size.y = foot_height()
		key.add_theme_font_override("font", _foot_word.get_theme_font("font"))
		key.add_theme_font_size_override("font_size", _foot_word.get_theme_font_size("font_size"))
		var bare := StyleBoxEmpty.new()
		for look in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			key.add_theme_stylebox_override(look, bare)
		var edge: float = DeepUi.glyph_px(15, 5)
		key.icon = GemIcons.texture(glyph, GemIcons.baked_size(edge * 1.5))
		key.add_theme_constant_override("icon_max_width", int(edge))
		key.add_theme_constant_override("h_separation", DeepUi.gap_px(8))
		key.pressed.connect(func() -> void: DeepAudio.play("ui_confirm"))
		key.visible = false
		foot_row.add_child(key)
		return key

	func set_stamp(text: String) -> void:
		_stamp_word.text = text.to_upper()

	func set_title(text: String) -> void:
		## A new name on the head, stepped down to fit as the first was.
		name_label.text = text
		name_label.set_meta(&"fitted_for", "")
		_fit_name()

	func _fit_name() -> void:
		## The name at 34 if it fits the head's room, a step smaller each time it does not, down to
		## 22 (the text floor on the phone); past that it is trimmed with an ellipsis.
		var room: float = name_label.size.x
		if room < 8.0:
			return
		var key: String = "%s|%d" % [name_label.text, int(room)]
		if str(name_label.get_meta(&"fitted_for", "")) == key:
			return
		name_label.set_meta(&"fitted_for", key)
		var face: Font = DeepUi.display_font()
		var asked: int = name_most
		while asked > name_least and face.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(asked)).x > room:
			asked -= 2 if asked - 2 >= name_least else 1
		if int(name_label.get_meta(&"text_asked", 34)) != asked:
			DeepUi.set_text_size(name_label, asked)

	func set_state(next: String, why: String = "") -> void:
		## "rest"; "chosen" (lit, lifted); "taken" (a paper frame, the TAKEN stamp inside, its foot
		## gold); "passed" (another was taken: drained, still pressable); "cannot" (drained and deaf;
		## `why` is said on its foot: "Too dear", "Locked", "Not yours").
		state = next
		_why = why
		_stamp.visible = next == "taken"
		_take_input()
		_restyle()
		_relift()
		queue_sort()

	func set_pressable(on: bool, callback: Callable = Callable()) -> void:
		if callback.is_valid():
			_callback = callback
		elif not on:
			_callback = Callable()
		set_meta("pressable", on)
		_take_input()

	func _pressable() -> bool:
		return state != "cannot" and (_callback.is_valid() or bool(get_meta("pressable", false)))

	func _take_input() -> void:
		focus_mode = Control.FOCUS_ALL if _pressable() else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _pressable() else Control.CURSOR_ARROW

	func _restyle() -> void:
		if _foot == null:
			return
		var fill: Color = DeepUi.SLATE_HI
		var ink: Color = DeepUi.PAPER
		var mark_tone: Color = _family.get("hl", DeepUi.PAPER)
		var words: String = _foot_text
		var glyph: String = _foot_glyph
		## A chosen card whose foot holds its commit ("Take it ✓ ↺") wears the gold foot a taken
		## card wears: it is not taken yet, but its foot is the thing to press (December 5, 2026).
		var committing: bool = state == "chosen" and _foot_take != null and (_foot_take.visible or _foot_back.visible)
		match state:
			"taken":
				fill = DeepUi.GOLD_HI
				ink = DeepUi.INK
				mark_tone = DeepUi.INK
			"chosen" when committing:
				fill = DeepUi.GOLD_HI
				ink = DeepUi.INK
				mark_tone = DeepUi.INK
			"cannot":
				fill = DeepUi.SLATE
				ink = DeepUi.MUTED
				mark_tone = DeepUi.DIM
				if not _why.is_empty():
					words = _why
					glyph = "lock"
		var keys: bool = _foot_take != null and (_foot_take.visible or _foot_back.visible)
		var style := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		style.content_margin_left = DeepUi.gap_px(18)
		style.content_margin_right = DeepUi.gap_px(16) if not keys else DeepUi.gap_px(6)
		## A foot kept at rest is as tall as its keys whatever it says, and has no margin over or
		## under them (the keys are the strip's height).
		var held: bool = _keep_foot or keys
		style.content_margin_top = 0.0 if held else DeepUi.gap_px(9)
		style.content_margin_bottom = 0.0 if held else DeepUi.gap_px(9)
		_foot.add_theme_stylebox_override("panel", style)
		foot_row.custom_minimum_size.y = foot_height() if held else 0.0
		_foot.visible = held or not words.is_empty()
		_foot_word.text = "" if keys else words
		_foot_word.visible = not keys
		_foot_word.add_theme_color_override("font_color", ink)
		if keys:
			for key in [_foot_take, _foot_back]:
				for look in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
					(key as Button).add_theme_color_override(look, ink)
				for look in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
					(key as Button).add_theme_color_override(look, mark_tone)
		if _foot_mark != null:
			_foot_mark.queue_free()
			_foot_mark = null
		if not glyph.is_empty() and not keys and not words.is_empty():
			_foot_mark = DeepUi.icon(foot_row, glyph, DeepUi.glyph_px(15, 5), mark_tone)
			_foot_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var drained: bool = state == "cannot" or state == "passed"
		_head.self_modulate = Color(0.5, 0.52, 0.6) if drained else Color.WHITE
		_inside.modulate = Color(1, 1, 1, 0.55 if state == "cannot" else (0.7 if drained else 1.0))
		queue_redraw()

	func _target_lift() -> float:
		## Taken, the card stays where it stood (mobile pass R1): its paper outline and the TAKEN
		## stamp inside it mark it, so nothing in the row moves under the finger.
		if state == "taken" or state == "cannot":
			return 0.0
		## A chosen card with its commit on its foot holds still too: its Take it does not move
		## under the finger that chose it (December 5, 2026; mobile pass R1).
		if state == "chosen" and _foot_take != null and _foot_take.visible:
			return 0.0
		if _down:
			return -2.0
		if state == "chosen" or (_pressable() and (_hover or (_key_focus and has_focus()))):
			return DeepUi.CARD_LIFT
		return 0.0

	func _relift() -> void:
		var target: float = _target_lift()
		queue_redraw()
		if is_equal_approx(target, _lift):
			return
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if DeepUi.headless() or not is_inside_tree():
			_set_lift(target)
			return
		_tween = create_tween()
		_tween.tween_method(_set_lift, _lift, target, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _set_lift(value: float) -> void:
		_lift = value
		queue_sort()
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			fit_child_in_rect(_face, Rect2(Vector2(0, -_lift), size))
			if _stamp.visible:
				## Inside the card at its right, across the foot of its head band and the top of its
				## body's margin (mobile pass R1: it stood out over the card's top, where the line
				## under the banner was; on the pool it covered the reward, over the foot the words).
				var s: Vector2 = _stamp.get_combined_minimum_size()
				var head_foot: float = _head.size.y if _head != null else 0.0
				fit_child_in_rect(_stamp, Rect2(Vector2(size.x - s.x - DeepUi.gap_px(8), -_lift + head_foot - s.y * 0.5), s))

	func _get_minimum_size() -> Vector2:
		return _face.get_combined_minimum_size() if _face != null else Vector2.ZERO

	func _draw() -> void:
		var face := Rect2(Vector2(0, -_lift), size)
		var drained: bool = state == "cannot" or state == "passed"
		var shade: Color = _family.get("shadow", DeepUi.INK_DEEP)
		if drained:
			shade = Color(DeepUi.INK_DEEP, 0.85)
		var depth: float = DeepUi.DEPTH
		draw_rect(Rect2(face.position + Vector2(depth, depth), size), shade)
		if state == "taken":
			draw_rect(face.grow(4.0), DeepUi.PAPER)
		elif state == "chosen":
			draw_rect(face.grow(3.0), _family.get("hi", DeepUi.PAPER))
		draw_rect(face, DeepUi.INK)
		if _key_focus and has_focus():
			draw_rect(face.grow(7.0), DeepUi.PAPER, false, 3.0)

	func _gui_input(event: InputEvent) -> void:
		if not _pressable():
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			_down = (event as InputEventMouseButton).pressed
			_relift()
			if not (event as InputEventMouseButton).pressed and Rect2(Vector2.ZERO, size).has_point((event as InputEventMouseButton).position):
				_act()
		elif event.is_action_pressed("ui_accept"):
			accept_event()
			_act()

	func _act() -> void:
		DeepAudio.play("ui_confirm")
		pressed.emit()
		if _callback.is_valid():
			_callback.call()

static func headed_card(parent: Node, tone: Variant, kicker: String, title: String, callback: Callable = Callable(), width: float = 0.0) -> HeadedCard:
	## A headed card (HeadedCard): fill `card.body`, set its foot with `set_foot("Take it")`.
	var card := HeadedCard.new(tone, kicker, title, callback)
	if width > 0.0:
		card.custom_minimum_size.x = width
	parent.add_child(card)
	return card

# --- the banner ----------------------------------------------------------------------------------

class Diamond extends Control:
	## The banner's badge: a diamond with a paper edge round an ink heart and the moment's mark.
	var glyph: String = ""
	var tone: Color = Color.WHITE
	var _mark: TextureRect = null
	func _init(mark: String, mark_tone: Color) -> void:
		glyph = mark
		tone = mark_tone
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_place)
	func _place() -> void:
		pivot_offset = size * 0.5
		if glyph.is_empty():
			return
		var edge: float = minf(size.x, size.y) * 0.42
		if _mark == null:
			_mark = TextureRect.new()
			_mark.texture = DeepUi.GemIcons.texture(glyph, DeepUi.GemIcons.baked_size(edge * 1.5))
			_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_mark.modulate = tone
			add_child(_mark)
		_mark.size = Vector2(edge, edge)
		_mark.position = (size - _mark.size) * 0.5
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		for layer in [[r, DeepUi.INK_DEEP, Vector2(5, 5)], [r, DeepUi.PAPER, Vector2.ZERO], [r * 0.8, DeepUi.INK, Vector2.ZERO]]:
			var rr: float = layer[0]
			var at: Vector2 = c + (layer[2] as Vector2)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -rr), at + Vector2(rr, 0), at + Vector2(0, rr), at + Vector2(-rr, 0)]), layer[1])

class Banner extends Container:
	## The banner for a moment ("Spoils of the fight", "Locked in", "The landing"): a leaning
	## field strip in its tone with halftone dots and a hard shadow, a diamond badge at its left
	## end, the words in display capitals (ink over a pale shadow), an ink box at its right end
	## for a number (`set_aside`), and the moment's sentence on an ink strip under it.
	var name_label: Label
	var line_label: Label
	var _family: Dictionary = {}
	var _strip: PanelContainer
	var _row: HBoxContainer
	var _badge: DeepUi.Diamond
	var _aside: PanelContainer
	var _aside_row: HBoxContainer
	var _aside_value: Label
	var _aside_words: Label
	var _aside_mark: TextureRect = null
	var _line: PanelContainer
	var _offset: float = 0.0
	var _edge: float = 0.0

	func _init(text: String = "", tone: Variant = "gold", glyph: String = "", line: String = "") -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_family = DeepUi.family(tone)
		var size_asked: int = 60
		var px: float = float(DeepUi.readable(size_asked))
		var pad: float = DeepUi.gap_px(10)
		var strip_h: float = ceilf(DeepUi.display_font().get_height(int(px))) + pad * 2.0
		_edge = roundf(strip_h * 1.16)
		_strip = PanelContainer.new()
		_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := DeepUi.poster_box(_family.field, _family.shadow, 10.0, roundf(strip_h * 0.2), 0.0)
		style.dots = true
		## The mockups' lighter band across the strip's first third.
		style.sheen = Color(_family.hi, 0.75)
		style.sheen_share = 0.34
		style.content_margin_left = _edge * 0.5 + DeepUi.gap_px(26)
		style.content_margin_right = DeepUi.gap_px(26)
		style.content_margin_top = pad
		style.content_margin_bottom = pad
		_strip.add_theme_stylebox_override("panel", style)
		add_child(_strip)
		_row = DeepUi.hbox(_strip, DeepUi.gap_px(20))
		name_label = DeepUi.label(_row, text, size_asked, _family.ink)
		name_label.name = "Name"
		name_label.uppercase = true
		name_label.add_theme_font_override("font", DeepUi.display_font())
		DeepUi.name_look(name_label, size_asked, Color(_family.c1, 0.85) if _family.ink == DeepUi.INK else Color(DeepUi.INK, 0.9))
		## Never trimmed: the banner is as wide as its words (a screen with less room sets
		## `name_label` smaller through DeepUi.set_text_size).
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_aside = PanelContainer.new()
		_aside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aside.visible = false
		_aside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var aside_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 10.0, 0.0)
		aside_style.content_margin_left = DeepUi.gap_px(22)
		aside_style.content_margin_right = DeepUi.gap_px(22)
		aside_style.content_margin_top = DeepUi.gap_px(4)
		aside_style.content_margin_bottom = DeepUi.gap_px(6)
		_aside.add_theme_stylebox_override("panel", aside_style)
		_row.add_child(_aside)
		_aside_row = DeepUi.hbox(_aside, DeepUi.gap_px(10))
		_aside_value = DeepUi.label(_aside_row, "", 50, _family.hl)
		_aside_value.name = "AsideValue"
		_aside_value.add_theme_font_override("font", DeepUi.display_font())
		DeepUi.name_look(_aside_value, 50, _family.shadow)
		_aside_words = DeepUi.small_label(_aside_row, "", DeepUi.PAPER, Color(0, 0, 0, 0), 15)
		_aside_words.name = "AsideWords"
		_badge = DeepUi.Diamond.new(glyph, _family.hl)
		add_child(_badge)
		_line = PanelContainer.new()
		_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 8.0, 0.0)
		line_style.content_margin_left = DeepUi.gap_px(26)
		line_style.content_margin_right = DeepUi.gap_px(26)
		line_style.content_margin_top = DeepUi.gap_px(7)
		line_style.content_margin_bottom = DeepUi.gap_px(8)
		_line.add_theme_stylebox_override("panel", line_style)
		add_child(_line)
		line_label = DeepUi.label(_line, line, 17, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		line_label.name = "Line"
		line_label.add_theme_font_override("font", DeepUi.bold_font())
		_line.visible = not line.is_empty()

	func set_line(text: String) -> void:
		line_label.text = DeepUi.phone_words(text)
		_line.visible = not text.is_empty()
		update_minimum_size()
		queue_sort()

	func set_aside(value: String, words: String = "", glyph: String = "") -> void:
		## The ink box at the banner's right end: a number in the tone's light ("+21") and its word
		## ("PYRITE"), a mark before the number when given.
		_aside.visible = not value.is_empty()
		_aside_value.text = value
		_aside_words.text = words
		_aside_words.visible = not words.is_empty()
		if _aside_mark != null:
			_aside_mark.queue_free()
			_aside_mark = null
		if not glyph.is_empty():
			_aside_mark = DeepUi.icon(_aside_row, glyph, DeepUi.glyph_px(26, 0), _family.hl)
			_aside_row.move_child(_aside_mark, 0)

	func slam(delay: float = 0.0) -> void:
		## Arrives: slides in from the left as it fades in, and its badge pops as it lands.
		if DeepUi.headless():
			return
		modulate.a = 0.0
		_set_offset(-DeepUi.pt(36) if DeepUi.phone else -70.0)
		var tween := create_tween()
		if delay > 0.0:
			tween.tween_interval(delay)
		tween.tween_method(_set_offset, _offset, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(self, "modulate:a", 1.0, 0.2)
		tween.tween_callback(func() -> void: DeepUi.pulse(_badge, 1.14, 0.3))

	func _set_offset(value: float) -> void:
		_offset = value
		queue_sort()

	func _strip_height() -> float:
		return _strip.get_combined_minimum_size().y

	func _get_minimum_size() -> Vector2:
		if _strip == null:
			return Vector2.ZERO
		var strip: Vector2 = _strip.get_combined_minimum_size()
		var edge: float = maxf(_edge, strip.y * 1.1)
		var over: float = maxf(0.0, (edge - strip.y) * 0.5)
		var wide: float = strip.x + edge * 0.5
		var tall: float = strip.y + over * 2.0
		if _line.visible:
			var line: Vector2 = _line.get_combined_minimum_size()
			wide = maxf(wide, line.x + edge * 0.5)
			tall = strip.y + over + DeepUi.gap_px(8) + line.y
		return Vector2(wide, tall)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN and _strip != null:
			var strip: Vector2 = _strip.get_combined_minimum_size()
			var edge: float = maxf(_edge, strip.y * 1.1)
			var over: float = maxf(0.0, (edge - strip.y) * 0.5)
			fit_child_in_rect(_badge, Rect2(Vector2(_offset, 0.0), Vector2(edge, edge)))
			fit_child_in_rect(_strip, Rect2(Vector2(edge * 0.5 + _offset, over), Vector2(maxf(strip.x, size.x - edge * 0.5), strip.y)))
			if _line.visible:
				var line: Vector2 = _line.get_combined_minimum_size()
				var mid: float = edge * 0.5 + (size.x - edge * 0.5) * 0.5
				fit_child_in_rect(_line, Rect2(Vector2(mid - line.x * 0.5 + _offset * 0.6, over + strip.y + DeepUi.gap_px(8)), line))

static func banner(parent: Node, text: String, tone: Variant = "gold", glyph: String = "", line: String = "") -> Banner:
	## The banner for a moment (Banner). Call `slam()` on it to bring it in.
	var b := Banner.new(text, tone, glyph, line)
	parent.add_child(b)
	return b

# --- the signpost ----------------------------------------------------------------------------------

class Signpost extends Container:
	## A signpost in a room (landing.png's ways down, the lift and the well; merchant.png's Scales
	## and Lens): a block of its tone with halftone dots and its mark, an ink plate with a kicker
	## and a name (and an aside, a price), a hard edge of its tone along its right and foot, and a
	## pointer at the thing it names ("down", "up", "left", "right" or ""). Pressable: its face
	## lifts under the pointer while the control stays put.
	signal pressed
	var kicker_label: Label
	var name_label: Label
	var aside_row: HBoxContainer
	var point: String = "down"
	var disabled: bool = false:
		set(value):
			disabled = value
			_take_input()
			modulate = Color(1, 1, 1, 0.6) if value else Color.WHITE
			queue_redraw()
	var _family: Dictionary = {}
	var _face: HBoxContainer
	var _block: PanelContainer
	var _plate: PanelContainer
	var _lift: float = 0.0
	var _hover: bool = false
	var _down: bool = false
	var _key_focus: bool = false
	var _callback: Callable
	var _tween: Tween = null

	func _init(tone: Variant = "gold", glyph: String = "", kicker: String = "", title: String = "", callback: Callable = Callable(), point_to: String = "down") -> void:
		_callback = callback
		point = point_to
		_family = DeepUi.family(tone)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_face = HBoxContainer.new()
		_face.name = "Face"
		_face.add_theme_constant_override("separation", 0)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_face)
		_block = PanelContainer.new()
		_block.name = "Block"
		_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var block_style := DeepUi.poster_box(_family.field, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		block_style.dots = true
		block_style.content_margin_left = DeepUi.gap_px(14)
		block_style.content_margin_right = DeepUi.gap_px(14)
		_block.add_theme_stylebox_override("panel", block_style)
		_face.add_child(_block)
		var mark := DeepUi.icon(_block, glyph, DeepUi.glyph_px(24, 4), _family.ink)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_plate = PanelContainer.new()
		_plate.name = "Plate"
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plate_style := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 0.0, 0.0)
		plate_style.content_margin_left = DeepUi.gap_px(16)
		plate_style.content_margin_right = DeepUi.gap_px(20)
		plate_style.content_margin_top = DeepUi.gap_px(8)
		plate_style.content_margin_bottom = DeepUi.gap_px(9)
		_plate.add_theme_stylebox_override("panel", plate_style)
		_face.add_child(_plate)
		var words := DeepUi.vbox(_plate, 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		kicker_label = DeepUi.small_label(words, kicker, DeepUi.PAPER, Color(0, 0, 0, 0), 12)
		kicker_label.name = "Kicker"
		kicker_label.visible = not kicker.is_empty()
		var line := DeepUi.hbox(words, DeepUi.gap_px(12))
		name_label = DeepUi.label(line, title, 26, DeepUi.PAPER)
		name_label.name = "Name"
		name_label.add_theme_font_override("font", DeepUi.display_font())
		if not DeepUi.headless():
			name_label.material = DeepUi.lean_material()
		aside_row = DeepUi.hbox(line, DeepUi.gap_px(4))
		aside_row.name = "Aside"
		aside_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_take_input()
		mouse_entered.connect(func() -> void:
			_hover = true
			if _pressable():
				DeepAudio.play("ui_hover", {"volume": 0.5, "gap": 0.07})
			_relift())
		mouse_exited.connect(func() -> void:
			_hover = false
			_down = false
			_relift())
		focus_entered.connect(func() -> void:
			_key_focus = not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			_relift())
		focus_exited.connect(func() -> void:
			_key_focus = false
			_relift())

	func set_aside(value: String, glyph: String = "coin") -> void:
		## A price after the name ("◎ 25"), in gold.
		for child in aside_row.get_children():
			child.queue_free()
		if value.is_empty():
			return
		if not glyph.is_empty():
			DeepUi.icon(aside_row, glyph, DeepUi.glyph_px(15, 2), DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.label(aside_row, value, 18, DeepUi.GOLD_HI).add_theme_font_override("font", DeepUi.bold_font())

	func _pressable() -> bool:
		return not disabled and _callback.is_valid()

	func _take_input() -> void:
		focus_mode = Control.FOCUS_ALL if _pressable() else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _pressable() else Control.CURSOR_ARROW

	func _relift() -> void:
		var target: float = 0.0
		if _pressable():
			target = -2.0 if _down else (DeepUi.LIFT + 1.0 if _hover or (_key_focus and has_focus()) else 0.0)
		queue_redraw()
		if is_equal_approx(target, _lift):
			return
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if DeepUi.headless() or not is_inside_tree():
			_set_lift(target)
			return
		_tween = create_tween()
		_tween.tween_method(_set_lift, _lift, target, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _set_lift(value: float) -> void:
		_lift = value
		queue_sort()
		queue_redraw()

	func _reach() -> Vector2:
		## Room the pointer takes beside the face, on the side it points to.
		var tip: float = DeepUi.gap_px(12)
		match point:
			"down":
				return Vector2(0, tip)
			"right":
				return Vector2(tip, 0)
		return Vector2.ZERO

	func _get_minimum_size() -> Vector2:
		if _face == null:
			return Vector2.ZERO
		var face: Vector2 = _face.get_combined_minimum_size()
		var extra: float = DeepUi.gap_px(12)
		return face + Vector2(6, 6) + Vector2(extra if point == "right" or point == "left" else 0.0, extra if point == "down" or point == "up" else 0.0)

	func _rest_rect() -> Rect2:
		## Where the face rests: the pointer's room kept on its side, the hard edge's 6 pixels kept.
		var face: Vector2 = _face.get_combined_minimum_size()
		var extra: float = DeepUi.gap_px(12)
		var sideways: bool = point == "left" or point == "right"
		var at := Vector2(extra if point == "left" else 0.0, extra if point == "up" else 0.0)
		return Rect2(at, Vector2(maxf(face.x, size.x - (extra if sideways else 0.0) - 6.0), face.y))

	func _face_rect() -> Rect2:
		var rest: Rect2 = _rest_rect()
		return Rect2(rest.position + Vector2(0, -_lift), rest.size)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN and _face != null:
			var r: Rect2 = _face_rect()
			fit_child_in_rect(_face, r)
			## The block is square, as tall as the plate.
			_block.custom_minimum_size.x = r.size.y

	func _draw() -> void:
		var r: Rect2 = _face_rect()
		var rest: Rect2 = _rest_rect()
		## The tone's hard edge stays where the face rests.
		draw_rect(Rect2(rest.position + Vector2(6, 6), rest.size), _family.lo)
		var tip: float = DeepUi.gap_px(12)
		var tone: Color = _family.field
		var mid := Vector2(rest.position.x + rest.size.x * 0.6, rest.get_center().y)
		match point:
			"down":
				draw_colored_polygon(PackedVector2Array([Vector2(mid.x - tip, rest.end.y + 4), Vector2(mid.x + tip, rest.end.y + 4), Vector2(mid.x, rest.end.y + 4 + tip)]), tone)
			"up":
				draw_colored_polygon(PackedVector2Array([Vector2(mid.x - tip, rest.position.y), Vector2(mid.x, rest.position.y - tip), Vector2(mid.x + tip, rest.position.y)]), tone)
			"right":
				draw_colored_polygon(PackedVector2Array([Vector2(rest.end.x + 4, mid.y - tip), Vector2(rest.end.x + 4 + tip, mid.y), Vector2(rest.end.x + 4, mid.y + tip)]), tone)
			"left":
				draw_colored_polygon(PackedVector2Array([Vector2(rest.position.x, mid.y - tip), Vector2(rest.position.x - tip, mid.y), Vector2(rest.position.x, mid.y + tip)]), tone)
		if _key_focus and has_focus():
			draw_rect(r.grow(6.0), DeepUi.PAPER, false, 3.0)

	func _gui_input(event: InputEvent) -> void:
		if not _pressable():
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			_down = (event as InputEventMouseButton).pressed
			_relift()
			if not (event as InputEventMouseButton).pressed and Rect2(Vector2.ZERO, size).has_point((event as InputEventMouseButton).position):
				DeepAudio.play("ui_tap")
				pressed.emit()
				_callback.call()
		elif event.is_action_pressed("ui_accept"):
			accept_event()
			DeepAudio.play("ui_tap")
			pressed.emit()
			_callback.call()

static func signpost(parent: Node, tone: Variant, glyph: String, kicker: String, title: String, callback: Callable = Callable(), point: String = "down") -> Signpost:
	## A signpost (Signpost): a room's way down, its lift, its well, a stall's Scales or Lens.
	var s := Signpost.new(tone, glyph, kicker, title, callback, point)
	parent.add_child(s)
	return s

# --- the health bar --------------------------------------------------------------------------------

class HealthBar extends Control:
	## The health bar (KIT.md; the mockups' `bar_vitals`, `ZZ-hbar`): straight, its right end
	## leaning with its plate ("lean") or its corners cut ("cut"). Health green on the empty track,
	## coral and throbbing at a quarter or less; poison the hatched violet stretch at the end of the
	## health it will take; block a thin blue strip riding on top ("ride", full and thicker past full
	## health) or hatched over the bar's far end ("end", a creature's). A foe's health is coral on
	## its well. The fill eases to a new value and a pale ghost of what was lost trails it.
	var foe: bool = false:
		set(value):
			foe = value
			block_style = "end" if value else "ride"
			queue_redraw()
	var shape: String = "lean":
		set(value):
			shape = value
			queue_redraw()
	var block_style: String = "ride"
	var hp: int = 0
	var most: int = 1
	var block: int = 0
	var poison: int = 0
	var _shown: float = -1.0
	var _ghost: float = 0.0
	var _clock: float = 0.0
	var _throb: float = 0.0

	func _init(height: float = 14.0) -> void:
		custom_minimum_size = Vector2(60, height)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func set_health(new_hp: int, new_most: int, new_block: int = 0, new_poison: int = 0) -> void:
		most = maxi(1, new_most)
		var was: float = share()
		hp = maxi(0, new_hp)
		block = maxi(0, new_block)
		poison = maxi(0, new_poison)
		var now: float = share()
		if _shown < 0.0 or not is_inside_tree() or DeepUi.headless():
			_shown = now
			_ghost = now
		elif now < was and _ghost < _shown:
			_ghost = _shown
		set_process(true)
		queue_redraw()

	func share() -> float:
		return clampf(float(hp) / float(maxi(1, most)), 0.0, 1.0)

	func low() -> bool:
		return share() <= 0.25

	func _process(delta: float) -> void:
		var target: float = share()
		var settled := true
		if not is_equal_approx(_shown, target):
			_shown = move_toward(_shown, target, maxf(0.4, absf(target - _shown) * 6.0) * delta)
			settled = false
		if _ghost > _shown:
			_clock += delta
			if _clock > 0.35:
				_ghost = move_toward(_ghost, _shown, 0.55 * delta)
			settled = false
		else:
			_ghost = _shown
			_clock = 0.0
		if low() and hp > 0 and not DeepUi.headless():
			_throb += delta
			settled = false
		queue_redraw()
		if settled:
			set_process(false)

	func _span(rect: Rect2, a: float, b: float, lean_px: float, color: Color) -> void:
		## The stretch of `rect` from share `a` to share `b`, its right end clipped to the bar's lean.
		if b <= a or rect.size.x <= 0.0 or color.a <= 0.0:
			return
		var x0: float = rect.position.x + rect.size.x * a
		var x1: float = rect.position.x + rect.size.x * b
		var top_end: float = minf(x1, rect.end.x)
		var foot_end: float = minf(x1, rect.end.x - lean_px)
		var foot_start: float = minf(x0, foot_end)
		if top_end - x0 < 0.3:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(x0, rect.position.y), Vector2(top_end, rect.position.y), Vector2(foot_end, rect.end.y),
			Vector2(foot_start, rect.end.y)]), color)

	func _hatch(rect: Rect2, a: float, b: float, lean_px: float, base: Color, stripe: Color) -> void:
		## A hatched stretch: `base` with diagonal stripes of `stripe` every 5 pixels, clipped to it.
		if b <= a:
			return
		if base.a > 0.0:
			_span(rect, a, b, lean_px, base)
		var x0: float = rect.position.x + rect.size.x * a
		var x1: float = minf(rect.position.x + rect.size.x * b, rect.end.x)
		var h: float = rect.size.y
		var x: float = x0 - h
		while x < x1:
			var p := Vector2(x, rect.end.y)
			var q := Vector2(x + h, rect.position.y)
			var t0: float = maxf(0.0, (x0 - x) / h)
			var t1: float = minf(1.0, (x1 - x) / h)
			if t1 > t0:
				draw_line(p.lerp(q, t0), p.lerp(q, t1), stripe, 1.6, true)
			x += 5.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 3.0:
			return
		var ride: bool = block_style == "ride"
		var bar := Rect2(Vector2.ZERO, size)
		var strip_h: float = 0.0
		if ride:
			strip_h = maxf(2.0, roundf(h * 0.24))
			var gap: float = maxf(1.0, roundf(h * 0.07))
			## A bar too short to give the riding strip its row and still show its health under it
			## (the run strip's 5 px bar kept a 2 px track whose fill was 0 px tall: an empty bar,
			## December 9, 2026) has no strip: block, if any, is hatched over its far end instead.
			var under: float = h - strip_h - gap
			if under - 2.0 * clampf(roundf(under * 0.14), 1.0, 3.0) < 2.0:
				ride = false
				strip_h = 0.0
			else:
				bar = Rect2(Vector2(0, strip_h + gap), Vector2(w, under))
		var lean_px: float = minf(7.0, bar.size.y * 0.3) if shape == "lean" else 0.0
		var cut: float = minf(5.0, bar.size.y * 0.25) if shape == "cut" else 0.0
		var track: Color = DeepUi.HP_WELL if foe else DeepUi.INK
		if cut > 0.0:
			var r := bar
			draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + cut, r.position.y), Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
				Vector2(r.end.x, r.end.y - cut), Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x + cut, r.end.y), Vector2(r.position.x, r.end.y - cut),
				Vector2(r.position.x, r.position.y + cut)]), track)
		else:
			_span(bar, 0.0, 1.0, lean_px, track)
		var inset: float = 0.0 if foe else clampf(roundf(bar.size.y * 0.14), 1.0, 3.0)
		if cut > 0.0:
			inset = maxf(inset, roundf(cut * 0.6))
		var inner := bar.grow(-inset)
		var inner_lean: float = lean_px * inner.size.y / maxf(1.0, bar.size.y)
		if not foe:
			_span(inner, 0.0, 1.0, inner_lean, DeepUi.HP_TRACK)
		var tone: Color = DeepUi.CORAL if foe else (DeepUi.DANGER if low() else DeepUi.HP_FILL)
		if low() and hp > 0 and not foe:
			## The mockups' throb: down to 72% and back over 3.2 seconds.
			tone.a = lerpf(1.0, 0.72, 0.5 - 0.5 * cos(_throb * PI / 1.6))
		if _ghost > _shown:
			_span(inner, _shown, _ghost, inner_lean, Color(1, 0.92, 0.8, 0.55))
		if _shown > 0.0:
			_span(inner, 0.0, _shown, inner_lean, tone)
		if poison > 0 and _shown > 0.0:
			var taken: float = minf(float(poison) / float(maxi(1, most)), _shown)
			_hatch(inner, _shown - taken, _shown, inner_lean, DeepUi.POISON_VIOLET, DeepUi.INK)
		if block > 0:
			var share_b: float = float(block) / float(maxi(1, most))
			if ride:
				var over: bool = block > most
				var strip := Rect2(0, 0, w, strip_h)
				if over:
					strip = Rect2(0, -strip_h * 0.5, w, strip_h * 1.5)
				var strip_lean: float = lean_px * strip.size.y / maxf(1.0, bar.size.y)
				_span(strip, 0.0, minf(1.0, share_b), strip_lean, DeepUi.BLOCK_HI if over else DeepUi.BLOCK)
				if over:
					var under := Rect2(strip.position.x, strip.end.y - strip.size.y / 3.0, strip.size.x, strip.size.y / 3.0)
					_span(under, 0.0, 1.0, strip_lean / 3.0, DeepUi.BLOCK)
			else:
				_hatch(inner, maxf(0.0, 1.0 - share_b), 1.0, inner_lean, Color(0, 0, 0, 0), Color(DeepUi.BLOCK, 0.95))

static func health_bar(parent: Node, height: float = 14.0, foe: bool = false, shape: String = "lean") -> HealthBar:
	## The one health bar (HealthBar) for the dock, the party's tabs, a creature's tag, the target's
	## panel and the run's strip. `height` is the desk's pixels; the phone draws it half again as tall.
	var b := HealthBar.new(height * 1.5 if phone else height)
	b.foe = foe
	b.shape = shape
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

# --- status chips ------------------------------------------------------------------------------------

static func chip_tone(kind: String) -> Color:
	## A chip's family: what harms coral, what helps green, what lasts the run gold, a creature's
	## trait violet, block blue, stun yellow.
	match kind:
		"harm":
			return DANGER
		"help":
			return GO_HI
		"run":
			return GOLD_HI
		"trait":
			return TRAIT
		"block":
			return BLOCK
		"stun":
			return STUN
	return MUTED

static func chip_ink(tone: Color) -> Color:
	## What is written on a chip of `tone`: ink on anything but the darkest.
	return INK if tone.get_luminance() > 0.28 else PAPER

static func chip_style(tone: Color, pad_x: float = 8.0, pad_y: float = 2.0) -> PosterBox:
	## A status chip's plate (the mockups' `ZZ-chip`): flat in its tone, leaning 5 pixel ends, no outline.
	var box := poster_box(tone, Color(0, 0, 0, 0), 0.0, 5.0, 0.0)
	box.content_margin_left = gap_px(pad_x)
	box.content_margin_right = gap_px(pad_x + 2.0)
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

static func draw_turns(item: CanvasItem, rect: Rect2, left: int, tone: Color, most: int = 5) -> void:
	## The turns an effect has left, under (or over) its chip: one small leaning segment a turn,
	## at most `most` of them (the chip's number says the rest), centred in `rect`. An effect with
	## no clock (`left` < 0) wears a ghost bar, so chips with and without one share a baseline.
	if left == 0 or rect.size.x < 2.0 or rect.size.y < 1.0:
		return
	if left < 0:
		item.draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.25, rect.size.x, maxf(1.0, rect.size.y * 0.5)), Color(INK, 0.35))
		return
	var count: int = mini(left, maxi(1, most))
	var gap: float = maxf(1.0, roundf(rect.size.y * 0.5))
	var seg: float = minf(rect.size.y * 2.25, (rect.size.x - gap * float(count - 1)) / float(count))
	var total: float = seg * float(count) + gap * float(count - 1)
	var x: float = rect.position.x + (rect.size.x - total) * 0.5
	var tilt: float = minf(rect.size.y * 0.75, seg * 0.3)
	for i in range(count):
		item.draw_colored_polygon(PackedVector2Array([Vector2(x + tilt, rect.position.y), Vector2(x + seg, rect.position.y),
			Vector2(x + seg - tilt, rect.end.y), Vector2(x, rect.end.y)]), tone)
		x += seg + gap

class TurnsBar extends Control:
	var left: int = -1
	var tone: Color = Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		DeepUi.draw_turns(self, Rect2(Vector2.ZERO, size), left, tone)

static func status_chip(parent: Node, glyph: String, value: String, tone: Color, turns: int = -1, up: bool = false, line: String = "") -> Control:
	## A whole status chip for any screen but the fight's own rows (view/battle/effect_chips.gd
	## draws those with chip_style and draw_turns): the plate, its mark and number in ink, the
	## turns bar under it (over it when `up`). `line` is said on hover and on a hold.
	var holder := VBoxContainer.new()
	holder.name = "StatusChip"
	holder.add_theme_constant_override("separation", 3)
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(holder)
	var plate_box := PanelContainer.new()
	plate_box.name = "Plate"
	plate_box.add_theme_stylebox_override("panel", chip_style(tone))
	plate_box.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(plate_box)
	var ink: Color = chip_ink(tone)
	var row := hbox(plate_box, gap_px(5))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon(row, glyph, glyph_px(15, 0), ink).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not value.is_empty():
		var number := label(row, value, 15, ink)
		number.name = "Value"
		number.add_theme_font_override("font", bold_font())
	var bar := TurnsBar.new()
	bar.left = turns
	bar.tone = tone
	bar.custom_minimum_size = Vector2(0, pt(3) if phone else 4.0)
	holder.add_child(bar)
	if up:
		holder.move_child(bar, 0)
	if not line.is_empty():
		plate_box.focus_mode = Control.FOCUS_ALL
		var title: String = value
		load("res://view/ui/tips.gd").attach(plate_box, func() -> Control: return load("res://view/ui/plates.gd").words(title, line, "", tone))
		if phone:
			reach(plate_box, Vector2(pt(4), pt(8)))
	return holder

# --- Poster motion -----------------------------------------------------------------------------------

static func slam(control: Control, delay: float = 0.0, from: float = -70.0, seconds: float = 0.36) -> void:
	## Slides in from `from` pixels to the left as it fades in (the mockups' slam): a banner, a big
	## name, a title strip. A control in a container is put back where its container says at the end.
	if headless() or control == null or not is_instance_valid(control):
		return
	if control is Banner:
		(control as Banner).slam(delay)
		return
	control.modulate.a = 0.0
	var home: Array = [Vector2.ZERO]
	var tween := control.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func() -> void: home[0] = control.position)
	tween.tween_method(func(t: float) -> void:
		control.position.x = (home[0] as Vector2).x + from * (1.0 - t)
		control.modulate.a = minf(1.0, t * 1.6), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		control.position.x = (home[0] as Vector2).x
		control.modulate.a = 1.0
		if control.get_parent() is Container:
			(control.get_parent() as Container).queue_sort())

class Wipe extends Control:
	## A band of `tone` crossing left to right. With `old` (the picture that stood here the frame
	## before), the old picture holds right of the band and the new one shows behind it.
	const BAND: float = 14.0
	const LEAN: float = 0.05
	var tone: Color = Color.WHITE
	var progress: float = 0.0
	var old: Texture2D = null
	## Shapes (this control's coordinates) the band keeps off: what is drawn over the page there.
	var cover: Array = []
	func _draw() -> void:
		if old == null:
			## 0 to 0.45: a flat sweep grows from the left to the whole; then its left edge runs off right.
			var lead: float = minf(1.0, progress / 0.45)
			var tail: float = 0.0 if progress < 0.45 else (progress - 0.45) / 0.55
			draw_rect(Rect2(size.x * tail, 0, size.x * (lead - tail), size.y), tone)
			return
		## The edge leans as the menu column does (top ahead of the foot); it starts with all of the
		## old in view and ends with the band past the right side.
		var w: float = size.x
		var h: float = size.y
		var lean: float = h * LEAN
		var edge: float = progress * (w + lean + BAND)
		var old_side := PackedVector2Array([Vector2(edge, 0), Vector2(w + lean, 0), Vector2(w + lean, h), Vector2(edge - lean, h)])
		var uvs := PackedVector2Array()
		for point in old_side:
			uvs.append(Vector2(point.x / maxf(w, 1.0), point.y / maxf(h, 1.0)))
		if edge - lean < w:
			draw_colored_polygon(old_side, Color.WHITE, uvs, old)
		var pieces: Array = [PackedVector2Array([Vector2(edge - BAND, 0), Vector2(edge, 0), Vector2(edge - lean, h), Vector2(edge - lean - BAND, h)])]
		for shape in cover:
			var left: Array = []
			for piece in pieces:
				## The cover all reaches a screen edge, so cutting it from the band leaves no holes.
				left.append_array(Geometry2D.clip_polygons(piece, shape))
			pieces = left
		for piece in pieces:
			## Cutting leaves slivers with no area along shared edges; they cannot be drawn.
			if (piece as PackedVector2Array).size() >= 3 and not Geometry2D.triangulate_polygon(piece).is_empty():
				draw_colored_polygon(piece, tone)

static func wipe(over: Control, tone: Color, seconds: float = 0.5, host: Control = null, cover: Array = []) -> bool:
	## A band of `tone` across `over`, left to right and gone: a field re-inking to a new color. What
	## `over` showed the frame before (the viewport still holds it until this frame is drawn) stays
	## right of the band, so the old page gives way to the new one under it rather than the new one
	## showing at once. True when it caught that old picture; false when it fell back to a flat sweep.
	## With `host` (a layer holding `over`), the wipe is drawn last in that layer rather than over the
	## whole screen, so whatever lies above the layer (the menu, the logo) stays over the band. The
	## band also keeps off `cover` (polygons in canvas coordinates): ink drawn under the page that
	## should still read as lying over it (the menu's column, the logo's head).
	if headless() or over == null or not over.is_inside_tree() or over.size.x < 1.0 or over.size.y < 1.0:
		return false
	var holder: Control = host if host != null and host.is_inside_tree() else over
	for child in holder.get_children():
		if child is Wipe:
			## One still running is in the picture caught below; the new one carries on from it.
			child.queue_free()
	var sweep := Wipe.new()
	sweep.tone = tone
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweep.top_level = holder == over
	sweep.clip_contents = true
	var local := Rect2(Vector2.ZERO, over.size)
	var shot: Dictionary = _wipe_shot(over)
	if not shot.is_empty():
		sweep.old = shot.texture
		local = shot.local
	holder.add_child(sweep)
	sweep.global_position = over.global_position + local.position
	sweep.size = local.size
	var to_local: Transform2D = sweep.get_global_transform().affine_inverse()
	for shape in cover:
		sweep.cover.append(to_local * (shape as PackedVector2Array))
	var tween := sweep.create_tween()
	tween.tween_method(func(t: float) -> void:
		if holder != over and sweep.get_index() != holder.get_child_count() - 1:
			## Kept last in its layer: the page goes on adding parts under it.
			holder.move_child(sweep, -1)
		sweep.progress = t
		sweep.queue_redraw(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(sweep.queue_free)
	return sweep.old != null

static func _wipe_shot(over: Control) -> Dictionary:
	## The last drawn frame's pixels under `over`, cut to what is on screen: {texture, local} with
	## `local` the part of `over` (its own coordinates) the picture covers. Empty when there is none.
	var port: Viewport = over.get_viewport()
	if port == null or port.get_texture() == null:
		return {}
	var frame: Image = port.get_texture().get_image()
	if frame == null or frame.is_empty():
		return {}
	var to_screen: Transform2D = port.get_final_transform() * over.get_global_transform_with_canvas()
	var on_screen: Rect2 = to_screen * Rect2(Vector2.ZERO, over.size)
	var pixels := Rect2i(on_screen.position.round(), on_screen.size.round()).intersection(Rect2i(Vector2i.ZERO, frame.get_size()))
	if pixels.size.x < 2 or pixels.size.y < 2:
		return {}
	var cut: Image = frame.get_region(pixels)
	return {"texture": ImageTexture.create_from_image(cut), "local": to_screen.affine_inverse() * Rect2(pixels)}
