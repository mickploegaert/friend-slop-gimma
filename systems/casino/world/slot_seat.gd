class_name SlotSeat
extends CasinoSeat
## A slot machine you stand in front of. Pull the lever (drag it down with the
## mouse, or Space) or press the SPIN button; the reels behind the glass spin
## and stop one after another on the symbols SlotMachineGame already decided.
## Each machine has its own cabinet (`machine_theme`). Wins light it up; a
## jackpot sets off the bell, the candle on top and a shower of coins.
## Machine-local: front faces +Z, origin on the floor.

const SG := preload("res://systems/casino/slot_machine_game.gd")
const Kit := preload("res://systems/render/mesh_kit.gd")
const FACES := 12
const REEL_R := 0.16
const REEL_W := 0.13
const REEL_CENTER := Vector3(0, 1.24, 0.1)
const REEL_GAP := 0.148
const LEVER_PIVOT := Vector3(0.43, 1.02, 0.08)
const LEVER_LEN := 0.4
const PULL := 1.35  ## lever angle at the bottom
const STRIP: Array[int] = [0, 1, 5, 2, 0, 3, 1, 4, 2, 6, 0, 3]  ## symbols around a reel (every symbol present)
const THEMES := {
	"pobre": {"name": "POBRE DIABLO", "body": Color(0.6, 0.05, 0.09), "trim": Color(0.95, 0.74, 0.3), "panel": Color(0.12, 0.03, 0.05),
		"accent": Color(1, 0.75, 0.3), "neon": Color(1, 0.45, 0.2), "strip": Color(0.98, 0.95, 0.86), "flavour": "Hij accepteert alleen munten uit 1987."},
	"flamingo": {"name": "FLAMINGO FEVER", "body": Color(0.96, 0.5, 0.66), "trim": Color(0.2, 0.78, 0.76), "panel": Color(0.08, 0.05, 0.14),
		"accent": Color(0.3, 1, 0.95), "neon": Color(1, 0.3, 0.7), "strip": Color(0.99, 0.96, 0.98), "flavour": "Hij ruikt naar zonnebrand en wanhoop."},
	"tiki": {"name": "TIKI TREASURE", "body": Color(0.33, 0.19, 0.09), "trim": Color(0.35, 0.72, 0.32), "panel": Color(0.07, 0.05, 0.03),
		"accent": Color(1, 0.62, 0.15), "neon": Color(1, 0.55, 0.1), "strip": Color(0.97, 0.92, 0.8), "flavour": "De tiki kijkt je aan. Je kijkt terug. Je verliest."},
}

@export var machine_theme := "pobre"

var game := SlotMachineGame.new()
var bet := 10
var reels: Array[Node3D] = []
var lever: Node3D
var forced: Array[int] = []  ## tests: the next spin's symbols
var last_win := 0
var _theme: Dictionary
var _cabinet: Node3D  ## everything that shakes
var _bulbs: Array[StandardMaterial3D] = []
var _side_lights: Array[StandardMaterial3D] = []
var _payline: StandardMaterial3D
var _candle: StandardMaterial3D
var _glow: OmniLight3D
var _blur: Array[MeshInstance3D] = []
var _lcd: Label3D
var _topper_text: Label3D
var _buttons := {}  ## id -> MeshInstance3D (cap that presses down)
var _dragging := false
var _drag_y := 0.0
var _lights: Tween
var _idle := 0.0
var _spin_audio: AudioStreamPlayer3D


func _init() -> void:
	game_name = "Gokkast"
	view_position = Vector3(0.12, 1.52, 1.3)
	view_target = Vector3(0.05, 1.08, 0.0)
	view_fov = 52.0


## Reel angle at which strip face `k` sits on the pay line.
static func face_angle(k: int) -> float:
	return k * TAU / FACES


## The symbol currently on the pay line of a reel (what the player reads).
static func symbol_on_line(reel: Node3D) -> int:
	var k := int(round(wrapf(reel.rotation.x, 0.0, TAU) / (TAU / FACES))) % FACES
	return STRIP[(k + reel.get_meta("shift", 0)) % FACES]


func _setup() -> void:
	_theme = THEMES.get(machine_theme, THEMES.pobre)
	game_name = "Gokkast '%s'" % (_theme.name as String).capitalize()
	_cabinet = Node3D.new()
	_cabinet.name = "Cabinet"
	add_child(_cabinet)
	_build_cabinet()
	_build_reels()
	_build_lever()
	_build_lights()
	_spin_audio = AudioStreamPlayer3D.new()
	_spin_audio.stream = Sfx.get_stream("reel_spin")
	_spin_audio.bus = &"SFX"
	_spin_audio.unit_size = 2.5
	_spin_audio.position = REEL_CENTER
	add_child(_spin_audio)
	_update_lcd()


func _build_cabinet() -> void:
	var body: Color = _theme.body
	var trim: Color = _theme.trim
	var panel: Color = _theme.panel
	var chrome := Color(0.82, 0.83, 0.86)
	var t := []
	# base with a darker kick plate and a chrome coin tray
	Kit.bevel_box(t, Vector3(0, 0.42, 0), Vector3(0.7, 0.84, 0.6), 0.03, body)
	Kit.bevel_box(t, Vector3(0, 0.06, 0.02), Vector3(0.72, 0.12, 0.6), 0.02, body.darkened(0.45))
	Kit.bevel_box(t, Vector3(0, 0.3, 0.31), Vector3(0.42, 0.04, 0.12), 0.012, chrome)  # tray floor
	Kit.bevel_box(t, Vector3(0, 0.34, 0.365), Vector3(0.42, 0.08, 0.015), 0.006, chrome)  # tray lip
	for sx in [-1.0, 1.0]:
		Kit.bevel_box(t, Vector3(sx * 0.205, 0.34, 0.31), Vector3(0.015, 0.08, 0.12), 0.005, chrome)
	Kit.bevel_box(t, Vector3(0, 0.37, 0.301), Vector3(0.18, 0.08, 0.01), 0.004, Color(0.05, 0.05, 0.06))  # coin chute
	# belly glass (paytable), framed
	Kit.bevel_box(t, Vector3(0, 0.62, 0.3), Vector3(0.6, 0.3, 0.02), 0.01, trim)
	# button deck, slanted towards the player
	var deck_b := Basis(Vector3.RIGHT, 0.32)
	Kit.bevel_box(t, Vector3(0, 0.9, 0.36), Vector3(0.7, 0.06, 0.2), 0.02, panel.lightened(0.1), deck_b)
	Kit.bevel_box(t, Vector3(0, 0.86, 0.4), Vector3(0.72, 0.02, 0.2), 0.006, trim, deck_b)
	# upper cabinet around the reel window: frame pieces so the reels sit inside
	var win_w := 0.5
	var win_h := 0.28
	var wy := REEL_CENTER.y
	# hollow: a back block behind the drums, side walls and fills above/below them
	Kit.bevel_box(t, Vector3(0, wy, -0.165), Vector3(0.7, 0.62, 0.17), 0.03, body)
	for sx in [-1.0, 1.0]:
		Kit.bevel_box(t, Vector3(sx * 0.335, wy, 0.07), Vector3(0.03, 0.62, 0.36), 0.01, body)
	Kit.bevel_box(t, Vector3(0, (wy + 0.17 + 1.55) / 2, 0.07), Vector3(0.7, 1.55 - wy - 0.17, 0.36), 0.02, body)
	Kit.bevel_box(t, Vector3(0, (wy - 0.17 + 0.93) / 2, 0.07), Vector3(0.7, wy - 0.17 - 0.93, 0.36), 0.02, body)
	Kit.bevel_box(t, Vector3(0, wy + win_h / 2 + 0.085, 0.27), Vector3(0.66, 0.17, 0.08), 0.02, body.lightened(0.05))
	Kit.bevel_box(t, Vector3(0, wy - win_h / 2 - 0.07, 0.27), Vector3(0.66, 0.14, 0.08), 0.02, body.lightened(0.05))
	for sx in [-1.0, 1.0]:
		Kit.bevel_box(t, Vector3(sx * (win_w / 2 + 0.04), wy, 0.27), Vector3(0.08, win_h + 0.02, 0.08), 0.02, body.lightened(0.05))
	# chrome bezel around the window
	for p in [[Vector3(0, wy + win_h / 2 + 0.008, 0.315), Vector3(win_w + 0.04, 0.016, 0.012)], [Vector3(0, wy - win_h / 2 - 0.008, 0.315), Vector3(win_w + 0.04, 0.016, 0.012)],
			[Vector3(-win_w / 2 - 0.012, wy, 0.315), Vector3(0.016, win_h + 0.03, 0.012)], [Vector3(win_w / 2 + 0.012, wy, 0.315), Vector3(0.016, win_h + 0.03, 0.012)]]:
		Kit.bevel_box(t, p[0], p[1], 0.005, chrome)
	# dark reel box behind the window + separators between reels
	Kit.box(t, Vector3(0, wy, -0.075), Vector3(win_w + 0.1, 0.34, 0.01), Color(0.03, 0.03, 0.04))
	for sx in [-1.0, 1.0]:
		Kit.box(t, Vector3(sx * REEL_GAP / 2, wy, 0.2), Vector3(0.012, win_h, 0.16), Color(0.05, 0.05, 0.06))
		Kit.box(t, Vector3(sx * (win_w / 2 - 0.005), wy, 0.2), Vector3(0.01, win_h, 0.16), Color(0.05, 0.05, 0.06))
	Kit.box(t, Vector3(0, wy + win_h / 2 + 0.005, 0.2), Vector3(win_w, 0.01, 0.17), Color(0.05, 0.05, 0.06))
	Kit.box(t, Vector3(0, wy - win_h / 2 - 0.005, 0.2), Vector3(win_w, 0.01, 0.17), Color(0.05, 0.05, 0.06))
	# LCD strip under the window
	Kit.bevel_box(t, Vector3(0, wy - win_h / 2 - 0.075, 0.312), Vector3(0.44, 0.06, 0.01), 0.004, Color(0.02, 0.02, 0.03))
	# cap, the display block and a crown per machine
	Kit.bevel_box(t, Vector3(0, 1.58, 0.0), Vector3(0.74, 0.06, 0.56), 0.02, trim)
	Kit.bevel_box(t, Vector3(0, 1.75, 0.0), Vector3(0.68, 0.28, 0.5), 0.03, body)
	match machine_theme:
		"flamingo":  # rounded hood
			var hood := Kit.lathe(PackedVector2Array([Vector2(0.0, -0.22), Vector2(0.3, -0.22), Vector2(0.3, 0.1), Vector2(0.24, 0.2), Vector2(0.0, 0.23)]),
				[body.lightened(0.1), body.lightened(0.1), body.lightened(0.18), body.lightened(0.25)], 28, CasinoProps.vc(0.3), PI, TAU)
			mesh_node(_cabinet, hood, null, Vector3(0, 1.89, 0.0), "Hood").rotation.x = PI / 2
			Kit.bevel_box(t, Vector3(0, 1.9, 0.0), Vector3(0.64, 0.025, 0.48), 0.01, trim)
		"tiki":  # carved wooden totem face
			Kit.bevel_box(t, Vector3(0, 2.12, -0.02), Vector3(0.58, 0.46, 0.4), 0.05, body.lightened(0.1))
			for sx in [-1.0, 1.0]:
				Kit.bevel_box(t, Vector3(sx * 0.13, 2.2, 0.19), Vector3(0.13, 0.08, 0.04), 0.015, Color(0.95, 0.9, 0.75))  # eyes
				Kit.bevel_box(t, Vector3(sx * 0.13, 2.2, 0.205), Vector3(0.05, 0.05, 0.03), 0.01, Color(0.05, 0.04, 0.03))
				Kit.bevel_box(t, Vector3(sx * 0.33, 2.1, 0.0), Vector3(0.07, 0.5, 0.07), 0.02, trim)  # bamboo posts
			Kit.bevel_box(t, Vector3(0, 2.1, 0.21), Vector3(0.08, 0.12, 0.06), 0.02, body.lightened(0.2))  # nose
			Kit.bevel_box(t, Vector3(0, 2.0, 0.19), Vector3(0.3, 0.06, 0.04), 0.015, Color(0.85, 0.3, 0.15))  # mouth
			Kit.bevel_box(t, Vector3(0, 2.38, -0.02), Vector3(0.66, 0.07, 0.46), 0.03, trim)
		_:  # classic stepped marquee
			for i in 4:
				Kit.bevel_box(t, Vector3(0, 1.915 + i * 0.05, 0.0), Vector3(0.62 - i * 0.1, 0.05, 0.46 - i * 0.04), 0.015, body if i % 2 == 1 else trim)
	Kit.bevel_box(t, Vector3(0, 1.78, 0.25), Vector3(0.56, 0.18, 0.03), 0.01, panel)  # topper display
	mesh_node(_cabinet, Kit.build(t, CasinoProps.vc(0.32, 0.15)), null, Vector3.ZERO, "Body")
	# lit panels: paytable + topper display
	var belly := mesh_node(_cabinet, RouletteSeat._plane(Vector2(0.56, 0.26)), CasinoProps.glow(panel.lightened(0.05), 0.4), Vector3(0, 0.62, 0.312), "Paytable")
	belly.rotation.x = PI / 2
	var pay := Label3D.new()
	pay.text = "3× FLAMINGO  100×   ·   3× ZEVEN  50×\n3× BAR  25×   ·   3× BEL  15×\n3× SINAASAPPEL  10×   ·   3× CITROEN  7×   ·   3× KERS  6×\nBAR / ZEVEN gemengd  4×\n2 kersen  2×   ·   1 kers: inzet terug"
	pay.font_size = 36
	pay.pixel_size = 0.0006
	pay.outline_size = 0
	pay.modulate = (_theme.accent as Color) * 1.4
	pay.shaded = false
	pay.line_spacing = 4
	pay.position = Vector3(0, 0.62, 0.315)
	_cabinet.add_child(pay)
	_topper_text = Label3D.new()
	_topper_text.text = _theme.name
	_topper_text.font_size = 96
	_topper_text.pixel_size = 0.00055
	_topper_text.outline_size = 14
	_topper_text.outline_modulate = (_theme.neon as Color).darkened(0.5)
	_topper_text.modulate = (_theme.neon as Color) * 2.2
	_topper_text.shaded = false
	_topper_text.position = Vector3(0, 1.8, 0.268)
	_cabinet.add_child(_topper_text)
	var jp := Label3D.new()
	jp.text = "JACKPOT  100×"
	jp.font_size = 44
	jp.pixel_size = 0.0006
	jp.outline_size = 0
	jp.modulate = (_theme.accent as Color) * 1.8
	jp.shaded = false
	jp.position = Vector3(0, 1.73, 0.268)
	_cabinet.add_child(jp)
	_lcd = Label3D.new()
	_lcd.font_size = 34
	_lcd.pixel_size = 0.0006
	_lcd.outline_size = 0
	_lcd.modulate = Color(1.6, 0.35, 0.25)
	_lcd.shaded = false
	_lcd.position = Vector3(0, REEL_CENTER.y - 0.14 - 0.075, 0.318)
	_cabinet.add_child(_lcd)
	# glass over the reels: faint reflection
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.08)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	var gl := mesh_node(_cabinet, RouletteSeat._plane(Vector2(0.5, 0.28)), glass, Vector3(0, REEL_CENTER.y, 0.3), "Glass")
	gl.rotation.x = PI / 2
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# physical buttons on the deck
	for b in [["down", -0.22, Color(0.2, 0.5, 0.95), "−"], ["up", -0.1, Color(0.2, 0.5, 0.95), "+"], ["max", 0.03, Color(1, 0.75, 0.2), "MAX"], ["pull", 0.19, Color(0.95, 0.15, 0.2), "SPIN"]]:
		var cap := MeshInstance3D.new()
		var big: bool = b[0] == "pull"
		cap.mesh = Kit.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.04 if big else 0.03, 0.0), Vector2(0.04 if big else 0.03, 0.014), Vector2(0.032 if big else 0.024, 0.02), Vector2(0.0, 0.022)]),
			[b[2]], 20, CasinoProps.glow(b[2], 0.6))
		cap.material_override = CasinoProps.glow(b[2], 0.5)
		cap.basis = deck_b
		cap.position = Vector3(b[1], 0.925, 0.38)
		cap.name = "Button_" + b[0]
		cap.set_meta("base", cap.position)
		_cabinet.add_child(cap)
		_buttons[b[0]] = cap
		var l := Label3D.new()
		l.text = b[3]
		l.font_size = 40 if b[3].length() < 2 else 22
		l.pixel_size = 0.0007
		l.outline_size = 0
		l.modulate = Color(1, 1, 1)
		l.position = Vector3(0, 0.0235, 0)
		l.rotation.x = -PI / 2
		cap.add_child(l)


func _build_reels() -> void:
	var icons: Array[StandardMaterial3D] = []
	for icon in SG.ICONS:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/icons/slots/%s.svg" % icon)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.roughness = 0.45
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		icons.append(m)
	var strip: Color = _theme.strip
	var face_h := 2.0 * REEL_R * tan(PI / FACES)
	var drum_profile := PackedVector2Array([Vector2(0.0, -REEL_W / 2), Vector2(REEL_R, -REEL_W / 2), Vector2(REEL_R, REEL_W / 2), Vector2(0.0, REEL_W / 2)])
	var drum_mesh := Kit.lathe(drum_profile, [strip.darkened(0.3), strip, strip.darkened(0.3)], FACES, CasinoProps.vc(0.5))
	var blur_mat := StandardMaterial3D.new()
	var g := Gradient.new()
	g.set_color(0, Color(strip.r, strip.g, strip.b, 0.0))
	g.set_color(1, Color(strip.r, strip.g, strip.b, 0.0))
	g.add_point(0.5, Color(strip.r * 0.9, strip.g * 0.85, strip.b * 0.85, 0.92))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0)
	gt.fill_to = Vector2(0.5, 1)
	blur_mat.albedo_texture = gt
	blur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for r in 3:
		var reel := Node3D.new()
		reel.name = "Reel%d" % r
		reel.position = REEL_CENTER + Vector3((r - 1) * REEL_GAP, 0, 0)
		reel.set_meta("shift", r * 4)  # each reel starts the strip elsewhere
		_cabinet.add_child(reel)
		reels.append(reel)
		var drum := mesh_node(reel, drum_mesh, null)
		drum.rotation.z = PI / 2
		for k in FACES:
			var q := QuadMesh.new()
			q.size = Vector2(0.1, face_h * 0.88)
			var face := mesh_node(reel, q, icons[STRIP[(k + r * 4) % FACES]])
			face.basis = Basis(Vector3.RIGHT, -face_angle(k))
			face.position = face.basis * Vector3(0, 0, REEL_R + 0.002)
		reel.rotation.x = face_angle(randi() % FACES)
		var blur := mesh_node(_cabinet, RouletteSeat._plane(Vector2(REEL_W - 0.01, 0.3)), blur_mat.duplicate(), reel.position + Vector3(0, 0, REEL_R + 0.008), "Blur")
		blur.rotation.x = PI / 2
		blur.visible = false
		_blur.append(blur)


func _build_lever() -> void:
	var t := []
	var chrome := Color(0.85, 0.86, 0.9)
	Kit.bevel_box(t, LEVER_PIVOT + Vector3(-0.04, 0, 0), Vector3(0.05, 0.2, 0.16), 0.015, _theme.trim)  # mounting plate
	mesh_node(_cabinet, Kit.build(t, CasinoProps.vc(0.3, 0.6)), null, Vector3.ZERO, "LeverMount")
	lever = Node3D.new()
	lever.name = "Lever"
	lever.position = LEVER_PIVOT
	_cabinet.add_child(lever)
	var hub := mesh_node(lever, Kit.lathe(PackedVector2Array([Vector2(0.0, -0.03), Vector2(0.045, -0.03), Vector2(0.05, 0.0), Vector2(0.045, 0.03), Vector2(0.0, 0.03)]), [chrome], 16, CasinoProps.vc(0.15, 0.95)), null, Vector3.ZERO, "Hub")
	hub.rotation.z = PI / 2
	mesh_node(lever, cylinder(0.012, 0.015, LEVER_LEN, 10), mat(chrome, 0.15, 0.95), Vector3(0.02, LEVER_LEN / 2, 0), "Stick")
	var knob := SphereMesh.new()
	knob.radius = 0.045
	knob.height = 0.09
	var km := mat(Color(0.85, 0.06, 0.1), 0.12, 0.1)
	km.clearcoat_enabled = true
	mesh_node(lever, knob, km, Vector3(0.02, LEVER_LEN, 0), "Knob")


func _build_lights() -> void:
	var accent: Color = _theme.accent
	# marquee bulbs around the topper display
	var bulb := SphereMesh.new()
	bulb.radius = 0.014
	bulb.height = 0.028
	bulb.radial_segments = 8
	bulb.rings = 4
	for i in 14:
		var m := CasinoProps.glow(accent, 0.8)
		_bulbs.append(m)
		var pos: Vector3
		if i < 7:
			pos = Vector3(lerpf(-0.27, 0.27, i / 6.0), 1.885, 0.27)
		else:
			pos = Vector3(lerpf(-0.27, 0.27, (i - 7) / 6.0), 1.675, 0.27)
		mesh_node(_cabinet, bulb, m, pos, "Bulb")
	# light strips on the cabinet edges
	for sx in [-1.0, 1.0]:
		for i in 5:
			var m := CasinoProps.glow(_theme.neon, 0.6)
			_side_lights.append(m)
			mesh_node(_cabinet, CasinoSeat.cylinder(0.008, 0.008, 0.1, 6), m, Vector3(sx * 0.352, 1.02 + i * 0.11, 0.25), "EdgeLight")
	_payline = CasinoProps.glow(Color(1, 0.2, 0.25), 1.2)
	var line := mesh_node(_cabinet, RouletteSeat._box(Vector3(0.5, 0.004, 0.003)), _payline, Vector3(0, REEL_CENTER.y, 0.302), "PayLine")
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [-1.0, 1.0]:  # payline arrows
		var a := mesh_node(_cabinet, CasinoSeat.cylinder(0.0, 0.016, 0.03, 3), _payline, Vector3(sx * 0.27, REEL_CENTER.y, 0.312), "Arrow")
		a.rotation.z = sx * PI / 2
	# candle on top: dark until a jackpot
	_candle = CasinoProps.glow(Color(1, 0.2, 0.2), 0.0)
	var top_y := 2.46 if machine_theme == "tiki" else (2.15 if machine_theme == "flamingo" else 2.12)
	mesh_node(_cabinet, CasinoSeat.cylinder(0.03, 0.035, 0.09, 12), _candle, Vector3(0, top_y, 0.0), "Candle")
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 1.35, 0.65)
	_glow.light_color = accent
	_glow.light_energy = 0.15
	_glow.omni_range = 2.2
	add_child(_glow)


func _process(delta: float) -> void:
	if busy or _lights and _lights.is_running():
		return
	_idle += delta  # slow idle chase so the floor feels alive
	var step := int(_idle * 3.0)
	for i in _bulbs.size():
		_bulbs[i].emission_energy_multiplier = 1.4 if (i + step) % 4 == 0 else 0.6
	for i in _side_lights.size():
		_side_lights[i].emission_energy_multiplier = 0.4 + 0.4 * (0.5 + 0.5 * sin(_idle * 2.0 + i * 0.6))


# ---------------------------------------------------------------- input

func status() -> Array:
	return [(_theme.name as String), "Trek aan de hendel of druk op SPIN (Spatie)  ·  3 gelijke op de lijn wint  ·  BAR/7 mix 4×  ·  Kers: inzet terug",
		"Inzet %s" % Economy.format_money(bet)]


func _actions() -> Array:
	var i := SG.BETS.find(bet)
	return [action("down", KEY_LEFT, "←", "Lager", i > 0), action("up", KEY_RIGHT, "→", "Hoger", i < SG.BETS.size() - 1),
		action("max", KEY_M, "M", "Max", i < SG.BETS.size() - 1), action("pull", KEY_SPACE, "Spatie", "Spin", Economy.can_afford(bet))]


func _do(id: String) -> void:
	match id:
		"up", "down":
			bet = SG.BETS[clampi(SG.BETS.find(bet) + (1 if id == "up" else -1), 0, SG.BETS.size() - 1)]
			_press(id)
			Sfx.play("chip", 0.1)
			_update_lcd()
		"max":
			bet = SG.BETS[-1]
			_press("max")
			Sfx.play("chip", 0.1)
			_update_lcd()
		"pull":
			pull()


func _wheel(dir: int) -> void:
	do_action("up" if dir > 0 else "down")


## Drag the lever knob down with the mouse (let go past ~80% to spin), or click a button.
func _mouse(event: InputEventMouse) -> void:
	if busy:
		return
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and _near(lever.to_global(Vector3(0.02, LEVER_LEN, 0)), mb.position, 70.0):
			_dragging = true
			_drag_y = mb.position.y
		elif mb.pressed:
			for id in _buttons:
				if _near((_buttons[id] as Node3D).global_position, mb.position, 32.0):
					do_action(id)
					return
		elif not mb.pressed and _dragging:
			_dragging = false
			if lever.rotation.x > PULL * 0.8:
				_spin()
			else:
				_spring_back()
	elif _dragging and event is InputEventMouseMotion:
		var before := lever.rotation.x
		lever.rotation.x = clampf((event.position.y - _drag_y) * 0.006, 0.0, PULL)
		if int(lever.rotation.x * 6.0) != int(before * 6.0):
			Sfx.play("tick", 0.2, -8.0)


func _near(world: Vector3, screen: Vector2, px: float) -> bool:
	if camera == null:
		return false
	return camera.unproject_position(world).distance_to(screen) < px * get_viewport().get_visible_rect().size.y / 1080.0


func _press(id: String) -> void:
	var b: Node3D = _buttons.get(id)
	if b == null:
		return
	Sfx.play("button", 0.1)
	var base: Vector3 = b.get_meta("base")
	var t := create_tween()
	t.tween_property(b, "position", base - b.basis.y * 0.008, 0.05)
	t.tween_property(b, "position", base, 0.12)


## Space / SPIN: the full lever animation, then the spin.
func pull(with_lever := true) -> Result:
	if busy:
		return Result.INVALID_AMOUNT
	if not Economy.can_afford(bet):
		message(Economy.message(Result.INSUFFICIENT_FUNDS), LOSE)
		Sfx.play("error")
		return Result.INSUFFICIENT_FUNDS
	busy = true
	_press("pull")
	if not with_lever:
		_spin()
		return Result.OK
	Sfx.play("lever")
	var t := create_tween()
	t.tween_property(lever, "rotation:x", PULL, 0.3 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_spin)
	return Result.OK


func _spring_back() -> void:
	Sfx.play("lever_back", 0.1)
	create_tween().tween_property(lever, "rotation:x", 0.0, 0.7 / speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _spin() -> void:
	busy = true
	_spring_back()
	var r: Result = game.spin(bet, forced)
	forced = []
	if r != Result.OK:
		busy = false
		message(Economy.message(r), LOSE)
		Sfx.play("error")
		refresh_ui()
		return
	_run(game.last_symbols.duplicate(), game.last_payout)


func _run(symbols: Array, payout: int) -> void:
	busy = true
	last_win = 0
	_update_lcd()
	refresh_ui()
	_spin_audio.play()
	_chase(true)
	# a near miss on the big symbols makes the last reel tease a little longer
	var tease: bool = symbols[0] == symbols[1] and symbols[0] in [SG.Symbol.SEVEN, SG.Symbol.FLAMINGO, SG.Symbol.BAR]
	var done := {"n": 0}
	for i in 3:
		var reel := reels[i]
		var shift: int = reel.get_meta("shift", 0)
		var options: Array[int] = []
		for k in FACES:
			if STRIP[(k + shift) % FACES] == symbols[i]:
				options.append(k)
		var k: int = options[randi() % options.size()]
		var start := reel.rotation.x
		var spin_time := 1.25 + i * 0.45 + (1.1 if tease and i == 2 else 0.0)
		var turns := 4.0 + i * 1.5 + (2.0 if tease and i == 2 else 0.0)
		var target: float = face_angle(k) + TAU * ceil((start + TAU * turns - face_angle(k)) / TAU)  # whole turns: lands exactly on face k
		var blur := _blur[i]
		var t := create_tween()
		t.tween_property(reel, "rotation:x", start - 0.18, 0.12 / speed).set_trans(Tween.TRANS_SINE)  # wind-up
		t.tween_callback(func() -> void: blur.visible = true)
		t.tween_property(reel, "rotation:x", target, spin_time / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_callback(func() -> void: blur.visible = false).set_delay(spin_time * 0.72 / speed)
		t.tween_callback(func() -> void:
			Sfx.play("reel_stop", 0.08)
			_shake(0.004)
			done.n += 1
			if done.n == 3:
				_spin_audio.stop())
		if tease and i == 2:
			t.parallel().tween_callback(func() -> void:
				message("...", GOLD)
				_glow.light_energy = 0.8).set_delay((spin_time * 0.4) / speed)
	while done.n < 3:
		await get_tree().process_frame
	for reel in reels:
		reel.rotation.x = wrapf(reel.rotation.x, 0.0, TAU)
	_chase(false)
	await wait(0.2)
	var net := payout - bet
	last_win = payout
	_update_lcd()
	var tier := SG.tier(symbols)
	match tier:
		SG.Tier.JACKPOT:
			message("JACKPOT!  %s  +%s" % [SG.describe(symbols), Economy.format_money(net)], GOLD)
			await _jackpot()
		SG.Tier.BIG:
			message("BIG WIN!  %s  +%s" % [SG.describe(symbols), Economy.format_money(net)], WIN)
			Sfx.play("win")
			Sfx.play("coins_big")
			_coins(40, 1.0)
			await _flash(2.2, 1.0)
		SG.Tier.SMALL:
			message("%s  +%s" % [SG.describe(symbols), Economy.format_money(net)], WIN)
			Sfx.play("win")
			Sfx.play("coins")
			_coins(10, 0.6)
			await _flash(1.1, 0.5)
		SG.Tier.PUSH:
			message("%s" % SG.describe(symbols), GOLD)
			Sfx.play("push")
			Sfx.play("coins")
			await _flash(0.5, 0.3)
		_:
			message("Niets. Nog een keer?", LOSE)
			Sfx.play("lose")
	_glow.light_energy = 0.15
	busy = false
	refresh_ui()


func _update_lcd() -> void:
	if _lcd:
		_lcd.text = "INZET %s     WINST %s" % [Economy.format_money(bet), Economy.format_money(last_win)]


## Lights chase while spinning (fast) or stop.
func _chase(on: bool) -> void:
	if _lights:
		_lights.kill()
	if not on:
		return
	_lights = create_tween().set_loops(200)
	for s in 4:
		_lights.tween_callback(func() -> void:
			for i in _bulbs.size():
				_bulbs[i].emission_energy_multiplier = 2.2 if (i + s) % 4 == 0 else 0.4
			for i in _side_lights.size():
				_side_lights[i].emission_energy_multiplier = 1.8 if (i % 5) == (s + 1) % 5 else 0.3)
		_lights.tween_interval(0.07)


## Win flash: payline blinks, bulbs flash, warm light on the player.
func _flash(seconds: float, strength: float) -> void:
	if _lights:
		_lights.kill()
	_lights = create_tween()
	var steps := int(seconds / 0.12)
	for s in steps:
		_lights.tween_callback(func() -> void:
			var on := s % 2 == 0
			for m in _bulbs:
				m.emission_energy_multiplier = 3.0 if on else 0.6
			_payline.emission_energy_multiplier = 3.0 if on else 0.8
			_glow.light_energy = (0.6 + strength) if on else 0.3)
		_lights.tween_interval(0.12 / speed)
	_lights.tween_callback(func() -> void:
		_payline.emission_energy_multiplier = 1.2
		_glow.light_energy = 0.15)
	await _lights.finished


func _jackpot() -> void:
	Sfx.play("bell")
	Sfx.play("jackpot")
	Sfx.play("coins_big")
	_topper_text.text = "JACKPOT!"
	_candle.emission_energy_multiplier = 4.0
	var siren := OmniLight3D.new()
	siren.position = Vector3(0, 2.2, 0.3)
	siren.light_color = Color(1, 0.2, 0.15)
	siren.light_energy = 3.0
	siren.omni_range = 6.0
	add_child(siren)
	_coins(120, 1.6)
	var t := create_tween().set_loops(10)
	t.tween_property(siren, "light_color", Color(1, 0.85, 0.2), 0.15 / speed)
	t.tween_property(siren, "light_color", Color(1, 0.2, 0.15), 0.15 / speed)
	_shake(0.012)
	await _flash(3.6, 2.0)
	t.kill()
	siren.queue_free()
	_candle.emission_energy_multiplier = 0.0
	_topper_text.text = _theme.name


## Coins burst out of the tray (and for big wins, rain over the machine).
func _coins(amount: int, power: float) -> void:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 0.42, 0.34)
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = 1.6
	p.explosiveness = 0.75
	p.direction = Vector3(0, 1, 0.8)
	p.spread = 35.0
	p.initial_velocity_min = 1.2 * power
	p.initial_velocity_max = 2.6 * power
	p.gravity = Vector3(0, -6, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	var coin := CylinderMesh.new()
	coin.top_radius = 0.012
	coin.bottom_radius = 0.012
	coin.height = 0.003
	coin.radial_segments = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.8, 0.3)
	m.metallic = 0.9
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1, 0.7, 0.2)
	m.emission_energy_multiplier = 0.3
	coin.material = m
	p.mesh = coin
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Subtle shake of the whole cabinet (reel stops, jackpot).
func _shake(amount: float) -> void:
	var t := create_tween()
	for i in 4:
		t.tween_property(_cabinet, "position", Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)) * amount * (1.0 - i / 4.0), 0.03)
	t.tween_property(_cabinet, "position", Vector3.ZERO, 0.04)
