extends Node

## Binary Save/Load System using ConfigFile
## Supports multiple save slots, versioning, and checksums

class_name SaveSystem

signal save_completed(slot: int, success: bool)
signal load_completed(slot: int, success: bool, data: Dictionary)
signal save_deleted(slot: int)

const SAVE_VERSION = 1
const MAX_SLOTS = 4
const SAVE_DIR = "user://saves/"

var current_slot: int = -1

func _ready():
	_dir_exists(SAVE_DIR)

func _dir_exists(path: String) -> bool:
	var dir = DirAccess.open("user://")
	if not dir.dir_exists("saves"):
		dir.make_dir("saves")
	return true

## Save current game state to slot
func save_game(slot: int, data: Dictionary) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		push_error("Invalid save slot: %d" % slot)
		save_completed.emit(slot, false)
		return false
	
	var save_data = {
		"version": SAVE_VERSION,
		"timestamp": Time.get_unix_time_from_system(),
		"playtime": Time.get_ticks_msec() / 1000.0,
		"data": data
	}
	
	var file = ConfigFile.new()
	file.set_value("save", "data", save_data)
	
	var checksum = _generate_checksum(save_data)
	file.set_value("save", "checksum", checksum)
	
	var path = "%ssave_slot_%d.cfg" % [SAVE_DIR, slot]
	var err = file.save(path)
	
	var success = err == OK
	if not success:
		push_error("Failed to save to slot %d: %s" % [slot, err])
	
	current_slot = slot if success else current_slot
	save_completed.emit(slot, success)
	return success

## Load game state from slot
func load_game(slot: int) -> Dictionary:
	if slot < 0 or slot >= MAX_SLOTS:
		push_error("Invalid save slot: %d" % slot)
		load_completed.emit(slot, false, {})
		return {}
	
	var path = "%ssave_slot_%d.cfg" % [SAVE_DIR, slot]
	var file = ConfigFile.new()
	var err = file.load(path)
	
	if err != OK:
		push_error("Failed to load save slot %d: %s" % [slot, err])
		load_completed.emit(slot, false, {})
		return {}
	
	var save_data = file.get_value("save", "data", {})
	var stored_checksum = file.get_value("save", "checksum", "")
	var computed_checksum = _generate_checksum(save_data)
	
	if stored_checksum != computed_checksum:
		push_warning("Save slot %d checksum mismatch - data may be corrupted" % slot)
		load_completed.emit(slot, false, {})
		return {}
	
	if save_data.get("version", 0) != SAVE_VERSION:
		push_warning("Save slot %d version mismatch (expected %d, got %d)" % [slot, SAVE_VERSION, save_data.get("version", 0)])
		# Could add migration here
	
	current_slot = slot
	load_completed.emit(slot, true, save_data.get("data", {}))
	return save_data.get("data", {})

## Get metadata for all save slots (for UI)
func get_all_save_info() -> Array[Dictionary]:
	var results = []
	for i in range(MAX_SLOTS):
		var path = "%ssave_slot_%d.cfg" % [SAVE_DIR, i]
		var info = {"slot": i, "exists": false}
		
		if FileAccess.file_exists(path):
			var file = ConfigFile.new()
			if file.load(path) == OK:
				var data = file.get_value("save", "data", {})
				info.exists = true
				info.timestamp = data.get("timestamp", 0)
				info.playtime = data.get("playtime", 0)
				info.version = data.get("version", 0)
				info.scene = data.get("data", {}).get("current_scene", "Unknown")
		results.append(info)
	return results

func delete_save(slot: int) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		return false
	var path = "%ssave_slot_%d.cfg" % [SAVE_DIR, slot]
	if FileAccess.file_exists(path):
		var err = DirAccess.open("user://saves/").remove("save_slot_%d.cfg" % slot)
		var success = err == OK
		if success:
			save_deleted.emit(slot)
		return success
	return false

func has_save(slot: int) -> bool:
	var path = "%ssave_slot_%d.cfg" % [SAVE_DIR, slot]
	return FileAccess.file_exists(path)

func get_current_slot() -> int:
	return current_slot

func _generate_checksum(data: Dictionary) -> String:
	var json = JSON.stringify(data)
	var hash = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(json.to_utf8_buffer())
	return hash.finish().hex_encode()