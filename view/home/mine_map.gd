extends Control
## The mines as a cross-section of the earth under the workshop: one stratum per mine.
##
## Sky and the workshop on the surface; below it every mine is a band of its own rock, the
## Quarry at the top and the Rift at the bottom, so how deep a mine lies is how hard it is.
## One shaft runs down from the workshop floor through every stratum the player has broken
## into and stops at rubble and a lock where the first sealed one begins. Each open band
## carries its depth track (lit as far as the player has been, a crown for each Warden and
## for the final boss, gold once beaten) and the carats its rock gives up. The last crown of a
## track wears the Birthstone of the delver that mine's bottom lets out. Click a band to
## choose it. On the day's seam the whole cross-section is one route, from the Quarry down,
## and the records are the day's own: lit as far as today's digs have gone, the rest of the
## route ahead in the dark, and no delver waiting at any bottom (the seam lets nobody out).
##
## The earth is drawn once into its own layer and only redrawn when the map changes; this
## control draws only what moves: twinkling stars and veins, the lit windows, chimney smoke,
## the lantern at the deepest point of the chosen mine and the cage at the head of its stratum.
##
## Once the Rift has been reached, the sky carries the Hazard gauge (docs/HAZARDS.md): a pip
## for every tier, lit up to the one the party is set to, locked past the highest unlocked.
## The strata show the chosen tier's own map, and every carat chip reads that tier's rock.

signal chosen(mine_key: String)
signal hazard_chosen(tier: int)
## A press the map will not take, with why: a guest's on a mine or a tier, which the host picks
## (November 20, 2026: it did nothing and said nothing).
signal refused(why: String)

const Biomes = preload("res://view/battle/biomes.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")

const NUMERALS: Array = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const SHAFT_X: float = 56.0
const SHAFT_WIDTH: float = 22.0

var mines: Array = []
var records: Dictionary = {}
var selected: String = ""
var can_choose: bool = true
## The delvers the player has met, so a track's last crown can show whether its own is one.
var met: Array = []
## The day's seam: the strata are one route, `records` say how far today's digs reached,
## and none can be chosen.
var daily: bool = false
## The player's profile, read for which crowns still pay a purse the first time they fall
## (paid once, on any tier), so each crown can carry what it pays.
var profile: Dictionary = {}
## Birthstone photographs for the crowns, by delver, as they arrive.
var _faces: Dictionary = {}
var _clock: float = 0.0
var _hover: String = ""
var _hotspots: Array = []
var _bands: Dictionary = {}
var _earth: Control
var _twinkles: Array = []
var _lanterns: Array = []
var _cage: Vector2 = Vector2(-1, -1)
var _home: Vector2 = Vector2.ZERO
## The Hazard tier the party is set to, the highest this player has unlocked, and the highest
## the whole party has (a guest's lower tier caps the host's).
var hazard: int = 0
var hazard_top: int = 0
var hazard_cap: int = 0
var can_pick_hazard: bool = false
var _pips: Array = []
var _pip_hover: int = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(560, 560)
	clip_contents = true
	_earth = Control.new()
	_earth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_earth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_earth.show_behind_parent = true
	_earth.draw.connect(_draw_earth)
	add_child(_earth)
	resized.connect(func() -> void: _earth.queue_redraw())

func show_mines(keys: Array, profile_mines: Dictionary, chosen_key: String, host: bool, met_characters: Array = [], route: bool = false,
		tier: int = 0, top: int = 0, cap: int = 0) -> void:
	hazard = tier
	hazard_top = top
	hazard_cap = mini(cap, top)
	can_pick_hazard = host
	met = met_characters
	mines = keys
	records = profile_mines
	selected = chosen_key if not route else ""
	can_choose = host and not route
	daily = route
	for key in keys:
		var lapidary: String = _lets_out(str(key))
		if lapidary.is_empty() or _faces.has(lapidary):
			continue
		## The Birthstone they go down in, where the profile says which: a variant put on a
		## delver is their mark on the map too.
		var stone: Dictionary = DeepStone.birthstone(lapidary, DeepProfile.worn_birthstone(profile, lapidary) if not profile.is_empty() else "")
		if stone.is_empty():
			continue
		_faces[lapidary] = Thumbs.request(Thumbs.gem_key(stone), "gem", {"stone": stone}, _face_arrived.bind(lapidary))
	if _earth != null:
		_earth.queue_redraw()

func _process(delta: float) -> void:
	_clock += delta
	if is_visible_in_tree():
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pip: int = _pip_at(event.position)
		var over: String = _band_at(event.position) if pip < 0 else ""
		if over != _hover or pip != _pip_hover:
			_hover = over
			_pip_hover = pip
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _choosable(over) or _pickable(pip) else Control.CURSOR_ARROW
			_earth.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pip: int = _pip_at(event.position)
		if pip >= 0:
			if _pickable(pip) and pip != hazard:
				hazard_chosen.emit(pip)
			elif not can_pick_hazard and pip != hazard:
				refused.emit("The host picks the Hazard tier.")
			return
		var over: String = _band_at(event.position)
		if _choosable(over):
			chosen.emit(over)
		elif not can_choose and not daily and over != selected and bool(records.get(over, {}).get("unlocked", false)):
			refused.emit("The host picks the mine.")

func _pip_at(at: Vector2) -> int:
	for pip in _pips:
		if (pip.rect as Rect2).has_point(at):
			return int(pip.tier)
	return -1

func _pickable(tier: int) -> bool:
	return tier >= 0 and can_pick_hazard and tier <= hazard_cap

func _choosable(key: String) -> bool:
	return not key.is_empty() and can_choose and bool(records.get(key, {}).get("unlocked", false))

func _face_arrived(texture: Texture2D, lapidary: String) -> void:
	_faces[lapidary] = texture
	if is_instance_valid(_earth):
		_earth.queue_redraw()

static func _lets_out(key: String) -> String:
	## The delver this mine's final boss lets out: the one whose own mine lies below it.
	return str(DeepContent.mine(str(DeepContent.mine(key).get("next", ""))).get("lapidary", ""))

func _band_at(at: Vector2) -> String:
	for key in _bands:
		if (_bands[key] as Rect2).has_point(at):
			return str(key)
	return ""

func _get_tooltip(at_position: Vector2) -> String:
	for spot in _hotspots:
		if spot.has("rect"):
			if (spot.rect as Rect2).has_point(at_position):
				return str(spot.text)
		elif at_position.distance_to(spot.at) <= float(spot.radius) + 3.0:
			return str(spot.text)
	var over: String = _band_at(at_position)
	if over.is_empty():
		return ""
	var mine: Dictionary = DeepContent.mine(over)
	if daily:
		var reached: bool = records.has(over)
		return "%s\n%s" % [str(mine.get("name", over)), "Reached on today's seam." if reached else ("Every dig today starts here." if mines.find(over) == 0 else "On today's route, not reached yet today.")]
	if not bool(records.get(over, {}).get("unlocked", false)):
		return "%s, sealed. %s" % [str(mine.get("name", over)), sealed_hint(over, hazard)]
	return "%s\n%s" % [str(mine.get("name", over)), str(mine.get("text", ""))]

static func sealed_hint(key: String, tier: int = 0) -> String:
	## How a mine not reached yet is reached (December 2026, docs/RUN_SHAPE.md): every run starts
	## at the Quarry; the middle mines are offered at the forks after a boss; the Rift opens
	## once a run's last mine is beaten.
	var on: String = " on Hazard %d" % tier if tier > 0 else ""
	if DeepContent.is_endless(key):
		return "It opens once a run's %s mine is beaten%s." % ["third" if DeepDescent.run_mines() == 3 else "last", on]
	if key == DeepContent.starter_mine():
		return "Every run starts here."
	return "Not reached yet%s: it is offered at the fork after a mine's boss." % on

static func numeral(key: String) -> String:
	if DeepContent.is_endless(key):
		return "∞"
	var tier: int = DeepContent.mine_tier(key)
	return str(NUMERALS[tier - 1]) if tier >= 1 and tier <= NUMERALS.size() else str(tier)

static func carat_words(key: String, tier: int = 0, luck: float = 0.0) -> String:
	## "1–7 ct": what a stone from this mine can weigh on a Hazard tier, as the strata and the
	## expedition say it. The Rift's climbs with every Warden, until nothing can be heavier.
	## Travelling light adds a gold star per empty socket, travelling heavy a dark star per
	## stone over three (`luck_stars`).
	var band: Dictionary = DeepForge.carat_band(DeepForge.at_hazard(DeepContent.mine(key), tier), 1)
	if band.is_empty():
		return "any size" + luck_stars(luck)
	return "1–%d%s ct%s" % [int(band.cap), "+" if DeepContent.is_endless(key) and int(band.cap) < DeepStone.carat_max() else "", luck_stars(luck)]

static func luck_stars(luck: float) -> String:
	## One star per stone the loadout is away from three: ★ for each empty socket (luck on
	## every stone found), ☆ for each stone over three (luck off).
	var per: float = maxf(1.0, float(DeepContent.constant("loadout_luck_per_stone", 2)))
	var steps: int = int(round(absf(luck) / per))
	if steps <= 0:
		return ""
	return " " + ("★" if luck > 0.0 else "☆").repeat(steps)

static func luck_words(luck: float) -> String:
	## What the stars mean, for a tooltip; "" when the loadout is three stones.
	if luck == 0.0:
		return ""
	return " Travelling %s: %+d luck on every stone the mine gives you." % ["light" if luck > 0.0 else "heavy", int(luck)]

func loadout_luck() -> float:
	## The current delver's loadout luck, from the stones set in their open sockets.
	if profile.is_empty():
		return 0.0
	var character: String = str(profile.get("current_character", DeepContent.starter_character()))
	var rail: Array = DeepProfile.loadout(profile, character).rail
	var stones: int = 0
	for index in range(mini(rail.size(), DeepProfile.open_sockets(profile, character))):
		if rail[index] is Dictionary:
			stones += 1
	## Narrow Shaft lets only the first few down: luck counts what goes.
	var limit: int = DeepDescent.rail_limit(hazard)
	return DeepDescent.loadout_luck(stones if limit < 0 else mini(stones, limit))

func _glyph(canvas: CanvasItem, name: String, centre: Vector2, edge: float, tint: Color) -> void:
	canvas.draw_texture_rect(GemIcons.texture(name, GemIcons.baked_size(edge * 1.5)), Rect2(centre - Vector2(edge, edge) * 0.5, Vector2(edge, edge)), false, tint)

func _draw_earth() -> void:
	var canvas: Control = _earth
	_hotspots.clear()
	_bands.clear()
	_twinkles.clear()
	_lanterns.clear()
	_cage = Vector2(-1, -1)
	## The Facet look: a square plate of ink with no outline; the marks on it are leaning
	## diamonds, strips and bars (`_diamond`, `_strip`, `_lean_string`).
	canvas.draw_rect(Rect2(Vector2.ZERO, size), Color("07080b"))
	var surface_y: float = clampf(size.y * 0.13, 70.0, 110.0)
	var glow: Texture2D = DeepUi.glow_texture()
	## Sky: a deep dusk over the workshop, with a few stars.
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, surface_y)), Color("121a2c"))
	canvas.draw_texture_rect(glow, Rect2(Vector2(size.x * 0.5 - size.x * 0.6, surface_y - size.y * 0.25), Vector2(size.x * 1.2, size.y * 0.5)), false, Color("e2b23a", 0.12))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(30):
		_twinkles.append({"at": Vector2(rng.randf() * size.x, rng.randf() * surface_y * 0.8), "r": rng.randf_range(0.6, 1.6), "color": Color(1, 1, 1, 0.5), "rate": rng.randf_range(0.5, 2.0), "phase": float(i)})
	## The strata: one band per mine, shallowest first, each the color of its own rock.
	var count: int = maxi(1, mines.size())
	var band_h: float = (size.y - surface_y - 6.0) / float(count)
	var open_to: float = surface_y
	var outlines: Array = []
	## The day's seam: the deepest mine its digs reached today, where the lantern hangs, and
	## the bottom of the last stratum reached, below which the route is still ahead.
	var deepest_today: String = ""
	for key in mines:
		if records.has(str(key)):
			deepest_today = str(key)
	var reached_to: float = surface_y
	## The names' column: wide enough for the longest biome line under a name, which grows
	## when a small window sets the capitals bigger. Every status word is measured (BEATEN and
	## REACHED are wider than SEALED), with room to spare before the depth caption.
	var name_column: float = 240.0
	for key in mines:
		for word in ["SEALED", "BEATEN", "OPEN", "REACHED", "AHEAD", "START"]:
			var line: String = "%s  ·  %s" % [str(Biomes.for_depth(str(key), 1).name).to_upper(), word]
			name_column = maxf(name_column, DeepUi.caps_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, DeepUi.caps_size(10)).x + 14.0)
	for index in range(mines.size()):
		var key: String = str(mines[index])
		var mine: Dictionary = DeepContent.mine(key)
		var record: Dictionary = records.get(key, {})
		## On the day's seam a stratum is lit once today's digs reach it, and the first always,
		## where every dig begins; the rest are ahead, dark but never sealed.
		var reached: bool = records.has(key) or index == 0
		var open: bool = bool(record.get("unlocked", false)) if not daily else reached
		var ahead: bool = daily and not reached
		var biome: Dictionary = Biomes.for_depth(key, 1)
		var top: float = surface_y + float(index) * band_h
		var bottom: float = top + band_h
		var rect := Rect2(Vector2(0, top), Vector2(size.x, band_h))
		_bands[key] = rect
		var tone: Color = Color(str(mine.get("palette", "c9a26b")))
		var chosen_one: bool = key == selected
		var hovered: bool = key == _hover and _choosable(key)
		## The chosen mine is a brighter band (and a bar of the accent, drawn once every band is
		## down); the one under the pointer is a little brighter than the rest.
		var rock: Color = Color(biome.rock).darkened(0.3 if open else (0.58 if ahead else 0.72))
		if chosen_one:
			rock = Color(biome.rock).darkened(0.08).lerp(tone, 0.12)
		elif hovered:
			rock = Color(biome.rock).darkened(0.2)
		var poly := PackedVector2Array()
		var steps := 14
		for i in range(steps + 1):
			poly.append(Vector2(size.x * float(i) / float(steps), top + (sin(float(i) * 1.7 + float(index)) * 3.0 if index > 0 else 0.0)))
		for i in range(steps, -1, -1):
			poly.append(Vector2(size.x * float(i) / float(steps), bottom + sin(float(i) * 1.7 + float(index + 1)) * 3.0 + 1.0))
		canvas.draw_colored_polygon(poly, rock)
		for i in range(8):
			canvas.draw_circle(Vector2(rng.randf() * size.x, rng.randf_range(top + 4.0, bottom - 4.0)), rng.randf_range(1.5, 3.5), rock.lightened(0.08))
		if open:
			for i in range(3):
				_twinkles.append({"at": Vector2(rng.randf_range(SHAFT_X + 40.0, size.x), rng.randf_range(top + 6.0, bottom - 6.0)), "r": 1.8, "color": Color(biome.accent, 0.9), "rate": 1.5, "phase": float(i + index)})
		if chosen_one or hovered:
			## Barred once every band is down (below), or the next band's ragged top covers the
			## foot of this one's bar.
			outlines.append([rect, DeepUi.ACCENT if chosen_one else tone, chosen_one])
		## The shaft through this stratum: lit if the mine is open, rubble and a lock where the
		## way down is still shut.
		var shaft := Rect2(Vector2(SHAFT_X - SHAFT_WIDTH * 0.5, top), Vector2(SHAFT_WIDTH, band_h))
		if open:
			canvas.draw_rect(shaft, Color(0, 0, 0, 0.7))
			canvas.draw_rect(Rect2(shaft.position + Vector2(4, 0), Vector2(SHAFT_WIDTH - 8, band_h)), Color(DeepUi.ACCENT, 0.42 if chosen_one else 0.22))
			canvas.draw_line(shaft.position, shaft.position + Vector2(0, band_h), Color(DeepUi.ACCENT, 0.6), 1.5)
			canvas.draw_line(shaft.position + Vector2(SHAFT_WIDTH, 0), shaft.position + Vector2(SHAFT_WIDTH, band_h), Color(DeepUi.ACCENT, 0.6), 1.5)
			open_to = bottom
			if daily:
				reached_to = bottom
		elif ahead:
			canvas.draw_rect(shaft, Color(0, 0, 0, 0.45))
		elif top <= open_to + 1.0:
			for i in range(7):
				canvas.draw_circle(Vector2(SHAFT_X + rng.randf_range(-8, 8), top + 6.0 + float(i) * 5.0), rng.randf_range(3, 5.5), Color("4a4038"))
		if not open and not ahead:
			_diamond(canvas, Vector2(SHAFT_X, (top + bottom) * 0.5), 14.0, DeepUi.INK)
			_glyph(canvas, "lock", Vector2(SHAFT_X, (top + bottom) * 0.5), 13.0, DeepUi.DIM)
		## The mine's numeral, in a leaning diamond of its tint (ink on it once the mine is open),
		## and its name: the display face in capitals, leaning, over a hard shadow of the tint.
		var mid: float = (top + bottom) * 0.5
		var badge := Vector2(SHAFT_X + 44.0, mid)
		var lit_name: bool = open or ahead
		_diamond(canvas, badge + Vector2(2, 3), 17.0, Color(DeepUi.INK, 0.85))
		_diamond(canvas, badge, 17.0, tone if open else DeepUi.SLATE_HI.lerp(tone, 0.25 if ahead else 0.1))
		canvas.draw_string(DeepUi.caps_font(), badge + Vector2(-15, 4), numeral(key), HORIZONTAL_ALIGNMENT_CENTER, 30, DeepUi.caps_size(12),
			DeepUi.on_field(tone) if open else Color(tone.lightened(0.2), 0.9 if ahead else 0.6))
		var name_x: float = badge.x + 28.0
		_lean_string(canvas, DeepUi.display_font(), Vector2(name_x, mid - 1), str(mine.get("name", key)).to_upper(), 20,
			DeepUi.PAPER if open else (DeepUi.MUTED if ahead else DeepUi.DIM), Color(tone.darkened(0.15), 1.0 if open else (0.5 if ahead else 0.3)), 236.0)
		var under: String = ("SEALED" if not open else ("BEATEN" if bool(record.get("boss", false)) else "OPEN"))
		if daily:
			## Short, to fit beside the longest biome's name: the whole map is today's.
			under = "AHEAD" if ahead else ("BEATEN" if bool(record.get("boss", false)) else ("REACHED" if records.has(key) else "START"))
		canvas.draw_string(DeepUi.caps_font(), Vector2(name_x, mid + 15), "%s  ·  %s" % [str(biome.name).to_upper(), under], HORIZONTAL_ALIGNMENT_LEFT, name_column, DeepUi.caps_size(10), Color(tone, 0.85 if open else (0.6 if lit_name else 0.4)))
		## The depth track: how far down this mine the player has been, and its crowns.
		var track_x: float = name_x + name_column - 2.0
		var track_w: float = clampf(size.x - track_x - 150.0, 120.0, 380.0)
		if ahead:
			canvas.draw_string(DeepUi.text_face(DeepUi.readable(13)), Vector2(track_x, mid + 4), "Not reached today", HORIZONTAL_ALIGNMENT_LEFT, track_w + 40.0, DeepUi.readable(13), DeepUi.MUTED)
		elif not open:
			canvas.draw_string(DeepUi.text_face(DeepUi.readable(13)), Vector2(track_x, mid + 4), sealed_hint(key, hazard), HORIZONTAL_ALIGNMENT_LEFT, track_w + 40.0, DeepUi.readable(13), DeepUi.DIM)
		else:
			_draw_track(canvas, key, record, Vector2(track_x, mid), track_w, chosen_one or (daily and key == deepest_today))
		## What its rock gives up, and who is met down there.
		var chip_x: float = track_x + track_w + 28.0
		var chip_words: String = carat_words(key, hazard, loadout_luck())
		var chip_size: int = DeepUi.readable(12)
		var chip_face: Font = DeepUi.text_face(chip_size)
		var chip := Rect2(Vector2(chip_x, mid - 12), Vector2(maxf(86.0, 35.0 + chip_face.get_string_size(chip_words, HORIZONTAL_ALIGNMENT_LEFT, -1, chip_size).x), 24))
		## A leaning strip of ink. A Hazard tier's heavier rock stands it on a bar of gold.
		var heavier: bool = DeepForge.hazard_carats(mine, hazard) > 0
		if heavier:
			_strip(canvas, Rect2(chip.position + Vector2(-1.0, 3.0), chip.size), Color(DeepUi.ACCENT, 1.0 if open else 0.35))
		_strip(canvas, chip, DeepUi.INK if open or heavier else Color(DeepUi.INK, 0.6))
		_glyph(canvas, "gem", chip.position + Vector2(15, 12), 12.0, Color(tone, 1.0 if open else 0.45))
		canvas.draw_string(chip_face, chip.position + Vector2(25, 12 + chip_size * 0.36), chip_words, HORIZONTAL_ALIGNMENT_LEFT, chip.size.x - 28.0, chip_size, (DeepUi.ACCENT_HI if heavier else DeepUi.PAPER) if open else DeepUi.DIM)
		_hotspots.append({"at": chip.get_center(), "radius": 30.0, "text": _carat_tip(key)})
		## The mastery diamond (K3), after the chip: the delver going down, in the Birthstone they
		## wear, lit in its color once this mine's final boss has fallen to them wearing it.
		var mastered: Dictionary = mastery(profile, key) if open and not daily else {}
		if not mastered.is_empty():
			var gem_at := Vector2(chip.end.x + 16.0, mid)
			draw_mastery(canvas, gem_at, 7.0, mastered.tint, bool(mastered.won))
			var said: String = "%s%s" % [str(mastered.name), " · mastered" if bool(mastered.won) else ""]
			var said_size: int = DeepUi.readable(11)
			if gem_at.x + 12.0 + DeepUi.text_face(said_size).get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, said_size).x < size.x - 8.0:
				canvas.draw_string(DeepUi.text_face(said_size), gem_at + Vector2(12.0, said_size * 0.36), said, HORIZONTAL_ALIGNMENT_LEFT, -1, said_size,
					Color(mastered.tint, 1.0).lightened(0.35) if bool(mastered.won) else DeepUi.MUTED)
			_hotspots.append({"rect": Rect2(gem_at - Vector2(10, 12), Vector2(maxf(24.0, size.x - gem_at.x), 24)), "text": str(mastered.tip)})
		if chosen_one:
			_cage = Vector2(SHAFT_X, top + 4.0)
	for line in outlines:
		## A hard bar down each end of the band: the accent, heavier, for the chosen mine; the
		## mine's own tint for the one under the pointer.
		var band: Rect2 = line[0]
		var bar_w: float = 8.0 if bool(line[2]) else 4.0
		canvas.draw_rect(Rect2(band.position + Vector2(0, -2.0), Vector2(bar_w, band.size.y + 6.0)), line[1])
		canvas.draw_rect(Rect2(Vector2(band.end.x - bar_w, band.position.y - 2.0), Vector2(bar_w, band.size.y + 6.0)), line[1])
	if daily:
		## The rest of the day's route: a dashed line of light down the shaft below the
		## strata today's digs have reached.
		var y: float = reached_to + 6.0
		while y < size.y - 10.0:
			canvas.draw_line(Vector2(SHAFT_X, y), Vector2(SHAFT_X, minf(y + 9.0, size.y - 10.0)), Color(DeepUi.ACCENT, 0.55), 3.0)
			y += 16.0
	## A Hazard tier reddens the deep.
	if hazard > 0:
		canvas.draw_texture_rect(glow, Rect2(Vector2(-size.x * 0.25, size.y * 0.55), Vector2(size.x * 1.5, size.y * 0.9)), false, Color(DeepUi.BAD, 0.22 * float(hazard) / float(maxi(1, DeepContent.hazard_max()))))
	_draw_hazard_gauge(canvas, surface_y)
	## The ground line and the workshop on it, over the top of the shaft.
	canvas.draw_rect(Rect2(Vector2(0, surface_y - 3), Vector2(size.x, 6)), Color("3a2e22"))
	_home = Vector2(SHAFT_X + 44.0, surface_y - 3)
	var home := _home
	canvas.draw_colored_polygon(PackedVector2Array([home + Vector2(-46, 0), home + Vector2(-46, -34), home + Vector2(0, -62), home + Vector2(46, -34), home + Vector2(46, 0)]), Color("241c16"))
	canvas.draw_rect(Rect2(home + Vector2(22, -64), Vector2(10, 22)), Color("241c16"))
	var shop_size: int = DeepUi.caps_size(12)
	var shop_w: float = DeepUi.caps_font().get_string_size("THE WORKSHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, shop_size).x
	_strip(canvas, Rect2(home + Vector2(54, -25), Vector2(shop_w + 20.0, 20.0)), DeepUi.INK)
	canvas.draw_string(DeepUi.caps_font(), home + Vector2(64, -10), "THE WORKSHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, shop_size, DeepUi.ACCENT)
	queue_redraw()

func _strip(canvas: CanvasItem, rect: Rect2, fill: Color, lean_by: float = -1.0) -> void:
	## A leaning strip: `rect` with its top slid right and its foot left, by `lean_by` in all
	## (a third of its height unless told).
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	var by: float = (rect.size.y * 0.32 if lean_by < 0.0 else lean_by) * 0.5
	canvas.draw_colored_polygon(PackedVector2Array([rect.position + Vector2(by, 0), Vector2(rect.end.x + by, rect.position.y),
		rect.end - Vector2(by, 0), Vector2(rect.position.x - by, rect.end.y)]), fill)

static func diamond_points(centre: Vector2, half: float) -> PackedVector2Array:
	## A leaning diamond: its top set right of its foot, as every Facet mark leans.
	var by: float = half * 0.28
	return PackedVector2Array([centre + Vector2(by, -half), centre + Vector2(half, 0), centre + Vector2(-by, half), centre + Vector2(-half, 0)])

func _diamond(canvas: CanvasItem, centre: Vector2, half: float, fill: Color, rim: Color = Color(0, 0, 0, 0), rim_width: float = 2.0) -> void:
	## A leaning diamond, flat, with a hard rim of `rim` round it when one is given.
	if rim.a > 0.0:
		canvas.draw_colored_polygon(diamond_points(centre, half + rim_width), rim)
	canvas.draw_colored_polygon(diamond_points(centre, half), fill)

func _lean_string(canvas: CanvasItem, font: Font, at: Vector2, text: String, px: int, color: Color, shade: Color = Color(0, 0, 0, 0), width: float = -1.0) -> void:
	## Words the Facet way, drawn by hand: leaning from their baseline at `at`, over a hard
	## shadow of `shade` set down and right.
	canvas.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-DeepUi.LEAN_NAME, 1), at))
	if shade.a > 0.0:
		var depth: float = maxf(2.0, roundf(float(px) * 0.085))
		canvas.draw_string(font, Vector2(depth, depth), text, HORIZONTAL_ALIGNMENT_LEFT, width, px, shade)
	canvas.draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, width, px, color)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

static func mastery(of: Dictionary, mine_key: String) -> Dictionary:
	## The mastery diamond (K3): the delver going down, in the Birthstone they wear, against this
	## mine's final boss (DeepProfile.stone_conquests). {name, delver, tint, won, tip}; {} where
	## there is nothing to master (an endless mine, no profile).
	if of.is_empty() or DeepContent.is_endless(mine_key) or DeepContent.mine(mine_key).is_empty():
		return {}
	var who: String = str(of.get("current_character", DeepContent.starter_character()))
	var key: String = DeepProfile.worn_birthstone(of, who)
	var stone: Dictionary = DeepStone.birthstone(who, key)
	if stone.is_empty():
		return {}
	var won: bool = DeepProfile.stone_conquests(of, who, key).has(mine_key)
	var named: String = str(stone.get("name", ""))
	var delver: String = str(DeepContent.character(who).get("name", who))
	var mine_name: String = DeepContent.mine_name(mine_key)
	var tip: String = ("Mastered: %s wearing %s has beaten %s's final boss." % [delver, named, mine_name]) if won \
		else ("Not mastered yet: beat %s's final boss as %s wearing %s to light it. Every delver and Birthstone has its own." % [mine_name, delver, named])
	return {"name": named, "delver": delver, "tint": GemMesh.tint(stone), "won": won, "tip": tip}

static func mastered_in(of: Dictionary, character_key: String, key: String) -> String:
	## The dossier's line for a Birthstone (K3): "Mastered in: The Quarry, The Seeps".
	var mines: Array = DeepProfile.stone_conquests(of, character_key, key)
	if mines.is_empty():
		return "Mastered in: none yet. Beat a mine's final boss wearing it."
	return "Mastered in: %s" % ", ".join(mines.map(func(m: Variant) -> String: return DeepContent.mine_name(str(m))))

static func draw_mastery(canvas: CanvasItem, centre: Vector2, half: float, tint: Color, won: bool) -> void:
	## One cut diamond: filled in the stone's color once mastered, an empty setting until then.
	## The Facet look: a leaning diamond, flat, with a hard rim: lit in the stone's color under a
	## pale rim once won, ink under a quiet one until then.
	if won:
		canvas.draw_colored_polygon(diamond_points(centre, half + 1.5), tint.lightened(0.6))
		canvas.draw_colored_polygon(diamond_points(centre, half), tint.lightened(0.15))
	else:
		canvas.draw_colored_polygon(diamond_points(centre, half + 1.5), DeepUi.LINE_HI)
		canvas.draw_colored_polygon(diamond_points(centre, half), DeepUi.INK)

class MasteryMark extends Control:
	## The diamond as a control, for rows laid out by containers (the phone's mine list).
	var tint: Color = Color.WHITE
	var won: bool = false
	func _init(mastered: Dictionary, edge: float) -> void:
		tint = mastered.get("tint", Color.WHITE)
		won = bool(mastered.get("won", false))
		custom_minimum_size = Vector2(edge, edge)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		load("res://view/home/mine_map.gd").draw_mastery(self, size * 0.5, minf(size.x, size.y) * 0.45, tint, won)

func _draw_track(canvas: CanvasItem, key: String, record: Dictionary, at: Vector2, width: float, chosen_one: bool) -> void:
	## A line for the mine's depth with the deepest the player has reached lit along it, a
	## crown at each Warden and at the boss. The Rift has no bottom, so its track is a fade.
	var mine: Dictionary = DeepContent.mine(key)
	var bottom: int = DeepContent.mine_bottom(key)
	var deepest: int = int(record.get("deepest", 0))
	var beaten: Array = record.get("wardens", [])
	var line_y: float = at.y - 4.0
	## A hard bar of ink, leaning at its ends, lit in the accent as far as the player has been.
	_strip(canvas, Rect2(Vector2(at.x, line_y - 4), Vector2(width, 8)), DeepUi.INK, 5.0)
	if bottom <= 0:
		var reach: float = clampf(float(deepest) / 64.0, 0.0, 1.0)
		if deepest > 0:
			_strip(canvas, Rect2(Vector2(at.x, line_y - 4), Vector2(width * reach, 8)), DeepUi.ACCENT, 5.0)
		canvas.draw_string(DeepUi.text_face(DeepUi.readable(11)), Vector2(at.x, at.y + 16), "Endless  ·  deepest %d  ·  a Warden every %d" % [deepest, DeepDescent.warden_every(mine)], HORIZONTAL_ALIGNMENT_LEFT, width + 60.0, DeepUi.readable(11), DeepUi.MUTED)
		if deepest > 0:
			_lanterns.append(Vector2(at.x + width * reach, line_y) if chosen_one else Vector2(-1, -1))
		return
	var lit: float = clampf(float(deepest) / float(bottom), 0.0, 1.0)
	if deepest > 0:
		_strip(canvas, Rect2(Vector2(at.x, line_y - 4), Vector2(width * lit, 8)), DeepUi.ACCENT, 5.0)
		_strip(canvas, Rect2(Vector2(at.x + 1.5, line_y - 4), Vector2(maxf(0.0, width * lit - 1.0), 2.5)), DeepUi.ACCENT_HI, 1.5)
		if chosen_one:
			_lanterns.append(Vector2(at.x + width * lit, line_y))
	var crowns: Array = mine.get("warden_depths", []).duplicate()
	crowns.append(bottom)
	## The mine the bottom breaks open, said under its crown until it falls.
	var below: String = str(mine.get("next", ""))
	for index in range(crowns.size()):
		var depth: int = int(crowns[index])
		var boss: bool = index == crowns.size() - 1
		var won: bool = beaten.any(func(d: Variant) -> bool: return absi(int(d) - depth) <= 1) if not boss else bool(record.get("boss", false))
		var spot := Vector2(at.x + width * float(depth) / float(bottom), line_y)
		var radius: float = 10.0 if boss else 8.0
		var who: String = "the final boss" if boss else "a Warden"
		## What it pays the first time it falls, over it in a gold tag; a Warden beaten (and so
		## paid) wears a green tick instead. The day's seam pays no purse, so it shows none.
		var full: int = 0 if daily else (DeepEconomy.conquest_purse(key) if boss else DeepEconomy.warden_purse(key, index))
		var purse: int = _purse_due(key, index, boss)
		var pays: String = ""
		if purse > 0:
			pays = "\nFirst time it falls: +%d gold.\nPaid once, at home, even if you fall later." % purse
		elif full > 0 and not profile.is_empty():
			pays = "\nIts %d gold for falling the first time is paid." % full
		## The day's seam lets nobody out at any bottom, so its crowns are plain.
		var lapidary: String = _lets_out(key) if boss and not daily else ""
		if purse > 0:
			## One row of tags for every crown, clear of the boss's Birthstone and its crown.
			_purse_tag(canvas, Vector2(spot.x, line_y - 29.0), purse, "Depth %d: %s%s" % [depth, who, pays])
		if boss and not won and not daily and not below.is_empty():
			var opens: String = "opens %s" % DeepContent.mine_name(below)
			var opens_size: int = DeepUi.readable(11)
			var opens_w: float = DeepUi.text_face(opens_size).get_string_size(opens, HORIZONTAL_ALIGNMENT_LEFT, -1, opens_size).x
			var opens_x: float = spot.x - (opens_w + 14.0) * 0.5
			_glyph(canvas, "lock", Vector2(opens_x + 5.0, at.y + 26.0), 10.0, Color(DeepUi.ACCENT, 0.85))
			canvas.draw_string(DeepUi.text_face(opens_size), Vector2(opens_x + 14.0, at.y + 26.0 + opens_size * 0.36), opens, HORIZONTAL_ALIGNMENT_LEFT, -1, opens_size, Color(DeepUi.ACCENT, 0.9))
		if not lapidary.is_empty():
			## The delver this bottom lets out, as their Birthstone, ringed in gold once met.
			var face_r: float = 15.0
			var known: bool = met.has(lapidary)
			canvas.draw_circle(spot, face_r, Color(0.05, 0.05, 0.07))
			var texture: Variant = _faces.get(lapidary, null)
			if texture is Texture2D:
				canvas.draw_texture_rect(texture, Rect2(spot - Vector2.ONE * face_r * 0.85, Vector2.ONE * face_r * 1.7), false, Color(1, 1, 1, 1.0) if known else Color(0.45, 0.45, 0.5, 0.9))
			canvas.draw_arc(spot, face_r, 0, TAU, 32, DeepUi.ACCENT if won or known else DeepUi.BAD, 2.0, true)
			_glyph(canvas, "crown", spot + Vector2(face_r * 0.75, -face_r * 0.75), 11.0, DeepUi.ACCENT if won else DeepUi.BAD)
			## Joined only once this crown has fallen: a delver met another way (another tier) is
			## not said to have joined from a boss still standing (review card W2).
			var joins: String = "%s has joined you." % DeepContent.character_title(lapidary) if won and known else ("%s will join you when it falls." % DeepContent.character_title(lapidary) if not known
				else "%s already travels with you." % DeepContent.character_title(lapidary))
			_hotspots.append({"at": spot, "radius": face_r, "text": "Depth %d: %s%s. %s%s" % [depth, who, " (beaten)" if won else "", joins, pays]})
			continue
		## A crown is a leaning diamond: ink under a coral rim with a coral crown while it stands,
		## gold with ink on it once it has fallen. A Warden fallen (and so paid) wears a tick where
		## its crown was; the bottom keeps its crown.
		var half: float = radius + 3.0
		if won:
			_diamond(canvas, spot, half, DeepUi.ACCENT_HI, DeepUi.INK, 2.0)
			_glyph(canvas, "crown" if boss or daily else "check", spot, radius * 1.15, DeepUi.INK)
		else:
			_diamond(canvas, spot, half - 2.0, DeepUi.INK, DeepUi.BAD, 2.0)
			_glyph(canvas, "crown", spot, radius * 1.15, DeepUi.BAD)
		_hotspots.append({"at": spot, "radius": radius, "text": "Depth %d: %s%s%s" % [depth, who, " (beaten)" if won else "", pays]})
	var wardens_won: int = beaten.size()
	canvas.draw_string(DeepUi.text_face(DeepUi.readable(11)), Vector2(at.x, at.y + 16), "deepest %d of %d  ·  %d of %d crowns" % [deepest, bottom, mini(wardens_won, crowns.size()), crowns.size()],
		HORIZONTAL_ALIGNMENT_LEFT, width + 40.0, DeepUi.readable(11), DeepUi.MUTED)

func _purse_due(key: String, index: int, boss: bool) -> int:
	## The gold a crown still pays this player the first time it falls: a Warden's purse or the
	## bottom's first-conquest purse, each paid once on any tier. Nothing on the day's seam.
	if daily or profile.is_empty():
		return 0
	if boss:
		return 0 if profile.get("conquest_paid", []).has(key) else DeepEconomy.conquest_purse(key)
	return 0 if profile.get("warden_paid", []).has(DeepProfile.warden_mark(key, index)) else DeepEconomy.warden_purse(key, index)

func _purse_tag(canvas: CanvasItem, centre: Vector2, gold: int, tip: String) -> void:
	## A crown's purse in a small gold-ringed tag over it: a coin and "+50".
	var words: String = "+%d" % gold
	var text_size: int = DeepUi.readable(11)
	var face: Font = DeepUi.text_face(text_size)
	var width: float = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 28.0
	var rect := Rect2(centre - Vector2(width, 16.0) * 0.5, Vector2(width, 16.0))
	## A leaning strip of ink, the coin and the sum in gold on it.
	_strip(canvas, rect.grow_individual(1.0, 1.0, 1.0, 1.0), DeepUi.INK)
	_glyph(canvas, "coin", rect.position + Vector2(11.0, rect.size.y * 0.5), 10.0, DeepUi.ACCENT)
	canvas.draw_string(face, rect.position + Vector2(19.0, rect.size.y * 0.5 + text_size * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, DeepUi.ACCENT_HI)
	_hotspots.append({"rect": rect, "text": tip})

func _carat_tip(key: String) -> String:
	var band: Dictionary = DeepForge.carat_band(DeepForge.at_hazard(DeepContent.mine(key), hazard), 1)
	if band.is_empty():
		return "Stones of any size."
	var heavier: String = ""
	var lift: int = DeepForge.hazard_carats(DeepContent.mine(key), hazard)
	if lift > 0:
		heavier = " Hazard %d lifts both by %d, and a stone that reaches the usual top keeps growing %d%% of the time." % [hazard, lift, int(round(float(band.get("pressure", 0.0))))]
	var light: String = luck_words(loadout_luck())
	if DeepContent.is_endless(key):
		return "Stones usually up to %d carats and never over %d; both climb a carat with every Warden, up to %d.%s%s" % [int(band.soft), int(band.cap), DeepStone.carat_max(), heavier, light]
	return "Stones usually up to %d carats, rarely up to %d, never more.%s%s" % [int(band.soft), int(band.cap), heavier, light]

## Where the gauge starts, clear of the workshop and its name.
const GAUGE_LEFT: float = 300.0

func _draw_hazard_gauge(canvas: CanvasItem, surface_y: float) -> void:
	## The Hazard gauge in the sky: a pip for tier 0 and one for every tier of the ladder, a
	## bigger one every fifth. Lit up to the party's tier; past the highest it is locked.
	_pips.clear()
	if hazard_top <= 0:
		return
	var tiers: int = DeepContent.hazard_max()
	var left: float = GAUGE_LEFT
	var right: float = size.x - 24.0
	if right - left < 160.0:
		return
	var step: float = minf(30.0, (right - left) / float(tiers + 1))
	var row_y: float = surface_y * 0.66
	var label_y: float = surface_y * 0.34
	## The label: the tier, its newest hazard, and how many more are under it.
	var adds: Dictionary = DeepContent.hazard_tier(hazard)
	var head: String = "HAZARD %d" % hazard if hazard > 0 else "NO HAZARD"
	var font: Font = DeepUi.caps_font()
	## The tier on a leaning strip: coral with ink on it once a tier is picked, slate until then.
	var head_w: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
	_strip(canvas, Rect2(Vector2(left - 2.0, label_y - 15.0), Vector2(head_w + 2.0, 20.0)), DeepUi.BAD if hazard > 0 else DeepUi.SLATE_HI)
	canvas.draw_string(font, Vector2(left + 7.0, label_y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DeepUi.INK if hazard > 0 else DeepUi.MUTED)
	var said: String = "The ordinary map. Pick a tier to make it harder."
	if hazard > 0:
		said = str(adds.get("name", "")) + (", and %d more" % (hazard - 1) if hazard > 1 else "")
	canvas.draw_string(DeepUi.text_face(DeepUi.readable(12)), Vector2(left + head_w + 12.0, label_y), said, HORIZONTAL_ALIGNMENT_LEFT, right - left - head_w - 12.0, DeepUi.readable(12), DeepUi.PAPER if hazard > 0 else DeepUi.MUTED)
	_hotspots.append({"rect": Rect2(Vector2(left, label_y - 14.0), Vector2(right - left, 18.0)), "text": hazard_list(hazard)})
	for tier in range(tiers + 1):
		var centre := Vector2(left + step * (float(tier) + 0.5), row_y)
		var open: bool = tier <= hazard_top
		var within: bool = tier <= hazard_cap
		var on: bool = tier == hazard
		var lit: bool = tier > 0 and tier <= hazard
		var hover: bool = tier == _pip_hover and _pickable(tier)
		var r: float = 8.0 if tier % 5 == 0 and tier > 0 else 6.5
		## Every pip is a leaning diamond with a hard rim. The party's tier is filled and rimmed
		## in paper, the tiers under it are filled darker, the rest are ink in a coral rim, and a
		## tier not open (or not everyone's) is ink in a quiet one.
		var edge: Color = DeepUi.BAD if tier > 0 else DeepUi.MUTED
		if not open or not within:
			edge = DeepUi.LINE
		if hover:
			edge = edge.lightened(0.35)
		var fill: Color = DeepUi.INK
		if on:
			fill = DeepUi.BAD if tier > 0 else DeepUi.MUTED
			edge = DeepUi.PAPER
			r += 1.5
		elif lit:
			fill = DeepUi.BAD.darkened(0.45)
		_diamond(canvas, centre, r, fill, edge, 2.0)
		var hit := Rect2(centre - Vector2(step * 0.5, 12.0), Vector2(step, 24.0))
		_pips.append({"rect": hit, "tier": tier})
		_hotspots.append({"rect": hit, "text": _pip_tip(tier, open, within)})

static func hazard_list(tier: int) -> String:
	## Every hazard a tier carries, one to a line.
	if tier <= 0:
		return "Hazard 0: no hazards. The map as it was before the Rift."
	var lines: Array = ["Hazard %d carries:" % tier]
	for index in range(1, tier + 1):
		var entry: Dictionary = DeepContent.hazard_tier(index)
		lines.append("%d. %s: %s" % [index, str(entry.get("name", "")), str(entry.get("text", ""))])
	return "\n".join(lines)

func _pip_tip(tier: int, open: bool, within: bool) -> String:
	if tier == 0:
		return "Hazard 0: no hazards. Start in any mine you have opened."
	var entry: Dictionary = DeepContent.hazard_tier(tier)
	var adds: String = "Hazard %d adds %s: %s" % [tier, str(entry.get("name", "")), str(entry.get("text", ""))]
	if not open:
		return "%s\nReach the Rift on Hazard %d to open it." % [adds, tier - 1]
	if not within:
		return "%s\nNot everyone in the party has it open." % adds
	return adds + ("" if can_pick_hazard else "\nThe host picks the tier.")

func _draw() -> void:
	## Only what moves.
	for spot in _twinkles:
		var pulse: float = 0.45 + 0.55 * absf(sin(_clock * float(spot.rate) + float(spot.phase)))
		draw_circle(spot.at, float(spot.r), Color(spot.color, Color(spot.color).a * pulse))
	var glow: Texture2D = DeepUi.glow_texture()
	var home := _home
	var window_glow: float = 0.75 + 0.25 * sin(_clock * 2.7) * sin(_clock * 1.3)
	draw_rect(Rect2(home + Vector2(-26, -26), Vector2(14, 14)), Color(Color("ffc860"), window_glow))
	draw_rect(Rect2(home + Vector2(10, -26), Vector2(14, 14)), Color(Color("ffc860"), window_glow))
	draw_texture_rect(glow, Rect2(home + Vector2(-60, -60), Vector2(120, 80)), false, Color(Color("ffc860"), 0.18 * window_glow))
	for i in range(5):
		var t: float = fmod(_clock * 0.25 + float(i) * 0.2, 1.0)
		draw_circle(home + Vector2(27 + sin(t * 6.0 + float(i)) * 6.0, -68 - t * 50.0), 3.0 + t * 6.0, Color(0.6, 0.6, 0.65, 0.25 * (1.0 - t)))
	for tip in _lanterns:
		if tip.x < 0.0:
			continue
		var flare: float = 30.0 + 6.0 * sin(_clock * 3.0)
		draw_texture_rect(glow, Rect2(tip - Vector2(flare, flare) * 0.5, Vector2(flare, flare)), false, Color(DeepUi.ACCENT, 0.7))
	if _cage.x >= 0.0:
		var bob: float = sin(_clock * 1.6) * 2.0
		var cage := Rect2(Vector2(_cage.x - 9, _cage.y + 6 + bob), Vector2(18, 16))
		draw_line(Vector2(_cage.x, _cage.y - 4), Vector2(_cage.x, cage.position.y), Color("9aa0aa"), 1.0)
		draw_rect(cage, Color("9aa0aa"), false, 1.5)
