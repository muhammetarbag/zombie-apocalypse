class_name VfxManager
extends Node3D

## 3D combat effects for the night street: ambient rain streaks, muzzle flashes,
## blood bursts, RPG blasts, barricade sparks, bullet tracers and screen shake.
## Every effect is a real 3D node so the street lights and fog tint it correctly.

const RAIN_STREAK_COUNT := 190
const RAIN_HEIGHT := 13.0
const RAIN_SPEED := 16.0
const RAIN_SPREAD_X := Vector2(-13.0, 19.0)
const RAIN_SPREAD_Z := Vector2(-9.0, 7.0)
const MAX_PARTICLES := 240

var _rain_root: Node3D = null
var _rain_phase: float = 0.0
var _rain_enabled: bool = true
var _particles: Array[Dictionary] = []
var _shake: float = 0.0
var _materials: Dictionary = {}


func _ready() -> void:
	_build_rain()


func _process(delta: float) -> void:
	_update_rain(delta)
	_update_particles(delta)
	_update_shell_casings(delta)
	_shake = maxf(0.0, _shake - delta * 2.4)


func set_rain_enabled(enabled: bool) -> void:
	_rain_enabled = enabled
	if _rain_root != null:
		_rain_root.visible = enabled


## Brief muzzle flash: a bright omni light plus a spark burst, dimmed when a
## flash hider is installed.
func spawn_muzzle_flash(pos: Vector3, dir: Vector3, reduced: bool = false) -> void:
	var direction := _safe_dir(dir)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.76, 0.42)
	light.light_energy = 2.0 if reduced else 5.4
	light.omni_range = 3.4
	light.omni_attenuation = 1.7
	light.shadow_enabled = false
	light.position = pos + direction * 0.22 + Vector3.UP * 0.05
	add_child(light)
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.10).set_ease(Tween.EASE_OUT)
	fade.tween_callback(light.queue_free)

	if reduced:
		return

	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.085
	sphere.height = 0.17
	sphere.radial_segments = 8
	sphere.rings = 4
	core.mesh = sphere
	var core_material := _unique_material(Color(1.0, 0.86, 0.6, 0.95))
	core.material_override = core_material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.position = pos + direction * 0.16
	add_child(core)
	var pop := create_tween()
	pop.set_parallel(true)
	pop.tween_property(core, "scale", Vector3.ONE * 2.4, 0.09)
	pop.tween_property(core_material, "albedo_color:a", 0.0, 0.09)
	pop.chain().tween_callback(core.queue_free)

	for index in 5:
		var spark_velocity: Vector3 = direction * randf_range(2.4, 5.0) \
			+ _random_cone(0.9) * randf_range(1.2, 3.0)
		_spawn_particle(core.position, spark_velocity, Color(1.0, 0.72, 0.3, 0.95),
			randf_range(0.012, 0.024), randf_range(0.10, 0.22), -6.0)


## 3D crimson droplets thrown along the impact direction.
func spawn_blood(pos: Vector3, dir: Vector3, is_headshot: bool = false) -> void:
	var direction := _safe_dir(dir)
	var count := 13 if is_headshot else 7
	var color := Color(0.72, 0.06, 0.08, 0.92) if is_headshot else Color(0.52, 0.05, 0.07, 0.85)
	var max_size := 0.065 if is_headshot else 0.045
	for index in count:
		var velocity: Vector3 = direction * randf_range(1.4, 4.6) \
			+ _random_cone(1.5) * randf_range(0.6, 2.6) \
			+ Vector3.UP * randf_range(0.2, 1.6)
		_spawn_particle(pos, velocity, color, randf_range(0.022, max_size),
			randf_range(0.45, 0.95), -10.5)


## Expanding fiery sphere + ground shockwave ring + bright flash light.
func spawn_explosion(pos: Vector3, radius: float) -> void:
	var blast := maxf(radius, 0.5)

	var sphere_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere_instance.mesh = sphere
	var fire_material := _unique_material(Color(1.0, 0.52, 0.16, 0.92))
	sphere_instance.material_override = fire_material
	sphere_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sphere_instance.position = pos
	sphere_instance.scale = Vector3.ONE * 0.4
	add_child(sphere_instance)
	var expand := create_tween()
	expand.set_parallel(true)
	expand.tween_property(sphere_instance, "scale", Vector3.ONE * blast * 1.35, 0.30) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	expand.tween_property(fire_material, "albedo_color:a", 0.0, 0.45)
	expand.chain().tween_callback(sphere_instance.queue_free)

	var ring_instance := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.72
	ring.rings = 28
	ring.ring_segments = 8
	ring_instance.mesh = ring
	var ring_material := _unique_material(Color(1.0, 0.78, 0.4, 0.8))
	ring_instance.material_override = ring_material
	ring_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_instance.position = Vector3(pos.x, 0.08, pos.z)
	add_child(ring_instance)
	var shock := create_tween()
	shock.set_parallel(true)
	shock.tween_property(ring_instance, "scale", Vector3.ONE * blast * 1.9, 0.42) \
		.set_ease(Tween.EASE_OUT)
	shock.tween_property(ring_material, "albedo_color:a", 0.0, 0.46)
	shock.chain().tween_callback(ring_instance.queue_free)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.26)
	light.light_energy = 10.0
	light.omni_range = maxf(blast * 4.5, 6.0)
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.position = pos + Vector3.UP * 0.6
	add_child(light)
	var die := create_tween()
	die.tween_property(light, "light_energy", 0.0, 0.38).set_ease(Tween.EASE_IN)
	die.tween_callback(light.queue_free)

	for index in 14:
		var ember_velocity := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.0),
			randf_range(-1.0, 1.0)) * blast * randf_range(0.8, 2.4)
		ember_velocity.y = absf(ember_velocity.y) + randf_range(1.0, 4.0)
		_spawn_particle(pos, ember_velocity, Color(1.0, 0.6, 0.22, 0.9),
			randf_range(0.03, 0.08), randf_range(0.35, 0.8), -8.0)


## Impact sparks on the barricade, cyan when the shock tier discharges.
func spawn_barricade_sparks(pos: Vector3, is_shock: bool = false) -> void:
	var color := Color(0.42, 0.95, 1.0, 0.95) if is_shock else Color(1.0, 0.66, 0.3, 0.9)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.6 if is_shock else 1.5
	light.omni_range = 4.0 if is_shock else 2.6
	light.shadow_enabled = false
	light.position = pos + Vector3(0.15, 0.1, 0.0)
	add_child(light)
	var flash := create_tween()
	flash.tween_property(light, "light_energy", 0.0, 0.16).set_ease(Tween.EASE_OUT)
	flash.tween_callback(light.queue_free)

	for index in 9:
		var velocity := Vector3(randf_range(0.6, 3.4), randf_range(0.6, 3.2),
			randf_range(-2.2, 2.2))
		_spawn_particle(pos, velocity, color, randf_range(0.012, 0.030),
			randf_range(0.16, 0.40), -11.0)


## Glowing 3D bullet trail between two points.
func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color) -> void:
	var offset := to_pos - from_pos
	var length := offset.length()
	if length < 0.05:
		return
	var tracer := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.03, length)
	tracer.mesh = box
	var material := _unique_material(Color(color.r, color.g, color.b, 0.85))
	tracer.material_override = material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer)
	tracer.position = from_pos + offset * 0.5
	var direction := offset / length
	var up := Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT
	tracer.look_at(to_pos, up)
	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(material, "albedo_color:a", 0.0, 0.07)
	fade.tween_property(tracer, "scale", Vector3(1.2, 1.2, 1.0), 0.07)
	fade.chain().tween_callback(tracer.queue_free)


func add_screen_shake(strength: float) -> void:
	_shake = clampf(maxf(_shake, strength), 0.0, 1.6)


func get_shake_offset() -> Vector3:
	if _shake <= 0.001:
		return Vector3.ZERO
	var amplitude := _shake * 0.22
	return Vector3(randf_range(-amplitude, amplitude), randf_range(-amplitude, amplitude), 0.0)


func _build_rain() -> void:
	if _rain_root != null:
		return
	_rain_root = Node3D.new()
	_rain_root.name = "RainStreaks"
	_rain_root.rotation_degrees = Vector3(0.0, 0.0, -6.5)
	add_child(_rain_root)
	var material := _unshaded_material(Color(0.66, 0.79, 0.96, 0.34), true, true)
	for layer in 2:
		var streak_layer := MeshInstance3D.new()
		streak_layer.name = "RainLayer%d" % layer
		streak_layer.mesh = _build_rain_mesh(float(layer) * RAIN_HEIGHT)
		streak_layer.material_override = material
		streak_layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rain_root.add_child(streak_layer)


func _build_rain_mesh(y_offset: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3(0.0, 0.0, 1.0))
	for index in RAIN_STREAK_COUNT:
		var x := randf_range(RAIN_SPREAD_X.x, RAIN_SPREAD_X.y)
		var y := randf_range(0.0, RAIN_HEIGHT) + y_offset
		var z := randf_range(RAIN_SPREAD_Z.x, RAIN_SPREAD_Z.y)
		var height := randf_range(0.30, 0.85)
		var width := randf_range(0.010, 0.022)
		var shear := height * 0.12
		surface.set_color(Color(1.0, 1.0, 1.0, randf_range(0.35, 1.0)))
		var bottom_left := Vector3(x - width, y, z)
		var bottom_right := Vector3(x + width, y, z)
		var top_right := Vector3(x + width + shear, y + height, z)
		var top_left := Vector3(x - width + shear, y + height, z)
		surface.add_vertex(bottom_left)
		surface.add_vertex(bottom_right)
		surface.add_vertex(top_right)
		surface.add_vertex(bottom_left)
		surface.add_vertex(top_right)
		surface.add_vertex(top_left)
	return surface.commit()


func _update_rain(delta: float) -> void:
	if not _rain_enabled or _rain_root == null:
		return
	_rain_phase = fmod(_rain_phase + delta * RAIN_SPEED, RAIN_HEIGHT)
	_rain_root.position.y = -_rain_phase


func _spawn_particle(pos: Vector3, velocity: Vector3, color: Color, size: float,
		life: float, gravity: float = -9.0) -> void:
	if _particles.size() >= MAX_PARTICLES:
		return
	var droplet := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = maxf(size, 0.008)
	sphere.height = maxf(size, 0.008) * 2.0
	sphere.radial_segments = 6
	sphere.rings = 3
	droplet.mesh = sphere
	droplet.material_override = _unshaded_material(color, true)
	droplet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	droplet.position = pos
	add_child(droplet)
	_particles.append({
		"node": droplet,
		"velocity": velocity,
		"gravity": gravity,
		"life": life,
		"max_life": maxf(life, 0.01),
	})


func _update_particles(delta: float) -> void:
	var index := _particles.size() - 1
	while index >= 0:
		var entry: Dictionary = _particles[index]
		var droplet: MeshInstance3D = entry["node"] as MeshInstance3D
		if droplet == null or not is_instance_valid(droplet):
			_particles.remove_at(index)
			index -= 1
			continue
		var velocity: Vector3 = entry["velocity"]
		velocity.y += float(entry["gravity"]) * delta
		entry["velocity"] = velocity
		droplet.position += velocity * delta
		var life := float(entry["life"]) - delta
		entry["life"] = life
		if life <= 0.0:
			droplet.queue_free()
			_particles.remove_at(index)
			index -= 1
			continue
		var ratio := clampf(life / float(entry["max_life"]), 0.0, 1.0)
		droplet.scale = Vector3.ONE * maxf(0.08, ratio)
		index -= 1


func _unshaded_material(color: Color, additive: bool = true,
		vertex_color: bool = false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(true), additive, vertex_color]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	material.vertex_color_use_as_albedo = vertex_color
	material.disable_receive_shadows = true
	_materials[key] = material
	return material


func _unique_material(color: Color) -> StandardMaterial3D:
	var source := _unshaded_material(color, true)
	return source.duplicate() as StandardMaterial3D


func _safe_dir(dir: Vector3) -> Vector3:
	if dir.length_squared() < 0.000001:
		return Vector3.FORWARD
	return dir.normalized()


func _random_cone(spread: float) -> Vector3:
	return Vector3(randf_range(-spread, spread), randf_range(-spread, spread),
		randf_range(-spread, spread))


# ---------------------------------------------------------------------------
# Level 1 additions: persistent asphalt blood decals + bouncing brass casings.
# ---------------------------------------------------------------------------

const MAX_BLOOD_DECALS := 60
const MAX_SHELL_CASINGS := 35
const BLOOD_DECAL_Y := 0.022
const CASING_FLOOR_Y := 0.03
const CASING_GRAVITY := -12.0
const CASING_LIFE := 4.6
const BLOOD_MESH_VARIANTS := 6

var _blood_decals: Array[MeshInstance3D] = []
var _blood_meshes: Array[ArrayMesh] = []
var _blood_material: StandardMaterial3D = null
var _shell_casings: Array[Dictionary] = []
var _casing_mesh: CylinderMesh = null
var _casing_material: StandardMaterial3D = null


## Persistent glossy dark-crimson splatter flat on the asphalt (Y = 0.022).
## Organic outline plus satellite droplets, random spin/scale, and the oldest
## decal is recycled cleanly once the 60-slot pool is full.
func spawn_blood_decal(world_pos: Vector3, scale_mult: float = 1.0) -> void:
	if _blood_material == null or _blood_meshes.is_empty():
		_build_blood_resources()
	var decal := MeshInstance3D.new()
	decal.name = "BloodDecal"
	decal.mesh = _blood_meshes[randi() % _blood_meshes.size()]
	decal.material_override = _blood_material
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.position = Vector3(world_pos.x, BLOOD_DECAL_Y, world_pos.z)
	decal.rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)
	var size := clampf(scale_mult, 0.35, 2.4) * randf_range(0.85, 1.3)
	var flat := Vector3(size, 1.0, size * randf_range(0.82, 1.16))
	decal.scale = flat * 0.88
	add_child(decal)
	var pop := create_tween()
	pop.tween_property(decal, "scale", flat, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blood_decals.append(decal)
	while _blood_decals.size() > MAX_BLOOD_DECALS:
		var oldest: MeshInstance3D = _blood_decals.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


## Brass casing kicked out of the barrel: sideways and up, gravity, bounces on
## the Hideout floor (Y = 0.03), spins while flying and settles flat. Pooled at
## 35; it fades out and is recycled after a few seconds.
func spawn_shell_casing(origin: Vector3, aim_dir: Vector3) -> void:
	if _casing_mesh == null or _casing_material == null:
		_build_casing_resources()
	var direction := _safe_dir(aim_dir)
	var casing := MeshInstance3D.new()
	casing.name = "ShellCasing"
	casing.mesh = _casing_mesh
	var material := _casing_material.duplicate() as StandardMaterial3D
	casing.material_override = material
	casing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	casing.position = Vector3(origin.x, maxf(origin.y, CASING_FLOOR_Y + 0.02), origin.z)
	casing.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	add_child(casing)

	var side := direction.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	if randf() < 0.5:
		side = -side
	var velocity: Vector3 = side * randf_range(1.2, 2.7) \
		+ Vector3.UP * randf_range(1.5, 3.1) \
		+ direction * randf_range(-0.5, 0.7)
	_shell_casings.append({
		"node": casing,
		"material": material,
		"velocity": velocity,
		"spin": Vector3(randf_range(-17.0, 17.0), randf_range(-13.0, 13.0),
			randf_range(-17.0, 17.0)),
		"life": CASING_LIFE,
		"resting": false,
	})
	while _shell_casings.size() > MAX_SHELL_CASINGS:
		var stale: Dictionary = _shell_casings.pop_front()
		var stale_node := stale["node"] as MeshInstance3D
		if stale_node != null and is_instance_valid(stale_node):
			stale_node.queue_free()


func _build_blood_resources() -> void:
	_blood_material = StandardMaterial3D.new()
	_blood_material.albedo_color = Color(0.24, 0.02, 0.03, 0.94)
	_blood_material.roughness = 0.16
	_blood_material.metallic = 0.08
	_blood_material.metallic_specular = 0.7
	_blood_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blood_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blood_material.disable_receive_shadows = true
	_blood_material.render_priority = 1
	_blood_meshes.clear()
	for variant in BLOOD_MESH_VARIANTS:
		_blood_meshes.append(_build_blood_mesh(variant))


func _build_blood_mesh(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9127 + variant * 733
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	var points := 22 + variant * 2
	var base_radius := rng.randf_range(0.26, 0.36)
	var lobe_a := rng.randf_range(0.07, 0.14)
	var lobe_b := rng.randf_range(0.04, 0.09)
	var freq_a := float(rng.randi_range(2, 3))
	var freq_b := float(rng.randi_range(5, 7))
	var phase_a := rng.randf_range(0.0, TAU)
	var phase_b := rng.randf_range(0.0, TAU)
	var outline: Array[Vector3] = []
	for index in points:
		var angle := TAU * float(index) / float(points)
		var radius := base_radius
		radius += lobe_a * sin(angle * freq_a + phase_a)
		radius += lobe_b * cos(angle * freq_b + phase_b)
		radius += rng.randf_range(-0.022, 0.022)
		outline.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	for index in points:
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(outline[(index + 1) % points])
		surface.add_vertex(outline[index])
	_add_blood_droplets(surface, rng, base_radius)
	return surface.commit()


func _add_blood_droplets(surface: SurfaceTool, rng: RandomNumberGenerator,
		base_radius: float) -> void:
	var droplets := rng.randi_range(5, 9)
	for index in droplets:
		var angle := rng.randf_range(0.0, TAU)
		var spread := rng.randf_range(0.06, 0.44)
		var reach := base_radius + spread
		var center := Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
		var size := rng.randf_range(0.05, 0.085) * clampf(1.0 - spread * 1.5, 0.3, 1.0)
		var segments := 7
		for segment in segments:
			var a0 := TAU * float(segment) / float(segments)
			var a1 := TAU * float(segment + 1) / float(segments)
			var jitter := rng.randf_range(0.8, 1.15)
			var p0 := center + Vector3(cos(a0) * size * jitter, 0.0, sin(a0) * size * jitter)
			var p1 := center + Vector3(cos(a1) * size, 0.0, sin(a1) * size)
			surface.add_vertex(center)
			surface.add_vertex(p1)
			surface.add_vertex(p0)


func _build_casing_resources() -> void:
	_casing_mesh = CylinderMesh.new()
	_casing_mesh.height = 0.026
	_casing_mesh.top_radius = 0.0062
	_casing_mesh.bottom_radius = 0.0068
	_casing_mesh.radial_segments = 8
	_casing_mesh.rings = 1
	_casing_material = StandardMaterial3D.new()
	_casing_material.albedo_color = Color(0.8, 0.63, 0.26, 1.0)
	_casing_material.metallic = 0.75
	_casing_material.roughness = 0.28
	_casing_material.metallic_specular = 0.75
	_casing_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_casing_material.emission_enabled = true
	_casing_material.emission = Color(0.3, 0.21, 0.07)
	_casing_material.emission_energy_multiplier = 0.45


func _update_shell_casings(delta: float) -> void:
	var index := _shell_casings.size() - 1
	while index >= 0:
		var entry: Dictionary = _shell_casings[index]
		var casing := entry["node"] as MeshInstance3D
		if casing == null or not is_instance_valid(casing):
			_shell_casings.remove_at(index)
			index -= 1
			continue
		var velocity: Vector3 = entry["velocity"]
		var spin: Vector3 = entry["spin"]
		if not bool(entry["resting"]):
			velocity.y += CASING_GRAVITY * delta
			casing.position += velocity * delta
			casing.rotation += spin * delta
			if casing.position.y <= CASING_FLOOR_Y:
				casing.position.y = CASING_FLOOR_Y
				if absf(velocity.y) > 0.55:
					velocity.y = -velocity.y * 0.38
					velocity.x *= 0.66
					velocity.z *= 0.66
					spin *= 0.55
				else:
					velocity = Vector3(velocity.x * 0.7, 0.0, velocity.z * 0.7)
					spin *= 0.3
					if velocity.length() < 0.35:
						velocity = Vector3.ZERO
						entry["resting"] = true
		else:
			casing.rotation.x = lerp_angle(casing.rotation.x, PI * 0.5, minf(1.0, delta * 6.0))
			spin = spin.lerp(Vector3.ZERO, minf(1.0, delta * 4.0))
			casing.rotation.y += spin.y * delta
		entry["velocity"] = velocity
		entry["spin"] = spin
		var life := float(entry["life"]) - delta
		entry["life"] = life
		if life <= 0.0:
			casing.queue_free()
			_shell_casings.remove_at(index)
			index -= 1
			continue
		if life < 0.6:
			var material := entry["material"] as StandardMaterial3D
			if material != null:
				material.albedo_color.a = clampf(life / 0.6, 0.0, 1.0)
		index -= 1
