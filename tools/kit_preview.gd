extends SceneTree
## Dev tool: photographs kit models side by side (front, side, top) for art review.
##   Godot_console.exe --path . --script res://tools/kit_preview.gd -- <out dir> clutter/hat_a clutter/hat_b ...
## A small red block marks +z (the way an NPC faces) next to each model.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var paths := args.slice(1)
	get_root().size = Vector2i(1200, 600)
	var world := Node3D.new()
	get_root().add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.75, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.8
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	world.add_child(sun)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(1, 0.1, 0.1)
	var span := 0.0
	for i in paths.size():
		var n := (load("res://assets/models/wild_west/%s.fbx" % paths[i]) as PackedScene).instantiate() as Node3D
		n.position = Vector3(i * 0.9, 0, 0)
		world.add_child(n)
		var mark := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 0.12)
		mark.mesh = bm
		mark.material_override = red
		mark.position = Vector3(i * 0.9, 0.02, 0.38)
		world.add_child(mark)
		span = i * 0.9
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var mid := span / 2.0
	for shot in [["front", Vector3(mid, 0.35, 2.2), Vector3(mid, 0.1, 0)], ["side", Vector3(mid + 2.4, 0.4, 0.01), Vector3(mid, 0.1, 0)],
			["top", Vector3(mid, 2.4, 0.01), Vector3(mid, 0, 0)], ["three_quarter", Vector3(mid - 1.2, 1.0, 1.8), Vector3(mid, 0.1, 0)]]:
		cam.position = shot[1]
		cam.look_at(shot[2])
		cam.fov = 45.0
		for k in 6:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/kit_%s.png" % [out, shot[0]])
		print("shot ", shot[0])
	quit()
