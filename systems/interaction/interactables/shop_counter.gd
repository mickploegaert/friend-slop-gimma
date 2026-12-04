class_name ShopCounter
extends Interactable
## Opens a shop. The shop UI listens via group "shop_ui" (method open_shop).

@export var shop: ShopData


func get_prompt() -> String:
	return "%s openen" % (shop.display_name if shop else "Winkel")


func _interact(interactor: Interactor) -> void:
	if shop == null:
		return
	if get_tree().get_nodes_in_group("shop_ui").is_empty():
		interactor.notify("%s is gesloten." % shop.display_name)
		return
	get_tree().call_group("shop_ui", "open_shop", shop)
