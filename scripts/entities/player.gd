class_name Player
extends Node2D

signal weapon_fired(weapon_id: String, origin: Vector2, dir: Vector2, stats: Dictionary)
signal melee_swung(origin: Vector2, range_px: float, damage: float)
signal reload_started(duration: float)
signal reload_finished()
signal dry_fired()
signal weapon_swapped(slot_index: int, weapon_id: String)

const MELEE_RANGE := 115.0
const MELEE_DAMAGE := 34.0
const MELEE_COOLDOWN := 0.55
const MAX_RECOIL := 14.0

var move_speed: float = 230.0
var is_reloading: bool = false
var reload_timer: float = 0.0
var aim_pos: Vector2 = Vector2(640.0, 520.0)
var current_recoil: float = 0.0
var melee_cooldown: float = 0.0

var _fire_cooldown: float = 0.0
var _reload_duration: float = 0.0
var _reload_weapon: String = ""
var _muzzle_flash: float = 0.0
var _melee_anim: float = 0.0
var _walk_phase: float = 0.0
var _is_moving: bool = false


func _ready() -> void:
	z_index = int(position.y)
	queue_redraw()


func setup() -> void:
	position = Vector2(GameData.PLAYER_X, 520.0)
	aim_pos = Vector2(GameData.ARENA_W * 0.65, position.y)
	z_index = int(position.y)
	is_reloading = false
	reload_timer = 0.0
	_fire_cooldown = 0.0
	melee_cooldown = 0.0
	current_recoil = 0.0
	_muzzle_flash = 0.0
	_melee_anim = 0.0
	_ensure_ammo_entries()
	queue_redraw()


func _process(delta: float) -> void:
	_tick_timers(delta)
	_handle_movement(delta)
	_update_aim()
	_handle_actions()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			try_fire()


func try_fire() -> bool:
	if is_reloading or _fire_cooldown > 0.0:
		return false
	var weapon_id := GameState.get_active_weapon_id()
	if weapon_id == "":
		return false
	var stats := GameState.get_weapon_stats(weapon_id)
	if stats.is_empty():
		return false
	var mag := int(GameState.weapon_mag.get(weapon_id, 0))
	if mag <= 0:
		dry_fired.emit()
		AudioManager.play_sfx("dry_fire", 0.08, -4.0)
		return false
	GameState.weapon_mag[weapon_id] = mag - 1
	_fire_cooldown = 1.0 / maxf(float(stats.get("fire_rate", 1.0)), 0.1)
	var recoil_kick := float(stats.get("recoil", 0.0))
	current_recoil = clampf(current_recoil + recoil_kick, 0.0, MAX_RECOIL)
	_muzzle_flash = 0.06
	var origin := get_muzzle_pos()
	var dir := _aim_dir()
	var spread := deg_to_rad(get_effective_spread_deg()) * 0.5
	if spread > 0.0001:
		dir = dir.rotated(randf_range(-spread, spread))
	weapon_fired.emit(weapon_id, origin, dir, stats)
	AudioManager.play_sfx(String(stats.get("sfx", weapon_id)), 0.06, 0.0)
	queue_redraw()
	return true


func start_reload() -> bool:
	if is_reloading:
		return false
	var weapon_id := GameState.get_active_weapon_id()
	if weapon_id == "":
		return false
	var stats := GameState.get_weapon_stats(weapon_id)
	if stats.is_empty():
		return false
	var mag_size := int(stats.get("mag_size", 0))
	var mag := int(GameState.weapon_mag.get(weapon_id, 0))
	var reserve := int(GameState.weapon_reserve.get(weapon_id, 0))
	if reserve <= 0 or mag >= mag_size:
		return false
	is_reloading = true
	_reload_weapon = weapon_id
	_reload_duration = maxf(float(stats.get("reload_time", 1.0)), 0.05)
	reload_timer = _reload_duration
	current_recoil = 0.0
	reload_started.emit(_reload_duration)
	AudioManager.play_sfx("reload", 0.04, -3.0)
	queue_redraw()
	return true


func swap_weapon() -> void:
	var slots: Array = GameState.equipped_slots
	if slots.is_empty():
		return
	var count := slots.size()
	var next := clampi(GameState.active_slot, 0, count - 1)
	for i in range(1, count + 1):
		var idx := (GameState.active_slot + i) % count
		if String(slots[idx]) != "":
			next = idx
			break
	GameState.active_slot = next
	is_reloading = false
	reload_timer = 0.0
	_reload_weapon = ""
	_reload_duration = 0.0
	_fire_cooldown = maxf(_fire_cooldown, 0.16)
	current_recoil = 0.0
	_muzzle_flash = 0.0
	_melee_anim = 0.0
	weapon_swapped.emit(GameState.active_slot, GameState.get_active_weapon_id())
	AudioManager.play_sfx("reload", 0.12, -10.0)
	queue_redraw()


func try_melee() -> bool:
	if melee_cooldown > 0.0:
		return false
	melee_cooldown = MELEE_COOLDOWN
	_melee_anim = 0.26
	var origin := global_position + Vector2(18.0, -28.0)
	melee_swung.emit(origin, MELEE_RANGE, MELEE_DAMAGE)
	AudioManager.play_sfx("melee", 0.08, 0.0)
	queue_redraw()
	return true


func get_muzzle_pos() -> Vector2:
	var stats := _active_stats()
	var direction := _aim_dir()
	var length := float(stats.get("length", 26.0))
	var pivot := global_position + Vector2(12.0, -34.0) - direction * (current_recoil * 0.35)
	return pivot + direction * (length + 9.0)


func get_effective_spread_deg() -> float:
	var stats := _active_stats()
	if stats.is_empty():
		return 0.0
	var base := float(stats.get("spread_deg", 0.0))
	var moving_penalty := 1.4 if _is_moving else 0.0
	return clampf(base + current_recoil * 0.9 + moving_penalty, 0.0, 24.0)


func _tick_timers(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	melee_cooldown = maxf(melee_cooldown - delta, 0.0)
	current_recoil = move_toward(current_recoil, 0.0, delta * 22.0)
	_muzzle_flash = maxf(_muzzle_flash - delta, 0.0)
	_melee_anim = maxf(_melee_anim - delta, 0.0)
	if is_reloading:
		reload_timer = maxf(reload_timer - delta, 0.0)
		if reload_timer <= 0.0:
			_finish_reload()


func _handle_movement(delta: float) -> void:
	var axis := Input.get_axis("move_down", "move_up")
	_is_moving = absf(axis) > 0.05
	if _is_moving:
		position.y = clampf(position.y - axis * move_speed * delta, GameData.LANE_MIN_Y, GameData.LANE_MAX_Y)
		_walk_phase += delta * 10.0
	position.x = GameData.PLAYER_X
	z_index = int(position.y)


func _update_aim() -> void:
	if is_inside_tree():
		aim_pos = get_global_mouse_position()
		aim_pos.x = clampf(aim_pos.x, 0.0, GameData.ARENA_W)
		aim_pos.y = clampf(aim_pos.y, 0.0, GameData.ARENA_H)


func _handle_actions() -> void:
	if Input.is_action_just_pressed("swap_weapon"):
		swap_weapon()
	if Input.is_action_just_pressed("reload"):
		start_reload()
	if Input.is_action_just_pressed("melee"):
		try_melee()
	if InputMap.has_action("fire") and Input.is_action_just_pressed("fire"):
		try_fire()
	var stats := _active_stats()
	if bool(stats.get("auto", false)) and _fire_held():
		try_fire()


func _finish_reload() -> void:
	is_reloading = false
	reload_timer = 0.0
	var weapon_id := _reload_weapon
	_reload_weapon = ""
	_reload_duration = 0.0
	if weapon_id != "":
		var stats := GameState.get_weapon_stats(weapon_id)
		var mag_size := int(stats.get("mag_size", 0))
		var mag := int(GameState.weapon_mag.get(weapon_id, 0))
		var reserve := int(GameState.weapon_reserve.get(weapon_id, 0))
		var take := clampi(mag_size - mag, 0, reserve)
		GameState.weapon_mag[weapon_id] = mag + take
		GameState.weapon_reserve[weapon_id] = reserve - take
	reload_finished.emit()
	queue_redraw()


func _ensure_ammo_entries() -> void:
	for slot in GameState.equipped_slots:
		var weapon_id := String(slot)
		if weapon_id == "" or not GameData.WEAPONS.has(weapon_id):
			continue
		var stats: Dictionary = GameState.get_weapon_stats(weapon_id)
		if not GameState.weapon_mag.has(weapon_id):
			GameState.weapon_mag[weapon_id] = int(stats.get("mag_size", 0))
		if not GameState.weapon_reserve.has(weapon_id):
			GameState.weapon_reserve[weapon_id] = int(stats.get("start_reserve", 0))


func _active_weapon_id() -> String:
	return GameState.get_active_weapon_id()


func _active_stats() -> Dictionary:
	var weapon_id := GameState.get_active_weapon_id()
	if weapon_id == "":
		return {}
	return GameState.get_weapon_stats(weapon_id)


func _aim_dir() -> Vector2:
	var shoulder := global_position + Vector2(12.0, -34.0)
	var delta := aim_pos - shoulder
	if delta.length_squared() < 4.0:
		return Vector2.RIGHT
	return delta.normalized()


func _fire_held() -> bool:
	if InputMap.has_action("fire"):
		return Input.is_action_pressed("fire")
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _draw() -> void:
	var stats := _active_stats()
	var direction := _aim_dir()
	_draw_shadow()
	_draw_flashlight(direction)
	_draw_body()
	_draw_weapon(direction, stats)
	_draw_laser(direction, stats)
	_draw_melee_arc(direction)
	_draw_reload_ring()


func _draw_shadow() -> void:
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 18.0, Color(0.0, 0.0, 0.0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flashlight(direction: Vector2) -> void:
	var origin := Vector2(8.0, -60.0)
	var length := 330.0
	var tip_a := origin + direction.rotated(0.15) * length
	var tip_b := origin + direction.rotated(-0.15) * length
	draw_colored_polygon(PackedVector2Array([origin, tip_a, tip_b]), Color(1.0, 0.94, 0.68, 0.045))
	var inner_a := origin + direction.rotated(0.06) * length * 0.9
	var inner_b := origin + direction.rotated(-0.06) * length * 0.9
	draw_colored_polygon(PackedVector2Array([origin, inner_a, inner_b]), Color(1.0, 0.97, 0.8, 0.07))
	draw_circle(origin, 3.5, Color(1.0, 0.95, 0.7, 0.85))
	draw_line(origin, origin + direction * 10.0, Color(0.22, 0.24, 0.26), 4.0)


func _draw_laser(direction: Vector2, stats: Dictionary) -> void:
	if not bool(stats.get("has_laser", false)):
		return
	var start := to_local(get_muzzle_pos())
	var target := to_local(aim_pos)
	if target.distance_to(start) < 60.0:
		target = start + direction * 60.0
	draw_line(start, target, Color(1.0, 0.06, 0.06, 0.18), 6.0, true)
	draw_line(start, target, Color(1.0, 0.1, 0.1, 0.55), 2.0, true)
	draw_line(start, target, Color(1.0, 0.45, 0.4, 0.95), 1.0, true)
	draw_circle(target, 4.0, Color(1.0, 0.1, 0.08, 0.3))
	draw_circle(target, 1.8, Color(1.0, 0.62, 0.55, 1.0))
	draw_circle(start, 2.4, Color(1.0, 0.2, 0.16, 0.9))


func _draw_body() -> void:
	var walk := sin(_walk_phase) * (4.0 if _is_moving else 0.0)
	var dark := Color(0.09, 0.11, 0.15)
	var mid := Color(0.16, 0.19, 0.24)
	var rim := Color(0.34, 0.44, 0.52)
	draw_line(Vector2(-5.0, -34.0), Vector2(-6.0 - walk, -3.0), dark, 8.0)
	draw_line(Vector2(5.0, -34.0), Vector2(7.0 + walk, -3.0), dark, 8.0)
	draw_line(Vector2(-6.0 - walk, -3.0), Vector2(-12.0 - walk, -1.5), mid, 5.0)
	draw_line(Vector2(7.0 + walk, -3.0), Vector2(13.0 + walk, -1.5), mid, 5.0)
	draw_rect(Rect2(-16.0, -62.0, 9.0, 25.0), Color(0.11, 0.13, 0.12), true)
	var torso := PackedVector2Array([
		Vector2(-11.0, -34.0), Vector2(10.0, -34.0),
		Vector2(12.0, -58.0), Vector2(6.0, -66.0),
		Vector2(-11.0, -64.0), Vector2(-14.0, -52.0)
	])
	draw_colored_polygon(torso, dark)
	draw_line(Vector2(-9.0, -50.0), Vector2(9.0, -50.0), mid, 3.0)
	draw_line(Vector2(-11.0, -60.0), Vector2(8.0, -61.0), rim, 1.5)
	draw_line(Vector2(-4.0, -46.0), Vector2(-4.0, -37.0), mid, 1.5)
	draw_circle(Vector2(1.0, -70.0), 8.5, mid)
	draw_arc(Vector2(1.0, -70.0), 9.5, -2.9, -0.2, 12, rim, 1.4)
	draw_rect(Rect2(-7.0, -79.5, 16.0, 4.0), dark, true)
	draw_rect(Rect2(4.0, -78.5, 8.0, 2.5), dark, true)
	draw_circle(Vector2(-3.5, -64.0), 3.0, Color(0.2, 0.24, 0.28))


func _draw_weapon(direction: Vector2, stats: Dictionary) -> void:
	if stats.is_empty():
		return
	var weapon_id := String(stats.get("id", _active_weapon_id()))
	var length := float(stats.get("length", 26.0))
	var accent: Color = stats.get("color", Color(0.7, 0.72, 0.78))
	var metal := Color(0.10, 0.11, 0.13)
	var metal_hi := Color(0.28, 0.31, 0.36)
	var pivot := Vector2(12.0, -34.0) - direction * (current_recoil * 0.35)
	draw_set_transform(pivot, direction.angle(), Vector2.ONE)
	match weapon_id:
		"pistol":
			draw_rect(Rect2(-2.0, -4.0, length, 7.0), metal, true)
			draw_rect(Rect2(length - 5.0, -2.5, 6.0, 3.0), metal_hi, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(-1.0, 2.0), Vector2(7.0, 2.0), Vector2(5.0, 13.0), Vector2(-2.0, 12.0)
			]), metal)
			draw_line(Vector2(2.0, -2.0), Vector2(length - 7.0, -2.0), accent, 1.5)
		"shotgun":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-16.0, -2.0), Vector2(-4.0, -3.0), Vector2(-4.0, 4.0), Vector2(-14.0, 6.0)
			]), metal)
			draw_rect(Rect2(-2.0, -3.5, length + 2.0, 6.0), metal, true)
			draw_rect(Rect2(10.0, 2.5, 13.0, 4.5), accent.darkened(0.45), true)
			draw_line(Vector2(-2.0, -2.5), Vector2(length - 4.0, -2.5), metal_hi, 1.2)
		"smg":
			draw_rect(Rect2(-8.0, -4.0, 34.0, 8.0), metal, true)
			draw_rect(Rect2(5.0, 4.0, 6.0, 14.0), metal_hi, true)
			draw_line(Vector2(-8.0, 1.0), Vector2(-16.0, 5.0), metal, 3.0)
			draw_line(Vector2(0.0, -4.0), Vector2(length - 4.0, -4.0), accent, 1.2)
		"rifle":
			draw_rect(Rect2(-14.0, -2.0, 17.0, 6.0), metal, true)
			draw_rect(Rect2(0.0, -3.0, length, 4.5), metal, true)
			draw_rect(Rect2(9.0, -9.0, 15.0, 4.0), metal_hi, true)
			draw_circle(Vector2(10.0, -7.0), 2.0, accent)
			draw_line(Vector2(length - 8.0, 3.0), Vector2(length - 3.0, 8.0), metal_hi, 2.0)
			draw_line(Vector2(2.0, 1.0), Vector2(length - 5.0, 1.0), accent.darkened(0.2), 1.0)
		"assault_rifle":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-14.0, -3.0), Vector2(-4.0, -4.0), Vector2(-4.0, 4.0), Vector2(-12.0, 5.0)
			]), metal)
			draw_rect(Rect2(0.0, -4.0, length, 7.0), metal, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(12.0, 3.0), Vector2(24.0, 3.0), Vector2(22.0, 16.0), Vector2(14.0, 16.0)
			]), metal_hi)
			draw_line(Vector2(3.0, -4.0), Vector2(length - 6.0, -4.0), accent, 1.5)
			draw_line(Vector2(16.0, -7.0), Vector2(30.0, -7.0), metal_hi, 1.5)
		"rpg":
			draw_rect(Rect2(-16.0, -5.0, length, 10.0), metal, true)
			draw_line(Vector2(-16.0, -5.0), Vector2(length - 4.0, -5.0), metal_hi, 1.2)
			draw_colored_polygon(PackedVector2Array([
				Vector2(length, -7.0), Vector2(length + 12.0, 0.0), Vector2(length, 7.0)
			]), accent.darkened(0.15))
			draw_colored_polygon(PackedVector2Array([
				Vector2(2.0, 5.0), Vector2(9.0, 5.0), Vector2(7.0, 14.0)
			]), metal_hi)
		_:
			draw_rect(Rect2(0.0, -3.0, length, 6.0), metal, true)
			draw_line(Vector2(0.0, -3.0), Vector2(length, -3.0), accent, 1.5)
	if _muzzle_flash > 0.0:
		var flash := _muzzle_flash / 0.06
		var tip := Vector2(length + 9.0, 0.0)
		draw_circle(tip, 2.5 + 3.0 * flash, Color(1.0, 0.85, 0.45, 0.85 * flash))
		draw_line(tip, tip + Vector2(4.0, -7.0 * flash), Color(1.0, 0.92, 0.6, 0.8 * flash), 2.0)
		draw_line(tip, tip + Vector2(4.0, 7.0 * flash), Color(1.0, 0.92, 0.6, 0.8 * flash), 2.0)
		draw_line(tip, tip + Vector2(11.0 * flash, 0.0), Color(1.0, 0.98, 0.8, 0.7 * flash), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_melee_arc(direction: Vector2) -> void:
	if _melee_anim <= 0.0:
		return
	var t := _melee_anim / 0.26
	var base := direction.angle()
	var center := Vector2(14.0, -30.0)
	var start := base - 0.95 + (1.0 - t) * 0.35
	var end := base + 0.55
	draw_arc(center, MELEE_RANGE * 0.8, start, end, 18, Color(0.85, 0.93, 1.0, 0.28 * t), 6.0, true)
	draw_arc(center, MELEE_RANGE * 0.8 - 4.0, start, end, 18, Color(0.95, 0.98, 1.0, 0.5 * t), 2.0, true)


func _draw_reload_ring() -> void:
	if not is_reloading or _reload_duration <= 0.0:
		return
	var ratio := clampf(1.0 - reload_timer / _reload_duration, 0.0, 1.0)
	var center := Vector2(0.0, -46.0)
	draw_arc(center, 22.0, -PI * 0.5, -PI * 0.5 + TAU, 30, Color(0.12, 0.16, 0.2, 0.7), 3.0, true)
	draw_arc(center, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 30, Color(0.45, 0.85, 1.0, 0.85), 3.0, true)
