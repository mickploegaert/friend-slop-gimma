extends Node
## Frame cost of Red Creek (docs/LAUNCH_PLAN.md §2): a quiet town, a bank robbery
## and a trail ambush, measured headless (scripts + physics; no GPU). Fails when
## a phase averages over the budget, or the scene grows past the node budget.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- perf_test

const BUDGET_MS := 4.0  ## script work per frame (uncapped average) - a 60 fps frame has 16.7
const HITCH_MS := 35.0  ## starting an event (spawning its people) in one frame
const LOAD_BUDGET_MS := 6000
const NODE_BUDGET := 9000
const PHASE_SECS := 5.0

const PINE := RedCreekTown.PINE_RIDGE

var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0  # headless can't draw, so Godot naps 6.9 ms a frame: no nap, measure the work
	var t0 := Time.get_ticks_msec()
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await get_tree().process_frame
	var load_ms := Time.get_ticks_msec() - t0
	check("Red Creek loads in under %d s" % (LOAD_BUDGET_MS / 1000), load_ms < LOAD_BUDGET_MS, "%d ms" % load_ms)
	await secs(2.0)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var town: Node = main.get_node("World")
	print("nodes: %d, NPCs %d, instanced scenery: %s" % [nodes, get_tree().get_nodes_in_group("npcs").size(), SceneryInstancer.last_stats])
	check("scene stays under %d nodes" % NODE_BUDGET, nodes < NODE_BUDGET, str(nodes))

	if DisplayServer.get_name() != "headless":  # windowed run: what the GPU is asked to draw
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		await render_stats(main)
		if "render_only" in OS.get_cmdline_user_args():
			get_tree().quit(failures)
			return
	player.global_position = Vector3(-10, 0.3, 6)
	player.reset_physics_interpolation()
	await phase("quiet town")
	var t_rb := Time.get_ticks_usec()
	var rb: WorldEvent = WorldEvents.start("robbery", 22)
	var rb_ms := (Time.get_ticks_usec() - t_rb) / 1000.0
	check("bank robbery starts without a long hitch", rb != null and rb_ms < HITCH_MS, "%.1f ms" % rb_ms)
	await phase("bank robbery")
	WorldEvents.reset()
	player.global_position = Vector3(20, 0.3, 95)
	player.reset_physics_interpolation()
	await frames(2)
	var t_am := Time.get_ticks_usec()
	var am: WorldEvent = WorldEvents.start("ambush", 21)
	var am_ms := (Time.get_ticks_usec() - t_am) / 1000.0
	check("ambush starts without a long hitch", am != null and am_ms < HITCH_MS, "%.1f ms" % am_ms)
	await phase("trail ambush")
	if "breakdown" in OS.get_cmdline_user_args():  # where the time goes: switch parts off one by one
		player.set_meta("god", true)
		for part in ["", "npcs", "npc_physics", "horses", "player", "hud", "world", "autoloads", ""]:
			var off := _nodes_of(part, main)
			for n in off:
				if part == "npc_physics":
					n.set_physics_process(false)
				else:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			await phase("  without %s (%d nodes)" % [part, off.size()] if part else "  everything", 3.0, player)
			for n in off:
				if part == "npc_physics":
					n.set_physics_process(true)
				else:
					n.process_mode = Node.PROCESS_MODE_INHERIT
	WorldEvents.reset()

	print("PERF TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


## Wall-clock frame time over a phase (uncapped, so it's the main thread's real
## cost), plus the slowest frame. Performance.TIME_PROCESS only reports the worst
## frame of each second, so it's printed as the spike figure.
func phase(label: String, seconds := PHASE_SECS, keep_alive: Node = null) -> void:
	await frames(5)
	var n := 0
	var worst := 0.0
	var spikes := 0.0
	var phys := 0.0
	var t_start := Time.get_ticks_usec()
	var last := t_start
	var end := t_start + int(seconds * 1000000.0)
	while last < end:
		await get_tree().process_frame
		if keep_alive:
			keep_alive.health.health = keep_alive.health.max_health
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		spikes += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		n += 1
	var avg := (last - t_start) / 1000.0 / maxf(1, n)
	check("%s: %.2f ms/frame, %.0f fps (worst frame %.1f ms; per-second worst: process %.1f, physics %.1f)" % [label, avg, 1000.0 / avg, worst,
		spikes / maxf(1, n), phys / maxf(1, n)], avg < BUDGET_MS)


## Draw calls / objects from a few spots (needs a window: run without --headless).
func render_stats(main: Node) -> void:
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.current = true
	cam.far = 600.0
	for spot in [["main street", Vector3(0, 1.7, 14), Vector3(0, 1.5, -20)], ["desert, town behind", Vector3(60, 1.7, 60), Vector3(0, 1, 0)],
			["desert, outwards", Vector3(40, 1.7, 40), Vector3(200, 1, 200)], ["Pine Ridge", PINE + Vector3(50, 6, 0), PINE],
			["overview", Vector3(0, 120, 160), Vector3(0, 0, 0)]]:
		cam.position = spot[1]
		cam.look_at(spot[2])
		await frames(10)
		var t := Time.get_ticks_usec()
		await frames(30)
		var ms := (Time.get_ticks_usec() - t) / 30000.0
		print("RENDER %-20s draw calls %5d  objects %5d  primitives %7d  %.1f ms/frame" % [spot[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms])
	# what each graphics preset costs, on main street (Settings, pause menu)
	cam.position = Vector3(0, 1.7, 14)
	cam.look_at(Vector3(0, 1.5, -20))
	for q in Settings.QUALITIES:
		Settings.quality = q
		Settings._apply_graphics()
		await frames(10)
		var t2 := Time.get_ticks_usec()
		await frames(30)
		print("RENDER preset %-13s %.1f ms/frame (draw calls %d, primitives %d)" % [q, (Time.get_ticks_usec() - t2) / 30000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	Settings.load_settings()
	Settings._apply_graphics()
	cam.queue_free()
	(main.get_node("Player/Head/Camera3D") as Camera3D).current = true


func _nodes_of(part: String, main: Node) -> Array:
	match part:
		"npcs":
			return get_tree().get_nodes_in_group("npcs")
		"horses":
			return main.find_children("*", "Horse", true, false)
		"player":
			return [main.get_node("Player")]
		"hud":
			return main.get_children().filter(func(c: Node) -> bool: return c is CanvasLayer)
		"world":
			return [main.get_node("World")]
		"npc_physics":
			return get_tree().get_nodes_in_group("npcs")
		"autoloads":
			return get_tree().root.get_children().filter(func(c: Node) -> bool: return c != main and c != self)
	return []


func count(root: Node, child: String) -> int:
	var c := root.get_node_or_null(child)
	return 0 if c == null else c.find_children("*", "", true, false).size()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
