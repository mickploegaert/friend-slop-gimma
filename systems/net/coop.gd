class_name Coop
extends Node
## BOUNTY co-op (Phase 5b, GDD: 1-4 players). UNTESTED DRAFT - written after
## the session's Godot testing window closed. Nothing in the game uses it yet;
## add a Coop node to the main scene and call host()/join() to try it.
##
## Model: host-authoritative, built on the Phase 1 foundations.
## - The host runs the world (NPCs, bounties, Combat.hit). Clients send intents.
## - Every peer gets a Player body named "Player_<peer id>". Only the owner's
##   PlayerInput.is_local is true, so the other bodies ignore this machine's keys.
## - Owners send their transform ~20x a second (unreliable); others interpolate.
## - Damage on a client goes to the host via request_hit(); the host applies
##   Combat.hit so the PvP rule (Combat.pvp_enabled) lives in one place.

signal joined(peer_id: int)
signal left(peer_id: int)
signal failed(reason: String)

const PORT := 24873
const MAX_PLAYERS := 4
const SEND_RATE := 20.0
const PLAYER_SCENE := "res://player/player.tscn"

var _send_timer := 0.0
var _targets := {}  ## peer id -> {"pos": Vector3, "yaw": float, "pitch": float}


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		failed.emit("Could not host on port %d (%s)" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	_adopt_local_player(1)
	return OK


func join(address: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		failed.emit("Could not reach %s:%d (%s)" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	return OK


func leave() -> void:
	for p in Players.all():
		if p.name.begins_with("Player_") and not p.get_node("PlayerInput").is_local:
			p.queue_free()
	multiplayer.multiplayer_peer = null


func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _connect_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(func() -> void: failed.emit("Connection failed"))


## The player already in the scene becomes ours, renamed to our peer id.
func _adopt_local_player(id: int) -> void:
	var me := Players.local()
	if me:
		me.name = "Player_%d" % id
		me.set_multiplayer_authority(id)
		Players.set_local(me)


func _on_connected() -> void:
	_adopt_local_player(multiplayer.get_unique_id())


func _on_peer_connected(id: int) -> void:
	_spawn_remote(id)
	joined.emit(id)


func _on_peer_disconnected(id: int) -> void:
	var p := _body(id)
	if p:
		p.queue_free()
	_targets.erase(id)
	left.emit(id)


## A body for someone else's player: no input from this machine, no camera,
## no physics of its own (it follows what its owner sends).
func _spawn_remote(id: int) -> Node3D:
	if _body(id):
		return _body(id)
	var p := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node3D
	p.name = "Player_%d" % id
	p.get_node("PlayerInput").is_local = false
	p.get_node("Head/Camera3D").current = false
	p.set_multiplayer_authority(id)
	var world := get_tree().current_scene
	world.add_child(p)
	p.set_physics_process(false)
	var spawn := Players.local()
	if spawn:
		p.global_position = spawn.global_position + Vector3(2.0 * (id % 4), 0, 2.0)
	return p


func _body(id: int) -> Node3D:
	var world := get_tree().current_scene
	return world.get_node_or_null("Player_%d" % id) as Node3D if world else null


func _process(delta: float) -> void:
	if not is_online():
		return
	_send_timer -= delta
	var me := Players.local()
	if me and _send_timer <= 0.0:
		_send_timer = 1.0 / SEND_RATE
		_state.rpc(me.global_position, me.rotation.y, me.get("pitch"))
	var k := 1.0 - exp(-15.0 * delta)
	for id in _targets:
		var p := _body(id)
		if p == null:
			p = _spawn_remote(id)
		var t: Dictionary = _targets[id]
		p.global_position = p.global_position.lerp(t.pos, k)
		p.rotation.y = lerp_angle(p.rotation.y, t.yaw, k)
		p.set("pitch", t.pitch)


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, pitch: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	_targets[id] = {"pos": pos, "yaw": yaw, "pitch": pitch}


## Clients call this instead of Combat.hit; the host decides.
func hit(target: Node, amount: int, info := {}) -> void:
	if not is_online() or multiplayer.is_server():
		Combat.hit(target, amount, info)
	else:
		_request_hit.rpc_id(1, get_tree().current_scene.get_path_to(target), amount)


@rpc("any_peer", "reliable")
func _request_hit(target_path: NodePath, amount: int) -> void:
	if not multiplayer.is_server():
		return
	var target := get_tree().current_scene.get_node_or_null(target_path)
	var source := _body(multiplayer.get_remote_sender_id())
	if target and amount > 0 and amount <= 500:  # sanity cap: never trust a client
		Combat.hit(target, amount, {"source": source})
