extends Node
## Every building's front door lets the player walk in (the kit's door frames used to shut them):
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- door_test

func _ready() -> void:
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 30:
		await get_tree().physics_frame
	var player: CharacterBody3D = main.get_node("Player")
	var failed := 0
	for b in get_tree().get_nodes_in_group("buildings"):
		var node := b as Node3D
		var door: Node3D
		for c in node.get_children():
			if String(c.name).contains("door"):
				door = c
		var shapes := door.find_children("*", "CollisionShape3D", true, false)
		var edges: Array[float] = []
		for cs: CollisionShape3D in shapes:
			var lz := door.to_local(cs.global_position).z
			var half := (cs.shape as BoxShape3D).size.z / 2.0
			edges.append(lz + half if lz < 0 else lz - half)
		var mid := (edges[0] + edges[-1]) / 2.0 if edges.size() == 2 else (edges[0] + (1.5 if edges[0] < 0 else -1.5)) / 2.0
		var gap_mid := node.to_local(door.to_global(Vector3(0, 0, mid)))
		player.global_position = node.to_global(Vector3(gap_mid.x, 0.4, door.position.z + 1.4))
		player.velocity = Vector3.ZERO
		player.rotation.y = node.global_rotation.y
		player.reset_physics_interpolation()
		Input.action_press("move_forward")
		for i in 90:
			await get_tree().physics_frame
		Input.action_release("move_forward")
		var p := node.to_local(player.global_position)
		var inside := p.z < door.position.z - 1.0
		if not inside:
			failed += 1
		print("%s door of %s (%s)%s" % ["PASS" if inside else "FAIL", node.name, door.name, "" if inside else ": stuck at " + str(p)])
	print("DOOR TEST %s" % ("OK" if failed == 0 else "FAILED (%d)" % failed))
	get_tree().quit(1 if failed else 0)
