extends Node
## Player settings (autoload "Settings"), saved to user://settings.cfg:
## volume per bus, mouse sensitivity and field of view, fullscreen, vsync, a
## graphics preset and rebound keys. Applied at start-up, whenever one changes, and to every
## sun / WorldEnvironment that enters the tree (so a new world picks them up).
##
## Graphics presets (docs/LAUNCH_PLAN.md §2) - "high" is the look as designed:
##   high    sun shadows in 4 cascades to 120 m, SSAO, MSAA 2x
##   medium  2 cascades to 80 m, softer filter, no SSAO, MSAA 2x
##   low     1 cascade to 45 m, no SSAO or MSAA, rendered at 77% with FSR

signal changed

const QUALITIES := ["low", "medium", "high"]
const BUSES := ["Master", "Music", "SFX", "Ambience", "UI"]
const DEFAULTS := {
	"volume": {"Master": 1.0, "Music": 1.0, "SFX": 1.0, "Ambience": 1.0, "UI": 1.0},
	"mouse_sensitivity": 0.12, "fov": 80.0, "fullscreen": false, "vsync": true, "quality": "high",
}

var path := "user://settings.cfg"
var volume: Dictionary = DEFAULTS.volume.duplicate()
var mouse_sensitivity: float = DEFAULTS.mouse_sensitivity
var fov: float = DEFAULTS.fov
var fullscreen: bool = DEFAULTS.fullscreen
var vsync: bool = DEFAULTS.vsync
var quality: String = DEFAULTS.quality
## Rebound keys: action -> "key:<physical keycode>" or "mouse:<button>". Actions
## not in here keep the project's default bindings.
var bindings := {}

## What can be rebound, in the order the settings window lists it.
const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump", "interact", "reload",
	"tool_wheel", "lasso", "throw_dynamite", "whistle", "binoculars", "bandage", "toggle_view", "holster", "map", "ping",
	"journal", "inventory"]


func _ready() -> void:
	load_settings()
	get_tree().node_added.connect(_on_node_added)
	Players.local_player_changed.connect(func(_p: Node3D) -> void: _apply_player())
	apply_all.call_deferred()


# ------------------------------------------------------------------ change

func set_volume(bus: String, v: float) -> void:
	volume[bus] = clampf(v, 0.0, 1.0)
	_apply_audio()
	_changed()


func set_mouse_sensitivity(v: float) -> void:
	mouse_sensitivity = clampf(v, 0.02, 0.5)
	_apply_player()
	_changed()


func set_fov(v: float) -> void:
	fov = clampf(v, 60.0, 110.0)
	_apply_player()
	_changed()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_display()
	_changed()


func set_vsync(on: bool) -> void:
	vsync = on
	_apply_display()
	_changed()


func set_quality(q: String) -> void:
	if not q in QUALITIES:
		return
	quality = q
	_apply_graphics()
	_changed()


## Binds `action` to one key or mouse button (replacing its keyboard/mouse
## events; gamepad events stay). Returns the other actions that use it too.
func rebind(action: String, event: InputEvent) -> Array[String]:
	var code := _event_code(event)
	if code == "" or not InputMap.has_action(action):
		return []
	bindings[action] = code
	_apply_binding(action, code)
	_changed()
	var clash: Array[String] = []
	for other in REBINDABLE:
		if other != action and _event_code(_first_event(other)) == code:
			clash.append(other)
	return clash


func reset_bindings() -> void:
	bindings.clear()
	InputMap.load_from_project_settings()
	_changed()


func _apply_binding(action: String, code: String) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			InputMap.action_erase_event(action, e)
	var parts := code.split(":")
	if parts[0] == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		InputMap.action_add_event(action, k)
	elif parts[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		InputMap.action_add_event(action, m)


static func _event_code(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return "key:%d" % code if code != KEY_NONE else ""
	if e is InputEventMouseButton:
		return "mouse:%d" % (e as InputEventMouseButton).button_index
	return ""


static func _first_event(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null


func reset() -> void:
	volume = DEFAULTS.volume.duplicate()
	mouse_sensitivity = DEFAULTS.mouse_sensitivity
	fov = DEFAULTS.fov
	fullscreen = DEFAULTS.fullscreen
	vsync = DEFAULTS.vsync
	quality = DEFAULTS.quality
	if not bindings.is_empty():
		bindings.clear()
		InputMap.load_from_project_settings()
	apply_all()
	_changed()


func _changed() -> void:
	save_settings()
	changed.emit()


# ------------------------------------------------------------------ apply

func apply_all() -> void:
	_apply_audio()
	_apply_display()
	_apply_graphics()
	_apply_player()


func _apply_audio() -> void:
	for bus in BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			var v: float = volume.get(bus, 1.0)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(i, v <= 0.001)


func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


## What the preset asks of the renderer.
func preset(q := quality) -> Dictionary:
	match q:
		"low":
			return {"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL, "shadow_distance": 45.0, "atlas": 2048, "soft": RenderingServer.SHADOW_QUALITY_HARD,
				"ssao": false, "msaa": Viewport.MSAA_DISABLED, "scale": 0.77, "scaling": Viewport.SCALING_3D_MODE_FSR}
		"medium":
			return {"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "shadow_distance": 80.0, "atlas": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
				"ssao": false, "msaa": Viewport.MSAA_2X, "scale": 1.0, "scaling": Viewport.SCALING_3D_MODE_BILINEAR}
	return {"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "shadow_distance": 1000.0,
		"atlas": int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)),
		"soft": int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2)),
		"ssao": true, "msaa": int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)), "scale": 1.0,
		"scaling": Viewport.SCALING_3D_MODE_BILINEAR}


func _apply_graphics() -> void:
	var p := preset()
	var vp := get_viewport()
	vp.msaa_3d = p.msaa
	vp.scaling_3d_mode = p.scaling
	vp.scaling_3d_scale = p.scale
	RenderingServer.directional_shadow_atlas_set_size(p.atlas, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(p.soft)
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_apply_sun(n as DirectionalLight3D)
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_apply_env(n as WorldEnvironment)


func _apply_sun(sun: DirectionalLight3D) -> void:
	if not is_instance_valid(sun) or not sun.shadow_enabled:
		return
	if not sun.has_meta("designed_distance"):  # the scene's own reach is the most "high" gets
		sun.set_meta("designed_distance", sun.directional_shadow_max_distance)
	var p := preset()
	sun.directional_shadow_mode = p.shadow_mode
	sun.directional_shadow_max_distance = minf(p.shadow_distance, sun.get_meta("designed_distance"))


func _apply_env(we: WorldEnvironment) -> void:
	if not is_instance_valid(we) or we.environment == null:
		return
	if not we.has_meta("designed_ssao"):  # remember what the scene asked for
		we.set_meta("designed_ssao", we.environment.ssao_enabled)
	we.environment.ssao_enabled = we.get_meta("designed_ssao") and preset().ssao


func _apply_player() -> void:
	var p := Players.local()
	if p:
		p.set("mouse_sensitivity", mouse_sensitivity)
		p.set("fov", fov)


func _on_node_added(n: Node) -> void:
	if n is DirectionalLight3D:
		_apply_sun.call_deferred(n)
	elif n is WorldEnvironment:
		_apply_env.call_deferred(n)


# ------------------------------------------------------------------ file

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for bus in BUSES:
		volume[bus] = clampf(float(cfg.get_value("audio", bus, volume[bus])), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.02, 0.5)
	fov = clampf(float(cfg.get_value("controls", "fov", fov)), 60.0, 110.0)
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("display", "vsync", vsync))
	var q := String(cfg.get_value("display", "quality", quality))
	quality = q if q in QUALITIES else quality
	if cfg.has_section("keys"):
		for action in cfg.get_section_keys("keys"):
			if action in REBINDABLE:
				bindings[action] = String(cfg.get_value("keys", action))
				_apply_binding(action, bindings[action])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in BUSES:
		cfg.set_value("audio", bus, volume[bus])
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "fov", fov)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "quality", quality)
	for action in bindings:
		cfg.set_value("keys", action, bindings[action])
	cfg.save(path)
