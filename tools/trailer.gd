extends SceneTree
## Dev tool: records the BOUNTY teaser trailer (GDD phase 10 "trailer") with Godot's
## Movie Maker: a camera flown through Red Creek shot by shot, with title cards.
## Needs a window (not --headless):
##   Godot_console.exe --path . --fixed-fps 30 \
##       --write-movie build/trailer/bounty_trailer.avi --script res://tools/trailer.gd
##   ffmpeg -i build/trailer/bounty_trailer.avi -c:v libx264 -crf 20 -pix_fmt yuv420p \
##       -c:a aac build/trailer/bounty_trailer.mp4
## Movie Maker films at the project's window override (1280x720) and ignores --resolution.
## For 1080p, record from a copy of the project with an override.cfg beside project.godot:
##   [display]
##   window/size/window_width_override=1920
##   window/size/window_height_override=1080
## (Not in the project itself: it would change everyone's window.)
## Tools can't name game classes that touch autoloads at compile time, so game
## nodes are driven by name (call/get/set).

const FPS := 30.0

## One shot: seconds, camera from (pos, look) to (pos, look), fov, hour of day,
## title and line under it, and what to set going when the shot starts.
var shots := [
	{"t": 6.5, "a": [Vector3(170, 62, 170), Vector3(0, 0, 0)], "b": [Vector3(95, 34, 95), Vector3(0, 2, 0)], "hour": 17.3,
		"title": "BOUNTY", "line": "A co-op Wild West bounty hunt", "big": true},
	{"t": 5.0, "a": [Vector3(-42, 2.3, 3.5), Vector3(40, 2, 0)], "b": [Vector3(4, 2.3, 3.5), Vector3(60, 2, -3)], "hour": 15.0,
		"title": "Red Creek", "line": "Folks work, drink, gamble and talk back"},
	{"t": 4.0, "a": [Vector3(-26.5, 2.0, -2.5), Vector3(-30, 1.5, -9.3)], "b": [Vector3(-28.8, 1.8, -5.6), Vector3(-30, 1.5, -9.3)], "hour": 15.2,
		"title": "Take a poster", "line": "Sixteen posters: two kept secret, one a legend"},
	{"t": 6.0, "a": [Vector3(118, 3.0, -62), Vector3(95, 1.5, -85)], "b": [Vector3(103, 2.2, -75), Vector3(93, 1.4, -87)], "hour": 16.0,
		"title": "Track them down", "line": "Alive pays more. Dead is easier.", "do": "gang"},
	{"t": 6.0, "a": [Vector3(126, 3.5, 40), Vector3(175, 4, 40)], "b": [Vector3(158, 3.0, 40), Vector3(205, 6, 40)], "hour": 16.3,
		"title": "Blackstone Canyon", "line": "Rifles on the ledges, loot behind the dynamite"},
	{"t": 5.5, "a": [Vector3(42, 9, 66), Vector3(78, 4, 100)], "b": [Vector3(62, 5, 84), Vector3(96, 3, 112)], "hour": 16.6,
		"title": "Dustfall Desert", "line": "Bones, stone arches and buzzards"},
	{"t": 5.0, "a": [Vector3(-186, 6.5, -10), Vector3(-199, 2.5, -22)], "b": [Vector3(-191, 4.8, -16), Vector3(-200, 2.3, -23)], "hour": 16.8,
		"title": "Pine Ridge", "line": "Hunt, skin, sell"},
	{"t": 6.0, "a": [Vector3(6, 1.75, -14.5), Vector3(-4, 1.0, -19)], "b": [Vector3(3, 1.75, -15.5), Vector3(-6, 1.1, -20)], "hour": 20.5,
		"title": "Then lose it all at the saloon", "line": "Poker, blackjack, roulette, liar's dice, whiskey", "do": "brawl"},
	{"t": 7.0, "a": [Vector3(-9, 1.9, -42.5), Vector3(-40, 2.0, -48)], "b": [Vector3(-7, 2.1, -41.5), Vector3(10, 2.0, -48)], "hour": 17.6,
		"title": "Guard the train", "line": "...or sell the schedule", "do": "train"},
	{"t": 7.0, "a": [Vector3(0, 3.5, 26), Vector3(0, 3, -10)], "b": [Vector3(0, 32, 62), Vector3(0, 0, -12)], "hour": 18.35,
		"title": "1-4 players. One town.", "line": "Every choice remembered."},
	{"t": 4.5, "end": true, "title": "BOUNTY", "line": "Wishlist on Steam", "big": true},
]

var cam: Camera3D
var fade: ColorRect
var title: Label
var line: Label
var main: Node


func _initialize() -> void:
	root.get_node("WorldEvents").enabled = false  # nothing random: the trailer sets its own scenes
	_run.call_deferred()


func _run() -> void:
	main = load("res://scenes/red_creek_main.tscn").instantiate()
	root.add_child(main)
	for h in main.find_children("*", "CanvasLayer", false, false):
		(h as CanvasLayer).visible = false
	var me := main.get_node("Player") as Node3D
	me.visible = false
	me.set("controls_enabled", false)
	me.global_position = Vector3(-60, 0.3, 26)  # out of the way, by the camp
	var bounties := root.get_node("Bounties")
	bounties.set("travel_chance", 0.0)
	bounties.set("modifier_chance", 0.0)
	bounties.set("twist_chance", 0.0)
	cam = Camera3D.new()
	main.add_child(cam)
	cam.current = true
	_overlay()
	for i in 30:  # let the town settle (not that the movie minds)
		await process_frame
	for s: Dictionary in shots:
		await _shot(s)
	quit()


func _shot(s: Dictionary) -> void:
	var cycle := root.get_tree().get_first_node_in_group("day_night")
	if cycle and s.has("hour"):
		cycle.set("hour", float(s.hour))
	if s.has("do"):
		_set_going(String(s.do))
	title.text = s.get("title", "")
	line.text = s.get("line", "")
	var big: bool = s.get("big", false)
	title.add_theme_font_size_override("font_size", 132 if big else 64)
	line.add_theme_font_size_override("font_size", 34 if big else 28)
	var frames := int(float(s.t) * FPS)
	for f in frames:
		var k := float(f) / maxf(1.0, frames - 1)
		if not s.get("end", false):
			var e := k * k * (3.0 - 2.0 * k)  # ease in and out
			var a: Array = s.a
			var b: Array = s.b
			cam.position = (a[0] as Vector3).lerp(b[0], e)
			var look := (a[1] as Vector3).lerp(b[1], e)
			if not cam.position.is_equal_approx(look):
				cam.look_at(look)
			cam.fov = s.get("fov", 62.0)
		var sec := float(f) / FPS
		var left := float(s.t) - sec
		# black only at the very start and on the end card; a quick dip between shots
		fade.color.a = 1.0 if s.get("end", false) else clampf(maxf(1.0 - sec / 0.35, 1.0 - left / 0.2), 0.0, 1.0)
		if s == shots[0]:
			fade.color.a = clampf(1.0 - sec / 1.6, 0.0, 1.0)
		var text_a := clampf(minf((sec - 0.5) / 0.6, (left - 0.4) / 0.5), 0.0, 1.0)
		title.modulate.a = text_a
		line.modulate.a = clampf(minf((sec - 1.0) / 0.6, (left - 0.4) / 0.5), 0.0, 1.0)
		await process_frame


## What a shot needs happening in front of the camera.
func _set_going(what: String) -> void:
	match what:
		"gang":  # a poster out on the card shark: his gang round the fire at the Outlaw Camp
			root.get_node("Bounties").call("accept", "card_shark")
		"brawl":  # somebody's had too much: chairs fly in the saloon
			var me := main.get_node("Player") as Node3D
			me.global_position = Vector3(-6, 0.3, -21)  # (the brawl starts round whoever's in there)
			var events := root.get_node("WorldEvents")
			events.enabled = true
			events.call("start", "brawl")
			events.enabled = false
		"train":  # rolling into the station
			var train := main.get_node("World/Train")
			train.set("state", "running")
			train.set("direction", 1.0)
			train.set("x", -62.0)


func _overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	main.add_child(layer)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 6)
	layer.add_child(box)
	title = _label(64, Color(1.0, 0.86, 0.55))
	line = _label(28, Color(0.96, 0.93, 0.86))
	box.add_child(title)
	box.add_child(line)
	var pad := Control.new()
	pad.custom_minimum_size.y = 70
	box.add_child(pad)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	l.add_theme_constant_override("outline_size", 14)
	l.modulate.a = 0.0
	return l
