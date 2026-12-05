extends SceneTree
## Dev tool: photographs Red Creek from free camera spots (needs a window, not --headless).
##   Godot_console.exe --path . --script res://tools/red_creek_shots.gd -- <out_dir> <shots.json> [prisoner]
## shots.json: [{"name": "bar", "pos": [x, y, z], "look": [x, y, z], "fov": 70, "blow": "SilverMine/Barricade",
##   "smash": "Saloon/Interior/Lamp0", "wait": 0.2}]  (smash: call smash(null) on it; wait: seconds before the picture)
## Store art: "hour": 18.2 sets the time of day; "title": "BOUNTY" (+ "line") puts the logo text on;
## "accept": "card_shark" takes a poster first (its gang at the hideout); "noplayer": true hides you.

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
	var layer := CanvasLayer.new()  # store art: the logo
	main.add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(box)
	var logo := _label(Color(1.0, 0.86, 0.55))
	var tag := _label(Color(0.96, 0.93, 0.86))
	box.add_child(logo)
	box.add_child(tag)
	await create_timer(1.5).timeout
	for s: Dictionary in shots:
		if s.has("hour"):
			var cycle := get_first_node_in_group("day_night")
			if cycle:
				cycle.set("hour", float(s.hour))
		if s.has("accept"):
			root.get_node("Bounties").set("travel_chance", 0.0)
			root.get_node("Bounties").call("accept", s.accept)
			await create_timer(1.0).timeout
		(main.get_node("Player") as Node3D).visible = not s.get("noplayer", false)
		var h: float = root.get_visible_rect().size.y
		logo.text = s.get("title", "")
		tag.text = s.get("line", "")
		logo.add_theme_font_size_override("font_size", int(h * float(s.get("title_size", 0.22))))
		tag.add_theme_font_size_override("font_size", int(h * 0.06))
		logo.add_theme_constant_override("outline_size", int(h * 0.025))
		tag.add_theme_constant_override("outline_size", int(h * 0.012))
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


func _label(color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	return l
