extends NpcBehavior
## Runs away from the threat, screaming. Cowers when cornered, calms down later.

var _repath := 0.0


func enter(npc: Node) -> void:
	npc.say_random(npc.profile.lines_scared, Color(1, 0.6, 0.6), true)
	_run(npc)


func tick(npc: Node, dt: float) -> String:
	if npc.is_calm():
		return "routine"
	_repath -= dt
	var close: bool = npc.global_position.distance_to(npc.threat_position()) < 14.0
	if npc.arrived() or (close and _repath <= 0.0):
		if close:
			_run(npc)
		else:
			return "cower"
	return ""


func _run(npc: Node) -> void:
	_repath = 2.5
	var away: Vector3 = npc.global_position - npc.threat_position()
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	var dir := away.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
	npc.move_to(npc.closest_walkable(npc.global_position + dir * 22.0), true)
