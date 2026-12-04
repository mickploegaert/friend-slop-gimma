class_name DoorInteractable
extends Interactable
## Swinging door. Child of the door's body; the body's parent is the hinge pivot.

@export var open_angle_degrees := -95.0
@export var locked := false:
	set(value):
		locked = value
		enabled = not value
@export var locked_message := "Op slot."

var is_open := false
var _tween: Tween


func _ready() -> void:
	enabled = not locked
	if disabled_message == "":
		disabled_message = locked_message


func get_prompt() -> String:
	if locked:
		return "Deur"
	return "Deur sluiten" if is_open else "Deur openen"


func _interact(_interactor: Interactor) -> void:
	is_open = not is_open
	var pivot := get_parent().get_parent() as Node3D
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(pivot, "rotation:y", deg_to_rad(open_angle_degrees) if is_open else 0.0, 0.45)
