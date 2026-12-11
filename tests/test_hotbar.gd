extends SceneTree
## The left end of the fight's dock (the owner's hotbar round 3, December 1, 2026;
## view/battle/vitals_bar.gd, vitals_ring.gd, resonance_meter.gd, resonance_aurora.gd and
## `DelverBlock` / `SeatTab` in battle_screen.gd): the slab is the dock's height, the health bar
## carries block after the health and scales its lines, block always says its number in a pill,
## the chips stand over the dock from the screen's left edge alone and beside each plate in a
## party, the reader's own plate is always the lowest, Resonance's number stands between the
## rail and the dice, and its light climbs through nine steps (25 to 10,000: the light round of
## December 4, 2026). Desk and phone.

const VitalsBar = preload("res://view/battle/vitals_bar.gd")
const VitalsRing = preload("res://view/battle/vitals_ring.gd")
const ResonanceMeter = preload("res://view/battle/resonance_meter.gd")
const ResonanceAurora = preload("res://view/battle/resonance_aurora.gd")
const Plates = preload("res://view/ui/plates.gd")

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
	await _pills_clear(false)
	await _pills_clear(false, 4)
	await _review()
	await _phone()
	await _review_phone()
	await _passive_tags(false)
	await _passive_tags(true)
	await _passive_plates()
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
	## The nine steps (the owner's picks, December 4, 2026).
	var steps: Array = [[0, 0], [24, 0], [25, 1], [49, 1], [50, 2], [99, 2], [100, 3], [999, 5], [1000, 6], [2500, 7], [5000, 8], [9999, 8], [10000, 9], [5000000, 9]]
	for row in steps:
		check(ResonanceMeter.step_of(int(row[0])) == int(row[1]), "Resonance %d stands at step %d (%d)" % [int(row[0]), int(row[1]), ResonanceMeter.step_of(int(row[0]))])
	check(ResonanceMeter.STEPS == [25, 50, 100, 250, 500, 1000, 2500, 5000, 10000], "the steps are 25, 50, 100, 250, 500, 1,000, 2,500, 5,000 and 10,000")
	check(ResonanceMeter.STEP_WORDS.size() == ResonanceMeter.STEPS.size() and ResonanceMeter.STEP_WORDS[0] == "Resonant" and ResonanceMeter.STEP_WORDS[7] == "Shattering!" and ResonanceMeter.STEP_WORDS[8] == "Transcendent!", "each step has its word: Resonant first, Shattering! at 5,000, Transcendent! last")
	check(ResonanceMeter.STEP_TONES.size() == ResonanceMeter.EVERY_COLOR - 1, "the first five steps each have their colors")
	check(is_zero_approx(ResonanceMeter.level_of(24)) and is_equal_approx(ResonanceMeter.level_of(25), 1.0) and is_equal_approx(ResonanceMeter.level_of(100), 3.0) and is_equal_approx(ResonanceMeter.level_of(10000), 9.0), "the light reads 0 under 25, 1 at 25, 3 at 100, 9 at 10,000")
	check(ResonanceMeter.level_of(70) > 2.0 and ResonanceMeter.level_of(70) < 3.0, "and climbs between steps (%.2f at 70)" % ResonanceMeter.level_of(70))
	var tones: Dictionary = {}
	for step in range(1, ResonanceMeter.EVERY_COLOR):
		tones[ResonanceMeter.step_tone(step, 0.5).to_html()] = true
	check(tones.size() == ResonanceMeter.EVERY_COLOR - 1, "no two steps are one color")
	check(ResonanceMeter.step_tone(3, 0.5).to_html(false) == "ff3fb4", "100 is hot pink, the biggest shift of the first five (%s)" % ResonanceMeter.step_tone(3, 0.5).to_html(false))
	var wheel: Dictionary = {}
	for share in [0.0, 0.33, 0.66]:
		wheel[ResonanceMeter.step_tone(ResonanceMeter.EVERY_COLOR, 0.5, 0.0, share).to_html()] = true
	check(wheel.size() == 3, "from 1,000 the light runs through every color along the bar")
	var gold: Color = ResonanceMeter.step_tone(ResonanceMeter.TRANSCENDENT, 0.7, 0.0, 0.0)
	check(gold.r > gold.b + 0.3 and gold.g > gold.b, "and at 10,000 it is Transcendent's gold (%s)" % gold.to_html(false))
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
	check(meter.value == 14 and meter.number.text == "14" and meter.step() == 0 and battle._aurora.value() == 14, "the count reads on the plate and in the light")
	check(is_zero_approx(battle._aurora._goal_level()), "and under 25 the bar's light stays off")
	battle._show_resonance(150, page)
	check(meter.step() == 3 and battle._aurora._goal_level() > 3.0, "150 stands at the third step, and the light is on")
	## Gems ringing together: each wave keeps its own clock; a ninth pushes only the oldest out.
	var aurora: Control = battle._aurora
	for k in range(8):
		aurora.ring(400.0 + 40.0 * k, Color.WHITE, 2)
	check(aurora.live_waves() == 8, "eight gems ringing at once all keep their waves (%d)" % aurora.live_waves())
	aurora.ring(900.0, Color.RED, 2)
	check(aurora.live_waves() == 8 and is_equal_approx(float(aurora._waves[0].from), 440.0 - aurora._glow.global_position.x), "a ninth pushes out only the oldest")
	battle._show_resonance(125000, page)
	await process_frame
	check(meter.step() == ResonanceMeter.TRANSCENDENT and meter.number.text in ["125000", "125k"], "a huge count stands at Transcendent and still reads (%s)" % meter.number.text)
	var font: Font = meter.number.get_theme_font(&"font")
	check(font.get_string_size(meter.number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, meter.number.get_theme_font_size(&"font_size")).x <= meter.size.x, "and fits its plate")
	meter.set_damped(true)
	check(meter.step() == 0, "a Null Shade damps the light")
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
	DeepUi.desk_insets()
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
	check(bar_rect.position.x >= DeepUi.safe_edge_left - 0.5, "clear of the safe edge")
	var ground: Rect2 = page.block.field.get_global_rect()
	var rule: Rect2 = page.block.rule.get_global_rect()
	check(rule.position.x <= ground.end.x - page.block.field.lean + 0.5, "the phone's ground touches its rule too (rule from %d, ground to %d leaning %d)" % [int(rule.position.x), int(ground.end.x), int(page.block.field.lean)])
	## D4: the bar runs the slab's whole width, its right end at the rule (the rule's left edge
	## where the bar's top meets it); the numbers stand over its right end.
	var lean: float = page.block.field.lean
	var rule_at_bar: float = rule.position.x + lean * (1.0 - (bar_rect.position.y - rule.position.y) / rule.size.y)
	check(bar_rect.end.x <= rule_at_bar + 0.5 and bar_rect.end.x >= rule_at_bar - DeepUi.pt(3), "the phone's bar runs to the rule (D4: bar to %d, rule at %d)" % [int(bar_rect.end.x), int(rule_at_bar)])
	var numbers: Rect2 = (ring.plate as Control).get_global_rect()
	var face: Rect2 = ring._window.get_global_rect()
	check(numbers.position.x >= face.end.x and numbers.position.x <= face.end.x + DeepUi.pt(6) and numbers.end.x <= rule_at_bar and numbers.end.y <= bar_rect.position.y, "its numbers stand beside the face, over the passive's tag (%s by %s)" % [str(numbers), str(face)])
	check(not ring._name_tag.visible, "a player alone on the phone has no name plate (P1)")
	check(ring.shield_badge.visible and ring.shield_badge.get_node("Row/Said").get_theme_font_size(&"font_size") >= DeepUi.min_text(), "its pills meet the text floor")
	var meter: ResonanceMeter = page.meter
	var plate: Rect2 = meter.get_global_rect()
	check(dock.encloses(plate) and plate.end.x <= page.tray_box.get_global_rect().position.x + DeepUi.pt(10), "Resonance's plate stands in the dock before the dice (%s)" % str(plate))
	## D1: at nothing the plate is put away and takes no room; the first ring brings it in, and
	## nothing else in the dock moves for it.
	check(plate.size.x <= 0.5 and not meter.box.visible, "at nothing the phone's Resonance plate is put away (D1: %s)" % str(plate))
	var lock_was: Rect2 = battle._lock_button.get_global_rect()
	var tray_was: Rect2 = page.tray_box.get_global_rect()
	var card_was: Rect2 = (page.socket_cards[0] as Control).get_global_rect()
	battle._show_resonance(125000, page)
	await process_frame
	await process_frame
	plate = meter.get_global_rect()
	check(meter.box.visible and absf(plate.size.x - DeepUi.pt(ResonanceMeter.WIDTH_PT)) <= 1.0, "a count brings the plate in (%s)" % str(plate))
	check(battle._lock_button.get_global_rect() == lock_was and page.tray_box.get_global_rect() == tray_was and (page.socket_cards[0] as Control).get_global_rect() == card_was, "and nothing else in the dock moves for it")
	var font: Font = meter.number.get_theme_font(&"font")
	var px: int = meter.number.get_theme_font_size(&"font_size")
	check(px >= DeepUi.min_text() and font.get_string_size(meter.number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= plate.size.x, "a huge count is written short enough to fit at the text floor (%s at %d)" % [meter.number.text, px])
	check(page.block.chips == null and battle._my_tab.chips.visible, "the phone's chips run over the dock in the reader's tab")
	_phone_grid(battle)
	battle.free()
	await process_frame
	await _pills_clear(true)
	await _phone_party()
	DeepUi.phone = false

func _phone_grid(battle: Control) -> void:
	## D1 and D2 (the phone pass, December 3, 2026): one 6 point gutter between the dock's
	## groups, the dice drawn large in their cells, Lock in the rightmost control at the dock's
	## right end with Reroll a round key left of it.
	var page: Variant = battle._local_page
	var gutter: float = DeepUi.pt(6)
	var rail: Rect2 = (page.socket_cards[0] as Control).get_global_rect()
	var rule: Rect2 = page.block.rule.get_global_rect()
	check(rail.position.x - rule.end.x >= gutter - 1.0 and rail.position.x - rule.end.x <= gutter + DeepUi.pt(4), "a 6 point gutter between the slab's rule and the rail (%d)" % int(rail.position.x - rule.end.x))
	var views: Array = page.dice_views.values()
	check(views.size() >= 2 and views.all(func(v: Variant) -> bool: return is_equal_approx((v as Object).get("fill"), battle.PHONE_DIE_FILL)), "the phone's dice are drawn at %d%% of their cells" % int(battle.PHONE_DIE_FILL * 100.0))
	if views.size() >= 2:
		var a: Rect2 = (views[0] as Control).get_global_rect()
		var b: Rect2 = (views[1] as Control).get_global_rect()
		var apart: float = b.position.x - a.end.x + a.size.x * (1.0 - battle.PHONE_DIE_FILL)
		check(absf(apart - gutter) <= DeepUi.pt(1.5), "the dice drawn stand about 6 points apart (%.1f pt)" % (apart / DeepUi.PT))
	var lock: Rect2 = battle._lock_button.get_global_rect()
	var reroll: Rect2 = battle._reroll_button.get_global_rect()
	var dock_end: float = battle._dock.get_global_rect().end.x - (battle._dock.get_theme_stylebox(&"panel") as StyleBox).content_margin_right
	check(absf(lock.end.x - dock_end) <= 1.0, "Lock in stands at the dock's right end (%d, %d)" % [int(lock.end.x), int(dock_end)])
	check(absf(lock.size.y - DeepUi.pt(36)) <= 1.0 and absf(lock.size.x - DeepUi.pt(96)) <= 1.0, "Lock in is 96 by 36 points (%s)" % str(lock.size / DeepUi.PT))
	check(reroll.end.x <= lock.position.x and absf(reroll.size.x - reroll.size.y) <= 1.0 and absf(reroll.size.y - DeepUi.pt(36)) <= 1.0, "Reroll is a 36 point round key left of it (%s)" % str(reroll))
	check(battle._reroll_button.text.is_empty() and page.reroll_pips.get_global_rect().size.x > 0.0 and reroll.encloses(page.reroll_pips.get_global_rect()), "with its pips inside it and no word")
	check(lock.size.y >= reroll.size.y - 0.5, "Lock in is the tallest of them")

func _pills_clear(on_phone: bool, party: int = 1) -> void:
	## P1: block 480, Poison, Burn and Regeneration: the pills stand over the bar, inside the
	## slab, and never on the name.
	var f: Dictionary = fight(party)
	var me: Dictionary = f.state.players[0]
	me.block = 480
	me.statuses = {"poison": 7, "burn": 5, "regeneration": 3}
	## A long name: the plate runs past the face on the desk, and is trimmed.
	me.name = "Wilhelmina Thornquist"
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	await process_frame
	var ring: VitalsRing = battle._local_page.hp_bar
	var label: String = "%s%s" % ["the phone" if on_phone else "the desk", " in a party" if party > 1 else ""]
	var bar_rect: Rect2 = ring.bar.get_global_rect()
	var slab: Rect2 = battle._local_page.block.field.get_global_rect()
	var name_rect: Rect2 = ring._name_tag.get_global_rect() if ring._name_tag.visible else Rect2()
	var numbers: Rect2 = (ring.plate as Control).get_global_rect()
	var pills: Array = [ring.shield_badge, ring.poison_badge, ring.burn_badge, ring.regen_badge]
	check(pills.all(func(p: Control) -> bool: return p.visible), "%s: block, Poison, Burn and Regeneration each have a pill" % label)
	var face: Rect2 = ring._window.get_global_rect()
	for p in pills:
		var r: Rect2 = (p as Control).get_global_rect()
		check(r.end.y <= bar_rect.position.y + 0.5 and r.end.x <= bar_rect.end.x + 0.5 and r.position.x >= slab.position.x, "%s: a pill stands over the bar, on the slab (%s)" % [label, str(r)])
		check(name_rect.size == Vector2.ZERO or not r.intersects(name_rect.grow(-0.5)), "%s: a pill never reaches the name (%s, name %s)" % [label, str(r), str(name_rect)])
		check(not r.intersects(numbers.grow(-0.5)), "%s: nor the numbers (%s, numbers %s)" % [label, str(r), str(numbers)])
		if on_phone and party > 1:
			check(not r.intersects(face.grow(-0.5)), "%s: nor the face (%s)" % [label, str(r)])
	check(on_phone == (party <= 1) or ring._name_tag.visible == true or not on_phone, "%s: the name plate shows in a party" % label)
	battle.free()
	await process_frame

func _phone_party() -> void:
	## P1 and T1 in a party on the phone: the name plate is back on the slab, the pills keep off
	## it; the seats are a column of plates at the left over the slab, the face and the bar, the
	## reader's lowest, and only the seat shown has its chips out.
	await _pills_clear(true, 4)
	var f: Dictionary = fight(4)
	f.state.players[0].statuses = {"poison": 3, "curse": 2}
	f.state.players[2].statuses = {"curse": 1}
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	await process_frame
	var ring: VitalsRing = battle._local_page.hp_bar
	check(ring._name_tag.visible and ring._name_label.text == "Player" and ring._name_tag.get_global_rect().end.x <= ring._window.get_global_rect().end.x + 0.5, "in a party the phone's slab names whose it is, inside the face")
	var plates: Array = battle._tab_bar.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).visible)
	check(plates.size() == 4 and plates.back() == battle._my_tab, "four plates, the reader's the lowest (%d)" % plates.size())
	var dock: Rect2 = battle._dock.get_global_rect()
	var x0: float = (battle._my_tab.face as Control).get_global_rect().position.x
	var top: float = INF
	for plate in plates:
		var face: Rect2 = (plate.face as Control).get_global_rect()
		check(absf(face.position.x - x0) <= 0.5, "the plates stand in a column at the left (%d, %d)" % [int(face.position.x), int(x0)])
		check(face.size.y >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 and face.size.y <= DeepUi.pt(30), "a plate is slim, a finger's least tall (%.1f pt)" % (face.size.y / DeepUi.PT))
		check(face.end.y <= dock.position.y + 0.5 and face.position.x >= DeepUi.safe_edge_left - 0.5, "over the slab, inside the safe edge (%s)" % str(face))
		top = minf(top, face.position.y)
		check(plate == battle._my_tab or plate.chips.visible == false, "only the seat shown has its chips out")
	check(battle._my_tab.chips.visible and shown_chips(battle._my_tab.chips) >= 2, "the reader's chips beside their plate while their page is up (%d)" % shown_chips(battle._my_tab.chips))
	var chips: Rect2 = battle._my_tab.chips.get_global_rect()
	var mine: Rect2 = battle._my_tab.face.get_global_rect()
	check(chips.position.x >= mine.end.x - 0.5 and chips.size.y <= mine.size.y + 1.0, "in one row beside the plate (%s beside %s)" % [str(chips), str(mine)])
	battle._show_page("s")
	await process_frame
	await process_frame
	battle._sync_tabs()
	check(not battle._my_tab.chips.visible and shown_chips(battle._tab_of("s").chips) == 0, "another seat shown: the reader's chips go in (theirs have none)")
	battle._show_page("r")
	await process_frame
	battle._sync_tabs()
	check(battle._tab_of("r").chips.visible, "and that seat's own chips come out")
	battle.free()
	await process_frame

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
			## The safe edge at the button's own height (E1: the island's full inset only in its band).
			var spot: Rect2 = (b as Control).get_global_rect()
			if DeepUi.phone:
				width = float(viewport.size.x) - DeepUi.inset_at(spot.position.y, spot.end.y, false)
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
	await _speed_key(battle, page)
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

class SpeedOwner extends Node:
	## Stands in for the app for the speed key: its settings and its session.
	var settings: Dictionary = {"speed": 1.0}
	var session: DeepSession = DeepSession.new()
	var saves: Variant = null

func _speed_key(battle: Control, page: Variant) -> void:
	## N6 (the owner, December 6, 2026): a 1× / 2× / 4× key on the resolve plate sets the fight speed
	## as Settings does and stays set; the words of how far along made its room; nothing moves when
	## it is pressed; a guest's shows the host's speed and takes no press.
	var plate: Control = page.resolve_plate
	var key: Control = plate.find_child("Speed", true, false)
	var form: String = "phone" if DeepUi.phone else "desk"
	check(key != null and key.is_visible_in_tree() and plate.find_child("Progress", true, false) == null, "%s: the plate has a speed key, and no words of how far along" % form)
	if key == null:
		return
	check(plate.get_global_rect().encloses(key.get_global_rect()), "%s: the key stands inside the plate (%s in %s)" % [form, str(key.get_global_rect()), str(plate.get_global_rect())])
	if DeepUi.phone:
		## Drawn small, its press reaching a finger's least either way and the plate's height.
		var reach: Control = key.get_node_or_null("Reach")
		var area: Rect2 = key.get_global_rect().merge(reach.get_global_rect()) if reach != null else key.get_global_rect()
		check(area.size.x >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 and area.size.y >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5, "phone: the key's press is a finger's least either way (%s)" % str(area.size / DeepUi.PT))
		check(key.get_theme_font_size("font_size") >= int(DeepUi.min_text()), "phone: the key's words are at the floor at least")
	else:
		check(key.get_child_count() == 3 and plate.get_combined_minimum_size().x <= float(plate.get_meta("across", 0.0)) + 0.5, "desk: three segments, and the plate no wider than the buttons it stands in for (%.0f of %.0f)" % [plate.get_combined_minimum_size().x, float(plate.get_meta("across", 0.0))])
	var owner := SpeedOwner.new()
	battle.speed_owner = owner
	battle._sync_speed_key()
	var before: Rect2 = plate.get_global_rect()
	var spots: Array = []
	for part in ([key] if DeepUi.phone else key.get_children()):
		spots.append((part as Control).get_global_rect())
	battle._speed_pressed(-1 if DeepUi.phone else 1)
	await process_frame
	check(is_equal_approx(float(owner.settings.speed), 2.0) and is_equal_approx(owner.session.speed, 2.0), "%s: the key sets the fight speed, the setting and the clock (%s, %s)" % [form, str(owner.settings.speed), str(owner.session.speed)])
	battle._speed_pressed(-1 if DeepUi.phone else 2)
	await process_frame
	check(is_equal_approx(float(owner.settings.speed), 4.0), "%s: and again to 4×" % form)
	var after: Array = []
	for part in ([key] if DeepUi.phone else key.get_children()):
		after.append((part as Control).get_global_rect())
	check(plate.get_global_rect() == before and after == spots, "%s: pressing it moves nothing (%s -> %s)" % [form, str(before), str(plate.get_global_rect())])
	if DeepUi.phone:
		check((key as Button).text == "4×", "phone: the key says the speed (%s)" % (key as Button).text)
		battle._speed_pressed(-1)
		check(is_equal_approx(float(owner.settings.speed), 1.0), "phone: past 4× it comes round to 1×")
	else:
		check(int(key.get_child(2).get_meta("lit", 0)) == 1 and int(key.get_child(0).get_meta("lit", 1)) == 0, "desk: the 4× segment is lit, the others not")
		battle._speed_pressed(0)
	## A guest: the host's speed, no press.
	var wire := Node.new()
	owner.session.is_host = false
	owner.session.transport = wire
	owner.session.host_speed = 2.0
	battle._sync_speed_key()
	var guest_keys: Array = [key] if DeepUi.phone else key.get_children()
	check(guest_keys.all(func(b: Variant) -> bool: return (b as Button).disabled), "%s: a guest's key takes no press" % form)
	check((key as Button).text == "2×" if DeepUi.phone else int(key.get_child(1).get_meta("lit", 0)) == 1, "%s: a guest's key shows the host's speed" % form)
	battle._speed_pressed(-1 if DeepUi.phone else 2)
	check(is_equal_approx(float(owner.settings.speed), 1.0) and is_equal_approx(owner.session.speed, 1.0), "%s: a guest's press sets nothing" % form)
	owner.session.transport = null
	wire.free()
	battle.speed_owner = null
	owner.session.free()
	owner.free()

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
	check(not page.hp_bar._name_tag.visible, "a player alone on the phone has no name plate: the dock is theirs (P1)")
	f.state.phase = "resolving"
	battle.show_state(f.state, 1)
	await process_frame
	check(page.resolve_plate.visible and page.resolve_plate.get_global_rect().end.x <= float(viewport.size.x) - DeepUi.inset_at(page.resolve_plate.get_global_rect().position.y, page.resolve_plate.get_global_rect().end.y, false) + 0.5, "the phone's resolving plate stands inside the safe edge (%s, screen %d, safe %d, min %s)" % [str(page.resolve_plate.get_global_rect()), viewport.size.x, int(DeepUi.safe_right), str(page.resolve_plate.get_combined_minimum_size())])
	await _speed_key(battle, page)
	battle.free()
	await process_frame
	DeepUi.phone = false

# --- the passive's tag (December 11, 2026; db `passive1`, `passive2`) -------------------------------

func delver_fight(character: String, dice: int = 5) -> Dictionary:
	## The fixture's fight with its reader as `character`, with their sockets and passive.
	var f: Dictionary = fight()
	var me: Dictionary = f.state.players[0]
	var def: Dictionary = DeepContent.character(character)
	me.character = character
	me.passive = def.get("passive", {}).duplicate(true)
	me.sockets = def.get("sockets", []).duplicate()
	me.birthstone = DeepContent.birthstone_def(character, "")
	me.flips = 1
	me.rail.resize(me.sockets.size())
	for k in range(5, dice):
		me.dice.append(DeepDice.make("D6", "p0_more%d" % k))
		var more: Dictionary = me.hand[0].duplicate(true)
		more.die_id = "p0_more%d" % k
		me.hand.append(more)
	return f

func _passive_tags(phone: bool) -> void:
	DeepUi.phone = phone
	var was_size: Vector2i = viewport.size
	viewport.size = Vector2i(1704, 786) if phone else Vector2i(1600, 900)
	var form: String = "phone" if phone else "desk"
	for character in DeepContent.section("characters"):
		var f: Dictionary = delver_fight(str(character))
		var me: Dictionary = f.state.players[0]
		var battle: Control = screen_for(f)
		for _k in range(4):
			await process_frame
		var label: String = "%s, %s" % [str(character), form]
		_tag_fits(battle, label)
		var ring: VitalsRing = battle._local_page.hp_bar
		var tag: Control = ring.passive_tag
		check(tag.visible and tag.label.text == str(me.passive.name) and not tag.compact, "%s: the slab names the passive (%s)" % [label, tag.label.text])
		check(tag.label.get_theme_font_size(&"font_size") >= DeepUi.min_text(), "%s: at the text floor or over" % label)
		if phone:
			## (Only the phone's slab grows for the name; the desk's dock is no wider for it.)
			check(battle._dock.get_combined_minimum_size().x <= float(viewport.size.x) + 0.5, "%s: the dock fits the screen with it (%d)" % [label, int(battle._dock.get_combined_minimum_size().x)])
			## A finger's target: the tag and the face beside it.
			var tall: float = DeepUi.pt(DeepUi.FINGER_LEAST) * 0.5 - 1.0
			var mid: Vector2 = tag.size * 0.5
			check(tag._has_point(mid - Vector2(0, tall)) and tag._has_point(mid + Vector2(0, tall)), "%s: the tag reaches a finger's least" % label)
			check(tag._has_point(ring._window.get_global_rect().get_center() - tag.global_position), "%s: and the face counts as on it" % label)
		## Every pill at once: the tag never stands under one.
		me.block = 14
		me.statuses = {"poison": 5, "burn": 6, "regeneration": 3}
		battle.show_state(f.state, 1)
		for _k in range(3):
			await process_frame
		_tag_fits(battle, label + ", four pills")
		check(tag.visible, "%s: the mark stands whatever the pills do" % label)
		## Health in three figures, its most under it on the desk.
		me.statuses = {}
		me.max_hp = 480
		me.hp = 477
		battle.show_state(f.state, 1)
		for _k in range(3):
			await process_frame
		_tag_fits(battle, label + ", long numbers")
		battle.free()
		await process_frame
	if phone:
		## A sixth die on Florin's seven sockets: the dock still fits, the tag its mark alone, and
		## the slab no wider when Resonance's plate comes in.
		var crowd: Dictionary = delver_fight("FLORIN", 6)
		var battle: Control = screen_for(crowd)
		for _k in range(4):
			await process_frame
		var ring: VitalsRing = battle._local_page.hp_bar
		var was: float = ring.size.x
		battle._show_resonance(40, battle._local_page)
		for _k in range(3):
			await process_frame
		check(battle._dock.get_combined_minimum_size().x <= float(viewport.size.x) + 0.5, "six dice and seven sockets still fit the phone (%d)" % int(battle._dock.get_combined_minimum_size().x))
		check(ring.passive_tag.visible and is_equal_approx(ring.size.x, was), "and the slab holds its width as Resonance comes in (%d, %d)" % [int(was), int(ring.size.x)])
		battle.free()
		await process_frame
	viewport.size = was_size
	DeepUi.phone = false

func _tag_fits(battle: Control, label: String) -> void:
	## The tag is on the slab, under the health number, off the pills and over the bar.
	var page: Variant = battle._local_page
	var ring: VitalsRing = page.hp_bar
	var tag: Rect2 = ring.passive_tag.get_global_rect()
	var rule: Rect2 = page.block.rule.get_global_rect()
	var lean: float = page.block.field.lean
	## The slab's leaning edge at the tag's foot, where it stands furthest in.
	var edge: float = rule.position.x + lean * (1.0 - clampf((tag.end.y - rule.position.y) / maxf(1.0, rule.size.y), 0.0, 1.0))
	check(tag.end.x <= edge + 1.0, "%s: the tag stands on the slab (to %d, edge %d)" % [label, int(tag.end.x), int(edge)])
	check(tag.position.y >= ring._hp_label.get_global_rect().end.y - (DeepUi.pt(4) if DeepUi.phone else 14.0) and tag.end.y <= ring.bar.get_global_rect().position.y, "%s: under the health number and over the bar (%s)" % [label, str(tag)])
	if ring._max_label.visible:
		check(not tag.grow(-1.0).intersects(ring._max_label.get_global_rect().grow(-2.0)), "%s: off the number's most" % label)
	for pill in [ring.regen_badge, ring.burn_badge, ring.poison_badge, ring.shield_badge]:
		if pill.visible:
			check(not tag.intersects(pill.get_global_rect()), "%s: off the %s pill" % [label, str(pill.get_node("Row/Said").text)])

func _passive_plates() -> void:
	## What the tag's plate says, what it is worth now, and when the tag greys.
	var f: Dictionary = delver_fight("ARDOR")
	var me: Dictionary = f.state.players[0]
	f.state.phase = "planning"
	me.rerolls = 2
	check(Plates.passive_now(me, f.state) == "2 rerolls left: heals 2× Resonance.", "Second Wind counts the rerolls left (%s)" % Plates.passive_now(me, f.state))
	me.rerolls = 1
	check(Plates.passive_now(me, f.state) == "1 reroll left: heals your Resonance." and Plates.passive_now(me, f.state, false).contains("their Resonance"), "one reroll is the Resonance itself, and whose")
	me.rerolls = 0
	check(Plates.passive_now(me, f.state).contains("no heal"), "none left heals nothing")
	check(Plates.passive_now(me, {}).is_empty(), "nothing is said of now outside a fight")
	f = delver_fight("VESPER")
	me = f.state.players[0]
	me.resonance = 9
	check(Plates.passive_now(me, f.state) == "4 block a hit at Resonance 9.", "Riposte is half the Resonance (%s)" % Plates.passive_now(me, f.state))
	me.resonance = 0
	check(Plates.passive_now(me, f.state).begins_with("1 block"), "and one at the least")
	f = delver_fight("RUE")
	me = f.state.players[0]
	check(Plates.passive_now(me, f.state) == "no creature is poisoned.", "Leech says nobody is poisoned")
	f.state.enemies[0].statuses = {"poison": 3}
	check(Plates.passive_now(me, f.state) == "1 creature is poisoned.", "and counts who is (%s)" % Plates.passive_now(me, f.state))
	f = delver_fight("FLORIN")
	me = f.state.players[0]
	var crowns: int = me.hand.filter(func(roll: Dictionary) -> bool: return DeepDice.crowned(roll)).size()
	check(Plates.passive_now(me, f.state).begins_with(DeepUi.plural(crowns, "crown") if crowns > 0 else "no crowns"), "All or Nothing counts the crowns (%s)" % Plates.passive_now(me, f.state))
	f = delver_fight("PUCK")
	me = f.state.players[0]
	var battle: Control = screen_for(f)
	await process_frame
	await process_frame
	var ring: VitalsRing = battle._local_page.hp_bar
	check(not ring.passive_tag.spent and Plates.passive_now(me, f.state) == "ready to use.", "Sleight is ready")
	me.flips = 0
	battle.show_state(f.state, 1)
	await process_frame
	check(ring.passive_tag.spent and Plates.passive_now(me, f.state).begins_with("used"), "and greys once it is used")
	## The tag's plate is the passive's; the health's no longer says it.
	var said: Control = Plates.passive(me, f.state)
	check(_all_words(said).contains(str(me.passive.text).left(20)) and _all_words(said).to_lower().contains("sleight"), "the plate says the passive (%s)" % _all_words(said).left(80))
	said.free()
	var health: Control = battle._vitals_plate(battle._local_page)
	check(not _all_words(health).contains("Sleight"), "and the health's plate does not")
	health.free()
	ring.passive_tag.pay()
	ring.passive_tag.settle()
	check(not ring.passive_tag.paying and not ring.passive_tag.spent, "a new fight settles the tag")
	battle.free()
	await process_frame

func _all_words(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += (node as Label).text + " "
	elif node is RichTextLabel:
		out += (node as RichTextLabel).get_parsed_text() + " "
	for child in node.get_children():
		out += _all_words(child)
	return out
