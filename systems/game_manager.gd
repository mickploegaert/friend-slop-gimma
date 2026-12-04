extends Node
## Global game state (autoload "GameManager").
## Keep this small: each system (economy, casino, combat, vehicles, NPCs,
## events) has its own script in systems/ and talks via signals.
## - Esc pauses and frees the mouse; left click (or Esc) resumes.
## - Menus (inventory, shop, casino) call open_menu/close_menu: mouse is freed,
##   player controls are disabled, Esc closes the menu instead of pausing.

signal paused_changed(is_paused: bool)
signal menu_changed(menu: Control)

var is_paused := false
var current_menu: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must still hear input while the tree is paused
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if current_menu:
			current_menu.call("close")
		else:
			set_paused(not is_paused)
		get_viewport().set_input_as_handled()
	elif is_paused and event.is_action_pressed("primary_action"):
		set_paused(false)
		get_viewport().set_input_as_handled()  # the resume click must not also shoot later


func _exit_tree() -> void:
	# Static resource caches outliving the renderer crash the engine on quit.
	WeaponFx.clear_cache()
	WeaponData.clear_cache()
	PlayingCard.clear_cache()
	CasinoProps.clear_cache()


func _notification(what: int) -> void:
	# Alt-tab drops mouse capture; pause so the click back in resumes cleanly.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not is_paused and current_menu == null:
		set_paused(true)


func set_paused(value: bool) -> void:
	is_paused = value
	get_tree().paused = value and not Coop.is_online()  # the world keeps going for the others in co-op
	_update_mouse()
	paused_changed.emit(value)


## A menu must implement close(), which calls close_menu(self).
func open_menu(menu: Control) -> bool:
	if current_menu and current_menu != menu:
		return false  # one menu at a time
	current_menu = menu
	_set_player_controls(false)
	_update_mouse()
	menu_changed.emit(menu)
	return true


func close_menu(menu: Control) -> void:
	if current_menu != menu:
		return
	current_menu = null
	_set_player_controls(true)
	_update_mouse()
	menu_changed.emit(null)


func _update_mouse() -> void:
	var free := is_paused or current_menu != null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED


func _set_player_controls(enabled: bool) -> void:
	var player := Players.local()
	if player and "controls_enabled" in player:
		player.controls_enabled = enabled
