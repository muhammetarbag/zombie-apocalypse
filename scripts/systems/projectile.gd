class_name Projectile
extends Node2D

signal hit_zombie(zombie: Zombie, pos: Vector2, damage: float, is_headshot: bool, knockback: float)
signal rocket_exploded(pos: Vector2, radius: float, damage: float)
signal acid_hit_barricade(pos: Vector2, damage: float)

const MAX_LIFETIME := 6.0
const MAX_TRAIL_POINTS := 18

var velocity: Vector2 = Vector2.ZERO
var bullet_speed: float = 0.0
var bullet_damage: float = 0.0
var head_mult: float = 2.0
var knockback_force: float = 0.0
var pierce_count: int = 0
var rocket_mode: bool = false
var explode_radius: float = 0.0
var bullet_color: Color = Color(1.0, 0.92, 0.62)
var is_acid: bool = false
var acid_damage: float = 0.0
var acid_speed: float = 0.0
var acid_target: Vector2 = Vector2.ZERO
var life: float = 0.0

var _hit_ids: Dictionary = {}
var _trail: PackedVector2Array = PackedVector2Array()
var _acid_start: Vector2 = Vector2.ZERO
var _acid_distance: float = 1.0
var _acid_progress: float = 0.0
var _acid_arc: float = 0.0


func setup_bullet(origin: Vector2, dir: Vector2, speed: float, damage: float, headshot_mult: float, knockback: float, pierce: int, is_rocket: bool, blast_radius: float, color: Color) -> void:
	position = origin
	var direction := dir.normalized()
	if direction.length_squared() < 0.5:
		direction = Vector2.RIGHT
	bullet_speed = maxf(speed, 1.0)
	bullet_damage = maxf(damage, 0.0)
	head_mult = maxf(headshot_mult, 1.0)
	knockback_force = maxf(knockback, 0.0)
	pierce_count = maxi(pierce, 0)
	rocket_mode = is_rocket
	explode_radius = maxf(blast_radius, 0.0)
	bullet_color = color
	is_acid = false
	velocity = direction * bullet_speed
	rotation = direction.angle()
	life = 0.0
	_hit_ids.clear()
	_trail = PackedVector2Array([origin])
	z_index = 950
	queue_redraw()


func setup_acid(origin: Vector2, target_pos: Vector2, speed: float, damage: float) -> void:
	is_acid = true
	rocket_mode = false
	position = origin
	_acid_start = origin
	acid_target = target_pos
	acid_speed = maxf(speed, 20.0)
	acid_damage = maxf(damage, 0.0)
	bullet_damage = acid_damage
	_acid_distance = maxf(origin.distance_to(target_pos), 1.0)
	_acid_progress = 0.0
	_acid_arc = clampf(_acid_distance * 0.16, 18.0, 84.0)
	velocity = Vector2(-acid_speed, 0.0)
	rotation = (target_pos - origin).angle()
	life = 0.0
	_trail = PackedVector2Array([origin])
	z_index = 951
	queue_redraw()


func tick_projectile(delta: float, zombies: Array, barricade: Node) -> bool:
	if delta <= 0.0:
		return true
	life += delta
	if is_acid:
		return _tick_acid(delta, barricade)
	return _tick_bullet(delta, zombies, barricade)


@warning_ignore("unused_parameter")
func _tick_bullet(delta: float, zombies: Array, barricade: Node) -> bool:
	var travel := velocity * delta
	if travel.length_squared() < 0.0001:
		return true
	var start := position
	var end := start + travel
	var from := start
	var remaining := travel
	var guard := 0
	while guard < 16:
		guard += 1
		var hit := _closest_hit(from, remaining, zombies)
		if hit.is_empty():
			break
		var zombie: Zombie = hit.get("zombie")
		var point: Vector2 = hit.get("point")
		var is_headshot: bool = hit.get("head", false)
		if rocket_mode:
			position = point
			_explode(point, zombies)
			return false
		var applied := bullet_damage * (head_mult if is_headshot else 1.0)
		zombie.take_damage(applied, is_headshot, knockback_force)
		hit_zombie.emit(zombie, point, applied, is_headshot, knockback_force)
		AudioManager.play_sfx("zombie_hit", 0.12, -6.0)
		_hit_ids[zombie.get_instance_id()] = true
		if pierce_count <= 0:
			position = point
			_trail_add(point)
			return false
		pierce_count -= 1
		var direction := velocity.normalized()
		var travelled := from.distance_to(point)
		var left := maxf(from.distance_to(end) - travelled - 1.0, 0.0)
		if left <= 0.0:
			position = point
			return false
		from = point + direction
		remaining = direction * left
	position = end
	_trail_add(end)
	if life > MAX_LIFETIME:
		return false
	if position.x < -80.0 or position.x > GameData.ARENA_W + 220.0:
		return false
	if position.y < -60.0 or position.y > GameData.ARENA_H + 60.0:
		return false
	if velocity.x < 0.0 and position.x <= GameData.BARRICADE_X + 6.0:
		return false
	return true


func _closest_hit(from: Vector2, delta_vec: Vector2, zombies: Array) -> Dictionary:
	var to := from + delta_vec
	var best: Dictionary = {}
	var best_t := 2.0
	for i in range(zombies.size()):
		var node: Variant = zombies[i]
		if node == null or not is_instance_valid(node) or not (node is Zombie):
			continue
		var zombie: Zombie = node
		if not zombie.is_alive or _hit_ids.has(zombie.get_instance_id()):
			continue
		var head_t := _segment_circle(from, to, zombie.get_head_world_pos(), zombie.get_head_radius())
		var body_t := _segment_circle(from, to, zombie.get_body_world_pos(), zombie.get_body_radius())
		var hit_t := -1.0
		var headshot := false
		if head_t >= 0.0:
			hit_t = head_t
			headshot = true
		elif body_t >= 0.0:
			hit_t = body_t
		if hit_t >= 0.0 and hit_t < best_t:
			best_t = hit_t
			best = {"zombie": zombie, "point": from + delta_vec * hit_t, "head": headshot}
	return best


func _segment_circle(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	if radius <= 0.0:
		return -1.0
	var delta_vec := to - from
	var a := delta_vec.dot(delta_vec)
	var offset := from - center
	if a <= 0.000001:
		return 0.0 if offset.dot(offset) <= radius * radius else -1.0
	var b := 2.0 * offset.dot(delta_vec)
	var c := offset.dot(offset) - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0.0:
		return -1.0
	var root := sqrt(discriminant)
	var t1 := (-b - root) / (2.0 * a)
	var t2 := (-b + root) / (2.0 * a)
	if t1 >= 0.0 and t1 <= 1.0:
		return t1
	if t2 >= 0.0 and t2 <= 1.0:
		return t2
	if t1 < 0.0 and t2 > 1.0:
		return 0.0
	return -1.0


func _tick_acid(delta: float, barricade: Node) -> bool:
	_acid_progress = minf(_acid_progress + (acid_speed * delta) / _acid_distance, 1.0)
	var base := _acid_start.lerp(acid_target, _acid_progress)
	position = base + Vector2(0.0, -sin(_acid_progress * PI) * _acid_arc)
	rotation = (acid_target - _acid_start).angle()
	_trail_add(position)
	queue_redraw()
	if _acid_progress >= 1.0 or position.x <= GameData.BARRICADE_X + 10.0:
		_impact_acid(barricade)
		return false
	return life <= MAX_LIFETIME


func _impact_acid(barricade: Node) -> void:
	if barricade != null and is_instance_valid(barricade) and barricade.has_method("apply_damage"):
		barricade.apply_damage(acid_damage, null, position.y)
	acid_hit_barricade.emit(position, acid_damage)
	AudioManager.play_sfx("barricade_hit", 0.18, -6.0)


func _explode(point: Vector2, zombies: Array) -> void:
	position = point
	_trail_add(point)
	for i in range(zombies.size()):
		var node: Variant = zombies[i]
		if node == null or not is_instance_valid(node) or not (node is Zombie):
			continue
		var zombie: Zombie = node
		if not zombie.is_alive:
			continue
		if zombie.get_body_world_pos().distance_to(point) <= explode_radius + zombie.get_body_radius():
			zombie.take_damage(bullet_damage, false, knockback_force * 0.5)
	rocket_exploded.emit(point, explode_radius, bullet_damage)
	AudioManager.play_sfx("rpg_boom", 0.05, 0.0)


func _trail_add(point: Vector2) -> void:
	_trail.append(point)
	while _trail.size() > MAX_TRAIL_POINTS:
		_trail.remove_at(0)


func _draw() -> void:
	if is_acid:
		_draw_acid()
	elif rocket_mode:
		_draw_rocket()
	else:
		_draw_bullet()


func _draw_bullet() -> void:
	var glow := Color(bullet_color.r, bullet_color.g, bullet_color.b, 0.22)
	draw_line(Vector2(-22.0, 0.0), Vector2(0.0, 0.0), glow, 4.0, true)
	draw_line(Vector2(-15.0, 0.0), Vector2(1.5, 0.0), bullet_color, 2.0, true)
	draw_line(Vector2(-10.0, 0.0), Vector2(-1.0, 0.0), Color(1.0, 1.0, 1.0, 0.95), 1.0, true)
	draw_circle(Vector2.ZERO, 2.2, bullet_color)


func _draw_rocket() -> void:
	if _trail.size() > 1:
		for i in range(1, _trail.size()):
			var alpha := float(i) / float(_trail.size())
			draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(0.55, 0.56, 0.6, 0.06 + 0.22 * alpha), 5.0, true)
	draw_rect(Rect2(-12.0, -4.0, 24.0, 8.0), Color(0.18, 0.2, 0.22), true)
	draw_rect(Rect2(-12.0, -4.0, 24.0, 2.0), Color(0.4, 0.42, 0.46), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(12.0, -4.0), Vector2(22.0, 0.0), Vector2(12.0, 4.0)
	]), bullet_color.darkened(0.1))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12.0, -4.0), Vector2(-18.0, -9.0), Vector2(-8.0, -4.0)
	]), Color(0.28, 0.3, 0.34))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12.0, 4.0), Vector2(-18.0, 9.0), Vector2(-8.0, 4.0)
	]), Color(0.28, 0.3, 0.34))
	var flicker := 0.7 + 0.3 * sin(life * 45.0)
	draw_circle(Vector2(-17.0, 0.0), 3.5 * flicker, Color(1.0, 0.72, 0.3, 0.9))
	draw_line(Vector2(-17.0, 0.0), Vector2(-27.0 - 6.0 * flicker, 0.0), Color(1.0, 0.55, 0.2, 0.55), 3.0)


func _draw_acid() -> void:
	if _trail.size() > 1:
		for i in range(1, _trail.size()):
			var alpha := float(i) / float(_trail.size())
			draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(0.35, 0.95, 0.3, 0.1 + 0.25 * alpha), 3.0, true)
	var wobble := 1.0 + 0.12 * sin(life * 22.0)
	draw_circle(Vector2.ZERO, 9.0 * wobble, Color(0.25, 0.85, 0.22, 0.3))
	draw_circle(Vector2.ZERO, 6.5 * wobble, Color(0.45, 1.0, 0.4, 0.9))
	draw_circle(Vector2(-1.5, -1.5), 2.6, Color(0.85, 1.0, 0.75, 0.95))
	draw_circle(Vector2(3.0, 3.0), 1.4, Color(0.3, 0.7, 0.2, 0.8))
