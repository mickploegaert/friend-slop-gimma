extends NpcBehavior
## Directed from outside (a random event or mission): the brain does nothing,
## whoever claimed the NPC calls move_to/face/say itself.

func tick(_npc: Node, _dt: float) -> String:
	return ""
