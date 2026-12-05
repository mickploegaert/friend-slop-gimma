extends SceneTree
## Test runner. Loads the test after start-up so autoloads (Economy, ...) exist
## when the test script compiles, and fails instead of hanging on script errors.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- <test_name>

const TIMEOUT_SECONDS := 240.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("usage: --script res://tests/run.gd -- <test_name>")
		quit(2)
		return
	var script: GDScript = load("res://tests/%s.gd" % args[0])
	if script == null or not script.can_instantiate():
		print("TEST %s: could not load (script error)" % args[0])
		quit(3)
		return
	root.get_node("WorldEvents").enabled = false  # random events would disturb exact checks; event_test turns them on
	root.get_node("Bounties").modifier_chance = 0.0  # so would a random modifier or twist on a poster (red_creek_test sets them)
	root.get_node("Bounties").twist_chance = 0.0
	root.add_child.call_deferred(script.new())
	create_timer(TIMEOUT_SECONDS).timeout.connect(func() -> void:
		print("TEST %s: TIMEOUT (script error or hang)" % args[0])
		quit(4))
