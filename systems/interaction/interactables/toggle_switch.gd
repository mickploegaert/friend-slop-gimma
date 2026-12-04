class_name ToggleSwitch
extends Interactable
## Activates something: toggles `visible` of the target node (light, effect, ...).

@export var target: Node3D
@export var on_prompt := "Aanzetten"
@export var off_prompt := "Uitzetten"
@export var on_message := ""
@export var off_message := ""


func get_prompt() -> String:
	return off_prompt if target and target.visible else on_prompt


func _interact(interactor: Interactor) -> void:
	if target == null:
		return
	target.visible = not target.visible
	var text := on_message if target.visible else off_message
	if text != "":
		interactor.notify(text)
