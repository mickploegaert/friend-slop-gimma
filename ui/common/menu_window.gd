class_name MenuWindow
extends Control
## Shared frame for simple menus (journal, business, choices): dimmed
## background, centred panel, title bar with close button. Subclasses fill
## `content` in _build_content() and use the small widget helpers below.

const THEME := preload("res://ui/theme/paradise_theme.tres")

var window_title := ""
var window_size := Vector2(980, 620)
var accent := Color(1, 0.82, 0.3)
var content: VBoxContainer
var status_label: Label
var _title_label: Label


func _ready() -> void:
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_frame()
	_build_content()


func open() -> bool:
	if visible or not GameManager.open_menu(self):
		return false
	visible = true
	status_label.text = ""
	refresh()
	Sfx.play("click")
	return true


func close() -> void:
	if not visible:
		return
	visible = false
	GameManager.close_menu(self)
	_on_close()


func set_title(t: String) -> void:
	_title_label.text = t


func show_status(text: String, good := true) -> void:
	status_label.text = text
	status_label.add_theme_color_override("font_color", Color(0.45, 1, 0.55) if good else Color(1, 0.45, 0.4))
	Sfx.play("coin" if good else "error")


# ---------------------------------------------------------------- for subclasses

func _build_content() -> void:
	pass


func refresh() -> void:
	pass


func _on_close() -> void:
	pass


static func label(text: String, size := 16, variation: StringName = &"", color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, on_press: Callable, variation: StringName = &"", disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, 40)
	b.disabled = disabled
	b.pressed.connect(on_press)
	return b


static func bar(value: float, max_value: float, color: Color, height := 14.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = maxf(max_value, 0.001)
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.12, 0.16, 0.9)
	bg.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(5)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fill)
	return p


static func card(color := Color(0.08, 0.11, 0.16, 0.95)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", s)
	return p


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------- frame

func _build_frame() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = window_size
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)
	var strip := ColorRect.new()
	strip.color = accent
	strip.custom_minimum_size = Vector2(0, 5)
	root.add_child(strip)
	var header := HBoxContainer.new()
	root.add_child(header)
	_title_label = label(window_title, 28, &"HeaderLabel")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	header.add_child(button(tr("Close (Esc)"), close))
	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	root.add_child(content)
	status_label = label("", 18)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status_label)
