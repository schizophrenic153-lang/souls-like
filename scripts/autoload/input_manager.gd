extends Node

## Input Manager - Centralized input handling with action buffering
## Maps raw inputs to game actions with buffering for combat responsiveness

class_name InputManager

signal action_pressed(action: StringName)
signal action_released(action: StringName)
signal axis_changed(axis: StringName, value: float)

## Action definitions (match these in Project Settings -> Input Map)
enum Action {
	MOVE_FORWARD,
	MOVE_BACK,
	MOVE_LEFT,
	MOVE_RIGHT,
	LIGHT_ATTACK,
	HEAVY_ATTACK,
	DODGE,
	BLOCK,
	INTERACT,
	LOCK_ON,
	CYCLE_TARGET_LEFT,
	CYCLE_TARGET_RIGHT,
	USE_ITEM,
	PAUSE,
	SPRINT
}

enum Axis {
	MOVE_X,
	MOVE_Y,
	LOOK_X,
	LOOK_Y
}

var _action_buffer: Dictionary = {}
var _buffer_time: float = 0.15
var _axis_values: Dictionary = {}

func _ready():
	_init_default_mappings()

func _process(delta: float):
	_update_buffers(delta)
	_poll_axes()

func _init_default_mappings():
	# These should match Project Settings -> Input Map
	# Add via code as fallback if not in project settings
	var actions = [
		["move_forward", KEY_W],
		["move_back", KEY_S],
		["move_left", KEY_A],
		["move_right", KEY_D],
		["light_attack", MOUSE_BUTTON_LEFT],
		["heavy_attack", MOUSE_BUTTON_RIGHT],
		["dodge", KEY_SPACE],
		["block", KEY_Q],
		["interact", KEY_E],
		["lock_on", KEY_TAB],
		["cycle_target_left", KEY_Q],  # Hold + direction
		["cycle_target_right", KEY_E], # Hold + direction
		["use_item", KEY_R],
		["pause", KEY_ESCAPE],
		["sprint", KEY_SHIFT],
	]
	
	for action in actions:
		if not InputMap.has_action(action[0]):
			InputMap.add_action(action[0])
			InputMap.action_add_event(action[0], InputEventKey.new().set_keycode(action[1]))

func _update_buffers(delta: float):
	var to_remove = []
	for action_name in _action_buffer:
		_action_buffer[action_name] -= delta
		if _action_buffer[action_name] <= 0:
			to_remove.append(action_name)
	
	for action in to_remove:
		_action_buffer.erase(action)

func _poll_axes():
	var move_x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var move_y = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	var look_x = Input.get_action_strength("look_right") - Input.get_action_strength("look_left")
	var look_y = Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	
	_set_axis("move_x", move_x)
	_set_axis("move_y", move_y)
	_set_axis("look_x", look_x)
	_set_axis("look_y", look_y)

func _set_axis(name: String, value: float):
	var clamped = clamp(value, -1.0, 1.0)
	if abs(_axis_values.get(name, 0.0) - clamped) > 0.01:
		_axis_values[name] = clamped
		axis_changed.emit(name, clamped)

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and not event.echo:
		var action = _event_to_action(event)
		if action:
			if event.pressed:
				_action_buffer[action] = _buffer_time
				action_pressed.emit(action)
			else:
				action_released.emit(action)

func _event_to_action(event: InputEventKey) -> StringName:
	match event.keycode:
		KEY_W: return "move_forward"
		KEY_S: return "move_back"
		KEY_A: return "move_left"
		KEY_D: return "move_right"
		KEY_SPACE: return "dodge"
		KEY_Q: return "block"
		KEY_E: return "interact"
		KEY_TAB: return "lock_on"
		KEY_R: return "use_item"
		KEY_ESCAPE: return "pause"
		KEY_SHIFT: return "sprint"
		MOUSE_BUTTON_LEFT: return "light_attack"
		MOUSE_BUTTON_RIGHT: return "heavy_attack"
	return ""

## Check if action was pressed recently (within buffer window)
func is_action_just_pressed(action: StringName) -> bool:
	return _action_buffer.has(action) and _action_buffer[action] > 0

## Consume buffered action (call when action executes)
func consume_action(action: StringName):
	_action_buffer.erase(action)

func get_axis(axis: StringName) -> float:
	return _axis_values.get(axis, 0.0)

func get_move_vector() -> Vector2:
	return Vector2(get_axis("move_x"), get_axis("move_y")).normalized()

func get_look_vector() -> Vector2:
	return Vector2(get_axis("look_x"), get_axis("look_y"))

func is_action_held(action: StringName) -> bool:
	return Input.is_action_pressed(action)

func set_buffer_time(time: float):
	_buffer_time = max(0.0, time)