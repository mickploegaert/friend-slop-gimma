extends Node
## See tools/screenshot.gd.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var shots: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	get_window().size = Vector2i(1600, 900)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	var player := main.get_node("Player")
	player.set("controls_enabled", false)
	var hud := main.get_node_or_null("HUD")
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	for s: Dictionary in shots:
		if s.has("hour"):
			var cyc := get_tree().get_first_node_in_group("day_night")
			if cyc == null:
				cyc = main.find_child("DayNightCycle", true, false)
			if cyc and cyc.has_method("set_hour"):
				cyc.set_hour(float(s.hour))
			elif cyc:
				cyc.set("hour", float(s.hour))
		for path: String in s.get("hide", []):  # e.g. "HouseCoral/Roof": isolate a part
			var hn := main.find_child(path.get_slice("/", 0), true, false)
			if hn and hn.has_node(path.get_slice("/", 1)):
				(hn.get_node(path.get_slice("/", 1)) as Node3D).visible = false
		if s.has("player"):
			var pp: Array = s.player
			player.global_position = Vector3(pp[0], pp[1], pp[2])
			player.rotation.y = float(s.get("yaw", 0.0))
			player.set("pitch", float(s.get("pitch", 0.0)))
			player.set("controls_enabled", true)
			cam.current = false
			if hud:
				hud.set("visible", true)
			if s.has("weapon"):
				var wh := player.find_child("WeaponHolder", true, false)
				var it := ItemData.find(s.weapon)
				var inv := get_tree().root.get_node("PlayerInventory")
				if inv.count(it) == 0:
					inv.add_item(it, 1)
				var wd := WeaponData.for_item(it)
				if wd.ammo and inv.count(wd.ammo) < 3:
					inv.add_item(wd.ammo, 3)
				if not s.get("first", false):
					wh._seen[s.weapon] = true  # no show-off draw unless asked
				wh.equip(wd)
				wh.magazines[s.weapon] = int(s.get("loaded", 5))
			if s.has("action"):
				Input.action_press(s.action)
			await _frames(int(s.get("frames", 30)))
			if s.has("action"):
				Input.action_release(s.action)
		elif s.has("sit"):
			var table := main.get_node(s.sit)
			var seat: CasinoSeat = table.get_node("Game")
			seat.sit()
			seat.speed = 50.0
			await _frames(60)
			if s.has("do"):
				for d in s.do:
					var target: Object = seat
					var m: String = d[0]
					if m.begins_with("game."):  # e.g. ["game.stack_shoe", [...]]
						target = seat.get("game")
						m = m.substr(5)
					target.callv(m, d.slice(1))
					await _frames(int(s.get("step_frames", 20)))
			await _frames(int(s.get("frames", 60)))
		else:
			if hud:
				hud.set("visible", false)
			var p: Array = s.pos
			var l: Array = s.look
			cam.fov = float(s.get("fov", 70))
			cam.global_position = Vector3(p[0], p[1], p[2])
			cam.look_at(Vector3(l[0], l[1], l[2]))
			cam.current = true
			await _frames(int(s.get("frames", 20)))
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, s.name])
		print("shot ", s.name)
		if s.has("sit"):
			var seat2: CasinoSeat = main.get_node(s.sit).get_node("Game")
			seat2.busy = false
			seat2.stand_up()
			await _frames(30)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
