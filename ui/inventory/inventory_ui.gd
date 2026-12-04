extends Control
## Inventory screen (Tab). Grid of slots on the left, details of the selected item on the right.

const THEME := preload("res://ui/theme/paradise_theme.tres")
const COLUMNS := 6

var _grid: GridContainer
var _cash_label: Label
var _detail_icon: TextureRect
var _detail_name: Label
var _detail_category: Label
var _detail_desc: Label
var _detail_value: Label
var _detail_stack: Label
var _footer: Label
var _selected := -1


func _ready() -> void:
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	PlayerInventory.changed.connect(_refresh)
	Economy.cash_changed.connect(func(_c: int, _d: int) -> void: _update_cash())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	if visible or not GameManager.open_menu(self):
		return
	visible = true
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	GameManager.close_menu(self)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 600)
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = tr("SADDLEBAGS")
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_cash_label = Label.new()
	_cash_label.theme_type_variation = &"PriceLabel"
	_cash_label.add_theme_font_size_override("font_size", 26)
	header.add_child(_cash_label)
	var close_btn := Button.new()
	close_btn.text = tr("Close (Tab)")
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	var detail := PanelContainer.new()
	detail.theme_type_variation = &"CardPanel"
	detail.custom_minimum_size = Vector2(300, 0)
	body.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(0, 140)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dv.add_child(_detail_icon)
	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 22)
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_detail_name)
	_detail_category = Label.new()
	_detail_category.theme_type_variation = &"MutedLabel"
	dv.add_child(_detail_category)
	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(_detail_desc)
	_detail_value = Label.new()
	_detail_value.theme_type_variation = &"PriceLabel"
	dv.add_child(_detail_value)
	_detail_stack = Label.new()
	_detail_stack.theme_type_variation = &"MutedLabel"
	dv.add_child(_detail_stack)

	_footer = Label.new()
	_footer.theme_type_variation = &"MutedLabel"
	root.add_child(_footer)


func _refresh() -> void:
	if not is_node_ready():
		return
	for c in _grid.get_children():
		c.queue_free()
	var slots := PlayerInventory.slots
	if _selected >= slots.size():
		_selected = slots.size() - 1
	if _selected < 0 and not slots.is_empty():
		_selected = 0
	for i in PlayerInventory.capacity:
		_grid.add_child(_slot_button(i, slots[i] if i < slots.size() else {}))
	_show_detail(slots[_selected] if _selected >= 0 else {})
	_update_cash()
	_footer.text = tr("%d / %d slots used   ·   Total value: $%d") % [slots.size(), PlayerInventory.capacity, PlayerInventory.total_value()]


func _slot_button(index: int, slot: Dictionary) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"SlotButton"
	b.custom_minimum_size = Vector2(96, 96)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if slot.is_empty():
		b.disabled = true
		b.modulate.a = 0.45
		return b
	var item: ItemData = slot.item
	b.icon = item.icon
	b.tooltip_text = item.display_name
	if index == _selected:
		b.add_theme_stylebox_override("normal", THEME.get_stylebox("pressed", "SlotButton"))
	if slot.amount > 1:
		var amount := Label.new()
		amount.text = "x%d" % slot.amount
		amount.add_theme_font_size_override("font_size", 15)
		amount.add_theme_color_override("font_outline_color", Color.BLACK)
		amount.add_theme_constant_override("outline_size", 5)
		amount.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
		b.add_child(amount)
	var strip := ColorRect.new()
	strip.color = item.category_color()
	strip.custom_minimum_size = Vector2(0, 4)
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.offset_left = 10
	strip.offset_right = -10
	strip.offset_top = 4
	strip.offset_bottom = 8
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(strip)
	b.pressed.connect(func() -> void:
		_selected = index
		_refresh())
	return b


func _show_detail(slot: Dictionary) -> void:
	if slot.is_empty():
		_detail_icon.texture = null
		_detail_name.text = tr("Empty")
		_detail_category.text = ""
		_detail_desc.text = tr("Your saddlebags are empty. Time to earn some money. Or lose it.")
		_detail_value.text = ""
		_detail_stack.text = ""
		return
	var item: ItemData = slot.item
	_detail_icon.texture = item.icon
	_detail_name.text = item.display_name
	_detail_category.text = item.category_name().to_upper()
	_detail_category.add_theme_color_override("font_color", item.category_color())
	_detail_desc.text = item.description
	if item.gear_slot != "":
		var me := Players.local()
		var worn: bool = me != null and (me.get("gear") as Dictionary).get(item.gear_slot) == item
		_detail_desc.text += "

" + Gear.describe(item) + "  ·  " + (tr("Wearing it") if worn else tr("Spare - you've got better"))
	_detail_value.text = tr("Value: $%d%s") % [item.value, "" if item.sellable else tr("  (can't be sold)")]
	_detail_stack.text = tr("Amount: %d  ·  Stack max: %d  ·  You have: %d") % [slot.amount, item.max_stack, PlayerInventory.count(item)]
	if item.rounds > 0:
		var f := PlayerInventory.rounds_in(item)
		_detail_stack.text += "
" + tr("Rounds in each: %s  (full = %d)") % [", ".join(f.map(func(r: int) -> String: return str(r))), item.rounds]


func _update_cash() -> void:
	if _cash_label:
		_cash_label.text = Economy.format_money(Economy.cash)

