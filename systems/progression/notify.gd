class_name Notify
## One line for any system to show a toast (ui/notifications.gd listens via its group).

const INFO := Color(0.55, 0.8, 1.0)
const GOOD := Color(0.45, 1.0, 0.55)
const BAD := Color(1.0, 0.45, 0.4)
const GOLD := Color(1.0, 0.82, 0.3)
const EVENT := Color(1.0, 0.45, 0.8)


static func push(title: String, text := "", color := INFO) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group("notifications", "push", title, text, color)
