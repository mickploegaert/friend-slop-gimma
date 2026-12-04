extends SceneTree
## Dev tool: renders screenshots of the game from fixed camera spots (not headless).
##   Godot_console.exe --path . --script res://tools/screenshot.gd -- <out_dir> <shots.json>
## shots.json: [{"name": "plaza", "pos": [x,y,z], "look": [x,y,z], "fov": 70, "hour": 14, "sit": "res path of a node (optional)"}]


func _initialize() -> void:
	root.get_node("WorldEvents").enabled = false
	var n := Node.new()
	n.set_script(load("res://tools/screenshot_runner.gd"))
	root.add_child.call_deferred(n)
