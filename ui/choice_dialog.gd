extends MenuWindow
## Small question with buttons (events, NPC offers). Group "choice_dialog":
##   ask(title, text, ["Ja", "Nee"], func(choice: int): ...)   choice -1 = closed

var _text: Label
var _buttons: HBoxContainer
var _callback := Callable()


func _init() -> void:
	window_size = Vector2(640, 0)
	accent = Color(1, 0.45, 0.8)


func _ready() -> void:
	super()
	add_to_group("choice_dialog")


func _build_content() -> void:
	_text = label("", 19)
	_text.custom_minimum_size = Vector2(600, 0)
	content.add_child(_text)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 10)
	content.add_child(_buttons)


func ask(title: String, text: String, options: Array, callback: Callable) -> void:
	if visible:
		callback.call(-1)
		return
	set_title(title)
	_text.text = text
	clear(_buttons)
	for i in options.size():
		var b := button(options[i], choose.bind(i), &"GoldButton" if i == 0 else &"")
		b.custom_minimum_size.x = 150
		_buttons.add_child(b)
	_callback = callback
	if not open():
		_callback = Callable()
		callback.call(-1)


func choose(index: int) -> void:
	var cb := _callback
	_callback = Callable()
	close()
	if cb.is_valid():
		cb.call(index)


func _on_close() -> void:
	if _callback.is_valid():  # Esc / close button
		var cb := _callback
		_callback = Callable()
		cb.call(-1)
