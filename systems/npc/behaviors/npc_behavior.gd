class_name NpcBehavior
extends RefCounted
## One thing an NPC can be doing. The NPC calls enter/exit on switches and
## tick() a few times per second (not every frame). tick returns the name of
## the next behaviour, or "" to stay. Movement itself is done by the NPC's motor
## (npc.move_to / stop), so behaviours stay small and reusable.

var time := 0.0  # seconds since enter


func enter(_npc: Node) -> void:
	pass


func exit(_npc: Node) -> void:
	pass


func tick(_npc: Node, _dt: float) -> String:
	return ""
