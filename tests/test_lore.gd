extends SceneTree
## The lore a player meets (docs/LORE.md section 8): the pack's lines, when a delver speaks,
## what is kept on the profile, and a profile from before any of it.

var checks: int = 0
var failures: Array = []

func _init() -> void:
	_test_pack()
	_test_slots()
	_test_moments()
	_test_found()
	_test_profile()
	print("Lore: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _test_pack() -> void:
	check(DeepLore.validate(DeepContent.pack()).is_empty(), "the pack's lore is sound: %s" % str(DeepLore.validate(DeepContent.pack())))
	for key in DeepContent.section("characters"):
		var who: String = str(key)
		check(not DeepLore.delver(who).is_empty(), "%s has lore" % who)
		check(not DeepContent.mine(DeepLore.home(who)).is_empty(), "%s has a home mine" % who)
		for slot in ["woken", "own", "gate", "rift"]:
			check(not DeepLore.line(who, slot).is_empty(), "%s has a %s line" % [who, slot])
	## No home twice: each of the six held a different hall.
	var homes: Dictionary = {}
	for key in DeepContent.section("characters"):
		homes[DeepLore.home(str(key))] = true
	check(homes.size() == DeepContent.section("characters").size(), "six delvers, six halls")
	## A found line in every mine, one at the gate, and they read top to bottom.
	var places: Array = DeepLore.places()
	check(places.size() == DeepContent.section("mines").size() + 1, "a found line for every mine and the gate: %s" % str(places))
	check(places.front() == "QUARRY" and places[-2] == DeepLore.GATE and places.back() == DeepLore.RIFT, "the Quarry first, the gate before the Rift: %s" % str(places))
	for place in places:
		var found: Dictionary = DeepLore.found_line(str(place))
		check(not str(found.get("tag", "")).is_empty() and not str(found.get("on", "")).is_empty() and not str(found.get("text", "")).is_empty(), "%s's found line has its tag, what it is on, and its words" % str(place))
	## Bad lore is caught: a hall line with nowhere to be heard, a found line in no mine.
	var bad: Dictionary = DeepContent.pack().duplicate(true)
	bad.lore.delvers.ARDOR.hall = {"text": "words"}
	bad.lore.found["NOWHERE"] = {"tag": "x", "on": "y", "text": "z"}
	check(DeepLore.validate(bad).size() == 2, "a hall line with no place and a found line in no mine are both errors: %s" % str(DeepLore.validate(bad)))

func _test_slots() -> void:
	check(DeepLore.slots("ARDOR") == DeepLore.SLOTS, "Ardor has all five lines")
	check(DeepLore.slots("FLORIN") == ["woken", "own", "gate", "rift"], "Florin has no hall line yet: %s" % str(DeepLore.slots("FLORIN")))
	check(DeepLore.where("ARDOR", "woken") == "Woken" and DeepLore.where("ARDOR", "hall") == "In the halls", "Ardor's rows: woken, then the halls")
	check(DeepLore.where("ARDOR", "own") == "The Quarry" and DeepLore.where("ARDOR", "gate") == "The gate" and DeepLore.where("ARDOR", "rift") == "The Rift", "Ardor's rows name the Quarry, the gate, and the Rift")
	check(DeepLore.where("VESPER", "hall") == "The Furnace" and DeepLore.where("VESPER", "own") == "The Seeps", "Vesper's hall line is the Furnace's, her own the Seeps'")
	check(DeepLore.where("CADENCE", "hall") == "At a keystone", "Cadence's hall line is said at a keystone")
	check(DeepLore.where("FLORIN", "own") == "The Hollow", "Florin's own hall is the Hollow")

func _test_moments() -> void:
	var profile: Dictionary = DeepProfile.new_profile("T")
	var quarry: Dictionary = {"kind": "mine", "mine": "QUARRY"}
	## The first time down, a delver wakes, whatever the mine.
	check(DeepLore.due(profile, "ARDOR", quarry) == "woken", "Ardor's first words come first")
	check(DeepLore.hear(profile, "ARDOR", "woken"), "hearing a line is new the first time")
	check(not DeepLore.hear(profile, "ARDOR", "woken"), "and not the second")
	check(DeepLore.due(profile, "ARDOR", quarry) == "own", "then the Quarry is Ardor's own hall")
	DeepLore.hear(profile, "ARDOR", "own")
	check(DeepLore.due(profile, "ARDOR", quarry).is_empty(), "nothing more to say in the Quarry")
	check(DeepLore.due(profile, "ARDOR", {"kind": "mine", "mine": "WARRENS"}) == "hall", "below the Quarry, any hall")
	DeepLore.hear(profile, "ARDOR", "hall")
	check(DeepLore.due(profile, "ARDOR", {"kind": "mine", "mine": "SEEPS"}).is_empty(), "and only once")
	check(DeepLore.due(profile, "ARDOR", {"kind": "gate"}) == "gate", "the gate has its line")
	check(DeepLore.due(profile, "ARDOR", {"kind": "mine", "mine": "RIFT"}) == "rift", "the Rift has its line")
	check(DeepLore.due(profile, "ARDOR", {"kind": "keystone"}).is_empty(), "Ardor says nothing at a keystone")
	DeepLore.hear(profile, "ARDOR", "gate")
	DeepLore.hear(profile, "ARDOR", "rift")
	check(DeepLore.heard_count(profile, "ARDOR") == 5, "five heard")
	check(DeepLore.due(profile, "ARDOR", {"kind": "gate"}).is_empty() and DeepLore.due(profile, "ARDOR", {"kind": "mine", "mine": "RIFT"}).is_empty(), "and nothing is said twice")
	## A hall line belongs to its hall; the Rift never takes one.
	DeepLore.hear(profile, "VESPER", "woken")
	check(DeepLore.due(profile, "VESPER", quarry).is_empty(), "Vesper has nothing for the Quarry")
	check(DeepLore.due(profile, "VESPER", {"kind": "mine", "mine": "FURNACE"}) == "hall", "her hall line is the Furnace's")
	check(DeepLore.due(profile, "VESPER", {"kind": "mine", "mine": "SEEPS"}) == "own", "the Seeps is her own")
	DeepLore.hear(profile, "PUCK", "woken")
	check(DeepLore.due(profile, "PUCK", quarry) == "hall", "Puck's hall line is the Quarry's")
	DeepLore.hear(profile, "CADENCE", "woken")
	check(DeepLore.due(profile, "CADENCE", {"kind": "keystone"}) == "hall", "Cadence speaks at a keystone")
	check(DeepLore.due(profile, "CADENCE", {"kind": "mine", "mine": "WARRENS"}).is_empty(), "and not on walking into a hall that is not his")
	## Florin has no hall line, so nothing is due for one anywhere.
	DeepLore.hear(profile, "FLORIN", "woken")
	check(DeepLore.due(profile, "FLORIN", {"kind": "mine", "mine": "SEEPS"}).is_empty() and DeepLore.due(profile, "FLORIN", {"kind": "keystone"}).is_empty(), "Florin's missing line is never due")
	check(DeepLore.due(profile, "FLORIN", {"kind": "mine", "mine": "GEODE"}) == "own", "the Hollow is Florin's own")
	check(not DeepLore.hear(profile, "FLORIN", "hall"), "a line that is not written cannot be heard")
	check(DeepLore.heard_count(profile, "FLORIN") == 1 and DeepLore.slots("FLORIN").size() == 4, "Florin: 1 of 4")
	## Someone who is not a delver, or a moment that is not one, says nothing.
	check(DeepLore.due(profile, "NOBODY", quarry).is_empty() and DeepLore.due(profile, "ARDOR", {}).is_empty() and DeepLore.due(profile, "ARDOR", {"kind": "mine"}).is_empty(), "no delver, no moment, no line")

func _test_found() -> void:
	var profile: Dictionary = DeepProfile.new_profile("T")
	check(DeepLore.found_due(profile, "QUARRY") and DeepLore.found_due(profile, DeepLore.GATE), "nothing is found at first")
	check(DeepLore.find(profile, "QUARRY") and not DeepLore.find(profile, "QUARRY"), "a line is found once")
	check(DeepLore.found(profile, "QUARRY") and not DeepLore.found_due(profile, "QUARRY"), "and then it is kept")
	check(not DeepLore.find(profile, "NOWHERE") and not DeepLore.found_due(profile, "NOWHERE"), "nothing is found where nothing is written")
	check(DeepLore.band_places("SEEPS") == ["SEEPS"], "a mine's band keeps its own line")
	check(DeepLore.band_places(DeepLore.RIFT) == [DeepLore.GATE, DeepLore.RIFT], "the Rift's band keeps the gate's line too")
	check(DeepLore.place_name(DeepLore.GATE) == "The gate" and DeepLore.place_name("GEODE") == "The Hollow", "places have their names")

func _test_profile() -> void:
	## A save from before the lore reads as nothing heard, and is mended in place.
	var old: Dictionary = DeepProfile.new_profile("T")
	old.erase("lore")
	check(not DeepLore.heard(old, "ARDOR", "woken") and not DeepLore.found(old, "QUARRY"), "an old save has heard and found nothing")
	check(DeepProfile.upgrade(old) or old.has("lore"), "and gains the field")
	## A damaged field does not stop anything.
	var bad: Dictionary = DeepProfile.new_profile("T")
	bad["lore"] = {"heard": [1, 2], "found": "QUARRY"}
	check(not DeepLore.heard(bad, "ARDOR", "woken") and DeepLore.hear(bad, "ARDOR", "woken") and DeepLore.find(bad, "QUARRY"), "a damaged record is put right")
	bad["lore"] = "gone"
	check(DeepProfile.repair(bad) and bad.lore is Dictionary, "repair puts a lost record back")
	bad.lore["heard"] = {"ARDOR": "woken"}
	check(DeepLore.hear(bad, "ARDOR", "own") and DeepLore.heard(bad, "ARDOR", "own"), "one delver's damaged list is put right too")
	## It survives the save file's round trip.
	var kept: Dictionary = DeepProfile.new_profile("T")
	DeepLore.hear(kept, "RUE", "woken")
	DeepLore.find(kept, DeepLore.GATE)
	var back: Variant = JSON.parse_string(JSON.stringify(kept))
	check(back is Dictionary and DeepLore.heard(back, "RUE", "woken") and DeepLore.found(back, DeepLore.GATE), "what is heard and found comes back from a save")
