class_name NpcCombat
extends RefCounted
## NPC component (A1 split of npc.gd): fighting and getting hurt. Attacks
## (a punch or a pistol shot with distance-based accuracy), the drawn gun,
## line of sight, and what happens when we're hit, knocked out and come back.
## npc.gd forwards attack/show_weapon/can_see... and its Health signals here.

const GUN_PATH := "res://world/weapons/pistol.tscn"
## Loaded with the NPC scripts, not the first time an outlaw draws: that load
## was a ~45 ms hitch when an ambush jumped you (perf_test).
const GUN := preload(GUN_PATH)

var npc: CharacterBody3D


func _init(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc


func kind() -> int:
	return npc.combat_override if npc.combat_override >= 0 else npc.profile.combat


## One raycast, only when a behaviour asks (not per frame).
func can_see(target: Node3D) -> bool:
	var from: Vector3 = npc.global_position + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3(0, 1.2, 0))
	q.exclude = [npc.get_rid()]
	var hit := npc.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == target


func attack(target: Node3D) -> void:
	var h := Health.find_on(target)
	if h == null:
		return
	var profile: NpcProfile = npc.profile
	var info := {"source": npc, "direction": (target.global_position - npc.global_position).normalized(), "cause": profile.id}
	if kind() == NpcProfile.Combat.MELEE:
		Sfx.play("swing", 0.1)
		punch()
		if randf() < 0.8:
			Combat.hit(target, profile.damage, info)
			Sfx.play("melee_hit", 0.1)
		return
	# ranged: hit chance drops with distance
	Sfx.play("shot_pistol", 0.1)
	var gun: Node3D = npc._gun
	var muzzle := gun.get_node("Muzzle") as Node3D if gun else null
	if muzzle:
		WeaponFx.muzzle_flash(muzzle, 0.25)
	var dist: float = npc.global_position.distance_to(target.global_position)
	var chance := profile.accuracy * clampf(1.2 - dist / 30.0, 0.2, 1.0)
	var aim := target.global_position + Vector3(0, 1.2, 0)
	if randf() < chance:
		Combat.hit(target, profile.damage, info)
	else:
		aim += Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.0), randf_range(-1.5, 1.5))
	WeaponFx.tracer(npc.get_tree(), muzzle.global_position if muzzle else npc.global_position + Vector3(0, 1.4, 0), aim)
	NpcDirector.report("gunshot", npc.global_position, npc, 25.0)


func punch() -> void:
	var arm := npc.body.get_node_or_null("ArmR") as Node3D
	if arm:
		var t := npc.create_tween()
		t.tween_property(arm, "rotation:x", -1.6, 0.08)
		t.tween_property(arm, "rotation:x", 0.0, 0.2)


func weapon_shown() -> bool:
	return npc._gun != null and npc._gun.visible


func show_weapon(on: bool) -> void:
	if kind() != NpcProfile.Combat.RANGED:
		return
	if on and npc._gun == null:
		var gun: Node3D = GUN.instantiate()
		gun.position = Vector3(0.32, 1.25, 0.3)
		gun.rotation.y = PI
		gun.scale = Vector3.ONE * 1.3
		for hand in ["Hand", "SupportHand"]:  # the viewmodel hands; the NPC has its own arms
			if gun.has_node(hand):
				gun.get_node(hand).visible = false
		npc.body.add_child(gun)
		npc._gun = gun
	if npc._gun:
		npc._gun.visible = on


func on_damaged(amount: int, info: Dictionary) -> void:
	if npc.is_dead():
		return
	Sfx.play("npc_hurt", 0.15)
	var text: String = npc.tr("HEADSHOT!") if info.get("headshot", false) else npc.tr("OW!")
	WeaponFx.float_text(npc.get_tree(), npc.global_position + Vector3(0, 2.1, 0), "%s  -%d" % [text, amount], Color(1, 0.85, 0.3))
	npc.looks.flash()
	var src: Node3D = info.get("source") if is_instance_valid(info.get("source")) else null  # the shooter may be gone
	if not npc.has_meta("brawling"):  # a saloon brawl's punches are nobody's business
		NpcDirector.report("assault", npc.global_position, src, 18.0)
	npc.perceive({"kind": "attacked", "position": src.global_position if src else npc.global_position, "instigator": src})


func on_died(info: Dictionary) -> void:
	npc.looks.stop_flash()
	if npc.behavior:
		npc.behavior.exit(npc)
	npc.state = "dead"
	npc.behavior = null
	npc.stop()
	Sfx.play("death", 0.1)
	WeaponFx.float_text(npc.get_tree(), npc.global_position + Vector3(0, 2.0, 0), npc.tr("%s is down") % npc.npc_name, Color(1, 0.4, 0.4))
	var by: Node3D = info.get("source") if is_instance_valid(info.get("source")) else null
	if not npc.has_meta("brawling"):
		NpcDirector.report("murder", npc.global_position, by, 25.0)
	NpcDirector.npc_knocked_out.emit(npc, by)
	npc.collision_layer = 0
	npc.interaction.set_enabled(false, npc.tr("%s is out cold.") % npc.npc_name)
	var away: Vector3 = info.get("direction", -npc.global_basis.z)
	away = npc.global_basis.inverse() * Vector3(away.x, 0, away.z).normalized()
	npc.create_tween().tween_property(npc.body, "rotation", Vector3(away.z * PI / 2, 0, -away.x * PI / 2), 0.45) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# a connection (unlike an await) is dropped safely if the NPC is freed meanwhile
	npc.get_tree().create_timer(npc.respawn_time).timeout.connect(npc.respawn)


func respawn() -> void:
	if not npc.is_dead():
		return
	npc.body.rotation = Vector3.ZERO
	npc.global_position = npc.home
	npc.health.revive()
	npc.collision_layer = npc._layer
	npc.interaction.set_enabled(true)
	npc.threat = null
	npc.help_called = false
	npc.set_behavior("routine")
	npc.scale = Vector3.ONE * 0.01
	npc.create_tween().tween_property(npc, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
