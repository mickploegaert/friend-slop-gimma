extends NpcBehavior
## Stops and faces the player during a conversation.

func enter(npc: Node) -> void:
	npc.stop()


func tick(npc: Node, _dt: float) -> String:
	npc.face(Players.nearest(npc.global_position))
	return "routine" if time > 5.0 else ""
