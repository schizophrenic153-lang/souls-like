extends Node

## Combat State Machine Singleton
## Manages global combat state, hit detection, damage calculation

class_name Combat

signal combat_started(attacker: Node, defender: Node)
signal combat_ended(attacker: Node, defender: Node)
signal hit_registered(attacker: Node, defender: Node, damage: float, hit_point: Vector3, hit_normal: Vector3)
signal killing_blow(attacker: Node, defender: Node)

enum CombatState {
	IDLE,
	ENGAGED,
	STAGGERED,
	DEAD
}

var current_state: CombatState = CombatState.IDLE
var active_combatants: Array[Node] = []

## Damage types for resistance calculation
enum DamageType {
	PHYSICAL,
	MAGIC,
	FIRE,
	LIGHTNING,
	HOLY,
	BLEED
}

## Register a hit between two entities
## Returns actual damage dealt after resistances
func register_hit(attacker: Node, defender: Node, base_damage: float, damage_type: DamageType = DamageType.PHYSICAL, hit_point: Vector3 = Vector3.ZERO, hit_normal: Vector3 = Vector3.UP) -> float:
	if not defender.has_method("take_damage"):
		push_error("Defender %s has no take_damage method" % defender.name)
		return 0.0
	
	var final_damage = _calculate_damage(base_damage, damage_type, defender)
	defender.take_damage(final_damage, damage_type, attacker, hit_point, hit_normal)
	
	hit_registered.emit(attacker, defender, final_damage, hit_point, hit_normal)
	
	if defender.has_method("is_dead") and defender.is_dead():
		killing_blow.emit(attacker, defender)
		_end_combat(attacker, defender)
	
	return final_damage

func _calculate_damage(base: float, type: DamageType, defender: Node) -> float:
	var resistance = 0.0
	if defender.has_method("get_resistance"):
		resistance = defender.get_resistance(type)
	return max(0.0, base * (1.0 - clamp(resistance, 0.0, 0.95)))

func start_combat(attacker: Node, defender: Node):
	if attacker not in active_combatants:
		active_combatants.append(attacker)
	if defender not in active_combatants:
		active_combatants.append(defender)
	current_state = CombatState.ENGAGED
	combat_started.emit(attacker, defender)

func _end_combat(attacker: Node, defender: Node):
	active_combatants.erase(attacker)
	active_combatants.erase(defender)
	if active_combatants.is_empty():
		current_state = CombatState.IDLE
	combat_ended.emit(attacker, defender)

func is_in_combat(entity: Node) -> bool:
	return entity in active_combatants

func get_combat_state() -> CombatState:
	return current_state