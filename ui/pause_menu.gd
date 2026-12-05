class_name PauseMenu
extends CenterContainer
## Esc: the pause menu over the HUD's dimmed overlay. Resume, Settings, Co-op,
## the controls, quit. A click on the empty screen (or Esc) also resumes
## (GameManager). In co-op the world keeps going while you're in here.

const CONTROLS := [
	["move_forward", "Ride / walk"], ["sprint", "Sprint / gallop"], ["jump", "Jump"], ["interact", "Talk, use, mount"],
	["primary_action", "Shoot"], ["secondary_action", "Aim"], ["reload", "Reload"], ["tool_wheel", "Weapon & tool wheel"],
	["lasso", "Lasso"], ["throw_dynamite", "Dynamite"], ["whistle", "Whistle for your horse"], ["binoculars", "Binoculars"],
	["bandage", "Bandage"], ["toggle_view", "First / third person"], ["map", "Territory map"], ["ping", "Ping for your posse"],
	["journal", "Journal"], ["inventory", "Saddlebags"],
]

var _controls: Control
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = MenuWindow.THEME
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(360, 0)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var title := MenuWindow.label(tr("PAUSED"), 44, &"", Color(0.95, 0.78, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_hint = MenuWindow.label("", 15)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	col.add_child(MenuWindow.button(tr("Resume"), func() -> void: GameManager.set_paused(false)))
	col.add_child(MenuWindow.button(tr("Settings"), open_settings))
	col.add_child(MenuWindow.button(tr("Co-op (F8)"), func() -> void: Coop.open_menu()))
	col.add_child(MenuWindow.button(tr("Controls"), func() -> void: _controls.visible = not _controls.visible))
	col.add_child(MenuWindow.button(tr("Quit to desktop"), func() -> void:
		SaveGame.autosave_now()
		if Coop.is_online():
			Coop.leave()
		get_tree().quit()))
	_controls = _controls_card()
	_controls.visible = false
	col.add_child(_controls)
	visibility_changed.connect(_refresh)
	Settings.changed.connect(_relabel_controls)  # rebound keys show up here too
	_refresh()


func _refresh() -> void:
	if not is_visible_in_tree():
		return
	_hint.text = tr("The world doesn't wait: your posse is still out there.") if Coop.is_online() else tr("Click anywhere or press Esc to ride on.")
	if SaveGame.last_saved_msec >= 0:
		_hint.text += "\n" + tr("Saved %d min ago (it saves by itself).") % ((Time.get_ticks_msec() - SaveGame.last_saved_msec) / 60000)
	if Demo.on():
		_hint.text += "\n" + tr("BOUNTY demo")


func open_settings() -> SettingsMenu:
	var menu := SettingsMenu.new()
	var layer := CanvasLayer.new()
	layer.layer = 4
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(menu)
	if not menu.open():
		layer.queue_free()
		return null
	GameManager.menu_changed.connect(func(m: Control) -> void:
		if m == null and is_instance_valid(layer):
			layer.queue_free(), CONNECT_ONE_SHOT)
	return menu


func _controls_card() -> PanelContainer:
	var card := MenuWindow.card()
	var grid := GridContainer.new()
	grid.columns = 4  # two pairs per row: what it does, the key
	grid.add_theme_constant_override("h_separation", 14)
	card.add_child(grid)
	for c in CONTROLS:
		var what := MenuWindow.label(tr(c[1]), 14)
		what.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(what)
		var key := MenuWindow.label(key_name(c[0]), 14, &"", Color(0.95, 0.78, 0.4))
		key.name = c[0]
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
		key.custom_minimum_size = Vector2(64, 0)
		grid.add_child(key)
	return card


func _relabel_controls() -> void:
	for c in CONTROLS:
		var key := _controls.find_child(c[0], true, false) as Label
		if key:
			key.text = key_name(c[0])


## The first key / button bound to an action, as shown on screen. Walking
## shows all four keys ("WASD", or e.g. "ZQSD" once rebound) unless `single`
## asks for the one key.
static func key_name(action: String, single := false) -> String:
	if action == "move_forward" and not single:
		var four: Array = ["move_forward", "move_left", "move_back", "move_right"].map(func(a: String) -> String: return key_name(a, true))
		return "".join(four) if four.all(func(k: String) -> bool: return k.length() == 1) else "/".join(four)
	if not InputMap.has_action(action):
		return "-"
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k := e as InputEventKey
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code)
		if e is InputEventMouseButton:
			var bi := (e as InputEventMouseButton).button_index
			return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_WHEEL_UP: "Wheel up",
				MOUSE_BUTTON_WHEEL_DOWN: "Wheel down"}.get(bi, "Mouse %d" % bi)
	return "-"
