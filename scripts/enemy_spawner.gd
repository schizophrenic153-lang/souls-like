extends Node3D

## Enemy Spawner - Spawns enemies for testing

@export var enemy_scene: PackedScene
@export var spawn_count: int = 3
@export var spawn_radius: float = 8.0

func _ready():
	if not enemy_scene:
		push_warning("EnemySpawner: No enemy scene assigned")
		return
	
	for i in range(spawn_count):
		_spawn_enemy(i)

func _spawn_enemy(index: int):
	var enemy = enemy_scene.instantiate()
	var angle = (PI * 2 / spawn_count) * index
	var offset = Vector3(cos(angle), 0, sin(angle)) * spawn_radius
	enemy.global_position = global_position + offset
	enemy.rotation.y = angle + PI
	add_child(enemy, true)