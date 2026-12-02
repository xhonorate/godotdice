extends Control
## A delver's health bar (the owner's hotbar round 3, December 1, 2026): one leaning bar with
## everything on it. Health is green on an ink track, coral and throbbing at a quarter or less.
## Block is a pale blue stretch that continues the bar right after the health (over the empty
## track while health is missing); when health and block together pass full health the whole bar
## rescales so the two fill it, its width never changing. What the turn's end will take is
## hatched at the end of the health: Poison in violet, Burn in ember. Regeneration is a striped
## pale stretch ahead of the health, a blow or a price being counted a flashing one at its end,
## and a ghost of what was just lost trails the fill.
##
## The lines (League of Legends' way of keeping a huge bar readable): a line stands at the
## smallest step of 10, 20, 50, 100, 200, 500, 1,000 ... that leaves `MOST_LINES` or fewer across
## the bar, and every power of ten above that step is drawn heavy and the bar's full height. So
## 80 health has a line every 10, 340 one every 20, 1,550 one every 100, 15,400 one every 1,000. Health and block
## share the scale, so the lines tighten as block pushes past full health.
##
## No number is written on the bar: the slab's pills say them (`vitals_ring.gd`). `slant` is how
## far the bar's top stands right of its foot for each pixel of height, so it leans with the
## slab it stands on.

const DockLook = preload("res://view/battle/dock_look.gd")
const ScreenFx = preload("res://view/battle/screen_fx.gd")

const MOST_LINES: int = 20
const STEPS: Array = [1, 2, 5]
const BURN_HI := Color("ffb35a")
const BURN_LO := Color("ff5a4a")
const REGEN := Color("b8f5d8")

## How far the top leans right of the foot, a share of the height.
var slant: float = 0.16:
	set(value):
		slant = value
		queue_redraw()
## The party plate's small bar: thinner edges and lines, no hard shadow.
var small: bool = false
var hp: int = 0
var most: int = 1
var block: int = 0
var poison: int = 0
var burn: int = 0
var regen: int = 0
## What a blow or a price being counted would take, in health: a pulsing stretch at the end.
var preview: int = 0:
	set(value):
		preview = maxi(0, value)
		_wake()
## The preview's color: a blow's red, or paper for a price the player is choosing to pay.
var preview_tone: Color = Color(1.0, 0.35, 0.3)
## A quarter health or less on a slab (the owner's hotbar review J1): a coral frame round the bar.
var alarm: bool = false:
	set(value):
		if alarm != value:
			alarm = value
			queue_redraw()
## The hard shadow under the bar (the slab's shade); none on a small bar.
var shadow: Color = DockLook.INK_DEEP:
	set(value):
		shadow = value
		queue_redraw()

var _shown_hp: float = -1.0
var _shown_block: float = 0.0
var _shown_total: float = 1.0
var _ghost: float = 0.0
var _ghost_wait: float = 0.0
var _clock: float = 0.0
var _flare: float = 0.0

func _init(height: float = 38.0, is_small: bool = false) -> void:
	small = is_small
	custom_minimum_size = Vector2(40, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

static func line_steps(total: int) -> Vector2i:
	## [the step a line stands at, the step drawn heavy] for a bar showing `total`.
	var step: int = 10
	var scale: int = 10
	var found: bool = false
	while not found and scale < 1000000000000:
		for mult in STEPS:
			step = scale * int(mult)
			if float(total) / float(step) <= float(MOST_LINES):
				found = true
				break
		if not found:
			scale *= 10
	var heavy: int = 10
	while heavy < step * 2:
		heavy *= 10
	return Vector2i(step, heavy)

func total() -> int:
	## What the bar's width stands for: full health, or health and block together when more.
	return maxi(most, hp + block)

func low() -> bool:
	return hp * 4 <= most and hp > 0

func set_state(new_hp: int, new_most: int, new_block: int = 0, new_poison: int = 0, new_burn: int = 0, new_regen: int = 0) -> void:
	var was_hp: int = hp
	var was_block: int = block
	most = maxi(1, new_most)
	hp = clampi(new_hp, 0, maxi(most, new_hp))
	block = maxi(0, new_block)
	poison = maxi(0, new_poison)
	burn = maxi(0, new_burn)
	regen = maxi(0, new_regen)
	if _shown_hp < 0.0 or not is_inside_tree() or DeepUi.headless():
		_shown_hp = float(hp)
		_shown_block = float(block)
		_shown_total = float(total())
		_ghost = _shown_hp
	else:
		if hp < was_hp and _ghost < _shown_hp:
			_ghost = _shown_hp
			_ghost_wait = 0.0
		if block > was_block:
			_flare = 1.0
	_wake()

func _wake() -> void:
	queue_redraw()
	if is_inside_tree() and not DeepUi.headless():
		set_process(true)

func _process(delta: float) -> void:
	var settled: bool = true
	_clock += delta
	var goal_total: float = float(total())
	for pair in [["_shown_hp", float(hp)], ["_shown_block", float(block)], ["_shown_total", goal_total]]:
		var now: float = float(get(pair[0]))
		var goal: float = float(pair[1])
		if not is_equal_approx(now, goal):
			## A fifth of the bar a second at the least, faster the further there is to go.
			var speed: float = maxf(goal_total * 0.3, absf(goal - now) * 7.0)
			set(pair[0], move_toward(now, goal, speed * delta))
			settled = false
	if _ghost > _shown_hp:
		_ghost_wait += delta
		if _ghost_wait > 0.35:
			_ghost = move_toward(_ghost, _shown_hp, goal_total * 0.55 * delta)
		settled = false
	else:
		_ghost = _shown_hp
	if _flare > 0.0:
		_flare = maxf(0.0, _flare - delta * 2.4)
		settled = false
	if low() or preview > 0:
		settled = false
	queue_redraw()
	if settled:
		set_process(false)

func _quad(rect: Rect2, a: float, b: float, color: Color) -> void:
	## The stretch of the leaning `rect` from share `a` to share `b` of its width.
	if b - a <= 0.0005 or color.a <= 0.0:
		return
	var lean: float = rect.size.y * slant
	var w: float = rect.size.x - lean
	var x0: float = rect.position.x + w * clampf(a, 0.0, 1.0)
	var x1: float = rect.position.x + w * clampf(b, 0.0, 1.0)
	if x1 - x0 < 0.4:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + lean, rect.position.y), Vector2(x1 + lean, rect.position.y), Vector2(x1, rect.end.y), Vector2(x0, rect.end.y)]), color)

func _hatch(rect: Rect2, a: float, b: float, base: Color, stripe: Color) -> void:
	## A hatched stretch: `base` with stripes of `stripe` leaning the other way, clipped to it.
	if b - a <= 0.0005:
		return
	_quad(rect, a, b, base)
	var lean: float = rect.size.y * slant
	var w: float = rect.size.x - lean
	var x0: float = rect.position.x + w * clampf(a, 0.0, 1.0)
	var x1: float = rect.position.x + w * clampf(b, 0.0, 1.0)
	var h: float = rect.size.y
	var gap: float = 4.0 if small else 6.0
	var width: float = 1.2 if small else 2.2
	## Each stripe runs from the foot up and left, against the bar's own lean, inside the stretch.
	## (At the share `t` of the way up, the stretch runs from x0 + lean * t to x1 + lean * t.)
	var run: float = lean + h * 0.7
	var x: float = x0 + gap * 0.5
	while x < x1 + run:
		var foot := Vector2(x, rect.end.y)
		var head := Vector2(x - h * 0.7, rect.position.y)
		var t0: float = maxf(0.0, (x - x1) / run)
		var t1: float = minf(1.0, (x - x0) / run)
		if t1 - t0 > 0.02:
			draw_line(foot.lerp(head, t0), foot.lerp(head, t1), stripe, width, true)
		x += gap

func track() -> Rect2:
	## The bar inside its ink edge, in this control's own measures: a leaning box whose top
	## stands `slant` of its height right of its foot. What is drawn over the bar (a Birthstone's
	## act) lays itself on this.
	var h: float = size.y
	var inset: float = clampf(roundf(h * 0.11), 1.0, 4.0)
	return Rect2(Vector2(inset + h * slant * 0.12, inset), size - Vector2(inset * 2.0 + h * slant * 0.24, inset * 2.0))

func span() -> float:
	## Full health as a share of the bar's width: one, until health and block together pass it.
	return clampf(float(most) / maxf(1.0, _shown_total if _shown_hp >= 0.0 else float(total())), 0.0, 1.0)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 6.0 or h < 3.0:
		return
	var plate := Rect2(Vector2.ZERO, size)
	var depth: float = 0.0 if small else (DeepUi.pt(1.5) if DeepUi.phone else 3.0)
	if depth > 0.0 and shadow.a > 0.0:
		_quad(Rect2(plate.position + Vector2(depth, depth), plate.size), 0.0, 1.0, shadow)
	_quad(plate, 0.0, 1.0, DockLook.INK)
	if alarm and not small:
		var edge: float = DeepUi.pt(1.5) if DeepUi.phone else 3.0
		var grow: Rect2 = plate.grow(edge * 0.5)
		var lean_g: float = grow.size.y * slant
		draw_polyline(PackedVector2Array([Vector2(grow.position.x + lean_g, grow.position.y), Vector2(grow.end.x, grow.position.y), Vector2(grow.end.x - lean_g, grow.end.y),
			Vector2(grow.position.x, grow.end.y), Vector2(grow.position.x + lean_g, grow.position.y)]), DockLook.DANGER, edge, true)
	var inner: Rect2 = track()
	_quad(inner, 0.0, 1.0, DockLook.HP_TRACK)
	var whole: float = maxf(1.0, _shown_total if _shown_hp >= 0.0 else float(total()))
	var hp_now: float = maxf(0.0, _shown_hp if _shown_hp >= 0.0 else float(hp))
	var block_now: float = _shown_block if _shown_hp >= 0.0 else float(block)
	var hp_end: float = hp_now / whole
	var is_low: bool = low()
	var tone: Color = DockLook.DANGER if is_low else DockLook.HP_FILL
	if is_low and not ScreenFx.calm:
		tone.a = lerpf(1.0, 0.72, 0.5 - 0.5 * cos(_clock * PI / 0.8))
	## Regeneration: what the next turn knits back, striped ahead of the health and the block.
	if regen > 0 and hp < most:
		var from: float = (hp_now + block_now) / whole
		var to: float = minf(1.0, from + float(mini(regen, most - hp)) / whole)
		_hatch(inner, from, to, Color(REGEN, 0.22), Color(REGEN, 0.85))
	if _ghost > hp_now:
		_quad(inner, hp_end, _ghost / whole, Color(1, 0.92, 0.8, 0.6))
	_quad(inner, 0.0, hp_end, tone)
	## What the end of the turn takes, at the end of the health: Burn first, Poison last.
	var taken: float = 0.0
	if poison > 0 and hp_now > 0.0:
		var share: float = minf(float(poison), hp_now) / whole
		_hatch(inner, hp_end - share, hp_end, DockLook.POISON, DockLook.INK)
		taken = share
	if burn > 0 and hp_now > 0.0:
		var share_b: float = minf(float(burn) / whole, hp_end - taken)
		_hatch(inner, hp_end - taken - share_b, hp_end - taken, BURN_HI, BURN_LO)
	## A blow or a price being counted: pulsing at the end of the health.
	if preview > 0 and hp_now > 0.0:
		var cut: float = minf(float(preview), hp_now) / whole
		var pulse: float = 0.85 if ScreenFx.calm else 0.55 + 0.4 * sin(_clock * 8.0)
		_hatch(inner, hp_end - cut, hp_end, Color(preview_tone, 0.45 * pulse), Color(preview_tone.lightened(0.3), pulse))
	## Block: the bar goes on in pale blue, a paper edge where it starts.
	if block_now > 0.0:
		var to_b: float = minf(1.0, (hp_now + block_now) / whole)
		var blue: Color = DockLook.BLOCK_HI.lerp(Color.WHITE, 0.6 * _flare)
		_quad(inner, hp_end, to_b, blue)
		var lead: float = (1.0 if small else 3.0) / maxf(1.0, inner.size.x)
		_quad(inner, hp_end, minf(to_b, hp_end + lead), DockLook.PAPER)
	_lines(inner, whole)

func _lines(inner: Rect2, whole: float) -> void:
	## The scale: a light line at each step (the lower part of the bar), a heavy one the bar's
	## whole height at each power of ten above it.
	var steps: Vector2i = line_steps(int(ceil(whole)))
	var lean: float = inner.size.y * slant
	var span: float = inner.size.x - lean
	var light_w: float = 1.0 if small else (DeepUi.pt(1) if DeepUi.phone else 2.0)
	var heavy_w: float = 2.0 if small else (DeepUi.pt(1.5) if DeepUi.phone else 3.0)
	## A bar with many lines draws them finer, so it still reads as a bar.
	if whole / float(steps.x) > 12.0 and not small:
		light_w *= 0.75
	var value: int = steps.x
	while float(value) < whole - float(steps.x) * 0.15:
		var x: float = inner.position.x + span * float(value) / whole
		var heavy: bool = value % steps.y == 0
		var top_share: float = 0.0 if heavy else (0.3 if small else 0.42)
		var from := Vector2(x + lean * (1.0 - top_share), inner.position.y + inner.size.y * top_share)
		draw_line(from, Vector2(x, inner.end.y), DockLook.INK, heavy_w if heavy else light_w, true)
		value += steps.x
