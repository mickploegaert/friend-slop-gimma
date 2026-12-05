extends CanvasLayer
## Crosshair, interaction prompt, messages, money indicator and pause overlay.

const MESSAGE_SECONDS := 3.5

@onready var crosshair: ColorRect = $Crosshair
@onready var prompt: PanelContainer = $Prompt
@onready var prompt_text: Label = $Prompt/Row/Text
@onready var prompt_key: Label = $Prompt/Row/Key
@onready var message: Label = $Message
@onready var pause_overlay: Control = $PauseOverlay

var _message_tween: Tween
var _money_label: Label


func _ready() -> void:
	add_to_group("hud")
	pause_overlay.visible = GameManager.is_paused
	GameManager.paused_changed.connect(func(p: bool) -> void: pause_overlay.visible = p)
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS  # its buttons work while the world is paused
	pause_overlay.get_node("Label").visible = false  # the old one-line overlay
	var menu := PauseMenu.new()
	menu.name = "PauseMenu"
	pause_overlay.add_child(menu)
	var player := Players.local()
	if player and player.has_node("Head/Camera3D/Interactor"):
		var interactor: Interactor = player.get_node("Head/Camera3D/Interactor")
		interactor.prompt_changed.connect(_on_prompt_changed)
		interactor.message.connect(show_message)
	_build_money()
	Economy.cash_changed.connect(_on_cash_changed)


func _on_prompt_changed(text: String, usable: bool) -> void:
	prompt.visible = text != ""
	prompt_text.text = text
	prompt.modulate = Color.WHITE if usable else Color(1, 1, 1, 0.55)
	prompt_key.visible = usable
	# Crosshair grows and turns gold over something usable.
	crosshair.scale = Vector2.ONE * (1.8 if text != "" else 1.0)
	crosshair.color = Color(1, 0.82, 0.3) if usable else Color(1, 1, 1, 0.85)
	# Keep the prompt centred under the crosshair whatever its width.
	prompt.reset_size()
	prompt.offset_left = -prompt.size.x / 2
	prompt.offset_right = prompt.size.x / 2


func show_message(text: String) -> void:
	message.text = text
	message.visible = true
	message.reset_size()
	message.offset_left = -message.size.x / 2
	message.offset_right = message.size.x / 2
	message.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(message, "modulate:a", 0.0, 0.5)
	_message_tween.tween_callback(func() -> void: message.visible = false)


func _build_money() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", prompt.get_theme_stylebox("panel"))
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 28)
	_money_label.add_theme_color_override("font_color", Color(1, 0.84, 0.35))
	_money_label.text = Economy.format_money(Economy.cash)
	panel.add_child(_money_label)
	panel.name = "Money"


func _on_cash_changed(cash: int, delta: int) -> void:
	_money_label.text = Economy.format_money(cash)
	var pop := Label.new()
	pop.text = ("+" if delta > 0 else "-") + Economy.format_money(absi(delta))
	pop.add_theme_font_size_override("font_size", 24)
	pop.add_theme_color_override("font_color", Color(0.4, 1, 0.5) if delta > 0 else Color(1, 0.4, 0.4))
	pop.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	pop.add_theme_constant_override("outline_size", 6)
	pop.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	pop.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pop.offset_top = 70
	add_child(pop)
	var t := create_tween().set_parallel()
	t.tween_property(pop, "offset_top", 110.0, 1.4)
	t.tween_property(pop, "modulate:a", 0.0, 1.4).set_delay(0.5)
	t.chain().tween_callback(pop.queue_free)
