class_name Ally
extends Node3D

## AI survivor holding the line at `GameData.ALLY_X` (-3.4), behind the KAPI gate.
## Shaded Sprite3D cutout with a contact shadow, a 3D rifle pivot that tracks the
## nearest zombie and a real muzzle flash light. Every shot deals real damage to
## the targeted zombie.

signal fired(origin: Vector3, target_pos: Vector3, weapon_id: String)

const SPRITE_PATH := "res://assets/sprites/ally.png"
const SPRITE_WORLD_HEIGHT := 1.78
const EYE_HEIGHT := 1.35
const MAX_RANGE := 22.0
const MUZZLE_REACH := 0.82

var ally_name: String = "Rex"
var weapon_id: String = "pistol"
var accuracy: float = 0.7
var fire_rate_mult: float = 1.0
var is_alive: bool = true
var stats: Dictionary = {}

var _sprite: Sprite3D = null
var _shadow: Node3D = null
var _grip: Node3D = null
var _muzzle_light: OmniLight3D = null
var _cooldown: float = 0.0
var _flash: float = 0.0
var _bob: float = 0.0
var _recoil: float = 0.0
var _aim_dir: Vector3 = Vector3.RIGHT
var _has_target: bool = false


func setup(data: Dictionary, lane_z: float) -> void:
	_clear_rig()
	ally_name = String(data.get("name", ally_name))
	weapon_id = String(data.get("weapon_id", data.get("weapon", weapon_id)))
	if not GameData.WEAPONS.has(weapon_id):
		weapon_id = "pistol"
	accuracy = clampf(float(data.get("accuracy", accuracy)), 0.0, 1.0)
	fire_rate_mult = maxf(0.2, float(data.get("fire_rate_mult", 1.0)))
	stats = GameData.get_effective_weapon_stats(weapon_id, [])
	position = Vector3(GameData.ALLY_X, 0.0, clampf(lane_z, GameData.LANE_MIN_Z, GameData.LANE_MAX_Z))
	_build_sprite()
	_build_shadow()
	_build_grip()
	_build_muzzle_light()
	_cooldown = randf_range(0.4, 1.1)


func tick_ai(delta: float, zombies: Array) -> void:
	if not is_alive:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_flash = maxf(0.0, _flash - delta * 9.0)
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_bob += delta * 2.2
	var target := _pick_target(zombies)
	if target == null:
		_has_target = false
		_aim_dir = _aim_dir.lerp(Vector3.RIGHT, delta * 3.0).normalized()
	else:
		_has_target = true
		var origin := get_muzzle_pos()
		var aim := (target.get_head_world_pos() - origin).normalized()
		_aim_dir = _aim_dir.lerp(aim, clampf(delta * 8.0, 0.0, 1.0)).normalized()
		if _cooldown <= 0.0 and global_position.distance_to(target.global_position) <= MAX_RANGE:
			_fire_at(target)
	_apply_pose()
	_update_light()


func get_muzzle_pos() -> Vector3:
	var dir := _aim_dir if _has_target else Vector3.RIGHT
	return global_position + Vector3(0.0, EYE_HEIGHT, 0.0) + dir * MUZZLE_REACH


func _fire_at(target: Zombie) -> void:
	var origin := get_muzzle_pos()
	var target_pos := target.get_body_world_pos()
	var spread := deg_to_rad(lerpf(4.5, 0.6, accuracy))
	var aim := (target_pos - origin).normalized()
	aim = aim.rotated(Vector3.UP, randf_range(-spread, spread))
	aim = aim.rotated(Vector3.BACK, randf_range(-spread, spread))
	var hit_point := origin + aim * origin.distance_to(target_pos)
	_cooldown = 1.0 / maxf(0.2, float(stats.get("fire_rate", 2.0)) * fire_rate_mult)
	_flash = 1.0
	_recoil = 1.0
	var damage := float(stats.get("damage", 8.0))
	var is_headshot := target.check_hit(hit_point, 0.10) == "head"
	if is_headshot:
		damage *= float(stats.get("headshot_mult", 1.0))
	target.take_damage(damage, is_headshot, float(stats.get("world_knockback", 0.0)))
	fired.emit(origin, hit_point, weapon_id)


func _pick_target(zombies: Array) -> Zombie:
	var best: Zombie = null
	var best_dist := MAX_RANGE * 1.5
	for entry in zombies:
		if entry == null or not is_instance_valid(entry) or not (entry is Zombie):
			continue
		var zombie := entry as Zombie
		if not zombie.is_alive:
			continue
		var dist := global_position.distance_to(zombie.global_position)
		if dist < best_dist:
			best_dist = dist
			best = zombie
	return best


func _apply_pose() -> void:
	if _grip != null:
		_grip.basis = _basis_along_x(_aim_dir)
		_grip.position = Vector3(0.0, 1.24, 0.0) - _aim_dir * (_recoil * 0.05)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.flip_h = _aim_dir.x < -0.02
		_sprite.position.y = absf(sin(_bob)) * 0.015 - _recoil * 0.02
		_sprite.rotation.z = sin(_bob * 0.8) * 0.012


func _update_light() -> void:
	if _muzzle_light != null:
		_muzzle_light.light_energy = _flash * 5.0


func _build_sprite() -> void:
	var texture := _load_texture(SPRITE_PATH)
	if texture == null:
		push_warning("Ally: sprite not found at %s" % SPRITE_PATH)
		return
	var sprite := Sprite3D.new()
	sprite.name = "Body"
	sprite.texture = texture
	sprite.pixel_size = SPRITE_WORLD_HEIGHT / float(maxi(1, texture.get_height()))
	sprite.offset = Vector2(0.0, float(texture.get_height()) * 0.5)
	sprite.centered = true
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.double_sided = true
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	_sprite = sprite


func _build_shadow() -> void:
	var root := Node3D.new()
	root.name = "ContactShadow"
	root.position = Vector3(0.0, 0.02, 0.0)
	add_child(root)
	_add_disc(root, 0.50, Color(0.0, 0.0, 0.0, 0.26))
	_add_disc(root, 0.33, Color(0.0, 0.0, 0.0, 0.40))
	_shadow = root


func _build_grip() -> void:
	_grip = Node3D.new()
	_grip.name = "WeaponGrip"
	_grip.position = Vector3(0.0, 1.24, 0.0)
	add_child(_grip)
	var tint: Color = stats.get("color", Color(0.62, 0.64, 0.68))
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.72
	material.roughness = 0.42

	var receiver := BoxMesh.new()
	receiver.size = Vector3(0.46, 0.09, 0.11)
	var body := MeshInstance3D.new()
	body.mesh = receiver
	body.position = Vector3(0.26, 0.0, 0.0)
	body.material_override = material
	_grip.add_child(body)

	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.026
	barrel_mesh.bottom_radius = 0.026
	barrel_mesh.height = 0.32
	barrel_mesh.radial_segments = 8
	var barrel := MeshInstance3D.new()
	barrel.mesh = barrel_mesh
	barrel.position = Vector3(0.60, 0.0, 0.0)
	barrel.rotation.z = PI * 0.5
	barrel.material_override = material
	_grip.add_child(barrel)


func _build_muzzle_light() -> void:
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = Vector3(MUZZLE_REACH, 0.0, 0.0)
	_muzzle_light.light_color = Color(1.0, 0.74, 0.38)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 3.0
	_muzzle_light.omni_attenuation = 1.6
	_muzzle_light.shadow_enabled = false
	_grip.add_child(_muzzle_light)


func _add_disc(parent: Node3D, radius: float, color: Color) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.008
	disc.radial_segments = 24
	disc.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _basis_along_x(dir: Vector3) -> Basis:
	var x := dir.normalized()
	var up := Vector3.UP
	if absf(x.dot(up)) > 0.995:
		up = Vector3.BACK
	var y := (up - x * up.dot(x)).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _clear_rig() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sprite = null
	_shadow = null
	_grip = null
	_muzzle_light = null


func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var resource: Resource = ResourceLoader.load(path)
		if resource is Texture2D:
			return resource
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	if image.get_width() > 0 and image.get_height() > 0:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
