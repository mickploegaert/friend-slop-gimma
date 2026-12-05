extends NpcBehavior
## Chase the threat and hit it (melee) or shoot at it (ranged, needs line of sight).
##
## Gunfighters take cover (Phase 4, "take_cover"): when hurt - and some of them
## from the first shot - they dash to the nearest spot with something solid
## between them and the threat (NpcCover), duck, then pop up to shoot and duck
## again. Too close, cover gone, or nothing to hide behind: back to a straight
## fight.

const HURT := 0.7  ## health fraction below which a gunfighter wants cover
const TOO_CLOSE := 4.5  ## a threat this close flushes them out of cover

var _cooldown := 0.0
var _lost := 0.0
var _repath := 0.0
var _mode := "fight"  ## fight / to_cover / hide / peek
var _cover := Vector3.INF
var _timer := 0.0
var _cover_cd := 0.0  ## seconds before looking for cover again
var _wants_cover := false


func enter(npc: Node) -> void:
	npc.say_random(npc.profile.lines_angry, Color(1, 0.4, 0.3), true)
	npc.show_weapon(true)
	_cooldown = 0.6  # a moment to react: never insta-hit
	_mode = "fight"
	_cover_cd = randf_range(0.4, 2.0)
	_wants_cover = randf() < 0.4  # the cagey ones go for cover straight away


func exit(npc: Node) -> void:
	npc.show_weapon(false)
	if npc.pose == "cower" and _mode in ["hide", "peek"]:
		npc.pose = ""
	_mode = "fight"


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
	_cover_cd -= dt
	_lost = _lost + dt if dist > 45.0 else 0.0
	if _lost > 8.0:
		return npc.rest_behavior  # got away
	if _mode != "fight":
		_take_cover(npc, target, dist, dt)
		return ""
	if npc.has_meta("perch"):  # a rifleman on a ledge holds the high ground: never climbs down
		npc.stop()
		npc.face(target)
		if _cooldown <= 0.0 and dist <= npc.attack_reach() and npc.can_see(target):
			_cooldown = p.attack_interval * randf_range(0.85, 1.2)
			npc.attack(target)
		return ""
	if _should_seek_cover(npc, dist):
		_cover_cd = 6.0
		_cover = NpcCover.find(npc, target)
		if _cover != Vector3.INF:
			_mode = "to_cover"
			_timer = 4.0
			npc.steer_to(_cover, true)
			return ""
	var melee: bool = npc.combat_kind() == NpcProfile.Combat.MELEE
	# a brawler lunges the last bit (bodies and the navmesh edge can keep them a hair too far)
	var reach: float = npc.attack_reach() + (0.3 if melee else 0.0)
	var in_range: bool = dist <= reach and (melee or npc.can_see(target))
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


func _should_seek_cover(npc: Node, dist: float) -> bool:
	if npc.combat_kind() != NpcProfile.Combat.RANGED or _cover_cd > 0.0 or dist < TOO_CLOSE + 1.0:
		return false
	var hurt: bool = float(npc.health.health) / npc.health.max_health < HURT
	return hurt or _wants_cover


func _take_cover(npc: Node, target: Node3D, dist: float, dt: float) -> void:
	_timer -= dt
	if dist < TOO_CLOSE or (_mode != "to_cover" and not NpcCover.covered(npc, target, _cover)):
		_leave_cover(npc)  # flushed out, or the threat walked round the cover
		return
	match _mode:
		"to_cover":
			if npc.arrived():
				_mode = "hide"
				_timer = randf_range(1.2, 2.6)
				npc.pose = "cower"
			elif _timer <= 0.0:
				_leave_cover(npc)  # couldn't get there
		"hide":
			npc.stop()
			if _timer <= 0.0:
				_mode = "peek"
				_timer = randf_range(1.6, 2.8)
				npc.pose = ""
		"peek":
			npc.face(target)
			if _cooldown <= 0.0 and dist <= npc.attack_reach() and npc.can_see(target):
				_cooldown = npc.profile.attack_interval * randf_range(0.85, 1.2)
				npc.attack(target)
			if _timer <= 0.0:
				if randf() < 0.7:
					_mode = "hide"
					_timer = randf_range(1.2, 2.6)
					npc.pose = "cower"
				else:
					_leave_cover(npc)


func _leave_cover(npc: Node) -> void:
	if npc.pose == "cower":
		npc.pose = ""
	_mode = "fight"
	_wants_cover = false
	_cover_cd = randf_range(4.0, 7.0)
	npc.stop()
