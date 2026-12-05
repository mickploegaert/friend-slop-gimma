class_name SaveGame
## The save game: every persistent system offers save_data()/load_data(); this
## gathers them into one versioned Dictionary (JSON-safe) and back. The title
## screen continues from it; Autosaver writes it during play.
## Not saved yet (on purpose): shop stock, NPC state, active random events.

const VERSION := 1
const DEFAULT_PATH := "user://savegame.json"
const BACKUP_PATH := "user://savegame.bak.json"  ## the old game, kept when you start a new one

## On only once a game has been picked on the title screen (never in tests or
## tools, which load Red Creek themselves): bounties, acts, a night's sleep,
## every few minutes and quitting all save to `file`.
static var autosave := false
static var last_saved_msec := -1
## Where saves go (tests point these elsewhere so a player's save is never touched).
static var file := DEFAULT_PATH
static var backup_file := BACKUP_PATH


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
		"story_log": Array(Story.story_log),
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
	Story.story_log = PackedStringArray(d.get("story_log", []))
	return true


static func _weapons() -> WeaponHolder:
	var p := Players.local()
	return p.get("weapons") if p else null


static func save_file(path := "") -> Error:
	var f := FileAccess.open(path if path != "" else file, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(collect(), "\t"))
	return OK


static func load_file(path := "") -> bool:
	var d := read(path)
	return not d.is_empty() and apply(d)


## The saved game as a Dictionary ({} if there is none or it won't parse).
static func read(path := "") -> Dictionary:
	path = path if path != "" else file
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func exists(path := "") -> bool:
	return not read(path).is_empty()


## What the title screen's Continue button says about a save: act, cash, posters, when.
static func summary(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var stats: Dictionary = d.get("progression", {}).get("stats", {})
	var act := maxi(1, int(stats.get("story_act", 1)))
	var cash := int(d.get("economy", {}).get("cash", 0))
	var posters: int = d.get("bounties", {}).get("completed", {}).size()
	var when := String(d.get("saved_at", "")).replace("T", " ").left(16)
	var bounties := TranslationServer.translate_plural("%d poster", "%d posters", posters) % posters
	return TranslationServer.translate("Act %s: %s  ·  $%d  ·  %s  ·  %s") % [
		["", "I", "II", "III", "IV", "V"][clampi(act, 1, 5)], Story.act_name(act), cash, bounties, when]


## Saves if autosaving is on (a real game, not a test). Quiet unless `say`.
static func autosave_now(say := false) -> bool:
	if not autosave:
		return false
	var ok := save_file() == OK
	if ok:
		last_saved_msec = Time.get_ticks_msec()
	if say and ok:
		Notify.push(TranslationServer.translate("Game saved"), "", Notify.INFO)
	return ok


## Starting over: the old save is kept as the backup until the next new game.
static func start_new() -> void:
	if FileAccess.file_exists(file):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(file), ProjectSettings.globalize_path(backup_file))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
