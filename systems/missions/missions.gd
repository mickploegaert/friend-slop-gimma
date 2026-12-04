extends Node
## Missions autoload: offers, progress, rewards. Progress is event-driven
## (Economy transactions, NPC knock-outs, talking, businesses); only REACH and
## DELIVER look at the player's position, a few times per second.

signal mission_accepted(id: String)
signal mission_progressed(id: String)
signal mission_completed(id: String)
signal mission_failed(id: String, reason: String)
signal changed

const DIR := "res://data/missions/"
const MAX_ACTIVE := 3
const REACH_RADIUS := 4.0
const G := MissionData.Goal

const DONE := "Completed."  ## why_unavailable() for a finished mission (the journal hides it)
var tracked := ""
var _data := {}  # id -> MissionData
var _active := {}  # id -> {progress: int, time_left: float}
var _completed := {}  # id -> times
var _check := 0.0
var _beacon: Node3D


func _ready() -> void:
	var list: Array[MissionData] = []
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".tres"):
			list.append(load(DIR + f))
	list.sort_custom(func(a: MissionData, b: MissionData) -> bool:
		return a.min_level < b.min_level or (a.min_level == b.min_level and a.reward_cash < b.reward_cash))
	for m in list:
		_data[m.id] = m
	Economy.transaction_recorded.connect(_on_transaction)
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	Businesses.business_changed.connect(func(_id: String) -> void: _count_goal(G.OWN_BUSINESSES, Businesses.owned_count()))


func _process(delta: float) -> void:
	for id in _active.keys():
		var a: Dictionary = _active[id]
		if a.time_left > 0.0:
			a.time_left -= delta
			if a.time_left <= 0.0:
				fail(id, tr("Time's up."))
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	var player := Players.local()
	if player == null or _active.is_empty():
		_update_beacon(null)
		return
	for id in _active.keys():
		var m: MissionData = _data[id]
		if m.goal == G.REACH or m.goal == G.DELIVER:
			var p = target_position(id)
			if p != null and Players.distance_to_nearest(p) <= REACH_RADIUS:  # any player arriving counts
				if m.goal == G.DELIVER:
					if not PlayerInventory.remove_item(m.provide_item, m.provide_count):
						Notify.push(tr("Where's the package?"), tr("You made it, but you don't have the %s any more.") % m.provide_item.display_name, Notify.BAD)
						continue
				complete(id)
	_update_beacon(player)


# ---------------------------------------------------------------- queries

func get_data(id: String) -> MissionData:
	return _data.get(id)


func all() -> Array:
	return _data.values()


func is_active(id: String) -> bool:
	return _active.has(id)


func active_ids() -> Array:
	return _active.keys()


func times_completed(id: String) -> int:
	return _completed.get(id, 0)


func completed_ids() -> Array:
	return _completed.keys()


## Empty when it can be accepted, otherwise why not.
func why_unavailable(id: String) -> String:
	var m: MissionData = _data[id]
	if (m.region if m.region != "" else "palm_bay") != current_region():
		return tr("Not in this part of the world.")
	if _active.has(id):
		return tr("Already underway.")
	if _completed.has(id) and not m.repeatable:
		return DONE
	if m.after_mission != "" and not _completed.has(m.after_mission):
		return tr("First: %s") % _data[m.after_mission].title
	return Progression.meets(m.min_level, m.contact, m.required_unlock)


## The map we're on: the "world_region" node's region_id (Palm Bay without one).
func current_region() -> String:
	var r := get_tree().get_first_node_in_group("world_region") if is_inside_tree() else null
	return String(r.get("region_id")) if r and r.get("region_id") else "palm_bay"


## Missions you can start now (journal "Available").
func available() -> Array:
	return _data.keys().filter(func(id: String) -> bool: return why_unavailable(id) == "")


func progress(id: String) -> int:
	var m: MissionData = _data[id]
	match m.goal:
		G.BRING:
			return mini(PlayerInventory.count(m.item), m.count)
		G.OWN_BUSINESSES:
			return mini(Businesses.owned_count(), m.count)
	return _active[id].progress if _active.has(id) else 0


func goal_count(id: String) -> int:
	var m: MissionData = _data[id]
	return 1 if m.goal in [G.REACH, G.DELIVER, G.TALK] else m.count


func time_left(id: String) -> float:
	return _active[id].time_left if _active.has(id) else 0.0


## Clear progress text for tracker and journal.
func progress_text(id: String) -> String:
	var m: MissionData = _data[id]
	var t := ""
	match m.goal:
		G.BRING:
			t = "%s: %d/%d" % [m.item.display_name, progress(id), m.count]
			if progress(id) >= m.count:
				t += tr(" — bring them to %s") % _npc_label(m.target)
		G.CASINO_WINS:
			t = tr("Won: %d/%d") % [progress(id), m.count]
		G.KNOCKOUT:
			t = tr("Knocked out: %d/%d") % [progress(id), m.count]
		G.OWN_BUSINESSES:
			t = tr("Businesses: %d/%d") % [progress(id), m.count]
		G.DELIVER:
			t = tr("Deliver the %s") % m.provide_item.display_name
		G.TALK:
			t = tr("Talk to %s") % _npc_label(m.target)
		G.REACH:
			t = tr("Go to the marked spot")
	return t


## Where the tracked marker points, or null.
func target_position(id: String):
	var m: MissionData = _data[id]
	var player := Players.local()  # the tracker points from this machine's player
	match m.goal:
		G.REACH, G.DELIVER:
			var best = null
			for p in NpcDirector.places(m.target):
				if best == null or (player and player.global_position.distance_to(p) < player.global_position.distance_to(best)):
					best = p
			return best
		G.BRING, G.TALK, G.KNOCKOUT:
			if m.goal == G.BRING and progress(id) < m.count:
				return null  # first collect the items
			var npc := _find_npc(m.target)
			return npc.global_position if npc else null
	return null


# ---------------------------------------------------------------- actions

func accept(id: String) -> String:
	if not _data.has(id):
		return tr("Unknown mission.")
	var why := why_unavailable(id)
	if why != "":
		return why
	if _active.size() >= MAX_ACTIVE:
		return tr("You already have %d missions going.") % MAX_ACTIVE
	var m: MissionData = _data[id]
	if m.provide_item:
		if not PlayerInventory.can_add(m.provide_item, m.provide_count):
			return Economy.message(Economy.Result.NO_SPACE)
		PlayerInventory.add_item(m.provide_item, m.provide_count)
	_active[id] = {"progress": 0, "time_left": m.time_limit}
	if tracked == "" or not _active.has(tracked):
		tracked = id
	Notify.push(tr("Mission started: %s") % m.title, m.objective, m.kind_color())
	Sfx.play("notify")
	mission_accepted.emit(id)
	changed.emit()
	return ""


func abandon(id: String) -> void:
	if not _active.has(id):
		return
	_cleanup(id)
	Notify.push(tr("Mission dropped"), _data[id].title, Notify.BAD)
	mission_failed.emit(id, tr("Dropped."))
	changed.emit()


func fail(id: String, reason: String) -> void:
	if not _active.has(id):
		return
	_cleanup(id)
	Notify.push(tr("Mission failed: %s") % _data[id].title, reason, Notify.BAD)
	Sfx.play("fail")
	mission_failed.emit(id, reason)
	changed.emit()


func complete(id: String) -> void:
	if not _active.has(id):
		return
	var m: MissionData = _data[id]
	_active.erase(id)
	_completed[id] = times_completed(id) + 1
	if m.reward_cash > 0:
		Economy.earn(m.reward_cash, "Mission: %s" % m.title, "mission_" + id)
	if m.reward_item:
		PlayerInventory.add_item(m.reward_item, 1)
	Progression.add_reputation(m.reward_reputation)
	Progression.add_contact(m.reward_contact)
	for u in m.reward_unlocks:
		Progression.unlock(u)
	if m.illegal:
		Progression.add_stat("illegal_jobs")
	Progression.add_stat("missions_done")
	var reward := Economy.format_money(m.reward_cash) if m.reward_cash > 0 else ""
	if m.reward_reputation > 0:
		reward += ("  " if reward != "" else "") + tr("+%d reputation") % m.reward_reputation
	Notify.push(tr("MISSION COMPLETE: %s") % m.title, reward, Notify.GOLD)
	Sfx.play("mission")
	if tracked == id:
		tracked = _active.keys()[0] if not _active.is_empty() else ""
	mission_completed.emit(id)
	changed.emit()


func track(id: String) -> void:
	if _active.has(id):
		tracked = id
		changed.emit()


## NpcTalk asks this first. Returns what the NPC says, or "" when no mission cares.
func on_talk(npc: Node) -> String:
	for id in _active.keys():
		var m: MissionData = _data[id]
		if m.target != _id_of(npc):
			continue
		if m.goal == G.TALK:
			complete(id)
			return tr("Ah, there you are. Good. Here, for your trouble.")
		if m.goal == G.BRING:
			var have := PlayerInventory.count(m.item)
			if have < m.count:
				return tr("Still waiting on %d× %s. You have %d.") % [m.count, m.item.display_name, have]
			PlayerInventory.remove_item(m.item, m.count)
			complete(id)
			return tr("Perfect! Just what I needed.")
	return ""


## For the interaction prompt: "Hand over Coconut" etc.
func talk_prompt(npc: Node) -> String:
	for id in _active.keys():
		var m: MissionData = _data[id]
		if m.target == _id_of(npc):
			if m.goal == G.BRING:
				return tr("Hand over %s (%d/%d)") % [m.item.display_name, progress(id), m.count]
			if m.goal == G.TALK:
				return tr("Talk (mission)")
	return ""


# ---------------------------------------------------------------- progress events

func _on_transaction(tx: Dictionary) -> void:
	if tx.type == "earn" and tx.source.begins_with("casino_"):
		_count_goal(G.CASINO_WINS, 1, true)


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if not Players.is_player(by):
		return
	for id in _active.keys():
		var m: MissionData = _data[id]
		if m.goal == G.KNOCKOUT and (m.target == _id_of(npc) or (npc.get("profile") and npc.profile.id == m.target)):
			_active[id].progress += 1
			_after_progress(id)


func _count_goal(goal: int, amount: int, add := false) -> void:
	for id in _active.keys():
		if _data[id].goal == goal:
			_active[id].progress = _active[id].progress + amount if add else amount
			_after_progress(id)


func _after_progress(id: String) -> void:
	if progress(id) >= goal_count(id):
		complete(id)
	else:
		mission_progressed.emit(id)
		changed.emit()


func _cleanup(id: String) -> void:
	var m: MissionData = _data[id]
	if m.provide_item:  # take the mission's package back
		PlayerInventory.remove_item(m.provide_item, mini(m.provide_count, PlayerInventory.count(m.provide_item)))
	_active.erase(id)
	if tracked == id:
		tracked = _active.keys()[0] if not _active.is_empty() else ""


## Mission targets name NPCs by npc_id (defaults to the node name, e.g. "Manny").
static func _id_of(npc: Node) -> String:
	var id = npc.get("npc_id")
	return str(id) if id != null and str(id) != "" else String(npc.name)


func _find_npc(npc_id: String) -> Node3D:
	return NpcDirector.find_npc(npc_id)


func _npc_label(npc_id: String) -> String:
	var npc := NpcDirector.find_npc(npc_id, true)
	return npc.npc_name if npc else npc_id


# ---------------------------------------------------------------- world marker

func _update_beacon(player: Node3D) -> void:
	var pos = target_position(tracked) if player and tracked != "" and _active.has(tracked) else null
	if pos == null:
		if is_instance_valid(_beacon):
			_beacon.visible = false
		return
	if not is_instance_valid(_beacon):
		_beacon = _make_beacon()
		player.get_parent().add_child(_beacon)  # lives and dies with the world
	_beacon.visible = true
	_beacon.global_position = pos


func _make_beacon() -> Node3D:
	var root := Node3D.new()
	root.name = "MissionBeacon"
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.82, 0.3, 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.6
	cyl.height = 40.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.material = m
	beam.mesh = cyl
	beam.position.y = 20.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	return root


# ---------------------------------------------------------------- save

func save_data() -> Dictionary:
	return {"active": _active.duplicate(true), "completed": _completed.duplicate(), "tracked": tracked}


func load_data(d: Dictionary) -> void:
	_active.clear()
	_completed.clear()
	var act: Dictionary = d.get("active", {})
	for id in act:
		if _data.has(id):
			_active[id] = {"progress": int(act[id].get("progress", 0)), "time_left": float(act[id].get("time_left", 0.0))}
	var done: Dictionary = d.get("completed", {})
	for id in done:
		if _data.has(id):
			_completed[id] = int(done[id])
	tracked = d.get("tracked", "") if _active.has(d.get("tracked", "")) else ""
	changed.emit()


func reset() -> void:
	load_data({})
