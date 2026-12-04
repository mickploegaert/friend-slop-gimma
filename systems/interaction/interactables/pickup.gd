class_name Pickup
extends Interactable
## Pick up an item into the player's inventory, then remove the world object.

@export var item: ItemData
@export var amount := 1


func get_prompt() -> String:
	return "%s oppakken" % (item.display_name if item else "Voorwerp")


func _interact(interactor: Interactor) -> void:
	if item == null:
		return
	var added := PlayerInventory.add_item(item, amount)
	if added == 0:
		interactor.notify("Je inventory zit vol.")
		return
	amount -= added
	if amount > 0:
		interactor.notify("Opgepakt: %dx %s (rest past niet)" % [added, item.display_name])
		return
	interactor.notify("Opgepakt: %s" % item.display_name if added == 1 else "Opgepakt: %dx %s" % [added, item.display_name])
	enabled = false
	get_parent().queue_free()
