class_name Demo
extends RefCounted
## The Steam demo (GDD §19, docs/LAUNCH_PLAN.md §3): all of Red Creek and its
## saloon, five posters, the story up to the end of Act II, co-op on, PvP hidden.
## On when the export preset has the custom feature tag "demo", or with
## application/config/demo=true in project.godot (handy in the editor).

const POSTERS := ["card_shark", "snake_oil", "horse_thief", "gang_leader", "runaway"]
const LAST_ACT := 2

## Tests: 1 forces the demo, 0 the full game, -1 lets the build decide.
static var forced := -1


static func on() -> bool:
	if forced >= 0:
		return forced == 1
	return OS.has_feature("demo") or bool(ProjectSettings.get_setting("application/config/demo", false))


## Whether this poster is in the game you're playing.
static func allows(b: BountyData) -> bool:
	return not on() or b.id in POSTERS


## Every demo poster has been brought in.
static func posters_done() -> bool:
	return on() and POSTERS.all(func(id: String) -> bool: return Bounties.completed.has(id))
