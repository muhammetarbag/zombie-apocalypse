class_name Player
extends Node3D

## 3D side-view survivor. The body is the shaded transparent Sprite3D cutout of
## the Gemini Neon player art with a soft contact shadow, a real SpotLight3D
## flashlight that follows the aim, and a glowing red laser cylinder when the
## Laser Sight attachment is installed.

signal weapon_fired(weapon_id: String, origin: Vector3, dir: Vector3, stats: Dictionary)
signal melee_swung(origin: Vector3, range_m: float, damage: float)
signal reload_started(duration: float)
signal reload_finished()
signal dry_fired()
signal weapon_swapped(slot_index: int, weapon_id: String)

const SPRITE_PATH := "res://assets/sprites/player.png"
const SPRITE_WORLD_HEIGHT := 1.85
const MOVE_SPEED := 3.2
const MOVE_ACCEL := 16.0
const MELEE_RANGE := 1.7
const MELEE_DAMAGE := 55.0
const MELEE_COOLDOWN := 0.55
const MUZZLE_HEIGHT := 1.30
const EYE_HEIGHT := 1.45
const AIM_FALLBACK := Vector3(6.0, 1.1, 0.0)

var weapon_id: String = "pistol"
var stats: Dictionary = {}
var mag: int = 0
var reserve: int = 0
var is_reloading: bool = false
var laser_active: bool = false
var input_enabled: bool = true
var aim_world_pos: Vector3 = AIM_FALLBACK
var slot_index: int = 0
var moving: bool = false

var _ready_built: bool = false
var _sprite: Sprite3D = null
var _shadow: Node3D = null
var _grip: Node3D = null
var _gun_body: MeshInstance3D = null
var _gun_barrel: MeshInstance3D = null
var _flashlight: SpotLight3D = null
var _laser_mesh: MeshInstance3D = null
var _laser_dot: MeshInstance3D = null
var _muzzle_light: OmniLight3D = null
var _muzzle_flash: MeshInstance3D = null
var _melee_flash: MeshInstance3D = null
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _reload_total: float = 0.0
var _melee_cd: float = 0.0
var _melee_vis: float = 0.0
var _flash_energy: float = 0.0
var _spread_heat: float = 0.0
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0
var _velocity_z: float = 0.0
var _kick: float = 0.0
var _suppressed: float = 0.0
var _attachments: Array[String] = []
var _trigger_held: bool = false


func setup() -> void:
	_clear_rig()
	position = Vector3(GameData.PLAYER_X, 0.0, 0.0)
	_build_sprite()
	_build_shadow()
	_build_flashlight()
	_build_laser()
	_build_grip()
	_build_muzzle()
	_build_melee_flash()
	_ready_built = true
	set_aim_world_pos(AIM_FALLBACK)
	refresh_weapon()


func refresh_weapon() -> void:
	var gs = _game_state()
	_attachments.clear()
	if gs != null:
		var active := String(gs.get_active_weapon_id())
		if GameData.WEAPONS.has(active):
			weapon_id = active
		if gs.equipped_slots is Array:
			slot_index = clampi(int(gs.active_slot), 0, maxi(0, gs.equipped_slots.size() - 1))
		var installed = gs.weapon_attachments.get(weapon_id, [])
		if installed is Array:
			for entry in installed:
				var att := String(entry)
				if GameData.ATTACHMENTS.has(att) and not _attachments.has(att):
					_attachments.append(att)
	elif not GameData.WEAPONS.has(weapon_id):
		weapon_id = String(GameData.WEAPON_ORDER[slot_index % GameData.WEAPON_ORDER.size()])

	stats = GameData.get_effective_weapon_stats(weapon_id, _attachments)
	if stats.is_empty():
		weapon_id = "pistol"
		stats = GameData.get_effective_weapon_stats(weapon_id, _attachments)

	if gs != null:
		mag = int(gs.weapon_mag.get(weapon_id, stats.get("mag_size", 0)))
		reserve = int(gs.weapon_reserve.get(weapon_id, stats.get("start_reserve", 0)))
	else:
		mag = int(stats.get("mag_size", 0))
		reserve = int(stats.get("start_reserve", 0))

	is_reloading = false
	_reload_left = 0.0
	_reload_total = 0.0
	_cooldown = 0.0
	_spread_heat = 0.0
	laser_active = _attachments.has("laser")
	_suppressed = 1.0 if _attachments.has("flash_hider") else 0.0

	_refresh_gun_look()
	_sync_state()


func set_aim_world_pos(world_pos: Vector3) -> void:
	aim_world_pos = world_pos


func try_fire() -> bool:
	if not _ready_built or is_reloading:
		return false
	if _cooldown > 0.0:
		return false
	if mag <= 0:
		_cooldown = 0.2
		dry_fired.emit()
		return false
	mag -= 1
	_cooldown = 1.0 / maxf(0.05, float(stats.get("fire_rate", 4.0)))
	_spread_heat = minf(1.0, _spread_heat + 0.22)
	_flash_energy = 1.0
	_kick = 1.0
	_sync_state()
	weapon_fired.emit(weapon_id, get_muzzle_pos(), get_aim_dir(), stats)
	return true


func start_reload() -> bool:
	if is_reloading:
		return false
	var mag_size := int(stats.get("mag_size", 0))
	if mag_size <= 0 or mag >= mag_size or reserve <= 0:
		return false
	is_reloading = true
	_reload_total = maxf(0.2, float(stats.get("reload_time", 1.2)))
	_reload_left = _reload_total
	reload_started.emit(_reload_total)
	return true


func cancel_reload() -> void:
	if not is_reloading:
		return
	is_reloading = false
	_reload_left = 0.0


func swap_weapon() -> void:
	var gs = _game_state()
	if gs != null and gs.equipped_slots is Array and gs.equipped_slots.size() > 1:
		var slots: Array = gs.equipped_slots
		var probe := clampi(int(gs.active_slot), 0, slots.size() - 1)
		for _i in slots.size():
			probe = (probe + 1) % slots.size()
			if not String(slots[probe]).is_empty():
				break
		gs.active_slot = probe
		slot_index = probe
		refresh_weapon()
		weapon_swapped.emit(slot_index, weapon_id)
		return
	var total: int = maxi(1, GameData.WEAPON_ORDER.size())
	slot_index = (slot_index + 1) % total
	weapon_id = String(GameData.WEAPON_ORDER[slot_index])
	refresh_weapon()
	weapon_swapped.emit(slot_index, weapon_id)


func try_melee() -> bool:
	if not _ready_built or _melee_cd > 0.0:
		return false
	_melee_cd = MELEE_COOLDOWN
	_melee_vis = 1.0
	var dir := get_aim_dir()
	var origin := get_muzzle_pos()
	if _melee_flash != null:
		_melee_flash.visible = true
		if is_inside_tree():
			_melee_flash.global_position = origin + dir * 0.45
			_melee_flash.global_basis = _basis_along_x(dir)
	melee_swung.emit(origin, MELEE_RANGE, MELEE_DAMAGE)
	return true


func get_muzzle_pos() -> Vector3:
	var flat := Vector3(aim_world_pos.x - global_position.x, 0.0, aim_world_pos.z - global_position.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.RIGHT
	flat = flat.normalized()
	return global_position + Vector3(0.0, MUZZLE_HEIGHT, 0.0) + flat * 0.55


func get_aim_dir() -> Vector3:
	var dir := aim_world_pos - get_muzzle_pos()
	if dir.length_squared() < 0.0001:
		return Vector3.RIGHT
	return dir.normalized()


func get_effective_spread_deg() -> float:
	var base := float(stats.get("spread_deg", 2.0))
	var heat := 1.0 + _spread_heat * 1.1
	var mobility := 1.35 if moving else 1.0
	return clampf(base * heat * mobility, 0.0, 24.0)


func get_reload_progress() -> float:
	if not is_reloading or _reload_total <= 0.0:
		return 0.0
	return clampf(1.0 - _reload_left / _reload_total, 0.0, 1.0)


func _process(delta: float) -> void:
	if not _ready_built:
		return
	_tick_timers(delta)
	if input_enabled:
		_tick_movement(delta)
		_tick_trigger()
	_tick_bob(delta)
	_update_aim_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not _ready_built:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_trigger_held = event.pressed
		if event.pressed:
			try_fire()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				start_reload()
			KEY_Q:
				swap_weapon()
			KEY_SPACE, KEY_F:
				try_melee()


func _tick_trigger() -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_trigger_held = false
		return
	if _trigger_held and not bool(stats.get("auto", false)):
		return
	_trigger_held = true
	try_fire()


func _tick_timers(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_spread_heat = maxf(0.0, _spread_heat - delta * 1.4)
	_flash_energy = maxf(0.0, _flash_energy - delta * 22.0)
	_melee_vis = maxf(0.0, _melee_vis - delta * 7.0)
	_kick = maxf(0.0, _kick - delta * 6.0)
	if _muzzle_light != null:
		_muzzle_light.light_energy = _flash_energy * (2.0 if _suppressed > 0.5 else 6.5)
	if _muzzle_flash != null:
		_muzzle_flash.visible = _flash_energy > 0.08
		var scale_mul := 0.35 if _suppressed > 0.5 else 1.0
		_muzzle_flash.scale = Vector3.ONE * (scale_mul * (0.6 + _flash_energy * 0.8))
	if _melee_flash != null:
		_melee_flash.visible = _melee_vis > 0.02
	if is_reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()


func _finish_reload() -> void:
	if not is_reloading:
		return
	is_reloading = false
	_reload_left = 0.0
	var mag_size := int(stats.get("mag_size", 0))
	var need := maxi(0, mag_size - mag)
	if need > 0:
		var take := mini(need, reserve)
		mag += take
		reserve -= take
	_sync_state()
	reload_finished.emit()


func _tick_movement(delta: float) -> void:
	var axis := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		axis -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		axis += 1.0
	_velocity_z = move_toward(_velocity_z, axis * MOVE_SPEED, MOVE_ACCEL * delta)
	position.z = clampf(position.z + _velocity_z * delta, GameData.LANE_MIN_Z, GameData.LANE_MAX_Z)
	moving = absf(_velocity_z) > 0.15


func _tick_bob(delta: float) -> void:
	var speed := absf(_velocity_z)
	if speed > 0.1:
		_bob_phase += delta * (7.0 + speed * 1.6)
		_bob_amount = move_toward(_bob_amount, 1.0, delta * 6.0)
	else:
		_bob_phase += delta * 1.6
		_bob_amount = move_toward(_bob_amount, 0.0, delta * 4.0)
	if _sprite != null and is_instance_valid(_sprite):
		var walk := absf(sin(_bob_phase)) * 0.05 * _bob_amount
		var idle := sin(_bob_phase * 0.8) * 0.012 * (1.0 - _bob_amount)
		_sprite.position.y = walk + idle - _kick * 0.03
		_sprite.rotation.z = sin(_bob_phase) * 0.035 * _bob_amount - _kick * 0.05
	if _shadow != null and is_instance_valid(_shadow):
		var shadow_scale := 1.0 - _bob_amount * 0.04 + _kick * 0.05
		_shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)


func _update_aim_visuals() -> void:
	if _grip == null:
		return
	var dir := get_aim_dir()
	_grip.basis = _basis_along_x(dir)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.flip_h = dir.x < -0.02
	if _flashlight != null:
		_flashlight.basis = _basis_facing(dir)
	_update_laser(dir)


func _update_laser(dir: Vector3) -> void:
	if _laser_mesh == null or _laser_dot == null:
		return
	var show := laser_active and not is_reloading
	_laser_mesh.visible = show
	_laser_dot.visible = show
	if not show:
		return
	if not is_inside_tree():
		return
	var start := get_muzzle_pos()
	var finish := aim_world_pos
	if start.distance_to(finish) < 0.5:
		finish = start + dir * 14.0
	var beam_dir := (finish - start).normalized()
	var length := clampf(start.distance_to(finish), 0.4, 22.0)
	var up := Vector3.UP
	if absf(beam_dir.dot(up)) > 0.995:
		up = Vector3.BACK
	var right := beam_dir.cross(up).normalized()
	var up2 := right.cross(beam_dir).normalized()
	var mid := start + beam_dir * (length * 0.5)
	_laser_mesh.global_transform = Transform3D(Basis(right, beam_dir * length, up2), mid)
	_laser_dot.global_position = start + beam_dir * length


func _build_sprite() -> void:
	var texture := _load_texture(SPRITE_PATH)
	if texture == null:
		push_warning("Player: sprite not found at %s" % SPRITE_PATH)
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
	_add_disc(root, 0.54, Color(0.0, 0.0, 0.0, 0.28))
	_add_disc(root, 0.36, Color(0.0, 0.0, 0.0, 0.42))
	_shadow = root


func _build_flashlight() -> void:
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	_flashlight.light_color = Color(1.0, 0.93, 0.80)
	_flashlight.light_energy = 3.4
	_flashlight.spot_range = 16.0
	_flashlight.spot_angle = 30.0
	_flashlight.spot_angle_attenuation = 1.4
	_flashlight.spot_attenuation = 1.1
	_flashlight.shadow_enabled = false
	add_child(_flashlight)


func _build_laser() -> void:
	var beam := CylinderMesh.new()
	beam.top_radius = 0.012
	beam.bottom_radius = 0.012
	beam.height = 1.0
	beam.radial_segments = 8
	beam.rings = 1
	_laser_mesh = MeshInstance3D.new()
	_laser_mesh.name = "LaserBeam"
	_laser_mesh.mesh = beam
	_laser_mesh.material_override = _make_emissive(Color(1.0, 0.16, 0.16), 5.0)
	_laser_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser_mesh.visible = false
	add_child(_laser_mesh)

	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 8
	dot.rings = 4
	_laser_dot = MeshInstance3D.new()
	_laser_dot.name = "LaserDot"
	_laser_dot.mesh = dot
	_laser_dot.material_override = _make_emissive(Color(1.0, 0.20, 0.20), 6.0)
	_laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser_dot.visible = false
	add_child(_laser_dot)


func _build_grip() -> void:
	_grip = Node3D.new()
	_grip.name = "WeaponGrip"
	_grip.position = Vector3(0.0, 1.28, 0.0)
	add_child(_grip)

	_gun_body = MeshInstance3D.new()
	_gun_body.name = "Receiver"
	_grip.add_child(_gun_body)

	_gun_barrel = MeshInstance3D.new()
	_gun_barrel.name = "Barrel"
	_gun_barrel.rotation.z = PI * 0.5
	_grip.add_child(_gun_barrel)


func _build_muzzle() -> void:
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = Vector3(0.86, 0.0, 0.0)
	_muzzle_light.light_color = Color(1.0, 0.72, 0.35)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 3.4
	_muzzle_light.omni_attenuation = 1.6
	_muzzle_light.shadow_enabled = false
	_grip.add_child(_muzzle_light)

	var flash := SphereMesh.new()
	flash.radius = 0.09
	flash.height = 0.18
	flash.radial_segments = 8
	flash.rings = 4
	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	_muzzle_flash.mesh = flash
	_muzzle_flash.material_override = _make_emissive(Color(1.0, 0.72, 0.30), 7.0)
	_muzzle_flash.position = Vector3(0.84, 0.0, 0.0)
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.visible = false
	_grip.add_child(_muzzle_flash)


func _build_melee_flash() -> void:
	var blade := BoxMesh.new()
	blade.size = Vector3(0.06, 0.10, 1.30)
	_melee_flash = MeshInstance3D.new()
	_melee_flash.name = "MeleeSlash"
	_melee_flash.mesh = blade
	_melee_flash.material_override = _make_emissive(Color(0.85, 0.95, 1.0), 3.5)
	_melee_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_melee_flash.visible = false
	add_child(_melee_flash)


func _refresh_gun_look() -> void:
	if _gun_body == null or _gun_barrel == null:
		return
	var tint: Color = stats.get("color", Color(0.6, 0.6, 0.65))
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.85
	material.roughness = 0.35
	_gun_body.material_override = material
	_gun_barrel.material_override = material

	var is_rocket := weapon_id == "rpg"
	var receiver := BoxMesh.new()
	receiver.size = Vector3(0.78, 0.14, 0.14) if is_rocket else Vector3(0.46, 0.10, 0.12)
	_gun_body.mesh = receiver
	_gun_body.position = Vector3(0.30 if is_rocket else 0.26, 0.0, 0.0)

	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.055 if is_rocket else 0.028
	barrel.bottom_radius = 0.055 if is_rocket else 0.028
	barrel.height = 0.52 if is_rocket else 0.34
	barrel.radial_segments = 10
	_gun_barrel.mesh = barrel
	_gun_barrel.position = Vector3(0.66 if is_rocket else 0.62, 0.0, 0.0)
	_gun_barrel.rotation.z = PI * 0.5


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


func _make_emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _basis_along_x(dir: Vector3) -> Basis:
	var x := dir.normalized()
	var up := Vector3.UP
	if absf(x.dot(up)) > 0.995:
		up = Vector3.BACK
	var y := (up - x * up.dot(x)).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _basis_facing(dir: Vector3) -> Basis:
	var d := dir.normalized()
	var up := Vector3.UP
	if absf(d.dot(up)) > 0.995:
		up = Vector3.BACK
	return Basis.looking_at(d, up)


func _sync_state() -> void:
	var gs = _game_state()
	if gs == null:
		return
	if gs.weapon_mag is Dictionary:
		gs.weapon_mag[weapon_id] = mag
	if gs.weapon_reserve is Dictionary:
		gs.weapon_reserve[weapon_id] = reserve


func _game_state():
	return get_node_or_null("/root/GameState")


func _clear_rig() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sprite = null
	_shadow = null
	_grip = null
	_gun_body = null
	_gun_barrel = null
	_flashlight = null
	_laser_mesh = null
	_laser_dot = null
	_muzzle_light = null
	_muzzle_flash = null
	_melee_flash = null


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
