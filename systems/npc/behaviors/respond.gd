extends NpcBehavior
## Police/guards: run to the incident; engage the threat once in sight.

func enter(npc: Node) -> void:
	npc.say_random(npc.profile.lines_help, Color(0.6, 0.8, 1))
	npc.move_to(npc.threat_position(), true)


func tick(npc: Node, _dt: float) -> String:
	var t: Node3D = npc.threat
	if npc.target_alive() and npc.global_position.distance_to(t.global_position) < 25.0 and npc.can_see(t):
		return "attack"
	if npc.arrived():
		npc.idle(0.25)
		if time > 12.0:
			return "routine"
	return ""
