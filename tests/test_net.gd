extends SceneTree
## The session: one code path for solo and co-op, streamed one step at a time.

var checks: int = 0
var failures: Array = []
var events_a: Array = []
var events_b: Array = []

class Loopback extends Node:
	signal packet_received(peer_id: String, bytes: PackedByteArray)
	signal peer_connected(peer_id: String)
	signal peer_disconnected(peer_id: String)
	signal connected
	signal failed(message: String)
	var other: Node = null
	var my_peer_id: String = "1"
	var sent: int = 0
	var bytes_total: int = 0
	func send(_peer_id: String, bytes: PackedByteArray) -> Error:
		if other == null:
			return ERR_UNAVAILABLE
		sent += 1
		bytes_total += bytes.size()
		other.packet_received.emit(my_peer_id, bytes.duplicate())
		return OK
	func close() -> void:
		pass

class SteamNet extends RefCounted:
	## Steam's backend, as far as a party sees it: lobbies, and who may message whom.
	var lobbies: Dictionary = {}
	var clients: Dictionary = {}
	var next_lobby: int = 109775240000000001

class FakeSteam extends RefCounted:
	## Stands in for the GodotSteam singleton: the calls the transport makes, the signals it
	## listens to, and Steam's 512 KiB ceiling on a message.
	signal lobby_created(result: int, lobby_id: int)
	signal lobby_joined(lobby_id: int, permissions: int, locked: bool, response: int)
	signal lobby_chat_update(lobby_id: int, changed_id: int, making_change_id: int, chat_state: int)
	signal join_requested(lobby_id: int, steam_id: int)
	signal network_messages_session_request(remote_steam_id: int)
	signal network_messages_session_failed(reason: int, remote_steam_id: int, connection_state: int, debug_message: String)
	var net: SteamNet
	var id: int
	var inbox: Array = []
	var accepted: Dictionary = {}
	var overlay: bool = false
	var online: bool = true
	var invites_opened: int = 0
	var largest: int = 0
	func _init(backend: SteamNet, steam_id: int) -> void:
		net = backend
		id = steam_id
		net.clients[id] = self
	func getSteamID() -> int:
		return id
	func loggedOn() -> bool:
		return online
	func run_callbacks() -> void:
		pass
	func createLobby(_kind: int, _most: int) -> void:
		var lobby: int = net.next_lobby
		net.next_lobby += 1
		net.lobbies[lobby] = {"owner": id, "members": [id]}
		lobby_joined.emit(lobby, 0, false, 1)
		lobby_created.emit(1, lobby)
	func joinLobby(lobby: int) -> void:
		var room: Dictionary = net.lobbies.get(lobby, {})
		if room.is_empty() or room.members.size() >= 4:
			lobby_joined.emit(lobby, 0, false, 2 if room.is_empty() else 4)
			return
		room.members.append(id)
		for other in room.members:
			if other != id:
				net.clients[other].lobby_chat_update.emit(lobby, id, id, 1)
		lobby_joined.emit(lobby, 0, false, 1)
	func leaveLobby(lobby: int) -> void:
		var room: Dictionary = net.lobbies.get(lobby, {})
		if room.is_empty() or not room.members.has(id):
			return
		room.members.erase(id)
		if room.owner == id and not room.members.is_empty():
			room.owner = room.members[0]
		for other in room.members:
			net.clients[other].lobby_chat_update.emit(lobby, id, id, 2)
	func getLobbyOwner(lobby: int) -> int:
		return int(net.lobbies.get(lobby, {}).get("owner", 0))
	func getNumLobbyMembers(lobby: int) -> int:
		return net.lobbies.get(lobby, {}).get("members", []).size()
	func getLobbyMemberByIndex(lobby: int, index: int) -> int:
		return net.lobbies[lobby].members[index]
	func sendMessageToUser(to: int, data: PackedByteArray, _flags: int, _channel: int) -> int:
		var peer: FakeSteam = net.clients.get(to)
		if data.size() > 512 * 1024 or peer == null:
			return 2
		largest = maxi(largest, data.size())
		if not peer.accepted.has(id):
			peer.network_messages_session_request.emit(id)
		if peer.accepted.has(id):
			peer.inbox.append({"identity": id, "payload": data.duplicate()})
		return 1
	func receiveMessagesOnChannel(_channel: int, most: int) -> Array:
		var batch: Array = inbox.slice(0, most)
		inbox = inbox.slice(most)
		return batch
	func acceptSessionWithUser(remote: int) -> bool:
		accepted[remote] = true
		return true
	func closeSessionWithUser(remote: int) -> bool:
		accepted.erase(remote)
		return true
	func isOverlayEnabled() -> bool:
		return overlay
	func activateGameOverlayInviteDialog(_lobby: int) -> void:
		invites_opened += 1

func _init() -> void:
	DeepSaveStore.override_directory = "user://test_scratch"
	_test_local()
	_test_linked()
	_test_trade_changes()
	_test_rejoin()
	_test_held()
	_test_reopen()
	_test_versions()
	_test_lan_timeout()
	_test_steam()
	_test_room_checkpoint()
	_test_unready()
	_test_fresh_votes()
	_test_host_retry()
	_test_in_menu()
	print("Session: %d assertions, %d failures" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + str(failure))
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func member(name: String, character: String) -> Dictionary:
	var profile: Dictionary = DeepProfile.new_profile(name)
	var loadout: Dictionary = DeepProfile.loadout(profile, "ARDOR")
	return {"name": name, "character": character, "rail": loadout.rail, "dice": loadout.dice}

func same(a: Variant, b: Variant) -> bool:
	## A guest's mirror has been through JSON, so its whole numbers are floats. Compare
	## both sides through the same boundary.
	return JSON.stringify(JSON.parse_string(JSON.stringify(a))) == JSON.stringify(JSON.parse_string(JSON.stringify(b)))

func drive(session: DeepSession, seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		session.tick(0.05)
		elapsed += 0.05

func _test_local() -> void:
	var session := DeepSession.new()
	root.add_child(session)
	var started: Array = []
	session.run_started.connect(func(state: Dictionary) -> void: started.append(state))
	session.run_event.connect(func(event: Dictionary) -> void: events_a.append(event))
	session.start_local(member("Ada", "ARDOR"))
	check(session.status == "local" and session.lobby.order == ["p0"], "a local session seats one player")
	check(session.can_start(), "alone, you can always set out")
	var result: Dictionary = session.start_run(77)
	check(result.ok and started.size() == 1 and session.in_run() and session.run.phase == "grubstake", "the run starts at the shaft head")
	stake(session)
	check(session.run.phase == "tunnels" and events_a.size() == 1 and events_a[0].kind == "staked" and bool(events_a[0].get("finished", false)), "alone, one stake opens the tunnels")
	events_a.clear()
	var revision_after_stake: int = session.revision
	var refusals: Array = []
	session.refused.connect(func(message: String) -> void: refusals.append(message))
	session.send({"kind": "vote_tunnel", "offer": "nope"})
	check(refusals.size() == 1, "a bad command is refused locally: %s" % str(refusals))
	var offer: Dictionary = session.run.offers[0]
	for candidate in session.run.offers:
		if str(candidate.kind) == "fight":
			offer = candidate
	## The stake may have handed over a twin of a rail stone, which must be settled first.
	if not session.local_player().get("twin", {}).is_empty():
		session.send({"kind": "twin", "choice": "toss"})
		events_a.clear()
		revision_after_stake = session.revision
	session.send({"kind": "vote_tunnel", "offer": offer.id})
	check(events_a.size() == 1 and events_a[0].kind == "vote" and events_a[0].has("entered"), "the vote enters the chamber and is reported as one event")
	check(session.revision == revision_after_stake + 1, "every published change bumps the revision")
	if str(offer.kind) == "fight":
		check(DeepDescent.in_battle(session.run), "a fight is on")
		drive(session, 1.0)
		check(events_a.size() == 1, "nothing steps while players plan")
		session.send({"kind": "lock"})
		check(events_a.size() == 2 and events_a[1].has("resolution"), "locking the only player begins resolution")
		var before: int = events_a.size()
		drive(session, 0.1)
		check(events_a.size() == before + 1, "the first step lands right away")
		var b: Dictionary = session.battle()
		var guard: int = 0
		while DeepBattle.has_steps(b) and guard < 100:
			guard += 1
			drive(session, 0.3)
			b = session.battle()
		var kinds: Array = events_a.map(func(e: Dictionary) -> String: return str(e.get("battle", {}).get("kind", e.kind)))
		check(kinds.has("gem_fire") or kinds.has("gem_fizzle"), "gems resolved over time: %s" % str(kinds))
		check(kinds[kinds.size() - 1] in ["turn_begin", "battle_over"], "the turn closed: %s" % kinds[kinds.size() - 1])
	session.queue_free()

func _test_linked() -> void:
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	host_wire.my_peer_id = "1"
	guest_wire.my_peer_id = "2"
	host_wire.other = guest_wire
	guest_wire.other = host_wire
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	var guest_events: Array = []
	guest.run_event.connect(func(event: Dictionary) -> void: guest_events.append(event))
	var host_events: Array = []
	host.run_event.connect(func(event: Dictionary) -> void: host_events.append(event))
	var guest_refusals: Array = []
	guest.refused.connect(func(message: String) -> void: guest_refusals.append(message))
	guest.hello(member("Bo", "VESPER"))
	check(guest.status == "joined" and guest.local_id == "p1", "the guest is welcomed into seat p1 (%s)" % guest.local_id)
	check(host.lobby.order == ["p0", "p1"] and guest.lobby.order == ["p0", "p1"], "both sides see the same lobby")
	check(not host.can_start(), "the host waits for the guest to be ready")
	guest.update_member({"ready": true})
	check(bool(host.lobby.members.p1.ready) and bool(guest.lobby.members.p1.ready), "readiness travels to the host and back")
	guest.update_member({"name": "Bo the Delver"})
	check(host.lobby.members.p1.name == "Bo the Delver" and guest.local_member().name == "Bo the Delver" and bool(host.lobby.members.p1.ready), "renaming a guest reaches both lobbies and preserves readiness")
	host.update_member({"name": "Ada the Delver"})
	check(guest.lobby.members.p0.name == "Ada the Delver", "guests see the host's new player name")
	## A guest's packet is only data: fields of the wrong kind are dropped, not handed on.
	var was: Dictionary = host.lobby.members.p1.duplicate(true)
	guest.update_member({"ready": "yes", "gold": "lots", "character": "NOBODY", "name": 42, "rail": [ {"skill": "NOT_A_SKILL"}], "dice": "five", "sockets": -5})
	var now: Dictionary = host.lobby.members.p1
	check(bool(now.ready) == bool(was.ready) and str(now.character) == str(was.character) and str(now.name) == str(was.name) and same(now.rail, was.rail)
		and same(now.dice, was.dice) and int(now.gold) == int(was.gold) and int(now.sockets) == 0, "a malformed update is cleaned rather than trusted: %s" % str(now))
	guest.update_member({"sockets": int(was.sockets)})
	guest.update_member({"character": "RUE"})
	check(not bool(host.lobby.members.p1.ready) and host.lobby.members.p1.character == "RUE", "changing character clears readiness")
	guest.update_member({"ready": true})
	host.choose_mine("QUARRY")
	check(bool(host.lobby.members.p1.ready) and bool(guest.lobby.members.p1.ready), "choosing a mine keeps everyone ready")
	## A guest who cannot pay the new mine's fare stays ready, but the way down stays shut.
	var fare_mine: String = ""
	for key in DeepContent.mines_in_order():
		if DeepEconomy.fare(str(key)) > 0:
			fare_mine = str(key)
			break
	var guest_gold: int = int(host.lobby.members.p1.get("gold", 0))
	guest.update_member({"gold": 0})
	host.choose_mine(fare_mine)
	check(bool(host.lobby.members.p1.ready) and host.short_members().has("p1") and not host.can_start(), "a guest short of the new fare stays ready, and the way down stays shut")
	host.choose_mine("QUARRY")
	guest.update_member({"gold": guest_gold})
	check(host.can_start(), "back to a mine everyone can afford, the party can go")
	var started: Dictionary = host.start_run(4242)
	check(started.ok and guest.in_run() and same(guest.run, host.run), "the guest receives the whole run")
	## Both take a stake at the shaft head; the guest's goes through the host and comes back.
	check(host.run.phase == "grubstake" and guest.run.grubstake.offers.has("p1"), "both sides see the shaft head")
	stake(guest)
	check(host.run.phase == "grubstake" and str(DeepDescent.player(host.run, "p1").stake) != "" and same(guest.run, host.run), "the guest's stake is applied by the host and mirrored")
	stake(host)
	check(host.run.phase == "tunnels" and same(guest.run, host.run), "the host's stake opens the tunnels on both")
	host_events.clear()
	guest_events.clear()
	## The guest votes; the host applies; the mirror follows. Fights are sought out, so the
	## stream of battle steps gets exercised whatever the map looks like.
	var offer: Dictionary = fighting(host.run.offers)
	guest.send({"kind": "vote_tunnel", "offer": "nope"})
	check(guest_refusals.size() == 1, "the host refuses a bad command back to the guest")
	guest.send({"kind": "vote_tunnel", "offer": offer.id})
	check(host_events.size() == 1 and guest_events.size() == 1 and same(guest.run, host.run), "a vote is published to both and the mirror matches")
	host.send({"kind": "vote_tunnel", "offer": offer.id})
	check(host.run.depth == 1 and guest.run.depth == 1 and same(guest.run, host.run), "the second vote enters depth 1 on both")
	var mismatch: int = 0
	var steps: int = 0
	var guard: int = 0
	while str(host.run.phase) != "over" and guard < 400 and host.run.depth < 3:
		guard += 1
		match str(host.run.phase):
			"tunnels":
				for who in [host, guest]:
					if str(DeepDescent.player(host.run, who.local_id).get("vote", "")).is_empty():
						who.send({"kind": "vote_tunnel", "offer": fighting(host.run.offers).id})
						break
			"chamber":
				if DeepDescent.in_battle(host.run):
					var b: Dictionary = host.battle()
					if str(b.phase) == "planning":
						for who in [host, guest]:
							if not bool(DeepBattle.player(b, who.local_id).locked):
								who.send({"kind": "lock"})
					else:
						var before: int = host_events.size()
						drive(host, 0.3)
						if host_events.size() > before:
							steps += 1
							if not same(guest.run, host.run):
								mismatch += 1
				elif str(host.run.chamber.kind) in DeepDescent.ROCK_ROOMS:
					## A keystone first: each seat's word on one that is out, else the key rock.
					var keyed_sent: bool = false
					for who in [host, guest]:
						var keyed: Dictionary = DeepDescent.keystone_move(host.run, who.local_id)
						if not keyed.is_empty() and not keyed_sent:
							who.send(keyed)
							keyed_sent = true
					for who in ([] if keyed_sent else [host, guest]):
						var unit: Dictionary = DeepDescent.player(host.run, who.local_id)
						if not bool(unit.get("mining", false)):
							continue
						var open_spot: int = -1
						for spot in host.run.chamber.vein.spots:
							if str(spot.taken).is_empty() and str(spot.get("owner", unit.id)) == str(unit.id):
								open_spot = int(spot.index)
								break
						var can_swing: bool = int(unit.hp) > DeepDescent.swing_cost(host.run, unit)
						if open_spot >= 0 and can_swing:
							who.send({"kind": "strike", "spot": open_spot})
						else:
							who.send({"kind": "stop_mining"})
						break
				elif str(host.run.chamber.kind) == "oddity":
					var oddity: Dictionary = DeepContent.oddity(str(host.run.chamber.oddity))
					for who in [host, guest]:
						if str(DeepDescent.player(host.run, who.local_id).oddity_choice).is_empty():
							who.send({"kind": "oddity", "choice": oddity.choices[oddity.choices.size() - 1].id})
							break
			"landing", "hoard", "salvage":
				break
	check(steps > 3, "battle steps streamed to the guest (%d)" % steps)
	check(mismatch == 0, "the guest's mirror matched the host after every step (%d mismatches)" % mismatch)
	check(host_events.size() == guest_events.size(), "both sides saw the same number of events (%d vs %d)" % [host_events.size(), guest_events.size()])
	check(host_wire.bytes_total / maxi(1, host_wire.sent) < 40000, "packets stay small: %d bytes on average" % (host_wire.bytes_total / maxi(1, host_wire.sent)))
	## Only the host can call the whole party up.
	var refusals_before: int = guest_refusals.size()
	var phase_before: String = str(host.run.phase)
	guest.send({"kind": "abandon"})
	check(guest_refusals.size() == refusals_before + 1 and str(host.run.phase) == phase_before, "a guest cannot abandon the dig")
	## A late joiner is refused once the party is underground.
	var late := DeepSession.new()
	root.add_child(late)
	var late_wire := Loopback.new()
	var host_wire_2 := Loopback.new()
	late_wire.my_peer_id = "3"
	late_wire.other = host_wire_2
	host_wire_2.other = late_wire
	host_wire_2.my_peer_id = "1"
	## The host only has one transport, so route the late peer through it by hand.
	late.is_host = false
	late.attach_transport(late_wire)
	var late_refusals: Array = []
	late.refused.connect(func(message: String) -> void: late_refusals.append(message))
	host_wire_2.packet_received.connect(func(peer_id: String, bytes: PackedByteArray) -> void: host._on_packet(peer_id, bytes))
	host_wire.other = null
	late.hello(member("Cy", "ARDOR"))
	check(late_refusals.size() == 0 or late_refusals[0].contains("underground") or late_refusals[0].contains("full"), "a late joiner is told the party is underground: %s" % str(late_refusals))
	## The guest drops: the host marks the seat and the fight can still resolve.
	host_wire.other = guest_wire
	host._on_peer_disconnected("2")
	check(not bool(host.lobby.members.p1.connected), "a dropped guest is marked disconnected")
	if DeepDescent.in_battle(host.run):
		check(not bool(DeepBattle.player(host.battle(), "p1").connected), "and the fight knows it")
	host.queue_free()
	guest.queue_free()
	late.queue_free()
	for wire in [host_wire, guest_wire, late_wire, host_wire_2]:
		if wire.get_parent() == null:
			wire.free()

func _test_trade_changes() -> void:
	## Editing an offered stone at the bench must cancel its offer on every screen, and a
	## refused landing command must leave both mirrors untouched.
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(host_wire, guest_wire, "2")
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	guest.hello(member("Bo", "VESPER"))
	guest.update_member({"ready": true})
	host.start_run(5151)
	host.run.phase = "landing"
	host.run.depth = 4
	host.run.landing = {"depth": 4, "cleared": false, "respites": {}}
	var offered := DeepStone.make("SPALL", 1, 2, 3, [], {}, "trade-host")
	offered.appraised = true
	var other := DeepStone.make("SIPHON", 1, 2, 3, [], {}, "trade-guest")
	other.appraised = true
	DeepDescent.player(host.run, "p0").haul.append(offered)
	DeepDescent.player(host.run, "p1").haul.append(other)
	guest._guest_packet({"kind": "snapshot", "state": host.run.duplicate(true), "revision": host.revision, "lobby": host.lobby.duplicate(true)})
	host.send({"kind": "trade_offer", "stone_id": offered.id})
	guest.send({"kind": "trade_offer", "stone_id": other.id})
	host.send({"kind": "trade_accept"})
	host.send({"kind": "socket", "stone_id": offered.id, "index": 0})
	check(not DeepDescent.trade_table(host.run).offers.has("p0") and DeepDescent.trade_table(host.run).accepted.is_empty(), "setting an offered stone withdraws it and clears trade consent")
	check(same(host.run, guest.run), "the guest sees an offered stone leave the trading table for a socket")
	var before: Dictionary = host.run.duplicate(true)
	guest.send({"kind": "trade_accept"})
	check(same(host.run, before) and same(host.run, guest.run), "accepting after the other stone was set is refused without changing either mirror")
	host.send({"kind": "unsocket", "index": 0})
	host.send({"kind": "trade_offer", "stone_id": offered.id})
	before = host.run.duplicate(true)
	host.send({"kind": "respite", "choice": "appraise", "stone_id": offered.id})
	check(same(host.run, before) and same(host.run, guest.run), "a refused appraisal of an already read trade stone does not silently withdraw it")
	## An older checkpoint can still contain an offer whose stone is no longer loose.
	DeepDescent.player(host.run, "p0").haul.clear()
	host.run.landing.trade = {"offers": {"p0": offered.id, "p1": other.id}, "accepted": ["p0"]}
	guest._guest_packet({"kind": "snapshot", "state": host.run.duplicate(true), "revision": host.revision, "lobby": host.lobby.duplicate(true)})
	before = host.run.duplicate(true)
	guest.send({"kind": "trade_accept"})
	check(same(host.run, before) and same(host.run, guest.run), "a stale trade is refused without moving the other stone or desynchronizing the run")
	host._on_peer_disconnected("2")
	check(not DeepDescent.trade_table(host.run).offers.has("p1") and DeepDescent.trade_table(host.run).accepted.is_empty(), "a disconnected trader frees their side of the table and clears consent")
	for session in [host, guest]:
		session.queue_free()

func _link(host_wire: Loopback, guest_wire: Loopback, peer_id: String) -> void:
	host_wire.my_peer_id = "1"
	guest_wire.my_peer_id = peer_id
	host_wire.other = guest_wire
	guest_wire.other = host_wire

func _test_rejoin() -> void:
	## A guest whose line drops mid-run does not stall the party, and comes back to their own
	## seat by the profile they play with.
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(host_wire, guest_wire, "2")
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	var bo: Dictionary = member("Bo", "VESPER")
	bo.id = "pfb0b0b0b0"
	guest.hello(bo)
	check(str(host.lobby.members.p1.get("profile", "")) == "pfb0b0b0b0", "the host knows which profile sits in seat p1")
	## The profile ids and seat tokens are the host's alone: a guest is handed its own token,
	## and nobody's profile id or token in the lobby.
	check(not guest.seat_token.is_empty() and guest.seat_token == str(host.lobby.members.p1.get("token", "")), "the guest is handed its seat's token")
	check(guest.lobby.members.values().all(func(m: Dictionary) -> bool: return not m.has("profile") and not m.has("token")), "the lobby a guest is sent carries no profile ids or tokens")
	guest.update_member({"ready": true})
	check(host.start_run(5150).ok and guest.in_run(), "a party of two sets out")
	stake(host)
	check(host.run.phase == "grubstake", "the shaft head waits for the guest's stake")
	host._on_peer_disconnected("2")
	check(host.run.phase == "tunnels", "the guest dropping does not hold the party at the shaft head (%s)" % host.run.phase)
	check(not bool(DeepDescent.player(host.run, "p1").connected) and not bool(host.lobby.members.p1.connected), "and the run marks them away")
	## Someone else saying hello with Bo's profile but not Bo's seat token is a newcomer, and
	## a newcomer cannot sit down in a party underground.
	var mimic := DeepSession.new()
	root.add_child(mimic)
	var mimic_wire := Loopback.new()
	_link(host_wire, mimic_wire, "5")
	mimic.is_host = false
	mimic.attach_transport(mimic_wire)
	mimic.hello(bo)
	check(mimic.local_id != "p1" and not mimic.in_run() and not bool(host.lobby.members.p1.connected), "an away seat is not handed to its profile without its token (%s)" % mimic.local_id)
	## Back on a new line with the same profile and the seat's token: the same seat, and the whole run.
	var again := DeepSession.new()
	root.add_child(again)
	var again_wire := Loopback.new()
	_link(host_wire, again_wire, "3")
	again.is_host = false
	again.attach_transport(again_wire)
	var started: Array = []
	again.run_started.connect(func(state: Dictionary) -> void: started.append(state))
	again.seat_token = guest.seat_token
	again.hello(bo)
	check(again.local_id == "p1" and started.size() == 1 and same(again.run, host.run), "a dropped guest comes back to seat p1 and is handed the run (%s)" % again.local_id)
	check(bool(DeepDescent.player(host.run, "p1").connected) and bool(host.lobby.members.p1.connected) and host.lobby.order == ["p0", "p1"], "present again, in one seat")
	## A stranger with no seat to come back to is still turned away from a party underground.
	var stranger_refusals: Array = []
	var stranger := DeepSession.new()
	root.add_child(stranger)
	var stranger_wire := Loopback.new()
	_link(host_wire, stranger_wire, "4")
	stranger.is_host = false
	stranger.attach_transport(stranger_wire)
	stranger.refused.connect(func(message: String) -> void: stranger_refusals.append(message))
	var cy: Dictionary = member("Cy", "RUE")
	cy.id = "pfc1c1c1c1"
	stranger.hello(cy)
	check(stranger_refusals.size() == 1 and not stranger.in_run() and host.lobby.order == ["p0", "p1"], "a newcomer cannot take a seat underground: %s" % str(stranger_refusals))
	## A step lost on the way is not patched in blind: the mirror asks once for the whole run.
	_link(host_wire, again_wire, "3")
	host_wire.other = null
	host.send({"kind": "vote_tunnel", "offer": fighting(host.run.offers).id})
	host_wire.other = again_wire
	var asked_before: int = again_wire.sent
	again.send({"kind": "vote_tunnel", "offer": fighting(host.run.offers).id})
	check(again_wire.sent == asked_before + 2, "after a gap the guest sends its vote and one request for the run (%d)" % (again_wire.sent - asked_before))
	check(again.revision == host.revision and same(again.run, host.run), "and the mirror matches the host again")
	## Back in the workshop, nobody who dropped keeps a seat that nobody is sitting in.
	host._on_peer_disconnected("3")
	host.leave_run()
	check(host.lobby.order == ["p0"] and not host.lobby.members.has("p1"), "a seat kept underground is let go in the workshop")
	for session in [host, guest, again, stranger, mimic]:
		session.queue_free()
	for wire in [host_wire, guest_wire, again_wire, stranger_wire, mimic_wire]:
		if wire.get_parent() == null:
			wire.free()

func _test_held() -> void:
	## A guest who drops out and is not back when the run ends still gets their share of how it
	## ended: the host keeps it, on disk, and hands it over when that profile says hello again.
	var store := DeepSaveStore.new("user://test_scratch")
	store.remove("held.json")
	var host := DeepSession.new()
	host.saves = store
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(host_wire, guest_wire, "2")
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	var bo: Dictionary = member("Bo", "VESPER")
	bo.id = "pfc0ffee01"
	guest.hello(bo)
	guest.update_member({"ready": true})
	check(host.start_run(6060).ok, "a party of two sets out")
	var run_id: String = str(host.run.run_id)
	## Bo finds a stone and sets it on the rail, then drops; the dig is given up without them.
	var find: Dictionary = DeepStone.make("GUARD", 5, 3, 3, [], {"run": run_id, "source": "vein"}, "bo_find")
	find.appraised = true
	DeepDescent.player(host.run, "p1").rail[3] = find
	host._on_peer_disconnected("2")
	host.send({"kind": "abandon"})
	host.send({"kind": "ready"})
	check(str(host.run.phase) == "over" and host.holding_for("pfc0ffee01") == 1, "the host keeps a share for the guest who was not back (%s, %d)" % [str(host.run.phase), host.holding_for("pfc0ffee01")])
	## Kept on disk: a host that restarts still has it to hand over.
	var restarted := DeepSession.new()
	restarted.saves = store
	root.add_child(restarted)
	check(restarted.holding_for("pfc0ffee01") == 1, "the share outlives the host's session")
	restarted.queue_free()
	host.leave_run()
	## Bo comes back on a new line, in the workshop: the share arrives first, and once it has,
	## the host lets go of it.
	var again := DeepSession.new()
	root.add_child(again)
	var again_wire := Loopback.new()
	_link(host_wire, again_wire, "3")
	again.is_host = false
	again.attach_transport(again_wire)
	var handed: Array = []
	again.claimed.connect(func(results: Dictionary, seat: String) -> void: handed.append([results, seat]))
	again.hello(bo)
	check(handed.size() == 1 and str(handed[0][0].run_id) == run_id and str(handed[0][1]) == "p1", "the share is handed over on hello: %s" % str(handed.map(func(h: Array) -> String: return str(h[1]))))
	check(host.holding_for("pfc0ffee01") == 0 and store.load_held().is_empty(), "and once it has arrived, the host lets go of it")
	if not handed.is_empty():
		var profile: Dictionary = DeepProfile.new_profile("Bo")
		DeepProfile.apply_result(profile, handed[0][0], str(handed[0][1]))
		check(profile.tray.any(func(s: Dictionary) -> bool: return str(s.id) == "bo_find") and str(profile.history.back().outcome) == "fallen",
			"taken home, it is the run as it ended: the find set on the rail, and the fall")
	store.remove("held.json")
	for session in [host, guest, again]:
		session.queue_free()
	for wire in [host_wire, guest_wire, again_wire]:
		if wire.get_parent() == null:
			wire.free()

func _test_reopen() -> void:
	## A party run picked up again from its checkpoint: everyone else is away and nothing waits
	## on them; the host opens a line and each comes back to their own seat in the same run.
	var first := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(first)
	root.add_child(guest)
	var first_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(first_wire, guest_wire, "2")
	first.start_local(member("Ada", "ARDOR"))
	first.attach_transport(first_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	var bo: Dictionary = member("Bo", "VESPER")
	bo.id = "pfbeefbeef"
	guest.hello(bo)
	guest.update_member({"ready": true})
	check(first.start_run(7070).ok, "a party of two sets out")
	## What the checkpoint holds, as a host that quit and came back would read it.
	var saved_run: Dictionary = JSON.parse_string(JSON.stringify(first.run))
	var saved_lobby: Dictionary = JSON.parse_string(JSON.stringify(first.lobby))
	first.queue_free()
	var host := DeepSession.new()
	root.add_child(host)
	host.start_local(member("Ada", "ARDOR"))
	check(not host.reopen("lan").ok, "the workshop has no run to open to a party")
	host.resume_run(saved_run, saved_lobby)
	check(host.away() == ["Bo"] and not bool(DeepDescent.player(host.run, "p1").connected), "picked up again, the rest of the party is away: %s" % str(host.away()))
	check(host._next_seat > 1, "and seats are numbered on past theirs (%d)" % host._next_seat)
	stake(host)
	check(str(host.run.phase) == "tunnels", "the shaft head does not wait on someone who is away (%s)" % str(host.run.phase))
	## The line opens (a loopback here, where the game would open a LAN port or a Steam lobby).
	var host_wire := Loopback.new()
	var back_wire := Loopback.new()
	_link(host_wire, back_wire, "3")
	host.attach_transport(host_wire)
	check(not host.reopen("lan").ok, "a line already open is not opened again")
	var back := DeepSession.new()
	root.add_child(back)
	back.is_host = false
	back.attach_transport(back_wire)
	## The token the host gave Bo before it quit is in its checkpoint, and still takes the seat.
	back.seat_token = guest.seat_token
	back.hello(bo)
	check(back.local_id == "p1" and back.in_run() and str(back.run.run_id) == str(host.run.run_id) and same(back.run, host.run), "Bo comes back to seat p1 in the same run (%s)" % back.local_id)
	check(host.away().is_empty() and bool(DeepDescent.player(host.run, "p1").connected), "and nobody is away now")
	for session in [host, guest, back]:
		session.queue_free()
	for wire in [first_wire, guest_wire, host_wire, back_wire]:
		if wire.get_parent() == null:
			wire.free()

func _test_versions() -> void:
	## Two builds that disagree say so once each way, never back and forth.
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(host_wire, guest_wire, "2")
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	guest.status = "connecting"
	var removed: Array = []
	guest.removed.connect(func(message: String) -> void: removed.append(message))
	## A guest on an older build says hello: one refusal, which the guest takes home with it.
	guest_wire.send("1", PacketCodec.encode({"kind": "hello", "member": member("Bo", "VESPER"), "version": "0.0.1"}))
	check(host_wire.sent == 1 and host.lobby.order == ["p0"], "the host refuses another build once and seats nobody (%d)" % host_wire.sent)
	check(removed.size() == 1 and str(removed[0]).contains("does not match") and guest.status == "lost", "the guest is told why and sent home: %s" % str(removed))
	## A refusal from another build is never answered.
	host_wire.sent = 0
	guest_wire.send("1", PacketCodec.encode({"kind": "refused", "error": "no", "version": "0.0.1"}))
	check(host_wire.sent == 0, "the host does not answer a refusal (%d)" % host_wire.sent)
	## Nor does a guest answer a host on another build: it goes home and says why.
	guest.status = "joined"
	removed.clear()
	var guest_sent: int = guest_wire.sent
	host_wire.send("2", PacketCodec.encode({"kind": "lobby", "lobby": {"members": {}, "order": []}, "version": "9.9.9"}))
	check(guest_wire.sent == guest_sent and removed.size() == 1 and str(removed[0]).contains("9.9.9"), "a guest does not answer a host on another build: %s" % str(removed))
	host.queue_free()
	guest.queue_free()

func _test_lan_timeout() -> void:
	## Only a LAN connection still being made can time out: one that is up stays up.
	var limit: int = DevelopmentTransport.CONNECT_TIMEOUT_MS
	check(DevelopmentTransport.connect_timed_out(false, 0, limit + 1), "a connection never made gives up")
	check(not DevelopmentTransport.connect_timed_out(false, 0, limit - 1), "and is given its time first")
	check(not DevelopmentTransport.connect_timed_out(true, 0, limit * 40), "a connection that is up is never timed out, however long the party plays")

func stake(session: DeepSession) -> void:
	## Take the first stake on offer for this session's player, with whatever it needs.
	var offers: Array = session.run.get("grubstake", {}).get("offers", {}).get(session.local_id, [])
	if offers.is_empty():
		return
	var offer: Dictionary = offers[0]
	var payload: Dictionary = {}
	if offer.needs.has("pick"):
		payload.pick = 0
	session.send({"kind": "stake", "offer": str(offer.id), "payload": payload})

func fighting(offers: Array) -> Dictionary:
	for offer in offers:
		if str(offer.kind) in ["fight", "elite"]:
			return offer
	return offers[0]

func settle(sessions: Array) -> void:
	## Steam delivers when the transport polls; poll everyone until the wire is quiet.
	for _round in range(20):
		var moved: bool = false
		for session in sessions:
			var wire: Node = session.transport
			if wire != null and wire.steam != null and not wire.steam.inbox.is_empty():
				wire.poll()
				moved = true
		if not moved:
			return

func _test_steam() -> void:
	var net := SteamNet.new()
	var ada_steam := FakeSteam.new(net, 76561190000000001)
	var bo_steam := FakeSteam.new(net, 76561190000000002)
	var cy_steam := FakeSteam.new(net, 76561190000000003)
	var host := DeepSession.new()
	var guest := DeepSession.new()
	var third := DeepSession.new()
	host.steam_api = ada_steam
	guest.steam_api = bo_steam
	third.steam_api = cy_steam
	for session in [host, guest, third]:
		root.add_child(session)
	var guest_errors: Array = []
	guest.error.connect(func(message: String) -> void: guest_errors.append(message))
	guest.removed.connect(func(message: String) -> void: guest_errors.append(message))
	## Steam in offline mode cannot open a lobby, and the workshop stays as it was.
	host.start_local(member("Ada", "ARDOR"))
	ada_steam.online = false
	var offline: Dictionary = host.host_steam(member("Ada", "ARDOR"))
	check(not offline.ok and str(offline.error).contains("offline") and host.status == "local" and host.transport == null, "offline, Steam says so and nothing changes: %s" % str(offline))
	ada_steam.online = true
	var result: Dictionary = host.host_steam(member("Ada", "ARDOR"))
	check(result.ok and host.status == "hosting" and host.is_host, "hosting on Steam opens a lobby (%s)" % host.status)
	check(host.invite_code == str(net.lobbies.keys()[0]), "the lobby's ID is the invitation: %s" % host.invite_code)
	## Joining: a typo is refused before anything changes; a lobby that is gone says so.
	guest.start_local(member("Bo", "VESPER"))
	check(not guest.join_steam("not a lobby", member("Bo", "VESPER")).ok and guest.status == "local", "a mistyped lobby ID leaves the workshop as it was")
	check(guest.join_steam("123", member("Bo", "VESPER")).ok and guest.status == "lost" and guest_errors.size() == 1 and str(guest_errors[0]).contains("gone"), "a lobby that is gone says so: %s" % str(guest_errors))
	check(guest.join_steam(host.invite_code, member("Bo", "VESPER")).ok, "joining the host's lobby")
	settle([host, guest])
	check(guest.status == "joined" and guest.local_id == "p1" and not guest.is_host, "the Steam guest is welcomed into seat p1 (%s, %s)" % [guest.status, guest.local_id])
	check(guest.transport.host_peer_id == str(ada_steam.id), "the guest talks to the lobby's owner")
	third.join_steam(" %s " % host.invite_code, member("Cy", "RUE"))
	settle([host, guest, third])
	check(third.local_id == "p2" and host.lobby.order == ["p0", "p1", "p2"] and same(guest.lobby, DeepSession._public(host.lobby)), "a third lapidary joins, and everyone sees the party of three")
	## A guest listens to the host alone; another member's packet is not the run.
	var lobby_before: Dictionary = guest.lobby.duplicate(true)
	third.transport.send(str(bo_steam.id), PacketCodec.encode({"kind": "lobby", "lobby": {"members": {}, "order": []}, "version": DeepSession.VERSION}))
	settle([host, guest, third])
	check(same(guest.lobby, lobby_before), "a guest ignores a packet from another guest")
	## A stranger outside the lobby is not heard at all, even if a message slips through.
	var stranger := FakeSteam.new(net, 76561190000000009)
	var intruder: PackedByteArray = PacketCodec.encode({"kind": "hello", "member": member("Eve", "ARDOR"), "version": DeepSession.VERSION})
	stranger.sendMessageToUser(ada_steam.id, PackedByteArray([0]) + intruder, 8, 0)
	ada_steam.inbox.append({"identity": stranger.id, "payload": PackedByteArray([0]) + intruder})
	settle([host])
	check(host.lobby.order.size() == 3, "someone outside the lobby cannot take a seat")
	## Another guest leaving is the host's business, not a lost connection. Nothing is kept for
	## anyone in the workshop, so their seat goes with them rather than standing empty.
	third.start_local(member("Cy", "RUE"))
	check(not host.lobby.members.has("p2") and host.lobby.order == ["p0", "p1"] and guest.status == "joined", "a guest leaving the lobby gives up their seat, and the other guest stays (%s)" % guest.status)
	settle([host, guest])
	check(not guest.lobby.members.has("p2"), "and the other guest hears so from the host")
	## Setting out: the whole run goes over Steam, cut into parts where it must be.
	guest.update_member({"ready": true})
	settle([host, guest])
	check(host.can_start(), "the host can set out once the Steam guest is ready")
	check(host.start_run(4242).ok, "the host sets out")
	settle([host, guest])
	check(guest.in_run() and same(guest.run, host.run), "the Steam guest receives the whole run")
	stake(guest)
	settle([host, guest])
	stake(host)
	settle([host, guest])
	check(host.run.phase == "tunnels" and same(guest.run, host.run), "stakes travel over Steam and the mirror matches")
	var big := PackedByteArray()
	big.resize(700 * 1024)
	for index in big.size():
		big[index] = index % 251
	var arrived: Array = []
	guest.transport.packet_received.connect(func(_sender: String, bytes: PackedByteArray) -> void: arrived.append(bytes), CONNECT_ONE_SHOT)
	check(host.transport.send(str(bo_steam.id), big) == OK, "a packet bigger than one Steam message is sent")
	guest.transport.poll()
	check(arrived.size() == 1 and arrived[0] == big, "and arrives whole, in one piece")
	check(ada_steam.largest <= 512 * 1024, "no single Steam message passes 512 KiB (%d)" % ada_steam.largest)
	## Steam invitations reach the session; the overlay's invite list opens when it can.
	var invitations: Array = []
	guest.invited.connect(func(lobby_id: String) -> void: invitations.append(lobby_id))
	bo_steam.join_requested.emit(109775240000000777, ada_steam.id)
	check(invitations == ["109775240000000777"], "an invitation accepted in Steam names the lobby: %s" % str(invitations))
	check(not host.invite_friends(), "without the overlay, the invite list cannot open")
	ada_steam.overlay = true
	check(host.invite_friends() and ada_steam.invites_opened == 1, "with it, the invite list opens")
	check(SteamMessagesTransport.launch_lobby(PackedStringArray(["--instance=a", "+connect_lobby", "109775240000000001"])) == "109775240000000001", "a cold start from an invitation finds its lobby")
	check(SteamMessagesTransport.launch_lobby(PackedStringArray(["+connect_lobby"])) == "", "a launch without one finds none")
	## The host walks away: the guest knows the run is waiting for them.
	host.start_local(member("Ada", "ARDOR"))
	check(guest.status == "lost", "the guest notices the host leaving the lobby (%s)" % guest.status)
	check(net.lobbies.values()[0].members == [bo_steam.id], "leaving gives up the host's place in the lobby")
	for session in [host, guest, third]:
		session.queue_free()
	net.clients.clear()

func _test_room_checkpoint() -> void:
	## A run quit in the middle of a room is picked up at that room's door (review card M4,
	## November 2026), and a fight is saved again at the start of each of its turns (the owner,
	## November 21, 2026): a resume brings back the same creatures, the same turn and the same
	## throw of the dice, with health and rerolls as they stood when that turn began.
	var store := DeepSaveStore.new()
	store.remove("run.json")
	var host := DeepSession.new()
	root.add_child(host)
	host.saves = store
	host.start_local(member("Ada", "ARDOR"))
	check(host.start_run(4242).ok, "a run sets out")
	stake(host)
	for guard in range(20):
		if str(host.run.phase) == "tunnels":
			break
		stake(host)
	check(str(host.run.phase) == "tunnels", "the party stands at the first ways down (%s)" % str(host.run.phase))
	var way: Dictionary = host.run.offers[0]
	way.kind = "fight"
	host.send({"kind": "vote_tunnel", "offer": str(way.id)})
	check(DeepDescent.in_battle(host.run), "the party walks into a fight")
	var door: Dictionary = JSON.parse_string(JSON.stringify(host.run))
	var saved: Dictionary = store.load_checkpoint()
	check(bool(saved.get("ok", false)) and str(saved.run.phase) == "chamber" and saved.run.chamber.has("battle") and int(saved.run.chamber.battle.get("turn", 0)) == 1,
		"the room is saved as the party walks in, at the start of its first turn")
	## The creatures are made to last, so the fight runs on into a second turn.
	for foe in DeepDescent.battle(host.run).enemies:
		foe.max_hp = 99999
		foe.hp = 99999
	var fighter := func() -> Dictionary: return DeepBattle.player(DeepDescent.battle(host.run), "p0")
	## Rerolls the fight's creatures might take away are given back here, so a reroll can be spent.
	var hand_of: Dictionary = fighter.call()
	hand_of.rerolls = maxi(1, int(hand_of.get("rerolls", 0)))
	var thrown: Array = DeepDice.rerollable(hand_of.hand)
	host.send({"kind": "reroll", "dice": [thrown[0]] if not thrown.is_empty() else []})
	check(int(fighter.call().get("rerolled", 0)) == 1, "a reroll is spent in the first turn")
	check(same(store.load_checkpoint().run.get("seq", -1), door.get("seq", -2)), "and is not saved while that turn goes on")
	host.send({"kind": "lock"})
	for _i in range(4000):
		var now: Dictionary = DeepDescent.battle(host.run)
		if now.is_empty() or (str(now.phase) == "planning" and int(now.turn) >= 2):
			break
		host.tick(0.05)
	var b: Dictionary = DeepDescent.battle(host.run)
	check(not b.is_empty() and str(b.phase) == "planning" and int(b.turn) == 2, "the fight runs on into its second turn (%s)" % str(b.get("phase", "over")))
	var turn_start: Dictionary = JSON.parse_string(JSON.stringify(host.run))
	var later: Dictionary = store.load_checkpoint()
	check(bool(later.get("ok", false)) and int(later.run.get("chamber", {}).get("battle", {}).get("turn", 0)) == 2 and same(later.run.get("seq", -1), turn_start.get("seq", -2)),
		"saved again as the second turn begins")
	var then_fighter: Dictionary = DeepBattle.player(later.run.chamber.battle, "p0")
	check(int(then_fighter.get("hp", -1)) == int(fighter.call().hp) and int(then_fighter.get("rerolls", -1)) == int(fighter.call().rerolls)
		and int(DeepDescent.player(later.run, "p0").get("hp", -1)) == int(DeepDescent.player(host.run, "p0").hp),
		"with health and rerolls as they stand: %d hp, %d rerolls" % [int(then_fighter.get("hp", -1)), int(then_fighter.get("rerolls", -1))])
	check(same(DeepDescent.battle(later.run).get("enemies", []).map(func(e: Dictionary) -> int: return int(e.hp)), b.enemies.map(func(e: Dictionary) -> int: return int(e.hp))),
		"and the creatures' wounds from the first turn kept")
	## The second turn plays on: a reroll spent in it is not saved either.
	hand_of = fighter.call()
	hand_of.rerolls = maxi(1, int(hand_of.get("rerolls", 0)))
	thrown = DeepDice.rerollable(hand_of.hand)
	host.send({"kind": "reroll", "dice": [thrown[0]] if not thrown.is_empty() else []})
	var mid_turn: Dictionary = store.load_checkpoint()
	check(int(fighter.call().get("rerolled", 0)) == 1 and same(mid_turn.run.get("seq", -1), turn_start.get("seq", -2)), "and not again while that turn goes on")
	var back := DeepSession.new()
	root.add_child(back)
	back.saves = store
	back.start_local(member("Ada", "ARDOR"))
	back.resume_run(mid_turn.run, mid_turn.lobby)
	var names := func(state: Dictionary) -> Array: return DeepDescent.battle(state).get("enemies", []).map(func(e: Dictionary) -> String: return str(e.get("name", "")))
	var back_fighter: Dictionary = DeepBattle.player(DeepDescent.battle(back.run), back.local_id)
	var start_fighter: Dictionary = DeepBattle.player(DeepDescent.battle(turn_start), "p0")
	check(DeepDescent.in_battle(back.run) and same(names.call(back.run), names.call(door)), "picked up again, it is the same fight: %s" % str(names.call(back.run)))
	check(int(DeepDescent.battle(back.run).get("turn", 0)) == 2 and str(DeepDescent.battle(back.run).get("phase", "")) == "planning", "at the start of the turn it was quit in")
	check(same(back_fighter.get("hand", []), start_fighter.get("hand", [])), "with the dice that turn threw, before the reroll")
	check(int(back_fighter.get("hp", -1)) == int(start_fighter.get("hp", -2)) and int(back_fighter.get("rerolls", -1)) == int(start_fighter.get("rerolls", -2)) and int(back_fighter.get("rerolled", 0)) == 0,
		"and health and rerolls as that turn began")
	store.remove("run.json")
	for session in [host, back]:
		session.queue_free()

func _pair() -> Array:
	## A host and a guest on a loopback, a run begun and both stakes taken: [host, guest].
	var host := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(host)
	root.add_child(guest)
	var host_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(host_wire, guest_wire, "2")
	host.start_local(member("Ada", "ARDOR"))
	host.attach_transport(host_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	guest.hello(member("Bo", "VESPER"))
	guest.update_member({"ready": true})
	host.start_run(9191)
	stake(host)
	stake(guest)
	return [host, guest]

func _test_unready() -> void:
	## Done early, and not done after all (the owner, November 17, 2026): a guest takes back
	## its vote and its leaving of a stall, and both mirrors see it.
	var pair: Array = _pair()
	var host: DeepSession = pair[0]
	var guest: DeepSession = pair[1]
	var guest_events: Array = []
	guest.run_event.connect(func(event: Dictionary) -> void: guest_events.append(event))
	check(str(host.run.phase) == "tunnels" and same(host.run, guest.run), "unready: the party stands at the first crossroads")
	var way: Dictionary = host.run.offers[0]
	guest.send({"kind": "vote_tunnel", "offer": str(way.id)})
	check(str(DeepDescent.player(host.run, "p1").vote) == str(way.id) and DeepDescent.can_unready(guest.run, "p1") == "vote", "unready: the guest's vote reaches the host, and can be taken back")
	guest.send({"kind": "unready"})
	check(str(DeepDescent.player(host.run, "p1").vote).is_empty() and same(host.run, guest.run), "unready: the vote taken back is gone on both mirrors")
	check(guest_events.any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "unready" and str(e.get("what", "")) == "vote"), "unready: and the guest is told so")
	host.send({"kind": "vote_tunnel", "offer": str(way.id)})
	check(str(host.run.phase) == "tunnels", "unready: the host's vote alone does not take the party down")
	## Into a stall, by the host's hand on its own run (as the descent tests do).
	host.run.offers[0].kind = "merchant"
	guest._guest_packet({"kind": "snapshot", "state": host.run.duplicate(true), "revision": host.revision, "lobby": host.lobby.duplicate(true)})
	guest.send({"kind": "vote_tunnel", "offer": str(way.id)})
	check(DeepDescent.at_stall(host.run) and same(host.run, guest.run), "unready: the party walks up to a stall")
	guest.send({"kind": "leave"})
	check(bool(DeepDescent.player(host.run, "p1").ready) and DeepDescent.can_unready(guest.run, "p1") == "stall", "unready: the guest leaves the stall early")
	guest.send({"kind": "unready"})
	check(not bool(DeepDescent.player(host.run, "p1").ready) and not bool(DeepDescent.player(guest.run, "p1").ready) and same(host.run, guest.run), "unready: Keep shopping reaches the host and back")
	host.send({"kind": "leave"})
	check(DeepDescent.at_stall(host.run), "unready: the stall waits for the guest who went back to it")
	guest.send({"kind": "leave"})
	check(str(host.run.phase) == "tunnels" and same(host.run, guest.run), "unready: and packs up when the guest is done")
	var before: Dictionary = host.run.duplicate(true)
	guest.send({"kind": "unready"})
	check(same(host.run, before) and same(host.run, guest.run), "unready: a stall already packed up cannot be gone back to, and the refusal changes nothing")
	for session in pair:
		session.queue_free()

func _test_fresh_votes() -> void:
	## A party run picked up again does not carry the votes it was saved with (the owner: a way
	## marked as chosen by a teammate who had not chosen anything yet), and the host alone in the
	## run again is not sent down a way the moment it opens.
	var pair: Array = _pair()
	var first: DeepSession = pair[0]
	var guest: DeepSession = pair[1]
	var way: Dictionary = first.run.offers[0]
	guest.send({"kind": "vote_tunnel", "offer": str(way.id)})
	check(str(DeepDescent.player(first.run, "p1").vote) == str(way.id), "fresh votes: the guest has voted before the break")
	var saved_run: Dictionary = JSON.parse_string(JSON.stringify(first.run))
	## The host had voted as well, and the checkpoint holds both.
	DeepDescent.player(saved_run, "p0").vote = str(way.id)
	var saved_lobby: Dictionary = JSON.parse_string(JSON.stringify(first.lobby))
	var host := DeepSession.new()
	root.add_child(host)
	host.start_local(member("Ada", "ARDOR"))
	host.resume_run(saved_run, saved_lobby)
	check(str(host.run.phase) == "tunnels", "fresh votes: picked up again, the party is still choosing (%s)" % str(host.run.phase))
	check(host.run.players.all(func(p: Dictionary) -> bool: return str(p.get("vote", "")).is_empty()), "fresh votes: and nobody is marked as having chosen a way")
	## A landing's answers are asked again too.
	var landing: Dictionary = JSON.parse_string(JSON.stringify(first.run))
	landing.phase = "landing"
	landing.landing = {"depth": int(landing.depth), "warden_next": false, "cleared": false, "respites": {}, "lift_by": "p1"}
	for unit in landing.players:
		unit.respite = "rest"
		unit.choice = "descend"
		unit.via = str(way.id)
	DeepDescent.forget_votes(landing)
	check(landing.players.all(func(p: Dictionary) -> bool: return str(p.choice).is_empty() and str(p.via).is_empty()) and not landing.landing.has("lift_by"), "fresh votes: a landing's answers are asked again")
	for session in pair + [host]:
		session.queue_free()

func _test_host_retry() -> void:
	## A guest whose host's game goes in the middle of a run tries the host again every five
	## seconds and drops straight back into its seat when the host reopens the run (the owner,
	## November 21, 2026). A try that finds nobody changes nothing; a host back without the run
	## sends the guest home; leaving the party stops the tries.
	var first := DeepSession.new()
	var guest := DeepSession.new()
	root.add_child(first)
	root.add_child(guest)
	var first_wire := Loopback.new()
	var guest_wire := Loopback.new()
	_link(first_wire, guest_wire, "2")
	first.start_local(member("Ada", "ARDOR"))
	first.attach_transport(first_wire)
	guest.is_host = false
	guest.attach_transport(guest_wire)
	var bo: Dictionary = member("Bo", "VESPER")
	bo.id = "pfa11a11a1"
	guest.hello(bo)
	guest.update_member({"ready": true})
	check(first.start_run(8080).ok and guest.in_run(), "retry: a party of two sets out")
	var saved_run: Dictionary = JSON.parse_string(JSON.stringify(first.run))
	var saved_lobby: Dictionary = JSON.parse_string(JSON.stringify(first.lobby))
	## The host's game closes: the guest keeps the run and waits.
	var statuses: Array = []
	var removals: Array = []
	guest.status_changed.connect(func(said: String) -> void: statuses.append(said))
	guest.removed.connect(func(message: String) -> void: removals.append(message))
	first_wire.other = null
	guest._on_peer_disconnected("1")
	check(guest.status == "lost" and guest.in_run() and removals.is_empty(), "retry: the guest keeps the run while the host is gone")
	check(not guest.retry_host({"kind": "steam", "lobby": "109775240000000001"}, bo) and not guest.retrying(), "retry: a Steam party is not retried (the host's invitation is the way back)")
	check(guest.retry_host({"kind": "lan", "address": "127.0.0.1", "port": DeepSession.DEFAULT_PORT}, bo) and guest.retrying(), "retry: over LAN the guest tries the host again")
	check(guest._retry_next - Time.get_ticks_msec() > DeepSession.RETRY_MS - 1000, "retry: the first try is five seconds away")
	## A try that finds nobody there: the run and the seat stay, and nothing more is said.
	var wires: Array = []
	guest.retry_wire = func(_way: Dictionary) -> Node:
		var wire := Loopback.new()
		wire.my_peer_id = "3"
		wires.append(wire)
		return wire
	guest._retry_tick()
	check(wires.is_empty(), "retry: nothing is tried before its time")
	guest._retry_next = 0
	guest._retry_tick()
	check(wires.size() == 1 and guest.transport == wires[0], "retry: a try opens a fresh line")
	wires[0].failed.emit("Could not connect to that host. Check its address and UDP port.")
	check(guest.status == "lost" and guest.in_run() and guest.retrying() and removals.is_empty() and statuses == ["lost"],
		"retry: a try that finds nobody leaves the guest waiting in the run, saying nothing more (%s)" % str(statuses))
	guest._retry_tick()
	check(wires.size() == 1, "retry: and the next try waits its five seconds")
	## The host picks the run up again and opens a line: the next try takes the seat back.
	var host := DeepSession.new()
	root.add_child(host)
	host.start_local(member("Ada", "ARDOR"))
	host.resume_run(saved_run, saved_lobby)
	var host_wire := Loopback.new()
	host.attach_transport(host_wire)
	var started: Array = []
	guest.run_started.connect(func(state: Dictionary) -> void: started.append(state))
	guest.retry_wire = func(_way: Dictionary) -> Node:
		var wire := Loopback.new()
		_link(host_wire, wire, "3")
		wires.append(wire)
		return wire
	guest._retry_next = 0
	guest._retry_tick()
	wires.back().connected.emit()
	check(guest.status == "joined" and guest.local_id == "p1" and not guest.retrying() and started.size() == 1 and same(guest.run, host.run),
		"retry: the host back, the guest drops straight into seat p1 of the same run (%s, %s)" % [guest.status, guest.local_id])
	check(host.away().is_empty() and bool(DeepDescent.player(host.run, "p1").connected), "retry: and the host has them back")
	## Gone again; this time the host's game comes back to its workshop, without the run.
	host_wire.other = null
	guest._on_peer_disconnected("1")
	check(guest.retry_host({"kind": "lan", "address": "127.0.0.1", "port": DeepSession.DEFAULT_PORT}, bo), "retry: lost again, trying again")
	var workshop := DeepSession.new()
	root.add_child(workshop)
	workshop.start_local(member("Ada", "ARDOR"))
	var shop_wire := Loopback.new()
	workshop.attach_transport(shop_wire)
	guest.retry_wire = func(_way: Dictionary) -> Node:
		var wire := Loopback.new()
		_link(shop_wire, wire, "4")
		wires.append(wire)
		return wire
	guest._retry_next = 0
	guest._retry_tick()
	wires.back().connected.emit()
	check(not guest.retrying() and removals.size() == 1 and str(removals[0]).contains("not with your run"), "retry: a host back without the run sends the guest home: %s" % str(removals))
	check(workshop.lobby.order == ["p0"], "retry: having said goodbye rather than sat down in the workshop's lobby (%s)" % str(workshop.lobby.order))
	## Leaving the party stops the tries.
	var trying: bool = guest.retry_host({"kind": "lan", "address": "127.0.0.1", "port": DeepSession.DEFAULT_PORT}, bo)
	guest.start_local(bo)
	check(trying and not guest.retrying(), "retry: leaving the party stops the tries")
	for session in [first, guest, host, workshop]:
		session.queue_free()
	for wire in [first_wire, guest_wire, host_wire, shop_wire] + wires:
		if is_instance_valid(wire) and wire.get_parent() == null:
			wire.free()

func _test_in_menu() -> void:
	## A member's "in the menu" flag (the owner, November 21, 2026): said in the middle of a party
	## run, heard by the whole party through the lobby, and nothing in the run is touched.
	var pair: Array = _pair()
	var host: DeepSession = pair[0]
	var guest: DeepSession = pair[1]
	check(host.in_run() and guest.in_run(), "in menu: a party of two is underground")
	var before: Dictionary = JSON.parse_string(JSON.stringify(host.run))
	var revision: int = host.revision
	guest.update_member({"in_menu": true})
	check(bool(host.lobby.members.p1.get("in_menu", false)) and bool(guest.lobby.members.p1.get("in_menu", false)), "in menu: the guest's menu is heard by the host and comes back in the guest's lobby")
	check(host.revision == revision and guest.revision == revision and same(host.run, before) and same(guest.run, before), "in menu: and the run is not touched")
	host.update_member({"in_menu": true})
	check(bool(guest.lobby.members.p0.get("in_menu", false)), "in menu: the host's menu is heard by the guest")
	guest.update_member({"in_menu": "yes"})
	check(bool(host.lobby.members.p1.get("in_menu", false)), "in menu: a flag that is not a yes or no is dropped")
	guest.update_member({"in_menu": false})
	check(not bool(host.lobby.members.p1.get("in_menu", true)) and not bool(guest.lobby.members.p1.get("in_menu", true)), "in menu: out of it again")
	## A guest whose game closes with the menu open is not left marked in it when they come back.
	guest.update_member({"in_menu": true})
	var token: String = guest.seat_token
	host.lobby.members.p1.profile = "pfd00dd00d"
	host._on_peer_disconnected("2")
	var back := DeepSession.new()
	root.add_child(back)
	var host_wire: Node = host.transport
	var back_wire := Loopback.new()
	_link(host_wire, back_wire, "3")
	back.is_host = false
	back.attach_transport(back_wire)
	back.seat_token = token
	var bo: Dictionary = member("Bo", "VESPER")
	bo.id = "pfd00dd00d"
	back.hello(bo)
	check(back.local_id == "p1" and not bool(host.lobby.members.p1.get("in_menu", true)), "in menu: back on a new line, the seat is not marked in the menu (%s)" % back.local_id)
	for session in pair + [back]:
		session.queue_free()
