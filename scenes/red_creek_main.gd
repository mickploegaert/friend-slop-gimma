extends Node3D
## Red Creek's root. Launched as the game (Godot's main scene, not loaded by a
## test or tool) it opens the title screen. Started from the command line for
## co-op (`-- --host`, `-- --join=<IP>`) or with `-- notitle`, it skips the
## title and carries on from the save, if there is one.


func _ready() -> void:
	if get_tree().current_scene != self:
		return  # a test or a tool brought us in: no title, no autosaves
	var args := Array(OS.get_cmdline_user_args())
	if "notitle" in args or "--host" in args or args.any(func(a: String) -> bool: return a.begins_with("--join=")):
		_straight_in.call_deferred()
		return
	var title := TitleScreen.new()
	title.name = "TitleScreen"
	add_child(title)


func _straight_in() -> void:
	SaveGame.load_file()
	var saver := Autosaver.new()
	saver.name = "Autosaver"
	add_child(saver)
