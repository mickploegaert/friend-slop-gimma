class_name NpcLooks
extends RefCounted
## NPC component (A1 split of npc.gd): how we look. Builds the low-poly body
## from the profile (NpcModel), keeps the shirt material, and flashes red when
## we're hit.

var npc: CharacterBody3D
var shirt: StandardMaterial3D
var _flinch: Tween


func _init(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc


func setup() -> void:
	shirt = StandardMaterial3D.new()
	shirt.roughness = 0.85
	var look: Dictionary = NpcModel.make_look(npc.profile, hash(npc.npc_name + String(npc.name)), npc.shirt_color, npc.outfit)
	NpcModel.build(npc.body, look, shirt)
	npc._size = look.height
	npc.body.scale = Vector3.ONE * npc._size


## A quick red flash on the shirt (hit).
func flash() -> void:
	if _flinch:
		_flinch.kill()
	shirt.emission_enabled = true
	shirt.emission = Color(1, 0.1, 0.1)
	_flinch = npc.create_tween()
	_flinch.tween_property(shirt, "emission_energy_multiplier", 0.0, 0.3).from(2.0)


func stop_flash() -> void:
	if _flinch:
		_flinch.kill()
	if shirt:
		shirt.emission_enabled = false
