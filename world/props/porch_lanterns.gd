class_name PorchLanterns
extends Node3D
## The lanterns along Main Street's porches, lit after dark: a warm flame in
## the glass and a small light each (no shadows), flickering a little. The
## node is in "night_lights", so the day/night cycle turns it on and off; by
## day it costs nothing. (A script node, so the scenery batching leaves it be.)

const FLAME := Color(1.0, 0.72, 0.4)
const ENERGY := 1.3
const RANGE := 7.5

var _lights: Array[OmniLight3D] = []
var _t := 0.0
static var _flame: Mesh


## A lantern (kit "clutter/lantern", 0.68 m tall) standing at `base`.
func light(base: Vector3) -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = _flame_mesh()
	glow.position = base + Vector3(0, 0.34, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	var lamp := OmniLight3D.new()
	lamp.light_color = FLAME
	lamp.light_energy = ENERGY
	lamp.omni_range = RANGE
	lamp.shadow_enabled = false
	lamp.position = base + Vector3(0, 0.55, 0)
	add_child(lamp)
	_lights.append(lamp)


func _ready() -> void:
	add_to_group("night_lights")
	visible = false
	_match_the_hour.call_deferred()


## The cycle only switches night_lights when night falls or breaks: start right.
func _match_the_hour() -> void:
	var cycle := get_tree().get_first_node_in_group("day_night")
	visible = cycle != null and bool(cycle.get("is_night"))


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for i in _lights.size():
		_lights[i].light_energy = ENERGY * (1.0 + 0.08 * sin(_t * 8.0 + i * 1.7) * sin(_t * 2.9 + i * 0.6))


static func _flame_mesh() -> Mesh:
	if _flame == null:
		var box := BoxMesh.new()
		box.size = Vector3(0.1, 0.16, 0.1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = FLAME
		m.emission_enabled = true
		m.emission = FLAME
		m.emission_energy_multiplier = 2.5
		box.material = m
		_flame = box
	return _flame
