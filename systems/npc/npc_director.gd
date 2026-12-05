extends Node
## NpcDirector autoload: the cheap glue between NPCs. Instead of every NPC
## scanning the world, events (gunshots, assaults) are pushed to the NPCs in
## range, and calls for help are routed to the nearest police/guards.

const RESPONDERS_PER_CALL := 2
const HELP_RANGE := 140.0

signal help_requested(caller: Node3D, position: Vector3, threat: Node3D)
signal npc_knocked_out(npc: Node3D, by: Node3D)  ## missions, events, reputation

var _places := {}  # tag -> Array[Vector3]
var _by_id := {}  # npc_id -> NPC


## kind: gunshot, fight, assault, murder. Everyone within radius perceives it.
func report(kind: String, position: Vector3, instigator: Node3D, radius: float) -> void:
	var r2 := radius * radius
	var event := {"kind": kind, "position": position, "instigator": instigator}
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc != instigator and npc.global_position.distance_squared_to(position) <= r2:
			npc.perceive(event)
	if kind == "gunshot":  # horses shy at bangs close by (a blast carries further)
		var blast := radius >= 50.0
		for h in get_tree().get_nodes_in_group("horses"):
			if h.has_method("spook") and h.global_position.distance_to(position) <= (25.0 if blast else 15.0):
				h.spook(position, blast)
		for d in get_tree().get_nodes_in_group("wildlife"):  # and deer bolt from a shot a long way off
			if d.has_method("spook") and d.global_position.distance_to(position) <= radius * 2.0:
				d.spook(position, blast)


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


## NPCs register themselves (npc.gd _ready) under their npc_id.
func register(npc: Node3D) -> void:
	var id: String = npc.npc_id
	if _by_id.has(id) and is_instance_valid(_by_id[id]) and _by_id[id] != npc:
		push_warning("NpcDirector: two NPCs share npc_id '%s'" % id)
	_by_id[id] = npc
	npc.tree_exiting.connect(func() -> void:
		if _by_id.get(id) == npc:
			_by_id.erase(id))


## The NPC with this npc_id (see npc.gd), or null. Dead NPCs only if `include_dead`.
func find_npc(id: String, include_dead := false) -> Node3D:
	var npc: Node3D = _by_id.get(id)
	if not is_instance_valid(npc) or (not include_dead and npc.is_dead()):
		return null
	return npc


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


## Deprecated: use Players.local() / Players.nearest(). Kept so old calls keep working.
func player() -> Node3D:
	return Players.local()


func _ready() -> void:
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is NpcPlace:
			_places.clear())  # rebuild lazily when places change
