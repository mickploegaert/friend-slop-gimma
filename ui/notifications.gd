extends Control
## HUD: toasts (group "notifications", see Notify.push) and the tracker on the
## right with the tracked mission and the active random event.

const MAX_TOASTS := 4
const TOAST_SECONDS := 5.0

var history: Array[Dictionary] = []  ## {title, text}, newest last (tests, log)

var _toasts: VBoxContainer
var _tracker: VBoxContainer
var _mission_box: PanelContainer
var _event_box: PanelContainer
var _m_kind: Label
var _m_title: Label
var _m_objective: Label
var _m_progress: Label
var _e_title: Label
var _e_status: Label
var _tick := 0.0


func _ready() -> void:
	add_to_group("notifications")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = 20
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_build_tracker()


func push(title: String, text := "", color := Color(0.55, 0.8, 1)) -> void:
	history.append({"title": title, "text": text})
	if history.size() > 50:
		history.pop_front()
	while _toasts.get_child_count() >= MAX_TOASTS:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.07, 0.11, 0.92)
	s.border_color = color
	s.border_width_left = 6
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	s.content_margin_left = 16
	panel.add_theme_stylebox_override("panel", s)
	panel.custom_minimum_size = Vector2(460, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	panel.add_child(v)
	var t := _label(title, 20, color)
	v.add_child(t)
	if text != "":
		v.add_child(_label(text, 15, Color(0.88, 0.9, 0.93)))
	_toasts.add_child(panel)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_interval(TOAST_SECONDS)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var id := Missions.tracked
	_mission_box.visible = id != ""
	if id != "":
		var m := Missions.get_data(id)
		_m_kind.text = "MISSIE · %s" % m.kind_name().to_upper()
		_m_kind.add_theme_color_override("font_color", m.kind_color())
		_m_title.text = m.title
		_m_objective.text = m.objective
		var line := Missions.progress_text(id)
		var pos = Missions.target_position(id)
		var player := NpcDirector.player()
		if pos != null and player:
			line += "  ·  %d m" % int(player.global_position.distance_to(pos))
		if Missions.time_left(id) > 0.0:
			line += "  ·  ⏱ %s" % _time(Missions.time_left(id))
		_m_progress.text = line
	var ev: WorldEvent = WorldEvents.active[0] if not WorldEvents.active.is_empty() else null
	_event_box.visible = ev != null
	if ev:
		_e_title.text = "EVENT · %s" % ev.title
		_e_status.text = "%s  ·  ⏱ %s" % [ev.status(), _time(ev.time_left)]


func _build_tracker() -> void:
	_tracker = VBoxContainer.new()
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tracker.offset_top = 150  # below the money pop-ups
	_tracker.offset_right = -24
	_tracker.custom_minimum_size = Vector2(340, 0)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.add_theme_constant_override("separation", 8)
	add_child(_tracker)
	_mission_box = _box()
	var v: VBoxContainer = _mission_box.get_child(0)
	_m_kind = _label("", 13, Color.WHITE)
	_m_title = _label("", 19, Color(1, 0.84, 0.35))
	_m_objective = _label("", 15, Color(0.92, 0.93, 0.95))
	_m_progress = _label("", 14, Color(0.6, 0.85, 1))
	for l in [_m_kind, _m_title, _m_objective, _m_progress]:
		v.add_child(l)
	v.add_child(_label("J: journaal", 12, Color(0.6, 0.62, 0.66)))
	_event_box = _box()
	v = _event_box.get_child(0)
	_e_title = _label("", 17, Color(1, 0.45, 0.8))
	_e_status = _label("", 14, Color(0.92, 0.93, 0.95))
	v.add_child(_e_title)
	v.add_child(_e_status)


func _box() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.07, 0.11, 0.78)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	_tracker.add_child(p)
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 320
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _time(s: float) -> String:
	var t := maxi(0, ceili(s))
	return "%d:%02d" % [t / 60, t % 60]
