class_name ToolWheel
extends Control
## The weapon & tool wheel (GDD §13: "inventory wheel for weapons/tools").
## Hold the middle mouse button (or Left Alt), push the mouse toward a slice,
## let go: draw that gun, holster, throw the lasso or a stick of dynamite, or
## wrap a bandage. The camera stays put while it's open. The 1-4 keys and the
## G/Q/C shortcuts still work as before.

const RADIUS := 170.0
const INNER := 60.0
const PICK_DISTANCE := 30.0  ## mouse travel before a slice is picked

var slices: Array[Dictionary] = []  ## {kind, label, detail, weapon}
var choice := -1
var _aim := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	visible = false
	add_to_group("tool_wheel")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("tool_wheel") and not visible and _player_ready():
		open()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("tool_wheel") and visible:
		close(true)
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventMouseMotion:
		steer((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()  # no camera turning while choosing


func _player_ready() -> bool:
	var me := Players.local()
	return me != null and me.controls_enabled and not me.dead and GameManager.current_menu == null


func open() -> void:
	slices = build_slices()
	choice = -1
	_aim = Vector2.ZERO
	visible = true
	queue_redraw()


## What's on the wheel right now: holster, every gun you carry, then the tools you have.
func build_slices() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"kind": "holster", "label": tr("Holster"), "detail": ""}]
	var me := Players.local()
	if me == null:
		return list
	var holder: WeaponHolder = me.weapons
	for w: WeaponData in holder.owned():
		var detail := ""
		if not w.is_melee():
			detail = "%d" % (holder.magazine() if holder.current == w else w.magazine_size)
		list.append({"kind": "weapon", "label": tr(w.display_name()), "detail": detail, "weapon": w})
	if me.has_node("Lasso"):
		list.append({"kind": "lasso", "label": tr("Lasso"), "detail": ""})
	var dyn := PlayerInventory.count(load(Dynamite.ITEM) as ItemData)
	if dyn > 0:
		list.append({"kind": "dynamite", "label": tr("Dynamite"), "detail": "x%d" % dyn})
	var bait := PlayerInventory.count(load(Bait.ITEM) as ItemData)
	if bait > 0:
		list.append({"kind": "bait", "label": tr("Fool's gold"), "detail": "x%d" % bait})
	var band := PlayerInventory.count(load(me.BANDAGE) as ItemData)
	if band > 0:
		list.append({"kind": "bandage", "label": tr("Bandage"), "detail": "x%d" % band})
	return list


## Mouse movement points at a slice (the first slice is straight up, clockwise).
func steer(motion: Vector2) -> void:
	_aim = (_aim + motion).limit_length(RADIUS)
	if _aim.length() >= PICK_DISTANCE and not slices.is_empty():
		var ang := fposmod(atan2(_aim.x, -_aim.y), TAU)
		choice = int(ang / (TAU / slices.size())) % slices.size()
	queue_redraw()


func close(apply: bool) -> void:
	visible = false
	if apply and choice >= 0 and choice < slices.size():
		use(slices[choice])


func use(slice: Dictionary) -> void:
	var me := Players.local()
	if me == null:
		return
	match slice.kind:
		"holster":
			me.weapons.equip(null)
		"weapon":
			me.weapons.equip(slice.weapon)
		"lasso":
			(me.get_node("Lasso")).throw()
		"dynamite":
			Dynamite.throw_from(me)
		"bandage":
			me.use_bandage()
		"bait":
			Bait.drop_from(me)


func _draw() -> void:
	if slices.is_empty():
		return
	var n := slices.size()
	var step := TAU / n
	var font := get_theme_default_font()
	draw_circle(Vector2.ZERO, RADIUS + 6.0, Color(0.08, 0.06, 0.04, 0.55))
	for i in n:
		var a0 := -PI / 2.0 + i * step
		var pts := PackedVector2Array()
		for k in 13:
			var a := a0 + step * k / 12.0
			pts.append(Vector2(cos(a), sin(a)) * RADIUS)
		for k in range(12, -1, -1):
			var a := a0 + step * k / 12.0
			pts.append(Vector2(cos(a), sin(a)) * INNER)
		var picked := i == choice
		draw_colored_polygon(pts, Color(0.85, 0.6, 0.25, 0.75) if picked else Color(0.25, 0.18, 0.12, 0.7))
		draw_polyline(pts, Color(0.95, 0.85, 0.65, 0.6), 1.5)
		var mid := Vector2(cos(a0 + step / 2.0), sin(a0 + step / 2.0)) * (INNER + RADIUS) / 2.0
		var label: String = slices[i].label
		var fs := 16
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, mid + Vector2(-w / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var detail: String = slices[i].detail
		if detail != "":
			var dw := font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, mid + Vector2(-dw / 2.0, 17), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.6))
	draw_circle(Vector2.ZERO, INNER - 4.0, Color(0.1, 0.08, 0.05, 0.8))
	var centre := tr("Choose") if choice < 0 else String(slices[choice].label)
	var cw := font.get_string_size(centre, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, Vector2(-cw / 2.0, 5), centre, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.85, 0.5))
	draw_line(Vector2.ZERO, _aim.limit_length(INNER - 6.0), Color(1, 0.85, 0.5), 2.0)
