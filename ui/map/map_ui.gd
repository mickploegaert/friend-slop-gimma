class_name MapUi
extends MenuWindow
## The territory map (M) - GDD §13: "map with landmarks, not everything
## revealed". Parchment with the town, the trails, the rail line and the
## places out there; what you haven't ridden near yet stays blank. Shows you
## and your partners, where you reckon the bounty target is, and pings. Click
## the map to ping a spot for the posse.
## What you've uncovered is saved (Progression stats "map_row_<n>", a bit per cell).

const EXTENT := 260.0  ## metres from the centre of town to the map's edge
const CELL := 20.0
const CELLS := 26  ## per side (2 * EXTENT / CELL)
const REVEAL := 55.0  ## you see this far around you as you ride
const TOWN_KNOWN := 60.0  ## everybody knows their way around town
const LANDMARKS := [
	["Red Creek", Vector3(0, 0, 0)], ["Silver Mine", Vector3(-135, 0, -105)], ["Dry Gulch Ranch", Vector3(-30, 0, 135)],
	["Outlaw Camp", Vector3(95, 0, -85)], ["Your Camp", Vector3(-62, 0, 20)], ["Blackstone Canyon", Vector3(175, 0, 40)],
	["Pine Ridge", Vector3(-215, 0, 10)], ["Station", Vector3(0, 0, -44.5)], ["Trapper's Cabin", Vector3(-170, 0, 26)],
	["Dustfall Desert", Vector3(70, 0, 95), "region"],  # GDD §6: the open country south-east, where the ambushes and the caravan are
]

var canvas: Control
var _tick := 0.0


func _init() -> void:
	window_title = tr("Red Creek Territory")
	window_size = Vector2(760, 800)


func _ready() -> void:
	super()
	add_to_group("map_ui")


func _build_content() -> void:
	canvas = preload("res://ui/map/map_canvas.gd").new()
	canvas.map = self
	canvas.custom_minimum_size = Vector2(680, 680)
	canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(canvas)
	var hint := Label.new()
	hint.text = tr("Click to ping a spot for your posse (Z pings where you look).")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(1, 1, 1, 0.7)
	content.add_child(hint)
	Pings.changed.connect(func() -> void:
		if visible:
			canvas.queue_redraw())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	canvas.queue_redraw()


## Uncover the map around the local player a couple of times a second.
func _process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.5
	var me := Players.local()
	if me == null or get_tree().get_first_node_in_group("world_region") == null:
		return
	if reveal(me.global_position, REVEAL) and visible:
		canvas.queue_redraw()
	elif visible:
		canvas.queue_redraw()  # people move


## Marks every cell within `radius` of `p` as seen. True if anything new.
static func reveal(p: Vector3, radius: float) -> bool:
	var fresh := false
	var c := cell_of(p)
	var reach := ceili(radius / CELL)
	for row in range(maxi(0, c.y - reach), mini(CELLS, c.y + reach + 1)):
		var bits := Progression.stat("map_row_%d" % row)
		var was := bits
		for col in range(maxi(0, c.x - reach), mini(CELLS, c.x + reach + 1)):
			var centre := Vector2(-EXTENT + (col + 0.5) * CELL, -EXTENT + (row + 0.5) * CELL)
			if centre.distance_to(Vector2(p.x, p.z)) <= radius + CELL * 0.5:
				bits |= 1 << col
		if bits != was:
			Progression.add_stat("map_row_%d" % row, bits - was)
			fresh = true
	return fresh


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((p.x + EXTENT) / CELL), 0, CELLS - 1), clampi(floori((p.z + EXTENT) / CELL), 0, CELLS - 1))


static func is_seen(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() <= TOWN_KNOWN:
		return true
	var c := cell_of(p)
	return Progression.stat("map_row_%d" % c.y) & (1 << c.x) != 0


## Share of the territory you've seen (0..1), for the journal.
static func explored() -> float:
	var n := 0
	for row in CELLS:
		var bits := Progression.stat("map_row_%d" % row)
		for col in CELLS:
			if bits & (1 << col):
				n += 1
	return float(n) / (CELLS * CELLS)
