class_name CallbackInteractable
extends Interactable
## An Interactable for props built in code: set `action` (gets the Interactor)
## instead of writing a subclass. Used by the dice table and the bounty board.

var action: Callable


func _interact(interactor: Interactor) -> void:
	if action.is_valid():
		action.call(interactor)
