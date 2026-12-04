extends NpcBehavior
## Chase the threat and hit it (melee) or shoot at it (ranged, needs line of sight).

var _cooldown := 0.0
var _lost := 0.0
var _repath := 0.0


func enter(npc: Node) -> void:
	npc.say_random(npc.profile.lines_angry, Color(1, 0.4, 0.3), true)
	npc.show_weapon(true)
	_cooldown = 0.6  # a moment to react: never insta-hit


func exit(npc: Node) -> void:
	npc.show_weapon(false)


func tick(npc: Node, dt: float) -> String:
	if not npc.target_alive():
		npc.say_random(npc.profile.lines_calm if not npc.profile.lines_calm.is_empty() else npc.profile.lines_angry)
		npc.threat = null
		return npc.rest_behavior
	var target: Node3D = npc.threat
	var p: NpcProfile = npc.profile
	var dist: float = npc.global_position.distance_to(target.global_position)
	_cooldown -= dt
	_repath -= dt
	_lost = _lost + dt if dist > 45.0 else 0.0
	if _lost > 8.0:
		return npc.rest_behavior  # got away
	var in_range: bool = dist <= p.attack_range and (npc.combat_kind() == NpcProfile.Combat.MELEE or npc.can_see(target))
	if in_range:
		npc.stop()
		npc.face(target)
		if _cooldown <= 0.0:
			_cooldown = p.attack_interval * randf_range(0.85, 1.2)
			npc.attack(target)
	elif _repath <= 0.0:
		_repath = 0.5
		npc.move_to(target.global_position, true)
	return ""
