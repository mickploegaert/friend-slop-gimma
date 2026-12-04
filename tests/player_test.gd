extends Node
## Movement test, drives the player with simulated input on the test island:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- player_test

var player: CharacterBody3D
var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	get_tree().root.add_child(load("res://world/test_island.tscn").instantiate())  # the movement course
	player = load("res://player/player.tscn").instantiate()
	get_tree().root.add_child(player)
	player.position = Vector3(0, 0.2, 10)
	await frames(30)

	check("lands on ground", player.is_on_floor())

	# Walk + acceleration: reaches walk speed quickly, but not instantly.
	place(Vector3(0, 0.1, 10), 0.0)
	Input.action_press("move_forward")
	await frames(1)
	check("accelerates (not instant)", hspeed() < player.walk_speed)
	await frames(30)
	check("walk speed reached", is_equal_approx(snappedf(hspeed(), 0.01), player.walk_speed))
	Input.action_press("sprint")
	await frames(30)
	check("sprint speed reached", is_equal_approx(snappedf(hspeed(), 0.01), player.sprint_speed))
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await frames(18)
	check("decelerates to stop within 0.3 s", hspeed() < 0.01)

	# Wall at z=0 (0.4 thick): walking forward from z=6 must stop in front of it.
	place(Vector3(0, 0.1, 6), 0.0)
	Input.action_press("move_forward")
	await frames(120)
	Input.action_release("move_forward")
	check("blocked by wall", player.position.z > 0.5, "z=%.2f" % player.position.z)

	# Jump: rises about 1.3 m and lands again.
	place(Vector3(0, 0.1, 10), 0.0)
	await frames(10)
	var start_y := player.position.y
	var peak := start_y
	Input.action_press("jump")
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, player.position.y)
	Input.action_release("jump")
	await frames(30)
	check("jump height ~1.3 m", absf(peak - start_y - 1.3) < 0.1, "%.2f m" % (peak - start_y))
	check("landed after jump", player.is_on_floor())

	# Short tap = lower jump (variable jump height).
	await frames(10)
	peak = player.position.y
	Input.action_press("jump")
	await frames(5)
	Input.action_release("jump")
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, player.position.y)
	check("tap jump is lower", peak - start_y < 1.0, "%.2f m" % (peak - start_y))

	# Ramp (20°) up to HighPlatform (top y=2.5), facing +x.
	place(Vector3(4, 0.1, -4), -PI / 2)
	Input.action_press("move_forward")
	await frames(150)
	Input.action_release("move_forward")
	await frames(20)
	check("walked up ramp onto platform", player.is_on_floor() and player.position.y > 2.4, "pos=%s" % player.position)

	# Sprint-jump the 2 m gap to GapPlatform (x 21.7..27.7).
	place(Vector3(17, 2.6, -4), -PI / 2)
	await frames(10)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await frames(20)
	Input.action_press("jump")
	await frames(50)
	Input.action_release("jump")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await frames(20)
	check("cleared the gap", player.position.x > 21.7 and player.position.y > 2.4, "pos=%s" % player.position)

	# Steep ramp (55°) must not be walkable: try walking up it facing +x.
	place(Vector3(5, 0.1, 10), -PI / 2)
	Input.action_press("move_forward")
	await frames(120)
	Input.action_release("move_forward")
	await frames(30)
	check("cannot walk up 55° slope", player.position.y < 1.0, "y=%.2f" % player.position.y)

	# Jump onto JumpBox (1.2 m), and TooHigh (1.8 m) is out of reach.
	place(Vector3(-14, 0.1, 1), 0.0)
	await frames(10)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await frames(40)  # box is 2 m deep: stop before walking off the back
	Input.action_release("jump")
	Input.action_release("move_forward")
	await frames(20)
	check("jumped onto 1.2 m box", player.position.y > 1.1, "y=%.2f" % player.position.y)

	place(Vector3(-17, 0.1, 1), 0.0)
	await frames(10)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await frames(60)
	Input.action_release("jump")
	Input.action_release("move_forward")
	await frames(20)
	check("1.8 m box too high", player.position.y < 0.5, "y=%.2f" % player.position.y)

	# Controls disabled (future vehicles/menus): no movement.
	place(Vector3(0, 0.1, 10), 0.0)
	player.controls_enabled = false
	Input.action_press("move_forward")
	await frames(30)
	Input.action_release("move_forward")
	check("controls_enabled=false blocks input", hspeed() < 0.01)
	player.controls_enabled = true

	print("PLAYER TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func place(pos: Vector3, yaw: float) -> void:
	player.position = pos
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func hspeed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
