extends Node
## Settings (autoload) and the pause menu: graphics presets reach the sun, the
## environment and the viewport; volumes reach the buses; mouse and FOV reach
## the player; keys rebind (and clash, and reset); everything survives a
## reload; Esc → Settings opens the window.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- settings_test

const TEST_FILE := "user://settings_test.cfg"

var failures := 0


func _ready() -> void:
	Settings.path = TEST_FILE  # never touch the player's own settings
	Settings.reset()
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: Node = main.get_node("Player")
	await secs(1.0)
	var sun: DirectionalLight3D = main.find_children("*", "DirectionalLight3D", true, false)[0]
	var env: Environment = (main.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment

	# Graphics presets
	check("high is the look as designed", Settings.quality == "high" and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		and is_equal_approx(sun.directional_shadow_max_distance, 120.0) and env.ssao_enabled)
	Settings.set_quality("low")
	check("low: one short shadow cascade, no SSAO/MSAA, FSR at 77%", sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
		and sun.directional_shadow_max_distance <= 50.0 and not env.ssao_enabled and get_viewport().msaa_3d == Viewport.MSAA_DISABLED
		and get_viewport().scaling_3d_scale < 0.8, "%s %s" % [sun.directional_shadow_max_distance, get_viewport().scaling_3d_scale])
	Settings.set_quality("medium")
	check("medium: two cascades to 80 m", sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		and is_equal_approx(sun.directional_shadow_max_distance, 80.0) and not env.ssao_enabled)
	var late := DirectionalLight3D.new()  # a world loaded later picks the preset up too
	late.shadow_enabled = true
	main.add_child(late)
	await frames(2)
	check("a new sun gets the preset", late.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	late.queue_free()
	Settings.set_quality("bogus")
	check("unknown preset ignored", Settings.quality == "medium")
	Settings.set_quality("high")
	check("back to high", sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and is_equal_approx(sun.directional_shadow_max_distance, 120.0)
		and env.ssao_enabled and is_equal_approx(get_viewport().scaling_3d_scale, 1.0))

	# Sound, mouse, field of view
	Settings.set_volume("Music", 0.5)
	var music := AudioServer.get_bus_index("Music")
	check("music at half", absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.5)) < 0.1 and not AudioServer.is_bus_mute(music))
	Settings.set_volume("Music", 0.0)
	check("music off mutes the bus", AudioServer.is_bus_mute(music))
	Settings.set_mouse_sensitivity(0.3)
	Settings.set_fov(95.0)
	check("mouse and FOV reach the player", is_equal_approx(player.mouse_sensitivity, 0.3) and is_equal_approx(player.fov, 95.0))
	Settings.set_fov(500.0)
	check("FOV is clamped", Settings.fov <= 110.0)

	# Rebinding keys
	var pad_events := InputMap.action_get_events("jump").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton).size()
	var clash := Settings.rebind("map", key(KEY_N))
	check("map rebound to N", PauseMenu.key_name("map") == "N" and InputMap.event_is_action(key(KEY_N), "map")
		and not InputMap.event_is_action(key(KEY_M), "map") and clash.is_empty(), PauseMenu.key_name("map"))
	clash = Settings.rebind("journal", key(KEY_N))
	check("a clash is reported", clash.size() == 1 and clash[0] == "map", str(clash))
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_XBUTTON1
	mouse.pressed = true
	Settings.rebind("jump", mouse)
	check("jump on a mouse side button", InputMap.event_is_action(mouse, "jump") and PauseMenu.key_name("jump") == "Mouse 8"
		and InputMap.action_get_events("jump").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton).size() == pad_events, PauseMenu.key_name("jump"))
	Settings.rebind("move_forward", key(KEY_Z))
	Settings.rebind("move_left", key(KEY_Q))
	check("walking keys read ZQSD", PauseMenu.key_name("move_forward") == "ZQSD", PauseMenu.key_name("move_forward"))

	# Saved and loaded back
	var again: Node = (load("res://systems/core/settings.gd") as GDScript).new()
	again.path = TEST_FILE
	again.load_settings()
	check("settings survive a restart", is_equal_approx(again.volume["Music"], 0.0) and is_equal_approx(again.mouse_sensitivity, 0.3)
		and again.quality == "high" and is_equal_approx(again.fov, 110.0))
	check("keys survive a restart", again.bindings.get("map") == "key:%d" % KEY_N and again.bindings.get("jump") == "mouse:%d" % MOUSE_BUTTON_XBUTTON1)
	again.free()
	Settings.reset_bindings()
	check("reset keys", PauseMenu.key_name("map") == "M" and PauseMenu.key_name("move_forward") == "WASD" and Settings.bindings.is_empty())

	# The pause menu
	GameManager.set_paused(true)
	await frames(2)
	var hud: Node = get_tree().get_first_node_in_group("hud")
	var pause: PauseMenu = hud.get_node("PauseOverlay/PauseMenu")
	check("pause menu shows", pause.is_visible_in_tree())
	check("controls list knows the keys", PauseMenu.key_name("map") == "M" and PauseMenu.key_name("primary_action") == "LMB", PauseMenu.key_name("map"))
	var win := pause.open_settings()
	await frames(2)
	check("Settings opens over the pause menu", win != null and win.visible and GameManager.current_menu == win)
	if win:
		var q: OptionButton = win._rows.quality
		check("window shows the current preset", q.selected == Settings.QUALITIES.find("high"))
		q.item_selected.emit(0)
		check("picking Low in the window applies it", Settings.quality == "low" and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL)
		var slider: HSlider = win._rows["SFX"]
		slider.value = 0.4
		check("a volume slider sets the bus", is_equal_approx(Settings.volume["SFX"], 0.4))
		win.show_page("keys")
		win.listen("whistle")
		check("a key button waits for a press", (win._key_buttons.whistle as Button).text != PauseMenu.key_name("whistle", true))
		win._input(key(KEY_ESCAPE))
		check("Esc cancels without closing", win.visible and win._listening == "" and PauseMenu.key_name("whistle") == "H", PauseMenu.key_name("whistle"))
		win.listen("whistle")
		win._input(key(KEY_G))
		check("the next key press binds it", PauseMenu.key_name("whistle") == "G" and (win._key_buttons.whistle as Button).text == "G"
			and (pause._controls.find_child("whistle", true, false) as Label).text == "G")
		win.close()
		await frames(2)
		check("Done closes it, still paused", GameManager.current_menu == null and GameManager.is_paused and not is_instance_valid(win))
	GameManager.set_paused(false)
	await frames(1)
	check("resumed", not pause.is_visible_in_tree())

	Settings.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	print("SETTINGS TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	return k


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
