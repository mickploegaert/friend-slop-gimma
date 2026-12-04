extends NpcBehavior
## Grabs the phone and calls the police / guards, then runs.

const CALL_TIME := 1.8

var _called := false


func enter(npc: Node) -> void:
	npc.stop()
	npc.pose = "phone"
	_called = false
	npc.say_random(npc.profile.lines_help, Color(0.6, 0.8, 1), true)


func exit(npc: Node) -> void:
	npc.pose = ""


func tick(npc: Node, _dt: float) -> String:
	if not _called and time >= CALL_TIME:
		_called = true
		npc.help_called = true
		NpcDirector.request_help(npc, npc.threat_position(), npc.threat)
		return "flee"
	return ""
