class_name WaveSpawner
extends Node

signal spawn_zombie(zombie_type: String, spawn_pos: Vector2, hp_scale: float)
signal all_spawned()

var day: int = 1
var total_to_spawn: int = 0
var spawned_count: int = 0
var is_active: bool = false

var _spawn_timer: float = 0.0
var _spawn_interval: float = 1.4
var _hp_scale: float = 1.0
var _weights: Dictionary = {}
var _config: Dictionary = {}
var _finished_emitted: bool = false


func start_wave(p_day: int) -> void:
	day = maxi(p_day, 1)
	_config = GameData.get_wave_config(day)
	total_to_spawn = maxi(int(_config.get("total_count", 0)), 0)
	spawned_count = 0
	_hp_scale = maxf(float(_config.get("hp_scale", 1.0)), 0.05)
	_spawn_interval = maxf(float(_config.get("spawn_interval", 1.4)), 0.05)
	_weights = _config.get("weights", {}).duplicate(true)
	_finished_emitted = false
	is_active = total_to_spawn > 0
	_spawn_timer = minf(_spawn_interval, 0.75)
	if not is_active:
		all_spawned.emit()


func tick_spawner(delta: float) -> void:
	if not is_active or delta <= 0.0:
		return
	_spawn_timer -= delta
	var guard := 0
	while _spawn_timer <= 0.0 and spawned_count < total_to_spawn and guard < 24:
		guard += 1
		_spawn_one()
		_spawn_timer += _spawn_interval * randf_range(0.78, 1.22)
	if spawned_count >= total_to_spawn:
		is_active = false
		_finish_wave()


func get_remaining_to_spawn() -> int:
	return maxi(total_to_spawn - spawned_count, 0)


func _spawn_one() -> void:
	var zombie_type := _pick_zombie_type()
	var spawn_pos := Vector2(GameData.SPAWN_X, randf_range(GameData.LANE_MIN_Y, GameData.LANE_MAX_Y))
	spawned_count += 1
	spawn_zombie.emit(zombie_type, spawn_pos, _hp_scale)


func _pick_zombie_type() -> String:
	var total_weight := 0.0
	for key in _weights:
		total_weight += maxf(float(_weights[key]), 0.0)
	if total_weight <= 0.0:
		return "walker"
	var roll := randf() * total_weight
	for zombie_id in GameData.ZOMBIES:
		if not _weights.has(zombie_id):
			continue
		roll -= maxf(float(_weights[zombie_id]), 0.0)
		if roll <= 0.0:
			return String(zombie_id)
	return "walker"


func _finish_wave() -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	all_spawned.emit()
