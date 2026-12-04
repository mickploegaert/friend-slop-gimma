extends Node
## Walks the player through Palm Bay along a route (street, side street, beach,
## water, harbour, pier) and fails if it gets stuck or falls through the world:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- palm_bay_walk_test

const ROUTE := [  # plaza, Calle del Dinero ramp, Calle Alta, stairs, Calle del Puerto, coast road, beach, harbour, pier
	Vector2(-7, 4), Vector2(-9, -6), Vector2(-17, -6), Vector2(-17, -37), Vector2(16, -37.5), Vector2(16, -24), Vector2(16, -6),
	Vector2(36, -4), Vector2(36, -34), Vector2(36, -4), Vector2(14, -5.5), Vector2(-14, -6), Vector2(-50, -4),
	Vector2(-30, 6), Vector2(-30, 12), Vector2(-30, 22), Vector2(-30, 28.5), Vector2(-30, 12),
	Vector2(-30, 3), Vector2(40, 3), Vector2(42, 6), Vector2(42, 12), Vector2(42, 38),
]

var player: CharacterBody3D


func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	for i in 30:
		await get_tree().physics_frame
	var failures := 0
	var lowest := 99.0
	var highest := -99.0
	Input.action_press("sprint")
	for wp in ROUTE:
		var target := Vector3(wp.x, 0, wp.y)
		var frames_left := int((flat(player.global_position).distance_to(target) / 5.0 + 4.0) * 60)
		Input.action_press("move_forward")
		while flat(player.global_position).distance_to(target) > 0.7 and frames_left > 0:
			var d := target - flat(player.global_position)
			player.rotation.y = atan2(-d.x, -d.z)
			lowest = minf(lowest, player.global_position.y)
			frames_left -= 1
			await get_tree().physics_frame
		Input.action_release("move_forward")
		var ok := frames_left > 0
		highest = maxf(highest, player.global_position.y)
		print("%s  reached %s  (at %s)" % ["OK  " if ok else "STUCK", wp, player.global_position.snapped(Vector3.ONE * 0.1)])
		if not ok:
			failures += 1
			player.global_position = Vector3(wp.x, 1.0, wp.y)  # continue the route
	Input.action_release("sprint")
	var fell := lowest < -1.5
	print("lowest y: %.2f %s" % [lowest, "FELL THROUGH" if fell else ""])
	var climbed := highest > 1.6  # reached the Barrio Alto terrace
	print("highest y: %.2f %s" % [highest, "" if climbed else "NEVER REACHED THE TERRACE"])
	fell = fell or not climbed
	print("WALK TEST: %s" % ("ALL OK" if failures == 0 and not fell else "FAILED"))
	get_tree().quit(failures + int(fell))


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
