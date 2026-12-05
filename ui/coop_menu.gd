extends PanelContainer
## F8: the co-op window. Host a game, or type the host's address and join.

var _status: Label
var _address: LineEdit
var _pvp: CheckButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(420, 260)
	position = Vector2(-210, -130)
	var box := VBoxContainer.new()
	add_child(box)
	var title := Label.new()
	title.text = tr("CO-OP (up to 4 riders)")
	box.add_child(title)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_status)
	_button(box, tr("Host a game (port %d)") % Coop.PORT, func() -> void:
		Coop.host()
		_refresh())
	var row := HBoxContainer.new()
	box.add_child(row)
	_address = LineEdit.new()
	_address.placeholder_text = tr("host address, e.g. 192.168.1.20")
	_address.text = Coop.last_address if Coop.last_address != "" else "127.0.0.1"  # (rejoin: the last host)
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_address)
	_button(row, tr("Join"), func() -> void:
		if Coop.join(_address.text.strip_edges()) == OK:
			Coop.save_lobby_settings()
		_status.text = tr("Connecting..."))
	_pvp = CheckButton.new()
	_pvp.text = tr("PvP (players can shoot each other) - host decides")
	_pvp.toggled.connect(func(on: bool) -> void:
		if on != Combat.pvp_enabled:
			Coop.set_pvp(on)
		_refresh())
	box.add_child(_pvp)
	_pvp.visible = not Demo.on()  # the Steam demo is co-op only
	_button(box, tr("Leave co-op"), func() -> void:
		Coop.leave()
		_refresh())
	_button(box, tr("Close"), close)
	Coop.joined.connect(_on_peers_changed)
	Coop.left.connect(_on_peers_changed)
	Coop.failed.connect(_on_failed)
	multiplayer.connected_to_server.connect(_refresh)
	_refresh()


func _on_peers_changed(_id: int) -> void:
	_refresh()


func _on_failed(reason: String) -> void:
	_status.text = reason


func _refresh() -> void:
	if not is_inside_tree():
		return
	if not Coop.is_online():
		_status.text = tr("Playing alone. Host a game, or join a friend's.")
	elif multiplayer.is_server():
		_status.text = tr("Hosting. Riders connected: %d.") % Coop.peer_count()
	else:
		_status.text = tr("Riding with a host (%d others).") % Coop.peer_count()
	_pvp.set_pressed_no_signal(Combat.pvp_enabled)
	_pvp.disabled = Coop.is_client()


func close() -> void:
	GameManager.close_menu(self)
	get_parent().queue_free()


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
