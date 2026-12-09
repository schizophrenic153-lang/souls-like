extends CharacterBody3D

## Basic Enemy AI - Patrol, Chase, Attack
## Greybox enemy for combat testing

class_name Enemy

@export_group("Stats")
@export var health: float = 50.0
@export var max_health: float = 50.0
@export var damage: float = 15.0
@export var attack_range: float = 2.0
@export var detection_range: float = 12.0
@export var attack_cooldown: float = 2.0

@export_group("Movement")
@export var walk_speed: float = 2.0
@export var chase_speed: float = 4.5
@export var turn_speed: float = 5.0

@export_group("References")
@export var hitbox: Area3D

signal died(killer: Node)
signal health_changed(current: float, max: float)
signal state_changed(state: StringName)

enum EnemyState {
	IDLE,
	PATROL,
	CHASE,
	ATTACK,
	STAGGERED,
	DEAD
}

var current_state: EnemyState = EnemyState.IDLE
var velocity: Vector3 = Vector3.ZERO
var target: Node3D = null
var patrol_points: Array[Vector3] = []
var current_patrol_index: int = 0
var _attack_timer: float = 0.0
var _stagger_timer: float = 0.0
var _last_known_player_pos: Vector3 = Vector3.ZERO

func _ready():
	add_to_group("enemies")
	
	if hitbox:
		hitbox.monitoring = false
		hitbox.body_entered.connect(_on_hitbox_entered)
	
	_setup_patrol_points()

func _physics_process(delta: float):
	_handle_state_machine(delta)
	_handle_movement(delta)
	move_and_slide()

func _handle_state_machine(delta: float):
	match current_state:
		EnemyState.IDLE:
			_handle_idle(delta)
		EnemyState.PATROL:
			_handle_patrol(delta)
		EnemyState.CHASE:
			_handle_chase(delta)
		EnemyState.ATTACK:
			_handle_attack(delta)
		EnemyState.STAGGERED:
			_handle_stagger(delta)
		EnemyState.DEAD:
			velocity = Vector3.ZERO

func _handle_idle(delta: float):
	var player = _find_player()
	if player and _can_see_player(player):
		target = player
		_last_known_player_pos = player.global_position
		_set_state(EnemyState.CHASE)
	elif patrol_points.size() > 0:
		_set_state(EnemyState.PATROL)

func _handle_patrol(delta: float):
	var player = _find_player()
	if player and _can_see_player(player):
		target = player
		_last_known_player_pos = player.global_position
		_set_state(EnemyState.CHASE)
		return
	
	if patrol_points.is_empty():
		_set_state(EnemyState.IDLE)
		return
	
	var target_pos = patrol_points[current_patrol_index]
	var direction = (target_pos - global_position).normalized()
	direction.y = 0
	
	if global_position.distance_to(target_pos) < 1.0:
		current_patrol_index = (current_patrol_index + 1) % patrol_points.size()
		return
	
	velocity.x = lerp(velocity.x, direction.x * walk_speed, turn_speed * delta)
	velocity.z = lerp(velocity.z, direction.z * walk_speed, turn_speed * delta)
	_rotate_towards(direction, delta)

func _handle_chase(delta: float):
	if not target or not is_instance_valid(target):
		_last_known_player_pos = target.global_position
		target = null
		_set_state(EnemyState.PATROL)
		return
	
	var distance = global_position.distance_to(target.global_position)
	
	if distance <= attack_range:
		_set_state(EnemyState.ATTACK)
		return
	
	if distance > detection_range * 1.5:
		target = null
		_set_state(EnemyState.PATROL)
		return
	
	var direction = (target.global_position - global_position).normalized()
	direction.y = 0
	
	velocity.x = lerp(velocity.x, direction.x * chase_speed, turn_speed * delta)
	velocity.z = lerp(velocity.z, direction.z * chase_speed, turn_speed * delta)
	_rotate_towards(direction, delta)

func _handle_attack(delta: float):
	if not target or not is_instance_valid(target):
		_set_state(EnemyState.CHASE)
		return
	
	var distance = global_position.distance_to(target.global_position)
	if distance > attack_range * 1.2:
		_set_state(EnemyState.CHASE)
		return
	
	_attack_timer -= delta
	if _attack_timer <= 0:
		_perform_attack()
		_attack_timer = attack_cooldown

func _handle_stagger(delta: float):
	_stagger_timer -= delta
	if _stagger_timer <= 0:
		_set_state(EnemyState.CHASE if target else EnemyState.IDLE)

func _handle_movement(delta: float):
	velocity.y -= 25.0 * delta

func _rotate_towards(direction: Vector3, delta: float):
	if direction.length() > 0.1:
		var target_rot = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_rot, turn_speed * delta)

func _perform_attack():
	hitbox.monitoring = true
	# Attack animation would trigger here
	call_deferred("_disable_hitbox")

func _disable_hitbox():
	hitbox.monitoring = false

func _on_hitbox_entered(body: Node3D):
	if body.is_in_group("player") and body.has_method("take_damage"):
		var hit_point = global_position + -global_transform.basis.z * attack_range
		var hit_normal = -global_transform.basis.z
		body.take_damage(damage, Combat.DamageType.PHYSICAL, self, hit_point, hit_normal)

func take_damage(amount: float, damage_type: int, source: Node, hit_point: Vector3, hit_normal: Vector3):
	if current_state == EnemyState.DEAD:
		return
	
	health -= amount
	health_changed.emit(health, max_health)
	
	if health <= 0:
		_die(source)
	elif current_state != EnemyState.STAGGERED:
		_set_state(EnemyState.STAGGERED)
		_stagger_timer = 0.5
		velocity = hit_normal * 3.0
		velocity.y = 2.0

func _die(killer: Node):
	_set_state(EnemyState.DEAD)
	died.emit(killer)
	collision_layer = 0
	collision_mask = 0
	# Death animation, ragdoll, loot drop

func _find_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D

func _can_see_player(player: Node3D) -> bool:
	var direction = (player.global_position - global_position).normalized()
	var forward = -global_transform.basis.z
	return forward.dot(direction) > 0.3 && global_position.distance_to(player.global_position) <= detection_range

func _setup_patrol_points():
	# Generate simple patrol points around spawn
	var spawn_pos = global_position
	for i in range(4):
		var angle = (PI * 2 / 4) * i
		var offset = Vector3(cos(angle), 0, sin(angle)) * 5.0
		patrol_points.append(spawn_pos + offset)

func _set_state(new_state: EnemyState):
	if current_state == new_state:
		return
	current_state = new_state
	state_changed.emit(new_state)