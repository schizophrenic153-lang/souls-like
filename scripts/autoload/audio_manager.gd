extends Node

## Audio Manager - Simple audio playback with pooling for low-end hardware
## Uses AudioStreamPlayer3D pool to avoid allocation during gameplay

class_name AudioManager

signal music_changed(track: String)

@export var max_sfx_channels: int = 8
@export var master_volume: float = 1.0
@export var sfx_volume: float = 1.0
@export var music_volume: float = 0.7

var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _music_player: AudioStreamPlayer
var _current_music: String = ""
var _music_fade_tween: Tween

func _ready():
	_setup_sfx_pool()
	_setup_music_player()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(master_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music_volume))

func _setup_sfx_pool():
	for i in range(max_sfx_channels):
		var player = AudioStreamPlayer3D.new()
		player.name = "SFX_Channel_%d" % i
		player.bus = "SFX"
		add_child(player)
		_sfx_pool.append(player)

func _setup_music_player():
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Music_Player"
	_music_player.bus = "Music"
	add_child(_music_player)

## Play SFX at 3D position (uses pool)
func play_sfx_at_position(stream: AudioStream, position: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer3D:
	var player = _get_free_sfx_channel()
	if not player:
		return null
	
	player.stream = stream
	player.global_position = position
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return player

## Play SFX attached to a node (follows node)
func play_sfx_on_node(stream: AudioStream, node: Node3D, volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer3D:
	var player = _get_free_sfx_channel()
	if not player:
		return null
	
	player.stream = stream
	player.global_position = node.global_position
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	
	# Reparent to follow node (or use global_position update in _process)
	player.reparent(node)
	player.play()
	return player

func _get_free_sfx_channel() -> AudioStreamPlayer3D:
	for player in _sfx_pool:
		if not player.playing:
			return player
	# All busy - steal oldest
	var oldest = _sfx_pool[0]
	for player in _sfx_pool:
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	oldest.stop()
	return oldest

## Play music with crossfade
func play_music(stream: AudioStream, fade_time: float = 2.0, loop: bool = true):
	if _current_music == stream.resource_path:
		return
	
	if _music_player.playing:
		_fade_out_music(fade_time * 0.5).finished.connect(_on_fade_out_finished.bind(stream, fade_time, loop))
	else:
		_start_music(stream, fade_time, loop)

func _fade_out_music(time: float) -> Tween:
	_music_fade_tween = create_tween()
	_music_fade_tween.tween_property(_music_player, "volume_db", -80.0, time)
	return _music_fade_tween

func _on_fade_out_finished(stream: AudioStream, fade_time: float, loop: bool):
	_start_music(stream, fade_time, loop)

func _start_music(stream: AudioStream, fade_time: float, loop: bool):
	_music_player.stream = stream
	_music_player.loop = loop
	_music_player.volume_db = -80.0
	_music_player.play()
	
	var tween = create_tween()
	tween.tween_property(_music_player, "volume_db", linear_to_db(music_volume), fade_time)
	
	_current_music = stream.resource_path
	music_changed.emit(_current_music)

func stop_music(fade_time: float = 1.0):
	if _music_player.playing:
		_fade_out_music(fade_time).finished.connect(_music_player.stop.bind())
	_current_music = ""

func set_master_volume(volume: float):
	master_volume = clamp(volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(master_volume))

func set_sfx_volume(volume: float):
	sfx_volume = clamp(volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx_volume))

func set_music_volume(volume: float):
	music_volume = clamp(volume, 0.0, 1.0)
	if _music_player.playing:
		_music_player.volume_db = linear_to_db(music_volume)
	else:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music_volume))

func linear_to_db(linear: float) -> float:
	return 20.0 * log(max(linear, 0.0001)) / log(10.0)