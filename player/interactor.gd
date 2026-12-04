class_name Interactor
extends RayCast3D
## Raycast from the first-person camera. Finds Interactables and uses them with E.
## The HUD listens to the signals; future systems (inventory, shop UI, dialogue)
## can listen to `interacted` and check the type of the target.

signal target_changed(target: Interactable)
signal prompt_changed(text: String, usable: bool)
signal message(text: String)
signal interacted(target: Interactable)

@export var interact_distance := 2.6:
	set(value):
		interact_distance = value
		target_position = Vector3(0, 0, -value)

var target: Interactable
var _prompt := ""


func _ready() -> void:
	target_position = Vector3(0, 0, -interact_distance)
	collide_with_areas = true
	if owner is CollisionObject3D:
		add_exception(owner)


func _physics_process(_delta: float) -> void:
	var found: Interactable = Interactable.find_on(get_collider()) if is_colliding() else null
	if found != target:
		target = found
		target_changed.emit(target)
	var text := ""
	if target:
		text = target.get_prompt() if target.enabled else target.get_prompt() + " (niet beschikbaar)"
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text, target != null and target.enabled)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _controls_enabled():
		return
	get_viewport().set_input_as_handled()
	force_raycast_update()
	var hit: Interactable = Interactable.find_on(get_collider()) if is_colliding() else null
	if hit:
		hit.interact(self)
		interacted.emit(hit)
	elif is_colliding():
		notify("Hier valt niets te doen.")
	else:
		notify("Er is hier niets om mee te interacteren.")


func notify(text: String) -> void:
	message.emit(text)


## The player that owns this interactor (for interactions that affect the player).
func get_player() -> Node:
	return owner


func _controls_enabled() -> bool:
	if owner and owner.get("mount") != null:
		return false  # in the saddle E means dismount (the Horse handles it)
	return owner == null or not ("controls_enabled" in owner) or owner.controls_enabled
