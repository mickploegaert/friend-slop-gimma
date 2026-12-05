class_name TitleScreen
extends CanvasLayer
## The title screen, shown when the game is launched (not in tests or tools):
## a slow circle over Red Creek behind Continue / New game / Ride with friends /
## Settings / Quit. Picking a game turns autosaving on (Autosaver). Esc does
## nothing here.
## Ride with friends is the co-op lobby (GDD §17): a rider name, then host a
## posse or join one by address (the last one is remembered). The host sees
## who's in and rides out; every rider's game starts then (their own save:
## Continue if they have one, a new game if not).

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
var _lobby: VBoxContainer
var lobby_button: Button
var name_edit: LineEdit
var address_edit: LineEdit
var host_button: Button
var join_button: Button
var ride_button: Button
var roster_label: Label
var lobby_status: Label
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
	lobby_button = _wide(tr("Ride with friends"), open_lobby)
	_menu.add_child(lobby_button)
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
	_build_lobby(col)
	var foot := MenuWindow.label(tr("Co-op: Ride with friends here, or press F8 in town, for a posse of up to four riders."), 14, &"", Color(0.75, 0.72, 0.66))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 64
	foot.offset_top = -48
	foot.offset_right = 900
	panel.add_child(foot)


## The lobby: name, host or join, the roster, and Ride out (host).
func _build_lobby(col: VBoxContainer) -> void:
	_lobby = VBoxContainer.new()
	_lobby.add_theme_constant_override("separation", 10)
	_lobby.visible = false
	col.add_child(_lobby)
	_lobby.add_child(MenuWindow.label(tr("RIDE WITH FRIENDS"), 24, &"", GOLD))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_lobby.add_child(name_row)
	var name_label := MenuWindow.label(tr("Your name"), 16)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF  # (one line, beside the box)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(name_label)
	name_edit = LineEdit.new()
	name_edit.max_length = 18
	name_edit.custom_minimum_size = Vector2(220, 36)
	name_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_edit.text = Coop.rider_name
	name_edit.text_changed.connect(func(t: String) -> void:
		Coop.set_rider_name(t)
		Coop.save_lobby_settings())
	name_row.add_child(name_edit)
	host_button = _wide(tr("Host a posse"), host_lobby)
	_lobby.add_child(host_button)
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_lobby.add_child(join_row)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = tr("host address, e.g. 192.168.1.20")
	address_edit.text = Coop.last_address if Coop.last_address != "" else "127.0.0.1"
	address_edit.custom_minimum_size = Vector2(220, 36)
	join_row.add_child(address_edit)
	join_button = MenuWindow.button(tr("Join"), func() -> void: join_lobby(address_edit.text.strip_edges()))
	join_button.custom_minimum_size = Vector2(80, 36)
	join_row.add_child(join_button)
	roster_label = MenuWindow.label("", 17, &"", Color(0.95, 0.9, 0.8))
	_lobby.add_child(roster_label)
	lobby_status = MenuWindow.label("", 14, &"", Color(0.8, 0.76, 0.68))
	lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	lobby_status.custom_minimum_size = Vector2(380, 0)
	_lobby.add_child(lobby_status)
	ride_button = _wide(tr("Ride out"), ride_out)
	_lobby.add_child(ride_button)
	_lobby.add_child(_wide(tr("Back"), close_lobby))
	Coop.roster_changed.connect(_refresh_lobby)
	Coop.failed.connect(func(reason: String) -> void:
		if is_instance_valid(lobby_status):
			_refresh_lobby()
			lobby_status.text = reason)
	Coop.ride_out_called.connect(_on_ride_out_called)


func open_lobby() -> void:
	_menu.visible = false
	_confirm.visible = false
	_lobby.visible = true
	lobby_status.text = ""
	_refresh_lobby()
	name_edit.grab_focus.call_deferred()


func close_lobby() -> void:
	if Coop.is_online() or multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		Coop.leave()
	_lobby.visible = false
	_menu.visible = true
	refresh()


func host_lobby(port := Coop.PORT) -> bool:
	if Coop.is_online():
		return false
	Coop.set_rider_name(name_edit.text)
	Coop.save_lobby_settings()
	if Coop.host(port) != OK:
		return false
	Coop.lobby_waiting = true
	_refresh_lobby()
	return true


func join_lobby(address: String, port := Coop.PORT) -> bool:
	if Coop.is_online() or address == "":
		return false
	Coop.set_rider_name(name_edit.text)
	if Coop.join(address, port) != OK:
		return false
	Coop.save_lobby_settings()
	lobby_status.text = tr("Riding over to %s...") % address
	host_button.disabled = true
	join_button.disabled = true
	return true


## Host: everybody's here, into town.
func ride_out() -> void:
	if not (Coop.is_online() and multiplayer.is_server()):
		return
	Coop.ride_out()
	start(SaveGame.exists())


func _on_ride_out_called() -> void:
	if is_instance_valid(_lobby) and _lobby.visible:
		start(SaveGame.exists())


func _refresh_lobby() -> void:
	if not is_instance_valid(roster_label):
		return
	var hosting := Coop.is_online() and multiplayer.is_server()
	var lines := PackedStringArray()
	var ids: Array = Coop.roster.keys()
	ids.sort()
	for id: int in ids:
		var tag := tr(" (host)") if id == 1 else ""
		var you := tr(" - you") if Coop.is_online() and id == multiplayer.get_unique_id() else ""
		lines.append("%s%s%s" % [Coop.roster[id], tag, you])
	roster_label.text = tr("Posse:") + "\n  " + "\n  ".join(lines) if not lines.is_empty() else ""
	ride_button.visible = hosting
	host_button.disabled = Coop.is_online()
	join_button.disabled = Coop.is_online()
	if hosting:
		lobby_status.text = tr("Hosting on port %d. Friends join with your address; ride out when the posse's all here (%d of %d).") % [Coop.PORT, Coop.roster.size(), Coop.MAX_PLAYERS]
	elif Coop.is_online():
		lobby_status.text = tr("In the posse. Waiting for %s to ride out...") % Coop.name_of(1)
	elif not (multiplayer.multiplayer_peer is ENetMultiplayerPeer):
		lobby_status.text = tr("Pick a name, then host a posse or join a friend's.")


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
