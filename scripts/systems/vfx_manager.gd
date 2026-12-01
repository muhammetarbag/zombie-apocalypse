class_name VfxManager
extends Node2D

## Procedural battlefield VFX hub: muzzle flashes, blood bursts, explosions,
## floating combat text, barricade sparks, screen shake and the ambient
## rain / fog layer that gives the night street its atmosphere.
##
## Every effect is drawn with CanvasItem primitives, so the scene stays free of
## imported particle textures and runs identically in headless builds.

const MAX_PARTICLES := 520
const RAIN_DROPS := 260
const FOG_BANDS := 9
const SHAKE_LIMIT := 30.0
const SHAKE_DECAY := 42.0
const MUZZLE_FLASH_LIFE := 0.08

var _particles: Array[Dictionary] = []
var _rain: Array[Dictionary] = []
var _fog: Array[Dictionary] = []
var _shake: float = 0.0
var _shake_phase: float = 0.0
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 1500
	_rng.seed = 7717
	_build_rain()
	_build_fog()
	queue_redraw()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_time += delta
	_shake_phase += delta * 46.0
	_shake = maxf(0.0, _shake - delta * (SHAKE_DECAY + _shake * 5.0))
	_tick_particles(delta)
	_tick_rain(delta)
	_tick_fog(delta)
	queue_redraw()


func spawn_muzzle_flash(pos: Vector2, angle: float, reduced: bool = false) -> void:
	var power := 0.5 if reduced else 1.0
	var count := 3 if reduced else 8
	var direction := Vector2.RIGHT.rotated(angle)
	var flash := _add_particle("flash", pos, Vector2.ZERO, MUZZLE_FLASH_LIFE * power + 0.035,
		Color(1.0, 0.88, 0.56, 0.95), 9.0 * power + 3.0)
	flash["grow"] = 26.0 * power
	for index in count:
		var spread := _rng.randf_range(-0.32, 0.32)
		var speed := _rng.randf_range(200.0, 520.0) * power
		_add_particle("spark", pos, direction.rotated(spread) * speed,
			_rng.randf_range(0.08, 0.19), Color(1.0, 0.78, 0.36, 0.9),
			1.6 * power + 0.8, 240.0, 3.2)
	if reduced:
		return
	for index in 3:
		_add_particle("smoke", pos + direction * _rng.randf_range(6.0, 22.0),
			direction * _rng.randf_range(20.0, 70.0) + Vector2(0.0, -14.0),
			_rng.randf_range(0.35, 0.7), Color(0.55, 0.56, 0.6, 0.4),
			_rng.randf_range(3.0, 5.5), -22.0, 1.2)
	if _rng.randf() < 0.75:
		var eject := Vector2(-direction.y, direction.x) * _rng.randf_range(90.0, 170.0)
		_add_particle("casing", pos, eject + Vector2(0.0, -110.0), _rng.randf_range(0.5, 0.9),
			Color(0.82, 0.66, 0.3, 0.9), 1.8, 780.0, 0.4)


func spawn_blood(pos: Vector2, dir: Vector2, is_headshot: bool = false) -> void:
	var base := dir.normalized()
	if base.length_squared() < 0.001:
		base = Vector2.RIGHT
	var count := 22 if is_headshot else 12
	var power := 1.35 if is_headshot else 1.0
	for index in count:
		var spread := _rng.randf_range(-1.25, 1.25) if is_headshot else _rng.randf_range(-0.8, 0.8)
		var speed := _rng.randf_range(80.0, 320.0) * power
		var droplet := _add_particle("blood",
			pos + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-3.0, 3.0)),
			base.rotated(spread) * speed,
			_rng.randf_range(0.24, 0.62),
			Color(0.62, 0.06, 0.08, 0.92),
			_rng.randf_range(1.6, 4.4), 640.0, 1.3)
		droplet["grow"] = -2.4
	if is_headshot:
		var ring := _add_particle("ring", pos, Vector2.ZERO, 0.3,
			Color(1.0, 0.82, 0.36, 0.75), 5.0)
		ring["grow"] = 150.0
		_add_particle("flash", pos, Vector2.ZERO, 0.1, Color(1.0, 0.94, 0.72, 0.9), 10.0)


func spawn_explosion(pos: Vector2, radius: float) -> void:
	var safe_radius := maxf(radius, 16.0)
	var ring := _add_particle("ring", pos, Vector2.ZERO, 0.5,
		Color(1.0, 0.72, 0.34, 0.85), 12.0)
	ring["grow"] = safe_radius * 2.1
	var inner := _add_particle("ring", pos, Vector2.ZERO, 0.3,
		Color(1.0, 0.94, 0.78, 0.7), 4.0)
	inner["grow"] = safe_radius * 1.1
	var core := _add_particle("flash", pos, Vector2.ZERO, 0.17,
		Color(1.0, 0.9, 0.66, 0.95), safe_radius * 0.36)
	core["grow"] = safe_radius * 0.5
	for index in int(clampf(safe_radius * 0.22, 14.0, 34.0)):
		var angle := _rng.randf_range(0.0, TAU)
		var speed := _rng.randf_range(0.35, 1.25) * safe_radius * 4.2
		_add_particle("spark", pos, Vector2.RIGHT.rotated(angle) * speed,
			_rng.randf_range(0.18, 0.52), Color(1.0, 0.68, 0.28, 0.95),
			_rng.randf_range(1.4, 3.4), 540.0, 1.1)
	for index in int(clampf(safe_radius * 0.11, 6.0, 14.0)):
		var drift := Vector2(_rng.randf_range(-0.5, 0.5), -1.0).normalized() * _rng.randf_range(30.0, 150.0)
		_add_particle("smoke", pos + Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-14.0, 14.0)),
			drift, _rng.randf_range(0.7, 1.5), Color(0.32, 0.3, 0.28, 0.55),
			_rng.randf_range(6.0, 15.0), -26.0, 0.9)
	for index in 7:
		var shard_dir := Vector2.RIGHT.rotated(_rng.randf_range(-PI, PI))
		_add_particle("shard", pos, shard_dir * _rng.randf_range(120.0, 420.0),
			_rng.randf_range(0.4, 0.9), Color(0.22, 0.2, 0.18, 0.9),
			_rng.randf_range(1.4, 3.2), 760.0, 0.5)


func spawn_floating_text(pos: Vector2, text: String, color: Color) -> void:
	if text.is_empty():
		return
	var particle := _add_particle("text", pos, Vector2(0.0, -42.0), 0.95, color, 15.0, -12.0, 2.1)
	particle["text"] = text


func spawn_barricade_sparks(pos: Vector2, is_shock: bool = false) -> void:
	var color := Color(0.5, 0.92, 1.0, 0.95) if is_shock else Color(1.0, 0.72, 0.34, 0.95)
	var count := 15 if is_shock else 9
	for index in count:
		var velocity := Vector2(_rng.randf_range(-250.0, 80.0), _rng.randf_range(-240.0, 110.0))
		_add_particle("spark", pos, velocity, _rng.randf_range(0.16, 0.42),
			color, _rng.randf_range(1.0, 2.4), 720.0, 0.7)
	var flash := _add_particle("flash", pos, Vector2.ZERO, 0.12, color, 8.0 if is_shock else 6.0)
	flash["grow"] = 22.0
	if is_shock:
		for index in 3:
			var arc := _add_particle("tracer", pos, Vector2(_rng.randf_range(-260.0, 60.0), _rng.randf_range(-160.0, 160.0)),
				0.16, Color(0.66, 0.96, 1.0, 0.9), 1.4)
			arc["length"] = _rng.randf_range(14.0, 34.0)


func spawn_tracer(from: Vector2, to: Vector2, color: Color = Color(1.0, 0.86, 0.5, 0.85)) -> void:
	var delta := to - from
	var distance := delta.length()
	if distance < 2.0:
		return
	var direction := delta / distance
	var tracer := _add_particle("tracer", from, direction * 1500.0, 0.1, color, 1.5, 0.0, 0.0)
	tracer["length"] = minf(distance, 260.0)


func add_screen_shake(strength: float) -> void:
	if strength <= 0.0:
		return
	_shake = clampf(_shake + strength, 0.0, SHAKE_LIMIT)


func get_shake_offset() -> Vector2:
	if _shake <= 0.05:
		return Vector2.ZERO
	var amount := clampf(_shake, 0.0, SHAKE_LIMIT)
	var offset := Vector2(
		sin(_shake_phase * 1.7) + sin(_shake_phase * 3.1) * 0.45,
		cos(_shake_phase * 2.3) + cos(_shake_phase * 4.4) * 0.4
	)
	return offset * amount * 0.42


func clear_effects() -> void:
	_particles.clear()
	_shake = 0.0
	queue_redraw()


func _add_particle(kind: String, pos: Vector2, velocity: Vector2, life: float, color: Color,
		size: float, gravity: float = 0.0, drag: float = 0.0) -> Dictionary:
	var particle := {
		"kind": kind,
		"pos": pos,
		"vel": velocity,
		"life": maxf(life, 0.01),
		"max_life": maxf(life, 0.01),
		"color": color,
		"size": size,
		"gravity": gravity,
		"drag": drag,
		"text": "",
		"length": 0.0,
		"grow": 0.0,
	}
	_particles.append(particle)
	while _particles.size() > MAX_PARTICLES:
		_particles.remove_at(0)
	return particle


func _tick_particles(delta: float) -> void:
	for index in range(_particles.size() - 1, -1, -1):
		var particle: Dictionary = _particles[index]
		var life := float(particle["life"]) - delta
		if life <= 0.0:
			_particles.remove_at(index)
			continue
		particle["life"] = life
		var velocity: Vector2 = particle["vel"]
		var drag := float(particle["drag"])
		if drag > 0.0:
			velocity *= maxf(0.0, 1.0 - drag * delta)
		velocity.y += float(particle["gravity"]) * delta
		particle["vel"] = velocity
		var pos: Vector2 = particle["pos"]
		particle["pos"] = pos + velocity * delta
		var grow := float(particle["grow"])
		if not is_zero_approx(grow):
			particle["size"] = float(particle["size"]) + grow * delta


func _build_rain() -> void:
	_rain.clear()
	for index in RAIN_DROPS:
		_rain.append({
			"x": _rng.randf_range(-160.0, GameData.ARENA_W + 160.0),
			"y": _rng.randf_range(-60.0, GameData.ARENA_H),
			"speed": _rng.randf_range(660.0, 1240.0),
			"length": _rng.randf_range(9.0, 26.0),
			"alpha": _rng.randf_range(0.05, 0.19),
		})


func _tick_rain(delta: float) -> void:
	for drop in _rain:
		drop["y"] = float(drop["y"]) + float(drop["speed"]) * delta
		drop["x"] = float(drop["x"]) - 190.0 * delta
		if float(drop["y"]) > GameData.ARENA_H + 40.0:
			drop["y"] = -32.0
			drop["x"] = _rng.randf_range(-160.0, GameData.ARENA_W + 200.0)
		elif float(drop["x"]) < -200.0:
			drop["x"] = GameData.ARENA_W + 120.0


func _build_fog() -> void:
	_fog.clear()
	for index in FOG_BANDS:
		var band_y := _rng.randf_range(300.0, 700.0)
		_fog.append({
			"y": band_y,
			"h": _rng.randf_range(26.0, 68.0),
			"alpha": _rng.randf_range(0.03, 0.085),
			"drift": _rng.randf_range(-220.0, 220.0),
			"speed": _rng.randf_range(6.0, 22.0) * (1.0 if index % 2 == 0 else -1.0),
			"phase": _rng.randf_range(0.0, TAU),
		})


func _tick_fog(delta: float) -> void:
	for band in _fog:
		band["drift"] = float(band["drift"]) + float(band["speed"]) * delta
		if float(band["drift"]) > 300.0:
			band["drift"] = -300.0
		elif float(band["drift"]) < -300.0:
			band["drift"] = 300.0


func _draw() -> void:
	_draw_fog()
	_draw_rain()
	for particle in _particles:
		_draw_particle(particle)


func _draw_fog() -> void:
	var width := GameData.ARENA_W + 440.0
	for band in _fog:
		var base_y := float(band["y"])
		var height := float(band["h"])
		var alpha := float(band["alpha"])
		var x := -220.0 + float(band["drift"])
		for step in 3:
			var inset := float(step) * 30.0
			var layer_y := base_y + float(step) * 5.0
			var layer_h := maxf(height - float(step) * 10.0, 6.0)
			draw_rect(Rect2(x + inset, layer_y, width - inset * 2.0, layer_h),
				Color(0.56, 0.65, 0.78, alpha * (0.55 + 0.22 * float(step))), true)


func _draw_rain() -> void:
	for drop in _rain:
		var start := Vector2(float(drop["x"]), float(drop["y"]))
		var speed := float(drop["speed"])
		var direction := Vector2(-190.0, speed).normalized()
		draw_line(start, start + direction * float(drop["length"]),
			Color(0.68, 0.79, 0.94, float(drop["alpha"])), 1.0, true)


func _draw_particle(particle: Dictionary) -> void:
	var ratio := clampf(float(particle["life"]) / float(particle["max_life"]), 0.0, 1.0)
	var pos: Vector2 = particle["pos"]
	var color: Color = particle["color"]
	var size := float(particle["size"])
	var tint := Color(color.r, color.g, color.b, color.a * ratio)
	match String(particle["kind"]):
		"spark":
			var velocity: Vector2 = particle["vel"]
			var heading := velocity.normalized() if velocity.length_squared() > 0.01 else Vector2.RIGHT
			draw_line(pos, pos - heading * (size * 3.2 + 2.0), tint, maxf(1.0, size * 0.55), true)
		"blood":
			draw_circle(pos, maxf(size * (0.35 + 0.65 * ratio), 0.4), tint)
		"smoke":
			draw_circle(pos, maxf(size * (1.9 - ratio * 0.8), 0.6),
				Color(color.r, color.g, color.b, color.a * ratio * 0.5))
		"shard":
			draw_rect(Rect2(pos - Vector2(size, size * 0.4), Vector2(size * 2.0, size * 0.9)), tint, true)
		"casing":
			draw_rect(Rect2(pos - Vector2(2.0, 1.0), Vector2(4.0, 2.0)),
				Color(color.r, color.g, color.b, color.a * ratio), true)
		"tracer":
			var flight: Vector2 = particle["vel"]
			var travel := flight.normalized() if flight.length_squared() > 0.01 else Vector2.RIGHT
			draw_line(pos, pos - travel * float(particle["length"]), tint, 1.7, true)
			draw_line(pos, pos - travel * float(particle["length"]) * 0.4,
				Color(1.0, 1.0, 0.92, tint.a * 0.7), 1.0, true)
		"ring":
			draw_arc(pos, maxf(size, 1.0), 0.0, TAU, 40,
				Color(color.r, color.g, color.b, color.a * ratio), 3.0, true)
			draw_arc(pos, maxf(size, 1.0) * 0.82, 0.0, TAU, 32,
				Color(1.0, 0.94, 0.8, color.a * ratio * 0.45), 1.2, true)
		"text":
			var font := ThemeDB.fallback_font
			if font != null:
				draw_string(font, pos + Vector2(-48.0, 0.0), String(particle["text"]),
					HORIZONTAL_ALIGNMENT_CENTER, 96.0, int(size),
					Color(0.02, 0.02, 0.03, tint.a * 0.65))
				draw_string(font, pos + Vector2(-48.0, -1.5), String(particle["text"]),
					HORIZONTAL_ALIGNMENT_CENTER, 96.0, int(size), tint)
		_:
			draw_circle(pos, maxf(size * (0.5 + 0.5 * ratio), 0.6), tint)
			draw_circle(pos, maxf(size * ratio * 0.45, 0.4), Color(1.0, 1.0, 0.94, tint.a * 0.8))
