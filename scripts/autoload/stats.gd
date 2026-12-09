extends Node

## Stats Resource - Health, Stamina, Focus (mana), and derived stats
## Attach as child to any entity that needs stats

class_name Stats

signal health_changed(current: float, max: float)
signal stamina_changed(current: float, max: float)
signal focus_changed(current: float, max: float)
signal died(killer: Node)
signal stat_modified(stat_name: StringName, old_value: float, new_value: float)

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var max_focus: float = 50.0

@export var health_regen_rate: float = 0.5
@export var stamina_regen_rate: float = 15.0
@export var focus_regen_rate: float = 2.0

@export var poise: float = 50.0
@export var poise_regen_rate: float = 10.0

@export var physical_resistance: float = 0.0
@export var magic_resistance: float = 0.0
@export var fire_resistance: float = 0.0
@export var lightning_resistance: float = 0.0
@export var holy_resistance: float = 0.0
@export var bleed_resistance: float = 0.0

var current_health: float = 100.0
var current_stamina: float = 100.0
var current_focus: float = 50.0
var current_poise: float = 50.0

var _stamina_blocked: bool = false
var _stamina_block_timer: float = 0.0

func _ready():
	current_health = max_health
	current_stamina = max_stamina
	current_focus = max_focus
	current_poise = poise

func _process(delta: float):
	_regenerate(delta)
	_update_stamina_block(delta)

func _regenerate(delta: float):
	if current_health < max_health and current_health > 0:
		current_health = min(max_health, current_health + health_regen_rate * delta)
		health_changed.emit(current_health, max_health)
	
	if not _stamina_blocked:
		if current_stamina < max_stamina:
			current_stamina = min(max_stamina, current_stamina + stamina_regen_rate * delta)
			stamina_changed.emit(current_stamina, max_stamina)
	
	if current_focus < max_focus:
		current_focus = min(max_focus, current_focus + focus_regen_rate * delta)
		focus_changed.emit(current_focus, max_focus)
	
	if current_poise < poise:
		current_poise = min(poise, current_poise + poise_regen_rate * delta)

func _update_stamina_block(delta: float):
	if _stamina_blocked:
		_stamina_block_timer -= delta
		if _stamina_block_timer <= 0:
			_stamina_blocked = false

## Consume stamina for actions (attack, dodge, block, sprint)
## Returns true if enough stamina, false if blocked
func consume_stamina(amount: float) -> bool:
	if _stamina_blocked or current_stamina < amount:
		return false
	current_stamina -= amount
	stamina_changed.emit(current_stamina, max_stamina)
	return true

## Force stamina drain (for heavy attacks, blocked hits)
func drain_stamina(amount: float):
	current_stamina = max(0.0, current_stamina - amount)
	stamina_changed.emit(current_stamina, max_stamina)
	if current_stamina <= 0:
		_stamina_blocked = true
		_stamina_block_timer = 1.5

func heal(amount: float):
	var old = current_health
	current_health = min(max_health, current_health + amount)
	if current_health != old:
		health_changed.emit(current_health, max_health)

func take_damage(amount: float, damage_type: int, source: Node, hit_point: Vector3, hit_normal: Vector3):
	if current_health <= 0:
		return
	
	var resistance = get_resistance(damage_type)
	var final_damage = amount * (1.0 - resistance)
	
	current_health = max(0.0, current_health - final_damage)
	health_changed.emit(current_health, max_health)
	
	if current_health <= 0:
		died.emit(source)

func take_poise_damage(amount: float) -> bool:
	current_poise = max(0.0, current_poise - amount)
	return current_poise <= 0.0

func get_resistance(type: int) -> float:
	match type:
		Combat.DamageType.PHYSICAL: return physical_resistance
		Combat.DamageType.MAGIC: return magic_resistance
		Combat.DamageType.FIRE: return fire_resistance
		Combat.DamageType.LIGHTNING: return lightning_resistance
		Combat.DamageType.HOLY: return holy_resistance
		Combat.DamageType.BLEED: return bleed_resistance
	return 0.0

func is_dead() -> bool:
	return current_health <= 0.0

func get_health_ratio() -> float:
	return current_health / max_health if max_health > 0 else 0.0

func get_stamina_ratio() -> float:
	return current_stamina / max_stamina if max_stamina > 0 else 0.0

func set_max_health(value: float):
	var old = max_health
	max_health = value
	current_health = min(current_health, max_health)
	stat_modified.emit("max_health", old, value)
	health_changed.emit(current_health, max_health)

func set_max_stamina(value: float):
	var old = max_stamina
	max_stamina = value
	current_stamina = min(current_stamina, max_stamina)
	stat_modified.emit("max_stamina", old, value)
	stamina_changed.emit(current_stamina, max_stamina)