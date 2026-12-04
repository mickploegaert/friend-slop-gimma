extends Node3D
## Gentle floating motion (boats, buoys). Put on a visual child, not on a physics body.

@export var amplitude := 0.06
@export var speed := 1.2

var _t := randf() * TAU


func _process(delta: float) -> void:
	_t += delta * speed
	position.y = sin(_t) * amplitude
	rotation.z = sin(_t * 0.7) * 0.03
	rotation.x = cos(_t * 0.9) * 0.02
