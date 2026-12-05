extends Control
## Draws the territory for MapUi: parchment, hills, trails, the railway,
## landmarks, blank fog where you haven't been, then the lead, pings and the posse.

const PAPER := Color(0.86, 0.76, 0.58)
const FOG := Color(0.72, 0.62, 0.46)
const INK := Color(0.3, 0.2, 0.12)
const TRAIL := Color(0.55, 0.36, 0.2)
const GOLD := Color(0.85, 0.55, 0.1)

var map: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


## World (x, z) -> canvas pixels.
func to_map(p: Vector3) -> Vector2:
	var s := size.x / (MapUi.EXTENT * 2.0)
	return Vector2((p.x + MapUi.EXTENT) * s, (p.z + MapUi.EXTENT) * s)


func to_world(m: Vector2) -> Vector3:
	var s := size.x / (MapUi.EXTENT * 2.0)
	return Vector3(m.x / s - MapUi.EXTENT, 0, m.y / s - MapUi.EXTENT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Pings.ping(to_world(event.position))
		accept_event()


func _draw() -> void:
	var s := size.x / (MapUi.EXTENT * 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for h in RedCreekTown.HILLS:  # hills: brown rings
		var c := to_map(h[0])
		draw_circle(c, h[1] * s, Color(0.7, 0.55, 0.38))
		draw_arc(c, h[1] * s * 0.6, 0, TAU, 24, Color(0.55, 0.4, 0.27), 1.0)
	var canyon := to_map(RedCreekTown.CANYON)
	draw_rect(Rect2(canyon - Vector2(42, 12) * s, Vector2(84, 24) * s), Color(0.62, 0.36, 0.24))
	draw_circle(to_map(RedCreekTown.PINE_RIDGE), 34 * s, Color(0.42, 0.52, 0.32))
	for e: Vector3 in RedCreekTown.TRAIL_ENDS:  # trails out of town
		draw_dashed_line(to_map(RedCreekTown.trail_from(e)), to_map(e), TRAIL, 2.0, 6.0)
	draw_line(to_map(Vector3(-50, 0, 0)), to_map(Vector3(50, 0, 0)), TRAIL, 4.0)  # Main Street
	var rail_a := to_map(Vector3(-120, 0, -48))
	var rail_b := to_map(Vector3(118, 0, -48))
	draw_line(rail_a, rail_b, INK, 2.0)
	for i in 40:  # sleepers
		var x := rail_a.lerp(rail_b, i / 39.0)
		draw_line(x + Vector2(0, -3), x + Vector2(0, 3), INK, 1.0)
	draw_rect(Rect2(to_map(Vector3(-40, 0, -12)), Vector2(80, 24) * s), Color(0.5, 0.33, 0.2))  # the town blocks
	# fog: what you haven't seen stays blank
	var cell := MapUi.CELL * s
	for row in MapUi.CELLS:
		var bits := Progression.stat("map_row_%d" % row)
		for col in MapUi.CELLS:
			var centre := Vector3(-MapUi.EXTENT + (col + 0.5) * MapUi.CELL, 0, -MapUi.EXTENT + (row + 0.5) * MapUi.CELL)
			if bits & (1 << col) == 0 and Vector2(centre.x, centre.z).length() > MapUi.TOWN_KNOWN:
				draw_rect(Rect2(Vector2(col, row) * cell, Vector2(cell + 0.5, cell + 0.5)), FOG)
	var font := get_theme_default_font()
	for lm in MapUi.LANDMARKS:
		if not MapUi.is_seen(lm[1]):
			continue
		var at := to_map(lm[1])
		var region: bool = lm.size() > 2  # a stretch of country: big faded letters, no dot
		if not region:
			draw_circle(at, 4.0, INK)
		var text: String = tr(lm[0])
		var fs := 20 if region else 15
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at + Vector2(-w / 2.0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.55) if region else INK)
	draw_rect(Rect2(Vector2.ZERO, size), INK, false, 3.0)
	draw_string(font, Vector2(size.x - 30, 26), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
	if Bounties.lead != Vector3.INF:  # where you reckon the target is
		var lead := to_map(Bounties.lead)
		var r: float = maxf(8.0, Bounties.lead_radius * s)
		draw_arc(lead, r, 0, TAU, 32, GOLD, 2.0)
		draw_string(font, lead + Vector2(r + 3, 5), tr("Wanted"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
	for id in Pings.pings:
		var pg: Dictionary = Pings.pings[id]
		var at := to_map(pg.position)
		draw_circle(at, 6.0, pg.color)
		draw_arc(at, 10.0, 0, TAU, 16, pg.color, 2.0)
	var me := Players.local()
	for p in Players.all():  # the posse: arrows facing where they look
		var at := to_map(p.global_position)
		var fwd := Vector2(-p.global_basis.z.x, -p.global_basis.z.z).normalized()
		var side := Vector2(-fwd.y, fwd.x)
		var col := Color(0.75, 0.12, 0.1) if p == me else Color(0.15, 0.35, 0.75)
		draw_colored_polygon(PackedVector2Array([at + fwd * 10, at - fwd * 6 + side * 6, at - fwd * 6 - side * 6]), col)
