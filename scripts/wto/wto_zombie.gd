class_name WtoZombie
extends Node2D

## Hand-drawn 2D isometric zombie (facing NW / up-left toward the diagonal
## barricade) with TRUE multi-frame walk/sprint/attack sprite animation,
## organic stride bounce, knockback, hit/electric flashes, curved ground health
## arc, and dramatic collapse death.

signal died(zombie: WtoZombie, was_headshot: bool, scrap_reward: int)
signal attacked(zombie: WtoZombie, damage: float, hit_pos: Vector2)
signal spit_fired(origin: Vector2, target_pos: Vector2, damage: float)
signal exploded(pos: Vector2, radius: float, damage: float, source: WtoZombie)

const SPRITE_PATTERN := "res://assets/wto/zombie_%s.png"
const ANIM_PATTERN := "res://assets/wto/anim/%s_%d.png"

## Calibrated Full-HD 1920x1080 diorama heights, hit radii, and speeds.
const HEIGHTS := {
	"walker": 134.0,
	"runner": 126.0,
	"brute": 172.0,
	"spitter": 134.0,
	"bloater": 156.0,
	"boss": 265.0,
}
const HIT_RADII := {
	"walker": 34.0,
	"runner": 30.0,
	"brute": 48.0,
	"spitter": 34.0,
	"bloater": 46.0,
	"boss": 78.0,
}
const BASE_SPEEDS := {
	"walker": 76.0,
	"runner": 146.0,
	"brute": 56.0,
	"spitter": 82.0,
	"bloater": 62.0,
	"boss": 46.0,
}
## Multi-frame cycle definitions per archetype:
## walk_seq: frame indices played while moving; atk_windup / atk_strike: attack frames.
const ANIM_DEFS := {
	"walker": {"count": 4, "walk_seq": [0, 1, 2, 1], "fps": 5.5, "windup": 0, "strike": 3},
	"runner": {"count": 4, "walk_seq": [0, 1, 2, 1], "fps": 10.5, "windup": 1, "strike": 3},
	"brute": {"count": 4, "walk_seq": [0, 1], "fps": 4.2, "windup": 2, "strike": 3},
	"spitter": {"count": 2, "walk_seq": [0], "fps": 4.0, "windup": 0, "strike": 1},
	"bloater": {"count": 2, "walk_seq": [0, 1], "fps": 3.8, "windup": 0, "strike": 1},
	"boss": {"count": 4, "walk_seq": [0, 1], "fps": 3.4, "windup": 2, "strike": 3},
}
const DEATH_DURATION := 0.48

var zombie_type: String = "walker"
var stats: Dictionary = {}
var hp: float = 70.0
var max_hp: float = 70.0
var is_alive: bool = true
var stun_timer: float = 0.0
var is_boss: bool = false
var lane_t: float = 0.5
var target_t: float = 0.5
var sprite_height: float = 134.0
var hit_radius: float = 34.0

var _sprite: Sprite2D = null
var _frames: Array[Texture2D] = []
var _cur_frame_idx: int = -1
var _base_scale: Vector2 = Vector2.ONE
var _speed: float = 76.0
var _attack_damage: float = 12.0
var _attack_interval: float = 1.1
var _attack_cd: float = 0.0
var _ranged: bool = false
var _ranged_stop_dist: float = 310.0
var _walk_phase: float = 0.0
var _anim_clock: float = 0.0
var _sway_phase: float = 0.0
var _sway_speed: float = 1.6
var _sway_amp: float = 14.0
var _flash: float = 0.0
var _shock_flash: float = 0.0
var _lunge: float = 0.0
var _attack_anim_t: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _death_timer: float = -1.0
var _moving: bool = true
var _time: float = 0.0


func setup(p_type: String, p_lane_t: float, p_target_t: float, hp_scale: float = 1.0) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sprite = null
	_frames.clear()
	_cur_frame_idx = -1

	zombie_type = p_type if GameData.ZOMBIES.has(p_type) else "walker"
	stats = GameData.ZOMBIES[zombie_type]
	is_boss = (zombie_type == "boss")
	lane_t = clampf(p_lane_t, 0.04, 0.96)
	target_t = clampf(p_target_t, 0.06, 0.94)

	max_hp = maxf(1.0, float(stats.get("max_hp", 70.0)) * maxf(0.1, hp_scale))
	hp = max_hp
	is_alive = true
	stun_timer = 0.0
	sprite_height = float(HEIGHTS.get(zombie_type, 134.0))
	hit_radius = float(HIT_RADII.get(zombie_type, 34.0))
	_speed = float(BASE_SPEEDS.get(zombie_type, 76.0)) * randf_range(0.92, 1.08)
	_attack_damage = float(stats.get("attack_damage", 12.0))
	_attack_interval = maxf(0.25, float(stats.get("attack_interval", 1.1)))
	_attack_cd = randf_range(0.05, 0.35)
	_ranged = bool(stats.get("ranged", false))
	_ranged_stop_dist = 310.0 if _ranged else 0.0
	_walk_phase = randf_range(0.0, TAU)
	_anim_clock = randf_range(0.0, 4.0)
	_sway_phase = randf_range(0.0, TAU)
	_sway_speed = randf_range(1.2, 2.1)
	_sway_amp = 6.0 if is_boss else randf_range(9.0, 20.0)
	_flash = 0.0
	_shock_flash = 0.0
	_lunge = 0.0
	_attack_anim_t = 0.0
	_knockback_vel = Vector2.ZERO
	_death_timer = -1.0
	_moving = true
	_time = 0.0

	position = IsoMath.spawn_point(lane_t)
	_build_sprite()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_alive and _death_timer >= 0.0:
		_death_timer -= delta
		var t: float = clampf(1.0 - (_death_timer / DEATH_DURATION), 0.0, 1.0)
		if _sprite != null and is_instance_valid(_sprite):
			_sprite.rotation = lerpf(0.0, 1.38, t)
			_sprite.position = Vector2(26.0 * t, 20.0 * t)
			_sprite.modulate = Color(0.75, 0.32, 0.32, 1.0 - t)
		queue_redraw()
		if _death_timer <= 0.0:
			queue_free()


func _build_sprite() -> void:
	var def: Dictionary = ANIM_DEFS.get(zombie_type, {"count": 1, "walk_seq": [0], "fps": 5.0, "windup": 0, "strike": 0})
	var count: int = int(def.get("count", 1))
	for i in count:
		var anim_path: String = ANIM_PATTERN % [zombie_type, i]
		var t: Texture2D = _load_tex(anim_path)
		if t != null:
			_frames.append(t)
	if _frames.is_empty():
		var fallback: Texture2D = _load_tex(SPRITE_PATTERN % zombie_type)
		if fallback == null:
			fallback = _load_tex(SPRITE_PATTERN % "walker")
		if fallback != null:
			_frames.append(fallback)

	var sp := Sprite2D.new()
	sp.name = "Body"
	sp.centered = true
	add_child(sp)
	_sprite = sp
	_set_frame(0)


func _set_frame(frame_idx: int) -> void:
	if _sprite == null or _frames.is_empty():
		return
	var clamped: int = clampi(frame_idx, 0, _frames.size() - 1)
	if clamped == _cur_frame_idx and _sprite.texture != null:
		return
	_cur_frame_idx = clamped
	var tex: Texture2D = _frames[clamped]
	_sprite.texture = tex
	var th: float = maxf(1.0, float(tex.get_height()))
	var s: float = sprite_height / th
	_base_scale = Vector2(s, s)
	_sprite.scale = _base_scale
	_sprite.offset = Vector2(0.0, -th * 0.48)


func tick_zombie(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 5.2)
	_shock_flash = maxf(0.0, _shock_flash - delta * 3.0)
	_lunge = maxf(0.0, _lunge - delta * 3.2)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)

	if not is_alive:
		return

	if _knockback_vel.length_squared() > 1.0:
		position += _knockback_vel * delta
		_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
		position = IsoMath.clamp_to_slab(position)

	_attack_cd = maxf(0.0, _attack_cd - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		_moving = false
		_animate_sprite(delta)
		queue_redraw()
		return

	var target_pos: Vector2 = IsoMath.barricade_point(target_t)
	var dist_barricade: float = IsoMath.dist_to_barricade(position)
	var stop_dist: float = _ranged_stop_dist if _ranged else (30.0 if is_boss else 14.0)

	if dist_barricade > stop_dist:
		_moving = true
		var to_target: Vector2 = target_pos - position
		var dist: float = to_target.length()
		var dir: Vector2 = to_target / maxf(0.001, dist)
		var lateral: Vector2 = Vector2(-dir.y, dir.x)
		var sway_fade: float = clampf((dist_barricade - stop_dist) / 210.0, 0.0, 1.0)
		var sway_v: float = cos(_time * _sway_speed + _sway_phase) * _sway_amp * sway_fade
		position += (dir * _speed + lateral * sway_v) * delta
		_walk_phase += delta * (4.4 + _speed * 0.055)
		_anim_clock += delta
	else:
		_moving = false
		_anim_clock += delta * 0.55
		if _attack_cd <= 0.0:
			_attack_cd = _attack_interval
			_lunge = 1.0
			_attack_anim_t = 0.42
			if _ranged:
				spit_fired.emit(get_head_pos(), target_pos + Vector2(0.0, -24.0), _attack_damage)
			else:
				attacked.emit(self, _attack_damage, target_pos)

	_animate_sprite(delta)
	queue_redraw()


func _animate_sprite(_delta: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var def: Dictionary = ANIM_DEFS.get(zombie_type, {"walk_seq": [0], "fps": 5.0, "windup": 0, "strike": 0})
	if _attack_anim_t > 0.0:
		var windup_idx: int = int(def.get("windup", 0))
		var strike_idx: int = int(def.get("strike", 0))
		_set_frame(windup_idx if _attack_anim_t > 0.28 else strike_idx)
	else:
		var seq: Array = def.get("walk_seq", [0]) as Array
		var fps: float = float(def.get("fps", 5.0))
		if not seq.is_empty():
			var idx: int = int(floor(_anim_clock * fps)) % seq.size()
			_set_frame(int(seq[idx]))

	var stride: float = sin(_walk_phase)
	var hop: float = absf(stride)
	var stretch_x: float = 1.0 + stride * 0.025
	var stretch_y: float = 1.0 - hop * 0.032
	if not _moving:
		stretch_x = 1.0 + sin(_time * 3.8) * 0.018
		stretch_y = 1.0 - sin(_time * 3.8) * 0.018
	_sprite.scale = Vector2(_base_scale.x * stretch_x, _base_scale.y * stretch_y)

	var tilt: float = stride * (0.045 if zombie_type == "runner" else 0.028) if _moving else 0.0
	var lunge_dir: Vector2 = IsoMath.approach_dir()
	var lunge_px: float = 26.0 if is_boss else 16.0
	_sprite.rotation = tilt - _lunge * 0.12
	_sprite.position = Vector2(0.0, -hop * (8.5 if zombie_type == "runner" else 4.5)) + lunge_dir * (_lunge * lunge_px)

	var tint: Color = Color.WHITE
	if _flash > 0.01:
		tint = tint.lerp(Color(1.48, 0.42, 0.36, 1.0), clampf(_flash, 0.0, 1.0))
	if stun_timer > 0.0 or _shock_flash > 0.01:
		var elec: float = maxf(0.55 if stun_timer > 0.0 else 0.0, _shock_flash)
		tint = tint.lerp(Color(0.52, 1.28, 1.60, 1.0), clampf(elec, 0.0, 1.0))
	_sprite.modulate = tint


func _draw() -> void:
	var rx: float = hit_radius * 1.18
	var ry: float = hit_radius * 0.46
	var shadow_alpha: float = 0.44 if is_alive else maxf(0.0, 0.44 * (_death_timer / DEATH_DURATION))
	var pts := PackedVector2Array()
	for i in 16:
		var a: float = float(i) * TAU / 16.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.04, 0.04, 0.05, shadow_alpha))

	if not is_alive:
		return

	if hp < max_hp - 0.01:
		var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var arc_r: float = hit_radius * 1.24
		var start_a: float = 0.25
		var end_a: float = PI - 0.25
		draw_arc(Vector2(0.0, 5.0), arc_r, start_a, end_a, 18, Color(0.08, 0.04, 0.04, 0.80), 5.5, true)
		var fill_end: float = lerpf(start_a, end_a, ratio)
		var col: Color = Color(0.94, 0.16, 0.14, 0.96) if not is_boss else Color(1.0, 0.30, 0.12, 1.0)
		draw_arc(Vector2(0.0, 5.0), arc_r, start_a, fill_end, 18, col, 3.6, true)

	if is_boss:
		var bw: float = 152.0
		var bh: float = 12.0
		var top_y: float = -sprite_height - 22.0
		var ratio_b: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 2.0, top_y - 2.0, bw + 4.0, bh + 4.0), Color(0.05, 0.04, 0.04, 0.90))
		draw_rect(Rect2(-bw * 0.5, top_y, bw * ratio_b, bh), Color(0.94, 0.18, 0.14, 1.0))


func take_damage(amount: float, is_headshot: bool = false, knockback: float = 0.0, shock: bool = false) -> void:
	if not is_alive or amount <= 0.0:
		return
	var applied: float = amount
	if not is_headshot:
		applied *= 1.0 - clampf(float(stats.get("armor", 0.0)), 0.0, 0.80)
	hp = maxf(0.0, hp - applied)
	_flash = 1.0
	if shock:
		_shock_flash = 0.9
	if knockback > 0.0:
		var kb_scale: float = 0.18 if is_boss else (0.45 if zombie_type == "brute" else 1.0)
		_knockback_vel += IsoMath.fire_dir() * (knockback * 2.8 * kb_scale)
	if hp <= 0.0:
		_die(is_headshot)
	queue_redraw()


func apply_stun(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	var mult: float = 0.35 if is_boss else 1.0
	stun_timer = maxf(stun_timer, duration * mult)
	_shock_flash = 1.0
	queue_redraw()


func _die(was_headshot: bool) -> void:
	if not is_alive:
		return
	is_alive = false
	hp = 0.0
	_death_timer = DEATH_DURATION
	set_process(true)
	var reward: int = int(stats.get("scrap_reward", 10))
	died.emit(self, was_headshot, reward)
	if bool(stats.get("explodes", false)):
		var rad: float = float(stats.get("explode_radius", 160.0))
		var dmg: float = float(stats.get("explode_damage", 45.0))
		exploded.emit(get_body_pos(), rad, dmg, self)


func get_head_pos() -> Vector2:
	return global_position + Vector2(-5.0, -sprite_height * 0.82)


func get_body_pos() -> Vector2:
	return global_position + Vector2(0.0, -sprite_height * 0.48)


func check_ray_hit(origin: Vector2, dir: Vector2, max_dist: float, extra_radius: float = 0.0) -> Dictionary:
	if not is_alive:
		return {"hit": false, "part": "", "dist": max_dist, "pos": origin}
	var unit_dir: Vector2 = dir.normalized()
	if unit_dir.length_squared() < 0.0001:
		return {"hit": false, "part": "", "dist": max_dist, "pos": origin}

	var head_r: float = hit_radius * 0.56 + extra_radius
	var head_hit: float = _ray_circle_dist(origin, unit_dir, get_head_pos(), head_r, max_dist)
	if head_hit >= 0.0:
		return {"hit": true, "part": "head", "dist": head_hit, "pos": origin + unit_dir * head_hit}

	var body_r: float = hit_radius * 1.05 + extra_radius
	var body_hit: float = _ray_circle_dist(origin, unit_dir, get_body_pos(), body_r, max_dist)
	if body_hit >= 0.0:
		return {"hit": true, "part": "body", "dist": body_hit, "pos": origin + unit_dir * body_hit}

	return {"hit": false, "part": "", "dist": max_dist, "pos": origin}


func check_point_hit(point: Vector2, extra_radius: float = 0.0) -> String:
	if not is_alive:
		return ""
	var head_r: float = hit_radius * 0.65 + extra_radius
	if point.distance_squared_to(get_head_pos()) <= head_r * head_r:
		return "head"
	var body_r: float = hit_radius * 1.2 + extra_radius
	if point.distance_squared_to(get_body_pos()) <= body_r * body_r:
		return "body"
	return ""


func _ray_circle_dist(origin: Vector2, unit_dir: Vector2, center: Vector2, radius: float, max_dist: float) -> float:
	var to_c: Vector2 = center - origin
	var proj: float = to_c.dot(unit_dir)
	if proj < -radius or proj > max_dist + radius:
		return -1.0
	var closest: Vector2 = origin + unit_dir * clampf(proj, 0.0, max_dist)
	if closest.distance_squared_to(center) <= radius * radius:
		return maxf(0.0, proj)
	return -1.0


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
