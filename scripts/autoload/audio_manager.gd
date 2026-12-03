extends Node

## Zero-import audio for the Zombie Apocalypse prototype.
## Autoloaded as `AudioManager` (no `class_name`).
## WAVs are parsed at runtime from RIFF/WAVE bytes into `AudioStreamWAV`, so the
## game sounds identical in headless builds and on desktop without any editor
## import step. Every failure path is a silent no-op.
##
## Master / SFX / Ambience levels live here so the whole game shares one mix.
## They are persisted to `user://settings.json` and reloaded on boot.

const SFX_DIR := "res://assets/sfx/"
const POOL_SIZE := 12
const RAIN_TRACK := "rain_loop"
const RAIN_VOLUME_DB := -13.0
const MENU_TRACK := "menu_ambience"
const MENU_VOLUME_DB := -5.0
const BATTLE_TRACK := "battle_music"
const BOSS_TRACK := "boss_music"
const BATTLE_VOLUME_DB := -8.0
const UI_CLICK_TRACK := "ui_click"
const UI_CLICK_DB := -6.0
const SETTINGS_PATH := "user://settings.json"
const SILENT_DB := -80.0

## Persistent mix levels (0.0 .. 1.0).
var master_volume: float = 0.55
var sfx_volume: float = 0.60
var ambience_volume: float = 0.35
var muted: bool = false

var _pool: Array[AudioStreamPlayer] = []
var _pool_base_db: PackedFloat32Array = PackedFloat32Array()
var _rain_player: AudioStreamPlayer = null
var _rain_source: AudioStreamWAV = null
var _menu_player: AudioStreamPlayer = null
var _menu_source: AudioStreamWAV = null
var _menu_wanted: bool = false
var _battle_player: AudioStreamPlayer = null
var _battle_track_active: String = ""
var _battle_wanted: bool = false
var _cache: Dictionary = {}
var _missing: Dictionary = {}
var _cursor: int = 0
var _slot: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pool()
	load_settings()


# ------------------------------------------------------------------- playback

func play_sfx(sfx_name: String, pitch_jitter: float = 0.08, volume_db: float = 0.0) -> void:
	if muted or sfx_name.is_empty():
		return
	var stream: AudioStreamWAV = _get_stream(sfx_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _next_player()
	if player == null:
		return
	if _slot >= 0 and _slot < _pool_base_db.size():
		_pool_base_db[_slot] = volume_db
	player.stream = stream
	player.volume_db = volume_db + sfx_level_db()
	player.pitch_scale = 1.0 + randf_range(-maxf(0.0, pitch_jitter), maxf(0.0, pitch_jitter))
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
	_rain_player.volume_db = ambience_level_db()
	_rain_player.play()
	_rain_player.stream_paused = muted


func stop_rain() -> void:
	if _rain_player == null:
		return
	_rain_player.stop()
	_rain_player.stream = null


## Seamless menu loop: the WAV is duplicated and forced into LOOP_FORWARD with
## the exact frame count, so both the imported stream and the raw RIFF fallback
## wrap without a gap. Volume rides the shared ambience level, so the settings
## sliders and the mute toggle reach it live.
func start_menu_music() -> void:
	if _menu_player == null:
		return
	_menu_wanted = true
	if _menu_player.playing:
		_menu_player.volume_db = menu_level_db()
		_menu_player.stream_paused = muted
		return
	if _menu_source == null:
		_menu_source = _get_stream(MENU_TRACK)
	if _menu_source == null:
		return
	var looped := _make_loop(_menu_source)
	if looped == null:
		return
	_menu_player.stream = looped
	_menu_player.volume_db = menu_level_db()
	_menu_player.play()
	_menu_player.stream_paused = muted


func stop_menu_music() -> void:
	if _menu_player == null:
		return
	_menu_wanted = false
	_menu_player.stop()
	_menu_player.stream = null


func is_menu_music_playing() -> bool:
	return _menu_player != null and _menu_player.playing


func start_battle_music(is_boss: bool = false) -> void:
	if _battle_player == null:
		return
	var track: String = BOSS_TRACK if is_boss else BATTLE_TRACK
	_battle_wanted = true
	if _battle_player.playing and _battle_track_active == track:
		_battle_player.volume_db = battle_level_db()
		_battle_player.stream_paused = muted
		return
	var src: AudioStreamWAV = _get_stream(track)
	if src == null:
		return
	var looped := _make_loop(src)
	if looped == null:
		return
	_battle_track_active = track
	_battle_player.stream = looped
	_battle_player.volume_db = battle_level_db()
	_battle_player.play()
	_battle_player.stream_paused = muted


func stop_battle_music() -> void:
	if _battle_player == null:
		return
	_battle_wanted = false
	_battle_track_active = ""
	_battle_player.stop()
	_battle_player.stream = null


func battle_level_db() -> float:
	return _linear_db(master_volume * ambience_volume) + BATTLE_VOLUME_DB


func play_ui_click() -> void:
	play_sfx(UI_CLICK_TRACK, 0.03, UI_CLICK_DB)


# --------------------------------------------------------------------- levels

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_levels()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_levels()


func set_ambience_volume(value: float) -> void:
	ambience_volume = clampf(value, 0.0, 1.0)
	_apply_levels()


func set_muted(value: bool) -> void:
	muted = value
	_apply_levels()


func is_muted() -> bool:
	return muted


func sfx_level_db() -> float:
	return _linear_db(master_volume * sfx_volume)


func ambience_level_db() -> float:
	return _linear_db(master_volume * ambience_volume) + RAIN_VOLUME_DB


func menu_level_db() -> float:
	return _linear_db(master_volume * ambience_volume) + MENU_VOLUME_DB


# ------------------------------------------------------------------ settings

## Never overwrite the whole file: other systems (Loc) keep `language` there,
## so the existing dictionary is read back first and only the audio keys are
## merged on top of it.
func save_settings() -> void:
	var data: Dictionary = _read_settings()
	data["master_volume"] = master_volume
	data["sfx_volume"] = sfx_volume
	data["ambience_volume"] = ambience_volume
	data["muted"] = muted
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


func _read_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func load_settings() -> void:
	var data: Dictionary = _read_settings()
	if data.is_empty():
		_apply_levels()
		return
	master_volume = clampf(float(data.get("master_volume", master_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(data.get("ambience_volume", ambience_volume)), 0.0, 1.0)
	muted = bool(data.get("muted", muted))
	_apply_levels()


## Pushes the current master * channel mix onto every live player so moving a
## slider is audible immediately (rain and the menu loop especially, which loop
## forever and would otherwise keep their old level).
func _apply_levels() -> void:
	var sfx_db := sfx_level_db()
	for index in _pool.size():
		var player: AudioStreamPlayer = _pool[index]
		if player == null:
			continue
		if index < _pool_base_db.size():
			player.volume_db = _pool_base_db[index] + sfx_db
		player.stream_paused = muted
	if _rain_player != null:
		_rain_player.volume_db = ambience_level_db()
		_rain_player.stream_paused = muted
	if _menu_player != null:
		_menu_player.volume_db = menu_level_db()
		_menu_player.stream_paused = muted and _menu_wanted
	if _battle_player != null:
		_battle_player.volume_db = battle_level_db()
		_battle_player.stream_paused = muted and _battle_wanted


func _linear_db(value: float) -> float:
	return linear_to_db(value) if value > 0.0 else SILENT_DB


# -------------------------------------------------------------------- helpers

func _build_pool() -> void:
	for index in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % index
		player.bus = "Master"
		add_child(player)
		_pool.append(player)
		_pool_base_db.append(0.0)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainPlayer"
	_rain_player.bus = "Master"
	add_child(_rain_player)
	_menu_player = AudioStreamPlayer.new()
	_menu_player.name = "MenuMusicPlayer"
	_menu_player.bus = "Master"
	add_child(_menu_player)
	_battle_player = AudioStreamPlayer.new()
	_battle_player.name = "BattleMusicPlayer"
	_battle_player.bus = "Master"
	add_child(_battle_player)


func _next_player() -> AudioStreamPlayer:
	if _pool.is_empty():
		return null
	_slot = _cursor
	_cursor = (_cursor + 1) % _pool.size()
	return _pool[_slot]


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


## Duplicates the source and wraps it sample-accurately: the last frame joins
## the first one, so the menu bed breathes instead of clicking every cycle.
func _make_loop(source: AudioStreamWAV) -> AudioStreamWAV:
	if source == null:
		return null
	var looped: AudioStreamWAV = source.duplicate() as AudioStreamWAV
	if looped == null:
		return null
	var frames: int = _frame_count(looped)
	if frames <= 0:
		return null
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_begin = 0
	looped.loop_end = frames
	return looped
