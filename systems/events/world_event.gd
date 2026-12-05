class_name WorldEvent
extends RefCounted
## Base for random events. A subclass randomises itself in start() (so no two
## runs feel the same), drives its claimed NPCs in tick() and ends with finish().
## The director (WorldEvents autoload) decides when events may happen.

var id := ""
var title := ""
var description := ""
var cooldown := 240.0  ## seconds before this kind may happen again
var weight := 1.0
var time_left := 60.0
var outcome := ""  ## "" while running
var director: Node
var rng := RandomNumberGenerator.new()
var npcs: Array[Node3D] = []


## Cheap check before start(); director passes itself.
func can_start(_d: Node) -> bool:
	return true


## Pick NPCs, randomise. Return false if it can't happen right now.
func start() -> bool:
	return false


func tick(_dt: float) -> void:
	pass


## The player talked to one of our NPCs.
func on_talk(_npc: Node3D) -> void:
	pass


## Time ran out.
func timeout() -> void:
	finish("ignored", "%s: voorbij." % title, Notify.INFO)


## One line for the HUD tracker.
func status() -> String:
	return description


func finish(result: String, message := "", color := Notify.INFO) -> void:
	if outcome != "":
		return
	outcome = result
	if message != "":
		Notify.push(title, message, color)
	for n in npcs:
		release(n)
	npcs.clear()
	_cleanup()
	director.end(self)


func _cleanup() -> void:
	pass


# ---------------------------------------------------------------- helpers for subclasses

func player() -> Node3D:
	return Players.local()


func claim(npc: Node3D) -> void:
	npc.set_meta("event", self)
	npc.set_behavior("scripted")
	npc.stop()
	npcs.append(npc)


func release(npc: Variant) -> void:
	if not is_instance_valid(npc):
		return
	npc.remove_meta("event")
	npc.speed_mult = 1.0
	npc.combat_override = -1
	if not npc.is_dead() and npc.state == "scripted":
		npc.set_behavior("routine")


## Walks `npc` to the player; true once close enough to talk.
func approach(npc: Node3D) -> bool:
	var p := player()
	var d: float = npc.global_position.distance_to(p.global_position)
	if d > 2.6:
		if npc.arrived() or npc.agent.target_position.distance_to(p.global_position) > 2.0:
			npc.move_to(p.global_position)
		return false
	npc.stop()
	npc.face(p, 1.0)
	return true


## Runs away from the player along the navmesh.
func run_from_player(npc: Node3D) -> void:
	var away: Vector3 = npc.global_position - player().global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	away = away.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
	npc.move_to(npc.closest_walkable(npc.global_position + away * 14.0), true)


static var _spawns := 0  ## unique ids for NPCs events bring along


## An NPC the event brings along (road agents, bank robbers, rival hunters):
## stands on the ground at `at`, never respawns, unique id per spawn.
func spawn_npc(kind: String, display: String, at: Vector3, armed := true) -> Node3D:
	_spawns += 1
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	npc.profile = WesternBarks.profile(kind)
	npc.npc_name = display
	npc.npc_id = "event_%s_%d" % [kind, _spawns]
	npc.stay_home = true
	npc.respawn_time = 1.0e9
	var parent: Node = director.get_tree().get_first_node_in_group("world_region")
	if parent == null:
		parent = director.get_tree().current_scene
	parent.add_child(npc)
	at.y = ground_at(at) + 0.2
	npc.global_position = at
	npc.home = at
	npc.reset_physics_interpolation()
	if armed:
		npc.combat_override = NpcProfile.Combat.RANGED
	return npc


## Height of the ground (or a rock) under `p`: one ray down.
func ground_at(p: Vector3) -> float:
	var space := director.get_tree().root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 40.0, p.z), Vector3(p.x, p.y - 40.0, p.z), 1)
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else p.y


## Frees event NPCs after `seconds` (bodies lie a while); events stop picking them now.
func free_later(nodes: Array, seconds := 20.0) -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.set_meta("leaving", true)
	if director == null:
		return
	director.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		for n in nodes:
			if is_instance_valid(n):
				n.queue_free())


## True in the Western town (Red Creek), false on the old island (Palm Bay).
func western() -> bool:
	return NpcModel.western


func pick(pool: Array):
	return pool[rng.randi() % pool.size()]


func money(amount: int) -> String:
	return Economy.format_money(amount)


func ask(text: String, options: Array, callback: Callable) -> void:
	director.ask(title, text, options, callback)
