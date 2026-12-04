class_name NpcPlace
extends Marker3D
## A spot NPC routines can go to ("beach", "casino_floor", ...).

@export var tag := ""


func _ready() -> void:
	add_to_group("npc_places")
