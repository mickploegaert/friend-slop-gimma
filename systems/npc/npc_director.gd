extends Node
## NpcDirector autoload: the cheap glue between NPCs. Instead of every NPC
## scanning the world, events (gunshots, assaults) are pushed to the NPCs in
## range, and calls for help are routed to the nearest police/guards.

const RESPONDERS_PER_CALL := 2
const HELP_RANGE := 140.0

signal help_requested(caller: Node3D, position: Vector3, threat: Node3D)
signal npc_knocked_out(npc: Node3D, by: Node3D)  ## missions, events, reputation

var _places := {}  # tag -> Array[Vector3]


## kind: gunshot, fight, assault, murder. Everyone within radius perceives it.
func report(kind: String, position: Vector3, instigator: Node3D, radius: float) -> void:
	var r2 := radius * radius
	var event := {"kind": kind, "position": position, "instigator": instigator}
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc != instigator and npc.global_position.distance_squared_to(position) <= r2:
			npc.perceive(event)


## Sends the nearest available responders to `position`. Returns how many came.
func request_help(caller: Node3D, position: Vector3, threat: Node3D) -> int:
	help_requested.emit(caller, position, threat)
	var candidates := []
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc.profile and npc.profile.responder and not npc.is_dead() and npc.state != "attack":
			var d: float = npc.global_position.distance_to(position)
			if d <= HELP_RANGE:
				candidates.append([d, npc])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var sent := 0
	for c in candidates.slice(0, RESPONDERS_PER_CALL):
		c[1].respond(position, threat)
		sent += 1
	return sent


func places(tag: String) -> Array:
	if _places.is_empty():
		for p in get_tree().get_nodes_in_group("npc_places"):
			if not _places.has(p.tag):
				_places[p.tag] = []
			_places[p.tag].append(p.global_position)
	return _places.get(tag, [])


func hour() -> float:
	var cycle := get_tree().get_first_node_in_group("day_night")
	return cycle.hour if cycle else 12.0


func player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func _ready() -> void:
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is NpcPlace:
			_places.clear())  # rebuild lazily when places change
