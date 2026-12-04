extends NpcBehavior
## Daily life: follows the profile's routine for the current hour.

const A := RoutineStep.Activity

var _step: RoutineStep
var _wait := 0.0
var _patrol := 0


func enter(npc: Node) -> void:
	_step = null


func exit(npc: Node) -> void:
	npc.set_hidden(false)


func tick(npc: Node, dt: float) -> String:
	var step: RoutineStep = npc.current_step()
	if step == null:
		return ""
	if step != _step:
		_step = step
		npc.set_hidden(false)
		_patrol = randi()
		npc.move_to(npc.place_point(step.place, 0.0 if step.activity == A.STAY else 2.0))
		return ""
	if not npc.arrived():
		return ""
	match step.activity:
		A.STAY:
			npc.idle(dt)
		A.HIDE:
			npc.set_hidden(true)
		A.WANDER, A.PATROL:
			_wait -= dt
			if _wait <= 0.0:
				_wait = randf_range(2.0, 7.0) if step.activity == A.WANDER else 2.0
				if step.activity == A.WANDER:
					npc.move_to(npc.place_point(step.place, step.radius))
				else:
					var spots: Array = NpcDirector.places(step.place)
					if not spots.is_empty():
						_patrol += 1
						npc.move_to(spots[_patrol % spots.size()])
			else:
				npc.idle(dt)
	return ""
