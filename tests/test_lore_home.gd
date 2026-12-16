extends SceneTree
## The lore kept at home (docs/LORE.md section 8), on the desk and on the phone: the two tabs
## over a delver's Birthstone and what the Memory tab shows, and the found lines under each mine's
## band of the Bestiary. Each layout is drawn headless on its own canvas with a scratch profile,
## and held to its page with every line heard and found.

const BestiaryPage = preload("res://view/home/bestiary_page.gd")
const Swipe = preload("res://view/ui/swipe.gd")

var checks: int = 0
var failures: Array = []
var screen: SubViewport
var canvas: Vector2

func _init() -> void:
	await _layout(false)
	await _layout(true)
	print("Lore at home: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _layout(phone: bool) -> void:
	## One layout: the app on its own canvas, a profile that has heard and found nothing.
	var form: String = "the phone" if phone else "the desk"
	if phone:
		OS.set_environment("DEEPCUT_FORM", "phone")
	else:
		OS.unset_environment("DEEPCUT_FORM")
		## The smallest window's text, where the desk's pages are at their fullest (tests/test_fit.gd).
		DeepUi.text_scale = 0.64
	## (Each app watches the tree for leaning labels; the last one's watch is let go.)
	if node_added.is_connected(DeepUi.lean_watch):
		node_added.disconnect(DeepUi.lean_watch)
	DeepSaveStore.override_directory = "user://test_lore_home" + ("_phone" if phone else "")
	var scratch := DeepSaveStore.new()
	for file in ["profile.json", "settings.json", "run.json"]:
		scratch.remove(file)
	canvas = Vector2(DeepUi.PHONE_CANVAS) if phone else Vector2(1600, 900)
	screen = SubViewport.new()
	screen.size = Vector2i(canvas)
	root.add_child(screen)
	var app: Control = load("res://view/app.gd").new()
	screen.add_child(app)
	await process_frame
	if phone:
		DeepUi.desk_insets(canvas.y)
	check(DeepUi.phone == phone, "%s's layout is the one drawn" % form)
	await _memory(app, phone, form)
	await _bestiary(app, phone, form)
	app.queue_free()
	screen.queue_free()
	OS.unset_environment("DEEPCUT_FORM")
	DeepUi.text_scale = 1.0
	await process_frame

# --- a delver's Memory ---------------------------------------------------------------------------

func _memory(app: Control, phone: bool, form: String) -> void:
	var home: Control = app.home
	var profile: Dictionary = app.profile
	var of_words: String = "%d/%d" if phone else "%d of %d"
	## The dossier opens on the Birthstone, under two tabs.
	home.open("delvers")
	await _frames(2)
	var tabs: Node = home.find_child("BirthTabs", true, false)
	var birth: Node = home.find_child("BirthTab_birthstone", true, false)
	var memory: Node = home.find_child("BirthTab_memory", true, false)
	check(tabs != null and birth is Button and memory is Button, "%s: the dossier has its two tabs" % form)
	if not (birth is Button and memory is Button):
		return
	check((birth as Button).text == "Birthstone" and (memory as Button).text == "Memory", "%s: they say Birthstone and Memory" % form)
	check(str(home._birth_tab) == "birthstone" and bool(birth.get_meta("tab_on", false)) and not bool(memory.get_meta("tab_on", true)), "%s: the Birthstone's is the one open" % form)
	check(home.find_child("BirthLadder", true, false) != null and home.find_child("BirthStones", true, false) != null and home.find_child("MemoryRows", true, false) == null, "%s: under it, the Birthstone's tiers and the three stones" % form)
	check(_count_on(memory) == of_words % [0, 5], "%s: the Memory tab counts nothing heard yet (%s)" % [form, _count_on(memory)])
	check(bool(tabs.get_meta("swipe_tabs", false)) == phone, "%s: only the phone's tabs turn on a flick" % form)
	if phone:
		for tab in [birth, memory]:
			var face: Rect2 = (tab as Control).get_global_rect()
			var pad: Node = tab.get_node_or_null("Reach")
			var reach: Rect2 = face.merge((pad as Control).get_global_rect()) if pad is Control else face
			check(face.size.y >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 and face.size.x >= DeepUi.pt(DeepUi.FINGER_LEAST) - 0.5 and reach.size.y >= DeepUi.pt(44) - 0.5,
				"the phone's %s tab is a finger tall and reaches to 44 points (%s, reach %s)" % [(tab as Button).text, str(face.size), str(reach.size)])
	## A delver not joined yet: the same tabs, and a Memory of five places with nothing heard.
	var locked: String = "VESPER"
	check(not DeepProfile.unlocked_characters(profile).has(locked), "Vesper has not joined yet")
	home._roster_pick = locked
	home.open("delvers", true)
	(home.find_child("BirthTab_memory", true, false) as Button).pressed.emit()
	await _frames(2)
	check(str(home._birth_tab) == "memory" and _rows(home).size() == 5 and _rows(home).all(func(row: Node) -> bool: return not bool(row.get_meta("heard", true))), "%s: a locked delver's Memory names five places, none heard" % form)
	await _fits(screen, "%s: a locked delver's Memory" % form)
	## Ardor, with three of five heard.
	for slot in ["woken", "gate", "rift"]:
		DeepLore.hear(profile, "ARDOR", slot)
	home._roster_pick = "ARDOR"
	home.open("delvers", true)
	await _frames(2)
	memory = home.find_child("BirthTab_memory", true, false)
	check(str(home._birth_tab) == "memory" and bool(memory.get_meta("tab_on", false)), "%s: the Memory tab stays open from one delver to another" % form)
	check(home.find_child("BirthLadder", true, false) == null and home.find_child("BirthStones", true, false) == null and home.find_child("BirthName", true, false) == null,
		"%s: Memory takes the place of the Birthstone's head, tiers, and stones" % form)
	check(_count_on(memory) == of_words % [3, 5] and _said(home.find_child("MemoryCount", true, false)) == "3 of 5", "%s: three of five are counted on the tab and beside the title (%s, %s)" % [form, _count_on(memory), _said(home.find_child("MemoryCount", true, false))])
	var title: Node = home.find_child("MemoryTitle", true, false)
	check(title is Label and (title as Label).text == "Memory", "%s: the title is Memory" % form)
	if not phone:
		var whose: Node = home.find_child("MemoryWhose", true, false)
		check(whose is Label and (whose as Label).text == "What Ardor has told you", "the desk says whose Memory it is")
	var rows: Array = _rows(home)
	check(rows.size() == 5 and rows.map(func(row: Node) -> String: return str(row.name)) == DeepLore.SLOTS.map(func(slot: String) -> String: return "Memory_" + slot), "%s: a row for each of Ardor's five slots, in order" % form)
	for row in rows:
		var slot: String = str(row.name).trim_prefix("Memory_")
		var heard: bool = DeepLore.heard(profile, "ARDOR", slot)
		var where: Node = row.find_child("Where", true, false)
		check(where is Label and (where as Label).text == DeepLore.where("ARDOR", slot), "%s: the %s row names its place (%s)" % [form, slot, _said(where)])
		var line: Node = row.find_child("Line", true, false)
		var blank: Node = row.find_child("Blank", true, false)
		if heard:
			check(line is Label and (line as Label).text == DeepLore.line("ARDOR", slot) and blank == null, "%s: the %s row says the line heard" % [form, slot])
		else:
			check(line == null and blank is Label and (blank as Label).text == "Not found yet" and row.find_child("Dashes", true, false) != null, "%s: the %s row is a blank: Not found yet, and a dashed rule" % [form, slot])
	check(not _said(home).contains(DeepLore.line("ARDOR", "hall")) and not _said(home).contains(DeepLore.line("ARDOR", "own")), "%s: a line not heard is nowhere on the page" % form)
	await _fits(screen, "%s: Ardor's Memory, three of five heard" % form)
	## Stepping through the delvers (Q and E) keeps the tab; opening the page afresh does not.
	for key in DeepContent.characters_in_unlock_order():
		DeepProfile.unlock_character(profile, str(key))
	app._profile_changed()
	home._roster_pick = "ARDOR"
	home.open("delvers", true)
	home.step_character(1)
	await _frames(2)
	check(home._roster_pick != "ARDOR" and str(home._birth_tab) == "memory" and home.find_child("MemoryRows", true, false) != null, "%s: stepping to the next delver keeps Memory open (%s)" % [form, home._roster_pick])
	home.step_character(-1)
	## Florin has no hall line: four rows, counted of four.
	home._roster_pick = "FLORIN"
	home.open("delvers", true)
	await _frames(2)
	check(_rows(home).size() == 4 and home.find_child("Memory_hall", true, false) == null, "%s: Florin's Memory has four rows" % form)
	check(_count_on(home.find_child("BirthTab_memory", true, false)) == of_words % [0, 4] and _said(home.find_child("MemoryCount", true, false)) == "0 of 4", "%s: counted of four" % form)
	await _fits(screen, "%s: Florin's Memory" % form)
	## Every delver with every line heard: the page holds them all.
	for key in DeepContent.characters_in_unlock_order():
		var who: String = str(key)
		for slot in DeepLore.slots(who):
			DeepLore.hear(profile, who, str(slot))
		home._roster_pick = who
		home.open("delvers", true)
		await _fits(screen, "%s: %s's Memory with every line heard" % [form, who])
		var all: int = DeepLore.slots(who).size()
		check(_rows(home).size() == all and _rows(home).all(func(row: Node) -> bool: return bool(row.get_meta("heard", false))) and _said(home.find_child("MemoryCount", true, false)) == "%d of %d" % [all, all], "%s: every one of %s's lines is shown" % [form, who])
		var area: Node = home.find_child("BirthstoneArea", true, false)
		var box: Node = home.find_child("MemoryRows", true, false)
		if area is Control and box is Control:
			var last: Control = box.get_child(box.get_child_count() - 1)
			check((area as Control).get_global_rect().grow(1.5).encloses(last.get_global_rect()), "%s: %s's last row stands inside the dossier (%s in %s)" % [form, who, _rect(last.get_global_rect()), _rect((area as Control).get_global_rect())])
		if phone:
			## The phone's rows may scroll on a shorter screen; on this one all of them stand.
			var list: Node = home.find_child("MemoryList", true, false)
			check(list is ScrollContainer and box is Control and (box as Control).size.y <= (list as Control).size.y + 0.5, "the phone shows %s's rows without scrolling (%d in %d)" % [who, int((box as Control).size.y) if box is Control else -1, int((list as Control).size.y) if list is Control else -1])
		else:
			for line in home.find_children("Line", "Label", true, false):
				check((line as Label).get_line_count() <= 2, "the desk sets %s's line in two lines at most: %s" % [who, (line as Label).text.left(40)])
	## Back to the Birthstone, for every stone of every delver: its name and standing stop short
	## of the tabs, and Wear or Unlock stands under them.
	(home.find_child("BirthTab_birthstone", true, false) as Button).pressed.emit()
	await _frames(2)
	check(str(home._birth_tab) == "birthstone" and home.find_child("BirthLadder", true, false) != null and home.find_child("MemoryRows", true, false) == null, "%s: the Birthstone tab brings the Birthstone back" % form)
	DeepEconomy.unlock_birthstone(profile, "ARDOR", str(DeepContent.birthstone_keys("ARDOR")[1]))
	for key in DeepContent.characters_in_unlock_order():
		var who: String = str(key)
		home._roster_pick = who
		home.open("delvers", true)
		for stone in DeepContent.birthstone_keys(who):
			home.read_birthstone(who, str(stone))
			var said: String = str(DeepContent.birthstone_def(who, str(stone)).get("name", stone))
			await _fits(screen, "%s: %s's dossier reading %s, under the tabs" % [form, who, said])
			var row: Control = home.find_child("BirthTabs", true, false)
			var over: Array = []
			for part in ["BirthName", "Worn", "BirthTag", "Wear", "Unlock"]:
				var node: Node = home.find_child(part, true, false)
				if node is Control and (node as Control).get_global_rect().intersects(row.get_global_rect()):
					over.append("%s at %s" % [part, _rect((node as Control).get_global_rect())])
			check(over.is_empty(), "%s: nothing of %s stands under the tabs at %s: %s" % [form, said, _rect(row.get_global_rect()), ", ".join(over)])
			var named: Node = home.find_child("BirthName", true, false)
			check(named is Label and (named as Label).text == said, "%s: %s is named beside the tabs" % [form, said])
			## What is done with it: nothing for the one worn, Wear for one owned, Unlock for the rest.
			var state: String = "Worn" if str(stone) == DeepProfile.worn_birthstone(profile, who) else ("Wear" if DeepProfile.owns_birthstone(profile, who, str(stone)) else "Unlock")
			check(["Worn", "Wear", "Unlock"].all(func(part: String) -> bool: return (home.find_child(part, true, false) != null) == (part == state)), "%s: %s shows %s and nothing else" % [form, said, state])
	## A flick over the phone's page turns the two tabs, as its other pages' are turned.
	if phone:
		check(Swipe.turn_tabs(home._body, 1) and str(home._birth_tab) == "memory", "a flick left over the phone's dossier opens Memory")
		await _frames(2)
		check(Swipe.turn_tabs(home._body, -1) and str(home._birth_tab) == "birthstone", "and a flick right goes back to the Birthstone")
		await _frames(2)
	## Leaving the page and coming back opens it on the Birthstone again.
	home.show_birth_tab("memory")
	home.open("descend")
	home.open("delvers")
	await _frames(2)
	check(str(home._birth_tab) == "birthstone" and home.find_child("BirthLadder", true, false) != null, "%s: the Delvers page opens on the Birthstone" % form)

func _rows(home: Control) -> Array:
	var box: Node = home.find_child("MemoryRows", true, false)
	return box.get_children() if box != null else []

func _count_on(tab: Node) -> String:
	## The small count a tab wears after its word.
	return _said(tab.get_node_or_null("Heard")) if tab != null else ""

# --- the Bestiary's found lines ------------------------------------------------------------------

func _bestiary(app: Control, phone: bool, form: String) -> void:
	var home: Control = app.home
	var profile: Dictionary = app.profile
	check(DeepLore.places().all(func(place: String) -> bool: return not DeepLore.found(profile, place)), "nothing is found at first")
	home.open("bestiary")
	await _frames(3)
	## Nothing found: one quiet row under every mine's band, and no line.
	for key in DeepContent.mines_in_order():
		var band: Node = home.find_child("Stratum_" + str(key), true, false)
		check(band != null, "%s: the Bestiary has %s's band" % [form, str(key)])
		if band == null:
			continue
		var blanks: Array = band.find_children("FoundBlank", "", true, false)
		check(blanks.size() == 1 and _said(blanks[0]) == "Nothing found here yet" and blanks[0].find_child("Dashes", true, false) != null and band.find_children("Found_*", "", true, false).is_empty(),
			"%s: %s's band says nothing is found there yet, once" % [form, str(key)])
	await _fits(screen, "%s: the Bestiary with nothing found" % form)
	## The Seeps' line found: what it was written on over its words, between the band's head and
	## its creatures, and the quiet row gone. The other bands are as they were.
	DeepLore.find(profile, "SEEPS")
	home.open("bestiary", true)
	await _frames(3)
	var seeps: Node = home.find_child("Stratum_SEEPS", true, false)
	var found: Node = seeps.find_child("Found_SEEPS", true, false)
	var line: Dictionary = DeepLore.found_line("SEEPS")
	check(found != null and _said(found.find_child("On", true, false)) == str(line.on) and _said(found.find_child("Words", true, false)) == str(line.text), "%s: the Seeps' band keeps its found line (%s)" % [form, _said(found)])
	check(seeps.find_child("FoundBlank", true, false) == null, "%s: and no longer says nothing is found" % form)
	if found != null:
		var box: Node = found.get_parent()
		check(box.get_child(box.get_child_count() - 1) is GridContainer and found.get_index() > 0 and found.get_index() < box.get_child_count() - 1, "%s: the line stands between the band's head and its creatures" % form)
	var quarry: Node = home.find_child("Stratum_QUARRY", true, false)
	check(quarry.find_child("FoundBlank", true, false) != null and quarry.find_children("Found_*", "", true, false).is_empty(), "%s: the Quarry's band still waits" % form)
	## The Rift's band keeps the gate's line as well as its own.
	var rift: Node = home.find_child("Stratum_" + DeepLore.RIFT, true, false)
	check(rift.find_child("Found_" + DeepLore.GATE, true, false) == null and rift.find_children("FoundBlank", "", true, false).size() == 1, "%s: with neither found, the Rift's band has one quiet row" % form)
	DeepLore.find(profile, DeepLore.GATE)
	home.open("bestiary", true)
	await _frames(3)
	rift = home.find_child("Stratum_" + DeepLore.RIFT, true, false)
	var gate: Node = rift.find_child("Found_" + DeepLore.GATE, true, false)
	check(gate != null and _said(gate.find_child("Words", true, false)) == str(DeepLore.found_line(DeepLore.GATE).text), "%s: the gate's line is kept under the Rift's band" % form)
	check(rift.find_child("Found_" + DeepLore.RIFT, true, false) == null and rift.find_children("FoundBlank", "", true, false).size() == 1, "%s: and the Rift's own is still to find" % form)
	for key in DeepContent.mines_in_order():
		if str(key) != DeepLore.RIFT:
			check(home.find_child("Stratum_" + str(key), true, false).find_child("Found_" + DeepLore.GATE, true, false) == null, "%s: %s's band does not hold the gate's line" % [form, str(key)])
	## Everything found: a line under every band, two under the Rift's (the gate's first), no
	## quiet row, and the list still fits its window across and scrolls down it.
	for place in DeepLore.places():
		DeepLore.find(profile, str(place))
	home.open("bestiary", true)
	await _frames(3)
	check(home.find_children("FoundBlank", "", true, false).is_empty(), "%s: with everything found no band says otherwise" % form)
	for key in DeepContent.mines_in_order():
		var band: Node = home.find_child("Stratum_" + str(key), true, false)
		var kept: Array = band.find_children("Found_*", "", true, false).map(func(node: Node) -> String: return str(node.name).trim_prefix("Found_"))
		check(kept == DeepLore.band_places(str(key)), "%s: %s's band keeps %s (got %s)" % [form, str(key), str(DeepLore.band_places(str(key))), str(kept)])
	await _fits(screen, "%s: the Bestiary with every line found" % form)
	var list: Control = home.region_holder("bestiary_list")
	var scroller := list.get_parent() as ScrollContainer
	check(scroller != null and bool(scroller.get_meta("settled", false)) and list.size.x <= scroller.size.x + 0.5 and list.size.y > scroller.size.y, "%s: the list keeps its window's width and scrolls down (%s in %s)" % [form, str(list.size), str(scroller.size)])
	var wide: Array = []
	for node in list.find_children("Found_*", "", true, false):
		if not scroller.get_global_rect().grow_individual(1.5, 100000.0, 1.5, 100000.0).encloses((node as Control).get_global_rect()):
			wide.append("%s at %s" % [str(node.name), _rect((node as Control).get_global_rect())])
	check(wide.is_empty(), "%s: every found line keeps inside the list across: %s" % [form, ", ".join(wide)])
	## Picking a creature still only changes the two tiles: the list is not built again, and stays
	## where it was scrolled.
	var other: String = str(DeepBestiary.in_mine("SEEPS")[0])
	scroller.scroll_vertical = 120
	BestiaryPage.pick(home, other)
	await _frames(2)
	check(home._bestiary_pick == other and home.region_holder("bestiary_list") == list and scroller.scroll_vertical == 120 and list.find_child("Found_SEEPS", true, false) != null, "%s: picking a creature leaves the list and its lines where they were" % form)
	home.open("descend")

# --- measuring -----------------------------------------------------------------------------------

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _said(node: Node) -> String:
	## Every word a control shows, joined: its own text and its labels'.
	if node == null:
		return ""
	var parts: PackedStringArray = []
	if node is Label or node is Button:
		parts.append(str(node.get("text")))
	elif node is RichTextLabel:
		parts.append((node as RichTextLabel).get_parsed_text())
	for child in node.get_children():
		var more: String = _said(child)
		if not more.is_empty():
			parts.append(more)
	return " ".join(parts)

func _fits(node: Node, what: String) -> void:
	## Twice round the loop, so every container has sorted its children. Then: everything laid out
	## lies inside the screen and inside whatever clips it (only a `may_scroll` list scrolls), and
	## no word is set under the text floor.
	await process_frame
	await process_frame
	var found: Array = []
	_scan(node, Rect2(Vector2.ZERO, canvas), found)
	check(found.is_empty(), "%s fits its page: %s" % [what, "; ".join(found.slice(0, 4))])
	## The phone holds every word on its screen to its floor (tests/test_fit_phone.gd); the desk's
	## suite does not, so there only the lore's own pieces are measured.
	var small: Array = []
	var mine: Array = [node]
	if not DeepUi.phone:
		mine = node.find_children("BirthstoneArea", "", true, false) + node.find_children("Found*", "", true, false)
	for part in mine:
		_words(part, small)
	check(small.is_empty(), "%s sets no word under the text floor: %s" % [what, "; ".join(small.slice(0, 4))])

func _scan(node: Node, bounds: Rect2, found: Array) -> void:
	if (node is CanvasItem and not (node as CanvasItem).visible) or (node is CanvasLayer and not (node as CanvasLayer).visible):
		return
	if node is ScrollContainer:
		if not bool(node.get_meta("may_scroll", false)):
			found.append("%s scrolls" % _name(node))
			return
		var window: Rect2 = (node as Control).get_global_rect()
		if window.size.x > 0.5 and window.size.y > 0.5 and not bounds.grow(1.5).encloses(window):
			found.append("%s at %s runs past %s" % [_name(node), _rect(window), _rect(bounds)])
		return
	var inner: Rect2 = bounds
	if node is Control and (node is Container or node.get_parent() is Container):
		var rect: Rect2 = (node as Control).get_global_rect()
		if rect.size.x > 0.5 and rect.size.y > 0.5 and not bounds.grow(1.5).encloses(rect):
			found.append("%s at %s runs past %s" % [_name(node), _rect(rect), _rect(bounds)])
			return
	if node is Control and (node as Control).clip_contents:
		inner = bounds.intersection((node as Control).get_global_rect())
	for child in node.get_children():
		_scan(child, inner, found)

func _words(node: Node, found: Array) -> void:
	if (node is CanvasItem and not (node as CanvasItem).visible) or (node is CanvasLayer and not (node as CanvasLayer).visible):
		return
	if (node is Label or node is Button) and not str(node.get("text")).strip_edges().is_empty() and (node as Control).size.y > 0.5:
		var drawn: int = (node as Control).get_theme_font_size(&"font_size")
		if drawn < DeepUi.min_text():
			found.append("%s set at %d (floor %d)" % [_name(node), drawn, DeepUi.min_text()])
	for child in node.get_children():
		_words(child, found)

func _name(node: Node) -> String:
	var parts: Array = []
	var at: Node = node
	while at != null and at != screen and parts.size() < 4:
		var label: String = at.get_class() if str(at.name).begins_with("@") else str(at.name)
		if at is Label or at is Button:
			label += "'%s'" % str(at.get("text")).left(24)
		parts.push_front(label)
		at = at.get_parent()
	return "/".join(parts)

func _rect(rect: Rect2) -> String:
	return "(%d,%d %dx%d)" % [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)]
