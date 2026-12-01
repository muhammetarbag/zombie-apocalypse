class_name Barricade
extends Node2D

## The shelter barricade. Four upgrade tiers, each drawn procedurally so the
## game never depends on imported art. Tier 2 (barbed wire) and tier 3
## (shock bunker) retaliate against melee attackers through thorns + stun.

signal damaged(current_hp: float, max_hp: float, hit_pos: Vector2)
signal destroyed()
signal thorns_triggered(attacker: Node, damage: float, stun_duration: float)

const HALF_W := 24.0
const HALF_H := 138.0
const MAX_TIER_FALLBACK := 0

var tier: int = 0
var hp: float = 300.0
var max_hp: float = 300.0

var _hit_flash: float = 0.0
var _shake: float = 0.0
var _pulse: float = 0.0
var _destroyed_emitted: bool = false


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw: bool = false
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 3.6)
		needs_redraw = true
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		needs_redraw = true
	if tier >= 3 and hp > 0.0:
		_pulse += delta
		needs_redraw = true
	if needs_redraw:
		queue_redraw()


func setup(p_tier: int, p_hp: float) -> void:
	tier = clampi(p_tier, 0, _max_tier())
	var cfg: Dictionary = _get_tier_config()
	max_hp = float(cfg.get("max_hp", 300.0))
	if p_hp <= 0.0:
		hp = max_hp
	else:
		hp = clampf(p_hp, 0.0, max_hp)
	_hit_flash = 0.0
	_shake = 0.0
	_destroyed_emitted = false
	queue_redraw()


func apply_damage(amount: float, attacker: Node = null, hit_y: float = 520.0) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash = 1.0
	_shake = 5.5
	damaged.emit(hp, max_hp, Vector2(global_position.x, hit_y))
	queue_redraw()

	var cfg: Dictionary = _get_tier_config()
	var thorns: float = float(cfg.get("thorns_damage", 0.0))
	var stun: float = float(cfg.get("stun_duration", 0.0))
	if attacker != null and is_instance_valid(attacker) and (thorns > 0.0 or stun > 0.0):
		if thorns > 0.0 and attacker.has_method("take_damage"):
			attacker.take_damage(thorns, false, 0.0)
		if stun > 0.0 and attacker.has_method("apply_stun"):
			attacker.apply_stun(stun)
		thorns_triggered.emit(attacker, thorns, stun)

	if hp <= 0.0 and not _destroyed_emitted:
		_destroyed_emitted = true
		destroyed.emit()


func get_hp_ratio() -> float:
	if max_hp <= 0.0:
		return 0.0
	return clampf(hp / max_hp, 0.0, 1.0)


func is_destroyed() -> bool:
	return hp <= 0.0


func _draw() -> void:
	if hp <= 0.0:
		_draw_rubble()
		return
	var cfg: Dictionary = _get_tier_config()
	var base: Color = cfg.get("color", Color(0.42, 0.3, 0.18))
	var accent: Color = cfg.get("accent_color", Color(0.78, 0.79, 0.84))
	var offset := Vector2.ZERO
	if _shake > 0.0:
		offset.x = sin(_shake * 2.4) * _shake * 0.22
	draw_set_transform(offset, 0.0, Vector2.ONE)

	draw_rect(Rect2(-HALF_W - 11.0, HALF_H - 5.0, HALF_W * 2.0 + 22.0, 14.0), Color(0.0, 0.0, 0.0, 0.4))
	draw_rect(Rect2(-HALF_W - 3.0, HALF_H - 12.0, HALF_W * 2.0 + 6.0, 12.0), base.darkened(0.45))

	match tier:
		1:
			_draw_steel(base, accent)
		2:
			_draw_barbed(base, accent)
		3:
			_draw_shock(base, accent)
		_:
			_draw_wood(base, accent)

	_draw_cracks(1.0 - get_hp_ratio())
	_draw_hit_flash()
	_draw_hp_bar()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_wood(base: Color, accent: Color) -> void:
	var plank_h: float = (HALF_H * 2.0) / 6.0
	for index in 6:
		var plank_y: float = -HALF_H + plank_h * float(index)
		var shade: Color = base.lightened(0.05 * float(index % 3)) if index % 2 == 0 else base.darkened(0.1)
		draw_rect(Rect2(-HALF_W, plank_y + 1.0, HALF_W * 2.0, plank_h - 2.0), shade)
		draw_line(Vector2(-HALF_W, plank_y + plank_h - 0.5), Vector2(HALF_W, plank_y + plank_h - 0.5), base.darkened(0.5), 1.5)
		draw_line(Vector2(-HALF_W + 4.0, plank_y + plank_h * 0.42), Vector2(HALF_W - 7.0, plank_y + plank_h * 0.36), base.darkened(0.32), 1.0)
		draw_circle(Vector2(-HALF_W + 6.0, plank_y + plank_h * 0.5), 1.4, accent.darkened(0.15))
		draw_circle(Vector2(HALF_W - 6.0, plank_y + plank_h * 0.5), 1.4, accent.darkened(0.15))
	draw_rect(Rect2(-HALF_W - 3.0, -HALF_H, 6.0, HALF_H * 2.0), base.darkened(0.38))
	draw_rect(Rect2(HALF_W - 3.0, -HALF_H, 6.0, HALF_H * 2.0), base.darkened(0.38))
	draw_line(Vector2(-HALF_W + 3.0, HALF_H - 16.0), Vector2(HALF_W - 3.0, -HALF_H + 34.0), base.lightened(0.14), 4.0)
	draw_rect(Rect2(-HALF_W - 4.0, -HALF_H - 5.0, HALF_W * 2.0 + 8.0, 6.0), base.darkened(0.3))


func _draw_steel(base: Color, accent: Color) -> void:
	draw_rect(Rect2(-HALF_W, -HALF_H, HALF_W * 2.0, HALF_H * 2.0), base.darkened(0.28))
	var plate_h: float = (HALF_H * 2.0) / 3.0
	for index in 3:
		var plate_y: float = -HALF_H + plate_h * float(index) + 2.0
		var plate := Rect2(-HALF_W + 1.0, plate_y, HALF_W * 2.0 - 2.0, plate_h - 4.0)
		draw_rect(plate, base.lightened(0.05 * float(index)))
		draw_rect(plate, base.darkened(0.55), false, 1.5)
		draw_rect(Rect2(plate.position.x + 2.0, plate.position.y + 2.0, plate.size.x - 4.0, 2.0), base.lightened(0.22))
		draw_circle(Vector2(plate.position.x + 5.5, plate.position.y + 6.0), 2.2, accent)
		draw_circle(Vector2(plate.position.x + plate.size.x - 5.5, plate.position.y + 6.0), 2.2, accent)
		draw_circle(Vector2(plate.position.x + 5.5, plate.position.y + plate.size.y - 6.0), 2.2, accent)
		draw_circle(Vector2(plate.position.x + plate.size.x - 5.5, plate.position.y + plate.size.y - 6.0), 2.2, accent)
	draw_line(Vector2(-HALF_W, -HALF_H * 0.12), Vector2(HALF_W, HALF_H * 0.12), base.darkened(0.38), 3.0)
	draw_rect(Rect2(-HALF_W - 4.0, -HALF_H - 7.0, HALF_W * 2.0 + 8.0, 7.0), base.darkened(0.2))
	draw_rect(Rect2(-HALF_W - 4.0, -HALF_H - 7.0, HALF_W * 2.0 + 8.0, 2.0), accent.darkened(0.25))


func _draw_barbed(base: Color, accent: Color) -> void:
	_draw_steel(base.darkened(0.18), accent)
	var wire: Color = accent.lightened(0.08)
	for row in 3:
		var coil_y: float = -HALF_H + 20.0 + float(row) * 46.0
		var points := PackedVector2Array()
		for step in 15:
			var t: float = float(step) / 14.0
			var pos_x: float = -HALF_W - 8.0 + t * (HALF_W * 2.0 + 16.0)
			points.append(Vector2(pos_x, coil_y + sin(t * TAU * 2.2) * 7.5))
		draw_polyline(points, wire, 1.7)
		for step in 8:
			var t: float = float(step) / 7.0
			var pos_x: float = -HALF_W - 5.0 + t * (HALF_W * 2.0 + 10.0)
			var pos_y: float = coil_y + sin(t * TAU * 2.2) * 7.5
			draw_line(Vector2(pos_x - 3.5, pos_y - 3.5), Vector2(pos_x + 3.5, pos_y + 3.5), wire, 1.3)
			draw_line(Vector2(pos_x - 3.5, pos_y + 3.5), Vector2(pos_x + 3.5, pos_y - 3.5), wire, 1.3)
	draw_rect(Rect2(-HALF_W - 4.0, -HALF_H - 9.0, HALF_W * 2.0 + 8.0, 4.0), wire.darkened(0.1))


func _draw_shock(base: Color, accent: Color) -> void:
	var glow: float = 0.5 + 0.5 * sin(_pulse * 3.6)
	draw_rect(Rect2(-HALF_W - 5.0, -HALF_H - 8.0, HALF_W * 2.0 + 10.0, HALF_H * 2.0 + 12.0), base.darkened(0.55))
	draw_rect(Rect2(-HALF_W, -HALF_H, HALF_W * 2.0, HALF_H * 2.0), base)
	draw_rect(Rect2(-HALF_W, -HALF_H, HALF_W * 2.0, HALF_H * 2.0), base.darkened(0.6), false, 1.5)
	for index in 4:
		var bar_y: float = -HALF_H + 16.0 + float(index) * 40.0
		var bar := Rect2(-HALF_W + 5.0, bar_y, HALF_W * 2.0 - 10.0, 6.0)
		draw_rect(Rect2(bar.position - Vector2(3.0, 3.0), bar.size + Vector2(6.0, 6.0)), Color(accent.r, accent.g, accent.b, 0.14 + 0.14 * glow))
		draw_rect(bar, Color(accent.r, accent.g, accent.b, 0.6 + 0.4 * glow))
		draw_line(Vector2(bar.position.x, bar.position.y + 3.0), Vector2(bar.position.x + bar.size.x, bar.position.y + 3.0), Color(0.92, 1.0, 1.0, 0.5 + 0.5 * glow), 1.0)
	for index in 3:
		var start_y: float = -HALF_H + 24.0 + float(index) * 40.0
		var arc_center := Vector2(-HALF_W + 4.0, start_y)
		draw_arc(arc_center, 9.0 + 3.0 * glow, -0.9, 0.9, 8, Color(accent.r, accent.g, accent.b, 0.35 + 0.3 * glow), 1.6)
	draw_rect(Rect2(-HALF_W - 6.0, -HALF_H - 12.0, HALF_W * 2.0 + 12.0, 6.0), accent.darkened(0.35))
	draw_circle(Vector2(0.0, -HALF_H - 14.0), 11.0, Color(accent.r, accent.g, accent.b, 0.06 + 0.16 * glow))
	draw_circle(Vector2(0.0, -HALF_H - 14.0), 5.0, Color(accent.r, accent.g, accent.b, 0.65 + 0.35 * glow))


func _draw_cracks(damage: float) -> void:
	if damage < 0.04:
		return
	var count: int = int(clampf(ceil(damage * 7.0), 1.0, 7.0))
	var crack_color := Color(0.03, 0.03, 0.045, 0.72)
	for index in count:
		var seed_value: float = float(index) * 1.73 + float(tier) * 3.37
		var start := Vector2(
			-HALF_W + fposmod(seed_value * 37.0, HALF_W * 2.0),
			-HALF_H + fposmod(seed_value * 61.0, HALF_H * 2.0)
		)
		var points := PackedVector2Array([start])
		var cursor: Vector2 = start
		for segment in 4:
			var angle: float = sin(seed_value + float(segment) * 2.2) * 1.2 + PI * 0.5
			cursor += Vector2(cos(angle), sin(angle)) * 8.0
			cursor.x = clampf(cursor.x, -HALF_W, HALF_W)
			cursor.y = clampf(cursor.y, -HALF_H, HALF_H)
			points.append(cursor)
		draw_polyline(points, crack_color, 1.4)


func _draw_hit_flash() -> void:
	if _hit_flash <= 0.0:
		return
	var alpha: float = clampf(_hit_flash, 0.0, 1.0) * 0.45
	draw_rect(Rect2(-HALF_W, -HALF_H, HALF_W * 2.0, HALF_H * 2.0), Color(1.0, 0.96, 0.86, alpha))


func _draw_hp_bar() -> void:
	var ratio: float = get_hp_ratio()
	var bar := Rect2(-HALF_W, -HALF_H - 18.0, HALF_W * 2.0, 5.0)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.55))
	var fill_color := Color(0.36, 0.83, 0.42)
	if ratio < 0.35:
		fill_color = Color(0.94, 0.26, 0.22)
	elif ratio < 0.65:
		fill_color = Color(0.94, 0.72, 0.26)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), fill_color)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.5), false, 1.0)


func _draw_rubble() -> void:
	var debris := Color(0.16, 0.13, 0.11)
	draw_rect(Rect2(-HALF_W - 14.0, HALF_H - 8.0, HALF_W * 2.0 + 28.0, 12.0), Color(0.0, 0.0, 0.0, 0.42))
	draw_line(Vector2(-HALF_W - 6.0, HALF_H - 2.0), Vector2(HALF_W + 2.0, HALF_H - 20.0), debris, 7.0)
	draw_line(Vector2(-HALF_W + 4.0, HALF_H - 4.0), Vector2(HALF_W - 12.0, HALF_H - 26.0), debris.darkened(0.2), 6.0)
	draw_line(Vector2(HALF_W - 4.0, HALF_H - 2.0), Vector2(HALF_W - 20.0, HALF_H - 14.0), debris.lightened(0.12), 5.0)
	for index in 5:
		var pos_x: float = -HALF_W + float(index) * 11.0
		draw_rect(Rect2(pos_x, HALF_H - 6.0 - fposmod(float(index) * 3.0, 5.0), 6.0, 4.0), debris.lightened(0.08 * float(index)))
	draw_line(Vector2(-HALF_W - 2.0, HALF_H - 16.0), Vector2(HALF_W + 6.0, HALF_H - 4.0), Color(0.4, 0.36, 0.3), 1.5)


func _max_tier() -> int:
	if GameData.BARRICADE_TIERS.is_empty():
		return MAX_TIER_FALLBACK
	return GameData.BARRICADE_TIERS.size() - 1


func _get_tier_config() -> Dictionary:
	if GameData.BARRICADE_TIERS.is_empty():
		return {}
	return GameData.BARRICADE_TIERS[clampi(tier, 0, _max_tier())]
