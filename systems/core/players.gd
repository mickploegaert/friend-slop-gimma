extends Node
## Players autoload: the one place that knows who the players are.
## Use it instead of get_first_node_in_group("player"), so the game keeps
## working once there are 1-4 players (co-op, Phase 5b):
##   Players.local()         the player on this machine (camera, HUD, menus, save)
##   Players.all()           every player (NPC reactions, missions, events)
##   Players.nearest(pos)    the closest player to a position
##   Players.is_player(node) true for any player body
## Players are the nodes in group "player" (player.tscn puts itself there).
## Until co-op exists, local() is simply the first player.

signal local_player_changed(player: Node3D)

var _local: Node3D


## The player controlled on this machine, or null (menus, tests without a player).
func local() -> Node3D:
	if is_instance_valid(_local) and _local.is_inside_tree():
		return _local
	_local = get_tree().get_first_node_in_group("player") as Node3D
	return _local


## Marks which player belongs to this machine (co-op). Single-player never needs it.
func set_local(player: Node3D) -> void:
	if player == _local:
		return
	_local = player
	local_player_changed.emit(player)


func all() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group("player"):
		if n is Node3D:
			list.append(n)
	return list


## The player closest to `position`, or null if there are none.
func nearest(position: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for p in all():
		var d := p.global_position.distance_squared_to(position)
		if d < best_d:
			best = p
			best_d = d
	return best


## Distance from `position` to the closest player (INF without players).
func distance_to_nearest(position: Vector3) -> float:
	var p := nearest(position)
	return position.distance_to(p.global_position) if p else INF


func is_player(node: Object) -> bool:
	return node is Node and is_instance_valid(node) and (node as Node).is_in_group("player")
