extends Node
## The title screen and saving during play: New game saves at once, Continue
## brings the save back (cash, posters, the jailed outlaw, the story log),
## starting over keeps a backup, Esc can't skip the title, and bounties and new
## acts autosave. Uses its own save files, never the player's.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- title_test

const SAVE := "user://title_test_save.json"
const BACKUP := "user://title_test_save.bak.json"

var failures := 0


func _ready() -> void:
	SaveGame.file = SAVE
	SaveGame.backup_file = BACKUP
	_wipe()
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: Node = main.get_node("Player")
	var hud := main.get_node("HUD") as CanvasLayer
	await secs(0.5)
	check("a test run gets no title and no autosaves", main.get_node_or_null("TitleScreen") == null and not SaveGame.autosave)

	# First launch: nothing to continue
	var title := _title(main)
	await frames(3)
	check("the title is up, the game waits", GameManager.current_menu == title.panel and not player.controls_enabled and not hud.visible
		and get_viewport().get_camera_3d().name == "TitleCamera")
	check("no save: no Continue", not title.continue_button.visible)
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	GameManager._unhandled_input(esc)
	await frames(1)
	check("Esc doesn't skip the title", GameManager.current_menu == title.panel and is_instance_valid(title))
	var win := title.open_settings()
	await frames(2)
	check("Settings opens from the title", win != null and GameManager.current_menu == win)
	if win:
		win.close()
		await frames(2)
	check("and comes back to it", GameManager.current_menu == title.panel)
	title.new_button.pressed.emit()
	await frames(2)
	check("New game: into town", GameManager.current_menu == null and player.controls_enabled and hud.visible
		and get_viewport().get_camera_3d() == player.camera)
	check("autosaving is on, the new game saved", SaveGame.autosave and main.has_node("Autosaver") and FileAccess.file_exists(SAVE))
	await secs(0.7)
	check("the title is gone", not is_instance_valid(title))

	# Playing: a bounty and a new act save by themselves
	_cash(777)
	var saved_at := SaveGame.last_saved_msec
	Bounties.completed["card_shark"] = "alive"
	Bounties.claimed.emit(Bounties.find("card_shark"), true, 150)
	await frames(3)
	check("bringing in a bounty saves", SaveGame.last_saved_msec > saved_at and int(SaveGame.read().economy.cash) == 777)
	Story.story_log.append("Marshal Ward pinned the first poster on you.")
	_cash(812)
	Story.act_changed.emit(2)
	await frames(3)
	check("a new act saves", int(SaveGame.read().economy.cash) == 812 and SaveGame.read().story_log.size() == 1)

	# Next launch: Continue
	main.get_node("Autosaver").free()
	check("autosave off without the saver", not SaveGame.autosave)
	_cash(5)
	Bounties.load_data({})
	Story.story_log.clear()
	await frames(2)
	check("an empty record empties the cell", main.get_node_or_null("World/Sheriff/Jail/Prisoner") == null)
	title = _title(main)
	await frames(3)
	check("Continue is offered, with what's in the save", title.continue_button.visible and "$812" in title._summary.text, title._summary.text)
	title.continue_button.pressed.emit()
	await frames(3)
	check("Continue brings the game back", Economy.cash == 812 and Bounties.completed.get("card_shark") == "alive" and Story.story_log.size() == 1)
	var cell := main.get_node_or_null("World/Sheriff/Jail/Prisoner")
	check("the card shark is back in his cell", cell != null and cell.get_meta("who") == Bounties.find("card_shark").target_name)
	await secs(0.7)

	# Starting over keeps a backup
	main.get_node("Autosaver").free()
	title = _title(main)
	await frames(3)
	title.new_button.pressed.emit()
	await frames(1)
	check("New game over a save asks first", is_instance_valid(title) and title._confirm.visible and GameManager.current_menu == title.panel)
	title._confirm.get_child(1).pressed.emit()  # Start over
	await frames(2)
	check("the old save is the backup", int(SaveGame.read(BACKUP).economy.cash) == 812 and FileAccess.file_exists(SAVE))
	await secs(0.7)

	main.get_node("Autosaver").free()
	_wipe()
	SaveGame.file = SaveGame.DEFAULT_PATH
	SaveGame.backup_file = SaveGame.BACKUP_PATH
	print("TITLE TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func _cash(to: int) -> void:
	if to > Economy.cash:
		Economy.earn(to - Economy.cash, "title test")
	elif to < Economy.cash:
		Economy.spend(Economy.cash - to, "title test")


func _title(main: Node) -> TitleScreen:
	var t := TitleScreen.new()
	t.name = "TitleScreen"
	main.add_child(t)
	return t


func _wipe() -> void:
	for f in [SAVE, BACKUP]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
