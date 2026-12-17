extends RefCounted
## Delvers in the Poster look (November 27, 2026; build/poster_impl, boards QF-Delvers): two views
## of one delver, each a page of its own in the workshop's two areas (lanes/shell/SHELL.md).
##
## The dossier: the delver large on a field of their color (the Birthstone they wear), framed,
## with who they are, their passive, their health, sockets and dice, and the one green action;
## beside it on ink, the six delvers in a line-up and the Birthstone being read: its tiers, and
## the three stones to read, unlock and wear; or, under the second of the two tabs there, their
## Memory, the lines they have said down the mines (docs/LORE.md section 8). The loadout: their sockets as the fight's own cards
## on their field, and the vault's stones to set from on ink. Opening a delver's sockets makes
## them the one going down: whoever's loadout was changed last is who the Descend button names.

const Roster = preload("res://view/home/roster.gd")
const StoneBrowser = preload("res://view/home/stone_browser.gd")
const StoneCard = preload("res://view/gems/stone_card.gd")
const HomeParts = preload("res://view/home/home_parts.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Plates = preload("res://view/ui/plates.gd")
const Tips = preload("res://view/ui/tips.gd")
const DescendPage = preload("res://view/home/descend_page.gd")
const MineMap = preload("res://view/home/mine_map.gd")
const DockLook = preload("res://view/battle/dock_look.gd")
const HoldPress = preload("res://view/ui/hold_press.gd")
const PresetsRow = preload("res://view/home/presets_row.gd")
const LoreParts = preload("res://view/home/lore_parts.gd")
const Swipe = preload("res://view/ui/swipe.gd")
const Stills = preload("res://view/ui/stills.gd")
const Inspector = preload("res://view/inspect/inspector.gd")

## The order the socket picker last laid its stones out in, and what for: {key (the delver and
## the browser's sort), socket, order (skills)}. Setting a stone does not move the rest under
## the pointer; only picking another socket (or another sort) lays them out again (K1).
static var _pick_order: Dictionary = {}

## How many vault stones the socket picker shows a page at most (the room decides: `_per_page`).
const PICK_PAGE: int = 42
## When a click set a stone in the picked socket: the grid is drawn again at once, so the
## second press of a double-click lands on whatever tile now stands under the pointer, and
## must not set that one as well.
static var _set_at_msec: int = -100000

## The dossier's panel, in the panel's own coordinates (the board's boxes, SHELL.md's rhythm).
const FRAME_AT := Vector2(26, 332)
const FRAME := Vector2(236, 300)
const FRAME_LOCKED := Vector2(300, 424)
const INFO := Rect2(284, 332, 386, 300)
const STATS := Rect2(26, 650, 644, 106)
const WARDEN_TAG_AT := Vector2(40, 612)
const LOCK_BOX := Rect2(358, 332, 312, 424)
## The dossier's work area, in the work area's coordinates.
const COUNT := Rect2(0, 22, 380, 48)
const LINEUP := Rect2(0, 92, 748, 212)
const BIRTH := Rect2(0, 330, 748, 530)
## Inside the Birthstone's part: its head, where its tiers end, and the row of its three stones.
const BIRTH_HEAD: float = 66.0
const TIERS_END: float = 434.0
const STONES_AT: float = 446.0
const STONES_TALL: float = 84.0
## The two tabs at the head's right end (Birthstone, Memory), and, with Memory open, where its
## rows start (where a Birthstone's tiers do) and how tall each stands.
const TABS_AT: float = 23.0
const TABS_TALL: float = 44.0
const MEMORY_AT: float = 116.0
const MEMORY_ROW: float = 76.0
## Wear, Unlock and the question's two answers, on the line of the stone's words: how tall each
## key stands, and how far that line starts above where the words alone would.
const ACT_TALL: float = 40.0
const ACT_RISE: float = 9.0
## About how wide Unlock and its price stand, for the room the words have beside it.
const UNLOCK_WIDE: float = 190.0
## The loadout's panel: its socket cards in one row as the fight's rail lays them (the owner's
## request, December 2, 2026), the Birthstone last, and the plate under them. A card is as wide
## as the row lets it be, up to CARD_WIDEST; every card is CARD_TALL.
## The loadout's panel is wider than the dossier's (the owner, December 2, 2026: the cards were
## cramped, Florin's most): the vault's grid beside it gives up a column for it.
const LOADOUT_PANEL: float = 866.0
const LOADOUT_MORE: float = LOADOUT_PANEL - 692.0
const CARDS := Rect2(26, 324, 644 + LOADOUT_MORE, 316)
const CARD_WIDEST: float = 112.0
const CARD_TALL: float = 196.0
const CARD_GAP: float = 3.0
## The Birthstone stands a little apart from the sockets, as on the rail.
const BIRTH_GAP: float = 10.0
const LOAD_INFO := Rect2(26, 656, 644 + LOADOUT_MORE, 104)
## The presets' band (X3, December 15, 2026): three slots and Save under the cards, which stand at
## the top of their room to make it.
const PRESETS_BAND := Rect2(26, 540, 644 + LOADOUT_MORE, 100)
const CARDS_TOP: float = 4.0

static func build(home: Control, content: VBoxContainer) -> void:
	if DeepUi.phone:
		load("res://view/phone/delvers_phone.gd").build(home, content)
		return
	var current: String = str(home.profile.get("current_character", DeepContent.starter_character()))
	if home._roster_pick.is_empty() or DeepContent.character(home._roster_pick).is_empty():
		home._roster_pick = current
	var unlocked: Array = DeepProfile.unlocked_characters(home.profile)
	if not unlocked.has(home._roster_pick):
		home._roster_view = "dossier"
	if home._roster_view == "sockets":
		_loadout(home, home._roster_pick)
		return
	_dossier(home, current, unlocked)

# --- the dossier ------------------------------------------------------------------------------------

static func _dossier(home: Control, current: String, unlocked: Array) -> void:
	var key: String = home._roster_pick
	var joined: bool = unlocked.has(key)
	var character: Dictionary = DeepContent.character(key)
	var worn: Dictionary = Roster.worn_stone(home.profile, key) if joined else DeepStone.birthstone(key)
	var tone: Color = Roster.field_tone(worn)
	## (The cave laid as wide as the sockets' panel, so it holds still as the panel slides to it.)
	var at: Dictionary = home.areas(tone, {"field_width": LOADOUT_PANEL})
	var panel: Control = at.panel
	var work: Control = at.work
	home.panel_name(panel, str(character.get("name", key)))
	home.panel_strip(panel, str(character.get("title", "")))
	if joined:
		_panel_open(home, panel, key, key == current, worn, tone)
	else:
		_panel_asleep(home, panel, key, worn, tone)
	_lineup(home, work, current, unlocked)
	var holder := Control.new()
	holder.name = "BirthstoneArea"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = BIRTH.position
	holder.size = BIRTH.size
	work.add_child(holder)
	home.region(holder, "birthstone", func(box: Control) -> void: _birth(home, box, key, joined))
	home.enter(holder, 0.2)

static func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.custom_minimum_size = rect.size
	node.size = rect.size

static func _tall(text: String, size: int, width: float, font: Font = null) -> float:
	## How tall `text` stands wrapped to `width` at `size` (as drawn in this window).
	var px: int = DeepUi.readable(size)
	var face: Font = font if font != null else DeepUi.text_face(px)
	return face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y

static func _wide(text: String, size: int, font: Font) -> float:
	var px: int = DeepUi.readable(size)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

static func _semibold(label: Label) -> Label:
	label.add_theme_font_override("font", DeepUi.semibold_font())
	return label

static func _display(label: Label, shade: Color = Color(0, 0, 0, 0)) -> Label:
	## A label in the display face, leaning, over a hard shadow when one is given.
	label.add_theme_font_override("font", DeepUi.display_font())
	if shade.a > 0.0:
		DeepUi.name_look(label, label.get_theme_font_size("font_size"), shade)
	elif not DeepUi.headless():
		label.material = DeepUi.lean_material()
	return label

static func _panel_open(home: Control, panel: Control, key: String, chosen: bool, worn: Dictionary, tone: Color) -> void:
	## A delver who has joined: framed, who they are and their passive beside the frame, their
	## numbers under both, and the green action at the foot.
	var character: Dictionary = DeepContent.character(key)
	var shades: Dictionary = DeepUi.family(tone)
	var frame := Roster.Frame.new(key, worn, false, tone, FRAME + Vector2(12, 12))
	frame.name = "DelverFrame"
	frame.position = FRAME_AT
	frame.tooltip_text = "%s, wearing %s" % [DeepContent.character_title(key), str(worn.get("name", "their Birthstone"))]
	panel.add_child(frame)
	home.enter(frame, 0.18)
	## Wardens beaten, on a paper tag over the frame's foot (the board's crown tag).
	var wardens: int = Roster.wardens_beaten(home.profile)
	if wardens > 0:
		var tag := PanelContainer.new()
		tag.name = "WardensTag"
		var face := DeepUi.poster_box(DeepUi.PAPER, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
		face.content_margin_left = 12
		face.content_margin_right = 14
		tag.add_theme_stylebox_override("panel", face)
		tag.mouse_filter = Control.MOUSE_FILTER_PASS
		tag.tooltip_text = "Wardens and final bosses beaten, in every mine"
		panel.add_child(tag)
		var row := DeepUi.hbox(tag, 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		DeepUi.icon(row, "crown", 18, DeepUi.INK).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said := DeepUi.label(row, DeepUi.plural(wardens, "Warden").to_upper() + " BEATEN", 14, DeepUi.INK)
		said.add_theme_font_override("font", DeepUi.bold_font())
		said.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = WARDEN_TAG_AT
		tag.custom_minimum_size.y = 34
		home.enter(tag, 0.26)
	_info_card(home, panel, key, tone)
	_stats_card(home, panel, key, tone, true)
	## The one green action: their sockets for the one going down, going down for anyone else.
	var row: HBoxContainer = home.panel_actions(panel)
	if chosen:
		var change := DeepUi.go_button(row, "gem", "Change their sockets", func() -> void: home.edit_loadout(key))
		change.name = "ChangeSockets"
		change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		change.tooltip_text = "Set the stones %s takes down, from the vault" % str(character.get("name", key))
	else:
		var picked: String = key
		var go := DeepUi.go_button(row, "descend", "Go down as %s" % str(character.get("name", key)), func() -> void: home.choose_character(picked))
		go.name = "GoDownAs"
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.tooltip_text = "%s goes down next. Descend sets out with them." % str(character.get("name", key))
		var change := DeepUi.quiet_button(row, "gem", "Change sockets", func() -> void: home.edit_loadout(key), true)
		change.name = "ChangeSockets"
		change.size_flags_vertical = Control.SIZE_FILL
		change.tooltip_text = "Set the stones they take down. Changing their sockets also makes them the one going down."
	home.enter(row, 0.3)

static func _info_card(home: Control, panel: Control, key: String, tone: Color) -> void:
	## Who they are, in a line or three, and their passive on a slate block under it (`.qfd-info`).
	var character: Dictionary = DeepContent.character(key)
	var passive: Dictionary = character.get("passive", {})
	var shades: Dictionary = DeepUi.family(tone)
	var card := DeepUi.plate(panel, tone, 0.0)
	card.name = "DelverInfo"
	var style: StyleBox = card.get_theme_stylebox("panel")
	style.content_margin_left = 30
	style.content_margin_right = 26
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	_place(card, INFO)
	## The words at the board's size, stepped down until the card holds them.
	var room: float = INFO.size.x - 56.0
	var sizes: Array = [[20, 32, 16], [18, 28, 15], [17, 26, 14], [15, 24, 13]]
	var pick: Array = sizes.back()
	for option in sizes:
		var tall: float = _tall(str(character.get("text", "")), int(option[0]), room, DeepUi.semibold_font())
		tall += 16.0 + 14.0 + float(DeepUi.readable(13)) + 9.0 + DeepUi.display_font().get_height(DeepUi.readable(int(option[1]))) + 9.0
		tall += _tall(str(passive.get("text", "")), int(option[2]), room - 38.0, DeepUi.semibold_font()) + 32.0
		if tall <= INFO.size.y - 44.0:
			pick = option
			break
	var box := DeepUi.vbox(card, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blurb := _semibold(DeepUi.wrap(box, str(character.get("text", "")), int(pick[0]), DeepUi.PAPER))
	blurb.name = "DelverBlurb"
	DeepUi.spacer(box, false)
	var block := PanelContainer.new()
	var slab := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 6.0, 0.0)
	slab.content_margin_left = 20
	slab.content_margin_right = 18
	slab.content_margin_top = 14
	slab.content_margin_bottom = 14
	block.add_theme_stylebox_override("panel", slab)
	block.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(block)
	var inner := DeepUi.vbox(block, 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(inner, "Passive")
	var named := _display(DeepUi.label(inner, str(passive.get("name", "Passive")), int(pick[1]), shades.hl))
	named.name = "PassiveName"
	_semibold(DeepUi.wrap(inner, str(passive.get("text", "")), int(pick[2]), DeepUi.PAPER))
	home.enter(card, 0.22)

static func _stats_card(home: Control, panel: Control, key: String, tone: Color, joined: bool) -> PanelContainer:
	## Their health, their sockets (a press opens the loadout at that socket) and their own dice,
	## in a row on an ink card (`.qfd-stats`).
	var character: Dictionary = DeepContent.character(key)
	var card := DeepUi.plate(panel, tone, 0.0)
	card.name = "DelverStats"
	var style: StyleBox = card.get_theme_stylebox("panel")
	style.content_margin_left = 24
	style.content_margin_right = 22
	style.content_margin_top = 14
	style.content_margin_bottom = 12
	_place(card, STATS)
	var row := DeepUi.hbox(card, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var health := DeepUi.vbox(row, 8)
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(health, "Health")
	var hp := DeepUi.label(health, str(int(character.get("hp", 0))), 32, DeepUi.PAPER)
	hp.add_theme_font_override("font", DeepUi.bold_font())
	_rule(row)
	var sockets: Array = character.get("sockets", [])
	var socket_box := DeepUi.vbox(row, 8)
	socket_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(socket_box, "Sockets · %d" % sockets.size())
	var rings := DeepUi.hbox(socket_box, 5)
	rings.name = "DelverSockets"
	rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: float = 32.0 if sockets.size() <= 6 else 28.0
	var loadout: Dictionary = DeepProfile.loadout(home.profile, key)
	for index in range(sockets.size()):
		var set_stone: Variant = loadout.rail[index] if joined and index < loadout.rail.size() else null
		var locked: bool = not DeepProfile.fillable_socket(home.profile, key, index)
		var ring := Ring.new(str(sockets[index]), set_stone if set_stone is Dictionary else {}, locked, edge)
		rings.add_child(ring)
		var said: String = "%s socket" % DeepContent.socket_name(str(sockets[index]))
		if locked:
			said += ", locked: bought with gold, or filled in the mine until then"
		elif set_stone is Dictionary:
			said = "%s, in its %s socket" % [DeepStone.name(set_stone), DeepContent.socket_name(str(sockets[index]))]
		else:
			said = "An empty %s socket" % DeepContent.socket_name(str(sockets[index]))
		if joined:
			var at: int = index
			ring.mouse_filter = Control.MOUSE_FILTER_STOP
			ring.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			ring.tooltip_text = said + "\nClick to change it"
			ring.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					DeepAudio.play("ui_tap")
					home.edit_loadout(key, at))
		else:
			ring.tooltip_text = said
	var stone: Dictionary = Roster.worn_stone(home.profile, key) if joined else DeepStone.birthstone(key)
	if not stone.is_empty():
		var gap := ColorRect.new()
		gap.color = DeepUi.LINE
		gap.custom_minimum_size = Vector2(2, 22)
		gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rings.add_child(gap)
		var birth := Ring.new("BIRTHSTONE", stone, false, edge, HomeParts.birth_tone(stone))
		birth.tooltip_text = "%s, their Birthstone: always set" % str(stone.get("name", "Birthstone"))
		rings.add_child(birth)
	_rule(row)
	var dice_box := DeepUi.vbox(row, 8)
	dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dice: Array = loadout.get("dice", []) if joined else []
	if dice.is_empty():
		var index: int = 0
		for die_key in character.get("dice", []):
			dice.append(DeepForge.die_from(die_key, "roster_%s_%d" % [key, index]))
			index += 1
	## The board's heading where the row has room for it, a shorter one where it has not.
	var dice_word: String = "Dice, always their own"
	var used: float = 70.0 + 2.0 * (2.0 + 32.0) + sockets.size() * (edge + 5.0) + 7.0 + edge
	var heading: float = _wide(dice_word.to_upper(), 13, DeepUi.bold_font()) * 1.18
	if used + maxf(heading, dice.size() * 39.0) > STATS.size.x - 46.0:
		dice_word = "Their dice"
	DeepUi.small_label(dice_box, dice_word).tooltip_text = home.OWN_DICE
	var dice_row := DeepUi.hbox(dice_box, 5)
	dice_row.name = "DelverDice"
	dice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for die in dice:
		var thumb := Thumbs.DieThumb.new(die, 34.0)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dice_row.add_child(thumb)
	home.enter(card, 0.26)
	return card

static func _rule(row: Node) -> void:
	var rule := ColorRect.new()
	rule.color = DeepUi.LINE
	rule.custom_minimum_size = Vector2(2, 50)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)

static func _panel_asleep(home: Control, panel: Control, key: String, stone: Dictionary, tone: Color) -> void:
	## A delver not woken yet (docs/SHARDS.md, mocks shards_page_d and shards_wake_d): their
	## Birthstone in three pieces in the tall frame, the found ones lit; ASLEEP beside it, the
	## pieces counted on a plate, and where each is found, ticked when it is. Once all three are
	## found the stone is whole: it rings in the frame, WHOLE stands beside it, and Wake <Name>
	## (or a press on the stone) wakes them.
	var sleep: Dictionary = Roster.shard_state(home.profile, key)
	var whole: bool = bool(sleep.whole)
	var named: String = str(DeepContent.character(key).get("name", key))
	var frame := Roster.Frame.new("", {}, true, tone, FRAME_LOCKED + Vector2(12, 12))
	frame.name = "DelverFrame"
	frame.position = FRAME_AT
	frame.tooltip_text = ("%s's stone is whole. Press it to wake %s." % [named, Roster.pronoun(key, 1)]) if whole else Roster.unlock_hint(key) + "."
	panel.add_child(frame)
	shard_stone(home, frame, key, stone, sleep)
	home.enter(frame, 0.18)
	var column := VBoxContainer.new()
	column.name = "AsleepWord"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18 if not whole else 22)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	_place(column, LOCK_BOX)
	var word := DeepUi.facet_name(column, "Whole" if whole else "Asleep", 76, DeepUi.PAPER, DeepUi.INK, HORIZONTAL_ALIGNMENT_CENTER)
	word.name = "AsleepTitle"
	pieces_plate(column, key, sleep, stone, tone)
	if whole:
		## The waking: the green key, and the stone itself (`shard_stone`).
		var wake_key := DeepUi.go_button(column, "spark", "Wake %s" % named, func() -> void: wake(home, key))
		wake_key.name = "WakeDelver"
		wake_key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wake_key.tooltip_text = "%s wakes, and goes down with you from now on." % named
		var or_stone := _semibold(DeepUi.label(column, "or press %s stone" % Roster.pronoun(key, 2), 15, DeepUi.on_field(tone), HORIZONTAL_ALIGNMENT_CENTER))
		or_stone.name = "OrStone"
	else:
		where_plate(column, home, key, sleep, tone, LOCK_BOX.size.x)
	home.enter(column, 0.24)
	## Their numbers, as a joined delver's are read: health, sockets, dice.
	var stats := _stats_card(home, panel, key, tone, false)
	stats.position.y = 776.0
	stats.custom_minimum_size.y = 92.0
	stats.size.y = 92.0

static func shard_stone(home: Control, frame: Control, key: String, stone: Dictionary, sleep: Dictionary) -> Control:
	## The stone in its three pieces, laid in the frame's window (`Roster.ShardStone`). Whole, a
	## press or a tap on it wakes the delver.
	var window: Rect2 = frame.call("window_rect")
	var pieces := Roster.ShardStone.new(stone, sleep.get("found", []), bool(sleep.get("whole", false)), Roster.stone_tone(stone), window.size, key)
	pieces.position = window.position
	pieces.size = window.size
	frame.add_child(pieces)
	frame.resized.connect(func() -> void:
		var room: Rect2 = frame.call("window_rect")
		pieces.position = room.position
		pieces.size = room.size)
	if bool(sleep.get("whole", false)):
		pieces.pressed = func() -> void: wake(home, key)
		pieces.tooltip_text = DeepUi.phone_words("Click to wake %s" % str(DeepContent.character(key).get("name", key)))
	return pieces

static func pieces_plate(parent: Node, key: String, sleep: Dictionary, stone: Dictionary, tone: Color) -> PanelContainer:
	## How many pieces of the three are found, on an ink plate: the pips in the stone's color and
	## "2 of 3 pieces".
	var phone: bool = DeepUi.phone
	var plate := DeepUi.plate(parent, tone, DeepUi.pt(6) if phone else 14.0, DeepUi.pt(4) if phone else 8.0)
	plate.name = "PiecesPlate"
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := DeepUi.hbox(plate, int(DeepUi.pt(5)) if phone else 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(Roster.ShardPips.new(sleep.get("found", []), Roster.stone_tone(stone), DeepUi.pt(13) if phone else 26.0))
	var said := DeepUi.label(row, "%d of %d pieces" % [int(sleep.get("count", 0)), DeepProfile.SHARD_SOURCES.size()], 13 if phone else 19, DeepUi.PAPER)
	said.name = "PiecesCount"
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.tooltip_text = Roster.unlock_hint(key) + "."
	return plate

static func where_plate(parent: Node, home: Control, key: String, sleep: Dictionary, tone: Color, width: float) -> PanelContainer:
	## Where the pieces are, on an ink plate: the hall, then a line a source (its boss the first
	## time it falls, a shard rock in a vein, an elite won there), each ticked once its piece is
	## found, and what three pieces do (round 12's rule, docs/SHARDS.md).
	var phone: bool = DeepUi.phone
	var plate := DeepUi.plate(parent, tone, DeepUi.pt(6) if phone else 16.0, DeepUi.pt(4) if phone else 8.0)
	plate.name = "WherePlate"
	plate.size_flags_horizontal = Control.SIZE_FILL if phone else Control.SIZE_SHRINK_CENTER
	var lines := DeepUi.vbox(plate, int(DeepUi.pt(2)) if phone else 8)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := DeepUi.small_label(lines, "The pieces, in %s" % Roster.hall_words(str(sleep.get("hall", ""))), DeepUi.GOLD_HI, Color(0, 0, 0, 0), 11 if phone else 13)
	head.name = "WhereHead"
	var mark_edge: float = DeepUi.pt(11) if phone else 20.0
	var words_wide: float = width - (DeepUi.pt(12) if phone else 32.0) - mark_edge - (DeepUi.pt(5) if phone else 10.0)
	for source in DeepProfile.SHARD_SOURCES:
		var found: bool = (sleep.get("found", []) as Array).has(source)
		var row := DeepUi.hbox(lines, int(DeepUi.pt(5)) if phone else 10)
		row.name = "Source_" + str(source)
		row.set_meta("found", found)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if found:
			var tick := DeepUi.icon(row, "check", mark_edge, DeepUi.GO_HI, "Found")
			tick.name = "Tick"
			tick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		else:
			var open := Roster.ShardPips.new([], DeepUi.DIM, mark_edge, 1)
			open.name = "Open"
			open.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(open)
		var said := _semibold(DeepUi.wrap(row, Roster.source_words(key, str(source), home.profile), 11 if phone else 16, DeepUi.MUTED if found else DeepUi.PAPER))
		said.name = "Words"
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not phone:
			said.custom_minimum_size.x = words_wide
	if not phone:
		## (The phone says it beside the pieces' count, where the page has room for it.)
		var close := _semibold(DeepUi.wrap(lines, "Three pieces wake %s." % Roster.pronoun(key, 1), 15, DeepUi.DIM))
		close.name = "WakeHow"
		close.custom_minimum_size.x = width - 32.0
	return plate

# --- the waking (docs/SHARDS.md) ---------------------------------------------------------------------

static func wake(home: Control, key: String) -> void:
	## A whole stone pressed (Wake <Name>, or the stone itself): the delver wakes
	## (DeepProfile.wake) to today's unlock sound, their page is drawn again with them awake, their
	## still plays over it, then today's "A new delver" sheet. A second whole stone is woken the same
	## way after: once the sheet is put away, the page turns to it.
	if Stills.showing() or not DeepProfile.wake(home.profile, key):
		return
	DeepAudio.play("unlock")
	home._roster_pick = key
	home._roster_view = "dossier"
	home.profile_changed.emit()
	Stills.play([Stills.waking(key)], func() -> void:
		Inspector.lapidary(key)
		next_whole(home), home)

static func next_whole(home: Control) -> void:
	## The next whole stone's page, once the sheet over the workshop is put away (at once if there
	## is none): whole stones wake one at a time, in the order they were finished.
	var turn := func() -> void:
		if not is_instance_valid(home) or str(home.tab) != "delvers":
			return
		var whole: Array = DeepProfile.whole_stones(home.profile)
		if whole.is_empty():
			return
		home._roster_pick = str(whole[0])
		home._roster_view = "dossier"
		home._render()
	var sheet: Variant = Inspector._sheet if Inspector.is_open() else null
	if sheet is Node and is_instance_valid(sheet):
		(sheet as Node).tree_exited.connect(turn, CONNECT_ONE_SHOT)
	else:
		turn.call()

class Ring extends Control:
	## A socket at a glance on the dossier's card (`.qfd-ring`): a slate disc in a ring of the
	## socket's color (two halves for a pair, the wheel for a Rainbow, the stone's tint for the
	## Birthstone), with the stone set in it, or a lock on one not bought.
	var socket: String = ""
	var tint: Color = Color(0, 0, 0, 0)
	var locked: bool = false
	func _init(socket_color: String, stone: Dictionary, is_locked: bool, edge: float, birth_tint: Color = Color(0, 0, 0, 0)) -> void:
		socket = socket_color
		locked = is_locked
		tint = birth_tint
		custom_minimum_size = Vector2(edge, edge)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS
		if locked:
			var lock := DeepUi.icon(self, "lock", edge * 0.42, DeepUi.DIM)
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lock.position = Vector2.ONE * edge * 0.29
		elif not stone.is_empty():
			var thumb := Thumbs.GemThumb.new(stone, edge * 0.82)
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb.position = Vector2.ONE * edge * 0.09
			add_child(thumb)
	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		var c: Vector2 = size * 0.5
		draw_circle(c, r, DeepUi.SLATE)
		var colors: Array = [DeepUi.LINE]
		if not locked:
			if socket == "BIRTHSTONE":
				colors = [tint if tint.a > 0.0 else DeepUi.GOLD_HI]
			else:
				colors = DockLook.socket_edges(socket)
		var steps: int = colors.size()
		for index in range(steps):
			var from: float = -PI * 0.5 + TAU * float(index) / float(steps)
			draw_arc(c, r - 1.6, from, from + TAU / float(steps), 24, colors[index], 3.2, true)

# --- the line-up ------------------------------------------------------------------------------------

static func _lineup(home: Control, work: Control, current: String, unlocked: Array) -> void:
	## How many have joined, and the six of them in a row: the one read is a slab of their color.
	var order: Array = DeepContent.characters_in_unlock_order()
	var count := HBoxContainer.new()
	count.name = "DelverCount"
	count.add_theme_constant_override("separation", 10)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(count)
	_place(count, COUNT)
	var big := DeepUi.label(count, "%d of %d" % [unlocked.size(), order.size()], 24, DeepUi.PAPER)
	big.name = "AwakeCount"
	big.add_theme_font_override("font", DeepUi.bold_font())
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_semibold(DeepUi.label(count, "awake", 16, DeepUi.MUTED)).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var marks := Marks.new(unlocked.size(), order.size())
	marks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count.add_child(marks)
	var row := HBoxContainer.new()
	row.name = "DelverLineup"
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(row)
	_place(row, LINEUP)
	var index: int = 0
	for listed in order:
		var key: String = str(listed)
		var record: Dictionary = home.profile.get("characters", {}).get(key, {})
		var joined: bool = bool(record.get("unlocked", false))
		var worn: Dictionary = Roster.worn_stone(home.profile, key) if joined else DeepStone.birthstone(key)
		var tile := Roster.lineup_tile(row, key, key == home._roster_pick, key == current, joined, bool(record.get("fresh", false)), worn,
			Roster.field_tone(worn), func() -> void: _look_at(home, key), home.profile)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hold_to_go(home, tile, key, joined, current)
		home.enter(tile, 0.12 + 0.03 * index)
		index += 1

static func hold_to_go(home: Control, tile: Control, key: String, joined: bool, current: String) -> void:
	## A delver's tile in the line-up, held, makes them the one going down (the owner's request,
	## December 2, 2026): the tile fills green from the left while the press lasts. A press is
	## still a look at them. The one going down already, and one not joined, have no hold.
	if not joined or key == current:
		return
	var named: String = str(DeepContent.character(key).get("name", key))
	tile.tooltip_text += ("\n" if not tile.tooltip_text.is_empty() else "") + "Hold to go down as %s." % named
	HoldPress.wire(tile, func() -> void:
		if not is_instance_valid(home):
			return
		home._roster_pick = key
		home._bench_socket = -1
		home.choose_character(key), {"lean": DeepUi.pt(3) if DeepUi.phone else 6.0})

static func _look_at(home: Control, key: String) -> void:
	## Another delver onto the panel (nothing else changes: who goes down is the green action's).
	if home._roster_pick == key:
		return
	home._roster_pick = key
	home._bench_socket = -1
	if home.profile.get("characters", {}).has(key) and bool(home.profile.characters[key].get("fresh", false)):
		home.profile.characters[key].erase("fresh")
		home.touch()
	home._render()

class Marks extends Control:
	## One leaning bar a delver, lit gold for each who has joined (`.qfd-cmarks`).
	var lit: int = 0
	var total: int = 6
	func _init(on: int, all: int) -> void:
		lit = on
		total = all
		custom_minimum_size = Vector2(all * 31.0, 12.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in range(total):
			var x: float = i * 31.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 3, 0), Vector2(x + 26, 0), Vector2(x + 23, 12), Vector2(x, 12)]), DeepUi.GOLD if i < lit else DeepUi.SLATE_HI)

# --- the Birthstone being read ----------------------------------------------------------------------

static func _birth(home: Control, holder: Control, key: String, joined: bool) -> void:
	## The stone being read (one of the delver's three): its name and where it stands, its words,
	## its tiers, and the three stones to read under them. What is done with it (Wear, or Unlock
	## and its second press: `_birth_act`) stands at the right end of its words' line. The two
	## tabs at the head's right end (`birth_tabs`) turn the whole part to the delver's Memory
	## (`_memory`) and back.
	var tabs: HBoxContainer = birth_tabs(home, holder, key)
	var tabs_wide: float = tabs.get_combined_minimum_size().x
	_place(tabs, Rect2(BIRTH.size.x - tabs_wide, TABS_AT, tabs_wide, TABS_TALL))
	var head_wide: float = BIRTH.size.x - tabs_wide - 18.0
	if home._birth_tab == "memory":
		_memory(home, holder, key, head_wide)
		return
	var read: String = home.birth_read(key)
	var stone: Dictionary = DeepStone.birthstone(key, read)
	var state: String = HomeParts.birth_state(home.profile, key, read)
	if not joined and state == "worn":
		state = "owned"
	var asking: bool = joined and state == "locked" and str(home._birth_sure) == read
	## The head: the stone, and BIRTHSTONE over its name and its standing, as far as the tabs.
	var head := HBoxContainer.new()
	head.name = "BirthHead"
	head.add_theme_constant_override("separation", 18)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(head)
	_place(head, Rect2(0, 8, head_wide, BIRTH_HEAD))
	var emblem := Thumbs.GemThumb.new(stone, 62.0)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.tooltip_text = str(stone.get("name", "")) + "\nRight-click for details"
	head.add_child(emblem)
	var names := DeepUi.vbox(head, 4)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(names, "Birthstone")
	var name_row := DeepUi.hbox(names, 14)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Its standing first, so its name is given exactly the room the tag and the tabs leave.
	_state_tag(home, name_row, key, read, state, joined)
	var room: float = head_wide - 62.0 - 18.0 - 6.0
	for tag in name_row.get_children():
		room -= (tag as Control).get_combined_minimum_size().x + 14.0
	var px: int = 50
	while px > 26 and _wide(str(stone.get("name", "")), px, DeepUi.display_font()) > room:
		px -= 2
	var named := _display(DeepUi.label(name_row, str(stone.get("name", "")), px, DeepUi.PAPER), DeepUi.INK_DEEP)
	named.name = "BirthName"
	name_row.move_child(named, 0)
	## Under the head: the stone's words, or the question an Unlock's first press asks. What is
	## done with a stone not worn (Wear, Unlock) shares the words' line, at its right end under
	## the tabs, where the question's two answers stand once Unlock is pressed: that line starts
	## ACT_RISE higher, so the words stand where they do without a key beside them.
	var acting: bool = joined and state != "worn"
	var body_at: float = 8.0 + BIRTH_HEAD + 10.0 - (ACT_RISE if acting else 0.0)
	var body := VBoxContainer.new()
	body.name = "BirthBody"
	body.add_theme_constant_override("separation", 10)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(body)
	_place(body, Rect2(0, body_at, BIRTH.size.x, TIERS_END - body_at))
	var text: String = str(stone.get("text", ""))
	var line_tall: float
	if asking:
		## The question keeps the room the words had beside Unlock, so nothing under it moves.
		line_tall = _ask_row(home, body, key, read)
		var beside: float = BIRTH.size.x - 20.0 - UNLOCK_WIDE - 12.0
		line_tall = maxf(line_tall, ACT_RISE + _tall(text, _line_size(text, beside), beside, DeepUi.semibold_font()))
		(body.get_child(0) as Control).custom_minimum_size.y = line_tall
	else:
		var line: Control = body
		var line_wide: float = BIRTH.size.x - 20.0
		if acting:
			var row := DeepUi.hbox(body, 12)
			row.name = "BirthLine"
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_birth_act(home, row, key, read, state)
			for act in row.get_children():
				(act as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				line_wide -= (act as Control).get_combined_minimum_size().x + 12.0
			var set_down := MarginContainer.new()
			set_down.add_theme_constant_override("margin_top", int(ACT_RISE))
			set_down.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			set_down.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			set_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(set_down)
			row.move_child(set_down, 0)
			line = set_down
		var line_size: int = _line_size(text, line_wide)
		var words: Control = HomeParts.stone_words(line, text, stone, line_size, DeepUi.MUTED, line_wide)
		words.name = "BirthWords"
		if words is Label:
			_semibold(words as Label)
		line_tall = _tall(text, line_size, line_wide, DeepUi.semibold_font())
		if acting:
			line_tall = maxf(ACT_TALL, ACT_RISE + line_tall)
		## Where it has been mastered (K3): said once it has been.
		if joined and not DeepProfile.stone_conquests(home.profile, key, read).is_empty():
			var mastered := DeepUi.label(body, MineMap.mastered_in(home.profile, key, read), 13, DeepUi.GOLD_HI)
			mastered.name = "MasteredIn"
			mastered.clip_text = true
			mastered.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			mastered.mouse_filter = Control.MOUSE_FILTER_PASS
			mastered.tooltip_text = MineMap.mastered_in(home.profile, key, read) + "\nEvery delver and Birthstone has a diamond of its own on each mine's row of the Descend map, lit once its final boss falls to them."
			line_tall += DeepUi.text_face(DeepUi.readable(13)).get_height(DeepUi.readable(13)) + 10.0
	_tiers(body, stone, body.size.y - line_tall - 12.0)
	## The three stones, to read (and so to buy and to wear).
	var stones_row := birth_row(home, holder, key, read, joined, BIRTH.size.x)
	_place(stones_row, Rect2(0, STONES_AT, BIRTH.size.x, STONES_TALL))

static func _line_size(text: String, width: float) -> int:
	## The size a Birthstone's words are set at: the board's, stepped down while they run past two lines.
	var size: int = 18
	while size > 15 and _tall(text, size, width, DeepUi.semibold_font()) > DeepUi.semibold_font().get_height(DeepUi.readable(size)) * 2.2:
		size -= 1
	return size

# --- what the delver has told you (docs/LORE.md section 8) -------------------------------------------

static func birth_tabs(home: Control, parent: Node, key: String) -> HBoxContainer:
	## The two tabs over the Birthstone's part of the dossier (December 15, 2026): the Birthstone
	## being read, and Memory, the lines the delver has said down the mines (DeepLore), with how
	## many of them have been heard. The one open is the shell's (`home._birth_tab`), so it is kept
	## from one delver to the next.
	var phone: bool = DeepUi.phone
	var row := HBoxContainer.new()
	row.name = "BirthTabs"
	row.add_theme_constant_override("separation", int(DeepUi.pt(3)) if phone else 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if phone:
		## A sideways flick over the page turns them too (view/ui/swipe.gd).
		Swipe.tabs(row)
	parent.add_child(row)
	var heard: int = DeepLore.heard_count(home.profile, key)
	var slots: int = DeepLore.slots(key).size()
	for entry in [["birthstone", "Birthstone"], ["memory", "Memory"]]:
		var tab_key: String = str(entry[0])
		var on: bool = str(home._birth_tab) == tab_key
		var tab := DeepUi.tab_button(row, "", str(entry[1]), on, func() -> void: home.show_birth_tab(tab_key), 11 if phone else 17)
		tab.name = "BirthTab_" + tab_key
		## Words alone, as the workshop's other tabs, in the board's heavier face.
		tab.icon = null
		tab.add_theme_font_override("font", DeepUi.semibold_font())
		tab.custom_minimum_size.y = DeepUi.pt(30) if phone else TABS_TALL
		if tab_key == "memory":
			## The phone's count is the short one, as its run strip's depth is ("3/5").
			_tab_count(tab, ("%d/%d" if phone else "%d of %d") % [heard, slots], on)
	return row

static func _tab_count(tab: Button, words: String, on: bool) -> void:
	## A small count after a tab's word, in the tab's own ink: room is made for it at the tab's
	## right end, as the kit makes room for a badge.
	var phone: bool = DeepUi.phone
	var count := DeepUi.label(tab, words, 11 if phone else 13, Color(DeepUi.INK if on else DeepUi.MUTED, 0.8))
	count.name = "Heard"
	count.add_theme_font_override("font", DeepUi.bold_font())
	var gap: float = DeepUi.pt(4) if phone else 8.0
	var room: float = count.get_combined_minimum_size().x + gap
	var pad: float = 0.0
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box: StyleBox = tab.get_theme_stylebox(state)
		if box == null:
			continue
		pad = maxf(0.0, box.get_margin(SIDE_RIGHT))
		var wider: StyleBox = box.duplicate()
		wider.content_margin_right = pad + room
		tab.add_theme_stylebox_override(state, wider)
	var place := func() -> void:
		var want: Vector2 = count.get_combined_minimum_size()
		var at := Vector2(tab.size.x - pad - want.x, (tab.size.y - want.y) * 0.5).round()
		if count.size != want:
			count.size = want
		if count.position != at:
			count.position = at
	tab.resized.connect(place)
	place.call()

static func _memory(home: Control, holder: Control, key: String, head_wide: float) -> void:
	## The delver's Memory, where their Birthstone stood: whose it is, its title and how much of it
	## has been heard, and a row for each place a line comes back to them, down to the dossier's foot.
	var head := VBoxContainer.new()
	head.name = "MemoryHead"
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(head)
	_place(head, Rect2(0, 8, head_wide, BIRTH_HEAD))
	DeepUi.small_label(head, "What %s has told you" % str(DeepContent.character(key).get("name", key)), DeepUi.MUTED).name = "MemoryWhose"
	var title_row := DeepUi.hbox(head, 14)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display(DeepUi.label(title_row, "Memory", 50, DeepUi.PAPER), DeepUi.INK_DEEP).name = "MemoryTitle"
	memory_count(home, title_row, key)
	## Every row as tall as the board's, or as tall as the room lets five be. (Placed before it is
	## filled: a wrapped line has no width yet, and would size a box placed after it far too tall.)
	var gap: float = 6.0
	var count: int = maxi(1, DeepLore.slots(key).size())
	var room: float = BIRTH.size.y - MEMORY_AT
	var rows := VBoxContainer.new()
	holder.add_child(rows)
	_place(rows, Rect2(0, MEMORY_AT, BIRTH.size.x, room))
	memory_rows(home, rows, key, BIRTH.size.x, minf(MEMORY_ROW, floorf((room - gap * (count - 1)) / float(count))))

static func memory_count(home: Control, parent: Node, key: String) -> PanelContainer:
	## How much of a delver's Memory has been heard, on a chip beside its title ("3 of 5").
	var phone: bool = DeepUi.phone
	var chip := PanelContainer.new()
	chip.name = "MemoryCount"
	var face := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, DeepUi.pt(2) if phone else 4.0, 0.0)
	face.content_margin_left = DeepUi.pt(6) if phone else 11.0
	face.content_margin_right = DeepUi.pt(6) if phone else 11.0
	face.content_margin_top = DeepUi.pt(1) if phone else 2.0
	face.content_margin_bottom = DeepUi.pt(1) if phone else 2.0
	chip.add_theme_stylebox_override("panel", face)
	chip.custom_minimum_size.y = DeepUi.pt(18) if phone else 26.0
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var said := DeepUi.label(chip, "%d of %d" % [DeepLore.heard_count(home.profile, key), DeepLore.slots(key).size()], 11 if phone else 14, DeepUi.MUTED)
	said.add_theme_font_override("font", DeepUi.bold_font())
	return chip

static func memory_rows(home: Control, box: VBoxContainer, key: String, width: float, row_tall: float) -> void:
	## A delver's Memory as rows in `box`, cut like the Birthstone's tiers: the place a line is
	## heard on the left, the line on the right. One not heard yet still names its place (the
	## owner's pick), on a darker plate, and says so before a dashed rule.
	var phone: bool = DeepUi.phone
	var slots: Array = DeepLore.slots(key)
	var where_wide: float = DeepUi.pt(105) if phone else 187.0
	var pad_left: float = DeepUi.pt(10) if phone else 22.0
	var pad_right: float = DeepUi.pt(12) if phone else 24.0
	var words_wide: float = width - pad_left - pad_right - where_wide
	## The desk's lines at the board's size, stepped down until the longest stands in two lines
	## (heard or not, so a row never changes its size when its line is heard).
	var size: int = 11 if phone else 17
	var face: Font = DeepUi.semibold_font()
	while not phone and size > 15:
		var tallest: float = 0.0
		for slot in slots:
			tallest = maxf(tallest, _tall(DeepLore.line(key, str(slot)), size, words_wide, face))
		if tallest <= face.get_height(DeepUi.readable(size)) * 2.2:
			break
		size -= 1
	box.name = "MemoryRows"
	box.add_theme_constant_override("separation", int(DeepUi.pt(3)) if phone else 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for listed in slots:
		var slot: String = str(listed)
		var heard: bool = DeepLore.heard(home.profile, key, slot)
		var row := PanelContainer.new()
		row.name = "Memory_" + slot
		row.set_meta("heard", heard)
		var rest := DeepUi.poster_box(DeepUi.SLATE if heard else DeepUi.SLATE_LO, Color(0, 0, 0, 0), 0.0, DeepUi.pt(4) if phone else 8.0, 0.0)
		rest.content_margin_left = pad_left
		rest.content_margin_right = pad_right
		rest.content_margin_top = DeepUi.pt(3) if phone else 8.0
		rest.content_margin_bottom = DeepUi.pt(3) if phone else 8.0
		row.add_theme_stylebox_override("panel", rest)
		row.custom_minimum_size.y = row_tall
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(row)
		if heard and not phone:
			## Under the pointer a line lifts a shade, as a tier does.
			var lit := rest.duplicate() as StyleBox
			(lit as DeepUi.PosterBox).fill = DeepUi.SLATE_HI
			row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", lit))
			row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", rest))
		var line := DeepUi.hbox(row, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var where := _display(DeepUi.label(line, DeepLore.where(key, slot), 16 if phone else 26, DeepUi.PAPER if heard else LoreParts.UNFOUND))
		where.name = "Where"
		where.custom_minimum_size.x = where_wide
		if heard:
			var said := _semibold(DeepUi.wrap(line, DeepLore.line(key, slot), size, DeepUi.PAPER))
			said.name = "Line"
			said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not phone:
				said.custom_minimum_size.x = words_wide
		else:
			var blank := LoreParts.blank(line, "Not found yet", size)
			blank.name = "NotFound"
			blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _state_tag(home: Control, parent: Node, key: String, read: String, state: String, joined: bool) -> void:
	## Where the stone read stands, beside its name: worn, owned, or its price.
	var price: int = DeepContent.birthstone_price(key, read)
	var words: String = ""
	var fill: Color = DeepUi.SLATE_HI
	var ink: Color = DeepUi.PAPER
	var glyph: String = ""
	var node_name: String = "BirthTag"
	match state:
		"worn":
			words = "Worn"
			fill = DeepUi.GO_HI
			ink = DeepUi.INK
			glyph = "check"
			node_name = "Worn"
		"owned":
			if joined:
				words = "Owned"
				glyph = "gem"
			elif price <= 0:
				words = "Their first"
		"locked":
			words = HomeParts.gold_words(price) + " gold"
			glyph = "coin"
			ink = DeepUi.GOLD_HI if joined else DeepUi.DIM
	if words.is_empty():
		return
	var tag := PanelContainer.new()
	tag.name = node_name
	var face := DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, 4.0, 0.0)
	face.content_margin_left = 10
	face.content_margin_right = 12
	face.content_margin_top = 2
	face.content_margin_bottom = 2
	tag.add_theme_stylebox_override("panel", face)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_PASS
	if state == "worn":
		tag.tooltip_text = "%s goes down wearing %s." % [str(DeepContent.character(key).get("name", key)), str(DeepContent.birthstone_def(key, read).get("name", "it"))]
	elif state == "locked" and not joined:
		tag.tooltip_text = "A Birthstone is bought once its delver has joined the workshop."
	parent.add_child(tag)
	var row := DeepUi.hbox(tag, 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not glyph.is_empty():
		DeepUi.icon(row, glyph, 14, ink).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.small_label(row, words, ink)
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _birth_act(home: Control, parent: Node, key: String, read: String, state: String) -> void:
	## What is done with the stone read: Wear one owned; Unlock one not bought, whose first press
	## turns the line under the head into the question (`_ask_row`). The one worn has nothing.
	## The desk's keys stand ACT_TALL, to share the words' line under the tabs.
	var stone_name: String = str(DeepContent.birthstone_def(key, read).get("name", "Birthstone"))
	var delver: String = str(DeepContent.character(key).get("name", key))
	var price: int = DeepContent.birthstone_price(key, read)
	var gold: int = int(home.profile.get("gold", 0))
	match state:
		"owned":
			var wear := DeepUi.quiet_button(parent, "gem", "Wear it", func() -> void: home.wear_birthstone(key, read))
			wear.name = "Wear"
			wear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not DeepUi.phone:
				wear.custom_minimum_size.y = ACT_TALL
			wear.tooltip_text = "%s goes down wearing %s from now on." % [delver, stone_name]
		"locked":
			var buy := DeepUi.quiet_button(parent, "lock_open", "Unlock", func() -> void: home.ask_birthstone(read))
			buy.name = "Unlock"
			buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not DeepUi.phone:
				buy.custom_minimum_size.y = ACT_TALL
			DeepUi.priced(buy, HomeParts.gold_words(price))
			buy.disabled = gold < price
			home.gold_gate(buy, price)
			buy.tooltip_text = ("Unlock %s for good: %s can wear it on any run from then on." % [stone_name, delver]) if not buy.disabled \
				else "You have %s gold. %s costs %s." % [HomeParts.gold_words(gold), stone_name, HomeParts.gold_words(price)]
			## The reason a greyed one gives under the pointer, a held finger gets too.
			Tips.hold(buy, Callable())

static func _ask_row(home: Control, parent: Node, key: String, read: String) -> float:
	## The question the first press on Unlock asks, where the stone's words stood, and its two
	## answers. Anything but Unlock calls it off.
	var stone_name: String = str(DeepContent.birthstone_def(key, read).get("name", "Birthstone"))
	var price: int = DeepContent.birthstone_price(key, read)
	var row := DeepUi.hbox(parent, 12)
	row.name = "BirthAction"
	var ask := _semibold(DeepUi.wrap(row, "Unlock %s for %s gold?" % [stone_name, HomeParts.gold_words(price)], 18, DeepUi.GOLD_HI))
	ask.name = "UnlockAsk"
	ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var yes := DeepUi.quiet_button(row, "lock_open", "Unlock", func() -> void: home.buy_birthstone(key, read))
	yes.name = "UnlockYes"
	yes.add_theme_color_override("font_color", DeepUi.GOLD_HI)
	DeepUi.voice(yes, "buy")
	yes.disabled = int(home.profile.get("gold", 0)) < price
	home.gold_gate(yes, price)
	var no := DeepUi.quiet_button(row, "cross_out", "Not yet", func() -> void: home.ask_birthstone(""))
	no.name = "UnlockNo"
	DeepUi.voice(no, "ui_back")
	if not DeepUi.phone:
		yes.custom_minimum_size.y = ACT_TALL
		no.custom_minimum_size.y = ACT_TALL
	return ACT_TALL

static func socket_ask(home: Control, parent: Node, character_key: String) -> Control:
	## The question the first press on a locked socket's price asks, where the loadout's count
	## stood, and its two answers: the variants' Unlock / Not yet (December 5, 2026). Anything but
	## Unlock calls it off.
	var phone: bool = DeepUi.phone
	var price: int = DeepEconomy.socket_price(home.profile, character_key)
	var row := DeepUi.hbox(parent, int(DeepUi.pt(6)) if phone else 12)
	row.name = "SocketAsk"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ask := _semibold(DeepUi.wrap(row, "Open socket %d for %s gold?" % [DeepProfile.open_sockets(home.profile, character_key) + 1, HomeParts.gold_words(price)], 11 if phone else 18, DeepUi.GOLD_HI))
	ask.name = "SocketAskWords"
	ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var yes := DeepUi.quiet_button(row, "lock_open", "Unlock", func() -> void: home.buy_socket(character_key), false, 11 if phone else 15)
	yes.name = "SocketYes"
	yes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	yes.add_theme_color_override("font_color", DeepUi.GOLD_HI)
	DeepUi.voice(yes, "buy")
	yes.disabled = int(home.profile.get("gold", 0)) < price
	home.gold_gate(yes, price)
	var no := DeepUi.quiet_button(row, "cross_out", "Not yet", func() -> void: home.ask_socket(""), false, 11 if phone else 15)
	no.name = "SocketNo"
	no.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.voice(no, "ui_back")
	if phone:
		for key in [yes, no]:
			(key as Control).custom_minimum_size.y = DeepUi.pt(DeepUi.FINGER_LEAST)
	return row

static func _tiers(parent: Node, stone: Dictionary, room: float) -> void:
	## The stone's tiers as rows (`.qfd-tier`): the tier's name and how many dice it counts on the
	## left, its words on the right ("A pair:" bold). The board's sizes, stepped down until every
	## tier fits the room left above the three stones.
	var tiers: Array = stone.get("tiers", [])
	var die: String = DiceIcons.ladder_die(tiers)
	var span: int = DiceIcons.ladder_span(die) if not die.is_empty() else 5
	var gap: float = 8.0
	## [name size, words size, least row height, flat]: a flat row has its marks beside its name,
	## not under it (a ladder of six, High Roller's, at the largest text).
	var options: Array = [[30, 18, 72.0, false], [28, 17, 64.0, false], [26, 16, 56.0, false], [24, 15, 50.0, false],
		[24, 16, 44.0, true], [22, 15, 40.0, true], [20, 14, 36.0, true], [18, 13, 32.0, true]]
	var pick: Array = options.back()
	var left_w: float = 150.0
	var mark_w: float = 16.0 * 1.32 * float(span)
	for option in options:
		var widest: float = 0.0
		for tier in tiers:
			widest = maxf(widest, _wide(str(tier.get("name", "")), int(option[0]), DeepUi.display_font()) + 8.0 + (mark_w + 10.0 if bool(option[3]) else 0.0))
		var left: float = clampf(widest, 150.0, 300.0 if bool(option[3]) else 250.0)
		var words_w: float = BIRTH.size.x - 46.0 - left - 20.0
		var total: float = 0.0
		var fits: bool = widest <= (300.0 if bool(option[3]) else 250.0)
		for tier in tiers:
			var words: float = _tall(str(tier.get("text", "")), int(option[1]), words_w, DeepUi.semibold_font()) * 1.04
			var name_h: float = DeepUi.display_font().get_height(DeepUi.readable(int(option[0])))
			var left_h: float = maxf(name_h, 18.0) if bool(option[3]) else name_h + 8.0 + 16.0
			total += maxf(float(option[2]), maxf(words, left_h) + 16.0)
		total += gap * maxf(0.0, tiers.size() - 1.0)
		left_w = left
		if fits and total <= room:
			pick = option
			break
	var box := VBoxContainer.new()
	box.name = "BirthLadder"
	box.add_theme_constant_override("separation", int(gap))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var words_w: float = BIRTH.size.x - 46.0 - left_w - 20.0
	var index: int = 0
	for tier in tiers:
		var row := PanelContainer.new()
		row.name = "Tier_%d" % index
		var rest := DeepUi.poster_box(DeepUi.SLATE, Color(0, 0, 0, 0), 0.0, 7.0, 0.0)
		rest.content_margin_left = 22
		rest.content_margin_right = 24
		rest.content_margin_top = 8
		rest.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", rest)
		row.custom_minimum_size.y = float(pick[2])
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(row)
		## Under the pointer a tier lifts a shade, so the eye can hold its line across.
		var lit := rest.duplicate() as StyleBox
		(lit as DeepUi.PosterBox).fill = DeepUi.SLATE_HI
		row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", lit))
		row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", rest))
		var line := DeepUi.hbox(row, 20)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var left: BoxContainer = DeepUi.hbox(line, 10) if bool(pick[3]) else DeepUi.vbox(line, 8)
		left.alignment = BoxContainer.ALIGNMENT_BEGIN if bool(pick[3]) else BoxContainer.ALIGNMENT_CENTER
		left.custom_minimum_size.x = left_w
		left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var named := _display(DeepUi.label(left, str(tier.get("name", "")), int(pick[0]), DeepUi.PAPER))
		named.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bool(pick[3]):
			## Flat: the names in a column of their own, so every tier's marks start on one line.
			named.custom_minimum_size.x = maxf(0.0, left_w - mark_w - 10.0)
			named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rung: int = DiceIcons.ladder_rung(tier, die) if not die.is_empty() else 0
		if rung > 0:
			var pips := Roster.Pips.new(rung, span, 16.0)
			pips.tooltip_text = "%d of the five dice" % rung if span == 5 else "%d of the six colors" % rung
			left.add_child(pips)
		else:
			DiceIcons.build(left, DeepPatterns.describe(tier.get("trigger", {"kind": "always"}), 0), 18.0, DeepUi.MUTED, str(tier.get("text", "")))
		_tier_words(line, str(tier.get("text", "")), stone, int(pick[1]), words_w)
		index += 1

static func _tier_words(parent: Node, text: String, stone: Dictionary, size: int, width: float) -> void:
	## A tier's words: what it asks for in paper and bold ("A pair:"), what it does in muted; a
	## word the stone gives a meaning of its own underlined, its meaning under the pointer.
	var rtl := RichTextLabel.new()
	rtl.name = "TierWords"
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.bbcode_enabled = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rtl.custom_minimum_size.x = width
	DeepUi.set_text_size(rtl, size)
	rtl.add_theme_font_override("normal_font", DeepUi.semibold_font())
	rtl.add_theme_font_override("bold_font", DeepUi.bold_font())
	rtl.add_theme_font_size_override("bold_font_size", DeepUi.readable(size))
	rtl.add_theme_color_override("default_color", DeepUi.MUTED)
	parent.add_child(rtl)
	var colon: int = text.find(": ")
	var body: String = text
	if colon > 0 and colon < 40:
		rtl.push_bold()
		rtl.push_color(DeepUi.PAPER)
		rtl.add_text(text.substr(0, colon + 1))
		rtl.pop()
		rtl.pop()
		body = text.substr(colon + 1)
	var keywords: Dictionary = stone.get("keywords", {}) if stone.get("keywords", {}) is Dictionary else {}
	var found: Array = HomeParts._stone_word_pattern(keywords).search_all(body) if not keywords.is_empty() else []
	var cursor: int = 0
	for match_found in found:
		var m: RegExMatch = match_found
		if m.get_start() > cursor:
			rtl.add_text(body.substr(cursor, m.get_start() - cursor))
		var word: String = m.get_string()
		var meaning: String = ""
		for key in keywords:
			var stem: String = str(key).strip_edges().to_lower()
			if word.to_lower().begins_with(stem.left(stem.length() - 1) if stem.ends_with("y") else stem):
				meaning = str(keywords[key])
				break
		rtl.push_hint(meaning)
		rtl.push_underline()
		rtl.push_color(DeepUi.PAPER)
		rtl.add_text(word)
		rtl.pop()
		rtl.pop()
		rtl.pop()
		cursor = m.get_end()
	if cursor < body.length():
		rtl.add_text(body.substr(cursor))
	if not found.is_empty() and (DeepUi.phone or DisplayServer.is_touchscreen_available()):
		Tips.word_hold(rtl)

static func birth_row(home: Control, holder: Control, key: String, read: String, joined: bool, width: float) -> HBoxContainer:
	## The delver's three Birthstones side by side (`BirthStones`): their first, then the two bought
	## with gold. The one read is paper; a press reads another. Each says where it stands: Worn,
	## Owned, or its price. A crown and a count are the mines conquered wearing it.
	var phone: bool = DeepUi.phone
	var sep: float = DeepUi.pt(4) if phone else 12.0
	var lean: float = DeepUi.pt(3) if phone else 7.0
	var pad_l: float = DeepUi.pt(6) if phone else 18.0
	var pad_r: float = DeepUi.pt(4) if phone else 14.0
	var thumb_edge: float = DeepUi.pt(24) if phone else 52.0
	var row := HBoxContainer.new()
	row.name = "BirthStones"
	row.add_theme_constant_override("separation", int(sep))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	var keys: Array = DeepContent.birthstone_keys(key)
	var cell_w: float = (width - sep * (keys.size() - 1)) / float(maxi(1, keys.size()))
	for listed in keys:
		var stone_key: String = str(listed)
		var stone: Dictionary = DeepStone.birthstone(key, stone_key)
		var state: String = HomeParts.birth_state(home.profile, key, stone_key)
		if not joined and state == "worn":
			state = "owned"
		var is_read: bool = stone_key == read
		var price: int = DeepContent.birthstone_price(key, stone_key)
		var conquered: Array = DeepProfile.stone_conquests(home.profile, key, stone_key)
		var b := Button.new()
		b.name = "Stone_" + (stone_key if not stone_key.is_empty() else "FIRST")
		b.set_meta("birthstone", stone_key)
		b.set_meta("read", is_read)
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill: Color = DeepUi.PAPER if is_read else DeepUi.SLATE
		for look in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var lit: bool = look in ["hover", "pressed", "hover_pressed"]
			b.add_theme_stylebox_override(look, DeepUi.poster_box(fill if not lit else (DeepUi.PAPER.darkened(0.06) if is_read else DeepUi.LINE), Color(0, 0, 0, 0), 0.0, lean, 0.0))
		b.add_theme_stylebox_override("focus", DeepUi.focus_box(lean, 4.0))
		if phone:
			b.custom_minimum_size.y = DeepUi.pt(44)
		## Each stone stands in a cell of its own (its button first), the row's three cells alike.
		var cell := MarginContainer.new()
		cell.name = "Cell_" + (stone_key if not stone_key.is_empty() else "FIRST")
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cell)
		cell.add_child(b)
		var ink: Color = DeepUi.INK if is_read else DeepUi.PAPER
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", int(DeepUi.pt(4)) if phone else 12)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = pad_l
		line.offset_right = -pad_r
		b.add_child(line)
		var thumb := Thumbs.GemThumb.new(stone, thumb_edge)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if state == "locked":
			thumb.modulate = Color(0.7, 0.7, 0.76, 0.9)
		line.add_child(thumb)
		var words := DeepUi.vbox(line, 2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_room: float = cell_w - pad_l - pad_r - thumb_edge - (DeepUi.pt(4) if phone else 12.0) - 6.0
		var px: int = 13 if phone else 26
		while DeepUi.readable(px) > DeepUi.min_text() and _wide(str(stone.get("name", "")), px, DeepUi.display_font()) > name_room:
			px -= 1
		var named := _display(DeepUi.label(words, str(stone.get("name", "")), px, ink))
		named.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said: Array = [str(stone.get("name", "Birthstone"))]
		var small: int = 11 if phone else 13
		var mark: float = DeepUi.pt(10) if phone else 13.0
		var standing := DeepUi.hbox(words, int(DeepUi.pt(2)) if phone else 5)
		standing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match state:
			"worn":
				standing.name = "WornMark"
				said.append("Worn")
				DeepUi.icon(standing, "check", mark, DeepUi.GO_LO if is_read else DeepUi.GO_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
				DeepUi.label(standing, "Worn", small, DeepUi.GO_LO if is_read else DeepUi.GO_HI).add_theme_font_override("font", DeepUi.bold_font())
			"locked":
				said.append("Locked: %s gold" % HomeParts.gold_words(price))
				var tone: Color = (DeepUi.GOLD_SHADOW if is_read else DeepUi.GOLD_HI) if joined else (DeepUi.SLATE_HI if is_read else DeepUi.DIM)
				DeepUi.icon(standing, "lock", mark, tone).mouse_filter = Control.MOUSE_FILTER_IGNORE
				DeepUi.label(standing, "%s gold" % HomeParts.gold_words(price), small, tone).add_theme_font_override("font", DeepUi.bold_font())
			"owned":
				if joined:
					said.append("Owned")
					## The mouse's words at a desk, a finger's on the phone (December 5, 2026): "hold"
					## alone read as a finger's word on the desk.
					DeepUi.label(standing, "Hold to wear" if phone else "Click and hold to wear", small, DeepUi.SLATE_HI if is_read else DeepUi.MUTED).add_theme_font_override("font", DeepUi.bold_font())
				else:
					DeepUi.label(standing, "Their first", small, DeepUi.SLATE_HI if is_read else DeepUi.DIM).add_theme_font_override("font", DeepUi.bold_font())
		for node in standing.get_children():
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not conquered.is_empty():
			var crown := PanelContainer.new()
			crown.name = "Conquests"
			var face := DeepUi.poster_box(DeepUi.INK, Color(0, 0, 0, 0), 0.0, 3.0, 0.0)
			face.content_margin_left = 6
			face.content_margin_right = 7
			crown.add_theme_stylebox_override("panel", face)
			crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(crown)
			var crown_row := DeepUi.hbox(crown, 3)
			crown_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.icon(crown_row, "crown", 13, DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
			DeepUi.label(crown_row, str(conquered.size()), 12, DeepUi.GOLD_HI).mouse_filter = Control.MOUSE_FILTER_IGNORE
			crown.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
			crown.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			said.append(HomeParts.conquest_words(home.profile, key, stone_key))
		var look_close := func() -> void: load("res://view/inspect/inspector.gd").stone(stone)
		## One they own and are not wearing is put on by a held press (the owner's request,
		## December 2, 2026): the button fills green from the left. Its close look stays on the
		## right-click; a finger reads it on the page with a tap.
		var wearable: bool = joined and state == "owned"
		if wearable:
			said.append("Hold to wear it" if phone else "Click and hold to wear it")
			var worn_key: String = stone_key
			HoldPress.wire(b, func() -> void:
				if is_instance_valid(home):
					home.wear_birthstone(key, worn_key), {"lean": lean})
		b.tooltip_text = "\n".join(said) + "\nRight-click for details"
		if not wearable:
			Tips.hold(b, look_close)
		b.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				look_close.call())
		b.pressed.connect(func() -> void:
			## The lift that ends a held finger is not a tap, nor is the one that ends a flick
			## across the page's two tabs.
			if not Tips.held(b) and not HoldPress.done(b) and not Swipe.flicked():
				DeepAudio.play("ui_tap")
				home.read_birthstone(key, stone_key))
	return row

# --- the loadout ------------------------------------------------------------------------------------

static func _loadout(home: Control, character_key: String) -> void:
	## One delver's sockets. The panel: their name, their sockets as the fight's cards, and how
	## many are set and what that does to their luck. The work: the way back, and the vault's
	## stones to set from. Drag a stone onto a socket, click a socket then a stone, or
	## double-click a stone to set it in the picked socket (or the first empty one it fits). A set
	## stone dragged back to the vault comes out. The next locked socket is for sale on its card.
	var character: Dictionary = DeepContent.character(character_key)
	var record: Dictionary = home.profile.characters.get(character_key, {"rail": [], "dice": []})
	var sockets: Array = character.get("sockets", [])
	var rail_cap: int = DeepProfile.open_sockets(home.profile, character_key)
	if not DeepProfile.fillable_socket(home.profile, character_key, home._bench_socket) or home._bench_socket >= sockets.size():
		home._bench_socket = -1
	var filled: int = 0
	for index in range(rail_cap):
		if home.rail_skill(record, index) != "":
			filled += 1
	var worn: Dictionary = Roster.worn_stone(home.profile, character_key)
	var tone: Color = Roster.field_tone(worn)
	var at: Dictionary = home.areas(tone, {"panel_width": LOADOUT_PANEL, "field_width": LOADOUT_PANEL})
	var panel: Control = at.panel
	var work: Control = at.work
	home.panel_name(panel, str(character.get("name", character_key)))
	home.panel_strip(panel, "%s's sockets" % str(character.get("name", character_key)))
	## Their sockets in one row, the Birthstone last and a little apart, the row centred in the
	## room between the name and the plate. Placed by hand in their cells (a container sorted
	## late under a swap hung from its last card).
	var grid := Control.new()
	grid.name = "LoadoutSockets"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(grid)
	grid.position = CARDS.position
	grid.size = CARDS.size
	var cards: int = sockets.size() + 1
	var card_w: float = minf(CARD_WIDEST, floorf((CARDS.size.x - CARD_GAP * float(cards - 2) - BIRTH_GAP) / float(cards)))
	var row_w: float = card_w * float(cards) + CARD_GAP * float(cards - 2) + BIRTH_GAP
	var left: float = floorf((CARDS.size.x - row_w) * 0.5)
	var top: float = CARDS_TOP
	SocketCard.desk_size = Vector2(card_w, CARD_TALL)
	var cell := func(at: int) -> Vector2:
		return Vector2(left + float(at) * (card_w + CARD_GAP) + (BIRTH_GAP - CARD_GAP if at >= sockets.size() else 0.0), top)
	for index in range(sockets.size()):
		var skill: String = home.rail_skill(record, index)
		var stone: Dictionary = DeepProfile.owned(home.profile, skill) if DeepProfile.fillable_socket(home.profile, character_key, index) and skill != "" else {}
		var card: Control = _socket_card(home, grid, index, str(sockets[index]), stone, character_key)
		card.position = cell.call(index)
		card.size = SocketCard.desk_size
		home.enter(card, 0.12 + 0.04 * index)
	## An opal set where it cannot reach the gem beside or behind it says so (B2).
	RailWarnings.loadout(home, grid, character_key)
	## Three presets and Save under the cards (X3); a switch clicks the moved stones in.
	PresetsRow.desk_band(home, panel, PRESETS_BAND, character_key)
	var birth := _birth_card(home, grid, character_key, worn)
	birth.position = cell.call(sockets.size())
	birth.size = SocketCard.desk_size
	home.enter(birth, 0.12 + 0.04 * sockets.size())
	HomeParts.swap_tile(home, birth, character_key)
	## How many are set, and what that does to the luck of every stone the mine gives them (S3).
	var info := DeepUi.plate(panel, tone, 0.0)
	info.name = "LoadoutInfo"
	var style: StyleBox = info.get_theme_stylebox("panel")
	style.content_margin_left = 24
	style.content_margin_right = 22
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_place(info, LOAD_INFO)
	var info_row := DeepUi.hbox(info, 18)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said := DeepUi.vbox(info_row, 4)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.alignment = BoxContainer.ALIGNMENT_CENTER
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var price: int = DeepEconomy.socket_price(home.profile, character_key)
	## A locked socket's price pressed once: its question stands here, in place of the count.
	var asking: bool = str(home._socket_sure) == character_key and price >= 0
	if asking:
		socket_ask(home, said, character_key)
	var count_row := DeepUi.hbox(said, 10)
	count_row.visible = not asking
	count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count := DeepUi.label(count_row, "%d of %d set" % [filled, rail_cap], 24, DeepUi.GO_HI if filled >= rail_cap else DeepUi.PAPER)
	count.name = "SetCount"
	count.add_theme_font_override("font", DeepUi.bold_font())
	var going := DeepUi.small_label(count_row, "Going down", DeepUi.GO_HI)
	going.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	going.mouse_filter = Control.MOUSE_FILTER_PASS
	going.tooltip_text = "Changing a delver's sockets makes them the one going down."
	var luck: Dictionary = DescendPage.luck_said(filled)
	if asking:
		pass
	elif not luck.is_empty():
		var light := DeepUi.stat(said, "gem", "%s · %s" % [str(luck.word), str(luck.get("why_long", luck.why))], DeepUi.GO_HI if DeepDescent.loadout_luck(filled) > 0.0 else DeepUi.DANGER, 14, str(luck.tip))
		light.name = "LuckWhy"
		Tips.hold(light, Callable())
		## Wrapped at the room the dice leave it: on one line the long why ("Travelling light · 2
		## stones loaded (3 is even): +2 luck, 2 for each socket left empty") widened the plate past
		## the panel's paper edge into the work area (verify-a, November 30, 2026).
		var dice_count: int = (DeepContent.character(character_key).get("dice", []) as Array).size()
		for part in light.get_children():
			if part is Label:
				(part as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				(part as Label).custom_minimum_size.x = maxf(260.0, LOAD_INFO.size.x - 46.0 - 18.0 - 30.0 - float(dice_count) * 39.0)
				(part as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif price >= 0:
		_semibold(DeepUi.label(said, "Locked sockets are filled in the mine until bought.", 14, DeepUi.MUTED))
	var dice_box := DeepUi.vbox(info_row, 8)
	dice_box.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DeepUi.small_label(dice_box, "Their dice").tooltip_text = home.OWN_DICE
	var dice_row := DeepUi.hbox(dice_box, 5)
	dice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for die in DeepProfile.loadout(home.profile, character_key).dice:
		dice_row.add_child(Thumbs.DieThumb.new(die, 34.0))
	home.enter(info, 0.2)
	## Step through the delvers here (Q and E), and fill what is empty.
	var owned: Array = DeepProfile.unlocked_characters(home.profile)
	var acts: HBoxContainer = home.panel_actions(panel)
	var previous := DeepUi.quiet_button(acts, "prev", "Previous", func() -> void: home.step_character(-1), true)
	previous.name = "PrevDelver"
	previous.disabled = owned.size() < 2
	previous.tooltip_text = "Previous delver (Q)" if not previous.disabled else "No other delver has joined yet"
	previous.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var next := DeepUi.quiet_button(acts, "next", "Next", func() -> void: home.step_character(1), true)
	next.name = "NextDelver"
	next.disabled = owned.size() < 2
	next.tooltip_text = "Next delver (E)" if not next.disabled else "No other delver has joined yet"
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DeepUi.spacer(acts)
	var fill := DeepUi.quiet_button(acts, "spark", "Fill empty sockets", func() -> void: fill_empty(home, character_key), true)
	fill.name = "FillEmpty"
	fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fill.disabled = filled >= rail_cap or home.profile.get("vault", {}).is_empty()
	fill.tooltip_text = "Puts the best-graded stone that fits into each empty socket." if not fill.disabled else ("Every open socket is set." if filled >= rail_cap else "The vault is empty.")
	home.enter(acts, 0.24)
	## The way back, where every page keeps it: the work area's top left (and Escape).
	var way: Array = home.sockets_way()
	var back := DeepUi.way_out(str(way[0]), func() -> void:
		_pick_order = {}
		home.sockets_back(), true, str(way[1]), str(way[2]), false, false)
	back.name = "LoadoutBack"
	work.add_child(back)
	back.position = Vector2(0, 22)
	_vault_picker(home, work, at.work_box, character_key, record, rail_cap)

static func _socket_card(home: Control, parent: Node, index: int, socket_color: String, stone: Dictionary, character_key: String) -> Control:
	## One socket of the loadout as the fight's card: a card to click, drag from and drop on; or,
	## past the sockets the delver has opened, a locked one, the next of them with its price.
	var phone: bool = DeepUi.phone
	var locked: bool = not DeepProfile.fillable_socket(home.profile, character_key, index)
	var chosen: bool = index == home._bench_socket
	var state: String = "locked" if locked else ("empty" if stone.is_empty() else "rest")
	if chosen:
		state = "awake" if not stone.is_empty() else "empty"
	var card := SocketCard.new({"socket": socket_color, "gem": DeepStone.color(stone) if not stone.is_empty() else "", "state": state, "picked": chosen})
	card.name = "Socket_%d" % index
	parent.add_child(card)
	var spot: Control = card.spot
	var box: VBoxContainer = card.words
	## The room inside the card for its words (the desk's card is as narrow as the fight's).
	var inner: float = card.inner_width()
	if locked:
		card.tooltip_text = home.MINE_SOCKET
		var lock := DeepUi.icon(card.middle, "lock", DeepUi.pt(16) if phone else 28.0, DeepUi.MUTED, home.MINE_SOCKET)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_display(DeepUi.fit_label(box, DeepContent.socket_name(socket_color), 12 if phone else 16, DeepUi.DIM, inner))
		if index == DeepProfile.open_sockets(home.profile, character_key):
			var price: int = DeepEconomy.socket_price(home.profile, character_key)
			var buy: Button
			if phone:
				buy = DeepUi.quiet_button(box, "", "", func() -> void: home.buy_socket(character_key), false, 11)
				DeepUi.priced(buy, HomeParts.gold_words(price))
			else:
				## The desk's card is the fight's width: the price alone, on a key that fits it.
				buy = DeepUi.quiet_button(box, "coin", HomeParts.gold_words(price), func() -> void: home.buy_socket(character_key), false, 12)
				for look in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
					var face: StyleBox = buy.get_theme_stylebox(look)
					if face == null:
						continue
					var tight: StyleBox = face.duplicate()
					tight.content_margin_left = 4
					tight.content_margin_right = 4
					buy.add_theme_stylebox_override(look, tight)
			buy.name = "BuySocket"
			buy.custom_minimum_size = Vector2(0, DeepUi.pt(DeepUi.FINGER_LEAST) if phone else 34.0)
			buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if str(home._socket_sure) == character_key:
				## Asked: the price stands lit while the question waits beside the sockets.
				for look in ["font_color", "font_hover_color", "font_focus_color"]:
					buy.add_theme_color_override(look, DeepUi.GOLD_HI)
			buy.disabled = int(home.profile.get("gold", 0)) < price
			home.gold_gate(buy, price)
			buy.tooltip_text = ("Open this socket for good: it is filled from the vault before every run, in every mine." if not buy.disabled
				else "You have %s gold. This socket costs %s." % [HomeParts.gold_words(int(home.profile.get("gold", 0))), HomeParts.gold_words(price)])
			DeepUi.voice(buy, "buy")
			Tips.hold(buy, Callable())
		else:
			DeepUi.name_label(box, "open %d first" % (DeepProfile.open_sockets(home.profile, character_key) + 1), 11 if phone else 13, DeepUi.DIM, inner)
		## A stone dropped on a locked socket is refused out loud, as one of the wrong color is
		## (December 5, 2026): it was let fall with nothing said.
		## Not one of the drop targets a drag lights (`home.wire`): it takes nothing, it only says so.
		var stone_dragged := func(incoming: Variant) -> bool: return incoming is Dictionary and str(incoming.get("kind", "")) == "loadout_stone"
		card.set_drag_forwarding(Callable(), func(_at: Vector2, incoming: Variant) -> bool: return stone_dragged.call(incoming),
			func(_at: Vector2, incoming: Variant) -> void:
				if stone_dragged.call(incoming):
					home.refuse_at(card, "that socket is locked: open it with gold to set a stone in it"))
		return card
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.focus_mode = Control.FOCUS_ALL
	var socket_index: int = index
	var data: Dictionary = {}
	if not stone.is_empty():
		var thumb := StoneCard.mini(card.middle, stone, DeepUi.pt(34) if phone else minf(62.0, inner), DeepStone.name(stone))
		thumb.mouse_filter = Control.MOUSE_FILTER_PASS
		var skill: Dictionary = DeepStone.skill_of(stone)
		var named: Label
		if phone:
			named = _display(DeepUi.label(box, str(skill.get("name", "")), 12, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER))
			named.clip_text = true
			named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			## The desk's card is narrow: a long name steps down, then takes a second line.
			named = _display(DeepUi.name_label(box, str(skill.get("name", "")), 16, DeepUi.PAPER, inner))
		named.name = "StoneName"
		var trigger_row := DeepUi.hbox(box, 0)
		trigger_row.alignment = BoxContainer.ALIGNMENT_CENTER
		## When it fires, the only such line under the stone: light, at the text floor. On the
		## desk's narrow card a long one ("≥10 Pyrite") steps down, and never widens the card.
		var fires: Dictionary = DeepPatterns.describe(skill.get("trigger", {"kind": "always"}), int(DeepStone.effective(stone, {}).cut_step))
		if phone:
			DiceIcons.build(trigger_row, fires, DeepUi.pt(11), DeepUi.MUTED)
		else:
			_fit_fires(trigger_row, fires, inner)
		var remove := DeepUi.icon_button(spot, "cross_out", "", func() -> void: home.set_socket(character_key, socket_index, null, ""), 11, DeepUi.PAPER)
		remove.name = "TakeOut"
		DeepUi.voice(remove, "ui_back")
		remove.tooltip_text = "Take the stone out"
		remove.flat = true
		if phone:
			remove.custom_minimum_size = Vector2(DeepUi.pt(DeepUi.FINGER_LEAST), DeepUi.pt(DeepUi.FINGER_LEAST))
		remove.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		remove.position += Vector2(4, -4) if not phone else Vector2(DeepUi.pt(4), -DeepUi.pt(4))
		data = {"kind": "loadout_stone", "skill": str(stone.get("skill", "")), "from_socket": index}
	else:
		_display(DeepUi.fit_label(box, DeepContent.socket_name(socket_color), 12 if phone else 16, DeepUi.MUTED, inner))
		DeepUi.name_label(box, "pick a stone" if chosen else "empty", 11 if phone else 13, DeepUi.GOLD_HI if chosen else DeepUi.DIM, inner)
	card.tooltip_text = ("Picked: choose a stone for it from the vault. Click again to put it down." if chosen else "Click to pick this socket, then a stone")
	var here: String = str(stone.get("skill", ""))
	home.wire(card, data, func() -> Control: return Thumbs.GemThumb.new(stone, 64),
		func(incoming: Dictionary) -> bool:
			var skill: String = str(incoming.get("skill", ""))
			return str(incoming.get("kind", "")) == "loadout_stone" and skill != here and DeepProfile.rail_refusal(home.profile, character_key, socket_index, skill).is_empty(),
		func(incoming: Dictionary) -> void:
			home.set_socket.call_deferred(character_key, socket_index, str(incoming.skill), "dice_lock"),
		card.ring, socket_refusal(home, character_key, socket_index, here))
	var toggle := func() -> void:
		home._bench_socket = -1 if home._bench_socket == socket_index else socket_index
		DeepAudio.play("ui_tap")
		home._render.call_deferred()
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Tips.held(card):
			toggle.call()
		elif event.is_action_pressed("ui_accept"):
			card.accept_event()
			toggle.call())
	return card

static func _fit_fires(row: HBoxContainer, fires: Dictionary, room: float) -> void:
	## When a stone fires, as large as the card's width lets it stand (16 px down to 12), and cut
	## to the card past that.
	for edge in [16.0, 14.0, 12.0]:
		for old in row.get_children():
			row.remove_child(old)
			old.queue_free()
		var built: Control = DiceIcons.build(row, fires, edge, DeepUi.MUTED)
		if built.get_combined_minimum_size().x <= room:
			return
	var built: Control = row.get_child(0) as Control
	row.remove_child(built)
	var holder := Control.new()
	holder.clip_contents = true
	holder.custom_minimum_size = Vector2(room, built.get_combined_minimum_size().y)
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.tooltip_text = str(fires.get("words", ""))
	row.add_child(holder)
	holder.add_child(built)

static func _birth_card(home: Control, parent: Node, character_key: String, stone: Dictionary) -> Control:
	## The Birthstone at the end of their sockets, as the fight's card: always set; a press hangs
	## their three stones under it to put on another (HomeParts.swap_tile).
	var card := SocketCard.new({"socket": "BIRTHSTONE", "tint": HomeParts.birth_tone(stone), "gem": "", "state": "rest"})
	parent.add_child(card)
	if stone.is_empty():
		return card
	var thumb := StoneCard.mini(card.middle, stone, DeepUi.pt(34) if DeepUi.phone else minf(62.0, card.inner_width()), str(stone.get("name", "")) + "\n" + str(stone.get("text", "")))
	thumb.mouse_filter = Control.MOUSE_FILTER_PASS
	var named: Label
	if DeepUi.phone:
		named = _display(DeepUi.label(card.words, str(stone.get("name", "")), 12, DeepUi.PAPER, HORIZONTAL_ALIGNMENT_CENTER))
		named.clip_text = true
		named.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		named = _display(DeepUi.name_label(card.words, str(stone.get("name", "")), 16, DeepUi.PAPER, card.inner_width()))
	var foot := DeepUi.stat(card.words, "reroll", "Swap", DeepUi.GOLD_HI, 11 if DeepUi.phone else 13, DeepUi.phone_words("Click to change the Birthstone they wear"))
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	return card

class SocketCard extends PanelContainer:
	## A socket on the loadout, drawn as the fight's own card (DockLook.draw_card, QB-Sockets): a
	## hard shadow, an edge in the socket's color, an ink face, and over its top a picture field in
	## the gem's color. `spot` is the field (the stone stands in it); `words` the foot under it.
	## `ring` answers a drag that can land here (`set_ready`), as the fight's socket ring does.
	var look: Dictionary = {}
	var spot: Control = null
	## The middle of the field, where the stone (or a lock) stands.
	var middle: CenterContainer = null
	var words: VBoxContainer = null
	var ring: Control = null
	var _hot: bool = false
	## The desk's card size for the row being laid (`_loadout` sets it before the cards are made).
	static var desk_size: Vector2 = Vector2(100, 206)
	func _init(card_look: Dictionary) -> void:
		look = card_look
		var phone: bool = DeepUi.phone
		custom_minimum_size = Vector2(DeepUi.pt(68), DeepUi.pt(96)) if phone else desk_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		var inset: float = DeepUi.pt(3) if phone else 6.0
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = inset
		empty.content_margin_right = inset + DockLook.CARD_SHADOW
		empty.content_margin_top = inset
		empty.content_margin_bottom = inset + DockLook.CARD_SHADOW
		add_theme_stylebox_override("panel", empty)
		add_theme_stylebox_override("focus", DeepUi.focus_box(0.0, 3.0))
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(column)
		spot = Control.new()
		spot.name = "Spot"
		spot.custom_minimum_size = Vector2(0, DeepUi.pt(42) if phone else 112.0)
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(spot)
		ring = Ready.new(self)
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		spot.add_child(ring)
		middle = CenterContainer.new()
		middle.name = "Middle"
		middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		spot.add_child(middle)
		words = VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_vertical = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(words)
		mouse_entered.connect(func() -> void:
			_hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hot = false
			queue_redraw())
	func inner_width() -> float:
		## The width left for the card's words inside its edges and shadow.
		var wide: float = maxf(size.x, custom_minimum_size.x)
		var inset: float = DeepUi.pt(3) if DeepUi.phone else 6.0
		return maxf(24.0, wide - inset * 2.0 - DockLook.CARD_SHADOW - 6.0)
	func _draw() -> void:
		var face := Rect2(Vector2(3, 3), size - Vector2(6, 6) - Vector2(DockLook.CARD_SHADOW, DockLook.CARD_SHADOW))
		var drawn: Dictionary = look.duplicate()
		drawn["field"] = spot.size.y + (DeepUi.pt(2) if DeepUi.phone else 4.0)
		drawn["hot"] = _hot
		if bool(look.get("ready", false)):
			drawn["state"] = "awake"
		DockLook.draw_card(self, face, drawn)
		if bool(look.get("picked", false)) or bool(look.get("ready", false)):
			DockLook.outline(self, DockLook.cut_rect(face.grow(4.0), 0.0), DeepUi.GOLD_HI, 3.0)
	class Ready extends Control:
		## What a drag lights: the card goes awake while a stone that fits it is held over the page.
		var shown: int = 1
		var _card: Control = null
		func _init(card: Control) -> void:
			_card = card
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		func set_ready(on: bool) -> void:
			if is_instance_valid(_card):
				_card.look["ready"] = on
				_card.queue_redraw()

static func _vault_picker(home: Control, work: Control, box: Rect2, character_key: String, record: Dictionary, rail_cap: int) -> void:
	## The vault to set from, through the stone browser: the heading (and which socket it is for),
	## the browser's tools, the stones a page, and how a stone is set.
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	var tray := VBoxContainer.new()
	tray.name = "LoadoutVault"
	tray.add_theme_constant_override("separation", 10)
	tray.mouse_filter = Control.MOUSE_FILTER_PASS
	work.add_child(tray)
	_place(tray, Rect2(box.position.x, box.position.y, box.size.x, box.size.y))
	var socket_color_now: String = str(sockets[home._bench_socket]) if home._bench_socket >= 0 else ""
	var suffix: String = ""
	if DeepContent.is_rainbow(socket_color_now):
		suffix = ": any stone fits a Rainbow socket"
	elif not socket_color_now.is_empty():
		suffix = ": stones a %s socket shows" % DeepContent.socket_name(socket_color_now)
	var head := DeepUi.small_label(tray, ("From the vault" + suffix) if home._bench_socket < 0 else ("For socket %d%s" % [home._bench_socket + 1, suffix]), DeepUi.GOLD_HI if home._bench_socket >= 0 else DeepUi.DIM, DeepUi.GOLD)
	head.name = "VaultHead"
	StoneBrowser.toolbar(home, tray, "sockets", {"compact": true, "rarity": false})
	## A set stone dragged back here comes out.
	home.wire(tray, {}, Callable(), func(data: Dictionary) -> bool:
		return str(data.get("kind", "")) == "loadout_stone" and int(data.get("from_socket", -1)) >= 0,
		func(data: Dictionary) -> void:
			home.set_socket.call_deferred(character_key, int(data.from_socket), null, "ui_back"))
	## A grid of as many columns as the page counts on (`_grid_shape`): a flowing row took one
	## column more or fewer as the foot's words changed with the picked socket, and a page then
	## ended in a gap (the owner's request, December 2, 2026).
	var above: float = 0.0
	for part in tray.get_children():
		if part is Control and (part as Control).visible:
			above += (part as Control).get_combined_minimum_size().y + 10.0
	var shape: Vector2i = _grid_shape(box, work, above)
	var flow := GridContainer.new()
	flow.name = "LoadoutStones"
	flow.columns = shape.x
	flow.add_theme_constant_override("h_separation", int(PICK_GAP.x))
	flow.add_theme_constant_override("v_separation", int(PICK_GAP.y))
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tray.add_child(flow)
	## Stones that fit the picked socket come first; the rest are dimmed after them.
	var stones: Array = pick_order(home, character_key, StoneBrowser.sorted(home, home.profile.get("vault", {}).values(), "sockets"))
	## A stone the Vault sent ("Socket it") goes first, on the first page.
	if not home._socket_ready.is_empty():
		for at in range(stones.size()):
			if str(stones[at].skill) == home._socket_ready:
				stones.push_front(stones.pop_at(at))
				break
	var foot := DeepUi.hbox(tray, 10)
	foot.name = "VaultFoot"
	if home.profile.get("vault", {}).is_empty():
		DeepUi.label(flow, "The vault is empty: stones found down the mine and kept are set from here.", 15, DeepUi.DIM)
	elif stones.is_empty():
		DeepUi.label(flow, "No kept stone matches.", 15, DeepUi.DIM)
	var against: Dictionary = DeepProfile.owned(home.profile, home.rail_skill(record, home._bench_socket)) if home._bench_socket >= 0 else {}
	for stone in home.paged(foot, "sockets_page", stones, mini(PICK_PAGE, shape.x * shape.y)):
		var chosen_key: String = str(stone.skill)
		var in_rail: bool = false
		for index in range(rail_cap):
			in_rail = in_rail or home.rail_skill(record, index) == chosen_key
		var fits: bool = pick_refusal(home, character_key, chosen_key).is_empty()
		var tile := StoneCard.tile(flow, stone, 70)
		tile.modulate = Color(1, 1, 1, 1.0 if fits else 0.3)
		tile.mouse_default_cursor_shape = Control.CURSOR_DRAG
		if in_rail:
			home.tile_mark(tile, "check", DeepUi.GOOD, "Already set")
		elif chosen_key == home._socket_ready:
			home.tile_mark(tile, "spark", DeepUi.ACCENT, ("From the vault: click it to set it in socket %d" % (home._bench_socket + 1)) if home._bench_socket >= 0 else "From the vault: double-click it to set it")
		mark_opal(home, tile, character_key, chosen_key)
		var shown_stone: Dictionary = stone
		tile.mouse_entered.connect(func() -> void: home.hover_stone(tile, shown_stone, against))
		dress_pick(home, tile, character_key, shown_stone, fits)
		home.wire(tile, {"kind": "loadout_stone", "skill": chosen_key, "from_socket": -1}, func() -> Control: return Thumbs.GemThumb.new(shown_stone, 64), Callable(), Callable())
		## A double-click sets it: in the picked socket, or the first empty one it fits.
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
				return
			if event.pressed and event.double_click:
				if Time.get_ticks_msec() - _set_at_msec < 700:
					return
				var target: int = home._bench_socket if home._bench_socket >= 0 and fits else _empty_fit(home, character_key, chosen_key)
				if target >= 0:
					home.set_socket(character_key, target, chosen_key, "dice_lock")
				else:
					## Said, not swallowed: a greyed stone double-clicked did nothing (November 20, 2026).
					home.refuse_at(tile, set_refusal(home, character_key, chosen_key))
			elif not event.pressed and fits and home._bench_socket >= 0:
				_set_at_msec = Time.get_ticks_msec()
				home.set_socket(character_key, home._bench_socket, chosen_key, "dice_lock"))
		if fits and home._bench_socket >= 0:
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			DeepUi.juice(tile, 1.06)
	## How to set one, at the foot beside the pager.
	DeepUi.gap(foot, 6)
	var how := DeepUi.label(foot, _sockets_how(home), 14, DeepUi.GOLD_HI if home._bench_socket >= 0 else DeepUi.MUTED)
	how.name = "SocketsHow"
	## The foot's words never widen the page past the grid: they are cut to the room left.
	how.clip_text = true
	how.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	how.tooltip_text = how.text
	how.mouse_filter = Control.MOUSE_FILTER_PASS
	var keys := DeepUi.label(foot, "Double-click to set · hold Shift to compare", 13, DeepUi.DIM)
	keys.clip_text = true
	keys.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tray.move_child(foot, tray.get_child_count() - 1)
	home.enter(tray, 0.1)

static func _per_page(box: Rect2, host: Node = null) -> int:
	## As many stones a page as the work area holds below the heading and the tools, in whole rows.
	var shape: Vector2i = _grid_shape(box, host)
	return mini(PICK_PAGE, shape.x * shape.y)

## The grid's gaps between tiles, across and down.
const PICK_GAP := Vector2(10, 8)

static func _grid_shape(box: Rect2, host: Node = null, above: float = -1.0) -> Vector2i:
	## The picker's columns and rows: whole tiles across the work area, and down it below the
	## heading, the tools and the foot. The tile is measured in the tree (`host`): out of it, its
	## plate's margins went uncounted and the page counted on a column more than it holds.
	var probe_parent := Control.new()
	if host != null and host.is_inside_tree():
		host.add_child(probe_parent)
	var stone: Dictionary = DeepStone.make("STRIKE", 4, 2, 2, [], {"source": "vein"}, "picker_probe")
	stone.appraised = true
	var probe := StoneCard.tile(probe_parent, stone, 70)
	## Never under the tile's picture and its plate's own margins.
	var tile: Vector2 = probe.get_combined_minimum_size().max(Vector2(70.0 + 16.0, 0.0))
	if probe_parent.get_parent() != null:
		probe_parent.get_parent().remove_child(probe_parent)
	probe_parent.free()
	## Down: what stands above the grid (measured when the caller knows it), the foot under it
	## (the pager's height), and the gaps between; the page's foot may run into the canvas's
	## bottom margin, as the work area's own foot does.
	var head: float = above if above >= 0.0 else 34.0 + 54.0 + 54.0
	var room := Vector2(box.size.x, box.size.y + 14.0 - head - 10.0 - 34.0)
	var columns: int = maxi(1, int((room.x + PICK_GAP.x) / (tile.x + PICK_GAP.x)))
	var rows: int = maxi(1, int((room.y + PICK_GAP.y) / (tile.y + PICK_GAP.y)))
	return Vector2i(columns, rows)

static func _sockets_how(home: Control) -> String:
	## What to do on the sockets page: how a stone is set, or which socket the next one goes in.
	return "Drag a stone onto a socket, or click a socket then a stone." if home._bench_socket < 0 else "Choose a stone for socket %d." % (home._bench_socket + 1)

static func pick_order(home: Control, character_key: String, stones: Array) -> Array:
	## The picker's stones in the order to lay them out: those that fit the picked socket first,
	## the rest after them. The order is kept once laid out, so setting a stone (or putting the
	## socket down) leaves every other tile where it was; another socket or sort lays it out again.
	var key: String = "%s|%s" % [character_key, str(StoneBrowser.settings(home, "sockets"))]
	var socket: int = int(home._bench_socket)
	if str(_pick_order.get("key", "")) == key and (socket < 0 or socket == int(_pick_order.get("socket", -1))):
		var left: Dictionary = {}
		for stone in stones:
			left[str(stone.skill)] = stone
		var out: Array = []
		for skill in _pick_order.get("order", []):
			if left.has(skill):
				out.append(left[skill])
				left.erase(skill)
		for stone in stones:
			if left.has(str(stone.skill)):
				out.append(stone)
		return out
	if socket >= 0:
		var fits: Array = []
		var rest: Array = []
		for stone in stones:
			if DeepProfile.rail_refusal(home.profile, character_key, socket, str(stone.skill)).is_empty():
				fits.append(stone)
			else:
				rest.append(stone)
		stones = fits + rest
	_pick_order = {"key": key, "socket": socket, "order": stones.map(func(stone: Dictionary) -> String: return str(stone.skill))}
	return stones

static func pick_refusal(home: Control, character_key: String, skill: String) -> String:
	## Why the picker's stone cannot be set: in the picked socket, or with none picked, a second
	## opal or Transcendent (one of either a loadout, owner November 17 and December 1, 2026). "" when it can.
	if home._bench_socket >= 0:
		return DeepProfile.rail_refusal(home.profile, character_key, home._bench_socket, skill)
	return DeepProfile.opal_refusal(home.profile, character_key, -1, skill)

static func mark_opal(home: Control, tile: PanelContainer, character_key: String, skill: String) -> void:
	## A lock on an opal or Transcendent the loadout will not take while another is set, saying why.
	var why: String = DeepProfile.opal_refusal(home.profile, character_key, int(home._bench_socket), skill)
	if not why.is_empty():
		home.tile_mark(tile, "lock", DeepUi.BAD, why.substr(0, 1).to_upper() + why.substr(1))

static func pick_target(home: Control, character_key: String, skill: String, fits: bool) -> int:
	## The socket a click (or the close look's Set) puts this stone in: the picked one if it
	## fits there, else the first empty one it fits; -1 for none.
	return int(home._bench_socket) if home._bench_socket >= 0 and fits else _empty_fit(home, character_key, skill)

static func dress_pick(home: Control, tile: Control, character_key: String, stone: Dictionary, fits: bool) -> void:
	## A picker tile's plate (the stone's own plate: what it does and when it fires) and its close
	## look's "Set in socket N". The plate is on the picture: hovered on a desk, held on a phone
	## (its card's Details is the close look). No comparison with the stone in the socket (K1
	## round 3, November 16, 2026: the owner found it cluttered).
	var thumb: Variant = tile.get_meta("thumb", null)
	if not thumb is Control:
		return
	var skill: String = str(stone.get("skill", ""))
	Tips.attach(thumb, func() -> Control: return pick_plate(home, character_key, stone, fits), {"tone": DeepUi.color(DeepStone.color(stone))})
	var target: int = pick_target(home, character_key, skill, fits)
	if target < 0 or not "inspect_opts" in thumb:
		return
	var record: Dictionary = home.profile.characters.get(character_key, {})
	if home.rail_skill(record, target) == skill:
		return
	thumb.inspect_opts = {"act": {"glyph": "gem", "label": "Set in socket %d" % (target + 1),
		"tip": "Sets it in socket %d of %s's loadout." % [target + 1, str(DeepContent.character(character_key).get("name", character_key))],
		"call": func() -> void: home.set_socket(character_key, target, skill, "dice_lock")}}

static func pick_plate(home: Control, character_key: String, stone: Dictionary, fits: bool) -> Control:
	## The picker's plate: the plain plate of the stone (its trigger, what it does, its weight),
	## and on a desk the footer saying what a click does.
	if not bool(stone.get("appraised", false)):
		return null
	var box: Control = Plates.gem(stone, {}, [], {}, [])
	## Why it cannot go (a second opal or Transcendent, another socket's color), on the plate in both layouts:
	## hovered on a desk, held on a phone.
	var why: String = pick_refusal(home, character_key, str(stone.get("skill", "")))
	if not why.is_empty():
		DeepUi.wrap(box, why.substr(0, 1).to_upper() + why.substr(1) + ".", 11, DeepUi.BAD).name = "PickRefusal"
		return box
	if not DeepUi.phone:
		var target: int = pick_target(home, character_key, str(stone.get("skill", "")), fits)
		var how: String = ("Click to set it in socket %d" % (target + 1)) if home._bench_socket >= 0 and fits else "Double-click to set"
		Plates.footer(box, how + " · Right-click · everything")
	return box

static func socket_refusal(home: Control, character_key: String, index: int, here: String) -> Callable:
	## Why a stone dragged onto a socket is not set there (another color, a second opal or Transcendent), for
	## `home.wire` to say out loud; "" for what is not a stone of the vault (November 20, 2026).
	return func(incoming: Dictionary) -> String:
		var skill: String = str(incoming.get("skill", ""))
		if str(incoming.get("kind", "")) != "loadout_stone" or skill == here:
			return ""
		return DeepProfile.rail_refusal(home.profile, character_key, index, skill)

static func set_refusal(home: Control, character_key: String, skill: String) -> String:
	## Why a press on a picker's stone set nothing: the picked socket's own reason, or with none
	## picked, that no open, empty socket takes it (November 20, 2026).
	var why: String = pick_refusal(home, character_key, skill)
	if not why.is_empty():
		return why
	var record: Dictionary = home.profile.characters.get(character_key, {})
	var shows: Array = []
	var reasons: Array = []
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	for index in range(sockets.size()):
		if DeepProfile.fillable_socket(home.profile, character_key, index) and home.rail_skill(record, index).is_empty():
			shows.append(DeepContent.socket_name(str(sockets[index])).to_lower())
			reasons.append(DeepProfile.rail_refusal(home.profile, character_key, index, skill))
	if reasons.is_empty():
		return "every open socket is full: pick one to change its stone"
	## One empty socket says its own reason, as its plate does; several, the colors they show.
	var other: Array = reasons.filter(func(r: Variant) -> bool: return not str(r).begins_with("that socket shows"))
	if reasons.size() == 1 or not other.is_empty():
		return str(reasons[0]) if other.is_empty() else str(other[0])
	return "no empty socket shows this stone's color: they show %s" % ", ".join(shows)

static func _empty_fit(home: Control, character_key: String, skill: String) -> int:
	## The first open, empty socket a stone fits, or -1.
	var record: Dictionary = home.profile.characters.get(character_key, {})
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	for index in range(sockets.size()):
		if DeepProfile.fillable_socket(home.profile, character_key, index) and home.rail_skill(record, index).is_empty() and DeepProfile.rail_refusal(home.profile, character_key, index, skill).is_empty():
			return index
	return -1

static func fill_empty(home: Control, character_key: String) -> void:
	## Every empty open socket gets the best-graded stone that fits it and is not set already.
	var record: Dictionary = home.profile.characters.get(character_key, {})
	var sockets: Array = DeepContent.character(character_key).get("sockets", [])
	var best: Array = home.profile.get("vault", {}).values()
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(DeepStone.grade(a).score) > int(DeepStone.grade(b).score))
	var changed: bool = false
	## Colored sockets first, so a stone that only fits one of them is not spent on an any-color one.
	var order: Array = range(sockets.size())
	order.sort_custom(func(a: int, b: int) -> bool: return (not DeepContent.is_rainbow(str(sockets[a]))) and DeepContent.is_rainbow(str(sockets[b])))
	for index in order:
		if not DeepProfile.fillable_socket(home.profile, character_key, index) or not home.rail_skill(record, index).is_empty():
			continue
		for stone in best:
			var skill: String = str(stone.get("skill", ""))
			if record.get("rail", []).has(skill):
				continue
			if DeepProfile.set_rail(home.profile, character_key, index, skill).is_empty():
				changed = true
				break
	if changed:
		DeepAudio.play("dice_lock", {"volume": 0.8})
		home._bench_socket = -1
		home.profile_changed.emit()
		return
	## Nothing set: said, in the wrong-color drop's voice, where the press used to do nothing
	## (December 5, 2026).
	var shows: Array = []
	var empty: int = 0
	for index in range(sockets.size()):
		if DeepProfile.fillable_socket(home.profile, character_key, index) and home.rail_skill(record, index).is_empty():
			empty += 1
			var named: String = DeepContent.socket_name(str(sockets[index])).to_lower()
			if not shows.has(named):
				shows.append(named)
	if empty > 0:
		home.refuse_at(home.find_child("FillEmpty", true, false) as Control, "no stone left in the vault fits an empty socket: %s %s" % ["it shows" if empty == 1 else "they show", ", ".join(shows)])
