class_name Health
extends Node
## Hit points for anything that can be hurt. Put it as a child of the
## CollisionObject3D that bullets hit; weapons find it with Health.find_on().
## Damage info is a Dictionary: position, direction, source, weapon (all optional).

signal damaged(amount: int, info: Dictionary)
signal healed(amount: int)
signal died(info: Dictionary)
signal revived

@export var max_health := 100
## Hits at or above this local height count as headshots (0 = no head zone).
@export var head_height := 0.0
@export var headshot_multiplier := 2.0
@export var invulnerable := false
## Gear (set by Gear.apply): a share of each hit soaked up, and how much a hat
## takes off the headshot multiplier.
var armor := 0.0
var head_armor := 0.0

var health := 0


func _ready() -> void:
	health = max_health


func is_dead() -> bool:
	return health <= 0


func fraction() -> float:
	return float(health) / max_health


## Returns the damage actually dealt (0 if already dead / invulnerable).
func take_damage(amount: int, info := {}) -> int:
	if amount <= 0 or is_dead() or invulnerable:
		return 0
	var parent := get_parent() as Node3D
	if head_height > 0.0 and parent and info.has("position"):
		if parent.to_local(info.position).y >= head_height:
			amount = roundi(amount * maxf(1.0, headshot_multiplier - head_armor))
			info["headshot"] = true
	if armor > 0.0:
		amount = maxi(1, roundi(amount * (1.0 - armor)))
	var dealt := mini(amount, health)
	health -= dealt
	damaged.emit(dealt, info)
	if health <= 0:
		died.emit(info)
	return dealt


func heal(amount: int) -> int:
	if amount <= 0 or is_dead():
		return 0
	var healed_amount := mini(amount, max_health - health)
	health += healed_amount
	if healed_amount > 0:
		healed.emit(healed_amount)
	return healed_amount


func revive() -> void:
	health = max_health
	revived.emit()


static func find_on(node: Node) -> Health:
	if node == null:
		return null
	for c in node.get_children():
		if c is Health:
			return c
	return null
