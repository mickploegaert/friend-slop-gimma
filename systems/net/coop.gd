extends Node
## Coop autoload: BOUNTY online co-op (GDD: 1-4 players), first step.
## Start from the command line:
##   Godot.exe --path . -- --host            (host on port 24873)
##   Godot.exe --path . -- --join=127.0.0.1  (join a host)
## or in game: F8 opens the co-op window (host / join / leave).
##
## What is shared today: every player sees the others walk, ride and look around
## (positions ~20x a second); the host runs the townsfolk and clients see them
## where the host has them (position, facing, health, ~10x a second); shots fired
## by a client are applied by the host, so damage and the friendly-fire rule
## (Combat.pvp_enabled) live in one place.
## NPCs the host spawns later (bounty gangs, train robbers) appear on clients
## too, and vanish there when the host removes them. A bounty the host claims
## pays every rider the same reward (the posse splits nothing: each gets it).
## A partner on horseback rides the same-named horse on every machine.
## The bounty board is the host's: a client taking, collecting or dropping a
## poster asks the host, and every board shows the host's posters.
## A downed partner can be picked up (E on their body) before they respawn.
##
## Every peer gets a Player body named "Player_<peer id>". Only the owner's
## PlayerInput.is_local is true, so the other bodies ignore this machine's keys.

signal joined(peer_id: int)
signal left(peer_id: int)
signal failed(reason: String)
signal roster_changed  ## who's in the posse (names) changed
signal ride_out_called  ## the host rode out of the lobby (GDD §17): start the game

const PORT := 24873
const MAX_PLAYERS := 4
const SEND_RATE := 20.0
const NPC_RATE := 10.0
const PLAYER_SCENE := "res://player/player.tscn"

const NPC_POSES := ["", "cower", "phone", "slung", "ride"]  ## slung: a captive over a saddle; ride: on horseback
const NPC_FLOATS := 9  ## per NPC in _npc_states: pos xyz, yaw, vel xz, health, pose, gun out
var _send_timer := 0.0
var _targets := {}  ## peer id -> {"pos", "yaw", "pitch", "horse" (name or ""), "horse_yaw", "horse_speed"}
var _npc_timer := 0.0
var _npc_targets := {}  ## npc_id -> [position, yaw, velocity] (clients)
var _announced := {}  ## host: npc ids the clients have been told to spawn
var _spawned := {}  ## client: npc id -> NPC we built because the host has it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep talking to the others while a menu is open
	Bounties.claimed.connect(_on_bounty_claimed)
	Bounties.changed.connect(_on_bounties_changed)
	Bounties.clues_laid.connect(_on_clues_laid)
	Bounties.lead_found.connect(_on_lead_found)
	load_lobby_settings()
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			host.call_deferred()
		elif arg.begins_with("--join="):
			join.call_deferred(arg.trim_prefix("--join="))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F8:
		open_menu()


## F8: host / join / leave window.
func open_menu() -> Control:
	if GameManager.current_menu != null:
		return null
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var menu: Control = (load("res://ui/coop_menu.gd") as GDScript).new()
	layer.add_child(menu)
	GameManager.open_menu(menu)
	return menu


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		failed.emit("Could not host on port %d (%s)" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	_adopt_local_player(1)
	roster = {1: rider_name}
	roster_changed.emit()
	Notify.push(tr("Co-op"), tr("Hosting on port %d. Friends can join now.") % port)
	return OK


func join(address: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		failed.emit("Could not reach %s:%d (%s)" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	last_address = address
	return OK


func leave() -> void:
	var old := multiplayer.multiplayer_peer
	if old and not (old is OfflineMultiplayerPeer):
		old.close()  # tell the others now, not after a timeout (so a rejoin is clean)
	roster.clear()
	lobby_waiting = false
	roster_changed.emit()
	for id in _targets.keys():
		var p := _body(id)
		if p:
			p.queue_free()
	_targets.clear()
	for npc_id in _npc_targets:  # our own machine runs the townsfolk again
		var npc := NpcDirector.find_npc(npc_id, true)
		if npc:
			npc.puppet = false
	_npc_targets.clear()
	for deer in Deer.herd(get_tree()):  # and the deer on Pine Ridge
		deer.puppet = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) \
		and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## True on a connected client (not the host, not single-player).
func is_client() -> bool:
	return is_online() and not multiplayer.is_server()


func peer_count() -> int:
	return multiplayer.get_peers().size() if is_online() else 0


func _connect_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(func() -> void: failed.emit("Connection failed"))
		multiplayer.server_disconnected.connect(func() -> void:
			Notify.push(tr("Co-op"), tr("The host left the game."))
			leave())


## The player already in the scene becomes ours, renamed to our peer id.
func _adopt_local_player(id: int) -> void:
	var me := Players.local()
	if me:
		me.name = "Player_%d" % id
		me.set_multiplayer_authority(id)
		Players.set_local(me)


func _on_connected() -> void:
	_adopt_local_player(multiplayer.get_unique_id())
	_hello.rpc_id(1, rider_name)
	Notify.push(tr("Co-op"), tr("Joined the game."))


func _on_peer_connected(id: int) -> void:
	_announced.clear()  # the newcomer needs to hear about every spawned NPC
	_spawn_remote(id)
	if multiplayer.is_server():
		_on_bounties_changed()
		_pvp.rpc_id(id, Combat.pvp_enabled)
	joined.emit(id)
	Notify.push(tr("Co-op"), tr("A partner rode into town."))


func _on_peer_disconnected(id: int) -> void:
	var p := _body(id)
	if p:
		p.queue_free()
	_targets.erase(id)
	var gone: String = roster.get(id, "")
	roster.erase(id)
	if multiplayer.is_server():
		_roster.rpc(roster)
	roster_changed.emit()
	left.emit(id)
	Notify.push(tr("Co-op"), tr("%s left the posse.") % gone if gone != "" else tr("A partner left."))
	if multiplayer.is_server() and id in _pvp_pair:  # a duel with them is off
		for peer: int in _pvp_pair:
			if peer == 1:
				_pvp_result(false, tr("Your partner's gone. No duel."), false)
			elif peer != id:
				_pvp_result.rpc_id(peer, false, tr("Your partner's gone. No duel."), false)
		_pvp_pair = []


## The node the players live in (the main scene).
func _world() -> Node:
	var me := Players.local()
	if me and me.get_parent():
		return me.get_parent()
	return get_tree().current_scene


## A body for someone else's player: no input from this machine, no camera,
## no physics of its own (it follows what its owner sends).
func _spawn_remote(id: int) -> Node3D:
	var existing := _body(id)
	if existing:
		return existing
	var world := _world()
	if world == null:
		return null
	var me := Players.local()
	var p := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node3D
	p.name = "Player_%d" % id
	p.get_node("PlayerInput").is_local = false
	p.set("third_person", true)
	p.set_multiplayer_authority(id)
	var watching := get_viewport().get_camera_3d()  # (the title's camera, in the lobby)
	world.add_child(p)
	(p.get_node("Head/Camera3D") as Camera3D).current = false
	if is_instance_valid(watching) and watching != p.get_node("Head/Camera3D"):
		watching.make_current()
	elif me:
		(me.get_node("Head/Camera3D") as Camera3D).make_current()
	if me:
		p.global_position = me.global_position + Vector3(2.0, 0, 2.0)
	p.set_physics_process(false)
	var it := CallbackInteractable.new()  # pick up a downed partner
	it.name = "Revive"
	it.prompt = tr("Help your partner up")
	it.enabled = false
	it.action = func(_i: Interactor) -> void: revive(id)
	p.add_child(it)
	var out := CallbackInteractable.new()  # GDD §7: or call them out
	out.name = "CallOut"
	out.prompt = tr("Call your partner out (quick-draw duel)")
	out.action = func(_i: Interactor) -> void: call_out(id)
	p.add_child(out)
	var plate := Label3D.new()  # their rider name over their head
	plate.name = "Nameplate"
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.no_depth_test = true
	plate.fixed_size = true
	plate.pixel_size = 0.0012
	plate.font_size = 26
	plate.outline_size = 6
	plate.modulate = Color(0.95, 0.85, 0.6)
	plate.position = Vector3(0, 2.15, 0)
	plate.text = name_of(id)
	p.add_child(plate)
	return p


## A partner's rider name (from the lobby), or "Partner".
func name_of(peer: int) -> String:
	return roster.get(peer, tr("Partner"))


func _name_plates() -> void:
	for id in roster:
		var body := _body(id)
		if body and body.get_node_or_null("Nameplate"):
			(body.get_node("Nameplate") as Label3D).text = roster[id]


func _body(id: int) -> Node3D:
	var world := _world()
	return world.get_node_or_null("Player_%d" % id) as Node3D if world else null


func _process(delta: float) -> void:
	if not is_online():
		return
	if _vote_left > 0.0 and multiplayer.is_server():
		_vote_left -= delta
		if _vote_left <= 0.0:
			_settle_vote()
	_send_timer -= delta
	var me := Players.local()
	if me and _send_timer <= 0.0:
		_send_timer = 1.0 / SEND_RATE
		var horse: Node3D = me.get("mount")
		_state.rpc(me.global_position, me.rotation.y, float(me.get("pitch")),
			horse.horse_name if horse else "", horse.rotation.y if horse else 0.0, horse.speed() if horse else 0.0,
			bool(me.get("dead")), float(me.get("drunk")))
	var k := 1.0 - exp(-15.0 * delta)
	for id in _targets:
		var p := _body(id)
		if p == null:
			p = _spawn_remote(id)
			if p == null:
				continue
		var t: Dictionary = _targets[id]
		p.global_position = p.global_position.lerp(t.pos, k)
		p.rotation.y = lerp_angle(p.rotation.y, t.yaw, k)
		p.set("pitch", t.pitch)
		_ride(p, t, k)
		p.set("_death_roll", 1.2 if t.down else 0.0)  # lying down on our screen too
		p.set("drunk", t.get("drunk", 0.0))  # and staggering, after the whiskey
		var it := p.get_node_or_null("Revive") as Interactable
		if it:
			it.enabled = t.down
		var out := p.get_node_or_null("CallOut") as Interactable
		if out:
			out.enabled = not t.down
	if multiplayer.is_server():
		_npc_timer -= delta
		if _npc_timer <= 0.0 and peer_count() > 0:
			_npc_timer = 1.0 / NPC_RATE
			_send_npcs()
	else:
		for npc_id in _npc_targets:
			var npc := NpcDirector.find_npc(npc_id, true)
			if npc == null:
				continue
			var t: Array = _npc_targets[npc_id]
			npc.global_position = npc.global_position.lerp(t[0], k)
			npc.rotation.y = lerp_angle(npc.rotation.y, t[1], k)
			npc.velocity = t[2]  # drives the walk animation


## Host: where every named NPC is, how it faces and how healthy it is.
func _send_npcs() -> void:
	var ids := PackedStringArray()
	var data := PackedFloat32Array()
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc.npc_id == "" or not npc.is_inside_tree():
			continue
		if multiplayer.is_server() and not _announced.has(npc.npc_id):
			_announced[npc.npc_id] = true
			var kind: String = npc.profile.get_meta("kind", npc.profile.resource_path.get_file().get_basename()) if npc.profile else ""
			_spawn_npc.rpc(npc.npc_id, npc.npc_name, kind, npc.health.max_health, npc.global_position)
		ids.append(npc.npc_id)
		var p: Vector3 = npc.global_position
		data.append_array([p.x, p.y, p.z, npc.rotation.y, npc.velocity.x, npc.velocity.z, npc.health.health,
			float(NPC_POSES.find("slung" if npc.get("_slung_on") else npc.pose)), 1.0 if npc.weapon_shown() else 0.0])
	_npc_states.rpc(ids, data)
	var herd := Deer.states(get_tree())
	if not herd.is_empty():
		_herd.rpc(herd)


## Client: the host's deer (Pine Ridge), where they are and which are down.
@rpc("authority", "unreliable_ordered")
func _herd(data: PackedFloat32Array) -> void:
	Deer.apply_states(get_tree(), data)


## Someone skinned a deer: it's skinned on every machine (one hide per deer).
func wildlife_skinned(deer: Deer) -> void:
	if is_online():
		_skinned.rpc(String(deer.name))


@rpc("any_peer", "reliable")
func _skinned(deer_name: String) -> void:
	for d in Deer.herd(get_tree()):
		if String(d.name) == deer_name and not d.skinned:
			d.mark_skinned()


## Client: build an NPC the host has and we don't (a bounty gang, robbers).
@rpc("authority", "reliable")
func _spawn_npc(npc_id: String, display: String, kind: String, max_health: int, pos: Vector3) -> void:
	if NpcDirector.find_npc(npc_id, true) or kind == "":
		return
	var world := _world()
	if world == null:
		return
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	npc.profile = WesternBarks.profile(kind)
	npc.npc_name = display
	npc.npc_id = npc_id
	npc.name = npc_id
	npc.stay_home = true
	npc.respawn_time = 1.0e9
	npc.puppet = true
	world.add_child(npc)
	npc.global_position = pos
	npc.health.max_health = max_health
	npc.health.revive()
	_spawned[npc_id] = npc
	if npc_id.begins_with("hostage_"):  # a tied miner: partners can cut him loose too (the host decides)
		var cut := CallbackInteractable.new()
		cut.name = "CutLoose"
		cut.prompt = tr("Cut the miner loose")
		cut.action = func(_i: Interactor) -> void: bounty_action("free_hostage", npc_id)
		npc.add_child(cut)


## Optional PvP (GDD: co-op first, PvP optional): the host decides for everyone.
func set_pvp(on: bool) -> void:
	if is_client() or (on and Demo.on()):
		return
	Combat.pvp_enabled = on
	if is_online():
		_pvp.rpc(on)
	Notify.push(tr("PvP"), tr("Players can now hurt each other. Watch your back.") if on else tr("Off: bullets pass your partners by."), Notify.INFO)


@rpc("authority", "reliable")
func _pvp(on: bool) -> void:
	if Combat.pvp_enabled != on:
		Combat.pvp_enabled = on
		Notify.push(tr("PvP"), tr("The host turned PvP on. Watch your back.") if on else tr("The host turned PvP off."), Notify.INFO)


## Dynamite: the thrower's machine deals the damage (through the host); the
## others see and hear the blast, and lose the same barricades.
func share_blast(center: Vector3, radius: float) -> void:
	if is_online():
		_blast.rpc(center, radius)


@rpc("any_peer", "reliable")
func _blast(center: Vector3, radius: float) -> void:
	var world := _world()
	if world:
		Dynamite.boom(world, center, clampf(radius, 0.0, 12.0))


# ------------------------------------------------------------------ lobby (GDD §17)
## The title screen's "Ride with friends": everybody picks a rider name, one
## hosts, the rest type the host's address and join; the host sees the posse
## gather and rides out, which starts the game on every machine. The last
## address is remembered, so riding with the same host again (after a drop, or
## the next evening) is one click. Kept in `lobby_file`, apart from the save.
var lobby_file := "user://coop.cfg"
var rider_name := "Rider"
var last_address := ""
var roster := {}  ## peer id -> rider name, us included (the host keeps it and sends it round)
var lobby_waiting := false  ## host: still in the lobby (a newcomer waits with us)


func load_lobby_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(lobby_file) == OK:
		rider_name = clean_name(str(cfg.get_value("rider", "name", rider_name)))
		last_address = str(cfg.get_value("rider", "last_address", ""))


func save_lobby_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("rider", "name", rider_name)
	cfg.set_value("rider", "last_address", last_address)
	cfg.save(lobby_file)


## A name fit for the roster: printable, 1-18 letters, "Rider" if blank.
static func clean_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch.unicode_at(0) >= 32:  # (no control characters, no line breaks)
			out += ch
	out = out.strip_edges().left(18)
	return out if out != "" else "Rider"


func set_rider_name(new_name: String) -> void:
	rider_name = clean_name(new_name)
	if is_online():
		if multiplayer.is_server():
			roster[1] = rider_name
			_roster.rpc(roster)
			roster_changed.emit()
		else:
			_hello.rpc_id(1, rider_name)


## Client -> host: "I'm <name>." The host adds them and tells everyone; a
## rider who joins a game that's already under way rides straight in.
@rpc("any_peer", "reliable")
func _hello(their_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	roster[id] = clean_name(their_name)
	_roster.rpc(roster)
	roster_changed.emit()
	_name_plates()
	if not lobby_waiting:
		_ride_out.rpc_id(id)


@rpc("authority", "reliable")
func _roster(r: Dictionary) -> void:
	roster = r
	roster_changed.emit()
	_name_plates()


## Host: out of the lobby and into Red Creek, the whole posse with us.
func ride_out() -> void:
	lobby_waiting = false
	if is_online() and multiplayer.is_server():
		_ride_out.rpc()


@rpc("authority", "reliable")
func _ride_out() -> void:
	ride_out_called.emit()


# ------------------------------------------------------------------ partner duels
## GDD §7 "players or NPCs can challenge each other": walk up to a partner and
## call them out (E). If they face you, both screens say "Steady..." for the
## same wait, then "DRAW!"; each machine times its own shot and the host
## compares (a foul loses, not firing loses). The loser takes a bullet (35, not
## to the death), the winner gets the fame.
var pvp: Duel
var pvp_asked := 0  ## the partner who's calling us out (waiting on our answer)
var _pvp_pair: Array = []  ## host: [challenger, challenged]
var _pvp_shots := {}  ## host: peer -> seconds after the call (-1 foul, 99 none)


func _pvp_duel() -> Duel:
	if pvp == null:
		pvp = Duel.new()
		pvp.name = "PartnerDuel"
		add_child(pvp)
		pvp.shot_fired.connect(_pvp_local_shot)
	return pvp


## Call partner `peer` out.
func call_out(peer: int) -> void:
	if is_online() and peer != multiplayer.get_unique_id():
		_pvp_ask.rpc_id(peer)
		Notify.push(tr("Duel"), tr("You call your partner out. Waiting for an answer..."), Notify.INFO)


@rpc("any_peer", "reliable")
func _pvp_ask() -> void:
	var from := multiplayer.get_remote_sender_id()
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty() or _pvp_duel().phase in [Duel.Phase.STEADY, Duel.Phase.DRAW]:
		_pvp_reply.rpc_id(from, false)
		return
	pvp_asked = from
	dialogs[0].ask(tr("Called out"), tr("Your partner calls you out: a quick-draw, right here. First to fire after the call wins; the loser takes a bullet."),
		[tr("Face them"), tr("Not now")], func(choice: int) -> void: answer_pvp(from, choice == 0))


func answer_pvp(from: int, yes: bool) -> void:
	pvp_asked = 0
	_pvp_reply.rpc_id(from, yes)


@rpc("any_peer", "reliable")
func _pvp_reply(yes: bool) -> void:
	var other := multiplayer.get_remote_sender_id()
	if not yes:
		Notify.push(tr("Duel"), tr("Your partner won't face you. Not today."), Notify.INFO)
		return
	if is_client():
		_pvp_begin.rpc_id(1, multiplayer.get_unique_id(), other)
	else:
		_pvp_begin(1, other)


@rpc("any_peer", "reliable")
func _pvp_begin(a: int, b: int) -> void:
	if not multiplayer.is_server() or not _pvp_pair.is_empty():
		return
	_pvp_pair = [a, b]
	_pvp_shots = {}
	var wait := randf_range(1.5, 3.5)
	for peer: int in _pvp_pair:
		if peer == 1:
			_pvp_go(wait)
		else:
			_pvp_go.rpc_id(peer, wait)


@rpc("authority", "reliable")
func _pvp_go(wait: float) -> void:
	_pvp_duel().start_remote(wait)


func _pvp_local_shot(reaction: float) -> void:
	if is_client():
		_pvp_shot.rpc_id(1, reaction)
	else:
		_pvp_record(1, reaction)


@rpc("any_peer", "reliable")
func _pvp_shot(reaction: float) -> void:
	if multiplayer.is_server():
		_pvp_record(multiplayer.get_remote_sender_id(), reaction)


func _pvp_record(peer: int, reaction: float) -> void:
	if not peer in _pvp_pair:
		return
	_pvp_shots[peer] = reaction
	if _pvp_shots.size() < 2:
		return
	var pair := _pvp_pair
	_pvp_pair = []
	var winner := pvp_winner(float(_pvp_shots[pair[0]]), float(_pvp_shots[pair[1]]))
	for i in 2:
		var won := winner == i
		var text := tr("You were faster.") if won else (tr("Nobody drew. Call it a draw.") if winner < 0 else tr("Your partner was faster."))
		if pair[i] == 1:
			_pvp_result(won, text, winner >= 0)
		else:
			_pvp_result.rpc_id(pair[i], won, text, winner >= 0)


## 0: the first one wins, 1: the second, -1: nobody drew in time.
static func pvp_winner(a: float, b: float) -> int:
	var a_ok := a >= 0.0 and a < 90.0
	var b_ok := b >= 0.0 and b < 90.0
	if a_ok and (not b_ok or a <= b):
		return 0
	if b_ok:
		return 1
	return -1


@rpc("authority", "reliable")
func _pvp_result(won: bool, text: String, hurt: bool) -> void:
	_pvp_duel().remote_result(won, text, hurt)


# ------------------------------------------------------------------ bribe vote
## GDD §11: "a target tries to bribe and the group must decide who keeps the
## money". With partners online the offer goes to the whole posse: hogtie him,
## split it evenly, or the rider who caught him keeps it. Most votes win; a tie,
## or nobody voting in time, means the rope.
const VOTE_TIME := 20.0
var vote_open := false  ## this machine is being asked (or waits for the count)
var _votes := {}  ## host: peer id -> choice (0 rope, 1 split, 2 the catcher keeps it)
var _vote_catcher := 0
var _vote_left := 0.0
var _vote_asking := false  ## our dialog is showing the vote


## Someone pressed E on a surrendered target who's offering money.
func bribe_vote() -> void:
	if is_client():
		_request_bribe_vote.rpc_id(1)
	else:
		_open_vote(1)


@rpc("any_peer", "reliable")
func _request_bribe_vote() -> void:
	if multiplayer.is_server():
		_open_vote(multiplayer.get_remote_sender_id())


func _open_vote(catcher: int) -> void:
	var b: BountyData = Bounties.active
	if _vote_left > 0.0 or b == null or b.bribe <= 0 or Bounties.status != "hunting":
		return
	_votes = {}
	_vote_catcher = catcher
	_vote_left = VOTE_TIME
	_ask_vote.rpc(b.target_name, b.bribe, catcher, multiplayer.get_peers().size() + 1)


@rpc("authority", "call_local", "reliable")
func _ask_vote(target_name: String, amount: int, catcher: int, riders: int) -> void:
	vote_open = true
	var each := amount / maxi(1, riders)
	var keeper := tr("I keep it all") if catcher == multiplayer.get_unique_id() else tr("Whoever caught him keeps it")
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty():
		return
	_vote_asking = true
	dialogs[0].ask(target_name, tr("\"$%d in gold. Nobody needs to know. Just let me ride.\"\nThe posse votes: the rope, split it ($%d each), or whoever caught him keeps the lot. A tie means the rope.") % [amount, each],
		[tr("Hogtie him"), tr("Split it: $%d each") % each, keeper], func(choice: int) -> void:
			_vote_asking = false
			if choice >= 0:
				vote(choice))


## Cast this machine's vote (0 rope, 1 split, 2 the catcher keeps it).
func vote(choice: int) -> void:
	if is_client():
		_cast_vote.rpc_id(1, choice)
	else:
		_record_vote(1, choice)


@rpc("any_peer", "reliable")
func _cast_vote(choice: int) -> void:
	if multiplayer.is_server():
		_record_vote(multiplayer.get_remote_sender_id(), choice)


func _record_vote(peer: int, choice: int) -> void:
	if _vote_left <= 0.0 or choice < 0 or choice > 2:
		return
	_votes[peer] = choice
	if _votes.size() >= multiplayer.get_peers().size() + 1:
		_settle_vote()


## Most votes win; a tie (or no votes at all) is the rope.
static func tally(votes: Dictionary) -> int:
	var counts := [0, 0, 0]
	for v: int in votes.values():
		counts[v] += 1
	var best: int = counts.max()
	if best == 0 or counts.count(best) > 1:
		return 0
	return counts.find(best)


## Who gets what: an even split (odd dollars to the catcher), or the lot to the catcher.
static func bribe_payout(result: int, amount: int, riders: Array, catcher: int) -> Dictionary:
	var pay := {}
	if result == 1:
		var each := amount / maxi(1, riders.size())
		for r: int in riders:
			pay[r] = each
		pay[catcher] = int(pay.get(catcher, 0)) + amount - each * riders.size()
	elif result == 2:
		pay[catcher] = amount
	return pay


## Host: count the votes and do what the posse decided.
func _settle_vote() -> void:
	_vote_left = 0.0
	var b: BountyData = Bounties.active
	var riders: Array = [1]
	riders.append_array(Array(multiplayer.get_peers()))
	var result := tally(_votes) if b != null and Bounties.status == "hunting" else -1  # (-1: he's gone meanwhile)
	var pay := bribe_payout(result, b.bribe, riders, _vote_catcher) if result >= 0 else {}
	var target_name := b.target_name if b else ""
	if result == 0:
		Bounties.hogtie()
	elif result > 0:
		Bounties.take_bribe(int(pay.get(1, 0)))
	for peer: int in riders:
		if peer == 1:
			_vote_result(target_name, result, int(pay.get(1, 0)), true)
		else:
			_vote_result.rpc_id(peer, target_name, result, int(pay.get(peer, 0)), false)


@rpc("authority", "reliable")
func _vote_result(target_name: String, result: int, share: int, host: bool) -> void:
	vote_open = false
	if _vote_asking:  # didn't vote in time: the question goes
		_vote_asking = false
		var dialogs := get_tree().get_nodes_in_group("choice_dialog")
		if not dialogs.is_empty():
			dialogs[0].choose(-1)
	if result < 0:
		return
	if result == 0:
		Notify.push(tr("The posse votes for the rope"), tr("%s gets hogtied, gold or no gold.") % target_name, Notify.GOOD)
	elif not host:  # (the host's take_bribe said its own piece)
		Bounties.bribe_share(target_name, share)


## Fool's gold set down here goes down on every machine (the host's copy lures).
func share_bait(pos: Vector3) -> void:
	if is_online():
		_bait.rpc(pos)


@rpc("any_peer", "reliable")
func _bait(pos: Vector3) -> void:
	var world := _world()
	if world:
		Bait.place(world, pos)


## Host: a sack's done with (counted, grabbed, or the thief's gone): partners' copies go.
func bait_gone(pos: Vector3) -> void:
	if is_online() and multiplayer.is_server():
		_bait_gone.rpc(pos)


@rpc("authority", "reliable")
func _bait_gone(pos: Vector3) -> void:
	for b: Node3D in get_tree().get_nodes_in_group("bait"):
		if b.global_position.distance_to(pos) < 0.5:
			b.queue_free()


## A saloon lamp came down on the host (every bullet lands there): it comes
## down on every partner's screen too.
func share_lamp(lamp: Node) -> void:
	var world := _world()
	if is_online() and multiplayer.is_server() and world and world.is_ancestor_of(lamp):
		_lamp.rpc(world.get_path_to(lamp))


@rpc("authority", "reliable")
func _lamp(path: NodePath) -> void:
	var world := _world()
	var lamp := world.get_node_or_null(path) if world else null
	if lamp and lamp.has_method("smash"):
		lamp.smash(null)


## Kitty's rumours (the saloon informant): what one rider buys, the posse hears.
func share_tip(text: String) -> void:
	if is_online():
		_tip.rpc(text)


@rpc("any_peer", "reliable")
func _tip(text: String) -> void:
	Notify.push(tr("Your partner heard a rumour"), text, Notify.GOLD)


## Board buttons call this: on a client the host does it, everywhere else we do.
func bounty_action(action: String, id := "") -> void:
	if is_client():
		_bounty_request.rpc_id(1, action, id)
		return
	match action:
		"accept": Bounties.accept(id)
		"claim": Bounties.claim()
		"abandon": Bounties.abandon()
		"bribe": Bounties.take_bribe()
		"free_hostage": Bounties.free_hostage(NpcDirector.find_npc(id))
		"proof": Bounties.take_proof()


@rpc("any_peer", "reliable")
func _bounty_request(action: String, id: String) -> void:
	if multiplayer.is_server() and action in ["accept", "claim", "abandon", "bribe", "free_hostage", "proof"]:
		bounty_action(action, id)


## Host: tell everyone which poster is out and what's done.
func _on_bounties_changed() -> void:
	if is_online() and multiplayer.is_server():
		_bounty_state.rpc(Bounties.active.id if Bounties.active else "", Bounties.status, Bounties.completed,
			Bounties.modifier, Bounties.reward_bonus)


@rpc("authority", "reliable")
func _bounty_state(active_id: String, status: String, completed: Dictionary, modifier: String, bonus: int) -> void:
	if active_id == "" and Bounties.active != null:
		Bounties._clear_clues()  # the hunt is over: the clues and the lead go too
	var was: BountyData = Bounties.active
	Bounties.active = Bounties.find(active_id) if active_id != "" else null
	if Bounties.active and Bounties.active != was:
		Sfx.play("cue_" + Bounties.active.temper)  # the posse hears the same music
	elif was and Bounties.active == null and completed.get(was.id, "") in ["alive", "dead"] and not Bounties.completed.has(was.id):
		Sfx.play("bounty_sting")
	Bounties.status = status
	Bounties.completed = completed
	var same_hunt: bool = Bounties.active != null and Bounties.active == was
	if modifier != Bounties.modifier or (not same_hunt and modifier != ""):  # this hunt's modifier (GDD §22): the posse reads the same poster
		Bounties.modifier = modifier
		if Bounties.modifier_note() != "":
			Notify.push(tr("On the poster: %s") % Bounties.active.target_name, Bounties.modifier_note(), Notify.INFO)
	elif same_hunt and bonus > Bounties.reward_bonus:  # the twist: the poster went up
		Notify.push(tr("The poster just went up"), tr("Somebody wants %s bad: $%d more on the poster.") % [Bounties.active.target_name, bonus - Bounties.reward_bonus], Notify.GOLD)
	Bounties.reward_bonus = bonus
	Bounties.changed.emit()


## Host: the hunt's clues (campfire, tracks, witness) go to every partner.
func _on_clues_laid(fire: Vector3, prints: Vector3, hideout: Vector3, witness_id: String) -> void:
	if is_online() and multiplayer.is_server():
		_clues.rpc(fire, prints, hideout, witness_id)


@rpc("authority", "reliable")
func _clues(fire: Vector3, prints: Vector3, hideout: Vector3, witness_id: String) -> void:
	Bounties.build_clues(fire, prints, hideout, witness_id)


## Anyone found a lead (clue, rumour, binoculars): the whole posse's compass shows it.
func _on_lead_found(pos: Vector3, radius: float) -> void:
	if is_online():
		_lead.rpc(pos, radius)


@rpc("any_peer", "reliable")
func _lead(pos: Vector3, radius: float) -> void:
	if Bounties.active != null:
		Bounties.take_shared_lead(pos, radius)


## Host: a bounty came in. Every rider in the posse gets the reward too.
func _on_bounty_claimed(b: BountyData, _alive: bool, paid: int) -> void:
	if is_online() and multiplayer.is_server() and paid > 0:
		_posse_reward.rpc(b.target_name, paid)


@rpc("authority", "reliable")
func _posse_reward(target_name: String, paid: int) -> void:
	Economy.earn(paid, tr("Posse share: %s") % target_name, "bounty")
	Notify.push(tr("Bounty collected"), tr("%s brought in. Your share: $%d.") % [target_name, paid], Notify.GOLD)


@rpc("authority", "unreliable_ordered")
func _npc_states(ids: PackedStringArray, data: PackedFloat32Array) -> void:
	for id in _spawned.keys():  # gone on the host: gone here
		if not id in ids:
			if is_instance_valid(_spawned[id]):
				_spawned[id].queue_free()
			_spawned.erase(id)
			_npc_targets.erase(id)
	for i in ids.size():
		var npc := NpcDirector.find_npc(ids[i], true)
		if npc == null:
			continue
		npc.puppet = true
		var o := i * NPC_FLOATS
		_npc_targets[ids[i]] = [Vector3(data[o], data[o + 1], data[o + 2]), data[o + 3], Vector3(data[o + 4], 0, data[o + 5])]
		var hp := int(data[o + 6])
		var health: Health = npc.health
		if hp <= 0 and not health.is_dead():
			health.take_damage(health.health, {})
		elif hp > 0 and health.is_dead():
			health.revive()
		if hp > 0:
			health.health = hp
		var pose: String = NPC_POSES[clampi(int(data[o + 7]), 0, NPC_POSES.size() - 1)]  # ducking behind cover, cowering
		npc.rotation.z = PI / 2 if pose == "slung" else 0.0  # a captive lies across the saddle
		npc.pose = "" if pose == "slung" else pose
		var mount := npc.get_node_or_null("Mount") as Horse
		if pose == "ride" and mount == null:  # an outlaw on horseback: a horse under the partner's copy too
			mount = Horse.new()
			mount.name = "Mount"
			mount.puppet = true
			npc.add_child(mount)
			mount.collision_layer = 0
			(mount.get_node("Interactable") as Interactable).enabled = false
		elif pose != "ride" and mount:
			mount.queue_free()
		if mount and pose == "ride":
			mount.puppet_speed = Vector2(data[o + 4], data[o + 5]).length()
		if (data[o + 8] > 0.5) != npc.weapon_shown():
			npc.show_weapon(data[o + 8] > 0.5)


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, pitch: float, horse: String, horse_yaw: float, horse_speed: float, down: bool, drunk: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	_targets[id] = {"pos": pos, "yaw": yaw, "pitch": pitch, "horse": horse, "horse_yaw": horse_yaw, "horse_speed": horse_speed, "down": down, "drunk": drunk}


## E on a downed partner: ask their machine to stand them up.
func revive(peer_id: int) -> void:
	_revive_me.rpc_id(peer_id)


@rpc("any_peer", "reliable")
func _revive_me() -> void:
	var me := Players.local()
	if me and me.has_method("revive_here"):
		me.revive_here()


## A partner on horseback: put that horse under their body and let it gallop.
func _ride(p: Node3D, t: Dictionary, k: float) -> void:
	var current: Node3D = p.get("mount")
	if current and (t.horse == "" or current.horse_name != t.horse):
		current.puppet = false
		current.rider = null
		p.set("mount", null)
		current = null
	if t.horse == "":
		return
	if current == null:
		for h in get_tree().get_nodes_in_group("horses"):
			if h.horse_name == t.horse and h.rider == null:
				current = h
				break
		if current == null:
			return
		current.puppet = true
		current.rider = p
		p.set("mount", current)
	current.global_position = p.global_position - Vector3(0, 0.8, 0)
	current.rotation.y = lerp_angle(current.rotation.y, t.horse_yaw, k)
	current.puppet_speed = t.horse_speed


## Damage from this machine's player. The host applies it; a client asks the host.
func hit(target: Node, amount: int, stun := false) -> void:
	var me := Players.local()
	if not is_client():
		Combat.hit(target, amount, {"source": me, "stun": stun})
		return
	var world := _world()
	if target and world and world.is_ancestor_of(target):
		_request_hit.rpc_id(1, world.get_path_to(target), amount, stun)


@rpc("any_peer", "reliable")
func _request_hit(target_path: NodePath, amount: int, stun: bool) -> void:
	if not multiplayer.is_server():
		return
	var world := _world()
	var target := world.get_node_or_null(target_path) if world else null
	var source := _body(multiplayer.get_remote_sender_id())
	if target and source and amount > 0 and amount <= 500:  # sanity cap: never trust a client
		Combat.hit(target, amount, {"source": source, "stun": stun})
