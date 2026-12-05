extends SceneTree
## Dev tool: what Red Creek asks the GPU to draw, per top-level group of the town:
## visible mesh instances, multimeshes and their surfaces (≈ draw calls per pass).
##   Godot_console.exe --headless --path . --script res://tools/mesh_census.gd [-- noinstancing]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t := Time.get_ticks_msec()
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_root().add_child(main)
	print("loaded in %d ms" % (Time.get_ticks_msec() - t))
	for i in 10:
		await process_frame
	var rows := []
	for g in main.get_node("World").get_children() + [main.get_node("Player")]:
		var n := 0
		var surf := 0
		for m in g.find_children("*", "MeshInstance3D", true, false) + ([g] if g is MeshInstance3D else []):
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			n += 1
			surf += mi.mesh.get_surface_count()
		var mm := 0
		for m in g.find_children("*", "MultiMeshInstance3D", true, false):
			mm += 1
			surf += (m as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		if n > 0 or mm > 0:
			rows.append([surf, "%-24s meshes %5d  multimeshes %3d  draw calls (main pass) %5d" % [g.name, n, mm, surf]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var total := 0
	for r in rows:
		total += r[0]
	print("total draw calls (main pass, nothing culled): %d   instancing: %s" % [total, SceneryInstancer.last_stats])
	for r in rows:
		print(r[1])
	quit()
