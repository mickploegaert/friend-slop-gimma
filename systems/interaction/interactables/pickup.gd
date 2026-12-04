class_name Pickup
extends Interactable
## Pick up an item into the player's inventory, then remove the world object.

@export var item: ItemData
@export var amount := 1


func get_prompt() -> String:
	return tr("Pick up %s") % (item.display_name if item else tr("item"))


func _interact(interactor: Interactor) -> void:
	if item == null:
		return
	var added := PlayerInventory.add_item(item, amount)
	if added == 0:
		interactor.notify(tr("Your saddlebags are full."))
		return
	amount -= added
	if amount > 0:
		interactor.notify(tr("Picked up: %dx %s (the rest doesn't fit)") % [added, item.display_name])
		return
	interactor.notify(tr("Picked up: %s") % item.display_name if added == 1 else tr("Picked up: %dx %s") % [added, item.display_name])
	enabled = false
	get_parent().queue_free()
