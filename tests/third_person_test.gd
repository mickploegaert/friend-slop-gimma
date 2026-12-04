extends Node
## BOUNTY Phase 2: over-the-shoulder camera, avatar, aiming and shooting along
## the crosshair, interaction from third person, and the first-person toggle.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- third_person_test

var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	for npc in get_tree().get_nodes_in_group("npcs"):
		npc.set_process(false)
		npc.set_physics_process(false)
	player.global_position = Vector3(0, 0.2, 12)
	player.rotation.y = PI  # facing the open beach
	player.pitch = 0.0
	player.reset_physics_interpolation()
	await frames(20)

	var cam: Camera3D = player.camera
	var head: Vector3 = player.head.global_position
	var forward := -player.global_basis.z
	check("third person is the default", player.third_person)
	check("camera sits behind the player", (cam.global_position - head).dot(forward) < -1.5,
		"%.2f" % (cam.global_position - head).dot(forward))
	check("camera over the right shoulder", (cam.global_position - head).dot(player.global_basis.x) > 0.3)
	check("avatar visible, viewmodel hidden", player.avatar.visible and not player.weapons.visible)
	check("avatar wears a hat", player.avatar.get_node("Body").has_node("Hat"))
	check("aim origin is level with the head", absf((player.aim_origin() - head).dot(forward)) < 0.05)

	# Walking sideways turns the avatar, not the camera.
	var yaw: float = player.rotation.y
	Input.action_press("move_right")
	await secs(0.6)
	Input.action_release("move_right")
	check("camera yaw unchanged while strafing", absf(player.rotation.y - yaw) < 0.001)
	var facing: Vector3 = player.avatar.global_basis.z  # the model faces +z
	check("avatar turned to walk right", facing.dot(player.global_basis.x) > 0.8, str(facing))

	# Aiming pulls the camera in.
	var far: float = cam.global_position.distance_to(player.head.global_position)
	Input.action_press("secondary_action")
	await secs(0.5)
	var near: float = cam.global_position.distance_to(player.head.global_position)
	check("RMB aims: camera closer", player.aiming and near < far - 0.8, "%.2f -> %.2f" % [far, near])
	check("aiming: avatar faces the crosshair", player.avatar.global_basis.z.dot(-player.global_basis.z) > 0.9)

	# Shooting hits what the crosshair is on (not what the head looks at).
	Economy.earn(5000, "test")
	var pistol: WeaponData = null
	if pistol == null:
		for w in WeaponData.all():
			if w.item.id == "pistol":
				pistol = w
	PlayerInventory.add_item(pistol.item, 1)
	PlayerInventory.add_rounds(pistol.ammo, 24)
	player.weapons.equip(pistol)
	await secs(0.6)
	player.weapons.magazines[pistol.item.id] = pistol.magazine_size
	var dummy: Node3D = load("res://npcs/npc.tscn").instantiate()
	dummy.npc_name = "Target"
	main.add_child(dummy)
	var o: Vector3 = player.aim_origin()
	var q := PhysicsRayQueryParameters3D.create(o, o + player.aim_direction() * 20.0)
	q.exclude = [player.get_rid()]
	var probe := player.get_world_3d().direct_space_state.intersect_ray(q)
	var dist := 7.0 if probe.is_empty() else minf(7.0, o.distance_to(probe.position) - 1.0)  # in front of any prop
	var spot: Vector3 = o + player.aim_direction() * dist
	dummy.global_position = Vector3(spot.x, player.global_position.y, spot.z)
	await frames(3)
	dummy.set_process(false)
	dummy.set_physics_process(false)
	dummy.global_position = Vector3(spot.x, player.global_position.y, spot.z)
	dummy.reset_physics_interpolation()
	player.pitch = atan2((dummy.global_position.y + 1.2) - player.aim_origin().y, dist)
	await frames(3)
	var hp: int = dummy.health.health
	player.weapons.fire()
	await frames(2)
	check("shot along the crosshair hits", dummy.health.health < hp, "%d -> %d" % [hp, dummy.health.health])
	check("avatar holds the gun", player._avatar_gun != null and player._avatar_gun.visible)
	Input.action_release("secondary_action")

	# Interaction from third person: the trace starts at the head plane.
	var inter: Interactor = cam.get_node("Interactor")
	check("interactor starts at the head plane", inter.position.z < -1.0, "%.2f" % inter.position.z)

	# V switches to first person and back.
	var ev := InputEventAction.new()
	ev.action = "toggle_view"
	ev.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._unhandled_input(ev)
	await frames(3)
	check("first person: camera at the eyes", not player.third_person and cam.global_position.distance_to(player.head.global_position) < 0.2)
	check("first person: avatar hidden, viewmodel shown", not player.avatar.visible and player.weapons.visible)
	player._unhandled_input(ev)
	await frames(3)
	check("back to third person", player.third_person and player.avatar.visible)

	print("THIRD PERSON TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
