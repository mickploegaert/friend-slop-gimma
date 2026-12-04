class_name BusinessDesk
extends Interactable
## The desk/sign of a business: opens BusinessUI (group "business_ui") and keeps
## the sign's "Status" Label3D up to date (TE KOOP / name of the owner).

@export var business_id := ""


func _ready() -> void:
	Businesses.business_changed.connect(func(id: String) -> void:
		if id == business_id:
			_update_sign())
	_update_sign.call_deferred()


func get_prompt() -> String:
	var b := Businesses.get_data(business_id)
	if b == null:
		return "?"
	return ("%s beheren" if Businesses.is_owned(business_id) else "%s bekijken (te koop)") % b.display_name


func _interact(interactor: Interactor) -> void:
	if get_tree().get_nodes_in_group("business_ui").is_empty():
		interactor.notify("Het kantoor is gesloten.")
		return
	get_tree().call_group("business_ui", "open_business", business_id)


func _update_sign() -> void:
	var label := get_parent().get_node_or_null("Status") as Label3D
	var b := Businesses.get_data(business_id)
	if label == null or b == null:
		return
	if Businesses.is_owned(business_id):
		SignFit.set_text(label, "EIGENDOM VAN JOU  ·  Kassa %s" % Economy.format_money(Businesses.state(business_id).register), 22)
		label.modulate = Color(0.5, 1, 0.6)
	else:
		SignFit.set_text(label, "TE KOOP  ·  %s" % Economy.format_money(b.price), 22)
		label.modulate = Color(1, 0.85, 0.35)
