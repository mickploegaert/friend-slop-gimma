class_name Combat
extends RefCounted
## The one place where attacks deal damage. Players, NPCs, explosions and
## (later) lassos all call Combat.hit() instead of Health.take_damage(), so
## the rules live in one spot: who may hurt whom (PvP is optional), and later
## in co-op this is the function that runs on the host.
## Info keys (all optional): position, direction, source, weapon, cause.

## Players can hurt each other only when PvP is on (GDD: co-op, PvP optional).
## Damage a player does to themselves (e.g. their own dynamite) always counts.
static var pvp_enabled := false


## Deals `amount` to whatever `target` is (the collider that was hit, or a body
## with a Health child). Returns the damage actually dealt (0 = no effect).
static func hit(target: Object, amount: int, info := {}) -> int:
	var node := target as Node
	if node == null or not is_instance_valid(node):
		return 0
	var health := Health.find_on(node)
	if health == null or not can_damage(info.get("source"), node):
		return 0
	return health.take_damage(amount, info)


## False when the rules forbid `source` hurting `target` (friendly fire without PvP).
static func can_damage(source: Variant, target: Node) -> bool:
	if pvp_enabled or source == null or not is_instance_valid(source) or source == target:
		return true
	return not (Players.is_player(source) and Players.is_player(target))
