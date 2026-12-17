extends RefCounted
## The delvers as people: a portrait frame and the roster tile built around it.
##
## Each delver has a face for each of eight moods (idle, rolling, wince, bloodied, critical,
## birthstone, downed, victory), drawn at 512 square under
## `view/home/delvers/<delver>/<mood>.png`. The plate is lit in their Birthstone's tint behind
## the face. A delver with no faces drawn is shown by their Birthstone instead.
##
## A delver has three Birthstones and goes down in one of them. The plate is lit by the one
## worn (`Portrait.worn`), and wherever a delver is named the worn stone is named after them
## when it is not their first (`named`): "Ardor · Rampart". Which stone that is comes from the
## profile at home (`worn_stone`), from a party member (`member_stone`), from the day's plan
## (`daily_stone`) and, down the mine, from the unit (`DeepStone.birthstone_for`).

const GemMesh = preload("res://view/gems/gem_mesh.gd")
const Thumbs = preload("res://view/gems/thumbs.gd")

const MOODS: Array = ["idle", "rolling", "wince", "bloodied", "critical", "birthstone", "downed", "victory"]
const ORDINALS: Array = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth"]

static func face(key: String, mood: String = "idle") -> Texture2D:
	## A delver's face in a mood, or null when that delver has none drawn.
	return Portrait.face(key, mood)

static func resting_mood(unit: Dictionary) -> String:
	## The face a delver wears with nothing happening to them: what their health says.
	if bool(unit.get("downed", false)) or int(unit.get("hp", 1)) <= 0:
		return "downed"
	var ratio: float = float(unit.get("hp", 0)) / float(maxi(1, int(unit.get("max_hp", 1))))
	if ratio < 0.25:
		return "critical"
	if ratio < 0.5:
		return "bloodied"
	return "idle"

# --- a sleeping delver's stone (docs/SHARDS.md, December 17, 2026) --------------------------------
##
## Every delver but the first sleeps until their Birthstone is whole: three pieces, all found in
## their own hall (DeepProfile.shard_hall), one from each source (SHARD_SOURCES: the hall's boss the
## first time it falls, a shard rock in one of its veins, an elite won there). The player wakes
## them at the workshop by pressing the whole stone.

## The owner's pronouns for the six (December 15, 2026): subject, object, possessive.
const PRONOUNS: Dictionary = {"ARDOR": ["they", "them", "their"], "VESPER": ["she", "her", "her"], "CADENCE": ["he", "him", "his"],
	"RUE": ["she", "her", "her"], "PUCK": ["she", "her", "her"], "FLORIN": ["he", "him", "his"]}

static func pronoun(key: String, form: int = 1) -> String:
	## 0 subject ("she"), 1 object ("her"), 2 possessive ("her"); "they" for a delver not listed.
	return str(PRONOUNS.get(key, ["they", "them", "their"])[clampi(form, 0, 2)])

static func hall_words(mine_key: String) -> String:
	## A hall named mid-sentence: "the Seeps", "the Glass Veins".
	var named: String = DeepContent.mine_name(mine_key)
	return "the " + named.substr(4) if named.begins_with("The ") else named

static func shard_state(profile: Dictionary, key: String) -> Dictionary:
	## Where a delver stands on the way to waking: {asleep, found (sources in SHARD_SOURCES order),
	## count, whole, hall}. Awake (or the starter): asleep is false.
	var record: Dictionary = profile.get("characters", {}).get(key, {}) if profile.get("characters", {}) is Dictionary else {}
	var hall: String = DeepProfile.shard_hall(key)
	var asleep: bool = not hall.is_empty() and not bool(record.get("unlocked", false))
	var found: Array = DeepProfile.shards(profile, key) if asleep else []
	return {"asleep": asleep, "found": found, "count": found.size(), "whole": asleep and DeepProfile.stone_whole(profile, key), "hall": hall}

static func unlock_hint(key: String) -> String:
	## How a sleeping delver wakes: "Asleep until her Birthstone is whole: three pieces, all in the
	## Seeps".
	var hall: String = DeepProfile.shard_hall(key)
	if hall.is_empty():
		return ""
	return "Asleep until %s Birthstone is whole: three pieces, all in %s" % [pronoun(key, 2), hall_words(hall)]

static func unlock_progress(key: String, profile: Dictionary) -> String:
	## How far the stone is along: "2 of 3 pieces found", or "Whole".
	if DeepProfile.shard_hall(key).is_empty():
		return ""
	if DeepProfile.stone_whole(profile, key):
		return "Whole"
	return "%d of %d pieces found" % [DeepProfile.shard_count(profile, key), DeepProfile.SHARD_SOURCES.size()]

static func source_words(key: String, source: String, profile: Dictionary) -> String:
	## Where one piece of a sleeping delver's stone is found, a line of the page's plate. The hall's
	## boss is named once it has been met (the Bestiary's rule: no creature named before it is met).
	var hall: String = DeepProfile.shard_hall(key)
	match source:
		"boss":
			var boss: String = str(DeepContent.mine(hall).get("boss", ""))
			var met: bool = not boss.is_empty() and profile.get("bestiary", {}) is Dictionary and profile.get("bestiary", {}).has(boss)
			if met:
				return "%s, the first time it falls" % str(DeepContent.creature(boss).get("name", "Its boss"))
			return "Its boss, the first time it falls"
		"vein":
			return "A shard rock in one of its veins"
		"elite":
			return "An elite fight won there"
	return ""

static func wardens_beaten(profile: Dictionary) -> int:
	var count: int = 0
	for key in profile.get("mines", {}):
		count += profile.mines[key].get("wardens", []).size()
	return count

# --- the Birthstone a delver wears ---------------------------------------------------------------

static func worn_stone(profile: Dictionary, key: String) -> Dictionary:
	## The Birthstone this workshop's delver goes down in: their first, or a variant put on them.
	return DeepStone.birthstone(key, DeepProfile.worn_birthstone(profile, key))

static func member_stone(member: Dictionary) -> Dictionary:
	## The Birthstone a member of the party goes down in.
	return DeepStone.birthstone(str(member.get("character", DeepContent.starter_character())), str(member.get("birthstone", "")))

static func daily_stone(plan: Dictionary) -> Dictionary:
	## The Birthstone the day lends its delver (`DeepEconomy.daily_plan`): one of their own
	## three, or on a Borrowed Birthstone day one of another delver's.
	if plan.get("mods", []).has("BORROWED_BIRTHSTONE") and plan.has("birthstone"):
		return DeepStone.birthstone(str(plan.birthstone), str(plan.get("birthstone_key", "")))
	return DeepStone.birthstone(DeepEconomy.daily_lapidary(plan), str(plan.get("worn", "")))

static func record_stone(entry: Dictionary) -> Dictionary:
	## The Birthstone a run in the ledger was dug in (`entry.birthstone`, kept when it was a variant).
	return DeepStone.birthstone(str(entry.get("character", "")), str(entry.get("birthstone", "")))

static func is_first(character_key: String, stone: Dictionary) -> bool:
	## The delver's own first Birthstone: the one nobody needs telling they wear.
	return stone.is_empty() or (str(stone.get("character", "")) == character_key and str(stone.get("variant", "")).is_empty())

static func named(character_key: String, stone: Dictionary = {}, titled: bool = true) -> String:
	## A delver as they are named beside the stone they wear: "Ardor, the Knight" (or "Ardor"
	## with `titled` off) in their first Birthstone, "Ardor · Rampart" in any other, so two of
	## one delver in a party read as two.
	if is_first(character_key, stone):
		return DeepContent.character_title(character_key) if titled else str(DeepContent.character(character_key).get("name", character_key))
	return "%s · %s" % [str(DeepContent.character(character_key).get("name", character_key)), str(stone.get("name", "Birthstone"))]

static func stone_tone(stone: Dictionary) -> Color:
	## A Birthstone's color for words about it: its tint lightened, and a dark stone's (an
	## obsidian, a bloodstone) lifted toward paper until it reads on the kit's dark plates.
	var tone: Color = GemMesh.tint(stone).lightened(0.35) if not stone.is_empty() else DeepUi.MUTED
	return tone if tone.get_luminance() >= 0.5 else tone.lerp(DeepUi.PAPER, 0.45)

static func unit_named(unit: Dictionary, titled: bool = true) -> String:
	## The same for a delver down the mine, whose stone may be one the day lent them.
	return named(str(unit.get("character", "")), DeepStone.birthstone_for(unit), titled)

class Portrait extends Control:
	## A character's plate: their face in the mood given, in a leaning window on a field of
	## their Birthstone's tint (the Facet look; the window crops a picture of any shape). Small
	## plates close in on the face, so it still reads at the size of a word; large ones show the
	## whole bust standing on the plate's bottom edge. Locked plates go dark and wear a lock; the
	## one going down wears a crown. Key and mood can change after it is built, so a panel that
	## follows a player keeps one plate and only swaps the face.
	## A locked delver's face (or stone) multiplied by this: a flat shadow, nearly black.
	const SILHOUETTE := Color(0.02, 0.022, 0.032, 1.0)
	## The plate behind a locked delver: lit, so their shadow reads against it.
	const BACKLIT := Color(0.13, 0.15, 0.21, 0.96)
	var key: String = "":
		set(value):
			if value == key:
				return
			key = value
			_dress()
	## The Birthstone that lights the plate (and stands in for a face not drawn) when it is not
	## the delver's first: a variant they wear, or one a daily dig lent them. Empty for the first.
	var worn: Dictionary = {}:
		set(value):
			if str(value.get("id", "")) == str(worn.get("id", "")):
				return
			worn = value
			_dress()
	var locked: bool = false
	var selected: bool = false
	var chosen: bool = false
	var mood: String = "idle":
		set(value):
			if value == mood:
				return
			mood = value
			_turn_to(_face_for(mood))
	## Drawn as a disc rather than a cut plate: the dock's vitals ring stands round it.
	var round: bool = false:
		set(value):
			round = value
			queue_redraw()
	## A frame color of its own, over the Birthstone's (a seat's, in a party); clear for none.
	var ring: Color = Color(0, 0, 0, 0):
		set(value):
			ring = value
			queue_redraw()
	var tint: Color = Color("e2b23a")
	var _texture: Texture2D = null
	## The face being turned from, faded out under the new one.
	var _from: Texture2D = null
	var _fade: float = 1.0
	var _fading: Tween = null
	## The Birthstone, standing in for a delver with no faces drawn.
	var _thumb: Control = null
	## `wear` is changing the delver and the stone at once: the plate is dressed after both.
	var _dressing: bool = false
	## Every face read so far, by path (null for one not drawn), so a mood swaps in at once.
	static var _faces: Dictionary = {}

	static func face(character_key: String, which: String = "idle") -> Texture2D:
		var path: String = "res://view/home/delvers/%s/%s.png" % [character_key.to_lower(), which]
		if not _faces.has(path):
			_faces[path] = load(path) if ResourceLoader.exists(path) else null
		return _faces[path]

	func _init(character_key: String, edge: Vector2, is_locked: bool = false, is_selected: bool = false, is_chosen: bool = false, wearing: Dictionary = {}) -> void:
		locked = is_locked
		selected = is_selected
		chosen = is_chosen
		custom_minimum_size = edge
		size = edge
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		## Drawn well under the 512 it was painted at: read from its mipmaps, or it shimmers.
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		## The stone first, while there is nobody on the plate to dress: the key dresses it once.
		worn = wearing
		key = character_key
		if locked:
			var lock := DeepUi.icon(self, "lock", edge.x * 0.22, DeepUi.PAPER, "Asleep")
			lock.position = Vector2(edge.x * 0.39, edge.y * 0.36)
			## The plate (or the tile it sits on) says how this delver joins; the lock must not answer for it.
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif chosen:
			var crown := DeepUi.icon(self, "crown", edge.x * 0.16, DeepUi.ACCENT, "Going down as this delver")
			crown.position = Vector2(edge.x - edge.x * 0.16 - 8.0, 8.0)

	func _face_for(which: String) -> Texture2D:
		if key.is_empty():
			return null
		var found: Texture2D = face(key, which)
		return found if found != null else face(key, "idle")

	func wear(character_key: String, stone: Dictionary = {}) -> void:
		## A delver and the Birthstone they go down in, changed together: a plate that follows a
		## player (a dock, a seat tab) is dressed once for both.
		if character_key == key and str(stone.get("id", "")) == str(worn.get("id", "")):
			return
		_dressing = true
		key = character_key
		worn = stone
		_dressing = false
		_dress()

	func wear_unit(unit: Dictionary) -> void:
		## The same, for a delver down the mine: the stone the unit carries, lent ones included.
		wear(str(unit.get("character", "")), DeepStone.birthstone_for(unit))

	func _dress() -> void:
		## A new delver on the plate: their tint, and their face or, failing one, their stone.
		if _dressing:
			return
		var stone: Dictionary = {}
		if not key.is_empty():
			stone = worn if not worn.is_empty() else DeepStone.birthstone(key)
		tint = GemMesh.tint(stone) if not stone.is_empty() else Color("e2b23a")
		_texture = _face_for(mood)
		_from = null
		_fade = 1.0
		if _thumb != null:
			_thumb.queue_free()
			_thumb = null
		if _texture == null and not stone.is_empty():
			## In the middle of the leaning window, clear of the room its hard shadow takes.
			var cast: float = 3.0 if minf(custom_minimum_size.x, custom_minimum_size.y) >= 40.0 else 0.0
			var edge: Vector2 = custom_minimum_size - Vector2(cast, cast)
			var reach: float = minf(edge.x, edge.y) * 0.7
			_thumb = Thumbs.GemThumb.new(stone, reach)
			_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_thumb.position = Vector2((edge.x - reach) * 0.5, (edge.y - reach) * 0.48)
			if locked:
				_thumb.modulate = SILHOUETTE
			add_child(_thumb)
			move_child(_thumb, 0)
		queue_redraw()

	func _turn_to(next: Texture2D) -> void:
		## A change of face: the new one fades up over the old in a blink, quick enough that a
		## flinch still reads as one.
		if next == _texture:
			return
		if _fading != null and _fading.is_valid():
			_fading.kill()
		_from = _texture
		_texture = next
		_fade = 1.0
		if _from != null and not DeepUi.headless() and is_visible_in_tree():
			_fade = 0.0
			_fading = create_tween()
			_fading.tween_method(func(t: float) -> void:
				_fade = t
				queue_redraw(), 0.0, 1.0, 0.12)
		queue_redraw()

	func _window(inset: float = 0.0) -> PackedVector2Array:
		## The plate's shape, `inset` in from its edge all round: a leaning window, its top set
		## right of its foot. A plate big enough to cast one leaves room for its hard shadow.
		var drop: float = _drop()
		var area: Vector2 = _area()
		var w: float = area.x - drop
		var h: float = area.y - drop
		var by: float = clampf(h * 0.1, 2.0, 22.0)
		var near: float = by * inset / maxf(1.0, h)
		return PackedVector2Array([Vector2(by - near + inset, inset), Vector2(w - near - inset, inset),
			Vector2(w - by + near - inset, h - inset), Vector2(near + inset, h - inset)])

	func _area() -> Vector2:
		## Where the plate is drawn: the shape it was made in (its least size), as large as its
		## place lets it stand, from its top left. A row or a column that stretches it along one
		## side (a tall row beside it) no longer draws it as a long sliver: the window keeps the
		## shape a picture is cropped to, and stays over the stone standing in for one.
		var least: Vector2 = custom_minimum_size
		if least.x <= 0.0 or least.y <= 0.0:
			return size
		var grow: float = maxf(1.0, minf(size.x / least.x, size.y / least.y))
		return Vector2(minf(size.x, least.x * grow), minf(size.y, least.y * grow))

	func _drop() -> float:
		## How far the plate's hard shadow falls: nothing under a plate the size of a word.
		var area: Vector2 = _area()
		return 3.0 if minf(area.x, area.y) >= 40.0 else 0.0

	func _draw() -> void:
		if round:
			_draw_round()
			return
		## The Facet look: a leaning field of the delver's own color (the Birthstone they wear),
		## and in it a leaning window that crops their picture, whatever its shape. A picture with
		## a clear ground stands on the field itself; a Birthstone standing in for a face not
		## drawn sits in a window of ink, where a stone of the field's own color still reads.
		var area: Vector2 = _area()
		var small: bool = minf(area.x, area.y) < 40.0
		var drop: float = _drop()
		var plate := _window()
		if drop > 0.0:
			var cast := PackedVector2Array()
			for point in plate:
				cast.append(point + Vector2(drop, drop))
			draw_colored_polygon(cast, Color(DeepUi.LEDGER_SHADOW, 0.85))
		## The frame is the field: a seat's color or the accent of the one picked, over the
		## delver's; a locked delver's is slate.
		var frame: Color = ring if ring.a > 0.0 else (DeepUi.ACCENT if selected else tint)
		if locked:
			draw_colored_polygon(plate, DeepUi.LINE_HI if selected else DeepUi.LINE)
		else:
			var shades: Array = DeepUi.tones(Color(frame, 1.0))
			draw_polygon(plate, PackedColorArray([shades[0], shades[1], shades[2], shades[1]]))
		var heavy: bool = selected or ring.a > 0.0
		var rim: float = clampf(minf(area.x, area.y) * (0.07 if heavy else 0.055), 2.0, 10.0)
		var inner := _window(rim)
		if not locked and heavy:
			## Picked, or a seat's: its own color still shows, inside the frame.
			var own: Array = DeepUi.tones(tint)
			draw_polygon(inner, PackedColorArray([own[0], own[1], own[2], own[1]]))
		if not locked and not small and _texture != null:
			## The field's halftone, behind a picture with a clear ground. Dotted by hand: the
			## kit's dot texture tiles, and a plate that tiles would wrap its picture's edges.
			var across: int = int(area.x / 16.0) + 1
			for row in range(int(area.y / 16.0) + 1):
				for column in range(across):
					var dot := Vector2(8.0 + 16.0 * float(column), 8.0 + 16.0 * float(row))
					if Geometry2D.is_point_in_polygon(dot, inner):
						draw_circle(dot, 1.8, Color(DeepUi.INK, 0.15))
		if _texture == null:
			## No face: the window is ink (lit slate for a locked delver's shadow) under the stone.
			var glass := _window(rim + (clampf(minf(area.x, area.y) * 0.03, 1.0, 5.0) if heavy else 0.0))
			draw_colored_polygon(glass, BACKLIT if locked else DeepUi.INK)
			return
		if locked:
			draw_colored_polygon(inner, BACKLIT)
		## Locked: the face as a flat silhouette, its colors multiplied down to the plate's dark.
		var shade: Color = SILHOUETTE if locked else Color.WHITE
		if _from != null and _fade < 1.0:
			_draw_face(_from, inner, shade)
		_draw_face(_texture, inner, Color(shade, shade.a * _fade))

	func _draw_round() -> void:
		## The face in a disc: the plate, the Birthstone's light under it, the face cut to a
		## circle and the frame over its edge.
		var radius: float = minf(size.x, size.y) * 0.5
		var centre: Vector2 = size * 0.5
		var light: Color = tint if not locked else DeepUi.DIM
		draw_circle(centre, radius, Color(0.05, 0.055, 0.08, 1.0))
		var reach: float = radius * 2.6
		draw_texture_rect(DeepUi.glow_texture(), Rect2(centre - Vector2(reach, reach) * 0.5, Vector2(reach, reach)), false, Color(light, 0.22))
		var border: Color = ring if ring.a > 0.0 else Color(tint, 0.55)
		if _texture == null:
			draw_arc(centre, radius * 0.55, 0, TAU, 48, Color(light, 0.35), 2.0, true)
			draw_arc(centre, radius - 1.0, 0, TAU, 64, border, 2.0, true)
			return
		var shade: Color = SILHOUETTE if locked else Color.WHITE
		if _from != null and _fade < 1.0:
			_draw_disc(_from, centre, radius - 2.0, shade)
		_draw_disc(_texture, centre, radius - 2.0, Color(shade, shade.a * _fade))
		draw_arc(centre, radius - 1.0, 0, TAU, 64, border, 2.0, true)

	func _draw_disc(picture: Texture2D, centre: Vector2, radius: float, shade: Color) -> void:
		## The face close in on the eyes, cut to a circle: a polygon of many sides with the
		## picture mapped onto it.
		var zoom: float = 1.0 if locked else 1.3
		var side: float = 1.0 / zoom
		var top: float = clampf(0.44 - side * 0.5, 0.0, 1.0 - side)
		var source := Rect2(Vector2(0.5 - side * 0.5, top), Vector2(side, side))
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(48):
			var angle: float = TAU * float(i) / 48.0
			var at: Vector2 = centre + Vector2.from_angle(angle) * radius
			points.append(at)
			uvs.append(source.position + (at - (centre - Vector2(radius, radius))) / (radius * 2.0) * source.size)
		draw_colored_polygon(points, shade, uvs, picture)

	func _draw_face(picture: Texture2D, window: PackedVector2Array, shade: Color) -> void:
		## The picture cut to the leaning window, whatever shape either is: a square picture in a
		## tall or a wide plate is cropped, never squeezed. The smaller the plate, the closer it
		## comes in on the face (from the whole bust at 120 and over, to the face alone at about 36).
		## A silhouette is known by its outline, so a locked delver always shows the whole bust.
		var into := Rect2(window[0], Vector2.ZERO)
		for point in window:
			into = into.expand(point)
		var zoom: float = 1.0 if locked else clampf(remap(minf(into.size.x, into.size.y), 120.0, 36.0, 1.0, 1.65), 1.0, 1.65)
		var closeness: float = (zoom - 1.0) / 0.65
		var side: float = 1.0 / zoom
		var span := Vector2(side, side)
		if into.size.x < into.size.y:
			span.x = side * into.size.x / into.size.y
		else:
			span.y = side * into.size.y / into.size.x
		## The bust stands on the plate's bottom edge; a close-up centres on the eyes.
		var top: float = clampf(lerpf(1.0 - span.y, 0.44 - span.y * 0.5, closeness), 0.0, 1.0 - span.y)
		var source := Rect2(Vector2(0.5 - span.x * 0.5, top), span)
		var uvs := PackedVector2Array()
		for point in window:
			uvs.append(source.position + (point - into.position) / into.size * source.size)
		draw_colored_polygon(window, shade, uvs, picture)

# --- the Poster look (November 27, 2026; build/poster_impl, boards QF-Delvers) -------------------------

static func field_tone(stone: Dictionary) -> Color:
	## A delver's color as a field the page stands on (their Birthstone's tint, `HomeParts.birth_tone`,
	## brought to the bold, flat level of the kit's families): the hue kept, the saturation held
	## between greyed and loud, the value lit. Rally's deep red reads as the page's red; a near-black
	## stone (Thousand Cuts) as a dusk violet, never as ink.
	if stone.is_empty():
		return DeepUi.GOLD
	var tint: Color = load("res://view/home/home_parts.gd").birth_tone(stone)
	return Color.from_hsv(tint.h, clampf(tint.s, 0.22, 0.68), clampf(tint.v + 0.3, 0.78, 0.89))

static func delver_tone(profile: Dictionary, key: String) -> Color:
	## The field of one delver: the Birthstone they wear (their first while they have not joined).
	var joined: bool = DeepProfile.unlocked_characters(profile).has(key)
	return field_tone(worn_stone(profile, key) if joined else DeepStone.birthstone(key))

class Frame extends Control:
	## A delver's picture in its Poster frame (the mockups' `.qfd-fr`): an ink frame with cut
	## corners over a hard shadow in their color's shade, and a window cut the same way holding a
	## faceted field of their color. On it stands their face (a square painting, cropped to the
	## window and standing on its foot) or, until faces are painted, the Birthstone they wear.
	## Locked, the field is lit and the picture is a flat silhouette.
	const SILHOUETTE := Color(0.02, 0.022, 0.032, 1.0)
	var key: String = ""
	var stone: Dictionary = {}
	var locked: bool = false
	var tone: Color = Color("e4515b")
	var edge: float = 12.0
	var cut: float = 18.0
	var _face: Texture2D = null
	var _thumb: Control = null

	func _init(character_key: String, worn: Dictionary, is_locked: bool, field: Color, least: Vector2) -> void:
		key = character_key
		stone = worn
		locked = is_locked
		tone = field
		custom_minimum_size = least
		mouse_filter = Control.MOUSE_FILTER_PASS
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var scale: float = least.x / 236.0
		edge = roundf(12.0 * scale) if not DeepUi.phone else DeepUi.pt(6)
		cut = roundf(18.0 * scale) if not DeepUi.phone else DeepUi.pt(9)
		## No delver and no stone: the frame alone, for a picture the caller lays in its window
		## (`window_rect`), as the Bestiary's creature.
		_face = Portrait.face(key, "idle") if not key.is_empty() else null
		if _face == null and not stone.is_empty():
			_thumb = Thumbs.GemThumb.new(stone, minf(least.x, least.y) * 0.8)
			_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if locked:
				_thumb.modulate = SILHOUETTE
			add_child(_thumb)
		resized.connect(_place)

	func _ready() -> void:
		_place()

	func _place() -> void:
		if _thumb == null:
			return
		var room: Rect2 = _window_rect()
		var reach: float = minf(room.size.x, room.size.y) * 0.86
		_thumb.custom_minimum_size = Vector2(reach, reach)
		_thumb.size = Vector2(reach, reach)
		_thumb.position = room.position + (room.size - Vector2(reach, reach)) * Vector2(0.5, 0.52)

	func _area() -> Rect2:
		## The frame itself, clear of its hard shadow.
		return Rect2(Vector2.ZERO, size - Vector2(edge, edge))

	func _window_rect() -> Rect2:
		return _area().grow(-edge)

	func window_rect() -> Rect2:
		## The window the picture stands in, in the frame's own coordinates.
		return _window_rect()

	static func cut_box(r: Rect2, c: float) -> PackedVector2Array:
		var k: float = minf(c, minf(r.size.x, r.size.y) * 0.5)
		var p: Vector2 = r.position
		var e: Vector2 = r.end
		return PackedVector2Array([Vector2(p.x + k, p.y), Vector2(e.x - k, p.y), Vector2(e.x, p.y + k), Vector2(e.x, e.y - k),
			Vector2(e.x - k, e.y), Vector2(p.x + k, e.y), Vector2(p.x, e.y - k), Vector2(p.x, p.y + k)])

	func _draw() -> void:
		var shades: Dictionary = DeepUi.family(tone)
		var frame: Rect2 = _area()
		draw_colored_polygon(cut_box(Rect2(frame.position + Vector2(edge, edge), frame.size), cut), shades.shadow)
		draw_colored_polygon(cut_box(frame, cut), DeepUi.INK)
		var room: Rect2 = _window_rect()
		var window: PackedVector2Array = cut_box(room, cut * 0.67)
		draw_colored_polygon(window, shades.hi if locked else shades.c5)
		## The window's facets (`.qfd-wf1`..`4`), each cut to the window.
		var w: float = room.size.x
		var h: float = room.size.y
		var o: Vector2 = room.position
		var facets: Array = [
			[[Vector2(0, 0), Vector2(0.62, 0), Vector2(0, 0.44)], Color(shades.c2, 0.5) if locked else shades.c4],
			[[Vector2(1, 0.22), Vector2(1, 1), Vector2(0.3, 1)], Color(shades.lo, 0.7) if locked else Color(DeepUi.INK, 0.35)],
			[[Vector2(0.62, 0), Vector2(1, 0), Vector2(1, 0.22), Vector2(0.48, 0.58)], Color(shades.c1, 0.35) if locked else Color(shades.c3, 0.55)],
			[[Vector2(0, 0.44), Vector2(0.48, 0.58), Vector2(0.3, 1), Vector2(0, 1)], Color(shades.field, 0.8) if locked else Color(shades.c4, 0.6)]]
		for facet in facets:
			var points := PackedVector2Array()
			for at in facet[0]:
				points.append(o + Vector2(at.x * w, at.y * h))
			for piece in Geometry2D.intersect_polygons(points, window):
				if piece.size() >= 3:
					draw_colored_polygon(piece, facet[1])
		if _face != null:
			## The painting, square, as wide as the window and standing on its foot.
			var side: float = w
			var into := Rect2(Vector2(o.x, room.end.y - side), Vector2(side, side))
			var uvs := PackedVector2Array()
			for point in window:
				uvs.append((point - into.position) / into.size)
			draw_colored_polygon(window, SILHOUETTE if locked else Color.WHITE, uvs, _face)

class Pips extends Control:
	## A tier's count of matching dice (the mockups' `.qfd-pips`): `span` small leaning squares,
	## the first `lit` of them lit.
	var lit: int = 0
	var span: int = 5
	var on: Color = DeepUi.GOLD_HI
	var off: Color = DeepUi.LINE
	var edge: float = 16.0
	func _init(lit_count: int, total: int, square: float) -> void:
		lit = lit_count
		span = total
		edge = square
		custom_minimum_size = Vector2(span * square + (span - 1) * square * 0.32, square)
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var lean: float = edge * 0.19
		for i in range(span):
			var x: float = i * edge * 1.32
			var y: float = (size.y - edge) * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + edge, y), Vector2(x + edge - lean, y + edge), Vector2(x, y + edge)]), on if i < lit else off)

class ShardPips extends Control:
	## The pieces of a sleeping delver's stone as three small crystals (the shards mocks' pips):
	## each piece found lit in the stone's color, each still to find a dashed outline.
	var lit: Array = [false, false, false]
	var tone: Color = DeepUi.PAPER
	var tall: float = 14.0
	func _init(found: Array, stone_tone: Color, height: float, count: int = 3) -> void:
		## `count` 1: a single crystal, the open mark beside a piece still to find.
		lit = []
		for source in DeepProfile.SHARD_SOURCES.slice(0, count):
			lit.append(found.has(source))
		tone = stone_tone
		tall = height
		name = "ShardPips"
		var wide: float = height * 0.62
		custom_minimum_size = Vector2(wide * lit.size() + height * 0.24 * (lit.size() - 1), height)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	static func crystal(box: Rect2) -> PackedVector2Array:
		## A crystal's outline in `box`: a point at the top and the bottom, its shoulders a third down.
		var p: Vector2 = box.position
		var s: Vector2 = box.size
		return PackedVector2Array([p + Vector2(s.x * 0.5, 0), p + Vector2(s.x, s.y * 0.27), p + Vector2(s.x, s.y * 0.76),
			p + Vector2(s.x * 0.5, s.y), p + Vector2(0, s.y * 0.76), p + Vector2(0, s.y * 0.27)])
	func _draw() -> void:
		var wide: float = tall * 0.62
		var top: float = (size.y - tall) * 0.5
		for i in range(lit.size()):
			var box := Rect2(Vector2(i * (wide + tall * 0.24), top), Vector2(wide, tall))
			var shape: PackedVector2Array = crystal(box)
			if lit[i]:
				draw_colored_polygon(shape, tone)
				## Its lit face: the left half a shade lighter, as a cut stone catches the light.
				draw_colored_polygon(PackedVector2Array([shape[0], shape[3], shape[4], shape[5]]), tone.lightened(0.28))
			else:
				var ring := shape.duplicate()
				ring.append(shape[0])
				draw_dashed_line(ring[0], ring[1], Color(DeepUi.DIM, 0.9), 1.4, 2.5)
				for j in range(1, ring.size() - 1):
					draw_dashed_line(ring[j], ring[j + 1], Color(DeepUi.DIM, 0.9), 1.4, 2.5)

class ShardStone extends Control:
	## A sleeping delver's Birthstone in its three pieces, standing in their frame (docs/SHARDS.md):
	## the stone cut along two cracks, one piece a source (the hall's boss above, the vein's below
	## left, the elite's below right). A piece found is the stone itself; one still to find is its
	## dark shadow, set a little apart. Whole, the pieces close up with the light behind showing
	## through the cracks, rings stand round it, and a press (or a tap) on it wakes the delver.
	## The stone is the waking still's picture of it (assets/stills/stone_<delver>.webp, the first
	## Birthstone as its live thumb draws it), or its photograph where there is none.
	const SHADOW := Color(0.13, 0.14, 0.2, 1.0)
	## The pieces, in units of the stone's square: the two cracks meet a little right of centre. An
	## edge of the square (0 or 1) stands for the edge of the whole picture.
	const PIECES: Dictionary = {
		"boss": [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.45), Vector2(0.72, 0.4), Vector2(0.55, 0.47), Vector2(0.42, 0.36), Vector2(0.28, 0.44), Vector2(0, 0.4)],
		"vein": [Vector2(0, 0.4), Vector2(0.28, 0.44), Vector2(0.42, 0.36), Vector2(0.55, 0.47), Vector2(0.48, 0.6), Vector2(0.56, 0.7), Vector2(0.47, 0.82), Vector2(0.52, 1), Vector2(0, 1)],
		"elite": [Vector2(0.55, 0.47), Vector2(0.72, 0.4), Vector2(1, 0.45), Vector2(1, 1), Vector2(0.52, 1), Vector2(0.47, 0.82), Vector2(0.56, 0.7), Vector2(0.48, 0.6)]}
	## Which way each piece stands off from the others while the stone is broken.
	const APART: Dictionary = {"boss": Vector2(0.15, -1.0), "vein": Vector2(-1.0, 0.55), "elite": Vector2(1.0, 0.6)}
	## The still's picture of a stone is this many times the stone's square across (stones.gd).
	const ART_ROOM: float = 1.7
	var stone: Dictionary = {}
	var found: Array = []
	var whole: bool = false
	var tone: Color = DeepUi.PAPER
	## () -> void: the whole stone pressed.
	var pressed: Callable = Callable()
	var _art: Texture2D = null
	## How many of the stone's squares across its picture is.
	var _room: float = ART_ROOM
	var _clock: float = 0.0
	var _hover: bool = false
	var _down: bool = false

	func _init(birthstone: Dictionary, pieces: Array, is_whole: bool, light: Color, least: Vector2, character: String = "") -> void:
		name = "ShardStone"
		stone = birthstone
		found = pieces
		whole = is_whole
		tone = light
		custom_minimum_size = least
		mouse_filter = Control.MOUSE_FILTER_STOP if whole else Control.MOUSE_FILTER_PASS
		if whole:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			mouse_entered.connect(func() -> void:
				_hover = true
				queue_redraw())
			mouse_exited.connect(func() -> void:
				_hover = false
				queue_redraw())
		var path: String = "res://assets/stills/stone_%s.webp" % (character if not character.is_empty() else str(stone.get("character", ""))).to_lower()
		if ResourceLoader.exists(path):
			_art = load(path)
		elif not stone.is_empty():
			## No picture kept: the stone's photograph, as its thumb shows it.
			var thumbs = load("res://view/gems/thumbs.gd")
			var key: String = thumbs.gem_key(stone)
			var shot: Texture2D = thumbs.request(key, "gem", {"stone": stone}, func(texture: Texture2D) -> void:
				if is_instance_valid(self):
					_use_photo(texture))
			if shot != null:
				_use_photo(shot)
		set_process(whole and not DeepUi.headless())

	func _use_photo(texture: Texture2D) -> void:
		_art = texture
		_room = float(texture.get_width()) / load("res://view/gems/thumbs.gd").GEM_EDGE if texture != null else 1.0
		queue_redraw()

	func lit(source: String) -> bool:
		return found.has(source)

	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not whole or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_down = true
			accept_event()
		elif _down:
			_down = false
			accept_event()
			if Rect2(Vector2.ZERO, size).has_point(event.position) and pressed.is_valid():
				pressed.call()

	func _draw() -> void:
		var reach: float = minf(size.x, size.y) * 0.86
		if reach <= 1.0:
			return
		var centre: Vector2 = size * 0.5
		var square := Rect2(centre - Vector2(reach, reach) * 0.5, Vector2(reach, reach))
		var art := Rect2(centre - Vector2(reach, reach) * _room * 0.5, Vector2(reach, reach) * _room)
		if whole:
			## Whole and ringing: its light behind it (it shows through the cracks), and rings round
			## it, one of them spreading out and fading over and over.
			var glow: float = reach * (1.3 + (0.12 if _hover else 0.0))
			draw_texture_rect(DeepUi.glow_texture(), Rect2(centre - Vector2(glow, glow) * 0.5, Vector2(glow, glow)), false, Color(tone.lightened(0.45), 0.85))
			for ring in [0.56, 0.68]:
				draw_arc(centre, reach * ring, 0.0, TAU, 72, Color(DeepUi.PAPER, 0.45), maxf(1.5, reach * 0.009), true)
			var spread: float = fmod(_clock / 2.4, 1.0)
			draw_arc(centre, reach * lerpf(0.56, 0.92, spread), 0.0, TAU, 72, Color(DeepUi.PAPER, 0.42 * (1.0 - spread)), maxf(1.5, reach * 0.009), true)
		if _art == null:
			return
		## Broken, the pieces stand apart; whole, a hair apart, for the light between them.
		var gap: float = maxf(1.2, reach * 0.006) if whole else maxf(2.0, reach * 0.024)
		for source in DeepProfile.SHARD_SOURCES:
			var away: Vector2 = (APART[source] as Vector2).normalized() * gap
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			for corner in PIECES[source]:
				var at := Vector2(_edge((corner as Vector2).x, square.position.x, reach, art.position.x, art.end.x),
					_edge((corner as Vector2).y, square.position.y, reach, art.position.y, art.end.y))
				uvs.append((at - art.position) / art.size)
				points.append(at + away)
			draw_colored_polygon(points, Color.WHITE if found.has(source) else SHADOW, uvs, _art)

	static func _edge(unit: float, from: float, reach: float, low: float, high: float) -> float:
		## A point of a piece on the screen: on the square's edge, the picture's edge.
		if unit <= 0.0:
			return low
		if unit >= 1.0:
			return high
		return from + unit * reach

class WholeDot extends Control:
	## A whole stone's mark on its delver's tile: a gold dot on an ink ring at its top right corner.
	func _init(edge: float) -> void:
		name = "WholeDot"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(edge, edge)
		anchor_left = 1.0
		anchor_right = 1.0
		offset_left = -edge * 0.72
		offset_right = edge * 0.28
		offset_top = -edge * 0.28
		offset_bottom = edge * 0.72
	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(size * 0.5, r, DeepUi.INK)
		draw_circle(size * 0.5, r * 0.72, DeepUi.GOLD_HI)

static func lineup_tile(parent: Node, key: String, looked: bool, chosen: bool, unlocked: bool, fresh: bool, worn: Dictionary, tone: Color, pressed: Callable, profile: Dictionary = {}) -> Button:
	## One delver in the work area's line-up (the mockups' `.qfd-dvt`): a slate slab with their
	## picture on a block of their color (dark while they are theirs, bright behind a locked
	## silhouette), their name leaning, their title and their standing. The one looked at is a slab
	## of their color with ink on it. A button: hover lifts it a shade, the keyboard rings it.
	## A sleeper's standing is their stone's pieces (`profile` given): the pips and "2 of 3", or a
	## gold dot on the tile and "Whole" once the stone is whole (docs/SHARDS.md).
	var character: Dictionary = DeepContent.character(key)
	var sleep: Dictionary = shard_state(profile, key) if not unlocked and not profile.is_empty() else {}
	var stone: Dictionary = worn if not worn.is_empty() else DeepStone.birthstone(key)
	var b := Button.new()
	b.name = "Delver_" + key
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.toggle_mode = false
	var phone: bool = DeepUi.phone
	var lean: float = DeepUi.pt(3) if phone else 6.0
	var rest: Color = tone if looked else DeepUi.SLATE
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fill: Color = rest
		if not looked and state in ["hover", "pressed", "hover_pressed"]:
			fill = DeepUi.LINE
		elif looked and state != "normal":
			fill = tone.lightened(0.06)
		b.add_theme_stylebox_override(state, DeepUi.poster_box(fill, Color(0, 0, 0, 0), 0.0, lean, 0.0))
	b.add_theme_stylebox_override("focus", DeepUi.focus_box(lean, 4.0))
	b.tooltip_text = str(character.get("text", "")) if unlocked else unlock_hint(key) + "."
	parent.add_child(b)
	var ink: Color = DeepUi.family(tone).ink if looked else DeepUi.PAPER
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 0 if phone else 4)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = DeepUi.pt(3) if phone else 10.0
	b.add_child(column)
	## The picture on its block.
	var pic_size: Vector2 = Vector2(DeepUi.pt(40), DeepUi.pt(36)) if phone else Vector2(104, 110)
	var pic := Panel.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size = pic_size
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.add_theme_stylebox_override("panel", DeepUi.poster_box(tone if not unlocked else tone.lerp(DeepUi.INK, 0.7), Color(0, 0, 0, 0), 0.0, DeepUi.pt(2) if phone else 5.0, 0.0))
	column.add_child(pic)
	var face: Texture2D = Portrait.face(key, "idle")
	var reach: float = minf(pic_size.x, pic_size.y) * 0.86
	if face != null:
		var shot := TextureRect.new()
		shot.texture = face
		shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		shot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if not unlocked:
			shot.modulate = Frame.SILHOUETTE
		pic.add_child(shot)
	elif not stone.is_empty():
		var thumb := Thumbs.GemThumb.new(stone, reach)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.position = (pic_size - Vector2(reach, reach)) * 0.5
		if not unlocked:
			thumb.modulate = Frame.SILHOUETTE
		pic.add_child(thumb)
	if not unlocked:
		var lock := DeepUi.icon(pic, "lock", DeepUi.pt(11) if phone else 22.0, DeepUi.PAPER)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lock_edge: float = DeepUi.pt(11) if phone else 22.0
		lock.position = Vector2((pic_size.x - lock_edge) * 0.5, pic_size.y * 0.6)
	if fresh:
		var tag := DeepUi.chip(pic, "NEW", DeepUi.GO_HI, 11)
		tag.name = "New"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = Vector2(pic_size.x - (DeepUi.pt(22) if phone else 44.0), 2)
	## The name, leaning, shrunk to the tile.
	var name_size: int = 14 if phone else 26
	var named := DeepUi.label(column, str(character.get("name", key)), name_size, ink, HORIZONTAL_ALIGNMENT_CENTER)
	named.name = "DelverName"
	named.add_theme_font_override("font", DeepUi.display_font())
	if not DeepUi.headless():
		named.material = DeepUi.lean_material()
	if not phone:
		var room: float = 104.0
		var px: int = DeepUi.readable(name_size)
		while px > DeepUi.min_text() and DeepUi.display_font().get_string_size(named.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
		named.add_theme_font_size_override("font_size", px)
	## Their title under it on the desk; the phone's tile is a finger wide and keeps the name.
	if not phone:
		DeepUi.label(column, str(character.get("title", "")), 14, ink if looked else DeepUi.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var foot := DeepUi.hbox(column, int(DeepUi.pt(2)) if phone else 5)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var standing: Array = ["heart", "%d" % int(character.get("hp", 0)), DeepUi.MUTED]
	if not unlocked:
		standing = ["lock", "Asleep", DeepUi.DIM]
	elif chosen:
		standing = ["check", "Going down", DeepUi.GO_HI]
	elif fresh:
		standing = ["star", "New", DeepUi.GO_HI]
	var said_tone: Color = ink if looked else standing[2]
	if not sleep.is_empty() and bool(sleep.asleep):
		## A sleeper: their stone's pieces in its own color, and how many ("2 of 3"; the phone's
		## "2/3"), or "Whole" in gold once it is.
		var whole: bool = bool(sleep.whole)
		var pips := ShardPips.new(sleep.found, stone_tone(stone) if not looked else ink, DeepUi.pt(8) if phone else 14.0)
		foot.add_child(pips)
		var count: String = "Whole" if whole else (("%d/%d" if phone else "%d of %d") % [int(sleep.count), DeepProfile.SHARD_SOURCES.size()])
		var said := DeepUi.label(foot, count, 11 if phone else 13, ink if looked else (DeepUi.GOLD_HI if whole else DeepUi.MUTED))
		said.name = "Pieces"
		said.add_theme_font_override("font", DeepUi.bold_font())
		b.tooltip_text = "%s is asleep. %s: %s." % [str(character.get("name", key)), unlock_hint(key), unlock_progress(key, profile).to_lower()]
		if whole:
			b.tooltip_text = "%s's stone is whole. Wake %s on %s page." % [str(character.get("name", key)), pronoun(key, 1), pronoun(key, 2)]
			var dot := WholeDot.new(DeepUi.pt(8) if phone else 20.0)
			b.add_child(dot)
	else:
		DeepUi.icon(foot, str(standing[0]), DeepUi.pt(10) if phone else 13.0, said_tone).mouse_filter = Control.MOUSE_FILTER_IGNORE
		## The phone's tile is a finger wide: the one going down is said by its tick alone.
		if not (phone and chosen):
			DeepUi.label(foot, str(standing[1]), 11 if phone else 13, said_tone).add_theme_font_override("font", DeepUi.bold_font())
	for node in column.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	## (The phone's 70 points hold the picture, the name and the foot: at 68 the foot's words stood
	## past the tile's foot, ink off the slab of the one looked at, December 17, 2026.)
	b.custom_minimum_size = Vector2(0, DeepUi.pt(70) if phone else 212.0)
	if pressed.is_valid():
		b.pressed.connect(pressed)
	return b
