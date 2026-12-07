extends Node3D
## A merchant's stall, set up where a fight would stand: a timber counter between two posts
## with a sign hung over it and a lantern at one end; the goods laid out on a cloth, each a
## real stone turning slowly in its own light with its price in front of it and its name on a
## tag under that (now and then a die, traded for one of yours); a pair of scales at one end
## for selling and a lens on a stand at the other for appraising.
##
## In room space, facing the party. It shows what it is told: the stock, what is sold, what
## the lens costs. What dragging and clicking mean is the run's business.

const Lowpoly = preload("res://view/battle/lowpoly.gd")
const GemMesh = preload("res://view/gems/gem_mesh.gd")
const GemIcons = preload("res://view/gems/gem_icons.gd")
const DiceGeometry = preload("res://view/dice/dice_geometry.gd")
const DiceIcons = preload("res://view/dice/dice_icons.gd")
const BattleFx = preload("res://view/battle/battle_fx.gd")
const RoomLook = preload("res://view/battle/room_look.gd")
const DiceStyle = preload("res://view/dice/dice_style.gd")
## The poster look (lighting B; the round-11 study, ROOMS11.md): the stall's wood is a slate navy
## light enough for the room's light to lift it (at the room's timber navy its front was a black
## slab), its cloth near-black, its lantern a dim amber box that never outshines the goods, and
## each of the goods lights itself three times as strongly as before: the wares are the
## brightest things in the room. The stage dims the room's own lamps while a stall stands
## (MineStage.stall).
const SHINE: float = 2.1
## The back board's render layer (see `build`), which the goods' lights do not light.
const BOARD_LAYER: int = 1 << 12
const SHINE_HOVER: float = 3.2
const GOODS_GLOW: float = 2.0

const WIDTH := 7.2
const TOP := 1.06
const SCALES_X := -3.05
const LENS_X := 3.05

var scales: Node3D
var lens: Node3D
var _items: Dictionary = {}
## The words over the lens and the scales: spots the stage writes over the view (see
## `MineStage.NAME_GROUP`), with their words and tone as metas.
var _lens_label: Node3D
var _scales_label: Node3D
var _pans: Array = []
var _glows: Dictionary = {}
var _clock: float = 0.0
## The buyer's pyrite, once told (-1 until then: every price reads as payable), and the lens's fee.
var _purse: int = -1
var _lens_cost: int = 0
## The lens or the scales with nothing in it for this player: its word greyed, no glow.
var _shut: Dictionary = {}
## A price the purse cannot meet.
const DEARER := Color(0.86, 0.38, 0.33, 0.9)
## The tag under the goods (Facet, the owner's board X-Merchant; MineStage.FacetTag): an ink
## plate with a bar of the goods' own color along its top, their name in the display face, and
## under it the price as a large leaning figure in gold. Two stones of one color look alike from
## across the room; the name tells them apart without pointing at each one. `TAG_SIZE` is the
## name's size (the phone's: the stage sets it 1.6 times larger), `TAG_DROP` how far under the
## goods the tag's middle hangs, in room units.
const TAG_SIZE: int = 22
const TAG_SIZE_PHONE: int = 15
const TAG_DROP: float = 0.42
const TAG_DROP_PHONE: float = 0.5
## What the counter says of each stone without a click (owner's review, db `shop1`, November
## 18, 2026; CounterMarks): a grade row under its tag (`ROW_DROP` under it), and over a stone
## that stands apart its pills (Void, Flawless or Intricate, Perfect cut, Heavy; at most two),
## `PILL_RISE` over the goods: side by side on the desktop, stacked `PILL_STEP` apart on the
## phone. A stone with a pill other than Void shimmers in that pill's tone (a halo behind it
## and glints winking round it); a Void stone is drawn as the dark space the dock draws Void
## in, its facets lit at the rim. A lucky find is never named: it shows by what it is.
const MARK_SIZE: int = 14
## Under the middle of the goods' tag: clear of its price line.
const ROW_DROP: float = 0.28
## Poster (board merchant.png): what the Scales and the Lens are for, on their signposts (the
## words the strips under the room's name said before); `say_shut` puts why one is shut there.
const SCALES_SUB: String = "any stone, appraised or raw"
const LENS_SUB: String = "a raw stone"
## What a die on the counter's card says beside its price.
const DIE_SUB: String = "Trade one of yours"
const PILL_RISE: Vector3 = Vector3(0, 0.36, 0.1)
const PILL_STEP: float = 0.25
const GLINT_SPOTS: Array = [Vector3(0.27, 0.2, 0.28), Vector3(-0.26, 0.06, 0.28), Vector3(0.1, -0.2, 0.34), Vector3(-0.12, 0.31, 0.22)]
## One glint and one halo material for each tone a stone shimmers in.
static var _glint_materials: Dictionary = {}
static var _halo_materials: Dictionary = {}
## The heaviest a stone comes out of this mine at this depth (Heavy), and the heaviest gem on
## the buyer's rail (the grade row's arrow); 0 while not told.
var _cap: int = 0
var _heaviest: int = 0
func build(biome: Dictionary, stock: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wood: Material = RoomLook.cel(biome, "timber")
	## Under the room's full lamp the counter's front faces it: its top band is held to a
	## mid-tone, so it reads as a lit grey-mauve plane (the approved frame), never a bright slab
	## that outshines the goods on it.
	var bands: Vector4 = (wood as ShaderMaterial).get_shader_parameter("band_to")
	(wood as ShaderMaterial).set_shader_parameter("band_to", Vector4(bands.x, bands.y, bands.z, minf(bands.w, 0.8)))
	var counter := MeshInstance3D.new()
	counter.mesh = Lowpoly.slab(Vector3(WIDTH, 1.0, 1.0), _slate(Color("6a4428")), rng, 0.03)
	counter.material_override = wood
	counter.position = Vector3(0, 0.5, 0)
	add_child(counter)
	var top := MeshInstance3D.new()
	top.mesh = Lowpoly.slab(Vector3(WIDTH + 0.2, 0.08, 1.15), _slate(Color("8a5c36")), rng, 0.01)
	top.material_override = wood
	top.position = Vector3(0, TOP - 0.03, 0)
	add_child(top)
	var cloth := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(4.9, 0.02, 0.85)
	cloth.mesh = sheet
	cloth.material_override = RoomLook.cel_flat(biome, RoomLook.CLOTH)
	cloth.position = Vector3(0, TOP + 0.02, 0)
	add_child(cloth)
	## Two posts and a crossbar, and the sign hung from it.
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = Lowpoly.slab(Vector3(0.16, 3.3, 0.16), _slate(Color("5a3a22")), rng, 0.02)
		post.material_override = wood
		post.position = Vector3(side * (WIDTH * 0.5 + 0.05), 1.65, -0.45)
		add_child(post)
	var bar := MeshInstance3D.new()
	bar.mesh = Lowpoly.slab(Vector3(WIDTH + 0.5, 0.14, 0.16), _slate(Color("5a3a22")), rng, 0.02)
	bar.material_override = wood
	bar.position = Vector3(0, 3.25, -0.45)
	add_child(bar)
	var sign_board := MeshInstance3D.new()
	sign_board.mesh = Lowpoly.slab(Vector3(1.5, 0.75, 0.07), _slate(Color("7a5a3a")), rng, 0.02)
	sign_board.material_override = wood
	sign_board.position = Vector3(0, 2.72, -0.42)
	add_child(sign_board)
	## A back board between the posts, behind the goods, lit by the stall's lamp: the stall's
	## open back looked onto the far end of the cave, which falls dark by design, and the goods
	## stood in a black hole (November 30, 2026). A shade darker than the counter, so the goods
	## and the counter's edge stand off it.
	var back_board := MeshInstance3D.new()
	back_board.mesh = Lowpoly.slab(Vector3(WIDTH, 1.3, 0.08), _slate(Color("5a3a22")), rng, 0.02)
	## Its own bands, held a step under the counter's, so it is a dark mid-tone behind the goods
	## and never a bright plane filling the view from the counter (the merchant's eye is near).
	var board_paint: ShaderMaterial = RoomLook.cel(biome, "timber")
	var board_bands: Vector4 = board_paint.get_shader_parameter("band_to")
	board_paint.set_shader_parameter("band_to", Vector4(board_bands.x, minf(board_bands.y, 0.25), minf(board_bands.z, 0.35), minf(board_bands.w, 0.4)))
	back_board.material_override = board_paint
	back_board.position = Vector3(0, TOP + 0.62, -0.5)
	## On a layer of its own that the goods' own lights leave out: lit by them it drew a pale
	## disc behind each stone, brighter than the stone.
	back_board.layers = BOARD_LAYER
	add_child(back_board)
	var mark := Sprite3D.new()
	mark.texture = GemIcons.texture("purse", 128)
	mark.pixel_size = 0.55 / float(mark.texture.get_width())
	mark.modulate = Color("5fd4c8")
	mark.shaded = true
	mark.position = Vector3(0, 2.72, -0.37)
	add_child(mark)
	## The lantern, and the light it gives the goods.
	var lamp := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.32, 0.24)
	lamp.mesh = box
	var glass := _material(Color("c87830"), 0.3)
	glass.emission_enabled = true
	glass.emission = Color("c87830")
	glass.emission_energy_multiplier = 3.0
	lamp.material_override = glass
	lamp.position = Vector3(-WIDTH * 0.5 + 0.4, 2.9, -0.2)
	add_child(lamp)
	var light := OmniLight3D.new()
	light.light_color = RoomLook.lamp(biome, Color("ffc890"))
	light.light_energy = 0.8
	light.omni_range = 7.0
	## Behind the counter's front, so it lights the goods, the counter's top and the posts, and
	## leaves the front to the room's navy.
	light.position = Vector3(-1.2, 2.6, -0.2)
	light.shadow_enabled = false
	add_child(light)
	_build_scales(rng)
	_build_lens()
	show_stock(stock)

static func _slate(built: Color) -> Color:
	## The stall's wood in the poster look: slate navy, as light or dark as the piece was built.
	var k: float = RoomLook.shade_of(built)
	return Color(RoomLook.SLATE.r * k, RoomLook.SLATE.g * k, RoomLook.SLATE.b * k)

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _label(text: String, color: Color, size: int = 18) -> Node3D:
	## A word over a spot on the counter, written by the stage in 2D so it stays crisp on a
	## window bigger than the canvas the room is drawn at. `size` is in canvas pixels.
	var spot := Node3D.new()
	spot.set_meta("text", text)
	spot.set_meta("tone", color)
	spot.set_meta("font_size", size)
	spot.set_meta("alpha", 1.0)
	spot.add_to_group("stage_name")
	return spot

func _build_scales(rng: RandomNumberGenerator) -> void:
	scales = Node3D.new()
	scales.position = Vector3(SCALES_X, TOP, 0.05)
	add_child(scales)
	var brass := _material(Color("c9a26b"), 0.35)
	brass.metallic = 0.85
	var post := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.03
	rod.bottom_radius = 0.05
	rod.height = 0.75
	post.mesh = rod
	post.material_override = brass
	post.position = Vector3(0, 0.375, 0)
	scales.add_child(post)
	var beam := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.9, 0.035, 0.05)
	beam.mesh = bar
	beam.material_override = brass
	beam.position = Vector3(0, 0.74, 0)
	scales.add_child(beam)
	for side in [-1.0, 1.0]:
		var pan := Node3D.new()
		pan.position = Vector3(side * 0.42, 0.74, 0)
		scales.add_child(pan)
		var chain := MeshInstance3D.new()
		var cord := BoxMesh.new()
		cord.size = Vector3(0.01, 0.42, 0.01)
		chain.mesh = cord
		chain.material_override = brass
		chain.position = Vector3(0, -0.21, 0)
		pan.add_child(chain)
		var dish := MeshInstance3D.new()
		var plate := CylinderMesh.new()
		plate.top_radius = 0.2
		plate.bottom_radius = 0.14
		plate.height = 0.04
		plate.radial_segments = 12
		dish.mesh = plate
		dish.material_override = brass
		dish.position = Vector3(0, -0.43, 0)
		pan.add_child(dish)
		_pans.append(pan)
	_glows["scales"] = _glow_light(scales, DeepUi.ORE)
	## The phone's services are keys in one row under the room's line (mobile pass M3, December
	## 3, 2026): the scales and the lens hang no signpost there.
	if DeepUi.phone:
		return
	## The station's tag (MineStage.FacetTag, the owner's board X-Merchant): the scales on gold.
	## Poster (board merchant.png): "SCALES / Sell / any stone, read or raw", pointing down at them.
	_scales_label = _label("Sell", DeepUi.ACCENT, 24)
	_scales_label.set_meta("mark", "scales")
	_scales_label.set_meta("kicker", "Scales")
	_scales_label.set_meta("sub", SCALES_SUB)
	_scales_label.set_meta("point", "down")
	_scales_label.position = Vector3(0, 1.02, 0.1)
	scales.add_child(_scales_label)

func _build_lens() -> void:
	lens = Node3D.new()
	lens.position = Vector3(LENS_X, TOP, 0.05)
	add_child(lens)
	var brass := _material(Color("b0905a"), 0.4)
	brass.metallic = 0.8
	var stand := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.025
	rod.bottom_radius = 0.09
	rod.height = 0.45
	stand.mesh = rod
	stand.material_override = brass
	stand.position = Vector3(0, 0.225, 0)
	lens.add_child(stand)
	var head := Node3D.new()
	head.position = Vector3(0, 0.62, 0)
	head.rotation = Vector3(PI * 0.5 - 0.35, 0, 0)
	lens.add_child(head)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.17
	torus.outer_radius = 0.21
	torus.rings = 16
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = brass
	head.add_child(ring)
	var glass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.17
	disc.bottom_radius = 0.17
	disc.height = 0.012
	disc.radial_segments = 16
	glass.mesh = disc
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.7, 0.85, 1.0, 0.3)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.05
	clear.metallic_specular = 1.0
	clear.emission_enabled = true
	clear.emission = Color(0.5, 0.75, 1.0)
	clear.emission_energy_multiplier = 0.25
	glass.material_override = clear
	head.add_child(glass)
	_glows["lens"] = _glow_light(lens, DeepUi.INFO)
	## No signpost on the phone: Appraise is a key under the room's line (mobile pass M3).
	if DeepUi.phone:
		return
	## The lens's tag: the loupe on blue, and its fee after the name (`set_lens_price`).
	## "LENS / Appraise ◎ 25 / a raw stone", pointing down at it.
	_lens_label = _label("Appraise", DeepUi.INFO, 24)
	_lens_label.set_meta("mark", "loupe")
	_lens_label.set_meta("kicker", "Lens")
	_lens_label.set_meta("sub", LENS_SUB)
	_lens_label.set_meta("point", "down")
	_lens_label.position = Vector3(0, 1.02, 0.1)
	lens.add_child(_lens_label)

func hide_words() -> void:
	## The stall packs up (it sinks with the room's business): its words go at once. They are
	## drawn flat over the room, and sank with it to float over the floor (review card X15).
	for spot in find_children("*", "Node3D", true, false):
		if spot.is_in_group("stage_name"):
			spot.set_meta("alpha", 0.0)

func _glow_light(parent: Node3D, color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.0
	light.omni_range = 1.8
	light.position = Vector3(0, 0.6, 0.5)
	light.shadow_enabled = false
	parent.add_child(light)
	return light

func set_scales_price(price: int) -> void:
	## While a stone is held over the pans they say what it would fetch; the rest of the time
	## the scales only say what they are for. A negative price is nothing on them.
	if _scales_label != null:
		## The sum rides after the name as the tag's fee (MineStage.FacetTag).
		_scales_label.set_meta("price", "" if price < 0 else "%d pyrite" % price)
		_scales_label.set_meta("shut", bool(_shut.get("scales", false)))

func set_lens_price(cost: int) -> void:
	_lens_cost = cost
	if _lens_label != null:
		_lens_label.set_meta("price", "%d pyrite" % cost)
		_lens_label.set_meta("shut", bool(_shut.get("lens", false)))
		_lens_label.set_meta("price_tone", DeepUi.ACCENT_HI if _purse < 0 or _purse >= cost else DEARER)

func set_shut(which: String, shut: bool) -> void:
	## Nothing for this player at the lens (no raw stone) or the scales (nothing to sell): its
	## word goes grey and it does not light when pointed at (the owner, November 17, 2026).
	if bool(_shut.get(which, false)) == shut:
		return
	_shut[which] = shut
	if which == "lens":
		set_lens_price(_lens_cost)
	elif which == "scales" and _scales_label != null:
		_scales_label.set_meta("shut", shut)
	if shut:
		glow(which, false)

func say_shut(which: String, why: String) -> void:
	## The line on a station's signpost: what it is for, or why it has nothing for this player.
	var word: Node3D = _lens_label if which == "lens" else (_scales_label if which == "scales" else null)
	if word != null and not DeepUi.phone:
		word.set_meta("sub", why if not why.is_empty() else (LENS_SUB if which == "lens" else SCALES_SUB))

func is_shut(which: String) -> bool:
	return bool(_shut.get(which, false))

func glow(which: String, on: bool) -> void:
	## A drop target lights while something that would go there is dragged, or pointed at.
	if on and bool(_shut.get(which, false)):
		return
	## Its tag lights with it.
	var word: Node3D = _lens_label if which == "lens" else (_scales_label if which == "scales" else null)
	if word != null:
		word.set_meta("hot", on)
	var light: OmniLight3D = _glows.get(which, null)
	if light != null:
		var tween := light.create_tween()
		tween.tween_property(light, "light_energy", 2.2 if on else 0.0, 0.15)

func weigh() -> void:
	## Something sold: the pans dip and come level.
	for i in range(_pans.size()):
		var pan: Node3D = _pans[i]
		var tween := pan.create_tween()
		tween.tween_property(pan, "position:y", 0.74 + (-0.08 if i == 0 else 0.06), 0.15)
		tween.tween_property(pan, "position:y", 0.74, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func show_stock(stock: Array) -> void:
	## Lays out what is for sale, three stones as a rule, left to right. Goods no longer in the
	## stock at all were cleared off by a Restock (review card S1): they sink away, and the new
	## goods rise into their places.
	var listed: Array = stock.map(func(item: Dictionary) -> String: return str(item.get("id", "")))
	var cleared: bool = false
	for id in _items.keys():
		if not listed.has(str(id)):
			_clear_item(str(id))
			cleared = true
	var fresh: bool = cleared or not _items.is_empty()
	var count: int = maxi(1, stock.size())
	for index in range(stock.size()):
		var item: Dictionary = stock[index]
		var id: String = str(item.get("id", ""))
		if _items.has(id) or not str(item.get("sold", "")).is_empty():
			continue
		var x: float = lerpf(-2.0, 2.0, float(index) / float(maxi(1, count - 1))) if count > 1 else 0.0
		var holder := Node3D.new()
		holder.position = Vector3(x, TOP + 0.42, 0.0)
		add_child(holder)
		var shown: Node3D
		var tone: Color
		if str(item.get("kind", "stone")) == "die":
			## A merchant keeps one die beside the stones, turning on its own stand.
			var die: Dictionary = item.get("die", {})
			var palette: Dictionary = DiceIcons.die_palette(die)
			shown = _faced_die(die)
			shown.scale = Vector3.ONE * 0.25
			tone = Color(palette.body)
		else:
			var stone: Dictionary = item.get("stone", {})
			shown = GemMesh.solid(stone)
			shown.scale = Vector3.ONE * 0.68 / float(shown.get_meta("extent", 1.0))
			shown.rotation = Vector3(deg_to_rad(-60), 0, 0)
			## Its own glow twice as strong: the goods are the brightest things in the room.
			for part in shown.find_children("*", "GeometryInstance3D", true, false):
				var glowing := (part as GeometryInstance3D).material_override as StandardMaterial3D
				if glowing != null and glowing.emission_enabled:
					glowing.emission_energy_multiplier *= GOODS_GLOW
			tone = DeepUi.tier_color(str(DeepStone.grade(stone).tier))
			if DeepStone.is_slotless(stone):
				_hollow(shown, stone)
				tone = _void_tone(stone)
		var spinner := Node3D.new()
		holder.add_child(spinner)
		spinner.add_child(shown)
		var stand := MeshInstance3D.new()
		var foot := CylinderMesh.new()
		foot.top_radius = 0.12
		foot.bottom_radius = 0.16
		foot.height = 0.1
		foot.radial_segments = 8
		stand.mesh = foot
		stand.material_override = _material(Color("2a2622"), 0.6)
		stand.position = Vector3(0, -0.37, 0)
		holder.add_child(stand)
		var shine := OmniLight3D.new()
		shine.light_color = tone
		shine.light_energy = SHINE
		shine.light_cull_mask = 0xFFFFF & ~BOARD_LAYER
		## And the stone's own lamp (GemMesh.solid), likewise.
		for own in shown.find_children("*", "Light3D", true, false):
			(own as Light3D).light_cull_mask = 0xFFFFF & ~BOARD_LAYER
		shine.omni_range = 1.3
		shine.position = Vector3(0, 0.3, 0.45)
		shine.shadow_enabled = false
		holder.add_child(shine)
		## One tag under the goods (the owner's board X-Merchant): their name, and their price as
		## a large figure under it. It stands where the price and the name stood, one under the
		## other, before (TAG_DROP).
		## The phone hangs no tags on the counter (mobile pass M1, December 3, 2026): its wares are
		## a row of cards across the room's foot (DescentScreen._stall_row), and the tags here
		## overlapped and were cut by the dock.
		var tagged: bool = not DeepUi.phone
		var tag: Node3D = _tag(item) if tagged else null
		if tagged:
			tag.set_meta("price", "%d" % int(item.get("price", 0)))
			tag.set_meta("price_tone", _price_tone(int(item.get("price", 0))))
			tag.position = Vector3(0, -TAG_DROP, 0.62)
			holder.add_child(tag)
		var price: Node3D = tag
		var stone_now: Dictionary = item.get("stone", {}) if str(item.get("kind", "stone")) != "die" else {}
		var keys: Array = CounterMarks.pills(stone_now, _cap)
		var glints: Array = []
		var glow: Variant = CounterMarks.shimmer_tone(keys)
		if glow != null:
			shine.light_color = glow
			glints = _shimmer(holder, glow)
		var marks: Array = _pills(keys, holder) if tagged else []
		var row: Node3D = null
		if tagged and not stone_now.is_empty() and bool(stone_now.get("appraised", false)) and not DeepStone.is_birthstone(stone_now):
			row = _grade_row(stone_now, tag.position)
			## Poster: the grade row stands inside the ware's card, at its body's right.
			row.set_meta("in_tag", tag)
			holder.add_child(row)
			marks.append(row)
		_items[id] = {"holder": holder, "spinner": spinner, "shine": shine, "hover": false, "phase": float(index) * 1.3,
			"price_label": price, "tag": tag, "price": int(item.get("price", 0)), "glints": glints, "marks": marks, "row": row, "stone": stone_now}
		if fresh and is_inside_tree():
			## A Restock's goods come up onto the cloth once the old ones have gone.
			holder.scale = Vector3.ONE * 0.01
			var pop := holder.create_tween()
			pop.tween_property(holder, "scale", Vector3.ONE, 0.45).set_delay(0.3 + 0.08 * float(index)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func _void_tone(stone: Dictionary) -> Color:
	## The rim a Void stone is lit at: its own hue, paled (as `VoidMarks.tone_of`).
	return GemMesh.tint(stone).lerp(Color.WHITE, 0.45)

func set_context(cap: int, heaviest: int) -> void:
	## What the counter's marks are read against (CounterMarks): the heaviest a stone comes out
	## of this mine at this depth (Heavy), told before the goods are laid out, and the heaviest
	## gem on the buyer's rail, whose arrow comes and goes as the rail changes.
	_cap = cap
	_heaviest = heaviest
	for id in _items:
		var row: Variant = _items[id].get("row", null)
		if row is Node3D and is_instance_valid(row):
			var plate: Variant = (row as Node3D).get_meta("plate")
			if plate is CounterMarks.GradePlate and (plate as CounterMarks.GradePlate).set_up(CounterMarks.outweighs(_items[id].get("stone", {}), _heaviest)):
				(row as Node3D).set_meta("relayout", true)

func _grade_row(stone: Dictionary, under: Vector3) -> Node3D:
	## The grade row under a stone's tag (card G1, A): the carat as its words, the Cut and the
	## Clarity drawn by its plate. On the phone it steps down with a staggered row of tags
	## (`MineStage._stagger_names`, `under_tags`).
	var spot := _label("%dct" % int(stone.get("carat", 1)), DeepUi.PAPER, MARK_SIZE)
	var plate := CounterMarks.GradePlate.new(stone, 1.6 if DeepUi.phone else 1.0)
	plate.set_up(CounterMarks.outweighs(stone, _heaviest))
	spot.set_meta("plate", plate)
	spot.set_meta("font", DeepUi.bold_font())
	spot.set_meta("under_tags", true)
	spot.position = under - Vector3(0, ROW_DROP + (0.09 if DeepUi.phone else 0.0), 0)
	return spot

func _pills(keys: Array, holder: Node3D) -> Array:
	## A stone's pills over it (cards P0-P6): side by side on the desktop (the stage lays a
	## `pair` out across), stacked on the phone with the first nearest the stone.
	var out: Array = []
	for index in range(keys.size()):
		var key: String = str(keys[index])
		var spot := _label(str(CounterMarks.WORDS.get(key, key)), CounterMarks.tone(key).lightened(0.25), MARK_SIZE)
		spot.set_meta("plate", CounterMarks.PillPlate.new(key, 1.6 if DeepUi.phone else 1.0))
		spot.set_meta("font", DeepUi.bold_font())
		spot.position = PILL_RISE + (Vector3(0, PILL_STEP * float(index), 0) if DeepUi.phone else Vector3.ZERO)
		if not DeepUi.phone and keys.size() > 1:
			spot.set_meta("pair", "pills:%d" % holder.get_instance_id())
			spot.set_meta("pair_index", index)
		holder.add_child(spot)
		out.append(spot)
	return out

func _shimmer(holder: Node3D, tone: Color) -> Array:
	## A standout stone's shimmer in its pill's tone: a soft halo behind the stone and four
	## glints round it that wink in turn (`_process`). The halo is the first of what comes
	## back, the glints after it.
	var key: String = tone.to_html()
	if not _glint_materials.has(key):
		var glint_material := StandardMaterial3D.new()
		glint_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glint_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glint_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glint_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glint_material.billboard_keep_scale = true
		glint_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		glint_material.no_depth_test = true
		glint_material.albedo_texture = BattleFx.sparkle_texture()
		glint_material.albedo_color = Color(tone.lightened(0.35), 1.0)
		var halo_material := glint_material.duplicate() as StandardMaterial3D
		halo_material.no_depth_test = false
		halo_material.albedo_texture = DeepUi.glow_texture()
		halo_material.albedo_color = Color(tone, 0.5)
		_glint_materials[key] = glint_material
		_halo_materials[key] = halo_material
	var out: Array = []
	var halo := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE
	halo.mesh = disc
	halo.material_override = _halo_materials[key]
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0, 0.02, -0.12)
	holder.add_child(halo)
	out.append(halo)
	for spot in GLINT_SPOTS:
		var glint := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		glint.mesh = quad
		glint.material_override = _glint_materials[key]
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glint.position = spot
		glint.scale = Vector3.ONE * 0.01
		holder.add_child(glint)
		out.append(glint)
	return out

func _hollow(shown: Node3D, stone: Dictionary) -> void:
	## A Void stone on the counter in the dock's Void look (VoidMarks' Hollow), made solid: dark
	## space with a few stars where the body was, every facet lit at its rim in the stone's own
	## paled hue. The far half goes; its own lamp takes the rim's color.
	var material: ShaderMaterial = VoidMarks.hollow_3d_material(_void_tone(stone))
	var meshes: Array = shown.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	for index in range(meshes.size()):
		var part: MeshInstance3D = meshes[index]
		if index < meshes.size() - 1:
			part.visible = false
			continue
		part.material_override = material
		part.material_overlay = null
	for lamp in shown.get_children():
		if lamp is OmniLight3D:
			(lamp as OmniLight3D).light_color = _void_tone(stone)
			(lamp as OmniLight3D).light_energy = 0.6

func _clear_item(id: String) -> void:
	## Goods put away by a Restock: they shrink into the cloth, their words fading with them.
	var entry: Dictionary = _items.get(id, {})
	_items.erase(id)
	var holder: Variant = entry.get("holder", null)
	if not holder is Node3D or not is_instance_valid(holder):
		return
	var words: Array = ([entry.get("price_label", null), entry.get("tag", null)] + entry.get("marks", [])).filter(func(n: Variant) -> bool: return n is Node3D)
	if not is_inside_tree():
		(holder as Node3D).queue_free()
		return
	var tween := (holder as Node3D).create_tween()
	tween.tween_property(holder, "scale", Vector3.ONE * 0.01, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(func(alpha: float) -> void:
		for spot in words:
			if is_instance_valid(spot):
				(spot as Node3D).set_meta("alpha", alpha), 1.0, 0.0, 0.2)
	tween.tween_callback((holder as Node3D).queue_free)

func _tag(item: Dictionary) -> Node3D:
	## The name under the price: a gem's name, or a die's size ("d4"), the way the bag reads them.
	var words: String = ""
	var tone: Color = DeepUi.PAPER
	if str(item.get("kind", "stone")) == "die":
		var die: Dictionary = item.get("die", {})
		words = str(die.get("shape", "D6")).to_lower()
		tone = Color(DiceIcons.die_palette(die).body)
	else:
		var stone: Dictionary = item.get("stone", {})
		words = str(DeepStone.skill_of(stone).get("name", DeepStone.name(stone)))
		tone = DeepUi.color(DeepStone.color(stone))
	var spot := _label(words, tone, TAG_SIZE_PHONE if DeepUi.phone else TAG_SIZE)
	spot.set_meta("ware", true)
	spot.set_meta("stagger", true)
	if str(item.get("kind", "stone")) == "die":
		spot.set_meta("sub", DIE_SUB)
	return spot

func set_purse(ore: int) -> void:
	## What the buyer can pay for reads off the counter at a glance: a price within the purse
	## in gold, one beyond it in a dull red. The lens says the same of its fee.
	_purse = ore
	for id in _items:
		## The price is the figure on the goods' tag (MineStage.FacetTag).
		var label: Variant = _items[id].get("price_label", null)
		if label is Node3D and is_instance_valid(label):
			(label as Node3D).set_meta("price_tone", _price_tone(int(_items[id].get("price", 0))))
	if _lens_label != null:
		_lens_label.set_meta("price_tone", DeepUi.ACCENT_HI if _purse < 0 or _purse >= _lens_cost else DEARER)

func _price_tone(price: int) -> Color:
	## A price within the purse in gold; one beyond it dimmed, in a dull red.
	return DeepUi.ACCENT_HI if _purse < 0 or _purse >= price else DEARER

func item_node(id: String) -> Node3D:
	return _items[id].holder if _items.has(id) and is_instance_valid(_items[id].holder) else null

func has_item(id: String) -> bool:
	return item_node(id) != null

func take(id: String) -> Node3D:
	## An item sold: it leaves the counter. Returns the goods themselves, for the stage to
	## send wherever they went; the stand and the price stay behind a moment and fade.
	if not _items.has(id):
		return null
	var entry: Dictionary = _items[id]
	_items.erase(id)
	var holder: Node3D = entry.holder
	if not is_instance_valid(holder):
		return null
	var spinner: Node3D = entry.spinner
	## Where it stands in the space it is handed to, worked out locally so it holds even
	## before anything is on screen.
	var at: Transform3D = transform * holder.transform * spinner.transform
	holder.remove_child(spinner)
	get_parent().add_child(spinner)
	spinner.transform = at
	var tween := holder.create_tween()
	tween.tween_property(holder, "scale", Vector3.ONE * 0.01, 0.35).set_delay(0.2)
	## The words are drawn flat over the room and do not shrink with it: they fade instead,
	## or the price and the tag would slide together into the empty stand.
	var words: Array = ([entry.get("price_label", null), entry.get("tag", null)] + entry.get("marks", [])).filter(func(n: Variant) -> bool: return n is Node3D)
	tween.parallel().tween_method(func(alpha: float) -> void:
		for spot in words:
			if is_instance_valid(spot):
				(spot as Node3D).set_meta("alpha", alpha), 1.0, 0.0, 0.25).set_delay(0.2)
	tween.tween_callback(holder.queue_free)
	return spinner

func set_raised(id: String) -> void:
	## One ware's card raised over the counter (board merchant_ware_raised): the others' words dim
	## while it is up; "" brings them all back.
	for key in _items:
		var entry: Dictionary = _items[key]
		var dim: bool = not id.is_empty() and str(key) != id
		for spot in [entry.get("price_label", null), entry.get("tag", null)] + entry.get("marks", []):
			if spot is Node3D and is_instance_valid(spot):
				(spot as Node3D).set_meta("dim", dim)

func set_hover(id: String, on: bool) -> void:
	if _items.has(id):
		_items[id].hover = on
		## Its tag lifts and its bar thickens with it (MineStage.FacetTag).
		var tag: Variant = _items[id].get("tag", null)
		if tag is Node3D and is_instance_valid(tag):
			(tag as Node3D).set_meta("hot", on)

func _process(delta: float) -> void:
	_clock += delta
	for id in _items:
		var entry: Dictionary = _items[id]
		var spinner: Node3D = entry.spinner
		if not is_instance_valid(spinner):
			continue
		spinner.rotation.y += delta * (1.4 if bool(entry.hover) else 0.45)
		spinner.position.y = sin(_clock * 1.3 + float(entry.phase)) * 0.025 + (0.06 if bool(entry.hover) else 0.0)
		var scale_goal: float = 1.18 if bool(entry.hover) else 1.0
		spinner.scale = spinner.scale.lerp(Vector3.ONE * scale_goal, clampf(delta * 10.0, 0.0, 1.0))
		(entry.shine as OmniLight3D).light_energy = SHINE_HOVER if bool(entry.hover) else SHINE
		if not entry.get("glints", []).is_empty():
			## A standout stone breathes its pill's tone, and its glints wink in turn round it.
			var breath: float = 0.5 + 0.5 * sin(_clock * 2.1 + float(entry.phase))
			(entry.shine as OmniLight3D).light_energy = ((1.9 if bool(entry.hover) else 1.0) + 0.6 * breath) * SHINE / 0.7
			var glints: Array = entry.get("glints", [])
			for index in range(glints.size()):
				var glint: Variant = glints[index]
				if not glint is MeshInstance3D or not is_instance_valid(glint):
					continue
				if index == 0:
					(glint as Node3D).scale = Vector3.ONE * (0.95 + 0.2 * breath)
					continue
				var wink: float = pow(maxf(0.0, sin(_clock * 2.6 + float(index) * 1.9 + float(entry.phase))), 4.0)
				(glint as Node3D).scale = Vector3.ONE * (0.04 + 0.3 * wink)

func _faced_die(die: Dictionary) -> Node3D:
	## The die for sale, drawn as every die in the game is now (dice_style.gd `prop`: flat tones,
	## ink numerals on every face, an even ink edge), one unit from its middle to a corner.
	return DiceStyle.prop(die)

