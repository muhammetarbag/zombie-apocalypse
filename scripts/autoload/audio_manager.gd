extends Node

## Zero-import audio for the Zombie Apocalypse prototype.
## Autoloaded as `AudioManager` (no `class_name`).
## WAVs are parsed at runtime from RIFF/WAVE bytes into `AudioStreamWAV`, so the
## game sounds identical in headless builds and on desktop without any editor
## import step. Every failure path is a silent no-op.

const SFX_DIR := "res://assets/sfx/"
const POOL_SIZE := 12
const RAIN_TRACK := "rain_loop"
const RAIN_VOLUME_DB := -13.0

var muted: bool = false

var _pool: Array[AudioStreamPlayer] = []
var _rain_player: AudioStreamPlayer = null
var _rain_source: AudioStreamWAV = null
var _cache: Dictionary = {}
var _missing: Dictionary = {}
var _cursor: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pool()


func play_sfx(sfx_name: String, pitch_jitter: float = 0.08, volume_db: float = 0.0) -> void:
	if muted or sfx_name.is_empty():
		return
	var stream: AudioStreamWAV = _get_stream(sfx_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _next_player()
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db
	var jitter: float = maxf(0.0, pitch_jitter)
	player.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	player.play()


func start_rain() -> void:
	if _rain_player == null or _rain_player.playing:
		return
	if _rain_source == null:
		_rain_source = _get_stream(RAIN_TRACK)
	if _rain_source == null:
		return
	var looped: AudioStreamWAV = _rain_source.duplicate() as AudioStreamWAV
	if looped == null:
		return
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_begin = 0
	looped.loop_end = _frame_count(looped)
	_rain_player.stream = looped
	_rain_player.volume_db = RAIN_VOLUME_DB
	_rain_player.stream_paused = false
	_rain_player.play()


func stop_rain() -> void:
	if _rain_player == null:
		return
	_rain_player.stop()
	_rain_player.stream = null


func set_muted(value: bool) -> void:
	muted = value
	for player in _pool:
		if player != null:
			player.stream_paused = muted
	if _rain_player != null:
		_rain_player.stream_paused = muted


func is_muted() -> bool:
	return muted


func _build_pool() -> void:
	for index in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % index
		player.bus = "Master"
		add_child(player)
		_pool.append(player)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainPlayer"
	_rain_player.bus = "Master"
	add_child(_rain_player)


func _next_player() -> AudioStreamPlayer:
	if _pool.is_empty():
		return null
	var player: AudioStreamPlayer = _pool[_cursor]
	_cursor = (_cursor + 1) % _pool.size()
	return player


func _get_stream(sfx_name: String) -> AudioStreamWAV:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	if _missing.has(sfx_name):
		return null
	var path: String = SFX_DIR + sfx_name + ".wav"
	var stream: AudioStreamWAV = null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is AudioStreamWAV:
			stream = loaded
	if stream == null and FileAccess.file_exists(path):
		stream = _load_wav(path)
	if stream == null:
		_missing[sfx_name] = true
		return null
	_cache[sfx_name] = stream
	return stream


func _load_wav(path: String) -> AudioStreamWAV:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	if length < 44:
		file.close()
		return null
	var bytes: PackedByteArray = file.get_buffer(length)
	file.close()
	if bytes.size() < 44:
		return null
	if bytes.decode_u32(0) != 0x46464952:
		return null
	if bytes.decode_u32(8) != 0x45564157:
		return null

	var audio_format: int = 1
	var channels: int = 1
	var sample_rate: int = 22050
	var bits: int = 16
	var has_fmt: bool = false
	var audio_data := PackedByteArray()
	var offset: int = 12
	while offset + 8 <= bytes.size():
		var chunk_id: int = bytes.decode_u32(offset)
		var chunk_size: int = bytes.decode_u32(offset + 4)
		var data_start: int = offset + 8
		if data_start >= bytes.size():
			break
		if chunk_size <= 0 or data_start + chunk_size > bytes.size():
			chunk_size = bytes.size() - data_start
		if chunk_id == 0x20746D66 and chunk_size >= 16:
			audio_format = bytes.decode_u16(data_start)
			channels = bytes.decode_u16(data_start + 2)
			sample_rate = bytes.decode_u32(data_start + 4)
			bits = bytes.decode_u16(data_start + 14)
			has_fmt = true
		elif chunk_id == 0x61746164:
			audio_data = bytes.slice(data_start, data_start + chunk_size)
		offset = data_start + chunk_size + (chunk_size % 2)

	if not has_fmt or audio_data.is_empty():
		return null
	if audio_format != 1:
		return null
	var stream := AudioStreamWAV.new()
	if bits == 16:
		stream.format = AudioStreamWAV.FORMAT_16_BITS
	elif bits == 8:
		stream.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		return null
	stream.mix_rate = sample_rate if sample_rate > 0 else 22050
	stream.stereo = channels >= 2
	stream.data = audio_data
	return stream


func _frame_count(stream: AudioStreamWAV) -> int:
	var bytes_per_sample: int = 1
	if stream.format == AudioStreamWAV.FORMAT_16_BITS:
		bytes_per_sample = 2
	var stride: int = bytes_per_sample * (2 if stream.stereo else 1)
	if stride <= 0:
		return 0
	return stream.data.size() / stride
