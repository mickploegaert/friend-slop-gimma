extends NpcBehavior
## Ducks, shivers and begs until things calm down.

var _bark := 0.0


func enter(npc: Node) -> void:
	npc.stop()
	npc.pose = "cower"
	_bark = 0.0


func exit(npc: Node) -> void:
	npc.pose = ""


func tick(npc: Node, dt: float) -> String:
	if npc.is_calm():
		return "routine"
	_bark -= dt
	if _bark <= 0.0:
		_bark = randf_range(3.0, 6.0)
		npc.say_random(npc.profile.lines_scared, Color(1, 0.6, 0.6))
	return ""
