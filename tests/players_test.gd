extends Node
## BOUNTY Phase 1 foundations: Players registry, PlayerInput, Combat rules,
## NPC ids and audio zones, in the real main scene with a second player added.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- players_test

var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	var p1: CharacterBody3D = main.get_node("Player")
	await frames(10)

	# Registry with one player.
	check("local player is the main scene's player", Players.local() == p1)
	check("one player", Players.all().size() == 1)
	check("is_player", Players.is_player(p1) and not Players.is_player(main) and not Players.is_player(null))
	check("old NpcDirector.player() still works", NpcDirector.player() == p1)
	check("player has a PlayerInput", PlayerInput.of(p1) != null and p1.input == PlayerInput.of(p1))

	# A second (remote, co-op style) player: not local, reads no input.
	var p2: CharacterBody3D = load("res://player/player.tscn").instantiate()
	p2.get_node("PlayerInput").is_local = false
	p2.get_node("Head/Camera3D").current = false
	main.add_child(p2)
	p2.global_position = p1.global_position + Vector3(30, 0, 0)
	await frames(4)
	check("two players", Players.all().size() == 2)
	check("local stays the first player", Players.local() == p1)
	check("nearest player", Players.nearest(p2.global_position + Vector3(1, 0, 0)) == p2 and Players.nearest(p1.global_position) == p1)
	check("distance to nearest", absf(Players.distance_to_nearest(p1.global_position + Vector3(0, 0, 4)) - 4.0) < 0.01)
	Input.action_press("move_forward")
	await frames(3)
	check("remote player ignores this machine's keys", p2.get_move_input() == Vector2.ZERO and p1.get_move_input() != Vector2.ZERO)
	Input.action_release("move_forward")

	# Combat: no friendly fire without PvP, NPCs can always be hurt.
	var hp: int = p2.health.health
	check("no PvP damage by default", Combat.hit(p2, 10, {"source": p1}) == 0 and p2.health.health == hp)
	Combat.pvp_enabled = true
	check("PvP damage when enabled", Combat.hit(p2, 10, {"source": p1}) == 10)
	Combat.pvp_enabled = false
	check("self damage always counts", Combat.hit(p1, 5, {"source": p1}) == 5)
	var manny: Node3D = NpcDirector.find_npc("Manny")
	check("NPC found by npc_id", manny != null and manny.npc_id == "Manny")
	if manny:
		var mhp: int = manny.health.health
		check("players hurt NPCs", Combat.hit(manny, 7, {"source": p1}) == 7 and manny.health.health == mhp - 7)
	check("unknown npc_id is null", NpcDirector.find_npc("nobody_here") == null)
	check("hitting a non-target does nothing", Combat.hit(main, 10) == 0)

	# Audio zones replace the hard-coded casino/beach coordinates.
	check("casino zone", AudioDirector.in_casino(Vector3(0, 1, -21)) and not AudioDirector.in_casino(Vector3(0, 1, 10)))
	var sand := AudioZone.at(get_tree(), Vector3(0, 0.5, 20), "footstep")
	check("beach footsteps are sand", sand != null and sand.footstep == "sand")
	var carpet := AudioZone.at(get_tree(), Vector3(0, 0.5, -21), "footstep")
	check("casino footsteps are carpet", carpet != null and carpet.footstep == "carpet")
	check("street has no zone", AudioZone.at(get_tree(), Vector3(-30, 0.5, -6), "footstep") == null)

	# Removing a player.
	p2.queue_free()
	await frames(2)
	check("player removed", Players.all().size() == 1 and Players.local() == p1)

	print("PLAYERS TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
