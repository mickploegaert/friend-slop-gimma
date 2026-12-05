extends SceneTree
## Photographs a line-up of NPCs (one per role, plus variants) for art review:
##   Godot_console.exe --path . --script res://tools/npc_lineup.gd -- <out dir> [western]

const WEST := ["resident", "resident", "merchant_friendly", "merchant_shady", "police", "criminal", "criminal", "resident", "merchant_friendly", "resident", "police", "criminal", "merchant_shady"]
const PROFILES := ["resident", "resident", "resident", "tourist", "tourist", "merchant_friendly", "merchant_shady",
	"casino_staff", "casino_staff", "guard", "police", "criminal", "islander_strange"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var west := OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "western"
	NpcModel.western = west
	get_root().size = Vector2i(1600, 900)
	var world := Node3D.new()
	get_root().add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.75, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 20)
	floor.mesh = pm
	world.add_child(floor)
	var scene: PackedScene = load("res://npcs/npc.tscn")
	for i in PROFILES.size():
		var n: Node3D = scene.instantiate()
		n.set("profile", WesternBarks.profile(WEST[i % WEST.size()]) if west else load("res://data/npcs/%s.tres" % PROFILES[i]))
		n.set("npc_name", "Lineup%d" % i)
		if i == 8:
			n.set("outfit", "dealer")
		n.position = Vector3((i - PROFILES.size() / 2.0) * 0.75, 0, 0)
		world.add_child(n)
		n.set_process(false)
		n.set_physics_process(false)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	for shot in [["lineup_full", Vector3(0, 1.3, 7.5), Vector3(0, 1.0, 0), 60.0], ["lineup_heads_l", Vector3(-2.6, 1.72, 2.2), Vector3(-2.6, 1.62, 0), 50.0],
			["lineup_heads_r", Vector3(2.0, 1.72, 2.2), Vector3(2.0, 1.62, 0), 50.0]]:
		cam.position = shot[1]
		cam.look_at(shot[2])
		cam.fov = shot[3]
		for k in 8:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%s%s.png" % [out, shot[0], "_west" if west else ""])
		print("shot ", shot[0])
	quit()
