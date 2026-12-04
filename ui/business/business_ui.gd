extends MenuWindow
## Manage one business (opened at its desk, group "business_ui"): buy it,
## stock it, empty the register, buy upgrades.

var business_id := ""
var _body: VBoxContainer


func _init() -> void:
	window_size = Vector2(980, 720)


func _ready() -> void:
	super()
	add_to_group("business_ui")
	Businesses.business_changed.connect(func(id: String) -> void:
		if visible and id == business_id:
			refresh())
	Economy.cash_changed.connect(func(_c: int, _d: int) -> void:
		if visible:
			refresh())


func open_business(id: String) -> void:
	if Businesses.get_data(id) == null:
		return
	business_id = id
	open()


func _build_content() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)


func refresh() -> void:
	var b := Businesses.get_data(business_id)
	if b == null:
		return
	set_title(b.display_name)
	clear(_body)
	_body.add_child(label("%s\n📍 %s   ·   Jouw geld: %s" % [b.description, b.location, Economy.format_money(Economy.cash)], 15, &"MutedLabel"))
	if b.illegal:
		_body.add_child(label("⚠ Illegaal: %.0f%% kans op een inval per speluur zolang er voorraad of geld ligt." % (Businesses.raid_chance(business_id) * 100.0), 15, &"", Color(1, 0.5, 0.45)))
	if Businesses.is_owned(business_id):
		_owned(b)
	else:
		_for_sale(b)


func _for_sale(b: BusinessData) -> void:
	var c := card()
	_body.add_child(c)
	var v := VBoxContainer.new()
	c.add_child(v)
	v.add_child(label("TE KOOP: %s" % Economy.format_money(b.price), 24, &"PriceLabel"))
	var income := "~%s per speluur" % Economy.format_money(int(b.customers_per_hour * b.sale_price)) if b.supply_item \
		else "%s per speluur, zonder voorraad" % Economy.format_money(b.passive_per_hour)
	v.add_child(label("Verwachte inkomsten: %s" % income, 16))
	if b.supply_item:
		v.add_child(label("Verkoopt: %s (voor %s per stuk)" % [b.supply_item.display_name, Economy.format_money(b.sale_price)], 16, &"MutedLabel"))
	var locked := Businesses.why_locked(business_id)
	if locked != "":
		v.add_child(label("🔒 " + locked, 17, &"", Color(1, 0.55, 0.45)))
	v.add_child(button("Kopen", _buy, &"GoldButton", locked != "" or not Economy.can_afford(b.price)))


func _owned(b: BusinessData) -> void:
	var s := Businesses.state(business_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	if b.supply_item:
		var c := card()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		var cap := Businesses.stock_capacity(business_id)
		v.add_child(label("Voorraad: %d / %d %s" % [s.stock, cap, b.supply_item.display_name], 17))
		v.add_child(bar(s.stock, cap, Color(0.4, 0.75, 1)))
		var have := PlayerInventory.count(b.supply_item)
		v.add_child(button("Bijvullen uit inventory (%d)" % have, _restock, &"", have == 0 or s.stock >= cap))
		var n := mini(10, cap - s.stock)
		v.add_child(button("Bestel %d (%s)" % [n, Economy.format_money(n * Businesses.wholesale_price(business_id))], _order, &"", n <= 0))
	var c2 := card()
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c2)
	var v2 := VBoxContainer.new()
	c2.add_child(v2)
	var reg_cap := Businesses.register_capacity(business_id)
	v2.add_child(label("Kassa: %s / %s" % [Economy.format_money(s.register), Economy.format_money(reg_cap)], 17))
	v2.add_child(bar(s.register, reg_cap, Color(1, 0.82, 0.3)))
	v2.add_child(button("Kassa legen", _collect, &"GoldButton", s.register <= 0))
	if s.register >= reg_cap:
		v2.add_child(label("De kassa is vol: er wordt niets meer verdiend!", 14, &"", Color(1, 0.55, 0.45)))
	var stats := "Klanten: %.1f per uur · Prijs: %s · ~%s per uur · Verkocht: %d" % [Businesses.customers_per_hour(business_id),
		Economy.format_money(Businesses.sale_price(business_id)), Economy.format_money(Businesses.income_per_hour(business_id)), s.sold] \
		if b.supply_item else "Passief inkomen: %s per speluur" % Economy.format_money(Businesses.passive_per_hour(business_id))
	if s.raids > 0:
		stats += " · Invallen: %d" % s.raids
	_body.add_child(label(stats, 15, &"MutedLabel"))
	_body.add_child(label("Verbeteringen", 20, &"HeaderLabel"))
	for i in b.upgrades.size():
		var u: BusinessUpgrade = b.upgrades[i]
		var line := HBoxContainer.new()
		_body.add_child(line)
		var bought: bool = i < s.upgrades
		var text := "%s %s — %s" % ["✔" if bought else "•", u.title, u.description]
		if not u.unlocks.is_empty():
			text += " (speelt nieuwe opties vrij)"
		var l := label(text, 15, &"" if bought else &"MutedLabel", Color(0.5, 1, 0.6) if bought else Color(0, 0, 0, 0))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		if i == s.upgrades:
			line.add_child(button("Kopen (%s)" % Economy.format_money(u.cost), _upgrade, &"PinkButton", not Economy.can_afford(u.cost)))


func _buy() -> void:
	_result(Businesses.buy(business_id), "Gekocht! Welkom, baas.")


func _upgrade() -> void:
	_result(Businesses.upgrade(business_id), "Verbeterd!")


func _restock() -> void:
	var n := Businesses.restock_from(business_id, PlayerInventory)
	_result("" if n > 0 else "Niets om bij te vullen.", "%d stuks bijgevuld." % n)


func _order() -> void:
	var n := Businesses.order_stock(business_id, 10)
	_result("" if n > 0 else "Niet genoeg geld of geen ruimte.", "%d stuks besteld." % n)


func _collect() -> void:
	var amount := Businesses.collect(business_id)
	_result("" if amount > 0 else "De kassa is leeg.", "%s uit de kassa gehaald." % Economy.format_money(amount))


func _result(error: String, ok_text: String) -> void:
	refresh()
	show_status(ok_text if error == "" else error, error == "")
