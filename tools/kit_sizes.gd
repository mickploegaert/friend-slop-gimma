extends SceneTree
## Dev tool: prints the size (AABB) of kit models, to place them right.
##   godot --headless --path . --script res://tools/kit_sizes.gd -- clutter/hat_a doors/cell_door ...

func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var scene := load("res://assets/models/wild_west/%s.fbx" % path) as PackedScene
		if scene == null:
			print("%s: missing" % path)
			continue
		var root := scene.instantiate() as Node3D
		var box := AABB()
		var first := true
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var t := Transform3D.IDENTITY
			var n: Node = mi
			while n != root and n != null:
				t = (n as Node3D).transform * t
				n = n.get_parent()
			var b := t * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		print("%-28s pos %s  size %s  root scale %s" % [path, box.position, box.size, root.scale])
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (m as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				var mat := mesh.surface_get_material(si)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					print("    %s surf %d: color %s tex %s" % [m.name, si, sm.albedo_color, sm.albedo_texture.resource_path if sm.albedo_texture else "-"])
				else:
					print("    %s surf %d: %s" % [m.name, si, mat])
		root.free()
	quit()
