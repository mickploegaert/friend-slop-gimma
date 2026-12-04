@tool
extends Node3D
## Reusable sign: set `text` per instance in the Inspector.

@export_multiline var text := "SIGN":
	set(value):
		text = value
		if is_node_ready():
			_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	SignFit.set_text($Label3D, text, 40)
