class_name WaveSpawner
extends Node

## Builds the nightly zombie queue from GameData.get_wave_config() and drips it
## onto the street at SPAWN_X, on a random lane between LANE_MIN_Z and LANE_MAX_Z.

signal spawn_zombie(zombie_type: String, spawn_pos: Vector3, hp_scale: float)
signal all_spawned()

var day: int = 1
var hp_scale: float = 1.0
var spawn_interval: float = 1.0
var total_count: int = 0
var spawned_count: int = 0
var running: bool = false
var finished: bool = false

var _queue: Array[String] = []
var _weights: Dictionary = {}
var _weight_sum: float = 0.0
var _timer: float = 0.0


func start_wave(p_day: int) -> void:
	day = maxi(1, p_day)
	var config: Dictionary = GameData.get_wave_config(day)
	hp_scale = float(config.get("hp_scale", 1.0))
	spawn_interval = maxf(0.10, float(config.get("spawn_interval", 1.0)))
	total_count = maxi(0, int(config.get("total_count", 0)))
	_weights = config.get("weights", {"walker": 1.0})
	_weight_sum = 0.0
	if _weights is Dictionary:
		for key in _weights:
			_weight_sum += maxf(0.0, float(_weights[key]))
	_queue.clear()
	for _i in total_count:
		_queue.append(_pick_type())
	spawned_count = 0
	_timer = 0.65
	running = total_count > 0
	finished = total_count <= 0


func tick_spawner(delta: float) -> void:
	if finished or not running:
		return
	_timer -= delta
	while _timer <= 0.0 and not _queue.is_empty():
		_emit_next()
		_timer += maxf(0.08, spawn_interval * randf_range(0.85, 1.15))
	if _queue.is_empty():
		running = false
		finished = true
		all_spawned.emit()


func get_remaining_to_spawn() -> int:
	return _queue.size()


func get_progress() -> float:
	if total_count <= 0:
		return 1.0
	return clampf(float(spawned_count) / float(total_count), 0.0, 1.0)


func stop_wave() -> void:
	_queue.clear()
	running = false
	finished = true


func _emit_next() -> void:
	if _queue.is_empty():
		return
	var zombie_type: String = _queue.pop_front()
	spawned_count += 1
	spawn_zombie.emit(
		zombie_type,
		Vector3(GameData.SPAWN_X, 0.0, randf_range(GameData.LANE_MIN_Z, GameData.LANE_MAX_Z)),
		hp_scale
	)


func _pick_type() -> String:
	if _weights.is_empty() or _weight_sum <= 0.0:
		return "walker"
	var roll := randf() * _weight_sum
	for key in _weights:
		roll -= maxf(0.0, float(_weights[key]))
		if roll <= 0.0:
			return String(key)
	return String(_weights.keys()[_weights.size() - 1])
