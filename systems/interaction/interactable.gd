class_name Interactable
extends Node
## Base for everything the player can use with E.
## Add (a subclass of) this as a child of any CollisionObject3D (StaticBody3D,
## AnimatableBody3D, Area3D...). New interactions = new subclass overriding
## `_interact()` and optionally `get_prompt()`; nothing else needs to change.

signal interacted(interactor: Interactor)

@export var prompt := "Gebruiken"
@export var enabled := true
## Shown when E is pressed while `enabled` is false (e.g. "Op slot.").
@export var disabled_message := ""


func get_prompt() -> String:
	return prompt


func interact(interactor: Interactor) -> void:
	if not enabled:
		if disabled_message != "":
			interactor.notify(disabled_message)
		return
	_interact(interactor)
	interacted.emit(interactor)


## Override in subclasses.
func _interact(_interactor: Interactor) -> void:
	pass


## Finds the Interactable that belongs to a collider hit by the raycast.
static func find_on(collider: Object) -> Interactable:
	var first: Interactable = null
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is Interactable:
				if (child as Interactable).enabled:
					return child  # an enabled one wins (a partner: help up, or call out)
				if first == null:
					first = child
	return first
