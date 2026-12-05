class_name Dynamite
extends RigidBody3D
## A lit stick of dynamite (GDD gear). G throws one from your inventory along
## the crosshair; after the fuse it blows: damage falls off with distance,
## through Combat.hit (so co-op/PvP rules apply), knocks NPCs down and shakes
## the camera. Stray sticks hurt you too.

const ITEM := "res://data/items/dynamite.tres"

@export var fuse := 2.5
@export var radius := 6.0
@export var damage := 140

var thrower: Node3D
var _spark: OmniLight3D


static func throw_from(player: Node3D) -> Dynamite:
	var item := load(ITEM) as ItemData
	if PlayerInventory.count(item) <= 0:
		return null
	PlayerInventory.remove_item(item, 1)
	var d := Dynamite.new()
	d.thrower = player
	var world: Node = player.get_tree().current_scene if player.get_tree().current_scene else player.get_parent()
	world.add_child(d)
	var origin: Vector3 = player.aim_origin() + player.aim_direction() * 0.8
	d.global_position = origin
	d.linear_velocity = player.aim_direction() * 13.0 + Vector3(0, 3.0, 0) + player.velocity
	d.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	d.add_collision_exception_with(player)
	Sfx.play("swing", 0.2)
	return d


func _ready() -> void:
	mass = 0.4
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.04
	cap.height = 0.3
	cs.shape = cap
	add_child(cs)
	var stick := (load("res://assets/models/wild_west/clutter/dynamite_a.fbx") as PackedScene).instantiate()
	stick.scale = Vector3.ONE * 0.6
	add_child(stick)
	_spark = OmniLight3D.new()
	_spark.light_color = Color(1, 0.6, 0.2)
	_spark.omni_range = 2.0
	_spark.position.y = 0.16
	add_child(_spark)
	get_tree().create_timer(fuse).timeout.connect(explode)


func _process(_delta: float) -> void:
	_spark.light_energy = 1.0 + randf() * 2.0  # the fuse fizzes


## Blows up now. Returns how many things it hurt.
func explode() -> int:
	if not is_inside_tree():
		return 0
	var hurt := 0
	var center := global_position
	var targets: Array = get_tree().get_nodes_in_group("npcs") + Players.all() + get_tree().get_nodes_in_group("horses")
	for t in targets:
		var n := t as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var d := n.global_position.distance_to(center)
		if d > radius:
			continue
		var amount := roundi(damage * (1.0 - d / radius * 0.8))
		if Combat.hit(n, amount, {"source": thrower, "position": center, "cause": "dynamite"}) > 0:
			hurt += 1
	NpcDirector.report("gunshot", center, thrower, 60.0)
	boom(get_parent(), center, radius)
	Coop.share_blast(center, radius)  # partners see it, and their barricades go too
	queue_free()
	return hurt


## The blast everyone sees and hears: flash, bang, screen shake, and any
## barricade in reach blown apart. Damage is not in here (the thrower's
## machine deals it, through the host in co-op).
static func boom(parent: Node, center: Vector3, radius: float) -> void:
	var tree := parent.get_tree()
	Barricade.blast_all(tree, center, radius)
	var p := Players.local()
	if p and p.global_position.distance_to(center) < radius * 4.0 and p.has_method("shake"):
		p.shake(clampf(1.2 - p.global_position.distance_to(center) / (radius * 4.0), 0.2, 1.0))
	Sfx.play("shot_shotgun", 0.0, 6.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1, 0.7, 0.3)
	flash.light_energy = 12.0
	flash.omni_range = radius * 2.0
	parent.add_child(flash)
	flash.global_position = center + Vector3(0, 0.5, 0)
	flash.create_tween().tween_property(flash, "light_energy", 0.0, 0.5).finished.connect(flash.queue_free)
	WeaponFx.float_text(tree, center + Vector3(0, 1.5, 0), TranslationServer.translate("BOOM!"), Color(1, 0.6, 0.2))
