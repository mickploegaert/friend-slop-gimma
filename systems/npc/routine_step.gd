class_name RoutineStep
extends Resource
## One block of an NPC's day: from `from_hour` on, do `activity` at places tagged `place`.
## Place "@home" = where the NPC was placed in the world.

enum Activity { STAY, WANDER, PATROL, HIDE }  ## HIDE = go there and disappear (home, hotel)

@export_range(0.0, 24.0, 0.5) var from_hour := 0.0
@export var place := "@home"
@export var activity := Activity.STAY
@export var radius := 6.0  ## wander radius around the place
