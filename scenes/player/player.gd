extends CharacterBody3D

## Player Controller - Dark Souls-like movement, combat, lock-on
## Requires: CharacterBody3D, CollisionShape3D (Capsule), Camera3D (child), Stats (child)

class_name Player

@export_group("Movement")
@export var walk_speed: float = 3.5
@export var run_speed: float = 6.0
@export var sprint_speed: float = 8.5
@export var acceleration: float = 15.0
@export var air_acceleration: float = 5.0
@export var gravity: float = 25.0
@export var jump_velocity: float = 7.0
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.1

@export_group("Combat")
@export var light_attack_stamina: float = 12.0
@export var heavy_attack_stamina: float = 25.0
@export var dodge_stamina: float = 20.0
@export var block_stamina_per_hit: float = 15.0
@export var attack_range: float = 2.0
@export var attack_damage: float = 25.0

@export_group("Camera")
@export var camera_distance: float = 4.0
@export var camera_height: float = 1.8
@export var camera_sensitivity: float = 0.002

@export_group("References")
@export var stats_node: Stats
@export var camera_node: Camera3D
@export var weapon_hitbox: Area3D

signal state_changed(state: StringName)
signal stamina_consumed(amount: float)
signal attacked(attack_type: StringName)

enum PlayerState {
	IDLE,
	WALKING,
	RUNNING,
	SPRINTING,
	DODGING,
	ATTACKING,
	BLOCKING,
	STAGGERED,
	DEAD
}

var current_state: PlayerState = PlayerState.IDLE
var velocity: Vector3 = Vector3.ZERO
var target_velocity: Vector3 = Vector3.ZERO
var move_input: Vector2 = Vector2.ZERO
var look_input: Vector2 = Vector2.ZERO

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _dodge_timer: float = 0.0
var _attack_timer: float = 0.0
var _combo_count: int = 0
var _is_locked_on: bool = false
var _lock_on_target: Node3D = null

func _ready():
	if not stats_node:
		stats_node = get_node_or_null("Stats")
	if not camera_node:
		camera_node = get_node_or_null("Camera3D")
	if not weapon_hitbox:
		weapon_hitbox = get_node_or_null("WeaponHitbox")
	
	if weapon_hitbox:
		weapon_hitbox.monitoring = false
		weapon_hitbox.body_entered.connect(_on_weapon_hit)
	
	InputManager.action_pressed.connect(_on_action_pressed)
	InputManager.action_released.connect(_on_action_released)
	InputManager.axis_changed.connect(_on_axis_changed)
	CameraManager.lock_on_target_changed.connect(_on_lock_on_changed)
	CameraManager.lock_on_lost.connect(_on_lock_on_lost)
	
	stats_node.health_changed.connect(_on_health_changed)
	stats_node.died.connect(_on_death)

func _physics_process(delta: float):
	_handle_state_machine(delta)
	_handle_movement(delta)
	_handle_gravity(delta)
	_handle_timers(delta)
	move_and_slide()

func _handle_state_machine(delta: float):
	match current_state:
		PlayerState.IDLE, PlayerState.WALKING, PlayerState.RUNNING, PlayerState.SPRINTING:
			_handle_locomotion(delta)
		PlayerState.DODGING:
			_handle_dodge(delta)
		PlayerState.ATTACKING:
			_handle_attack(delta)
		PlayerState.BLOCKING:
			_handle_block(delta)
		PlayerState.STAGGERED:
			_handle_stagger(delta)
		PlayerState.DEAD:
			velocity = Vector3.ZERO

func _handle_locomotion(delta: float):
	var is_sprinting = InputManager.is_action_held("sprint") and move_input.y < -0.1
	var target_speed = walk_speed
	
	if is_sprinting:
		target_speed = sprint_speed
		current_state = PlayerState.SPRINTING
	elif move_input.length() > 0.1:
		if move_input.y < -0.5:
			target_speed = run_speed
			current_state = PlayerState.RUNNING
		else:
			current_state = PlayerState.WALKING
	else:
		current_state = PlayerState.IDLE
	
	var wish_dir = _get_move_direction()
	target_velocity = wish_dir * target_speed
	
	var accel = is_on_floor() ? acceleration : air_acceleration
	velocity.x = lerp(velocity.x, target_velocity.x, accel * delta)
	velocity.z = lerp(velocity.z, target_velocity.z, accel * delta)
	
	_rotate_towards_velocity(delta)

func _handle_dodge(delta: float):
	_dodge_timer -= delta
	if _dodge_timer <= 0:
		_set_state(PlayerState.IDLE)

func _handle_attack(delta: float):
	_attack_timer -= delta
	if _attack_timer <= 0:
		_combo_count = 0
		_set_state(PlayerState.IDLE)

func _handle_block(delta: float):
	if not InputManager.is_action_held("block"):
		_set_state(PlayerState.IDLE)

func _handle_stagger(delta: float):
	velocity = velocity.lerp(Vector3.ZERO, 10.0 * delta)

func _handle_movement(delta: float):
	# Jump
	if InputManager.is_action_just_pressed("dodge") and is_on_floor():
		_jump_buffer_timer = jump_buffer_time
	
	if _jump_buffer_timer > 0:
		_jump_buffer_timer -= delta
		if is_on_floor():
			velocity.y = jump_velocity
			_jump_buffer_timer = 0
			_coyote_timer = 0
	
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta

func _handle_gravity(delta: float):
	if not is_on_floor():
		velocity.y -= gravity * delta

func _handle_timers(delta: float):
	# Timers handled in state functions

func _get_move_direction() -> Vector3:
	var basis = _is_locked_on ? _get_lock_on_basis() : get_viewport().get_camera_3d().global_transform.basis
	var forward = -basis.z
	forward.y = 0
	forward = forward.normalized()
	var right = basis.x
	right.y = 0
	right = right.normalized()
	
	return (forward * -move_input.y + right * move_input.x).normalized()

func _get_lock_on_basis() -> Basis:
	if not _lock_on_target:
		return global_transform.basis
	var dir = (_lock_on_target.global_position - global_position).normalized()
	dir.y = 0
	dir = dir.normalized()
	return Basis.looking_at(-dir, Vector3.UP)

func _rotate_towards_velocity(delta: float):
	var horizontal_vel = Vector3(velocity.x, 0, velocity.z)
	if horizontal_vel.length() > 0.1:
		var target_rot = atan2(horizontal_vel.x, horizontal_vel.z)
		rotation.y = lerp_angle(rotation.y, target_rot, 15.0 * delta)

func _set_state(new_state: PlayerState):
	if current_state == new_state:
		return
	current_state = new_state
	state_changed.emit(new_state)

# Input handlers
func _on_action_pressed(action: StringName):
	match action:
		"light_attack":
			_try_light_attack()
		"heavy_attack":
			_try_heavy_attack()
		"dodge":
			_try_dodge()
		"block":
			_try_block()
		"lock_on":
			_try_lock_on()
		"cycle_target_left":
			CameraManager.cycle_lock_on(-1)
		"cycle_target_right":
			CameraManager.cycle_lock_on(1)
		"interact":
			_try_interact()

func _on_action_released(action: StringName):
	match action:
		"block":
			if current_state == PlayerState.BLOCKING:
				_set_state(PlayerState.IDLE)

func _on_axis_changed(axis: StringName, value: float):
	match axis:
		"move_x": move_input.x = value
		"move_y": move_input.y = value
		"look_x": look_input.x = value
		"look_y": look_input.y = value

# Combat actions
func _try_light_attack():
	if current_state in [PlayerState.ATTACKING, PlayerState.DODGING, PlayerState.DEAD]:
		return
	if not stats_node.consume_stamina(light_attack_stamina):
		return
	
	_combo_count = (_combo_count % 3) + 1
	_attack_timer = 0.8
	_set_state(PlayerState.ATTACKING)
	weapon_hitbox.monitoring = true
	attacked.emit("light")
	stamina_consumed.emit(light_attack_stamina)

func _try_heavy_attack():
	if current_state in [PlayerState.ATTACKING, PlayerState.DODGING, PlayerState.DEAD]:
		return
	if not stats_node.consume_stamina(heavy_attack_stamina):
		return
	
	_combo_count = 1
	_attack_timer = 1.2
	_set_state(PlayerState.ATTACKING)
	weapon_hitbox.monitoring = true
	attacked.emit("heavy")
	stamina_consumed.emit(heavy_attack_stamina)

func _try_dodge():
	if current_state in [PlayerState.DODGING, PlayerState.ATTACKING, PlayerState.DEAD]:
		return
	if not stats_node.consume_stamina(dodge_stamina):
		return
	
	_dodge_timer = 0.5
	_set_state(PlayerState.DODGING)
	
	var dodge_dir = _get_move_direction()
	if dodge_dir == Vector3.ZERO:
		dodge_dir = -global_transform.basis.z
	
	velocity = dodge_dir * 18.0
	velocity.y = 3.0
	stamina_consumed.emit(dodge_stamina)

func _try_block():
	if current_state in [PlayerState.DODGING, PlayerState.ATTACKING, PlayerState.DEAD]:
		return
	_set_state(PlayerState.BLOCKING)

func _try_lock_on():
	var target = CameraManager.get_lock_on_target()
	if target:
		CameraManager.clear_lock_on()
	else:
		CameraManager.request_lock_on(_find_nearest_enemy())

func _try_interact():
	# Raycast for interactables
	var space = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.5,
		global_position + Vector3.UP * 1.5 + -global_transform.basis.z * 2.0
	)
	var result = space.intersect_ray(query)
	if result and result.collider.has_method("interact"):
		result.collider.interact(self)

# Hit detection
func _on_weapon_hit(body: Node3D):
	if body == self or body.is_in_group("player"):
		return
	
	if body.has_method("take_damage"):
		var hit_point = global_position + -global_transform.basis.z * attack_range
		var hit_normal = -global_transform.basis.z
		Combat.register_hit(self, body, attack_damage, Combat.DamageType.PHYSICAL, hit_point, hit_normal)

# Lock-on callbacks
func _on_lock_on_changed(target: Node3D):
	_lock_on_target = target
	_is_locked_on = true

func _on_lock_on_lost(target: Node3D):
	if _lock_on_target == target:
		_lock_on_target = null
		_is_locked_on = false

func _find_nearest_enemy() -> Node3D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	var nearest: Node3D = null
	var nearest_dist = CameraManager.lock_on_range
	
	for enemy in enemies:
		if enemy is Node3D and is_instance_valid(enemy):
			var dist = global_position.distance_to(enemy.global_position)
			if dist < nearest_dist:
				nearest_dist = dist
				nearest = enemy
	return nearest

# Stats callbacks
func _on_health_changed(current: float, max: float):
	if current <= 0:
		_set_state(PlayerState.DEAD)

func _on_death(killer: Node):
	_set_state(PlayerState.DEAD)
	# Ragdoll, death anim, etc.

func take_damage(amount: float, damage_type: int, source: Node, hit_point: Vector3, hit_normal: Vector3):
	if current_state == PlayerState.BLOCKING:
		var blocked = stats_node.consume_stamina(block_stamina_per_hit)
		if not blocked:
			_set_state(PlayerState.STAGGERED)
		return
	
	stats_node.take_damage(amount, damage_type, source, hit_point, hit_normal)
	
	if current_state != PlayerState.DEAD:
		_set_state(PlayerState.STAGGERED)
		velocity = hit_normal * 5.0
		velocity.y = 2.0