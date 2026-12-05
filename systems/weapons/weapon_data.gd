class_name WeaponData
extends Resource
## One weapon type. The inventory item `item` makes it owned; `ammo` is the
## inventory item it reloads from. Add a weapon: new .tres in data/weapons,
## add its path to PATHS, give it a model scene with a "Muzzle" Marker3D.

enum Kind { HITSCAN, MELEE }

const PATHS := [
	"res://data/weapons/pistol.tres",
	"res://data/weapons/revolver.tres",
	"res://data/weapons/smg.tres",
	"res://data/weapons/shotgun.tres",
	"res://data/weapons/rifle.tres",
	"res://data/weapons/knife.tres",
	"res://data/weapons/machete.tres",
	"res://data/weapons/bat.tres",
	"res://data/weapons/ax_handle.tres",
]

@export var item: ItemData
@export var kind := Kind.HITSCAN
@export_range(1, 4) var slot := 2  ## number key that selects it
@export var model: PackedScene
@export var view_offset := Vector3(0.18, -0.17, -0.32)
@export var view_rotation_degrees := Vector3.ZERO

@export_group("Damage")
@export var damage := 25  ## per pellet / per swing
@export var pellets := 1
@export var spread_degrees := 1.0
@export var max_range := 120.0
@export var impact_force := 4.0
@export var stuns := false  ## the blow that would kill a bounty target lays them out alive instead

@export_group("Handling")
@export var fire_rate := 4.0  ## shots or swings per second
@export var automatic := false
@export var magazine_size := 12
@export var ammo: ItemData
@export var reload_time := 1.4  ## whole reload, or per round if reload_per_round
@export var reload_per_round := false
@export var melee_hit_delay := 0.14  ## swing wind-up before the hit lands

@export_group("Feel")
@export var recoil_pitch_degrees := 2.0
@export var recoil_yaw_degrees := 0.6
@export var kick := 0.05  ## viewmodel kickback in metres
@export var fire_sound := "shot_pistol"

static var _by_item := {}


func is_melee() -> bool:
	return kind == Kind.MELEE


func display_name() -> String:
	return item.display_name if item else "?"


static func for_item(it: ItemData) -> WeaponData:
	if it == null:
		return null
	if _by_item.is_empty():
		for p in PATHS:
			var w: WeaponData = load(p)
			_by_item[w.item.id] = w
	return _by_item.get(it.id)


static func clear_cache() -> void:
	_by_item.clear()


static func all() -> Array[WeaponData]:
	for_item(ItemData.new())  # fills the cache
	var list: Array[WeaponData] = []
	list.assign(_by_item.values())
	return list
