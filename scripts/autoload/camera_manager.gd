extends Node

## Camera Manager - Handles lock-on, shake, transitions
## Attach to a Camera3D node in the scene

class_name CameraManager

signal lock_on_target_changed(target: Node3D)
signal lock_on_lost(target: Node3D)

@export var lock_on_range: float = 15.0
@export var lock_on_fov: float = 60.0
@export var lock_on_height_offset: float = 1.5
@export var transition_speed: float = 8.0
@export var shake_decay: float = 0.9

var current_target: Node3D = null
var is_locked_on: bool = false
var _camera: Camera3D
var _shake_offset: Vector3 = Vector3.ZERO
var _shake_intensity: float = 0.0

func _ready():
	_camera = get_viewport().get_camera_3d()
	if not _camera:
		push_warning("CameraManager: No Camera3D found in viewport")

func _process(delta: float):
	_update_lock_on(delta)
	_update_shake(delta)

func _update_lock_on(delta: float):
	if not is_locked_on or not current_target or not is_instance_valid(current_target):
		return
	
	if not _camera:
		return
	
	var player = _get_player()
	if not player:
		return
	
	var distance = player.global_position.distance_to(current_target.global_position)
	if distance > lock_on_range * 1.2:
		clear_lock_on()
		return
	
	var target_pos = current_target.global_position + Vector3.UP * lock_on_height_offset
	var direction = (target_pos - _camera.global_position).normalized()
	var target_rotation = _camera.global_transform.looking_at(target_pos, Vector3.UP).basis
	_camera.global_rotation = _camera.global_transform.basis.slerp(target_rotation, transition_speed * delta).get_euler()

func _update_shake(delta: float):
	if _shake_intensity <= 0.01:
		_shake_offset = Vector3.ZERO
		_shake_intensity = 0.0
		return
	
	_shake_offset = Vector3(
		randf_range(-1, 1),
		randf_range(-1, 1),
		randf_range(-1, 1)
	) * _shake_intensity
	
	_shake_intensity *= pow(shake_decay, delta * 60.0)
	
	if _camera:
		_camera.position = _shake_offset

func request_lock_on(target: Node3D) -> bool:
	if not target or not is_instance_valid(target):
		return false
	
	var player = _get_player()
	if not player:
		return false
	
	var distance = player.global_position.distance_to(target.global_position)
	if distance > lock_on_range:
		return false
	
	var direction = (target.global_position - player.global_position).normalized()
	var forward = -player.global_transform.basis.z
	if forward.dot(direction) < cos(deg_to_rad(lock_on_fov * 0.5)):
		return false
	
	current_target = target
	is_locked_on = true
	lock_on_target_changed.emit(target)
	return true

func cycle_lock_on(direction: int = 1):
	var player = _get_player()
	if not player:
		return
	
	var targets = _find_lockable_targets(player)
	if targets.is_empty():
		clear_lock_on()
		return
	
	var current_index = targets.find(current_target)
	var next_index = (current_index + direction) % targets.size()
	if next_index < 0:
		next_index = targets.size() - 1
	
	current_target = targets[next_index]
	lock_on_target_changed.emit(current_target)

func clear_lock_on():
	if current_target:
		lock_on_lost.emit(current_target)
	current_target = null
	is_locked_on = false

func add_shake(intensity: float):
	_shake_intensity = max(_shake_intensity, intensity)

func get_lock_on_target() -> Node3D:
	return current_target

func is_target_locked(target: Node3D) -> bool:
	return current_target == target

func _get_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D

func _find_lockable_targets(player: Node3D) -> Array[Node3D]:
	var targets = []
	var space_state = player.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.5, player.global_position + Vector3.UP * 1.5 + -player.global_transform.basis.z * lock_on_range)
	query.collision_mask = 1 << 1 | 1 << 2  # Enemy layers
	query.exclude = [player.get_rid()]
	
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if enemy is Node3D and is_instance_valid(enemy):
			var dist = player.global_position.distance_to(enemy.global_position)
			if dist <= lock_on_range:
				var dir = (enemy.global_position - player.global_position).normalized()
				if -player.global_transform.basis.z.dot(dir) > cos(deg_to_rad(lock_on_fov * 0.5)):
					targets.append(enemy)
	
	targets.sort_custom(self, "_sort_by_distance", player)
	return targets

func _sort_by_distance(a: Node3D, b: Node3D, player: Node3D) -> int:
	var da = player.global_position.distance_to(a.global_position)
	var db = player.global_position.distance_to(b.global_position)
	return 1 if da > db else -1