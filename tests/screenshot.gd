extends Node
## Visual check, not a pass/fail test: loads Red Creek in a real window and saves
## screenshots from a few spots. Needs a GPU, so run it WITHOUT --headless:
##   Godot_console.exe --path . --script res://tests/run.gd -- screenshot <out_dir> [ui]

const SHOTS_ALL := [
	# name, player position, yaw, pitch, third person
	["street_east", Vector3(-40, 0.2, 0), -PI / 2, -0.05, true],
	["street_west", Vector3(36, 0.2, 1), PI / 2, -0.05, true],
	["saloon_front", Vector3(0, 0.2, 4), 0.0, 0.05, true],
	["saloon_inside", Vector3(0, 0.2, -9.5), 0.0, -0.2, false],
	["camp", Vector3(-55, 0.2, 14), 2.28, -0.1, true],
	["station", Vector3(0, 0.2, -36), 0.0, 0.0, true],
	["outlaw_camp", Vector3(85, 0.2, -75), -PI / 4, -0.1, true],
	["silver_mine", Vector3(-129.5, 0.2, -92), 0.4, 0.05, true],
	["ranch", Vector3(-30, 0.2, 112), PI, 0.0, true],
	["trail_west", Vector3(-45, 0.2, 2), 2.6, -0.1, true],
	["canyon", Vector3(128, 0.2, 40), -PI / 2, 0.05, true],
	["pine_ridge", Vector3(-160, 0.2, 10), PI / 2, 0.1, true],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[1] if args.size() > 1 else OS.get_user_data_dir()
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await get_tree().create_timer(1.0).timeout
	for shot in (SHOTS_ALL.slice(0, 1) if "ui" in args else SHOTS_ALL):
		player.third_person = shot[4]
		player.global_position = shot[1]
		player.rotation.y = shot[2]
		player.pitch = shot[3]
		player.reset_physics_interpolation()
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path: String = out.path_join("%s.png" % shot[0])
		img.save_png(path)
		print("saved ", path)
	if "ui" in args:  # the pause menu and the settings window
		GameManager.set_paused(true)
		var pause: PauseMenu = get_tree().get_first_node_in_group("hud").get_node("PauseOverlay/PauseMenu")
		pause._controls.visible = true
		await _ui_shot(out, "ui_pause")
		pause._controls.visible = false
		var win := pause.open_settings()
		await _ui_shot(out, "ui_settings")
		win.show_page("keys")
		await _ui_shot(out, "ui_keys")
	get_tree().quit(0)


func _ui_shot(out: String, name: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("saved ", name)
