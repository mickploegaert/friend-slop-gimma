class_name SaveGame
## Save-system groundwork: every persistent system offers save_data()/load_data();
## this gathers them into one versioned Dictionary (JSON-safe) and back.
## Not saved yet (on purpose): shop stock, NPC state, active random events.

const VERSION := 1
const DEFAULT_PATH := "user://savegame.json"


static func collect() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var cycle := tree.get_first_node_in_group("day_night")
	return {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"economy": Economy.save_data(),
		"inventory": PlayerInventory.save_data(),
		"progression": Progression.save_data(),
		"businesses": Businesses.save_data(),
		"missions": Missions.save_data(),
		"bounties": Bounties.save_data(),
		"loaded": _weapons().save_data() if _weapons() else {},
		"world": {"hour": cycle.hour if cycle else 12.0},
	}


static func apply(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != VERSION:
		push_warning("SaveGame: unsupported version %s" % d.get("version"))
		return false
	WorldEvents.reset()
	Economy.load_data(d.get("economy", {}))
	if _weapons():  # empty the guns first: unloading must not add rounds to the loaded inventory
		_weapons().load_data({})
	PlayerInventory.load_data(d.get("inventory", []))
	if _weapons():
		_weapons().load_data(d.get("loaded", {}))
	Progression.load_data(d.get("progression", {}))
	Businesses.load_data(d.get("businesses", {}))
	Missions.load_data(d.get("missions", {}))
	Bounties.load_data(d.get("bounties", {}))
	var cycle := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("day_night")
	if cycle and d.has("world"):
		cycle.hour = clampf(float(d.world.get("hour", 12.0)), 0.0, 24.0)
	return true


static func _weapons() -> WeaponHolder:
	var p := Players.local()
	return p.get("weapons") if p else null


static func save_file(path := DEFAULT_PATH) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(collect(), "\t"))
	return OK


static func load_file(path := DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d is Dictionary and apply(d)
