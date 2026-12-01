class_name Ally
extends Node2D

## AI survivor companion. Holds a firing line just behind the player, picks the
## nearest living zombie and fires on its own cooldown without touching the
## player's magazine. Damage is applied directly when the shot connects, and
## `fired` is always emitted so the battle scene can spawn tracers.

signal fired(origin: Vector2, target_pos: Vector2, weapon_id: String)

const ENGAGE_RANGE := 1000.0
const MUZZLE_OFFSET := Vector2(15.0, -17.0)

var ally_name: String = "Ally"
var weapon_id: String = "pistol"
var accuracy: float = 0.7
var fire_rate_mult: float = 1.0

var _cooldown: float = 0.0
var _aim_pos: Vector2 = Vector2.ZERO
var _target_pos: Vector2 = Vector2.ZERO
var _muzzle_flash: float = 0.0
var _recoil: float = 0.0
var _bob: float = 0.0
var _draw_offset: float = 0.0
var _has_target: bool = false
var _muzzle: Vector2 = Vector2.ZERO


func setup(data: Dictionary, lane_y: float) -> void:
	ally_name = String(data.get("name", "Ally"))
	weapon_id = String(data.get("weapon_id", "pistol"))
	accuracy = clampf(float(data.get("accuracy", 0.7)), 0.0, 1.0)
	fire_rate_mult = maxf(0.1, float(data.get("fire_rate_mult", 1.0)))
	position = Vector2(GameData.ALLY_X, lane_y)
	_cooldown = randf_range(0.5, 1.4)
	_aim_pos = get_muzzle_pos() + Vector2(220.0, -18.0)
	_muzzle = get_muzzle_pos()
	_bob = randf_range(0.0, TAU)
	z_index = 3
	queue_redraw()


func tick_ai(delta: float, zombies: Array) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_muzzle_flash = maxf(0.0, _muzzle_flash - delta * 6.0)
	_recoil = maxf(0.0, _recoil - delta * 8.0)
	_bob += delta
	_draw_offset = sin(_bob * 2.1) * 1.1

	var target: Node2D = _find_nearest_target(zombies)
	_has_target = target != null
	if target == null:
		_aim_pos = _aim_pos.lerp(get_muzzle_pos() + Vector2(210.0, -16.0), clampf(delta * 2.4, 0.0, 1.0))
		queue_redraw()
		return

	_target_pos = _resolve_aim_point(target)
	var desired: Vector2 = get_muzzle_pos() + (_target_pos - get_muzzle_pos()).normalized() * 240.0
	_aim_pos = _aim_pos.lerp(desired, clampf(delta * 9.0, 0.0, 1.0))
	if _cooldown <= 0.0:
		_fire_at(target)
	queue_redraw()


func get_muzzle_pos() -> Vector2:
	return global_position + MUZZLE_OFFSET


func get_aim_pos() -> Vector2:
	return _aim_pos


func has_target() -> bool:
	return _has_target


func _find_nearest_target(zombies: Array) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	for entry in zombies:
		if not is_instance_valid(entry):
			continue
		if not (entry is Node2D):
			continue
		var candidate: Node2D = entry
		var alive_value: Variant = candidate.get("is_alive")
		if alive_value != null and not bool(alive_value):
			continue
		var ratio: Variant = candidate.get("hp")
		if ratio != null and float(ratio) <= 0.0:
			continue
		var dist: float = candidate.global_position.distance_to(global_position)
		if dist > ENGAGE_RANGE:
			continue
		if dist < best_dist:
			best_dist = dist
			best = candidate
	return best


func _resolve_aim_point(target: Node2D) -> Vector2:
	if target.has_method("get_head_world_pos") and randf() < 0.35:
		return target.get_head_world_pos()
	if target.has_method("get_body_world_pos"):
		return target.get_body_world_pos()
	return target.global_position


func _fire_at(target: Node2D) -> void:
	var stats: Dictionary = _weapon_stats()
	var rate: float = maxf(0.25, float(stats.get("fire_rate", 2.0)) * fire_rate_mult)
	_cooldown = 1.0 / rate
	_muzzle_flash = 1.0
	_recoil = 1.0
	_muzzle = get_muzzle_pos()

	var aim: Vector2 = _target_pos
	var connected: bool = randf() <= accuracy
	var headshot: bool = false
	if connected:
		headshot = randf() < 0.2
	else:
		aim += Vector2(randf_range(-46.0, 34.0), randf_range(-34.0, 46.0))

	if connected and is_instance_valid(target) and target.has_method("take_damage"):
		var damage: float = float(stats.get("damage", 12.0)) * randf_range(0.9, 1.1)
		target.take_damage(damage, headshot, float(stats.get("knockback", 0.0)) * 0.7)

	fired.emit(_muzzle, aim, weapon_id)
	_play_sfx(String(stats.get("sfx", weapon_id)))


func _weapon_stats() -> Dictionary:
	if GameData.WEAPONS.has(weapon_id):
		return GameData.WEAPONS[weapon_id]
	return {}


func _play_sfx(sfx_name: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.play_sfx(sfx_name, 0.1, -7.0)


func _draw() -> void:
	var stats: Dictionary = _weapon_stats()
	var weapon_length: float = float(stats.get("length", 18.0))
	var weapon_color: Color = stats.get("color", Color(0.55, 0.57, 0.6))
	var body_color := Color(0.09, 0.11, 0.14)
	var gear_color := Color(0.17, 0.2, 0.24)
	var rim_color := Color(0.34, 0.42, 0.5, 0.85)
	var origin := Vector2(0.0, _draw_offset)

	var aim_dir: Vector2 = (_aim_pos - get_muzzle_pos()).normalized()
	if aim_dir == Vector2.ZERO:
		aim_dir = Vector2.RIGHT
	if aim_dir.x < 0.0:
		aim_dir = Vector2(aim_dir.x, aim_dir.y * 0.25).normalized()

	draw_rect(Rect2(origin + Vector2(-15.0, 24.0), Vector2(32.0, 7.0)), Color(0.0, 0.0, 0.0, 0.35))

	var stride: float = sin(_bob * 2.1) * 2.4
	draw_line(origin + Vector2(-4.0, 6.0), origin + Vector2(-7.0 + stride, 24.0), body_color, 5.0)
	draw_line(origin + Vector2(3.0, 6.0), origin + Vector2(5.0 - stride, 24.0), body_color, 5.0)
	draw_line(origin + Vector2(-7.0 + stride, 24.0), origin + Vector2(-11.0 + stride, 24.0), body_color.darkened(0.2), 4.0)
	draw_line(origin + Vector2(5.0 - stride, 24.0), origin + Vector2(9.0 - stride, 24.0), body_color.darkened(0.2), 4.0)

	var torso := Rect2(origin + Vector2(-7.0, -12.0), Vector2(14.0, 20.0))
	draw_rect(torso, body_color)
	draw_rect(Rect2(origin + Vector2(-9.0, -10.0), Vector2(4.0, 15.0)), gear_color)
	draw_line(origin + Vector2(-7.0, -6.0), origin + Vector2(7.0, -4.0), rim_color, 1.0)
	draw_rect(Rect2(origin + Vector2(-4.0, -12.0), Vector2(9.0, 5.0)), gear_color.lightened(0.1))

	var head_center: Vector2 = origin + Vector2(2.0, -20.0)
	draw_circle(head_center, 6.2, body_color)
	draw_arc(head_center, 6.6, PI, TAU, 12, rim_color, 1.4)
	draw_rect(Rect2(head_center + Vector2(-6.4, -7.6), Vector2(13.0, 3.0)), gear_color)

	var shoulder: Vector2 = origin + Vector2(3.0, -6.0)
	var muzzle: Vector2 = shoulder + aim_dir * (weapon_length + 12.0)
	draw_line(shoulder, shoulder + aim_dir * 9.0, gear_color.lightened(0.12), 4.0)
	draw_line(shoulder + aim_dir * 6.0, muzzle, weapon_color.darkened(0.1), 4.4)
	draw_line(shoulder + aim_dir * 6.0, muzzle - aim_dir * 3.0, weapon_color.lightened(0.3), 1.4)
	draw_circle(shoulder + aim_dir * 8.0, 2.4, gear_color.lightened(0.25))

	if _recoil > 0.0:
		var kick: Vector2 = shoulder - aim_dir * _recoil * 2.4
		draw_line(kick, muzzle - aim_dir * _recoil * 2.4, weapon_color, 4.0)

	if _muzzle_flash > 0.0:
		var flash_alpha: float = clampf(_muzzle_flash, 0.0, 1.0)
		var flash_r: float = 4.0 + 7.0 * flash_alpha
		draw_circle(muzzle, flash_r, Color(1.0, 0.87, 0.5, 0.75 * flash_alpha))
		draw_circle(muzzle, flash_r * 0.5, Color(1.0, 1.0, 0.92, 0.9 * flash_alpha))
		var perp := Vector2(-aim_dir.y, aim_dir.x)
		draw_line(muzzle, muzzle + aim_dir * 13.0 * flash_alpha, Color(1.0, 0.8, 0.45, 0.55 * flash_alpha), 2.0)
		draw_line(muzzle, muzzle + perp * 7.0 * flash_alpha, Color(1.0, 0.8, 0.45, 0.4 * flash_alpha), 1.4)
		draw_line(muzzle, muzzle - perp * 7.0 * flash_alpha, Color(1.0, 0.8, 0.45, 0.4 * flash_alpha), 1.4)

	if _has_target:
		draw_line(origin + Vector2(8.0, -8.0), to_local(_aim_pos), Color(0.55, 0.75, 0.9, 0.06), 1.0)

	var font: Font = ThemeDB.fallback_font
	if font != null and not ally_name.is_empty():
		draw_string(font, Vector2(-26.0, -34.0), ally_name, HORIZONTAL_ALIGNMENT_CENTER, 52.0, 10, Color(0.72, 0.8, 0.88, 0.7))
