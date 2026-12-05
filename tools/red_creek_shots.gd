extends SceneTree
## Dev tool: photographs Red Creek from free camera spots (needs a window, not --headless).
##   Godot_console.exe --path . --script res://tools/red_creek_shots.gd -- <out_dir> <shots.json> [prisoner]
## shots.json: [{"name": "bar", "pos": [x, y, z], "look": [x, y, z], "fov": 70, "blow": "SilverMine/Barricade",
##   "smash": "Saloon/Interior/Lamp0", "wait": 0.2}]  (smash: call smash(null) on it; wait: seconds before the picture)

func _initialize() -> void:
	root.get_node("WorldEvents").enabled = false
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	root.add_child(main)
	var hud := main.find_children("*", "CanvasLayer", false, false)
	for h in hud:
		(h as CanvasLayer).visible = false
	if "prisoner" in args:  # someone in the sheriff's cell
		main.get_node("World").jail_prisoner("Calico Jack")
	var cam := Camera3D.new()
	main.add_child(cam)
	await create_timer(1.5).timeout
	for s: Dictionary in shots:
		if s.has("blow"):  # "SilverMine/Barricade": blown before the picture
			var bar: Node3D = main.get_node("World/" + s.blow)
			bar.call("blow", bar.global_position + Vector3(0, 1, 0))  # by name: tools can't name game classes
		if s.has("smash"):
			main.get_node("World/" + s.smash).call("smash", null)
		if s.has("wait"):
			await create_timer(float(s.wait)).timeout
		cam.position = Vector3(s.pos[0], s.pos[1], s.pos[2])
		cam.look_at(Vector3(s.look[0], s.look[1], s.look[2]))
		cam.fov = s.get("fov", 70.0)
		cam.current = true
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], s.name])
		print("saved ", s.name)
	quit()
