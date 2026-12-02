class_name Projectile
extends Node3D

## 3D bullet / RPG rocket / acid glob with a three-stage trajectory sweep.
## Bullets fly dead straight from the muzzle, blow through the crosshair and only
## stop at `X = 18.0`, so nothing standing on the firing lane survives:
##   1. 3D segment vs head sphere (always scored as a headshot),
##   2. 3D horizontal-corridor cylinder across the street lane,
##   3. camera != null -> 2D screen-projected line vs the zombie's projected
##      head circle / body rect while the bullet crosses that zombie's X.
## Rockets only ever emit `rocket_exploded` - blast damage and sound belong to
## the battle scene, never here.

signal hit_zombie(zombie: Zombie, pos: Vector3, damage: float, is_headshot: bool, knockback: float)
signal rocket_exploded(pos: Vector3, radius: float, damage: float)
signal acid_hit_barricade(pos: Vector3, damage: float)

const MAX_LIFETIME := 3.2
const MAX_TRAVEL := 42.0
const BULLET_END_X := 18.0
const TRACER_LENGTH := 0.85
const ROCKET_LIFETIME := 2.6
const MAX_RANGE := 36.0
const HEAD_MARGIN := 0.08
const CORRIDOR_MARGIN := 0.28
const CORRIDOR_MIN_Y := 0.05
const CORRIDOR_TOP_MARGIN := 0.20
const SCREEN_LANE_TOLERANCE := 2.4

var active: bool = true
var is_rocket: bool = false
var is_acid: bool = false
var damage: float = 20.0
var blast_radius: float = 0.0
var speed: float = 60.0
var dir: Vector3 = Vector3.RIGHT
var headshot_mult: float = 2.0
var knockback: float = 0.0
var pierce: int = 1
var color: Color = Color(1.0, 0.85, 0.45)

var _life: float = 0.0
var _travel: float = 0.0
var _prev: Vector3 = Vector3.ZERO
var _hit_ids: Dictionary = {}
var _visual: Node3D = null
var _rocket_light: OmniLight3D = null
var _flicker: float = 0.0
var _acid_start: Vector3 = Vector3.ZERO
var _acid_target: Vector3 = Vector3.ZERO
var _acid_duration: float = 1.0
var _acid_arc: float = 0.0
var _acid_t: float = 0.0
var _drip_a: MeshInstance3D = null
var _drip_b: MeshInstance3D = null


func setup_bullet(
	origin: Vector3,
	p_dir: Vector3,
	p_speed: float,
	p_damage: float,
	p_headshot_mult: float,
	p_knockback: float,
	p_pierce: int,
	p_is_rocket: bool,
	p_blast_radius: float,
	p_color: Color
) -> void:
	position = origin
	dir = p_dir.normalized() if p_dir.length_squared() > 0.0001 else Vector3.RIGHT
	speed = maxf(2.0, p_speed)
	damage = p_damage
	headshot_mult = maxf(1.0, p_headshot_mult)
	knockback = p_knockback
	pierce = maxi(1, p_pierce)
	is_rocket = p_is_rocket
	blast_radius = p_blast_radius
	color = p_color
	is_acid = false
	active = true
	_prev = position
	_life = 0.0
	_travel = 0.0
	_hit_ids.clear()
	_build_bullet_visual()


func setup_acid(origin: Vector3, target_pos: Vector3, p_speed: float, p_damage: float) -> void:
	position = origin
	is_acid = true
	is_rocket = false
	active = true
	damage = p_damage
	speed = maxf(1.0, p_speed)
	_acid_start = origin
	_acid_target = target_pos
	_acid_t = 0.0
	_life = 0.0
	_travel = 0.0
	var distance := origin.distance_to(target_pos)
	_acid_duration = clampf(distance / speed, 0.35, 4.0)
	_acid_arc = clampf(distance * 0.13, 0.35, 1.8)
	_prev = origin
	_build_acid_visual()


func tick_projectile(delta: float, zombies: Array, barricade: Node, camera: Camera3D = null) -> bool:
	if not active:
		return true
	if is_acid:
		return _tick_acid(delta, barricade)
	_life += delta
	_flicker += delta
	_prev = position
	var step := dir * speed * delta
	position += step
	_travel += step.length()
	if is_rocket:
		_update_rocket_visual()
		if _rocket_hit(zombies):
			_explode()
			return true
		if position.y <= 0.05 or _life > ROCKET_LIFETIME or _travel > MAX_RANGE * 1.2:
			_explode()
			return true
		return false

	if position.x > BULLET_END_X:
		position.x = BULLET_END_X

	var hits := _collect_hits(zombies, camera)
	if not hits.is_empty():
		for entry in hits:
			var zombie: Zombie = entry["zombie"]
			var is_head := bool(entry["head"])
			var impact: Vector3 = entry["pos"]
			var dealt := damage * (headshot_mult if is_head else 1.0)
			_hit_ids[zombie.get_instance_id()] = true
			hit_zombie.emit(zombie, impact, dealt, is_head, knockback)
			pierce -= 1
			if pierce <= 0:
				active = false
				return true

	if position.x >= BULLET_END_X:
		active = false
		return true
	if position.y <= 0.02:
		active = false
		return true
	if _life > MAX_LIFETIME or _travel > MAX_TRAVEL:
		active = false
		return true
	return false


func _tick_acid(delta: float, barricade: Node) -> bool:
	_life += delta
	_acid_t = clampf(_acid_t + delta / _acid_duration, 0.0, 1.0)
	var k := _acid_t
	position = _acid_start.lerp(_acid_target, k) + Vector3.UP * sin(PI * k) * _acid_arc
	_update_acid_visual(delta)
	if k < 1.0:
		return false
	position = _acid_target
	active = false
	var impact := _acid_target
	if barricade != null and is_instance_valid(barricade):
		impact = Vector3(
			float(barricade.global_position.x) + 0.42,
			clampf(_acid_target.y, 0.4, 1.6),
			_acid_target.z
		)
	acid_hit_barricade.emit(impact, damage)
	return true


func _collect_hits(zombies: Array, camera: Camera3D) -> Array:
	var hits: Array = []
	for entry in zombies:
		if entry == null or not is_instance_valid(entry) or not (entry is Zombie):
			continue
		var zombie := entry as Zombie
		if not zombie.is_alive or _hit_ids.has(zombie.get_instance_id()):
			continue

		var head_pos := zombie.get_head_world_pos()
		var head_radius := zombie.get_head_radius() + HEAD_MARGIN

		var head_t := _segment_sphere(_prev, position, head_pos, head_radius)
		if head_t >= 0.0:
			hits.append({
				"t": head_t,
				"zombie": zombie,
				"head": true,
				"pos": _prev.lerp(position, head_t),
			})
			continue

		var corridor_t := _corridor_hit(zombie)
		if corridor_t >= 0.0:
			var impact := _prev.lerp(position, corridor_t)
			impact.z = lerpf(impact.z, zombie.global_position.z, 0.85)
			impact.y = clampf(impact.y, CORRIDOR_MIN_Y, maxf(CORRIDOR_MIN_Y, zombie.get_head_world_pos().y))
			hits.append({
				"t": corridor_t,
				"zombie": zombie,
				"head": false,
				"pos": impact,
			})
			continue

		if camera != null and is_instance_valid(camera):
			var screen := _screen_hit(zombie, camera)
			if not screen.is_empty():
				hits.append({
					"t": float(screen["t"]),
					"zombie": zombie,
					"head": bool(screen["head"]),
					"pos": _prev.lerp(position, float(screen["t"])),
				})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	return hits


func _corridor_hit(zombie: Zombie) -> float:
	var world_radius := _zombie_metric(zombie, "world_radius", 0.42)
	var world_height := _zombie_metric(zombie, "world_height", 1.82)
	var center_2d := Vector2(zombie.global_position.x, zombie.global_position.z)
	var a := Vector2(_prev.x, _prev.z)
	var b := Vector2(position.x, position.z)
	var ab := b - a
	var len_sq := ab.length_squared()
	var t := 0.0
	if len_sq > 0.000001:
		t = clampf((center_2d - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	if closest.distance_to(center_2d) > world_radius + CORRIDOR_MARGIN:
		return -1.0
	var height_at := lerpf(_prev.y, position.y, t)
	if height_at < CORRIDOR_MIN_Y or height_at > world_height + CORRIDOR_TOP_MARGIN:
		return -1.0
	if (zombie.global_position - _prev).dot(dir) < -0.25:
		return -1.0
	return t


func _screen_hit(zombie: Zombie, camera: Camera3D) -> Dictionary:
	var zpos := zombie.global_position
	if absf(position.z - zpos.z) > SCREEN_LANE_TOLERANCE:
		return {}
	if not _crosses_x(zpos.x):
		return {}

	var a := camera.unproject_position(_prev)
	var b := camera.unproject_position(position)
	if a.distance_to(b) < 0.5:
		return {}

	var head_world := zombie.get_head_world_pos()
	var head_center := camera.unproject_position(head_world)
	var head_px := _screen_radius(camera, head_world, zombie.get_head_radius() + HEAD_MARGIN)
	var head_t := _screen_segment_circle(a, b, head_center, head_px)
	if head_t >= 0.0:
		return {"head": true, "t": head_t}

	var rect := _screen_body_rect(camera, zombie)
	if _screen_segment_rect(a, b, rect):
		return {"head": false, "t": 0.5}
	return {}


func _crosses_x(target_x: float) -> bool:
	var lo := minf(_prev.x, position.x) - 0.35
	var hi := maxf(_prev.x, position.x) + 0.35
	return target_x >= lo and target_x <= hi


func _screen_body_rect(camera: Camera3D, zombie: Zombie) -> Rect2:
	var zpos := zombie.global_position
	var world_height := _zombie_metric(zombie, "world_height", 1.82)
	var world_radius := _zombie_metric(zombie, "world_radius", 0.42)
	var feet := camera.unproject_position(Vector3(zpos.x, 0.05, zpos.z))
	var crown := camera.unproject_position(Vector3(zpos.x, world_height, zpos.z))
	var middle := camera.unproject_position(Vector3(zpos.x, world_height * 0.5, zpos.z))
	var half_width := _screen_radius(camera, Vector3(zpos.x, world_height * 0.5, zpos.z), world_radius)
	var top := minf(feet.y, crown.y)
	var bottom := maxf(feet.y, crown.y)
	return Rect2(
		Vector2(middle.x - half_width, top),
		Vector2(maxf(6.0, half_width * 2.0), maxf(8.0, bottom - top))
	)


func _screen_radius(camera: Camera3D, center: Vector3, radius: float) -> float:
	var origin_px := camera.unproject_position(center)
	var side_px := camera.unproject_position(center + Vector3(radius, 0.0, 0.0))
	var up_px := camera.unproject_position(center + Vector3(0.0, radius, 0.0))
	return maxf(4.0, maxf(origin_px.distance_to(side_px), origin_px.distance_to(up_px)))


func _screen_segment_circle(a: Vector2, b: Vector2, center: Vector2, radius: float) -> float:
	var ab := b - a
	var ac := center - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return 0.0 if ac.length() <= radius else -1.0
	var t := clampf(ac.dot(ab) / len_sq, 0.0, 1.0)
	if (a + ab * t).distance_to(center) > radius:
		return -1.0
	return t


func _screen_segment_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var tl := rect.position
	var tr := Vector2(rect.position.x + rect.size.x, rect.position.y)
	var bl := Vector2(rect.position.x, rect.position.y + rect.size.y)
	var br := rect.position + rect.size
	return (
		_segments_cross(a, b, tl, tr)
		or _segments_cross(a, b, tr, br)
		or _segments_cross(a, b, br, bl)
		or _segments_cross(a, b, bl, tl)
	)


func _segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var r := b - a
	var s := d - c
	var denom := r.x * s.y - r.y * s.x
	if absf(denom) < 0.00001:
		return false
	var ac := c - a
	var t := (ac.x * s.y - ac.y * s.x) / denom
	var u := (ac.x * r.y - ac.y * r.x) / denom
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0


func _zombie_metric(zombie: Zombie, metric: String, fallback: float) -> float:
	var value: Variant = zombie.get(metric)
	if value == null:
		return fallback
	var number := float(value)
	return number if number > 0.0001 else fallback


func _rocket_hit(zombies: Array) -> bool:
	for entry in zombies:
		if entry == null or not is_instance_valid(entry) or not (entry is Zombie):
			continue
		var zombie := entry as Zombie
		if not zombie.is_alive:
			continue
		if _segment_sphere(_prev, position, zombie.get_head_world_pos(), zombie.get_head_radius() + 0.22) >= 0.0:
			return true
		if _segment_sphere(_prev, position, zombie.get_body_world_pos(), zombie.get_body_radius() + 0.25) >= 0.0:
			return true
	return false


func _explode() -> void:
	if not active:
		return
	active = false
	rocket_exploded.emit(global_position, blast_radius, damage)


func _segment_sphere(a: Vector3, b: Vector3, center: Vector3, radius: float) -> float:
	var ab := b - a
	var ac := center - a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq <= 0.000001:
		return 0.0 if ac.length_squared() <= radius * radius else -1.0
	var t := clampf(ac.dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest := a + ab * t
	if closest.distance_squared_to(center) > radius * radius:
		return -1.0
	var length := sqrt(ab_len_sq)
	var along := ac.dot(ab / length)
	var perp_sq := maxf(0.0, ac.length_squared() - along * along)
	var half := sqrt(maxf(0.0, radius * radius - perp_sq))
	return clampf((along - half) / length, 0.0, 1.0)


func _build_bullet_visual() -> void:
	_clear_visual()
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.basis = _basis_along_y(dir)
	if is_rocket:
		_build_rocket()
		return
	var material := _make_emissive(color, 4.5)
	var tracer := CylinderMesh.new()
	tracer.top_radius = 0.014
	tracer.bottom_radius = 0.014
	tracer.height = TRACER_LENGTH
	tracer.radial_segments = 8
	tracer.rings = 1
	var streak := MeshInstance3D.new()
	streak.mesh = tracer
	streak.material_override = material
	streak.position = Vector3(0.0, -TRACER_LENGTH * 0.5, 0.0)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(streak)

	var core := SphereMesh.new()
	core.radius = 0.045
	core.height = 0.09
	core.radial_segments = 8
	core.rings = 4
	var core_node := MeshInstance3D.new()
	core_node.mesh = core
	core_node.material_override = material
	core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core_node)


func _build_rocket() -> void:
	var hull_material := StandardMaterial3D.new()
	hull_material.albedo_color = Color(0.30, 0.34, 0.24)
	hull_material.metallic = 0.6
	hull_material.roughness = 0.45

	var hull := CylinderMesh.new()
	hull.top_radius = 0.062
	hull.bottom_radius = 0.062
	hull.height = 0.55
	hull.radial_segments = 10
	var hull_node := MeshInstance3D.new()
	hull_node.mesh = hull
	hull_node.material_override = hull_material
	_visual.add_child(hull_node)

	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.062
	nose.height = 0.20
	nose.radial_segments = 10
	var nose_node := MeshInstance3D.new()
	nose_node.mesh = nose
	nose_node.material_override = hull_material
	nose_node.position = Vector3(0.0, 0.375, 0.0)
	_visual.add_child(nose_node)

	var flame := CylinderMesh.new()
	flame.top_radius = 0.055
	flame.bottom_radius = 0.0
	flame.height = 0.34
	flame.radial_segments = 8
	var flame_node := MeshInstance3D.new()
	flame_node.mesh = flame
	flame_node.material_override = _make_emissive(Color(1.0, 0.62, 0.20), 6.0)
	flame_node.position = Vector3(0.0, -0.44, 0.0)
	flame_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(flame_node)

	_rocket_light = OmniLight3D.new()
	_rocket_light.name = "RocketGlow"
	_rocket_light.position = Vector3(0.0, -0.35, 0.0)
	_rocket_light.light_color = Color(1.0, 0.64, 0.28)
	_rocket_light.light_energy = 2.4
	_rocket_light.omni_range = 3.4
	_rocket_light.omni_attenuation = 1.7
	_rocket_light.shadow_enabled = false
	_visual.add_child(_rocket_light)


func _build_acid_visual() -> void:
	_clear_visual()
	_visual = Node3D.new()
	_visual.name = "AcidGlob"
	add_child(_visual)
	var material := _make_emissive(Color(0.35, 0.95, 0.25), 3.2)
	var blob := SphereMesh.new()
	blob.radius = 0.17
	blob.height = 0.34
	blob.radial_segments = 10
	blob.rings = 6
	var core := MeshInstance3D.new()
	core.mesh = blob
	core.material_override = material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core)

	var drip := SphereMesh.new()
	drip.radius = 0.06
	drip.height = 0.12
	drip.radial_segments = 8
	drip.rings = 4
	_drip_a = MeshInstance3D.new()
	_drip_a.mesh = drip
	_drip_a.material_override = material
	_drip_a.position = Vector3(0.05, -0.20, 0.0)
	_drip_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_drip_a)
	_drip_b = MeshInstance3D.new()
	_drip_b.mesh = drip
	_drip_b.material_override = material
	_drip_b.position = Vector3(-0.06, -0.28, 0.03)
	_drip_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_drip_b)


func _update_rocket_visual() -> void:
	if _rocket_light == null:
		return
	var flicker := 0.5 + 0.5 * sin(_flicker * 42.0)
	_rocket_light.light_energy = 1.8 + flicker * 1.5


func _update_acid_visual(delta: float) -> void:
	if _visual == null:
		return
	var pulse := 1.0 + sin(_life * 18.0) * 0.08
	_visual.scale = Vector3(pulse, pulse, pulse)
	if _drip_a != null:
		_drip_a.position.y -= delta * 1.4
		if _drip_a.position.y < -0.55:
			_drip_a.position.y = -0.18
	if _drip_b != null:
		_drip_b.position.y -= delta * 1.1
		if _drip_b.position.y < -0.60:
			_drip_b.position.y = -0.24


func _clear_visual() -> void:
	if _visual != null and is_instance_valid(_visual):
		remove_child(_visual)
		_visual.queue_free()
	_visual = null
	_rocket_light = null
	_drip_a = null
	_drip_b = null


func _basis_along_y(direction: Vector3) -> Basis:
	var y := direction.normalized()
	var up := Vector3.UP
	if absf(y.dot(up)) > 0.995:
		up = Vector3.BACK
	var x := up.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _make_emissive(tint: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
