class_name AudioZone
extends Node3D
## A box in the level that changes the soundscape: which music/ambience plays
## (`kind`, read by AudioDirector) and which footsteps you hear (`footstep`).
## Place one per interior or special area (saloon, beach, mine...) instead of
## hard-coding coordinates in scripts. The box is `size`, centred on the node,
## aligned with the node's rotation. When zones overlap, the highest `priority` wins.

@export var kind := ""  ## e.g. "casino", "saloon"; "" = no music change
@export var footstep := ""  ## e.g. "sand", "carpet"; "" = keep the surface sound
@export var size := Vector3(10, 6, 10)
@export var priority := 0


func _ready() -> void:
	add_to_group("audio_zones")


func contains(world_pos: Vector3) -> bool:
	var p := to_local(world_pos)
	var h := size / 2.0
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z


## The zone at `world_pos` with the highest priority (optionally only zones that
## set `field`, e.g. "footstep"), or null.
static func at(tree: SceneTree, world_pos: Vector3, field := "") -> AudioZone:
	var best: AudioZone = null
	for z in tree.get_nodes_in_group("audio_zones"):
		var zone := z as AudioZone
		if zone == null or (field != "" and str(zone.get(field)) == ""):
			continue
		if zone.contains(world_pos) and (best == null or zone.priority > best.priority):
			best = zone
	return best
