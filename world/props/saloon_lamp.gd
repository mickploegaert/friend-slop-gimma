class_name SaloonLamp
extends StaticBody3D
## An oil lamp hanging over a saloon table (GDD §11: "a player accidentally
## shoots a lamp and a fight breaks out"). One bullet brings it down: glass, a
## flare of burning oil, the light over that table goes out, and the room takes
## it personally (RedCreekTown starts a saloon brawl). Kitty hangs a new one a
## few minutes later. Only bullets touch it: nobody walks into it (layer 5).
## The node sits at the ceiling; the lamp hangs below it.

signal shattered(by: Node)

const LAYER := 16
const LANTERN := "res://assets/models/wild_west/clutter/lantern.fbx"
const RELIGHT := 180.0  ## seconds until Kitty's hung a new one
const GLOW := Color(1.0, 0.75, 0.45)
const ENERGY := 1.6

@export var hang := 0.22  ## chain below the ceiling
@export var drop := 2.03  ## ceiling to floor

var broken := false
var light: OmniLight3D
var _lantern: Node3D
var _health: Health


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	var chain := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, hang, 0.025)
	bm.material = NpcModel.mat(Color(0.15, 0.14, 0.13), 0.5, 0.6)
	chain.mesh = bm
	chain.position.y = -hang / 2.0
	add_child(chain)
	_lantern = (load(LANTERN) as PackedScene).instantiate() as Node3D
	_lantern.name = "Lantern"
	_lantern.scale = Vector3.ONE * 0.6
	add_child(_lantern)
	light = OmniLight3D.new()
	light.name = "Light"
	light.light_color = GLOW
	light.light_energy = ENERGY
	light.omni_range = 7.0
	add_child(light)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 0.42, 0.22)
	cs.shape = box
	cs.position.y = -hang - 0.2
	add_child(cs)
	_health = Health.new()
	_health.name = "Health"
	_health.max_health = 1
	add_child(_health)
	_health.died.connect(func(info: Dictionary) -> void: smash(info.get("source") as Node))
	_hang()


func _hang() -> void:
	_lantern.position = Vector3(0, -hang - 0.41, 0)  # 0.68 m tall at full size, its foot at the origin
	_lantern.rotation = Vector3.ZERO
	light.position = Vector3(0, -hang - 0.22, 0)
	light.light_color = GLOW
	light.light_energy = ENERGY


## Down it comes (`by`: whoever shot it; null when a partner's game says so).
func smash(by: Node) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	Sfx.play_at("glass", global_position + Vector3(0, -hang, 0), 0.9)
	var fall := create_tween().set_parallel()
	fall.tween_property(_lantern, "position:y", -drop + 0.02, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_lantern, "rotation", Vector3(1.45, 0.4, 0.0), 0.5)
	light.light_color = Color(1.0, 0.5, 0.15)  # the oil flares, then it's dark over that table
	light.light_energy = 4.5
	var flare := create_tween()
	flare.tween_property(light, "position:y", -drop + 0.3, 0.5)
	flare.tween_property(light, "light_energy", 0.0, 0.9)
	shattered.emit(by)
	get_tree().create_timer(RELIGHT).timeout.connect(fix)


## Kitty's hung a new one.
func fix() -> void:
	if not broken or not is_inside_tree():
		return
	broken = false
	collision_layer = LAYER
	_health.revive()
	_hang()
