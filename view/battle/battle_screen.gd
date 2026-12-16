extends Control
## The fight, seen from the party's own eyes.
##
## The room is the mine stage's: during a run it is the room the party walked into, and a
## screen shown on its own (a gallery shot) makes a stage of its own. Creatures stand in an
## arc facing the camera; each wears an inset tag at its feet with its action dice standing in
## it (creature_tag.gd), and the ledger at the side of the room reads one of them in full
## (enemy_panel.gd). A player's rail, dice and forecast sit in a dock at the bottom, one page a
## player; in a party
## a tab a player rides on top of the dock (the reader's first) with their buffs over it, and
## the dock follows the turn from rail to rail as each one fires.
##
## Every event is played as something physical: a gem that fires throws a bolt of its own
## color from its socket to what it hits; a blow lands with sparks, light, a shockwave, a
## camera kick and a number; a creature rears before it strikes and the view flinches when
## it lands. Nothing here decides anything: the screen shows the state it is given, animates
## the events it is handed, and turns every click into a command.

const EnemyPanel = preload("res://view/battle/enemy_panel.gd")
## A creature's tag at its feet (the plates rethink's inset tag), its die window and the words
## its moves are read in.
const Plate = preload("res://view/battle/creature_tag.gd")
const DieWindow = preload("res://view/battle/creature_die_window.gd")
const Look = preload("res://view/battle/creature_look.gd")
const EffectLooks = preload("res://view/battle/effect_looks.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")
const CameraRig = preload("res://view/battle/camera_rig.gd")
const DiceView = preload("res://view/dice/dice_view.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const Biomes = preload("res://view/battle/biomes.gd")
const MineStage = preload("res://view/run/mine_stage.gd")
const EffectChips = preload("res://view/battle/effect_chips.gd")
const StreakFx = preload("res://view/battle/streak_fx.gd")
const MotleyFx = preload("res://view/battle/motley_fx.gd")
## A Birthstone's own pieces over its player's dock, one script a stone (view/battle/birth/).
const BirthAct = preload("res://view/battle/birth_act.gd")
const Inspector = preload("res://view/inspect/inspector.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Tally = preload("res://view/battle/tally.gd")
const FlawlessFx = preload("res://view/battle/flawless_fx.gd")
const ResonanceCount = preload("res://view/battle/resonance_count.gd")
const ShaftMap = preload("res://view/run/shaft_map.gd")
const Roster = preload("res://view/home/roster.gd")
const VitalsRing = preload("res://view/battle/vitals_ring.gd")
const PassiveTag = preload("res://view/battle/passive_tag.gd")
const VitalsBar = preload("res://view/battle/vitals_bar.gd")
const ResonanceMeter = preload("res://view/battle/resonance_meter.gd")
const ResonanceAurora = preload("res://view/battle/resonance_aurora.gd")
const Marks = preload("res://view/battle/dock_marks.gd")
const Tips = preload("res://view/ui/tips.gd")
const Keystones = preload("res://view/run/parts/keystones.gd")
const LawFx = preload("res://view/battle/law_fx.gd")
const Plates = preload("res://view/ui/plates.gd")
## The Poster look of the dock: its tokens, the socket card, the leaning plates, the health bar.
const DockLook = preload("res://view/battle/dock_look.gd")
## The fight speeds the menu offers (SPEEDS), which the resolve plate's speed key steps through.
const GameMenu = preload("res://view/menu/game_menu.gd")
## The field of view the camera prefers; it widens on its own when a tall creature and its
## plate would not fit under the top of the screen, and narrows back when they would.
## What Sleight does, on its button. See `DeepBattle.shift_face`.
## A line a sentence: the plate wraps its own lines now, and a break made mid-sentence for the
## engine's old tooltip (which never wrapped) left "face," alone on a line (UI audit, lane I).
const SHIFT_TIP: String = "Sleight, once a turn: turn one die over.\nThe face underneath is the other parity: its mirror face (a 2 on a d6 to its 5), or the nearest face of the other parity it has.\nRight-click a die to turn it, hold it, or pick it and press F.\nA die whose faces are all even or all odd can't turn."
const BASE_FOV: float = 58.0

signal command(cmd: Dictionary)

## The dock (docs/UI_REDO.md): a die and a socket ring stand this large, and the player's
## face in its ring of health this large, so the dock stands one height for the whole fight.
## (Static rather than constant: the phone form sets its own, `use_phone_sizes`.)
static var DIE_EDGE: float = 100.0
## A socket card's picture field (the gem stands in it), and the face in the slab's window
## (a square, fit for a painting).
static var SOCKET_EDGE: float = 80.0
static var VITALS_EDGE: float = 92.0
## The rows of the dock that both docks share (docs/UI_REDO.md): the short line over the
## dice, the words under a die, the buttons under the dice and the Resonance meter under the
## rail. The run's dock lays empty rows of the same heights, so a gem or a die stands exactly
## where it stood as a fight begins and ends. On the desk the line over the dice floats over
## the room (as the phone's does) and Resonance stands on the slab, so neither takes a row.
static var OVER_ROW: float = 0.0
static var DIE_WORDS: float = 14.0
static var BUTTONS_ROW: float = 50.0
static var METER_ROW: float = 0.0
## A socket's card in both docks (the Poster socket cards): its picture field with the gem in
## it, then its name, then what the gem asks of the hand, as its trigger's pictograph (a
## Birthstone's as its tiers) drawn TRIGGER_EDGE large. RING_TOP is where the field stands in
## its card, CARD_FOOT the room kept under the trigger.
static var NAME_ROW: float = 24.0
static var RING_TOP: float = 4.0
static var TRIGGER_ROW: float = 20.0
static var TRIGGER_EDGE: float = 15.0
static var CARD_FOOT: float = 4.0
## How much wider a card is than its field, and on a rail of eight.
static var CARD_SIDE: float = 6.0
## Where the figure a lit gem would land stands: its lozenge over the card's top-right corner.
static var FIRE_TOP: float = -14.0
## The Reroll and Lock in buttons' widths.
static var REROLL_WIDTH: float = 150.0
static var LOCK_WIDTH: float = 226.0
## The gaps in the dock: between its columns, between sockets, between dice.
static var DOCK_GAP: float = 14.0
## (8 since the Birthstone's card grew to a card and a half: the room came from the gaps.)
static var RAIL_GAP: float = 8.0
static var TRAY_GAP: float = -4.0
## How far the dice's column runs out past its own place in the dock's row, left and right: a
## die's own box is wider than the die drawn in it, and the row has no room to spare for that
## empty margin at the column's two ends since Resonance's plate stands in the row (December
## 1, 2026). The phone's runs out to the left only: its right end is the safe edge.
static var TRAY_INTO: float = 12.0
static var TRAY_OUT: float = 22.0

static func use_phone_sizes() -> void:
	## The phone's dock (docs/PHONE_UI.md, the approved mockups of November 7, 2026, made
	## shorter on the owner's word of November 10 to give the room more of the screen, from the
	## buttons and the gaps, the dice kept their size): a socket and a die 44 points, the face in
	## its ring 70, no names over the rail (a held ring says whose gem it is), the trigger row 13
	## points, the buttons 30 tall, 4 points under the dice. All in canvas pixels.
	DIE_EDGE = DeepUi.pt(44)
	SOCKET_EDGE = DeepUi.pt(44)
	## The slab's window: the face beside its numbers and bar (no ring any more).
	VITALS_EDGE = DeepUi.pt(40)
	CARD_FOOT = DeepUi.pt(2)
	CARD_SIDE = 0.0
	OVER_ROW = 0.0
	DIE_WORDS = 0.0
	## Lock in the rightmost and tallest control, Reroll a round key left of it (the phone pass
	## D2, December 3, 2026: they were 30 tall and centred under the dice).
	BUTTONS_ROW = DeepUi.pt(36)
	## Resonance stands on the slab under the face (the owner's one ground): no row under the rail.
	METER_ROW = 0.0
	NAME_ROW = 0.0
	RING_TOP = 0.0
	TRIGGER_ROW = DeepUi.pt(13)
	TRIGGER_EDGE = DeepUi.pt(11)
	FIRE_TOP = DeepUi.pt(-9)
	REROLL_WIDTH = DeepUi.pt(36)
	LOCK_WIDTH = DeepUi.pt(96)
	## One 6 point gutter between the dock's groups (the phone pass D1): the slab, the rail,
	## Resonance's plate and the dice. A die is drawn at `PHONE_DIE_FILL` of its 44 point cell,
	## so cells side by side leave about 6 points between the dice drawn in them, and the dice's
	## column runs out into its gutter by the cell's own empty margin.
	DOCK_GAP = DeepUi.pt(6)
	RAIL_GAP = DeepUi.pt(2.5)
	TRAY_GAP = 0.0
	TRAY_INTO = DeepUi.pt(44) * (1.0 - PHONE_DIE_FILL) * 0.5
	TRAY_OUT = 0.0
	## A socket's tile inside the phone's short bar: its bar of color in the bar's own padding.
	TILE_LEAN = DeepUi.pt(5)
	TILE_BAR = DeepUi.pt(2)
	TILE_OVER = DeepUi.pt(3)
	TILE_UNDER = DeepUi.pt(1)
	VoidMarks.use_phone()
## The phone's dock: the room inside its bar (points, over the safe edge at its foot), and the
## gap between the dice and the buttons under them. The run's dock keeps the same.
const PHONE_DOCK_PAD: float = 4.0
const PHONE_UNDER_DICE: float = 3.0
## How much of its cell a die in the phone's tray fills (the phone pass D1: about 60% before).
const PHONE_DIE_FILL: float = 0.85
## A Void rider's gem drawn faint behind the ring it fans out from (the run's dock; the fight
## draws its riders as moons and its phantoms in a row, view/battle/void_marks.gd).
const VOID_GHOST := Color(0.78, 0.84, 1.0, 0.55)
## How many Void gems riding a socket the run's dock fans out behind it before a count stands
## for the rest (docs/UI_REDO.md).
const RIDERS_SHOWN: int = 3
## The figure a lit stone wears beside its name (round 5's N): its size beside the name, and
## alone in the name's place when it is too long to sit beside it.
const FIGURE_PX: int = 19
const FIGURE_ALONE_PX: int = 21
## A set gem the hand in the tray would leave dark: still readable, plainly stepped back.
const QUIET_GEM := Color(0.62, 0.62, 0.68, 0.72)
const ARC_Z: float = -4.4
## How far apart creatures stand along the arc: wide enough that their plates stand side by
## side in one row, up to the room's own width (past four, plates step up over each other).
const ARC_STEP: float = 4.95
const ARC_REACH: float = 7.4
## How much closer three creatures, four, and five or more stand than ARC_STEP and ARC_REACH
## would put them (by count; five already stand at ARC_REACH, a creature's width apart).
const ARC_CROWD: Array = [1.0, 1.0, 1.0, 0.86, 0.76, 0.92]
const MOVE_WORDS: Dictionary = {"damage": "sword", "block": "shield", "poison": "drop", "stun": "stun", "remove_block": "split_shield",
	"die_steal": "die", "heal": "heart", "curse": "eye", "bury_socket": "rampart", "cloud_socket": "cloud"}

var local_id: String = ""
var state: Dictionary = {}
var depth: int = 1
## What the hand on the page being drawn would do (the reader's own, outside a page's sync).
var forecast: Dictionary:
	get: return _page.forecast
	set(value): _page.forecast = value
var context: Dictionary = {}
var selected: Array = []

## The stage the fight is drawn on. Given by the run before the screen is added; a screen
## shown on its own makes its own.
var stage: Control = null
## Creatures leave ore and roughs on the floor as they die, for the run to settle later.
var spoils: bool = false
## How much of the left edge something else lies over (the run's chart, when it is open):
## the creature's table stands clear of it.
var left_inset: float = 0.0:
	set(value):
		left_inset = value
		_position_enemy_panel()
		## The fight's name steps aside for the chart too, rather than showing through it.
		if _place_box != null:
			_place_box.position.x = edge_left(32.0) + left_inset

static func edge_left(desk: float) -> float:
	## How far in from the left edge something over the room stands: `desk` on the desktop,
	## clear of the camera island (and a little more) on the phone.
	return DeepUi.safe_left + DeepUi.pt(4) if DeepUi.phone else desk

static func edge_right(desk: float) -> float:
	return DeepUi.safe_right + DeepUi.pt(4) if DeepUi.phone else desk

# --- the Facet look of the dock (both docks wear it: the fight's and the run's) ----------------

## How far the desk's dock stands in from the screen's sides and off its foot. Its box stays
## there, so nothing in it moves; its plate is drawn out past it to the screen's edges.
const DOCK_SIDE: float = 16.0
const DOCK_FOOT: float = 14.0
## The room inside the dock's plate over its row (its top line's 4 pixels included); what is
## left of the plate's 24 is under the row, over `DOCK_FOOT`.
const DOCK_HEAD: float = 20.0

static func dock_bar(line: Color = Color("e2b23a")) -> StyleBoxFlat:
	## The dock's plate: an ink bar from edge to edge of the screen and down to its foot, with a
	## gold sliver along its top (the Poster dock; another player's page up wears their seat color).
	var box: StyleBoxFlat
	if DeepUi.phone:
		box = DeepUi.phone_bar(line, true, PHONE_DOCK_PAD)
	else:
		box = StyleBoxFlat.new()
		box.border_width_top = 4
		box.set_content_margin_all(12)
		## The cards, Resonance's plate and the dice stand as far under the dock's top line as
		## over the screen's foot (the owner, December 1, 2026: there was more room under them
		## than over them, the plate's own 12 and the 14 it runs on to the screen's edge against
		## 12 less the line). The dock is no taller for it.
		box.content_margin_top = DOCK_HEAD
		box.content_margin_bottom = 24.0 - DOCK_HEAD
		box.expand_margin_left = DOCK_SIDE
		box.expand_margin_right = DOCK_SIDE
		box.expand_margin_bottom = DOCK_FOOT
	box.bg_color = DeepUi.INK
	box.border_color = line
	return box

## A socket's tile: how far its top leans right of its foot, how tall the bar of its color is,
## and how far it stands out over the top of the socket's card (into the dock's own padding, so
## the card stays where it was) and under its foot. (Static: the phone sets its own.)
static var TILE_LEAN: float = 10.0
static var TILE_BAR: float = 5.0
static var TILE_OVER: float = 8.0
static var TILE_UNDER: float = 3.0
## A Rainbow socket's bar, left to right.
const TILE_RAINBOW: Array = [Color("ff8f8f"), Color("ffd76a"), Color("a4f5c6"), Color("a6ccff"), Color("d6bcff")]

static func lay_tile(host: Control, socket: String, tint: Color = Color(0, 0, 0, 0), tight: bool = false, hover: Control = null) -> void:
	## Stands a socket on its tile (the Facet look): a leaning slate tile drawn behind `host`
	## (the socket's column in the rail) with a bar along its top in the socket's color: a
	## Rainbow's as the whole wheel, a two-tone's as its two halves, and `tint` for the
	## Birthstone's. The tile lights a little while the pointer is on `hover` (the host itself
	## when none is named). Laid again only when what it shows changes.
	var told: Array = [socket, tint, tight]
	if host.has_meta("tile") and host.get_meta("tile") == told:
		return
	var first: bool = not host.has_meta("tile")
	host.set_meta("tile", told)
	host.queue_redraw()
	if not first:
		return
	## The card's halftone tiles across its field.
	host.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	host.draw.connect(func() -> void: draw_tile(host))
	var lit_by: Control = hover if hover != null else host
	lit_by.mouse_entered.connect(func() -> void:
		host.set_meta("tile_hot", true)
		host.queue_redraw())
	lit_by.mouse_exited.connect(func() -> void:
		host.set_meta("tile_hot", false)
		host.queue_redraw())

static func draw_tile(host: Control) -> void:
	## The socket's card (the Poster socket cards, QB-Sockets): its edge in the socket's color,
	## an ink face, a picture field in the gem's color with halftone dots, a hard shadow; awake,
	## asleep, shown at rest, spent, unlit, empty and locked as `card_look` says (DockLook.draw_card).
	var told: Array = host.get_meta("tile", [])
	if told.size() < 3 or host.size.x < 8.0 or host.size.y < 8.0:
		return
	var look: Dictionary = host.get_meta("card_look", {}).duplicate()
	look.socket = str(told[0])
	var tint: Color = told[1]
	if tint.a > 0.0:
		look.tint = tint
	look.hot = bool(host.get_meta("tile_hot", false))
	look.focus = bool(host.get_meta("tile_focus", false))
	if not look.has("state"):
		look.state = "empty" if str(told[0]) != "BIRTHSTONE" else "rest"
	## The field covers the card's picture: from its top to the foot of the gem's place.
	look.field = RING_TOP + SOCKET_EDGE + (DeepUi.pt(1) if DeepUi.phone else 2.0)
	## A rail of eight has no gap between its sockets: their cards keep a sliver of their own.
	var inset: float = 1.5 if bool(told[2]) else 0.0
	DockLook.draw_card(host, Rect2(Vector2(inset, 0), Vector2(host.size.x - inset * 2.0, host.size.y)), look)

static func card_look(host: Control, look: Dictionary) -> void:
	## What a socket's card shows (see `draw_tile`): redrawn only when it changes.
	if host == null or not is_instance_valid(host):
		return
	if host.get_meta("card_look", {}) == look:
		return
	host.set_meta("card_look", look)
	host.queue_redraw()

static func lay_slab(_column: Control, _row: Control) -> void:
	## The dice tray's slab is gone (the Poster tray: the dice stand on the dock's own ink); kept
	## for the run's dock, which still asks for it.
	pass

static func rail_face() -> FontVariation:
	## The display face for the names over the rail, its letters set close so a long name
	## ("One-Armed Bandit") still fits over its ring. Made for each name: a face kept in a
	## static variable outlives the text server on the way out (`DeepUi.release_fonts`).
	var face := FontVariation.new()
	var display: Font = DeepUi.display_font()
	if display is FontVariation:
		face.base_font = (display as FontVariation).base_font
		face.variation_opentype = (display as FontVariation).variation_opentype
	else:
		face.base_font = display
	face.spacing_glyph = 0
	return face

var _headless: bool = false
var _world: Node3D
var _camera: Camera3D
var _fx: Node3D
var _chamber: Node3D:
	get:
		return stage.room if stage != null and stage.has_room() else null
var _stage_key: String = ""
var _battle_signature: String = ""
var _intro_pending: bool = false
var _creatures: Dictionary = {}
var _hovered_creature: String = ""

var _screen_fx: ColorRect
var _flare: Control
var _picker: Control
var _plates_layer: Control
var _plates: Dictionary = {}
## The creature whose die is grown on its tag, thrown this action; the move its die landed on,
## lit in the ledger until its action ends.
var _enemy_roll_id: String = ""
var _lit_move: String = ""
var _lit_token: int = 0
var _enemy_panel: PanelContainer
## The window a right-click opens on a creature's die.
var _die_window: Control = null
var _hud: Control
var _depth_label: Label
var _place_box: VBoxContainer
var _biome_label: Label
## The strip `_biome_label` stands on: shown only while there is a kind of room to name.
var _biome_strip: PanelContainer
## What the kind of room named on `_biome_strip` means (its plate, the phone's turn card).
var _biome_meaning: String = ""
var _turn_pill: PanelContainer
var _foes_pill: PanelContainer
var _banner: Label
var _banner_sub: Label
var _banner_box: VBoxContainer
## The title card a boss gets back up under (`_rise_card`): a crown over its name, and the
## phase's name between the name and the small line. Hidden for every other title.
var _banner_mark: TextureRect
var _banner_phase: Label
## A boss down on its last point (DeepBattle._stand): the room dims by a third and a heartbeat
## is heard until it gets back up. Both follow the fight's state, so a guest who joins late
## sees and hears them too.
var _fall_dim: ColorRect
var _fall_tween: Tween = null
var _fallen_now: bool = false
var _heart: Timer = null
var _dock: PanelContainer
## The dock's border as it was last drawn: gold under the reader's own page in a party, the
## seat color of whoever else's page is up.
var _dock_tone: Color = Color(0, 0, 0, 0)
var _dock_style: StyleBoxFlat = null
var _dock_tween: Tween = null
## The light run along the dock's top edge as a page comes up, built once.
var _edge_texture: GradientTexture2D = null
## A page a player (see `Page`): the reader's own, built with the screen, and one for everyone
## else in the fight, built the first time they are seen. `_page` is the one the drawing
## functions below draw on: the reader's own, except while another player's page is being
## brought up to date, and it is put straight back after.
var _local_page: Page = Page.new()
var _page: Page = null
var _pages: Dictionary = {}
## Whose page is in the dock; "" for the reader's own.
var _shown_id: String = ""
## The party along the top of the dock: a tab a player, the reader's own first, each with
## that player's buffs and troubles over it.
var _tab_bar: BoxContainer
var _my_tab: SeatTab
## Resonance's light behind the dock's pages: it follows the meter of the page that is up.
var _aurora: ResonanceAurora = null
var _tabs: Dictionary = {}
## The rail firing now, every player whose rail has had its go this turn, and the last rail
## that began (the turn passes from its tab to the next one's).
var _firing_id: String = ""
var _fired: Dictionary = {}
var _last_rail_id: String = ""
## The turn the reader was last told everyone else is waiting on them.
var _called_turn: int = -1
## Each player's rerolls and lock as last seen, and when they last spent a reroll: their tab
## says so for a moment after.
var _seen_rerolls: Dictionary = {}
var _seen_locked: Dictionary = {}
var _rerolled_at: Dictionary = {}
const REROLL_SHOWN_MS: int = 1200
## A face each player wears for a moment (a flinch, eyes on the dice, a Birthstone going
## off), by id: [mood, until msec]. Past it they wear what their health says.
var _passing: Dictionary = {}
## The fight is won: everyone still standing wears it.
var _won: bool = false
## A figure growing while one gem's blows land (a Riposte's guard), by player id:
## {"plate", "token", "total", "timer"}. A new gem from them closes it and starts again.
var _swells: Dictionary = {}
## Which gem or Birthstone each player's blows belong to right now, bumped as each fires; and
## which round of poison is biting, with how many times each Leech has drunk from it.
var _blow_token: Dictionary = {}
var _leech_token: int = 0
var _leech_beat: Dictionary = {}
## A turn has opened and its passives are still to be shown, once the walk in is over.
var _opening_due: bool = false
## What the Gambler's pot and purse read while coins are still on their way, by player id:
## the truth once they land.
var _pot_held: Dictionary = {}
var _bank_held: Dictionary = {}
## Told when the purse should be read again (the strip over the fight shows it).
signal bank_changed(delta: int)
## The purse on the strip, for coins to fly to and from: () -> Control.
var bank_anchor: Callable = Callable()
## House Money has been seen going onto the table this fight (until it has, the pot reads
## empty and the purse whole: see `_house_due`); Study's reroll is still being counted onto
## the button (how many the button holds back, until when).
var _house_shown: bool = false
var _study_lag: int = 0
var _study_until: int = 0
## How tall the reader's buttons stand, so a page without them keeps the dock the same height.
var _buttons_height: float = 0.0
var _rail_box: HBoxContainer:
	get: return _page.rail_box
	set(value): _page.rail_box = value
## One control per entry of the fighter's flat rail: a socket's card, or a rider's chip.
var _socket_cards: Array:
	get: return _page.socket_cards
	set(value): _page.socket_cards = value
var _rail_shape: String:
	get: return _page.rail_shape
	set(value): _page.rail_shape = value
var _resonance_value: Label:
	get: return _page.resonance_value
	set(value): _page.resonance_value = value
var _resonance_box: Control:
	get: return _page.resonance_box
	set(value): _page.resonance_box = value
var _tray_box: HBoxContainer:
	get: return _page.tray_box
	set(value): _page.tray_box = value
var _dice_views: Dictionary:
	get: return _page.dice_views
	set(value): _page.dice_views = value
## Phantom dice (a Refract's copies of the highest die), drawn small and ghostly after the
## five; and what they were last drawn from.
var _phantom_box: HBoxContainer:
	get: return _page.phantom_box
	set(value): _page.phantom_box = value
var _phantom_key: String:
	get: return _page.phantom_key
	set(value): _page.phantom_key = value
## A rearrangement of the room put off until a death or a split has finished animating, and
## the creatures whose arrival has already been waited for.
var _layout_wait: SceneTreeTimer = null
var _layout_generation: int = 0
var _banner_tween: Tween = null
var _awaited: Dictionary = {}
## The hand as it was last seen, and when the dice it rolled will have finished tumbling.
var _rolled_hand: String:
	get: return _page.rolled_hand
	set(value): _page.rolled_hand = value
var _dice_settle_at: int:
	get: return _page.dice_settle_at
	set(value): _page.dice_settle_at = value
var _reroll_button: Button
var _flip_button: Button
var _lock_button: Button
var _birthstone_card: VBoxContainer:
	get: return _page.birthstone_card
	set(value): _page.birthstone_card = value
var _birthstone_key: String:
	get: return _page.birthstone_key
	set(value): _page.birthstone_key = value
var _hint: Label:
	get: return _page.hint
	set(value): _page.hint = value
var _hp_bar: VitalsRing:
	get: return _page.hp_bar
	set(value): _page.hp_bar = value
var _status_row: Control:
	get: return _page.status_row
	set(value): _page.status_row = value
## The reader's own buffs and troubles, over their tab.
var _effects: EffectChips.Row
## The fight's own clock (the creatures enrage if it drags on), as pills beside the count of
## creatures, and what they were last drawn saying.
var _fight_pills: HBoxContainer
var _fight_said: String = ""
## The laws that bind this fight (the party's keystones: docs/RUN_SHAPE.md "Keystones and
## laws"), a pill each beside the turn, and what they were last built for.
var _law_pills: HBoxContainer
var _laws_said: String = "-"
## The laws' own effects (view/battle/law_fx.gd): what each did, shown as it happens.
var _law_fx: LawFx = null
## The block the status row was last drawn with: it is only rebuilt when that changes.
var _status_block: int:
	get: return _page.status_block
	set(value): _page.status_block = value
var _lock_pulse: Tween = null
## The forecast as the hand stood when it was locked in, and what the rail has actually done
## since: socket -> fired, and the Birthstone's own event.
var _held_forecast: Dictionary:
	get: return _page.held_forecast
	set(value): _page.held_forecast = value
var _outcomes: Dictionary:
	get: return _page.outcomes
	set(value): _page.outcomes = value
var _birth_outcome: Dictionary:
	get: return _page.birth_outcome
	set(value): _page.birth_outcome = value
## Bumped by every change to the Resonance number, so sparks still in flight never write an
## old value over a newer one.
var _resonance_token: int:
	get: return _page.resonance_token
	set(value): _page.resonance_token = value
## What the dice owed on the throw this turn opened with, and what grew back with them.
var _pending_dues: Dictionary = {}
## All or Nothing: the crowns the turn's opening throw brought up, rung once it is seen.
var _pending_crowns: Array = []
## Florin's hot streak, worn by the reader's own tray (see streak_fx.gd).
var _streak_fx: Control = null
## Puck's motley, over the reader's own tray, for as long as the faces keep changing.
var _motley_fx: Control = null
## A die held down long enough turns over (Sleight): the click that follows is not a pick.
var _pressing: String = ""
var _press_token: int = 0
var _long_pressed: String = ""
## Each set gem's trigger mark as last shown, by "player|socket|stone": its key and the Cut step
## it stood on. A mark that moves is flagged (`_trigger_flags`: dir +1 looser, -1 tighter, and
## the last turn it stays flagged) until the next turn starts (F3, November 13, 2026).
var _trigger_seen: Dictionary = {}
var _trigger_flags: Dictionary = {}
## The hand changes a gem makes as it fires (Graft's lower pair taking the higher pair's number,
## a Raise, a Match): the dice it changed turn over to the faces they now show and wear the
## gem's emblem until the turn is over (F2, November 13, 2026). By "player|die": the turn, the
## gem's skill, its color and what the die showed before.
const REWRITES: Array = ["raise_low", "raise_high", "set_match", "graft_pairs", "flip_low", "flip_high", "ratchet"]
var _rewritten: Dictionary = {}
var _pending_regrown: Dictionary = {}
var _battery_tween: Tween:
	get: return _page.battery_tween
	set(value): _page.battery_tween = value
## The rail firing now, as pitch: each gem's count starts a step further up the music's scale.
var _chain: Tally.Chain = Tally.Chain.new()
## The phantom dice beside the hand, by die id, for a count to point at.
var _phantom_views: Dictionary:
	get: return _page.phantom_views
	set(value): _page.phantom_views = value
## What a count has not landed yet, held on the bars at what it was before: a creature's
## health and block by its id, and each player's under theirs. Each is {"hp", "block",
## "landings", "until"}: it lets go when its last blow (or guard, or heal) lands, and lapses
## by itself if one never does, so nothing is held for good.
var _held: Dictionary = {}
const HELD_MS: int = 6000
## Landings that come after their step's own (a blow thrown back off a creature, a round of
## Poison or Burn played tick by tick), held on the bars by `_hold_late` and let go one by one
## as each is seen to land (`_land_late`). Kept by the very dictionary the event carries.
var _late_hits: Array = []
## The Creature Tells pass (October 27, 2026): what creatures did to the reader's dice and
## gems, remembered past the event so the tray and the rail can say who did it. Dice a
## Latch took (die id -> by, name, turn), dice locked and broken by a creature (die id ->
## by, name), dice shrunk this turn (die id -> from, to, turn), gems snuffed out of a socket
## ("unit|socket" -> by, name, permanent); the move landing now and the creature acting it;
## the word a reflected blow lands with; the water over a dreaded tray.
var _taken_by: Dictionary = {}
var _locked_by: Dictionary = {}
var _broken_by: Dictionary = {}
var _shrunk: Dictionary = {}
var _snuffed: Dictionary = {}
var _acting_move: String = ""
var _acting_id: String = ""
## Creatures whose windup was a heavy blow: it lands hard at the party with the move.
var _heavy_blows: Dictionary = {}
var _reflecting: String = ""
var _water: Control = null
## The plate a hovered gem shows while the hand is still being chosen.
var _preview: Control = null
## Whether the creature move being played now is one whose blows block may be counted against.
var _soaking: bool = false
var _soak_pace: float = 1.0

var _shows: int = 0

func _init() -> void:
	_local_page.mine = true
	_page = _local_page

func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if stage == null:
		stage = MineStage.new()
		add_child(stage)
	_world = stage.world
	_camera = stage.camera
	_fx = stage.fx
	_screen_fx = stage.screen_fx
	_flare = stage.flare
	_build_hud()

# --- the chamber ---------------------------------------------------------------------------

func warm_up() -> void:
	stage.warm_up()
	_warm_marks()
	_warm_acts()

func _warm_acts() -> void:
	## The party's worn Birthstones' own pieces (birth_act.gd) are scripts of their own, and the
	## first fight compiled them on the frame it opened (~220 ms each). `warm_up` runs as a run
	## begins (`bind`, with the run's screen shown a moment after): once the run's screen has the
	## party, their scripts are compiled on a worker thread instead, the reader's first
	## (P13, November 21, 2026).
	if _headless or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	for _try in range(12):
		await tree.create_timer(0.25).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		## The run is the run screen's, an ancestor of this one.
		var host: Node = get_parent()
		while host != null and not host.get("run") is Dictionary:
			host = host.get_parent()
		var run: Variant = host.get("run") if host != null else null
		if not run is Dictionary or (run as Dictionary).get("players", []).is_empty():
			continue
		var stones: Array = []
		for unit in (run as Dictionary).get("players", []):
			if unit is Dictionary:
				var worn: Dictionary = DeepStone.birthstone_for(unit)
				if str(unit.get("id", "")) == local_id:
					stones.push_front(worn)
				else:
					stones.append(worn)
		BirthAct.warm(stones)
		return

## Whether the creatures' face marks and the engraved die's drawing have been paid for.
static var _marks_warmed: bool = false

func _warm_marks() -> void:
	## The first fight used to stall while the creatures' action dice were first built: every
	## move's mark rasterised (a few milliseconds each, and the pill's small copy as well) and
	## the GPU compiling what an engraved die is drawn with. Here the marks are baked one a
	## frame while the workshop is being looked at, and one engraved die is drawn a few frames
	## far off the screen, so the first fight opens without the wait (November 3, 2026).
	if _headless or _marks_warmed or not is_inside_tree():
		return
	_marks_warmed = true
	var marks: Array = []
	for key in DeepContent.section("creatures"):
		var def: Dictionary = DeepContent.creature(str(key))
		var lists: Array = [def.get("moves", [])]
		for phase in def.get("phases", []):
			if phase is Dictionary:
				lists.append(phase.get("moves", []))
		for moves in lists:
			for move in moves:
				var mark: String = str(move.get("mark", "")) if move is Dictionary else ""
				if not mark.is_empty() and not marks.has(mark):
					marks.append(mark)
	var tree: SceneTree = get_tree()
	var face_marks: GDScript = load("res://view/dice/face_marks.gd")
	var look: GDScript = load("res://view/battle/creature_look.gd")
	for mark in marks:
		face_marks.texture(str(mark))
		look.mark_texture(str(mark))
		await tree.process_frame
		if not is_inside_tree():
			return
	## One engraved die, drawn a few frames where nobody sees it.
	var faces: Array = []
	for index in range(6):
		faces.append({"mark": str(marks[index % marks.size()]) if not marks.is_empty() else "f_sword", "move": "warm", "move_kind": "attack", "value": index + 1})
	var die: Dictionary = {"id": "warm", "shape": "D6", "faces": faces}
	var sample := DiceView.new()
	sample.live = false
	sample.position = Vector2(-7000, -5000)
	sample.size = Vector2(120, 120)
	sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tree.root.add_child(sample)
	sample.configure(die, Plate.rest_roll(die), false, false, DeepUi.ACCENT)
	for _i in range(4):
		await tree.process_frame
	if is_instance_valid(sample):
		sample.queue_free()

func _rebuild_chamber() -> void:
	## The room is the stage's. During a run the party has already walked into it and this
	## only reads it; shown on its own, the stage builds it here and the camera sweeps in.
	if _headless:
		return
	var mine: String = str(context.get("mine", DeepContent.starter_mine()))
	var kind: String = str(context.get("kind", "warden" if bool(state.get("warden", false)) else ("elite" if bool(state.get("elite", false)) else "fight")))
	var key: String = "%s|%d|%s" % [mine, depth, kind]
	var built: bool = stage.show_room({"key": key, "mine": mine, "depth": depth, "kind": kind, "exits": int(context.get("exits", 2)), "phase": int(context.get("phase", -1))})
	if key == _stage_key and not built:
		return
	_stage_key = key
	if _chamber == null:
		return
	var biome: Dictionary = _chamber.biome
	_camera.calm(1.7 if bool(biome.warden) else 1.0)
	if not stage.arrived_by_walk:
		_camera.reset()
		_camera.intro(1.5, bool(biome.warden))
	_screen_fx.desaturate = 0.0
	## The bottom of a mine is its final boss's, not a Warden's: the hall is built the same.
	var boss: bool = bool(context.get("boss", false))
	_depth_label.text = str(biome.name).replace("Warden's Hall", "The Final Hall") if boss else str(biome.name)
	## The depth is on the strip already: only what kind of room it is is said here.
	var kind_words: String = ("The bottom of the mine" if boss else "Warden's gate") if bool(biome.warden) else ("Elite" if bool(biome.elite) else "")
	## A bout in the Sparring Pit (X2) is named for the pit, whatever hall it is fought in.
	if bool(state.get("spar", false)):
		_depth_label.text = DeepSparring.TITLE
		kind_words = ""
	_biome_label.text = kind_words
	## What that kind of room means, on its chip's plate as the turn's and the creatures' chips
	## have theirs, and on the phone's turn card (December 5, 2026: "Elite" said nothing when
	## pointed at). The words are the tunnel tags' own (descent_screen.gd KIND_TEXT).
	_biome_meaning = ("Its final boss stands here. Beat it for its hoard." if boss else "Its Warden stands between the party and the way on down. Beat it for a hoard of stones.") if bool(biome.warden) \
		else ("A harder fight. Its spoils always hold an appraised stone, a grade better, of a color on your rail." if bool(biome.elite) else "")
	_biome_strip.tooltip_text = _biome_meaning
	## The phone's title row keeps Turn and Enrage only (F5): the room's name is on the run's
	## strip, the kind of room in the turn chip's hold.
	_biome_strip.visible = not kind_words.is_empty() and not DeepUi.phone
	_intro_pending = true

func _creature(id: String) -> CrystalCreature:
	## A creature still standing in the room, or null. Checked before it is typed, because a
	## freed one cannot even be assigned to a typed variable.
	var node: Variant = _creatures.get(id, null)
	if node == null or not is_instance_valid(node):
		return null
	return node as CrystalCreature

## How long the room waits before it rearranges itself: long enough for a creature to
## finish breaking apart, or for the blow that split one in two to land.
const SETTLE_SECONDS: float = 0.62

func _hold_layout(seconds: float = SETTLE_SECONDS) -> void:
	## Puts the rearrangement off until what caused it has played out.
	if _layout_wait != null or _headless or not is_inside_tree():
		return
	## A wait started in a fight that has since been let go lays nothing out in the next one.
	var generation: int = _layout_generation
	_layout_wait = get_tree().create_timer(maxf(0.1, seconds))
	_layout_wait.timeout.connect(func() -> void:
		if not is_instance_valid(self) or generation != _layout_generation:
			return
		_layout_wait = null
		if not state.is_empty():
			_place_creatures()
			_sync())

static func _arc_spot(slot: int, count: int) -> Vector3:
	## Where the slot-th of `count` living creatures stands: spaced ARC_STEP apart (no closer
	## than the old 1.5 a creature for two) and no further out than ARC_REACH, the ends
	## drawn back a little so the arc faces the party.
	if count <= 1:
		return Vector3(0.0, 0.0, ARC_Z)
	var spread: float = minf(ARC_REACH, maxf(1.5 * float(count), ARC_STEP * float(count - 1) * 0.5))
	## Three and more stand a little closer together, so the rightmost one's tag and health
	## clear the target's ledger at the room's right (owner, November 17, 2026).
	if count >= 3:
		spread *= float(ARC_CROWD[mini(count, ARC_CROWD.size() - 1)])
	var x: float = lerpf(-spread, spread, float(slot) / float(count - 1))
	return Vector3(x, 0.0, ARC_Z - absf(x) * 0.28)

func _place_creatures() -> void:
	var enemies: Array = state.get("enemies", [])
	var living: Array = enemies.filter(func(e: Dictionary) -> bool: return int(e.hp) > 0)
	var present: Dictionary = {}
	var fresh: int = 0
	## Nothing slides along the arc while a creature is still coming apart, and a half that
	## has just split off waits with it: a layout that moved the instant the rules did would
	## pull the room out from under a blow that has not finished landing.
	var settling: bool = false
	for foe in enemies:
		var id: String = str(foe.id)
		if int(foe.hp) <= 0:
			if _creatures.has(id) and is_instance_valid(_creatures[id]) and not bool(_creatures[id].get_meta("dying", false)):
				if bool(foe.get("fled", false)):
					_flee(_creatures[id], int(foe.get("stolen_gold", 0)))
				else:
					_kill(_creatures[id])
				settling = true
			continue
		if not _intro_pending and not _headless and not _awaited.has(id) and (not _creatures.has(id) or not is_instance_valid(_creatures[id])):
			_awaited[id] = true
			settling = true
	## Nothing moves while the turn is still playing out either: a creature sliding along the
	## arc between one blow and the next reads as the room second-guessing the fight.
	if not settling and str(state.get("phase", "")) == "resolving":
		for foe in enemies:
			var id: String = str(foe.id)
			if int(foe.hp) > 0 and _creatures.has(id) and is_instance_valid(_creatures[id]):
				if not (_creatures[id] as CrystalCreature).rest_position.is_equal_approx(_arc_spot(living.find(foe), living.size())):
					settling = true
	if settling:
		for foe in enemies:
			present[str(foe.id)] = true
		_forget_gone(present)
		_hold_layout()
		return
	for foe in enemies:
		var id: String = str(foe.id)
		present[id] = true
		if int(foe.hp) <= 0:
			continue
		var target: Vector3 = _arc_spot(living.find(foe), living.size())
		if not _creatures.has(id) or not is_instance_valid(_creatures[id]):
			if _headless:
				continue
			var creature: CrystalCreature = CrystalCreature.make(str(foe.key), bool(foe.get("warden", false)), str(foe.get("echo_of", "")))
			creature.position = target
			creature.rest_position = target
			if _chamber != null:
				creature.ground = _chamber.ground
			_world.add_child(creature)
			_creatures[id] = creature
			## Its fidgets' own particles (a crab's coins, a drill's smoke) draw from its first idle.
			if creature._moves != null:
				creature._moves.remember_fx(_fx)
			var after: float = stage.seal_remaining() if stage.has_method("seal_remaining") else 0.0
			creature.spawn(after + 0.25 + 0.18 * float(fresh) if _intro_pending else after)
			_fx.puff(target + Vector3(0, 0.3, 0), Color(0.5, 0.45, 0.4), 10, 0.9, 1.4, 0.6)
			## Something called into the fight arrives with more of a flourish than a rockfall.
			if bool(foe.get("summoned", false)) and not _intro_pending:
				## The floor cracks open where it climbs out (EffectLooks: summon).
				_fx.crack(Vector3(target.x, 0.0, target.z), Look.FACE.ready, 1.0 * creature.scale.x, 1.2)
				_fx.ring_wave(Vector3(target.x, 0.0, target.z), creature.tint, 2.2, 0.5)
				_fx.sparks(target + Vector3(0, 0.6, 0), creature.tint, 30, 4.0, 0.7, 0.06)
				_fx.flash(target + Vector3(0, 0.8, 0), creature.tint, 4.0, 5.0, 0.4, 1.0)
			fresh += 1
		else:
			var creature: CrystalCreature = _creatures[id]
			if not creature.rest_position.is_equal_approx(target):
				var tween := create_tween()
				tween.tween_property(creature, "rest_position", target, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		(_creatures[id] as CrystalCreature).set_targeted(str(me().get("target", "")) == id)
		_dress(_creatures[id], foe)

	if _intro_pending and fresh > 0 and _camera != null:
		## Frame the room for its tallest creature before the camera sweeps in, so a Warden
		## is not first seen with its head cut off.
		var tallest: float = 0.0
		for id in _creatures:
			var creature: CrystalCreature = _creature(str(id))
			if creature != null:
				tallest = maxf(tallest, creature.anchor.y)
		## Eased into, not snapped to: the party has just walked in and the view is still
		## settling from the tunnel.
		var wide: float = clampf(BASE_FOV + maxf(0.0, tallest - 2.8) * 4.8, BASE_FOV, 80.0)
		var eye := Vector3(_camera.home_look.x, 1.2 + (wide - BASE_FOV) * 0.05, _camera.home_look.z)
		if _headless:
			_camera.home_fov = wide
			_camera.home_look = eye
		else:
			var settle := _camera.create_tween().set_parallel(true)
			settle.tween_property(_camera, "home_fov", wide, 0.6).set_trans(Tween.TRANS_SINE)
			settle.tween_property(_camera, "home_look", eye, 0.6).set_trans(Tween.TRANS_SINE)
	_intro_pending = false
	_forget_gone(present)

func _forget_gone(present: Dictionary) -> void:
	## Anything the fight no longer has, and anything already freed, leaves the book.
	for id in _creatures.keys():
		if not is_instance_valid(_creatures[id]):
			_creatures.erase(id)
		elif not present.has(id):
			_creatures[id].queue_free()
			_creatures.erase(id)
	for id in _awaited.keys():
		if not present.has(id):
			_awaited.erase(id)

# --- the HUD -------------------------------------------------------------------------------

func _build_hud() -> void:
	_picker = Control.new()
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_PASS
	_picker.gui_input.connect(_pick_input)
	## A finger held on a creature opens its close look, as a right-click does; while a turn plays
	## out, a held finger is hurrying it instead (`_hurry`), and the look waits for the planning.
	Tips.hold(_picker, func() -> Variant:
		if str(state.get("phase", "")) == "resolving":
			return true
		var id: String = _creature_at(_picker.get_meta("tip_press_at", Vector2(-1000, -1000)))
		if id.is_empty():
			return false
		_inspect_creature(id, "")
		return true)
	add_child(_picker)
	## Under the tags and the dock, over the room: what dims it while a boss is down.
	_fall_dim = ColorRect.new()
	_fall_dim.color = Color(0.02, 0.02, 0.05, 0.0)
	_fall_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fall_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fall_dim)
	## Past 21:9 the fight stands in the middle of the window and the room runs on under the sides
	## (card E3, December 6, 2026): a creature there is still picked, and the dim reaches it.
	DeepUi.bleed(_picker)
	DeepUi.bleed(_fall_dim)
	## The laws' effects: Seep's waterline here, over the room and under the tags and the dock;
	## everything else of theirs over the HUD (added below, its z is its own).
	_law_fx = LawFx.new()
	_law_fx.screen = self
	add_child(_law_fx.water)
	DeepUi.bleed(_law_fx.water)
	add_child(_law_fx)
	_plates_layer = Control.new()
	_plates_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plates_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plates_layer)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	## The ledger: one creature read in full, on the side of the room away from it.
	_enemy_panel = EnemyPanel.new()
	## On the phone the ledger stands over the creatures' tags it may cover (the owner's note
	## on the phone board, November 7, 2026), their flashes and counts included.
	if DeepUi.phone:
		_enemy_panel.z_index = 4
	_enemy_panel.mouse_entered.connect(_ledger_hover.bind(true))
	_enemy_panel.mouse_exited.connect(_ledger_hover.bind(false))
	_enemy_panel.fold_changed.connect(_ledger_folded)
	_hud.add_child(_enemy_panel)
	## Top left, one row (the Poster's title row, the mockup's `where`; lane foes, November 27,
	## 2026): the room's name large in the display face over a hard ink shadow, then ink pills:
	## the turn, the creatures still standing (in a foe's coral), what kind of room it is when
	## that is worth saying (a Warden's gate, an Elite, the bottom of the mine), and the fight's
	## own pills (Enrage coming).
	var place := DeepUi.vbox(_hud, 0)
	place.position = Vector2(edge_left(32.0) + left_inset, DeepUi.pt(TITLE_TOP_PHONE_PT) if DeepUi.phone else TITLE_TOP)
	_place_box = place
	var depth_row := DeepUi.hbox(place, int(DeepUi.pt(5)) if DeepUi.phone else 12)
	depth_row.name = "Where"
	_depth_label = DeepUi.label(depth_row, "", 17 if DeepUi.phone else 38, DeepUi.PAPER)
	_depth_label.add_theme_font_override("font", DeepUi.display_font())
	DeepUi.name_look(_depth_label, 17 if DeepUi.phone else 38, DeepUi.INK)
	_depth_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_turn_pill = _info_pill(depth_row, "hourglass", "Turn 1", DeepUi.PAPER)
	_turn_pill.tooltip_text = "Turn"
	_foes_pill = _info_pill(depth_row, "skull", "", DeepUi.CORAL_HI)
	_foes_pill.tooltip_text = DeepUi.touch_words("Creatures still standing. Right-click one for everything about it.")
	_biome_strip = _info_pill(depth_row, "crown", "", DeepUi.GOLD_HI)
	_biome_strip.visible = false
	_biome_label = _biome_strip.get_child(0).get_node("Word")
	_law_pills = DeepUi.hbox(depth_row, int(DeepUi.pt(4)) if DeepUi.phone else 8)
	_law_pills.name = "Laws"
	_law_pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fight_pills = DeepUi.hbox(depth_row, int(DeepUi.pt(4)) if DeepUi.phone else 8)
	_fight_pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if DeepUi.phone:
		## The phone's title row (F5): Turn and the fight's own pills (Enrage) only. The room's
		## name goes to the run strip's place line (`room_title`), and the creatures still standing
		## and the kind of room to a finger held on the turn chip.
		_depth_label.visible = false
		_foes_pill.visible = false
		_biome_strip.visible = false
		Tips.attach(_turn_pill, _turn_card, {"tone": DeepUi.PAPER, "below": true})
	## The banner in the middle of the room.
	_banner_box = DeepUi.vbox(_hud, 0)
	_banner_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_box.position.y = BANNER_TOP
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_mark = DeepUi.icon(_banner_box, "crown", DeepUi.glyph_px(26), Color("ff8a5a"))
	_banner_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_mark.visible = false
	_banner = DeepUi.title(_banner_box, "", 46, DeepUi.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner_phase = DeepUi.title(_banner_box, "", 30, Color("ffb066"), HORIZONTAL_ALIGNMENT_CENTER)
	_banner_phase.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_banner_phase.add_theme_constant_override("outline_size", 8)
	_banner_phase.visible = false
	_banner_sub = DeepUi.label(_banner_box, "", 16, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_banner_sub.add_theme_constant_override("outline_size", 5)
	_banner_box.modulate.a = 0.0
	## The dock: one page a player, the one being looked at shown.
	_dock = PanelContainer.new()
	_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_dock.offset_left = 0 if DeepUi.phone else 16
	_dock.offset_right = 0 if DeepUi.phone else -16
	_dock.offset_bottom = 0 if DeepUi.phone else -14
	_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_child(_dock)
	_dock.gui_input.connect(_hurry_input)
	_dress_dock(DockLook.GOLD, false)
	## Resonance's light, behind every page of the dock (the owner's Aurora, December 1, 2026).
	_aurora = ResonanceAurora.new(_dock)
	_dock.add_child(_aurora)
	_build_page(_local_page)
	_aurora.follow(_local_page.meter)
	_aurora.rule = _local_page.block.rule
	_aurora.slab_edge = func() -> float: return _local_page.block.rule.get_global_rect().end.x
	## The party (the owner's hotbar J1): on the desk the tabs stack up from the top of the slab
	## at the left edge, the reader's nearest it, each with its chips beside it; on the phone a
	## row along the dock's top. Alone there are no tabs: the slab carries the chips.
	_tab_bar = BoxContainer.new()
	## A column at the left on the phone too (the phone pass T1, December 3, 2026).
	_tab_bar.vertical = true
	_tab_bar.add_theme_constant_override("separation", int(DeepUi.pt(3)) if DeepUi.phone else 5)
	_tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_tab_bar)
	_my_tab = SeatTab.new(true)
	_my_tab.picked.connect(_pick_tab.bind(""))
	_tab_bar.add_child(_my_tab)
	## The reader's own chips: on their slab (the phone's dock has no room on its slab: over
	## their tab there, as before).
	_effects = _local_page.block.chips if not DeepUi.phone and _local_page.block != null and _local_page.block.chips != null else _my_tab.chips
	## A hot streak's embers and flames, over the reader's own tray.
	_streak_fx = StreakFx.new()
	_streak_fx.follow = _local_page.tray_box
	_streak_fx.shimmer_host = _hud
	_streak_fx.dice_rects = func() -> Array:
		var rects: Array = []
		for view in _local_page.dice_views.values():
			if is_instance_valid(view) and (view as Control).is_visible_in_tree():
				rects.append((view as Control).get_global_rect())
		return rects
	_hud.add_child(_streak_fx)
	## The Changing Face's motley, over the same tray.
	_motley_fx = MotleyFx.new()
	_motley_fx.follow = _local_page.tray_box
	_hud.add_child(_motley_fx)

func _build_page(page: Page) -> void:
	## A player's page of the dock, built once (docs/UI_REDO.md, layout 1a): their face in the
	## ring of their health, their rail with the thread of Resonance under it, their dice and
	## their buttons. The reader's own has the buttons; anyone else's says what they are doing
	## in their place, so the dock stands the same height for both. Nothing on it is a heading
	## or a hint: the things themselves say what they are, and their plates say the rest.
	var was: Page = _page
	_page = page
	var columns := DeepUi.hbox(_dock, int(DOCK_GAP))
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.set_meta("page", page)
	columns.visible = page.mine
	page.root = columns
	## Far left: the player's slab (the owner's hotbar J1, November 27, 2026): one ground of
	## their own color from over the dock's top to the foot of the screen, their face in a
	## cut-corner window, the health numbers beside it and the bar right under them, their chips
	## under that and Resonance at its foot (`DelverBlock`). No name.
	_hp_bar = VitalsRing.new(VITALS_EDGE, "")
	page.block = DelverBlock.new(_hp_bar, _dock)
	columns.add_child(page.block)
	page.face = _hp_bar.portrait
	_status_row = _hp_bar.shield_badge
	var whose: Page = page
	Tips.attach(_hp_bar, func() -> Control: return _vitals_plate(whose))
	## Their passive, named on a tag under the health number; what it does is on its own plate.
	_hp_bar.passive_tag.explain(func() -> Control:
		return Plates.passive(DeepBattle.player(state, local_id if whose.mine else whose.id), state, whose.mine), _dock)
	_hp_bar.passive_tag.gui_input.connect(_hurry_input)
	if DeepUi.phone:
		columns.minimum_size_changed.connect(func() -> void: _fit_passive(whose))
	## The rail: the socket cards, level with the dice.
	var left := DeepUi.vbox(columns, 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_FILL
	left.alignment = BoxContainer.ALIGNMENT_BEGIN
	var rail_row := DeepUi.hbox(left, 12)
	## The rail, Resonance's plate and the dice stand together, in the middle of what the slab
	## leaves (card E3, owner, December 6, 2026: in a 21:9 window the rail stood 800 pixels from
	## its dice): what the dock has to spare goes half before the rail (the rail kept to its
	## column's right end) and half after the dice (`_spare_after_dice`).
	rail_row.alignment = BoxContainer.ALIGNMENT_BEGIN if DeepUi.phone else BoxContainer.ALIGNMENT_END
	rail_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rail_box = DeepUi.hbox(rail_row, int(RAIL_GAP))
	_rail_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_rail_box.size_flags_vertical = Control.SIZE_FILL
	_rail_box.custom_minimum_size.y = RING_TOP + SOCKET_EDGE + 2.0 + NAME_ROW + TRIGGER_ROW + CARD_FOOT
	## Resonance between the rail and the dice (the owner's hotbar round 3, December 1, 2026:
	## inside the bar, off the slab): its number on a plate where the divider stood, and its
	## light the whole bar's, rising behind the rail and the dice (`_aurora`).
	page.meter = ResonanceMeter.new()
	columns.add_child(page.meter)
	_resonance_box = page.meter.box
	_resonance_value = page.meter.number
	var meter_page: Page = page
	Tips.attach(page.meter, func() -> Control: return _resonance_words(meter_page))
	page.meter.stepped.connect(_step_called.bind(meter_page))
	## Right: the dice, and under them the buttons, centred.
	var middle := DeepUi.vbox(tray_column(columns), 0 if DeepUi.phone else -6)
	middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	if not DeepUi.phone:
		_spare_after_dice(columns, left, middle)
	middle.set_meta("tray_side", true)
	## One short line over the dice, kept whether or not it has anything to say: Puck's
	## Motley reads here, and the one word of state the dock still needs (Resolving, Waiting).
	var over := DeepUi.hbox(middle, 8)
	over.alignment = BoxContainer.ALIGNMENT_CENTER
	over.custom_minimum_size.y = OVER_ROW
	## The dock has no row to spare (the desk's is as short as the mockup's band, the phone's a
	## bar): the line takes no room in it and floats over the room just above the dice, its
	## words edged dark to read on any rock.
	middle.remove_child(over)
	var float_host := Control.new()
	float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	float_host.custom_minimum_size = Vector2.ZERO
	middle.add_child(float_host)
	float_host.add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	over.grow_horizontal = Control.GROW_DIRECTION_BOTH
	over.grow_vertical = Control.GROW_DIRECTION_BEGIN
	over.offset_bottom = -DeepUi.pt(10) if DeepUi.phone else -22.0
	over.custom_minimum_size.y = 0.0
	page.hand_title = DeepUi.heading(over, "", 11)
	page.hand_title.visible = false
	if page.mine:
		page.face_chip = DeepUi.label(over, "", 12, DeepUi.MUTED)
		page.face_chip.visible = false
		page.face_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		page.face_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		page.face_chip.tooltip_text = "Motley reads the whole hand: four or more odd dice are the Cruel Face, four or more even the Kind Face, and all one parity and all different is Full Motley."
	_hint = DeepUi.label(over, "", 13, DockLook.PAPER)
	## Each says its line on a small ink tab that grows out of the dock's top edge, in the dock's
	## own ink and gold (the owner's hotbar review F3, December 1, 2026: small outlined words
	## over bright rock were hard to read, and on the phone they ran across the phantom dice).
	## `_place_over` stands the row on the dock's top line; the phantoms stand over the tabs.
	for said in [_hint, page.face_chip]:
		if said != null:
			var tab := DockLook.lean_box(DockLook.INK, DeepUi.pt(4) if DeepUi.phone else 8.0, DeepUi.pt(8) if DeepUi.phone else 16.0, DeepUi.pt(2) if DeepUi.phone else 4.0)
			tab.line = DockLook.GOLD
			tab.line_width = DeepUi.pt(1) if DeepUi.phone else 2.0
			(said as Label).add_theme_stylebox_override("normal", tab)
	page.over_row = over
	page.over_host = float_host
	var hand_row := DeepUi.hbox(middle, 8)
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	## The dice stand on the dock's own ink (the Poster tray: no slab behind them).
	_tray_box = DeepUi.hbox(hand_row, int(TRAY_GAP))
	_tray_box.alignment = BoxContainer.ALIGNMENT_CENTER
	## The phantoms fan out behind the die they copy (see `_sync_phantoms`); this row is kept
	## empty for the counts that still look for it.
	_phantom_box = DeepUi.hbox(hand_row, 6)
	_phantom_box.visible = false
	if DeepUi.phone:
		DeepUi.gap(middle, DeepUi.pt(PHONE_UNDER_DICE)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var buttons := DeepUi.hbox(middle, int(DeepUi.pt(6)) if DeepUi.phone else 12)
	## The phone's stand at the dock's right end, Lock in last, under the right thumb (D2).
	buttons.alignment = BoxContainer.ALIGNMENT_END if DeepUi.phone else BoxContainer.ALIGNMENT_CENTER
	if page.mine:
		## Reroll: a slate plate, its mark, its word, and the rerolls left as green diamonds at
		## its right end (the Poster buttons).
		_reroll_button = DeepUi.icon_button(buttons, "reroll", "Reroll", _reroll, 15 if DeepUi.phone else 17, DeepUi.INFO)
		DockLook.dress_quiet(_reroll_button, DeepUi.pt(5) if DeepUi.phone else 8.0, DeepUi.pt(2.5) if DeepUi.phone else 5.0)
		_reroll_button.custom_minimum_size = Vector2(REROLL_WIDTH, BUTTONS_ROW)
		## Its word says what it does: no plate on the desk, its key on it (the owner's I-P2 B,
		## December 10, 2026). The phone's round key has no word, so its plate stays (`_sync_hud`).
		_reroll_button.tooltip_text = ""
		DockLook.key_cap(_reroll_button, "R")
		## The rerolls left: green diamonds while one is still to spend, the slate's own line once
		## it is spent.
		var pips := Control.new()
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DeepUi.phone:
			## The phone's round key (D2): the pips in a row under its mark, inside the ring.
			pips.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
			pips.offset_left = -DeepUi.pt(11)
			pips.offset_right = DeepUi.pt(11)
			pips.offset_top = -DeepUi.pt(10)
			pips.offset_bottom = -DeepUi.pt(4)
		else:
			pips.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			pips.offset_left = -44.0
			pips.offset_right = -14.0
			pips.offset_top = -6.0
			pips.offset_bottom = 6.0
		pips.draw.connect(func() -> void:
			var left_now: int = int(pips.get_meta("left", 0))
			var shown_pips: int = mini(int(pips.get_meta("total", 2)), 4)
			if shown_pips <= 0:
				return
			## As large as the room at the button's end allows: 11 across for two on the desk.
			var most: float = DeepUi.pt(5) if DeepUi.phone else 11.0
			var stride: float = minf(most * 1.35, pips.size.x / float(shown_pips))
			var edge: float = minf(most, stride * 0.85)
			var mid: float = pips.size.y * 0.5
			## (The phone's row is centred under the key's mark.)
			var start: float = (pips.size.x - stride * float(shown_pips - 1) - edge) * 0.5 if DeepUi.phone else 0.0
			for i in range(shown_pips):
				var x: float = start + float(i) * stride + edge * 0.5
				pips.draw_colored_polygon(PackedVector2Array([Vector2(x, mid - edge * 0.5), Vector2(x + edge * 0.5, mid), Vector2(x, mid + edge * 0.5), Vector2(x - edge * 0.5, mid)]),
					DockLook.GO_HI if i < left_now else DockLook.LINE))
		_reroll_button.add_child(pips)
		page.reroll_pips = pips
		if DeepUi.phone:
			_round_key(_reroll_button)
		else:
			for style_name in DockLook.BUTTON_STATES:
				var box: StyleBox = _reroll_button.get_theme_stylebox(style_name)
				if box != null:
					box.content_margin_right = box.content_margin_right + 30.0
		## Puck's Turn over: a square key, the eye and the turns left (the owner's hotbar review F1,
		## December 1, 2026: the word made the row wider than the dock, and Lock in ran off the
		## screen). Its plate and the hint over the dice say what it does.
		_flip_button = DeepUi.icon_button(buttons, "eye", "1", _flip, 15 if DeepUi.phone else 17, DeepUi.ACCENT)
		DockLook.dress_quiet(_flip_button, DeepUi.pt(4) if DeepUi.phone else 6.0, DeepUi.pt(2.5) if DeepUi.phone else 5.0)
		for style_name in DockLook.BUTTON_STATES:
			var squared: StyleBox = _flip_button.get_theme_stylebox(style_name)
			if squared != null:
				squared.content_margin_left = DeepUi.pt(6) if DeepUi.phone else 10.0
				squared.content_margin_right = DeepUi.pt(6) if DeepUi.phone else 10.0
		_flip_button.add_theme_constant_override("h_separation", int(DeepUi.pt(2)) if DeepUi.phone else 4)
		_flip_button.custom_minimum_size = Vector2(BUTTONS_ROW, BUTTONS_ROW)
		_flip_button.tooltip_text = SHIFT_TIP
		## Its face is a mark and a count, not a word: it keeps its plate, and wears its key.
		DockLook.key_cap(_flip_button, "F")
		_flip_button.visible = false
		_flip_button.gui_input.connect(_flip_pressed_greyed)
		## Lock in: the fight's one green action, the display face in capitals.
		_lock_button = DeepUi.primary(buttons, "check", "Lock in", _toggle_lock, 16)
		DockLook.dress_go(_lock_button, DeepUi.pt(6) if DeepUi.phone else 11.0, DeepUi.pt(3) if DeepUi.phone else 7.0)
		DeepUi.set_text_size(_lock_button, 15 if DeepUi.phone else 30)
		_lock_button.add_theme_font_override("font", DeepUi.display_font())
		_lock_button.custom_minimum_size = Vector2(LOCK_WIDTH, BUTTONS_ROW)
		_lock_button.tooltip_text = ""
		DockLook.key_cap(_lock_button, "Space")
		page.resolve_plate = _build_resolve_plate(buttons)
		_buttons_height = buttons.get_combined_minimum_size().y
	else:
		## Where the reader's buttons are: whether they are still choosing or locked in, and
		## the rerolls they have left.
		page.mate_state = buttons
		buttons.custom_minimum_size.y = maxf(_buttons_height, BUTTONS_ROW)
	## The Void's marks over this page's dock: the float row of phantom dice over the tray (the
	## riders' popout is made as it opens), and the counter of the rail's plays under the rail.
	var row := VoidMarks.PhantomRow.new()
	row.name = "PhantomRow"
	row.visible = false
	var row_page: Page = page
	row.die_anchor = func(die_id: String) -> Control:
		var view: Variant = row_page.dice_views.get(die_id, null)
		return view if view is Control and is_instance_valid(view) else null
	row.socket_anchor = func(flat: int) -> Control: return _flat_main(row_page, flat)
	row.maker_of = func(die_id: String) -> Dictionary: return row_page.phantom_makers.get(die_id, {})
	_hud.add_child(row)
	page.phantom_row = row
	if page.meter != null:
		## The plays counter stands over the rail's left end (its own place on the screen, not
		## laid in the dock's rows), edged dark to read over the room.
		var plays := DeepUi.label(left, "", 12, Color("b9c4dc"))
		plays.add_theme_font_override("font", DeepUi.bold_font())
		plays.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
		plays.add_theme_constant_override("outline_size", int(DeepUi.pt(3)) if DeepUi.phone else 5)
		plays.top_level = true
		plays.z_index = 4
		plays.visible = false
		page.plays_label = plays
	_page = was

static func _round_key(b: Button) -> void:
	## The phone's Reroll (D2, December 3, 2026): a round slate key, BUTTONS_ROW across, its mark
	## over the rerolls left (the pips, laid by the caller) and no word; a hold or its plate says it.
	var across: float = BUTTONS_ROW
	var lift: float = DeepUi.pt(1.5)
	var depth: float = DeepUi.pt(2.5)
	for state in DockLook.BUTTON_STATES:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(int(across))
		box.corner_detail = 16
		box.anti_aliasing = true
		box.content_margin_left = 0.0
		box.content_margin_right = 0.0
		box.content_margin_top = 0.0
		## The mark stands over the pips.
		box.content_margin_bottom = DeepUi.pt(8)
		box.shadow_color = DockLook.INK_DEEP
		box.shadow_size = 1
		box.shadow_offset = Vector2(depth, depth)
		match state:
			"normal":
				box.bg_color = DockLook.SLATE_HI
			"hover", "hover_pressed":
				box.bg_color = DockLook.LINE
				box.shadow_offset = Vector2(depth, depth + lift)
			"pressed":
				box.bg_color = DockLook.SLATE
				box.shadow_offset = Vector2(depth, depth) * 0.35
			"disabled":
				box.bg_color = DockLook.SLATE
				box.shadow_offset = Vector2(depth, depth) * 0.6
			"focus":
				box.draw_center = false
				box.shadow_size = 0
				box.set_border_width_all(int(DeepUi.pt(1.5)))
				box.border_color = DockLook.PAPER
		b.add_theme_stylebox_override(state, box)
	b.custom_minimum_size = Vector2(across, across)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("h_separation", 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _build_resolve_plate(buttons: Control) -> PanelContainer:
	## While the turn resolves, Reroll and Lock in give way to one quiet plate (the owner's hotbar
	## review F4, December 1, 2026): RESOLVING, what a hold does and the speed key (N6), with a tick
	## along its foot for each gem the rail fires. Past the key it takes no press of its own: a
	## press on it is a press on the dock, which hurries the turn.
	var plate := PanelContainer.new()
	plate.name = "ResolvePlate"
	plate.visible = false
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	var lean: float = DeepUi.pt(6) if DeepUi.phone else 11.0
	var face := DockLook.lean_box(DockLook.SLATE_HI, lean, lean + (DeepUi.pt(5) if DeepUi.phone else 10.0), DeepUi.pt(2) if DeepUi.phone else 4.0, DockLook.INK_DEEP, DeepUi.pt(2.5) if DeepUi.phone else 5.0)
	face.content_margin_bottom = DeepUi.pt(5) if DeepUi.phone else 10.0
	plate.add_theme_stylebox_override("panel", face)
	plate.custom_minimum_size.y = BUTTONS_ROW
	buttons.add_child(plate)
	## The desk's gaps are 8, not 12 (December 5, 2026): at 12 the middle words had 92 px and
	## "every gem fired" was cut to "every gem fl..." on every turn.
	## The phone's gaps are 4 points, not 5, and it has no turning mark before the word: the room
	## they took holds the speed key (N6, December 6, 2026), and the plate stays as wide as the two
	## buttons it stands in for.
	var row := DeepUi.hbox(plate, int(DeepUi.pt(4)) if DeepUi.phone else 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var turning: TextureRect = DeepUi.icon(row, "reroll", DeepUi.pt(11) if DeepUi.phone else 22.0, DeepUi.INFO)
	turning.name = "Turning"
	turning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turning.visible = not DeepUi.phone
	var word: Label = DeepUi.label(row, "RESOLVING", 13 if DeepUi.phone else 26, DockLook.PAPER)
	word.add_theme_font_override("font", DeepUi.display_font())
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## The words of how far along ("gem 2 of 4", "every gem fired", "the creatures") gave their room
	## to the speed key (N6, the owner, December 6, 2026: "We can remove the '___ fired' text"): the
	## ticks along the foot say how far along. The word takes what the key and the hold leave.
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hurry: Label = DeepUi.label(row, "Hold to hurry", 11 if DeepUi.phone else 14, DockLook.PAPER)
	hurry.name = "Hurry"
	hurry.add_theme_font_override("font", DeepUi.bold_font())
	hurry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hurry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_speed_key(row)
	var ticks := Control.new()
	ticks.name = "Ticks"
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(ticks)
	ticks.draw.connect(func() -> void:
		var total: int = int(plate.get_meta("total", 0))
		if total <= 0:
			return
		var done: int = int(plate.get_meta("done", 0))
		## (The panel lays its children in its content margins: the ticks are drawn from the
		## plate's own corner.)
		var origin: Vector2 = -ticks.position
		var depth: float = DeepUi.pt(2.5) if DeepUi.phone else 5.0
		var foot: float = origin.y + plate.size.y - depth - (DeepUi.pt(3) if DeepUi.phone else 6.0)
		var left: float = origin.x + lean + (DeepUi.pt(3) if DeepUi.phone else 6.0)
		var room: float = plate.size.x - depth - lean * 2.0 - (DeepUi.pt(6) if DeepUi.phone else 12.0)
		var each: float = room / float(total)
		var thick: float = DeepUi.pt(2) if DeepUi.phone else 4.0
		var gap: float = minf(each * 0.25, DeepUi.pt(2) if DeepUi.phone else 4.0)
		for k in range(total):
			var tone: Color = DockLook.GO_HI if k < done else (DockLook.PAPER if k == done and bool(plate.get_meta("firing", false)) else DockLook.LINE)
			var x: float = left + each * float(k)
			ticks.draw_colored_polygon(PackedVector2Array([Vector2(x + gap + thick * 0.4, foot - thick), Vector2(x + each - gap + thick * 0.4, foot - thick), Vector2(x + each - gap, foot), Vector2(x + gap, foot)]), tone))
	return plate

## Creatures are acting on the turn being resolved (from their first move to the next rail or turn).
var _creatures_acting: bool = false

func _sync_resolve_plate() -> void:
	## A tick lit for every gem the rail being followed has fired (all of them while the creatures
	## act), and the speed key lit at the speed the turn plays at.
	var plate: Control = _local_page.resolve_plate if _local_page != null else null
	if plate == null or not is_instance_valid(plate):
		return
	var page: Page = _page_for(_firing_id) if not _firing_id.is_empty() and _page_for(_firing_id) != null else _page_for(_shown_owner())
	var total: int = 0
	var done: int = 0
	if page != null:
		var counted: Dictionary = {}
		for entry in page.forecast.get("sockets", []):
			if entry is Dictionary and bool(entry.get("active", false)):
				counted[int(entry.get("socket", -1))] = true
		total = counted.size()
		for socket in page.outcomes.keys():
			if counted.has(int(socket)):
				done += 1
	if _creatures_acting:
		done = total
	_sync_speed_key()
	plate.set_meta("total", total)
	plate.set_meta("done", done)
	plate.set_meta("firing", not _creatures_acting and done < total)
	var ticks: Control = plate.get_node_or_null("Ticks")
	if ticks != null:
		ticks.queue_redraw()

# --- the speed key -------------------------------------------------------------------------------

## The resolve plate's speed key (N6, the owner, December 6, 2026): 1×, 2× or 4×, the same setting
## as the Menu's Settings > Fight speed (`settings.speed`, the menu's SPEEDS), and it stays set. The
## desk's is the three segments the menu has; the phone's one key that steps to the next, drawn
## small and reaching a finger's least (it had no room for three). In a party only the host sets
## it: a guest's shows the host's speed and takes no press. `speed_owner` is the node holding the
## settings and the session (the app, found up the tree when it is not set: a test sets its own).
var speed_owner: Node = null

func _speed_app() -> Node:
	if speed_owner != null and is_instance_valid(speed_owner):
		return speed_owner
	var at: Node = get_parent()
	while at != null:
		if "settings" in at and "session" in at and at.get("session") is DeepSession:
			return at
		at = at.get_parent()
	return null

static func _speed_led(app: Node) -> bool:
	## Whether this reader sets the fight's speed: alone, or the host of a party.
	var session: Variant = app.get("session") if app != null else null
	return session is DeepSession and ((session as DeepSession).is_host or not (session as DeepSession).in_party())

func _speed_now() -> float:
	## The speed the turns play at: the reader's own, or in a party as a guest the host's (it
	## comes with every step the host sends, a hurried turn's included).
	var app: Node = _speed_app()
	var session: Variant = app.get("session") if app != null else null
	if not session is DeepSession:
		return 1.0
	return (session as DeepSession).speed if _speed_led(app) else (session as DeepSession).host_speed

static func speed_index(speed: float) -> int:
	## The step of the menu's SPEEDS nearest `speed`.
	var best: int = 0
	for i in range(GameMenu.SPEEDS.size()):
		if absf(float(GameMenu.SPEEDS[i][1]) - speed) < absf(float(GameMenu.SPEEDS[best][1]) - speed):
			best = i
	return best

func _set_speed(value: float) -> void:
	## Sets the fight speed as Settings > Fight speed does: the setting, the session's clock (as
	## the app takes it up, `_apply_settings`; not the rest of that, which would take the graphics
	## up again mid-fight) and the settings written to disk (as the menu's close does).
	var app: Node = _speed_app()
	if app == null or not _speed_led(app):
		return
	var settings: Variant = app.get("settings")
	if settings is Dictionary:
		(settings as Dictionary)["speed"] = value
	(app.get("session") as DeepSession).speed = maxf(1.0, value)
	var saves: Variant = app.get("saves")
	if saves is DeepSaveStore and settings is Dictionary:
		(saves as DeepSaveStore).save_settings(settings)
	DeepAudio.play("ui_tap", {"volume": 0.5, "gap": 0.05})
	_sync_speed_key()

func _speed_pressed(index: int) -> void:
	## A segment of the desk's key, or the phone's key (-1: the next speed round).
	var key: Control = _speed_key()
	if key == null:
		return
	if index < 0:
		if Tips.held(key):
			return
		index = (speed_index(_speed_now()) + 1) % GameMenu.SPEEDS.size()
	_set_speed(float(GameMenu.SPEEDS[index][1]))
	if not _headless:
		DeepUi.pulse(key.get_child(index) if not DeepUi.phone and index < key.get_child_count() else key, 1.08, 0.2)

func _speed_key() -> Control:
	var plate: Control = _local_page.resolve_plate if _local_page != null else null
	if plate == null or not is_instance_valid(plate):
		return null
	return plate.find_child("Speed", true, false) as Control

func _speed_words() -> Control:
	## The key's plate: what it is, or why a guest's takes no press.
	var app: Node = _speed_app()
	var now: String = str(GameMenu.SPEEDS[speed_index(_speed_now())][0])
	var said: String = "How fast a locked-in turn plays out, %s now. It stays set: the same as Fight speed in the Menu's Settings." % now
	if DeepUi.phone:
		said = "Tap for 1×, 2×, or 4×: how fast a locked-in turn plays out, %s now. It stays set, as Fight speed in the Menu's Settings does." % now
	if app != null and not _speed_led(app):
		said = "In a party the host sets the fight speed. Every turn plays at theirs: %s." % now
	return Plates.words("Fight speed", said, "", DeepUi.INFO)

func _build_speed_key(row: Control) -> void:
	## The key at the plate's right end. Every part of it is as wide whichever speed is lit, and
	## lighting one changes only colors: pressing it moves nothing ("Make sure it doesn't cause
	## any awkward layout shifts", the owner).
	if DeepUi.phone:
		var key := Button.new()
		key.name = "Speed"
		key.focus_mode = Control.FOCUS_NONE
		key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.set_text_size(key, 11)
		key.add_theme_font_override("font", DeepUi.bold_font())
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(key)
		_speed_face(key, true, DeepUi.pt(2.5))
		## As wide as its widest word.
		var widest: float = 0.0
		for option in GameMenu.SPEEDS:
			key.text = str(option[0])
			widest = maxf(widest, key.get_combined_minimum_size().x)
		key.custom_minimum_size.x = widest
		key.pressed.connect(_speed_pressed.bind(-1))
		Tips.attach(key, _speed_words, {"tone": DeepUi.INFO})
		## Its press reaches over the plate's whole height and past its face either way to a
		## finger's least, into the plate's own margin and gaps, not over the words beside it.
		var reach: Control = DeepUi.reach(key, Vector2.ZERO)
		var fit_reach := func() -> void:
			var face: Vector2 = key.size if key.size != Vector2.ZERO else key.get_combined_minimum_size()
			(reach as DeepUi.ReachPad).set_grow(Vector2(maxf(0.0, (DeepUi.pt(DeepUi.FINGER_LEAST) - face.x) * 0.5), maxf(0.0, (BUTTONS_ROW - face.y) * 0.5)))
		key.resized.connect(fit_reach)
		fit_reach.call()
		return
	var segments := DeepUi.hbox(row, 2)
	segments.name = "Speed"
	segments.mouse_filter = Control.MOUSE_FILTER_PASS
	segments.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in range(GameMenu.SPEEDS.size()):
		var b := Button.new()
		b.name = "Speed%d" % i
		b.text = str(GameMenu.SPEEDS[i][0])
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		DeepUi.set_text_size(b, 14)
		b.add_theme_font_override("font", DeepUi.bold_font())
		b.custom_minimum_size = Vector2(30, 28)
		segments.add_child(b)
		_speed_face(b, false, 6.0)
		b.pressed.connect(_speed_pressed.bind(i))
		Tips.attach(b, _speed_words, {"tone": DeepUi.INFO})

static func _speed_face(b: Button, on: bool, pad: float) -> void:
	## A segment's look, as the menu's (game_menu.gd `_segment`) on the plate's slate: the lit one
	## paper with ink words, the others darker slate with muted words, a shade lighter under the
	## pointer; one that takes no press (a guest's) dimmed. Only colors change with `on`.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill: Color = DockLook.PAPER if on else (DockLook.LINE if state in ["hover", "pressed", "hover_pressed"] else DockLook.SLATE)
		if state == "disabled":
			fill = Color(DockLook.PAPER, 0.55) if on else DockLook.SLATE
		var box := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, DeepUi.pt(2.5) if DeepUi.phone else 5.0, 0.0)
		box.content_margin_left = pad
		box.content_margin_right = pad
		box.content_margin_top = DeepUi.pt(1) if DeepUi.phone else 2.0
		box.content_margin_bottom = DeepUi.pt(1) if DeepUi.phone else 2.0
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var words: Color = DockLook.INK if on else DockLook.MUTED
	for key in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		DockLook.set_ink(b, StringName(key), words)
	DockLook.set_ink(b, &"font_disabled_color", Color(words, 0.7))

func _sync_speed_key() -> void:
	## The key lit at the speed the turns play at; a guest's greyed (the host sets it).
	var key: Control = _speed_key()
	if key == null:
		return
	var at: int = speed_index(_speed_now())
	var app: Node = _speed_app()
	var led: bool = app == null or _speed_led(app)
	if key is Button:
		var one: Button = key
		var said: String = str(GameMenu.SPEEDS[at][0])
		if one.text != said:
			one.text = said
		if one.disabled == led:
			one.disabled = not led
		if not one.has_meta("lit_at") or bool(one.get_meta("lit_at")) != led:
			one.set_meta("lit_at", led)
			_speed_face(one, led, DeepUi.pt(2.5))
		return
	for i in range(key.get_child_count()):
		var b: Button = key.get_child(i) as Button
		if b == null:
			continue
		if b.disabled == led:
			b.disabled = not led
		if int(b.get_meta("lit", -1)) != int(i == at):
			b.set_meta("lit", int(i == at))
			_speed_face(b, i == at, 6.0)

func _step_called(step: int, page: Page) -> void:
	## Each of Resonance's nine steps is called out over the plate as it is reached (the owner's
	## words, December 4, 2026: Resonant, Ringing, Resounding!, Echoing, Booming!, Thunderous!,
	## Deafening!, Shattering!, Transcendent!) in the step's color, bigger and longer at 100,
	## 1,000 and 10,000, with a chime a step higher each time, a spray of its colors and a kick of
	## the screen. Only on the page that is up and only on the way up; several steps reached at
	## once call the highest, and calls close together stack rather than replace each other.
	if _headless or page == null or page.meter == null or not is_instance_valid(page.meter):
		return
	var was: int = page.step_seen
	page.step_seen = step
	if step <= was or step <= 0 or page != _page_for(_shown_owner()) or not page.meter.is_visible_in_tree():
		return
	var big: bool = ResonanceMeter.BIG_STEPS.any(func(at: int) -> bool: return at > was and at <= step)
	var size: int = (30 if big else 22) + step
	var tone: Color = ResonanceMeter.step_tone(step, 0.7, 0.0, 0.3).lerp(DockLook.PAPER, 0.2)
	var said: Label = _call_at(page.resonance_box, str(ResonanceMeter.STEP_WORDS[step - 1]).to_upper(), tone, size, 1.5 if big else 1.0)
	if said != null and step >= ResonanceMeter.EVERY_COLOR:
		## Every color runs through the word; Transcendent's in its moving gold.
		said.create_tween().tween_method(func(clock: float) -> void:
			if is_instance_valid(said):
				said.add_theme_color_override("font_color", ResonanceMeter.step_tone(step, 0.85, clock, 0.4).lerp(Color.WHITE, 0.15)), 0.0, 4.0, 1.6)
	DeepAudio.from(page.resonance_box, "harmony", {"volume": (0.75 if big else 0.55) * (1.0 if page.mine else 0.7), "pitch": 1.0 + 0.06 * float(step), "vary": 0.0})
	DeepUi.spring(page.resonance_box, 0.5 if big else 0.3, 7.0, 0.5)
	## The screen takes the whoosh, hardest at the three big steps.
	if _screen_fx != null and page.mine:
		_screen_fx.kick((0.55 if big else 0.25) + 0.04 * float(step))
	for part in range(3):
		_burst(self, _center_of(page.resonance_box), ResonanceMeter.step_tone(step, 1.0 - 0.45 * float(part), 0.0, 0.2 + 0.3 * float(part)), (14 if big else 8) + 3 * step, 150.0 + 20.0 * float(step), 0.6, 5.0)

func _call_at(anchor: Control, text: String, color: Color, size: int, hold: float) -> Label:
	## `_float_at` for a call that should stay up longer (`hold` times as long, rising as much
	## further), handing back its label so its color can move.
	if anchor == null or not is_instance_valid(anchor) or _headless or _covered:
		return null
	if not _flourish_ok():
		return null
	anchor = _shown_anchor(anchor)
	var at: Vector2 = anchor.global_position + Vector2(anchor.size.x * 0.5, 0) - global_position
	if _in_float_lane(anchor):
		var font: Font = DeepUi.title_font(size)
		var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 6.0
		at.y = minf(at.y, _float_lane(global_position.x + at.x, half) - global_position.y - font.get_height(size))
	return DeepUi.float_text(self, _unstack(at, size), text, color, size, 46.0 * hold, 0.9 * hold)

static func _spare_after_dice(columns: Container, left: Control, middle: Control) -> void:
	## The dice's column takes half of what a wide dock has to spare, the dice and their buttons
	## kept at its left, against Resonance's plate (card E3); the rail's column takes the other
	## half before the rail. A row shares out its room by its children's whole widths, not by
	## what is spare, so each column's share is set to its own width and half the spare before
	## every sort. A dock no wider than what stands in it is laid as before.
	var holder: Control = middle.get_parent() as Control
	if holder == null:
		return
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	columns.pre_sort_children.connect(func() -> void:
		if not is_instance_valid(left) or not is_instance_valid(holder):
			return
		var spare: float = maxf(0.0, columns.size.x - columns.get_combined_minimum_size().x)
		left.size_flags_stretch_ratio = maxf(1.0, round(left.get_combined_minimum_size().x + spare * 0.5))
		holder.size_flags_stretch_ratio = maxf(1.0, round(holder.get_combined_minimum_size().x + spare * 0.5)))

static func tray_column(columns: Control) -> MarginContainer:
	## The dice's column in a dock's row (the fight's and the run's alike): a holder narrower
	## than what stands in it by `TRAY_INTO` and `TRAY_OUT`, so the empty margins of the first
	## and last die's boxes take no room in the row.
	var holder := MarginContainer.new()
	holder.name = "TrayColumn"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("margin_left", -int(TRAY_INTO))
	holder.add_theme_constant_override("margin_right", -int(TRAY_OUT))
	holder.add_theme_constant_override("margin_top", 0)
	holder.add_theme_constant_override("margin_bottom", 0)
	columns.add_child(holder)
	return holder

func _resonance_words(page: Page) -> Control:
	## Resonance's plate: what adds to it, and what the light in the bar is saying right now.
	var words: String = "Each gem that fires from a socket that shows its color adds one, and one more beside a gem of its color that rang; a gem that stays dark costs nothing. Your Birthstone reads it last. From 25 the bar lights up, and it changes at %s: every color from 1,000, Transcendent at 10,000." % ", ".join(ResonanceMeter.STEPS.slice(1).map(func(at: int) -> String: return DeepUi.number(at)))
	var step: int = page.meter.step() if page != null and page.meter != null and is_instance_valid(page.meter) else 0
	if step > 0:
		words += "
%s (step %d of %d)." % [str(ResonanceMeter.STEP_WORDS[step - 1]).trim_suffix("!"), step, ResonanceMeter.STEPS.size()]
	if page != null and page.meter != null and is_instance_valid(page.meter) and page.meter.damped:
		words += "
A Null Shade is in the room: the gems ring for half, and the light stays grey."
	return Plates.words("Resonance", words, "the rail ringing", DeepUi.RESONANCE)

func _vitals_plate(page: Page) -> Control:
	## The ring's plate: the numbers, and what the ring and the arc outside it are.
	var unit: Dictionary = DeepBattle.player(state, local_id if page.mine else page.id)
	if unit.is_empty():
		return null
	var shown: Dictionary = _shown(unit)
	var words: String = "Health, %s of %s. The bar has a line every %s. " % [DeepUi.number(int(shown.hp)), DeepUi.number(int(shown.max_hp)),
		DeepUi.number(VitalsBar.line_steps(maxi(int(shown.max_hp), int(shown.hp) + int(shown.get("block", 0)))).x)]
	if int(shown.get("block", 0)) > 0:
		words += "Block is the pale blue after your health, with its number in the blue pill. It soaks %s hit damage, and falls away at your next turn unless Retain keeps it. " % DeepUi.number(int(shown.block))
	else:
		words += "Block, when there is any, carries the bar on in pale blue after your health. "
	var dues: Vector2i = _dues(unit, shown)
	if dues.x > 0:
		words += "Poison is the violet pill: %s comes off at the end of the turn, hatched in violet at the end of your health, then a stack less each turn. " % DeepUi.number(dues.x)
	if int(unit.get("statuses", {}).get("burn", 0)) > 0:
		words += "Burn is the ember pill, %s stacks: it takes them at the end of the turn, block first (%s gets past yours now, hatched in ember on the bar), then a stack less each turn. " % [DeepUi.number(int(unit.get("statuses", {}).get("burn", 0))), DeepUi.number(dues.y)]
	if int(unit.get("statuses", {}).get("regeneration", 0)) > 0:
		words += "Regeneration is the pale green pill: it heals %s at the end of the turn, after Poison, then a stack less each turn. " % DeepUi.number(int(unit.get("statuses", {}).get("regeneration", 0)))
	words += "A blow being counted hatches in red what it will take."
	## A teammate's page: their health, not "your" (UI audit, December 9, 2026, lane I).
	if not page.mine:
		words = words.replace("your health", "their health").replace("your next turn", "their next turn").replace("gets past yours", "gets past theirs")
	return Plates.words(str(unit.get("name", "")), words, DeepContent.character_title(str(unit.get("character", ""))), DeepUi.HP)

func _sync_passive(page: Page, unit: Dictionary) -> void:
	## The passive's tag on a slab: whose it is, and whether it is used for this turn (a Sleight
	## turned over). Its plate, if it is up, says the new moment.
	var passive: Dictionary = unit.get("passive", {})
	page.hp_bar.set_passive(passive, page.face.tint, str(passive.get("kind", "")) == "free_flip" and int(unit.get("flips", 0)) <= 0)
	var now: String = Plates.passive_now(unit, state, page.mine)
	if str(page.hp_bar.passive_tag.get_meta("now", "")) != now:
		page.hp_bar.passive_tag.set_meta("now", now)
		Tips.refresh(page.hp_bar.passive_tag)
	_fit_passive(page)

func _fit_passive(page: Page) -> void:
	## On the phone the slab is as much wider as the passive's name needs, where the dock has it
	## to spare; a dock with a die or a button more than most keeps the mark alone. Resonance's
	## plate is counted whether or not it is up, so the slab never changes width as it comes in.
	if not DeepUi.phone or page.root == null or page.hp_bar == null or size.x <= 0.0:
		return
	page.block.fit_ring()
	var needs: float = page.root.get_combined_minimum_size().x + _dock.get_theme_stylebox("panel").get_minimum_size().x
	if page.meter != null and not page.meter.box.visible:
		needs += DeepUi.pt(ResonanceMeter.WIDTH_PT)
	page.hp_bar.fit_passive(needs, size.x)

func _passive_pays(id: String, seconds: float = PassiveTag.PAY_SECONDS) -> void:
	## A passive pays: its tag goes gold where its player's slab is up, so the name called out
	## over the dock and the one on the slab are seen to be the same thing.
	var page: Page = _page_for(id)
	if page != null and page.hp_bar != null and is_instance_valid(page.hp_bar) and _is_shown(id):
		page.hp_bar.passive_tag.pay(seconds)

func _sync_pips(left: int, total: int) -> void:
	var pips: Control = _page.reroll_pips
	if pips == null or not is_instance_valid(pips):
		return
	pips.set_meta("left", left)
	pips.set_meta("total", maxi(total, left))
	pips.queue_redraw()

func _dress_dock(tone: Color, _theirs: bool) -> void:
	## The dock's plate (`dock_bar`): an ink bar from edge to edge, whose sliver along the top is
	## paper under the reader's page alone, gold under it in a party, and the seat color of
	## whoever else's page is up. One plate for the whole fight, its sliver eased from one
	## player's color to the next.
	if tone == _dock_tone:
		return
	_dock_tone = tone
	var first: bool = _dock_style == null
	if first:
		_dock_style = dock_bar(tone)
		## Its ink runs on under the sides of a window wider than 21:9 (card E3).
		DeepUi.bleed_box(_dock_style)
		_dock.add_theme_stylebox_override("panel", _dock_style)
	if _dock_tween != null and _dock_tween.is_valid():
		_dock_tween.kill()
	if first or _headless or not is_inside_tree():
		_dock_style.border_color = tone
		return
	_dock_tween = create_tween()
	_dock_tween.tween_property(_dock_style, "border_color", tone, 0.28).set_trans(Tween.TRANS_SINE)

func dock_height() -> float:
	## How tall the dock stands with the reader's page in it: the run's own dock, outside a
	## fight, stands exactly as tall, so the bottom of the screen never jumps.
	return _dock.get_combined_minimum_size().y if _dock != null else 0.0

func bind(player_id: String) -> void:
	local_id = player_id

func show_state(battle: Dictionary, at_depth: int, new_forecast: Dictionary = {}, new_context: Dictionary = {}) -> void:
	_shows += 1
	modulate.a = 1.0
	state = battle
	depth = at_depth
	## Once the hand is locked in, the forecast it was locked in with stays up: the rail keeps
	## showing what would fire, and each gem corrects it as it actually fires or fizzles.
	if wants_forecast(battle):
		_held_forecast = new_forecast
	forecast = _held_forecast
	if not new_context.is_empty():
		context = new_context
	## Enemy ids start again at e0 in every fight, so a new fight is recognised by the run's
	## fight count, where it is, and who it opened with, and everything pinned to the old one
	## is let go. Something summoned or split off mid-fight is not a new fight.
	var founders: Array = state.get("enemies", []).filter(func(e: Dictionary) -> bool:
		return str(e.get("summoned_by", "")).is_empty() and not str(e.get("id", "")).contains("_split"))
	var signature: String = "%d|%d|%s" % [int(context.get("fight", 0)), depth, ",".join(founders.map(func(e: Dictionary) -> String: return "%s:%s" % [str(e.get("id", "")), str(e.get("key", ""))]))]
	if signature != _battle_signature:
		_battle_signature = signature
		_forget_fight()
	_rebuild_chamber()
	_place_creatures()
	_pet_view().sync()
	_ping_view().sync()
	_sync()
	_sync_fallen()

func _sync_fallen() -> void:
	## Whether a boss is down on its last point right now: the room dims by a third and its
	## heart is heard, until it has got back up (or the fight has ended some other way).
	var down: bool = false
	if str(state.get("phase", "")) != "over":
		for foe in state.get("enemies", []):
			if bool(foe.get("fallen", false)) and int(foe.get("hp", 0)) > 0:
				down = true
	if down == _fallen_now:
		return
	_fallen_now = down
	if _headless or not is_inside_tree():
		_fall_dim.color.a = 0.34 if down else 0.0
		return
	if _fall_tween != null and _fall_tween.is_valid():
		_fall_tween.kill()
	_fall_tween = create_tween().set_ignore_time_scale(true)
	_fall_tween.tween_property(_fall_dim, "color:a", 0.34 if down else 0.0, 0.5 if down else 0.25).set_trans(Tween.TRANS_SINE)
	if _heart == null:
		_heart = Timer.new()
		_heart.wait_time = 1.05
		_heart.ignore_time_scale = true
		_heart.timeout.connect(func() -> void: DeepAudio.play("heartbeat", {"volume": 0.8, "gap": 0.2}))
		add_child(_heart)
	if down:
		_heart.start()
	else:
		_heart.stop()

func wants_forecast(battle: Dictionary) -> bool:
	## Whether show_state would take a new forecast for this state: while planning, or with
	## none held. Asked first, so a forecast nobody will look at is never worked out.
	return str(battle.get("phase", "")) == "planning" or _held_forecast.is_empty()

func _forget_fight() -> void:
	selected.clear()
	_held.clear()
	_taken_by.clear()
	_locked_by.clear()
	_broken_by.clear()
	_shrunk.clear()
	_snuffed.clear()
	if _law_fx != null:
		_law_fx.clear()
	if _water != null and is_instance_valid(_water):
		_water.queue_free()
	_water = null
	if _enemy_panel != null:
		_enemy_panel.reset()
	_enemy_roll_id = ""
	_lit_move = ""
	_close_die_window()
	for page in _all_pages():
		if page.hp_bar != null and is_instance_valid(page.hp_bar):
			page.hp_bar.passive_tag.settle()
		page.outcomes.clear()
		page.birth_outcome = {}
		## The last fight's "dealt" count goes with it: no turn_begin clears it before turn 1.
		page.turn_dealt = 0
		## And its Resonance, light and all: the screen stays up between fights, so the last
		## fight's glow would otherwise open the next one, easing away.
		_open_resonance(page, 0)
		## And the worn stone's own pieces, which keep what a fight has grown (made again at the next sync).
		_drop_act(page)
	if _aurora != null:
		_aurora.settle()
	## A new fight opens on the reader's own page.
	_shown_id = ""
	_firing_id = ""
	_fired.clear()
	_seen_rerolls.clear()
	_seen_locked.clear()
	_rerolled_at.clear()
	_passing.clear()
	_won = false
	for id in _swells.keys():
		_close_swell(str(id))
	_blow_token.clear()
	_pot_held.clear()
	if not _bank_held.is_empty():
		_bank_held.clear()
		bank_changed.emit(0)
	_study_lag = 0
	_leech_beat.clear()
	_trigger_seen.clear()
	_trigger_flags.clear()
	_rewritten.clear()
	_infinity_seen = false
	_foe_facts.clear()
	## A fight opens on its first turn with no turn_begin of its own: its passives are due.
	_opening_due = true
	for id in _plates.keys():
		if is_instance_valid(_plates[id]):
			_plates[id].queue_free()
	_plates.clear()
	_tags_from = Engine.get_process_frames() + 1
	for id in _creatures.keys():
		if is_instance_valid(_creatures[id]):
			_creatures[id].queue_free()
	_creatures.clear()
	_intro_pending = true
	_awaited.clear()
	_layout_wait = null
	_layout_generation += 1
	DeepAudio.play("battle_begin", {"volume": 0.9})
	if _screen_fx != null:
		_screen_fx.desaturate = 0.0
	if _camera != null and not stage.arrived_by_walk:
		_camera.reset()
		_camera.intro(1.2, bool(state.get("warden", false)))

func leave() -> void:
	## The party is somewhere with no fight in it: whatever creatures are still standing in
	## the room go, and nothing of the last fight is kept to be recognised again. Without
	## this the creatures a party fell to stood in every room of the next run until its
	## first fight, because they live in the stage's world rather than under this screen.
	## The next fight's House Money has not been seen yet.
	_house_shown = false
	if _law_fx != null:
		_law_fx.clear()
	if _creatures.is_empty() and _plates.is_empty() and state.is_empty():
		return
	for id in _creatures.keys():
		if is_instance_valid(_creatures[id]):
			_creatures[id].queue_free()
	_creatures.clear()
	_awaited.clear()
	_foe_facts.clear()
	for id in _plates.keys():
		if is_instance_valid(_plates[id]):
			_plates[id].queue_free()
	_plates.clear()
	if _enemy_panel != null:
		_enemy_panel.reset()
	_hide_enemy_roll()
	_close_die_window()
	_hovered_creature = ""
	_layout_wait = null
	_layout_generation += 1
	_battle_signature = ""
	_stage_key = ""
	state = {}

func me() -> Dictionary:
	return DeepBattle.player(state, local_id)

func _party_standing() -> bool:
	## Whether anyone but the reader is still on their feet in this fight.
	return state.get("players", []).any(func(p: Dictionary) -> bool: return str(p.get("id", "")) != local_id and not bool(p.get("downed", false)))

func _sync_fight_pills() -> void:
	## Enrage coming, then enraged: pills of the same make and size as the count of creatures
	## beside them, saying it in words ("Enrage in 2"); a lone hourglass and a number beside
	## the turn's own hourglass read as a second turn count. Drawn again only when what they
	## say changes, the new one popping in.
	if _fight_pills == null:
		return
	var effects: Array = EffectChips.for_battle(state)
	var said: String = ",".join(effects.map(func(e: Dictionary) -> String: return "%s|%s" % [str(e.key), str(e.value)]))
	if said == _fight_said:
		return
	_fight_said = said
	DeepUi.clear(_fight_pills)
	for effect in effects:
		var tone: Color = effect.tone
		## One of the title row's ink pills, its words in the effect's own colour.
		var pill := _info_pill(_fight_pills, str(effect.glyph), str(effect.value), tone)
		Tips.attach(pill, func() -> Control: return Plates.words(str(effect.title), str(effect.text), "", tone), {"tone": tone, "below": true})
		DeepUi.pop_in(pill, 0.0, 0.8)

func _sync_law_pills() -> void:
	## One pill for each law in force, its keystone and its name; hover or hold says it in full.
	## Built again only when the fight's laws change.
	if _law_pills == null:
		return
	var laws: Array = state.get("laws", []) if state.get("laws", []) is Array else []
	var said: String = ",".join(laws.map(func(l: Variant) -> String: return str(l)))
	if said == _laws_said:
		return
	_laws_said = said
	DeepUi.clear(_law_pills)
	_law_pills.visible = not laws.is_empty()
	if _law_fx != null:
		_law_fx.warm(laws)
	for law in laws:
		Keystones.law_pill(_law_pills, str(law))

func law_pill(law: String) -> Control:
	## The pill of a law in force, or null.
	if _law_pills != null:
		for pill in _law_pills.get_children():
			if str(pill.get_meta("law", "")) == law and not pill.is_queued_for_deletion():
				return pill
	return null

func law_spot(id: String) -> Dictionary:
	## Where a law's effect on this unit is drawn, the same for a creature and for a delver: its
	## middle on this screen (`at`), how far it reaches round that (`reach`), where its numbers
	## are said (`num`), its health bar (`bar`), a point in the room for its body (`world`) and one
	## for its Block (`guard`), each Vector3.INF when it has none (a party member is a tab).
	## Empty when it is nowhere on the screen.
	var creature: CrystalCreature = _creature(id)
	if creature != null and is_instance_valid(creature):
		var centre: Vector3 = creature.centre()
		if _camera == null or _camera.is_position_behind(centre):
			return {}
		var at: Vector2 = _to_screen(centre)
		var head: Vector2 = _to_screen(creature.global_position + Vector3(0, creature.anchor.y, 0))
		var reach: float = clampf(absf(at.y - head.y) * 1.15, 58.0, 170.0) * (DeepUi.pt(0.72) if DeepUi.phone else 1.0)
		var bar := Rect2(at - Vector2(reach, reach * 1.2), Vector2(reach * 2.0, 8.0))
		var plate: Variant = _plates.get(id, null)
		if plate != null and is_instance_valid(plate) and (plate as Control).visible:
			## Its tag's health bar, or the tag where that is not up.
			var held: Variant = (plate as Control).get("_bar")
			var source: Control = held if held is Control and (held as Control).is_visible_in_tree() else plate
			var rect: Rect2 = source.get_global_rect()
			bar = Rect2(rect.position - global_position, rect.size)
		return {"at": at, "reach": reach, "num": _to_screen(centre + Vector3(0, 0.6, 0)), "bar": bar, "world": centre,
			"guard": centre + Vector3(0, 0.1, 0.6), "side": "foe"}
	if not _is_player(id):
		return {}
	var anchor: Control = _shown_anchor(_vital_anchor(id))
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
		return {}
	var rect := Rect2(anchor.global_position - global_position, anchor.size)
	var mine: bool = id == local_id and _camera != null
	return {"at": rect.get_center(), "reach": clampf(minf(rect.size.x, rect.size.y) * 0.56, 22.0, 130.0),
		"num": Vector2(rect.get_center().x, rect.position.y), "bar": rect,
		"world": _before_me(3.0, -0.5) if mine else Vector3.INF,
		"guard": _camera.global_position + (-_camera.global_transform.basis.z) * 1.8 if mine else Vector3.INF, "side": "hero"}

func law_word_at(id: String, text: String, size: int) -> Vector2:
	## Where a word about this unit starts: over a creature as `_float_world` puts one, over a
	## delver's bar or tab as `_float_at` does, clear of what was said there a moment ago.
	## Vector2.INF when there is nowhere to say it.
	if _headless or _covered:
		return Vector2.INF
	var creature: CrystalCreature = _creature(id)
	if creature != null and is_instance_valid(creature):
		if _camera == null or _camera.is_position_behind(creature.centre()):
			return Vector2.INF
		return _unstack(_over_tags(_to_screen(creature.centre() + Vector3(0, 0.6, 0)), text, size), size)
	var anchor: Control = _vital_anchor(id) if _is_player(id) else null
	if anchor == null or not is_instance_valid(anchor):
		return Vector2.INF
	anchor = _shown_anchor(anchor)
	var at: Vector2 = anchor.global_position + Vector2(anchor.size.x * 0.5, 0) - global_position
	if _in_float_lane(anchor):
		var font: Font = DeepUi.title_font(size)
		var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 6.0
		at.y = minf(at.y, _float_lane(global_position.x + at.x, half) - global_position.y - font.get_height(size))
	return _unstack(at, size)

func _finale(event: Dictionary) -> void:
	## Finale, the Crown Keystone's law: once a side is done, its biggest hit lands again. The
	## bars hold what they were through the Crown's beat (`LawFx.finale`), then the echo lands
	## as that hit's own kind does (a rail's blow on a creature, a creature's on a delver), harder.
	var hit: Dictionary = event.get("hit", {}) if event.get("hit", null) is Dictionary else {}
	var by: String = str(event.get("unit", ""))
	var target: String = str(event.get("target", ""))
	if hit.is_empty() or _law_fx == null:
		return
	var on_foe: bool = _creature(target) != null
	if on_foe:
		_hold_vitals([hit], by)
	elif _is_player(target):
		var moved: Dictionary = {}
		_vital_move(moved, target, int(hit.get("hp_loss", 0)), int(hit.get("absorbed", 0)))
		_late_moves([hit], moved)
		_hold_moves(moved)
	var tone: Color = LawFx.tone("FINALE")
	_law_fx.finale(event, func() -> void:
		var weight: float = 0.0
		if on_foe:
			var foe: Dictionary = DeepBattle.enemy(state, target)
			weight = clampf(float(int(hit.get("hp_loss", 0)) + int(hit.get("absorbed", 0))) / float(maxi(1, int(foe.get("max_hp", 1)))), 0.0, 1.0)
			_impact(target, hit, tone, by == local_id, by)
		else:
			weight = clampf(float(int(hit.get("hp_loss", 0))) / float(maxi(1, int(DeepBattle.player(state, target).get("max_hp", 60)))), 0.0, 1.0)
			_land_vitals(target, int(hit.get("hp_loss", 0)), int(hit.get("absorbed", 0)))
			_acting_id = by
			_enemy_effect(hit, _creature(by))
			_acting_id = ""
		## Heavier than the hit it echoes: the room takes it too.
		if _headless or _fx == null or _covered:
			return
		var spot: Dictionary = law_spot(target)
		if not spot.is_empty() and (spot.world as Vector3).is_finite():
			var floor_at := Vector3((spot.world as Vector3).x, 0.0, (spot.world as Vector3).z)
			_fx.ring_wave(floor_at, tone, 3.2 + 2.0 * weight, 0.55, 0.4)
			_fx.flash(spot.world, tone, 6.0 + 8.0 * weight, 8.0, 0.35, 1.2)
		DeepAudio.play("hit_crit", {"volume": 0.75, "pitch": 0.9, "gap": 0.05})
		if not ScreenFx.calm:
			_camera.add_trauma(0.3 + 0.3 * weight)
			_camera.punch(-(2.5 + 2.5 * weight), 0.4)
			_screen_fx.kick(0.6 + 0.6 * weight)
			_screen_fx.blink(tone, 0.12)
			ScreenFx.hold(0.05, 0.08))

func _sync_foes_pill() -> void:
	## The creatures still standing as their plates read them: one whose killing blow is still
	## being counted is still up, so the pill never calls a kill before it lands.
	if state.is_empty() or _foes_pill == null:
		return
	var living_foes: int = 0
	for truth in state.get("enemies", []):
		var foe: Dictionary = _shown(truth)
		if int(foe.get("hp", 0)) > 0 and not bool(foe.get("downed", false)):
			living_foes += 1
	var foe_label: Label = _foes_pill.get_child(0).get_node("Word")
	foe_label.text = "%d %s" % [living_foes, "creature" if living_foes == 1 else "creatures"]
	## The last one down: the room is cleared, not "0 creatures".
	if living_foes == 0:
		foe_label.text = "Cleared"
	## (An Elite's own chip beside it says "Elite", and the phone's turn card reads it too: said
	## once, not "Elite · 3 creatures" beside "Elite": UI audit, December 9, 2026, P-h.)
	if bool(state.get("warden", false)):
		foe_label.text = ("Final boss · " if bool(context.get("boss", false)) else "Warden · ") + foe_label.text

## The process frame from which a fight's creature tags and ledger are built, and whether the
## frame after the opening one has been asked to build them (`_tags_wait`).
var _tags_from: int = 0
var _tags_asked: bool = false

func _tags_wait() -> bool:
	## A fight's creature tags and its ledger are built the frame after it opens, not in the one
	## that builds the dock, the room's creatures and the forecast: that one frame was the first
	## fight's freeze (P13, November 21, 2026). A tag stands hidden until it is placed anyway.
	if _headless or Engine.get_process_frames() >= _tags_from or not is_inside_tree():
		return false
	if not _tags_asked:
		_tags_asked = true
		get_tree().process_frame.connect(_late_tags, CONNECT_ONE_SHOT)
	return true

func _late_tags() -> void:
	_tags_asked = false
	if not state.is_empty():
		_sync_plates()
		_sync_enemy_panel()

func _sync() -> void:
	if state.is_empty():
		return
	var unit: Dictionary = me()
	var planning: bool = str(state.get("phase", "")) == "planning"
	## Only while the rail fires: once the fight is over the dock stops saying it is resolving.
	var resolving: bool = str(state.get("phase", "")) == "resolving"
	## A pick outlives its reroll; a die that came back locked drops out of it, and the whole
	## pick is let go once there are no rerolls left to spend on it.
	var movable: Array = DeepDice.rerollable(unit.get("hand", [])) if int(unit.get("rerolls", 0)) > 0 or int(unit.get("flips", 0)) > 0 else []
	selected = selected.filter(func(id: Variant) -> bool: return movable.has(str(id)))
	if _headless:
		_depth_label.text = "Depth %d" % depth
	(_turn_pill.get_child(0).get_node("Word") as Label).text = "Turn %d" % int(state.get("turn", 1))
	_sync_foes_pill()
	_sync_law_pills()
	_sync_fight_pills()
	_sync_pages(planning)
	_sync_tabs()
	if not _tags_wait():
		_sync_plates()
		_sync_enemy_panel()
	## Deadly-face marks on the tags and the ledger (L, view/battle/deadly_marks.gd; tags made late get theirs as they come).
	preload("res://view/battle/deadly_marks.gd").sync(self)
	var locked: bool = bool(unit.get("locked", false))
	var downed: bool = bool(unit.get("downed", false))
	var rerolls: int = int(unit.get("rerolls", 0))
	## All or Nothing: nothing to pick, the button throws the whole bowl.
	var whole_bowl: bool = DeepBattle.all_or_nothing(unit)
	_reroll_button.disabled = not planning or locked or downed or rerolls <= 0 or (selected.is_empty() and not whole_bowl)
	## Study's reroll is shown arriving: the button holds it back until it has been counted on.
	var lag: int = _study_lag if Time.get_ticks_msec() < _study_until else 0
	_reroll_button.text = "Resolving" if resolving else "Reroll"
	_sync_pips(maxi(0, rerolls - lag) if planning else 0, maxi(2, int(unit.get("rerolls_max", 0))))
	## A Roller in the room threw the hand this turn and took the rerolls with it: the button
	## wears the Roller's own mark and name in its color, and says why on a hover.
	var roller: Dictionary = _roller(state) if planning else {}
	var roller_chip: Array = EffectChips.GIMMICKS.get("roll_for_you", ["die", "Roller", ""])
	var tone: Color = DeepUi.BAD if not roller.is_empty() else DeepUi.INFO
	_reroll_button.icon = GemIcons.texture(str(roller_chip[0]) if not roller.is_empty() else "reroll", GemIcons.baked_size(30.0))
	## (Only where they differ: an override set again lays the button and its row out again.)
	DockLook.set_ink(_reroll_button, &"icon_normal_color", tone)
	DockLook.set_ink(_reroll_button, &"icon_disabled_color", Color(tone, 0.8))
	if not roller.is_empty():
		_reroll_button.text = str(roller_chip[1])
		DockLook.set_ink(_reroll_button, &"font_disabled_color", tone.lightened(0.2))
		_reroll_button.tooltip_text = "%s: %s" % [str(roller.get("name", "A creature")), str(roller_chip[2])]
	else:
		if _reroll_button.has_theme_color_override(&"font_disabled_color"):
			_reroll_button.remove_theme_color_override("font_disabled_color")
		## (Only the phone's round key, which has no word, keeps a plate: I-P2 B.)
		_reroll_button.tooltip_text = ("All or Nothing: reroll every die" if whole_bowl else "Reroll the selected dice") if DeepUi.phone else ""
	_reroll_cross(not roller.is_empty())
	var flips: int = int(unit.get("flips", 0))
	## Unlocking is only offered while there is something left to do with the hand.
	var spent: bool = rerolls <= 0 and flips <= 0
	_lock_button.disabled = not planning or downed or (locked and spent)
	## A hand can only be taken back while planning: past that a greyed "Unlock" promised it could.
	## In capitals, as the Poster's one green action reads.
	_lock_button.text = (("Unlock" if planning else "Locked in") if locked else "Lock in").to_upper()
	## Its word says what it does (I-P2 B); a greyed LOCKED IN still says why it cannot be taken back.
	_lock_button.tooltip_text = "Locked in: no rerolls or turns left to spend." if locked and spent else ""
	## A worn stone may name the two buttons its own way while there is something to press (a
	## Blackjack's Hit and Stand): the keys and what they do stay the same.
	var renamed: Dictionary = _local_page.act.button_words() if _local_page.act != null and is_instance_valid(_local_page.act) else {}
	if planning and not locked and not downed and roller.is_empty():
		## A stone's own words for them (Hit, Stand, Pull) do not say what they do: their plates do.
		if renamed.has("reroll"):
			_reroll_button.text = str(renamed.reroll)
			if _reroll_button.tooltip_text.is_empty():
				_reroll_button.tooltip_text = "All or Nothing: reroll every die" if whole_bowl else "Reroll the selected dice"
		if renamed.has("lock"):
			_lock_button.text = str(renamed.lock).to_upper()
			_lock_button.tooltip_text = "Lock in your hand"
		if renamed.has("reroll_icon") and GemIcons.known(str(renamed.reroll_icon)):
			_reroll_button.icon = GemIcons.texture(str(renamed.reroll_icon), GemIcons.baked_size(30.0))
	## The phone's Reroll is a round key: its mark and pips, no word (D2; its plate, a hold, says
	## what it does, a Roller's or a stone's name for it included).
	var three: bool = str(unit.get("passive", {}).get("kind", "")) == "free_flip"
	if DeepUi.phone:
		if not _reroll_button.text in ["", "Reroll", "Resolving"] and not _reroll_button.tooltip_text.begins_with(_reroll_button.text):
			_reroll_button.tooltip_text = "%s: %s" % [_reroll_button.text, _reroll_button.tooltip_text]
		_reroll_button.text = ""
	## While the turn plays out one plate stands where the buttons were, as wide as they stood
	## (review F4).
	var plate_up: bool = resolving and not downed and _local_page.resolve_plate != null
	if _local_page.resolve_plate != null:
		## (Measured while the hand is planned: once resolving, Reroll's longer word would widen it.)
		if not plate_up and _reroll_button.visible:
			var sep: float = float((_reroll_button.get_parent() as BoxContainer).get_theme_constant(&"separation"))
			var across: float = _reroll_button.get_combined_minimum_size().x + sep + _lock_button.get_combined_minimum_size().x
			if three:
				across += _flip_button.get_combined_minimum_size().x + sep
			_local_page.resolve_plate.set_meta("across", across)
		if plate_up and not _local_page.resolve_plate.visible:
			_local_page.resolve_plate.custom_minimum_size.x = float(_local_page.resolve_plate.get_meta("across", REROLL_WIDTH + LOCK_WIDTH))
			_sync_resolve_plate()
		_local_page.resolve_plate.visible = plate_up
	_reroll_button.visible = not plate_up
	_lock_button.visible = not plate_up
	_flip_button.visible = three and not plate_up
	var shift_refusal: String = _shift_refusal()
	_flip_button.disabled = not planning or locked or downed or flips <= 0 or selected.size() != 1 or not shift_refusal.is_empty()
	_flip_button.text = str(maxi(0, flips))
	_flip_button.tooltip_text = (shift_refusal.substr(0, 1).to_upper() + shift_refusal.substr(1) + ".") if not shift_refusal.is_empty() else SHIFT_TIP
	## When there is nothing left to decide, the lock button asks to be pressed.
	var waiting_on_me: bool = planning and not locked and not downed and ((rerolls <= 0 and flips <= 0) or (selected.is_empty() and not whole_bowl))
	if waiting_on_me and _lock_pulse == null:
		_lock_pulse = DeepUi.breathe(_lock_button, 0.7, 1.4)
	elif not waiting_on_me and _lock_pulse != null:
		_lock_pulse.kill()
		_lock_pulse = null
		_lock_button.modulate.a = 1.0
	if downed:
		_hint.text = "You are down. The party fights on." if _party_standing() else "You are down."
	elif resolving:
		## The plate where the buttons were says it, and what a hold does.
		_hint.text = "" if plate_up else "Resolving…  hold to hurry"
	elif not planning:
		## The fight is over: there is nothing left to hurry.
		_hint.text = ""
	elif locked:
		## No waiting line (the owner, December 10, 2026, B-R6 and P-AU): the mates' tabs say who is
		## still choosing by the mark on each (an hourglass, a check once they are in).
		_hint.text = ""
	else:
		## Only what the dock cannot say otherwise: no instructions, no key hints. A word a
		## press asked for (`_note_hint`) holds the line for its moment first.
		if Time.get_ticks_msec() < _hint_note_until:
			_hint.text = _hint_note
		elif flips > 0 and not shift_refusal.is_empty():
			_hint.text = "That die has no face of the other parity to turn to"
		elif rerolls <= 0 and flips > 0:
			_hint.text = DeepUi.touch_words("A turn over left: right-click a die")
		elif rerolls <= 0 and not roller.is_empty():
			_hint.text = "%s rolled for you: no rerolls this turn" % str(roller.get("name", "A creature"))
		elif whole_bowl and rerolls > 0:
			_hint.text = "All or Nothing: Reroll throws every die"
		else:
			_hint.text = ""

# --- the party: a page each, and a tab each -----------------------------------------------------

class Page extends RefCounted:
	## One player's page of the dock: their health and Resonance, their rail, their tray and
	## what their hand would do. Every player in the fight has one, built once and kept up to
	## date whether it is shown or not, so turning to it is only a matter of showing it.
	var id: String = ""
	var mine: bool = false
	var root: Control = null
	## Their face (a Roster.Portrait), in whatever mood the fight has put them in.
	var face: Control = null
	## The field of their own color their face and name stand on, at the dock's left end.
	var block: DelverBlock = null
	var hp_bar: VitalsRing
	var status_row: Control
	## The Resonance meter under their rail (ResonanceMeter), and the rerolls left as pips
	## on the Reroll button (the reader's own page only).
	var meter: ResonanceMeter = null
	var reroll_pips: Control = null
	var status_block: int = -1
	var resonance_box: Control
	var resonance_value: Label
	## What resonance_value shows, as a number: its words may be Infinite.
	var resonance_shown: int = 0
	## The hottest fire this page's count has been called out for since it last stood cold.
	var step_seen: int = 0
	var resonance_token: int = 0
	var battery_tween: Tween
	var rail_box: HBoxContainer
	var socket_cards: Array = []
	var rail_shape: String = ""
	var birthstone_card: VBoxContainer = null
	var birthstone_key: String = ""
	## The worn Birthstone's own pieces over this page (a BirthAct), or null when the stone has
	## none; and the stone they were made for.
	var act: Control = null
	var act_key: String = ""
	var hand_title: Label
	var hint: Label
	## The line over the dice (the hint and Puck's face, each on its tab) and what it floats in.
	var over_row: Control = null
	var over_host: Control = null
	## Puck only: which face the hand wears, under the tray's title.
	var face_chip: Label = null
	var tray_box: HBoxContainer
	var dice_views: Dictionary = {}
	var phantom_box: HBoxContainer
	var phantom_key: String = ""
	var phantom_views: Dictionary = {}
	## The seats of dice sitting out (taken, gripped, broken), as last laid.
	var ghost_key: String = ""
	var rolled_hand: String = ""
	var dice_settle_at: int = 0
	## Another player's page only: what they are doing, where the reader's buttons are.
	var mate_state: HBoxContainer
	var mate_key: String = ""
	## What this rail has really dealt this turn, counted up blow by blow as they land. The dock
	## no longer shows it beside the rail (the box shifted the layout as it came up); the count
	## is kept for whatever reads it.
	var turn_dealt: int = 0
	## The rail's last gem that fired this turn, for the bow drawn when the next one rings
	## with it; -1 after a fizzle or as a rail begins.
	var last_fired: int = -1
	var forecast: Dictionary = {}
	var held_forecast: Dictionary = {}
	## What another player's forecast was worked out from: "turn|hand", or "turn|held".
	var forecast_for: String = ""
	var outcomes: Dictionary = {}
	## What each gem really landed this turn, as its figure: socket -> [text, color] (review C2).
	var fired_figures: Dictionary = {}
	var birth_outcome: Dictionary = {}
	## What a gem's blows have rung so far as they land (a Flawless Barrage), for the count to tick.
	var ring_value: int = 0
	## The Void's marks (view/battle/void_marks.gd): the popout of a socket's riders, which
	## socket and page it is open on, whether the turn opened it (then it closes itself a beat
	## after the last rider fires), the float row of phantom dice over the tray, which gem threw
	## each phantom (by die id), the phantoms just thrown that fly in and where from, how many
	## gems the rail has played this turn, whether it is spent, and the counter that says so.
	var riders_pop: Control = null
	var riders_socket: int = -1
	var riders_auto: bool = false
	var riders_close_token: int = 0
	var phantom_row: Control = null
	var phantom_makers: Dictionary = {}
	var phantom_arriving: Array = []
	var phantom_from: Vector2 = Vector2.ZERO
	var plays: int = 0
	var spent: bool = false
	var plays_label: Label = null
	## The reader's own page only: the one plate that stands where Reroll and Lock in were while
	## the turn plays out (`_build_resolve_plate`).
	var resolve_plate: Control = null

func _all_pages() -> Array:
	return [_local_page] + _pages.values()

func _page_for(id: String) -> Page:
	return _local_page if id == local_id else _pages.get(id, null)

func _shown_owner() -> String:
	return local_id if _shown_id.is_empty() else _shown_id

func _is_shown(id: String) -> bool:
	return id == _shown_owner()

func _is_player(id: String) -> bool:
	return not id.is_empty() and not DeepBattle.player(state, id).is_empty()

func _party() -> bool:
	return state.get("players", []).size() > 1

func _seat_color(id: String) -> Color:
	## A player's color wherever the party is drawn: the map's dots, the vein's picks, their tab.
	var players: Array = state.get("players", [])
	for index in range(players.size()):
		if str(players[index].get("id", "")) == id:
			return ShaftMap.SEATS[int(players[index].get("seat", index)) % ShaftMap.SEATS.size()]
	return DeepUi.INFO

func _on_page(page: Page, work: Callable) -> void:
	## Does something on another player's page: what reads `_page` reads theirs meanwhile.
	var was: Page = _page
	_page = page
	work.call()
	_page = was

func _sync_pages(planning: bool) -> void:
	## Every player's page is kept up to date, shown or not: a tray out of sight still turns its
	## dice over as they are rerolled (silently, and drawing nothing), so the next page turned
	## to is already right. Pages of players who have left go with them.
	var present: Dictionary = {}
	for unit in state.get("players", []):
		var id: String = str(unit.get("id", ""))
		var page: Page = _page_for(id)
		if page == null:
			page = Page.new()
			page.id = id
			_build_page(page)
			_pages[id] = page
		page.id = id
		present[id] = true
		_sync_page(page, unit, planning)
	for id in _pages.keys():
		if not present.has(id):
			var gone: Page = _pages[id]
			if gone.root != null and is_instance_valid(gone.root):
				gone.root.queue_free()
			_drop_act(gone)
			_pages.erase(id)
	if not present.has(_shown_owner()):
		_shown_id = ""
	_apply_shown()

## While one page is being laid (`_sync_page`), what every socket and every die of it asks of
## each creature in the room (who threw the hand, who holds a toll over the dice, whose carat cap
## a gem is over, whether anyone dampens Resonance) is asked of the rules once and kept here
## (December 5, 2026: five dice and three gems asked some forty trait lookups a step between
## them). The fight does not change under a page being laid; outside one, nothing is kept, and
## nothing outlives the frame it was asked in (a page whose laying was cut short by an error
## must not leave its answers behind).
var _laying: bool = false
var _laid: Dictionary = {}
var _laid_frame: int = -1

func _laid_on() -> bool:
	return _laying and _laid_frame == Engine.get_process_frames()

func _sync_page(page: Page, unit: Dictionary, planning: bool) -> void:
	var was: Page = _page
	_page = page
	_laying = true
	_laid = {}
	_laid_frame = Engine.get_process_frames()
	## While the dice are still tumbling nothing on the rail is lit: the forecast is known the
	## instant the roll is, and a gem that came on a beat before its dice landed gave the
	## answer away. The rail is told again the moment they settle.
	var rolled: String = ",".join(unit.get("hand", []).map(func(r: Dictionary) -> String: return "%s:%d:%s" % [str(r.get("die_id", "")), int(r.get("value", 0)), str(r.get("rerolls", 0))]))
	page.face.key = str(unit.get("character", ""))
	## Their plate is lit by the stone they wear, a variant or one a daily lent them.
	page.face.worn = DeepStone.birthstone_for(unit) if not str(unit.get("birthstone_key", "")).is_empty() or unit.has("birthstone_of") else {}
	page.face.tooltip_text = "%s · %s" % [str(unit.get("name", "")), DeepContent.character_title(page.face.key)] if not page.mine else "You, as %s" % DeepContent.character_title(page.face.key)
	## Their block is their Birthstone's color, with the delver's own name on it.
	if page.block != null:
		var standing: Dictionary = _shown(unit)
		var low: bool = int(standing.get("hp", 0)) > 0 and int(standing.get("hp", 0)) * 4 <= int(standing.get("max_hp", 1)) and not bool(standing.get("downed", false))
		page.block.wear(page.face.tint, str(DeepContent.character(page.face.key).get("name", unit.get("name", ""))), low)
	## Whose slab it is, under their face (the owner's hotbar review P2, December 1, 2026: on
	## every slab, the reader's own as well).
	## A player alone on the phone has none (the phone pass P1, December 3, 2026: the dock is
	## theirs, and the pills have the room).
	if page.hp_bar != null:
		var alone: bool = state.get("players", []).size() <= 1
		page.hp_bar.set_name_tag("" if DeepUi.phone and alone else str(unit.get("name", "")))
		_sync_passive(page, unit)
	var act: Control = _act_for(page, unit)
	if rolled != _rolled_hand:
		_rolled_hand = rolled
		if not _headless and is_inside_tree() and planning:
			## Their eyes go down to the dice for as long as they tumble.
			_react(page.id, "rolling", DiceView.SPIN_SECONDS + 0.4)
			if act != null:
				act.thrown()
			## A stone that stops its dice one by one (a Bandit's reels) keeps the hand's secret
			## until the last of them has stopped.
			var spin: float = DiceView.SPIN_SECONDS + (act.spin_extra() if act != null else 0.0)
			_dice_settle_at = Time.get_ticks_msec() + int(spin * 1000.0) + 60
			var settling_hand: String = rolled
			var settling: Page = page
			get_tree().create_timer(spin + 0.09).timeout.connect(func() -> void:
				if is_instance_valid(self) and not state.is_empty() and settling.rolled_hand == settling_hand:
					settling.dice_settle_at = 0
					_sync())
	if not page.mine:
		_mate_forecast(page, unit, planning, rolled)
	_sync_vitals(unit)
	## The meter reads the count the fight holds, never the forecast's: a turn can really open
	## with Resonance (a charged battery, crystal dice), and what the hand would bring it is
	## the waves' and the badges' to say. While a turn resolves the rail's own events count it
	## up, sparks and all.
	if planning:
		if _battery_tween == null or not _battery_tween.is_running():
			_show_resonance(int(unit.get("resonance", 0)))
	elif _headless or str(state.get("phase", "")) != "resolving":
		_show_resonance(int(unit.get("resonance", 0)))
	_sync_rail(unit, planning)
	_sync_tray(unit, planning)
	_sync_streak(page, unit)
	_sync_face(page, unit)
	if act != null:
		## The worn stone's own pieces read the same forecast its card does, and nothing of it
		## while the dice are still in the air.
		var preview: Dictionary = page.birth_outcome if not planning and not page.birth_outcome.is_empty() else page.forecast.get("birthstone", {})
		var landed: bool = Time.get_ticks_msec() >= page.dice_settle_at
		act.sync(unit, tier_outcomes(unit, unit.get("birthstone", {}).get("tiers", []), preview) if landed else [], planning, landed)
	if not page.mine:
		_sync_mate_state(page, unit, planning)
	_show_mood(page.id)
	_page = was
	_laying = false

func _act_for(page: Page, unit: Dictionary) -> Control:
	## The worn Birthstone's own pieces over a page (view/battle/birth_act.gd), made the first
	## time the stone is seen there and again if the page comes to wear another; null for a
	## stone with none.
	var stone: Dictionary = DeepStone.birthstone_for(unit)
	var key: String = str(stone.get("id", ""))
	if page.act_key != key or (page.act != null and not is_instance_valid(page.act)):
		_drop_act(page)
		page.act_key = key
		page.act = BirthAct.make(stone) if not stone.is_empty() and _hud != null else null
		if page.act != null:
			page.act.screen = self
			page.act.page = page
			page.act.stone = stone
			_hud.add_child(page.act)
	return page.act

func _drop_act(page: Page) -> void:
	if page.act != null and is_instance_valid(page.act):
		page.act.queue_free()
	page.act = null
	page.act_key = ""

func _mate_forecast(page: Page, unit: Dictionary, planning: bool, rolled: String) -> void:
	## Another player's "this hand would", read here off the fight as it stands, the same way
	## their own screen reads it for them: again only when their hand changes, and held still
	## through a resolving turn as the reader's own is.
	var turn: String = str(int(state.get("turn", 0)))
	if planning:
		var key: String = "%s|%s|%d" % [turn, rolled, unit.get("rail", []).size()]
		if page.forecast_for != key:
			page.forecast_for = key
			page.forecast = DeepBattle.forecast(state, page.id)
			page.held_forecast = page.forecast
	elif not page.forecast_for.begins_with(turn + "|"):
		page.forecast_for = turn + "|held"
		page.forecast = DeepBattle.forecast(state, page.id)
		page.held_forecast = page.forecast

func _sync_mate_state(page: Page, unit: Dictionary, planning: bool) -> void:
	## Another player's page has no buttons: in their place, whether they are still choosing or
	## locked in, and how many rerolls they have left to spend.
	var who: String = str(unit.get("name", ""))
	page.hand_title.text = "%s's hand" % who
	page.hint.text = "Resolving…" if str(state.get("phase", "")) == "resolving" else ""
	var downed: bool = bool(unit.get("downed", false))
	var locked: bool = bool(unit.get("locked", false))
	var away: bool = not bool(unit.get("connected", true))
	var rerolls: int = int(unit.get("rerolls", 0))
	var key: String = "%s|%s|%s|%s|%d" % [planning, downed, locked, away, rerolls]
	if key == page.mate_key:
		return
	page.mate_key = key
	DeepUi.clear(page.mate_state)
	if downed:
		_mate_block(page.mate_state, "skull", "Down", DeepUi.BAD, 170, "%s is down. The party fights on." % who)
		return
	if planning:
		_mate_block(page.mate_state, "reroll", "%s left" % DeepUi.plural(rerolls, "reroll", "rerolls"), DeepUi.INFO if rerolls > 0 else DeepUi.DIM, 150,
			"%s has %s left this turn." % [who, DeepUi.plural(rerolls, "reroll", "rerolls")])
	if away:
		_mate_block(page.mate_state, "wifi", "Away", DeepUi.MUTED, 170, "%s has lost the connection." % who)
	elif locked or not planning:
		_mate_block(page.mate_state, "check", "Locked in", DeepUi.GOOD, 170, "%s has locked this hand in." % who)
	else:
		_mate_block(page.mate_state, "hourglass", "Choosing", DeepUi.ACCENT, 170, "%s is still choosing what to reroll." % who)

func _mate_block(parent: Node, glyph: String, words: String, tone: Color, width: float, tip: String) -> void:
	## A plate the size of the reader's own button in the same place, saying instead of doing.
	var block := PanelContainer.new()
	## A leaning plate the reader's own buttons' size, in the state's dark tone, edged in it.
	var style := DockLook.lean_box(Color(tone.darkened(0.72), 1.0), DeepUi.pt(5) if DeepUi.phone else 8.0, DeepUi.pt(4) if DeepUi.phone else 10.0, 2.0, DockLook.INK_DEEP, DeepUi.pt(2.5) if DeepUi.phone else 5.0)
	style.line = Color(tone, 0.75)
	block.add_theme_stylebox_override("panel", style)
	block.custom_minimum_size = Vector2(maxf(width, REROLL_WIDTH if glyph == "reroll" else LOCK_WIDTH), BUTTONS_ROW)
	block.mouse_filter = Control.MOUSE_FILTER_PASS
	block.tooltip_text = tip
	parent.add_child(block)
	var row := DeepUi.hbox(block, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	DeepUi.icon(row, glyph, 16, tone).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(row, words, 15, tone.lightened(0.2))
	said.add_theme_font_override("font", DeepUi.bold_font())

func _apply_shown() -> void:
	## Only the page being looked at is shown, and the dock wears whose it is.
	var shown: Page = _page_for(_shown_owner())
	if shown == null:
		shown = _local_page
	if _aurora != null and shown.meter != null and is_instance_valid(shown.meter):
		_aurora.follow(shown.meter)
		_aurora.rule = shown.block.rule if shown.block != null else null
		var slab: DelverBlock = shown.block
		_aurora.slab_edge = func() -> float:
			return slab.rule.get_global_rect().end.x if slab != null and is_instance_valid(slab) else 0.0
	for page in _all_pages():
		if page.root != null and is_instance_valid(page.root):
			page.root.visible = page == shown
		## The row of phantoms and the riders' popout are the shown page's alone.
		if page.phantom_row != null and is_instance_valid(page.phantom_row):
			page.phantom_row.visible = page == shown and not page.phantom_row.entries.is_empty()
		if page != shown:
			_close_riders(page)
	if not _party():
		_dress_dock(DockLook.GOLD, false)
	elif shown == _local_page:
		_dress_dock(DockLook.GOLD, false)
	else:
		_dress_dock(_seat_color(shown.id), true)

func _show_page(id: String) -> void:
	## Puts a player's page in the dock. The turn does this by itself (whoever's rail is
	## firing, then the reader again for the creatures and the next turn); a tab does it in
	## between, for as long as the turn leaves it.
	if id.is_empty():
		id = local_id
	if id == _shown_owner() or (id != local_id and not _pages.has(id)):
		return
	_shown_id = "" if id == local_id else id
	_preview_count(-1)
	_apply_shown()
	if not state.is_empty():
		_sync_tabs()
	_reveal_page(_page_for(id))
	_edge_light(_seat_tone(id), _tab_anchor(id))

func _seat_tone(id: String) -> Color:
	## A player's color in the party's own effects: gold for the reader, their seat for anyone else.
	return DeepUi.ACCENT if id == local_id else _seat_color(id)

func _reveal_page(page: Page) -> void:
	## A page coming up: it fades in over a breath, and its stones and then its dice give a
	## small jolt one after another, left to right, so the eye goes to whose rail is up now.
	if _headless or page == null or page.root == null or not is_instance_valid(page.root) or not is_inside_tree():
		return
	var root: Control = page.root
	root.modulate.a = 0.3
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE)
	var things: Array = []
	for card in page.socket_cards:
		if card is Control and is_instance_valid(card) and not bool((card as Control).get_meta("badge", false)):
			things.append(card)
	if page.birthstone_card != null and is_instance_valid(page.birthstone_card):
		things.append(page.birthstone_card)
	for id in page.dice_views:
		var view: Variant = page.dice_views[id]
		if view is Control and is_instance_valid(view):
			things.append(view)
	var at: float = 0.0
	for thing in things:
		_later_do(at, _jolt.bind(weakref(thing)))
		at += 0.028

func _jolt(held: WeakRef) -> void:
	var control: Control = held.get_ref() as Control
	if control != null and control.is_visible_in_tree():
		DeepUi.spring(control, 0.1, 3.0, 0.35)

func _edge_light(tone: Color, from: Control) -> void:
	## The dock's top edge lights up in the color of whoever's page has just come up, running
	## out both ways from their tab and fading as it goes.
	if _headless or ScreenFx.calm or _dock == null or not is_inside_tree():
		return
	if _edge_texture == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_edge_texture = GradientTexture2D.new()
		_edge_texture.gradient = ramp
		_edge_texture.width = 256
		_edge_texture.height = 1
	var dock: Rect2 = _dock.get_global_rect()
	var centre: float = (from.get_global_rect().get_center().x if from != null else dock.get_center().x) - _hud.global_position.x
	var y: float = dock.position.y - _hud.global_position.y
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var strokes: Array = []
	for thick in [5.0, 26.0]:
		var stroke := TextureRect.new()
		stroke.texture = _edge_texture
		stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stroke.stretch_mode = TextureRect.STRETCH_SCALE
		stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stroke.material = add
		stroke.modulate = Color(tone.lightened(0.35), 0.0)
		_hud.add_child(stroke)
		strokes.append(stroke)
	var line: TextureRect = strokes[0]
	var bloom: TextureRect = strokes[1]
	var reach: float = dock.size.x * 0.95
	var tween := line.create_tween()
	tween.tween_method(func(t: float) -> void:
		var half: float = lerpf(40.0, reach, 1.0 - pow(1.0 - t, 3.0))
		var alpha: float = (1.0 - t) * minf(1.0, t * 6.0)
		line.position = Vector2(centre - half, y - 2.5)
		line.size = Vector2(half * 2.0, 5.0)
		line.modulate.a = alpha * 0.95
		bloom.position = Vector2(centre - half * 0.8, y - 13.0)
		bloom.size = Vector2(half * 1.6, 26.0)
		bloom.modulate.a = alpha * 0.3, 0.0, 1.0, 0.5)
	tween.tween_callback(bloom.queue_free)
	tween.tween_callback(line.queue_free)

func _baton(from: Control, to: Control, tone: Color) -> void:
	## The turn passing from one rail to the next: a mote of light from the tab that has just
	## fired arcs to the one firing now, and that tab jumps as it lands.
	if _headless or to == null or not is_inside_tree():
		return
	var held: WeakRef = weakref(to)
	var land := func() -> void:
		var tab: Control = held.get_ref() as Control
		if tab == null:
			return
		DeepUi.spring(tab, 0.16, 4.0, 0.45)
		if not ScreenFx.calm:
			_burst(self, _center_of(tab), tone, 16, 130.0, 0.5)
	if from == null or from == to or ScreenFx.calm:
		land.call()
		return
	var a: Vector2 = _center_of(from)
	var b: Vector2 = _center_of(to)
	var top: Vector2 = (a + b) * 0.5 + Vector2(0, -36.0 - absf(b.x - a.x) * 0.12)
	var mote := TextureRect.new()
	mote.texture = DeepUi.glow_texture()
	mote.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mote.size = Vector2(34, 34)
	mote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mote.modulate = tone.lightened(0.4)
	mote.z_index = 46
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mote.material = add
	add_child(mote)
	mote.position = a - mote.size * 0.5
	mote.pivot_offset = mote.size * 0.5
	var tween := mote.create_tween()
	tween.tween_method(func(t: float) -> void:
		var eased: float = t * t * (3.0 - 2.0 * t)
		mote.position = a.lerp(top, eased).lerp(top.lerp(b, eased), eased) - mote.size * 0.5
		mote.scale = Vector2.ONE * lerpf(0.7, 1.15, sin(PI * t)), 0.0, 1.0, 0.3)
	tween.tween_callback(land)
	tween.tween_callback(mote.queue_free)

func _tab_flash(id: String, tone: Color) -> void:
	var tab: SeatTab = _tab_of(id)
	if tab != null:
		tab.flash(tone)

func _pick_tab(id: String) -> void:
	if (local_id if id.is_empty() else id) == _shown_owner():
		return
	DeepAudio.play("ui_tab", {"volume": 0.6})
	_show_page(id)

## The statuses a player alone reads off the pills over their slab's bar, not off a chip.
const SLAB_PILLS: Array = ["poison", "burn", "regeneration"]

func _player_effects(unit: Dictionary) -> Array:
	## A player's buffs and troubles over their tab. Block rides the health bars instead.
	## A player's passive is not a chip: it has a tag of its own on their slab (passive_tag.gd),
	## and their tab's plate says it.
	return EffectChips.for_player(unit, state).filter(func(e: Dictionary) -> bool: return str(e.key) != "block")

func _seat_status(unit: Dictionary) -> Array:
	## What a player is doing, as the one mark on their tab: [glyph, tone, words].
	var id: String = str(unit.get("id", ""))
	## Down is said by the whole tab going grey, not by a mark on it.
	if bool(unit.get("downed", false)):
		return ["", DeepUi.DIM, "Down"]
	if not bool(unit.get("connected", true)):
		return ["wifi", DeepUi.DIM, "Lost connection. Their seat plays itself until they are back."]
	match str(state.get("phase", "")):
		"planning":
			if bool(unit.get("locked", false)):
				return ["check", DeepUi.GOOD, "Locked in"]
			if Time.get_ticks_msec() < int(_rerolled_at.get(id, -REROLL_SHOWN_MS)) + REROLL_SHOWN_MS:
				return ["reroll", DeepUi.INFO, "Rerolling"]
			var left: int = int(unit.get("rerolls", 0))
			return ["hourglass", DeepUi.MUTED, "Choosing · %s left" % DeepUi.plural(left, "reroll", "rerolls")]
		"resolving":
			if id == _firing_id:
				return ["bolt", DeepUi.ACCENT_HI, "Firing"]
			if _fired.has(id):
				return ["check", DeepUi.MUTED, "Fired this turn"]
			return ["hourglass", DeepUi.DIM, "Waiting to fire"]
	return ["", DeepUi.MUTED, ""]

func _sync_tabs() -> void:
	## A tab a player, the reader's first and the rest in the order their rails fire, each with
	## that player's buffs over it. A player alone has no one to turn to: their tab is put
	## away and only the buffs stay, along the top of the dock.
	if _tab_bar == null:
		return
	var players: Array = state.get("players", [])
	var party: bool = players.size() > 1
	var resolving: bool = str(state.get("phase", "")) == "resolving"
	var turn: int = int(state.get("turn", 0))
	var present: Dictionary = {}
	var at: int = 1
	for index in range(players.size()):
		var unit: Dictionary = _shown(players[index])
		var id: String = str(unit.get("id", ""))
		var tab: SeatTab = _tab_of(id)
		if tab == null:
			tab = SeatTab.new(false)
			tab.picked.connect(_pick_tab.bind(id))
			tab.inspected.connect(func() -> void:
				var member: Dictionary = DeepBattle.player(state, id)
				if not member.is_empty():
					Inspector.member(member))
			_tab_bar.add_child(tab)
			_tabs[id] = tab
			if not _headless:
				DeepUi.pop_in(tab)
		present[id] = true
		if id != local_id:
			_tab_bar.move_child(tab, at)
			at += 1
		## A reroll spent, or a hand locked in, is seen landing on the tab.
		var rerolls: int = int(unit.get("rerolls", 0))
		var before: String = str(_seen_rerolls.get(id, ""))
		if before.begins_with("%d|" % turn) and int(before.get_slice("|", 1)) > rerolls and str(state.get("phase", "")) == "planning":
			_rerolled_at[id] = Time.get_ticks_msec()
			tab.ping()
			if not _headless and is_inside_tree():
				get_tree().create_timer(float(REROLL_SHOWN_MS) / 1000.0 + 0.05).timeout.connect(func() -> void:
					if is_instance_valid(self) and not state.is_empty():
						_sync_tabs())
		_seen_rerolls[id] = "%d|%d" % [turn, rerolls]
		var locked: bool = bool(unit.get("locked", false))
		if locked and not bool(_seen_locked.get(id, true)):
			tab.ping()
		_seen_locked[id] = locked
		var character: String = DeepContent.character_title(str(unit.get("character", "")))
		tab.party_look = true
		var effects: Array = _player_effects(unit)
		## Alone, what acts on health has one home, the pills over the slab's bar (the owner's
		## hotbar review C3, December 1, 2026): its chips leave the row. A party's plates have no
		## pills, so they keep every chip.
		if not party:
			effects = effects.filter(func(e: Dictionary) -> bool: return not SLAB_PILLS.has(str(e.key)))
		tab.update(unit, character, _seat_color(id), party and _is_shown(id), _seat_status(unit), index + 1 if resolving and party else 0, effects, party)
		tab.portrait.mood = _mood_of(id)
		## Alone, their chips stand over the dock's top line from the screen's left edge (the
		## slab's row); in a party each plate carries its own, and the row is put away.
		var on_page: Page = _page_for(id)
		if on_page != null and on_page.block != null and on_page.block.chips != null:
			on_page.block.chips_shown = not party
			on_page.block.chips.show_effects(effects if not party else [])
		tab.show_resonance(on_page.resonance_shown if on_page != null else int(unit.get("resonance", 0)), party)
	## The reader's tab is nearest the slab, last (lowest) in the stack, the rest above it in the
	## order their rails fire (the phone's as well since T1).
	var order: Array = _tab_bar.get_children()
	order.erase(_my_tab)
	order.reverse()
	for k in range(order.size()):
		_tab_bar.move_child(order[k], k)
	_tab_bar.move_child(_my_tab, _tab_bar.get_child_count() - 1)
	for id in _tabs.keys():
		if not present.has(id):
			if is_instance_valid(_tabs[id]):
				_tabs[id].queue_free()
			_tabs.erase(id)
	## Everyone else is in and the reader is not: their tab calls them back, and says so once.
	var reader: Dictionary = me()
	var calling: bool = party and str(state.get("phase", "")) == "planning" and not reader.is_empty() \
		and not bool(reader.get("locked", false)) and not bool(reader.get("downed", false)) \
		and players.all(func(p: Dictionary) -> bool: return str(p.get("id", "")) == local_id or bool(p.get("locked", false)) or bool(p.get("downed", false)) or not bool(p.get("connected", true)))
	_my_tab.face.calling = calling
	if calling and _called_turn != turn:
		_called_turn = turn
		_float_at(_my_tab.face, "The party is waiting on you", DeepUi.ACCENT_HI, 15)
	_effects = _my_tab.chips if party or DeepUi.phone or _local_page.block == null or _local_page.block.chips == null else _local_page.block.chips
	## On the phone the reader's chips run over their tab alone (its slab has no room), and in a
	## party beside their plate while their page is up.
	if DeepUi.phone:
		_my_tab.visible = true
		_my_tab.chips.visible = not party or _is_shown(local_id)
		## (In a party the plate has set its chips' one row's width.)
		if not party:
			_my_tab.chips.custom_minimum_size.x = maxf(240.0, size.x - 300.0 - left_inset)

func _tab_of(id: String) -> SeatTab:
	if id == local_id:
		return _my_tab
	var tab: Variant = _tabs.get(id, null)
	return tab as SeatTab if tab != null and is_instance_valid(tab) else null

func _tab_anchor(id: String) -> Control:
	## A player's tab, for what is said about them while their page is not the one up; null
	## when there is none on screen (a player alone).
	var tab: SeatTab = _tab_of(id)
	return tab.face if tab != null and tab.face.is_visible_in_tree() else null

func _vital_anchor(id: String) -> Control:
	## Where what happens to a player's health is said: their health bar while their page is
	## up, their tab while it is not.
	var page: Page = _page_for(id)
	if page != null and _is_shown(id) and page.hp_bar != null:
		return page.hp_bar
	return _tab_anchor(id)

func _shown_anchor(control: Control) -> Control:
	## A control on a page that is not up stands for nothing on the screen: what would be said
	## over it is said over its player's tab instead.
	if control == null or not is_instance_valid(control) or control.is_visible_in_tree() or not is_visible_in_tree():
		return control
	var at: Node = control
	while at != null and at != _dock:
		if at.has_meta("page"):
			var page: Page = at.get_meta("page")
			var tab: Control = _tab_anchor(local_id if page.mine else page.id)
			return tab if tab != null else control
		at = at.get_parent()
	return control

class SeatTab extends BoxContainer:
	## One player in a party (the owner's hotbar round 3, December 1, 2026: slim plates stacked
	## up from the dock's top at the left edge, the reader's own always there and the lowest,
	## each with its player's chips beside it). The plate puts their page in the dock: their
	## order while the rail fires, their face, a YOU on the reader's own, their name over a small
	## health bar (block and what Poison and Burn will take on it, as on the slab's), their
	## health, the one mark of what they are doing, and their own Resonance, small. The plate
	## whose page is up wears that delver's color, as the slab under it does. On the phone the
	## tabs stay a row along the dock's top, chips over each (the layout approved there).
	signal picked
	signal inspected
	const BG := Color(0.045, 0.056, 0.082, 0.9)
	const BG_UP := Color(0.06, 0.075, 0.105, 1.0)
	## How far a tab's top leans right of its foot, a share of its height.
	const TAB_LEAN: float = 0.12
	## How wide a tab's face is at the least; wider in a party.
	const WIDTH: float = 150.0
	## (282 since the UI audit, December 9, 2026: at 268 a nineteen-letter name, "Mara the
	## Unyielding", was cut short beside its health, its mark and its Resonance.)
	const PARTY_WIDTH: float = 282.0
	## How far a plate's chips may run beside it on the desk before they fold into a "+N".
	const CHIPS_ROOM: float = 440.0
	## The chips beside a tab, numbered (the owner, November 16, 2026: marks with no numbers were
	## too small to read).
	const CHIP_EDGE: float = 22.0
	const PARTY_CHIP_EDGE: float = 18.0
	## The phone's plate in a party's column: its height (T1 asked about 24 points; a finger's
	## least, 28, stands over that), and how far its chips run beside it.
	const PHONE_PLATE_PT: float = 28.0
	const PHONE_CHIPS_PT: float = 260.0
	## Whether a party's fight look applies (wider, chips a size smaller): the fight sets it for a
	## party; the run dock keeps the plain look.
	var party_look: bool = false
	var mine: bool = false
	## What a click on the tab does, when it is not the usual close look (a trade, at a landing).
	var click_hint: String = ""
	var chips: EffectChips.Row
	var face: TabFace
	## Their face, in the same mood as on their page.
	var portrait: Roster.Portrait
	var _order: Label
	var _name: Label
	var _you: PanelContainer = null
	var _bar: VitalsBar
	## Their health as a number, and their own Resonance (the desk's plates in a fight).
	var _hp: Label = null
	var _res: Control = null
	var _res_value: Label = null
	var _status: TextureRect
	var _status_key: String = ""
	var _style_key: String = ""
	var _was_up: bool = false
	## The reroll mark turns for as long as the player is rerolling.
	var _spin: Tween = null
	func _init(is_mine: bool) -> void:
		mine = is_mine
		## (The phone's plates stand in a column at the left as the desk's do, the chips of the
		## seat shown beside its plate: the phone pass T1, December 3, 2026. They were a row
		## along the dock's top, chips stacked over each.)
		vertical = false
		add_theme_constant_override("separation", int(DeepUi.pt(3)) if DeepUi.phone else 8)
		alignment = BoxContainer.ALIGNMENT_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_END
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips = EffectChips.Row.new(DeepUi.pt(11) if DeepUi.phone else CHIP_EDGE)
		chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(chips)
		face = TabFace.new()
		face.custom_minimum_size = Vector2(0.0 if DeepUi.phone else WIDTH, DeepUi.pt(PHONE_PLATE_PT) if DeepUi.phone else 38.0)
		face.focus_mode = Control.FOCUS_ALL
		face.size_flags_vertical = Control.SIZE_SHRINK_END if not DeepUi.phone else Control.SIZE_SHRINK_CENTER
		face.gui_input.connect(_face_input)
		## A finger held on another player's tab opens the close look at them, as a right-click does.
		if not mine:
			Tips.hold(face, func() -> void: inspected.emit())
		add_child(face)
		## The chips stand beside the tab, after it.
		move_child(face, 0)
		var row := DeepUi.hbox(face, int(DeepUi.pt(4)) if DeepUi.phone else 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_order = DeepUi.label(row, "", 13 if DeepUi.phone else 15, DockLook.MUTED)
		_order.add_theme_font_override("font", DeepUi.bold_font())
		_order.custom_minimum_size.x = DeepUi.pt(8) if DeepUi.phone else 16.0
		_order.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_order.visible = false
		portrait = Roster.Portrait.new("", Vector2(DeepUi.pt(20), DeepUi.pt(20)) if DeepUi.phone else Vector2(28, 28))
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(portrait)
		var words := DeepUi.vbox(row, int(DeepUi.pt(2)) if DeepUi.phone else 4)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var named := DeepUi.hbox(words, int(DeepUi.pt(3)) if DeepUi.phone else 5)
		named.mouse_filter = Control.MOUSE_FILTER_IGNORE
		## The phone's plate is the face and the bar alone (T1): a hold reads whose it is.
		named.visible = not DeepUi.phone
		if mine:
			## YOU: a gold pill before the name.
			_you = PanelContainer.new()
			_you.add_theme_stylebox_override("panel", DockLook.lean_box(DockLook.GOLD_HI, 3.0, DeepUi.pt(3) if DeepUi.phone else 5.0, 0.0))
			_you.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_you.mouse_filter = Control.MOUSE_FILTER_IGNORE
			named.add_child(_you)
			var you := DeepUi.label(_you, "YOU", 11, DockLook.INK)
			you.add_theme_font_override("font", DeepUi.bold_font())
		_name = DeepUi.label(named, "", 12 if DeepUi.phone else 14, DockLook.PAPER)
		_name.add_theme_font_override("font", DeepUi.bold_font())
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.custom_minimum_size.x = 40
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bar = VitalsBar.new(DeepUi.pt(5) if DeepUi.phone else 9.0, true)
		_bar.custom_minimum_size = Vector2(DeepUi.pt(40), DeepUi.pt(5)) if DeepUi.phone else Vector2(64, 9)
		_bar.size_flags_horizontal = Control.SIZE_FILL
		words.add_child(_bar)
		if not DeepUi.phone:
			_hp = DeepUi.label(row, "", 18, DockLook.PAPER)
			_hp.add_theme_font_override("font", DeepUi.bold_font())
			_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hp.visible = false
		_status = DeepUi.icon(row, "hourglass", DeepUi.pt(12) if DeepUi.phone else 18.0, DockLook.MUTED)
		_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not DeepUi.phone:
			## Their own Resonance: the mark and the number, lavender, small.
			var res := DeepUi.hbox(row, 2)
			res.mouse_filter = Control.MOUSE_FILTER_IGNORE
			res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			res.custom_minimum_size.x = 34.0
			res.visible = false
			DeepUi.icon(res, "resonance", 10.0, DockLook.RES_LAV).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_res_value = DeepUi.label(res, "0", 14, DockLook.RES_LAV)
			_res_value.add_theme_font_override("font", DeepUi.bold_font())
			_res = res
	func _face_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				picked.emit()
				face.accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT and not mine:
				inspected.emit()
				face.accept_event()
		elif event.is_action_pressed("ui_accept"):
			picked.emit()
			face.accept_event()
	func update(unit: Dictionary, character: String, seat: Color, up: bool, status: Array, order: int, effects: Array, party: bool) -> void:
		## The chips carry their mark and their number alone and in a party alike (November 16,
		## 2026); a party's are a size smaller. The tab that is up keeps its chips on the slab.
		var roomy: bool = party and party_look
		if DeepUi.phone:
			chips.set_look(DeepUi.pt(10) if roomy else DeepUi.pt(11), false)
		else:
			chips.set_look(PARTY_CHIP_EDGE if roomy else CHIP_EDGE, false)
			face.custom_minimum_size.x = PARTY_WIDTH if roomy else WIDTH
		var across: float = DeepUi.pt(PHONE_CHIPS_PT) if DeepUi.phone else CHIPS_ROOM
		if party or not DeepUi.phone:
			## Beside the plate in one row (a flow with no width of its own stood them in a column
			## and stretched the plate): what will not fit folds into a "+N".
			chips.max_rows = 1
			chips.room = across
		chips.show_effects(effects)
		if party or not DeepUi.phone:
			chips.custom_minimum_size.x = minf(chips.one_row_width(), across)
		## Every plate keeps its player's chips beside it, the one that is up included; on the
		## phone only the seat shown has its chips out (T1: four rows of them stood over the room).
		chips.visible = party and (up or not DeepUi.phone)
		## Alone there is no tab: the slab carries everything.
		face.visible = party
		visible = party
		if not party:
			return
		var who: String = str(unit.get("name", ""))
		_name.text = who
		portrait.key = str(unit.get("character", ""))
		portrait.worn = DeepStone.birthstone_for(unit) if not str(unit.get("birthstone_key", "")).is_empty() or unit.has("birthstone_of") else {}
		var max_hp: int = maxi(1, int(unit.get("max_hp", 1)))
		var statuses: Dictionary = unit.get("statuses", {}) if unit.get("statuses", null) is Dictionary else {}
		_bar.set_state(int(unit.get("hp", 0)), max_hp, int(unit.get("block", 0)), int(statuses.get("poison", 0)), maxi(0, int(statuses.get("burn", 0)) - int(unit.get("block", 0))),
			int(statuses.get("regeneration", 0)))
		if _hp != null:
			_hp.visible = roomy
			_hp.text = VitalsRing.short(int(unit.get("hp", 0)))
		## As the turn starts resolving, the firing order is counted out along the tabs.
		if order > 0 and not _order.visible and not DeepUi.headless():
			var count := _order.create_tween()
			count.tween_interval(0.08 * float(order))
			count.tween_callback(func() -> void: DeepUi.pulse(_order, 1.8, 0.3))
		_order.visible = order > 0
		_order.text = str(order)
		DockLook.set_ink(_order, &"font_color", seat)
		## The tab that is up wears its delver's color (the slab's), with ink words on it. At a
		## quarter health or less its edge turns coral (the owner's hotbar review J1).
		var field: Color = portrait.tint
		var hp_now: int = int(unit.get("hp", 0))
		var low: bool = hp_now > 0 and hp_now * 4 <= max_hp and not bool(unit.get("downed", false))
		var key: String = "%s|%s|%s|%s" % [up, seat.to_html(), field.to_html(), low]
		if key != _style_key:
			var rising: bool = up and not _was_up and not _style_key.is_empty()
			_style_key = key
			face.add_theme_stylebox_override("panel", _style(up, seat, field, low))
			portrait.ring = seat
			face.stripe = DockLook.GOLD_HI if mine else seat
			face.up = up
			var ink: Color = DeepUi.on_field(field) if up else DockLook.PAPER
			_name.add_theme_color_override("font_color", ink)
			if _hp != null:
				_hp.add_theme_color_override("font_color", ink)
			_order.add_theme_color_override("font_color", DockLook.INK if up and ink == DeepUi.INK else seat)
			face.queue_redraw()
			if rising:
				DeepUi.pulse(face, 1.05, 0.28)
		_was_up = up
		var glyph: String = str(status[0])
		var status_key: String = "%s|%s|%s" % [glyph, (status[1] as Color).to_html(), up]
		if status_key != _status_key:
			## (A plate coming up or going back only recolours its mark; it does not pop.)
			var changed: bool = not _status_key.is_empty() and _status_key.get_slice("|", 0) + "|" + _status_key.get_slice("|", 1) != status_key.get_slice("|", 0) + "|" + status_key.get_slice("|", 1)
			_status_key = status_key
			_status.visible = not glyph.is_empty()
			if not glyph.is_empty():
				_status.texture = GemIcons.texture(glyph, GemIcons.baked_size(27.0))
				## Still choosing reads in paper on any plate (the owner's hotbar review P1: the
				## hourglass was black on the reader's red plate).
				_status.modulate = DockLook.PAPER if glyph == "hourglass" else (status[1] if not up else DockLook.INK)
				if changed:
					_status_changed(glyph, status[1])
			_spin_status(glyph == "reroll")
		face.firing = glyph == "bolt"
		var lines: Array = [who if character.is_empty() else "%s · %s" % [who, character]]
		if not str(status[2]).is_empty():
			lines.append(str(status[2]))
		var passive: Dictionary = unit.get("passive", {})
		if not str(passive.get("text", "")).is_empty():
			lines.append("%s: %s" % [str(passive.get("name", character)), str(passive.text)])
		lines.append(DeepUi.touch_words(click_hint if not click_hint.is_empty() else ("Your rail and dice." if mine else "Click to see their rail and dice. Right-click for their bag.")))
		Tips.head_first(face, "\n".join(lines))
		## A player who is down is greyed out, tab, face and all: that is the whole mark.
		var down: bool = bool(unit.get("downed", false))
		face.modulate = Color(0.5, 0.52, 0.58, 0.9) if down else Color.WHITE
		chips.modulate = Color(0.5, 0.52, 0.58, 0.9) if down else Color.WHITE
	func _style(up: bool, seat: Color, field: Color, low: bool = false) -> StyleBox:
		## A leaning slate plate edged inside in the player's seat color (gold for the reader's),
		## its left end square against the screen's edge; the one that is up in its delver's
		## color with an ink shadow.
		var edge: Color = DockLook.DANGER if low else (DockLook.GOLD_HI if mine else seat)
		var lean: float = DeepUi.pt(5) if DeepUi.phone else 9.0
		## A dark delver's color is lifted a little, so the tab that is up still reads as lit.
		var lit: Color = field if field.get_luminance() > 0.12 else field.lightened(0.18)
		var box := DockLook.lean_box(lit if up else DockLook.SLATE, lean, DeepUi.pt(5) if DeepUi.phone else 10.0, DeepUi.pt(2) if DeepUi.phone else 4.0,
			DockLook.INK_DEEP, DeepUi.pt(1.5) if DeepUi.phone else 3.0)
		box.lean_left = DeepUi.phone
		box.line = edge
		box.line_width = (DeepUi.pt(1.5) if DeepUi.phone else 3.0) if up else (DeepUi.pt(1) if DeepUi.phone else 2.0)
		box.content_margin_right = lean + (DeepUi.pt(4) if DeepUi.phone else 8.0)
		return box
	func _status_changed(glyph: String, tone: Color) -> void:
		## A new mark on the tab pops as it lands; locking in, starting to fire and going down
		## each throw a few sparks of their own color, so a glance along the tabs catches them.
		if DeepUi.headless() or not face.is_visible_in_tree():
			return
		DeepUi.pulse(_status, 1.55, 0.36)
		if glyph in ["check", "bolt", "skull"] and tone != DeepUi.MUTED and not ScreenFx.calm:
			DeepUi.burst(face, _status.get_global_rect().get_center() - face.global_position, tone, 12, 110.0, 0.45, 4.0)
	func _spin_status(on: bool) -> void:
		if on == (_spin != null):
			return
		if _spin != null:
			_spin.kill()
			_spin = null
			_status.rotation = 0.0
		if on and not DeepUi.headless():
			_status.pivot_offset = _status.custom_minimum_size * 0.5
			_spin = _status.create_tween().set_loops()
			_spin.tween_property(_status, "rotation", TAU, 0.7).from(0.0)
	func brace(share: float) -> void:
		## What a creature's blow being counted would take off them, pulsing on their health line.
		_bar.preview = int(round(share * float(_bar.most)))
	func show_resonance(count: int, shown: bool = true) -> void:
		## Their own Resonance on the plate (a fight's; the run's plates show none). A climb jumps it.
		if _res == null:
			return
		_res.visible = shown and party_look
		var was: String = _res_value.text
		_res_value.text = DeepUi.number(count)
		var lit: Color = DockLook.RES_LAV if count > 0 else DockLook.DIM
		if ResonanceMeter.step_of(count) > 0:
			lit = ResonanceMeter.step_tone(ResonanceMeter.step_of(count), 0.85, 0.0, 0.3).lerp(DockLook.PAPER, 0.2)
		DockLook.set_ink(_res_value, &"font_color", lit)
		face.resonance = count
		if was.is_valid_int() and count > int(was) and _res.is_visible_in_tree() and not DeepUi.headless():
			DeepUi.pulse(_res, 1.35, 0.25)
	func ping() -> void:
		## A reroll spent or a hand locked in: the player's mark jumps.
		if not DeepUi.headless():
			DeepUi.pulse(portrait, 1.3, 0.35)
	func flash(tone: Color) -> void:
		## Guarded or healed while their page is not up: the tab washes over in that color and
		## its health line swells.
		if DeepUi.headless() or not face.visible:
			return
		face.self_modulate = Color.WHITE.lerp(Color(tone.r * 1.9, tone.g * 1.9, tone.b * 1.9), 0.55)
		face.create_tween().tween_property(face, "self_modulate", Color.WHITE, 0.45)
		DeepUi.pulse(_bar, 1.2, 0.3)
	func hurt() -> void:
		if DeepUi.headless() or not face.visible:
			return
		DeepUi.shake(face, 8.0, 0.35)
		var tween := face.create_tween()
		face.self_modulate = Color(1.6, 0.6, 0.6)
		tween.tween_property(face, "self_modulate", Color.WHITE, 0.4)

class TabFace extends PanelContainer:
	## A tab itself: a lift under the pointer (its face, never its place), the paper focus ring
	## for a key or a pad, and a ring round it that breathes while their rail is firing, or,
	## slower and gold, on the reader's own tab while the rest of the party waits on them. Both
	## are held steady for anyone who asked for fewer flashes.
	var stripe: Color = DockLook.GOLD_HI
	var up: bool = false:
		set(value):
			up = value
			queue_redraw()
	var firing: bool = false:
		set(value):
			if value == firing:
				return
			firing = value
			_clock = 0.0
			_awake()
	var calling: bool = false:
		set(value):
			if value == calling:
				return
			calling = value
			_awake()
	## Their Resonance: past five, a firing plate's foot runs with the rainbow.
	var resonance: int = 0
	var _hovered: bool = false
	var _clock: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		_awake()
	func _awake() -> void:
		set_process(firing or calling)
		queue_redraw()
	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()
	func _outline(grow: float, color: Color, width: float) -> void:
		var lean: float = DeepUi.pt(5) if DeepUi.phone else 9.0
		var r := Rect2(Vector2(-grow, -grow), size + Vector2(grow, grow) * 2.0)
		var left: float = lean if DeepUi.phone else 0.0
		var points := PackedVector2Array([Vector2(r.position.x + left, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - lean, r.end.y), Vector2(r.position.x, r.end.y), Vector2(r.position.x + left, r.position.y)])
		draw_polyline(points, color, width, true)
	func _draw() -> void:
		if _hovered and not up:
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(10, 4)), Color(1, 1, 1, 0.07))
		if has_focus():
			_outline(4.0, DockLook.PAPER, 2.5)
		if firing or calling:
			var glow: float
			var tone: Color = stripe
			if firing:
				glow = 0.85 if ScreenFx.calm else 0.55 + 0.4 * sin(_clock * 5.0)
			else:
				tone = DockLook.GOLD_HI
				glow = 0.7 if ScreenFx.calm else 0.3 + 0.55 * (0.5 + 0.5 * sin(_clock * 2.6))
			## The firing tab's ring in its seat color, ink between (QJ1: inset seat, ink, seat).
			_outline(3.0, Color(DockLook.INK, glow), 3.0)
			_outline(6.0, Color(tone, glow), 3.0)
			if firing and resonance > ResonanceMeter.FULL_COLOR:
				## Their rail is ringing: the wheel runs along the plate's foot (the bar's own
				## light is only ever the dock's that is up).
				var points := PackedVector2Array()
				var colors := PackedColorArray()
				for k in range(13):
					var share: float = float(k) / 12.0
					points.append(Vector2(lerpf(2.0, size.x - 12.0, share), size.y + 1.0))
					colors.append(Color.from_hsv(fposmod(share * 0.8 - _clock * 0.6, 1.0), 0.62, 1.0))
				draw_polyline_colors(points, colors, 3.0, true)

class DelverBlock extends Control:
	## The delver's slab at the left end of a dock (the owner's hotbar round 3, December 1, 2026):
	## one ground of their own color (the tint of the Birthstone they wear) with its halftone
	## dots, exactly the dock's height: from the dock's top line to the foot of the screen, its
	## right edge leaning, a paper rule beside it. No name. On it: their face in a cut-corner
	## window, the health numbers beside it, the pills of block, Poison and Burn, and the health
	## bar along its foot, leaning as the slab's edge does (`ring`, a VitalsRing).
	## Their buffs and troubles (`chips`) stand over the room on the dock's top line, from the
	## screen's left edge when they are alone (in a party each player's stand beside their plate,
	## and this row is put away): no chips, no row, and nothing left empty. Resonance is not on
	## the slab: its number stands between the rail and the dice and its light behind both.
	## It takes its width in the dock's row and lays everything out by hand from where the row
	## put it, so the dock is no taller for it; the party's plates stack up from the dock's top
	## (`slab_top`).
	## From the screen's left edge to the slab's top right corner, and how far its right edge
	## leans in by its foot; its inner margins.
	const SLAB_W: float = 280.0
	const SLAB_LEAN: float = 30.0
	## How far a slab's ground darkens at a quarter health or less.
	const LOW_DARK: float = 0.62
	## How far right of the slab's own corner the paper rule stands (the ground runs out to it).
	const RULE_OUT: float = 9.0
	const PAD: float = 16.0
	const HEAD: float = 13.0
	const FOOT: float = 15.0
	## The room it takes in the dock's row on the desk: the slab and its rule past the dock's own
	## left margin.
	const ROW_W: float = 260.0
	## How far over the dock's top the chips' row stands (one row of them and its gap): what a
	## panel down the left side of the screen keeps clear.
	const CHIPS_RISE: float = 36.0
	## Where the chips' row starts, from the screen's left edge, and its gap over the dock.
	const CHIPS_LEFT: float = 12.0
	const CHIPS_GAP: float = 5.0
	var ring: VitalsRing
	var field: DeepUi.Field
	## The paper rule beside the slab's leaning edge.
	var rule: Control
	## Their buffs and troubles (null where the dock shows none).
	var chips: EffectChips.Row = null
	## Whether the chips' row shows: not in a party, where each plate carries its player's own.
	var chips_shown: bool = true:
		set(value):
			chips_shown = value
			if chips != null:
				chips.visible = value
	## No name any more (the owner); kept for the callers that ask.
	var title: Label = null
	var dock: Control
	## Where the slab's top stands, in the dock's parent's measures (the plates stack up from it).
	var slab_top: float = 0.0

	func _init(vitals: VitalsRing, the_dock: Control, with_chips: bool = true) -> void:
		name = "Delver"
		ring = vitals
		dock = the_dock
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DeepUi.phone:
			## The vitals, and the ground and its rule past them (the phone pass D1: the row's one
			## gutter is counted from the rule, which once leaned out into it).
			fit_ring()
			size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			custom_minimum_size = Vector2(ROW_W, 0)
		field = DeepUi.field(self, DeepUi.ACCENT, DeepUi.pt(10) if DeepUi.phone else SLAB_LEAN)
		field.lean_left = false
		rule = Control.new()
		rule.name = "Rule"
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.draw.connect(func() -> void:
			var h: float = rule.size.y
			var lean: float = field.lean
			var thick: float = DeepUi.pt(3) if DeepUi.phone else 7.0
			rule.draw_colored_polygon(PackedVector2Array([Vector2(lean, 0), Vector2(lean + thick, 0), Vector2(thick, h), Vector2(0, h)]), DockLook.PAPER))
		add_child(rule)
		add_child(ring)
		ring.minimum_size_changed.connect(func() -> void:
			fit_ring()
			place())
		if with_chips and not DeepUi.phone:
			## On the phone the chips run over the dock in the reader's tab (`SeatTab.chips`).
			chips = EffectChips.Row.new(18.0)
			chips.name = "Chips"
			chips.max_rows = 2
			add_child(chips)
			chips.resized.connect(place)
			chips.minimum_size_changed.connect(place)
		item_rect_changed.connect(place)
		if dock != null:
			dock.item_rect_changed.connect(place)

	func fit_ring() -> void:
		## The phone's slab is as wide as the vitals and the ground and rule past them: wider with
		## the passive's name under the health (`VitalsRing.set_passive`).
		if DeepUi.phone:
			var want: Vector2 = ring.custom_minimum_size + Vector2(DeepUi.pt(1.5) + DeepUi.pt(10) + DeepUi.pt(3), 0)
			if not custom_minimum_size.is_equal_approx(want):
				custom_minimum_size = want

	func _ready() -> void:
		## The row is laid into the dock after this block is laid into the row.
		var row: Control = get_parent() as Control
		if row != null and not row.item_rect_changed.is_connected(place):
			row.item_rect_changed.connect(place)
		place()

	func wear(tone: Color, _who: String = "", low: bool = false) -> void:
		## Whose slab it is: their color on the ground, the window's shadow in its shade. At a
		## quarter health or less (the owner's hotbar review J1, December 1, 2026) the ground
		## drops to a dark shade of its own color, so the coral bar, frame and number stand out.
		var ground: Color = tone.darkened(LOW_DARK) if low else tone
		if field.tone != ground:
			field.tone = ground
			ring.field_shadow = DockLook.tones(tone)[3].darkened(0.4 if low else 0.0)
			ring.on_ground(ground)

	func jolt(share: float) -> void:
		## A blow landing on the slab (review J2): a white slash sweeps across its ground, and the
		## slab knocks a few pixels down and back and settles. Scaled by the share of health lost:
		## a scratch is a flicker, a quarter of the bar shakes it.
		if DeepUi.headless() or not is_inside_tree() or ScreenFx.calm:
			return
		var weight: float = clampf(share * 4.0, 0.15, 1.0)
		var w: float = field.size.x
		var h: float = field.size.y
		var lean: float = field.lean
		for stripe in [[26.0, 0.7], [72.0, 0.22]]:
			var band := Polygon2D.new()
			var half: float = float(stripe[0]) * 0.5 * (DeepUi.PT * 0.5 if DeepUi.phone else 1.0)
			band.polygon = PackedVector2Array([Vector2(lean - half, 0), Vector2(lean + half, 0), Vector2(half, h), Vector2(-half, h)])
			band.color = Color(1, 1, 1, float(stripe[1]) * (0.45 + 0.55 * weight))
			band.position.x = -lean * 2.0
			field.add_child(band)
			var sweep := band.create_tween()
			sweep.tween_property(band, "position:x", w + lean, 0.22 + 0.06 * weight).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			sweep.parallel().tween_property(band, "modulate:a", 0.0, 0.3).set_delay(0.06)
			sweep.tween_callback(band.queue_free)
		field.self_modulate = Color(1.25 + 0.35 * weight, 1.25 + 0.35 * weight, 1.25 + 0.35 * weight)
		field.create_tween().tween_property(field, "self_modulate", Color.WHITE, 0.3)
		var knock: Vector2 = Vector2(-1.0, 1.0) * (DeepUi.pt(1.5) if DeepUi.phone else 3.0) * (0.6 + 2.2 * weight)
		for part in [field, rule, ring]:
			var at: Vector2 = (part as Control).position
			(part as Control).position = at + knock
			(part as Control).create_tween().tween_property(part, "position", at, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	func place() -> void:
		## The slab from the screen's left edge and the dock's top line to the foot of the
		## screen; the face, the numbers and the bar on it; the chips over the dock's top line.
		## Worked out from where the dock's row put this block, in the dock's own measures, so a
		## page being sprung or faded does not move it.
		var row: Control = get_parent() as Control
		if row == null or dock == null or not is_instance_valid(dock) or not dock.get_parent() is Control:
			return
		var corner: Vector2 = position + row.position
		var left: float = corner.x + dock.position.x
		var tall: float = (dock.get_parent() as Control).size.y - dock.position.y
		slab_top = dock.position.y
		if DeepUi.phone:
			## The phone's dock is a short bar: the face, the numbers and the bar under them
			## stand where the row put them, on a ground that runs from the screen's edge to
			## the rule. The bar runs the slab's whole width, its right end along the rule (the
			## phone pass D4, December 3, 2026: it stopped short of it).
			ring.position = Vector2(0, maxf(0.0, (size.y - ring.custom_minimum_size.y) * 0.5)).round()
			ring.size = Vector2(ring.custom_minimum_size.x, ring.custom_minimum_size.y)
			var lean: float = field.lean
			## Where the rule's left edge stands at the bar's top, its own top being the dock's.
			var bar_top: float = ring.position.y + ring.size.y - ring.bar.size.y + corner.y
			var at_bar: float = lean * (1.0 - clampf(bar_top / maxf(1.0, tall), 0.0, 1.0))
			rule.position = Vector2(ring.size.x + DeepUi.pt(1.5) - at_bar, -corner.y)
			rule.size = Vector2(lean + DeepUi.pt(3), tall)
			rule.queue_redraw()
			## (The ground runs right up to the rule: no gap of the dock's ink between them.)
			field.position = Vector2(-left, -corner.y)
			field.size = Vector2(left + rule.position.x + lean + 1.0, tall)
			ring.set_slant(lean / maxf(1.0, tall))
			return
		var top: float = -corner.y
		## The ground runs right up to the paper rule beside it (the owner, December 1, 2026: a
		## strip of the dock's ink showed between the two).
		field.position = Vector2(-left, top)
		field.size = Vector2(SLAB_W + RULE_OUT + 1.0, tall)
		rule.position = Vector2(-left + SLAB_W - SLAB_LEAN + RULE_OUT, top)
		rule.size = Vector2(SLAB_LEAN, tall)
		rule.queue_redraw()
		ring.set_slant(SLAB_LEAN / maxf(1.0, tall))
		var inner_w: float = SLAB_W - SLAB_LEAN - PAD - 6.0
		ring.position = Vector2(PAD - left, top + HEAD)
		ring.size = Vector2(inner_w, maxf(ring.custom_minimum_size.y, tall - HEAD - FOOT))
		_place_chips(left, top)

	func rise() -> float:
		## How far over the dock's top the chips stand right now: nothing when there are none.
		if chips == null or not chips.visible or DeepUi.phone:
			return 0.0
		for chip in chips.get_children():
			if chip is Control and (chip as Control).visible:
				return chips.get_combined_minimum_size().y + CHIPS_GAP
		return 0.0

	func chips_rect() -> Rect2:
		## Where the chips showing stand on the screen (nothing, with none): what stands over the
		## dock's left end keeps clear of this.
		var out := Rect2()
		if chips == null or not chips.is_visible_in_tree():
			return out
		for chip in chips.get_children():
			if chip is Control and (chip as Control).visible:
				out = (chip as Control).get_global_rect() if out.size == Vector2.ZERO else out.merge((chip as Control).get_global_rect())
		return out

	func _place_chips(left: float, top: float) -> void:
		if chips != null:
			## The row's foot stands on the dock's top line; a second row stands over the first.
			var across: float = maxf(240.0, dock.size.x * 0.58)
			if not is_equal_approx(chips.room, across):
				chips.room = across
			chips.size = Vector2(across, chips.get_combined_minimum_size().y)
			chips.position = Vector2(CHIPS_LEFT - left, top - chips.size.y - CHIPS_GAP)

func _sync_vitals(unit: Dictionary) -> void:
	## The health bar and the block beside it, as they should read: a guard or a heal still
	## being counted out has not arrived yet.
	var shown: Dictionary = _shown(unit)
	var ratio: float = float(shown.hp) / float(maxi(1, int(shown.max_hp)))
	var hurts: Vector2i = _dues(unit, shown)
	var statuses: Dictionary = unit.get("statuses", {}) if unit.get("statuses", null) is Dictionary else {}
	_hp_bar.set_vitals(int(shown.hp), int(shown.max_hp), int(shown.block), hurts.x, hurts.y, int(statuses.get("regeneration", 0)), int(statuses.get("burn", 0)))
	if _screen_fx != null and str(unit.get("id", "")) == local_id:
		_screen_fx.danger = clampf((0.3 - ratio) / 0.3, 0.0, 1.0) if not bool(shown.get("downed", false)) else 0.0
	## Block gained jumps the badge and flares along the arc (the ring does both).
	_status_block = int(shown.block)

func _dues(unit: Dictionary, shown: Dictionary) -> Vector2i:
	## What the turn's end takes off a player's health, hatched at the end of their bar: [the
	## next Poison tick, the next Burn tick]. Burn is soaked by block first, so only what gets
	## past the block they hold now is hatched.
	var statuses: Dictionary = unit.get("statuses", {})
	var pct: int = int(state.get("creature_damage_pct", 100))
	var stacks: int = int(statuses.get("poison", 0))
	var poisoned: int = DeepBattle.weighed_stacks(unit, "poison", stacks, pct) if stacks > 0 else 0
	if bool(unit.get("poison_safe", false)):
		poisoned = 0
	var burning: int = int(statuses.get("burn", 0))
	var burned: int = maxi(0, DeepBattle.weighed_stacks(unit, "burn", burning, pct) - int(shown.get("block", 0))) if burning > 0 else 0
	return Vector2i(poisoned, burned)

func _shown(unit: Dictionary) -> Dictionary:
	## A unit as its bars should read: the truth, unless a count is still on its way to it.
	var id: String = str(unit.get("id", ""))
	## The Gambler's pot reads what the coins have carried onto the table so far.
	if _pot_held.has(id) or _house_due(unit, state):
		unit = unit.duplicate()
		unit.pot = int(_pot_held.get(id, 0))
	if not _held.has(id):
		return unit
	var held: Dictionary = _held[id]
	if Time.get_ticks_msec() > int(held.until) or str(state.get("phase", "")) == "planning":
		_held.erase(id)
		return unit
	var copy: Dictionary = unit.duplicate()
	copy.hp = clampi(int(held.hp), 0, maxi(int(unit.get("max_hp", held.hp)), int(unit.hp)))
	copy.block = maxi(0, int(held.block))
	return copy

func foes_seen_down() -> bool:
	## Whether every creature reads as down on the screen: no blow still being counted or
	## flown is holding one's health up. The clock only hurries a won turn's leftovers from
	## here (app.gd, WON_BEAT), so the speed-up never tells the turn's end before it is seen.
	for foe in state.get("enemies", []):
		if foe is Dictionary and _held.has(str(foe.get("id", ""))) and int(_shown(foe).get("hp", 0)) > 0:
			return false
	return true

func _hold_vitals(effects: Array, by: String = "") -> void:
	## Before a count: what these effects took off a creature, or gave the player, goes back
	## on the bars until the blow, the guard or the heal is seen to land. A unit an earlier
	## count is still holding already reads as it was before both, and only waits longer.
	## `by` is whose rail it was: a Riposte's guard from these blows is held too, and comes in
	## all at once as its swell is flown to the bar.
	var moved: Dictionary = {}
	_vital_moves(effects, moved)
	var parried: int = _parried(effects) if not by.is_empty() else 0
	if parried > 0:
		_vital_move(moved, by, 0, -parried)
	_late_moves(effects, moved)
	_hold_moves(moved)

func _hold_parry(effects: Array, by: String) -> void:
	## Only a Riposte's guard, for blows that are not counted first, and whatever of theirs lands
	## later still (a blow thrown back at its thrower, a round of Poison).
	var moved: Dictionary = {}
	var parried: int = _parried(effects)
	if parried > 0:
		_vital_move(moved, by, 0, -parried)
	_late_moves(effects, moved)
	_hold_moves(moved)

func _hold_late(ticks: Array) -> void:
	## A round of ticks (the turn's Poison and Burn, Regeneration): each unit's bar reads as it
	## was until its own tick is played, TICK_GAP after the one before.
	var moved: Dictionary = {}
	_tick_moves(ticks, moved)
	_hold_moves(moved)

func _late_moves(effects: Array, into: Dictionary) -> void:
	## What lands on a player after the blow that caused it: a creature's Spikes, a refraction
	## or a mirror sending the gem's blow back. The rules took it off with the gem; the bar
	## waits for the streak that brings it (`_impact`). And a gem's round of Poison, tick by tick.
	for effect in effects:
		if not effect is Dictionary:
			continue
		match str(effect.get("kind", "")):
			"damage":
				for hit in [effect] + effect.get("splash", []):
					if not hit is Dictionary:
						continue
					var backs: Array = hit.get("reflections", []).duplicate()
					for key in ["spikes", "mirrored"]:
						if hit.get(key, null) is Dictionary:
							backs.append(hit[key])
					for back in backs:
						if back is Dictionary and _is_player(str(back.get("target", ""))):
							_vital_move(into, str(back.target), int(back.get("hp_loss", 0)), int(back.get("absorbed", 0)))
							_late_hits.append(back)
			"appraise", "invert_previous", "arpeggio", "prize", "quilt":
				_late_moves(effect.get("hits", []), into)
			"tick_poison", "poison_tick":
				_tick_moves(effect.get("ticks", []), into)
		_late_moves(effect.get("poison_spread", []), into)

func _tick_moves(ticks: Array, into: Dictionary) -> void:
	for tick in ticks:
		if not tick is Dictionary or bool(tick.get("risen", false)) or tick.has("lifeline"):
			## A tick that brought its unit back up moves the bar by more than it says: let it show.
			continue
		var id: String = str(tick.get("unit", ""))
		if not _is_player(id) and _creature(id) == null:
			continue
		match str(tick.get("kind", "")):
			"poison", "burn", "seep":
				_vital_move(into, id, int(tick.get("amount", 0)), int(tick.get("soaked", 0)))
			"regeneration":
				_vital_move(into, id, -int(tick.get("amount", 0)), 0)
			_:
				continue
		_late_hits.append(tick)

func _land_late(hit: Dictionary, hp: int, block: int, id: String = "") -> void:
	## One of `_late_hits` has landed: its bar moves now. Anything not held is left alone.
	for index in range(_late_hits.size()):
		if is_same(_late_hits[index], hit):
			_late_hits.remove_at(index)
			_land_vitals(id if not id.is_empty() else str(hit.get("target", hit.get("unit", ""))), hp, block)
			return

func _hold_moves(moved: Dictionary) -> void:
	var held_foe: bool = false
	for id in moved:
		var unit: Dictionary = DeepBattle.player(state, str(id)) if _is_player(str(id)) else DeepBattle.enemy(state, str(id))
		if unit.is_empty():
			continue
		var change: Array = moved[id]
		if _held.has(id):
			_held[id].landings = int(_held[id].landings) + int(change[2])
			_held[id].until = Time.get_ticks_msec() + HELD_MS
			continue
		_held[id] = {"hp": int(unit.hp) + int(change[0]), "block": int(unit.get("block", 0)) + int(change[1]),
			"landings": int(change[2]), "until": Time.get_ticks_msec() + HELD_MS}
		## A creature's tag and the ledger open on it read the held figure from now, together (X14).
		if not _is_player(str(id)) and not state.is_empty():
			_sync_plates(str(id))
			held_foe = true
	if held_foe:
		_sync_enemy_panel()

func _vital_moves(effects: Array, into: Dictionary) -> void:
	## What each landing will move: [health back, block back, landings], by who it lands on.
	for effect in effects:
		if not effect is Dictionary:
			continue
		match str(effect.get("kind", "")):
			"damage":
				for hit in [effect] + effect.get("splash", []):
					var who: String = str(hit.get("target", effect.get("target", ""))) if hit is Dictionary else ""
					if _creature(who) != null:
						_vital_move(into, who, int(hit.get("hp_loss", 0)), int(hit.get("absorbed", 0)))
						## A boss's brood it routed keeps its health up until it runs.
						for entry in hit.get("routed", []):
							if _creature(str(entry.get("unit", ""))) != null:
								_vital_move(into, str(entry.unit), int(entry.get("hp", 0)), 0)
			"appraise", "invert_previous", "arpeggio", "prize", "quilt":
				_vital_moves(effect.get("hits", []), into)
			"tick_poison":
				for tick in effect.get("ticks", []):
					for entry in tick.get("routed", []) if tick is Dictionary else []:
						if _creature(str(entry.get("unit", ""))) != null:
							_vital_move(into, str(entry.unit), int(entry.get("hp", 0)), 0)
			"block":
				if _is_player(str(effect.get("target", ""))):
					_vital_move(into, str(effect.target), 0, -int(effect.get("amount", 0)))
			"heal", "revive":
				if _is_player(str(effect.get("target", ""))):
					_vital_move(into, str(effect.target), -int(effect.get("healed", effect.get("amount", 0))), 0)
		_vital_moves(effect.get("poison_spread", []), into)

static func _parried(effects: Array) -> int:
	## The guard a Riposte raised off these blows, every hit of them.
	var total: int = 0
	for effect in effects:
		if effect is Dictionary and str(effect.get("kind", "")) == "damage":
			for hit in [effect] + effect.get("splash", []):
				if hit is Dictionary:
					total += maxi(0, int(hit.get("riposte", 0)))
	return total

static func _vital_move(into: Dictionary, id: String, hp: int, block: int) -> void:
	var change: Array = into.get(id, [0, 0, 0])
	into[id] = [int(change[0]) + hp, int(change[1]) + block, int(change[2]) + 1]

func _land_vitals(id: String, hp: int, block: int) -> void:
	## A blow, a guard or a heal has landed: the bar it was held on moves by that much, and
	## lets go of it once the last one it was waiting for is in.
	if not _held.has(id):
		return
	var held: Dictionary = _held[id]
	held.hp = int(held.hp) - hp
	held.block = int(held.block) - block
	held.landings = int(held.landings) - 1
	if int(held.landings) <= 0:
		_held.erase(id)
	if _is_player(id):
		## That player's bars: on their page, and on their tab; and their face, which the
		## blow may have taken down a step.
		var unit: Dictionary = DeepBattle.player(state, id)
		var page: Page = _page_for(id)
		if page != null:
			_on_page(page, _sync_vitals.bind(unit))
		_sync_tabs()
		_show_mood(id)
	else:
		## Only the plate it landed on: the others have not moved. The count of creatures
		## still standing loses one as a killing blow lands. The ledger reads the same held
		## health as the tag, moved in the same breath (X14, November 13, 2026).
		_sync_plates(id)
		_sync_foes_pill()
		_sync_enemy_panel()

func _mood_of(id: String) -> String:
	## The face a player wears right now: down once the blow that downed them has landed, the
	## fight's end when it is won, a passing face while one lasts, and otherwise what their
	## health says, as the bars read it.
	var unit: Dictionary = DeepBattle.player(state, id)
	if unit.is_empty():
		return "idle"
	var shown: Dictionary = _shown(unit)
	var hp: int = int(shown.get("hp", 0))
	if bool(unit.get("downed", false)) and hp <= 0:
		return "downed"
	if _won:
		return "victory"
	var passing: Array = _passing.get(id, [])
	if not passing.is_empty() and Time.get_ticks_msec() < int(passing[1]):
		return str(passing[0])
	## On Fire: the face of a man on a run of luck, for as long as it lasts.
	if int(unit.get("streak", 0)) >= 3:
		return "victory"
	return Roster.resting_mood({"hp": maxi(1, hp), "max_hp": int(shown.get("max_hp", 1))})

func _show_mood(id: String) -> void:
	## A player's face, the same on their page and on their tab.
	var mood: String = _mood_of(id)
	var page: Page = _page_for(id)
	if page != null and page.face != null:
		page.face.mood = mood
	var tab: SeatTab = _tab_of(id)
	if tab != null:
		tab.portrait.mood = mood

func _react(id: String, mood: String, seconds: float) -> void:
	## A passing face: a flinch, eyes on the dice, a Birthstone going off. It holds for its
	## moment and then gives way to whatever their health says by then.
	if not _is_player(id):
		return
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	_passing[id] = [mood, until]
	_show_mood(id)
	if _headless or not is_inside_tree():
		return
	## On their page the plate moves with the face: it rocks with a flinch, and jumps as their
	## Birthstone goes off.
	var page: Page = _page_for(id)
	if page != null and page.face != null and page.face.is_visible_in_tree() and _mood_of(id) == mood:
		page.face.pivot_offset = page.face.size * 0.5
		if mood == "wince":
			DeepUi.shake(page.face, 7.0, 0.32)
		elif mood == "birthstone":
			DeepUi.spring(page.face, 0.08, 3.0, 0.5)
	get_tree().create_timer(seconds + 0.03).timeout.connect(func() -> void:
		if is_instance_valid(self) and not state.is_empty() and int(_passing.get(id, [mood, 0])[1]) == until:
			_passing.erase(id)
			_show_mood(id))

func _roller(state: Dictionary) -> Dictionary:
	## The creature that threw this turn's hand for the party, if one did: a Roller in the
	## room on an odd turn (see the turn's opening in DeepBattle).
	if int(state.get("turn", 0)) % 2 != 1:
		return {}
	## Of the fight on screen, it is the first living creature with the trait (`_with_trait`
	## keeps the answer while a page is laid: every die of the tray asks).
	if is_same(state, self.state):
		return _with_trait("roll_for_you")
	for foe in DeepBattle.living(state.get("enemies", [])):
		if DeepCreatures.has_trait(foe, "roll_for_you"):
			return foe
	return {}

func _status_glyph(status: String) -> String:
	match status:
		"poison": return "drop"
		"stun": return "stun"
		"curse": return "eye"
		"resolve": return "shield"
	return "spark"

func _status_color(status: String) -> Color:
	match status:
		"poison": return DeepUi.POISON
		"stun": return Color("ffe27a")
		"curse": return Color("c58bff")
	return DeepUi.INFO

func _resonance_color(value: int) -> Color:
	if value <= 0:
		return DeepUi.DIM
	return DeepUi.ACCENT.lerp(Color("ff6a3a"), clampf(float(value - 1) / 6.0, 0.0, 1.0))

func _show_resonance(value: int, page: Page = null) -> void:
	## A page's Resonance count: the one being drawn on, unless one is named.
	var on: Page = page if page != null else _page
	on.resonance_token += 1
	on.resonance_shown = value
	var plate_tab: SeatTab = _tab_of(local_id if on.mine else on.id)
	if plate_tab != null:
		plate_tab.show_resonance(value, _party())
	if on.meter != null and is_instance_valid(on.meter):
		on.meter.set_value(value)
	else:
		on.resonance_value.text = DeepUi.number(value)

func _open_resonance(page: Page, value: int) -> void:
	## A turn or a fight opens: the count stands at `value` with nothing played, sparks still in
	## the air go nowhere, and the plate's colors and fire start from it rather than easing
	## down from what the last turn ended on (the bar's light: `_aurora.settle`).
	if page == null:
		return
	page.resonance_token += 1
	page.resonance_shown = value
	page.ring_value = value
	var plate_tab: SeatTab = _tab_of(local_id if page.mine else page.id)
	if plate_tab != null:
		plate_tab.show_resonance(value, _party())
	if page.meter != null and is_instance_valid(page.meter):
		page.meter.set_value(value, false)
		page.meter.settle()
	elif page.resonance_value != null and is_instance_valid(page.resonance_value):
		page.resonance_value.text = DeepUi.number(value)

func _charge_resonance(amount: int) -> void:
	## The battery empties into the counter at turn start; never one particle per stack. Only
	## the reader's own battery is played out like this.
	var page: Page = _local_page
	if page.battery_tween != null and page.battery_tween.is_valid():
		page.battery_tween.kill()
	if _headless:
		_show_resonance(amount, page)
		return
	_show_resonance(0, page)
	var token: int = page.resonance_token
	DeepAudio.from(page.resonance_box, "resonance", {"volume": 0.8, "pitch": 0.9})
	_float_at(page.resonance_box, "+%s Charged" % DeepUi.number(amount), DeepUi.ACCENT_HI, 20)
	_burst(self, _center_of(page.resonance_box), DeepUi.ACCENT_HI, 20, 100.0, 0.55)
	page.battery_tween = create_tween()
	page.battery_tween.tween_method(func(value: float) -> void:
		if token == page.resonance_token and page.meter != null and is_instance_valid(page.meter):
			page.meter.set_value(int(round(value)), false), 0.0, float(amount), 0.6)
	page.battery_tween.tween_callback(func() -> void:
		if token == page.resonance_token:
			_show_resonance(amount, page)
			DeepUi.pulse(page.resonance_box, 1.2, 0.25))

func _resonance_flight(page: Page, card: Control, value: int, gain: int, color: Color, harmony: bool) -> void:
	## A gem that fires throws sparks of its own color up to its rail's Resonance count, and
	## the number only ticks over when they land, so the chain is seen building gem by gem.
	var token: int = page.resonance_token + 1
	page.resonance_token = token
	var from: Vector2 = _center_of(card)
	## The bar's light answers at once: a wave of the gem's color runs out from its card.
	if _aurora != null and page == _page_for(_shown_owner()):
		_aurora.ring(from.x, color, gain)
	var to: Vector2 = _center_of(page.resonance_box)
	var count: int = clampi(4 + 3 * gain, 6, 16)
	var flight: float = 0.42
	for index in range(count):
		var spark := DeepUi.icon(self, "spark", randf_range(12.0, 19.0), color.lightened(randf_range(0.15, 0.55)))
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.z_index = 40
		spark.pivot_offset = spark.custom_minimum_size * 0.5
		var start: Vector2 = from + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		## Each spark bows out to one side and up before it homes in, so they fan and gather.
		var bend: Vector2 = (start + to) * 0.5 + Vector2(randf_range(-90.0, 90.0), randf_range(-110.0, -40.0))
		var half: Vector2 = spark.custom_minimum_size * 0.5
		spark.position = start - half
		var delay: float = 0.03 * float(index)
		var tween := spark.create_tween()
		tween.tween_interval(delay)
		tween.tween_method(func(t: float) -> void:
			var eased: float = t * t * (3.0 - 2.0 * t)
			spark.position = start.lerp(bend, eased).lerp(bend.lerp(to, eased), eased) - half
			spark.rotation = t * 4.0
			spark.scale = Vector2.ONE * lerpf(1.1, 0.5, t), 0.0, 1.0, flight)
		tween.tween_callback(spark.queue_free)
	var land := create_tween()
	land.tween_interval(flight + 0.03 * float(count - 1) * 0.5)
	land.tween_callback(func() -> void:
		if token != page.resonance_token:
			return
		_show_resonance(value, page)
		DeepUi.spring(page.resonance_box, 0.3, 6.0, 0.45)
		_burst(self, _center_of(page.resonance_box), _resonance_color(value), 10 + 2 * mini(gain, 30), 110.0, 0.4, 4.0)
		if harmony:
			DeepAudio.from(page.resonance_box, "harmony", {"volume": 0.7 if page.mine else 0.5})
			_float_at(page.resonance_box, "+%d harmony" % gain, DeepUi.ACCENT_HI, 15))

static func birth_width(tight: bool) -> float:
	## The Birthstone's card on the desk: a third again as wide as a gem's (the owner's hotbar review F2,
	## December 1, 2026). It is the delver's own stone and reads Resonance last, and three tiers
	## on a card one gem wide ran out past both its edges. The phone's stays a gem wide.
	var cap: float = SOCKET_EDGE + (0.0 if tight else CARD_SIDE)
	## The phone's a fifth wider, its room taken from the rail's gaps (RAIL_GAP), and only off a
	## rail of eight, whose stone already fits.
	if DeepUi.phone:
		return cap if tight else roundf(cap * 1.2)
	return roundf(cap * 1.3)

static func birth_gap(tight: bool) -> float:
	## A little room between the rail's last socket and the Birthstone, beyond the rail's own gap.
	if DeepUi.phone:
		return 0.0
	return 4.0 if tight else 6.0

static func rail_tight(unit: Dictionary) -> bool:
	## A rail of eight (seven sockets and a Birthstone) is drawn with narrower gaps and captions.
	return DeepStone.socket_count(unit) + (0 if unit.get("birthstone", {}).is_empty() else 1) >= 8

func _sync_rail(unit: Dictionary, planning: bool) -> void:
	## Lit while the hand is chosen and on through the resolution it was locked in for, and
	## never while the dice that decide it are still in the air.
	##
	## The rail is laid flat for the fight (see `DeepStone.flatten_rail`); the cards fold it
	## back onto the sockets: a socket's own gem in its ring, its name over it and its trigger under it, and the
	## Void gems riding it fanned out behind the ring (docs/UI_REDO.md), each firing in turn
	## after it, with a count of them at the ring's corner. `_socket_cards` is by flat index,
	## so every event's socket lands on the thing to light: a card, a rider's ring, or the
	## count that stands for the riders past the third.
	var showing: bool = (planning or str(state.get("phase", "")) == "resolving") and Time.get_ticks_msec() >= _dice_settle_at
	var rail: Array = unit.get("rail", [])
	## The stone at the end of the rail is the one worn: a delver's first, a variant of theirs,
	## or one a daily lent from someone else.
	var birth_key: String = "%s|%s|%s" % [str(unit.get("character", "")), str(unit.get("birthstone_of", "")), str(unit.get("birthstone_key", ""))]
	var shape: String = "%d|%s" % [rail.size(), str(unit.get("places", []))]
	var unit_id: String = str(unit.get("id", ""))
	var on: Page = _page
	## Eight stones on the rail (seven sockets and a Birthstone) only fit the screen with the
	## gaps and the names over the stones drawn in a little; every shorter rail keeps its room.
	var tight: bool = rail_tight(unit)
	## A card is its field and a little: a little less on a rail of eight.
	var cap: float = SOCKET_EDGE + (0.0 if tight else CARD_SIDE)
	if _rail_shape != shape or _birthstone_key != birth_key or (_birthstone_card != null and not is_instance_valid(_birthstone_card)):
		DeepUi.clear(_rail_box)
		_socket_cards.clear()
		_birthstone_card = null
		_birthstone_key = birth_key
		_rail_shape = shape
		_rail_box.add_theme_constant_override("separation", int(DeepUi.pt(2)) if tight and DeepUi.phone else (4 if tight else int(RAIL_GAP)))
		if _rail_box.get_parent() is HBoxContainer:
			(_rail_box.get_parent() as HBoxContainer).add_theme_constant_override("separation", 4 if tight else 12)
		if on.root != null:
			on.root.add_theme_constant_override("separation", 6 if tight else int(DOCK_GAP))
		if _tray_box != null:
			_tray_box.add_theme_constant_override("separation", 2 if tight else int(TRAY_GAP))
		var hosts: Array = []
		for _socket in range(maxi(DeepStone.socket_count(unit), 1 if rail.is_empty() else 0)):
			var host := VBoxContainer.new()
			host.add_theme_constant_override("separation", 0)
			host.mouse_filter = Control.MOUSE_FILTER_PASS
			_rail_box.add_child(host)
			## The riders fan out behind the card: a row of no height before it, so their rings
			## are drawn under the card and take no room in the rail.
			var riders := Control.new()
			riders.name = "Riders"
			riders.custom_minimum_size = Vector2(cap, 0)
			riders.mouse_filter = Control.MOUSE_FILTER_IGNORE
			host.add_child(riders)
			var card := VBoxContainer.new()
			card.name = "Main"
			card.add_theme_constant_override("separation", 0)
			card.alignment = BoxContainer.ALIGNMENT_BEGIN
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			host.add_child(card)
			hosts.append(host)
		## A socket with no gem of its own but Void gems riding it wears the first of them in
		## front, in the gem's place, straight in the socket's own ring and named over it in the
		## Void's blue (round 4's N1): an empty ring that said "Any" over faint riders read as a
		## socket where nothing fires. The rest ride as moons round the ring (`_lay_moons`).
		var bare: Dictionary = {}
		var ridden: Dictionary = {}
		for index in range(rail.size()):
			var spot: Dictionary = DeepStone.place_of(unit, index)
			if int(spot.rider) >= 0:
				ridden[int(spot.socket)] = true
			elif not rail[index] is Dictionary:
				bare[int(spot.socket)] = true
		## The riders behind each socket, by flat index in firing order; the moons are laid once
		## every one of a socket's is known, each the card an event lights for that rider.
		var lines: Dictionary = {}
		var kinds: Array = unit.get("sockets", [])
		_socket_cards.resize(rail.size())
		for index in range(rail.size()):
			var place: Dictionary = DeepStone.place_of(unit, index)
			var socket_at: int = clampi(int(place.socket), 0, hosts.size() - 1)
			var host: VBoxContainer = hosts[socket_at]
			var lead: int = 1 if bare.has(int(place.socket)) and ridden.has(int(place.socket)) else 0
			if int(place.rider) < 0:
				## The socket stands on a slate tile, a bar of its own color along the top.
				lay_tile(host, str(kinds[index]) if index < kinds.size() else DeepContent.SOCKET_RAINBOW, Color(0, 0, 0, 0), tight)
				if lead > 0:
					## The socket's own empty place stands under the rider in front, drawing
					## nothing: a blow aimed at the socket still lands where it is.
					var hollow := Control.new()
					hollow.name = "Hollow"
					hollow.set_meta("hollow", true)
					hollow.size = Vector2(SOCKET_EDGE, SOCKET_EDGE)
					hollow.position = Vector2(4.0, RING_TOP)
					hollow.mouse_filter = Control.MOUSE_FILTER_IGNORE
					host.get_node("Riders").add_child(hollow)
					_socket_cards[index] = hollow
				else:
					_socket_cards[index] = host.get_node("Main")
				continue
			if int(place.rider) < lead:
				var main: Control = host.get_node("Main")
				main.set_meta("front", true)
				_socket_cards[index] = main
				continue
			if not lines.has(socket_at):
				lines[socket_at] = []
			lines[socket_at].append(index)
			_socket_cards[index] = null
		for socket_at in lines:
			_lay_moons(unit, hosts[socket_at], socket_at, lines[socket_at], cap, tight)
		if not unit.get("birthstone", {}).is_empty():
			var apart: float = birth_gap(tight)
			if apart > 0.0:
				DeepUi.gap(_rail_box, apart).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_birthstone_card = _build_birthstone_card(unit)
			_rail_box.add_child(_birthstone_card)
	var sockets: Array = unit.get("sockets", [])
	## Gems the settled dice have just woken, in rail order: each jolts and ticks a step up
	## the scale from the one before, so a roll that lands well is heard to click into place.
	var woken: int = 0
	var waking: Tally.Chain = null
	var links: Array = []
	for socket in range(rail.size()):
		var card: Control = _socket_cards[socket]
		if card == null or bool(card.get_meta("badge", false)) or bool(card.get_meta("hollow", false)):
			continue
		var stone: Variant = rail[socket]
		var place: Dictionary = DeepStone.place_of(unit, socket)
		var rider: bool = int(place.rider) >= 0
		## The first rider of a socket with no gem of its own stands in front, in the gem's place;
		## the rest are moons round the ring (`_lay_moons`), lit and stepped back further down.
		var front: bool = rider and bool(card.get_meta("front", false))
		var behind: bool = rider and not front
		var socket_color: String = str(sockets[socket]) if socket < sockets.size() else DeepContent.SOCKET_RAINBOW
		var tag: String = "%s|%s" % [DeepUi.stone_marks(stone) if stone is Dictionary else "", socket_color]
		if str(card.get_meta("tag", "")) != tag and not behind:
			card.set_meta("tag", tag)
			DeepUi.clear(card)
			## A socket whose color changed under it wears the new one on its tile's bar.
			if not rider and card.name == "Main" and card.get_parent() is Control:
				lay_tile(card.get_parent(), socket_color, Color(0, 0, 0, 0), tight)
				if not stone is Dictionary:
					card_look(card.get_parent(), {"state": "empty"})
			## The card (the Poster socket card): its picture field with the gem in it at the top,
			## its name under that (an empty socket's color in its place), the trigger under the name.
			var top_gap := Control.new()
			top_gap.name = "Top"
			top_gap.custom_minimum_size = Vector2(0, RING_TOP)
			top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(top_gap)
			var slot := Control.new()
			slot.name = "Slot"
			slot.mouse_filter = Control.MOUSE_FILTER_PASS
			slot.custom_minimum_size = Vector2(SOCKET_EDGE, SOCKET_EDGE)
			slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			card.add_child(slot)
			if stone is Dictionary:
				name_row(card, DeepUi.skill_name(stone), DockLook.VOID_HI if front else DeepUi.PAPER, cap).name = "SkillName"
			elif not rider:
				name_row(card, DeepContent.socket_name(socket_color), DeepUi.MUTED, cap)
			## A rider in front sits in the socket's own ring, as any set gem does (round 4's N1).
			var ring := SocketRing.new(socket_color, stone == null)
			ring.name = "Ring"
			ring.front = front
			## A socket that shows its gem's color is lit, and only there does the gem ring
			## Resonance; one that does not is greyed and rings nothing. A rider lights no
			## socket, so its ring is neither (it rings all the same).
			if stone is Dictionary and not rider:
				ring.shown = 1 if DeepStone.shows(stone, socket_color) else 0
			ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			slot.add_child(ring)
			if stone is Dictionary:
				var picture := Thumbs.GemThumb.new({}, SOCKET_EDGE - 22)
				picture.name = "Gem"
				## A Void gem in the Hollow look: dark space inside the stone's own outline.
				picture.hollow = front
				picture.configure(stone)
				picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 11)
				slot.add_child(picture)
				## Stacked down the socket's top-left corner (the moons have the right), so three
				## of them fit without crowding the stone or widening the rail.
				var marks := VBoxContainer.new()
				marks.name = "Raised"
				marks.alignment = BoxContainer.ALIGNMENT_BEGIN
				marks.add_theme_constant_override("separation", 1)
				marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -4)
				marks.mouse_filter = Control.MOUSE_FILTER_PASS
				marks.z_index = 1
				slot.add_child(marks)
				## The figure the hand would land, big and bold and outlined so it reads over
				## anything: beside the name on a desk, on the ring's top edge on the phone
				## (`_place_figure`); it waits for a hand that fires it.
				_make_figure(card, slot, DeepStone.color(stone))
				trigger_row(card)
			elif not rider:
				## The same rows a set socket has, the trigger one empty.
				trigger_row(card)
			if stone is Dictionary:
				var flat: int = socket
				var hue: Color = DeepUi.color(DeepStone.color(stone))
				card.focus_mode = Control.FOCUS_ALL
				Tips.attach(card, func() -> Control: return _gem_plate(on, unit_id, flat), {"tone": hue, "keep": true})
				## A key or a pad on the card: the paper focus ring round it (and its plate, as a hover).
				if not bool(card.get_meta("focus_wired", false)) and card.get_parent() is Control:
					card.set_meta("focus_wired", true)
					var ringed: Control = card.get_parent()
					card.focus_entered.connect(func() -> void:
						ringed.set_meta("tile_focus", true)
						ringed.queue_redraw())
					card.focus_exited.connect(func() -> void:
						ringed.set_meta("tile_focus", false)
						ringed.queue_redraw())
		if stone is Dictionary:
			var entry: Dictionary = {}
			for candidate in forecast.get("sockets", []):
				if int(candidate.get("socket", -1)) == socket:
					entry = candidate
			var ring: SocketRing = card.get_node_or_null("Slot/Ring")
			var active: bool = bool(entry.get("active", false))
			## Once the gem has resolved, what it really did outranks what was forecast.
			if not planning and _outcomes.has(socket):
				active = bool(_outcomes[socket])
			var lit: bool = active and showing
			if ring != null:
				ring.set_ready(lit)
				## Only the reader's own rail ticks as it wakes: it answers what they rolled.
				if lit and planning and not bool(card.get_meta("lit", false)) and not _headless and _page.mine:
					if waking == null:
						waking = Tally.Chain.new()
						waking.reset()
					_wake(card, waking.pitch(woken), 0.05 * float(woken), DeepSoundBank.tick_sound(_color_key(local_id, socket, "")))
					woken += 1
				card.set_meta("lit", lit)
			## The figure: what the hand would land, read off the rail itself. While the turn plays
			## out (the owner's hotbar review C2, December 1, 2026) a gem that has fired keeps what
			## it really landed, bright, until the turn ends; one still to fire keeps its forecast,
			## dimmed; one that fizzled shows none. The rail ends the count reading as a receipt.
			_show_figure(card, socket, entry, lit, planning)
			## What it asks of the hand, at the rung it stands on: green while the hand would
			## fire it, grey (as its name greys) while the hand leaves it dark.
			var asks: Node = card.get_node_or_null("Trigger")
			if asks != null:
				var described: Dictionary = entry.get("trigger", DeepPatterns.describe(DeepStone.skill_of(stone).get("trigger", {"kind": "always"}), int(stone.get("cut", 0))))
				var dark: bool = DeepPatch.holds(unit.get("buried", []), socket) or DeepPatch.holds(unit.get("clouded", []), socket) \
					or (showing and not entry.is_empty() and not active)
				lay_trigger(asks, described, DeepUi.GOOD if lit else (DeepUi.MUTED if dark else DeepUi.PAPER))
				## A mark that moved this turn (a Cut raised, Dulled) is flagged up or down (F3).
				var held_dark: bool = DeepPatch.holds(unit.get("buried", []), socket) or DeepPatch.holds(unit.get("clouded", []), socket)
				flag_trigger(asks, _trigger_moved(unit_id, socket, stone, described, entry, held_dark, planning))
			var picture: Control = card.get_node_or_null("Slot/Gem")
			if picture != null:
				picture.set("context", DeepBattle.rail_context(state, unit, socket))
			## Pointing at a gem lights the dice in the tray its trigger reads: the plainest way
			## to learn what "a pair of 4+" asks for is to watch which dice answer it.
			card.set_meta("flat", socket)
			if not bool(card.get_meta("dice_link_wired", false)):
				card.set_meta("dice_link_wired", true)
				var linked: Control = card
				card.mouse_entered.connect(func() -> void: _on_page(on, _light_dice_for.bind(int(linked.get_meta("flat", -1)))))
				card.mouse_exited.connect(func() -> void: _on_page(on, _light_dice_for.bind(-1)))
			if not behind:
				_sync_raised(unit, card, stone)
			var blocked: bool = DeepPatch.holds(unit.get("buried", []), socket) or DeepPatch.holds(unit.get("clouded", []), socket)
			if ring != null:
				ring.blocked = blocked
			## A gem this hand leaves dark steps back, so the ones it fires stand out at a glance
			## and "fires 2, fizzles 1" can be read off the rail itself.
			## While the dice are still in the air every gem waits at rest (neither awake nor
			## stepped back), so a reroll never reads as having woken the lot, nor as having put
			## them out; the ones the hand fires wake as the dice land, the rest step back then
			## (December 5, 2026: stepped back for the whole tumble, a gem the new hand fires read
			## for a second as one it would not, with the meter's pointer gone).
			## A spent rail (DeepBattle.RAIL_CAP) leaves what was still to fire dark.
			var quiet: bool = (showing and not entry.is_empty() and not active) or (_page.spent and not planning and not _outcomes.has(socket))
			## The stone steps back; its name only greys, so it stays readable (4.5:1 or better).
			card.modulate = Color.WHITE
			var slot_node: Control = card.get_node_or_null("Slot")
			if slot_node != null:
				slot_node.modulate = Color(0.55, 0.55, 0.6, 0.6) if blocked else (QUIET_GEM if quiet else Color.WHITE)
			var named: Label = card.get_node_or_null("NameRow/SkillName")
			if named != null:
				## A rider in front keeps the Void's blue, a shade darker when it steps back.
				var said_tone: Color = DockLook.VOID_HI if front else DeepUi.PAPER
				DockLook.set_ink(named, &"font_color", (said_tone.darkened(0.3) if front else DockLook.MUTED) if blocked or quiet else said_tone)
			## The card itself (the Poster socket card): awake and in full color while the hand
			## would fire it, asleep (sunk, drained) while it leaves it dark, shown at rest outside
			## the hand's reach, an ember round it once it has fired this turn; unlit in a socket
			## that does not show its color; the Void's field under a rider standing in front.
			if not behind and card.name == "Main" and card.get_parent() is Control:
				var fired: bool = not planning and bool(_outcomes.get(socket, false))
				var card_state: String = "awake" if lit and not fired else ("asleep" if quiet or blocked else "rest")
				if front:
					card_state = "hollow"
				## (Whether its trigger took two lines: the phone's Unlit tab then hangs under the card
				## rather than standing in its foot, F-P2.)
				var trigger: Node = card.get_node_or_null("Trigger")
				card_look(card.get_parent(), {"gem": DeepStone.color(stone), "state": card_state, "spent": fired,
					"unlit": ring != null and ring.shown == 0, "lit": lit and front, "two_line": trigger != null and trigger.has_meta("folded_from")})
			if behind and card is VoidMarks.VoidDisc:
				## A rider's moon: lit when the hand would fire it, stepped back when it leaves it
				## dark, and ticked awake with the set gems as the dice land.
				var disc: VoidMarks.VoidDisc = card
				if lit and planning and not bool(card.get_meta("lit", false)) and not _headless and _page.mine:
					if waking == null:
						waking = Tally.Chain.new()
						waking.reset()
					_wake(card, waking.pitch(woken), 0.05 * float(woken), DeepSoundBank.tick_sound(_color_key(local_id, socket, "")))
					woken += 1
				card.set_meta("lit", lit)
				disc.lit = lit
				disc.dim = quiet or blocked
			if lit and not entry.is_empty():
				links.append([DeepStone.color(stone), int(entry.get("resonance", 0))])
	## What creatures have done to each socket: fog, rubble, a gem held or snuffed, a colour
	## drunk, a carat cap (the Creature Tells pass).
	## Where an opal cannot reach the gem beside or behind it (opals never copy opals): a
	## warning on its socket, and a dim link toward the gem (B2, November 13, 2026).
	var blocks: Dictionary = DeepBattle.opal_blocks(rail)
	for socket in range(rail.size()):
		var card: Control = _socket_cards[socket]
		if bool(card.get_meta("badge", false)) or bool(card.get_meta("hollow", false)):
			continue
		_sync_socket_marks(unit, socket, card, rail[socket])
		var warn_slot: Control = card.get_node_or_null("Slot")
		if warn_slot != null:
			var toward: Array = []
			for mark in blocks.get(socket, []):
				var at: int = int(mark.get("at", -1))
				if at >= 0 and at < _socket_cards.size() and _socket_cards[at] is Control:
					var aim: Control = _socket_cards[at].get_node_or_null("Slot") if (_socket_cards[at] as Control).get_node_or_null("Slot") != null else _socket_cards[at]
					toward.append(func() -> Rect2: return aim.get_global_rect() if is_instance_valid(aim) else Rect2())
			RailWarnings.opal_warn(warn_slot, rail[socket], RailWarnings.lines_for(rail, socket, blocks), toward, false)
	_sync_birthstone(unit, planning, showing)
	_settle_figures()
	_show_plays(_page)
	## What each color rang, for the meter's waves: each firing gem's share is the count after
	## it less the count before it.
	if _page.meter != null and is_instance_valid(_page.meter):
		var rang: Dictionary = {}
		var before: int = int(unit.get("initial_resonance", 0))
		for link in links:
			var gain: int = maxi(0, int(link[1]) - before)
			before = maxi(before, int(link[1]))
			rang[str(link[0])] = int(rang.get(str(link[0]), 0)) + maxi(gain, 1)
		_page.meter.set_contributions(rang)
		_page.meter.set_damped(DeepBattle.living(state.get("enemies", [])).any(func(f: Dictionary) -> bool: return DeepCreatures.trait_value(f, "resonance_damp", 0) > 0))

func _socket_riders(unit: Dictionary, socket: int) -> Array:
	## The Void gems riding one socket of a flattened rail, in the order they fire.
	var out: Array = []
	var rail: Array = unit.get("rail", [])
	for index in range(rail.size()):
		var place: Dictionary = DeepStone.place_of(unit, index)
		if int(place.socket) == socket and int(place.rider) >= 0 and rail[index] is Dictionary:
			out.append(rail[index])
	return out

func _socket_gem(unit: Dictionary, socket: int) -> Dictionary:
	## The gem set in a socket of a flattened rail ({} when the socket is empty).
	var rail: Array = unit.get("rail", [])
	for index in range(rail.size()):
		var place: Dictionary = DeepStone.place_of(unit, index)
		if int(place.socket) == socket and int(place.rider) < 0 and rail[index] is Dictionary:
			return rail[index]
	return {}

func _gem_plate(page: Page, unit_id: String, flat: int) -> Control:
	## The plate over a gem on the rail: built from the fight as it stands when the pointer
	## arrives (docs/UI_REDO.md).
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var rail: Array = unit.get("rail", [])
	if unit.is_empty() or flat < 0 or flat >= rail.size() or not rail[flat] is Dictionary:
		return null
	var stone: Dictionary = rail[flat]
	var entry: Dictionary = {}
	var planning: bool = str(state.get("phase", "")) == "planning"
	if planning and Time.get_ticks_msec() >= page.dice_settle_at:
		for candidate in page.forecast.get("sockets", []):
			if int(candidate.get("socket", -1)) == flat:
				entry = candidate
	var place: Dictionary = DeepStone.place_of(unit, flat)
	var socket: int = int(place.socket)
	var opts: Dictionary = {"socket": socket}
	var riders: Array = _socket_riders(unit, socket)
	if int(place.rider) >= 0:
		opts.rider_of = true
		var own: Dictionary = _socket_gem(unit, socket)
		opts.riders = ([own] if not own.is_empty() else []) + riders
	elif not riders.is_empty():
		opts.riders = riders
	var turn_now: int = int(state.get("turn", 0))
	if DeepPatch.holds(unit.get("buried", []), flat):
		var rubble: Dictionary = DeepBattle.hold_at(unit, "rubble", flat)
		var left: int = DeepBattle.hold_left(rubble, turn_now)
		opts.note = "Buried in rubble: it cannot fire this turn."
		if left > 0:
			opts.note = "Buried in rubble for %s: it cannot fire. It digs itself out after %s." % [DeepUi.plural(int(rubble.get("turns", 0)), "turn"), DeepUi.plural(left, "more turn")]
		elif not rubble.is_empty():
			opts.note = "Buried in rubble for the rest of the fight: it cannot fire."
	elif DeepPatch.holds(unit.get("clouded", []), flat):
		var fog: Dictionary = DeepBattle.hold_at(unit, "fog", flat)
		var fog_left: int = DeepBattle.hold_left(fog, turn_now)
		opts.note = "Clouded: hit the creature that fogged it to clear it."
		if fog_left > 0:
			opts.note = "Clouded for %s: it lifts after %s, or when you hit the creature that fogged it." % [DeepUi.plural(int(fog.get("turns", 0)), "turn"), DeepUi.plural(fog_left, "more turn")]
	## A gem in a socket that does not show its color rings no Resonance there.
	var kinds: Array = unit.get("sockets", [])
	if int(place.rider) < 0 and not DeepStone.shows(stone, str(kinds[flat]) if flat < kinds.size() else DeepContent.SOCKET_RAINBOW):
		opts.unlit = true
	## An opal beside or behind a gem it cannot touch says so (opals never copy opals).
	var cant: Array = RailWarnings.lines_for(rail, flat, DeepBattle.opal_blocks(rail))
	if not cant.is_empty():
		opts.cant = cant
	return Plates.gem(stone, DeepBattle.rail_context(state, unit, flat), unit.get("hand", []), entry, unit.get("dice", []), opts)

func _riders_plate(riders: Array, socket: int) -> Control:
	## The count moon's plate: the Void gems it stands for, in firing order (the first few,
	## when there are many; the popout has them all).
	var box: VBoxContainer = Plates.plate(300.0)
	Plates.head(box, "%s more riding socket %d" % [DeepUi.plural(riders.size(), "Void gem"), socket + 1], "fire after its gem, in this order", DeepUi.INFO)
	for rider in riders.slice(0, 6):
		var row := DeepUi.hbox(box, 8)
		var thumb: Control = VoidMarks.hollow_gem(rider, 24)
		row.add_child(thumb)
		var words := DeepUi.vbox(row, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DeepUi.label(words, DeepUi.skill_name(rider), 13, DeepUi.PAPER)
		DeepUi.effect_text(words, DeepStone.text(rider), 11, DeepUi.MUTED)
	if riders.size() > 6:
		DeepUi.label(box, "and %s more" % VoidMarks.with_commas(riders.size() - 6), 12, DeepUi.MUTED)
	Plates.footer(box, "Click · lay them all out")
	return box

# --- the Void's marks on the rail (view/battle/void_marks.gd) ---------------------------------

func _lay_moons(unit: Dictionary, host: VBoxContainer, socket: int, flats: Array, cap: float, tight: bool) -> void:
	## The Void gems riding a socket as icon moons round its ring's right side (round 2's R1a,
	## round 3's A1): one a rider while the arc holds them, else the first ones and a "+N" moon
	## for the rest. Each is the card an event lights for its rider; a click opens the popout
	## (a tap anywhere on the socket, on the phone), a hover brings its gem's plate.
	var riders: Control = host.get_node("Riders")
	var main: Control = host.get_node("Main")
	var centre := Vector2(cap * 0.5, RING_TOP + SOCKET_EDGE * 0.5)
	var rail: Array = unit.get("rail", [])
	var angles: Array = VoidMarks.MOON_ANGLES_TIGHT if tight else VoidMarks.MOON_ANGLES
	var reach: float = VoidMarks.MOON_D_TIGHT if tight else VoidMarks.MOON_D
	var slots: int = angles.size()
	var on: Page = _page
	var unit_id: String = str(unit.get("id", ""))
	var open := func() -> void: _toggle_riders(on, socket)
	var shown: Array = flats if flats.size() <= slots else flats.slice(0, slots - 1)
	for k in range(shown.size()):
		var flat: int = int(shown[k])
		var stone: Dictionary = rail[flat] if rail[flat] is Dictionary else {}
		var moon: Control = VoidMarks.moon(stone, false)
		var angle: float = deg_to_rad(float(angles[k]))
		moon.position = (centre + Vector2(cos(angle), sin(angle)) * reach - moon.size * 0.5).round()
		moon.z_index = 1
		moon.set_meta("moon", true)
		moon.set_meta("flat", flat)
		riders.add_child(moon)
		_wire_moon(moon, on, unit_id, flat, open)
		_socket_cards[flat] = moon
	if flats.size() > slots:
		var rest: Array = flats.slice(shown.size())
		var count := VoidMarks.CountMark.new(rest.size(), VoidMarks.COUNT_R, VoidMarks.COUNT_FONT, VoidMarks.COUNT_FONT_LONG)
		var angle: float = deg_to_rad(float(angles[slots - 1]))
		var spot: Vector2 = centre + Vector2(cos(angle), sin(angle)) * reach
		## It grows to the right of where a moon would stand, no further than the gap allows.
		var left: float = minf(spot.x - VoidMarks.COUNT_R, centre.x + reach + VoidMarks.MOON_R + 4.0 - count.size.x)
		count.position = Vector2(left, spot.y - VoidMarks.COUNT_R).round()
		count.z_index = 1
		count.set_meta("badge", true)
		riders.add_child(count)
		## On the phone the marks take no finger of their own: the socket under them does.
		if DeepUi.phone:
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			count.mouse_filter = Control.MOUSE_FILTER_STOP
			count.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var listed: Array = rest.map(func(f: int) -> Dictionary: return rail[f])
			Tips.attach(count, func() -> Control: return _riders_plate(listed, socket))
			count.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					open.call()
					count.accept_event())
		for flat in rest:
			_socket_cards[flat] = count
	## On the phone the whole socket is the finger's target: a tap opens the popout, and a
	## finger held on it brings the gem's card as before.
	if DeepUi.phone and not bool(host.get_meta("tap_wired", false)):
		host.set_meta("tap_wired", true)
		host.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Tips.held(main):
				open.call()
				host.accept_event())

func _wire_moon(moon: Control, page: Page, unit_id: String, flat: int, open: Callable) -> void:
	## A moon answers the pointer as a set gem's card does: its plate on hover, the close look
	## on a right-click or a hold, and a click opens the popout. On the phone the socket under
	## it takes the tap (a moon is too small for a finger).
	if DeepUi.phone:
		moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	moon.mouse_filter = Control.MOUSE_FILTER_STOP
	moon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Tips.attach(moon, func() -> Control: return _gem_plate(page, unit_id, flat), {"tone": DeepUi.INFO, "keep": true})
	moon.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				open.call()
				moon.accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_inspect_flat(unit_id, flat)
				moon.accept_event())
	Tips.hold(moon, func() -> Variant:
		_inspect_flat(unit_id, flat)
		return true)

func _inspect_flat(unit_id: String, flat: int) -> void:
	## The close look at a stone on a rail laid flat, with what the rail hands it where it stands.
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var rail: Array = unit.get("rail", [])
	if flat < 0 or flat >= rail.size() or not rail[flat] is Dictionary:
		return
	Inspector.stone(rail[flat], {"context": DeepBattle.rail_context(state, unit, flat)})

func _flat_main(page: Page, flat: int) -> Control:
	## The card of the socket a stone of the flat rail stands in (a rider's host), or null.
	var unit: Dictionary = DeepBattle.player(state, local_id if page.mine else page.id)
	if unit.is_empty() or flat < 0:
		return null
	return _socket_main(page, int(DeepStone.place_of(unit, flat).socket))

func _socket_main(page: Page, socket: int) -> Control:
	## The card of a socket's own place on a page's rail (its host's Main), or null.
	if page == null or page.rail_box == null or not is_instance_valid(page.rail_box) or socket < 0 or socket >= page.rail_box.get_child_count():
		return null
	return page.rail_box.get_child(socket).get_node_or_null("Main")

func _make_figure(card: Control, slot: Control, tone: Variant = "") -> Label:
	## The figure a lit stone wears (the Poster socket card's number): on an ink lozenge over the
	## card's top-right corner, in the gem's own bright tone, on the desk and the phone alike;
	## a long count stretches the lozenge. Placed by `_place_figure` whenever its size changes.
	var fire: Label = VoidMarks.figure(slot, "", Color.WHITE, int(DeepUi.pt(12)) if DeepUi.phone else 22)
	fire.name = "Fire"
	fire.visible = false
	fire.add_theme_constant_override("outline_size", 0)
	var tones: Array = DockLook.tones(tone) if (tone is Color or not str(tone).is_empty()) else [DockLook.SLATE_HI, DockLook.SLATE_HI, DockLook.SLATE_HI, DockLook.INK, DockLook.PAPER]
	fire.add_theme_stylebox_override("normal", DockLook.lozenge(DockLook.INK, Color(tones[1]).lerp(DockLook.INK, 0.7), DeepUi.pt(6) if DeepUi.phone else 12.0, DeepUi.pt(1) if DeepUi.phone else 3.0))
	fire.set_meta("tone", tones[4])
	fire.z_index = 3
	var placed: Control = card
	fire.resized.connect(func() -> void: _place_figure(placed))
	## And whenever the card or its ring is laid anew (UI audit, December 9, 2026: a figure placed
	## while its card was still laid at nothing stood a card to the left, over the card before
	## it or the slab, until its own size next changed).
	if not bool(card.get_meta("figure_wired", false)):
		## (The card outlives the rings laid in it: wired once.)
		card.set_meta("figure_wired", true)
		card.resized.connect(func() -> void: _place_figure(placed))
	slot.item_rect_changed.connect(func() -> void: _place_figure(placed))
	return fire

## A creature's Mirror, as its chip draws it (effect_chips.gd).
const MIRROR_TONE := Color("c8b8ff")

static func _main_badge(entry: Dictionary) -> Array:
	## The figure a lit socket wears is the gem's own work, not what an inclusion adds to it:
	## Tithe's pyrite, not its Silk's +2 block (P11, the owner's call, November 21, 2026). The
	## kinds of the gem's own effects, in its card's order, pick which figure of the forecast's
	## is shown; anything they cannot name (a copy, a gem with no number) reads as before.
	var said: Array = Plates.badge(entry)
	if str(said[0]).begins_with("×"):
		return said
	var worn: String = str(entry.get("worn", ""))
	var skill: Dictionary = DeepContent.skill(worn) if not worn.is_empty() and not DeepContent.skill(worn).is_empty() else DeepContent.skill(str(entry.get("skill", "")))
	var effects: Array = entry.get("effects", [])
	for own in skill.get("effects", []):
		var kind: String = str(own.get("kind", "")) if own is Dictionary else ""
		if kind.is_empty():
			continue
		var same: Array = effects.filter(func(effect: Variant) -> bool: return effect is Dictionary and str(effect.get("kind", "")) == kind)
		var figure: Array = Plates.badge({"effects": same})
		if not str(figure[0]).is_empty():
			return figure
	return said

func _mirror_on(socket: int) -> Dictionary:
	## The creature whose Mirror would send a blow of this socket's straight back, as the
	## forecast plays the hand (its target, or one its splash lands on), and how hard: {"foe",
	## "back"}, or {} for none. Only while the hand is planned (P11, November 21, 2026).
	if str(state.get("phase", "")) != "planning":
		return {}
	for entry in forecast.get("sockets", []):
		if int(entry.get("socket", -1)) != socket or not bool(entry.get("active", false)):
			continue
		for effect in entry.get("effects", []):
			if not effect is Dictionary:
				continue
			for hit in [effect] + Array(effect.get("splash", [])):
				if hit is Dictionary and hit.get("mirrored", null) is Dictionary:
					var foe: Dictionary = DeepBattle.enemy(state, str(hit.get("target", "")))
					if not foe.is_empty():
						return {"foe": foe, "back": int((hit.mirrored as Dictionary).get("raw", 0))}
	return {}

func _show_figure(card: Control, socket: int, entry: Dictionary, lit: bool, planning: bool) -> void:
	var fire: Label = _figure_of(card)
	if fire == null:
		return
	var said: Array = ["", DeepUi.PAPER]
	var waiting: bool = false
	if planning:
		said = _main_badge(entry) if lit else said
	else:
		if _page.fired_figures.has(socket):
			said = _page.fired_figures[socket]
		elif lit and not _outcomes.has(socket) and not _page.spent:
			said = _main_badge(entry)
			waiting = true
	fire.visible = not str(said[0]).is_empty()
	fire.modulate = Color(1, 1, 1, 0.42) if waiting else Color.WHITE
	if fire.visible:
		var was: String = fire.text
		fire.text = str(said[0])
		DockLook.set_ink(fire, &"font_color", Color(fire.get_meta("tone", Color(said[1]).lightened(0.25))))
		fire.reset_size()
		## A result landing jumps as it replaces the forecast.
		if not planning and not waiting and was != fire.text and not _headless and fire.is_visible_in_tree():
			DeepUi.spring(fire, 0.3, 6.0, 0.4)

func _fired_figure(page: Page, event: Dictionary) -> void:
	## A gem fired: what it landed is kept on its card's corner until the turn ends (review C2).
	var socket: int = int(event.get("socket", -1))
	if socket < 0:
		return
	var said: Array = _main_badge(event)
	if str(said[0]).is_empty():
		page.fired_figures.erase(socket)
	else:
		page.fired_figures[socket] = said
	_refigure(page, socket)

func _refigure(page: Page, socket: int) -> void:
	## One card's figure read again, straight away (the rail is laid again only with the state).
	if socket < 0 or socket >= page.socket_cards.size() or not page.socket_cards[socket] is Control:
		return
	var card: Control = page.socket_cards[socket]
	if not is_instance_valid(card) or bool(card.get_meta("badge", false)) or bool(card.get_meta("hollow", false)):
		return
	var was: Page = _page
	_page = page
	_show_figure(card, socket, {}, bool(page.outcomes.get(socket, false)), false)
	_page = was

func _figure_of(card: Control) -> Label:
	if card == null:
		return null
	return card.get_node_or_null("Slot/Fire")

var _figures_due: bool = false

func _place_figure(card: Control) -> void:
	## The figure's lozenge over the card's top-right corner (the Poster socket card's number),
	## its right end a little past the card's edge and its middle on the card's top edge.
	var fire: Label = card.get_node_or_null("Slot/Fire")
	var slot: Control = card.get_node_or_null("Slot")
	if fire == null or slot == null:
		return
	var right: float = card.size.x - slot.position.x + (DeepUi.pt(4) if DeepUi.phone else 9.0)
	if DeepUi.phone:
		## On the phone the party's tabs stand right on the dock's top: the lozenge keeps inside
		## the card, on its field's top-right corner.
		fire.position = Vector2(card.size.x - slot.position.x - DeepUi.pt(1) - fire.size.x, -slot.position.y + DeepUi.pt(1)).round()
		return
	fire.position = Vector2(right - fire.size.x, FIRE_TOP - slot.position.y - fire.size.y * 0.5 + 12.0).round()

func _settle_figures() -> void:
	## The figures stand on their own cards' corners now (`_place_figure`); nothing to settle
	## against the names. Kept for the callers that still ask.
	_figures_due = false
	if _rail_box == null or not is_instance_valid(_rail_box):
		return
	for child in _rail_box.get_children():
		var card: Control = child.get_node_or_null("Main") if child.has_node("Main") else child
		if card != null and card.has_node("Slot/Fire"):
			_place_figure(card)

static func _size_figure(fire: Label, px: int) -> void:
	if fire.get_theme_font_size(&"font_size") != px:
		fire.add_theme_font_size_override("font_size", px)
		fire.add_theme_constant_override("outline_size", maxi(4, px / 3))
		fire.reset_size()

func _show_plays(page: Page) -> void:
	## Past the twelfth play the rail races (DeepBattle.rush), and a counter under it says how
	## far it has come toward the cap and how fast it is going (round 5's K3).
	var label: Label = page.plays_label if page != null else null
	if label == null or not is_instance_valid(label):
		return
	var racing: bool = page.plays > DeepBattle.RUSH_FROM and not page.spent and str(state.get("phase", "")) == "resolving"
	label.visible = racing
	if racing:
		label.text = "%d / %d plays · %d× speed" % [page.plays, DeepBattle.RAIL_CAP, int(round(DeepBattle.rush(page.plays)))]
		label.reset_size()
		if page.rail_box != null and is_instance_valid(page.rail_box):
			label.global_position = page.rail_box.global_position + Vector2(0, -label.size.y - (DeepUi.pt(10) if DeepUi.phone else 18.0))

# --- the riders' popout ------------------------------------------------------------------------

var _riders_layer: Control = null
var _riders_catch: Control = null

func _riders_room() -> Control:
	## Where the popout stands: a layer over the whole dock, and under it a pane that catches
	## the click that puts the popout away (hurrying the turn with it, as a click on the room does).
	if _riders_layer != null and is_instance_valid(_riders_layer):
		return _riders_layer
	_riders_catch = Control.new()
	_riders_catch.name = "RidersCatch"
	_riders_catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_riders_catch.mouse_filter = Control.MOUSE_FILTER_STOP
	_riders_catch.visible = false
	_riders_catch.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for page in _all_pages():
				_close_riders(page)
			if str(state.get("phase", "")) == "resolving":
				_hurry()
			_riders_catch.accept_event())
	_hud.add_child(_riders_catch)
	DeepUi.bleed(_riders_catch)
	_riders_layer = Control.new()
	_riders_layer.name = "Riders"
	_riders_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_riders_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_riders_layer.z_index = 30
	_hud.add_child(_riders_layer)
	return _riders_layer

func _toggle_riders(page: Page, socket: int) -> void:
	if page.riders_pop != null and is_instance_valid(page.riders_pop) and page.riders_socket == socket:
		_close_riders(page)
	else:
		_open_riders(page, socket, 0, false)

func _close_riders(page: Page) -> void:
	if page == null:
		return
	if page.riders_pop != null and is_instance_valid(page.riders_pop):
		page.riders_pop.queue_free()
	page.riders_pop = null
	page.riders_socket = -1
	page.riders_auto = false
	page.riders_close_token += 1
	if _riders_catch != null and is_instance_valid(_riders_catch):
		var any_open: bool = false
		for other in _all_pages():
			if other.riders_pop != null and is_instance_valid(other.riders_pop):
				any_open = true
		_riders_catch.visible = any_open

func _open_riders(page: Page, socket: int, at_page: int, auto: bool) -> void:
	## The popout of a socket's riders over the dock (round 2's D1, round 5's K2): built from
	## the fight as it stands, turned to `at_page`. `auto`: the turn opened it, and it closes
	## itself a beat after the socket's last rider fires.
	var whose: String = local_id if page.mine else page.id
	var unit: Dictionary = DeepBattle.player(state, whose)
	if unit.is_empty() or not _is_shown(whose) or _hud == null:
		return
	var rail: Array = unit.get("rail", [])
	var sockets: Array = unit.get("sockets", [])
	var flats: Array = []
	var own: int = -1
	for index in range(rail.size()):
		var place: Dictionary = DeepStone.place_of(unit, index)
		if int(place.socket) != socket:
			continue
		if int(place.rider) < 0:
			own = index
		elif rail[index] is Dictionary:
			flats.append(index)
	if flats.is_empty():
		_close_riders(page)
		return
	_close_riders(page)
	## Copies of one gem standing together on the rail (an Echo's) are one stone with a ×N.
	var runs: Array = []
	for flat in flats:
		var stone: Dictionary = rail[flat]
		var key: String = "%s|%s" % [str(stone.get("skill", "")), str(stone.get("worn_from", ""))]
		if not runs.is_empty() and str(runs.back().key) == key:
			runs.back().flats.append(flat)
		else:
			runs.append({"key": key, "stone": stone, "flats": [flat], "name": DeepUi.skill_name(stone)})
	var planning: bool = str(state.get("phase", "")) == "planning"
	var showing: bool = (planning or str(state.get("phase", "")) == "resolving") and Time.get_ticks_msec() >= page.dice_settle_at
	for run in runs:
		var first: int = int(run.flats[0])
		var entry: Dictionary = {}
		for candidate in page.forecast.get("sockets", []):
			if int(candidate.get("socket", -1)) == first:
				entry = candidate
		var active: bool = bool(entry.get("active", false))
		if not planning and page.outcomes.has(first):
			active = bool(page.outcomes[first])
		run.lit = active and showing
		run.figure = Plates.badge(entry) if run.lit and planning else ["", DeepUi.PAPER]
	## The head: the socket's own ring, its gem in it if it has one.
	var head_color: String = str(sockets[own]) if own >= 0 and own < sockets.size() else DeepContent.SOCKET_RAINBOW
	var head_stone: Dictionary = rail[own] if own >= 0 and rail[own] is Dictionary else {}
	var head := Control.new()
	var ring := SocketRing.new(head_color, head_stone.is_empty())
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(ring)
	if not head_stone.is_empty():
		var picture := Thumbs.GemThumb.new(head_stone, VoidMarks.POP_DISC_R * 1.4)
		picture.live_on_hover = false
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, VoidMarks.POP_DISC_R * 0.3)
		head.add_child(picture)
	var layer: Control = _riders_room()
	var pop := VoidMarks.RidersPopout.new()
	layer.add_child(pop)
	var main: Control = _socket_main(page, socket)
	var anchor_x: float = (main.global_position.x + main.size.x * 0.5 - layer.global_position.x) if main != null else layer.size.x * 0.5
	var left: float = (DeepUi.safe_left if DeepUi.phone else 16.0)
	var right: float = layer.size.x - (DeepUi.safe_right if DeepUi.phone else 16.0)
	var on: Page = page
	pop.build({"anchor": anchor_x, "bottom": _dock.global_position.y - layer.global_position.y, "left": left, "right": right,
		"head": head, "name": DeepUi.skill_name(head_stone) if not head_stone.is_empty() else DeepContent.socket_name(head_color), "count": flats.size(), "runs": runs, "page": at_page,
		"plate": func(flat: int) -> Control: return _gem_plate(on, whose, flat),
		"look": func(stone: Dictionary) -> void: Inspector.stone(stone, {"context": DeepBattle.rail_context(state, unit, flats[0])}),
		"on_page": func(turned: int) -> void: _open_riders(on, socket, turned, on.riders_auto)})
	pop.closed.connect(func() -> void: _close_riders(on))
	page.riders_pop = pop
	page.riders_socket = socket
	page.riders_auto = auto
	pop.mark_fired(page.outcomes, -1, page.spent)
	if _riders_catch != null:
		_riders_catch.visible = true
	if not _headless:
		DeepUi.pop_in(pop, 0.0, 0.94, 0.16)
		DeepAudio.play("ui_tap", {"volume": 0.3, "gap": 0.05})

func _riders_firing(page: Page, flat: int) -> void:
	## The popout follows the rail (round 1's S2, round 5's K3): a socket with riders opens as
	## its own gem fires, turns to the page a rider stands on as that rider fires, counts a run
	## down as its copies play, and closes a beat after the last.
	var whose: String = local_id if page.mine else page.id
	var unit: Dictionary = DeepBattle.player(state, whose)
	if unit.is_empty():
		return
	var place: Dictionary = DeepStone.place_of(unit, flat)
	var socket: int = int(place.socket)
	var ridden: bool = false
	var rail: Array = unit.get("rail", [])
	for index in range(rail.size()):
		var spot: Dictionary = DeepStone.place_of(unit, index)
		if int(spot.socket) == socket and int(spot.rider) >= 0 and rail[index] is Dictionary:
			ridden = true
			break
	var pop: VoidMarks.RidersPopout = page.riders_pop if page.riders_pop != null and is_instance_valid(page.riders_pop) else null
	if not ridden:
		if pop != null and page.riders_auto:
			_close_riders(page)
		return
	if pop == null or page.riders_socket != socket:
		_open_riders(page, socket, 0, true)
		pop = page.riders_pop
	if pop == null:
		return
	var wanted: int = pop.page_of(flat)
	if wanted >= 0 and wanted != pop.page:
		_open_riders(page, socket, wanted, page.riders_auto)
		pop = page.riders_pop
		if pop == null:
			return
	pop.mark_fired(page.outcomes, flat, page.spent)
	if page.riders_auto:
		page.riders_close_token += 1
		var token: int = page.riders_close_token
		var on: Page = page
		_later_do(0.9, func() -> void:
			if on.riders_close_token == token and on.riders_auto:
				_close_riders(on))

func _wake(card: Control, pitch: float, delay: float, voice: String) -> void:
	## A gem the hand would now fire, said as it lights: a small jolt and a tick in its voice.
	var held: WeakRef = weakref(card)
	_later_do(delay, func() -> void:
		var still: Control = held.get_ref() as Control
		if still == null or not still.is_inside_tree():
			return
		DeepUi.spring(still, 0.12, 4.0, 0.35)
		DeepAudio.from(still, voice, {"pitch": pitch, "volume": 0.32, "vary": 0.0, "gap": 0.0}))

func _preview_count(socket: int) -> void:
	## While the hand is chosen, a gem pointed at shows its count already worked out, over
	## its socket: the dice, what multiplies them, and what it would come to.
	if _preview != null and is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	if socket < 0 or _headless or str(state.get("phase", "")) != "planning" or Time.get_ticks_msec() < _dice_settle_at:
		return
	var entry: Dictionary = {}
	for candidate in forecast.get("sockets", []):
		if int(candidate.get("socket", -1)) == socket:
			entry = candidate
	var tally: Dictionary = entry.get("tally", {})
	if not bool(entry.get("active", false)) or not tally.has("amount"):
		return
	var whose: String = local_id if _page.mine else _page.id
	var plate := Tally.new()
	plate.color = _stone_color(whose, socket, str(entry.get("skill", "")))
	var said: String = str(DeepContent.skill(str(entry.get("skill", ""))).get("name", ""))
	if int(entry.get("fires", 1)) > 1:
		said += " · fires %d times" % int(entry.fires)
	plate.caption = said
	plate.gem_anchor = _gem_card.bind(whose, socket)
	plate.ceiling = _dock_top
	plate.keep_clear = _slab_rects
	plate.slide_clear = _tab_rects
	add_child(plate)
	plate.show_sum(tally)
	_preview = plate

func _light_dice_for(socket: int) -> void:
	## The dice a gem's trigger counted in the hand as it stands, lit while that gem is pointed
	## at; -1 (or a gem this hand leaves dark) lights none. Its count is on its plate.
	var reads: Array = []
	if socket >= 0 and str(state.get("phase", "")) == "planning" and Time.get_ticks_msec() >= _dice_settle_at:
		for entry in forecast.get("sockets", []):
			if int(entry.get("socket", -1)) == socket and bool(entry.get("active", false)):
				reads = entry.get("dice", []).map(func(d: Variant) -> String: return str(d))
	for id in _dice_views:
		var view: Variant = _dice_views[id]
		if view != null and is_instance_valid(view):
			view.set_highlight(reads.has(str(id)))

static func raised_ranks(unit: Dictionary, stone: Dictionary) -> Array:
	## What a Fire Opal, or any gem that raises another's ranks, has put on this gem for the
	## rest of the fight: [rank, amount] a rank, highest ranks first. The whole rail's buff and
	## this gem's own are one number to the player, so they are added together here.
	var own: Dictionary = unit.get("gem_buffs", {}).get(str(stone.get("id", "")), {})
	var rail: Dictionary = unit.get("rank_buff", {})
	var out: Array = []
	for rank in ["carat", "cut", "clarity"]:
		var amount: int = int(own.get(rank, 0)) + int(rail.get(rank, 0))
		if amount > 0:
			out.append([rank, amount])
	return out

func _sync_raised(unit: Dictionary, card: Control, stone: Dictionary) -> void:
	## An upgrade won mid-fight is said on the gem it was won for, not by a chip over the hud
	## that has to be hovered to be read: the stone grows to the carat it now counts as, and
	## each raised rank gets its own mark and number stacked in the corner of the socket.
	var slot: Control = card.get_node_or_null("Slot")
	var picture: Control = slot.get_node_or_null("Gem") if slot != null else null
	var marks: VBoxContainer = slot.get_node_or_null("Raised") if slot != null else null
	if picture == null or marks == null:
		return
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not bool(card.get_meta("gem_inspection_wired", false)):
		card.set_meta("gem_inspection_wired", true)
		var look_close := func() -> void:
			var target: Control = card.get_node_or_null("Slot/Gem")
			if target != null:
				Inspector.stone(target.get("stone"), {"context": target.get("context")})
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				look_close.call()
				card.accept_event())
		Tips.hold(card, look_close)
	var raised: Array = raised_ranks(unit, stone)
	## A growth gem's count of firings (Hone, Hardening) is not worn on the socket: its hover
	## plate and its close look say it (the owner, November 5; `rail_context` carries it).
	var key: String = str(raised)
	if str(marks.get_meta("key", "")) != key:
		marks.set_meta("key", key)
		DeepUi.clear(marks)
		for entry in raised:
			var plate := _raised_plate(marks)
			plate.tooltip_text = "+%d %s for the rest of this fight%s" % [int(entry[1]), str(entry[0]).capitalize(), _raised_by(unit, str(entry[0]))]
			var chip := DeepUi.hbox(plate, 2)
			chip.mouse_filter = Control.MOUSE_FILTER_PASS
			DeepUi.label(chip, "+%d" % int(entry[1]), 10, DeepUi.GOOD)
			DeepUi.icon(chip, str(entry[0]), 12, DeepUi.GOOD)
		## The stone swells for a rank raised, not for its own count going up by one.
		if not raised.is_empty() and not _headless and str(marks.get_meta("raised", "")) != str(raised):
			DeepUi.pulse(picture, 1.14, 0.3)
		marks.set_meta("raised", str(raised))
	## Weight is the one rank the eye can see, so the stone is drawn at what it now weighs.
	var carat: int = 0
	for entry in raised:
		if str(entry[0]) == "carat":
			carat = int(entry[1])
	if carat <= 0:
		picture.call("configure", stone)
		return
	var grown: Dictionary = stone.duplicate(true)
	grown.carat = int(stone.get("carat", 1)) + carat
	picture.call("configure", grown)

static func _raised_plate(marks: Control) -> PanelContainer:
	## One mark's own dark plate in the socket's corner: a grown gem reaches out under these,
	## and a bare mark on a bright facet is unreadable.
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", DeepUi.facet_ends(plate, DeepUi.flat(Color(0.03, 0.04, 0.06, 0.82), Color(DeepUi.GOOD, 0.45), 5, 2)))
	## At the top-left corner: the Void moons have the right side of the ring.
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	marks.add_child(plate)
	return plate

static func _raised_by(unit: Dictionary, rank: String) -> String:
	var named: Array = unit.get("buff_sources", {}).get(rank, [])
	var words: Array = []
	for key in named:
		words.append(str(DeepContent.skill(str(key)).get("name", key)) if str(key) != "BIRTHSTONE" else "your Birthstone")
	return "" if words.is_empty() else ", from %s" % " and ".join(words)

func _build_birthstone_card(unit: Dictionary) -> VBoxContainer:
	## The character's Birthstone at the end of the rail: its name, the stone in its own bezel
	## and its tiers, built like a socket's card. Its plate says what each tier does.
	var stone: Dictionary = DeepStone.birthstone_for(unit)
	var tint: Color = GemMesh.tint(stone) if not stone.is_empty() else DeepUi.ACCENT
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 2)
	card.alignment = BoxContainer.ALIGNMENT_BEGIN
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	## On a tile of its own, as a socket is, the bar along its top in the stone's tint.
	lay_tile(card, "BIRTHSTONE", tint, rail_tight(unit))
	card.add_theme_constant_override("separation", 0)
	card.custom_minimum_size.x = birth_width(rail_tight(unit))
	var top_gap := Control.new()
	top_gap.name = "Top"
	top_gap.custom_minimum_size = Vector2(0, RING_TOP)
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(top_gap)
	var slot := Control.new()
	slot.name = "Slot"
	slot.custom_minimum_size = Vector2(SOCKET_EDGE, SOCKET_EDGE)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(slot)
	## Its name under the stone, stepped down to fit rather than cut off: a Birthstone's name is
	## often the longest on the rail.
	name_row(card, str(stone.get("name", "Birthstone")), DockLook.PAPER, birth_width(rail_tight(unit))).name = "Name"
	var ring := SocketRing.new("BIRTHSTONE", false)
	ring.name = "Ring"
	ring.birth_tint = tint
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.add_child(ring)
	if not stone.is_empty():
		var picture := Thumbs.GemThumb.new(stone, SOCKET_EDGE - 22)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 11)
		slot.add_child(picture)
	## The figure the hand would bring it, beside its name the way a gem wears its own:
	## Resonance times the number the lit tier multiplies it by (see `_sync_birthstone`).
	_make_figure(card, slot, tint)
	## Its tiers, level with every other gem's trigger, lit as the hand would fire them
	## (`_sync_birthstone`).
	trigger_row(card).name = "Tiers"
	var on: Page = _page
	var unit_id: String = str(unit.get("id", ""))
	Tips.attach(card, func() -> Control: return _birth_plate(on, unit_id), {"tone": tint})
	return card

func _birth_plate(page: Page, unit_id: String) -> Control:
	## The Birthstone's plate: each tier, its pictograph and its words, the ones this hand
	## would fire lit.
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	if unit.is_empty() or unit.get("birthstone", {}).is_empty():
		return null
	var stone: Dictionary = DeepStone.birthstone_for(unit)
	var tint: Color = GemMesh.tint(stone) if not stone.is_empty() else DeepUi.ACCENT
	var box: VBoxContainer = Plates.plate()
	## A teammate's is theirs, not "your" (UI audit, December 9, 2026, lane I).
	var whose: String = "your Birthstone" if unit_id == local_id else "%s's Birthstone" % str(unit.get("name", "their"))
	Plates.head(box, str(stone.get("name", "Birthstone")), whose, tint.lightened(0.3))
	if not str(stone.get("text", "")).is_empty():
		DeepUi.effect_text(box, str(stone.get("text", "")), 12, DeepUi.MUTED)
	## What the stone has come to this run (a Renown's Trophies), said here and on its sheet
	## and nowhere on the dock, as a growth gem's count is.
	var kept: String = Plates.birth_count(unit)
	if not kept.is_empty():
		DeepUi.effect_text(box, kept, 12, tint.lightened(0.35))
	var planning: bool = str(state.get("phase", "")) == "planning"
	var preview: Dictionary = page.birth_outcome if not planning and not page.birth_outcome.is_empty() else page.forecast.get("birthstone", {})
	var defs: Array = unit.get("birthstone", {}).get("tiers", [])
	var previewed: Array = tier_outcomes(unit, defs, preview) if Time.get_ticks_msec() >= page.dice_settle_at else []
	Plates.section(box, "Its tiers")
	for index in range(defs.size()):
		var tier: Dictionary = defs[index]
		var active: bool = index < previewed.size() and bool(previewed[index].get("active", false))
		var penalty: bool = bool(tier.get("penalty", false))
		var row := DeepUi.hbox(box, 8)
		var tone: Color = (DeepUi.BAD if penalty else DeepUi.GOOD) if active else DeepUi.MUTED
		## Its pictograph 12 points on the phone (16 canvas pixels drew it at 8), as the gems'
		## plates draw theirs (lane I's Plates.gem).
		DiceIcons.build(row, DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0), int(DeepUi.pt(12)) if DeepUi.phone else 16, tone)
		var said := DeepUi.vbox(row, 0)
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_row := DeepUi.hbox(said, 6)
		DeepUi.label(title_row, str(tier.get("name", "")), 12, tone)
		if active:
			## A chip, not a second word run on after the name ("Rank FIRES" read as one).
			var fires: PanelContainer = DeepUi.chip(title_row, "Fires", Color("ffc247"), 9)
			fires.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		DeepUi.effect_text(said, str(tier.get("text", "")), 11, DeepUi.PAPER if active else DeepUi.MUTED)
		var reason: String = str(previewed[index].get("reason", "")) if index < previewed.size() and not active else ""
		## Its own trigger said again ("Three of a kind.") under words that begin with it says
		## nothing new; and a long reason wraps (it stood the phone's card 8 px off the screen).
		var asked: String = DeepPatterns.words(tier.get("trigger", {"kind": "always"}), 0).trim_suffix(".").to_lower()
		if not asked.is_empty() and reason.trim_suffix(".").to_lower() == asked:
			reason = ""
		if not reason.is_empty():
			DeepUi.wrap(said, reason, 10, DeepUi.DIM)
	Plates.footer(box)
	return box

func _sync_birthstone(unit: Dictionary, planning: bool, showing: bool) -> void:
	if _birthstone_card == null or not is_instance_valid(_birthstone_card):
		return
	## The forecast until the Birthstone has actually resolved this turn, then what it did.
	var preview: Dictionary = _birth_outcome if not planning and not _birth_outcome.is_empty() else forecast.get("birthstone", {})
	var defs: Array = unit.get("birthstone", {}).get("tiers", [])
	var previewed: Array = tier_outcomes(unit, defs, preview)
	## The bezel wakes for a tier worth firing; a penalty on its own (a Bust) leaves it dark.
	var rewarded: bool = false
	for index in range(mini(defs.size(), previewed.size())):
		if bool(previewed[index].get("active", false)) and not bool(defs[index].get("penalty", false)):
			rewarded = true
	var ring: SocketRing = _birthstone_card.get_node_or_null("Slot/Ring")
	if ring != null:
		ring.set_ready(rewarded and showing)
	## Its card wakes for a tier worth firing, as a gem's does.
	card_look(_birthstone_card, {"state": "awake" if rewarded and showing else "rest", "gem": ""})
	## While the hand is planned it wears what it would land, as a lit gem does: "7×9" for 7
	## Resonance thrown nine times. Only what the forecast is sure of: nothing for a Bust, or
	## once the turn is playing out.
	var fire: Label = _figure_of(_birthstone_card)
	if fire != null:
		var said: Array = Plates.birth_badge(previewed, defs) if rewarded and showing and planning else ["", DeepUi.PAPER]
		fire.visible = not str(said[0]).is_empty()
		if fire.visible:
			fire.text = str(said[0])
			DockLook.set_ink(fire, &"font_color", Color(fire.get_meta("tone", Color(said[1]).lightened(0.25))))
			fire.reset_size()
	var tiers_row: Node = _birthstone_card.get_node_or_null("Tiers")
	if tiers_row != null:
		lay_tiers(tiers_row, defs, previewed, showing)

static func tier_outcomes(unit: Dictionary, defs: Array, preview: Dictionary) -> Array:
	## Every tier as the hand reads it, for the marks under the Birthstone and its plate. The
	## rules stop landing tiers once the fight is won (`DeepBattle.resolve_birthstone`), so a
	## first tier that finishes the last creature leaves the ones after it out of the forecast
	## and the event: Vesper's Thousand Cuts on a crowned d12 left Clean Kill dark although the
	## hand had earned it. A tier left out is read off the hand here, lit when its trigger holds
	## (and no exclusive tier before it took its place); it carries no count, so nothing is
	## figured for it.
	var listed: Array = preview.get("tiers", [])
	if listed.size() >= defs.size() or listed.is_empty():
		return listed
	var out: Array = listed.duplicate()
	var exclusive: bool = false
	for index in range(listed.size()):
		if listed[index] is Dictionary and bool(listed[index].get("active", false)) and index < defs.size() and bool(defs[index].get("exclusive", false)):
			exclusive = true
	var a: Dictionary = DeepHand.analyze(unit.get("hand", []))
	var resonance: int = int(preview.get("resonance", unit.get("resonance", 0)))
	var read: Array = []
	for index in range(listed.size(), defs.size()):
		var trigger: Dictionary = defs[index].get("trigger", {"kind": "always"})
		var trig: Dictionary = DeepPatterns.evaluate(trigger, 0, a, {"resonance": resonance, "colors": DeepBattle.colors_fired(unit)})
		read.append({"name": str(defs[index].get("name", "")), "active": bool(trig.get("active", false)) and not exclusive,
			"dice": trig.get("dice", []), "counted": int(trig.get("count", 0)), "reason": str(trig.get("reason", "")), "unlanded": true})
	## A tier read off the hand gives way to one that takes its place (`eclipses`), as it would
	## have in the rules: a Flourish left out of the forecast still stands where the Fan did.
	var taken: Dictionary = {}
	for index in range(defs.size()):
		var entry: Dictionary = out[index] if index < out.size() else read[index - out.size()]
		if bool(entry.get("active", false)):
			for name in defs[index].get("eclipses", []):
				taken[str(name)] = str(defs[index].get("name", ""))
	for entry in read:
		if bool(entry.active) and taken.has(str(entry.name)):
			entry.active = false
			entry.eclipsed = true
			entry.reason = "%s takes its place." % str(taken[str(entry.name)])
	out.append_array(read)
	return out

static func name_row(card: Control, text: String, tone: Color, width: float) -> Label:
	## A stone's name in the row over its ring, NAME_ROW tall at any text size: a name the
	## text floor makes taller stands out over the row's edges instead of pushing the ring
	## down, so the ring and the Void gems fanned behind it stay at RING_TOP.
	var row := Control.new()
	row.name = "NameRow"
	row.custom_minimum_size = Vector2(width, NAME_ROW)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var said: Label
	if DeepUi.phone:
		said = DeepUi.fit_label(row, text, 12, tone, width)
	else:
		## The Poster card's name: the display face, leaning, paper edged in ink over a hard
		## shadow, stepped down until the whole name fits the card and trimmed only past the
		## text floor.
		var face: FontVariation = rail_face()
		said = DeepUi.label(row, text, 20, tone, HORIZONTAL_ALIGNMENT_CENTER)
		var fitted: int = 20
		while fitted > 12 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.readable(fitted)).x > width - 6.0:
			fitted -= 1
		DeepUi.set_text_size(said, fitted)
		said.add_theme_font_override("font", face)
		said.add_theme_color_override("font_outline_color", DockLook.INK)
		said.add_theme_constant_override("outline_size", 4)
		said.add_theme_color_override("font_shadow_color", DockLook.INK)
		said.add_theme_constant_override("shadow_offset_x", 2)
		said.add_theme_constant_override("shadow_offset_y", 2)
		said.custom_minimum_size.x = width
		said.clip_text = true
		said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if not DeepUi.headless():
			said.material = DeepUi.lean_material()
	said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	said.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	said.grow_vertical = Control.GROW_DIRECTION_BOTH
	## The phone keeps no names over the rail: the ring's color and the stone in it say whose
	## it is, and a finger held on it says the rest. The row stays, empty, for whoever reads it.
	if DeepUi.phone:
		row.visible = false
	return said

static func trigger_row(card: Control) -> Control:
	## The row between a stone and its name that its trigger is laid in (`lay_trigger`), or
	## a Birthstone's tiers (`lay_tiers`); left empty under an empty socket. It takes the
	## card's width whatever it holds: three of a Birthstone's tiers run a little wider than
	## the stone, and stand out over the gap beside it instead of pushing the rail apart.
	var row := Control.new()
	row.name = "Trigger"
	row.custom_minimum_size.y = TRIGGER_ROW
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	return row

static func _trigger_line(row: Node) -> HBoxContainer:
	## The row emptied, and one line centred in it to lay the marks in.
	DeepUi.clear(row)
	## A row a fold made taller stands its own height again.
	if row is Control and row.has_meta("folded_from"):
		(row as Control).custom_minimum_size.y = float(row.get_meta("folded_from"))
		row.remove_meta("folded_from")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	line.grow_vertical = Control.GROW_DIRECTION_BOTH
	row.add_child(line)
	return line

static func lay_trigger(row: Node, described: Dictionary, tone: Color) -> void:
	## A gem's trigger as its pictograph and few words, laid again only when it changes.
	var key: String = "%s|%s|%s|%s" % [str(described.get("mark", "")), str(described.get("need", "")), str(described.get("label", "")), tone.to_html()]
	if str(row.get_meta("key", "")) == key:
		return
	row.set_meta("key", key)
	var line: HBoxContainer = _trigger_line(row)
	_hush(DiceIcons.build(line, described, TRIGGER_EDGE, tone))
	fit_line(row, line)

static func fit_line(row: Node, line: HBoxContainer) -> void:
	## A trigger (or a Birthstone's tiers) wider than its card (the owner's hotbar review F2,
	## December 1, 2026): drawn smaller on the desk, to 72% at the least, then folded onto two
	## lines; the phone, whose text is at its floor already, folds it straight away. Never past
	## the card's edges. The card is what the row stands in: its width is the room.
	if not row is Control or line == null:
		return
	var card: Control = (row as Control).get_parent() as Control
	var room: float = float(row.get_meta("room", 0.0))
	if room <= 0.0 and card != null:
		room = card.get_combined_minimum_size().x
	room -= 4.0
	var wide: float = line.get_combined_minimum_size().x
	if room <= 0.0 or wide <= room:
		return
	var least: float = 1.0 if DeepUi.phone else 0.72
	if wide * least <= room:
		_shrink_line(line, room / wide)
		return
	if DeepUi.phone and _squeeze_line(line, room):
		return
	## Fold: the marks (a lone mark's own glyph and words) shared out over two lines.
	var source: Control = line
	var items: Array = line.get_children()
	if items.size() == 1 and items[0] is HBoxContainer and (items[0] as Node).get_child_count() > 1:
		source = items[0]
		items = source.get_children()
	if items.size() < 2:
		_shrink_line(line, maxf(least, room / wide))
		return
	var fold := VBoxContainer.new()
	fold.name = "Fold"
	fold.add_theme_constant_override("separation", 0)
	fold.alignment = BoxContainer.ALIGNMENT_CENTER
	fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var halves: Array = []
	for k in range(2):
		var half := HBoxContainer.new()
		half.alignment = BoxContainer.ALIGNMENT_CENTER
		half.add_theme_constant_override("separation", source.get_theme_constant(&"separation") if source is BoxContainer else 3)
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fold.add_child(half)
		halves.append(half)
	var total: float = 0.0
	for item in items:
		total += (item as Control).get_combined_minimum_size().x
	var run: float = 0.0
	for item in items:
		var w: float = (item as Control).get_combined_minimum_size().x
		var second: bool = run > 0.0 and run + w * 0.5 > total * 0.5
		run += w
		source.remove_child(item)
		(halves[1 if second else 0] as Node).add_child(item)
	row.remove_child(line)
	line.queue_free()
	row.add_child(fold)
	fold.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	fold.grow_horizontal = Control.GROW_DIRECTION_BOTH
	fold.grow_vertical = Control.GROW_DIRECTION_BOTH
	row.set_meta("folded_from", (row as Control).custom_minimum_size.y)
	(row as Control).custom_minimum_size.y = (row as Control).custom_minimum_size.y * 2.0
	var folded: float = 0.0
	for half in halves:
		folded = maxf(folded, (half as Control).get_combined_minimum_size().x)
	if folded > room and not DeepUi.phone:
		_shrink_line(fold, maxf(least, room / folded))

static func _squeeze_line(line: Control, room: float) -> bool:
	## The phone, before a trigger folds onto two lines (the owner's F-P3 A, December 10, 2026:
	## Bulwark's "Σ" stood over its "≤50%" as if they were two things): its words step down
	## toward the text floor and never under it, then its marks (drawings, not text) to 70%,
	## the gaps to 1 point. True when the line now fits in `room`.
	var labels: Array = line.find_children("*", "Label", true, false)
	var marks: Array = line.find_children("*", "TextureRect", true, false)
	var boxes: Array = [line] + line.find_children("*", "BoxContainer", true, false)
	var floor_px: int = DeepUi.min_text()
	for _step in range(6):
		if line.get_combined_minimum_size().x <= room:
			return true
		var moved: bool = false
		for said in labels:
			var px: int = (said as Label).get_theme_font_size(&"font_size")
			if px > floor_px:
				(said as Label).add_theme_font_size_override(&"font_size", maxi(floor_px, px - 2))
				moved = true
		if moved:
			continue
		for box in boxes:
			if box is BoxContainer and (box as BoxContainer).get_theme_constant(&"separation") > int(DeepUi.pt(1)):
				(box as BoxContainer).add_theme_constant_override("separation", int(DeepUi.pt(1)))
		for mark in marks:
			var edge: Vector2 = (mark as Control).custom_minimum_size
			if not (mark as Control).has_meta("edge_was"):
				(mark as Control).set_meta("edge_was", edge)
			var was: Vector2 = (mark as Control).get_meta("edge_was")
			(mark as Control).custom_minimum_size = (edge * 0.9).max(was * 0.7)
	return line.get_combined_minimum_size().x <= room

static func _shrink_line(line: Control, share: float) -> void:
	## A line drawn smaller about its own middle.
	var at: Vector2 = line.get_combined_minimum_size()
	line.pivot_offset = at * 0.5
	line.scale = Vector2.ONE * clampf(share, 0.5, 1.0)

func _trigger_moved(unit_id: String, socket: int, stone: Dictionary, described: Dictionary, entry: Dictionary, held_dark: bool, planning: bool) -> int:
	## +1 while a gem's trigger mark stands on a looser rung than it did (a Cut raised), -1 on a
	## tighter one (Dulled), 0 when it has not moved. Flagged from the moment it moves until the
	## next turn starts; a move seen while the turn plays out stays through the next turn's
	## planning, where it is read. A socket under rubble or fog says nothing about its rung.
	var turn: int = int(state.get("turn", 0))
	var memo: String = "%s|%d|%s" % [unit_id, socket, str(stone.get("id", ""))]
	if not entry.is_empty() and not held_dark and entry.has("cut_step"):
		var mark: String = "%s|%s|%s" % [str(described.get("mark", "")), str(described.get("need", "")), str(described.get("label", ""))]
		var cut: int = int(entry.get("cut_step", 0))
		var seen: Dictionary = _trigger_seen.get(memo, {})
		if not seen.is_empty() and str(seen.mark) != mark and int(seen.cut) != cut:
			_trigger_flags[memo] = {"dir": signi(cut - int(seen.cut)), "until": turn + (0 if planning else 1)}
		_trigger_seen[memo] = {"mark": mark, "cut": cut}
	var flag: Dictionary = _trigger_flags.get(memo, {})
	if flag.is_empty() or turn > int(flag.until):
		return 0
	return int(flag.dir)

static func flag_trigger(row: Node, dir: int) -> void:
	## Lays (or takes away) the tint and the ▲ / ▼ of a trigger mark that moved (`TriggerMove`).
	var moved: TriggerMove = row.get_node_or_null("Moved")
	if dir == 0:
		if moved != null:
			moved.name = "MovedGone"
			moved.queue_free()
		return
	if moved == null:
		moved = TriggerMove.new()
		row.add_child(moved)
		row.move_child(moved, 0)
	moved.set_dir(dir)

class TriggerMove extends Control:
	## A trigger mark that moved this turn (F3, November 13, 2026): a tint behind the mark, green
	## for a looser rung and red for a tighter one, and a small ▲ or ▼ beside it. Drawn round the
	## mark's own line, laid under it in the trigger row; it takes no pointer.
	var dir: int = 0

	func _init() -> void:
		name = "Moved"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_dir(to: int) -> void:
		dir = to
		queue_redraw()
		## The line it is drawn round is laid out a frame later.
		if is_inside_tree() and not get_tree().process_frame.is_connected(queue_redraw):
			get_tree().process_frame.connect(queue_redraw, CONNECT_ONE_SHOT)

	func _draw() -> void:
		var line: Control = null
		for child in get_parent().get_children():
			if child is HBoxContainer:
				line = child
		if line == null or dir == 0 or line.size.x <= 0.0:
			return
		var tone: Color = DeepUi.GOOD if dir > 0 else DeepUi.BAD
		var pad: float = maxf(2.0, line.size.y * 0.14)
		var back := Rect2(line.position - Vector2(pad * 2.0, pad), line.size + Vector2(pad * 4.0, pad * 2.0))
		var box := StyleBoxFlat.new()
		box.bg_color = Color(tone, 0.2)
		box.border_color = Color(tone, 0.75)
		box.set_border_width_all(1)
		box.set_corner_radius_all(int(back.size.y * 0.5))
		box.anti_aliasing = true
		draw_style_box(box, back)
		## The arrow just past the tint's right end, as tall as half the mark.
		var tall: float = maxf(5.0, back.size.y * 0.42)
		var x: float = back.end.x + 2.0
		var mid: float = back.get_center().y
		var points: PackedVector2Array
		if dir > 0:
			points = PackedVector2Array([Vector2(x, mid + tall * 0.5), Vector2(x + tall, mid + tall * 0.5), Vector2(x + tall * 0.5, mid - tall * 0.5)])
		else:
			points = PackedVector2Array([Vector2(x, mid - tall * 0.5), Vector2(x + tall, mid - tall * 0.5), Vector2(x + tall * 0.5, mid + tall * 0.5)])
		draw_colored_polygon(points, tone.lightened(0.15))

static func _hush(node: Node) -> void:
	## A mark in the dock says nothing on hover of its own: the pointer goes through it to the
	## card, whose plate says it all (an instant plain tooltip would stand on top of it).
	if node is Control:
		(node as Control).tooltip_text = ""
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_hush(child)

static func lay_tiers(tiers_row: Node, defs: Array, previewed: Array, showing: bool) -> void:
	## A Birthstone's tiers in the row under it: tiers that count more of one die are five
	## dice, lit for every die a firing tier counted (the whole set, every crown), never fewer
	## than that tier needs; any other tier is its own pictograph beside them.
	##
	## Tiers that ask for more of one number (a longer run, a lower total) are that number's
	## mark and their numbers in a row, each lit as the hand reaches it: "3 4 5" for an Encore,
	## "16 12 9" for a Nocturne, a Blackjack's "17 21 22+" with the Bust in red.
	var die: String = DiceIcons.ladder_die(defs)
	var numbers: String = DiceIcons.ladder_numbers(defs)
	var lit: int = 0
	var key: String = ""
	var fires: Array = []
	for index in range(defs.size()):
		var active: bool = index < previewed.size() and bool(previewed[index].get("active", false)) and showing
		key += "1" if active else "0"
		fires.append(active)
		if active:
			lit = maxi(lit, DiceIcons.ladder_lit(defs[index], die, previewed[index]))
	## A Bust has no mark of its own: it is the dice that did not come, so it turns them red.
	var bust: int = DiceIcons.ladder_penalty(defs, die)
	var busted: bool = bust >= 0 and bust < previewed.size() and bool(previewed[bust].get("active", false)) and showing
	key += "|%d|%s|%s|%s" % [lit, "bust" if busted else "", die, numbers]
	if str(tiers_row.get_meta("key", "")) == key:
		return
	tiers_row.set_meta("key", key)
	var line: HBoxContainer = _trigger_line(tiers_row)
	## Six patches are a mark wider than five dice: drawn a little smaller, they take the same room.
	var ladder_edge: float = 14.0 * 5.0 / float(DiceIcons.ladder_span(die))
	if not die.is_empty():
		DiceIcons.build_ladder(line, defs, die, lit, ladder_edge, DeepUi.GOOD, DeepUi.BAD if busted else DeepUi.DIM)
	var numbered: bool = false
	for index in range(defs.size()):
		var tier: Dictionary = defs[index]
		if DiceIcons.ladder_rung(tier, die) > 0 or index == bust:
			continue
		if not DiceIcons.ladder_number(tier, numbers).is_empty():
			if not numbered:
				numbered = true
				DiceIcons.build_numbers(line, defs, numbers, fires, TRIGGER_EDGE, DeepUi.GOOD, DeepUi.DIM, DeepUi.BAD)
			continue
		var lit_tone: Color = DeepUi.BAD if bool(tier.get("penalty", false)) else DeepUi.GOOD
		DiceIcons.build(line, DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0), TRIGGER_EDGE, lit_tone if key[index] == "1" else DeepUi.DIM)
	## The Birthstone's plate names every tier, and why one stayed dark.
	_hush(line)
	fit_line(tiers_row, line)

## A socket's ring: its own file since December 2, 2026 (the workshop draws it too).
const SocketRing = preload("res://view/battle/socket_ring.gd")

func _sync_phantoms(unit: Dictionary) -> void:
	## A Refract's phantoms (copies of a die that count for every gem after it this turn) and a
	## Tumble's thrown dice are not the player's to reroll, so they hang over the tray in a row
	## of their own (view/battle/void_marks.gd, PhantomRow): bare Hollow dice in hand order, each
	## tied to the die it copies, a thrown die leftmost with a line to the gem that threw it,
	## stacks with a ×N tag once they no longer fit. The die's plate names each one.
	var row: VoidMarks.PhantomRow = _page.phantom_row
	if row == null or not is_instance_valid(row):
		return
	var ghosts: Array = unit.get("hand", []).filter(func(r: Dictionary) -> bool: return bool(r.get("phantom", false)))
	var by_id: Dictionary = {}
	for die in unit.get("dice", []):
		by_id[str(die.get("id", ""))] = die
	_place_phantom_row(_page)
	row.lay(ghosts, by_id, _page.phantom_arriving, _page.phantom_from)
	_page.phantom_arriving = []
	_phantom_views = row.items
	row.visible = _is_shown(local_id if _page.mine else _page.id) and not row.entries.is_empty()
	if _phantom_box != null:
		_phantom_box.visible = false

func _over_showing(page: Page) -> bool:
	## Whether the line over the dice has anything to say on this page right now.
	if page == null or page.over_row == null or not is_instance_valid(page.over_row):
		return false
	for said in [page.hint, page.face_chip]:
		if said != null and is_instance_valid(said) and (said as Label).visible and not (said as Label).text.is_empty():
			return true
	return false

func _place_over(page: Page) -> void:
	## The line over the dice stands on the dock's top line: its tabs' feet on the gold edge.
	if page == null or page.over_row == null or page.over_host == null or _dock == null or not is_instance_valid(page.over_row):
		return
	var over: Control = page.over_row
	## An empty label takes no tab.
	for said in [page.hint, page.face_chip]:
		if said != null and is_instance_valid(said) and (said as Label).text.is_empty() and (said as Label).visible:
			(said as Label).visible = false
		elif said != null and is_instance_valid(said) and not (said as Label).text.is_empty() and not (said as Label).visible and said == page.hint:
			(said as Label).visible = true
	var foot: float = _dock.get_global_rect().position.y + (DeepUi.pt(1) if DeepUi.phone else 2.0) - page.over_host.global_position.y
	if not is_equal_approx(over.offset_bottom, foot):
		over.offset_bottom = foot
		over.offset_top = foot - over.get_combined_minimum_size().y

func _place_phantom_row(page: Page) -> void:
	## The row knows where the tray's dice are and where the dock begins; the screen's edges
	## (the phone's safe ones) bound the plate its "+N" opens.
	var row: VoidMarks.PhantomRow = page.phantom_row
	if row == null or not is_instance_valid(row) or page.tray_box == null or not is_instance_valid(page.tray_box) or _dock == null or _hud == null:
		return
	var left: float = _hud.global_position.x + (DeepUi.safe_left if DeepUi.phone else 16.0) - row.global_position.x
	var right: float = _hud.global_position.x + _hud.size.x - (DeepUi.safe_right if DeepUi.phone else 16.0) - row.global_position.x
	## The phantoms stand over the tabs of the line over the dice, never under its words.
	var top: float = _dock.get_global_rect().position.y
	if _over_showing(page):
		top = minf(top, page.over_row.get_global_rect().position.y - (DeepUi.pt(2) if DeepUi.phone else 4.0))
	row.set_geometry(page.tray_box.get_global_rect(), top, Vector2(left, right))

func _die_plate(page: Page, owner_id: String, die_id: String, mine: bool) -> Control:
	## The plate over a die in the tray: what it is, its faces with the one it shows lit, what
	## is cut into it, the phantoms behind it, and what this turn has done to it.
	var unit: Dictionary = DeepBattle.player(state, owner_id)
	var die: Dictionary = {}
	for candidate in unit.get("dice", []):
		if str(candidate.get("id", "")) == die_id:
			die = candidate
	if die.is_empty():
		return null
	var roll: Dictionary = {}
	var ghosts: Array = []
	for candidate in unit.get("hand", []):
		if str(candidate.get("die_id", "")) == die_id:
			roll = candidate
		elif bool(candidate.get("phantom", false)) and str(candidate.get("source_id", str(candidate.get("die_id", "")).split("_ph")[0])) == die_id:
			ghosts.append(candidate)
	var opts: Dictionary = {}
	if not ghosts.is_empty():
		opts.phantoms = ghosts
	if bool(roll.get("locked", false)):
		opts.note = "Locked: it came up as it did last turn and cannot be rerolled."
		opts.note_glyph = "lock"
		opts.note_tone = DeepUi.BAD
	elif bool(roll.get("lock_next", false)):
		opts.note = "It will come up next turn exactly as it shows now."
		opts.note_glyph = "lock"
		opts.note_tone = DeepUi.BAD
	elif bool(roll.get("bonus", false)):
		opts.note = "A Hot Streak's die, lent for this turn."
		opts.note_glyph = "flame"
		opts.note_tone = DeepUi.ORE
	elif bool(roll.get("flipped", false)):
		opts.note = "Turned over by Sleight this turn."
		opts.note_glyph = "flip"
	## A Birthstone's own mark on this die (Vesper's ring and "×12") says what it is (X13).
	var marked: String = page.act.die_note(die_id) if page != null and page.act != null and is_instance_valid(page.act) else ""
	if not marked.is_empty():
		opts.note = marked if str(opts.get("note", "")).is_empty() else "%s %s" % [str(opts.note), marked]
		if not opts.has("note_glyph"):
			opts.note_glyph = "crown"
			opts.note_tone = DeepUi.ACCENT
	## An exploding face that went off adds itself up here: the die shows the last throw's face
	## and wears the count in a gold capsule (P5, November 21, 2026).
	var thrown: Array = roll.get("chain", []) if str(roll.get("kind", "plain")) == "exploding" else []
	if not thrown.is_empty():
		var parts: Array = [str(int(roll.get("base", 0)))]
		var summed: int = int(roll.get("base", 0))
		for extra in thrown:
			parts.append(str(int(extra.get("value", 0))))
			summed += int(extra.get("value", 0))
		var counted: int = int(roll.get("value", summed))
		var sum_line: String = ("It went off: %s = %d." if summed == counted else "It went off: %s, counted as %d.") % [" + ".join(parts), counted]
		opts.note = sum_line if str(opts.get("note", "")).is_empty() else "%s %s" % [str(opts.note), sum_line]
		if not opts.has("note_glyph"):
			opts.note_glyph = "spark"
			opts.note_tone = DeepUi.ACCENT
	if mine:
		var sleight: bool = str(unit.get("passive", {}).get("kind", "")) == "free_flip"
		if DeepBattle.all_or_nothing(unit):
			opts.footer = "Reroll throws every die · Right-click · everything"
		elif sleight:
			opts.footer = "Click · pick it · Hold · turn it over · everything from its plate" if DisplayServer.is_touchscreen_available() else "Click · pick it · Right-click or hold · turn it over · Shift+right-click · everything"
		else:
			opts.footer = "Click · pick it for a reroll · Right-click · everything"
	else:
		opts.footer = Plates.FOOTER
	return Plates.die(die, roll, opts)

func _sync_tray(unit: Dictionary, planning: bool) -> void:
	## The reader's own dice are theirs to pick; anyone else's are only to look at.
	var mine: bool = _page.mine
	var owner_id: String = str(unit.get("id", ""))
	var on: Page = _page
	var hand: Array = unit.get("hand", [])
	var by_id: Dictionary = {}
	for die in unit.get("dice", []):
		by_id[str(die.id)] = die
	var wanted: Array = []
	for roll in hand:
		if bool(roll.get("phantom", false)):
			continue
		wanted.append(str(roll.die_id))
	if _dice_views.keys() != wanted:
		DeepUi.clear(_tray_box)
		_dice_views.clear()
		## The fans behind the old dice went with them.
		_phantom_key = ""
		_phantom_views.clear()
		var index: int = 0
		for id in wanted:
			index += 1
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(DIE_EDGE, DIE_EDGE + DIE_WORDS)
			holder.mouse_filter = Control.MOUSE_FILTER_PASS
			_tray_box.add_child(holder)
			var view := DiceView.new()
			view.tilt = true
			if DeepUi.phone:
				view.fill = PHONE_DIE_FILL
			view.position = Vector2.ZERO
			view.size = Vector2(DIE_EDGE, DIE_EDGE)
			view.custom_minimum_size = Vector2(DIE_EDGE, DIE_EDGE)
			view.hush = 1.0 if mine else 0.6
			holder.add_child(view)
			var value := DeepUi.label(holder, "", 13, DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			value.position = Vector2(0, DIE_EDGE)
			value.size = Vector2(DIE_EDGE, DIE_WORDS)
			value.name = "Value"
			## An exploding face is added up as the die lands on each throw, not all at once.
			view.chain_stepped.connect(func(total: int) -> void:
				if is_instance_valid(value):
					value.text = DiceIcons.face_text(total, "exploding").strip_edges()
					if not _headless:
						DeepUi.pulse(value, 1.25, 0.2))
			var hit := Button.new()
			hit.name = "Hit"
			hit.flat = true
			hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for style in ["normal", "hover", "pressed", "focus", "disabled"]:
				hit.add_theme_stylebox_override(style, StyleBoxEmpty.new())
			if mine:
				hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				## A finger held on the die reads it (its card, or its close look); only a tap picks
				## it. The lift that ends a hold is not a pick (December 5, 2026: holding a die to
				## read it also picked it for the reroll).
				hit.pressed.connect(func() -> void:
					if not Tips.held(hit):
						_toggle_die(id))
			## Under the pointer a die lifts 2 px over 80 ms, and settles back as it leaves; a
			## chosen die is already up on its spring and stays there.
			hit.mouse_entered.connect(func() -> void:
				view.set_highlight(true)
				_show_ghost(id, true)
				if mine and not bool(view.get_meta("chosen", false)) and not _headless:
					view.create_tween().tween_property(view, "position:y", -2.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT))
			hit.mouse_exited.connect(func() -> void:
				view.set_highlight(false)
				_show_ghost(id, false)
				if mine and not bool(view.get_meta("chosen", false)) and not _headless:
					view.create_tween().tween_property(view, "position:y", 0.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT))
			Tips.attach(hit, func() -> Control: return _die_plate(on, owner_id, id, mine), {"tone": DiceIcons.die_palette(by_id.get(id, {})).body})
			## A right-click turns a die over while Puck has a Sleight to spend; with Shift held, or
			## for anyone else, it opens the die.
			hit.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					if mine and not event.shift_pressed and _can_turn(id):
						_turn_die(id)
					else:
						_inspect_die(id, owner_id)
					hit.accept_event())
			## A finger held on the die opens it, unless the hold is Puck's Sleight turning it over.
			Tips.hold(hit, func() -> Variant:
				if mine and _can_turn(id):
					return true
				_inspect_die(id, owner_id)
				return true)
			if mine:
				hit.button_down.connect(_press_start.bind(id))
				hit.button_up.connect(_press_end.bind(id))
			holder.add_child(hit)
			_dice_views[id] = view
		_page.ghost_key = ""
		## The tray keeps a seat for every die the player owns, so a die taken away (a Collapse)
		## leaves the rest centred in the same room and Reroll and Lock in stay where they were.
		var seats: int = maxi(wanted.size(), unit.get("dice", []).size())
		## (The gap the tray really lays them with: a stale 8 here kept 48 pixels of the dock's
		## row empty and stood the fight's dice 24 pixels left of the run dock's.)
		var gap: float = 2.0 if rail_tight(unit) else TRAY_GAP
		_tray_box.custom_minimum_size.x = float(seats) * DIE_EDGE + float(maxi(0, seats - 1)) * gap
	## The phantoms stand behind the dice they copy, so they are laid once the dice are.
	_sync_phantoms(unit)
	for roll in hand:
		var id: String = str(roll.die_id)
		if not _dice_views.has(id):
			continue
		var view: DiceView = _dice_views[id]
		var tagged: Dictionary = roll.duplicate(true)
		tagged.turn_tag = str(state.get("turn", 0))
		## A die a gem changed this turn turns over onto the face it now shows (F2).
		var rewrite: Dictionary = _rewritten.get("%s|%s" % [owner_id, id], {})
		if not rewrite.is_empty() and (int(rewrite.turn) != int(state.get("turn", 0)) or int(rewrite.value) != int(roll.get("value", -1))):
			rewrite = {}
		if not rewrite.is_empty():
			tagged.flipped = true
		var can_select: bool = mine and planning and not bool(unit.get("locked", false)) and not bool(roll.get("locked", false))
		var chosen: bool = selected.has(id) and can_select
		## What the die showed before this sync, for the face tile that comes off a cut die.
		if int(view.roll.get("value", -1)) != int(roll.get("value", -1)) or str(view.roll.get("kind", "plain")) != str(roll.get("kind", "plain")):
			view.get_parent().set_meta("prev_value", int(view.roll.get("value", 0)))
		view.configure(by_id.get(id, {"shape": roll.shape, "material": str(roll.get("material", "")), "faces": []}), tagged, chosen, false, DeepUi.ACCENT)
		## Chosen, a die lifts on a spring (docs/UI_REDO.md, R1), a little higher since F7 (Nov 13
		## 2026: 8 px on a desk die) so a picked die stands up off the row; at rest it sits flat.
		view.set_meta("chosen", chosen)
		var lift: float = -maxf(5.0, DIE_EDGE * 0.08) if chosen else 0.0
		if not is_equal_approx(view.position.y, lift) and not _headless:
			var tween := view.create_tween()
			tween.tween_property(view, "position:y", lift, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif _headless:
			view.position.y = lift
		var value: Label = view.get_parent().get_node("Value")
		## The die itself shows its number; only what the number cannot say goes under it.
		var words: String = ""
		if str(roll.get("kind", "plain")) != "plain":
			var added_up: int = view.running_total()
			words = DiceIcons.face_text(added_up if added_up >= 0 else int(roll.value), str(roll.get("kind", "plain"))).strip_edges()
		if bool(roll.get("locked", false)):
			words += "  ⌂"
		if bool(roll.get("flipped", false)):
			words += "  ⇅"
		if bool(roll.get("loaded", false)):
			words += "  ↻"
		var lent: bool = bool(roll.get("bonus", false))
		if lent:
			words = "bonus  " + words
		value.text = words.strip_edges()
		## A plate up over this die says what it shows now (a reroll under a resting pointer, a
		## new turn's throw), not what it showed when the pointer arrived.
		var hit_node: Control = view.get_parent().get_node_or_null("Hit")
		var face_key: String = "%s|%d|%d|%s" % [str(state.get("turn", 0)), int(roll.get("face", -1)), int(roll.get("value", 0)), str(bool(roll.get("locked", false)))]
		if hit_node != null and str(hit_node.get_meta("face_key", "")) != face_key:
			hit_node.set_meta("face_key", face_key)
			Tips.refresh(hit_node)
		DockLook.set_ink(value, &"font_color", DeepUi.ACCENT if chosen else (DeepUi.ORE if lent else DeepUi.MUTED))
		_bonus_rim(view.get_parent(), lent)
		_parity_rim(view.get_parent(), roll, unit)
		_sync_die_marks(view.get_parent(), view, roll, unit)
		_rewrite_badge(view.get_parent(), rewrite, int(roll.get("value", 0)))
	_sync_ghost_seats(unit)
	_sync_water(unit)
	## A hand locked in while the rest of the party still chooses settles back a shade: these
	## dice are final. They come up bright again for the turn to count them.
	var settled: Color = Color(0.74, 0.76, 0.86) if planning and bool(unit.get("locked", false)) else Color.WHITE
	if not _tray_box.has_meta("tone") or Color(_tray_box.get_meta("tone")) != settled:
		var was_set: bool = _tray_box.has_meta("tone")
		_tray_box.set_meta("tone", settled)
		if _headless or not was_set or not _tray_box.is_inside_tree():
			_tray_box.modulate = settled
		else:
			_tray_box.create_tween().tween_property(_tray_box, "modulate", settled, 0.25).set_trans(Tween.TRANS_SINE)

func _sync_plates(only: String = "") -> void:
	## Every creature's plate, or with `only` just that one creature's (a blow landing on it).
	var present: Dictionary = {}
	var target_id: String = str(me().get("target", ""))
	var preview: int = int(forecast.get("totals", {}).get("damage", 0)) if str(state.get("phase", "")) == "planning" else 0
	## The creature acting now, if one is: its plate is lit and the rest step back.
	var acting: String = ""
	if str(state.get("phase", "")) == "resolving":
		for foe in state.get("enemies", []):
			if bool(foe.get("acting", false)) and int(foe.get("hp", 0)) > 0:
				acting = str(foe.id)
				break
	for truth in state.get("enemies", []):
		if not only.is_empty() and str(truth.get("id", "")) != only:
			continue
		## As its plate should read: health a count has not landed yet is still on it.
		var foe: Dictionary = _shown(truth)
		var id: String = str(foe.id)
		present[id] = true
		var plate: Plate = _plates.get(id, null)
		if int(foe.hp) <= 0:
			if plate != null and is_instance_valid(plate) and not plate.fading:
				## The killing blow goes on the tag first, so its bar is seen to run empty
				## before it fades (the tag waits on that).
				plate.update(foe, state, false, 0)
				var dead: Plate = plate
				plate.fade(func() -> void:
					if _plates.get(id, null) == dead:
						_plates.erase(id))
			continue
		if plate == null or not is_instance_valid(plate) or plate.fading:
			if plate != null and is_instance_valid(plate):
				plate.queue_free()
			plate = Plate.new()
			plate.pressed.connect(func() -> void: _target(id))
			plate.inspect.connect(func() -> void: _inspect_creature(id, ""))
			plate.struck.connect(_creature_struck)
			plate.hovered.connect(func(on: bool) -> void:
				if on:
					_hover_creature(id)
				elif _hovered_creature == id:
					_hover_creature(""))
			## Unseen until it is first placed at its creature's feet (`_process`), rather than
			## standing a frame in the corner over the room's name.
			plate.visible = false
			_plates_layer.add_child(plate)
			_plates[id] = plate
			DeepUi.pop_in(plate, 0.4)
		plate.update(foe, state, target_id == id, preview if target_id == id else 0, _aimers_of(id))
		plate.set_spot(acting == id, not acting.is_empty() and acting != id)
		plate.set_looked(id == _hovered_creature and id != target_id)
		_dress(_creature(id), foe)
	if not only.is_empty():
		return
	for id in _plates.keys():
		if not present.has(id):
			if is_instance_valid(_plates[id]):
				_plates[id].queue_free()
			_plates.erase(id)
	_sync_tag_shrink()

func _sync_tag_shrink() -> void:
	## The phone's target, while the ledger reads it open, shows its tag as its bar alone with a
	## lit edge (F3): the ledger keeps the words. Back to its slim tag when the ledger is folded
	## or reads another creature.
	if not DeepUi.phone:
		return
	var target_id: String = str(me().get("target", ""))
	var reading: String = _enemy_panel.enemy_id if _enemy_panel != null and _enemy_panel.visible and not _enemy_panel.folded else ""
	for id in _plates:
		var tag: Variant = _plates[id]
		if tag is Plate and is_instance_valid(tag) and not (tag as Plate).fading:
			(tag as Plate).set_bar_only(str(id) == target_id and str(id) == reading)

func _aimers_of(id: String) -> Array:
	## The rest of the party aiming at this creature, for its tag (lane foes, November 27, 2026):
	## [{name, color}] in seat order. Nobody but the reader in a fight alone; a downed player aims
	## at nothing.
	var out: Array = []
	if not _party():
		return out
	for member in state.get("players", []):
		var who: String = str(member.get("id", ""))
		if who == local_id or bool(member.get("downed", false)) or str(member.get("target", "")) != id:
			continue
		out.append({"name": str(member.get("name", "")), "color": _seat_color(who)})
	return out

func _creature_struck(share: float) -> void:
	## A blow took half a creature's health or more in one go (its tag's impact frames): the
	## frame kicks with it, the colour splitting and the picture smearing toward the middle.
	if _headless or _screen_fx == null or share < Plate.HEAVY_SHARE:
		return
	_screen_fx.kick(0.5 + minf(share, 1.0))

func _soak(hit: Dictionary, creature: CrystalCreature, ratio: float) -> void:
	## A blow block took part of, counted at the health bar: what came in, the block flying
	## off the shield to meet it, and what was left to bleed, each landing on its own bar.
	var absorbed: int = int(hit.get("absorbed", 0))
	var loss: int = int(hit.get("hp_loss", 0))
	var plate := Tally.new()
	plate.gem_anchor = func() -> Control: return _vital_anchor(local_id)
	plate.ceiling = _dock_top
	plate.rumbles = true
	plate.shield = func() -> Control: return _shown_anchor(_status_row if _status_row.get_child_count() > 0 else _hp_bar)
	plate.on_soaked = func(block: int) -> void:
		_land_vitals(local_id, 0, block)
		DeepAudio.play("block", {"volume": 0.7, "gap": 0.0})
		_burst(self, _center_of(_hp_bar), DeepUi.BLOCK, 14, 120.0, 0.45)
	var tint: Color = creature.tint if creature != null and is_instance_valid(creature) else DeepUi.BAD
	## The move's way of moving, read now: the count lands after the move has let go of it.
	var anim: String = str(_move_anims.get(_acting_id, "")) if not _acting_id.is_empty() else ""
	plate.on_bled = func(hp: int) -> void:
		_land_vitals(local_id, hp, 0)
		if hp <= 0:
			_float_at(_hp_bar, "Blocked", DeepUi.BLOCK, 24)
			return
		DeepAudio.thud()
		_screen_fx.wound(0.45 + ratio * 2.0)
		_screen_fx.kick(0.4 + ratio * 2.0)
		_screen_fx.blink(Color(1.0, 0.2, 0.15), 0.12 + ratio * 0.3)
		_slash(tint, anim)
		if _is_shown(local_id) and _local_page.block != null:
			_local_page.block.jolt(ratio)
			_local_page.hp_bar.take_hit(hp, int(me().get("hp", 0)), ratio)
		else:
			_float_at(_hp_bar, "−" + DeepUi.number(hp), DeepUi.BAD, 26 + mini(20, hp))
	add_child(plate)
	plate.soak(absorbed + loss, absorbed, loss, _soak_pace)

## Where the ledger stands from the top of the room: under the fight's title row on the left,
## beside it on the right (the mockup's 96 against the row's 90).
const LEDGER_TOP: float = 74.0
## The title row's top: the desk's in canvas pixels, the phone's in points.
const TITLE_TOP: float = 18.0
const TITLE_TOP_PHONE_PT: float = 4.0

func _info_pill(parent: Node, glyph: String, words: String, ink: Color) -> PanelContainer:
	## One of the title row's pills (the mockup's `info`): an ink plate leaning its ends, a mark
	## and bold words in `ink`. Its first child is the row, the words a Label named "Word".
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style: StyleBox = DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, DeepUi.pt(3.0) if DeepUi.phone else 6.0, 0.0)
	style.content_margin_left = DeepUi.pt(7.0) if DeepUi.phone else 14.0
	style.content_margin_right = DeepUi.pt(7.0) if DeepUi.phone else 14.0
	style.content_margin_top = DeepUi.pt(3.0) if DeepUi.phone else 7.0
	style.content_margin_bottom = DeepUi.pt(3.0) if DeepUi.phone else 7.0
	pill.add_theme_stylebox_override("panel", style)
	parent.add_child(pill)
	var row := DeepUi.hbox(pill, int(DeepUi.pt(4)) if DeepUi.phone else 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := DeepUi.icon(row, glyph, DeepUi.glyph_px(11) if DeepUi.phone else 16.0, ink)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var said := DeepUi.label(row, words, 11 if DeepUi.phone else 15, ink)
	said.name = "Word"
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pill

func _turn_card() -> Control:
	## What a finger held on the phone's turn chip reads (F5): the turn, the creatures still
	## standing and the kind of room.
	var turn: String = (_turn_pill.get_child(0).get_node("Word") as Label).text
	var lines: Array = [(_foes_pill.get_child(0).get_node("Word") as Label).text]
	if not _biome_label.text.is_empty():
		lines.append(_biome_label.text if _biome_meaning.is_empty() else "%s: %s" % [_biome_label.text, _biome_meaning])
	if not _depth_label.text.is_empty():
		lines.append(_depth_label.text)
	return Plates.words(turn, "\n".join(lines), "", DeepUi.PAPER)

static func room_title(mine: String, depth: int, kind: String, boss: bool) -> String:
	## A fight's room as its title row names it ("The Upper Galleries · Warden's Hall"): the
	## phone's run strip says it in its place line (F5).
	var name: String = str(Biomes.for_depth(mine, maxi(1, depth), kind).get("name", ""))
	return name.replace("Warden's Hall", "The Final Hall") if boss else name

func _title_bottom() -> float:
	## Where the title row ends, in this screen's own coordinates.
	if _place_box == null:
		return LEDGER_TOP
	return _place_box.position.y + _place_box.get_combined_minimum_size().y

func _sync_enemy_panel() -> void:
	## The ledger is always open on someone: the creature acting, else the one under the
	## pointer, else the player's target.
	if _enemy_panel == null:
		return
	if state.is_empty() or str(state.get("phase", "")) == "over":
		_enemy_panel.reset()
		## The next fight opens its ledger on its first turn (L4).
		_ledger_turn_seen = -1
		_sync_tag_shrink()
		return
	var who: String = "target"
	var id: String = str(me().get("target", ""))
	if DeepUi.phone:
		## The phone's folded ledger (L4) opens again on a fight's first turn and when the target
		## changes; between those it stays as the player left it.
		var turn: int = int(state.get("turn", 1))
		if (turn <= 1 and _ledger_turn_seen != 1) or id != _ledger_target_seen:
			_enemy_panel.set_folded(false, true)
		_ledger_turn_seen = turn
		_ledger_target_seen = id
	if not _hovered_creature.is_empty():
		id = _hovered_creature
		who = "looking" if _hovered_creature != str(me().get("target", "")) else "target"
	for foe in state.get("enemies", []):
		if bool(foe.get("acting", false)) and int(foe.hp) > 0:
			id = str(foe.id)
			who = "acting"
			break
	var foe: Dictionary = _shown(DeepBattle.enemy(state, id))
	if foe.is_empty() or int(foe.get("hp", 0)) <= 0:
		## A target that has just fallen hands the ledger to whoever is still standing.
		var living: Array = DeepBattle.living(state.get("enemies", []))
		if living.is_empty():
			_enemy_panel.reset()
			_sync_tag_shrink()
			return
		foe = _shown(living[0])
		who = "target"
	_enemy_panel.max_height = _ledger_room()
	_enemy_panel.show_foe(foe, state, who, _lit_move if str(foe.get("id", "")) == _enemy_roll_id else "")
	_position_enemy_panel()
	_sync_tag_shrink()

## The fight's turn and the target the phone's ledger last opened for (L4).
var _ledger_turn_seen: int = -1
var _ledger_target_seen: String = ""

func _ledger_folded(_on: bool) -> void:
	## The player folded or opened the phone's ledger (L4): the target's tag follows (F3), and
	## the ledger stands again at its new size.
	_sync_tag_shrink()
	_position_enemy_panel()

func _ledger_room() -> float:
	## How tall the ledger may stand: from under the fight's name to just over the dock and the
	## party's chips. It may stand over the creatures on its side of the room and their tags
	## (the owner, October 30): it is always on the side away from the one it reads, so pointing
	## at one it covers sends it across. In steps of ten, so the dock growing a little does not
	## have it laid out afresh every frame.
	if _headless or _dock == null or not is_inside_tree():
		return 450.0
	var floor_y: float = _dock_top() - global_position.y - 14.0
	if DeepUi.phone:
		return clampf(floorf((floor_y - _ledger_top(false)) / 10.0) * 10.0, 160.0, 600.0)
	## Held to the room it has on the left, under the title row, wherever it stands.
	return clampf(floorf((floor_y - _ledger_top(false)) / 10.0) * 10.0, 240.0, 600.0)

func _ledger_top(right: bool) -> float:
	## The desk's ledger beside the title row on the right (the mockup's), under it on the left.
	if DeepUi.phone:
		## Under the boss bar where there is one (F1), and under the title row: its laws' pills are
		## a finger's least tall, and stood right on the ledger's head (UI audit, December 9, 2026).
		return maxf(maxf(DeepUi.pt(30), _title_bottom() + DeepUi.pt(3)), _boss_floor() + DeepUi.pt(4))
	if right and _place_box != null and _enemy_panel != null:
		## A title row long enough to reach the ledger's column (a Warden's hall under the
		## keystones' laws: its pills ran under the ledger's head) has it stand under the row, as
		## on the left (UI audit, December 9, 2026).
		var row_end: float = _place_box.position.x + _place_box.get_combined_minimum_size().x
		var panel_x: float = size.x - edge_right(40.0) - _enemy_panel.size.x
		if row_end + 12.0 > panel_x:
			return maxf(LEDGER_TOP, _title_bottom() + 16.0)
	return TITLE_TOP + 6.0 if right else maxf(LEDGER_TOP, _title_bottom() + 16.0)

func _boss_floor() -> float:
	## The foot of the phone's boss bars (F1), their chips' row included; 0 with none.
	var low: float = 0.0
	for id in _plates:
		var tag: Variant = _plates[id]
		if tag is Plate and is_instance_valid(tag) and (tag as Plate).boss_bar and (tag as Plate).visible:
			low = maxf(low, (tag as Plate).position.y + (tag as Plate).standing_height())
	return low

func _position_enemy_panel() -> void:
	## The ledger stands on the side of the room away from the creature it reads (the owner's
	## rule): a creature on the left is read on the right, one on the right or in the middle on
	## the left... and a creature in the very middle (a Warden alone) on the right. Clear of the
	## chart on the left when it is open.
	if _enemy_panel == null or not _enemy_panel.visible:
		return
	var panel_size: Vector2 = _enemy_panel.size
	var right_x: float = maxf(edge_left(32.0) + left_inset, size.x - edge_right(40.0) - panel_size.x)
	var left_x: float = minf(edge_left(32.0) + left_inset, right_x)
	## A fight's first reading stands it away from the creature it reads. From then on it stays
	## on its side and reads whatever is pointed at, acting or targeted there; it crosses only
	## when the creature it reads (or its tag) stands under it (the owner, December 10, 2026,
	## F-P4 A: it flew 1150 px every time the pointer crossed the middle of the room). The tags
	## keep clear of it (`_spread_tags`, F-P1), so another creature's never needs it to move. Never
	## while the pointer is on it (it went out from under the pointer, December 9).
	var placed: bool = _enemy_panel.has_meta("placed")
	var on_right: bool = _enemy_panel.on_right if placed else _ledger_right(_enemy_panel.enemy_id)
	if not placed:
		## Its first stand: away from the creature it reads, unless that side would stand over
		## another creature's tag and the near side over none (verify-b, November 30, 2026: the
		## chart open down the left; and the phone's four creatures, whose target's tag is its bar
		## alone under the near side). Worked out afresh until the room's tags are all laid.
		var away := Rect2(Vector2(right_x if on_right else left_x, _ledger_top(on_right)), panel_size)
		if _tags_under(away) > 0:
			var near := Rect2(Vector2(left_x if on_right else right_x, _ledger_top(not on_right)), panel_size)
			if _tags_under(near) == 0:
				on_right = not on_right
	elif not _ledger_held:
		var here := Rect2(Vector2(right_x if on_right else left_x, _ledger_top(on_right)), panel_size)
		if _reads_under(_enemy_panel.enemy_id, here):
			var there := Rect2(Vector2(left_x if on_right else right_x, _ledger_top(not on_right)), panel_size)
			if not _reads_under(_enemy_panel.enemy_id, there):
				on_right = not on_right
	_enemy_panel.position = Vector2(right_x if on_right else left_x, _ledger_top(on_right))
	_enemy_panel.set_side(on_right)
	if not placed:
		## Its first stand holds once the room's tags have stood a moment where they will stand
		## (they ease in over the first frames, and the phone's target shrinks to its bar).
		var now: int = Time.get_ticks_msec()
		if not _enemy_panel.has_meta("placing_since"):
			_enemy_panel.set_meta("placing_since", now)
		var laid: bool = _headless or _plates.values().all(func(t: Variant) -> bool: return not (t is Control and is_instance_valid(t)) or not (t as Control).visible or (t as Control).position != Vector2.ZERO)
		if laid and (_headless or now - int(_enemy_panel.get_meta("placing_since")) >= 700):
			_enemy_panel.set_meta("placed", true)

func _reads_under(id: String, local_rect: Rect2) -> bool:
	## Whether a creature (its feet, its head) or its tag stands under a rectangle in this
	## screen's space: the ledger standing there would cover what it is reading.
	var creature: CrystalCreature = _creature(id)
	if creature != null and _camera != null and not _headless:
		var feet: Vector2 = _to_screen(creature.rest_position)
		var head: Vector2 = _to_screen(creature.rest_position + Vector3(0, creature.anchor.y, 0))
		var reach: Rect2 = local_rect.grow(12.0)
		if reach.has_point(feet) or reach.has_point(head):
			return true
	var tag: Variant = _plates.get(id, null)
	if tag is Control and is_instance_valid(tag) and (tag as Control).is_visible_in_tree():
		var over: Rect2 = Rect2(global_position + local_rect.position, local_rect.size)
		if (tag as Control).get_global_rect().intersects(over):
			return true
	return false

func _tags_under(local_rect: Rect2) -> int:
	## How many creatures' tags a rectangle in this screen's space would stand over.
	var over: Rect2 = Rect2(global_position + local_rect.position, local_rect.size)
	var count: int = 0
	for id in _plates:
		var tag: Variant = _plates[id]
		if tag is Control and is_instance_valid(tag) and (tag as Control).is_visible_in_tree() and (tag as Control).get_global_rect().intersects(over):
			count += 1
	return count

func _ledger_right(id: String) -> bool:
	## Whether the ledger on this creature stands on the right: it does when the creature is
	## left of the middle of the room (or in it).
	var creature: CrystalCreature = _creature(id)
	if creature != null and _camera != null and not _headless:
		return _to_screen(creature.rest_position).x <= size.x * 0.5 + 1.0
	var living: Array = DeepBattle.living(state.get("enemies", []))
	var at: int = living.map(func(f: Dictionary) -> String: return str(f.get("id", ""))).find(id)
	return at < 0 or float(at) <= float(living.size() - 1) * 0.5

func _inspect_creature(id: String, _move: String = "", look: bool = false) -> void:
	## A right-click on a creature, or on its tag: the window with its die, turnable, beside
	## what each face does (its foot opens the Bestiary page). In a party it first offers the
	## party's pings (view/battle/ping_view.gd), its close look among them.
	if not look and _ping_view().offer(id):
		return
	var foe: Dictionary = DeepBattle.enemy(state, id)
	if foe.is_empty() or int(foe.get("hp", 0)) <= 0:
		return
	_close_die_window()
	var window: Control = DieWindow.new()
	_die_window = window
	## Beside the ledger, not over its edge (P-m).
	if _enemy_panel != null and _enemy_panel.visible:
		window.set("keep_clear", Rect2(_enemy_panel.position, _enemy_panel.size))
	window.closed.connect(func() -> void:
		if _die_window == window:
			_die_window = null
		_unlook_after_window())
	add_child(window)
	window.open(_shown(foe), state)

func _unlook_after_window() -> void:
	## Closing a creature's die window lets go of the creature looked at (December 5, 2026): the
	## window stood over the room while it was up, so the room never saw the pointer leave the
	## creature, and the ledger kept "LOOKING AT" it with the pointer on Reroll. A creature still
	## under the pointer is looked at again on its next move; one whose tag has the keyboard's
	## focus keeps it.
	var tag: Variant = _plates.get(_hovered_creature, null)
	if tag is Control and is_instance_valid(tag) and (tag as Control).has_focus():
		return
	_hover_creature("")

func _close_die_window() -> void:
	if _die_window != null and is_instance_valid(_die_window):
		_die_window.close()
	_die_window = null

func _inspect_die(id: String, owner_id: String = "") -> void:
	var unit: Dictionary = DeepBattle.player(state, local_id if owner_id.is_empty() else owner_id)
	for die in unit.get("dice", []):
		if str(die.id) == id:
			var roll: Dictionary = {}
			for candidate in unit.get("hand", []):
				if str(candidate.get("die_id", "")) == id:
					roll = candidate
			Inspector.die(die, {"roll": roll})
			return

func _target(id: String) -> void:
	if str(me().get("target", "")) != id:
		command.emit({"kind": "target", "enemy": id})
		if _creatures.has(id) and is_instance_valid(_creatures[id]) and not _headless:
			var creature: CrystalCreature = _creatures[id]
			_fx.ring_wave(creature.global_position, DeepUi.ACCENT, 1.6, 0.4, 0.12)

## The pointer on the ledger holds the creature it reads, so its keywords can be pointed at;
## and leaving a creature lets it go only after a moment, so the pointer can get there.
var _ledger_held: bool = false
var _hover_want: String = ""
var _unhover_pending: bool = false
const UNHOVER_GRACE: float = 0.35

func _hover_creature(id: String) -> void:
	_hover_want = id
	if id == _hovered_creature:
		return
	if id.is_empty() and not _headless and is_inside_tree():
		if not _unhover_pending:
			_unhover_pending = true
			get_tree().create_timer(UNHOVER_GRACE).timeout.connect(func() -> void:
				if not is_instance_valid(self):
					return
				_unhover_pending = false
				if _hover_want.is_empty() and not _ledger_held:
					_set_hover(""))
		return
	_set_hover(id)

func _ledger_hover(on: bool) -> void:
	_ledger_held = on
	if not on:
		_hover_creature("")

func _set_hover(id: String) -> void:
	if id == _hovered_creature:
		return
	if _creatures.has(_hovered_creature) and is_instance_valid(_creatures[_hovered_creature]):
		_creatures[_hovered_creature].set_hovered(false)
	_hovered_creature = id
	if not state.is_empty():
		_sync_plates()
		_sync_enemy_panel()
	if _creatures.has(id) and is_instance_valid(_creatures[id]):
		_creatures[id].set_hovered(true)

func _creature_at(local: Vector2) -> String:
	## The creature under a point on the screen: nearest to the line from its feet to its head.
	var best: String = ""
	var best_distance: float = 70.0
	for id in _creatures:
		var creature: CrystalCreature = _creature(str(id))
		if creature == null or bool(creature.get_meta("dying", false)):
			continue
		## Read off where the creature stands rather than where it is breathing: a hovering
		## wraith would otherwise slide out from under the pointer as it drifted.
		var stood: Vector3 = creature.rest_position
		var feet: Vector2 = _to_screen(stood)
		var head: Vector2 = _to_screen(stood + Vector3(0, creature.anchor.y * 0.9, 0))
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(local, feet, head)
		var distance: float = local.distance_to(closest)
		if distance < best_distance:
			best_distance = distance
			best = str(id)
	return best

## The creature a finger came down on in the room, on the phone, until it lifts (`_pick_input`).
var _room_press: String = ""

func _pick_input(event: InputEvent) -> void:
	if _headless or _camera == null:
		return
	if event is InputEventMouseMotion:
		var id := _creature_at(event.position)
		_hover_creature(id)
		_picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not id.is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and DeepUi.phone and not (event.pressed and str(state.get("phase", "")) == "resolving"):
		## The phone's finger targets a creature in the room on the lift of a tap; a hold only opens
		## its die window (December 5, 2026), as its tag does (CreatureTag._on_input).
		if event.pressed:
			_room_press = _creature_at(event.position)
		else:
			var lifted: String = _creature_at(event.position)
			if not lifted.is_empty() and lifted == _room_press and not Tips.held(_picker):
				_target(lifted)
			_room_press = ""
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if str(state.get("phase", "")) == "resolving":
			_hurry()
			return
		var id := _creature_at(event.position)
		if not id.is_empty():
			_target(id)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var id := _creature_at(event.position)
		if not id.is_empty():
			_inspect_creature(id, "")

# --- space ---------------------------------------------------------------------------------

func _hurry_input(event: InputEvent) -> void:
	## A press held on the dock while a turn plays out hurries it, like one in the room.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and str(state.get("phase", "")) == "resolving":
		_hurry()

## Whether the turn is being hurried by a press still held down (`_hurry`, `_hurry_let_go`).
var _hurry_held: bool = false

func _hurry() -> void:
	## Asks the clock to hurry the turn along for as long as the press (the mouse's button, a
	## finger, Space) is held, and says it was heard: the hint over the tray jumps and a pair of
	## chevrons runs off it, no more often than the eye can follow. `_process` lets go of it
	## once nothing is held down any more, wherever the press was let go.
	_hurry_held = true
	command.emit({"kind": "hurry"})
	var now: int = Time.get_ticks_msec()
	if _headless or now - _hurried_at < 260:
		return
	_hurried_at = now
	var page: Page = _page_for(_shown_owner())
	var hint: Label = page.hint if page != null else null
	var plate: Control = _local_page.resolve_plate if _local_page != null else null
	if plate != null and is_instance_valid(plate) and plate.is_visible_in_tree():
		var hurry: Control = plate.find_child("Hurry", true, false)
		DeepUi.pulse(hurry if hurry != null else plate, 1.12, 0.25)
		_float_at(plate, "»", DeepUi.ACCENT_HI, 24)
	elif hint != null and is_instance_valid(hint) and hint.is_visible_in_tree():
		DeepUi.pulse(hint, 1.12, 0.25)
		_float_at(hint, "»", DeepUi.ACCENT_HI, 24)
	DeepAudio.play("ui_tap", {"volume": 0.35, "gap": 0.05})

func _hurry_let_go() -> void:
	## The press that hurried the turn is up: back to the fight's own speed.
	if not _hurry_held:
		return
	_hurry_held = false
	command.emit({"kind": "hurry", "held": false})

func _hurry_still_held() -> bool:
	## A finger on the glass reads as the mouse's left button (touch emulates the mouse).
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)

var _hurried_at: int = 0
## How often the creature's table is checked against the room, and when it is next due.
const PANEL_EVERY: float = 0.1
var _panel_clock: float = 0.0
var _panel_placed_size: Vector2 = Vector2.ZERO

func _to_screen(point: Vector3) -> Vector2:
	return stage.to_screen(point) + (stage.global_position - global_position)

func _from_screen(local: Vector2, distance: float) -> Vector3:
	return stage.from_screen(local - (stage.global_position - global_position), distance)

func _control_world(control: Control, distance: float = 1.8) -> Vector3:
	## A point in the room just in front of the camera, behind a control on the HUD.
	var local: Vector2 = control.global_position + control.size * 0.5 - global_position
	return _from_screen(local, distance)

## While another screen lays a sheet over the fight (the bench, opened mid-turn), what the turn
## throws up over the room is put away under it: its words stand at 50, sparks and pills at 60,
## counts at 45 and the riders at 30, and all of them drew over the bench (z 15) and its dim
## (playtest, November 20, 2026: "Bite" and a die over the bench on the phone). They are shown
## again as the sheet goes; nothing new is thrown up while it is there.
const SHEET_Z: int = 15
var _covered: bool = false
var _put_away: Array = []

func _sheet_over() -> bool:
	## A sheet over the fight: a visible control drawn after this screen (a later child of this
	## screen's parent, or of any screen it is in) that stands over the whole of it and takes the
	## pointer. The fight's own window on a creature's die is its own and is not one.
	if not is_visible_in_tree():
		return false
	var mine: Rect2 = get_global_rect()
	if mine.get_area() <= 1.0:
		return false
	var child: Node = self
	var at: Node = get_parent()
	while at != null:
		var after: bool = false
		for sibling in at.get_children():
			if sibling == child:
				after = true
				continue
			if not after or not sibling is Control:
				continue
			var sheet: Control = sibling
			if not sheet.visible or sheet.mouse_filter != Control.MOUSE_FILTER_STOP:
				continue
			if sheet.get_global_rect().intersection(mine).get_area() >= mine.get_area() * 0.9:
				return true
		child = at
		at = at.get_parent()
	return false

func _hold_under_sheet(covered: bool) -> void:
	if covered:
		## This screen's own pieces, and the riders laid out over the dock (z 30, in the HUD).
		var pieces: Array = get_children()
		if _riders_layer != null and is_instance_valid(_riders_layer):
			pieces.append(_riders_layer)
		for child in pieces:
			if child == _die_window or not child is CanvasItem:
				continue
			var piece: CanvasItem = child
			if piece.visible and piece.z_index >= SHEET_Z:
				## A spray of sparks is a moment, and one hidden waits to play out until it is
				## shown: it goes. Everything else is hidden and given back.
				if piece is CPUParticles2D:
					piece.queue_free()
					continue
				piece.visible = false
				_put_away.append(weakref(piece))
	elif _covered:
		for held in _put_away:
			var piece: CanvasItem = held.get_ref() as CanvasItem
			if piece != null and not piece.is_queued_for_deletion():
				piece.visible = true
		_put_away.clear()
	_covered = covered

func _process(delta: float) -> void:
	if not _headless:
		_hold_under_sheet(_sheet_over())
	if _hurry_held and (not _hurry_still_held() or str(state.get("phase", "")) != "resolving"):
		_hurry_let_go()
	## A title up in the room keeps clear of the creatures' plates while it is up: a plate that
	## moves into it after it was placed (the camera's nudge as a turn opens, a creature rising)
	## sends it on down under them (X18, November 13, 2026: "Turn 2" over a tag on the phone).
	if _banner_box != null and _banner_box.modulate.a > 0.01 and not _headless:
		var clear: float = _banner_top()
		if absf(clear - _banner_box.position.y) > 1.0:
			_banner_box.position.y = lerpf(_banner_box.position.y, clear, minf(1.0, delta * 18.0))
	## The table is weighed against the creatures a few times a second rather than every
	## frame, and at once whenever it has changed size.
	_panel_clock -= delta
	if _water != null and is_instance_valid(_water) and _local_page != null and _local_page.tray_box != null:
		_water.visible = _is_shown(local_id) and is_visible_in_tree()
		_water.global_position = _local_page.tray_box.global_position + Vector2(-8, -6)
		_water.size = Vector2(_local_page.tray_box.size.x + 16.0, DIE_EDGE + 12.0)
	if _enemy_panel != null and is_visible_in_tree() and (_panel_clock <= 0.0 or _enemy_panel.size != _panel_placed_size):
		_panel_clock = PANEL_EVERY
		_panel_placed_size = _enemy_panel.size
		## The tags have moved (the fight's first frames, a creature gone): the ledger is laid
		## out again for the room it now has.
		if _enemy_panel.visible and not state.is_empty() and not is_equal_approx(_ledger_room(), _enemy_panel.max_height):
			_sync_enemy_panel()
		_position_enemy_panel()
	## The party's tabs stand on the dock, from its left edge (clear of the chart, when it is
	## open): their bottom edge is its top edge, wherever it grows to. Alone, only the chips
	## are there, a tab's gap clear of the edge.
	if _tab_bar != null and _dock != null:
		## Shrunk to its tabs only when they have changed: a reset every frame laid the tabs
		## and their chips out again every frame.
		if _tab_bar.size != _tab_bar.get_combined_minimum_size():
			_tab_bar.reset_size()
		if DeepUi.phone:
			## The column stands on the slab's top, inside the safe edge (T1): the island's inset
			## only where it reaches up into the island's band.
			var column_top: float = _dock.position.y - _tab_bar.size.y - DeepUi.pt(3)
			_tab_bar.position = Vector2(DeepUi.inset_at(column_top, _dock.position.y, true) + DeepUi.pt(4) + left_inset, column_top)
		else:
			## The stack stands on the slab's top, against the screen's left edge.
			var shown_block: DelverBlock = _page_for(_shown_owner()).block if _page_for(_shown_owner()) != null else _local_page.block
			var slab_top: float = _dock.position.y
			_tab_bar.position = Vector2(left_inset, slab_top - _tab_bar.size.y - 6.0)
	## The row of phantoms follows the tray, and its lines the dice (which lift under the pointer).
	var shown_page: Page = _page_for(_shown_owner())
	if shown_page != null:
		_place_over(shown_page)
	if shown_page != null and shown_page.phantom_row != null and is_instance_valid(shown_page.phantom_row) and shown_page.phantom_row.visible:
		_place_phantom_row(shown_page)
		shown_page.phantom_row.queue_redraw()
	if _opening_due and not _headless and is_visible_in_tree() and stage != null and not stage.walking() and not state.is_empty():
		_opening_due = false
		_later_do(0.5, _turn_opening)
	if _headless or _camera == null or not is_visible_in_tree():
		return
	## The tags stand over the creatures' heads (the owner, October 30; at their feet before),
	## each centred over where its own creature stands, not over its body: a creature that
	## breathes, rears or reels must not drag its tag about while somebody is reading it. The
	## camera frames the room so the highest tag fits under its title; only a creature too tall
	## for that in the widest view wears its tag at its feet. `highest` is the top of the highest
	## tag, or where it would stand over the head for a tag worn at the feet, which the camera
	## frames by.
	var ceiling: float = (DeepUi.pt(30) if DeepUi.phone else maxf(72.0, _title_bottom() + 8.0)) + TAG_HEADROOM
	## The phone's boss bars first (F1): under the title row between the safe edges, one under
	## another, worn by no creature; every other tag keeps under them.
	var boss_foot: float = _place_boss_bars() if DeepUi.phone else -1.0
	if boss_foot > 0.0:
		ceiling = maxf(ceiling, boss_foot + TAG_HEADROOM)
	var highest: float = INF
	var placed: Array = []
	for id in _plates:
		var node: Variant = _plates[id]
		if node == null or not is_instance_valid(node):
			continue
		var plate: Plate = node
		var creature: CrystalCreature = _creature(id)
		## A half split off (or something summoned) mid-turn has its tag before its body, which
		## waits for the room to settle: until it is first placed it has nowhere to stand and
		## would sit in the corner over the room's title, so it waits hidden. A fading tag keeps
		## its spot and its sight whatever became of its creature: its bar is still draining.
		if plate.fading:
			continue
		if plate.position == Vector2.ZERO:
			plate.visible = creature != null
		if not plate.visible or creature == null:
			continue
		var stood: Vector3 = creature.rest_position
		if _camera.is_position_behind(stood):
			continue
		var feet: Vector2 = _to_screen(stood)
		var top: Vector2 = _to_screen(stood + Vector3(0, creature.anchor.y + 0.15, 0))
		if plate.boss_bar:
			## The boss's head is framed under its bar, as a tag over it would be.
			if not bool(creature.get_meta("dying", false)):
				highest = minf(highest, top.y + ceiling - (plate.position.y + plate.size.y + DeepUi.pt(2)))
			continue
		## Its chips hang in the room kept under the tag, between it and the head. Which way it
		## goes is settled while the view is still and kept through its sweeps and punches.
		var over: float = top.y - TAG_LIFT - plate.standing_height()
		if _camera.settled() or not plate.has_meta("over_head"):
			plate.set_meta("over_head", over >= ceiling or _camera.home_fov < WIDEST_FOV - 0.5)
		var above: bool = bool(plate.get_meta("over_head"))
		var goal := Vector2(top.x - plate.size.x * 0.5, over) if above else Vector2(feet.x - plate.size.x * 0.5, feet.y + TAG_DROP)
		## A tag worn at the feet frames the view by where it would stand over the head, not by the
		## head: it is only there because the view is at its widest, and the view must stay so.
		## Framed by the head, the view closed in a little, which put the tag back over the head,
		## which opened the view to its widest, which sent the tag to the feet again, every frame:
		## the boss's tag shook up and down on a phone (The Undertow, November 10, 2026).
		if not plate.fading and not bool(creature.get_meta("dying", false)):
			highest = minf(highest, over)
		placed.append([plate, goal, above, top.x])
	_spread_tags(placed, ceiling)
	for entry in placed:
		var plate: Plate = entry[0]
		var goal: Vector2 = entry[1]
		plate.rest = plate.rest.lerp(goal, clampf(delta * 14.0, 0.0, 1.0)) if plate.rest != Vector2.ZERO else goal
		plate.position = plate.rest.round()
		## Its pointer at its own creature, wherever the crowd has eased the tag; up out of its
		## top when it is worn at the feet.
		plate.over_head = bool(entry[2])
		plate.aim_x = float(entry[3]) - plate.position.x
	_frame_camera(highest, ceiling, delta)

## How far the phone's boss bar stands in from the safe left edge: its dice reach out past it.
const BOSS_BAR_INSET: float = 14.0

func _place_boss_bars() -> float:
	## Lays the phone's boss bars (F1) under the title row and returns the foot of the last, its
	## chips' room included (-1 with none). A fading one keeps its place while its bar drains.
	var at_y: float = _title_bottom() + DeepUi.pt(3)
	var foot: float = -1.0
	for id in _plates:
		var node: Variant = _plates[id]
		if not node is Plate or not is_instance_valid(node) or not (node as Plate).boss_bar:
			continue
		var bar: Plate = node
		if bar.fading:
			at_y = maxf(at_y, bar.position.y + bar.standing_height() + DeepUi.pt(2))
			foot = at_y
			continue
		## From the title row's left (its dice reach out past the bar's end) to the safe edge at
		## the right, as deep as that edge is at the bar's height (the island's band is lower).
		var left: float = (_place_box.position.x if _place_box != null else DeepUi.safe_edge_left) + BOSS_BAR_INSET
		var right: float = size.x - DeepUi.inset_at(global_position.y + at_y, global_position.y + at_y + bar.standing_height(), false) - DeepUi.pt(6)
		bar.set_boss_width(right - left)
		if bar.position == Vector2.ZERO:
			bar.visible = _creature(str(id)) != null
		if not bar.visible:
			continue
		bar.rest = Vector2(left, at_y)
		bar.position = bar.rest.round()
		at_y += bar.standing_height() + DeepUi.pt(2)
		foot = at_y
	return foot

## How far over its head a creature's tag (and the room for its chips) stands, and how far
## under its feet it hangs when it is worn there; the room kept between two tags (the next
## one's dice stand out past its left edge).
const TAG_LIFT: float = 6.0
const TAG_DROP: float = 14.0
const TAG_GAP: float = 26.0
## How far under the room's title a tag's top keeps: the dice in a fan stand a little over it.
const TAG_HEADROOM: float = 10.0
## How far a tag's dice reach out past its left edge, which keeps it clear of the screen's.
const TAG_REACH: float = 14.0

func _spread_tags(placed: Array, ceiling: float) -> void:
	## Tags of creatures standing close would cover one another: left to right, they are eased
	## apart sideways, each giving half the way, as far as the screen allows; where the row is
	## too full for that, a tag steps away from its creature, up over the one it would cover (or
	## down under it, at the feet). None stands over the room's title, the dock, or a party tab
	## over the dock. `placed` holds [tag, goal, over its head] triples; the goals are moved in
	## place.
	placed.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).x < (b[1] as Vector2).x)
	var left_edge: float = 8.0 + TAG_REACH + left_inset + (DeepUi.safe_left if DeepUi.phone else 0.0)
	var right_room: float = DeepUi.safe_right if DeepUi.phone else 0.0
	## The ledger's side of the room is not the tags' (the owner, December 10, 2026, F-P1): up to
	## three creatures, their tags ease over to keep clear of it (A); four or more, a tag it would
	## stand over shrinks to its bar alone at its edge (B: shifting a crowded row up a row stood
	## the Silt Slime's tag far from its creature). The row keeps clear of it either way.
	if _enemy_panel != null and _enemy_panel.visible and _enemy_panel.has_meta("placed"):
		var ledger := Rect2(_enemy_panel.position, _enemy_panel.size)
		var gap: float = DeepUi.pt(8) if DeepUi.phone else 16.0
		if _enemy_panel.on_right:
			right_room = maxf(right_room, size.x - ledger.position.x + gap)
		else:
			left_edge = maxf(left_edge, ledger.end.x + TAG_REACH + gap)
		var crowd: bool = placed.size() >= 4
		for entry in placed:
			var plate: Plate = entry[0]
			var whole := Rect2(Vector2(float(entry[3]) - plate.full_width * 0.5, (entry[1] as Vector2).y), Vector2(plate.full_width, plate.standing_height()))
			plate.set_covered(crowd and whole.intersects(ledger.grow(gap)))
			if plate.is_covered():
				entry[1] = Vector2(float(entry[3]) - plate.size.x * 0.5, (entry[1] as Vector2).y)
	else:
		for entry in placed:
			(entry[0] as Plate).set_covered(false)
	for entry in placed:
		var plate: Plate = entry[0]
		var goal: Vector2 = entry[1]
		entry[1] = Vector2(clampf(goal.x, left_edge, maxf(left_edge, size.x - right_room - plate.size.x - 8.0)), goal.y)
	for _pass in range(10):
		var moved: bool = false
		for i in range(1, placed.size()):
			var a: Array = placed[i - 1]
			var b: Array = placed[i]
			var a_plate: Plate = a[0]
			var b_plate: Plate = b[0]
			var a_at: Vector2 = a[1]
			var b_at: Vector2 = b[1]
			if a_at.y >= b_at.y + b_plate.standing_height() + 4.0 or b_at.y >= a_at.y + a_plate.standing_height() + 4.0:
				continue
			var overlap: float = a_at.x + a_plate.size.x + TAG_GAP - b_at.x
			if overlap <= 0.5:
				continue
			var a_x: float = maxf(left_edge, a_at.x - overlap * 0.5)
			var b_x: float = minf(size.x - right_room - b_plate.size.x - 8.0, b_at.x + overlap - (a_at.x - a_x))
			a[1] = Vector2(a_x, a_at.y)
			b[1] = Vector2(b_x, b_at.y)
			moved = true
		if not moved:
			break
	## Still covering: the later one steps away from its creature, past the one before it.
	for i in range(1, placed.size()):
		var a: Array = placed[i - 1]
		var b: Array = placed[i]
		var a_plate: Plate = a[0]
		var b_plate: Plate = b[0]
		var a_at: Vector2 = a[1]
		var b_at: Vector2 = b[1]
		if b_at.x < a_at.x + a_plate.size.x + TAG_GAP * 0.5 - 0.5 and a_at.y < b_at.y + b_plate.standing_height() + 4.0 and b_at.y < a_at.y + a_plate.standing_height() + 4.0:
			b[1] = Vector2(b_at.x, a_at.y - b_plate.standing_height() - 8.0 if bool(b[2]) else a_at.y + a_plate.standing_height() + 8.0)
	for entry in placed:
		var plate: Plate = entry[0]
		var goal: Vector2 = entry[1]
		var lowest: float = _tag_floor(goal.x - TAG_REACH, goal.x + plate.size.x) - plate.standing_height()
		entry[1] = Vector2(goal.x, clampf(goal.y, minf(ceiling, lowest), lowest))

func _tag_floor(x0: float, x1: float) -> float:
	## How low a tag standing between x0 and x1 may reach: over the dock, and over a party tab
	## or the buffs riding it only where it stands above one. A buff landing on the party at the
	## left of the dock must not lift every creature's tag in the room.
	var top: float = _dock.get_global_rect().position.y - 6.0 if _dock != null else INF
	## A player alone: their chips stand over the dock's top line from the screen's left edge.
	var shown_page: Page = _page_for(_shown_owner())
	if shown_page != null and shown_page.block != null and is_instance_valid(shown_page.block):
		var row: Rect2 = shown_page.block.chips_rect()
		if row.size.y > 0.0 and row.position.x - global_position.x < x1 and row.end.x - global_position.x > x0:
			top = minf(top, row.position.y - global_position.y - 6.0)
	for tab in [_my_tab] + _tabs.values():
		if not tab is SeatTab or not is_instance_valid(tab):
			continue
		for part in [(tab as SeatTab).face, (tab as SeatTab).chips]:
			var rect: Rect2 = (part as Control).get_global_rect()
			if (part as Control).is_visible_in_tree() and rect.size.y > 0.0 and rect.position.x - global_position.x < x1 and rect.end.x - global_position.x > x0:
				top = minf(top, rect.position.y - 6.0)
	return top - global_position.y - 4.0

# --- the throw, on the tag ------------------------------------------------------------------------
##
## A creature throws on its own tag (the owner's round four and five): the die grows 1.7 times
## about its right edge and middle, comes in front of every other tag, tumbles and lands, and
## what it landed on is a pill over the die, never over the creature's head. The ledger lights
## that face's row once it has landed. The die goes back into the tag as the action ends.

func _show_enemy_roll(event: Dictionary) -> void:
	var id: String = str(event.get("unit", ""))
	var plate: Variant = _plates.get(id, null)
	if plate == null or not is_instance_valid(plate):
		return
	if not _enemy_roll_id.is_empty() and _enemy_roll_id != id:
		_hide_enemy_roll()
	_enemy_roll_id = id
	_lit_token += 1
	if not _headless and (plate as Control).get_parent() == _plates_layer:
		_plates_layer.move_child(plate, -1)
	(plate as Plate).roll(event)
	## The ledger lights the face once it has landed, not while it is still in the air.
	var landed: String = str(event.get("roll", {}).get("move", ""))
	var token: int = _lit_token
	var light := func() -> void:
		if token != _lit_token or _enemy_roll_id != id:
			return
		_lit_move = landed
		if _enemy_panel != null and _enemy_panel.visible and _enemy_panel.enemy_id == id:
			_enemy_panel.set_lit(landed)
	if _headless or not is_inside_tree():
		light.call()
	else:
		_later_do(maxf(0.3, float(event.get("duration", 1.1)) - 0.28), light)

func _hide_enemy_roll() -> void:
	## Its action is over: its die goes back into its tag and the ledger's row goes dark.
	var plate: Variant = _plates.get(_enemy_roll_id, null)
	if plate != null and is_instance_valid(plate):
		(plate as Plate).settle()
	_enemy_roll_id = ""
	_lit_move = ""
	_lit_token += 1
	if _enemy_panel != null and _enemy_panel.visible:
		_enemy_panel.set_lit("")

func _tag_events(kind: String, event: Dictionary) -> void:
	## What a creature's move did to its own dice and to itself, said on its tag and in the
	## ledger as it lands (docs/CREATURE_DICE.md): a face re-etched or a die grown (the solids
	## and pips change with the state that follows), a Void Echo becoming something else, a
	## creature running off, a lantern's price counted out per reroll.
	var id: String = str(event.get("unit", ""))
	var plate: Variant = _plates.get(id, null)
	var tag: Plate = plate as Plate if plate != null and is_instance_valid(plate) else null
	match kind:
		"enemy_ability":
			if tag != null:
				tag.power(str(event.get("move", "")))
		"enemy_move":
			if tag != null:
				tag.impact(str(event.get("move", "")))
			var changed: Array = []
			var rerolls: int = -1
			var total: int = 0
			for effect in event.get("effects", []):
				if not effect is Dictionary:
					continue
				for change in effect.get("etched", []):
					changed.append(change)
				if effect.has("die") and str(effect.get("kind", "")) in ["grow_die", "grow_faces"] and not bool(effect.get("nothing", false)):
					## A die grown a size says which; a new die is the last one now.
					var at: int = int(effect.die) if effect.die is int or effect.die is float else int(effect.get("heads", 0)) - 1
					changed.append({"die": at, "to": "", "kind": "ready"})
				if effect.has("became"):
					_morph_creature(id, effect)
				if bool(effect.get("fled", false)):
					_flee(_creature(id), int(effect.get("stolen", 0)))
				if effect.has("rerolls") and str(effect.get("target", "")) == local_id:
					rerolls = int(effect.rerolls)
					total += int(effect.get("amount", 0))
			if tag != null and not changed.is_empty():
				## The state that follows this step carries the new faces; the tag hops once it has them.
				var hop := func() -> void:
					if is_instance_valid(tag):
						tag.etched(changed)
				if _headless:
					hop.call()
				else:
					hop.call_deferred()
				if _enemy_panel != null and _enemy_panel.enemy_id == id:
					DeepUi.pulse(_enemy_panel, 1.02, 0.25)
			if tag != null and rerolls >= 0:
				## A lantern's price: so much for every reroll, and what that came to.
				var said: String = tag.result_words()
				if not said.is_empty():
					var cut: int = said.find(" → ")
					var head: String = said.substr(0, cut) if cut >= 0 else said
					var tail: String = said.substr(cut) if cut >= 0 else ""
					tag.say("%s × %d %s = %s%s" % [head, rerolls, "reroll" if rerolls == 1 else "rerolls", DeepUi.number(total), tail])

func _morph_creature(id: String, effect: Dictionary) -> void:
	## A Void Echo's Echo Anew: the creature it was goes, and the one it has become stands where
	## it stood, at that one's full health. Its tag reads the new name and health with the state
	## that follows.
	var old: CrystalCreature = _creature(id)
	var foe: Dictionary = DeepBattle.enemy(state, id)
	if old == null or _headless:
		return
	var spot: Vector3 = old.rest_position
	var fresh: CrystalCreature = CrystalCreature.make(str(foe.get("key", "VOID_ECHO")), bool(foe.get("warden", false)), str(effect.get("became", "")))
	fresh.position = spot
	fresh.rest_position = spot
	if _chamber != null:
		fresh.ground = _chamber.ground
	_world.add_child(fresh)
	_creatures[id] = fresh
	if fresh._moves != null:
		fresh._moves.remember_fx(_fx)
	## The old shape twists away into a point of light, and the new one unwinds out of it.
	fresh.materialize(0.35)
	fresh.set_targeted(str(me().get("target", "")) == id)
	var at: Vector3 = old.centre()
	_fx.puff(at, Color("8b7dff"), 26, 1.2, 1.4, 0.8)
	_fx.sparks(at, Color("b8adff"), 40, 4.0, 0.8, 0.06)
	_fx.ring_wave(Vector3(spot.x, 0.0, spot.z), Color("8b7dff"), 2.6, 0.5)
	_float_world(at + Vector3(0, 0.8, 0), "Becomes %s" % str(DeepContent.creature(str(effect.get("became", ""))).get("name", "something else")), Color("c8bfff"), 20)
	DeepAudio.play_at(global_position + _to_screen(at), "rock_break", {"volume": 0.7})
	old.set_meta("killed", true)
	old.set_meta("dying", true)
	old.vanish(0.5)
	var plate: Variant = _plates.get(id, null)
	if plate != null and is_instance_valid(plate):
		DeepUi.pulse(plate, 1.1, 0.4)

## The widest the view opens to fit a tall Warden and the tag over it, and how far under the
## room's title the highest tag may stand before the view closes in again.
const WIDEST_FOV: float = 84.0
const FRAME_SLACK: float = 16.0

func _frame_camera(highest: float, ceiling: float, delta: float) -> void:
	## A tall Warden and the tag over its head must fit under the room's title: the view widens
	## and lifts a little until they do, and settles back when a smaller creature is left. Only
	## the creatures and the room their tags always take frame it, never what comes and goes on
	## the screen: the owner wants the view to hold still through a fight (October 30). Widening
	## it for the tags when they hung at the creatures' feet ran away, since lifting the view
	## drops the floor, and the tags on it, further down the screen; over their heads, it lowers
	## them into the room the widening opens.
	if not _camera.has_method("settled") or not _camera.settled() or is_inf(highest):
		return
	var fov: float = _camera.home_fov
	var squeeze: float = ceiling - highest
	if squeeze > 0.0:
		fov = minf(WIDEST_FOV, fov + delta * clampf(squeeze * 0.35, 4.0, 30.0))
	elif highest > ceiling + FRAME_SLACK and fov > BASE_FOV:
		fov = maxf(BASE_FOV, fov - delta * 6.0)
	_camera.home_fov = fov
	_camera.home_look.y = 1.2 + (fov - BASE_FOV) * 0.05

func apply_quality() -> void:
	## The settings menu changed the graphics setting: the stage takes it up, even mid-fight.
	stage.apply_quality()

func apply_look() -> void:
	## Likewise the outline setting.
	stage.apply_look()

# --- input ---------------------------------------------------------------------------------

func _toggle_die(id: String) -> void:
	## The click that let go of a long press already turned the die over: it is not a pick.
	if _long_pressed == id:
		_long_pressed = ""
		return
	var unit: Dictionary = me()
	if str(state.get("phase", "")) != "planning" or bool(unit.get("locked", false)) or (int(unit.get("rerolls", 0)) <= 0 and int(unit.get("flips", 0)) <= 0):
		return
	## All or Nothing: no die is picked out; the whole bowl goes again or none of it.
	if DeepBattle.all_or_nothing(unit):
		if not _headless:
			_float_at(_tray_box, "All or Nothing: Reroll throws every die", DeepUi.INFO, 14)
		return
	if selected.has(id):
		selected.erase(id)
		DeepAudio.play("die_drop", {"gap": 0.0})
	else:
		selected.append(id)
		DeepAudio.play("die_pick", {"gap": 0.0})
	_sync()

## When the reader last threw a reroll, on the real clock, and how soon after it a second press
## is let through (`_reroll`).
var _reroll_thrown_ms: int = -100000
const REROLL_GAP_MS: int = 350

func _reroll() -> void:
	var whole_bowl: bool = DeepBattle.all_or_nothing(me())
	if selected.is_empty() and not whole_bowl:
		return
	## A second press right behind the first does nothing: the dice it would throw are still
	## tumbling from the first. The picked dice stay picked (below), so a double-click on Reroll
	## spent both rerolls on what the player meant as one throw (a playtester's finding, December
	## 5, 2026). The button, the R key and a finger on the phone's key all come through here.
	var now: int = Time.get_ticks_msec()
	if now - _reroll_thrown_ms < REROLL_GAP_MS:
		return
	_reroll_thrown_ms = now
	## Rerolling before Study's reroll has been counted on: it is simply there.
	_study_lag = 0
	var thrown: Array = DeepDice.rerollable(me().get("hand", [])) if whole_bowl else selected.duplicate()
	command.emit({"kind": "reroll", "dice": thrown})
	DeepAudio.play("dice_reroll", {"volume": 0.8})
	if not _headless:
		for id in thrown:
			if _dice_views.has(id):
				var view: Control = _dice_views[id]
				_burst(self, view.global_position - global_position + view.size * 0.5, DeepUi.INFO, 14, 140.0, 0.5)
	## The picked dice stay picked, so pressing Reroll again throws the same ones.

func _shift_refusal() -> String:
	## Why the one die picked out cannot be shifted, or "" (also "" with no single die picked).
	if selected.size() != 1:
		return ""
	var unit: Dictionary = me()
	for roll in unit.get("hand", []):
		if str(roll.get("die_id", "")) == str(selected[0]) and not bool(roll.get("phantom", false)):
			return DeepBattle.shift_refusal(unit, roll)
	return ""

func _flip() -> void:
	## Sleight, from its button or F: the one chosen die turns over.
	if int(me().get("flips", 0)) <= 0 or bool(me().get("locked", false)):
		return
	if selected.size() != 1:
		_flip_unpicked()
		return
	if not _shift_refusal().is_empty():
		DeepAudio.play("ui_back", {"volume": 0.6})
		return
	_turn_die(str(selected[0]))
	selected.clear()

## A word for the hint line over the dice that a press asked for, held there a moment over
## whatever the line would say: "Turn over" with no die picked did nothing and said nothing
## (playtest, November 20, 2026).
var _hint_note: String = ""
var _hint_note_until: int = 0
const HINT_NOTE_MS: int = 2400

func _note_hint(words: String) -> void:
	_hint_note = words
	_hint_note_until = Time.get_ticks_msec() + HINT_NOTE_MS
	if _hint == null or _headless:
		return
	_hint.text = words
	DeepUi.pulse(_hint, 1.08, 0.3)
	DeepAudio.play("ui_back", {"volume": 0.6})
	_later_do(float(HINT_NOTE_MS) / 1000.0 + 0.05, func() -> void:
		if not state.is_empty() and Time.get_ticks_msec() >= _hint_note_until:
			_sync())

func _flip_unpicked() -> void:
	## Turn over pressed (its button, greyed, or F) with no die picked, or more than one.
	if str(state.get("phase", "")) != "planning" or bool(me().get("locked", false)) or bool(me().get("downed", false)) or int(me().get("flips", 0)) <= 0:
		return
	_note_hint("Pick a die to turn over." if selected.is_empty() else "Pick just one die to turn over.")

func _flip_pressed_greyed(event: InputEvent) -> void:
	## The greyed button takes no press of its own: a click or tap on it while no single die is
	## picked says what it wants instead of nothing.
	var pressed: bool = (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if pressed and _flip_button.disabled and selected.size() != 1:
		_flip_unpicked()

func _turn_roll(id: String) -> Dictionary:
	## The reader's own roll on that die, or {} (a phantom is not a die that turns).
	for roll in me().get("hand", []):
		if str(roll.get("die_id", "")) == id and not bool(roll.get("phantom", false)):
			return roll
	return {}

func _can_turn(id: String) -> bool:
	## Whether Sleight can turn that die over right now: Puck's, while planning, unlocked, with a
	## turn left, and a die with a face of the other parity to land on.
	var unit: Dictionary = me()
	if str(state.get("phase", "")) != "planning" or bool(unit.get("locked", false)) or bool(unit.get("downed", false)):
		return false
	if int(unit.get("flips", 0)) <= 0 or str(unit.get("passive", {}).get("kind", "")) != "free_flip":
		return false
	var roll: Dictionary = _turn_roll(id)
	return not roll.is_empty() and DeepBattle.shift_refusal(unit, roll).is_empty()

func _turn_value(id: String) -> int:
	## The number the die would show turned over, or -1 when it cannot turn.
	if not _can_turn(id):
		return -1
	var unit: Dictionary = me()
	var roll: Dictionary = _turn_roll(id)
	var face: int = DeepBattle.shift_face(unit, roll)
	for die in unit.get("dice", []):
		if str(die.get("id", "")) == id and face >= 0 and face < die.get("faces", []).size():
			return DeepDice.face_value(die.faces[face])
	return -1

func _turn_die(id: String) -> void:
	## Sleight: the die turns over onto the face underneath, by right-click, a long press, its
	## button or F.
	if not _can_turn(id):
		return
	command.emit({"kind": "flip", "die": id})
	DeepAudio.play("die_pick", {"volume": 0.9})
	if not _headless and _dice_views.has(id):
		var view: Control = _dice_views[id]
		_burst(self, view.global_position - global_position + view.size * 0.5, DeepUi.ACCENT_HI, 16, 150.0, 0.5)
	selected.erase(id)
	_show_ghost(id, false)

func _press_start(id: String) -> void:
	## A die held down for a moment turns over, without the pick-then-button dance.
	_long_pressed = ""
	if _headless or not _can_turn(id):
		return
	_pressing = id
	_press_token += 1
	var token: int = _press_token
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if is_instance_valid(self) and not state.is_empty() and _pressing == id and _press_token == token:
			_pressing = ""
			_long_pressed = id
			_turn_die(id))

func _press_end(id: String) -> void:
	if _pressing == id:
		_pressing = ""

func _show_ghost(id: String, on: bool) -> void:
	## Hovering a die Sleight can turn shows the face it would land on, as a ghost on the die.
	if _headless or not _dice_views.has(id) or not is_instance_valid(_dice_views[id]):
		return
	var holder: Node = (_dice_views[id] as Control).get_parent()
	var ghost: Label = holder.get_node_or_null("Ghost")
	var value: int = _turn_value(id) if on else -1
	if ghost == null:
		if value < 0:
			return
		ghost = DeepUi.label(holder, "", 13, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		ghost.name = "Ghost"
		ghost.position = Vector2(DIE_EDGE - 38, -8)
		ghost.size = Vector2(40, 18)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.z_index = 2
		ghost.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
		ghost.add_theme_constant_override("outline_size", 5)
	ghost.visible = value >= 0
	if value >= 0:
		ghost.text = "⇅ %d" % value
		ghost.add_theme_color_override("font_color", MotleyFx.CRUEL if value % 2 == 1 else MotleyFx.KIND)

func _parity_rim(holder: Node, roll: Dictionary, unit: Dictionary) -> void:
	## Puck's dice wear their parity: a pink rim light for odd, green for even, the two halves of
	## her tourmaline, so the face the hand wears can be read straight off the tray.
	if holder == null or not holder is Control:
		return
	var rim: Panel = holder.get_node_or_null("ParityRim")
	var value: int = int(roll.get("value", 0))
	## Only while she wears Motley, the stone that reads parity: her other stones mark the dice
	## their own way (view/battle/birth/).
	var wanted: bool = bool(unit.get("birthstone", {}).get("changing_face", false)) and value > 0 and str(roll.get("kind", "plain")) != "blank"
	if rim == null and wanted:
		rim = Panel.new()
		rim.name = "ParityRim"
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.position = Vector2(-2, -2)
		rim.size = Vector2(DIE_EDGE + 4, DIE_EDGE + 4)
		holder.add_child(rim)
		holder.move_child(rim, 0)
	if rim == null:
		return
	rim.visible = wanted
	if wanted:
		var tone: Color = MotleyFx.CRUEL if value % 2 == 1 else MotleyFx.KIND
		if not rim.has_meta("tone") or Color(rim.get_meta("tone")) != tone:
			rim.set_meta("tone", tone)
			rim.add_theme_stylebox_override("panel", DeepUi.flat(Color(tone, 0.07), Color(tone, 0.8), 10, 0, 2))

static func _face_need(unit: Dictionary, parity: String, dice: int) -> int:
	## How many dice of `parity` the stone's Face of that parity wants (its trigger's amount),
	## never more than the dice there are.
	for tier in unit.get("birthstone", {}).get("tiers", []):
		var trigger: Dictionary = tier.get("trigger", {})
		if str(trigger.get("kind", "")) == parity:
			return mini(maxi(1, dice), int(trigger.get("amount", dice)))
	return maxi(1, dice)

func _sync_face(page: Page, unit: Dictionary) -> void:
	## Puck's tray says which face the hand wears and how far it is from a full one, and the
	## Changing Face what the other face from last turn's would pay: ×2, ×3 as the run goes on.
	## Motley's own: whoever wears it (a daily may lend it), and nobody who does not.
	var harlequin: bool = bool(unit.get("birthstone", {}).get("changing_face", false))
	var downed: bool = bool(unit.get("downed", false))
	var pays: int = DeepBattle.next_face_pays(unit) if harlequin and not downed else 1
	var last: String = str(unit.get("last_face", ""))
	var other: String = "the Kind Face" if last == "odd" else "the Cruel Face"
	if page.face_chip != null:
		page.face_chip.visible = harlequin and not downed and not unit.get("hand", []).is_empty()
		if page.face_chip.visible:
			var odd: int = 0
			var even: int = 0
			var seen: Dictionary = {}
			for roll in unit.get("hand", []):
				var value: int = int(roll.get("value", 0))
				if value <= 0:
					continue
				if value % 2 == 1:
					odd += 1
				else:
					even += 1
				seen[value] = true
			var cruel: bool = odd >= even
			## A Face wakes on so many dice of its parity (four since the balance review of
			## December 14, 2026), read off the stone; Full Motley still wants every die.
			var need: int = _face_need(unit, "odd" if cruel else "even", odd + even)
			var away: int = maxi(0, need - maxi(odd, even))
			var full: String = "the Cruel Face" if cruel else "the Kind Face"
			var words: String = "%d cruel · %d kind" % [odd, even]
			if mini(odd, even) == 0 and odd + even > 0 and seen.size() == odd + even:
				words += " · Full Motley"
			elif away == 0 and odd + even > 0:
				words += " · " + full
			elif away > 0:
				words += " · %s from %s" % ["one" if away == 1 else str(away), full]
			page.face_chip.text = words
			DockLook.set_ink(page.face_chip, &"font_color", MotleyFx.CRUEL if cruel else MotleyFx.KIND)
	## The run, written beside the count the way On Fire's ×2 is.
	var mark: Label = page.resonance_box.get_node_or_null("Change") if page.resonance_box != null else null
	if mark == null and pays > 1 and page.resonance_box != null:
		mark = DeepUi.title(page.resonance_box, "", 18, MotleyFx.CRUEL)
		mark.name = "Change"
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_PASS
	if mark != null:
		mark.visible = pays > 1
		if pays > 1:
			mark.text = "×%d" % pays
			DockLook.set_ink(mark, &"font_color", MotleyFx.KIND if last == "odd" else MotleyFx.CRUEL)
			mark.tooltip_text = "The Changing Face: show %s this turn and Motley pays ×%d. The same face again starts over." % [other, pays]
	if page.mine and _motley_fx != null:
		_motley_fx.set_level(pays, last)

func _lock_if_spent() -> void:
	if _headless or not is_instance_valid(self) or not is_inside_tree() or state.is_empty():
		return
	var unit: Dictionary = me()
	if str(state.get("phase", "")) != "planning" or bool(unit.get("locked", false)) or bool(unit.get("downed", false)):
		return
	if int(unit.get("rerolls", 0)) <= 0 and int(unit.get("flips", 0)) <= 0:
		_toggle_lock()

func _toggle_lock() -> void:
	var locking: bool = not bool(me().get("locked", false))
	## Locked in with nothing left to spend: there is nothing to unlock for.
	if not locking and int(me().get("rerolls", 0)) <= 0 and int(me().get("flips", 0)) <= 0:
		return
	command.emit({"kind": "lock" if locking else "unlock"})
	## What a plate said about the hand is done with once it is locked: Lock in's own plate
	## stood over the dice the whole turn after a Space (November 20, 2026).
	if locking:
		Tips.hide_now()
	DeepAudio.play("dice_lock" if locking else "ui_back", {"volume": 0.8})
	if locking and not _headless:
		DeepUi.pulse(_lock_button, 1.12, 0.3)
		for id in _dice_views:
			var view: Control = _dice_views[id]
			_burst(self, view.global_position - global_position + view.size * 0.5, DeepUi.ACCENT, 8, 90.0, 0.4, 4.0)
		_lock_banner()

## How long the "Locked in" banner takes to bang in, hold and clear, in seconds of the wall's
## clock: about half a second in all, and it holds nothing up.
const LOCK_BANG: float = 0.16
const LOCK_HOLD: float = 0.22
const LOCK_CLEAR: float = 0.14
var _lock_field: Control = null

func _lock_banner() -> void:
	## The hand is locked in: a leaning field of the accent bangs in across the middle of the
	## room with "Locked in" on it in the display face, and is gone again within half a second.
	## It takes no pointer and waits on nothing; it is left out while fights play fast or a turn
	## is being hurried, and under a sheet.
	if _headless or _hud == null or not is_inside_tree() or _covered or _hurry_held or _fight_runs_fast():
		return
	if _lock_field != null and is_instance_valid(_lock_field):
		_lock_field.queue_free()
	var tall: float = DeepUi.pt(52) if DeepUi.phone else 120.0
	var wide: float = DeepUi.pt(380) if DeepUi.phone else 760.0
	var field := DeepUi.field(_hud, DeepUi.ACCENT, DeepUi.pt(20) if DeepUi.phone else 40.0)
	_lock_field = field
	field.z_index = 30
	field.size = Vector2(wide, tall)
	## Across the middle of the room, low in it (the board's place): over the floor, under the
	## creatures' tags.
	var floor_at: float = _dock.position.y if _dock != null else _hud.size.y
	field.position = Vector2((_hud.size.x - wide) * 0.5, floor_at * 0.78 - tall * 0.5).round()
	field.pivot_offset = field.size * 0.5
	var words := DeepUi.facet_name(field, "Locked in", 40 if DeepUi.phone else 84, DeepUi.INK, Color(DeepUi.PAPER, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	if DeepUi.phone:
		## Forty points, as the board has it: a title's size is otherwise read at half the pace.
		words.add_theme_font_size_override("font_size", int(DeepUi.pt(40)))
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## It bangs in from a size and a half (no turn: its words never stand rotated); for anyone
	## who asked for fewer flashes it only fades in and out where it stands.
	field.modulate.a = 0.0
	if not ScreenFx.calm:
		field.scale = Vector2.ONE * 1.5
	var bang := field.create_tween().set_ignore_time_scale(true)
	bang.set_parallel(true)
	bang.tween_property(field, "modulate:a", 1.0, LOCK_BANG * 0.6)
	bang.tween_property(field, "scale", Vector2.ONE, LOCK_BANG).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bang.chain().tween_property(field, "modulate:a", 0.0, LOCK_CLEAR).set_delay(LOCK_HOLD)
	bang.chain().tween_callback(field.queue_free)

func _fight_runs_fast() -> bool:
	## Whether locked-in turns play fast: the fight speed at the hurry speed or past it (the F
	## key's 4×, or chosen so in the settings), or this turn hurried, as the app's clock reads
	## it (a guest plays at the host's speed). Read from the session of the app this screen is in.
	var at: Node = get_parent()
	while at != null:
		var held: Variant = at.get("session") if "session" in at else null
		if held is DeepSession:
			var session: DeepSession = held
			var pace: float = session.effective_speed() if session.is_host else session.host_speed
			return pace >= DeepSession.HURRY_SPEED
		at = at.get_parent()
	return false

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	## Space while a turn plays out hurries it, which only the clock hears.
	if str(state.get("phase", "")) == "resolving" and event.keycode == KEY_SPACE:
		_hurry()
		get_viewport().set_input_as_handled()
		return
	## Tab turns the dock to the next player's page (Shift+Tab, the one before).
	if event.keycode == KEY_TAB and _party():
		var order: Array = [local_id]
		for member in state.get("players", []):
			if str(member.get("id", "")) != local_id:
				order.append(str(member.get("id", "")))
		var at: int = order.find(_shown_owner())
		_pick_tab(order[posmod(at + (-1 if event.shift_pressed else 1), order.size())])
		get_viewport().set_input_as_handled()
		return
	## The hand's keys only mean something while it is being planned. Pressed while a turn
	## plays out they used to reach the rules anyway and come back as a red refusal.
	var unit: Dictionary = me()
	if str(state.get("phase", "")) != "planning" or unit.is_empty() or bool(unit.get("downed", false)):
		return
	## They are the reader's own hand's keys: pressed while someone else's page is up, they
	## turn the dock back to the reader's first.
	if event.keycode in [KEY_R, KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5] and not _is_shown(local_id):
		_show_page(local_id)
	match event.keycode:
		KEY_R:
			_reroll()
		KEY_F:
			## F is also the fast-fight key: it is a Sleight only for a hand that has one to
			## spend, and otherwise goes on to the speed toggle.
			if int(unit.get("flips", 0)) <= 0 or bool(unit.get("locked", false)):
				return
			_flip()
		KEY_SPACE:
			_toggle_lock()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			var index: int = event.keycode - KEY_1
			var ids: Array = _dice_views.keys()
			if index < ids.size():
				_toggle_die(str(ids[index]))
		_:
			return
	get_viewport().set_input_as_handled()

# --- events --------------------------------------------------------------------------------

func _pet_view():
	## The pets standing with the party (view/battle/pet_view.gd), made the first time asked.
	if _pets_made == null or not is_instance_valid(_pets_made):
		_pets_made = load("res://view/battle/pet_view.gd").new(self)
		add_child(_pets_made)
	return _pets_made

var _pets_made = null
var _pings_made = null

func _ping_view():
	if _pings_made == null or not is_instance_valid(_pings_made):
		_pings_made = load("res://view/battle/ping_view.gd").new(self)
		add_child(_pings_made)
	return _pings_made

func perform(event: Dictionary) -> void:
	## Animate one battle event against the state already shown.
	var kind: String = str(event.get("kind", ""))
	_pet_view().perform(event)
	_ping_view().perform(event)
	if kind == "turn_begin":
		selected.clear()
		## Anything a turn left held has lapsed by now (`_shown` lets go at planning).
		_late_hits.clear()
		## Last turn's Resonance is gone: each count opens where the fight says, and its light
		## with it, at once (a battery's charge then climbs up from nothing below).
		for entry in event.get("hands", []):
			_open_resonance(_page_for(str(entry.get("unit", ""))), int(entry.get("resonance", 0)))
		if _aurora != null:
			_aurora.settle()
		for entry in event.get("hands", []):
			if str(entry.get("unit", "")) == local_id:
				_pending_dues = entry.get("dues", {})
				_pending_regrown = entry.get("regrown", {})
				_pending_crowns = entry.get("crowned", [])
		for battery in event.get("charged", []):
			if str(battery.unit) == local_id:
				_charge_resonance(int(battery.amount))
			else:
				_float_at(_tab_anchor(str(battery.unit)), "+%s Charged" % DeepUi.number(int(battery.amount)), DeepUi.ACCENT_HI, 16)
	var unit_id: String = str(event.get("unit", ""))
	## Every rail climbs from the bottom of the scale again, in whatever key is playing.
	if kind in ["turn_begin", "resolution_begin", "rail_begin"]:
		_chain.reset()
	if kind == "rail_begin" and _page_for(unit_id) != null:
		_page_for(unit_id).last_fired = -1
	if kind in ["turn_begin", "resolution_begin"]:
		for page in _all_pages():
			page.last_fired = -1
			page.turn_dealt = 0
	if kind == "turn_begin":
		_preview_count(-1)
	## What each rail really did this turn, kept so its highlights follow the dice.
	if kind in ["turn_begin", "resolution_begin"]:
		for page in _all_pages():
			page.outcomes.clear()
			page.fired_figures.clear()
			page.birth_outcome = {}
			page.plays = 0
			page.spent = false
			_show_plays(page)
			_close_riders(page)
	elif kind == "rail_begin" and _page_for(unit_id) != null:
		## Each rail counts its own plays toward the cap (DeepBattle.RAIL_CAP).
		var begun: Page = _page_for(unit_id)
		begun.plays = 0
		begun.spent = false
		_show_plays(begun)
	elif _page_for(unit_id) != null:
		var page: Page = _page_for(unit_id)
		match kind:
			"gem_fire":
				page.outcomes[int(event.get("socket", -1))] = true
				_fired_figure(page, event)
			"gem_fizzle":
				page.outcomes[int(event.get("socket", -1))] = false
				page.fired_figures.erase(int(event.get("socket", -1)))
				_refigure(page, int(event.get("socket", -1)))
			"birthstone": page.birth_outcome = event
	## The dock follows the turn: whoever's rail is firing has their page up, and the reader's
	## own comes back for the creatures and for the next turn. A tab turns to anyone in between.
	match kind:
		"turn_begin", "resolution_begin":
			_firing_id = ""
			_fired.clear()
			_last_rail_id = ""
			if kind == "turn_begin":
				_show_page(local_id)
			_sync_tabs()
		"rail_begin":
			## The turn passes from the tab whose rail just closed to this one's.
			var handed: Control = _tab_anchor(_last_rail_id) if not _last_rail_id.is_empty() else null
			_firing_id = unit_id
			_last_rail_id = unit_id
			_show_page(unit_id)
			_sync_tabs()
			_baton(handed, _tab_anchor(unit_id), _seat_tone(unit_id))
		"rail_end", "skip":
			if _is_player(unit_id):
				_fired[unit_id] = true
				if _firing_id == unit_id:
					_firing_id = ""
				_sync_tabs()
		"enemy_begin", "tick":
			if not _firing_id.is_empty() or not _is_shown(local_id):
				_firing_id = ""
				_show_page(local_id)
				_sync_tabs()
	## The plate where the buttons were follows the turn (review F4).
	if kind == "enemy_begin":
		_creatures_acting = true
	elif kind in ["rail_begin", "turn_begin", "resolution_begin"]:
		_creatures_acting = false
	if kind in ["enemy_begin", "rail_begin", "turn_begin", "resolution_begin", "gem_fire", "gem_fizzle", "rail_end"]:
		_sync_resolve_plate()
	## A creature's move being acted out, or landing, is said on its tag and in the ledger, and
	## what it does to its own dice and to itself with it.
	if kind in ["enemy_ability", "enemy_move"]:
		_tag_events(kind, event)
	match kind:
		"enemy_roll": _show_enemy_roll(event)
		"enemy_end", "skip", "battle_over", "turn_begin":
			_hide_enemy_roll()
			_brace({})
		"enemy_begin":
			## What it pinned on itself for the party's turn wears off as its action opens.
			if not event.get("unpinned", []).is_empty() and not _headless:
				var opened: Variant = _plates.get(unit_id, null)
				if opened != null and is_instance_valid(opened):
					DeepUi.pulse(opened, 1.04, 0.25)
	## A turn's passives are shown once the room is up: straight away, or once the walk in ends.
	if kind == "turn_begin":
		_opening_due = true
	if _headless or stage.walking():
		return
	if kind != "gem_fire":
		_watch_infinity(event)
	_flawless_notes(event)
	## A law's pill pulses when its effect lands, not here; this only keeps the book, and only
	## in a fight that has a law on it.
	if state.get("laws", null) is Array and not (state.laws as Array).is_empty():
		_law_fx.expect(event)
	## Every worn stone's own pieces hear the fight go by (a Patchwork sews a patch as a color fires).
	for page in _all_pages():
		if page.act != null and is_instance_valid(page.act):
			page.act.event(event)
	match kind:
		"mortar":
			_mortar(event)
		"turn_begin":
			DeepAudio.play("turn_begin", {"volume": 0.7})
			_announce("Turn %d" % int(event.get("turn", 1)), DeepUi.PAPER, "Roll, reroll, lock in", 0.9)
			## What the creatures' presence did to the party as the turn opened.
			var said: int = 0
			for hurt in event.get("afflicted", []):
				if str(hurt.get("unit", "")) != local_id:
					continue
				var words: String = str(hurt.get("kind", "")).capitalize()
				if str(hurt.get("kind", "")) == "die_lock":
					words = "Straight shattered · die locked"
					for id in hurt.get("dice", []):
						_locked_by[str(id)] = {"by": str(hurt.get("by", "")), "name": _foe_name(str(hurt.get("by", "")), "the Prismarch")}
				_later_do(0.7 + 0.25 * float(said), func() -> void: _float_at(_hp_bar, words, DeepUi.BAD, 16))
				said += 1
			for entry in event.get("hands", []):
				if str(entry.get("unit", "")) != local_id:
					continue
				if not entry.get("locked", []).is_empty():
					_later_do(1.1, func() -> void: _float_at(_tray_box, "%s locked" % DeepUi.plural(entry.locked.size(), "die", "dice"), DeepUi.BAD, 16))
			_camera.nudge(Vector3(0, 0.08, -0.15), 0.6)
			## The dice have already been thrown for this turn: what they paid is played over
			## the tray a beat later, once the solids have settled where they landed.
			var owed: Dictionary = _pending_dues
			var back: Dictionary = _pending_regrown
			var crowns: Array = _pending_crowns
			_pending_dues = {}
			_pending_regrown = {}
			_pending_crowns = []
			_later_do(0.55, func() -> void:
				_dice_regrown(back)
				_dice_dues(owed, _dice_views.keys())
				_crowns_ring(crowns))
			## A Hall of Mirrors took its price for the matches the opening throw landed (W3).
			for toll in event.get("tolled", []):
				if str(toll.get("unit", "")) == local_id:
					var paid: Dictionary = toll
					_later_do(0.95, func() -> void: _toll_paid(paid))
		"resolution_begin":
			DeepAudio.play("resolve", {"volume": 0.75})
			_announce("Resolve", DeepUi.ACCENT, "", 0.5)
			_camera.punch(-3.0, 0.8)
			_screen_fx.blink(DeepUi.ACCENT, 0.06)
		"rail_begin":
			if _page_for(unit_id) != null:
				_show_resonance(int(event.get("resonance", 0)), _page_for(unit_id))
				## Nothing on this rail fires: said once, and the rail sags as one beat (P3).
				if bool(event.get("nothing_fires", false)) and _is_shown(unit_id):
					var quiet_page: Page = _page_for(unit_id)
					DeepAudio.play("gem_fizzle", {"volume": 0.6 if unit_id == local_id else 0.45})
					if quiet_page.resonance_box != null and is_instance_valid(quiet_page.resonance_box):
						_quiet_float(quiet_page.resonance_box, "Nothing fires", DeepUi.MUTED, 16)
		"gem_fire":
			_gem_fire(event)
			_jagged_paid(event)
			if str(event.get("unit", "")) != local_id and not event.get("crowned", []).is_empty():
				_passive_pays(str(event.get("unit", "")))
			if str(event.get("unit", "")) == local_id:
				_crowns_ring(event.get("crowned", []))
				if int(event.get("backlash", 0)) > 0:
					DeepAudio.play("enemy_strike", {"volume": 0.5})
					if int(event.get("socket", -1)) >= 0 and int(event.get("socket", -1)) < _socket_cards.size():
						_burst(self, _center_of(_socket_cards[int(event.socket)]), Color("ff8ad8"), 12, 130.0, 0.45, 4.0)
					_screen_fx.wound(0.4)
					_float_at(_hp_bar, "−%d Backlash" % int(event.backlash), Color("ff8ad8"), 18)
				## Blood the gem asked for (Bloodletting) is paid as it fires: the bar drops now, so
				## the number says why.
				if int(event.get("hp_cost", 0)) > 0:
					_float_at(_hp_bar, "−%s" % DeepUi.number(int(event.hp_cost)), DeepUi.BAD, 18)
				## The price took the last of it (a Bruise): down by their own gem.
				if bool(event.get("downed", false)):
					_screen_fx.wound(0.8)
					_announce("You are down", DeepUi.BAD, "The party fights on" if _party_standing() else "", 1.6)
				if bool(event.get("damped", false)):
					_float_at(_resonance_box, "Dampened", Color("c8b8ff"), 14)
			## A Refractor drinking in a color it had not seen: a point of Strength more.
			for fed in event.get("fed", []):
				var drinker: CrystalCreature = _creature(str(fed.get("unit", "")))
				if drinker != null:
					var hue := Color("#" + str(DeepContent.color(str(fed.get("color", ""))).get("hue", "c8a8ff")))
					drinker.flash(1.4)
					_fx.rise(drinker.centre(), hue, 14, 0.5)
					_float_world(drinker.centre() + Vector3(0, 0.7, 0), "+1 Strength", hue, 15)
		"rail_spent":
			_rail_spent(event)
		"gem_fizzle":
			_gem_fizzle(event)
		"birthstone":
			_birthstone_fire(event)
			_jagged_paid(event)
		"reroll":
			if str(event.get("unit", "")) == local_id:
				_later_do(0.4, func() -> void:
					_dice_dues(event.get("dues", {}), event.get("dice", []))
					_crowns_ring(event.get("crowned", [])))
				if not event.get("toll", {}).is_empty():
					var paid: Dictionary = event.toll
					_later_do(0.45, func() -> void: _toll_paid(paid))
				## The last reroll spent, there is nothing left to decide: the hand locks itself
				## once its dice have been seen to land. Unlock takes it back.
				_later_do(1.3, _lock_if_spent)
		"flip":
			_passive_pays(str(event.get("unit", "")))
			if str(event.get("unit", "")) == local_id:
				DeepAudio.play("die_settle", {"volume": 0.8})
				_float_at(_tray_box, "Turned over to %d" % int(event.get("value", 0)), DeepUi.ACCENT_HI, 16)
		"enemy_begin":
			var who: String = str(event.get("unit", ""))
			var up: CrystalCreature = _creature(who)
			if up != null:
				## Its turn: it lights up where it stands and a ring goes out under it.
				up.flash(0.8)
				_fx.ring_wave(Vector3(up.global_position.x, 0.0, up.global_position.z), Color(DeepUi.BAD, 0.7), 1.2, 0.4, 0.08)
				if bool(event.get("emerged", false)):
					DeepAudio.play_at(global_position + _to_screen(up.centre()), "rock_break", {"volume": 0.8})
					_fx.puff(Vector3(up.global_position.x, 0.3, up.global_position.z), Color(0.5, 0.42, 0.35), 24, 1.2, 1.4, 1.0)
					_fx.shards(Vector3(up.global_position.x, 0.2, up.global_position.z), Color(0.55, 0.5, 0.45), 12, 4.0, 0.14, 1.0)
					_camera.add_trauma(0.35)
					_float_world(up.global_position + Vector3(0, up.anchor.y, 0), "Erupts!", Color("ffd06a"), 20)
				var charge: Dictionary = event.get("charge", {})
				if bool(charge.get("broken", false)):
					_fx.shards(up.centre(), Color("ffe27a"), 16, 4.0, 0.12, 1.0)
					_float_world(up.centre() + Vector3(0, 0.6, 0), "Charge broken", DeepUi.GOOD, 22)
				elif int(charge.get("turns", 0)) > 0:
					_fx.rise(up.centre(), Color("ffe27a"), 30, 0.8)
					_float_world(up.centre() + Vector3(0, 0.6, 0), "Charging · %d" % int(charge.turns), Color("ffe27a"), 18)
				if int(event.get("flee_in", -1)) == 1:
					_float_world(up.global_position + Vector3(0, up.anchor.y, 0), "Its last turn here", DeepUi.ORE, 16)
				for grown in event.get("regrown", []):
					var back: CrystalCreature = _creature(str(grown))
					if back != null:
						back.spawn(0.1)
						_fx.rise(back.global_position, DeepUi.GOOD, 20, 0.8)
						_float_world(back.centre(), "Grows back", DeepUi.GOOD, 18)
				## Its guard comes down as it acts again: the barrier breaks.
				if bool(event.get("guard_ended", false)) and up.has_barrier():
					_fx.shards(up.barrier_point(), Color("dcd4ff"), 12, 3.0, 0.1, 0.9)
					up.set_barrier("")
				if int(event.get("heads_grown", 0)) > 0:
					DeepAudio.play_at(global_position + _to_screen(up.centre()), "rock_break", {"volume": 0.7})
					_fx.sparks(up.centre() + Vector3(0, 0.5, 0), Color("c070ff"), 40, 3.5, 0.8, 0.06)
					_fx.glow_burst(up.centre(), Color("c070ff"), 2.4, 0.5)
					up.flash(3.0)
					_float_world(up.centre() + Vector3(0, 1.1, 0), "Grows %d heads back · %d now" % [int(event.heads_grown), int(event.get("heads", 0))], Color("d8a6ef"), 20)
				if bool(event.get("held_back", false)):
					_fx.puff(up.centre(), Color("b8c84a"), 12, 0.7, 1.0, 0.5)
					_float_world(up.centre() + Vector3(0, 1.1, 0), "Held back: the count starts again", DeepUi.GOOD, 18)
				## What it has been counting toward comes now.
				for name in event.get("due", []):
					_fx.ring_wave(Vector3(up.global_position.x, 0.0, up.global_position.z), Color("ffb05a"), 3.5, 0.6)
					_float_world(up.global_position + Vector3(0, up.anchor.y + 0.6, 0), str(name) + "!", Color("ffb05a"), 22)
		"enemy_rise":
			_boss_rises(event)
		"enemy_end":
			var who: String = str(event.get("unit", ""))
			var down: CrystalCreature = _creature(who)
			if down != null and bool(event.get("burrowed", false)):
				DeepAudio.play_at(global_position + _to_screen(down.centre()), "rock_break", {"volume": 0.6})
				_fx.puff(Vector3(down.global_position.x, 0.3, down.global_position.z), Color(0.5, 0.42, 0.35), 20, 1.1, 1.2, 0.6)
				_float_world(down.global_position + Vector3(0, down.anchor.y, 0), "Burrows", Color("c8b8a0"), 18)
				down.burrow(true)
		"rail_end":
			var resonance: int = int(event.get("resonance", 0))
			## Second Wind is paid as the rail closes, on the Resonance it built: counted out.
			if not event.get("count", {}).is_empty():
				_second_wind(event)
			## The rail that closed says what it came to, on its own page if that page is up.
			var closing: Page = _page_for(unit_id)
			if closing != null and _is_shown(unit_id):
				if resonance >= 3:
					## The chain pays off a step higher for every stone in it.
					DeepAudio.from(closing.resonance_box, "resonance", {"pitch": 1.0 + 0.09 * float(mini(resonance, 8)), "volume": 0.8 if closing.mine else 0.6})
					_float_at(closing.resonance_box, "Resonance ×%s" % DeepUi.number(resonance), _resonance_color(resonance), 20)
					_burst(self, _center_of(closing.resonance_box), _resonance_color(resonance), 20 + mini(resonance, 30) * 4, 180.0, 0.7)
		"enemy_ability":
			_enemy_windup(event)
			_count_creature(event)
			_brace(event.get("tally", {}))
		"enemy_move":
			_brace({})
			_enemy_move(event)
		"tick":
			_leech_token += 1
			_hold_late(event.get("ticks", []))
			## Seep takes its share off everyone at one moment, under one waterline, in the first
			## of the round's beats (the sim counts one a tick); Poison, Burn and what mends follow.
			var seeps: Array = event.get("ticks", []).filter(func(tick: Variant) -> bool: return tick is Dictionary and str(tick.get("kind", "")) == "seep")
			var rest: Array = event.get("ticks", []).filter(func(tick: Variant) -> bool: return not (tick is Dictionary and str(tick.get("kind", "")) == "seep"))
			var from: float = 0.0
			if not seeps.is_empty():
				from = TICK_GAP * minf(2.0, float(seeps.size()))
				_law_fx.seep(seeps, from * 0.6, func() -> void:
					for tick in seeps:
						_animate_tick(tick))
			_animate_ticks(rest, from)
		"finale":
			_finale(event)
		"skip":
			var who: String = str(event.get("unit", ""))
			## A Combo Breaker that acts (`acts`: the third lost turn, the creature shakes
			## everything off and takes its action in the same turn) is not a skipped turn: no
			## stun sound, no stars, no "Stunned" over a creature about to move.
			var breaks_free: bool = bool(event.get("combo_breaker", false)) and bool(event.get("acts", false))
			if not breaks_free:
				DeepAudio.play("stun", {"volume": 0.7})
			if _creatures.has(who) and is_instance_valid(_creatures[who]):
				var creature: CrystalCreature = _creatures[who]
				if not breaks_free:
					_fx.stars(creature.global_position + Vector3(0, creature.anchor.y * 0.85, 0))
					_float_world(creature.global_position + Vector3(0, creature.anchor.y, 0), "Bound" if str(event.get("why", "")) == "bound" else "Stunned", Color("ffe27a"), 18)
				## Its opening is then told once, as the `enemy_begin` that follows (the sim carries
				## what the first run found in `resume`), so nothing of its turn's start plays twice.
				if bool(event.get("combo_breaker", false)):
					_float_world(creature.centre(), "Combo Breaker", DeepUi.INFO, 22)
					_fx.shield(creature.centre(), Vector3.FORWARD, DeepUi.INFO, 1.0, 0.5)
			elif who == local_id:
				_announce("Stunned", Color("ffe27a"), "Your rail sits this turn out", 0.9)
			elif _is_player(who):
				_float_at(_tab_anchor(who), "Stunned", Color("ffe27a"), 16)
		"battle_over":
			var won: bool = str(event.get("outcome", "")) == "victory"
			_won = won
			if won:
				_cash_out()
			_house_shown = false
			for player in state.get("players", []):
				_show_mood(str(player.get("id", "")))
			if won:
				DeepAudio.play("victory")
				var words: Array = _victory_words()
				_announce(str(words[0]), DeepUi.ACCENT_HI, str(words[1]), 2.2)
				_camera.victory()
				_screen_fx.blink(DeepUi.ACCENT, 0.25)
				for i in range(4):
					var color: Color = [DeepUi.ACCENT, DeepUi.GOOD, DeepUi.INFO, Color("c58bff")][i]
					_fx.sparks(Vector3(randf_range(-3, 3), 1.5, ARC_Z), color, 50, 6.0, 1.4, 0.07)
				_fx.flash(Vector3(0, 3, ARC_Z), DeepUi.ACCENT, 8.0, 14.0, 1.2, 2.0)
			else:
				DeepAudio.play("defeat")
				if bool(state.get("spar", false)):
					_announce("Beaten", DeepUi.BAD, "A bout in the pit: nothing is lost", 2.4)
				else:
					_announce("The party falls", DeepUi.BAD, "Everything loose will be salvaged", 2.4)
				_camera.defeat()
				var tween := create_tween()
				tween.tween_property(_screen_fx, "desaturate", 0.85, 1.4)
				_screen_fx.wound(1.0)

## How far apart one round's ticks land, so each number has the creature to itself: several
## ticks on one creature played together piled their numbers on one spot. The sim's "tick"
## event lasts this much longer for every tick after the first (`DeepBattle.TICK_GAP`).
const TICK_GAP: float = DeepBattle.TICK_GAP

func _animate_ticks(ticks: Array, from: float) -> float:
	## Every tick of one round, TICK_GAP apart from `from` seconds on; returns when the last
	## begins. The caller bumps `_leech_token` once for the round, so the Leech swells it pays
	## still count up as one.
	var at: float = from
	for tick in ticks:
		var landing: Dictionary = tick
		_later_do(at, func() -> void: _animate_tick(landing))
		at += TICK_GAP
	return maxf(from, at - TICK_GAP)

func _animate_tick(tick: Dictionary) -> void:
	if tick.has("lifeline"):
		_show_lifeline(str(tick.get("unit", "")), int(tick.lifeline))
	## One round of poison (or regrowth) on one unit, and whoever drank from it.
	var target_id: String = str(tick.get("unit", ""))
	var color: Color = DeepUi.POISON if str(tick.get("kind", "")) == "poison" else (Color("ff7a2a") if str(tick.get("kind", "")) == "burn" else DeepUi.GOOD)
	## Seep (the Tide Keystone's law) is health lost outright, said in the Tide's color; its
	## water and its sound are the room's, played once (`LawFx.seep`).
	var seeping: bool = str(tick.get("kind", "")) == "seep"
	if seeping:
		color = LawFx.light("SEEP")
	## Burning is a wound like poison; block soaking it shows as block lost.
	var hurt: bool = str(tick.get("kind", "")) in ["poison", "burn", "seep"]
	## Its bar moves now, not when the round began (`_hold_late`).
	if hurt:
		_land_late(tick, int(tick.get("amount", 0)), int(tick.get("soaked", 0)), target_id)
	else:
		_land_late(tick, -int(tick.get("amount", 0)), 0, target_id)
	if hurt and int(tick.get("amount", 0)) > 0:
		_react(target_id, "wince", 0.7)
	if str(tick.get("kind", "")) == "burn" and int(tick.get("soaked", 0)) > 0 and target_id == local_id:
		_float_at(_hp_bar, "%d burn blocked" % int(tick.soaked), DeepUi.BLOCK, 14)
	if hurt and int(tick.get("amount", 0)) + int(tick.get("soaked", 0)) > 0 and not _headless:
		var burning: bool = str(tick.get("kind", "")) == "burn"
		var where: Vector3 = Vector3.INF
		if target_id == local_id:
			where = _before_me(3.0, -0.5)
		elif _creatures.has(target_id) and is_instance_valid(_creatures[target_id]):
			where = (_creatures[target_id] as CrystalCreature).centre()
		if where != Vector3.INF:
			if burning:
				_fx.flames(where, 0.45, 0.6)
				_sound_at(where, "flame", 0.35)
			elif not seeping:
				_fx.bubbles(where, DeepUi.POISON, 12, 0.5, 0.9)
	if (bool(tick.get("risen", false)) or tick.has("released") or tick.has("heads_cut")) and _creatures.has(target_id) and is_instance_valid(_creatures[target_id]):
		_hit_extras(tick, _creatures[target_id], (_creatures[target_id] as CrystalCreature).centre())
	if _creatures.has(target_id) and is_instance_valid(_creatures[target_id]):
		var creature: CrystalCreature = _creatures[target_id]
		if not seeping:
			DeepAudio.play_at(global_position + _to_screen(creature.centre()), "poison" if hurt else "heal", {"volume": 0.5})
			_fx.puff(creature.centre(), color, 10, 0.6, 1.0, 0.5, true)
		_damage_float(creature.centre(), ("−" if hurt else "+") + DeepUi.number(int(tick.get("amount", 0))), color, 22)
		if hurt:
			creature.hit(0.3)
			creature.tick_flash(str(tick.get("kind", "")))
		if bool(tick.get("escorts", false)):
			_float_world(creature.centre() + Vector3(0, 0.5, 0), "fed by its tendrils", DeepUi.GOOD, 13)
		_thresholds(tick, creature)
		if bool(tick.get("killed", false)):
			_deathburst(tick, creature)
			_kill(creature)
			## A Warden that a tick finished: its brood keeps its plates until it runs.
			for entry in tick.get("routed", []):
				var runner: CrystalCreature = _creature(str(entry.get("unit", "")))
				if runner != null:
					runner.set_meta("dying", true)
					if not _held.has(str(entry.unit)):
						_hold_moves({str(entry.unit): [int(entry.get("hp", 0)), 0, 1]})
			_rout(tick.get("routed", []))
	elif target_id == local_id and not hurt and int(tick.get("amount", 0)) <= 0:
		## Regrowth on a lapidary already whole.
		_quiet_float(_hp_bar, "Full", DeepUi.MUTED, 18)
	elif target_id == local_id:
		if not seeping:
			DeepAudio.play("poison" if hurt else "heal", {"volume": 0.6})
		_float_at(_hp_bar, ("−" if hurt else "+") + DeepUi.number(int(tick.get("amount", 0))), color, 22)
		_screen_fx.blink(color, 0.1)
	elif _is_player(target_id):
		_float_at(_vital_anchor(target_id), ("−" if hurt else "+") + DeepUi.number(int(tick.get("amount", 0))), color, 16)
		_tab_flash(target_id, color)
	## Leech: every poison that bites pays the Apothecary her Resonance, counted up over her
	## bar for as long as this round of poison keeps biting.
	for leech in tick.get("leech", []):
		var drinker: String = str(leech.get("unit", ""))
		if not _is_player(drinker):
			continue
		var token: int = _leech_token
		var beat: int = int(_leech_beat.get(drinker, [0, 0])[1]) + 1 if int(_leech_beat.get(drinker, [-1, 0])[0]) == token else 0
		_leech_beat[drinker] = [token, beat]
		var name: String = str(DeepBattle.player(state, drinker).get("passive", {}).get("name", "Leech"))
		var amount: int = int(leech.get("amount", 0))
		_later_do(0.14 * float(beat), func() -> void:
			if drinker == local_id:
				DeepAudio.play("heal", {"volume": 0.45})
			elif _tab_anchor(drinker) != null:
				_tab_flash(drinker, DeepUi.GOOD)
			_swell(drinker, name, "heal", amount, -token))

func _birthstone_fire(event: Dictionary) -> void:
	## The Birthstone at the end of a rail lights, then every tier the hand earned is called
	## out by name and counted on its own (the number Resonance multiplies, Resonance itself
	## streaming out of the rail's counter, the figure), and lands, before the next is called:
	## a Rally's Rank guards, then its File strikes.
	var unit_id: String = str(event.get("unit", ""))
	var mine: bool = unit_id == local_id
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var stone: Dictionary = DeepStone.birthstone_for(unit)
	var color: Color = GemMesh.tint(stone) if not stone.is_empty() else DeepUi.ACCENT
	## Its own bezel when its player's page is up, their tab when it is not.
	var page: Page = _page_for(unit_id)
	var shown: bool = page != null and _is_shown(unit_id) and page.birthstone_card != null and is_instance_valid(page.birthstone_card)
	var anchor: Control = page.birthstone_card if shown else _tab_anchor(unit_id)
	if not bool(event.get("fired", false)):
		if anchor != null and shown:
			_quiet_float(anchor, "fizzle", DeepUi.DIM, 13)
			anchor.modulate = Color(0.6, 0.6, 0.7, 1.0)
			var tween := create_tween()
			tween.tween_property(anchor, "modulate", Color.WHITE, 0.6)
		return
	var lit: Array = event.get("tiers", []).filter(func(x: Dictionary) -> bool: return bool(x.get("active", false)))
	## A penalty tier (a Bust) is a loss, so it lights red, and alone it bursts red too.
	var penalties: Array = stone.get("tiers", []).filter(func(x: Dictionary) -> bool: return bool(x.get("penalty", false))).map(func(x: Dictionary) -> String: return str(x.get("name", "")))
	var busted: bool = lit.all(func(x: Dictionary) -> bool: return penalties.has(str(x.get("name", ""))))
	## Their face goes with it: their own Birthstone face, or a flinch for a Bust.
	_react(unit_id, "wince" if busted else "birthstone", 1.8)
	## High Roller's moments: a Bust snuffs the streak out at once; the Jackpot's slot machine
	## pays when its own tier is reached, below.
	if mine and not _headless:
		if busted and penalties.size() > 0 and _streak_fx != null:
			_streak_fx.snuff()
			_screen_fx.blink(Color(0.55, 0.65, 0.85), 0.25)
			_later_do(0.3, func() -> void: _fx.coins(_purse(), _purse() + Vector3(0, -1.6, 0.4), 8))
	if bool(event.get("doubled", false)) and anchor != null and not _headless:
		_float_at(_resonance_anchor(unit_id), "On Fire ×2", StreakFx.HOT, 18)
	## The Changing Face: the other face from last turn's, paying double and more. Her motley
	## bursts off the tray and the room is told how much.
	if int(event.get("change", 0)) > 0 and not _headless:
		var pays: int = int(event.change) + 1
		var face_tone: Color = MotleyFx.CRUEL if str(event.get("face", "")) == "odd" else MotleyFx.KIND
		if anchor != null:
			_float_at(_resonance_anchor(unit_id), "Changing Face ×%d" % pays, face_tone, 18)
		if mine:
			if _motley_fx != null:
				_motley_fx.change(str(event.get("face", "")), pays)
			_announce("CHANGING FACE", face_tone, "×%d" % pays, 1.1)
	if anchor != null:
		DeepAudio.from(anchor, "resonance", {"pitch": 1.1 + 0.08 * float(mini(lit.size(), 4)), "volume": 0.9, "gap": 0.02})
		var ring: SocketRing = anchor.get_node_or_null("Slot/Ring")
		if ring != null:
			ring.fire()
		DeepUi.spring(anchor, 0.24, 8.0, 0.55)
		if mine:
			DeepAudio.tap()
		_burst(self, _center_of(anchor), DeepUi.BAD if busted else color, 24 + 8 * lit.size(), 190.0, 0.6)
		if bool(event.get("replay", false)):
			_float_at(anchor, "Encore!", DeepUi.ACCENT_HI, 18)
	else:
		DeepAudio.play("resonance", {"volume": 0.7})
	## Everything the tiers will land is held on the bars until each lands, and a creature a
	## later tier kills is left standing for the blow.
	var landing: Array = []
	for entry in lit:
		landing.append_array(entry.get("effects", []))
	_mark_dying(landing)
	_hold_vitals(landing, unit_id)
	## The stone's own pieces see it light, before its tiers are called.
	if page != null and page.act != null and is_instance_valid(page.act):
		page.act.fired(event)
	var at: float = DeepBattle.BIRTH_LEAD
	var step: int = mini(_chain.fired, Tally.TOP_START)
	for entry in lit:
		_later_do(at, _birth_tier.bind(unit_id, entry, color, step, penalties.has(str(entry.get("name", "")))))
		if mine and not _headless and str(entry.get("trigger", {}).get("kind", "")) == "crowns" and int(entry.get("trigger", {}).get("need", 0)) >= 5:
			_later_do(at, _jackpot.bind(entry))
		at += DeepBattle.tier_span(entry)
		step = mini(step + 2, Tally.TOP_START + 2)
	_birth_purse(event, at + 0.3)

func _birth_tier(unit_id: String, entry: Dictionary, color: Color, step: int, loss: bool) -> void:
	## One lit tier: its count over the Birthstone (or, small, over its player's tab), then
	## what it does, leaving from the stone as the figure flies.
	if state.is_empty():
		return
	var mine: bool = unit_id == local_id
	var count: Dictionary = entry.get("count", {})
	var effects: Array = entry.get("effects", [])
	## Each tier's blows are their own, for a Riposte growing off them.
	_blow_token[unit_id] = int(_blow_token.get(unit_id, 0)) + 1
	_close_swell(unit_id)
	var page: Page = _page_for(unit_id)
	var shown: bool = page != null and _is_shown(unit_id) and page.birthstone_card != null and is_instance_valid(page.birthstone_card)
	var span: float = DeepBattle.birth_span(count)
	var tone: Color = DeepUi.BAD if loss else color
	## A tier that only attacks, with every creature already down, is not played (P3).
	if bool(entry.get("unopposed", false)):
		return
	## A tier that came to nothing (no Resonance to multiply, a heal at full health) gets no
	## plate and lands nothing: a small grey pill says so for a glance (F1, November 13, 2026).
	if count.has("nothing"):
		if not _headless and is_inside_tree():
			_nothing_pill(_birth_anchor(unit_id), str(count.get("name", "")), str(count.nothing), shown)
		return
	if not count.is_empty() and not _headless and is_inside_tree():
		var plate: ResonanceCount = _resonance_plate(unit_id, tone, step, shown)
		plate.gem_anchor = _birth_anchor.bind(unit_id)
		plate.destination = _figure_destination.bind(str(count.get("kind", "")), effects)
		plate.blaze = _kills(effects)
		plate.on_fuse = _count_fused
		add_child(plate)
		plate.play_tier(count)
	var go := func() -> void:
		var anchor: Control = _birth_anchor(unit_id)
		var origin: Vector3 = _control_world(anchor, 1.6) if anchor != null else _origin_for(unit_id, -1)
		if anchor != null and _is_shown(unit_id):
			DeepUi.spring(anchor, 0.18, 6.0, 0.4)
		## A stone with pieces of its own may play the tier its own way (a Bandit's prizes jump
		## out of its pay table); it lands the numbers through `_animate_effects` all the same.
		var act: Control = page.act if page != null and _is_shown(unit_id) else null
		if act != null and is_instance_valid(act) and act.tier(entry, effects, origin, tone):
			return
		_animate_effects(effects, origin, tone, mine, anchor, 1.0, unit_id)
	if span <= 0.0:
		go.call()
	else:
		_later_do(span, go)

func _nothing_pill(anchor: Control, title: String, why: String, shown: bool) -> void:
	## "Second Wind · nothing to heal": a count that came to nothing, said small and grey over
	## where its plate would have stood, for as long as the rules gave it (BIRTH_GLANCE and the
	## landing after), then gone. It takes no pointer.
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return
	anchor = _shown_anchor(anchor)
	var pill := PanelContainer.new()
	pill.name = "NothingPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.z_index = 60
	pill.add_theme_stylebox_override("panel", DeepUi.capsule(pill, Color(0.09, 0.1, 0.14, 0.92), Color(DeepUi.MUTED, 0.55), 1, 10, 2))
	var row := DeepUi.hbox(pill, 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var points: int = 13 if shown else 11
	var named := DeepUi.label(row, title, points, Color(DeepUi.PAPER, 0.78))
	named.add_theme_font_override("font", DeepUi.bold_font())
	DeepUi.label(row, " · " + why, points, DeepUi.MUTED)
	add_child(pill)
	pill.reset_size()
	var at: Vector2 = anchor.global_position + Vector2(anchor.size.x * 0.5, 0.0) - global_position
	if _in_float_lane(anchor):
		at.y = minf(at.y, _float_lane(global_position.x + at.x, pill.size.x * 0.5 + 6.0) - global_position.y)
	pill.position = Vector2(clampf(at.x - pill.size.x * 0.5, 8.0, maxf(8.0, size.x - pill.size.x - 8.0)), at.y - pill.size.y - 6.0).round()
	pill.modulate.a = 0.0
	var fade := pill.create_tween()
	fade.tween_property(pill, "modulate:a", 1.0, 0.09)
	fade.tween_interval(DeepBattle.BIRTH_GLANCE + DeepBattle.BIRTH_LAND)
	fade.tween_property(pill, "modulate:a", 0.0, 0.25)
	fade.tween_callback(pill.queue_free)

func _birth_anchor(unit_id: String) -> Control:
	## A Birthstone's bezel while its player's page is up, else their tab.
	var page: Page = _page_for(unit_id)
	if page != null and _is_shown(unit_id) and page.birthstone_card != null and is_instance_valid(page.birthstone_card):
		return page.birthstone_card
	return _tab_anchor(unit_id)

func _resonance_plate(unit_id: String, tone: Color, step: int, shown: bool) -> ResonanceCount:
	## A count paid on a player's Resonance, wired to where its pieces come from: their rail's
	## Resonance count, their dice, their rerolls, their pot and purse.
	var mine: bool = unit_id == local_id
	var plate := ResonanceCount.new()
	plate.chain = _chain
	plate.start_step = step
	plate.color = tone
	plate.compact = not shown
	plate.volume = 1.0 if mine else (0.8 if shown else 0.45)
	plate.rumbles = mine
	plate.placement = "above"
	plate.ceiling = _dock_top
	plate.tick = DeepSoundBank.tick_sound("WHITE")
	plate.die_anchor = _counted_die.bind(unit_id) if shown else Callable()
	plate.flow_from = _resonance_anchor.bind(unit_id)
	plate.coef_anchor = func() -> Control: return _reroll_button if mine and _is_shown(unit_id) else null
	plate.pot_anchor = _pot_anchor.bind(unit_id)
	plate.bank_anchor = func() -> Control: return _bank_control() if mine else null
	plate.on_bank = _bank_moved.bind(unit_id)
	plate.on_pot = _pot_shows.bind(unit_id)
	return plate

func _resonance_anchor(unit_id: String) -> Control:
	## A player's Resonance count while their page is up, else their tab.
	var page: Page = _page_for(unit_id)
	if page != null and _is_shown(unit_id) and page.resonance_box != null and is_instance_valid(page.resonance_box):
		return page.resonance_box
	return _tab_anchor(unit_id)

func _figure_destination(kind: String, effects: Array) -> Vector2:
	## Where a counted figure flies as what it does leaves: the creature it lands on, the
	## health bar (or the tab) of the player a guard or a heal goes to, or the pyrite purse.
	if kind == "gold":
		var purse: Control = _purse_spot()
		return purse.get_global_rect().get_center() if purse != null else Vector2.INF
	for effect in effects:
		if str(effect.get("kind", "")) != kind:
			continue
		var target: String = str(effect.get("target", ""))
		var creature: CrystalCreature = _creature(target)
		if creature != null and not _camera.is_position_behind(creature.centre()):
			return global_position + _to_screen(creature.centre())
		var bar: Control = _vital_anchor(target) if _is_player(target) else null
		if bar != null:
			return bar.get_global_rect().get_center()
	return Vector2.INF

func _second_wind(event: Dictionary) -> void:
	## Second Wind, counted out as the rail closes: the rerolls left unspent, times the
	## Resonance the rail built, and the heal it comes to flown into the health bar.
	var unit_id: String = str(event.get("unit", ""))
	var count: Dictionary = event.get("count", {})
	var healed: int = int(event.get("healed", 0))
	var heal: Array = [ {"kind": "heal", "target": unit_id, "amount": int(count.get("amount", healed)), "healed": healed}]
	var page: Page = _page_for(unit_id)
	var shown: bool = page != null and _is_shown(unit_id)
	## At full health it heals nothing: a grey pill over their face, no count (F1, Nov 13).
	if count.has("nothing"):
		if not _headless and is_inside_tree():
			var face: Control = page.face if shown and page.face != null else _tab_anchor(unit_id)
			_nothing_pill(face, str(count.get("name", "Second Wind")), str(count.nothing), shown)
		return
	_passive_pays(unit_id, DeepBattle.birth_span(count) + PassiveTag.PAY_SECONDS)
	_hold_vitals(heal)
	var plate: ResonanceCount = _resonance_plate(unit_id, DeepUi.GOOD, mini(_chain.fired, Tally.TOP_START), shown)
	plate.gem_anchor = func() -> Control:
		var on: Page = _page_for(unit_id)
		return on.face if on != null and _is_shown(unit_id) and on.face != null else _tab_anchor(unit_id)
	plate.destination = _figure_destination.bind("heal", heal)
	add_child(plate)
	plate.play_tier(count)
	_later_do(DeepBattle.birth_span(count), func() -> void:
		_animate_effects(heal, Vector3.ZERO, DeepUi.GOOD, unit_id == local_id, null, 1.0, unit_id))

# --- passives that pay as blows land ---------------------------------------------------------

func _swell(id: String, title: String, kind: String, amount: int, token: int) -> void:
	## A figure over a player's bar that grows with every blow one gem of theirs lands (a
	## Riposte's guard) or every poison that pays them (a Leech): a step up the scale each
	## time, and flown into the bar once nothing more has landed for a moment. A new gem's
	## blows close the last one's and start again.
	var held: Dictionary = _swells.get(id, {})
	if not held.is_empty() and int(held.token) != token:
		_close_swell(id)
		held = {}
	if held.is_empty():
		var page: Page = _page_for(id)
		var shown: bool = page != null and _is_shown(id)
		var plate: ResonanceCount = null
		if not _headless and is_inside_tree():
			plate = ResonanceCount.new()
			plate.chain = Tally.Chain.new()
			plate.chain.reset()
			plate.start_step = 0
			plate.compact = not shown
			plate.color = DeepUi.BLOCK if kind == "block" else DeepUi.GOOD
			plate.volume = 0.9 if id == local_id else 0.5
			plate.rumbles = id == local_id
			plate.placement = "above"
			plate.ceiling = _dock_top
			plate.tick = DeepSoundBank.tick_sound("BLUE" if kind == "block" else "GREEN")
			plate.gem_anchor = func() -> Control:
				var on: Page = _page_for(id)
				return on.face if on != null and _is_shown(id) and on.face != null else _tab_anchor(id)
			plate.destination = func() -> Vector2:
				var bar: Control = _vital_anchor(id)
				return bar.get_global_rect().get_center() if bar != null else Vector2.INF
			add_child(plate)
			plate.open_swell(title, kind)
		held = {"plate": plate, "token": token, "total": 0, "kind": kind, "timer": 0}
		_swells[id] = held
	held.total = int(held.total) + amount
	held.timer = int(held.timer) + 1
	_passive_pays(id)
	if held.plate != null and is_instance_valid(held.plate):
		(held.plate as ResonanceCount).swell(amount)
	var mark: int = int(held.timer)
	_later_do(0.7, func() -> void:
		var still: Dictionary = _swells.get(id, {})
		if not still.is_empty() and int(still.token) == token and int(still.timer) == mark:
			_close_swell(id))

func _close_swell(id: String) -> void:
	## The swell flies into the bar, and the guard it carried lands there with it.
	var held: Dictionary = _swells.get(id, {})
	_swells.erase(id)
	if held.is_empty():
		return
	if held.plate != null and is_instance_valid(held.plate):
		(held.plate as ResonanceCount).close_swell()
	if str(held.kind) == "block":
		var total: int = int(held.total)
		_later_do(0.2, func() -> void:
			_land_vitals(id, 0, -total)
			if id == local_id:
				DeepAudio.play("block", {"volume": 0.6})
				_float_at(_hp_bar, "+%s block" % DeepUi.number(total), DeepUi.BLOCK, 18))

# --- the Gambler's pot and purse -------------------------------------------------------------

func bank_shown(id: String, live: int, battle: Dictionary = {}) -> int:
	## What a player's purse should read in the strip over the fight: `live` (what the bank
	## holds now), unless coins are still on their way out of it or into it, or House Money
	## has yet to be seen leaving it. `battle` is the fight as the strip reads it, which may
	## be newer than the one this screen has been shown.
	if _bank_held.has(id):
		return int(_bank_held[id])
	var unit: Dictionary = DeepBattle.player(battle, id)
	return live + int(unit.get("pot", 0)) if _house_due(unit, battle) else live

func _house_due(unit: Dictionary, battle: Dictionary) -> bool:
	## The reader is the Gambler, his first turn is still being chosen and House Money has not
	## been seen going onto the table: the pot reads empty and the purse whole until it is.
	return not _house_shown and not _headless and str(unit.get("id", "")) == local_id and str(unit.get("passive", {}).get("kind", "")) == "pot_share" and int(unit.get("pot", 0)) > 0 and int(battle.get("turn", 0)) == 1 and str(battle.get("phase", "")) == "planning"

func _bank_live(id: String) -> int:
	## What the bank holds this moment of the fight: what they came down with, and whatever
	## the fight has taken out or put in since (a stake, a Wager, a Golden face).
	var unit: Dictionary = DeepBattle.player(state, id)
	return maxi(0, int(unit.get("ore", 0)) + int(unit.get("pyrite_delta", 0)))

func _bank_control() -> Control:
	var found: Variant = bank_anchor.call() if bank_anchor.is_valid() else null
	return found as Control if found is Control and is_instance_valid(found) and (found as Control).is_inside_tree() else null

func _bank_moved(delta: int, unit_id: String) -> void:
	## Coins have left the purse (or come back to it): it reads that much less (or more).
	if _bank_held.has(unit_id):
		_bank_held[unit_id] = int(_bank_held[unit_id]) + delta
	if unit_id == local_id:
		bank_changed.emit(delta)

func _purse_spot() -> Control:
	## Where pyrite the reader wins or spends is said: over the purse on the strip, or failing
	## that over their Resonance line in the dock.
	var purse: Control = _bank_control()
	return purse if purse != null else _local_page.resonance_box

func _pot_shows(value: int, unit_id: String) -> void:
	## The pot reads a new figure: the coins staked have landed on it, or the table took it.
	_pot_held[unit_id] = value
	_sync_tabs()

func _pot_anchor(unit_id: String) -> Control:
	## The pot among a player's buffs, or the buffs themselves while it is empty.
	var tab: SeatTab = _tab_of(unit_id) if unit_id != local_id else _my_tab
	if tab == null or not is_instance_valid(tab):
		return null
	var chip: Control = tab.chips.chip_for("pot")
	return chip if chip != null else (tab.chips if tab.chips.is_visible_in_tree() else _tab_anchor(unit_id))

func _hold_purse(unit_id: String, pot: int, bank: int) -> void:
	## The pot and the purse read `pot` and `bank` until the coins of what follows have moved;
	## the truth again `seconds` later, whatever happened.
	_pot_held[unit_id] = pot
	if unit_id == local_id:
		_bank_held[unit_id] = bank
		bank_changed.emit(0)
	_sync_tabs()

func _free_purse(unit_id: String) -> void:
	_pot_held.erase(unit_id)
	_sync_tabs()
	if _bank_held.has(unit_id):
		_bank_held.erase(unit_id)
		bank_changed.emit(0)

func _birth_purse(event: Dictionary, span: float) -> void:
	## A Birthstone moving pyrite (an Ante's stake, a Raise, All In, a Bust) has already moved
	## it by the time it is shown: the pot and the purse go back to how they stood, and each
	## tier's count moves them as its coins fly.
	var unit_id: String = str(event.get("unit", ""))
	var was: int = -1
	var moved: int = 0
	for entry in event.get("tiers", []):
		var pot: Dictionary = entry.get("count", {}).get("pot", {})
		if not bool(entry.get("active", false)) or pot.is_empty():
			continue
		if was < 0:
			was = int(pot.get("was", 0))
		moved += int(pot.get("moved", 0))
	if was < 0:
		return
	_hold_purse(unit_id, was, _bank_live(unit_id) + moved)
	_later_do(span, _free_purse.bind(unit_id))

func _house_money() -> void:
	## House Money, as the Gambler's first turn opens: a tenth of his purse carried onto the
	## table, coin by coin, under its name.
	if _house_shown or _headless or not is_inside_tree():
		return
	var unit: Dictionary = me()
	var pot: int = int(unit.get("pot", 0))
	if str(unit.get("passive", {}).get("kind", "")) != "pot_share" or pot <= 0 or int(state.get("turn", 0)) != 1:
		return
	if str(state.get("phase", "")) != "planning":
		## Locked in before it could be shown: the purse already reads it gone.
		_house_shown = true
		return
	_hold_purse(local_id, 0, _bank_live(local_id) + pot)
	_house_shown = true
	var plate := ResonanceCount.new()
	plate.color = DeepUi.ORE
	plate.placement = "above"
	plate.ceiling = _dock_top
	plate.gem_anchor = func() -> Control: return _my_tab.chips if _my_tab != null and _my_tab.chips.is_visible_in_tree() else null
	add_child(plate)
	plate.call_only(str(unit.passive.get("name", "House Money")), "%d%% of your pyrite on the table" % int(unit.passive.get("amount", 10)))
	_later_do(0.45, func() -> void:
		var from: Control = _bank_control()
		var to: Control = _pot_anchor(local_id)
		_bank_moved(-pot, local_id)
		var landed := func() -> void:
			_free_purse(local_id)
			var chip: Control = _pot_anchor(local_id)
			if chip != null:
				DeepUi.spring(chip, 0.4, 8.0, 0.45)
				_float_at(chip, "+%d on the table" % pot, DeepUi.ORE, 16)
		if from == null or to == null:
			landed.call()
			return
		ResonanceCount.coins(self, from.get_global_rect().get_center(), to.get_global_rect().get_center(), pot, 0.6, landed))

func _cash_out() -> void:
	## The fight is won: everything the Gambler had on the table comes back to his purse.
	var unit: Dictionary = me()
	var pot: int = int(_shown(unit).get("pot", 0))
	if pot <= 0 or _headless or not is_inside_tree():
		return
	var said: Control = _pot_anchor(local_id)
	_float_at(said if said != null else _hp_bar, "Pot · +%d" % pot, DeepUi.ORE, 20)
	var landed := func() -> void:
		_pot_shows(0, local_id)
		bank_changed.emit(pot)
	## Looked up as the coins leave: the buffs may have been laid out again by then.
	_later_do(0.5, func() -> void:
		var from: Control = _pot_anchor(local_id)
		var to: Control = _bank_control()
		if from == null or to == null:
			landed.call()
			return
		ResonanceCount.coins(self, from.get_global_rect().get_center(), to.get_global_rect().get_center(), pot, 0.7, landed))

# --- passives as a turn opens ------------------------------------------------------------------

func _turn_opening() -> void:
	## What a passive does as the reader's turn opens, said without holding them up: Study's
	## reroll counted onto the button, House Money going onto the table.
	_house_money()
	var unit: Dictionary = me()
	var passive: Dictionary = unit.get("passive", {})
	if str(passive.get("kind", "")) == "extra_reroll" and int(unit.get("rerolls", 0)) > 0 and str(state.get("phase", "")) == "planning":
		_study(int(passive.get("amount", 1)), str(passive.get("name", "Study")))

func _study(amount: int, title: String) -> void:
	## The reroll Study gives, thrown from the reader's face onto the reroll button, which
	## ticks up and shakes as it lands. The button works all the while: a reroll pressed
	## before it lands simply has it.
	if _headless or not is_inside_tree() or _reroll_button == null or not _reroll_button.is_visible_in_tree():
		return
	_study_lag = amount
	_study_until = Time.get_ticks_msec() + 900
	_sync()
	_later_do(0.3, func() -> void:
		_passive_pays(local_id)
		var face: Control = _local_page.face if _local_page != null and _local_page.face != null and _local_page.face.is_visible_in_tree() else _resonance_box
		var plate := ResonanceCount.new()
		plate.chain = Tally.Chain.new()
		plate.chain.reset()
		add_child(plate)
		var landed := func() -> void:
			if _study_lag <= 0:
				return
			_study_lag = 0
			_sync()
			DeepUi.spring(_reroll_button, 0.28, 7.0, 0.45)
			_burst(self, _center_of(_reroll_button), DeepUi.INFO, 16, 150.0, 0.45)
			DeepAudio.from(_reroll_button, "tally_mult", {"volume": 0.55, "pitch": 1.2, "vary": 0.0, "gap": 0.0})
		plate.toss(face.get_global_rect().get_center(), _reroll_button.get_global_rect().get_center(), "+%d" % amount, title, DeepUi.INFO, 0.3, landed, "reroll"))

func _stone_color(unit_id: String, socket: int, skill_key: String) -> Color:
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var rail: Array = unit.get("rail", [])
	if socket >= 0 and socket < rail.size() and rail[socket] is Dictionary:
		return DeepUi.color(DeepStone.color(rail[socket]))
	return DeepUi.color(str(DeepContent.skill(skill_key).get("color", "WHITE")))

func _color_key(unit_id: String, socket: int, skill_key: String) -> String:
	## What a stone rings as. Its color is what kind of thing it does, so it is also its voice.
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var rail: Array = unit.get("rail", [])
	if socket >= 0 and socket < rail.size() and rail[socket] is Dictionary:
		return DeepStone.color(rail[socket])
	return str(DeepContent.skill(skill_key).get("color", "WHITE"))

func _origin_for(unit_id: String, socket: int) -> Vector3:
	## Where a gem's light leaves from: its socket on the dock while its player's page is up,
	## else their tab.
	var card: Control = _gem_card(unit_id, socket)
	if card != null:
		return _control_world(card, 1.6)
	var tab: Control = _tab_anchor(unit_id)
	if tab != null:
		return _control_world(tab, 1.8)
	return _camera.global_position + (-_camera.global_transform.basis.z) * 1.5 + Vector3(0, -0.6, 0)

func _flawless_spark(unit_id: String, socket: int) -> void:
	## A Flawless line is doing something the gem alone would not: its gem sparkles and rings.
	if _headless:
		return
	var shown: bool = _is_shown(unit_id)
	var card: Control = _gem_card(unit_id, socket) if shown else _tab_anchor(unit_id)
	if card == null:
		return
	FlawlessFx.sparkle(self, _center_of(card) + global_position, 1.0 if shown else 0.6)
	DeepAudio.from(card, "flawless_glint", {"volume": 0.8 if unit_id == local_id else 0.45, "gap": 0.05})
	if shown:
		DeepUi.spring(card, 0.14, 5.0, 0.35)

func _flawless_ring(unit_id: String, socket: int, rang: int) -> void:
	## A Flawless line rang: the gem sparkles and a star flies to the rail's Resonance, which ticks
	## up as it lands. Whatever this gem's own sparks had still to land is folded into this count.
	var page: Page = _page_for(unit_id)
	if page == null:
		return
	page.ring_value = DeepRules.sat_add(page.ring_value, rang)
	var value: int = page.ring_value
	page.resonance_token += 1
	if _headless or not _is_shown(unit_id):
		_show_resonance(value, page)
		return
	_flawless_spark(unit_id, socket)
	var card: Control = _gem_card(unit_id, socket)
	FlawlessFx.mote(self, _center_of(card) + global_position if card != null else Vector2.INF, _center_of(page.resonance_box) + global_position, 0.28, func() -> void:
		_show_resonance(value, page)
		DeepUi.spring(page.resonance_box, 0.2, 4.0, 0.3)
		_burst(self, _center_of(page.resonance_box), FlawlessFx.tone(), 6, 90.0, 0.35, 4.0))

## What a Flawless line that works away from its gem's own firing says as it does.
const FLAWLESS_NOTES: Dictionary = {"kill": "+3 growth", "block_broken": "+2 growth", "charged_first": "First gem twice", "overflow_carat": "+1 carat instead",
	"overflow": "Overflow", "gilded": "Pyrite for the blow", "thorns": "Envenomed", "plague": "The Poison spreads", "restart_rail": "The rail starts over",
	"carry_rerolls": "Rerolls carried", "grow_die": "A die grows", "bound_phantoms": "Stolen dice"}

func _flawless_notes(event: Dictionary) -> void:
	## Lines that went off during this step: each gem sparkles and says what it did, as the blows
	## that set them off land (a gem's after its count, anything else now).
	var notes: Array = event.get("flawless_notes", [])
	if notes.is_empty():
		return
	var wait: float = DeepBattle.tally_span(event.get("tally", {})) if str(event.get("kind", "")) == "gem_fire" else 0.0
	_later_do(wait, func() -> void:
		for note in notes:
			var unit_id: String = str(note.get("unit", ""))
			var socket: int = -1
			var rail: Array = DeepBattle.player(state, unit_id).get("rail", [])
			for at in range(rail.size()):
				if rail[at] is Dictionary and str(rail[at].get("id", "")) == str(note.get("stone_id", "")):
					socket = at
			if socket < 0:
				continue
			_flawless_spark(unit_id, socket)
			var card: Control = _gem_card(unit_id, socket) if _is_shown(unit_id) else null
			if card != null and DeepBattle.count_pace(state) > 0.0:
				_float_at(card, str(FLAWLESS_NOTES.get(str(note.get("what", "")), "Flawless")), FlawlessFx.tone(), 15))

func _play_gem_effects(event: Dictionary, effects: Array, origin: Vector3, color: Color, mine: bool, magnitude: float) -> void:
	## What a gem did, and then what its Flawless line added: its own effects land, the gem sparkles
	## and rings, and only then does the extra go, on the beat the rules left for it. At the fastest
	## count they all go together, and the sparkle is the only sign there was anything to wait for.
	var unit_id: String = str(event.get("unit", ""))
	var socket: int = int(event.get("socket", -1))
	var bonus: Dictionary = event.get("flawless", {})
	var pace: float = float(bonus.get("pace", 1.0))
	## A blow that rings says which gem to sparkle as it lands. A change to the hand says which
	## gem made it, for the dice to wear its emblem (F2).
	for effect in effects:
		if int(effect.get("rang", 0)) > 0:
			effect.ring_socket = socket
		if str(effect.get("kind", "")) in REWRITES:
			effect.rewrite_by = str(event.get("skill", ""))
	var parts: Array = DeepBattle.flawless_parts(effects)
	var extra: Array = parts[1]
	if extra.is_empty() or pace <= 0.0:
		_animate_effects(effects, origin, color, mine, _gem_card(unit_id, socket), magnitude, unit_id)
		var counted: bool = bool(bonus.get("counted", false)) and pace > 0.0
		if not extra.is_empty() or (bool(bonus.get("on", false)) and not bool(bonus.get("quiet", false)) and not counted):
			_flawless_spark(unit_id, socket)
		return
	_animate_effects(parts[0], origin, color, mine, _gem_card(unit_id, socket), magnitude, unit_id)
	_later_do(DeepBattle.own_span(parts[0]), _flawless_spark.bind(unit_id, socket))
	_later_do(DeepBattle.follow_after(effects, pace), func() -> void:
		_animate_effects(extra, origin, FlawlessFx.tone(), mine, _gem_card(unit_id, socket), magnitude, unit_id))

func _mortar(event: Dictionary) -> void:
	## A Flawless Mortar lands as the turn opens: its gem sparkles, and a breath later the shot.
	var unit_id: String = str(event.get("unit", ""))
	var socket: int = int(event.get("socket", -1))
	var effects: Array = event.get("effects", [])
	_flawless_spark(unit_id, socket)
	_mark_dying(effects)
	_hold_vitals(effects, unit_id)
	_later_do(DeepBattle.FLAWLESS_BEAT * DeepBattle.count_pace(state), func() -> void:
		_animate_effects(effects, _origin_for(unit_id, socket), FlawlessFx.tone(), unit_id == local_id, _gem_card(unit_id, socket), 1.0, unit_id))

func _gem_unopposed(event: Dictionary) -> void:
	## A gem that only attacks, come up after the last creature fell: the rules resolved it (its
	## Resonance counts) but there is nothing to throw at, so it is not played. Its ring blinks
	## and the count moves on; no sound, no count, no bolt (P3, November 13, 2026).
	var unit_id: String = str(event.get("unit", ""))
	var page: Page = _page_for(unit_id)
	if page == null:
		return
	var socket: int = int(event.get("socket", -1))
	page.plays += 1
	_show_plays(page)
	page.last_fired = socket
	page.ring_value = int(event.get("resonance", 0))
	if _is_shown(unit_id) and socket >= 0 and socket < page.socket_cards.size():
		var card: Control = _gem_card(unit_id, socket)
		var ring: SocketRing = card.get_node_or_null("Slot/Ring") if card != null else null
		if ring != null:
			ring.fire()
	_show_resonance(int(event.get("resonance", 0)), page)

func _gem_fire(event: Dictionary) -> void:
	if bool(event.get("unopposed", false)):
		_gem_unopposed(event)
		return
	var unit_id: String = str(event.get("unit", ""))
	var mine: bool = unit_id == local_id
	## Played in full on its own socket while its player's page is up (the dock follows each
	## rail as it fires); on their tab, small, while it is not.
	var page: Page = _page_for(unit_id)
	var shown: bool = page != null and _is_shown(unit_id)
	var socket: int = int(event.get("socket", -1))
	var color: Color = _stone_color(unit_id, socket, str(event.get("skill", "")))
	var origin: Vector3 = _origin_for(unit_id, socket)
	var magnitude: float = clampf(float(event.get("magnitude", 1.0)), 0.5, 4.0)
	var voice: String = DeepSoundBank.gem_sound(_color_key(unit_id, socket, str(event.get("skill", ""))))
	var carry: float = clampf(0.5 + magnitude * 0.14, 0.45, 1.0) * (1.0 if mine else (0.8 if shown else 0.55))
	var tally: Dictionary = event.get("tally", {})
	## Each gem the rail fires starts its count a step further up the music's scale, and rings
	## a little higher itself, so a rail that keeps firing is heard to climb.
	var step: int = mini(_chain.fired, Tally.TOP_START)
	_chain.fired += 1
	var lift: float = 1.0 + 0.04 * float(step)
	var tab: Control = _tab_anchor(unit_id)
	if page != null:
		page.plays += 1
		_show_plays(page)
		## Which gem threw the phantoms it made, for the row over the tray; they fly in from it.
		var thrown: Array = []
		for effect in event.get("effects", []):
			if effect is Dictionary and str(effect.get("kind", "")) in ["phantom_roll", "phantom_high", "phantom_low", "phantom_step"]:
				for id in effect.get("dice", []):
					page.phantom_makers[str(id)] = {"socket": socket, "name": str(DeepContent.skill(str(event.get("skill", ""))).get("name", "a gem"))}
					thrown.append(str(id))
		if not thrown.is_empty():
			page.phantom_arriving = thrown
			var maker: Control = _gem_card(unit_id, socket)
			page.phantom_from = (maker.global_position + maker.size * 0.5) if maker != null else Vector2.ZERO
	if shown and socket >= 0 and socket < page.socket_cards.size():
		## A rider fires in the popout: it opens on its socket, turned to its page.
		_riders_firing(page, socket)
		var card: Control = _gem_card(unit_id, socket)
		DeepAudio.from(card, voice, {"volume": carry, "gap": 0.02, "pitch": lift})
		if mine:
			DeepAudio.tap()
		var ring: SocketRing = card.get_node_or_null("Slot/Ring")
		if ring != null:
			ring.fire()
		DeepUi.spring(card, 0.22, 8.0, 0.5)
		_burst(self, _center_of(card), color, 18, 170.0, 0.55)
		## What its blows will ring as they land (a Flawless Barrage) is held back until they do.
		var resonance: int = int(event.get("resonance", 0)) - int(event.get("rung", 0))
		page.ring_value = resonance
		if resonance > page.resonance_shown or int(event.get("gain", 0)) > 0:
			_resonance_flight(page, card, resonance, maxi(1, int(event.get("gain", 0))), color, bool(event.get("harmony", false)))
		elif resonance != page.resonance_shown:
			_show_resonance(resonance, page)
		## A gem in a socket that does not show its color rings for nothing: said over it, so
		## the greyed socket reads as the reason.
		if not bool(event.get("rang", true)):
			_float_at(card, "No Resonance", DeepUi.MUTED, 14)
		## A count says it on its own plate.
		if bool(event.get("retrigger", false)) and not tally.has("amount"):
			_float_at(card, "Again!", DeepUi.ACCENT_HI, 15)
		## Two of one color fired back to back ring together: a bow of their light between them.
		if bool(event.get("harmony", false)) and page.last_fired >= 0 and page.last_fired != socket:
			_harmony_bow(_gem_card(unit_id, page.last_fired), card, color)
	elif tab != null:
		DeepAudio.from(tab, voice, {"volume": carry, "gap": 0.02, "pitch": lift})
		DeepUi.spring(tab, 0.06, 2.0, 0.35)
	else:
		DeepAudio.play(voice, {"volume": carry, "gap": 0.02, "pitch": lift})
	if page != null:
		page.last_fired = socket
	var card_anchor: Control = _gem_card(unit_id, socket)
	if shown and not tally.has("amount"):
		## A count with a figure in it lays what the dice were worth on its own plate.
		_die_boost(card_anchor if card_anchor != null else page.tray_box, event, color)
	## A blow that kills is marked now, while its bolt waits for the count: the room must not
	## clear the creature away before it has been hit.
	_mark_dying(event.get("effects", []))
	## Its blows are its own: a Riposte growing off the last gem's is flown as this one fires.
	_blow_token[unit_id] = int(_blow_token.get(unit_id, 0)) + 1
	_close_swell(unit_id)
	var wait: float = _count_out(event, shown, color, step)
	## A count past counting is celebrated as its blows land.
	_watch_infinity(event, wait + 0.1)
	var effects: Array = event.get("effects", [])
	if wait > 0.0 or not DeepBattle.flawless_parts(effects)[1].is_empty():
		_hold_vitals(effects, unit_id)
	else:
		_hold_parry(effects, unit_id)
	if wait <= 0.0:
		_play_gem_effects(event, effects, origin, color, mine, magnitude)
		return
	_later_do(wait, _play_gem_effects.bind(event, effects, origin, color, mine, magnitude))

func _count_out(event: Dictionary, shown: bool, color: Color, step: int) -> float:
	## A gem's arithmetic, counted out over its socket (or, small, over its player's tab while
	## their page is not the one up) before what it does leaves it: the dice it read, what
	## multiplied them and the figure they came to. Returns how long the count takes, which is
	## how long the bolts wait: exactly the beat the rules reserved for it in the step (see
	## `DeepBattle.tally_span`).
	var tally: Dictionary = event.get("tally", {})
	var span: float = DeepBattle.tally_span(tally)
	if span <= 0.0:
		return 0.0
	var unit_id: String = str(event.get("unit", ""))
	var mine: bool = unit_id == local_id
	var socket: int = int(event.get("socket", -1))
	var anchor: Control = _gem_card(unit_id, socket) if shown else _tab_anchor(unit_id)
	if anchor == null:
		## Nowhere to count it, but the bolts still keep the step's time.
		return span
	var plate := Tally.new()
	plate.chain = _chain
	plate.start_step = step
	plate.color = color
	plate.compact = not shown
	plate.volume = 1.0 if mine else (0.8 if shown else 0.45)
	plate.skill = str(DeepContent.skill(str(event.get("skill", ""))).get("name", ""))
	var words: Array = [] if mine else [str(DeepBattle.player(state, unit_id).get("name", ""))]
	words.append(plate.skill)
	if bool(event.get("retrigger", false)):
		words.append("Again!")
	plate.caption = " · ".join(words.filter(func(w: Variant) -> bool: return not str(w).is_empty()))
	plate.gem_anchor = _gem_card.bind(unit_id, socket) if shown else _tab_anchor.bind(unit_id)
	plate.keep_clear = _slab_rects
	if shown:
		plate.slide_clear = _tab_rects
	plate.die_anchor = _counted_die.bind(unit_id) if shown else Callable()
	plate.destination = _tally_destination.bind(event)
	plate.ceiling = _dock_top
	plate.placement = "above"
	plate.rumbles = mine
	plate.tick = DeepSoundBank.tick_sound(_color_key(unit_id, socket, str(event.get("skill", ""))))
	plate.blaze = _kills(event.get("effects", []))
	plate.on_fuse = _count_fused
	add_child(plate)
	plate.play(tally)
	return span

## Effects that carry what they landed inside them (`hits`): an Appraise's blows, an Invert's
## answers, an Arpeggio's notes, a Bandit's prizes, a Quilt's gifts.
const NESTED_KINDS: Array = ["appraise", "invert_previous", "arpeggio", "prize", "quilt"]

func _kills(effects: Array) -> bool:
	## Whether any blow among these finishes what it hits.
	for effect in effects:
		if not effect is Dictionary:
			continue
		if str(effect.get("kind", "")) == "damage":
			for hit in [effect] + effect.get("splash", []):
				if hit is Dictionary and bool(hit.get("killed", false)):
					return true
		elif str(effect.get("kind", "")) in NESTED_KINDS and _kills(effect.get("hits", [])):
			return true
	return false

func _count_fused(_total: int, blazing: bool) -> void:
	## A figure that will finish what it hits shakes the room as it is fused.
	if not blazing or _camera == null:
		return
	_camera.punch(-2.5, 0.3)
	_camera.add_trauma(0.18)
	_screen_fx.kick(0.35)

func _count_creature(event: Dictionary) -> void:
	## A creature's blow counted beside its nameplate before it lands: the dice it rolled for
	## it, the mine's weight, what every blow of its carries on top. An octave under the rail's
	## counts, and on fire when it would put the reader down.
	var tally: Dictionary = event.get("tally", {})
	var id: String = str(event.get("unit", ""))
	var plate_node: Variant = _plates.get(id, null)
	if tally.is_empty() or plate_node == null or not is_instance_valid(plate_node) or stage.walking():
		return
	var foe: Dictionary = DeepBattle.enemy(state, id)
	var creature: CrystalCreature = _creature(id)
	var plate := Tally.new()
	plate.chain = Tally.Chain.new()
	plate.chain.reset()
	plate.register = 0.5
	plate.volume = 0.7
	plate.rumbles = false
	plate.compact = false
	## In the lane over the tags, never on a neighbour's tag (P7, November 21, 2026).
	plate.placement = "lane"
	plate.avoid = _tag_rects_global
	plate.mult_glyph = "depth"
	plate.color = creature.tint if creature != null else DeepUi.BAD
	plate.caption = str(event.get("move", ""))
	plate.skill = str(event.get("move", ""))
	plate.gem_anchor = _creature_plate.bind(id)
	plate.die_anchor = _creature_die.bind(id)
	## No destination: the figure fades where it was counted, beside the creature; the hit
	## popup on the reader's bar already says where the blow landed.
	var mine: Dictionary = _shown(me())
	plate.blaze = not mine.is_empty() and not bool(mine.get("downed", false)) and int(tally.get("amount", 0)) * maxi(1, int(tally.get("repeat", 1))) >= int(mine.get("hp", 0)) + int(mine.get("block", 0))
	add_child(plate)
	plate.play(tally)

func _brace(tally: Dictionary) -> void:
	## While a creature's blow is counted, the share of each player's health it would take
	## pulses at the end of their bars, on the dock and on the tabs, until it lands. An empty
	## tally lets go of all of them.
	for unit in state.get("players", []):
		var id: String = str(unit.get("id", ""))
		var share: float = 0.0
		var target: String = str(tally.get("target", ""))
		if str(tally.get("kind", "")) == "damage" and not bool(unit.get("downed", false)) and (target == "heroes" or target == id):
			var shown: Dictionary = _shown(unit)
			var blows: int = int(tally.get("amount", 0)) * maxi(1, int(tally.get("repeat", 1)))
			var loss: int = clampi(blows - int(shown.get("block", 0)), 0, int(shown.get("hp", 0)))
			share = float(loss) / float(maxi(1, int(shown.get("max_hp", 1))))
		var page: Page = _page_for(id)
		if page != null and page.hp_bar != null:
			page.hp_bar.preview = share
		var tab: SeatTab = _tab_of(id)
		if tab != null:
			tab.brace(share)

func _creature_plate(id: String) -> Control:
	var plate_node: Variant = _plates.get(id, null)
	return plate_node as Control if plate_node != null and is_instance_valid(plate_node) else null

func _creature_die(id: String, die_id: String) -> Control:
	## The mark of one of a creature's dice on its nameplate, for a count to point at.
	var plate_node: Variant = _plates.get(id, null)
	if plate_node == null or not is_instance_valid(plate_node):
		return null
	var dice: Array = DeepCreatures.effective_dice(DeepBattle.enemy(state, id))
	for index in range(dice.size()):
		if str(dice[index].get("id", "")) == die_id:
			return (plate_node as Plate).die_mark(index)
	return null

func _harmony_bow(from: Control, to: Control, tone: Color) -> void:
	## Two gems of one color fired back to back ring together: a bow of their light from the
	## one before to this one, sparks running along it, and the one before answers with a jolt.
	if from == null or to == null or _headless:
		return
	var a: Vector2 = _center_of(from) + Vector2(0, -from.size.y * 0.3)
	var b: Vector2 = _center_of(to) + Vector2(0, -to.size.y * 0.3)
	var top: Vector2 = (a + b) * 0.5 + Vector2(0, -26.0 - absf(b.x - a.x) * 0.18)
	var points := PackedVector2Array()
	for i in range(17):
		var t: float = float(i) / 16.0
		points.append(a.lerp(top, t).lerp(top.lerp(b, t), t))
	var bow := Line2D.new()
	bow.points = points
	bow.width = 0.0
	bow.default_color = Color(tone.lightened(0.4), 0.95)
	bow.joint_mode = Line2D.LINE_JOINT_ROUND
	bow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	bow.end_cap_mode = Line2D.LINE_CAP_ROUND
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bow.material = additive
	bow.z_index = 44
	add_child(bow)
	var tween := bow.create_tween()
	tween.tween_property(bow, "width", 6.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(bow, "width", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(bow, "modulate:a", 0.0, 0.45)
	tween.tween_callback(bow.queue_free)
	for k in range(4):
		var spark := TextureRect.new()
		spark.texture = DeepUi.glow_texture()
		spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spark.size = Vector2(22, 22)
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.modulate = Color(tone.lightened(0.6), 0.0)
		spark.material = additive
		spark.z_index = 45
		bow.add_child(spark)
		var run := spark.create_tween()
		run.tween_interval(0.04 * float(k))
		run.tween_method(func(t: float) -> void:
			spark.position = a.lerp(top, t).lerp(top.lerp(b, t), t) - spark.size * 0.5
			spark.modulate.a = sin(PI * t), 0.0, 1.0, 0.26)
	DeepUi.spring(from, 0.14, 5.0, 0.4)
	_later_do(0.27, func() -> void:
		_burst(self, b, tone, 14, 120.0, 0.4))

func _gem_card(unit_id: String, socket: int) -> Control:
	## A rail's card (or rider chip) for a socket, while its player's page is the one up.
	var page: Page = _page_for(unit_id)
	if page == null or not _is_shown(unit_id) or socket < 0 or socket >= page.socket_cards.size():
		return null
	## A rider's own disc, while the popout lays its socket's riders out.
	if page.riders_pop != null and is_instance_valid(page.riders_pop):
		var disc: Control = page.riders_pop.element_for(socket)
		if disc != null:
			return disc
	var card: Variant = page.socket_cards[socket]
	return card if card is Control and is_instance_valid(card) else null

func _counted_die(die_id: String, unit_id: String = "") -> Control:
	## The die a count points at: in its player's tray, or among their phantoms; null if it is
	## not on screen.
	var whose: String = local_id if unit_id.is_empty() else unit_id
	var page: Page = _page_for(whose)
	if page == null or not _is_shown(whose):
		return null
	for views in [page.dice_views, page.phantom_views]:
		var view: Variant = views.get(die_id, null)
		if view is Control and is_instance_valid(view):
			return view
	return null

func _slab_rects() -> Array:
	## The delver's slab standing up out of the dock on the desk, which a gem's count laid over
	## its socket keeps clear of (lane foes; the hotbar lane's slab, November 30, 2026).
	var out: Array = []
	if DeepUi.phone:
		return out
	var page: Page = _page_for(_shown_owner())
	var block: Control = page.block if page != null and page.block != null else (_local_page.block if _local_page != null else null)
	if block != null and is_instance_valid(block) and block.is_visible_in_tree():
		out.append(block.get_global_rect())
		## The slab's ground and its paper rule are drawn outside the block's own rect (they run
		## to the screen's edge and its foot): a count kept clear of the block
		## alone still stood over the slab's top corner (verify-b, November 30, 2026).
		for part in [block.get("field"), block.get("rule")]:
			if part is Control and is_instance_valid(part) and (part as Control).is_visible_in_tree():
				out.append((part as Control).get_global_rect())
	return out

func _tab_rects() -> Array:
	## The party's seat tabs standing up from the dock's top at the desk's left edge, which a gem's
	## count laid over its socket steps right of (UI audit, December 9, 2026). None alone, and none
	## on the phone, whose counts already stand clear of its narrower plates.
	var out: Array = []
	if DeepUi.phone or _tab_bar == null or not _tab_bar.is_visible_in_tree():
		return out
	for tab in _tab_bar.get_children():
		if tab is SeatTab and (tab as SeatTab).face.is_visible_in_tree():
			out.append((tab as SeatTab).face.get_global_rect())
	return out

func _dock_top() -> float:
	## How low a count's plate may sit: straight on top of the dock and the tab along it. The
	## buffs and troubles riding over the tab get no room of their own (the owner's call): a
	## count is brief, and lifting it clear of them left a gap over the dock.
	if _dock == null:
		return INF
	var top: float = _dock.get_global_rect().position.y - 6.0
	if _my_tab != null and _my_tab.face.is_visible_in_tree():
		top = minf(top, _my_tab.face.get_global_rect().position.y - 6.0)
	## A socket's riders laid out over the dock (the popout): a count stands clear over it,
	## never through its discs and names (November 16, 2026).
	var pop: Control = _riders_pop_open()
	if pop != null:
		top = minf(top, pop.get_global_rect().position.y - 6.0)
	return top

func _riders_pop_open() -> Control:
	## The riders popout open on the page in the dock, or null.
	var page: Page = _page_for(_shown_owner())
	if page == null or page.riders_pop == null or not is_instance_valid(page.riders_pop):
		return null
	var pop: Control = page.riders_pop
	return pop if pop.is_visible_in_tree() and not pop.is_queued_for_deletion() else null

func _tally_destination(event: Dictionary) -> Vector2:
	## Where a gem's counted figure flies as its bolt leaves (see `_figure_destination`).
	return _figure_destination(str(event.get("tally", {}).get("kind", "")), event.get("effects", []))

func _mark_dying(effects: Array) -> void:
	## Every creature these effects killed, marked as dying before its blow is drawn, so the
	## room leaves it standing for a bolt still on its way (see `_place_creatures`).
	for effect in effects:
		if not effect is Dictionary:
			continue
		match str(effect.get("kind", "")):
			"damage":
				for hit in [effect] + effect.get("splash", []):
					if hit is Dictionary and bool(hit.get("killed", false)):
						var struck: CrystalCreature = _creature(str(hit.get("target", effect.get("target", ""))))
						if struck != null:
							struck.set_meta("dying", true)
							_brace_rout(hit.get("routed", []))
			"appraise", "invert_previous", "arpeggio", "prize", "quilt":
				_mark_dying(effect.get("hits", []))
			"tick_poison":
				for tick in effect.get("ticks", []):
					if tick is Dictionary and bool(tick.get("killed", false)):
						var ticked: CrystalCreature = _creature(str(tick.get("unit", "")))
						if ticked != null:
							ticked.set_meta("dying", true)
							_brace_rout(tick.get("routed", []))
		_mark_dying(effect.get("poison_spread", []))

func _brace_rout(routed: Array) -> void:
	## A Warden's brood, sent running by the blow that kills it: it stays standing until that
	## blow is seen to land (see `_rout`), and runs anyway if that bolt never comes (a long
	## count is over well inside this).
	if routed.is_empty():
		return
	for entry in routed:
		var runner: CrystalCreature = _creature(str(entry.get("unit", "")))
		if runner != null:
			runner.set_meta("dying", true)
	_later_do(8.0, _rout.bind(routed, 0.0))

func _rout(routed: Array, after: float = 0.4) -> void:
	## The boss is down and its brood breaks: one after another they run for the dark, each
	## plate going with its creature. Each runs once, however many bolts the killing blow was.
	var order: int = 0
	for entry in routed:
		var id: String = str(entry.get("unit", ""))
		var runner: CrystalCreature = _creature(id)
		if runner == null or bool(runner.get_meta("routed", false)):
			continue
		runner.set_meta("routed", true)
		_later_do(after + 0.15 * float(order), func() -> void:
			_land_vitals(id, int(entry.get("hp", 0)), 0)
			var still: CrystalCreature = _creature(id)
			if still != null:
				_flee(still, int(entry.get("stolen", 0))))
		order += 1

func _die_anchor(die_id: String) -> Control:
	## The die in the tray, or the tray itself when that die is not on screen.
	if _dice_views.has(die_id) and is_instance_valid(_dice_views[die_id]):
		return _dice_views[die_id]
	return _tray_box

func _held_control(held: WeakRef, fallback: Control = null) -> Control:
	## A control a later beat holds by a weak reference: itself while it stands, else `fallback`
	## (or null). A lambda that captured the control outright errored when it was freed first.
	var still: Object = held.get_ref() if held != null else null
	if still is Control and not (still as Control).is_queued_for_deletion():
		return still as Control
	return fallback if fallback != null and is_instance_valid(fallback) else null

func _purse() -> Vector3:
	## Where pyrite ends up: the near corner of the room, under the reader's own hand.
	return _camera.global_position + (-_camera.global_transform.basis.z) * 1.4 + Vector3(0.8, -0.7, 0)

func _die_world(die_id: String) -> Vector3:
	## A point in the room over the tray, roughly under the die: the pile a coin flies from.
	var spread: float = 0.0
	var ids: Array = _dice_views.keys()
	if ids.has(die_id) and ids.size() > 1:
		spread = (float(ids.find(die_id)) / float(ids.size() - 1) - 0.5) * 2.4
	return _camera.global_position + (-_camera.global_transform.basis.z) * 2.4 + Vector3(spread, -1.1, 0)

func _dice_dues(dues: Dictionary, die_ids: Array = []) -> void:
	## What the dice themselves paid out this throw, played where it happened. A Crystal die
	## rings the Resonance count up, a Golden face and a Copper die send pyrite into the
	## purse, Blood takes its price out of the health bar, a Tally face climbs, and Glass
	## breaks. Nothing here decides anything: the fight already paid it.
	if dues.is_empty() or _headless:
		return
	var anchor: Control = _die_anchor(str(die_ids[0]) if not die_ids.is_empty() else "")
	## The dice played over below are held by weak references: a die the tray lets go of before
	## its beat comes round (a Glass die shattered, the tray laid out again) printed "Lambda
	## capture was freed" when a lambda held it outright (November 20, 2026).
	var anchor_ref: WeakRef = weakref(anchor)
	var resonance: int = int(dues.get("resonance", 0))
	if resonance > 0:
		var tone: Color = DiceIcons.material_palette("crystal").get("body", DeepUi.RESONANCE)
		## The count itself is the state's to say (the meter reads it off the unit, planning or
		## resolving); this is only the ring of the die that paid it.
		DeepAudio.from(_resonance_box, "resonance", {"volume": 0.55, "pitch": 1.15})
		_float_at(_resonance_box, "+" + DeepUi.number(resonance), tone, 18)
		_burst(self, _center_of(_resonance_box), tone, 10 + mini(resonance, 30) * 4, 110.0, 0.5)
		for id in die_ids:
			var lit: Control = _die_anchor(str(id))
			if lit != _tray_box:
				_burst(self, _center_of(lit), tone, 8, 70.0, 0.45)
	var pyrite: int = int(dues.get("pyrite", 0))
	if pyrite > 0:
		_later_do(0.14, func() -> void:
			DeepAudio.play("ore", {"volume": 0.6})
			_fx.coins(_die_world(str(die_ids[0]) if not die_ids.is_empty() else ""), _purse(), 4 + mini(10, pyrite))
			_float_at(_held_control(anchor_ref, _tray_box), "+%s pyrite" % DeepUi.number(pyrite), DeepUi.ORE, 18))
	var blood: int = int(dues.get("hp", 0))
	if blood > 0:
		var gore: Color = DiceIcons.material_palette("blood").get("body", DeepUi.BAD)
		_later_do(0.28, func() -> void:
			DeepAudio.play("hit_light", {"volume": 0.5})
			_float_at(_hp_bar, "-%d" % blood, gore, 20)
			var bled_at: Control = _held_control(anchor_ref, _tray_box)
			if bled_at != null:
				_burst(self, _center_of(bled_at), gore, 14, 90.0, 0.5))
		## Each Blood die that took it sends the blood to the reader's own health ring. These are
		## only ever the reader's dues (a teammate's reroll plays nothing here), and a die
		## whose page is not up plays nothing either (DiceView.blood_reroll).
		var ring: VitalsRing = _local_page.hp_bar
		for id in die_ids:
			var bled: Variant = _local_page.dice_views.get(str(id), null)
			if bled != null and is_instance_valid(bled) and is_instance_valid(ring) and str(bled.die.get("material", "")) == "blood":
				bled.blood_reroll(ring.get_global_rect().get_center())
	var beat: float = 0.42
	for climb in dues.get("climbed", []):
		var grown_ref: WeakRef = weakref(_die_anchor(str(climb.get("die", ""))))
		var shown: int = int(climb.get("value", 0))
		_later_do(beat, func() -> void:
			var grown: Control = _held_control(grown_ref, _tray_box)
			if grown == null:
				return
			DeepAudio.from(grown, "tally", {"volume": 0.6})
			_float_at(grown, "↑ %d" % shown, DiceIcons.face_kind_tint("tally"), 20)
			DeepUi.pulse(grown, 1.22, 0.35)
			_burst(self, _center_of(grown), DiceIcons.face_kind_tint("tally"), 12, 80.0, 0.5))
		beat += 0.16
	for broken in dues.get("shattered", []):
		var lost_ref: WeakRef = weakref(_die_anchor(str(broken)))
		var shards: Color = DiceIcons.material_palette("glass").get("body", DeepUi.PAPER)
		_later_do(beat, func() -> void:
			DeepAudio.play("die_break", {"volume": 0.85})
			var lost: Control = _held_control(lost_ref, _tray_box)
			if lost == null:
				return
			_float_at(lost, "Shattered", shards, 20)
			_burst(self, _center_of(lost), shards, 26, 190.0, 0.7)
			_screen_fx.blink(DeepUi.PAPER, 0.05))
		beat += 0.18

func _crowns_ring(ids: Array) -> void:
	## All or Nothing: every crown that came up rings the rail once. Each glints gold where it
	## landed, and the count goes up by as many.
	if ids.is_empty() or _headless or not is_inside_tree():
		return
	_passive_pays(local_id)
	var box: Control = _local_page.resonance_box
	DeepAudio.from(box, "resonance", {"volume": 0.6, "pitch": 1.25})
	_float_at(box, "+%d" % ids.size(), StreakFx.BULB, 18)
	_burst(self, _center_of(box), StreakFx.BULB, 8 + 4 * ids.size(), 110.0, 0.5)
	for id in ids:
		var lit: Control = _die_anchor(str(id))
		if lit != null and lit != _tray_box:
			_burst(self, _center_of(lit), StreakFx.BULB, 10, 80.0, 0.45)
			DeepUi.pulse(lit, 1.15, 0.25)

func _bonus_rim(holder: Node, lent: bool) -> void:
	## A Hot Streak's bonus die wears a gold rim for the turn it was lent, and drops in burning.
	if holder == null or not holder is Control:
		return
	var rim: Panel = holder.get_node_or_null("BonusRim")
	if rim == null and lent:
		rim = Panel.new()
		rim.name = "BonusRim"
		var edge := DeepUi.flat(Color(0, 0, 0, 0), DeepUi.ORE, 2, 9)
		rim.add_theme_stylebox_override("panel", edge)
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.position = Vector2(-3, -3)
		rim.size = Vector2(DIE_EDGE + 6, DIE_EDGE + 6)
		holder.add_child(rim)
		if not _headless and holder.is_inside_tree():
			_burst(self, _center_of(holder as Control), StreakFx.EMBER, 26, 150.0, 0.6)
	if rim != null:
		rim.visible = lent

func _sync_streak(page: Page, unit: Dictionary) -> void:
	## The hot streak this turn rides on (DeepBattle's `streak`): the reader's own tray wears it,
	## and On Fire's doubled Resonance is written beside the count.
	var downed: bool = bool(unit.get("downed", false))
	var doubled: bool = bool(unit.get("resonance_doubled", false)) and not downed
	var mark: Label = page.resonance_box.get_node_or_null("Doubled") if page.resonance_box != null else null
	if mark == null and doubled and page.resonance_box != null:
		mark = DeepUi.title(page.resonance_box, "×2", 18, StreakFx.HOT)
		mark.name = "Doubled"
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_PASS
		mark.tooltip_text = "On Fire: High Roller reads double Resonance this turn."
	if mark != null:
		mark.visible = doubled
	if page.mine and _streak_fx != null:
		_streak_fx.set_level(0 if downed else int(unit.get("streak", 0)))

func _jackpot(entry: Dictionary) -> void:
	## Five crowns, as the Jackpot's own tier is reached: the slot machine pays. Time slows, bulbs
	## chase round the tray, each of the seven blows lands with a ring as the count lets them go,
	## and coins pour into the purse.
	if state.is_empty() or not is_inside_tree():
		return
	ScreenFx.hold(0.9, 0.35)
	if _streak_fx != null:
		_streak_fx.jackpot()
	_announce("JACKPOT", StreakFx.BULB, "Seven times seven", 1.6)
	DeepAudio.boom()
	var hit_at: Vector3 = _purse() + Vector3(0, 1.0, -1.0)
	for effect in entry.get("effects", []):
		var struck: CrystalCreature = _creature(str(effect.get("target", ""))) if str(effect.get("kind", "")) == "damage" else null
		if struck != null and is_instance_valid(struck):
			hit_at = struck.centre()
	var land: float = DeepBattle.birth_span(entry.get("count", {}))
	for index in range(7):
		_later_do(land + 0.13 * float(index), func() -> void: _fx.ring_wave(Vector3(hit_at.x, 0.0, hit_at.z), StreakFx.BULB, 1.8, 0.4, 0.1))
	_later_do(land + 1.0, func() -> void: _fx.coins(hit_at, _purse(), 26))

func _dice_regrown(regrown: Dictionary) -> void:
	## A die or a gem that was broken is back, the way its hero came down with it.
	if regrown.is_empty() or _headless:
		return
	for die in regrown.get("dice", []):
		var back: Control = _die_anchor(str(die.get("id", "")))
		DeepAudio.play("die_settle", {"volume": 0.7})
		_float_at(back, "%s, remade" % DeepDice.describe(die), DeepUi.INFO, 16)
	for socket in regrown.get("sockets", []):
		var at: int = int(socket)
		if at >= 0 and at < _socket_cards.size():
			DeepUi.pulse(_socket_cards[at], 1.2, 0.45)
			_float_at(_socket_cards[at], "Recut", DeepUi.INFO, 16)

func _die_boost(anchor: Control, event: Dictionary, color: Color) -> void:
	## What the dice themselves were worth to this gem: the materials that answered its
	## color, said on the gem that felt them.
	var boost: float = float(event.get("die_boost", 1.0))
	if boost <= 1.001 or anchor == null or not is_instance_valid(anchor):
		return
	var materials: Array = event.get("materials", [])
	var tone: Color = DiceIcons.material_palette(str(materials[0])).get("body", color) if not materials.is_empty() else color
	var named: Array = []
	for material in materials:
		var word: String = DeepDice.material_name(str(material))
		if not named.has(word):
			named.append(word)
	_float_at(anchor, "×%.2f %s" % [boost, ", ".join(named)], tone, 20)
	DeepUi.pulse(anchor, 1.26, 0.45)
	_burst(self, _center_of(anchor), tone, 18 + int(round(minf(boost, 20.0) * 6.0)), 200.0, 0.65)
	DeepAudio.from(anchor, "gleam", {"volume": 0.6, "pitch": 1.1})

func _later_do(seconds: float, work: Callable) -> void:
	## One beat of an effect's playback. Nothing here outlives the screen.
	if seconds <= 0.001 or _headless or not is_inside_tree():
		work.call()
		return
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			work.call())

func _animate_effects(effects: Array, origin: Vector3, color: Color, mine: bool, anchor: Control, magnitude: float = 1.0, by: String = "") -> void:
	## What a gem or a Birthstone did, animated effect by effect from where its light left —
	## one after another, not all at once. A skill that files a die and then throws five
	## bolts should read as exactly that: the file, a breath, then five bolts in a row. `by`
	## is the player whose rail it was: their page counts up what it dealt.
	var at: float = 0.0
	## Blows close up as they pile on, so a gem that lands twenty times over still plays inside
	## the step the rules reserved for it. `DeepBattle` owns the beat; this only follows it.
	var pace: float = DeepBattle.hit_pace(effects)
	for effect in effects:
		var kind: String = str(effect.get("kind", ""))
		var target_id: String = str(effect.get("target", ""))
		if effect.has("drunk_by"):
			## A Kaleidoscope drinking this gem's color: what the gem gives goes to it instead.
			var drinker: CrystalCreature = _creature(str(effect.drunk_by))
			if drinker != null:
				var gift: String = "+%d %s" % [int(effect.get("amount", 0)), kind.replace("_", " ")]
				## Held by a weak reference: a lambda that captures a creature freed before it
				## runs (a slime split, a kill) errors on the call even if it checks first.
				var drinker_ref: WeakRef = weakref(drinker)
				_later_do(at, func() -> void:
					var still: CrystalCreature = drinker_ref.get_ref() as CrystalCreature
					if still != null:
						_fx.projectile(origin, still.centre(), color, 0.25, 0.1, Callable(), 0.8)
						_float_world(still.centre() + Vector3(0, 0.8, 0), "Drinks it · " + gift, color, 16))
				at += 0.2
			continue
		match kind:
			"damage":
				var hits: Array = [effect] + effect.get("splash", [])
				## A blow that lands several times over throws one bolt for each, in quick
				## succession, rather than one fat bolt carrying the whole number.
				var over: int = maxi(1, int(effect.get("repeat", 1)))
				for hit in hits:
					var who: String = str(hit.get("target", target_id))
					var creature: CrystalCreature = _creature(who)
					if creature == null or not is_instance_valid(creature):
						continue
					var landing: Dictionary = hit.duplicate()
					## Which gem's blows these are, for a Riposte growing off them.
					landing.blow = int(_blow_token.get(by, 0))
					if bool(hit.get("killed", false)):
						creature.set_meta("dying", true)
					## Bigger numbers throw bigger, faster bolts.
					var weight: float = clampf(float(int(hit.get("hp_loss", 0)) + int(hit.get("absorbed", 0))) / 14.0, 0.0, 1.6)
					var fat: float = 0.09 + 0.035 * magnitude + 0.05 * weight
					var creature_ref: WeakRef = weakref(creature)
					for again in range(over):
						var when: float = at + DeepBattle.BOLT_GAP * pace * float(again)
						_later_do(when , func() -> void:
							var still: CrystalCreature = creature_ref.get_ref() as CrystalCreature
							if still != null:
								_fx.projectile(origin, still.centre(), color, 0.2, fat, _impact.bind(who, landing, color, mine, by), 0.6 + randf() * 0.5))
					at += DeepBattle.BOLT_GAP * pace * float(over)
					## A Renown's kill takes a Trophy: said over the stone as the blow lands.
					if hit.has("trophy") and anchor != null:
						var trophy_ref: WeakRef = weakref(anchor)
						_later_do(at + 0.2, func() -> void:
							var stone_at: Control = _held_control(trophy_ref)
							if stone_at != null:
								_float_at(stone_at, "+1 Trophy", color.lightened(0.35), 17))
				at += DeepBattle.HIT_BREATH * pace
				if not effect.get("poison_spread", []).is_empty():
					_animate_effects(effect.poison_spread, origin, DeepUi.POISON, mine, anchor, 1.0, by)
				if mine and effect.has("spent"):
					_float_at(_purse_spot(), "−%d Pyrite%s" % [int(effect.spent), " / +%d refund" % int(effect.refund) if effect.has("refund") else ""], DeepUi.ORE, 16)
			"appraise":
				if mine:
					_float_at(_purse_spot(), "%d appraised · %d Pyrite value" % [effect.get("appraised", []).size(), int(effect.get("value", 0))], DeepUi.ORE, 16)
				_animate_effects(effect.get("hits", []), origin, DeepUi.ORE, mine, anchor, magnitude, by)
			"invert_previous":
				## An Invert: said over its card, then what it turned around lands like any other gem's.
				if mine and anchor != null:
					_float_at(anchor, "Nothing to turn around" if bool(effect.get("nothing", false)) else "Inverted", color.lightened(0.3), 15)
				_animate_effects(effect.get("hits", []), origin, color, mine, anchor, magnitude, by)
			"arpeggio", "prize", "quilt":
				## A Birthstone's notes, prizes or gifts, where the stone's own pieces have not
				## played them (another player's stone, a stone lent): each lands like a gem's.
				if not bool(effect.get("nothing", false)):
					_later_do(at, _animate_effects.bind(effect.get("hits", []), origin, color, mine, anchor, magnitude, by))
					at += DeepBattle.hits_span(effect.get("hits", []))
			"second_act":
				## A Whole Cloth: said over the stone; the dice thrown again and the rail lighting
				## from its first socket are their own events.
				if not bool(effect.get("nothing", false)):
					DeepAudio.play("harmony", {"volume": 0.9})
					if anchor != null:
						_float_at(anchor, "The second act", DeepUi.ACCENT_HI, 18)
			"grow_dice":
				if not bool(effect.get("nothing", false)) and _page_for(by) != null and _is_shown(by):
					_float_at(_page_for(by).tray_box, "Every die a size bigger", color.lightened(0.3), 16)
					for id in effect.get("dice", []):
						var grown: Control = _counted_die(str(id), by)
						if grown != null:
							DeepUi.pulse(grown, 1.22, 0.45)
							_burst(self, _center_of(grown), color, 10, 110.0, 0.5, 4.0)
			"fight_count":
				## A Bloodroot's count of the 1s it has been shown: what it costs follows it.
				pass
			"gem_rank":
				if mine:
					for socket in effect.get("sockets", []):
						if int(socket) < _socket_cards.size():
							_float_at(_socket_cards[int(socket)], "+%d %s" % [int(effect.amount), str(effect.rank).capitalize()], Color.WHITE, 15)
			"void_copy":
				## An Echo's copies join the rail as it resolves, so the cards under them
				## may not have been rebuilt yet; whatever is there already is what floats.
				if mine:
					for socket in effect.get("sockets", []):
						if int(socket) < _socket_cards.size():
							_float_at(_socket_cards[int(socket)], "Void copy", DeepUi.ACCENT_HI, 15)
			"stake":
				if mine and effect.has("spent"):
					_float_at(_purse_spot(), "−%d Pyrite · next gem +%d%%" % [int(effect.spent), int(effect.amount)], DeepUi.ORE, 16)
			"block":
				var gained: int = int(effect.amount)
				var swell: float = clampf(float(gained) / 18.0, 0.0, 1.0)
				_later_do(at, func() -> void:
					if _is_player(target_id):
						_land_vitals(target_id, 0, -gained)
					DeepAudio.play("block", {"volume": (0.5 + 0.35 * swell) if target_id == local_id else 0.45})
					if target_id == local_id:
						_block_dome(gained, swell)
						_screen_fx.blink(DeepUi.BLOCK, 0.06 + swell * 0.22)
						_ward(DeepUi.BLOCK, "shield", swell, 5 + int(round(swell * 9.0)))
						_float_at(_hp_bar, "+%s block" % DeepUi.number(gained), DeepUi.BLOCK, 18 + int(round(swell * 14.0)))
					elif _is_player(target_id):
						_float_at(_vital_anchor(target_id), "+%s block" % DeepUi.number(gained), DeepUi.BLOCK, 16)
						_tab_flash(target_id, DeepUi.BLOCK))
				at += 0.2
			"heal", "revive":
				var healed: int = int(effect.get("healed", effect.amount))
				var pour: float = clampf(float(healed) / 20.0, 0.0, 1.0)
				var whole: bool = healed <= 0 and kind == "heal"
				_later_do(at, func() -> void:
					if _is_player(target_id):
						_land_vitals(target_id, -healed, 0)
					if whole:
						## Healing someone already whole: said quietly, not cheered as "+0".
						if target_id == local_id:
							_quiet_float(_hp_bar, "Full", DeepUi.MUTED, 18)
						elif _is_player(target_id):
							_quiet_float(_vital_anchor(target_id), "Full", DeepUi.MUTED, 15)
						return
					DeepAudio.play("heal", {"volume": 0.55 + 0.35 * pour})
					if target_id == local_id:
						var below: Vector3 = _camera.global_position + (-_camera.global_transform.basis.z) * 2.6 + Vector3(0, -1.4, 0)
						_fx.rise(below, DeepUi.GOOD, 16 + int(round(pour * 54.0)), 1.1 + pour * 1.0)
						_screen_fx.blink(DeepUi.GOOD, 0.06 + pour * 0.2)
						_ward(DeepUi.GOOD, "cross", pour, 5 + int(round(pour * 11.0)))
						_float_at(_hp_bar, "+" + DeepUi.number(healed), DeepUi.GOOD, 18 + int(round(pour * 16.0)))
					elif _is_player(target_id):
						_float_at(_vital_anchor(target_id), "+" + DeepUi.number(healed), DeepUi.GOOD, 16)
						_tab_flash(target_id, DeepUi.GOOD))
				at += 0.2
			"gold":
				if mine:
					DeepAudio.play("ore", {"volume": 0.7})
					var pile: Vector3 = Vector3(randf_range(-1.5, 1.5), 1.2, ARC_Z + 0.5)
					var home: Vector3 = _camera.global_position + (-_camera.global_transform.basis.z) * 1.4 + Vector3(0.8, -0.7, 0)
					_fx.coins(pile, home, 8 + mini(12, int(effect.amount)))
					_float_at(_purse_spot(), "+%s pyrite" % DeepUi.number(int(effect.amount)), DeepUi.ORE, 20)
			"poison", "stun", "curse", "remove_block", "dice_dread", "die_steal", "cleanse", "clouded", "marked", "dulled", "ward", "retain", "charged", "regeneration", "spikes", "thorns", "lifeline", "max_hp", "max_hp_loss":
				var creature: CrystalCreature = _creature(target_id)
				if creature != null and is_instance_valid(creature):
					var tone: Color = {"poison": DeepUi.POISON, "stun": Color("ffe27a"), "curse": Color("c58bff"), "remove_block": DeepUi.BLOCK}.get(kind, color)
					var landing: Dictionary = effect.duplicate()
					var creature_ref: WeakRef = weakref(creature)
					_later_do(at, func() -> void:
						var still: CrystalCreature = creature_ref.get_ref() as CrystalCreature
						if still != null:
							_fx.projectile(origin, still.centre(), tone, 0.3, 0.1, _afflict.bind(target_id, landing, tone), 1.0))
					at += 0.16
				elif target_id == local_id and kind == "cleanse":
					_fx.rise(_camera.global_position + (-_camera.global_transform.basis.z) * 2.6 + Vector3(0, -1.4, 0), Color.WHITE, 20, 1.2)
				elif target_id == local_id:
					_float_at(_effects, "Ward blocked" if bool(effect.get("warded", false)) else effect_float(kind, int(effect.amount)), color, 16)
				elif _is_player(target_id):
					_float_at(_tab_anchor(target_id), "Ward blocked" if bool(effect.get("warded", false)) else effect_float(kind, int(effect.amount)), color, 15)
			"resonance":
				## A Flawless White Seam's extra point flies up like any line that rings.
				if int(effect.get("rang", 0)) > 0 and effect.has("ring_socket"):
					_flawless_ring(by, int(effect.ring_socket), int(effect.rang))
				elif mine and anchor != null:
					_float_at(anchor, "Resonance", color.lightened(0.3), 13)
			"coin_flip":
				if mine and anchor != null:
					var called: String = "Heads!" if bool(effect.get("won", false)) else "Tails"
					if effect.has("won_again"):
						called = "Twice over!" if bool(effect.won_again) else "Back to even"
					_float_at(anchor, called, DeepUi.ORE, 15)
			"enrich_forever":
				## A Flawless Enrich goes for good, and its neighbours are the heavier for it.
				if not bool(effect.get("nothing", false)):
					if bool(effect.get("destroyed", false)):
						if anchor != null:
							_burst(self, _center_of(anchor), FlawlessFx.tone(), 40, 220.0, 0.8)
						DeepAudio.play("gem_shatter", {"volume": 0.8})
					for socket in effect.get("sockets", []):
						var kin: Control = _gem_card(by, int(socket))
						if kin != null:
							_float_at(kin, "+1 carat, for good" if bool(effect.get("destroyed", false)) else "+1 carat", FlawlessFx.tone(), 15)
			"restart_rail":
				## Said by its note, once, and only if it really did.
				if bool(effect.get("restarted", false)) and _page_for(by) != null:
					_page_for(by).outcomes.clear()
					_page_for(by).fired_figures.clear()
			"both_parities":
				## Equinox: every die is odd and even to the gems after it, this turn.
				if mine:
					_float_at(_tray_box, "Every die odd and even" + (" twice" if int(effect.get("times", 1)) > 1 else ""), Color.WHITE, 15)
			"strength_guard", "mortar", "poison_safe", "envenom_thorns", "gild_block", "carry_rerolls":
				if mine and anchor != null:
					var said: String = {"strength_guard": "Strength on Block", "mortar": "Mortar loaded", "poison_safe": "Poison is harmless", "envenom_thorns": "Thorns envenomed",
						"gild_block": "Blocked blows pay", "carry_rerolls": "Rerolls carry"}.get(kind, "")
					_float_at(anchor, said, FlawlessFx.tone(), 14)
			"phantom_high", "phantom_low", "phantom_roll", "phantom_step":
				## The phantoms themselves fly into the row over the tray (`_sync_phantoms`).
				if mine:
					var said: String = kind.replace("_", " ").capitalize()
					if kind == "phantom_step":
						said = "One step down" if str(effect.get("dir", "up")) == "down" else "One step up"
					_float_at(_tray_box, said, Color.WHITE, 15)
			"raise_low", "raise_high", "set_match", "graft_pairs", "flip_low", "flip_high", "rethrow", "gild", "upgrade_faces", "ratchet":
				if kind == "ratchet" and bool(effect.get("nothing", false)):
					continue
				if mine:
					## Zenith's and Nadir's say which way the faces went, and for how long.
					var said: String = kind.replace("_", " ").capitalize()
					if kind == "ratchet":
						said = ("Faces raised" if int(effect.get("step", 1)) > 0 else "Faces lowered") + (" for good" if bool(effect.get("permanent", false)) else "")
					_float_at(_tray_box, said, Color.WHITE, 15)
					for id in _dice_views:
						var view: Control = _dice_views[id]
						_burst(self, _center_of(view), color, 6, 80.0, 0.4, 4.0)
				if kind in REWRITES:
					_rewrite_dice(effect, by, color)
			"tick_poison", "poison_tick":
				## A Birthstone's round of poison on every creature, or a gem's (Confluence) on
				## its target: one tick at a time, each number landing on its own.
				_leech_token += 1
				var ticks: Array = effect.get("ticks", [])
				if not ticks.is_empty():
					at = _animate_ticks(ticks, at) + TICK_GAP
			"replay_rail":
				## Its name has been called out over the Birthstone; the rail going round again
				## is what is said here.
				if not bool(effect.get("nothing", false)):
					DeepAudio.play("harmony", {"volume": 0.9})
					if anchor != null:
						_float_at(anchor, "The rail plays again", DeepUi.ACCENT_HI, 18)
			"pot":
				## The pot is counted out over the Birthstone, coins and all.
				pass
			"stone_drop":
				DeepAudio.play("ore", {"volume": 0.9})
				_announce("Royal Flush", DeepUi.ORE, "A stone falls from the rock", 1.1)
				if anchor != null:
					_burst(self, _center_of(anchor), DeepUi.ORE, 40, 220.0, 0.9)
			_:
				if mine and anchor != null:
					_float_at(anchor, effect_word(kind), color.lightened(0.3), 13)

## How much block raises a ward in the room for the reader: below DOME_SMALL none (the badge's
## jump and the arc's flare on the ring say it), a small one low in the view up to DOME_FULL,
## and the whole ward before the lens from there.
const DOME_SMALL: int = 5
const DOME_FULL: int = 18

func _block_dome(gained: int, swell: float) -> void:
	## The guard the reader just took, as a ward in the room, sized by how much it was. A Guard
	## or a Hardening fires most turns, and a screen-wide dome for every few points of it was
	## the loudest thing of the turn, over both creatures as the rail's blows landed. Even the
	## big one stays thin enough to read the creatures and their plates through.
	if gained < DOME_SMALL or _camera == null:
		return
	var forward: Vector3 = -_camera.global_transform.basis.z
	if gained < DOME_FULL:
		## Low in the view, under the creatures' feet: its top half stands up out of the dock.
		var low: Vector3 = _camera.global_position + forward * 3.0 + Vector3(0, -0.8, 0)
		var grown: float = float(gained - DOME_SMALL) / float(DOME_FULL - DOME_SMALL)
		_fx.shield(low, _camera.global_position - low, DeepUi.BLOCK, 0.5 + grown * 0.18, 0.45 + grown * 0.15, 0.34, 1.2)
		return
	var ahead: Vector3 = _camera.global_position + forward * 2.2 + Vector3(0, -0.35, 0)
	_fx.shield(ahead, _camera.global_position - ahead, DeepUi.BLOCK, 0.7 + swell * 0.9, 0.5 + swell * 0.4, 0.3)

func _ward(tone: Color, glyph: String, strength: float, count: int) -> void:
	## What a heal or a guard looks like from inside the helmet: a wash of its color round
	## the edge of the view and a scatter of its own mark drifting up through it, both of
	## them as big as the number was. A three-point heal is a flicker; a twenty-point one
	## fills the screen.
	if _headless or not is_inside_tree():
		return
	for i in range(maxi(1, count)):
		var mark := GemIcons.glyph(self, glyph, 16.0 + strength * 22.0, Color(tone, 0.0))
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var from := Vector2(size.x * 0.5 + side * randf_range(size.x * 0.18, size.x * 0.46), size.y * randf_range(0.62, 0.92))
		mark.position = from
		var rise: float = randf_range(90.0, 200.0) * (0.6 + strength)
		var tween := mark.create_tween()
		tween.tween_interval(randf() * 0.22)
		tween.tween_property(mark, "modulate:a", 0.85, 0.16)
		tween.parallel().tween_property(mark, "position", from + Vector2(randf_range(-40.0, 40.0), -rise), 0.9 + strength * 0.5).set_trans(Tween.TRANS_SINE)
		tween.tween_property(mark, "modulate:a", 0.0, 0.3)
		tween.tween_callback(mark.queue_free)

static func hit_numbers(hit: Dictionary) -> Array:
	## What a blow on a creature says over it, [{text, block, size, beside}]: the health it took,
	## and what its Block took in Block's blue ("−14 Block") beside that, or in its place when the
	## Block took all of it (N3, the owner, December 6, 2026: a whole rail went into the Crabman's
	## Block, his health stayed 123 / 123, and nothing said why). A mirrored blow says so; one past
	## counting says nothing here (the Infinite mark is drawn instead).
	if hit.has("mirrored"):
		return [{"text": "Mirrored", "block": false, "size": 22}]
	var through: int = int(hit.get("hp_loss", 0))
	var soaked: int = int(hit.get("absorbed", 0))
	if DeepRules.infinite(through + soaked) or DeepRules.infinite(int(hit.get("raw", 0))):
		return []
	var out: Array = []
	if through > 0 or soaked <= 0:
		out.append({"text": "−" + DeepUi.number(through), "block": false, "size": 24 + mini(28, through)})
	if soaked > 0:
		var alone: bool = out.is_empty()
		out.append({"text": "−%s Block" % DeepUi.number(soaked), "block": true, "size": 24 + mini(28, soaked) if alone else 20 + mini(14, soaked), "beside": not alone})
	return out

func _impact(who: String, hit: Dictionary, color: Color, mine: bool, by: String = "") -> void:
	_land_vitals(who, int(hit.get("hp_loss", 0)), int(hit.get("absorbed", 0)))
	## A Flawless Barrage's hit that got past Block: its gem sparkles and the Resonance ticks up.
	if int(hit.get("rang", 0)) > 0 and hit.has("ring_socket"):
		_flawless_ring(by, int(hit.ring_socket), int(hit.rang))
	if not by.is_empty() and str(state.get("phase", "")) == "resolving":
		_count_dealt(int(hit.get("hp_loss", 0)) + int(hit.get("absorbed", 0)), by)
	## Riposte: every blow that lands raises the Rogue's guard by half her Resonance, counted up
	## blow by blow over her bar for as long as this gem keeps landing them.
	if int(hit.get("riposte", 0)) > 0 and _is_player(by):
		var passive: Dictionary = DeepBattle.player(state, by).get("passive", {})
		_swell(by, str(passive.get("name", "Riposte")), "block", int(hit.riposte), int(hit.get("blow", 0)))
	if hit.has("lifeline"):
		_show_lifeline(who, int(hit.lifeline))
	## The blow that killed a Warden sends its brood running, a beat after it lands.
	if bool(hit.get("killed", false)):
		_rout(hit.get("routed", []))
	var creature: CrystalCreature = _creature(who)
	if creature == null or not is_instance_valid(creature):
		if _law_fx != null:
			_law_fx.hit(hit, who)
		return
	## A boss down on its last point: the blow lands with a dull knock and takes nothing.
	if bool(hit.get("standing", false)):
		var dull: Vector3 = creature.centre()
		_sound_at(dull, "knock_dull", 0.7)
		creature.hit(0.25)
		_float_world(dull + Vector3(0, 0.6, 0), "0", Color("b9bdca"), 24)
		if _law_fx != null:
			_law_fx.hit(hit, who)
		return
	var foe: Dictionary = DeepBattle.enemy(state, who)
	var max_hp: float = float(maxi(1, int(foe.get("max_hp", 1)))) if not foe.is_empty() else 20.0
	var amount: int = int(hit.get("hp_loss", 0)) + int(hit.get("absorbed", 0))
	var ratio: float = clampf(float(amount) / max_hp, 0.0, 1.0)
	var at: Vector3 = creature.centre()
	var heft: String = "hit_light"
	if bool(hit.get("killed", false)) or ratio >= 0.4:
		heft = "hit_crit"
	elif ratio >= 0.15:
		heft = "hit_heavy"
	if mine:
		## A kill booms; any other blow struck taps, as the gem that struck it does.
		DeepAudio.haptic("boom" if bool(hit.get("killed", false)) else "tap")
	DeepAudio.play_at(global_position + _to_screen(at), heft, {"gap": 0.02, "volume": clampf(0.5 + ratio, 0.5, 1.0),
		"pitch": clampf(1.2 - ratio * 0.4, 0.82, 1.25)})
	if int(hit.get("absorbed", 0)) > 0:
		DeepAudio.play_at(global_position + _to_screen(at), "block", {"volume": 0.5, "gap": 0.02})
	creature.hit(clampf(ratio * 3.0, 0.3, 1.5))
	_fx.sparks(at, color, 18 + mini(40, amount * 2), 4.0 + ratio * 6.0, 0.6, 0.06)
	_fx.glow_burst(at, color, 1.2 + ratio * 3.0, 0.3)
	_fx.flash(at, color, 4.0 + ratio * 10.0, 7.0, 0.3, 0.8 + ratio)
	if int(hit.get("absorbed", 0)) > 0:
		_fx.shield(at + Vector3(0, 0, 0.6), _camera.global_position - at, DeepUi.BLOCK, 0.7, 0.4)
		## Its block takes the blow: blue shards fly off the shield (the body wears no crust
		## for block since November 16, 2026).
		_fx.shards(at + Vector3(0, 0.1, 0.5), DeepUi.BLOCK.lightened(0.3), 5 + mini(12, int(ratio * 30.0)), 2.5, 0.1, 0.8)
	_camera.add_trauma(0.1 + ratio * 0.55)
	if ratio >= 0.25 or bool(hit.get("killed", false)):
		_camera.punch(-4.0 - ratio * 4.0, 0.4)
		_camera.focus(at, 0.2, 0.6)
		_screen_fx.kick(0.5 + ratio)
		_fx.ring_wave(Vector3(at.x, 0.0, at.z), color, 2.5 + ratio * 3.0, 0.5)
		## A beat of stillness as it lands, longer the harder it was: the blow is felt rather
		## than only seen. The kill itself holds the clock for longer; see `_kill`.
		if not bool(hit.get("killed", false)):
			ScreenFx.hold(0.03 + 0.05 * minf(ratio, 1.0))
	## The health it took in the gem's own color for the rail on the dock (the reader's, or the one
	## being followed), lit enough to read on any body (`_damage_tone`); what its Block took in
	## Block's blue beside it, or in its place (`hit_numbers`). A blow past counting is said as
	## Infinite, the mark itself, whatever health it found to take.
	var watched: bool = mine or (not by.is_empty() and _is_shown(by))
	var number: Label = null
	var numbers: Array = hit_numbers(hit)
	if numbers.is_empty():
		_infinity_float(at + Vector3(0, 0.6, 0))
	for said in numbers:
		## Both from the same spot: the second stacks just over the first (`_unstack`), wherever
		## the first is put (over a tag it would land on, `_over_tags`).
		var soaked: bool = bool(said.get("block", false))
		var tone: Color = DeepUi.BLOCK if soaked else (color.lightened(0.35) if watched else DeepUi.PAPER)
		var landed: Label = _damage_float(at + Vector3(0, 0.6, 0), str(said.get("text", "")), tone, int(said.get("size", 24)))
		if number == null:
			number = landed
	## The laws that acted on this blow are shown as it lands, off its number where a law
	## takes its share from that (view/battle/law_fx.gd).
	if _law_fx != null:
		_law_fx.hit(hit, who, Rect2(number.position, number.get_minimum_size()) if number != null else Rect2())
	## A heavy blow's number lands with a jolt of its own.
	if number != null and (ratio >= 0.25 or bool(hit.get("killed", false))):
		DeepUi.shake(number, 9.0 + 9.0 * minf(ratio, 1.0), 0.32)
	if hit.has("drunk"):
		## A color it is drinking: the blow sinks into it and does nothing.
		var hue := Color("#" + str(DeepContent.color(str(hit.drunk)).get("hue", "c8a8ff")))
		_float_world(at + Vector3(-0.5, 0.9, 0), "Drunk", hue, 16)
		_fx.glow_burst(at, hue, 1.6, 0.4)
	if bool(hit.get("guarded", false)):
		_float_world(at + Vector3(-0.5, 1.2, 0), "Gathering · half", Color("ffe27a"), 14)
	if hit.has("mirrored"):
		## The color it mirrors throws the blow straight back at whoever threw it.
		_fx.beam(at, _camera.global_position + Vector3(0, -0.4, -1.0) if who != "" and str(hit.mirrored.get("target", "")) == local_id else at + Vector3(0, 2.0, 2.0), color, 0.35, 0.16)
		_reflected_blow(hit.mirrored, creature, Color("eef2ff"), "mirrored")
	if int(hit.get("capped", 0)) > 0:
		_float_world(at + Vector3(0.6, 1.0, 0), "Sturdy", Color("c8b8a0"), 16)
		_fx.shield(at + Vector3(0, -0.2, 0.4), Vector3.UP, Color("c8b8a0"), 1.0, 0.4)
	if bool(hit.get("shielded", false)):
		_float_world(at + Vector3(-0.6, 1.0, 0), "Shielded", Color("c8a8ff"), 14)
	if bool(hit.get("piercing", false)):
		_float_world(at + Vector3(0.4, 0.2, 0), "pierces", DeepUi.BAD, 13)
	for returned in hit.get("returned_gems", []):
		if str(returned.get("unit", "")) == local_id and int(returned.get("socket", -1)) < _socket_cards.size() and int(returned.get("socket", -1)) >= 0:
			_float_at(_socket_cards[int(returned.socket)], "Returned", DeepUi.ACCENT_HI, 15)
	if bool(hit.get("raw_drop", false)):
		_float_world(at + Vector3(0, 1.3, 0), "A stone!", DeepUi.ACCENT_HI, 18)
	_deathburst(hit, creature)
	if not hit.get("reflections", []).is_empty():
		creature.barrier_hit()
	for reflection in hit.get("reflections", []):
		_reflected_blow(reflection, creature, Color("c8b8ff"), "reflected")
	if hit.has("spikes"):
		_land_late(hit.spikes, int(hit.spikes.get("hp_loss", 0)), int(hit.spikes.get("absorbed", 0)))
		_enemy_effect(hit.spikes, creature)
	if not str(hit.get("split", "")).is_empty():
		_float_world(at + Vector3(0, 1.0, 0), "It splits!", Color("9fd8c8"), 18)
	## A mirror that took the blow breaks as it throws it back.
	if hit.has("mirrored") and creature != null and is_instance_valid(creature):
		_fx.shards(creature.barrier_point(), Color("eef2ff"), 14, 3.5, 0.1, 0.9)
		_sound_at(creature.barrier_point(), "gem_shatter", 0.5)
		creature.set_barrier("")
	_hit_extras(hit, creature, at)
	_thresholds(hit, creature)
	if bool(hit.get("killed", false)):
		_kill(creature)

func _count_dealt(amount: int, by: String) -> void:
	## A blow of a rail's has landed: its player's count of the turn takes it, whether their
	## page is up or not. Nothing on the dock shows it any more (Page.turn_dealt).
	var page: Page = _page_for(by)
	if amount <= 0 or page == null:
		return
	page.turn_dealt = DeepRules.sat_add(page.turn_dealt, amount)

func _thresholds(hit: Dictionary, creature: CrystalCreature) -> void:
	## What a creature does the moment its health falls far enough (the Hollow Crown calling
	## its magpies, the Spore Mother shedding everything), played as it falls.
	var creature_ref: WeakRef = weakref(creature) if creature != null and is_instance_valid(creature) else null
	for crossed in hit.get("thresholds", []):
		var at: Vector3 = creature.centre() if creature != null and is_instance_valid(creature) else Vector3(0, 1.2, ARC_Z)
		_later_do(0.25, func() -> void:
			_fx.ring_wave(Vector3(at.x, 0.0, at.z), Color("ffb0a0"), 3.0, 0.6)
			_float_world(at + Vector3(0, 1.2, 0), str(crossed.get("move", "")) + "!", Color("ffb0a0"), 22)
			for effect in crossed.get("effects", []):
				_enemy_effect(effect, creature_ref.get_ref() as CrystalCreature if creature_ref != null else null))

func _deathburst(hit: Dictionary, creature: CrystalCreature) -> void:
	## What a dying creature leaves behind: a Puffball's spores, a Spore Slime's burst,
	## played from where it stood a beat after the killing blow.
	var creature_ref: WeakRef = weakref(creature) if creature != null and is_instance_valid(creature) else null
	for burst in hit.get("deathburst", []):
		var at: Vector3 = creature.centre() if creature != null and is_instance_valid(creature) else Vector3(0, 1.0, ARC_Z)
		_later_do(0.3, func() -> void:
			_fx.ring_wave(Vector3(at.x, 0.0, at.z), DeepUi.POISON, 3.5, 0.6)
			_fx.puff(at, DeepUi.POISON, 40, 1.4, 1.6, 0.9, true)
			_fx.glow_burst(at, DeepUi.POISON, 2.4, 0.4)
			_float_world(at + Vector3(0, 1.0, 0), str(burst.get("move", "Burst")) + "!", DeepUi.POISON, 22)
			for effect in burst.get("effects", []):
				_enemy_effect(effect, creature_ref.get_ref() as CrystalCreature if creature_ref != null else null))

## The words a float says for an effect, in the names the cards use: the rules' keys were shown
## as they are ("Die Steal 1" over a Bound creature, November 20, 2026).
const EFFECT_WORDS: Dictionary = {"die_steal": "Bound", "dice_dread": "Dread", "remove_block": "Block broken", "max_hp": "Max health",
	"max_hp_loss": "Max health", "die_lock": "Locked", "lock_die": "Locked", "hold_gem": "Held", "steal_gold": "Pyrite stolen",
	"cloud_socket": "Clouded", "bury_socket": "Buried"}

static func effect_word(kind: String) -> String:
	return str(EFFECT_WORDS.get(kind, kind.replace("_", " ").capitalize()))

static func effect_float(kind: String, amount: int) -> String:
	## A status put on a lapidary, said as it lands: "Bound +1", "−5 max health", "−8 block".
	if kind == "max_hp_loss":
		return "−%s max health" % DeepUi.number(amount)
	if kind == "remove_block":
		return "−%s block" % DeepUi.number(amount)
	return "%s +%s" % [effect_word(kind), DeepUi.number(amount)]

func _afflict(who: String, effect: Dictionary, tone: Color) -> void:
	var creature: CrystalCreature = _creature(who)
	if creature == null or not is_instance_valid(creature):
		return
	var kind: String = str(effect.get("kind", ""))
	var at: Vector3 = creature.centre()
	if bool(effect.get("warded", false)) or bool(effect.get("immune", false)) or bool(effect.get("resisted", false)):
		_fx.shield(at, Vector3.FORWARD, DeepUi.INFO, 0.8, 0.4)
		_float_world(at, "Ward blocked" if bool(effect.get("warded", false)) else "Immune", DeepUi.INFO, 18)
		if bool(effect.get("warded", false)):
			creature.pop_ward()
			_fx.shards(at, DeepUi.BLOCK, 8, 3.0, 0.08, 0.7)
		return
	var spoken: String = {"poison": "poison", "stun": "stun", "curse": "curse", "dice_dread": "curse",
		"remove_block": "block_break", "die_steal": "ui_deny", "cleanse": "heal"}.get(kind, "")
	if not spoken.is_empty() and not bool(effect.get("immune", false)):
		DeepAudio.play_at(global_position + _to_screen(at), spoken, {"volume": 0.65, "gap": 0.02})
	creature.flash(1.8)
	match kind:
		"poison":
			_fx.puff(at, DeepUi.POISON, 16, 0.8, 1.4, 0.4, true)
		"stun":
			_fx.stars(creature.global_position + Vector3(0, creature.anchor.y * 0.85, 0))
			_fx.flash(at, tone, 5.0, 5.0, 0.3)
		"curse", "dice_dread":
			_fx.sigil(Vector3(at.x, 0.0, at.z), tone, 1.3)
		"remove_block":
			_fx.shards(at, DeepUi.BLOCK, 10, 3.0, 0.1, 0.8)
		_:
			_fx.glow_burst(at, tone, 1.2)
	var amount: int = int(effect.get("amount", 0))
	var words: String = effect_word(kind)
	if effect.get("immune", false):
		words = "Immune"
	elif effect.get("resisted", false):
		words = "Resisted"
	elif amount > 0 and kind != "stun":
		words += " %d" % amount
	_float_world(at + Vector3(0, 0.8, 0), words, tone, 18)

func _dress(creature: CrystalCreature, foe: Dictionary) -> void:
	## What the rules say the creature is doing right now, worn on the model: under the floor,
	## turning a color away, winding up a blow.
	if creature == null or not is_instance_valid(creature):
		return
	creature.burrow(bool(foe.get("burrowed", false)))
	## A magpie carries the pyrite it has stolen in its beak.
	creature.set_prize(int(foe.get("stolen_gold", 0)) > 0)
	## A halo for what guards it, and a barrier between it and the party: the color it drinks,
	## a refraction, a mirror held up.
	var drinking: Array = foe.get("absorb", [])
	if not drinking.is_empty():
		var hue := Color("#" + str(DeepContent.color(str(drinking[0])).get("hue", "c8a8ff")))
		creature.set_halo(hue)
		creature.set_barrier("drink", hue)
	elif int(foe.get("mirror", 0)) > 0:
		creature.set_halo(Color("e8e0ff"))
		creature.set_barrier("mirror", Color("eef2ff"))
		## The glass shows the gem it will throw back: the first of the reader's hand to land.
		var next_blow: Array = _next_blow_mark()
		creature.set_mirror_gem(str(next_blow[0]), next_blow[1])
	elif int(foe.get("reflect", 0)) > 0:
		creature.set_halo(Color("e8e0ff"))
		creature.set_barrier("refract", Color("c8b8ff"))
	elif _wyrm_would_reflect(foe):
		## A wyrm's dome, in its own light, while the hand being planned would fire a gem at
		## Resonance 0 or 1 at it: the throw-back is seen before the lock-in.
		creature.set_halo(creature.tint.lightened(0.3))
		creature.set_barrier("refract", creature.tint.lightened(0.35))
	else:
		creature.clear_halo()
		creature.set_barrier("")
	creature.set_charging(DeepCreatures.charge_turns(foe) > 0)
	## What it costs to ask the rules is asked once for the creature as it stands (`_facts_of`).
	var facts: Dictionary = _facts_of(foe)
	if not facts.has("due"):
		facts.due = _due_next(foe)
		facts.named = DeepCreatures.named_traits(foe)
	## A ring of warning over its head when what it counts down to comes on its next action.
	creature.set_omen(int(foe.get("hp", 0)) > 0 and bool(facts.due))
	## A Collapsar's pull, and the dice a Cave Crayfish holds in its claw.
	creature.set_well(int(foe.get("hp", 0)) > 0 and DeepCreatures.has_trait(foe, "taunt"))
	var holding: int = 0
	for unit in state.get("players", []):
		var held: Variant = unit.get("gripped", {})
		if held is Dictionary:
			for die_id in held:
				if str(held[die_id]) == str(foe.get("id", "")):
					holding += 1
	## Dice a Latch took turn in front of it beside the ones it grips.
	creature.set_gripping(holding + _taken_count(str(foe.get("id", ""))))
	## The gems it has swallowed or acquired, glowing inside it.
	var held_marks: Array = []
	for held in foe.get("held_gems", []):
		var stone: Dictionary = held.get("stone", {})
		if not stone.is_empty():
			held_marks.append([GemMesh.emblem_of(stone), GemMesh.tint(stone)])
	creature.set_held_gems(held_marks)
	## What is on it, worn on the model (creature_wear.gd): the party's statuses, its block as
	## a stone crust, a stun as a slump.
	creature.wear_statuses(foe.get("statuses", {}), float(foe.get("block", 0)) / float(maxi(1, int(foe.get("max_hp", 1)))))
	## The named traits it has (Molten, Jagged, ...), each with a look of its own that stays for
	## the fight, and the grey slump of a boss down on its last point.
	creature.wear_traits(facts.named, bool(foe.get("fallen", false)) and int(foe.get("hp", 0)) > 0)

## What the rules say of a creature that costs something to ask (its named traits: eight lookups;
## whether something it counts toward lands on its next action: its moves read through), kept
## while the creature stays as it was (December 5, 2026: every step dressed every creature twice,
## and asked both again each time). By id, the last two states asked about (the creature itself
## and, while a count still holds its bar, the creature as its bar reads), each a copy of it as
## it stood and what was worked out for it then. The fight's own dictionary is changed in place,
## so the copy is what is compared.
var _foe_facts: Dictionary = {}

func _facts_of(foe: Dictionary) -> Dictionary:
	var id: String = str(foe.get("id", ""))
	var kept: Array = _foe_facts.get(id, [])
	for entry in kept:
		if foe == entry[0]:
			return entry[1]
	## Its moves read first: reading them leaves a note of them on the creature
	## (`DeepCreatures._ridden`), which the copy should have too.
	DeepCreatures.moves_for(foe)
	var facts: Dictionary = {}
	kept.push_front([foe.duplicate(true), facts])
	if kept.size() > 2:
		kept.resize(2)
	_foe_facts[id] = kept
	return facts

func _due_next(foe: Dictionary) -> bool:
	## Whether something it has been counting toward lands on its next action: a countdown at
	## one, an every-so-often move whose turn is next, a charge about to be let go.
	if DeepCreatures.charge_turns(foe) == 1:
		return true
	for move in DeepCreatures.moves_for(foe):
		match str(move.get("trigger", {}).get("kind", "")):
			"countdown":
				if DeepCreatures.countdown_in(foe, move) <= 1:
					return true
			"every_nth_turn":
				if DeepCreatures.next_nth_in(foe, move) <= 1:
					return true
	return false

func _before_me(distance: float = 1.8, drop: float = -0.35) -> Vector3:
	## A point just in front of the reader's eyes, where what lands on them is shown.
	return _camera.global_position + (-_camera.global_transform.basis.z) * distance + Vector3(0, drop, 0)

func _creature_fx(effect: Dictionary, creature: CrystalCreature, source: Vector3) -> void:
	## What a creature's move looks like in the room, on top of its numbers: fire for Burn,
	## bubbles for Poison, spores for Festering, crosshairs for Marked, a lance for a blow that
	## goes through block, and the tricks of the creatures reworked in October 2026.
	if _headless or _fx == null or bool(effect.get("warded", false)) or bool(effect.get("immune", false)) or bool(effect.get("resisted", false)):
		return
	var kind: String = str(effect.get("kind", ""))
	var target_id: String = str(effect.get("target", ""))
	var mine: bool = target_id == local_id
	## Far enough out to be seen whole over the dock, rather than a blur against the lens.
	var ahead: Vector3 = _before_me(3.0, -0.15)
	var struck: CrystalCreature = _creature(target_id)
	var reached: bool = mine or struck != null
	var at: Vector3 = ahead if mine else (struck.centre() if struck != null else Vector3.ZERO)
	var base: Vector3 = ahead + Vector3(0, -0.35, 0) if mine else (Vector3(struck.global_position.x, struck.global_position.y + 0.25, struck.global_position.z) if struck != null else Vector3.ZERO)
	var from_creature: bool = creature != null and is_instance_valid(creature)
	match kind:
		"burn":
			if reached and int(effect.get("amount", 0)) > 0:
				if mine and from_creature:
					_fx.projectile(source, ahead, Color("ff8a30"), 0.28, 0.16, Callable(), 0.5)
				_fx.flames(base, 0.8 if mine else 1.3 * (struck.scale.x if struck != null else 1.0), 1.1)
				_sound_at(base, "flame", 0.6)
		"poison":
			if reached and int(effect.get("amount", 0)) > 0:
				_fx.bubbles(base, DeepUi.POISON, 30, 0.7, 1.3)
		"poison_tick":
			if mine:
				_fx.bubbles(base, DeepUi.POISON, 22, 0.8, 0.9)
				_fx.puff(base, Color("7a8a3a"), 8, 0.5, 0.9, 0.3)
		"festering":
			if reached:
				_fx.puff(base, Color("8a9a4a"), 14, 0.55, 1.6, 0.4)
				_fx.bubbles(base, Color("b8c84a"), 12, 0.6)
		"scorched":
			if reached:
				_fx.sparks(at + Vector3(0, 0.6, 0), Color("ff8a3a"), 30, 1.5, 1.2, 0.04)
				_fx.puff(at, Color("3a3230"), 10, 0.6, 1.4, 0.5)
		"marked":
			if reached:
				_fx.reticle(at, _camera.global_position - at, Color("ff5a5a"), 0.35 if mine else 0.8)
		"curse":
			if mine:
				_fx.sigil(ahead + Vector3(0, -0.9, 0), Color("c58bff"), 0.8)
		"remove_block":
			if mine and int(effect.get("removed", 0)) > 0:
				_fx.shards(ahead, DeepUi.BLOCK, 8, 2.0, 0.06, 0.7)
			## A sluice opening: the water comes through everything.
			if bool(effect.get("remove_all", false)) and from_creature:
				_fx.splash(Vector3(source.x, 0.3, source.z), Color("8fd0e8"), 60, 5.0, 1.2)
				_sound_at(source, "splash", 0.8)
				_fx.ring_wave(Vector3(source.x, 0.0, source.z), Color("6ab8e0"), 6.0, 0.9, 0.6)
				if mine:
					_fx.splash(base, Color("8fd0e8"), 40, 3.0, 0.9)
		"damage":
			if bool(effect.get("piercing", false)) and from_creature and (mine or _is_player(target_id)):
				_fx.beam(source, ahead + Vector3(0, -0.15, 0), Color("ff6a5a"), 0.35, 0.1)
		"reflect":
			if from_creature:
				creature.set_barrier("refract", Color("c8b8ff"))
				_sound_at(creature.barrier_point(), "mirror", 0.45)
		"mirror":
			if from_creature:
				creature.set_barrier("mirror", Color("eef2ff"))
				_fx.flash(creature.barrier_point(), Color("eef2ff"), 4.0, 4.0, 0.4, 1.2)
				_sound_at(creature.barrier_point(), "mirror", 0.6)
		"absorb_color":
			if from_creature and not bool(effect.get("nothing", false)):
				creature.set_barrier("drink", Color("#" + str(DeepContent.color(str(effect.get("color", ""))).get("hue", "c8a8ff"))))
		"copy_hand":
			if from_creature and not bool(effect.get("nothing", false)):
				var copied: String = str(effect.get("copied", ""))
				var faces: Array = effect.get("faces", [])
				var origin: Vector3 = _before_me(1.6, -0.7) if copied == local_id else Vector3(0, 1.5, 4.0)
				for index in range(faces.size()):
					_fx.projectile(origin + Vector3(0.35 * (float(index) - float(faces.size() - 1) * 0.5), 0, 0), creature.centre(), Color("eef2ff"), 0.4 + 0.08 * float(index), 0.12, Callable(), 0.6)
				_fx.spiral_in(creature.centre(), Color("eef2ff"), 1.6, 36, 0.9)
				_fx.flash(creature.centre(), Color("eef2ff"), 5.0, 6.0, 0.5, 1.4)
				var whose: String = "your" if copied == local_id else "%s's" % str(DeepBattle.player(state, copied).get("name", "their"))
				_float_world(creature.centre() + Vector3(0, 1.0, 0), "Copies %s dice: %s" % [whose, " · ".join(faces.map(func(v: Variant) -> String: return str(int(v))))], Color("eef2ff"), 18)
		"grip_die":
			if bool(effect.get("nothing", false)):
				return
			if mine:
				_fx.claw(base, _camera.global_position - base, Color("8fd0e8"), 0.45, 0.6)
				_sound_at(base, "claw", 0.8)
				var die_id: String = str(effect.get("gripped", ""))
				if _dice_views.has(die_id):
					var view: Control = _dice_views[die_id]
					DeepUi.shake(view, 12.0, 0.4)
					_float_at(view, "Gripped", Color("8fd0e8"), 15)
				DeepAudio.play("block_break", {"volume": 0.6})
			elif _is_player(target_id):
				_float_at(_vital_anchor(target_id), "A die gripped", Color("8fd0e8"), 14)
		"lose_die":
			if from_creature and not bool(effect.get("nothing", false)):
				_fx.puff(creature.centre() + Vector3(0, 0.6, 0), Color("2a3a48"), 18, 0.9, 1.4, 0.4)
				_fx.ring_wave(Vector3(creature.global_position.x, 0.0, creature.global_position.z), Color("6ab8e0"), 3.0, 0.7)
				_float_world(creature.centre() + Vector3(0, 1.1, 0), "A head falls silent · %d left" % int(effect.get("heads", 0)), Color("8fd0e8"), 18)
		"hasten":
			if from_creature and not bool(effect.get("nothing", false)):
				_fx.sigil(Vector3(creature.global_position.x, 0.0, creature.global_position.z), Color("ffb05a"), 1.6, 1.0)
				for sped in effect.get("hastened", []):
					_float_world(creature.centre() + Vector3(0, 1.1, 0), "%s in %s" % [str(sped.get("move", "")), DeepUi.plural(int(sped.get("in", 1)), "action")], Color("ffb05a"), 18)
		"swap_gems":
			if bool(effect.get("nothing", false)):
				return
			var pair: Array = effect.get("swapped", [])
			if mine and pair.size() == 2:
				_fx.spiral_in(base, Color("b58cff"), 0.9, 24, 0.7)
				for socket in pair:
					if int(socket) < _socket_cards.size():
						var card: Control = _socket_cards[int(socket)]
						DeepUi.shake(card, 10.0, 0.45)
						_burst(self, _center_of(card), Color("b58cff"), 14, 120.0, 0.5)
				if int(pair[0]) < _socket_cards.size():
					_float_at(_socket_cards[int(pair[0])], "Swapped", Color("b58cff"), 16)
				DeepAudio.play("ui_deny", {"volume": 0.6})
			elif _is_player(target_id):
				_float_at(_vital_anchor(target_id), "Gems swapped", Color("b58cff"), 14)

func _sound_at(point: Vector3, name: String, volume: float = 0.6) -> void:
	## A sound from where it happens in the room.
	DeepAudio.play_at(global_position + _to_screen(point), name, {"volume": volume, "gap": 0.03})

func _toll_paid(toll: Dictionary) -> void:
	## A Hall of Mirrors' price (W3): the dice that matched catch the light, and the health they
	## cost floats off the bar.
	if _headless or toll.is_empty():
		return
	var tone: Color = Look.ink("meddle")
	for id in toll.get("dice", []):
		if _dice_views.has(str(id)) and is_instance_valid(_dice_views[str(id)]):
			var die: Control = (_dice_views[str(id)] as Control).get_parent()
			_burst(self, _center_of(die), Color("eef2ff"), 8, 90.0, 0.4, 3.0)
	DeepAudio.play("enemy_strike", {"volume": 0.45})
	_screen_fx.wound(0.3)
	_float_at(_hp_bar, "−%d %s" % [int(toll.get("amount", 0)), str(EffectChips.rule_move(DeepBattle.enemy(state, str(toll.get("by", ""))), "set_toll").get("name", "Mirrors"))], tone, 17)

func _jagged_paid(event: Dictionary) -> void:
	## What a Jagged creature's hide took from the reader for every blow this gem or Birthstone
	## landed on it (W4): one number for the whole of it, with glass off the bar.
	if _headless:
		return
	var paid: Array = [0]
	var walk: Array = [event.get("effects", [])]
	if event.has("tiers"):
		walk.append(event.tiers)
	while not walk.is_empty():
		var next: Variant = walk.pop_back()
		if next is Array:
			for item in next:
				walk.append(item)
		elif next is Dictionary:
			var cut: Variant = next.get("jagged", null)
			if cut is Dictionary and str(cut.get("unit", "")) == local_id:
				paid[0] += int(cut.get("amount", 0))
			for key in ["effects", "hits", "results"]:
				if next.has(key):
					walk.append(next[key])
	if int(paid[0]) <= 0:
		return
	## Said once the blows have landed: near the end of the gem's own beat.
	_later_do(maxf(0.5, float(event.get("duration", 1.0)) * 0.85), func() -> void:
		_burst(self, _center_of(_hp_bar), Color("ffd8e8"), 10, 120.0, 0.45, 3.0)
		_float_at(_hp_bar, "−%d Jagged" % int(paid[0]), Color("ff9ab8"), 17))

func _hit_extras(hit: Dictionary, creature: CrystalCreature, at: Vector3) -> void:
	## What a blow on a reworked creature sets off: a claw opening, heads cut off, a drowned
	## thing getting back up, a mirror breaking.
	if _headless or _fx == null:
		return
	## Jagged (W4): its hide cuts back, a glint of glass off it at every blow.
	if hit.get("jagged", null) is Dictionary:
		_fx.shards(at + Vector3(0, 0.3, 0.3), Color("ffd8e8"), 4, 3.0, 0.08, 0.6)
	for freed in hit.get("released", []):
		var owner: String = str(freed.get("unit", ""))
		var from: Vector3 = creature.gripped_point() if creature != null and is_instance_valid(creature) else at
		_fx.projectile(from, _before_me(1.6, -0.7) if owner == local_id else Vector3(0, 1.5, 4.0), Color("8fd0e8"), 0.45, 0.14, Callable(), 0.8)
		if owner == local_id:
			_float_world(at + Vector3(0, 1.4, 0), "It lets go of your die", Color("8fd0e8"), 16)
	if int(hit.get("heads_cut", 0)) > 0:
		_fx.shards(at + Vector3(0, 0.5, 0), Color("c070ff"), 6 * int(hit.heads_cut), 4.0, 0.14, 1.0)
		_float_world(at + Vector3(-0.6, 1.4, 0), ("A head off" if int(hit.heads_cut) == 1 else "%d heads off" % int(hit.heads_cut)) + " · %d left" % int(hit.get("heads", 0)), Color("d8a6ef"), 18)
	## Its health has run out and it has another phase to come: it stays on its last point.
	if bool(hit.get("fell", false)):
		_boss_falls(creature, at)
	## Wrathful: the blow fed it a point of Strength, and it swells.
	if hit.get("wrath", null) is Dictionary and creature != null and is_instance_valid(creature):
		creature.bulk_up()
	if bool(hit.get("risen", false)):
		_fx.splash(Vector3(at.x, 0.2, at.z), Color("8fd0e8"), 50, 4.5, 1.1)
		_sound_at(at, "splash", 0.7)
		_float_world(at + Vector3(0, 1.4, 0), "Gets back up!", Color("8fd0e8"), 22)
		if creature != null and is_instance_valid(creature):
			creature.spawn(0.15)

func _boss_falls(creature: CrystalCreature, at: Vector3) -> void:
	## A boss's health running out with a phase still to come (owner, November 18, 2026): the
	## blow is felt as a kill would be, but it stays on its feet on one point. The dim and the
	## heartbeat follow the state (`_sync_fallen`); the grey slump is its own look (creature_wear).
	if _headless or _fx == null:
		return
	_sound_at(at, "boss_fall", 0.95)
	DeepAudio.boom()
	ScreenFx.hold(0.22)
	_camera.add_trauma(0.6)
	_screen_fx.kick(1.1)
	_fx.ring_wave(Vector3(at.x, 0.0, at.z), Color("d8dcea"), 4.5, 0.7)
	_fx.dust_fall(50)
	_float_world(at + Vector3(0, 1.3, 0), "Cannot die this turn", Color("e8ebf5"), 20)

func _boss_rises(event: Dictionary) -> void:
	## A fallen boss getting back up: a breath drawn in, then the hit as it stands. What was on
	## it bursts off, a shock ring crosses the floor in the colour of what it took, the screen
	## shakes, and a title card names the phase. Its new look and its full bar are already on
	## it: the state came before this event.
	if _headless or _fx == null:
		return
	var who: String = str(event.get("unit", ""))
	var up: CrystalCreature = _creature(who)
	var gained: Array = event.get("traits", [])
	var tone: Color = EffectChips.trait_tone(str(gained[0])) if not gained.is_empty() else Color("ffb066")
	DeepAudio.play("boss_rise", {"volume": 1.0})
	## What it sheds comes off the tag one at a time while the breath is drawn.
	var shed: Array = event.get("shed", [])
	for index in range(mini(shed.size(), 4)):
		var word: String = str(shed[index]).capitalize()
		_later_do(0.12 + 0.14 * float(index), func() -> void:
			var tag: Variant = _plates.get(who, null)
			if tag != null and is_instance_valid(tag):
				_float_at(tag, "%s shed" % word, DeepUi.MUTED, 15))
	## The hit lands with the sound's own (0.7 seconds in).
	_later_do(0.7, func() -> void:
		var risen: CrystalCreature = _creature(who)
		if risen == null:
			return
		var feet := Vector3(risen.global_position.x, 0.0, risen.global_position.z)
		risen.rise_burst(tone)
		risen.flash(3.0)
		_fx.ring_wave(feet, tone, 7.0, 0.9)
		_fx.ring_wave(feet, Color.WHITE, 4.0, 0.5, 0.1)
		_fx.flash(risen.centre(), tone, 12.0, 12.0, 0.5, 2.0)
		_fx.sparks(risen.centre(), tone, 70, 7.0, 1.0, 0.07)
		_fx.dust_fall(60)
		_camera.add_trauma(0.9)
		_screen_fx.kick(1.4)
		_screen_fx.blink(tone, 0.3)
		DeepAudio.boom()
		_rise_card(str(event.get("creature", "")), str(event.get("name", "")), int(event.get("bar", 2)), tone))
	## What it does as it rises (rats called, prisms back, another die) plays like a move's,
	## once the title card has had the room to itself.
	for result in event.get("effects", []):
		var done: Dictionary = result
		_later_do(2.15, func() -> void: _enemy_effect(done, _creature(who)))

func _rise_card(creature_name: String, phase_name: String, bar: int, tone: Color) -> void:
	## The title card: a crown, the boss's name, the phase's name in the colour of what it gave,
	## and which phase it is. Held 1.2 seconds on the screen's own clock; any press lets it go.
	_announce(creature_name, Color("fff6e6"), DeepCreatures.bar_title(bar - 1).to_upper(), 1.2, true)
	_banner_mark.visible = true
	_banner_mark.modulate = tone.lightened(0.15)
	_banner_phase.text = phase_name
	_banner_phase.add_theme_color_override("font_color", tone.lightened(0.2))
	_banner_phase.visible = not phase_name.is_empty()
	_banner_box.position.y = _banner_top()
	_banner_box.pivot_offset = _banner_box.get_combined_minimum_size() * 0.5
	_card_up = true

## A title card is up (`_rise_card`): the next press lets it go early.
var _card_up: bool = false

func _input(event: InputEvent) -> void:
	if not _card_up:
		return
	if _banner_box.modulate.a <= 0.01:
		_card_up = false
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)
	if not pressed:
		return
	_card_up = false
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween().set_ignore_time_scale(true)
	_banner_tween.tween_property(_banner_box, "modulate:a", 0.0, 0.15)

func _flee(creature: CrystalCreature, stolen: int = 0) -> void:
	## Off into the dark with what it took: no shards, no spoils, only a shower of the
	## pyrite it is carrying away.
	if creature == null or not is_instance_valid(creature) or bool(creature.get_meta("killed", false)):
		return
	creature.set_meta("killed", true)
	creature.set_meta("dying", true)
	if _headless:
		creature.queue_free()
		return
	var at: Vector3 = creature.centre()
	DeepAudio.play_at(global_position + _to_screen(at), "ui_deny", {"gap": 0.0, "volume": 0.6})
	_fx.puff(at, creature.tint, 14, 0.9, 1.2, 0.8)
	_fx.sparks(at, DeepUi.ORE, 20 + mini(30, stolen), 3.0, 0.8, 0.06)
	_float_world(at + Vector3(0, 0.8, 0), "Flees" + (" with %d pyrite" % stolen if stolen > 0 else ""), DeepUi.ORE, 20)
	creature.flee()

func _kill(creature: CrystalCreature) -> void:
	if creature == null or not is_instance_valid(creature) or bool(creature.get_meta("killed", false)):
		return
	creature.set_meta("killed", true)
	creature.set_meta("dying", true)
	if _headless:
		creature.queue_free()
		return
	var at: Vector3 = creature.centre()
	## The blow that ends the fight plays in slow motion; any other kill holds the clock for a
	## beat. Nobody who asked for fewer flashes is made to sit through the slow motion.
	var last: bool = true
	for id in _creatures:
		var other: CrystalCreature = _creature(str(id))
		if other != null and other != creature and not bool(other.get_meta("killed", false)) and not bool(other.get_meta("dying", false)):
			last = false
	if last and not ScreenFx.calm:
		ScreenFx.hold(0.07, 0.04)
		ScreenFx.hold(0.75 if creature.warden else 0.5, 0.3)
		_camera.punch(-7.0 if creature.warden else -5.0, 0.9)
	else:
		ScreenFx.hold(0.08 if not creature.warden else 0.14, 0.05)
	DeepAudio.play_at(global_position + _to_screen(at), "warden_die" if creature.warden else "creature_die", {"gap": 0.0})
	## Every Blood die in the reader's hand feeds on it (its face climbs): a thread of blood
	## runs from where the creature fell into each one on screen (DiceView.blood_fed).
	for view in _local_page.dice_views.values():
		if is_instance_valid(view) and str(view.die.get("material", "")) == "blood":
			view.blood_fed(global_position + _to_screen(at))
	_fx.shards(at, creature.tint, 18, 4.5, 0.16, 1.2)
	_fx.sparks(at, creature.tint, 60, 7.0, 0.9, 0.08)
	_fx.flash(at, creature.tint.lightened(0.3), 10.0, 10.0, 0.5, 1.8)
	_fx.ring_wave(Vector3(at.x, 0.0, at.z), creature.tint, 4.0, 0.6)
	_fx.puff(Vector3(at.x, 0.4, at.z), Color(0.35, 0.32, 0.3), 12, 1.0, 1.6, 0.5)
	_camera.add_trauma(0.35 if not creature.warden else 0.8)
	_screen_fx.kick(0.9 if not creature.warden else 1.6)
	if _chamber != null and is_instance_valid(_chamber):
		_chamber.surge(creature.tint, 0.8)
	if creature.warden:
		_fx.dust_fall(90)
		_screen_fx.blink(Color.WHITE, 0.35)
	if spoils:
		stage.shed(at, creature.tint)
	creature.die()

func _gem_fizzle(event: Dictionary) -> void:
	## A gem that did not fire sags on its socket, while its player's page is up.
	var unit_id: String = str(event.get("unit", ""))
	var page: Page = _page_for(unit_id)
	if page == null:
		return
	page.last_fired = -1
	page.plays += 1
	_show_plays(page)
	var socket: int = int(event.get("socket", -1))
	if not _is_shown(unit_id) or socket < 0 or socket >= page.socket_cards.size():
		return
	var mine: bool = unit_id == local_id
	_riders_firing(page, socket)
	var card: Control = _gem_card(unit_id, socket)
	card.modulate = Color(0.4, 0.4, 0.5, 1.0)
	var tween := create_tween()
	tween.tween_property(card, "modulate", Color.WHITE, 0.6)
	## It sags rather than leaps, and a dull knock goes through the pad.
	DeepUi.spring(card, -0.14, 9.0, 0.45)
	## A rail on which nothing fires sags all at once, as one beat: "Nothing fires" was said as
	## it began, so each gem says nothing of its own (P3, November 13, 2026).
	if bool(event.get("quiet", false)):
		_show_resonance(int(event.get("resonance", 0)), page)
		return
	DeepAudio.from(card, "gem_fizzle", {"volume": 0.6 if mine else 0.45, "gap": 0.02})
	if mine:
		DeepAudio.tick()
	_burst(self, _center_of(card), Color(0.5, 0.5, 0.55), 10, 60.0, 0.6, 6.0)
	_quiet_float(card, "fizzle", DeepUi.DIM, 14)
	if int(event.get("healed", 0)) > 0:
		_float_at(page.hp_bar, "+" + DeepUi.number(int(event.healed)), DeepUi.GOOD, 18)
	_show_resonance(int(event.get("resonance", 0)), page)
	DeepUi.shake(page.resonance_box, 8.0, 0.25)

## The way each creature's move in flight is animated (content `anim`), so its blow lands
## with the sound of that move: a bite snaps twice, a breath roars, a drill grinds.
var _move_anims: Dictionary = {}

func _enemy_windup(event: Dictionary) -> void:
	var who: String = str(event.get("unit", ""))
	var hostile: bool = event.get("effects", []).any(func(e: Dictionary) -> bool: return str(e.kind) in DeepRules.HOSTILE)
	var anim: String = str(event.get("anim", ""))
	var move: String = str(event.get("move", ""))
	_move_anims[who] = anim
	## Its own parts act the move out (creature_moves.gd), the blow landing as the move does: a
	## move that takes longer to wind up (a tendril unfurling, a crawler rearing) starts sooner.
	var acting: CrystalCreature = _creature(who)
	## A heavy blow (DeepCreatures.heavy_moves) is held at its wind-up `heavy` seconds longer:
	## the step was lengthened by as much, so it starts that much sooner and lands on time.
	var heavy: float = float(event.get("heavy_hold", 0.0)) if bool(event.get("heavy", false)) else 0.0
	var lead: float = acting.move_lead(anim, move, hostile, heavy) if acting != null else 0.3 + heavy
	var delay: float = maxf(0.0, float(event.get("duration", 0.7)) - lead)
	if heavy > 0.0:
		_heavy_blows[who] = true
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		var creature: CrystalCreature = _creature(who)
		if creature == null:
			return
		DeepAudio.play_at(global_position + _to_screen(creature.centre()), "enemy_windup", {"volume": 0.7 if heavy <= 0.0 else 0.85, "pitch": 1.0 if heavy <= 0.0 else 0.72})
		if heavy > 0.0 and creature.warden:
			DeepAudio.play_at(global_position + _to_screen(creature.centre()), "cave_rumble", {"volume": 0.45})
		creature.play_move(anim, move, hostile, _before_me(3.0, -0.15), _fx, heavy)
		## What it casts as it begins (view/battle/effect_looks.gd): its move's colour gathering
		## about it, a debuff thrown to land as the move does.
		if not _headless:
			EffectLooks.windup(_fx, event, creature, _before_me(3.0, -0.15), lead)
		_fx.flash(creature.centre(), creature.tint, 2.0, 3.0, 0.3, 0.5)
		_float_world(creature.global_position + Vector3(0, creature.anchor.y + 0.3, 0), str(event.get("move", "")), creature.tint.lightened(0.4), 20))

func _enemy_move(event: Dictionary) -> void:
	# The simulation applies damage at this event, after the power-up and lunge windup.
	## A blow on the reader that block takes part of is counted at the health bar, so the bars
	## hold what they were until it is.
	_soak_pace = clampf(float(event.get("pace", 1.0)), 0.0, 1.0)
	_soaking = _soak_pace > 0.0
	if _soaking:
		var hp: int = 0
		var block: int = 0
		var landings: int = 0
		for effect in event.get("effects", []):
			if str(effect.get("kind", "")) == "damage" and str(effect.get("target", "")) == local_id and int(effect.get("absorbed", 0)) > 0:
				hp += int(effect.get("hp_loss", 0))
				block += int(effect.get("absorbed", 0))
				landings += 2
		var unit: Dictionary = me()
		if landings > 0 and not unit.is_empty():
			if _held.has(local_id):
				_held[local_id].landings = int(_held[local_id].landings) + landings
			else:
				_held[local_id] = {"hp": int(unit.hp) + hp, "block": int(unit.get("block", 0)) + block, "landings": landings, "until": Time.get_ticks_msec() + HELD_MS}
	_acting_move = str(event.get("move", ""))
	_acting_id = str(event.get("unit", ""))
	for effect in event.get("effects", []):
		_enemy_effect(effect, _creature(str(event.get("unit", ""))))
	_acting_move = ""
	_acting_id = ""
	_soaking = false
	var striker: CrystalCreature = _creature(str(event.get("unit", "")))
	if not _headless and _fx != null:
		## Each meaning's look where it lands (view/battle/effect_looks.gd).
		EffectLooks.land_all(_fx, event, striker, func(id: String) -> Node3D: return _creature(id), local_id, _before_me(3.0, -0.15), _camera.global_position - _before_me(3.0, -0.15))
	if _heavy_blows.has(str(event.get("unit", ""))):
		_heavy_blows.erase(str(event.get("unit", "")))
		_heavy_impact(event, striker)

func _heavy_impact(event: Dictionary, creature: CrystalCreature) -> void:
	## A heavy blow lands at the party: the room shakes (a Warden's more), the frame kicks, a
	## shock rolls across the floor in front of the dock with grit and dust thrown up, and the
	## clock catches for an instant.
	var struck: bool = event.get("effects", []).any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "damage" and _is_player(str(e.get("target", ""))))
	if not struck or _headless or _fx == null:
		return
	var warden: bool = creature != null and is_instance_valid(creature) and creature.warden
	var floor_at: Vector3 = _before_me(3.4, -0.15)
	floor_at.y = 0.0
	## Scaled to the blow (its biggest landing on anyone), a Warden's half again.
	var biggest: int = 0
	for effect in event.get("effects", []):
		if str(effect.get("kind", "")) == "damage":
			biggest = maxi(biggest, int(effect.get("amount", 0)))
	var weight: float = clampf(float(biggest) / 20.0, 0.0, 1.0) * (1.5 if warden else 1.0)
	_camera.add_trauma(0.2 + 0.3 * weight)
	_camera.punch(-(1.5 + 2.5 * weight), 0.4)
	_screen_fx.kick(0.4 + 0.5 * weight)
	_fx.ring_wave(floor_at, Color("e8d8c0"), 3.6 if warden else 2.6, 0.5, 0.35)
	_fx.shards(floor_at + Vector3(0, 0.15, 0), Color(0.55, 0.5, 0.45), 12 if warden else 8, 3.5, 0.1, 0.9)
	_fx.puff(floor_at + Vector3(0, 0.2, 0), Color(0.45, 0.4, 0.34), 16, 1.3, 1.3, 0.6)
	if warden:
		_fx.dust_fall(60)
		DeepAudio.play("rock_break", {"volume": 0.55})
	if not ScreenFx.calm:
		ScreenFx.hold(0.06 if not warden else 0.09, 0.08)

func _show_lifeline(who: String, hp: int) -> void:
	var text: String = "Lifeline · %d HP" % hp
	if who == local_id:
		_screen_fx.blink(DeepUi.GOOD, 0.25)
		_float_at(_hp_bar, text, DeepUi.GOOD, 24)
	elif _is_player(who):
		_float_at(_vital_anchor(who), text, DeepUi.GOOD, 18)
	elif _creature(who) != null:
		_float_world(_creature(who).centre(), text, DeepUi.GOOD, 18)

func _enemy_effect(effect: Dictionary, creature: CrystalCreature) -> void:
	var kind: String = str(effect.get("kind", ""))
	var target_id: String = str(effect.get("target", ""))
	var source: Vector3 = creature.centre() if creature != null and is_instance_valid(creature) else Vector3(0, 1.2, ARC_Z)
	if bool(effect.get("warded", false)) or bool(effect.get("resisted", false)) or bool(effect.get("immune", false)):
		var label: String = "Ward blocked" if bool(effect.get("warded", false)) else "Immune"
		if target_id == local_id:
			_float_at(_hp_bar, label, DeepUi.INFO, 18)
		elif _is_player(target_id):
			_float_at(_vital_anchor(target_id), label, DeepUi.INFO, 16)
		return
	if effect.has("lifeline"):
		_show_lifeline(target_id, int(effect.lifeline))
	if effect.has("spikes"):
		var retaliation: Dictionary = effect.spikes
		_impact(str(retaliation.target), retaliation, DeepUi.INFO, target_id == local_id, target_id)
	## A Bramble's Thorns: the creature that struck takes Poison for it, blocked or not.
	if effect.get("thorns", null) is Dictionary and creature != null and is_instance_valid(creature):
		var stung: int = int(effect.thorns.get("amount", 0))
		if stung > 0 and not bool(effect.thorns.get("warded", false)) and not bool(effect.thorns.get("immune", false)) and not bool(effect.thorns.get("resisted", false)):
			_float_world(creature.centre() + Vector3(0.5, 0.7, 0), "Thorns +%s Poison" % DeepUi.number(stung), DeepUi.POISON, 15)
	if effect.has("reflected"):
		## A Mirror held up: part of the blow goes straight back at whoever threw it.
		var back: Dictionary = effect.reflected
		var glass: Color = Color("dfe6ff")
		var held_at: Vector3 = _camera.global_position + (-_camera.global_transform.basis.z) * 1.8 if target_id == local_id else source + Vector3(0, 0, 1.2)
		_fx.shield(held_at, _camera.global_position - held_at, glass, 0.85, 0.45)
		_fx.beam(held_at, source, glass, 0.3, 0.12)
		_impact(str(back.get("target", "")), back, glass, target_id == local_id, target_id)
		if target_id == local_id:
			_float_at(_hp_bar, "Reflected %s" % DeepUi.number(int(effect.get("reflected_amount", 0))), glass, 18)
	_creature_fx(effect, creature, source)
	_dock_tell(effect, creature)
	## The laws that acted on a creature's blow, as it lands on the delver (the same effects a
	## rail's blow shows on a creature: `_impact`).
	if kind == "damage" and _law_fx != null:
		_law_fx.hit(effect, target_id)
	match kind:
		"damage":
			var loss: int = int(effect.get("hp_loss", 0))
			var absorbed: int = int(effect.get("absorbed", 0))
			if loss > 0:
				_react(target_id, "wince", 0.9)
			## Leeching: the health the blow took goes back to the creature that threw it.
			if effect.get("leeched", null) is Dictionary and creature != null and is_instance_valid(creature):
				var crimson := Color("ff5a72")
				_fx.beam(_before_me(1.6, -0.7) if target_id == local_id else source + Vector3(0, 0.4, 2.4), source, crimson, 0.4, 0.1)
				_fx.rise(source, crimson, 16, 0.6)
				_float_world(source + Vector3(0.5, 1.0, 0), "+%s Leeched" % DeepUi.number(int(effect.leeched.get("amount", 0))), crimson, 16)
			if target_id == local_id:
				var unit: Dictionary = me()
				var ratio: float = clampf(float(loss) / float(maxi(1, int(unit.get("max_hp", 60)))), 0.0, 1.0)
				## The blow sounds like the move that landed it; a multi-hit move lands one a
				## hit. Damage with no move behind it (spikes, a tax) is the plain strike.
				var blow: String = DeepSoundBank.blow_sound(str(_move_anims.get(_acting_id, ""))) if not _acting_id.is_empty() else "enemy_strike"
				DeepAudio.play(blow if loss > 0 else "block", {"volume": clampf(0.6 + ratio * 1.2, 0.6, 1.0), "gap": 0.02})
				_camera.add_trauma(0.3 + ratio * 1.4)
				_camera.nudge(Vector3(randf_range(-0.25, 0.25), -0.12, 0.3 + ratio), 0.45)
				if absorbed > 0 and _soaking:
					## Block took part of it: counted at the bar, and the wound waits for what is left.
					var ahead_soak: Vector3 = _camera.global_position + (-_camera.global_transform.basis.z) * 1.8
					_fx.shield(ahead_soak, _camera.global_position - ahead_soak, DeepUi.BLOCK, 0.9, 0.5)
					_soak(effect, creature, ratio)
					if bool(effect.get("downed", false)):
						_announce("You are down", DeepUi.BAD, "The party fights on" if _party_standing() else "", 1.6)
					return
				if loss > 0:
					DeepAudio.thud()
					_screen_fx.wound(0.45 + ratio * 2.0)
					_screen_fx.kick(0.4 + ratio * 2.0)
					_screen_fx.blink(Color(1.0, 0.2, 0.15), 0.12 + ratio * 0.3)
					if _reflecting.is_empty():
						_slash(creature.tint if creature != null and is_instance_valid(creature) else DeepUi.BAD, str(_move_anims.get(_acting_id, "")) if not _acting_id.is_empty() else "")
				if absorbed > 0:
					var ahead: Vector3 = _camera.global_position + (-_camera.global_transform.basis.z) * 1.8
					_fx.shield(ahead, _camera.global_position - ahead, DeepUi.BLOCK, 0.9, 0.5)
				var text: String = "−%d" % loss if loss > 0 else ("Reflected" if effect.has("reflected") and absorbed <= 0 else "Blocked")
				if not _reflecting.is_empty() and loss > 0:
					text = "−%d %s" % [loss, _reflecting]
				## A wound lands on the slab itself while the reader's page is up (the owner's hotbar
				## review J2): the slab takes a slash and a knock, the number punches, and what the
				## blow took stands over the stretch of bar it took. Anything else floats as before.
				if loss > 0 and _reflecting.is_empty() and _is_shown(local_id) and _local_page.block != null:
					_local_page.block.jolt(ratio)
					_local_page.hp_bar.take_hit(loss, int(unit.get("hp", 0)), ratio)
				else:
					_float_at(_hp_bar, text, DeepUi.BAD if loss > 0 else DeepUi.BLOCK, 26 + mini(20, loss))
				## Hit while looking at someone else's page: the reader's own tab flinches too.
				if loss > 0 and not _is_shown(local_id):
					_my_tab.hurt()
				if absorbed > 0 and loss > 0:
					_float_at(_hp_bar, "%d blocked" % absorbed, DeepUi.BLOCK, 14)
				if bool(effect.get("downed", false)):
					_announce("You are down", DeepUi.BAD, "The party fights on" if _party_standing() else "", 1.6)
				if ratio > 0.2 and _chamber != null:
					_fx.dust_fall(40)
			elif _is_player(target_id):
				## Someone else hit: their tab flinches, and the number lands on whatever of
				## theirs is on screen.
				var where: Control = _vital_anchor(target_id)
				if where != null:
					DeepAudio.from(where, "enemy_strike", {"volume": 0.5, "gap": 0.02})
				var tab: SeatTab = _tab_of(target_id)
				if tab != null:
					tab.hurt()
				_float_at(where, "−%d" % loss, DeepUi.BAD, 18)
				_camera.add_trauma(0.12)
		"block":
			if creature != null and is_instance_valid(creature):
				DeepAudio.play_at(global_position + _to_screen(creature.centre()), "block", {"volume": 0.5})
				_fx.shield(creature.centre() + Vector3(0, 0, 0.8), _camera.global_position - creature.centre(), DeepUi.BLOCK, 1.0 * creature.scale.x, 0.6)
				_float_world(creature.global_position + Vector3(0, creature.anchor.y * 0.7, 0), "+%d block" % int(effect.get("amount", 0)), DeepUi.BLOCK, 18)
		"dice_upgrade":
			if creature != null:
				_fx.rise(creature.centre(), DeepUi.ACCENT, 28, 0.7)
				_float_world(creature.centre(), "Dice tier up", DeepUi.ACCENT, 20)
		"heal":
			DeepAudio.play("heal", {"volume": 0.5})
			## Motes spiral up round whoever it mends as the move lands (EffectLooks: mend).
		"ward", "retain", "charged", "regeneration", "spikes", "lifeline", "max_hp", "max_hp_loss":
			var receiver: CrystalCreature = _creature(target_id)
			if receiver != null:
				_afflict(target_id, effect, DeepUi.GOOD)
		"poison", "stun", "die_steal", "remove_block", "curse", "clouded", "marked", "dulled", "festering", "scorched", "burn", "dice_dread":
			if target_id == local_id:
				DeepAudio.play({"poison": "poison", "stun": "stun", "curse": "curse", "remove_block": "block_break", "festering": "poison", "scorched": "block_break", "burn": "block_break"}.get(kind, "ui_deny"), {"volume": 0.7})
				var tone: Color = {"poison": DeepUi.POISON, "stun": Color("ffe27a"), "remove_block": DeepUi.BLOCK, "curse": Color("c58bff"), "festering": DeepUi.POISON, "scorched": Color("ff8a3a"), "burn": Color("ff7a2a")}.get(kind, DeepUi.INFO)
				_screen_fx.blink(tone, 0.12)
				var said: String = effect_word(kind) + (" " + DeepUi.number(int(effect.get("amount", 0))) if int(effect.get("amount", 0)) > 0 and not kind in ["stun"] else "")
				if kind == "remove_block":
					said = "−%d block" % int(effect.get("removed", 0))
				elif kind == "dice_dread":
					said = "Dread · smaller dice next turn"
				_float_at(_hp_bar, said, tone, 18)
				if kind == "die_steal" and not _dice_views.is_empty():
					var view: Control = _dice_views.values().back()
					DeepUi.shake(view, 12.0, 0.4)
					_burst(self, _center_of(view), DeepUi.BAD, 12, 120.0, 0.5)
				if kind == "stun":
					DeepUi.shake(_dock, 4.0, 0.4)
			elif target_id != "" and _creature(target_id) != null and kind == "stun":
				## A creature that stunned itself (a Croupier Crab on a 1).
				_afflict(target_id, effect, Color("ffe27a"))
		"die_lock":
			if target_id == local_id:
				DeepAudio.play("ui_deny", {"volume": 0.7})
				for id in effect.get("dice", []):
					if _dice_views.has(str(id)):
						var view: Control = _dice_views[str(id)]
						DeepUi.shake(view, 10.0, 0.4)
						_burst(self, _center_of(view), DeepUi.INFO, 10, 100.0, 0.5)
						_float_at(view, "Locked", DeepUi.INFO, 15)
		"steal_gold", "gold":
			if target_id == local_id:
				var amount: int = int(effect.get("stolen", effect.get("amount", 0)))
				if amount <= 0:
					return
				DeepAudio.play("ore", {"volume": 0.6})
				if kind == "steal_gold" and creature != null and is_instance_valid(creature):
					_fx.coins(_camera.global_position + (-_camera.global_transform.basis.z) * 1.2 + Vector3(0, -0.4, 0), creature.centre(), mini(10, 3 + amount / 5))
					_float_at(_purse_spot(), "−%d pyrite taken" % amount, DeepUi.ORE, 16)
				else:
					_float_at(_purse_spot(), "+%d pyrite" % amount, DeepUi.ORE, 16)
			elif _is_player(target_id) and int(effect.get("stolen", effect.get("amount", 0))) > 0:
				_float_at(_vital_anchor(target_id), ("−%d" if kind == "steal_gold" else "+%d") % int(effect.get("stolen", effect.get("amount", 0))), DeepUi.ORE, 14)
			## The Assayer's tax: the pyrite it took, then a blow for as much.
			if effect.has("hurt"):
				_enemy_effect(effect.hurt, creature)
		"hold_gem":
			var held: Dictionary = effect.get("held", {})
			if not held.is_empty() and str(held.get("unit", "")) == local_id:
				var socket: int = int(held.get("socket", -1))
				if socket >= 0 and socket < _socket_cards.size():
					var card: Control = _socket_cards[socket]
					DeepAudio.from(card, "gem_fizzle", {"volume": 0.8})
					DeepUi.shake(card, 12.0, 0.4)
					_float_at(card, "Taken!", DeepUi.BAD, 18)
			elif bool(effect.get("nothing", false)) and creature != null and is_instance_valid(creature):
				_float_world(creature.centre(), str(effect.get("reason", "Nothing to take")), DeepUi.DIM, 14)
		"bury_socket":
			if target_id == local_id and effect.has("socket") and int(effect.socket) < _socket_cards.size():
				var card: Control = _socket_cards[int(effect.socket)]
				DeepAudio.from(card, "rock_break", {"volume": 0.7})
				DeepUi.shake(card, 8.0, 0.4)
				_float_at(card, "Buried", Color("c8b8a0"), 16)
		"summon":
			if creature != null and is_instance_valid(creature):
				if effect.get("summoned", []).is_empty():
					_float_world(creature.centre() + Vector3(0, 0.6, 0), str(effect.get("reason", "No room")), DeepUi.DIM, 14)
				else:
					DeepAudio.play_at(global_position + _to_screen(creature.centre()), "rock_break", {"volume": 0.7})
					_fx.ring_wave(Vector3(creature.global_position.x, 0.0, creature.global_position.z), creature.tint, 3.0, 0.6)
					_float_world(creature.centre() + Vector3(0, 0.6, 0), "Calls for help", creature.tint.lightened(0.3), 18)
		"burrow":
			if creature != null and is_instance_valid(creature):
				_float_world(creature.global_position + Vector3(0, creature.anchor.y, 0), "Digs in", Color("c8b8a0"), 16)
		"absorb_color", "reflect", "mirror":
			if creature != null and is_instance_valid(creature):
				if bool(effect.get("nothing", false)):
					_float_world(creature.centre(), str(effect.get("reason", "")), DeepUi.DIM, 13)
				else:
					var hue := Color("e8e0ff")
					var said: String = "Refracts" if kind == "reflect" else "Holds up a mirror"
					if kind == "absorb_color":
						hue = Color("#" + str(DeepContent.color(str(effect.get("color", ""))).get("hue", "c8a8ff")))
						said = "Drinks %s" % str(DeepContent.color(str(effect.get("color", ""))).get("name", str(effect.get("color", "")).capitalize()))
					_fx.ring_wave(Vector3(creature.global_position.x, 0.0, creature.global_position.z), hue, 2.4, 0.6)
					_fx.glow_burst(creature.centre(), hue, 2.0, 0.4)
					creature.set_halo(hue)
					_float_world(creature.centre() + Vector3(0, 0.6, 0), said, hue, 18)
		"strength":
			## Stronger for the fight: every creature it reached flares.
			var lifted: CrystalCreature = _creature(target_id)
			if lifted != null:
				lifted.flash(2.0)
				_float_world(lifted.centre() + Vector3(0, 0.6, 0), "+%d Strength" % int(effect.get("amount", 0)), DeepUi.BAD, 16)
		"roll_again":
			if creature != null and is_instance_valid(creature) and not bool(effect.get("nothing", false)):
				_fx.sparks(creature.centre(), DeepUi.ACCENT, 20, 3.0, 0.5, 0.06)
				_float_world(creature.centre() + Vector3(0, 0.9, 0), "Again!", DeepUi.ACCENT, 18)
		"end_action":
			if creature != null and is_instance_valid(creature):
				_fx.stars(creature.global_position + Vector3(0, creature.anchor.y * 0.85, 0))
				_float_world(creature.centre() + Vector3(0, 0.6, 0), "Stumbles", Color("ffe27a"), 18)
		"purge":
			if creature != null and is_instance_valid(creature) and int(effect.get("purged", 0)) > 0:
				_fx.puff(creature.centre(), DeepUi.POISON, 20, 0.8, 1.2, 0.9, true)
				_float_world(creature.centre() + Vector3(0, 0.6, 0), "Sheds %d poison" % int(effect.purged), DeepUi.POISON, 16)
		"empower_next":
			if creature != null and is_instance_valid(creature):
				creature.flash(2.5)
				_float_world(creature.centre() + Vector3(0, 0.6, 0), "Empowered +%d%%" % int(effect.get("amount", 0)), DeepUi.BAD, 18)
		"rally":
			for id in effect.get("rallied", []):
				var ally: CrystalCreature = _creature(str(id))
				if ally != null:
					ally.flash(1.6)
					_fx.rise(ally.centre(), DeepUi.BAD, 12, 0.5)
					_float_world(ally.centre() + Vector3(0, 0.6, 0), "+%d" % int(effect.get("amount", 0)), DeepUi.BAD, 15)
		"grow_die":
			if creature != null and is_instance_valid(creature):
				_fx.sparks(creature.centre(), creature.tint, 24, 3.0, 0.6, 0.06)
				_float_world(creature.centre() + Vector3(0, 0.6, 0), "Another head" if not bool(effect.get("nothing", false)) else "No more heads", creature.tint.lightened(0.3), 18)
		"swell":
			if creature != null and is_instance_valid(creature):
				creature.hit(0.2)
				_fx.puff(creature.centre(), DeepUi.POISON, 8, 0.5, 0.9, 0.5, true)
				_float_world(creature.centre() + Vector3(0, 0.6, 0), "Swells · %d" % int(effect.get("swell_after", 0)), DeepUi.POISON, 15)
		"charge":
			if creature != null and is_instance_valid(creature):
				if not bool(effect.get("nothing", false)):
					creature.set_charging(true)
					_fx.rise(creature.centre(), Color("ffe27a"), 36, 1.0)
					_float_world(creature.centre() + Vector3(0, 0.6, 0), "Gathers light · %d" % int(effect.get("turns", 0)), Color("ffe27a"), 18)
		"downgrade_die", "grind_die", "break_gem", "lock_die", "mar_die", "break_die", "blank_face":
			if target_id == local_id:
				DeepAudio.play("block_break", {"volume": 0.7})
				_screen_fx.blink(DeepUi.BAD, 0.1)
				var said: String = {"downgrade_die": "A die shrinks", "grind_die": "A face ground down", "break_gem": "A gem melts!", "lock_die": "A die locked", "mar_die": "A face marred",
					"break_die": "A die breaks!", "blank_face": "A face burns blank"}.get(kind, kind)
				if kind == "downgrade_die" and effect.get("dice", []).size() > 1:
					said = "Every die shrinks"
				elif kind == "grind_die" and effect.get("dice", []).size() > 1:
					said = "Every face showing loses a point, for good"
				elif kind == "grind_die" and bool(effect.get("permanent", false)):
					said = "A face cut down, for good"
				elif kind in ["break_gem", "break_die"] and bool(effect.get("permanent", false)):
					said = ("A gem" if kind == "break_gem" else "A die") + " is gone for the fight!"
				_float_at(_tray_box if kind != "break_gem" else _hp_bar, said, DeepUi.BAD, 18)
				for die in effect.get("dice", []):
					if _dice_views.has(str(die.get("id", ""))):
						DeepUi.shake(_dice_views[str(die.id)], 12.0, 0.5)
				for socket in effect.get("sockets", []):
					if int(socket) < _socket_cards.size():
						DeepUi.shake(_socket_cards[int(socket)], 12.0, 0.5)
						_burst(self, _center_of(_socket_cards[int(socket)]), DeepUi.BAD, 16, 140.0, 0.6)

# --- the Creature Tells pass: what creatures do, shown on the dock (October 27, 2026) ------------

func _creature_point(id: String) -> Callable:
	## Where a creature stands on the screen, read whenever asked: the far end of a thread.
	return func() -> Vector2:
		var creature: CrystalCreature = _creature(id)
		if creature == null or not is_instance_valid(creature) or _camera == null:
			return Vector2(size.x * 0.5, size.y * 0.3)
		return _to_screen(creature.centre())

func _foe_name(id: String, fallback: String = "a creature") -> String:
	var foe: Dictionary = DeepBattle.enemy(state, id) if not id.is_empty() else {}
	return str(foe.get("name", fallback)) if not foe.is_empty() else fallback

func _telegraph(control: Control, words: String = "") -> void:
	## What a creature's move has just taken, lit where it stands on the dock: a pulsing red
	## outline with the move's name over it, for a moment.
	if _headless or control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return
	add_child(Marks.Telegraph.new(Rect2(_center_of(control) - control.size * 0.5, control.size), words))

func _refresh_marks() -> void:
	## The marks on the reader's dice and rail, drawn again after an event told them more.
	if state.is_empty() or _page == null or not _page.mine or me().is_empty():
		return
	var planning: bool = str(state.get("phase", "")) == "planning"
	_sync_tray(me(), planning)
	_sync_rail(me(), planning)

func _hover_thread(control: Control, creature_id: String, tone: Color) -> void:
	## A thread from a control on the dock to a creature while the pointer rests on it.
	if creature_id.is_empty():
		return
	var line: Array = [null]
	var host: Control = self
	control.mouse_entered.connect(func() -> void:
		if line[0] != null and is_instance_valid(line[0]):
			line[0].queue_free()
		line[0] = Marks.Tether.new(host, func() -> Vector2: return _center_of(control), _creature_point(creature_id), tone, true, 2.0))
	control.mouse_exited.connect(func() -> void:
		if line[0] != null and is_instance_valid(line[0]):
			(line[0] as Marks.Tether).fade_out()
		line[0] = null)
	control.tree_exiting.connect(func() -> void:
		if line[0] != null and is_instance_valid(line[0]):
			line[0].queue_free())

func _mark_badge(host: Control, want: Array, at: Vector2) -> void:
	## One badge on a die or a socket for what a creature did to it: a glyph in the creature's
	## colour, a plate on hover, and a thread back to the creature while the pointer rests.
	## `want` is [glyph, tone, title, text, creature id], or empty for none; a sixth, a face
	## mark, wears the mark the creature's move is engraved with on its die instead.
	var badge: Control = host.get_node_or_null("Mark")
	if want.is_empty():
		if badge != null:
			badge.name = "MarkGone"
			badge.queue_free()
		return
	var face_mark: String = str(want[5]) if want.size() > 5 else ""
	var key: String = "%s|%s|%s|%s|%s" % [str(want[0]), Color(want[1]).to_html(), str(want[2]), str(want[3]), face_mark]
	if badge != null and str(badge.get_meta("key", "")) == key:
		return
	if badge != null:
		badge.name = "MarkGone"
		badge.queue_free()
	var mark := Marks.Badge.new(str(want[0]), want[1])
	if not face_mark.is_empty():
		mark._texture = Look.mark_texture(face_mark)
	mark.name = "Mark"
	mark.position = at
	mark.set_meta("key", key)
	var title: String = str(want[2])
	var text: String = str(want[3])
	var tone: Color = want[1]
	mark.set_plate(func() -> Control: return Plates.words(title, text, "", tone), tone)
	if not str(want[4]).is_empty():
		mark.thread(self, _creature_point(str(want[4])), tone)
	host.add_child(mark)
	if not _headless and host.is_inside_tree():
		DeepUi.pop_in(mark, 0.0, 0.5)

func _rewrite_dice(effect: Dictionary, unit_id: String, tone: Color) -> void:
	## A gem changed the hand as it fired (Graft, a Raise, a Match): each die it changed is noted
	## for the turn, with what it showed before, and the tray syncs so they turn over onto the
	## faces they show now and wear the gem's emblem (`_rewrite_badge`). F2, November 13, 2026.
	var turn: int = int(state.get("turn", 0))
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var now: Dictionary = {}
	for roll in unit.get("hand", []):
		now[str(roll.get("die_id", ""))] = int(roll.get("value", 0))
	var shown: bool = _page != null and str(_page.id) == unit_id
	for id in effect.get("dice", []):
		if not now.has(str(id)):
			continue
		var was: int = -1
		if shown and _dice_views.has(str(id)) and is_instance_valid(_dice_views[str(id)]):
			was = int((_dice_views[str(id)] as DiceView).roll.get("value", -1))
		var key: String = "%s|%s" % [unit_id, str(id)]
		## A die changed twice keeps what it showed before the first change.
		if _rewritten.has(key) and int(_rewritten[key].turn) == turn:
			was = int(_rewritten[key].was)
		_rewritten[key] = {"turn": turn, "value": int(now[str(id)]), "was": was, "skill": str(effect.get("rewrite_by", "")), "tone": tone}
	if shown:
		_sync()

func _rewrite_badge(holder: Control, rewrite: Dictionary, now: int) -> void:
	## The emblem of the gem that changed this die, at its top-left corner, for the rest of the
	## turn; its plate says what it showed before. Gone with the turn (`rewrite` empty).
	var badge: Control = holder.get_node_or_null("Rewrite")
	if rewrite.is_empty():
		if badge != null:
			badge.name = "RewriteGone"
			badge.queue_free()
		return
	var skill: String = str(rewrite.get("skill", ""))
	var key: String = "%s|%d|%d" % [skill, int(rewrite.get("was", -1)), now]
	if badge != null and str(badge.get_meta("key", "")) == key:
		return
	if badge != null:
		badge.name = "RewriteGone"
		badge.queue_free()
	## The gem's own color: its Flawless line lands in gold, but the die wears whose it is.
	var own: String = str(DeepContent.skill(skill).get("color", "")) if not skill.is_empty() else ""
	var tone: Color = DeepUi.color(own) if not own.is_empty() else rewrite.get("tone", DeepUi.ACCENT)
	var named: String = str(DeepContent.skill(skill).get("name", "A gem")) if not skill.is_empty() else "A gem"
	var mark := Marks.Badge.new(GemIcons.emblem(skill) if not skill.is_empty() else "spark", tone, 24.0)
	mark.name = "Rewrite"
	mark.position = Vector2(-8.0, -9.0)
	mark.set_meta("key", key)
	var was: int = int(rewrite.get("was", -1))
	var said: String = ("It showed %d; %s made it %d for the rest of this turn." % [was, named, now]) if was >= 0 and was != now else ("%s made it %d for the rest of this turn." % [named, now])
	mark.set_plate(func() -> Control: return Plates.words("Changed by %s" % named, said, "", tone), tone)
	holder.add_child(mark)
	if not _headless and holder.is_inside_tree():
		DeepUi.pop_in(mark, 0.0, 0.5)

func _wyrm_would_reflect(foe: Dictionary) -> bool:
	## A wyrm throws back any gem fired at Resonance 0 or 1: while the hand being planned
	## would fire one at it, its dome stands, so the threat is seen before the lock-in.
	if not DeepCreatures.has_trait(foe, "reflect_zero_resonance") or str(state.get("phase", "")) != "planning":
		return false
	if str(me().get("target", "")) != str(foe.get("id", "")):
		return false
	for entry in _local_page.forecast.get("sockets", []):
		if bool(entry.get("active", false)) and int(entry.get("damage", 0)) > 0 and int(entry.get("resonance", 0)) <= 1:
			return true
	return false

func _next_blow_mark() -> Array:
	## The gem of the reader's hand whose blow lands first, as [glyph, color]: what a mirror
	## shows it will throw back. A plain gem mark when nothing would land.
	var unit: Dictionary = me()
	var rail: Array = unit.get("rail", [])
	for entry in _local_page.forecast.get("sockets", []):
		if bool(entry.get("active", false)) and int(entry.get("damage", 0)) > 0:
			var socket: int = int(entry.get("socket", -1))
			if socket >= 0 and socket < rail.size() and rail[socket] is Dictionary:
				return [GemMesh.emblem_of(rail[socket]), GemMesh.tint(rail[socket])]
	return ["gem", DeepUi.PAPER]

func _taken_count(foe_id: String) -> int:
	## Dice a creature's Latch took that are still away from their owners.
	var count: int = 0
	var turn: int = int(state.get("turn", 0))
	for id in _taken_by:
		var taken: Dictionary = _taken_by[id]
		if str(taken.get("by", "")) == foe_id and turn <= int(taken.get("turn", 0)) + 1:
			count += 1
	return count

func _gem_holder(unit_id: String, socket: int) -> Dictionary:
	## The creature holding the gem that stood in a socket, if one does.
	for foe in state.get("enemies", []):
		if int(foe.get("hp", 0)) <= 0:
			continue
		for held in foe.get("held_gems", []):
			if str(held.get("unit", "")) == unit_id and int(held.get("socket", -1)) == socket:
				return foe
	return {}

func _held_stone(foe: Dictionary, unit_id: String, socket: int) -> Dictionary:
	for held in foe.get("held_gems", []):
		if str(held.get("unit", "")) == unit_id and int(held.get("socket", -1)) == socket:
			return held.get("stone", {})
	return {}

func _drinker_of(stone: Dictionary) -> Dictionary:
	var color: String = DeepStone.color(stone)
	for foe in DeepBattle.living(state.get("enemies", [])):
		if foe.get("absorb", []).has(color):
			return foe
	return {}

func _capper_of(stone: Dictionary) -> Dictionary:
	## An Assayer whose cap this stone is over. (Each living creature's cap is read once while a
	## page is laid, `_laid`: every gem on the rail asks.)
	var caps: Array = []
	var keeping: bool = _laid_on()
	if keeping and _laid.has("#caps"):
		caps = _laid["#caps"]
	else:
		for foe in DeepBattle.living(state.get("enemies", [])):
			caps.append([foe, DeepCreatures.trait_value(foe, "carat_cap", 0)])
		if keeping:
			_laid["#caps"] = caps
	for entry in caps:
		if int(entry[1]) > 0 and int(stone.get("carat", 0)) > int(entry[1]):
			return entry[0]
	return {}

func _with_trait(trait_name: String) -> Dictionary:
	## The first living creature with a trait, or {} (kept while a page is laid, `_laid`).
	var keeping: bool = _laid_on()
	if keeping and _laid.has(trait_name):
		return _laid[trait_name]
	var found: Dictionary = {}
	for foe in DeepBattle.living(state.get("enemies", [])):
		if DeepCreatures.has_trait(foe, trait_name):
			found = foe
			break
	if keeping:
		_laid[trait_name] = found
	return found

func _with_move_kind(kind: String) -> Dictionary:
	## A living creature with a face that does this (a Foreman's Bury, a Paradox Moth's Unravel).
	for foe in DeepBattle.living(state.get("enemies", [])):
		for move in DeepCreatures.moves_for(foe):
			for effect in move.get("effects", []):
				if effect is Dictionary and str(effect.get("kind", "")) == kind:
					return foe
	return {}

func _rule_mark(foe: Dictionary, trait_key: String) -> String:
	## The face mark of the creature's move that pins this rule (W3: Low Ceiling, Jam...).
	return str(EffectChips.rule_move(foe, trait_key).get("mark", ""))

func _matching_ids(unit: Dictionary) -> Array:
	## The dice of a hand that match another (a Hall of Mirrors' price), as the rules read them.
	var out: Array = []
	for group in DeepHand.analyze(unit.get("hand", [])).get("groups", []):
		if int(group.get("count", 0)) >= 2:
			out.append_array(group.get("dice", []))
	return out

func _move_mark(foe: Dictionary, kind: String) -> String:
	## The face mark of the creature's move that does this, for a badge to wear.
	for move in DeepCreatures.moves_for(foe):
		for effect in move.get("effects", []):
			if effect is Dictionary and str(effect.get("kind", "")) == kind:
				return str(move.get("mark", ""))
	return ""

func _fogger(unit: Dictionary, socket: int) -> Dictionary:
	## The creature whose fog is over this socket (`player.fog`), else one that fogs.
	for fog in unit.get("fog", []):
		if fog is Dictionary and int(fog.get("socket", -1)) == socket:
			var by: Dictionary = DeepBattle.enemy(state, str(fog.get("by", "")))
			if not by.is_empty():
				return by
	var with_move: Dictionary = _with_move_kind("fog")
	return with_move if not with_move.is_empty() else _with_trait("cloud_socket")

func _sync_socket_marks(unit: Dictionary, socket: int, card: Control, stone: Variant) -> void:
	## What a creature has done to one socket, worn on it: fog, rubble, a leech clinging to the
	## gem, the ghost of a gem a creature holds or snuffed out, a colour being drunk, a carat
	## cap; a badge for whichever matters most, with its plate and its thread.
	var slot: Control = card.get_node_or_null("Slot")
	if slot == null:
		return
	var unit_id: String = str(unit.get("id", ""))
	var ring: SocketRing = slot.get_node_or_null("Ring")
	var clouded: bool = DeepPatch.holds(unit.get("clouded", []), socket)
	var buried: bool = DeepPatch.holds(unit.get("buried", []), socket)
	## A Star Leech on the finest gem: its blows land on its owner until they hit the leech.
	var clung: Dictionary = unit.get("clung", {}) if unit.get("clung", null) is Dictionary else {}
	var leech: Dictionary = DeepBattle.enemy(state, str(clung.get("by", ""))) if int(clung.get("socket", -1)) == socket else {}
	if not leech.is_empty() and int(leech.get("hp", 0)) <= 0:
		leech = {}
	var holder: Dictionary = _gem_holder(unit_id, socket)
	var snuffed: Dictionary = _snuffed.get("%s|%d" % [unit_id, socket], {})
	var regrowing: bool = unit.get("broken_gems", []).any(func(e: Dictionary) -> bool: return int(e.get("at", -1)) == socket)
	if stone is Dictionary:
		snuffed = {}
		regrowing = false
	var drinker: Dictionary = _drinker_of(stone) if stone is Dictionary else {}
	var capper: Dictionary = _capper_of(stone) if stone is Dictionary else {}
	## Fog: it drifts in from the creature that breathed it, and is blown off in one gust.
	var fog: Control = slot.get_node_or_null("Fog")
	if clouded and fog == null:
		fog = Marks.FogBank.new(SOCKET_EDGE * 0.5)
		fog.name = "Fog"
		fog.position = (slot.size - fog.size) * 0.5 if slot.size.x > 0.0 else Vector2.ZERO
		slot.add_child(fog)
		if _headless or not is_inside_tree():
			fog.modulate.a = 1.0
		else:
			_fog_arrives(unit_id, socket, fog)
	elif not clouded and fog != null:
		fog.name = "FogGone"
		if _headless:
			fog.queue_free()
		else:
			(fog as Marks.FogBank).blow_away()
	## Rubble: it falls in from above and sits for the turn.
	var rubble: Control = slot.get_node_or_null("Rubble")
	if buried and rubble == null:
		rubble = Marks.Rubble.new(SOCKET_EDGE)
		rubble.name = "Rubble"
		slot.add_child(rubble)
		if not _headless and is_inside_tree():
			(rubble as Marks.Rubble).fall_in()
			_burst(self, _center_of(slot), Marks.DUST, 14, 90.0, 0.7, 6.0)
	elif not buried and rubble != null:
		rubble.name = "RubbleGone"
		rubble.queue_free()
	## The ghost of the gem that stood here.
	if ring != null:
		ring.ghost = not holder.is_empty() or not snuffed.is_empty() or regrowing
		ring.dark = not snuffed.is_empty() or regrowing
	var ghost: Control = slot.get_node_or_null("HeldGhost")
	if not holder.is_empty():
		if ghost == null:
			var kept: Dictionary = _held_stone(holder, unit_id, socket)
			if not kept.is_empty():
				var faint := Thumbs.GemThumb.new(kept, SOCKET_EDGE - 22)
				faint.name = "HeldGhost"
				faint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 11)
				faint.live_on_hover = false
				faint.mouse_filter = Control.MOUSE_FILTER_IGNORE
				faint.modulate = Color(0.8, 0.85, 1.0, 0.3)
				slot.add_child(faint)
	elif ghost != null:
		ghost.name = "HeldGhostGone"
		ghost.queue_free()
	## The badge, for whatever matters most.
	var want: Array = []
	## Rubble and fog that hold for a few turns count them down on the socket (W1, F6).
	var held_for: int = 0
	var held_tone: Color = Marks.DUST
	if clouded:
		var fogger: Dictionary = _fogger(unit, socket)
		var fog_entry: Dictionary = DeepBattle.hold_at(unit, "fog", socket)
		held_for = DeepBattle.hold_left(fog_entry, int(state.get("turn", 0)))
		held_tone = Marks.CLOUD
		var fogger_name: String = str(fogger.get("name", "the creature that fogged it"))
		var lifts: String = "Hit %s to clear it." % fogger_name
		if held_for > 0:
			lifts = "It lifts on its own after %s, or as soon as you hit %s." % [DeepUi.plural(held_for, "more turn"), fogger_name]
		want = ["cloud", Marks.CLOUD, "Clouded by %s" % str(fogger.get("name", "the Clouder")), ("Fog over the socket for %s: the gem cannot fire. " % DeepUi.plural(int(fog_entry.get("turns", 0)), "turn") if held_for > 0 else "Fog over the socket: the gem cannot fire. ") + lifts, str(fogger.get("id", ""))]
	elif buried:
		var digger: Dictionary = _with_move_kind("bury_socket")
		if digger.is_empty():
			digger = _with_trait("bury_socket")
		var rubble_entry: Dictionary = DeepBattle.hold_at(unit, "rubble", socket)
		held_for = DeepBattle.hold_left(rubble_entry, int(state.get("turn", 0)))
		var said: String = "Rubble over the socket: the gem cannot fire this turn. It clears as the next turn is dug."
		if held_for > 0:
			said = "Rubble over the socket for %s: the gem cannot fire. It digs itself out after %s." % [DeepUi.plural(int(rubble_entry.get("turns", 0)), "turn"), DeepUi.plural(held_for, "more turn")]
		elif not rubble_entry.is_empty():
			said = "Rubble over the socket for the rest of the fight: the gem cannot fire."
		want = ["rampart", Marks.DUST, "Buried by %s" % str(digger.get("name", "the Foreman")), said, str(digger.get("id", "")), _move_mark(digger, "bury_socket")]
	elif not leech.is_empty():
		## The face its Cling is engraved with, on the gem it clings to.
		want = ["gem", Look.ink("meddle"), "%s clings to it" % str(leech.get("name", "A Star Leech")),
			"When this gem fires, its blows land on you. Hit %s to shake it off." % str(leech.get("name", "the leech")), str(leech.get("id", "")), _move_mark(leech, "cling")]
	elif not holder.is_empty():
		want = ["chest", DeepUi.ORE, "Held by %s" % str(holder.get("name", "a creature")), "It took the gem off your rail. The gem comes back when it dies.", str(holder.get("id", ""))]
	elif not snuffed.is_empty():
		want = ["cross_out", DeepUi.MUTED, "Snuffed by %s" % str(snuffed.get("name", "a creature")), "The gem is gone for the fight." if bool(snuffed.get("permanent", false)) else "The gem is back next turn.", str(snuffed.get("by", ""))]
	elif regrowing:
		want = ["cross_out", DeepUi.MUTED, "Broken", "The gem is back next turn.", ""]
	elif not drinker.is_empty():
		var named: Dictionary = DeepContent.color(DeepStone.color(stone))
		var hue := Color("#" + str(named.get("hue", "c8a8ff")))
		want = ["gem", hue, "Drunk by %s" % str(drinker.get("name", "the Kaleidoscope")), "%s gems do it no damage; what they would give you, it takes." % str(named.get("name", "These")), str(drinker.get("id", ""))]
	elif not capper.is_empty():
		var cap: int = DeepCreatures.trait_value(capper, "carat_cap", 0)
		want = ["scales", DeepUi.ACCENT, "Capped at %d ct by %s" % [cap, str(capper.get("name", "the Assayer"))], "No gem counts for more than %d carats while it stands." % cap, str(capper.get("id", ""))]
	elif stone is Dictionary:
		## A Mirror held up where this gem's blow would land, its target's or one its splash
		## reaches: the blow comes straight back, and the socket says so before the lock-in
		## (P11, the owner's call, November 21, 2026). The Mirror chip's own mark and color.
		var mirror: Dictionary = _mirror_on(socket)
		if not mirror.is_empty():
			var foe: Dictionary = mirror.foe
			want = ["copy", MIRROR_TONE, "%s holds up a Mirror" % str(foe.get("name", "A creature")),
				"This gem's blow on it comes straight back at you: %s damage." % DeepUi.number(int(mirror.back)), str(foe.get("id", ""))]
	_mark_badge(slot, want, Vector2(-7, -7))
	RailWarnings.countdown(slot, held_for, held_tone)
	## A colour being drunk steps the stone back a little, short of a blocked one's grey; a gem
	## a leech clings to takes on its violet.
	if not drinker.is_empty() and slot.modulate == Color.WHITE:
		slot.modulate = Color(0.78, 0.78, 0.84)
	var cling: Control = slot.get_node_or_null("Clung")
	if not leech.is_empty() and cling == null:
		cling = Look.ClingRing.new(SOCKET_EDGE)
		cling.name = "Clung"
		cling.position = (slot.size - cling.size) * 0.5 if slot.size.x > 0.0 else Vector2.ZERO
		slot.add_child(cling)
		if not _headless and is_inside_tree():
			DeepUi.pop_in(cling, 0.0, 1.3)
	elif leech.is_empty() and cling != null:
		cling.name = "ClungGone"
		cling.queue_free()

func _fog_arrives(unit_id: String, socket: int, fog: Control) -> void:
	## The Clouder breathes out: a puff drifts from it down to the socket and settles as fog.
	var unit: Dictionary = DeepBattle.player(state, unit_id)
	var fogger: Dictionary = _fogger(unit, socket)
	var creature: CrystalCreature = _creature(str(fogger.get("id", ""))) if not fogger.is_empty() else null
	if creature == null or _fx == null:
		(fog as Marks.FogBank).appear()
		return
	## Held by a weak reference: the rail may be laid out again (and the fog with it) while the
	## puff is still in the air (November 20, 2026).
	var puff_ref: WeakRef = weakref(fog)
	_fx.projectile(creature.centre(), _origin_for(unit_id, socket), Color("dfe6ff"), 0.45, 0.22, func() -> void:
		var puff: Control = _held_control(puff_ref)
		if puff != null:
			(puff as Marks.FogBank).appear(), 0.6)

func _sync_die_marks(holder: Control, view: DiceView, roll: Dictionary, unit: Dictionary) -> void:
	## What a creature has done to one die, worn on it: dimmed and crackling when locked,
	## dimmed in a claw or a tick's mouth, a wave for Dread, a cog when a creature rolled it;
	## a badge for whichever matters most, and the size it was if it shrank this turn.
	var id: String = str(roll.get("die_id", ""))
	var turn: int = int(state.get("turn", 0))
	var locked: bool = bool(roll.get("locked", false)) or bool(roll.get("lock_next", false))
	var gripped: bool = unit.get("gripped", null) is Dictionary and unit.gripped.has(id)
	var taken: Dictionary = _taken_by.get(id, {})
	var taken_now: bool = not taken.is_empty() and int(taken.get("turn", -1)) == turn
	var dread: bool = int(unit.get("statuses", {}).get("dread", 0)) > 0
	var roller: Dictionary = _roller(state)
	var shrunk: Dictionary = _shrunk.get(id, {})
	var shrunk_now: bool = not shrunk.is_empty() and int(shrunk.get("turn", -1)) == turn
	## A Paradox Moth's Unravel: a die rerolled last turn came up blank, and stays so this turn.
	var blanked: bool = bool(roll.get("blanked", false))
	## A Warden's rule this turn (W3, November 13, 2026): the die counts for nothing, whatever it
	## shows, until the creature acts again or falls. A Hall of Mirrors marks the dice that match.
	var numb: String = str(roll.get("numb", ""))
	var numb_foe: Dictionary = DeepBattle.enemy(state, str(roll.get("numb_by", ""))) if not numb.is_empty() else {}
	if numb_foe.is_empty() or int(numb_foe.get("hp", 0)) <= 0:
		numb = ""
	var mirrors: Dictionary = _with_trait("set_toll")
	var matched: bool = not mirrors.is_empty() and _matching_ids(unit).has(id)
	Marks.dim(holder, DIE_EDGE, locked or gripped or taken_now or not numb.is_empty(), Color(0.16, 0.08, 0.28, 0.55) if blanked else (Color(0.03, 0.06, 0.14, 0.6) if not numb.is_empty() else Color(0, 0, 0, 0.5)))
	Marks.numb_pill(holder, DIE_EDGE, not numb.is_empty())
	var crackle: Control = holder.get_node_or_null("Crackle")
	if locked and not blanked and crackle == null:
		crackle = Marks.Crackle.new(DIE_EDGE)
		crackle.name = "Crackle"
		holder.add_child(crackle)
	elif (not locked or blanked) and crackle != null:
		crackle.name = "CrackleGone"
		crackle.queue_free()
	## Its face counts for nothing this turn, whatever the solid shows: said over it.
	var blank_word: Control = holder.get_node_or_null("BlankWord")
	if blanked and blank_word == null:
		var plate := PanelContainer.new()
		plate.name = "BlankWord"
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.z_index = 2
		plate.add_theme_stylebox_override("panel", DeepUi.capsule(plate, Color(0.08, 0.04, 0.14, 0.96), Look.ink("meddle"), 2, 8, 1))
		var said := DeepUi.label(plate, "BLANK", 12, Look.ink("meddle"), HORIZONTAL_ALIGNMENT_CENTER)
		said.add_theme_font_override("font", DeepUi.bold_font())
		holder.add_child(plate)
		plate.reset_size()
		plate.position = Vector2((DIE_EDGE - plate.size.x) * 0.5, DIE_EDGE * 0.5 - plate.size.y * 0.5)
		blank_word = plate
	elif not blanked and blank_word != null:
		blank_word.name = "BlankWordGone"
		blank_word.queue_free()
	var want: Array = []
	if blanked:
		var moth: Dictionary = _with_move_kind("blank_next")
		want = ["cross_out", Look.ink("meddle"), "Blanked by %s" % str(moth.get("name", "a creature")),
			"Rerolled last turn, it came up blank: it shows nothing this turn and cannot be rerolled.", str(moth.get("id", "")), _move_mark(moth, "blank_next")]
	elif locked:
		var locker: Dictionary = _locked_by.get(id, {})
		want = ["lock", Marks.SHOCK, "Locked by %s" % str(locker.get("name", "a creature")),
			"No reroll: it shows what it showed. It is thrown again next turn." if bool(roll.get("locked", false)) else "It comes up next turn exactly as it shows now, and cannot be rerolled.", str(locker.get("by", ""))]
	elif gripped:
		var claw: String = str(unit.gripped[id])
		want = ["die", Color("8fd0e8"), "Gripped by %s" % _foe_name(claw, "the crayfish"), "It sits out of every throw until the crayfish is hurt.", claw]
	elif taken_now:
		want = ["die", DeepUi.POISON, "Taken by %s" % str(taken.get("name", "a creature")), "It sits out next turn, then comes back.", str(taken.get("by", ""))]
	elif not numb.is_empty():
		var foe_name: String = str(numb_foe.get("name", "a creature"))
		var trait_key: String = {"small": "numb_small", "low": "numb_low", "high": "numb_high"}.get(numb, "numb_small")
		var line: int = DeepCreatures.trait_value(numb_foe, trait_key, 0)
		var move_name: String = str(EffectChips.rule_move(numb_foe, trait_key).get("name", "Its rule"))
		var said: String = {"small": "%s: your smallest dice count for nothing this turn, whatever they show." % move_name,
			"low": "%s: a die showing %d or less counts for nothing this turn. Reroll it to bring it up." % [move_name, line],
			"high": "%s: a die showing %d or more counts for nothing this turn. Reroll it to bring it down." % [move_name, line]}.get(numb, "")
		want = [{"small": "die", "low": "low", "high": "high"}.get(numb, "cross_out"), Look.ink("meddle"), "Counts for nothing",
			said + " This die counts again when %s acts, or the moment it falls." % foe_name, str(numb_foe.get("id", "")), _rule_mark(numb_foe, trait_key)]
	elif dread:
		want = ["drop", Marks.WATER, "Dread", "The bowl is thrown a size smaller next turn.", ""]
	elif not roller.is_empty():
		want = ["gear", Marks.DUST, "Rolled by %s" % str(roller.get("name", "the Drill")), "It threw your dice this turn: no rerolls.", str(roller.get("id", ""))]
	elif matched:
		var price: int = DeepCreatures.trait_value(mirrors, "set_toll", 1)
		want = ["pair", Look.ink("meddle"), str(EffectChips.rule_move(mirrors, "set_toll").get("name", "Hall of Mirrors")), "This die matches another: every throw this turn costs you %d health for it (never your last). Five different values cost nothing. It lifts when %s acts again, or falls." % [price, str(mirrors.get("name", "the Regent"))],
			str(mirrors.get("id", "")), _rule_mark(mirrors, "set_toll")]
	_mark_badge(holder, want, Vector2(DIE_EDGE - 14.0, -8.0))
	var tag: Label = holder.get_node_or_null("Shrunk")
	if shrunk_now:
		if tag == null:
			tag = DeepUi.label(holder, "", 11, Color("ff9a3a"), HORIZONTAL_ALIGNMENT_CENTER)
			tag.name = "Shrunk"
			tag.add_theme_font_override("font", DeepUi.bold_font())
			tag.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
			tag.add_theme_constant_override("outline_size", 4)
			tag.position = Vector2(-10, -18)
			tag.size = Vector2(DIE_EDGE + 20, 16)
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.z_index = 2
		var from: String = str(shrunk.get("from", "")).to_lower()
		tag.text = ("%s → %s" % [from, str(shrunk.get("to", "")).to_lower()]) if not from.is_empty() else "shrunk"
	elif tag != null:
		tag.name = "ShrunkGone"
		tag.queue_free()
	## A creature's throw: the dice wear its rust.
	view.modulate = Color("d9b48a") if not roller.is_empty() else Color.WHITE

func _sync_ghost_seats(unit: Dictionary) -> void:
	## Seats in the tray for the dice that are not in the hand: in a crayfish's claw, in a
	## tick's mouth, broken for a turn, or unmade for the fight. Each says who has it.
	var hand_ids: Dictionary = {}
	for roll in unit.get("hand", []):
		hand_ids[str(roll.get("die_id", ""))] = true
	var seats: Array = []
	var gripped: Variant = unit.get("gripped", null)
	for die in unit.get("dice", []):
		var id: String = str(die.get("id", ""))
		if hand_ids.has(id):
			continue
		if gripped is Dictionary and gripped.has(id):
			var claw: String = str(gripped[id])
			seats.append([id, "die", Color("8fd0e8"), "Gripped by %s" % _foe_name(claw, "the crayfish"), "It sits out of every throw until the crayfish is hurt.", false, claw])
		elif _taken_by.has(id):
			var taken: Dictionary = _taken_by[id]
			seats.append([id, "die", DeepUi.POISON, "Taken by %s" % str(taken.get("name", "a creature")), "It sits this turn out and comes back next turn.", false, str(taken.get("by", ""))])
		else:
			seats.append([id, "die", DeepUi.MUTED, "Sitting out", "This throw went without it.", false, ""])
	var broken_ids: Dictionary = {}
	for entry in unit.get("broken_dice", []):
		var id: String = str(entry.get("id", entry.get("die_id", "")))
		if id.is_empty() and entry.get("was", null) is Dictionary:
			id = str(entry.was.get("id", ""))
		if id.is_empty():
			continue
		broken_ids[id] = true
		var breaker: Dictionary = _broken_by.get(id, {})
		seats.append([id, "cross_out", DeepUi.BAD, "Broken by %s" % str(breaker.get("name", "a creature")) if not breaker.is_empty() else "Broken", "It is back in the bowl next turn.", true, str(breaker.get("by", ""))])
	var owned: Dictionary = {}
	for die in unit.get("dice", []):
		owned[str(die.get("id", ""))] = true
	for id in unit.get("fight_dice", {}):
		if owned.has(str(id)) or broken_ids.has(str(id)):
			continue
		var breaker: Dictionary = _broken_by.get(str(id), {})
		seats.append([str(id), "cross_out", Color("b58cff"), "Unmade by %s" % str(breaker.get("name", "a creature")) if not breaker.is_empty() else "Unmade", "Gone for the fight.", true, str(breaker.get("by", ""))])
	var key: String = ";".join(seats.map(func(seat: Array) -> String: return "%s|%s|%s" % [str(seat[0]), str(seat[3]), str(seat[6])]))
	if key == _page.ghost_key:
		return
	_page.ghost_key = key
	for child in _tray_box.get_children():
		if str(child.name).begins_with("Ghost_"):
			child.name = "GhostGone"
			child.queue_free()
	for seat in seats:
		var holder := Control.new()
		holder.name = "Ghost_" + str(seat[0])
		holder.custom_minimum_size = Vector2(DIE_EDGE, DIE_EDGE + DIE_WORDS)
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		_tray_box.add_child(holder)
		var ghost := Marks.GhostSeat.new(DIE_EDGE, str(seat[1]), seat[2], bool(seat[5]))
		holder.add_child(ghost)
		var title: String = str(seat[3])
		var text: String = str(seat[4])
		var tone: Color = seat[2]
		Tips.attach(ghost, func() -> Control: return Plates.words(title, text, "", tone), {"tone": tone})
		_hover_thread(ghost, str(seat[6]), tone)
		if not _headless and is_inside_tree():
			DeepUi.pop_in(holder, 0.0, 0.6)

func _sync_water(unit: Dictionary) -> void:
	## Dread on the reader: water rises over their tray and the dice sit in it, drained as the
	## next turn opens without it.
	if not _page.mine or _hud == null:
		return
	var dread: bool = int(unit.get("statuses", {}).get("dread", 0)) > 0 and not bool(unit.get("downed", false))
	if dread and (_water == null or not is_instance_valid(_water)):
		_water = Marks.Water.new()
		_water.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hud.add_child(_water)
		if _headless:
			(_water as Marks.Water).level = 0.6
		else:
			(_water as Marks.Water).rise(0.6)
	elif not dread and _water != null and is_instance_valid(_water):
		(_water as Marks.Water).drain()
		_water = null

func _reroll_cross(on: bool) -> void:
	## A creature rolled for the party: Reroll is crossed out, not only greyed.
	if _reroll_button == null:
		return
	var cross: Control = _reroll_button.get_node_or_null("Cross")
	if cross == null and on:
		cross = Marks.Cross.new()
		cross.name = "Cross"
		_reroll_button.add_child(cross)
	if cross != null:
		cross.visible = on

func _reflected_blow(back: Dictionary, creature: CrystalCreature, glass: Color, word: String) -> void:
	## A blow of the reader's own thrown back at them (a refraction, a mirror): a streak from
	## the barrier to their ring of health, the ring jolts, the screen edge flashes, and the
	## number lands saying it was reflected.
	var target_id: String = str(back.get("target", ""))
	if target_id == local_id and not _headless and creature != null and is_instance_valid(creature) and _hp_bar != null:
		var from: Vector2 = _to_screen(creature.barrier_point())
		var ring: Vector2 = _center_of(_hp_bar)
		Marks.Tether.flash(self, from, ring, glass, 4.0, 0.0, 0.5)
		_fx.projectile(creature.barrier_point(), _before_me(1.6, -0.6), glass, 0.25, 0.14, Callable(), 0.3)
		DeepUi.shake(_hp_bar, 10.0, 0.35)
		_screen_fx.wound(0.5)
		_screen_fx.blink(glass, 0.18)
	_land_late(back, int(back.get("hp_loss", 0)), int(back.get("absorbed", 0)))
	_reflecting = word
	_enemy_effect(back, creature)
	_reflecting = ""

func _dock_tell(effect: Dictionary, creature: CrystalCreature) -> void:
	## What a creature's move did to the reader's dice and gems, shown on the dock as it
	## lands: the state already shows the result; this is the beat that says who did it and
	## lights what it took, and the memory the marks read afterwards.
	var kind: String = str(effect.get("kind", ""))
	var target_id: String = str(effect.get("target", ""))
	if bool(effect.get("nothing", false)):
		return
	var by: String = _acting_id
	var name: String = _foe_name(by)
	var from: Vector2 = _to_screen(creature.centre()) if creature != null and is_instance_valid(creature) and _camera != null else Vector2(size.x * 0.5, size.y * 0.3)
	match kind:
		"strength":
			var lifted: CrystalCreature = _creature(target_id)
			if lifted != null:
				lifted.bulk_up()
		"die_steal":
			if target_id != local_id:
				return
			var unit: Dictionary = me()
			var dice: Array = unit.get("dice", [])
			if dice.size() < 2:
				return
			## The die that goes is the last in the bowl (see the turn's opening in DeepBattle).
			var die: Dictionary = dice.back()
			var id: String = str(die.get("id", ""))
			_taken_by[id] = {"by": by, "name": name, "turn": int(state.get("turn", 0))}
			var view: Control = _dice_views.get(id, null)
			if view != null and is_instance_valid(view) and not _headless:
				_telegraph(view.get_parent(), _acting_move)
				var tongue: Color = creature.tint.lightened(0.3) if creature != null and is_instance_valid(creature) else DeepUi.POISON
				Marks.Tether.flash(self, from, _center_of(view), tongue, 5.0, 0.0, 0.5)
				var face: int = -1
				for roll in unit.get("hand", []):
					if str(roll.get("die_id", "")) == id:
						face = int(roll.get("face", -1))
				var copy: Control = Thumbs.DieThumb.new(die, DIE_EDGE, face)
				copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var at: Vector2 = _center_of(view)
				var thief: String = by
				_later_do(0.3, func() -> void:
					if not is_inside_tree():
						return
					DeepAudio.play("die_pick", {"volume": 0.6})
					Marks.fly(self, copy, at, _creature_point(thief).call(), 0.45, 0.25, 30.0))
			_refresh_marks()
		"die_lock", "lock_die":
			if target_id != local_id:
				return
			for entry in effect.get("dice", []):
				var id: String = str(entry.get("id", "")) if entry is Dictionary else str(entry)
				_locked_by[id] = {"by": by, "name": name}
				var view: Control = _dice_views.get(id, null)
				if view != null and is_instance_valid(view) and not _headless:
					_telegraph(view.get_parent(), _acting_move)
					Marks.Tether.flash(self, from, _center_of(view), Marks.SHOCK, 3.0, 10.0, 0.45)
			if not _headless:
				DeepAudio.play("dice_lock", {"volume": 0.6})
			_refresh_marks()
		"grip_die":
			if target_id == local_id and _dice_views.has(str(effect.get("gripped", ""))):
				_telegraph((_dice_views[str(effect.get("gripped", ""))] as Control).get_parent(), _acting_move)
		"break_die":
			if target_id != local_id:
				return
			for die in effect.get("dice", []):
				_broken_by[str(die.get("id", ""))] = {"by": by, "name": name, "permanent": bool(effect.get("permanent", false))}
			_refresh_marks()
			if _headless:
				return
			for die in effect.get("dice", []):
				var id: String = str(die.get("id", ""))
				var move_name: String = _acting_move
				## The seat it leaves is laid out by the tray a frame later: the beam waits for it.
				_later_do(0.06, func() -> void:
					var spot: Control = _tray_box.get_node_or_null("Ghost_" + id)
					if spot == null:
						spot = _dice_views.get(id, null)
					if spot == null or not is_instance_valid(spot) or not is_inside_tree():
						return
					_telegraph(spot, move_name)
					Marks.Tether.flash(self, from, _center_of(spot), Color("b58cff"), 3.0, 0.0, 0.4)
					var at: Vector2 = _center_of(spot)
					_later_do(0.22, func() -> void:
						if is_inside_tree():
							add_child(Marks.Shards.new(at, Color("f4f2ea"), 9, true))
							DeepAudio.play("die_break", {"volume": 0.7})))
		"downgrade_die":
			if target_id != local_id:
				return
			var unit: Dictionary = me()
			for die in effect.get("dice", []):
				var id: String = str(die.get("id", ""))
				var was: String = str(unit.get("fight_dice", {}).get(id, {}).get("was", {}).get("shape", ""))
				_shrunk[id] = {"from": was, "to": str(die.get("shape", "")), "turn": int(state.get("turn", 0))}
				var view: Control = _dice_views.get(id, null)
				if view != null and is_instance_valid(view) and not _headless:
					_telegraph(view.get_parent(), _acting_move)
					var at: Vector2 = _center_of(view)
					_burst(self, at, Color("ff7a2a"), 14, 90.0, 0.5, 5.0)
					_burst(self, at + Vector2(0, -20), Color("9aa4c2"), 8, 50.0, 0.9, 7.0)
					(view as DiceView).pop(1.0, Color("ff7a2a"))
			_refresh_marks()
		"dice_dread":
			if target_id == local_id and not _headless and _tray_box != null:
				_burst(self, _center_of(_tray_box), Marks.WATER, 26, 150.0, 0.6, 5.0)
				DeepAudio.play("splash", {"volume": 0.6})
		"grind_die", "blank_face":
			if target_id != local_id or _headless:
				return
			for die in effect.get("dice", []):
				var id: String = str(die.get("id", ""))
				var view: Control = _dice_views.get(id, null)
				if view == null or not is_instance_valid(view):
					continue
				var holder: Control = view.get_parent()
				var now: int = int((view as DiceView).roll.get("value", 0))
				for roll in me().get("hand", []):
					if str(roll.get("die_id", "")) == id:
						now = int(roll.get("value", now))
				## The face as it was: remembered from the last sync, or a point over the cut.
				var shown: int = int(holder.get_meta("prev_value", now + 1 if kind == "grind_die" else now))
				var tile := Marks.TilePop.new(DIE_EDGE * 0.6, str(shown) if shown > 0 else "")
				add_child(tile)
				var at: Vector2 = _center_of(view)
				tile.position = at - tile.size * 0.5
				_telegraph(holder, _acting_move)
				if kind == "grind_die":
					tile.drop()
					_burst(self, at, Color.WHITE, 8, 90.0, 0.4, 3.0)
					DeepAudio.play("chisel", {"volume": 0.6})
				else:
					tile.burn(self, at)
					DeepAudio.play("flame", {"volume": 0.5})
		"hold_gem":
			var held: Dictionary = effect.get("held", {})
			if held.is_empty() or str(held.get("unit", "")) != local_id or _headless:
				return
			var socket: int = int(held.get("socket", -1))
			if socket < 0 or socket >= _socket_cards.size():
				return
			var card: Control = _socket_cards[socket]
			_telegraph(card, _acting_move)
			var stone: Dictionary = _held_stone(DeepBattle.enemy(state, by), local_id, socket)
			if not stone.is_empty():
				var copy: Control = Thumbs.GemThumb.new(stone, SOCKET_EDGE - 22)
				copy.set("live_on_hover", false)
				copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
				Marks.fly(self, copy, _center_of(card), _creature_point(by).call(), 0.5, 0.3, 40.0)
		"break_gem":
			if target_id != local_id:
				return
			for socket in effect.get("sockets", []):
				_snuffed["%s|%d" % [local_id, int(socket)]] = {"by": by, "name": name, "permanent": bool(effect.get("permanent", false)), "turn": int(state.get("turn", 0))}
				if int(socket) < _socket_cards.size() and not _headless:
					var card: Control = _socket_cards[int(socket)]
					_telegraph(card, _acting_move)
					add_child(Marks.Shards.new(_center_of(card), _stone_color(local_id, int(socket), ""), 8, true))
					DeepAudio.play("gem_shatter", {"volume": 0.6})
			_refresh_marks()
		"swap_gems":
			var pair: Array = effect.get("swapped", [])
			if target_id != local_id or pair.size() != 2 or _headless:
				return
			var rail: Array = me().get("rail", [])
			for k in range(2):
				var here: int = int(pair[k])
				var there: int = int(pair[1 - k])
				if here >= _socket_cards.size() or there >= _socket_cards.size():
					continue
				_telegraph(_socket_cards[here], _acting_move)
				## The gem now at `here` came from `there`: a copy of it slides over.
				if here < rail.size() and rail[here] is Dictionary:
					var copy: Control = Thumbs.GemThumb.new(rail[here], SOCKET_EDGE - 22)
					copy.set("live_on_hover", false)
					copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
					var picture: Control = _socket_cards[here].get_node_or_null("Slot/Gem")
					if picture != null:
						picture.modulate.a = 0.0
						var shown_ref: WeakRef = weakref(picture)
						_later_do(0.55, func() -> void:
							var shown: Control = _held_control(shown_ref)
							if shown != null:
								shown.modulate.a = 1.0)
					Marks.fly(self, copy, _center_of(_socket_cards[there]), _center_of(_socket_cards[here]), 0.5, 1.0, 36.0 * (1.0 if k == 0 else -1.0))
			if int(pair[0]) < _socket_cards.size() and int(pair[1]) < _socket_cards.size():
				_burst(self, (_center_of(_socket_cards[int(pair[0])]) + _center_of(_socket_cards[int(pair[1])])) * 0.5, Color("b58cff"), 16, 120.0, 0.5)
		"bury_socket":
			if target_id == local_id and effect.has("socket") and int(effect.socket) < _socket_cards.size():
				_telegraph(_socket_cards[int(effect.socket)], _acting_move)

func _slash(color: Color, anim: String = "") -> void:
	## The blow's mark across the view, shaped by the move that landed it (the owner, November
	## 5): a bite is two arcs closing on each other, a sting one bright point with short rays, a
	## slam a wide smear, a cast a crack of light, and anything else the three claw strokes.
	## The colour, timing, calm scaling and shake are the same for every shape.
	var marks := Slash.new()
	marks.color = color.lightened(0.4)
	marks.shape = Slash.shape_of(anim)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(marks)
	move_child(marks, _hud.get_index())

class InfinityMark extends Control:
	## The Infinite mark drawn as a line rather than set as a letter: a figure of eight two
	## loops wide, drawn on from its crossing, in every color of the stones running round it.
	const TINTS: Array = ["ff5a4e", "4f8dff", "3fbf74", "a46bff", "ffc33d", "f4f7fa"]
	const STEPS: int = 120
	## How much of the figure is drawn, from the crossing round both loops.
	var progress: float = 1.0:
		set(value):
			progress = clampf(value, 0.0, 1.0)
			queue_redraw()
	## How far the colors have run round it.
	var phase: float = 0.0:
		set(value):
			phase = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func point(t: float, box: Vector2) -> Vector2:
		## A point on the figure of eight in a box this size: two round loops side by side,
		## crossing in the middle (a lemniscate of Gerono, laid on its side).
		var half: Vector2 = box * Vector2(0.5, 0.5)
		var reach: float = box.x * 0.5 * 0.86
		return half + Vector2(cos(t) * reach, sin(2.0 * t) * 0.5 * box.y * 0.86)

	func _tint(at: float) -> Color:
		var count: int = TINTS.size()
		var x: float = fposmod(at, float(count))
		var low: int = int(floor(x))
		return Color(TINTS[low]).lerp(Color(TINTS[(low + 1) % count]), x - float(low)).lightened(0.12)

	func _draw() -> void:
		var shown: int = int(round(float(STEPS) * progress))
		if shown < 2:
			return
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for i in range(shown + 1):
			var t: float = PI * 0.5 + TAU * float(i) / float(STEPS)
			points.append(point(t, size))
			colors.append(_tint(phase + 6.0 * float(i) / float(STEPS)))
		var width: float = size.y * 0.16
		var ink := Color("0a0d18", 0.95)
		draw_polyline(points, ink, width + maxf(8.0, width * 0.3), true)
		draw_circle(points[0], (width + maxf(8.0, width * 0.3)) * 0.5, ink)
		draw_circle(points[points.size() - 1], (width + maxf(8.0, width * 0.3)) * 0.5, ink)
		draw_polyline_colors(points, colors, width, true)
		draw_circle(points[0], width * 0.5, colors[0])
		draw_circle(points[points.size() - 1], width * 0.5, colors[colors.size() - 1])
		## A line of light along the top of the stroke, the way light runs along a facet.
		var shine := PackedVector2Array()
		for p in points:
			shine.append(p + Vector2(0, -width * 0.22))
		draw_polyline(shine, Color(1, 1, 1, 0.35), maxf(2.0, width * 0.22), true)

class Slash extends Control:
	## The mark a creature's blow leaves across the view, in one of five shapes (`shape_of`):
	## "claw" (three strokes), "bite" (two arcs closing on each other), "sting" (a bright point
	## with short rays), "slam" (a wide smear) or "bolt" (a crack of light). Each rips in over
	## the first quarter of its life and fades out over the rest.
	const SHAPES: Dictionary = {"bite": "bite", "chomp": "bite", "peck": "bite",
		"sting": "sting", "spit": "sting", "drill": "sting", "stab": "sting",
		"slam": "slam", "club": "slam", "erupt": "slam", "pull": "slam", "crush": "slam",
		"cast": "bolt", "bolt": "bolt", "breath": "bolt", "burst": "bolt", "zap": "bolt"}
	var color: Color = Color.WHITE
	var shape: String = "claw"
	var _t: float = 0.0
	var _angle: float = 0.0
	## The sting's rays and the crack's bends, fixed when it is made so they do not jitter.
	var _seed: int = 0
	static func shape_of(anim: String) -> String:
		## Which mark a move's way of moving (content `anim`) leaves; claws for anything else.
		return str(SHAPES.get(anim.to_lower(), "claw"))
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_angle = randf_range(-0.5, 0.5)
		_seed = randi()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
	func _process(delta: float) -> void:
		_t += delta / 0.45
		if _t >= 1.0:
			queue_free()
			return
		queue_redraw()
	func _stroke(a: Vector2, b: Vector2, alpha: float, wide: float = 1.0) -> void:
		draw_line(a, b, Color(color, 0.35 * alpha), 22.0 * wide, true)
		draw_line(a, b, Color(color, 0.9 * alpha), 6.0 * wide, true)
		draw_line(a, b, Color(1, 1, 1, alpha), 2.0 * wide, true)
	func _path(points: PackedVector2Array, alpha: float, wide: float = 1.0) -> void:
		draw_polyline(points, Color(color, 0.35 * alpha), 22.0 * wide, true)
		draw_polyline(points, Color(color, 0.9 * alpha), 6.0 * wide, true)
		draw_polyline(points, Color(1, 1, 1, alpha), 2.0 * wide, true)
	func _draw() -> void:
		var centre := size * 0.5 + Vector2(randf_range(-4, 4), randf_range(-4, 4))
		var grown: float = minf(1.0, _t * 4.0)
		var reach: float = size.y * 0.42 * grown
		var alpha: float = 1.0 - _t
		var direction := Vector2(cos(_angle + 0.9), sin(_angle + 0.9))
		var across := direction.orthogonal()
		match shape:
			"bite":
				## Two jaws: a crescent above and one below, their ends closing on each other as
				## the bite lands, each arched away from the other in the middle like a bite mark.
				var closing: float = size.y * (0.2 - 0.17 * grown)
				var arch: float = size.y * 0.15
				var span: float = size.y * 0.3
				var along_dir := Vector2(cos(_angle * 0.6), sin(_angle * 0.6))
				var out_dir := along_dir.orthogonal()
				for side in [-1.0, 1.0]:
					var points := PackedVector2Array()
					for i in range(15):
						var u: float = float(i) / 14.0 - 0.5
						var along: Vector2 = along_dir * (u * 2.0 * span)
						var bulge: float = (1.0 - 4.0 * u * u) * arch
						points.append(centre + along + out_dir * side * (closing + bulge))
					_path(points, alpha)
					## A few teeth along the inside of each jaw.
					for tooth in [-0.3, 0.0, 0.3]:
						var at: Vector2 = centre + along_dir * (tooth * 2.0 * span) + out_dir * side * (closing + (1.0 - 4.0 * tooth * tooth) * arch)
						_stroke(at, at - out_dir * side * size.y * 0.035 * grown, alpha * 0.9, 0.4)
			"sting":
				## One bright point where it went in, and short rays out of it.
				var rng := RandomNumberGenerator.new()
				rng.seed = _seed
				var core: float = size.y * 0.035 * (0.6 + 0.4 * grown)
				draw_circle(centre, core * 3.0, Color(color, 0.3 * alpha))
				draw_circle(centre, core * 1.6, Color(color, 0.85 * alpha))
				draw_circle(centre, core * 0.8, Color(1, 1, 1, alpha))
				for i in range(9):
					var at: float = TAU * float(i) / 9.0 + rng.randf_range(-0.15, 0.15)
					var ray := Vector2(cos(at), sin(at))
					var inner: float = core * 2.2
					var outer: float = inner + size.y * rng.randf_range(0.05, 0.13) * grown
					_stroke(centre + ray * inner, centre + ray * outer, alpha * 0.9, 0.45)
			"slam":
				## One wide smear across the view, heavy in the middle and thinning at its ends.
				var wide := Vector2(cos(_angle * 0.5), sin(_angle * 0.5))
				var smear: float = size.x * 0.3 * grown
				var a: Vector2 = centre - wide * smear
				var b: Vector2 = centre + wide * smear
				draw_line(a, b, Color(color, 0.22 * alpha), size.y * 0.16, true)
				draw_line(a, b, Color(color, 0.5 * alpha), size.y * 0.08, true)
				draw_line(centre.lerp(a, 0.6), centre.lerp(b, 0.6), Color(color, 0.85 * alpha), size.y * 0.035, true)
				draw_line(centre.lerp(a, 0.4), centre.lerp(b, 0.4), Color(1, 1, 1, alpha * 0.9), 3.0, true)
			"bolt":
				## A crack of light down the view, bending as lightning does, with two side forks.
				var rng := RandomNumberGenerator.new()
				rng.seed = _seed
				var top: Vector2 = centre - Vector2(0, size.y * 0.42)
				var bottom: Vector2 = centre + Vector2(0, size.y * 0.42)
				var points := PackedVector2Array()
				var count: int = 9
				for i in range(count):
					var u: float = float(i) / float(count - 1)
					var bend: float = size.x * 0.045 * rng.randf_range(-1.0, 1.0) * sin(u * PI)
					points.append(top.lerp(bottom, u * grown) + Vector2(bend + size.x * 0.06 * (u - 0.5), 0.0))
				_path(points, alpha, 0.8)
				for fork in range(2):
					var from: Vector2 = points[3 + fork * 2]
					var fork_dir := Vector2(1.0 if fork == 0 else -1.0, 0.7).normalized()
					_stroke(from, from + fork_dir * size.y * 0.1 * grown, alpha * 0.8, 0.5)
			_:
				for i in range(3):
					var offset: Vector2 = across * (float(i) - 1.0) * size.y * 0.09
					var a: Vector2 = centre + offset - direction * reach
					var b: Vector2 = centre + offset + direction * reach
					_stroke(a, b, alpha)

# --- flourishes ----------------------------------------------------------------------------

func _center_of(control: Control) -> Vector2:
	## Where something on the HUD stands; a control on a page that is not up stands at its
	## player's tab.
	var shown: Control = _shown_anchor(control)
	if shown != null:
		control = shown
	return control.global_position + control.size * 0.5 - global_position

# --- the rail spent, and Infinite ---------------------------------------------------------------

func _rail_spent(event: Dictionary) -> void:
	## A rail played all it may in one turn (DeepBattle.RAIL_CAP): what was still queued for it
	## is dropped, and its sockets say so.
	var unit_id: String = str(event.get("unit", ""))
	var anchor: Control = _tab_anchor(unit_id) if not _is_shown(unit_id) else (_page_for(unit_id).tray_box if _page_for(unit_id) != null else null)
	var plays: int = int(event.get("plays", DeepBattle.RAIL_CAP))
	## What is left of the rail greys (`_sync_rail` reads `spent`), and its counter stops.
	var page: Page = _page_for(unit_id)
	if page != null:
		page.spent = true
		if page.plays_label != null and is_instance_valid(page.plays_label):
			page.plays_label.visible = false
		if page.riders_pop != null and is_instance_valid(page.riders_pop):
			page.riders_pop.mark_fired(page.outcomes, -1, true)
	## Said on the screen's own clock: the rail was racing (DeepBattle.rush) when it was spent.
	_announce("The rail is spent", DeepUi.ACCENT_HI, "%d played this turn · %s didn't fire" % [plays, DeepUi.number(int(event.get("dropped", 0)))], 1.4, true)
	if anchor != null:
		_burst(self, _center_of(anchor), DeepUi.ACCENT_HI, 40, 220.0, 0.6)
	DeepAudio.play("tally_fuse", {"volume": 0.7, "pitch": 0.7, "gap": 0.0})
	if _screen_fx != null:
		_screen_fx.blink(DeepUi.ACCENT_HI, 0.18)

## Reaching the ceiling (DeepRules.CEILING) is a moment of its own, the first time in a fight:
## the room is held almost still, an Infinite as tall as the room lands over it in every color
## of the stones, light runs round the figure of eight and the air fills with sparks. After
## that an Infinite number is only big.
const INFINITY_KINDS: Array = ["gem_fire", "birthstone", "rail_end"]
## Fields that only echo a creature's own health: deep in the Rift one is born at the ceiling,
## and that is not the player's doing. And a Retain told to keep everything (a Rampart's Keep),
## which is written as the ceiling and is no count at all.
const INFINITY_IGNORED: Array = ["hp_after", "max_hp_after", "hp", "max_hp", "retain_after"]
const INFINITY_TINTS: Array = ["ff5a4e", "4f8dff", "3fbf74", "a46bff", "ffc33d", "f4f7fa"]
## How wide an Infinite blow's mark is drawn where it lands.
const INFINITY_FLOAT: int = 150
var _infinity_seen: bool = false

static func reaches_infinity(value: Variant, depth: int = 0) -> bool:
	## Whether any count in an event reached the ceiling.
	if depth > 8:
		return false
	if value is int:
		return DeepRules.infinite(value)
	if value is Dictionary:
		for key in value:
			if not str(key) in INFINITY_IGNORED and reaches_infinity(value[key], depth + 1):
				return true
	elif value is Array:
		for item in value:
			if reaches_infinity(item, depth + 1):
				return true
	return false

func _watch_infinity(event: Dictionary, delay: float = 0.0) -> void:
	## The first count of the fight from a player's rail to reach the ceiling is celebrated.
	if _infinity_seen or not str(event.get("kind", "")) in INFINITY_KINDS or not reaches_infinity(event):
		return
	_infinity_seen = true
	if delay <= 0.0:
		_infinity_moment(event)
	else:
		_later_do(delay, _infinity_moment.bind(event))

func _infinity_point(event: Dictionary) -> Vector3:
	## Where in the room it happened: the creature its blows landed on, or the middle of it.
	for effect in event.get("effects", []):
		if effect is Dictionary:
			var creature: CrystalCreature = _creature(str(effect.get("target", "")))
			if creature != null and is_instance_valid(creature):
				return creature.centre()
	return Vector3(0, 1.2, 0)

static func infinity_tint(t: float) -> Color:
	## The stones' colors, one into the next, round and round as `t` climbs.
	var count: int = INFINITY_TINTS.size()
	var at: float = fposmod(t, float(count))
	var low: int = int(floor(at))
	return Color(INFINITY_TINTS[low]).lerp(Color(INFINITY_TINTS[(low + 1) % count]), at - float(low)).lightened(0.15)

func _infinity_moment(event: Dictionary) -> void:
	if _headless or not is_inside_tree():
		return
	var at: Vector3 = _infinity_point(event)
	var gold := Color("ffd76a")
	## The room: held almost still while it lands, then every light in it at once.
	ScreenFx.hold(0.75, 0.2)
	if _screen_fx != null:
		_screen_fx.kick(1.6)
		_screen_fx.blink(gold, 0.55)
	if _camera != null:
		_camera.add_trauma(0.95)
		_camera.punch(-7.0, 0.7)
		_camera.focus(at, 0.25, 1.2)
	if _fx != null:
		_fx.flash(at, gold, 16.0, 14.0, 0.9, 3.0)
		_fx.sparks(at, gold, 260, 13.0, 1.4, 0.1)
		_fx.shards(at, Color.WHITE, 48, 9.0, 0.18, 1.6)
		_fx.stars(at + Vector3(0, 0.4, 0), gold, 2.2, 1.6)
		for ring in range(INFINITY_TINTS.size()):
			_fx.ring_wave(Vector3(at.x, 0.0, at.z), Color(INFINITY_TINTS[ring]), 3.0 + float(ring) * 1.6, 0.6 + 0.12 * float(ring), 0.45)
	DeepAudio.play("infinity", {"volume": 1.0, "gap": 0.0})
	DeepAudio.boom()
	## The mark itself, over everything, on the screen's own clock so the held room does not slow it.
	var layer := Control.new()
	layer.name = "Infinite"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 90
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	DeepUi.bleed(dim)
	var middle: Vector2 = size * Vector2(0.5, 0.42)
	var tall: int = int(clampf(size.y * 0.46, 180.0, 460.0))
	var halo := TextureRect.new()
	halo.texture = DeepUi.glow_texture()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_add := CanvasItemMaterial.new()
	glow_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = glow_add
	halo.size = Vector2(tall * 3.2, tall * 2.0)
	halo.position = middle - halo.size * 0.5
	halo.pivot_offset = halo.size * 0.5
	halo.modulate = Color(gold, 0.0)
	layer.add_child(halo)
	var mark := InfinityMark.new()
	var mark_size := Vector2(tall * 2.1, tall * 1.05)
	mark.size = mark_size
	mark.position = middle - mark_size * 0.5
	mark.pivot_offset = mark_size * 0.5
	mark.scale = Vector2.ONE * 0.3
	mark.progress = 0.0
	layer.add_child(mark)
	var word := Label.new()
	word.text = "INFINITE"
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word_size: int = maxi(34, tall / 6)
	word.add_theme_font_override("font", DeepUi.display_font())
	word.add_theme_font_size_override("font_size", word_size)
	word.add_theme_color_override("font_color", Color.WHITE)
	word.add_theme_color_override("font_outline_color", Color(DeepUi.INK, 0.95))
	word.add_theme_constant_override("outline_size", maxi(6, word_size / 6))
	layer.add_child(word)
	var word_box: Vector2 = word.get_minimum_size()
	word.position = Vector2(middle.x - word_box.x * 0.5, middle.y + mark_size.y * 0.36)
	word.pivot_offset = word_box * 0.5
	word.modulate.a = 0.0
	word.scale = Vector2.ONE * 1.6
	var under := Label.new()
	under.text = "past counting"
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_theme_font_override("font", DeepUi.caps_font())
	under.add_theme_font_size_override("font_size", 18)
	under.add_theme_color_override("font_color", Color(gold, 0.9))
	under.add_theme_color_override("font_outline_color", Color(DeepUi.INK, 0.9))
	under.add_theme_constant_override("outline_size", 5)
	layer.add_child(under)
	under.position = Vector2(middle.x - under.get_minimum_size().x * 0.5, word.position.y + word_box.y + 2.0)
	under.modulate.a = 0.0
	var show := layer.create_tween()
	show.set_ignore_time_scale(true)
	show.set_parallel(true)
	show.tween_property(dim, "color:a", 0.5, 0.2)
	show.tween_property(halo, "modulate:a", 0.85, 0.3)
	show.tween_property(halo, "scale", Vector2.ONE * 1.25, 1.6).from(Vector2.ONE * 0.4).set_trans(Tween.TRANS_SINE)
	show.tween_property(mark, "progress", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	show.tween_property(mark, "scale", Vector2.ONE * 1.12, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show.tween_property(mark, "scale", Vector2.ONE, 0.3).set_delay(0.42)
	show.tween_property(mark, "rotation", 0.06, 0.5).set_delay(0.5).set_trans(Tween.TRANS_SINE)
	show.tween_property(mark, "rotation", -0.04, 0.6).set_delay(1.0).set_trans(Tween.TRANS_SINE)
	show.tween_method(func(t: float) -> void:
		mark.phase = t
		halo.modulate = Color(infinity_tint(t + 0.5), halo.modulate.a), 0.0, 4.0, 2.2)
	show.tween_property(word, "modulate:a", 1.0, 0.25).set_delay(0.32)
	show.tween_property(word, "scale", Vector2.ONE, 0.32).set_delay(0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show.tween_property(under, "modulate:a", 1.0, 0.3).set_delay(0.6)
	show.chain().tween_interval(0.25)
	show.chain().set_parallel(true)
	show.tween_property(layer, "modulate:a", 0.0, 0.55)
	show.tween_property(mark, "scale", Vector2.ONE * 1.9, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	show.chain().tween_callback(layer.queue_free)
	## Sparks: one blast from the middle in every color, then light running round the figure of
	## eight, then the air full of falling color.
	for tint in INFINITY_TINTS:
		_burst(layer, middle, Color(tint), 80, 950.0, 1.5, 9.0, 95)
	var trace := layer.create_tween()
	trace.set_ignore_time_scale(true)
	for k in range(36):
		var point: Vector2 = mark.position + InfinityMark.point(PI * 0.5 + TAU * float(k) / 36.0, mark_size)
		var tint: Color = infinity_tint(float(k) / 6.0)
		trace.tween_interval(0.024)
		trace.tween_callback(func() -> void: _burst(layer, point, tint, 26, 280.0, 0.9, 7.0, 96))
	_infinity_confetti(layer)

func _infinity_float(point: Vector3) -> void:
	## An Infinite blow's number: the mark itself, drawn, popping up off what it hit.
	if _headless or _camera == null or _camera.is_position_behind(point):
		return
	var mark := InfinityMark.new()
	mark.size = Vector2(INFINITY_FLOAT, INFINITY_FLOAT * 0.5)
	var at: Vector2 = _unstack(_to_screen(point), 60)
	mark.position = at - mark.size * 0.5
	mark.pivot_offset = mark.size * 0.5
	mark.z_index = 50
	mark.scale = Vector2.ONE * 0.4
	add_child(mark)
	var rise := mark.create_tween()
	rise.set_parallel(true)
	rise.tween_property(mark, "scale", Vector2.ONE * 1.18, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(mark, "scale", Vector2.ONE, 0.2).set_delay(0.14)
	rise.tween_property(mark, "position:y", mark.position.y - 80.0, 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.tween_property(mark, "phase", 6.0, 1.3)
	rise.tween_property(mark, "modulate:a", 0.0, 0.5).set_delay(0.8)
	rise.chain().tween_callback(mark.queue_free)
	_burst(self, at, Color("ffd76a"), 40, 260.0, 0.6, 6.0)

func _infinity_confetti(layer: Control) -> void:
	## The air full of color: a fall of sparks across the whole width of the room.
	var fall := CPUParticles2D.new()
	fall.one_shot = true
	fall.explosiveness = 0.25
	fall.amount = 260
	fall.lifetime = 2.4
	fall.texture = DeepUi.dot_texture()
	fall.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fall.emission_rect_extents = Vector2(size.x * 0.5, 8.0)
	fall.position = Vector2(size.x * 0.5, -12.0)
	fall.direction = Vector2.DOWN
	fall.spread = 25.0
	fall.initial_velocity_min = 120.0
	fall.initial_velocity_max = 340.0
	fall.gravity = Vector2(0, 380)
	fall.angular_velocity_min = -240.0
	fall.angular_velocity_max = 240.0
	fall.scale_amount_min = 0.25
	fall.scale_amount_max = 0.6
	var offsets := PackedFloat32Array()
	var tints := PackedColorArray()
	for i in range(INFINITY_TINTS.size()):
		offsets.append(float(i) / float(INFINITY_TINTS.size() - 1))
		tints.append(Color(INFINITY_TINTS[i]))
	var colors := Gradient.new()
	colors.offsets = offsets
	colors.colors = tints
	fall.color_initial_ramp = colors
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fall.material = add
	fall.z_index = 94
	layer.add_child(fall)
	fall.emitting = true

## A sped-up turn throws its flourishes (2D sparks, floating words) many times a second: past
## FLOURISH_MOST in a FLOURISH_MS window of the wall's time the rest are left out while the clock
## runs fast, so a rail of thousands of plays does not build hundreds of sprays a frame
## (November 17, 2026). At the fight's own pace every one is drawn.
const FLOURISH_MOST: int = 8
const FLOURISH_MS: int = 120
var _flourish_window: int = 0
var _flourish_count: int = 0

func _flourish_ok() -> bool:
	if Engine.time_scale <= 2.0:
		return true
	var now: int = Time.get_ticks_msec()
	if now - _flourish_window > FLOURISH_MS:
		_flourish_window = now
		_flourish_count = 0
	_flourish_count += 1
	return _flourish_count <= FLOURISH_MOST

func _burst(parent: Control, at: Vector2, color: Color, amount: int = 16, speed: float = 160.0, seconds: float = 0.6, size: float = 5.0, z: int = 60) -> void:
	if not _covered and _flourish_ok():
		DeepUi.burst(parent, at, color, amount, speed, seconds, size, z)

func _float_at(anchor: Control, text: String, color: Color, size: int = 18) -> void:
	if anchor == null or not is_instance_valid(anchor) or _headless or _covered:
		return
	if not _flourish_ok():
		return
	anchor = _shown_anchor(anchor)
	var at: Vector2 = anchor.global_position + Vector2(anchor.size.x * 0.5, 0) - global_position
	## What is said about a player's health stands over the health's own numbers, not over the
	## middle of the slab between the face and them (UI audit, December 9, 2026, P-i: "Full"
	## rose far left of the 480 it was about).
	if anchor is VitalsRing and (anchor as VitalsRing).plate != null and (anchor as VitalsRing).plate.is_visible_in_tree():
		at.x = (anchor as VitalsRing).plate.get_global_rect().get_center().x - global_position.x
	## Words said over the rail side of the dock (a socket, the Birthstone, the Resonance line,
	## the ring of health and the block badge on it), or over a party's tab, start in a lane
	## just over the dock and whatever stands on it there, and rise from that. Rising from
	## inside the dock they ran over the sockets' names and were cut off at its edge, and in a
	## party they landed on the tabs and the buffs over them.
	if _in_float_lane(anchor):
		var font: Font = DeepUi.title_font(size)
		var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 6.0
		at.y = minf(at.y, _float_lane(global_position.x + at.x, half) - global_position.y - font.get_height(size))
	DeepUi.float_text(self, _unstack(at, size), text, color, size)

func _quiet_float(anchor: Control, text: String, tone: Color, size: int) -> void:
	## A quiet word over a gem or a bar ("fizzle", "Full", "Nothing fires"). On the phone it is set
	## in points, as the phone sets its text, and in grey rather than the dim it wears on the desk:
	## at the desk's pixel size it drew at the floor, lowercase and dim, and read as 7 points
	## (playtest, November 20, 2026).
	if DeepUi.phone:
		_float_at(anchor, text, DeepUi.MUTED if tone == DeepUi.DIM else tone, DeepUi.readable(size))
	else:
		_float_at(anchor, text, tone, size)

func _in_float_lane(anchor: Control) -> bool:
	## Whether a control is on the dock left of its dice, or on the party's tabs over it. The
	## dice and the buttons under them keep their words where they are, next to what the
	## player is handling.
	var at: Node = anchor
	while at != null:
		if at == _dock or at == _tab_bar:
			return true
		if at.has_meta("tray_side"):
			return false
		at = at.get_parent()
	return false

func _float_lane(x: float, half: float) -> float:
	## The floor of the float lane over the dock at `x` (global y), for words `half` as wide
	## either side: the dock's top edge, or above any tab or chip standing on it there.
	var floor_y: float = _dock.get_global_rect().position.y
	for tab in [_my_tab] + _tabs.values():
		if not tab is SeatTab or not is_instance_valid(tab):
			continue
		for part in [(tab as SeatTab).face] + (tab as SeatTab).chips.get_children():
			if not part is Control or not (part as Control).is_visible_in_tree():
				continue
			var rect: Rect2 = (part as Control).get_global_rect()
			if rect.position.x < x + half and rect.end.x > x - half:
				floor_y = minf(floor_y, rect.position.y)
	## And above a count standing over the dock there: a "+4 harmony" said beside a gem's count
	## rose into its boxes on the phone, where the Resonance line sits under the middle sockets
	## (X11, round 3, November 16, 2026).
	for child in get_children():
		if child is Tally and (child as Control).visible and not (child as Control).is_queued_for_deletion():
			var counted: Rect2 = (child as Control).get_global_rect()
			if counted.size.x > 0.0 and counted.position.x < x + half and counted.end.x > x - half and counted.end.y > floor_y - 160.0:
				floor_y = minf(floor_y, counted.position.y)
	## And above the riders popout laid over the dock there (November 16, 2026).
	var pop: Control = _riders_pop_open()
	if pop != null:
		var laid: Rect2 = pop.get_global_rect()
		if laid.position.x < x + half and laid.end.x > x - half:
			floor_y = minf(floor_y, laid.position.y)
	return floor_y - 4.0

func _float_world(point: Vector3, text: String, color: Color, size: int = 20) -> Label:
	if _headless or _covered or _camera == null or _camera.is_position_behind(point):
		return null
	var lane: Vector2 = _over_tags(_to_screen(point), text, size)
	return DeepUi.float_text(self, _unstack(lane, size), text, color, size, _float_rise, 1.1)

func _tag_rects() -> Array:
	## Every creature tag standing in the room, all of it (`Plate.reach_rect`), in this screen's
	## own space.
	return _tag_rects_global().map(func(rect: Rect2) -> Rect2: return Rect2(rect.position - global_position, rect.size))

func _tag_rects_global() -> Array:
	var out: Array = []
	for id in _plates:
		var node: Variant = _plates[id]
		if node == null or not is_instance_valid(node) or not (node as Plate).visible or (node as Plate).fading:
			continue
		out.append((node as Plate).reach_rect())
	return out

## How far the float just placed by `_over_tags` may rise: the usual rise, or a short one for
## a word put under a tag that has no room over it.
var _float_rise: float = 70.0

func _over_tags(at: Vector2, text: String, size: int) -> Vector2:
	## A word or a number said in the room starts in the lane over the creatures' tags when it
	## would land on one, or cross one in the first part of its rise: over the tag it would cover,
	## where `_unstack` piles the next ones up over it rather than on it (P7, the owner's call,
	## November 21, 2026). With no room over the tag, it starts under the tag and barely rises.
	_float_rise = 70.0
	var font: Font = DeepUi.title_font(size)
	var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 4.0
	var tall: float = font.get_height(size)
	## Nothing said in the room rises into the fight's title row (and the run's strip over it):
	## a Warden's move called over its tag ("Bury") rose onto "Warden · 1 creature", and the
	## Drill's "Bore" under the strip, cut off (UI audit, December 9, 2026, P-v and P-ae).
	var ceiling: float = maxf(8.0, _title_bottom() + 4.0)
	var spot: Vector2 = at
	for _try in range(4):
		var path := Rect2(spot.x - half, spot.y - 30.0, half * 2.0, tall + 30.0)
		var covered: Rect2 = Rect2()
		for rect in _tag_rects():
			if (rect as Rect2).intersects(path):
				covered = rect if covered.size.x <= 0.0 else covered.merge(rect)
		if covered.size.x <= 0.0:
			_float_rise = clampf(spot.y - ceiling, 10.0, 70.0)
			return spot
		spot.y = covered.position.y - tall - 6.0
		if spot.y < ceiling + 10.0:
			_float_rise = 10.0
			return Vector2(at.x, covered.end.y + 4.0)
	_float_rise = clampf(spot.y - ceiling, 10.0, 70.0)
	return spot

## How light a number on a creature is at the least (its fill's luminance): a dark gem's color on
## a pink or violet body ("13" in the Hex's purple on the Glazier) all but vanished behind its own
## dark outline (playtest, November 20, 2026).
const DAMAGE_LIGHT: float = 0.7

static func _damage_tone(tone: Color) -> Color:
	## The color lit toward white until it reads over any body, its hue kept.
	var lit: Color = Color(tone, 1.0)
	for _step in range(6):
		if lit.get_luminance() >= DAMAGE_LIGHT:
			break
		lit = lit.lightened(0.25)
	return Color(lit, tone.a)

func _damage_float(point: Vector3, text: String, tone: Color, size: int) -> Label:
	## A number on a creature: a light fill in its color, and an outline thicker than a word's so
	## it holds against the brightest body too.
	var number: Label = _float_world(point, text, _damage_tone(tone), size)
	if number != null:
		number.add_theme_constant_override("outline_size", maxi(6, int(round(float(number.get_theme_font_size(&"font_size")) * 0.3))))
		number.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 1.0))
	return number

## Words and numbers said in the last moment, and where: a run of them at one spot (five
## blows of a Barrage, a hit and what block took off it) stack up instead of landing on top of
## one another and reading as one smudge.
var _recent_floats: Array = []
const FLOAT_STACK_MS: int = 420

func _unstack(at: Vector2, size: int) -> Vector2:
	var now: int = Time.get_ticks_msec()
	_recent_floats = _recent_floats.filter(func(entry: Array) -> bool: return now - int(entry[1]) < FLOAT_STACK_MS)
	var spot: Vector2 = at
	var step: float = float(size) * 0.95
	for _try in range(4):
		var crowded: bool = false
		for entry in _recent_floats:
			var other: Vector2 = entry[0]
			if absf(other.x - spot.x) < 60.0 and absf(other.y - spot.y) < step * 0.8:
				crowded = true
				break
		if not crowded:
			break
		spot.y -= step
	_recent_floats.append([spot, now])
	return spot

## Where a title across the room stands when nothing is in its way.
const BANNER_TOP: float = 96.0

func _victory_words() -> Array:
	## The title a won fight ends on: a Warden or the final boss by name, and what its death
	## opens; any other fight just takes the chamber. A bout in the Sparring Pit opens nothing.
	if bool(state.get("spar", false)):
		return ["You won the bout", DeepSparring.TITLE]
	var fallen: Array = state.get("enemies", []).filter(func(e: Dictionary) -> bool:
		return bool(e.get("warden", false)) and int(e.get("hp", 0)) <= 0 and not bool(e.get("fled", false)))
	if fallen.is_empty():
		return ["Victory", "The chamber is yours"]
	var boss: bool = bool(context.get("boss", false))
	var title: String = "%s is dead" % str(fallen[0].get("name", "")) if fallen.size() == 1 else ("The bosses are dead" if boss else "The Wardens are dead")
	var mine_name: String = str(DeepContent.mine(str(context.get("mine", ""))).get("name", ""))
	if boss and not mine_name.is_empty():
		return [title, "%s is yours" % mine_name]
	return [title, "The way on down is open"]

func _banner_top() -> float:
	## Near the top of the room, unless a creature's plate stands there (a Warden's stands
	## right where it would, and the title went across its name and its health): then under
	## the plates, in the room above the dock.
	if _headless:
		return BANNER_TOP
	var want: Vector2 = _banner_box.get_combined_minimum_size()
	var top: float = BANNER_TOP
	for _try in range(4):
		var band := Rect2((size.x - want.x) * 0.5, top, want.x, want.y).grow(6.0)
		var under: float = top
		## All of each tag: its dice, its chips and the pill over a die as well as its panel (a
		## lone tag's chips hid the banner's line and its die its title: P7, November 21, 2026).
		for rect in _tag_rects():
			if (rect as Rect2).intersects(band):
				under = maxf(under, (rect as Rect2).end.y + 10.0)
		if is_equal_approx(under, top):
			break
		top = under
	var lowest: float = _dock_top() - global_position.y - want.y - 10.0
	return clampf(top, BANNER_TOP, maxf(BANNER_TOP, lowest))

func _announce(text: String, color: Color, sub: String = "", hold: float = 1.1, real_time: bool = false) -> void:
	## A title across the room: it lands large and settles, holds, and fades. `real_time` plays
	## it on the screen's own clock, for a title said while the fight's is racing.
	_banner_mark.visible = false
	_banner_phase.visible = false
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_sub.text = sub
	_banner_sub.visible = not sub.is_empty()
	_banner_box.position.y = _banner_top()
	_banner_box.modulate.a = 0.0
	_banner_box.pivot_offset = _banner_box.size * 0.5
	_banner_box.scale = Vector2.ONE * 1.35
	## The last title's fade would otherwise carry on and take this one down with it.
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	var tween := create_tween()
	_banner_tween = tween
	tween.set_ignore_time_scale(real_time)
	tween.set_parallel(true)
	tween.tween_property(_banner_box, "modulate:a", 1.0, 0.18)
	tween.tween_property(_banner_box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(_banner_box, "modulate:a", 0.0, 0.5).set_delay(hold)
