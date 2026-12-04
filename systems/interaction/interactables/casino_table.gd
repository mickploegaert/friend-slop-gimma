class_name CasinoTable
extends Interactable
## Casino table / machine. E sits you down at the game itself: the sibling
## "Game" node (a CasinoSeat) takes over the camera; everything stays in 3D.

@export var game_id := "blackjack"
@export var game_name := "Blackjack"
@export var flavour_text := "The dealer gives you a bored look."


func get_prompt() -> String:
	return tr("Play %s") % game_name


func seat() -> CasinoSeat:
	return get_parent().get_node_or_null("Game") as CasinoSeat


func _interact(interactor: Interactor) -> void:
	var s := seat()
	if s == null or not s.sit():
		interactor.notify("%s - %s" % [game_name, flavour_text])
