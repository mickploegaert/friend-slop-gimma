extends Node
## The co-op lobby on the title screen (GDD §17 "lobby, reconnect basics"), two
## processes at once:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- lobby_test host
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- lobby_test client
## "Hank" hosts from the title, "Doc" joins by address. Both see the posse by
## name, nobody's game starts until the host rides out, then both are in town
## (the client too). Doc drops and rides back in with the remembered address:
## one Doc again on the host, names over heads. Own save and lobby files.

const PORT := 24998

var failures := 0
var role := "host"


func _ready() -> void:
	role = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "host"
	SaveGame.file = "user://lobby_test_%s.json" % role
	SaveGame.backup_file = "user://lobby_test_%s.bak.json" % role
	Coop.lobby_file = "user://lobby_test_%s.cfg" % role
	for f in [SaveGame.file, SaveGame.backup_file, Coop.lobby_file]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Coop.rider_name = "Rider"
	Coop.last_address = ""
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	for npc in get_tree().get_nodes_in_group("npcs"):
		npc.set_process(false)
		npc.set_physics_process(false)
	var title := TitleScreen.new()
	title.name = "TitleScreen"
	main.add_child(title)
	await secs(0.5)
	if role == "host":
		await _host(main, title)
	else:
		await _client(main, title)
	print("TEST lobby_test %s: %s" % [role, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	await secs(1.0)
	Coop.leave()
	await secs(0.3)
	get_tree().quit(1 if failures else 0)


func _host(main: Node, title: TitleScreen) -> void:
	var me: Node = Players.local()
	check("the title has Ride with friends", title.lobby_button.visible)
	title.lobby_button.pressed.emit()
	check("the lobby opens: name, host, join", title._lobby.visible and not title._menu.visible and title.name_edit.text == "Rider")
	title.name_edit.text = "Hank"
	title.name_edit.text_changed.emit("Hank")
	check("host a posse from the title", title.host_lobby(PORT) and Coop.roster == {1: "Hank"} and title.ride_button.visible)
	check("the name is remembered", FileAccess.file_exists(Coop.lobby_file) and _cfg_name() == "Hank")
	await _wait_until(func() -> bool: return Coop.roster.size() == 2, 40.0)
	check("Doc joins: the posse by name", Coop.roster.values().has("Doc") and title.roster_label.text.contains("Doc") and title.roster_label.text.contains("Hank (host)"),
		title.roster_label.text)
	check("still in the lobby: the game waits, the title's camera stays", GameManager.current_menu == title.panel and not me.controls_enabled
		and get_viewport().get_camera_3d().name == "TitleCamera", str(get_viewport().get_camera_3d().name))
	var doc_id: int = Coop.multiplayer.get_peers()[0]
	var plate := main.get_node_or_null("Player_%d/Nameplate" % doc_id) as Label3D
	check("his name rides over his head", plate != null and plate.text == "Doc")
	await secs(2.0)  # (give Doc a look at the lobby)
	title.ride_button.pressed.emit()
	await frames(3)
	check("ride out: into town", GameManager.current_menu == null and me.controls_enabled and get_viewport().get_camera_3d() == me.camera)
	# Reconnect: Doc drops, then comes back.
	await _wait_until(func() -> bool: return Coop.peer_count() == 0, 20.0)
	await frames(2)
	check("Doc drops: gone from the posse", Coop.peer_count() == 0 and Coop.roster.size() == 1 and main.get_node_or_null("Player_%d" % doc_id) == null)
	await _wait_until(func() -> bool: return Coop.roster.size() == 2, 20.0)
	await secs(0.5)
	var bodies := main.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Player_") and n != me)
	check("he rides back in: one Doc, by name", Coop.peer_count() == 1 and bodies.size() == 1 and Coop.roster.values().has("Doc")
		and bodies[0].get_node("Nameplate").text == "Doc", "%d bodies" % bodies.size())
	await _wait_until(func() -> bool: return Coop.peer_count() == 0, 20.0)  # the client's done


func _client(main: Node, title: TitleScreen) -> void:
	var me: Node = Players.local()
	title.open_lobby()
	title.name_edit.text = "Doc"
	title.name_edit.text_changed.emit("Doc")
	var ok := false
	var t := 0.0
	while not ok and t < 30.0:  # the host may not be up yet
		ok = title.join_lobby("127.0.0.1", PORT)
		await _wait_until(func() -> bool: return Coop.roster.size() == 2, 3.0)
		ok = ok and Coop.roster.size() == 2
		if not ok:
			Coop.leave()
			await secs(0.5)
			t += 3.5
	check("join the host's posse by address", ok and Coop.roster.values().has("Hank") and Coop.name_of(1) == "Hank", str(Coop.roster))
	check("the address is remembered", Coop.last_address == "127.0.0.1" and _cfg_address() == "127.0.0.1")
	check("waiting for Hank to ride out", title.lobby_status.text.contains("Hank") and not title.ride_button.visible
		and GameManager.current_menu == title.panel and not me.controls_enabled, title.lobby_status.text)
	await _wait_until(func() -> bool: return not is_instance_valid(title) or GameManager.current_menu == null, 30.0)
	await frames(3)
	check("Hank rides out: we're in town too", GameManager.current_menu == null and me.controls_enabled)
	var plate := main.get_node_or_null("Player_1/Nameplate") as Label3D
	check("Hank's name over his head", plate != null and plate.text == "Hank")
	# Drop and rejoin with the remembered address (F8 has it filled in).
	await secs(1.0)
	Coop.leave()
	await secs(1.5)
	var menu := Coop.open_menu()
	var addr: String = menu._address.text if menu else ""
	if menu:
		menu.close()
	check("F8 offers the last host again", addr == "127.0.0.1")
	check("rejoin", Coop.join(addr, PORT) == OK)
	await _wait_until(func() -> bool: return Coop.roster.size() == 2 and main.get_node_or_null("Player_1") != null, 20.0)
	var hosts := main.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Player_") and n != me)
	check("back in the posse: one Hank", Coop.peer_count() == 1 and hosts.size() == 1 and Coop.name_of(1) == "Hank", "%d bodies" % hosts.size())
	await secs(2.0)


func _cfg_name() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Coop.lobby_file)
	return str(cfg.get_value("rider", "name", ""))


func _cfg_address() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Coop.lobby_file)
	return str(cfg.get_value("rider", "last_address", ""))


func _wait_until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.1).timeout
		t += 0.1


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print("  %s %s  %s" % ["ok  " if ok else "FAIL", what, detail])
