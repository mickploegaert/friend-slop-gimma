extends Node
## Day/night cycle: moves the sun (and the moon at night), tints sky, ambient
## light and fog, and turns on night lights:
## - every node in group "night_lights" is made visible at night
## - `night_glow_materials` fade their emission in at night (their .tres holds the night value)
## Hold T (action "debug_time_fast") to fast-forward.

signal night_changed(is_night: bool)

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
@export_range(0.0, 24.0, 0.1) var hour := 16.0
@export var day_length_minutes := 16.0
@export var fast_forward_multiplier := 40.0
@export var sun_yaw_degrees := -35.0
@export var night_glow_materials: Array[BaseMaterial3D] = []

const SUN_DAY := Color(1.0, 0.96, 0.88)
const SUN_LOW := Color(1.0, 0.6, 0.35)
const MOON := Color(0.55, 0.65, 1.0)
const SKY_TOP_DAY := Color(0.2, 0.5, 0.9)
const SKY_TOP_NIGHT := Color(0.02, 0.03, 0.09)
const HORIZON_DAY := Color(0.68, 0.86, 0.98)
const HORIZON_NIGHT := Color(0.06, 0.08, 0.16)
const HORIZON_SUNSET := Color(1.0, 0.58, 0.38)
const AMBIENT_DAY := Color(0.66, 0.74, 0.86)
const AMBIENT_NIGHT := Color(0.16, 0.2, 0.36)
const AMBIENT_SUNSET := Color(0.9, 0.62, 0.55)

var is_night := false
var _night_energy: Array[float] = []


func _ready() -> void:
	add_to_group("day_night")
	for m in night_glow_materials:
		_night_energy.append(m.emission_energy_multiplier)
	_apply(true)


func _process(delta: float) -> void:
	var speed := 24.0 / (day_length_minutes * 60.0)
	if Input.is_action_pressed("debug_time_fast"):
		speed *= fast_forward_multiplier
	hour = fmod(hour + delta * speed, 24.0)
	_apply(false)


func _apply(force: bool) -> void:
	var angle := (hour - 6.0) / 24.0 * TAU  # 0 at 06:00 (sunrise), PI at 18:00 (sunset)
	var elevation := sin(angle)
	var day := smoothstep(-0.1, 0.25, elevation)
	var twilight := clampf(1.0 - absf(elevation) / 0.3, 0.0, 1.0)

	var yaw := deg_to_rad(sun_yaw_degrees)
	if elevation > 0.0:
		sun.rotation = Vector3(-angle, yaw, 0.0)
		sun.light_color = SUN_LOW.lerp(SUN_DAY, smoothstep(0.0, 0.45, elevation))
		sun.light_energy = 1.15 * smoothstep(0.0, 0.12, elevation)
	else:  # the same light acts as the moon, on the opposite side of the sky
		sun.rotation = Vector3(-(angle - PI), yaw, 0.0)
		sun.light_color = MOON
		sun.light_energy = 0.25 * smoothstep(0.0, 0.15, -elevation)

	var env := world_environment.environment
	var horizon := HORIZON_NIGHT.lerp(HORIZON_DAY, day).lerp(HORIZON_SUNSET, twilight * 0.85)
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = SKY_TOP_NIGHT.lerp(SKY_TOP_DAY, day)
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = horizon.darkened(0.5)
	env.ambient_light_color = AMBIENT_NIGHT.lerp(AMBIENT_DAY, day).lerp(AMBIENT_SUNSET, twilight * 0.5)
	env.fog_light_color = horizon

	for i in night_glow_materials.size():
		night_glow_materials[i].emission_energy_multiplier = _night_energy[i] * (1.0 - day)

	var night := elevation < -0.02
	if night != is_night or force:
		is_night = night
		for light in get_tree().get_nodes_in_group("night_lights"):
			light.visible = night
		night_changed.emit(night)
