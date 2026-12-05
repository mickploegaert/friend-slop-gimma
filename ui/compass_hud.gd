class_name CompassHud
extends Control
## The compass strip at the top of the screen (GDD §13: "compass at the top
## while travelling"). Shows N / NE / E ... as you turn, and - once a clue, a
## rumour or your binoculars have given you a lead - a gold marker for where
## you reckon the bounty target is, with the distance. A vague lead gets a
## wide, faint marker; a sighting a sharp one.

const SPAN := 180.0  ## degrees of heading visible across the strip
const W := 560.0
const H := 34.0
const POINTS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const GOLD := Color(1.0, 0.8, 0.3)

var heading := 0.0  ## degrees, 0 = north (-z), 90 = east (+x)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	custom_minimum_size = Vector2(W, H + 30)
	size = custom_minimum_size
	position = Vector2(-W / 2.0, 10)
	Bounties.lead_changed.connect(queue_redraw)
	Pings.changed.connect(queue_redraw)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_basis.z
	var h := rad_to_deg(atan2(fwd.x, -fwd.z))
	var me := Players.local()
	var riding: bool = me != null and me.get("mount") != null
	if absf(wrapf(h - heading, -180.0, 180.0)) > 0.2 or Bounties.lead != Vector3.INF or riding or not Pings.pings.is_empty():
		heading = h
		queue_redraw()


## Screen x (inside the strip) of a compass bearing, or NAN if it's behind you.
func x_of(bearing: float) -> float:
	var rel := wrapf(bearing - heading, -180.0, 180.0)
	if absf(rel) > SPAN / 2.0:
		return NAN
	return W / 2.0 + rel / (SPAN / 2.0) * (W / 2.0)


## Bearing (degrees) from `from` to `to`.
static func bearing(from: Vector3, to: Vector3) -> float:
	return rad_to_deg(atan2(to.x - from.x, -(to.z - from.z)))


func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.06, 0.04, 0.55))
	draw_rect(Rect2(0, 0, W, H), Color(0.75, 0.6, 0.4, 0.6), false, 1.5)
	var font := get_theme_default_font()
	for deg in range(0, 360, 15):
		var x := x_of(deg)
		if is_nan(x):
			continue
		var major := deg % 45 == 0
		draw_line(Vector2(x, H - (12 if major else 6)), Vector2(x, H), Color(0.9, 0.85, 0.75, 0.8 if major else 0.4), 1.5)
		if major:
			var label: String = POINTS[deg / 45]
			var fs := 18 if label.length() == 1 else 13
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(x - tw / 2.0, 17), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1, 0.45, 0.35) if label == "N" else Color(0.95, 0.9, 0.8))
	draw_line(Vector2(W / 2.0, 0), Vector2(W / 2.0, 6), Color.WHITE, 2.0)
	var me := Players.local()
	var horse: Node3D = me.get("mount") if me else null
	if horse and "stamina" in horse:  # riding: the horse's wind under the compass
		var bw := 120.0
		var y := H + 22.0
		draw_rect(Rect2(W / 2.0 - bw / 2.0, y, bw, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(W / 2.0 - bw / 2.0, y, bw * horse.stamina, 5), Color(0.9, 0.35, 0.25) if horse.blown else Color(0.85, 0.75, 0.5))
	if me:
		for id in Pings.pings:  # the posse's pings: a coloured diamond with the distance
			var pg: Dictionary = Pings.pings[id]
			var px := x_of(bearing(me.global_position, pg.position))
			if is_nan(px):
				continue
			var c: Color = pg.color
			draw_colored_polygon(PackedVector2Array([Vector2(px, H - 4), Vector2(px + 6, H + 3), Vector2(px, H + 10), Vector2(px - 6, H + 3)]), c)
			draw_string(font, Vector2(px + 8, H + 9), "%dm" % roundi(me.global_position.distance_to(pg.position)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
	if Bounties.lead == Vector3.INF or me == null:
		return
	var b := bearing(me.global_position, Bounties.lead)
	var rel := wrapf(b - heading, -180.0, 180.0)
	var dist := Vector2(Bounties.lead.x - me.global_position.x, Bounties.lead.z - me.global_position.z).length()
	var x := clampf(W / 2.0 + rel / (SPAN / 2.0) * (W / 2.0), 6.0, W - 6.0)
	var sure := clampf(1.0 - Bounties.lead_radius / 45.0, 0.25, 1.0)  # vague leads look faint
	var c := Color(GOLD, 0.45 + 0.55 * sure)
	var r := 7.0
	draw_colored_polygon(PackedVector2Array([Vector2(x, H - 2 * r - 2), Vector2(x + r, H - r - 2), Vector2(x, H - 2), Vector2(x - r, H - r - 2)]), c)
	var text := ("~%d m" if Bounties.lead_radius > 8.0 else "%d m") % roundi(dist)
	if absf(rel) > SPAN / 2.0:
		text = ("◀ " if rel < 0 else "") + text + (" ▶" if rel > 0 else "")
	var tw2 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(clampf(x - tw2 / 2.0, 0, W - tw2), H + 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)
