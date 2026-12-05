extends Node
## NPC behaviour: routines, navigation, reactions, personalities, performance.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- npc_test

const P := Vector3(0, 0.05, 10)  # promenade near spawn

var failures := 0
var main: Node
var player: CharacterBody3D
var npcs: Node
var cycle: Node


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	npcs = main.get_node("World/Npcs")
	cycle = get_tree().get_first_node_in_group("day_night")
	player.health.max_health = 100000  # survive the police while testing
	player.health.revive()
	await secs(0.5)
	test_setup()
	await test_navigation()
	await test_routines()
	await test_player_reactions()
	await test_gunshot_reactions()
	await test_criminal()
	await test_aiming()
	await test_performance()
	print("NPC TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func npc(name: String) -> Node:
	return npcs.get_node(name)


func test_setup() -> void:
	var all := get_tree().get_nodes_in_group("npcs")
	check("%d NPCs in Palm Bay" % all.size(), all.size() >= 20)
	var roles := {}
	for n in all:
		roles[n.profile.role] = true
	check("all 7 NPC types present", roles.size() == 7, str(roles.keys()))
	check("personalities differ", npc("Pepe").profile.bravery > 0.9 and npc("Tourist1").profile.bravery < 0.3
		and npc("Manny").profile.aggressive and npc("Police1").profile.responder and npc("DonRamon").profile.calls_help)
	check("random names from profile", npc("Tourist1").npc_name in npc("Tourist1").profile.names)
	check("vendor NPC keeps its shop", Interactable.find_on(npc("DonRamon")) is ShopCounter)


func test_navigation() -> void:
	var map: RID = player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, Vector3(0, 0, 8), Vector3(-20, -0.3, 20), true)
	check("navmesh path promenade -> beach", path.size() >= 2 and path[-1].distance_to(Vector3(-20, -0.3, 20)) < 1.5, str(path.size()))
	path = NavigationServer3D.map_get_path(map, Vector3(0, 0, -6), Vector3(0, 0.1, -20), true)
	check("navmesh path into the casino", path.size() >= 2 and path[-1].distance_to(Vector3(0, 0.1, -20)) < 1.0, str(path[-1] if path.size() else "none"))
	var t: Node = npc("Tourist1")
	t.global_position = Vector3(-10, 0.05, 11)
	var start: Vector3 = t.global_position
	t.move_to(Vector3(-20, 0.05, 11))
	await secs(9.0)
	check("NPC walks a nav path (NavigationAgent3D)", t.global_position.distance_to(start) > 4.0, str(t.global_position))


func test_routines() -> void:
	var tour: NpcProfile = npc("Tourist1").profile
	check("tourist: beach in the morning, promenade after lunch", tour.step_at(10.0).place == "beach" and tour.step_at(15.0).place == "promenade")
	check("tourist: casino at night", tour.step_at(21.0).place == "casino_floor")
	check("tourist: hotel at 3:00 (wraps midnight)", tour.step_at(3.0).place == "hotel" and tour.step_at(1.0).place == "casino_floor")
	cycle.hour = 10.0
	var t: Node = npc("Tourist2")
	await secs(1.0)
	var a: Vector3 = t.global_position
	var moved := 0.0
	for i in 70:  # walk there, then wander = walk, pause 2-7 s, walk
		await secs(0.5)
		moved = maxf(moved, t.global_position.distance_to(a))
		if i >= 30 and t.global_position.z > 14.0:
			break
	check("tourist wanders the beach", moved > 1.5 and t.global_position.z > 14.0, "%.1f m %s" % [moved, t.global_position])
	var r: Node = npc("Resident3")
	r.global_position = r.home
	cycle.hour = 23.5
	await secs(2.0)
	check("resident goes home and disappears at night", not r.visible and r.collision_layer == 0)
	cycle.hour = 8.0
	await secs(1.0)
	check("comes back in the morning", r.visible and r.collision_layer != 0)
	var topo: Node = npc("ElTopo")
	var spot: Vector3 = topo.global_position
	await secs(3.0)
	check("vendor stays at his spot", topo.global_position.distance_to(spot) < 0.5)
	check("guards patrol the entrance", npc("Guard1").current_step().activity == RoutineStep.Activity.PATROL)
	cycle.hour = 16.0


func test_player_reactions() -> void:
	var t: Node = npc("Tourist1")
	calm(t)
	t.global_position = P + Vector3(2, 0, 0)
	t._greet_at = -100.0
	t.profile.greet_chance = 1.0
	player.global_position = P
	await secs(1.0)
	check("tourist greets the player", t.last_bark in t.profile.lines_greet, t.last_bark)
	var line: String = t.dialogue_line()
	check("dialogue from personality", line in t.profile.lines_talk and t.state == "talk", line)
	await secs(5.5)
	check("conversation ends, back to routine", t.state == "routine")
	var ramon: Node = npc("DonRamon")
	check("grumpy shopkeeper is grumpy", "korting" in " ".join(ramon.profile.lines_talk))
	check("corrupt croupier offers 'tips'", "$50" in " ".join(load("res://data/npcs/casino_corrupt.tres").lines_talk))


func test_gunshot_reactions() -> void:
	var tourist: Node = npc("Tourist1")
	var pepe: Node = npc("Pepe")
	var res: Node = npc("Resident2")
	for n in [tourist, pepe, res]:
		calm(n)
	tourist.global_position = P + Vector3(4, 0, 0)
	pepe.global_position = P + Vector3(-4, 0, 1)
	res.global_position = P + Vector3(0, 0, 4)
	player.global_position = P
	var helped := []
	NpcDirector.help_requested.connect(func(c: Node3D, _p: Vector3, _t: Node3D) -> void: helped.append(c))
	await secs(0.5)
	NpcDirector.report("gunshot", P, player, 35.0)
	await secs(0.3)
	check("tourist flees from gunshot", tourist.state == "flee")
	check("strange islander doesn't care", pepe.state == "routine" and pepe.last_bark in pepe.profile.lines_calm, pepe.last_bark)
	check("resident grabs the phone", res.state == "call_help" and res.pose == "phone")
	check("guards nearby engage the shooter", npc("Guard1").state == "attack" and npc("Guard1").threat == player)
	await secs(2.5)
	check("help was called", res in helped and res.state == "flee")
	var police := [npc("Police1"), npc("Police2")]
	check("police respond to the call", police.any(func(p: Node) -> bool: return p.state in ["respond", "attack"]))
	check("tourist ran away", tourist.global_position.distance_to(P) > 6.0, str(tourist.global_position.distance_to(P)))
	var hp: int = player.health.health
	await secs(6.0)
	check("guards/police shoot the player", player.health.health < hp, str(hp - player.health.health))
	for n in get_tree().get_nodes_in_group("npcs"):
		if n != tourist:
			calm(n)  # stop the shooting: every shot re-scares the tourist
	await secs(0.5)
	tourist._calm_at = 0.0
	await secs(4.5)
	check("fleeing NPC calms down later", tourist.state == "routine")
	for n in get_tree().get_nodes_in_group("npcs"):
		calm(n)


func test_criminal() -> void:
	var manny: Node = npc("Manny")
	calm(manny)
	manny.global_position = Vector3(-28, 0.05, -28.8)  # his back alley
	player.global_position = Vector3(-26.3, 0.05, -28.8)
	var hp: int = player.health.health
	await crowd(manny, 2.2)
	check("criminal warns when crowded", manny.last_bark in manny.profile.lines_angry, manny.last_bark)
	await crowd(manny, 4.0)
	check("criminal attacks after a while", manny.state == "attack")
	var lowest: int = hp
	for i in 60:  # lowest seen: health regenerates between hits
		await secs(0.1)
		lowest = mini(lowest, player.health.health)
		if lowest < hp:
			break
	check("criminal hits the player", lowest < hp, "%d -> %d, %s d=%.2f" % [hp, lowest, manny.state, manny.global_position.distance_to(player.global_position)])
	player.global_position = Vector3(0, 0.05, 10)  # walk away
	await secs(1.0)
	calm(manny)


func test_aiming() -> void:
	var inv: Inventory = get_tree().root.get_node("PlayerInventory")
	inv.add_item(load("res://data/items/pistol.tres"), 1)
	player.weapons.equip(WeaponData.for_item(load("res://data/items/pistol.tres")))
	var res: Node = npc("Resident1")
	var cop: Node = npc("Police1")
	for n in [res, cop]:
		calm(n)
		n.set_physics_process(false)  # hold still for aiming
	res.global_position = Vector3(30, 0.05, 0)
	player.global_position = Vector3(34, 0.05, 0)
	await aim_at(res)
	await secs(0.6)
	check("pointing a gun scares a civilian", res.state in ["cower", "flee", "call_help"])
	cop.global_position = Vector3(30, 0.05, 2)
	cop._aim_warned_at = -100.0  # aiming at the civilian next to him may already have counted as his warning
	calm(cop)
	await aim_at(cop)
	await secs(0.6)
	check("pointing at police: first a warning", cop.state != "attack" and cop.last_bark in cop.profile.lines_weapon, cop.last_bark)
	for n in [res, cop]:
		n.set_physics_process(true)
		calm(n)
	player.weapons.equip(null)


func test_performance() -> void:
	player.global_position = Vector3(62, 0.05, 2.9)  # east end: casino staff (stationary) are > 50 m away
	var all := get_tree().get_nodes_in_group("npcs")
	var before := {}
	var was_far := {}
	for n in all:
		before[n] = n.thinks
		was_far[n] = n.far
	await secs(4.0)
	var near_rate := 0.0
	var far_rate := 0.0
	var near_n := 0
	var far_n := 0
	for n in all:
		if not n.is_processing():
			continue
		var rate: float = (n.thinks - before[n]) / 4.0
		if n.far != was_far[n]:
			continue  # switched mode during the window
		if n.far:
			far_rate += rate
			far_n += 1
		else:
			near_rate += rate
			near_n += 1
	check("near NPCs think ~4x/s, not per frame (%.1f)" % (near_rate / maxi(near_n, 1)), near_n > 0 and near_rate / near_n <= 4.6)
	check("far NPCs think ~1x/s (%.1f, %d far)" % [far_rate / maxi(far_n, 1), far_n], far_n > 0 and far_rate / far_n <= 1.3)
	print("process time %.2f ms, physics %.2f ms with %d NPCs" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, all.size()])


# ---------------------------------------------------------------- helpers

func calm(n: Node) -> void:
	if n.is_dead():
		n.respawn()
	n.threat = null
	n.help_called = false
	n._calm_at = 0.0
	n.set_behavior("routine")
	n.stop()


func aim_at(n: Node3D) -> void:
	var d := (n.global_position + Vector3(0, 1.2, 0)) - (player.global_position + Vector3(0, 1.62, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	player.reset_physics_interpolation()
	for i in 3:
		await get_tree().physics_frame


## Stays 1.7 m from an NPC (who may walk his routine) for s seconds.
func crowd(n: Node3D, s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < end and n.state == "routine":
		player.global_position = n.global_position + Vector3(1.7, 0, 0)
		await get_tree().physics_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
