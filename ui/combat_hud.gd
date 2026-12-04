class_name CombatHud
extends Control
## Combat HUD: health bar, ammo counter, weapon slot strip, hit marker,
## damage vignette and the death screen. Listens to the player's Health and
## WeaponHolder; changes nothing itself.

const THEME := preload("res://ui/theme/paradise_theme.tres")

var player: CharacterBody3D
var weapons: WeaponHolder

var _hp_bar: ProgressBar
var _hp_label: Label
var _ammo_panel: PanelContainer
var _weapon_name: Label
var _ammo: Label
var _ammo_hint: Label
var _mags: Control  ## one small outline per spare magazine / speedloader / box, filled to its rounds
var _cylinder: Control  ## a revolver's cylinder, chamber by chamber (GDD §13 chamber HUD)
var _slots: HBoxContainer
var _slots_tween: Tween
var _hit: Control
var _hit_tween: Tween
var _vignette: TextureRect
var _vignette_tween: Tween
var _death: Control
var _death_count: Label
var _hit_color := Color.WHITE


func _ready() -> void:
	theme = THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	player = Players.local()
	if player == null:
		return
	weapons = player.weapons
	var h: Health = player.health
	h.damaged.connect(func(amount: int, _i: Dictionary) -> void:
		_update_health()
		_flash_damage(amount))
	h.revived.connect(_update_health)
	h.healed.connect(func(_a: int) -> void: _update_health())
	h.died.connect(func(_i: Dictionary) -> void: _show_death())
	player.respawned.connect(_on_respawned)
	weapons.weapon_changed.connect(func(_w: WeaponData) -> void:
		_update_ammo()
		_show_slots())
	weapons.ammo_changed.connect(_update_ammo)
	weapons.reload_started.connect(_update_ammo)
	weapons.reload_finished.connect(_update_ammo)
	weapons.hit_landed.connect(_show_hit)
	_update_health()
	_update_ammo()


func _update_health() -> void:
	var h: Health = player.health
	_hp_bar.max_value = h.max_health
	_hp_bar.value = h.health
	_hp_label.text = str(h.health)
	var col := Color(0.35, 0.9, 0.45).lerp(Color(1, 0.3, 0.3), 1.0 - h.fraction())
	(_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = col


func _update_ammo() -> void:
	var w := weapons.current
	_ammo_panel.visible = w != null
	if w == null:
		return
	_weapon_name.text = w.display_name()
	_cylinder.visible = is_cylinder(w)
	_cylinder.set_meta("loaded", weapons.magazine())
	_cylinder.set_meta("size", w.magazine_size)
	_cylinder.queue_redraw()
	if w.is_melee():
		_mags.visible = false
		_ammo.text = "∞"
		_ammo_hint.text = tr("LMB: strike")
		return
	_ammo.text = "%d / %d" % [weapons.magazine(), w.magazine_size]
	var empty := weapons.magazine() == 0
	_ammo.add_theme_color_override("font_color", Color(1, 0.4, 0.4) if empty else Color.WHITE)
	var spares := weapons.spares()
	_mags.visible = true
	_mags.set_meta("fills", spares)
	_mags.set_meta("cap", w.ammo.rounds)
	_mags.custom_minimum_size = Vector2(maxf(40.0, mini(spares.size(), 10) * 13.0), 26)
	_mags.queue_redraw()
	if weapons.reloading:
		_ammo_hint.text = tr("Loading...") if w.reload_per_round else tr("Reloading...")
	elif empty and weapons.can_reload():
		_ammo_hint.text = tr("R to reload")
	elif spares.is_empty():
		_ammo_hint.text = (tr("Empty - buy %s") if empty else tr("No spares - buy %s")) % w.ammo.display_name.to_lower()
	else:
		_ammo_hint.text = tr("%d× %s  ·  %d rounds") % [spares.size(), w.ammo.display_name.to_lower(), weapons.reserve()]


## A six-gun shows its cylinder instead of just a number.
static func is_cylinder(w: WeaponData) -> bool:
	return w != null and not w.is_melee() and w.magazine_size == 6 and not w.reload_per_round


## Chambers round the cylinder: brass = loaded, dark = spent. The one at the
## top fires next; the cylinder turns a click with every shot.
func _draw_cylinder() -> void:
	var n: int = _cylinder.get_meta("size", 6)
	var loaded: int = _cylinder.get_meta("loaded", 0)
	var c := _cylinder.size / 2.0
	_cylinder.draw_circle(c, 29.0, Color(0.18, 0.17, 0.16, 0.85))
	_cylinder.draw_arc(c, 29.0, 0, TAU, 40, Color(0.75, 0.7, 0.62, 0.9), 2.0)
	for i in n:  # clockwise from the top: the loaded ones come round first
		var a := -PI / 2 + TAU * i / n
		var p := c + Vector2(cos(a), sin(a)) * 18.0
		var full := i < loaded
		_cylinder.draw_circle(p, 7.5, Color(0.08, 0.07, 0.06))
		if full:
			_cylinder.draw_circle(p, 6.0, Color(0.85, 0.66, 0.3))
			_cylinder.draw_circle(p, 2.5, Color(0.6, 0.42, 0.2))
	_cylinder.draw_circle(c, 5.0, Color(0.55, 0.52, 0.48))


## Spare units right to left, fullest on the right: outline + fill height = rounds.
func _draw_mags() -> void:
	var fills: Array = _mags.get_meta("fills", [])
	var cap: int = maxi(1, _mags.get_meta("cap", 1))
	var n := mini(fills.size(), 10)
	for i in n:
		var r: int = fills[i]
		var x := _mags.size.x - (i + 1) * 13.0
		var box := Rect2(x + 2, 3, 9, 20)
		_mags.draw_rect(box, Color(0, 0, 0, 0.35))
		var h := box.size.y * float(r) / cap
		_mags.draw_rect(Rect2(box.position.x, box.end.y - h, box.size.x, h), Color(1, 0.82, 0.3) if r == cap else Color(0.95, 0.65, 0.3))
		_mags.draw_rect(box, Color(1, 1, 1, 0.8), false, 1.5)
	if fills.size() > 10:
		_mags.draw_string(get_theme_default_font(), Vector2(0, 19), "+%d" % (fills.size() - 10), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)


func _show_slots() -> void:
	for c in _slots.get_children():
		c.queue_free()
	if player.dead:
		return
	for w in weapons.owned():
		var l := Label.new()
		l.text = "%d  %s" % [w.slot, w.display_name()]
		l.add_theme_font_size_override("font_size", 15)
		var active := w == weapons.current
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 0.82, 0.3, 0.95) if active else Color(0.06, 0.09, 0.14, 0.8)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(6)
		l.add_theme_stylebox_override("normal", sb)
		l.add_theme_color_override("font_color", Color(0.15, 0.1, 0.02) if active else Color(0.85, 0.88, 0.9))
		_slots.add_child(l)
	_slots.modulate.a = 1.0
	if _slots_tween:
		_slots_tween.kill()
	_slots_tween = create_tween()
	_slots_tween.tween_interval(1.8)
	_slots_tween.tween_property(_slots, "modulate:a", 0.0, 0.5)


func _show_hit(_damage: int, killed: bool, headshot: bool) -> void:
	_hit_color = Color(1, 0.25, 0.25) if killed else (Color(1, 0.8, 0.3) if headshot else Color.WHITE)
	_hit.queue_redraw()
	_hit.modulate.a = 1.0
	_hit.scale = Vector2.ONE * (1.4 if killed else 1.0)
	if _hit_tween:
		_hit_tween.kill()
	_hit_tween = create_tween()
	_hit_tween.tween_property(_hit, "modulate:a", 0.0, 0.25).set_delay(0.08)


func _flash_damage(amount: int) -> void:
	if _vignette_tween:
		_vignette_tween.kill()
	_vignette.modulate.a = clampf(0.35 + amount / 40.0, 0.35, 1.0)
	_vignette_tween = create_tween()
	_vignette_tween.tween_property(_vignette, "modulate:a", 0.0, 0.8)


func _show_death() -> void:
	_death.visible = true
	_death.modulate.a = 0.0
	create_tween().tween_property(_death, "modulate:a", 1.0, 0.8)
	var left := ceili(player.respawn_delay)
	while left > 0 and _death.visible:
		_death_count.text = tr("The doc patches you up in %d...") % left
		await get_tree().create_timer(1.0).timeout
		left -= 1


func _on_respawned(fee: int) -> void:
	_death.visible = false
	var msg := tr("You come to. The doc charged %s for the stitches.") % Economy.format_money(fee) if fee > 0 \
		else tr("You come to. You were too broke to bill, so the doc did it for free.")
	get_tree().call_group("hud", "show_message", msg)


# ---------------------------------------------------------------- building

func _build() -> void:
	_vignette = TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.8, 0, 0, 0))
	g.set_color(1, Color(0.8, 0, 0, 0.75))
	g.add_point(0.55, Color(0.8, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	_vignette.texture = gt
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)

	# health, bottom left
	var hp := PanelContainer.new()
	hp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hp.position = Vector2(20, -74)
	hp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hp.offset_left = 20
	hp.offset_bottom = -20
	add_child(hp)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	hp.add_child(hrow)
	var heart := Label.new()
	heart.text = "♥"
	heart.add_theme_font_size_override("font_size", 26)
	heart.add_theme_color_override("font_color", Color(1, 0.35, 0.45))
	hrow.add_child(heart)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(220, 22)
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.12, 0.9)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.9, 0.45)
	fill.set_corner_radius_all(6)
	_hp_bar.add_theme_stylebox_override("background", bg)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	hrow.add_child(_hp_bar)
	_hp_label = Label.new()
	_hp_label.custom_minimum_size = Vector2(40, 0)
	_hp_label.add_theme_font_size_override("font_size", 22)
	hrow.add_child(_hp_label)

	# ammo, bottom right
	_ammo_panel = PanelContainer.new()
	_ammo_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo_panel.offset_right = -20
	_ammo_panel.offset_bottom = -20
	add_child(_ammo_panel)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	_ammo_panel.add_child(av)
	_weapon_name = Label.new()
	_weapon_name.theme_type_variation = &"MutedLabel"
	_weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	av.add_child(_weapon_name)
	_ammo = Label.new()
	_ammo.add_theme_font_size_override("font_size", 34)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	av.add_child(_ammo)
	_cylinder = Control.new()
	_cylinder.name = "Cylinder"
	_cylinder.custom_minimum_size = Vector2(64, 64)
	_cylinder.size_flags_horizontal = Control.SIZE_SHRINK_END
	_cylinder.draw.connect(_draw_cylinder)
	av.add_child(_cylinder)
	_mags = Control.new()
	_mags.size_flags_horizontal = Control.SIZE_SHRINK_END
	_mags.draw.connect(_draw_mags)
	av.add_child(_mags)
	_ammo_hint = Label.new()
	_ammo_hint.add_theme_font_size_override("font_size", 14)
	_ammo_hint.add_theme_color_override("font_color", Color(1, 0.82, 0.3))
	_ammo_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	av.add_child(_ammo_hint)

	# weapon slots, bottom centre above the prompt
	_slots = HBoxContainer.new()
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots.add_theme_constant_override("separation", 6)
	_slots.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_slots.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slots.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slots.offset_bottom = -130
	_slots.modulate.a = 0.0
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slots)

	# hit marker
	_hit = Control.new()
	_hit.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit.modulate.a = 0.0
	_hit.draw.connect(func() -> void:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_hit.draw_line(d * 7, d * 15, _hit_color, 2.5, true))
	add_child(_hit)

	# death screen
	_death = Control.new()
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.visible = false
	add_child(_death)
	var red := ColorRect.new()
	red.color = Color(0.35, 0.02, 0.05, 0.7)
	red.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.add_child(red)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death.add_child(center)
	var title := Label.new()
	title.text = tr("YOU DIED")
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)
	_death_count = Label.new()
	_death_count.add_theme_font_size_override("font_size", 22)
	_death_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_death_count)
