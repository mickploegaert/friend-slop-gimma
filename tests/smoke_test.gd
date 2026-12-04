extends Node
## Headless smoke test:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- smoke_test
## Loads the main scene, checks input actions, lets the player fall onto the island.

const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump",
	"sprint", "interact", "reload", "primary_action", "secondary_action", "pause"]


func _ready() -> void:
	await get_tree().process_frame
	for a in ACTIONS:
		assert(InputMap.has_action(a), "missing input action: " + a)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	for i in 120:
		await get_tree().physics_frame
	assert(player.is_on_floor(), "player did not land on the island")
	assert(get_tree().root.has_node("GameManager"), "GameManager autoload missing")
	print("SMOKE TEST OK, player at ", player.global_position)
	get_tree().quit(0)
