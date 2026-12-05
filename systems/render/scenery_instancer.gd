class_name SceneryInstancer
extends RefCounted
## GPU instancing for static scenery (docs/LAUNCH_PLAN.md §2). Red Creek is
## built from ~1000 kit pieces, but only ~70 different meshes: the same wall,
## roof tile, post, cactus or rail over and over. instance_all() draws every
## mesh used MIN_COPIES+ times with one MultiMeshInstance3D, so the town costs a
## draw call per piece type instead of one per piece (and per shadow cascade).
##
## Only plain scenery is touched: a subtree with a script (NPCs, horses, tables,
## boards, the train, anything that moves or reacts) or meta "dynamic" is skipped, and so is any
## mesh with its own material override or unusual render settings. The originals
## are hidden, not freed - their collision bodies keep working and node paths
## stay valid. No mesh data is read back, so this costs next to nothing at load.

const MIN_COPIES := 3
## Copies are grouped per map cell this wide, so a MultiMesh covers one part of
## the map and the GPU can still skip what's behind you (and outside a shadow).
## Cells are centred on the origin, so the whole of town is one cell.
const CELL := 128.0

## Pieces drawn per mesh last time (for the perf test): mesh count, instances.
static var last_stats := {}
## Off with the command-line argument "noinstancing" (to compare in perf_test).
static var enabled := not "noinstancing" in OS.get_cmdline_user_args()


## Instances everything under `root` that's static scenery. Returns the number
## of meshes now drawn by MultiMesh.
static func instance_all(root: Node3D, min_copies := MIN_COPIES) -> int:
	if not enabled:
		return 0
	var uses := {}  # Mesh -> [Array[MeshInstance3D], Array[Transform3D]]
	_collect(root, Transform3D.IDENTITY, uses, true)
	var parent := Node3D.new()
	parent.name = "Instanced"
	root.add_child(parent)
	var kinds := 0
	var pieces := 0
	var batches := 0
	for mesh: Mesh in uses:
		var list: Array = uses[mesh][0]
		if list.size() < min_copies:
			continue
		var cells := {}  # Vector2i -> Array[Transform3D]
		for xf: Transform3D in uses[mesh][1]:
			var c := Vector2i(floori(xf.origin.x / CELL + 0.5), floori(xf.origin.z / CELL + 0.5))
			if not cells.has(c):
				cells[c] = []
			cells[c].append(xf)
		for c in cells:
			var xforms: Array = cells[c]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xforms.size()
			for i in xforms.size():
				mm.set_instance_transform(i, xforms[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "MM%d_%d_%d" % [kinds, c.x, c.y]
			mmi.multimesh = mm
			parent.add_child(mmi)
			batches += 1
		for mi: MeshInstance3D in list:
			mi.visible = false
		kinds += 1
		pieces += list.size()
	last_stats = {"kinds": kinds, "batches": batches, "pieces": pieces}
	return kinds


static func _collect(node: Node, xform: Transform3D, uses: Dictionary, is_root: bool) -> void:
	if not is_root:
		if node.get_script() != null or not (node as Node3D).visible or node.has_meta("dynamic"):
			return  # people, props with logic, anything that gets replaced later
		if node is MeshInstance3D:
			_take(node as MeshInstance3D, xform, uses)
	for c in node.get_children():
		if c is Node3D:
			_collect(c, xform * (c as Node3D).transform, uses, false)


static func _take(mi: MeshInstance3D, xform: Transform3D, uses: Dictionary) -> void:
	var mesh := mi.mesh
	if mesh == null or mi.material_override != null or mi.material_overlay != null:
		return
	if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.layers != 1 or mi.visibility_range_end > 0.0:
		return
	for s in mi.get_surface_override_material_count():
		if mi.get_surface_override_material(s) != null:
			return
	if not uses.has(mesh):
		uses[mesh] = [[], []]
	uses[mesh][0].append(mi)
	uses[mesh][1].append(xform)
