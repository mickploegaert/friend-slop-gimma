class_name PlayerInput
extends Node
## What the player wants to do this frame (an "intent"). Gameplay code (movement,
## weapons) asks this node instead of reading Input directly. For the local
## player it reads the keyboard/mouse; in co-op (Phase 5b) a remote player gets
## its intent from the network instead, and gameplay code doesn't change.
## Child of the Player; get it with PlayerInput.of(player).

## False for players not controlled on this machine (co-op): then nothing is read.
@export var is_local := true


## WASD as a vector (x = right, y = back), like Input.get_vector.
func move() -> Vector2:
	if not is_local:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


## The action is held down.
func held(action: StringName) -> bool:
	return is_local and Input.is_action_pressed(action)


## The action went down this frame.
func pressed(action: StringName) -> bool:
	return is_local and Input.is_action_just_pressed(action)


## The action was let go this frame.
func released(action: StringName) -> bool:
	return is_local and Input.is_action_just_released(action)


static func of(player: Node) -> PlayerInput:
	return player.get_node_or_null("PlayerInput") as PlayerInput if player else null
