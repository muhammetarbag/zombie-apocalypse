class_name Zombie
extends Node2D

signal died(zombie: Zombie, was_headshot: bool, scrap_reward: int)
signal spit_projectile(origin: Vector2, target_pos: Vector2, damage: float, speed: float)
signal exploded(pos: Vector2, radius: float, damage: float, source_zombie: Zombie)

const HIT_FLASH_TIME := 0.12
const DEATH_TIME := 0.7

var zombie_type: String = "walker"
var stats: Dictionary = {}
var hp: float = 100.0
var max_hp: float = 100.0
var is_alive: bool = true
var stun_timer: float = 0.0

var _attack_timer: float = 0.0
var _walk_phase: float = 0.0
var _spark_phase: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	z_index = int(position.y)
	queue_redraw()


func setup(p_type: String, spawn_pos: Vector2, hp_scale: float = 1.0) -> void:
	zombie_type = p_type if GameData.ZOMBIES.has(p_type) else "walker"
	stats = GameData.ZOMBIES[zombie_type].duplicate(true)
	max_hp = maxf(float(stats.get("max_hp", 100.0)) * maxf(hp_scale, 0.05), 1.0)
	hp = max_hp
	position = spawn_pos
	is_alive = true
	stun_timer = 0.0
	_attack_timer = randf_range(0.05, 0.35)
	_walk_phase = randf_range(0.0, TAU)
	_spark_phase = 0.0
	_flash_timer = 0.0
	modulate = Color.WHITE
	z_index = int(position.y)
	queue_redraw()


func take_damage(amount: float, is_headshot: bool = false, knockback: float = 0.0) -> void:
	if not is_alive:
		return
	var armor := clampf(float(stats.get("armor", 0.0)), 0.0, 0.95)
	var reduction := armor * (0.5 if is_headshot else 1.0)
	hp = maxf(hp - maxf(amount, 0.0) * (1.0 - reduction), 0.0)
	if knockback > 0.0:
		position.x += knockback
	_flash_timer = HIT_FLASH_TIME
	modulate = Color(1.9, 1.45, 1.45)
	if hp <= 0.0:
		_die(is_headshot)
	queue_redraw()


func apply_stun(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	stun_timer = maxf(stun_timer, duration)
	_spark_phase = 0.0
	queue_redraw()


func get_head_world_pos() -> Vector2:
	return global_position + Vector2(0.0, float(stats.get("head_offset_y", -_height() * 0.85)))


func get_body_world_pos() -> Vector2:
	return global_position + Vector2(0.0, -_height() * 0.40)


func get_head_radius() -> float:
	return maxf(float(stats.get("head_radius", 12.0)), 4.0)


func get_body_radius() -> float:
	return maxf(float(stats.get("radius", 18.0)), 8.0)


func check_hit(point: Vector2, extra_radius: float = 0.0) -> String:
	if not is_alive:
		return ""
	if point.distance_to(get_head_world_pos()) <= get_head_radius() + extra_radius:
		return "head"
	if point.distance_to(get_body_world_pos()) <= get_body_radius() + extra_radius:
		return "body"
	return ""


func tick_zombie(delta: float, barricade: Node) -> void:
	if delta <= 0.0 or not is_alive:
		return
	_flash_timer = maxf(_flash_timer - delta, 0.0)
	modulate = Color.WHITE.lerp(Color(1.9, 1.45, 1.45), clampf(_flash_timer / HIT_FLASH_TIME, 0.0, 1.0))
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	if stun_timer > 0.0:
		stun_timer = maxf(stun_timer - delta, 0.0)
		_spark_phase += delta * 30.0
		queue_redraw()
		return
	_walk_phase += delta * (5.5 + float(stats.get("speed", 40.0)) * 0.05)
	var speed := float(stats.get("speed", 40.0))
	var stop_x := GameData.BARRICADE_X + float(stats.get("attack_range", 34.0))
	if position.x > stop_x:
		position.x = maxf(position.x - speed * delta, stop_x)
	else:
		_try_attack(barricade)
	z_index = int(position.y)
	queue_redraw()


func _try_attack(barricade: Node) -> void:
	if _attack_timer > 0.0:
		return
	_attack_timer = maxf(float(stats.get("attack_interval", 1.0)), 0.15)
	if bool(stats.get("ranged", false)):
		var origin := get_head_world_pos() + Vector2(-6.0, 2.0)
		var target := Vector2(GameData.BARRICADE_X + 8.0, clampf(position.y + randf_range(-16.0, 16.0), GameData.LANE_MIN_Y, GameData.LANE_MAX_Y))
		spit_projectile.emit(origin, target, float(stats.get("attack_damage", 8.0)), float(stats.get("projectile_speed", 340.0)))
		return
	if barricade == null or not is_instance_valid(barricade):
		return
	if barricade.has_method("apply_damage"):
		barricade.apply_damage(float(stats.get("attack_damage", 8.0)), self, position.y)
		AudioManager.play_sfx("barricade_hit", 0.1, -5.0)


func _die(was_headshot: bool) -> void:
	if not is_alive:
		return
	is_alive = false
	hp = 0.0
	stun_timer = 0.0
	_flash_timer = 0.0
	if bool(stats.get("explodes", false)):
		exploded.emit(global_position, float(stats.get("explode_radius", 0.0)), float(stats.get("explode_damage", 0.0)), self)
	died.emit(self, was_headshot, int(stats.get("scrap_reward", 0)))
	if is_inside_tree():
		var tween := create_tween()
		tween.tween_interval(DEATH_TIME)
		tween.tween_callback(queue_free)
	queue_redraw()


func _height() -> float:
	return maxf(float(stats.get("height", 90.0)), 24.0)


func _base_color() -> Color:
	var base: Color = stats.get("color", Color(0.34, 0.44, 0.30))
	return base.darkened(0.62)


func _accent_color() -> Color:
	var accent: Color = stats.get("accent_color", Color(0.6, 0.9, 0.45))
	return accent


func _draw() -> void:
	if stats.is_empty():
		return
	_draw_shadow()
	if not is_alive:
		draw_set_transform(Vector2.ZERO, -1.35, Vector2.ONE)
		_draw_silhouette()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	_draw_silhouette()
	_draw_health_bar()
	if stun_timer > 0.0:
		_draw_stun_sparks()


func _draw_silhouette() -> void:
	match zombie_type:
		"runner":
			_draw_runner()
		"brute":
			_draw_brute()
		"spitter":
			_draw_spitter()
		"bloater":
			_draw_bloater()
		_:
			_draw_walker()


func _draw_shadow() -> void:
	draw_set_transform(Vector2(0.0, 1.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, _height() * 0.22, Color(0.0, 0.0, 0.0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_head(h: float, lean: Vector2, accent: Color) -> void:
	var center := Vector2(lean.x, float(stats.get("head_offset_y", -h * 0.85)))
	var radius := get_head_radius()
	var body := _base_color().lightened(0.05)
	draw_circle(center, radius, body)
	draw_line(center + Vector2(-radius * 1.0, radius * 0.4), center + Vector2(radius * 0.7, radius * 0.25), body.darkened(0.35), 2.0)
	draw_circle(center + Vector2(-radius * 0.42, -radius * 0.15), radius * 0.19, accent.darkened(0.15))
	draw_circle(center + Vector2(-radius * 0.52, -radius * 0.15), radius * 0.07, Color(1.0, 0.96, 0.82, 0.85))


func _draw_walker() -> void:
	var h := _height()
	var body := _base_color()
	var accent := _accent_color()
	var stride := sin(_walk_phase) * h * 0.05
	draw_line(Vector2(-h * 0.05, -h * 0.34), Vector2(-h * 0.16 - stride, -2.0), body, h * 0.075)
	draw_line(Vector2(h * 0.05, -h * 0.34), Vector2(h * 0.10 + stride, -2.0), body, h * 0.075)
	var torso := PackedVector2Array([
		Vector2(-h * 0.17, -h * 0.33), Vector2(h * 0.14, -h * 0.34),
		Vector2(h * 0.10, -h * 0.66), Vector2(-h * 0.20, -h * 0.70)
	])
	draw_colored_polygon(torso, body)
	draw_line(Vector2(-h * 0.14, -h * 0.60), Vector2(h * 0.09, -h * 0.63), accent.darkened(0.35), 2.0)
	draw_line(Vector2(-h * 0.08, -h * 0.62), Vector2(-h * 0.30, -h * 0.40 + stride * 0.6), body, h * 0.055)
	draw_line(Vector2(-h * 0.30, -h * 0.40 + stride * 0.6), Vector2(-h * 0.36, -h * 0.24), body, h * 0.045)
	draw_circle(Vector2(-h * 0.37, -h * 0.22), h * 0.035, body)
	_draw_head(h, Vector2(-h * 0.045, 0.0), accent)


func _draw_runner() -> void:
	var h := _height()
	var body := _base_color()
	var accent := _accent_color()
	var stride := sin(_walk_phase) * h * 0.12
	draw_line(Vector2(-h * 0.04, -h * 0.40), Vector2(-h * 0.22 - stride, -2.0), body, h * 0.06)
	draw_line(Vector2(h * 0.04, -h * 0.40), Vector2(h * 0.16 + stride, -2.0), body, h * 0.06)
	var torso := PackedVector2Array([
		Vector2(-h * 0.13, -h * 0.38), Vector2(h * 0.13, -h * 0.40),
		Vector2(h * 0.16, -h * 0.70), Vector2(-h * 0.12, -h * 0.74)
	])
	draw_colored_polygon(torso, body)
	draw_line(Vector2(-h * 0.02, -h * 0.44), Vector2(h * 0.13, -h * 0.70), accent.darkened(0.4), 2.0)
	draw_line(Vector2(h * 0.10, -h * 0.66), Vector2(h * 0.34, -h * 0.44), body, h * 0.045)
	draw_line(Vector2(h * 0.10, -h * 0.62), Vector2(h * 0.30, -h * 0.34), body, h * 0.04)
	_draw_head(h, Vector2(-h * 0.02, 0.0), accent)


func _draw_brute() -> void:
	var h := _height()
	var body := _base_color()
	var accent := _accent_color()
	var stride := sin(_walk_phase) * h * 0.03
	draw_line(Vector2(-h * 0.11, -h * 0.30), Vector2(-h * 0.14 - stride, -2.0), body, h * 0.11)
	draw_line(Vector2(h * 0.11, -h * 0.30), Vector2(h * 0.14 + stride, -2.0), body, h * 0.11)
	var torso := PackedVector2Array([
		Vector2(-h * 0.20, -h * 0.30), Vector2(h * 0.20, -h * 0.30),
		Vector2(h * 0.30, -h * 0.62), Vector2(h * 0.16, -h * 0.76),
		Vector2(-h * 0.18, -h * 0.76), Vector2(-h * 0.30, -h * 0.60)
	])
	draw_colored_polygon(torso, body)
	draw_line(Vector2(-h * 0.20, -h * 0.56), Vector2(h * 0.20, -h * 0.58), accent, 3.0)
	draw_line(Vector2(-h * 0.16, -h * 0.45), Vector2(h * 0.16, -h * 0.46), accent.darkened(0.25), 2.0)
	draw_circle(Vector2(-h * 0.21, -h * 0.66), h * 0.035, accent.lightened(0.1))
	draw_circle(Vector2(h * 0.21, -h * 0.66), h * 0.035, accent.lightened(0.1))
	draw_line(Vector2(-h * 0.27, -h * 0.64), Vector2(-h * 0.33, -h * 0.32 + stride), body, h * 0.10)
	draw_line(Vector2(h * 0.27, -h * 0.64), Vector2(h * 0.33, -h * 0.32 - stride), body, h * 0.10)
	draw_circle(Vector2(-h * 0.34, -h * 0.29 + stride), h * 0.065, body.lightened(0.05))
	draw_circle(Vector2(h * 0.34, -h * 0.29 - stride), h * 0.065, body.lightened(0.05))
	_draw_head(h, Vector2(-h * 0.02, 0.0), accent)


func _draw_spitter() -> void:
	var h := _height()
	var body := _base_color()
	var accent := _accent_color()
	var stride := sin(_walk_phase) * h * 0.05
	draw_line(Vector2(-h * 0.05, -h * 0.32), Vector2(-h * 0.14 - stride, -2.0), body, h * 0.06)
	draw_line(Vector2(h * 0.05, -h * 0.32), Vector2(h * 0.10 + stride, -2.0), body, h * 0.06)
	var torso := PackedVector2Array([
		Vector2(-h * 0.14, -h * 0.32), Vector2(h * 0.12, -h * 0.33),
		Vector2(h * 0.10, -h * 0.68), Vector2(-h * 0.13, -h * 0.70)
	])
	draw_colored_polygon(torso, body)
	var head_y := float(stats.get("head_offset_y", -h * 0.85))
	var sac := Vector2(-h * 0.02, head_y + get_head_radius() + h * 0.055)
	draw_circle(sac, h * 0.115, Color(accent.r, accent.g, accent.b, 0.16))
	draw_circle(sac, h * 0.078, Color(accent.r, accent.g, accent.b, 0.5))
	draw_circle(sac + Vector2(-h * 0.012, h * 0.008), h * 0.042, accent.lightened(0.3))
	for i in range(3):
		var dy := fmod(_walk_phase * 7.0 + float(i) * 9.0, h * 0.16)
		draw_circle(sac + Vector2(-h * 0.045 + float(i) * h * 0.045, h * 0.07 + dy), 1.8, Color(0.55, 1.0, 0.4, 0.55))
	draw_line(Vector2(-h * 0.10, -h * 0.62), Vector2(-h * 0.26, -h * 0.46), body, h * 0.05)
	draw_line(Vector2(h * 0.09, -h * 0.62), Vector2(h * 0.22, -h * 0.48), body, h * 0.05)
	_draw_head(h, Vector2(-h * 0.02, 0.0), accent)


func _draw_bloater() -> void:
	var h := _height()
	var body := _base_color()
	var accent := _accent_color()
	var breathe := 1.0 + sin(_walk_phase * 0.8) * 0.035
	draw_line(Vector2(-h * 0.08, -h * 0.22), Vector2(-h * 0.12, -2.0), body, h * 0.09)
	draw_line(Vector2(h * 0.08, -h * 0.22), Vector2(h * 0.12, -2.0), body, h * 0.09)
	var belly := Vector2(0.0, -h * 0.34)
	draw_circle(belly, h * 0.30 * breathe, body)
	draw_circle(belly + Vector2(-h * 0.06, -h * 0.04), h * 0.18 * breathe, body.lightened(0.05))
	var spots := [
		Vector2(-0.14, -0.42), Vector2(0.10, -0.40), Vector2(-0.02, -0.24),
		Vector2(0.18, -0.28), Vector2(-0.20, -0.30)
	]
	for spot in spots:
		var point: Vector2 = Vector2(spot.x * h, spot.y * h)
		draw_circle(point, h * 0.035, Color(accent.r, accent.g, accent.b, 0.35))
		draw_circle(point, h * 0.016, accent.lightened(0.25))
	draw_line(Vector2(-h * 0.26, -h * 0.48), Vector2(-h * 0.34, -h * 0.32), body, h * 0.06)
	draw_line(Vector2(h * 0.26, -h * 0.48), Vector2(h * 0.34, -h * 0.32), body, h * 0.06)
	_draw_head(h, Vector2.ZERO, accent)


func _draw_health_bar() -> void:
	if max_hp <= 0.0 or hp >= max_hp - 0.01:
		return
	var width := maxf(30.0, _height() * 0.34)
	var top := float(stats.get("head_offset_y", -_height() * 0.85)) - get_head_radius() - 11.0
	draw_rect(Rect2(-width * 0.5, top, width, 4.0), Color(0.03, 0.05, 0.05, 0.7), true)
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	var color := Color(0.9, 0.25, 0.2).lerp(Color(0.45, 0.9, 0.35), ratio)
	draw_rect(Rect2(-width * 0.5 + 0.5, top + 0.5, (width - 1.0) * ratio, 3.0), color, true)


func _draw_stun_sparks() -> void:
	var h := _height()
	for i in range(3):
		var anchor := Vector2(0.0, -h * (0.35 + 0.18 * float(i)))
		var points := PackedVector2Array()
		for k in range(4):
			var angle := _spark_phase + float(i) * 2.1 + float(k) * 1.5
			points.append(anchor + Vector2(cos(angle) * (8.0 + float(k) * 5.0), sin(angle) * (5.0 + float(k) * 3.0)))
		draw_polyline(points, Color(0.7, 0.95, 1.0, 0.55 + 0.25 * sin(_spark_phase + float(i))), 1.6)
	draw_circle(Vector2(0.0, float(stats.get("head_offset_y", -h * 0.85))), get_head_radius() + 5.0, Color(0.7, 0.95, 1.0, 0.12))
