extends SceneTree
## The left end of the fight's dock (the owner's hotbar round 3, December 1, 2026;
## view/battle/vitals_bar.gd, vitals_ring.gd, resonance_meter.gd, resonance_aurora.gd and
## `DelverBlock` / `SeatTab` in battle_screen.gd): the slab is the dock's height, the health bar
## carries block after the health and scales its lines, block always says its number in a pill,
## the chips stand over the dock from the screen's left edge alone and beside each plate in a
## party, the reader's own plate is always the lowest, Resonance's number stands between the
## rail and the dice, and its fire changes at 26, 100, 1,000 and 10,000. Desk and phone.

const VitalsBar = preload("res://view/battle/vitals_bar.gd")
const VitalsRing = preload("res://view/battle/vitals_ring.gd")
const ResonanceMeter = preload("res://view/battle/resonance_meter.gd")
const ResonanceAurora = preload("res://view/battle/resonance_aurora.gd")

var failures: Array = []
var checks: int = 0
var viewport: SubViewport

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	root.add_child(viewport)
	_numbers()
	await _desk()
	await _party()
	await _review()
	await _phone()
	await _review_phone()
	viewport.free()
	print("Hotbar: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

# --- fixtures ------------------------------------------------------------------------------------

func gem(key: String, id: String) -> Dictionary:
	var stone: Dictionary = DeepStone.make(key, 6, 4, 3, [], {}, id)
	stone.appraised = true
	stone.inclusions_revealed = true
	return stone

func player(id: String, name: String, character: String) -> Dictionary:
	var bowl: Array = []
	for j in range(5):
		bowl.append(DeepDice.make("D6", "%s_d%d" % [id, j]))
	var rail: Array = [gem("STRIKE", id + "_s0"), gem("GUARD", id + "_s1"), gem("MEND", id + "_s2"), null, null, null, null]
	var unit: Dictionary = DeepBattle.make_player(id, name, character, rail, bowl, -1, [])
	unit.hp = 80
	unit.max_hp = 80
	return unit

func fight(party: int = 1) -> Dictionary:
	var units: Array = [player("p", "Player", "ARDOR")]
	var others: Array = [["q", "Rue", "RUE"], ["r", "Cadence", "CADENCE"], ["s", "Vesper", "VESPER"]]
	for k in range(party - 1):
		units.append(player(others[k][0], others[k][1], others[k][2]))
	var rng: Dictionary = DeepRng.streams(17, ["dice", "creatures"])
	var state: Dictionary = DeepBattle.begin(units, ["CAVE_TICK"], {"depth": 1}, rng.dice, rng.creatures)
	return {"state": state, "rng": rng}

func screen_for(f: Dictionary) -> Control:
	var battle: Control = load("res://view/battle/battle_screen.gd").new()
	viewport.add_child(battle)
	battle.local_id = "p"
	battle.show_state(f.state, 1)
	return battle

func shown_chips(row: Control) -> int:
	var count: int = 0
	for chip in row.get_children():
		if chip is Control and (chip as Control).visible and not chip.is_queued_for_deletion():
			count += 1
	return count

# --- the numbers ---------------------------------------------------------------------------------

func _numbers() -> void:
	## The bar's lines: the smallest step that leaves twenty or fewer, every power of ten above it heavy.
	var asked: Array = [[80, 10, 100], [200, 10, 100], [300, 20, 100], [340, 20, 100], [1550, 100, 1000], [3000, 200, 1000], [12400, 1000, 10000], [15400, 1000, 10000], [124000, 10000, 100000], [2000000, 100000, 1000000]]
	for row in asked:
		var steps: Vector2i = VitalsBar.line_steps(int(row[0]))
		check(steps == Vector2i(int(row[1]), int(row[2])), "a bar of %d has a line every %d and a heavy one every %d (%s)" % [int(row[0]), int(row[1]), int(row[2]), str(steps)])
		check(float(row[0]) / float(steps.x) <= float(VitalsBar.MOST_LINES), "a bar of %d has %d lines or fewer" % [int(row[0]), VitalsBar.MOST_LINES])
	## Health and block share the bar: it stands for full health until the two pass it.
	var bar := VitalsBar.new()
	bar.set_state(52, 80, 20)
	check(bar.total() == 80, "52 health and 20 block of 80: the bar still stands for 80 (%d)" % bar.total())
	bar.set_state(80, 80, 96)
	check(bar.total() == 176, "80 health and 96 block: the bar rescales to 176 (%d)" % bar.total())
	bar.set_state(14, 80)
	check(bar.low(), "14 of 80 is low")
	bar.set_state(0, 80)
	check(not bar.low(), "nothing left is not shown throbbing")
	bar.free()
	## The fires.
	var heats: Array = [[0, 0], [25, 0], [26, 1], [99, 1], [100, 2], [999, 2], [1000, 3], [9999, 3], [10000, 4], [5000000, 4]]
	for row in heats:
		check(ResonanceMeter.heat_of(int(row[0])) == int(row[1]), "Resonance %d burns with fire %d (%d)" % [int(row[0]), int(row[1]), ResonanceMeter.heat_of(int(row[0]))])
	check(ResonanceMeter.HEAT_NAMES.size() == ResonanceMeter.HEATS.size() + 1 and ResonanceMeter.FLAMES.size() == ResonanceMeter.HEATS.size(), "every fire has a name and its colors")
	var tones: Dictionary = {}
	for heat in range(1, ResonanceMeter.HEATS.size() + 1):
		tones[ResonanceMeter.flame_tone(heat, 1, 0.0, 0.3).to_html()] = true
	check(tones.size() == ResonanceMeter.HEATS.size(), "no two fires are one color")
	check(ResonanceMeter.compact(999) == "999" and ResonanceMeter.compact(2500) == "2.5k" and ResonanceMeter.compact(125000) == "125k", "a count too long for the plate is written short (%s %s %s)" % [ResonanceMeter.compact(999), ResonanceMeter.compact(2500), ResonanceMeter.compact(125000)])
	check(VitalsRing.short(12400) == "12400" and VitalsRing.short(124000) == "124k", "health past a hundred thousand is written short")

# --- the desk ------------------------------------------------------------------------------------

func _desk() -> void:
	var f: Dictionary = fight()
	var me: Dictionary = f.state.players[0]
	me.hp = 52
	me.block = 20
	me.statuses = {"poison": 3, "burn": 4, "curse": 2}
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	var page: Variant = battle._local_page
	var block: Control = page.block
	var dock: Rect2 = battle._dock.get_global_rect()
	var slab: Rect2 = block.field.get_global_rect()
	check(absf(slab.position.y - dock.position.y) <= 1.0, "the slab is the dock's height: its top is the dock's top (%d, %d)" % [int(slab.position.y), int(dock.position.y)])
	check(absf(slab.end.y - 900.0) <= 1.0 and slab.position.x <= 0.5, "the slab runs to the screen's left edge and its foot")
	## The slab's ground runs right up to the paper rule beside it: no strip of the dock between.
	var rule: Rect2 = block.rule.get_global_rect()
	check(rule.position.x + block.field.lean <= slab.end.x + 0.5 and rule.position.x <= slab.end.x - block.field.lean + 0.5, "the slab's ground touches the rule beside it (rule from %d, leaning %d; ground to %d)" % [int(rule.position.x), int(block.field.lean), int(slab.end.x)])
	## The bar, and its pills.
	var ring: VitalsRing = page.hp_bar
	check(ring.bar is VitalsBar and ring.bar.hp == 52 and ring.bar.block == 20 and ring.bar.poison == 3, "the bar carries the health, the block and the poison (%d %d %d)" % [ring.bar.hp, ring.bar.block, ring.bar.poison])
	check(ring.bar.burn == 0 and ring.burn_badge.visible and ring.burn_badge.get_node("Row/Said").text == "4", "burn the block soaks whole takes nothing off the bar, and its pill says its stacks (review C3)")
	check(ring.shield_badge.visible and ring.shield_badge.get_node("Row/Said").text == "20", "block says its number in a pill")
	check(ring.poison_badge.visible and ring.poison_badge.get_node("Row/Said").text == "3", "poison says its number in a pill")
	var pills: Rect2 = ring.shield_badge.get_global_rect()
	var bar_rect: Rect2 = ring.bar.get_global_rect()
	check(pills.end.y <= bar_rect.position.y + 0.5 and pills.end.x <= bar_rect.end.x + 0.5, "the pills stand over the bar, never on it (%s over %s)" % [str(pills), str(bar_rect)])
	check(slab.encloses(bar_rect) and bar_rect.size.x >= 200.0, "the bar runs along the slab's foot (%s in %s)" % [str(bar_rect), str(slab)])
	check(absf(ring.bar.slant - block.SLAB_LEAN / slab.size.y) <= 0.001, "the bar leans as the slab's edge does (%.3f, %.3f)" % [ring.bar.slant, block.SLAB_LEAN / slab.size.y])
	var labels: Array = []
	for child in ring.bar.get_children():
		if child is Label:
			labels.append(child)
	check(labels.is_empty(), "no number is written on the bar")
	## More burn than block: what gets past it is hatched and said.
	me.block = 1
	battle.show_state(f.state, 1)
	await process_frame
	check(ring.bar.burn == 3 and ring.burn_badge.visible and ring.burn_badge.get_node("Row/Said").text == "4", "burn past the block is hatched on the bar; the pill keeps its stacks (%d)" % ring.bar.burn)
	## Alone, the chips stand over the dock's top line from the screen's left edge; what acts on
	## health is a pill over the bar and no chip (review C3).
	var chips: Control = block.chips
	check(chips != null and chips.visible and shown_chips(chips) == 1 and chips.chip_for("curse") != null, "alone, the chips show what is not a pill (%d)" % (shown_chips(chips) if chips != null else -1))
	check(chips.chip_for("poison") == null and chips.chip_for("burn") == null, "poison and burn have one home alone: the pills")
	var row: Rect2 = block.chips_rect()
	check(row.position.x <= 20.0 and row.end.y <= dock.position.y + 0.5, "they start at the screen's left edge and stand over the dock (%s, dock top %d)" % [str(row), int(dock.position.y)])
	check(not battle._my_tab.face.visible, "alone there is no plate")
	## No chips, no row, nothing kept clear.
	me.statuses = {}
	me.block = 0
	battle.show_state(f.state, 1)
	await process_frame
	await create_timer(0.3).timeout
	check(block.rise() == 0.0 and block.chips_rect().size == Vector2.ZERO, "with no chips nothing stands over the dock's left end")
	## Resonance: its plate between the rail and the dice, its light behind the pages.
	var meter: ResonanceMeter = page.meter
	var last_card: Rect2 = (page.birthstone_card as Control).get_global_rect() if page.birthstone_card != null and is_instance_valid(page.birthstone_card) else (page.socket_cards.back() as Control).get_global_rect()
	var tray: Rect2 = page.tray_box.get_global_rect()
	var plate: Rect2 = meter.get_global_rect()
	check(plate.position.x >= last_card.end.x - 0.5 and plate.end.x <= tray.position.x + 24.0, "Resonance's plate stands between the rail and the dice (%s after %s before %s)" % [str(plate), str(last_card), str(tray)])
	check(dock.encloses(plate), "it stands inside the dock")
	## As much room over the cards and the plate as under them (the dock's top line is 4 thick,
	## a card's hard shadow 4 deep).
	var card: Rect2 = (page.socket_cards[0] as Control).get_global_rect()
	var over: float = card.position.y - (dock.position.y + 4.0)
	var under: float = 900.0 - card.end.y
	check(absf(over - under) <= 4.0, "a card stands as far under the dock's top line as over the screen's foot (%d over, %d under)" % [int(over), int(under)])
	check(absf((plate.position.y - dock.position.y - 4.0) - (900.0 - plate.end.y)) <= 4.0, "and so does Resonance's plate (%d over, %d under)" % [int(plate.position.y - dock.position.y - 4.0), int(900.0 - plate.end.y)])
	check(not slab.intersects(plate), "and off the slab")
	check(battle._aurora != null and battle._aurora.meter == meter and battle._aurora.get_index() == 0, "the light lies behind the dock's pages and follows the page that is up")
	battle._show_resonance(14, page)
	check(meter.value == 14 and meter.number.text == "14" and meter.heat() == 0 and battle._aurora.value() == 14, "the count reads on the plate and in the light")
	battle._show_resonance(125000, page)
	await process_frame
	check(meter.heat() == 4 and meter.number.text in ["125000", "125k"], "a huge count burns with the prism and still reads (%s)" % meter.number.text)
	var font: Font = meter.number.get_theme_font(&"font")
	check(font.get_string_size(meter.number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, meter.number.get_theme_font_size(&"font_size")).x <= meter.size.x, "and fits its plate")
	meter.set_damped(true)
	check(meter.heat() == 0, "a Null Shade damps the fire")
	battle.free()
	await process_frame
	## Huge numbers on the slab.
	f = fight()
	f.state.players[0].hp = 12400
	f.state.players[0].max_hp = 12400
	f.state.players[0].block = 3000
	battle = screen_for(f)
	await process_frame
	await process_frame
	ring = battle._local_page.hp_bar
	var numbers: Rect2 = (ring.plate as Control).get_global_rect()
	var field: Rect2 = battle._local_page.block.field.get_global_rect()
	check(ring.bar.total() == 15400 and VitalsBar.line_steps(ring.bar.total()).x == 1000, "12,400 health and 3,000 block: a line every 1,000")
	check(numbers.end.x <= field.end.x and (ring._max_label as Control).get_global_rect().end.x <= field.end.x, "long numbers stay on the slab (%s in %s)" % [str(numbers), str(field)])
	check(ring._hp_label.get_theme_font_size(&"font_size") >= 20, "and stay large (%d)" % ring._hp_label.get_theme_font_size(&"font_size"))
	battle.free()
	await process_frame

# --- a party ---------------------------------------------------------------------------------------

func _party() -> void:
	var f: Dictionary = fight(4)
	f.state.players[0].statuses = {"poison": 3, "curse": 2}
	f.state.players[3].statuses = {"burn": 5}
	f.state.players[3].block = 2
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	await process_frame
	var bar: Control = battle._tab_bar
	var dock: Rect2 = battle._dock.get_global_rect()
	var plates: Array = bar.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).visible)
	check(plates.size() == 4, "a party of four has four plates (%d)" % plates.size())
	check(plates.back() == battle._my_tab and battle._my_tab.face.visible, "the reader's own plate is always shown, the lowest")
	var mine: Rect2 = battle._my_tab.face.get_global_rect()
	check(mine.end.y <= dock.position.y + 0.5 and mine.position.x <= 4.0, "the plates stack up from the dock's top at the left edge (%s, dock top %d)" % [str(mine), int(dock.position.y)])
	check(not battle._local_page.block.chips.visible and battle._local_page.block.rise() == 0.0, "in a party the slab's row of chips is put away")
	check(battle._my_tab.chips.visible and shown_chips(battle._my_tab.chips) == 2, "each plate carries its player's chips beside it (%d)" % shown_chips(battle._my_tab.chips))
	var beside: Rect2 = battle._my_tab.chips.get_global_rect()
	check(beside.position.x >= mine.end.x - 0.5 and beside.size.y <= mine.size.y + 14.0, "in one row beside the plate (%s beside %s)" % [str(beside), str(mine)])
	for plate in plates:
		var face: Rect2 = (plate.face as Control).get_global_rect()
		check(face.size.y <= 48.0, "a plate stays slim (%d tall)" % int(face.size.y))
	## Looking at someone else's dock: their page, their light; the reader's plate still there.
	battle._show_page("s")
	await process_frame
	await process_frame
	check(battle._aurora.meter == battle._page_for("s").meter, "the light follows the dock on show")
	check(battle._my_tab.face.visible and bar.get_children().back() == battle._my_tab, "the reader's plate stays the lowest while another dock is up")
	check(battle._tab_of("s")._bar.burn == 3, "a plate's small bar shows what burn will take past the block (%d)" % battle._tab_of("s")._bar.burn)
	battle._show_resonance(9, battle._page_for("s"))
	check(battle._tab_of("s")._res_value.text == "9" and battle._tab_of("s")._res.visible, "each plate carries its player's own Resonance")
	battle.free()
	await process_frame

# --- the phone -------------------------------------------------------------------------------------

func _phone() -> void:
	DeepUi.phone = true
	DeepUi.safe_left = DeepUi.PHONE_SAFE_SIDE
	DeepUi.safe_right = DeepUi.PHONE_SAFE_SIDE
	DeepUi.safe_bottom = DeepUi.PHONE_SAFE_FOOT
	var screen_class = load("res://view/battle/battle_screen.gd")
	screen_class.use_phone_sizes()
	viewport.size = DeepUi.PHONE_CANVAS
	var f: Dictionary = fight()
	var me: Dictionary = f.state.players[0]
	me.hp = 52
	me.block = 6
	me.statuses = {"poison": 3}
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	var page: Variant = battle._local_page
	var ring: VitalsRing = page.hp_bar
	var dock: Rect2 = battle._dock.get_global_rect()
	var bar_rect: Rect2 = ring.bar.get_global_rect()
	check(dock.encloses(bar_rect) and bar_rect.size.y >= DeepUi.pt(11), "the phone's bar stands in the dock, under the face (%s in %s)" % [str(bar_rect), str(dock)])
	check(bar_rect.position.x >= DeepUi.safe_left - 0.5, "clear of the safe edge")
	var ground: Rect2 = page.block.field.get_global_rect()
	var rule: Rect2 = page.block.rule.get_global_rect()
	check(rule.position.x <= ground.end.x - page.block.field.lean + 0.5, "the phone's ground touches its rule too (rule from %d, ground to %d leaning %d)" % [int(rule.position.x), int(ground.end.x), int(page.block.field.lean)])
	check(ring.shield_badge.visible and ring.shield_badge.get_node("Row/Said").get_theme_font_size(&"font_size") >= DeepUi.min_text(), "its pills meet the text floor")
	var meter: ResonanceMeter = page.meter
	var plate: Rect2 = meter.get_global_rect()
	check(dock.encloses(plate) and plate.end.x <= page.tray_box.get_global_rect().position.x + DeepUi.pt(10), "Resonance's plate stands in the dock before the dice (%s)" % str(plate))
	battle._show_resonance(125000, page)
	await process_frame
	var font: Font = meter.number.get_theme_font(&"font")
	var px: int = meter.number.get_theme_font_size(&"font_size")
	check(px >= DeepUi.min_text() and font.get_string_size(meter.number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= plate.size.x, "a huge count is written short enough to fit at the text floor (%s at %d)" % [meter.number.text, px])
	check(page.block.chips == null and battle._my_tab.chips.visible, "the phone's chips run over the dock in the reader's tab")
	battle.free()
	await process_frame
	DeepUi.phone = false

# --- the player's-eye review (December 1, 2026; db `hotbarplay1`) ----------------------------------

func puck_fight() -> Dictionary:
	var f: Dictionary = fight()
	var me: Dictionary = f.state.players[0]
	me.character = "PUCK"
	me.passive = DeepContent.character("PUCK").get("passive", {})
	return f

func _fits_screen(battle: Control, label: String) -> void:
	## Every button of the reader's stands on the screen, inside the phone's safe edges.
	var right: float = 1600.0 - (DeepUi.safe_right if DeepUi.phone else 0.0)
	var width: float = float(viewport.size.x) - (DeepUi.safe_right if DeepUi.phone else 0.0)
	for b in [battle._reroll_button, battle._flip_button, battle._lock_button]:
		if (b as Control).is_visible_in_tree():
			check((b as Control).get_global_rect().end.x <= (width if DeepUi.phone else right) + 0.5, "%s: %s ends on the screen (%d)" % [label, (b as Button).name, int((b as Control).get_global_rect().end.x)])
	check(battle._dock.get_global_rect().end.x <= float(viewport.size.x) + 0.5, "%s: the dock is no wider than the screen (%d)" % [label, int(battle._dock.get_global_rect().end.x)])

func _inside_cards(battle: Control, label: String) -> void:
	## Every trigger and every Birthstone tier stays inside its card (review F2).
	var page: Variant = battle._local_page
	var cards: Array = page.socket_cards.duplicate()
	if page.birthstone_card != null and is_instance_valid(page.birthstone_card):
		cards.append(page.birthstone_card)
	for card in cards:
		if not card is Control or not is_instance_valid(card):
			continue
		var edge: Rect2 = (card as Control).get_global_rect().grow(1.5)
		for row in (card as Node).find_children("*", "Control", true, false):
			if not str(row.name) in ["Trigger", "Tiers"]:
				continue
			for line in (row as Node).get_children():
				if line is Control and (line as Control).visible:
					var r: Rect2 = (line as Control).get_global_rect()
					r = Rect2(r.position + r.size * 0.5 * (Vector2.ONE - (line as Control).scale), r.size * (line as Control).scale)
					check(r.position.x >= edge.position.x and r.end.x <= edge.end.x, "%s: a card's trigger stays inside it (%s in %s)" % [label, str(r), str(edge)])

func _review() -> void:
	## F1: Puck's row fits the screen.
	var f: Dictionary = puck_fight()
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	check(battle._flip_button.visible and battle._flip_button.text == str(int(f.state.players[0].get("flips", 0))), "Puck's Turn over is a key with its count (%s)" % battle._flip_button.text)
	_fits_screen(battle, "Puck")
	_inside_cards(battle, "Puck")
	## F2: the Birthstone's card is wider than a gem's.
	var page: Variant = battle._local_page
	check((page.birthstone_card as Control).size.x >= (page.socket_cards[0] as Control).size.x * 1.25, "the Birthstone's card is a third again as wide as a gem's (%d, %d)" % [int((page.birthstone_card as Control).size.x), int((page.socket_cards[0] as Control).size.x)])
	## F3: the line over the dice stands on an ink tab on the dock's top line, the phantoms over it.
	page.hint.text = "All or Nothing: Reroll throws every die"
	page.hint.visible = true
	battle._place_over(page)
	await process_frame
	var tab: Rect2 = page.hint.get_global_rect()
	var top: float = battle._dock.get_global_rect().position.y
	check(page.hint.get_theme_stylebox(&"normal") is StyleBox and absf(tab.end.y - top) <= 4.0, "the line over the dice is a tab standing on the dock's top line (foot %d, dock %d)" % [int(tab.end.y), int(top)])
	battle.free()
	await process_frame
	## C5: Resonance at nothing shows its mark; the first ring brings the number in.
	f = fight()
	battle = screen_for(f)
	await process_frame
	page = battle._local_page
	check(page.meter.rest_mark.visible and page.meter.number.modulate.a == 0.0, "at nothing the plate shows Resonance's mark, not a 0")
	battle._show_resonance(3, page)
	check(not page.meter.rest_mark.visible and page.meter.number.modulate.a == 1.0, "a count brings the number in")
	## P2: the slab names its delver, the reader's own too.
	check(page.hp_bar._name_tag.visible and page.hp_bar._name_label.text == "Player", "the slab names whose it is (%s)" % page.hp_bar._name_label.text)
	check(page.hp_bar._name_tag.size.x > 30.0, "and the name is not cut to nothing (%d)" % int(page.hp_bar._name_tag.size.x))
	## J1: a quarter health or less darkens the slab and raises the alarm.
	var calm: Color = page.block.field.tone
	f.state.players[0].hp = 18
	battle.show_state(f.state, 1)
	await process_frame
	check(page.hp_bar.low and page.hp_bar.bar.alarm and page.block.field.tone.get_luminance() < calm.get_luminance(), "at a quarter health the slab darkens and the bar is framed")
	f.state.players[0].hp = 60
	battle.show_state(f.state, 1)
	await process_frame
	check(not page.hp_bar.low and page.block.field.tone == calm, "and comes back with the health")
	## F4 and C2: while the turn resolves one plate stands where the buttons were, and a gem that
	## has fired keeps what it landed on its card.
	f.state.phase = "resolving"
	battle.show_state(f.state, 1)
	await process_frame
	check(page.resolve_plate.visible and not battle._reroll_button.visible and not battle._lock_button.visible, "resolving, one plate stands where the buttons were")
	battle.perform({"kind": "resolution_begin"})
	battle.perform({"kind": "gem_fire", "unit": "p", "socket": 0, "skill": "STRIKE", "effects": [{"kind": "damage", "amount": 9, "target": str(f.state.enemies[0].id)}]})
	var fig: Label = battle._figure_of(page.socket_cards[0])
	check(page.fired_figures.has(0) and fig != null and fig.visible and fig.text == "9", "a fired gem keeps what it landed on its card (%s)" % (fig.text if fig != null else "none"))
	battle.show_state(f.state, 1)
	await process_frame
	check(fig.visible and fig.text == "9", "through the rest of the turn")
	battle.perform({"kind": "turn_begin", "turn": 2})
	check(page.fired_figures.is_empty(), "and lets go of it as the next turn begins")
	battle.free()
	await process_frame
	## P1: in a party the hourglass is paper on every plate.
	f = fight(3)
	battle = screen_for(f)
	await process_frame
	await process_frame
	check(battle._my_tab._status.modulate == load("res://view/battle/dock_look.gd").PAPER, "still choosing reads in paper on the reader's own plate")
	battle.free()
	await process_frame

func _review_phone() -> void:
	## The phone keeps the same rules: Puck's row inside the safe edges, triggers in their cards.
	DeepUi.phone = true
	var f: Dictionary = puck_fight()
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	_fits_screen(battle, "Puck on the phone")
	_inside_cards(battle, "Puck on the phone")
	var page: Variant = battle._local_page
	check(page.hp_bar._name_tag.visible, "the phone's slab names whose it is too")
	f.state.phase = "resolving"
	battle.show_state(f.state, 1)
	await process_frame
	check(page.resolve_plate.visible and page.resolve_plate.get_global_rect().end.x <= float(viewport.size.x) - DeepUi.safe_right + 0.5, "the phone's resolving plate stands inside the safe edge (%s, screen %d, safe %d, min %s)" % [str(page.resolve_plate.get_global_rect()), viewport.size.x, int(DeepUi.safe_right), str(page.resolve_plate.get_combined_minimum_size())])
	battle.free()
	await process_frame
	DeepUi.phone = false
