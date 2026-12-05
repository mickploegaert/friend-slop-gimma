class_name Autosaver
extends Node
## Saves the game while you play (the title screen adds it once a game is
## picked): after every bounty you bring in, when a new act starts, every few
## minutes, and when the window closes. Sleeping at camp and "Quit to desktop"
## save on their own (SaveGame.autosave_now).

const EVERY_SECS := 300.0

var _timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveGame.autosave = true
	Bounties.claimed.connect(_on_claimed)
	Story.act_changed.connect(_on_act)
	_timer = Timer.new()
	_timer.wait_time = EVERY_SECS
	_timer.timeout.connect(func() -> void: SaveGame.autosave_now())
	add_child(_timer)
	_timer.start()


func _on_claimed(_b: BountyData, _alive: bool, _paid: int) -> void:
	_save_soon(true)


func _on_act(_act: int) -> void:
	_save_soon(true)


## Next frame, so whatever paid out or moved the story has finished first.
func _save_soon(say: bool) -> void:
	await get_tree().process_frame
	if SaveGame.autosave_now(say):
		_timer.start()  # the next timed save is a full interval away


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveGame.autosave_now()


func _exit_tree() -> void:
	SaveGame.autosave = false
