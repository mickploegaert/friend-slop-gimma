class_name TitleScreen
extends CanvasLayer
## The title screen, shown when the game is launched (not in tests or tools):
## a slow circle over Red Creek behind Continue / New game / Settings / Quit.
## Picking a game turns autosaving on (Autosaver). Esc does nothing here.

const ORBIT_CENTRE := Vector3(0, 2, 0)
const ORBIT_RADIUS := 34.0
const ORBIT_HEIGHT := 13.0
const ORBIT_SECS := 150.0  ## once round the town
const GOLD := Color(0.95, 0.78, 0.4)

signal started(continued: bool)

var panel: TitlePanel
var continue_button: Button
var new_button: Button
var _summary: Label
var _menu: VBoxContainer
var _confirm: VBoxContainer
var _cam: Camera3D
var _angle := 0.6
var _events_were_on := true


## Registered with GameManager as the open menu; Esc calls close(), which the
## title ignores: you leave it by picking a game.
class TitlePanel extends Control:
	func close() -> void:
		pass


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_events_were_on = WorldEvents.enabled
	WorldEvents.enabled = false  # no robbery while you're reading the menu
	var hud := get_parent().get_node_or_null("HUD") as CanvasLayer
	if hud:
		hud.visible = false
	_cam = Camera3D.new()
	_cam.name = "TitleCamera"
	_cam.fov = 60.0
	get_parent().add_child.call_deferred(_cam)
	_cam.ready.connect(func() -> void:
		_place_camera()
		_cam.make_current(), CONNECT_ONE_SHOT)
	_build()
	refresh()
	GameManager.open_menu(panel)


func _process(delta: float) -> void:
	_angle += TAU * delta / ORBIT_SECS
	if is_instance_valid(_cam) and _cam.is_inside_tree():
		_place_camera()


func _place_camera() -> void:
	_cam.global_position = ORBIT_CENTRE + Vector3(cos(_angle) * ORBIT_RADIUS, ORBIT_HEIGHT, sin(_angle) * ORBIT_RADIUS)
	_cam.look_at(ORBIT_CENTRE)


func _build() -> void:
	panel = TitlePanel.new()
	panel.theme = MenuWindow.THEME
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var shade := TextureRect.new()  # dark on the left, clear on the right
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.02, 0.02, 0.88))
	grad.set_color(1, Color(0.03, 0.02, 0.02, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.25, 0)
	tex.fill_to = Vector2(0.75, 0)
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_right = 900
	for side in ["left", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	var name_label := MenuWindow.label(tr("BOUNTY"), 112, &"", GOLD)
	name_label.add_theme_constant_override("outline_size", 14)
	name_label.add_theme_color_override("font_outline_color", Color(0.18, 0.09, 0.04))
	col.add_child(name_label)
	var tag := MenuWindow.label(tr("Red Creek, 1887. Every face on the board has a price."), 20, &"", Color(0.92, 0.86, 0.76))
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(tag)
	if Demo.on():
		col.add_child(MenuWindow.label(tr("Demo: Acts I and II, five posters"), 15, &"", GOLD))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	col.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 10)
	col.add_child(_menu)
	continue_button = _wide(tr("Continue"), func() -> void: start(true))
	_menu.add_child(continue_button)
	_summary = MenuWindow.label("", 14, &"", Color(0.8, 0.76, 0.68))
	_menu.add_child(_summary)
	new_button = _wide(tr("New game"), func() -> void:
		if SaveGame.exists():
			_ask_new()
		else:
			start(false))
	_menu.add_child(new_button)
	_menu.add_child(_wide(tr("Settings"), open_settings))
	_menu.add_child(_wide(tr("Quit"), func() -> void: get_tree().quit()))
	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 10)
	_confirm.visible = false
	col.add_child(_confirm)
	var warn := MenuWindow.label(tr("Start over? Your saved game is kept as a backup until the next new game."), 16)
	warn.custom_minimum_size = Vector2(380, 0)
	_confirm.add_child(warn)
	_confirm.add_child(_wide(tr("Start over"), func() -> void: start(false)))
	_confirm.add_child(_wide(tr("Back"), func() -> void:
		_confirm.visible = false
		_menu.visible = true))
	var foot := MenuWindow.label(tr("Co-op: press F8 in town to host or join a posse of up to four riders."), 14, &"", Color(0.75, 0.72, 0.66))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 64
	foot.offset_top = -48
	foot.offset_right = 900
	panel.add_child(foot)


func _wide(text: String, on_press: Callable) -> Button:
	var b := MenuWindow.button(text, on_press)
	b.custom_minimum_size = Vector2(300, 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 22)
	return b


func refresh() -> void:
	var save := SaveGame.read()
	continue_button.visible = not save.is_empty()
	_summary.visible = continue_button.visible
	_summary.text = SaveGame.summary(save)
	(continue_button if continue_button.visible else new_button).grab_focus.call_deferred()


func _ask_new() -> void:
	_menu.visible = false
	_confirm.visible = true


func open_settings() -> SettingsMenu:
	GameManager.close_menu(panel)
	var menu := SettingsMenu.new()
	var settings_layer := CanvasLayer.new()
	settings_layer.layer = layer + 1
	settings_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(settings_layer)
	settings_layer.add_child(menu)
	if not menu.open():
		settings_layer.queue_free()
		GameManager.open_menu(panel)
		return null
	GameManager.menu_changed.connect(func(m: Control) -> void:
		if m == null and is_instance_valid(settings_layer):
			settings_layer.queue_free()
			GameManager.open_menu(panel), CONNECT_ONE_SHOT)
	return menu


## Into the game: the saved one (`continued`) or a fresh one (the old save
## becomes the backup, and the new game is saved straight away).
func start(continued: bool) -> void:
	if not is_instance_valid(panel) or panel.is_queued_for_deletion():
		return
	if continued:
		SaveGame.load_file()
	else:
		SaveGame.start_new()
	var main := get_parent()
	var me := Players.local()
	if me and me.get("camera"):
		(me.camera as Camera3D).make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud:
		hud.visible = true
	WorldEvents.enabled = _events_were_on
	GameManager.close_menu(panel)
	if main.get_node_or_null("Autosaver") == null:
		var saver := Autosaver.new()
		saver.name = "Autosaver"
		main.add_child(saver)
	if continued:
		Notify.push(tr("Welcome back to Red Creek"), Story.objective(), Notify.GOLD)
	else:
		SaveGame.autosave_now()
		Notify.push(tr("Red Creek"), Story.objective(), Notify.GOLD)
	started.emit(continued)
	set_process(false)
	var fade := create_tween()
	fade.tween_property(panel, "modulate:a", 0.0, 0.5)
	fade.tween_callback(queue_free)
