class_name NpcProfile
extends Resource
## Personality + role of an NPC type. Behaviour code reads only this, so a new
## personality is just a new .tres in data/npcs.

enum Role { RESIDENT, TOURIST, MERCHANT, CASINO_STAFF, GUARD, CRIMINAL, POLICE }
enum Combat { NONE, MELEE, RANGED }

@export var id := ""
@export var role := Role.RESIDENT
@export var title := "Bewoner"  ## shown in prompts: "Praten met Brenda (toerist)"
@export var names: PackedStringArray = ["Inwoner"]

@export_group("Looks")
@export var shirt_color := Color(0.9, 0.4, 0.3)
@export var pants_color := Color(0.15, 0.7, 0.7)
@export var hat := true
@export var hat_color := Color(0.86, 0.7, 0.4)

@export_group("Personality")
@export var walk_speed := 1.4
@export var run_speed := 4.2
@export var max_health := 60
@export_range(0.0, 1.0) var bravery := 0.3  ## <0.5 flees, otherwise cowers; >=0.95 doesn't care
@export var aggressive := false  ## attacks when provoked or crowded
@export var responder := false  ## police/guards: answer calls for help, stop violence
@export var calls_help := false  ## phones the police when scared
@export_range(0.0, 1.0) var greet_chance := 0.5
@export var calm_time := 20.0  ## seconds without new threats before life goes on

@export_group("Combat")
@export var combat := Combat.NONE
@export var damage := 10
@export var attack_range := 1.7
@export var attack_interval := 1.2
@export_range(0.0, 1.0) var accuracy := 0.5

@export_group("Lines")
@export var lines_talk: PackedStringArray = ["Hola."]
@export var lines_greet: PackedStringArray = []
@export var lines_idle: PackedStringArray = []
@export var lines_scared: PackedStringArray = ["¡Ay, no!"]
@export var lines_help: PackedStringArray = ["¡POLICÍA!"]
@export var lines_angry: PackedStringArray = ["¡Oye!"]
@export var lines_weapon: PackedStringArray = ["Is dat... echt?"]
@export var lines_calm: PackedStringArray = []

@export_group("Routine")
@export var routine: Array[RoutineStep] = []


## The routine block active at `hour` (blocks wrap around midnight).
func step_at(hour: float) -> RoutineStep:
	if routine.is_empty():
		return null
	var best: RoutineStep = null
	var latest: RoutineStep = routine[0]
	for s in routine:
		if s.from_hour <= hour and (best == null or s.from_hour >= best.from_hour):
			best = s
		if s.from_hour >= latest.from_hour:
			latest = s
	return best if best else latest
