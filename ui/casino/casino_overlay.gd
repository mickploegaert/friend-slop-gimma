extends Control
## The only UI while seated at a casino game (group "casino_overlay"): a slim bar
## at the bottom with the game, balance, bet and clickable action keys, plus a
## big result message. The game itself plays out in 3D on the table.
## Acts as the open "menu" for GameManager: Esc -> close() -> seat.stand_up().

const THEME := preload("res://ui/theme/paradise_theme.tres")

var seat: CasinoSeat
var _title: Label
var _info: Label
var _cash: Label
var _bet: Label
var _actions: HBoxContainer
var _message: Label
var _msg_tween: Tween


func _ready() -> void:
	add_to_group("casino_overlay")
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks on the table reach the seat
	visible = false
	_build()
	Economy.cash_changed.connect(func(_c: int, _d: int) -> void:
		if visible and seat and not seat.busy:
			_cash.text = Economy.format_money(Economy.cash))


func attach(s: CasinoSeat) -> bool:
	if seat or not GameManager.open_menu(self):
		return false
	seat = s
	visible = true
	_message.text = ""
	var hud := get_tree().get_first_node_in_group("hud")  # a CanvasLayer
	if hud:
		hud.set("visible", false)
	return true


func detach(s: CasinoSeat) -> void:
	if seat != s:
		return
	seat = null
	visible = false
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.set("visible", true)
	GameManager.close_menu(self)


func close() -> void:
	if seat:
		seat.stand_up()


func show_seat(s: CasinoSeat) -> void:
	var st := s.status()
	_title.text = st[0]
	_info.text = st[1]
	_info.visible = st[1] != ""
	_bet.text = st[2]
	_bet.visible = st[2] != ""
	if not s.busy:
		_cash.text = Economy.format_money(Economy.cash)
	for c in _actions.get_children():
		c.queue_free()
	for a: Dictionary in s._actions():
		_actions.add_child(_key_button(a.label, a.text, func() -> void: s.do_action(a.id), not a.get("enabled", true) or s.busy))
	_actions.add_child(_key_button("Esc", tr("Stand up"), close, s.busy))


func message(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	if _msg_tween:
		_msg_tween.kill()
	_message.modulate.a = 0.0
	_message.scale = Vector2(0.85, 0.85)
	_msg_tween = create_tween().set_parallel()
	_msg_tween.tween_property(_message, "modulate:a", 1.0, 0.15)
	_msg_tween.tween_property(_message, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build() -> void:
	var bottom := MarginContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -190
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		bottom.add_theme_constant_override("margin_" + side, 40)
	bottom.add_theme_constant_override("margin_bottom", 28)
	add_child(bottom)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 1000
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	v.add_child(top)
	_title = _label("", 26, &"HeaderLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_bet = _label("", 22, &"PriceLabel")
	top.add_child(_bet)
	top.add_child(_label(tr("Cash"), 18, &"MutedLabel"))
	_cash = _label("", 24, &"PriceLabel")
	top.add_child(_cash)
	_info = _label("", 17, &"MutedLabel")
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 10)
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_actions)
	_message = _label("", 46, &"")
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)  # above the table, never over the cards
	_message.offset_top = 90
	_message.offset_bottom = 170
	_message.offset_left = -700
	_message.offset_right = 700
	_message.pivot_offset = Vector2(700, 40)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_constant_override("outline_size", 10)
	_message.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.08, 0.9))
	add_child(_message)


func _label(text: String, size: int, variation: StringName) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if variation != &"":
		l.theme_type_variation = variation
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _key_button(key: String, text: String, cb: Callable, disabled: bool) -> Button:
	var b := Button.new()
	b.text = "%s   %s" % [key, text]
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE  # Space must not "click" the last pressed button
	b.custom_minimum_size = Vector2(150, 52)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		cb.call())
	return b
