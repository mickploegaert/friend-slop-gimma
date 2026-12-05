extends Control
## Shop screen. Opened by ShopCounter via group "shop_ui" -> open_shop(shop).
## Buy / sell tabs with product cards, a confirm dialog with quantity, and feedback.

const THEME := preload("res://ui/theme/paradise_theme.tres")
const Result := preload("res://systems/economy/economy.gd").Result

var shop: ShopData
var selling := false

var _accent: ColorRect
var _title: Label
var _tagline: Label
var _cash: Label
var _buy_tab: Button
var _sell_tab: Button
var _grid: GridContainer
var _empty: Label
var _feedback: Label
var _feedback_tween: Tween
# confirm dialog
var _confirm: Control
var _c_icon: TextureRect
var _c_title: Label
var _c_desc: Label
var _c_qty: Label
var _c_total: Label
var _c_button: Button
var _pending_entry: ShopEntry
var _pending_item: ItemData
var _qty := 1
var _max_qty := 1


func _ready() -> void:
	add_to_group("shop_ui")
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()
	Economy.cash_changed.connect(func(_c: int, _d: int) -> void: _update_cash())


func open_shop(new_shop: ShopData) -> void:
	if visible or not GameManager.open_menu(self):
		return
	shop = new_shop
	selling = false
	visible = true
	_confirm.visible = false
	_feedback.visible = false
	_accent.color = shop.accent_color
	_title.text = shop.display_name.to_upper()
	_tagline.text = shop.tagline
	_sell_tab.visible = shop.buys_from_player
	_refresh()
	Sfx.play("click")


## Esc (via GameManager) closes the confirm dialog first, then the shop.
func close() -> void:
	if _confirm.visible:
		_confirm.visible = false
		return
	visible = false
	GameManager.close_menu(self)


# ---------------------------------------------------------------- actions

func request_buy(entry: ShopEntry) -> void:
	_pending_entry = entry
	_pending_item = entry.item
	var stock := shop.stock_of(entry)
	_max_qty = mini(99, PlayerInventory.space_for(entry.item, 99))
	if stock >= 0:
		_max_qty = mini(_max_qty, stock)
	_open_confirm(tr("Buy: %s") % entry.item.display_name, tr("Confirm purchase"))


func request_sell(item: ItemData) -> void:
	_pending_entry = null
	_pending_item = item
	_max_qty = PlayerInventory.count(item)
	_open_confirm(tr("Sell: %s") % item.display_name, tr("Confirm sale"))


func set_quantity(q: int) -> void:
	_qty = clampi(q, 1, maxi(1, _max_qty))
	_c_qty.text = str(_qty)
	var unit := shop.price_of(_pending_entry) if _pending_entry else shop.sell_price(_pending_item)
	_c_total.text = (tr("Total: %s") if _pending_entry else tr("You get: %s")) % Economy.format_money(unit * _qty)
	if _pending_entry:
		_c_total.add_theme_color_override("font_color", Color(1, 0.82, 0.3) if Economy.cash >= unit * _qty else Color(1, 0.4, 0.4))


func confirm() -> Result:
	var result: Result
	if _pending_entry:
		result = shop.purchase(_pending_entry, _qty, PlayerInventory)
	else:
		result = shop.sell(_pending_item, _qty, PlayerInventory)
	_confirm.visible = false
	if result == Result.OK:
		var verb := tr("Bought") if _pending_entry else tr("Sold")
		_show_feedback("%s: %dx %s" % [verb, _qty, _pending_item.display_name], true)
		Sfx.play("coin")
	else:
		_show_feedback(Economy.message(result), false)
		Sfx.play("error")
	_refresh()
	return result


# ---------------------------------------------------------------- building

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1100, 680)
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	_accent = ColorRect.new()
	_accent.custom_minimum_size = Vector2(0, 6)
	root.add_child(_accent)
	var header := HBoxContainer.new()
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	titles.add_child(_title)
	_tagline = Label.new()
	_tagline.theme_type_variation = &"MutedLabel"
	titles.add_child(_tagline)
	_cash = Label.new()
	_cash.theme_type_variation = &"PriceLabel"
	_cash.add_theme_font_size_override("font_size", 28)
	header.add_child(_cash)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(16, 0)
	header.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = tr("Close (Esc)")
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)
	_buy_tab = _tab_button(tr("BUY"), false)
	tabs.add_child(_buy_tab)
	_sell_tab = _tab_button(tr("SELL"), true)
	tabs.add_child(_sell_tab)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var scroll_box := VBoxContainer.new()
	scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(scroll_box)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll_box.add_child(_grid)
	_empty = Label.new()
	_empty.theme_type_variation = &"MutedLabel"
	_empty.text = tr("You have nothing this store wants to buy.")
	scroll_box.add_child(_empty)

	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.add_theme_font_size_override("font_size", 20)
	_feedback.visible = false
	root.add_child(_feedback)

	_build_confirm()


func _tab_button(text: String, sell: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(160, 0)
	b.pressed.connect(func() -> void:
		selling = sell
		Sfx.play("click")
		_refresh())
	return b


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.visible = false
	add_child(_confirm)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	_c_title = Label.new()
	_c_title.theme_type_variation = &"HeaderLabel"
	_c_title.add_theme_font_size_override("font_size", 24)
	_c_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_c_title)
	_c_icon = TextureRect.new()
	_c_icon.custom_minimum_size = Vector2(0, 110)
	_c_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_c_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(_c_icon)
	_c_desc = Label.new()
	_c_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_c_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_c_desc.theme_type_variation = &"MutedLabel"
	v.add_child(_c_desc)
	var qrow := HBoxContainer.new()
	qrow.alignment = BoxContainer.ALIGNMENT_CENTER
	qrow.add_theme_constant_override("separation", 12)
	v.add_child(qrow)
	var minus := Button.new()
	minus.text = "  -  "
	minus.pressed.connect(func() -> void:
		set_quantity(_qty - 1)
		Sfx.play("tick"))
	qrow.add_child(minus)
	_c_qty = Label.new()
	_c_qty.custom_minimum_size = Vector2(60, 0)
	_c_qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_c_qty.add_theme_font_size_override("font_size", 26)
	qrow.add_child(_c_qty)
	var plus := Button.new()
	plus.text = "  +  "
	plus.pressed.connect(func() -> void:
		set_quantity(_qty + 1)
		Sfx.play("tick"))
	qrow.add_child(plus)
	_c_total = Label.new()
	_c_total.theme_type_variation = &"PriceLabel"
	_c_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_c_total.add_theme_font_size_override("font_size", 24)
	v.add_child(_c_total)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 12)
	v.add_child(brow)
	var cancel := Button.new()
	cancel.text = tr("Cancel")
	cancel.pressed.connect(func() -> void: _confirm.visible = false)
	brow.add_child(cancel)
	_c_button = Button.new()
	_c_button.theme_type_variation = &"GoldButton"
	_c_button.pressed.connect(confirm)
	brow.add_child(_c_button)


func _open_confirm(title: String, button_text: String) -> void:
	_c_title.text = title
	_c_icon.texture = _pending_item.icon
	_c_desc.text = _pending_item.description
	_c_button.text = button_text
	_c_button.theme_type_variation = &"GoldButton" if _pending_entry else &"PinkButton"
	set_quantity(1)
	_confirm.visible = true
	Sfx.play("click")


# ---------------------------------------------------------------- content

func _refresh() -> void:
	if shop == null:
		return
	_update_cash()
	_buy_tab.theme_type_variation = &"GoldButton" if not selling else &""
	_sell_tab.theme_type_variation = &"PinkButton" if selling else &""
	for c in _grid.get_children():
		c.queue_free()
	if selling:
		var any := false
		for t in PlayerInventory.totals():
			if shop.accepts(t.item):
				any = true
				_grid.add_child(_card(t.item, shop.sell_price(t.item), tr("You have: %d") % t.amount, tr("Sell"), true,
					func() -> void: request_sell(t.item)))
		_empty.visible = not any
	else:
		_empty.visible = false
		for e in shop.entries:
			var stock := shop.stock_of(e)
			var price := shop.price_of(e)
			var card := _card(e.item, price, tr("Stock: %s") % ("∞" if stock < 0 else str(stock)), tr("Buy"), false,
				func() -> void: request_buy(e))
			if shop.locked(e):  # GDD §8: for famous hunters only
				var lb: Button = card.find_child("Action", true, false)
				lb.disabled = true
				lb.text = tr("For a %s") % Fame.title(e.min_fame)
			elif stock == 0:
				var b: Button = card.find_child("Action", true, false)
				b.disabled = true
				b.text = tr("Sold out")
			_grid.add_child(card)


func _card(item: ItemData, price: int, info: String, action: String, sell: bool, on_press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = Vector2(340, 170)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = Vector2(88, 88)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var name_label := Label.new()
	name_label.text = item.display_name
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_label)
	var cat := Label.new()
	cat.theme_type_variation = &"MutedLabel"
	cat.text = item.category_name().to_upper()
	cat.add_theme_color_override("font_color", item.category_color())
	v.add_child(cat)
	var desc := Label.new()
	desc.theme_type_variation = &"MutedLabel"
	desc.text = item.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.max_lines_visible = 2
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.custom_minimum_size = Vector2(200, 0)
	v.add_child(desc)
	var row := HBoxContainer.new()
	v.add_child(row)
	var price_label := Label.new()
	price_label.theme_type_variation = &"PriceLabel"
	price_label.text = Economy.format_money(price)
	if not sell and Economy.cash < price:
		price_label.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
	row.add_child(price_label)
	var info_label := Label.new()
	info_label.theme_type_variation = &"MutedLabel"
	info_label.text = "  " + info
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info_label)
	var b := Button.new()
	b.name = "Action"
	b.text = action
	b.theme_type_variation = &"PinkButton" if sell else &"GoldButton"
	b.pressed.connect(on_press)
	row.add_child(b)
	return card


func _show_feedback(text: String, ok: bool) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", Color(0.45, 1, 0.55) if ok else Color(1, 0.45, 0.4))
	_feedback.visible = true
	_feedback.modulate.a = 1.0
	if _feedback_tween:
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(2.5)
	_feedback_tween.tween_property(_feedback, "modulate:a", 0.0, 0.6)


func _update_cash() -> void:
	_cash.text = Economy.format_money(Economy.cash)
