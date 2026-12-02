class_name WaveSpawner
extends Node

## Builds the nightly zombie queue from GameData.get_wave_config() and drips it
## onto the street at SPAWN_X. The whole road width is live now: Z is drawn from
## a shuffled stratified band pool, so five zombies fill five distinct strips of
## the street before the pool refills, and two consecutive zombies can never
## come out of the same narrow strip.

signal spawn_zombie(zombie_type: String, spawn_pos: Vector3, hp_scale: float)
signal all_spawned()

const SPAWN_MIN_Z := -4.5
const SPAWN_MAX_Z := 4.5
const LANE_BANDS := 5
## 0.5 would reach the exact band edge; 0.42 keeps a hair of separation.
const BAND_JITTER := 0.42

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
var _bands: Array[int] = []
var _last_band: int = -1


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
	_last_band = -1
	_bands.clear()
	_build_band_pool()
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
	spawn_zombie.emit(zombie_type, Vector3(GameData.SPAWN_X, 0.0, _take_lane_z()), hp_scale)


## One band per zombie: the pool holds each of the five strips exactly once per
## cycle, in shuffled order, so a cycle covers top, middle and bottom of the
## street evenly and neighbours never share a strip.
func _build_band_pool() -> void:
	_bands.clear()
	for band in LANE_BANDS:
		_bands.append(band)
	for index in range(_bands.size() - 1, 0, -1):
		var swap_index := int(randf() * float(index + 1))
		var held: int = _bands[index]
		_bands[index] = _bands[swap_index]
		_bands[swap_index] = held
	# A fresh cycle must not restart on the strip the previous cycle ended on.
	if _bands.size() > 1 and _bands[0] == _last_band:
		var alternate := 1 + int(randf() * float(_bands.size() - 1))
		var carry: int = _bands[0]
		_bands[0] = _bands[alternate]
		_bands[alternate] = carry


func _take_lane_z() -> float:
	if _bands.is_empty():
		_build_band_pool()
	var band: int = _bands.pop_front()
	_last_band = band
	var band_width := (SPAWN_MAX_Z - SPAWN_MIN_Z) / float(LANE_BANDS)
	var center := SPAWN_MIN_Z + (float(band) + 0.5) * band_width
	var jitter := band_width * 0.5 * BAND_JITTER
	return clampf(center + randf_range(-jitter, jitter), SPAWN_MIN_Z, SPAWN_MAX_Z)


func _pick_type() -> String:
	if _weights.is_empty() or _weight_sum <= 0.0:
		return "walker"
	var roll := randf() * _weight_sum
	for key in _weights:
		roll -= maxf(0.0, float(_weights[key]))
		if roll <= 0.0:
			return String(key)
	return String(_weights.keys()[_weights.size() - 1])
