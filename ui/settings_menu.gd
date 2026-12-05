class_name SettingsMenu
extends MenuWindow
## The settings window (pause menu → Settings): volume per channel, mouse
## sensitivity and field of view, fullscreen, vsync and the graphics preset on
## one page, key bindings on the other. Every change applies at once and is
## saved (Settings autoload).

const ACTION_NAMES := {
	"move_forward": "Forward", "move_back": "Back", "move_left": "Left", "move_right": "Right",
	"sprint": "Sprint / gallop", "jump": "Jump", "interact": "Talk, use, mount", "reload": "Reload",
	"tool_wheel": "Weapon & tool wheel", "lasso": "Lasso", "throw_dynamite": "Dynamite", "whistle": "Whistle for your horse",
	"binoculars": "Binoculars", "bandage": "Bandage", "toggle_view": "First / third person", "holster": "Holster",
	"map": "Territory map", "ping": "Ping for your posse", "journal": "Journal", "inventory": "Saddlebags",
}

var _rows := {}  # key -> control, for refresh()
var _readouts := {}  # slider key -> [Label, Callable that formats the value]
var _general: VBoxContainer
var _keys: VBoxContainer
var _key_buttons := {}  # action -> Button
var _listening := ""  # the action waiting for a key press


func _init() -> void:
	window_title = tr("SETTINGS")
	window_size = Vector2(640, 560)


func _build_content() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_child(button(tr("General"), func() -> void: show_page("general")))
	tabs.add_child(button(tr("Keys"), func() -> void: show_page("keys")))
	content.add_child(tabs)
	_general = VBoxContainer.new()
	_general.add_theme_constant_override("separation", 8)
	content.add_child(_general)
	_keys = VBoxContainer.new()
	_keys.add_theme_constant_override("separation", 8)
	_keys.visible = false
	content.add_child(_keys)
	_build_keys()
	var page := content
	content = _general  # the rows below go on the general page
	_build_general()
	content = page


func show_page(which: String) -> void:
	_stop_listening()
	_general.visible = which == "general"
	_keys.visible = which == "keys"


func _build_general() -> void:
	content.add_child(label(tr("Sound"), 18, &"", accent))
	for bus in Settings.BUSES:
		var names := {"Master": tr("Master volume"), "Music": tr("Music"), "SFX": tr("Effects"), "Ambience": tr("Ambience"), "UI": tr("Interface")}
		_slider(bus, names[bus], 0.0, 1.0, 0.05, func(v: float) -> void: Settings.set_volume(bus, v), func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	content.add_child(label(tr("Controls"), 18, &"", accent))
	_slider("sens", tr("Mouse sensitivity"), 0.03, 0.4, 0.01, Settings.set_mouse_sensitivity, func(v: float) -> String: return "%.2f" % v)
	_slider("fov", tr("Field of view"), 60.0, 110.0, 1.0, Settings.set_fov, func(v: float) -> String: return "%d°" % roundi(v))
	content.add_child(label(tr("Display"), 18, &"", accent))
	var q := OptionButton.new()
	for name in Settings.QUALITIES:
		q.add_item({"low": tr("Low - for older PCs and handhelds"), "medium": tr("Medium"), "high": tr("High - as designed")}[name])
	q.item_selected.connect(func(i: int) -> void: Settings.set_quality(Settings.QUALITIES[i]))
	_row("quality", tr("Graphics"), q)
	var full := CheckButton.new()
	full.toggled.connect(Settings.set_fullscreen)
	_row("fullscreen", tr("Fullscreen"), full)
	var vs := CheckButton.new()
	vs.toggled.connect(Settings.set_vsync)
	_row("vsync", tr("V-sync"), vs)
	var buttons := HBoxContainer.new()
	buttons.add_child(button(tr("Defaults"), func() -> void:
		Settings.reset()
		refresh()))
	buttons.add_child(button(tr("Done"), close))
	content.add_child(buttons)


func _build_keys() -> void:
	_keys.add_child(label(tr("Click a key, then press the new key or mouse button. Esc cancels."), 14))
	var grid := GridContainer.new()
	grid.columns = 4  # two bindings per row
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	_keys.add_child(grid)
	for action: String in Settings.REBINDABLE:
		var l := label(tr(ACTION_NAMES.get(action, action)), 14)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size = Vector2(170, 0)
		grid.add_child(l)
		var b := button("", func() -> void: listen(action))
		b.custom_minimum_size = Vector2(110, 0)
		grid.add_child(b)
		_key_buttons[action] = b
	var buttons := HBoxContainer.new()
	buttons.add_child(button(tr("Reset keys"), func() -> void:
		_stop_listening()
		Settings.reset_bindings()
		refresh()
		show_status(tr("Keys back to the defaults."))))
	buttons.add_child(button(tr("Done"), close))
	_keys.add_child(buttons)


## Waits for the next key / mouse button for `action`.
func listen(action: String) -> void:
	_stop_listening()
	_listening = action
	(_key_buttons[action] as Button).text = tr("Press a key...")
	show_status("")


func _stop_listening() -> void:
	if _listening != "":
		var b := _key_buttons[_listening] as Button
		b.text = PauseMenu.key_name(_listening, true)
	_listening = ""


func _input(event: InputEvent) -> void:
	if _listening == "" or not visible:
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if (key and (not key.pressed or key.echo)) or (mouse and not mouse.pressed) or (not key and not mouse):
		return
	get_viewport().set_input_as_handled()  # neither closes the window nor fires the action
	if key and (key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE):
		_stop_listening()
		return
	var action := _listening
	_listening = ""
	var clash := Settings.rebind(action, event)
	refresh()
	if clash.is_empty():
		show_status(tr("%s: %s") % [tr(ACTION_NAMES.get(action, action)), PauseMenu.key_name(action)])
	else:
		var names := clash.map(func(a: String) -> String: return tr(ACTION_NAMES.get(a, a)))
		show_status(tr("%s is also on: %s") % [PauseMenu.key_name(action), ", ".join(names)], false)


func refresh() -> void:
	for bus in Settings.BUSES:
		(_rows[bus] as HSlider).set_value_no_signal(Settings.volume[bus])
	(_rows.sens as HSlider).set_value_no_signal(Settings.mouse_sensitivity)
	(_rows.fov as HSlider).set_value_no_signal(Settings.fov)
	(_rows.quality as OptionButton).select(Settings.QUALITIES.find(Settings.quality))
	(_rows.fullscreen as CheckButton).set_pressed_no_signal(Settings.fullscreen)
	(_rows.vsync as CheckButton).set_pressed_no_signal(Settings.vsync)
	for key in _readouts:
		var r: Array = _readouts[key]
		(r[0] as Label).text = (r[1] as Callable).call((_rows[key] as HSlider).value)
	for action in _key_buttons:
		if action != _listening:
			(_key_buttons[action] as Button).text = PauseMenu.key_name(action, true)


func _slider(key: String, text: String, lo: float, hi: float, step: float, on_change: Callable, shown: Callable) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(240, 24)
	var readout := label("", 14)
	readout.custom_minimum_size = Vector2(56, 0)
	s.value_changed.connect(func(v: float) -> void:
		readout.text = shown.call(v)
		on_change.call(v))
	_readouts[key] = [readout, shown]
	var box := _row(key, text, s)
	box.add_child(readout)


func _row(key: String, text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := label(text, 15)
	l.custom_minimum_size = Vector2(220, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	content.add_child(row)
	_rows[key] = control
	return row
