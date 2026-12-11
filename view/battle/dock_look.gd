extends RefCounted
## The Poster look of the dock (the owner's hotbar J1 with his changes, November 27, 2026):
## the tokens the mockups were drawn in, and the drawn pieces the dock is made of: the socket
## card, the leaning plate (a StyleBox) and the lozenge a socket's number stands on (the health
## bar is the kit's, DeepUi.HealthBar). Both docks wear it (the fight's, view/battle/battle_screen.gd, and the run's,
## view/run/run_dock.gd), and the chips (effect_chips.gd) and seat tabs are dressed from it.
## The kit (DeepUi) is to carry these once its own pieces land; until then they live here.

# --- tokens (the mockups' TOKENS block) -----------------------------------------------------------

const INK := Color("0a0d18")
const INK_DEEP := Color("05070e")
const SLATE := Color("131a2c")
const SLATE_HI := Color("1b2440")
const LINE := Color("2c3858")
const PAPER := Color("e8edf9")
const MUTED := Color("aab4d0")
const DIM := Color("8a96b6")
const GOLD := Color("e2b23a")
const GOLD_HI := Color("ffd76a")
const GOLD_LO := Color("c79a34")
const GOLD_SHADOW := Color("8f6a1c")
const GO := Color("3fb56b")
const GO_HI := Color("6fe3b0")
const GO_LO := Color("33a05d")
const GO_SHADOW := Color("1d6e40")
const DANGER := Color("ff7a6b")
const HP_FILL := Color("6fe3b0")
const HP_TRACK := Color("10231c")
const POISON := Color("b58cff")
const BLOCK := Color("6aa8ff")
const BLOCK_HI := Color("a9caff")
const STUN := Color("ffe27a")
const TRAIT := Color("c8a8ff")
const EMBER := Color("ffb35a")
const RANK := Color("6fe3b0")
const RES_GREY := Color("59658a")
const RES_LAV := Color("e4cdff")
const FIRE: Array = [Color("ffd76a"), Color("ff9a3c"), Color("ff5a4a")]
const SEATS: Array = [Color("f0b44c"), Color("5fb8ff"), Color("6fdc8c"), Color("e07ad6")]
const SEAT_DOWN := Color("6b7390")
const VOID_DEEP := Color("060914")
const VOID_FIELD := Color("111a3a")
const VOID_HI := Color("b9d2ff")
const VOID_STAR := Color("dfe8ff")

## A gem color's tones on a card: light, base, dark, its hard shadow, and its bright words.
const GEM_TONES: Dictionary = {
	"RED": [Color("f2666e"), Color("e4515b"), Color("d3434f"), Color("a82e3d"), Color("ff9aa0")],
	"BLUE": [Color("5a9dff"), Color("3f8cff"), Color("2f76e6"), Color("1f4fa8"), Color("9cc2ff")],
	"GREEN": [Color("57c97f"), Color("3fb56b"), Color("33a05d"), Color("1d6e40"), Color("6fe3b0")],
	"VIOLET": [Color("a679f6"), Color("8f5bf0"), Color("7643dc"), Color("4c27a0"), Color("cbb0ff")],
	"WHITE": [Color("e3e8f4"), Color("c3cbe0"), Color("aeb8d2"), Color("5d6888"), Color("f4f7ff")],
	"OPAL": [Color("f4f1fb"), Color("dcd6ef"), Color("bfb5dd"), Color("6c6390"), Color("efe9ff")],
	"GOLD": [Color("ffd76a"), Color("e2b23a"), Color("c79a34"), Color("8f6a1c"), Color("ffd76a")],
}
## A Rainbow socket's edge, left to right.
const RAINBOW: Array = [Color("e4515b"), Color("e2b23a"), Color("3fb56b"), Color("3f8cff"), Color("8f5bf0"), Color("c3cbe0")]

static func tones(of: Variant) -> Array:
	## [light, base, dark, shadow, bright] for a gem color key, or worked out from any Color
	## (a delver's tint, a Birthstone's).
	if of is String and GEM_TONES.has(of):
		return GEM_TONES[of]
	var base: Color = of if of is Color else DeepUi.color(str(of))
	return [base.lightened(0.16), base, base.darkened(0.1), base.darkened(0.42), base.lightened(0.45)]

static func gem_key(stone: Variant) -> String:
	## The color key a stone's card is drawn in ("" for none).
	if not stone is Dictionary:
		return ""
	return DeepStone.color(stone)

static func socket_edges(socket: String) -> Array:
	## The colors a socket's edge is drawn in, left to right: every color for a Rainbow, two for
	## a two-tone pair, one for a plain socket.
	if socket == "BIRTHSTONE":
		return [GOLD_HI]
	if DeepContent.is_rainbow(socket):
		return RAINBOW
	var out: Array = []
	for key in DeepContent.socket_colors(socket):
		out.append(tones(str(key))[0])
	return out if not out.is_empty() else [LINE]

# --- drawing helpers ------------------------------------------------------------------------------

static func lean_quad(rect: Rect2, lean: float) -> PackedVector2Array:
	## A box whose ends lean (its top set right of its foot by `lean`), inside `rect`.
	return PackedVector2Array([Vector2(rect.position.x + lean, rect.position.y), Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x - lean, rect.end.y), Vector2(rect.position.x, rect.end.y)])

static func cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	## A box with its four corners cut.
	var c: float = minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	return PackedVector2Array([Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c),
		Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), Vector2(p.x, p.y + c)])

static func dots(item: CanvasItem, points: PackedVector2Array, alpha: float = 1.0) -> void:
	## Halftone dots over a shape (the kit's tile; the item must repeat its textures).
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for point in points:
		uvs.append(point / 16.0)
		colors.append(Color(1, 1, 1, alpha))
	item.draw_polygon(points, colors, uvs, DeepUi.halftone())

static func outline(item: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	item.draw_polyline(closed, color, width, true)

static func shifted(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(point + by)
	return out

static func set_ink(node: Control, item: StringName, tone: Color) -> void:
	## A color override set only where it differs (December 5, 2026). Set again to what it already
	## is, a control is still told its theme changed: it shapes its words again and has its row
	## laid out again once the frame's script is done, and a fight did that to every name and
	## number on the dock with every step it played.
	if not node.has_theme_color_override(item) or node.get_theme_color(item) != tone:
		node.add_theme_color_override(item, tone)

static func grown(rect: Rect2, by: float) -> Rect2:
	return Rect2(rect.position - Vector2(by, by), rect.size + Vector2(by, by) * 2.0)

# --- the socket card --------------------------------------------------------------------------------

## How far a card's face is cut at its top-right corner, where its number badge sits.
const CARD_SHADOW: float = 4.0
const CARD_SHADOW_AWAKE: float = 6.0
## The share of the card's picture field its slanted foot drops at the left.
const FIELD_SLANT: float = 0.18

static func draw_card(item: CanvasItem, rect: Rect2, look: Dictionary) -> void:
	## One socket card (QB-Sockets): a hard shadow, an edge in the socket's color (every color for
	## a Rainbow, two halves for a pair, a double gold edge for the Birthstone), an ink face, and
	## over its top a picture field in the gem's color with halftone dots and a slanted foot.
	## `look`: socket (String), gem (color key or ""), tint (Color, a Birthstone's), field (the
	## field's height), state ("awake", "asleep", "rest", "empty", "locked", "hollow"),
	## unlit, spent, hot (pointer on it), dim (a gem the hand leaves dark).
	var socket: String = str(look.get("socket", DeepContent.SOCKET_RAINBOW))
	var gem: String = str(look.get("gem", ""))
	var state: String = str(look.get("state", "rest"))
	var birth: bool = socket == "BIRTHSTONE"
	var awake: bool = state == "awake"
	var asleep: bool = state == "asleep"
	var tint: Color = look.get("tint", Color(0, 0, 0, 0))
	var gem_tones: Array = tones(tint) if birth and tint.a > 0.0 else (tones(gem) if not gem.is_empty() else [SLATE, SLATE, SLATE, INK_DEEP, MUTED])
	var rim_alpha: float = 1.0
	if asleep:
		rim_alpha = 0.42
	elif bool(look.get("unlit", false)):
		rim_alpha = 0.55
	elif state == "empty":
		rim_alpha = 0.7
	## The shadow: ink at rest, the gem's own dark tone once it is awake.
	var depth: float = CARD_SHADOW_AWAKE if awake else CARD_SHADOW
	var shadow: Color = gem_tones[3] if awake and not gem.is_empty() else INK_DEEP
	if birth:
		## The Birthstone: a double edge of gold round its own color, a deep shadow.
		item.draw_rect(Rect2(rect.position + Vector2(depth, depth) - Vector2(5, 5), rect.size + Vector2(10, 10)), shadow)
		item.draw_rect(grown(rect, 5.0), GOLD_LO)
		item.draw_rect(grown(rect, 3.0), INK)
	else:
		item.draw_rect(Rect2(rect.position + Vector2(depth, depth), rect.size), shadow)
	## The edge, 3 px round the face.
	var edge: Rect2 = grown(rect, 3.0) if birth else rect
	var edges: Array = [GOLD_HI] if birth else socket_edges(socket)
	if state == "locked":
		edges = [LINE]
	_edge(item, edge, edges, rim_alpha)
	var face: Rect2 = edge.grow(-3.0)
	item.draw_rect(face, INK)
	## The picture field over the top of the face.
	var field_h: float = clampf(float(look.get("field", face.size.y * 0.55)), 8.0, face.size.y)
	var top: Rect2 = Rect2(face.position + Vector2(1, 1), Vector2(face.size.x - 2.0, field_h))
	var field := PackedVector2Array([top.position, Vector2(top.end.x, top.position.y), Vector2(top.end.x, top.end.y - top.size.y * FIELD_SLANT), Vector2(top.position.x, top.end.y)])
	var fill: Color = gem_tones[1]
	match state:
		"empty":
			fill = SLATE
		"locked":
			fill = SLATE
		"hollow":
			fill = VOID_FIELD
	if asleep or bool(look.get("dim", false)):
		## Drained and sunk: the gem's color barely there.
		var grey: float = fill.get_luminance()
		fill = Color(grey, grey, grey).lerp(fill, 0.18).darkened(0.58)
	elif birth and state != "awake":
		fill = fill.darkened(0.3).lerp(Color(fill.get_luminance(), fill.get_luminance(), fill.get_luminance()), 0.4)
	item.draw_colored_polygon(field, fill)
	if state == "locked":
		## Hatched slate and ink.
		var x: float = top.position.x - top.size.y
		while x < top.end.x:
			item.draw_line(Vector2(maxf(x, top.position.x), top.position.y + maxf(0.0, top.position.x - x)), Vector2(minf(x + top.size.y, top.end.x), top.end.y - maxf(0.0, x + top.size.y - top.end.x)), INK, 6.0)
			x += 14.0
	elif state == "hollow":
		## The Void's field: a few still stars.
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for k in range(9):
			var at := Vector2(rng.randf_range(top.position.x + 4, top.end.x - 4), rng.randf_range(top.position.y + 4, top.end.y - 10))
			item.draw_circle(at, rng.randf_range(0.6, 1.3), Color(VOID_STAR, 0.7))
	elif state != "empty":
		dots(item, field, 1.0)
	if bool(look.get("hot", false)):
		item.draw_rect(face, Color(1, 1, 1, 0.06))
	if bool(look.get("spent", false)):
		## Fired: an ember round its edge.
		outline(item, cut_rect(grown(edge, 2.0), 0.0), EMBER, 3.0)
	if bool(look.get("focus", false)):
		## A key or a pad is on it: the paper focus ring.
		outline(item, cut_rect(grown(edge, 5.0), 0.0), PAPER, 3.0)
	if bool(look.get("unlit", false)):
		## Unlit: a tab at its foot says so (it fires, but rings no Resonance here).
		_foot_tab(item, rect, "Unlit", bool(look.get("two_line", false)))

static func _foot_tab(item: CanvasItem, rect: Rect2, words: String, hang: bool = false) -> void:
	var font: Font = DeepUi.bold_font()
	var px: int = DeepUi.readable(11 if DeepUi.phone else 12)
	var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + (DeepUi.pt(8) if DeepUi.phone else 14.0)
	var tall: float = float(px) + (DeepUi.pt(3) if DeepUi.phone else 5.0)
	## Inside the card's foot, on the phone too (the owner's F-P2 A, December 10, 2026: it hung
	## under the card across its edge, over the empty ink of the foot); hanging under it only
	## where the phone's trigger took two lines and fills the foot.
	var mid_y: float = rect.end.y + tall * 0.3 if DeepUi.phone and hang else rect.end.y - tall * 0.5 - (DeepUi.pt(2) if DeepUi.phone else 4.0)
	var box := Rect2(Vector2(rect.get_center().x - wide * 0.5, mid_y - tall * 0.5), Vector2(wide, tall))
	var capsule := StyleBoxFlat.new()
	capsule.bg_color = Color(INK, 0.95)
	capsule.border_color = DIM
	capsule.set_border_width_all(1)
	capsule.set_corner_radius_all(int(tall * 0.5))
	item.draw_style_box(capsule, box)
	item.draw_string(font, Vector2(box.position.x + (wide - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5, box.position.y + (tall + font.get_ascent(px) - font.get_descent(px)) * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, MUTED)

static func _edge(item: CanvasItem, rect: Rect2, colors: Array, alpha: float) -> void:
	## The card's edge: one color, two halves, or the wheel blended left to right.
	if colors.size() <= 1:
		item.draw_rect(rect, Color(colors[0] if not colors.is_empty() else LINE, alpha))
		return
	if colors.size() == 2:
		var half: float = rect.size.x * 0.5
		item.draw_rect(Rect2(rect.position, Vector2(half, rect.size.y)), Color(colors[0], alpha))
		item.draw_rect(Rect2(rect.position + Vector2(half, 0), Vector2(rect.size.x - half, rect.size.y)), Color(colors[1], alpha))
		return
	var steps: int = colors.size() - 1
	for index in range(steps):
		var a: float = rect.position.x + rect.size.x * float(index) / float(steps)
		var b: float = rect.position.x + rect.size.x * float(index + 1) / float(steps)
		var here: Color = Color(colors[index], alpha)
		var next: Color = Color(colors[index + 1], alpha)
		item.draw_polygon(PackedVector2Array([Vector2(a, rect.position.y), Vector2(b, rect.position.y), Vector2(b, rect.end.y), Vector2(a, rect.end.y)]),
			PackedColorArray([here, next, next, here]))

# --- a leaning plate, as a StyleBox -------------------------------------------------------------------

class LeanBox extends StyleBox:
	## A flat fill whose ends lean (its top set right of its foot), an optional hard shadow set
	## down and right, an optional edge. Chips, badges, tabs and the dock's buttons wear it.
	@export var fill: Color = INK
	@export var lean: float = 5.0
	@export var shadow: Color = Color(0, 0, 0, 0)
	@export var depth: float = 0.0
	@export var line: Color = Color(0, 0, 0, 0)
	@export var line_width: float = 2.0
	## Lean the left end only (a tab standing against the screen's edge leans its right end only).
	@export var lean_left: bool = true
	@export var lean_right: bool = true
	## Where the face is drawn, for a press that sinks it onto its shadow.
	@export var face: Vector2 = Vector2.ZERO
	## A lighter share at its left end (the green button's).
	@export var sheen: Color = Color(0, 0, 0, 0)
	@export var sheen_share: float = 0.4

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position + face, rect.size)
		## A box narrower than its lean (laid out at nothing for its first frame) would cross itself
		## and fail to draw, logging an error (the owner's workshop review B2): the lean is held to
		## what the box can carry, and a box with no area draws nothing.
		if r.size.x < 1.0 or r.size.y < 1.0:
			return
		var most: float = maxf(0.0, (r.size.x - 1.0) / (2.0 if lean_left and lean_right else 1.0))
		var left: float = minf(lean, most) if lean_left else 0.0
		var right: float = minf(lean, most) if lean_right else 0.0
		var points := PackedVector2Array([Vector2(r.position.x + left, r.position.y), Vector2(r.end.x, r.position.y),
			Vector2(r.end.x - right, r.end.y), Vector2(r.position.x, r.end.y)])
		if shadow.a > 0.0 and depth > 0.0:
			var under := PackedVector2Array()
			for point in points:
				under.append(point + Vector2(depth, depth) - face)
			RenderingServer.canvas_item_add_polygon(to_canvas_item, under, PackedColorArray([shadow]))
		RenderingServer.canvas_item_add_polygon(to_canvas_item, points, PackedColorArray([fill]))
		if sheen.a > 0.0 and r.size.x * sheen_share > left + 1.0:
			var split: float = r.position.x + r.size.x * sheen_share
			RenderingServer.canvas_item_add_polygon(to_canvas_item, PackedVector2Array([points[0], Vector2(split + left * 0.5, r.position.y),
				Vector2(split - left * 0.5, r.end.y), points[3]]), PackedColorArray([sheen]))
		if line.a > 0.0 and line_width > 0.0:
			var closed := PackedVector2Array(points)
			closed.append(points[0])
			RenderingServer.canvas_item_add_polyline(to_canvas_item, closed, PackedColorArray([line]), line_width, true)

static func lean_box(fill: Color, lean: float = 5.0, pad_x: float = 8.0, pad_y: float = 2.0, shadow: Color = Color(0, 0, 0, 0), depth: float = 0.0) -> LeanBox:
	var box := LeanBox.new()
	box.fill = fill
	box.lean = lean
	box.shadow = shadow
	box.depth = depth
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

const BUTTON_STATES: Array = ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]

static func dress_go(b: Button, lean: float = 11.0, depth: float = 7.0) -> void:
	## The fight's one green action (Lock in): a leaning green plate with a lighter left share and
	## a hard green shadow; the pointer lifts its face, a press sinks it onto its shadow; a button
	## that cannot be pressed goes slate with dim words. The display face in capitals.
	var lift: float = DeepUi.pt(1.5) if DeepUi.phone else 3.0
	for state in BUTTON_STATES:
		var box := LeanBox.new()
		box.lean = lean
		box.content_margin_left = lean + 8.0
		box.content_margin_right = lean + 8.0
		box.content_margin_top = 4.0
		box.content_margin_bottom = 4.0
		match state:
			"normal":
				box.fill = GO
				box.sheen = GO_HI.lerp(GO, 0.35)
				box.shadow = GO_SHADOW
				box.depth = depth
			"hover", "hover_pressed":
				box.fill = GO.lightened(0.08)
				box.sheen = GO_HI
				box.shadow = GO_SHADOW
				box.depth = depth + lift
				box.face = Vector2(0, -lift)
			"pressed":
				box.fill = GO_LO
				box.sheen = GO
				box.shadow = GO_SHADOW
				box.depth = depth * 0.35
				box.face = Vector2(depth * 0.5, depth * 0.5)
			"disabled":
				box.fill = SLATE_HI
				box.shadow = INK_DEEP
				box.depth = depth * 0.6
			"focus":
				box.fill = Color(0, 0, 0, 0)
				box.line = PAPER
				box.line_width = 3.0
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_color_override("icon_normal_color", INK)
	b.add_theme_color_override("icon_hover_color", INK)
	b.add_theme_color_override("icon_pressed_color", INK)
	b.add_theme_color_override("icon_focus_color", INK)
	b.add_theme_color_override("icon_disabled_color", DIM)
	b.add_theme_font_override("font", DeepUi.display_font())

static func dress_quiet(b: Button, lean: float = 8.0, depth: float = 5.0) -> void:
	## The dock's secondary button (Reroll, Turn over): a slate plate with a hard ink shadow,
	## bold paper words; the pointer lifts it a shade lighter, a press sinks it.
	var lift: float = DeepUi.pt(1.5) if DeepUi.phone else 3.0
	for state in BUTTON_STATES:
		var box := LeanBox.new()
		box.lean = lean
		box.content_margin_left = lean + 8.0
		box.content_margin_right = lean + 8.0
		box.content_margin_top = 4.0
		box.content_margin_bottom = 4.0
		box.shadow = INK_DEEP
		box.depth = depth
		match state:
			"normal":
				box.fill = SLATE_HI
			"hover", "hover_pressed":
				box.fill = LINE
				box.depth = depth + lift
				box.face = Vector2(0, -lift)
			"pressed":
				box.fill = SLATE
				box.depth = depth * 0.35
				box.face = Vector2(depth * 0.5, depth * 0.5)
			"disabled":
				box.fill = SLATE
				box.depth = depth * 0.6
			"focus":
				box.fill = Color(0, 0, 0, 0)
				box.shadow = Color(0, 0, 0, 0)
				box.line = PAPER
				box.line_width = 3.0
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_color_override("font_pressed_color", PAPER)
	b.add_theme_color_override("font_focus_color", PAPER)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_font_override("font", DeepUi.bold_font())

static func key_cap(b: Control, key: String) -> PanelContainer:
	## The keyboard key that presses a button, as a small keycap on its foot at the right end
	## (the owner's I-P2 B, December 10, 2026: a button whose word says what it does wears no
	## plate, its key on it instead). The desk only: a phone has no keys, so none is made there.
	## Named "KeyCap"; it takes no pointer, and stands half out under the button's foot edge,
	## in the dock's foot, clear of the dice over the buttons.
	if DeepUi.phone:
		return null
	var cap := PanelContainer.new()
	cap.name = "KeyCap"
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = DIM
	box.set_border_width_all(1)
	box.border_width_bottom = 2
	box.set_corner_radius_all(4)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 1.0
	cap.add_theme_stylebox_override("panel", box)
	var said := DeepUi.label(cap, key, 12, MUTED)
	said.add_theme_font_override("font", DeepUi.bold_font())
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.z_index = 1
	b.add_child(cap)
	var lay := func() -> void:
		if not is_instance_valid(cap):
			return
		cap.reset_size()
		## Right of the middle of the foot, in from the button's leaning right end.
		cap.position = Vector2(b.size.x - cap.size.x - 22.0, b.size.y - cap.size.y * 0.5).round()
	b.resized.connect(lay)
	cap.resized.connect(lay)
	lay.call()
	return cap

class Lozenge extends StyleBox:
	## The number badge a socket card wears at its top-right corner: an ink lozenge (pointed
	## ends) with a lighter lozenge of the gem's tone inside it.
	@export var fill: Color = INK
	@export var inner: Color = SLATE_HI
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var h: float = rect.size.y
		if rect.size.x < 2.0 or h < 2.0:
			return
		var p: float = minf(h * 0.34, rect.size.x * 0.3)
		var pts := PackedVector2Array([Vector2(rect.position.x + p, rect.position.y), Vector2(rect.end.x - p, rect.position.y), Vector2(rect.end.x, rect.position.y + h * 0.5),
			Vector2(rect.end.x - p, rect.end.y), Vector2(rect.position.x + p, rect.end.y), Vector2(rect.position.x, rect.position.y + h * 0.5)])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, pts, PackedColorArray([fill]))
		var inset: float = maxf(2.0, h * 0.09)
		var r := rect.grow(-inset)
		var q: float = maxf(0.0, p - inset * 0.6)
		var inner_pts := PackedVector2Array([Vector2(r.position.x + q, r.position.y), Vector2(r.end.x - q, r.position.y), Vector2(r.end.x, r.position.y + r.size.y * 0.5),
			Vector2(r.end.x - q, r.end.y), Vector2(r.position.x + q, r.end.y), Vector2(r.position.x, r.position.y + r.size.y * 0.5)])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, inner_pts, PackedColorArray([inner]))

static func lozenge(fill: Color, inner: Color, pad_x: float, pad_y: float) -> Lozenge:
	var box := Lozenge.new()
	box.fill = fill
	box.inner = inner
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

