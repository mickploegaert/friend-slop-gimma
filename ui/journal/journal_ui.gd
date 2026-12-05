extends MenuWindow
## Journal (J): missions (active / available / done / locked), career
## (level, requirements, contacts, milestones, recent events) and businesses.

var selected := ""  ## mission id shown in the detail pane
var tabs: TabContainer
var _list: VBoxContainer
var _detail: VBoxContainer
var _career: VBoxContainer
var _business: VBoxContainer


func _init() -> void:
	window_title = tr("Journal")
	window_size = Vector2(1100, 660)


func _ready() -> void:
	super()
	Missions.changed.connect(func() -> void:
		if visible:
			refresh())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _build_content() -> void:
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(func(_t: int) -> void:
		if visible:
			refresh())
	content.add_child(tabs)
	var missions := HBoxContainer.new()
	missions.name = tr("Missions")
	missions.add_theme_constant_override("separation", 12)
	tabs.add_child(missions)
	_list = _scroll(missions, 380)
	_detail = _scroll(missions, 0)
	_career = _scroll(tabs, 0, tr("Career"))
	_business = _scroll(tabs, 0, tr("Business"))


func _scroll(parent: Node, width: float, tab_name := "") -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.x = width
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0 else Control.SIZE_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if tab_name != "":
		s.name = tab_name
	parent.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	s.add_child(v)
	return v


func refresh() -> void:
	match tabs.current_tab:
		0:
			_refresh_missions()
		1:
			_refresh_career()
		2:
			_refresh_businesses()


# ---------------------------------------------------------------- missions

func _refresh_missions() -> void:
	clear(_list)
	var active := Missions.active_ids()
	var available := Missions.available()
	var done := Missions.completed_ids().filter(func(id: String) -> bool: return not id in available and not id in active)
	var locked := Missions.all().map(func(m: MissionData) -> String: return m.id).filter(
		func(id: String) -> bool: return not id in active and not id in available and not id in done)
	if selected == "" or Missions.get_data(selected) == null:
		selected = active[0] if not active.is_empty() else (available[0] if not available.is_empty() else "")
	if NpcModel.western:  # the story so far (Story autoload): act and what's next
		_list.add_child(label(tr("STORY - ACT %d: %s") % [Story.act(), Story.act_name()], 14, &"MutedLabel"))
		var next := label(Story.objective(), 14)
		next.autowrap_mode = TextServer.AUTOWRAP_WORD
		_list.add_child(next)
		# fame tier (GDD §8) and what the next one unlocks
		var t := Fame.tier()
		_list.add_child(label(tr("FAME: %s (%d)") % [Fame.title(), Progression.reputation], 14, &"MutedLabel"))
		var perk := label(tr("Next: %s at %d - %s") % [Fame.title(Fame.TIERS[t + 1]), Fame.TIERS[t + 1], Fame.perk(t + 1)] if t + 1 < Fame.TIERS.size()
			else tr("A legend. %s") % Fame.perk(t), 13)
		perk.autowrap_mode = TextServer.AUTOWRAP_WORD
		_list.add_child(perk)
		var seen := label(tr("Territory explored: %d%%") % roundi(MapUi.explored() * 100.0), 13)
		_list.add_child(seen)
	_section(tr("ACTIVE (%d/%d)") % [active.size(), Missions.MAX_ACTIVE], active, tr("No active missions."))
	_section(tr("AVAILABLE"), available, tr("Nothing available. Build up your reputation and contacts."))
	_section(tr("LOCKED"), locked.slice(0, 6), "")
	_section(tr("COMPLETED"), done, "")
	_refresh_detail()


func _section(title: String, ids: Array, empty: String) -> void:
	if ids.is_empty() and empty == "":
		return
	_list.add_child(label(title, 14, &"MutedLabel"))
	if ids.is_empty():
		_list.add_child(label(empty, 14, &"MutedLabel"))
	for id in ids:
		var m := Missions.get_data(id)
		var b := Button.new()
		b.text = "%s  %s" % ["▶" if Missions.tracked == id else "  ", m.title]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = id == selected
		b.add_theme_color_override("font_color", m.kind_color())
		b.pressed.connect(func() -> void:
			selected = id
			_refresh_missions())
		_list.add_child(b)


func _refresh_detail() -> void:
	clear(_detail)
	var m := Missions.get_data(selected)
	if m == null:
		return
	_detail.add_child(label("%s · opdrachtgever: %s%s" % [m.kind_name().to_upper(), m.giver, " · ILLEGAAL" if m.illegal else ""], 14, &"", m.kind_color()))
	_detail.add_child(label(m.title, 26, &"HeaderLabel"))
	_detail.add_child(label(m.description, 16))
	var obj := card()
	_detail.add_child(obj)
	var ov := VBoxContainer.new()
	obj.add_child(ov)
	ov.add_child(label("Opdracht: " + m.objective, 17, &"", Color(1, 0.84, 0.35)))
	var active := Missions.is_active(selected)
	if active:
		ov.add_child(label(Missions.progress_text(selected), 15))
		ov.add_child(bar(Missions.progress(selected), Missions.goal_count(selected), m.kind_color()))
		if Missions.time_left(selected) > 0.0:
			ov.add_child(label("Tijd over: %d s" % int(Missions.time_left(selected)), 15, &"", Color(1, 0.6, 0.5)))
	elif m.time_limit > 0.0:
		ov.add_child(label("Tijdslimiet: %d seconden" % int(m.time_limit), 15, &"MutedLabel"))
	var reward := []
	if m.reward_cash > 0:
		reward.append(Economy.format_money(m.reward_cash))
	if m.reward_reputation > 0:
		reward.append(tr("+%d reputation") % m.reward_reputation)
	if m.reward_contact != "":
		reward.append(tr("contact: %s") % Progression.CONTACTS.get(m.reward_contact, m.reward_contact).get_slice(" —", 0))
	_detail.add_child(label("Beloning: " + ", ".join(reward), 17, &"PriceLabel"))
	if Missions.times_completed(selected) > 0:
		_detail.add_child(label("%d× voltooid%s" % [Missions.times_completed(selected), " · herhaalbaar" if m.repeatable else ""], 14, &"MutedLabel"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_detail.add_child(buttons)
	if active:
		buttons.add_child(button("Volgen", func() -> void: Missions.track(selected), &"", Missions.tracked == selected))
		buttons.add_child(button("Stoppen", func() -> void: Missions.abandon(selected), &"PinkButton"))
	else:
		var why := Missions.why_unavailable(selected)
		if why != "" and why != Missions.DONE:
			_detail.add_child(label("🔒 " + why, 16, &"", Color(1, 0.55, 0.45)))
		buttons.add_child(button(tr("Accept"), _accept, &"GoldButton", why != ""))


func _accept() -> void:
	var err := Missions.accept(selected)
	show_status("Missie geaccepteerd." if err == "" else err, err == "")
	refresh()


# ---------------------------------------------------------------- career

func _refresh_career() -> void:
	clear(_career)
	var P := Progression
	_career.add_child(label("Level %d/%d: %s" % [P.level + 1, P.LEVELS.size(), P.title()], 28, &"HeaderLabel"))
	_career.add_child(label(P.LEVELS[P.level].perk, 15, &"MutedLabel"))
	_career.add_child(label(tr("Reputation: %d   ·   Net worth: %s") % [P.reputation, Economy.format_money(P.net_worth())], 17))
	var reqs := P.next_requirements()
	if not reqs.is_empty():
		_career.add_child(label("Naar %s:" % P.title(P.level + 1), 18, &"PriceLabel"))
		for r in reqs:
			var row := HBoxContainer.new()
			_career.add_child(row)
			var l := label("%s: %s / %s" % [r.label, Economy.format_money(r.have) if r.get("money") else str(r.have),
				Economy.format_money(r.need) if r.get("money") else str(r.need)], 15)
			l.custom_minimum_size.x = 330
			row.add_child(l)
			var b := bar(r.have, r.need, Color(0.45, 1, 0.55) if r.have >= r.need else Color(1, 0.82, 0.3))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
	_career.add_child(label("Contacten (%d/%d)" % [P.contacts.size(), P.CONTACTS.size()], 18, &"PriceLabel"))
	for id in P.CONTACTS:
		_career.add_child(label(("✔ " + P.CONTACTS[id]) if P.has_contact(id) else "• ???", 15, &"" if P.has_contact(id) else &"MutedLabel"))
	_career.add_child(label("Mijlpalen (%d/%d)" % [P.milestones.size(), P.MILESTONES.size()], 18, &"PriceLabel"))
	for m in P.MILESTONES:
		var done: bool = P.milestones.has(m.id)
		_career.add_child(label("%s %s  (%d/%d)" % ["✔" if done else "•", m.title, mini(P.stat(m.stat), m.target), m.target], 15, &"" if done else &"MutedLabel"))
	if not WorldEvents.history.is_empty():
		_career.add_child(label("Recente gebeurtenissen", 18, &"PriceLabel"))
		for h in WorldEvents.history.slice(-5):
			_career.add_child(label("%s — %s" % [h.title, h.outcome], 14, &"MutedLabel"))


# ---------------------------------------------------------------- businesses

func _refresh_businesses() -> void:
	clear(_business)
	_business.add_child(label("Beheer een zaak bij de balie ervan. Kopen kan daar ook.", 15, &"MutedLabel"))
	for b in Businesses.all():
		var c := card()
		_business.add_child(c)
		var v := VBoxContainer.new()
		c.add_child(v)
		var name_text: String = b.display_name + (tr("  (illegal)") if b.illegal else "")
		v.add_child(label(name_text, 19, &"", Color(1, 0.84, 0.35) if Businesses.is_owned(b.id) else Color.WHITE))
		v.add_child(label("📍 " + b.location, 14, &"MutedLabel"))
		if Businesses.is_owned(b.id):
			var s := Businesses.state(b.id)
			var stock := tr("Stock %d/%d · ") % [s.stock, Businesses.stock_capacity(b.id)] if b.supply_item else ""
			v.add_child(label(tr("%sTill %s · ~%s per hour · Upgrades %d/%d") % [stock, Economy.format_money(s.register),
				Economy.format_money(Businesses.income_per_hour(b.id)), s.upgrades, b.upgrades.size()], 15))
		else:
			var why := Businesses.why_locked(b.id)
			v.add_child(label(tr("For sale: %s%s") % [Economy.format_money(b.price), ("  ·  🔒 " + why) if why != "" else ""], 15,
				&"", Color(1, 0.55, 0.45) if why != "" else Color(0.6, 0.85, 1)))
