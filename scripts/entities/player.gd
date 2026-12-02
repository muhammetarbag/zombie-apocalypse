class_name Player
extends Node3D

## 3D side-view survivor. The body is the rigged `char_player.glb` soldier
## (`Skeleton3D` + `AnimationPlayer`, feet on Y=0, facing +X) playing `Idle`,
## `Walk` and one-shot `Melee`, with real cast shadows. If the `.glb` is missing
## from the pack the old shaded `player_base.png` Sprite3D cutout is built
## instead, so the actor never disappears. Both bodies carry the real
## SpotLight3D flashlight that follows the aim and the active Blender GLB weapon
## mounted on a `WeaponPivot` at shoulder/hand height. The pivot swings smoothly
## toward the cursor, kicks back on every shot, and `get_muzzle_pos()` resolves
## the exact world-space barrel tip of the rotated model.

signal weapon_fired(weapon_id: String, origin: Vector3, dir: Vector3, stats: Dictionary)
signal melee_swung(origin: Vector3, range_m: float, damage: float)
signal reload_started(duration: float)
signal reload_finished()
signal dry_fired()
signal weapon_swapped(slot_index: int, weapon_id: String)

const SPRITE_PATH := "res://assets/sprites/player_base.png"
const SPRITE_FALLBACK_PATH := "res://assets/sprites/player.png"
const SPRITE_WALK_SHEET_PATH := "res://assets/sprites/anim/player_walk_sheet.png"
const SPRITE_WALK_FRAMES := 4
const WALK_ANIM_FPS := 9.0
const SPRITE_WORLD_HEIGHT := 1.85

## Rigged 3D survivor. Probed with `ResourceLoader.exists()` before every load so
## a `.glb` missing from the WebGL2 `.pck` degrades to the sprite instead of
## aborting the scene.
const CHAR_MODEL_PATH := "res://assets/models/chars/char_player.glb"
const CHAR_ANIM_LIB := "char_anims"
const CHAR_ANIM_IDLE := "Idle"
const CHAR_ANIM_WALK := "Walk"
const CHAR_ANIM_RUN := "Run"
const CHAR_ANIM_MELEE := "Melee"
## Upper-body twist toward the aim direction: 18 degrees in radians.
const CHAR_YAW_LIMIT := 0.3141592653589793
const CHAR_YAW_TURN := 9.0
const CHAR_MELEE_BLEND := 0.08
const CHAR_STATE_BLEND := 0.16

const WEAPON_MODEL_PATTERN := "res://assets/models/wpn_%s.glb"
const WEAPON_MODEL_SCALE := 1.22
const WEAPON_PIVOT_POS := Vector3(0.24, 1.28, 0.16)
const WEAPON_TURN_SPEED := 13.0
const RECOIL_PUSH := 0.055
const RECOIL_TILT_DEG := 5.5
const MOVE_SPEED := 3.2
const MOVE_ACCEL := 16.0
const MELEE_RANGE := 1.7
const MELEE_DAMAGE := 55.0
const MELEE_COOLDOWN := 0.55
const MUZZLE_HEIGHT := 1.28
const EYE_HEIGHT := 1.45
const AIM_FALLBACK := Vector3(6.0, 1.1, 0.0)
const AIM_LINE_RANGE := 18.0

## Shoulder sockets on the survivor's torso. +Z is the near side (camera side),
## so the right arm reads in front of the sprite and the left arm behind it.
const SHOULDER_RIGHT := Vector3(-0.02, 1.47, 0.19)
const SHOULDER_LEFT := Vector3(-0.02, 1.46, 0.03)
const ARM_UPPER_RADIUS := 0.055
const ARM_FORE_RADIUS := 0.045
const ARM_JACKET_COLOR := Color(0.135, 0.145, 0.165)
const ARM_GLOVE_COLOR := Color(0.052, 0.055, 0.062)
const ELBOW_DROP := 0.085
const ELBOW_OUT := 0.030

## Per-weapon two-handed stance. `pivot_pos` is where the weapon rides on the
## body, `right_hand` / `left_hand` are the real grip points in weapon-local
## space (+X muzzle, +Y up, +Z camera side) that the gloved hands snap onto
## every frame, so the model is never left floating in front of the player.
const WEAPON_POSES: Dictionary = {
	"pistol": {
		"pivot_pos": Vector3(0.06, 1.38, 0.14),
		"right_hand": Vector3(-0.085, -0.045, 0.018),
		"left_hand": Vector3(-0.045, -0.062, -0.034),
		"pump": false,
	},
	"shotgun": {
		"pivot_pos": Vector3(0.02, 1.39, 0.14),
		"right_hand": Vector3(-0.150, -0.045, 0.018),
		"left_hand": Vector3(0.300, -0.045, -0.032),
		"pump": true,
		"pump_slide": 0.115,
	},
	"smg": {
		"pivot_pos": Vector3(0.05, 1.35, 0.13),
		"right_hand": Vector3(-0.115, -0.045, 0.018),
		"left_hand": Vector3(0.175, -0.052, -0.030),
		"pump": false,
	},
	"rifle": {
		"pivot_pos": Vector3(0.00, 1.40, 0.14),
		"right_hand": Vector3(-0.160, -0.045, 0.018),
		"left_hand": Vector3(0.400, -0.035, -0.034),
		"pump": false,
	},
	"assault_rifle": {
		"pivot_pos": Vector3(0.01, 1.39, 0.14),
		"right_hand": Vector3(-0.140, -0.045, 0.018),
		"left_hand": Vector3(0.320, -0.042, -0.032),
		"pump": false,
	},
	# Launcher hoisted on top of the right shoulder, tube level, exhaust behind.
	"rpg": {
		"pivot_pos": Vector3(-0.06, 1.62, 0.16),
		"right_hand": Vector3(-0.100, -0.130, 0.020),
		"left_hand": Vector3(0.320, -0.120, -0.020),
		"pump": false,
	},
}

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
var _char_root: Node3D = null
var _char_anim: AnimationPlayer = null
var _char_skeleton: Skeleton3D = null
var _bone_arm_r: int = -1
var _bone_fore_r: int = -1
var _bone_arm_l: int = -1
var _bone_fore_l: int = -1
var _char_state: String = ""
var _char_yaw: float = 0.0
var _char_melee_timer: float = 0.0
var _shadow: Node3D = null
var _weapon_pivot: Node3D = null
var _weapon_model: Node3D = null
var _arms_root: Node3D = null
var _arm_upper_right: MeshInstance3D = null
var _arm_fore_right: MeshInstance3D = null
var _glove_right: MeshInstance3D = null
var _arm_upper_left: MeshInstance3D = null
var _arm_fore_left: MeshInstance3D = null
var _glove_left: MeshInstance3D = null
var _pump: float = 0.0
var _muzzle_length: float = 0.42
var _flashlight: SpotLight3D = null
var _aim_line: MeshInstance3D = null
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
var _using_walk_sheet: bool = false
var _walk_anim_t: float = 0.0
var _velocity_z: float = 0.0
var _kick: float = 0.0
var _suppressed: float = 0.0
var _attachments: Array[String] = []
var _trigger_held: bool = false


func setup() -> void:
	_clear_rig()
	position = Vector3(GameData.PLAYER_X, 0.0, 0.0)
	_build_body()
	_build_shadow()
	_build_flashlight()
	_build_aim_line()
	_build_laser()
	_build_weapon_pivot()
	_build_arms()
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

	# Route through GameState so survivor skills (marksmanship spread/headshot,
	# fast hands reload) and installed attachments are live in combat.
	if gs != null:
		stats = gs.get_weapon_stats(weapon_id)
		if stats.is_empty():
			stats = GameData.get_effective_weapon_stats(weapon_id, _attachments)
	else:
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

	_refresh_weapon_model()
	_tick_arms()
	_sync_state()


func set_aim_world_pos(world_pos: Vector3) -> void:
	aim_world_pos = world_pos


func get_active_weapon_model_path() -> String:
	return WEAPON_MODEL_PATTERN % weapon_id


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
	if bool(_weapon_pose().get("pump", false)):
		_pump = 1.0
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
	if gs != null and gs.equipped_slots is Array:
		var slots: Array = gs.equipped_slots
		if slots.size() <= 1:
			return
		var filled := 0
		for entry in slots:
			if not String(entry).is_empty():
				filled += 1
		if filled <= 1:
			return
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
	if gs != null:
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
	_play_char_melee()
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
	if _weapon_pivot == null or not is_instance_valid(_weapon_pivot):
		var flat_fallback := Vector3(aim_world_pos.x - global_position.x, 0.0, aim_world_pos.z - global_position.z)
		if flat_fallback.length_squared() < 0.0001:
			flat_fallback = Vector3.RIGHT
		return global_position + Vector3(0.0, MUZZLE_HEIGHT, 0.0) + flat_fallback.normalized() * 0.55
	var local := Vector3(_muzzle_length, 0.0, 0.0)
	if _weapon_model != null and is_instance_valid(_weapon_model):
		local += _weapon_model.position
	return _weapon_pivot.global_transform * local


func get_aim_dir() -> Vector3:
	var origin := global_position + WEAPON_PIVOT_POS
	if _weapon_pivot != null and is_instance_valid(_weapon_pivot):
		origin = _weapon_pivot.global_position
	var dir := aim_world_pos - origin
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
	_tick_weapon_pivot(delta)
	_tick_arms()
	_tick_character(delta)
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
	_pump = maxf(0.0, _pump - delta * 3.6)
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
		if _using_walk_sheet:
			if moving:
				_walk_anim_t = fmod(_walk_anim_t + delta * WALK_ANIM_FPS, float(SPRITE_WALK_FRAMES))
				_sprite.frame = int(_walk_anim_t) % SPRITE_WALK_FRAMES
			else:
				_walk_anim_t = 0.0
				_sprite.frame = 0
	if _shadow != null and is_instance_valid(_shadow):
		var shadow_scale := 1.0 - _bob_amount * 0.04 + _kick * 0.05
		_shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)


func _tick_weapon_pivot(delta: float) -> void:
	if _weapon_pivot == null or not is_instance_valid(_weapon_pivot):
		return
	var dir := get_aim_dir()
	var target := _basis_along_x(dir)
	if _kick > 0.001:
		target = target * Basis(Vector3.BACK, deg_to_rad(RECOIL_TILT_DEG * _kick))
	var current := _weapon_pivot.basis.orthonormalized()
	var weight := clampf(delta * WEAPON_TURN_SPEED, 0.0, 1.0)
	var blended := Quaternion(current).slerp(Quaternion(target), weight)
	_weapon_pivot.basis = Basis(blended).orthonormalized()
	if _weapon_model != null and is_instance_valid(_weapon_model):
		_weapon_model.position = Vector3(-RECOIL_PUSH * _kick, 0.0, 0.0)
	var tip := _muzzle_length + 0.02
	if _muzzle_light != null:
		_muzzle_light.position = Vector3(tip, -0.01, 0.0)
	if _muzzle_flash != null:
		_muzzle_flash.position = Vector3(tip, 0.0, 0.0)


func _update_aim_visuals() -> void:
	var dir := get_aim_dir()
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.flip_h = dir.x < -0.02
	if _flashlight != null:
		_flashlight.basis = _basis_facing(dir)
	_update_aim_line(dir)
	_update_laser(dir)


func _aim_line_end(dir: Vector3) -> Vector3:
	var start := get_muzzle_pos()
	var span := start.distance_to(aim_world_pos)
	var reach := clampf(span + 4.0, 7.0, AIM_LINE_RANGE)
	var finish := start + dir * reach
	finish.y = maxf(finish.y, 0.06)
	return finish


func _update_aim_line(dir: Vector3) -> void:
	if _aim_line == null or not is_instance_valid(_aim_line):
		return
	var show := not is_reloading and dir.length_squared() > 0.01
	_aim_line.visible = show
	if not show:
		return
	_place_beam(_aim_line, get_muzzle_pos(), _aim_line_end(dir))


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
	var finish := _aim_line_end(dir)
	_place_beam(_laser_mesh, start, finish)
	_laser_dot.global_position = finish


func _place_beam(node: MeshInstance3D, start: Vector3, finish: Vector3) -> void:
	if node == null or not is_instance_valid(node):
		return
	var delta := finish - start
	var length := delta.length()
	if length < 0.05:
		node.visible = false
		return
	var beam_dir := delta / length
	var up := Vector3.UP
	if absf(beam_dir.dot(up)) > 0.995:
		up = Vector3.BACK
	var right := beam_dir.cross(up).normalized()
	var up2 := right.cross(beam_dir).normalized()
	var mid := start + beam_dir * (length * 0.5)
	node.global_transform = Transform3D(Basis(right, beam_dir * length, up2), mid)


## Body build order: the rigged 3D soldier first, the legacy cutout only when the
## `.glb` is absent from the pack (WebGL2 builds ship a `.pck`, so the probe has
## to happen through `ResourceLoader.exists`).
func _build_body() -> void:
	if _build_character():
		return
	_build_sprite()


func _build_character() -> bool:
	var scene := _load_model_scene(CHAR_MODEL_PATH)
	if scene == null:
		push_warning("Player: %s missing, falling back to Sprite3D body" % CHAR_MODEL_PATH)
		return false
	var instance: Node = scene.instantiate()
	if not (instance is Node3D):
		push_warning("Player: %s root is not a Node3D" % CHAR_MODEL_PATH)
		if instance != null:
			instance.free()
		return false
	var root := instance as Node3D
	root.name = "CharacterRoot"
	root.position = Vector3.ZERO
	root.rotation = Vector3.ZERO
	add_child(root)
	_char_root = root
	_char_yaw = 0.0
	_enable_character_shadows(root)
	_char_skeleton = _find_skeleton(root)
	_bone_arm_r = _char_skeleton.find_bone("mixamorig_RightArm") if _char_skeleton != null else -1
	_bone_fore_r = _char_skeleton.find_bone("mixamorig_RightForeArm") if _char_skeleton != null else -1
	_bone_arm_l = _char_skeleton.find_bone("mixamorig_LeftArm") if _char_skeleton != null else -1
	_bone_fore_l = _char_skeleton.find_bone("mixamorig_LeftForeArm") if _char_skeleton != null else -1
	_char_anim = _find_animation_player(root)
	if _char_anim == null:
		push_warning("Player: %s has no AnimationPlayer" % CHAR_MODEL_PATH)
	else:
		_char_anim.playback_default_blend_time = CHAR_STATE_BLEND
		# Pre-mint the looped locomotion clips and the one-shot melee swing so the
		# first input already plays the right clip without a hitch.
		_char_anim_key(CHAR_ANIM_IDLE, true)
		_char_anim_key(CHAR_ANIM_WALK, true)
		_char_anim_key(CHAR_ANIM_RUN, true)
		_char_anim_key(CHAR_ANIM_MELEE, false)
	_char_state = ""
	_char_melee_timer = 0.0
	_play_char_state(CHAR_ANIM_IDLE, 1.0)
	return true


func _enable_character_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for surf in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(surf)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * Color(0.88, 0.90, 0.94)
					dup.roughness = maxf(dup.roughness, 0.52)
					mi.set_surface_override_material(surf, dup)
	for child in node.get_children():
		_enable_character_shadows(child)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _strip_arm_tracks(anim: Animation) -> void:
	for idx in range(anim.get_track_count() - 1, -1, -1):
		var path_str := String(anim.track_get_path(idx))
		if path_str.contains("Arm") or path_str.contains("Hand") or path_str.contains("Shoulder"):
			anim.remove_track(idx)


func _pose_character_arm_bones() -> void:
	if _char_skeleton == null or not is_instance_valid(_char_skeleton):
		return
	# Raise the Soldier's own armored 3D arms to grip the active weapon cleanly.
	var r_arm := Vector3(1.18, 0.0, -0.32)
	var r_fore := Vector3(0.0, 0.0, 0.38)
	var l_arm := Vector3(1.12, 0.0, 0.42)
	var l_fore := Vector3(0.0, 0.0, -0.45)
	match weapon_id:
		"pistol":
			r_arm = Vector3(1.32, 0.0, -0.18)
			r_fore = Vector3(0.0, 0.0, 0.14)
			l_arm = Vector3(1.26, 0.0, 0.34)
			l_fore = Vector3(0.0, 0.0, -0.28)
		"rpg":
			# Hoisted high onto the right shoulder for authentic RPG stance.
			r_arm = Vector3(1.92, 0.0, -0.28)
			r_fore = Vector3(0.0, 0.0, 0.92)
			l_arm = Vector3(1.62, 0.0, 0.42)
			l_fore = Vector3(0.0, 0.0, -0.78)
		"shotgun", "rifle", "assault_rifle":
			r_arm = Vector3(1.20, 0.0, -0.30)
			r_fore = Vector3(0.0, 0.0, 0.48)
			l_arm = Vector3(1.18, 0.0, 0.48)
			l_fore = Vector3(0.0, 0.0, -0.42)
		"smg":
			r_arm = Vector3(1.15, 0.0, -0.26)
			r_fore = Vector3(0.0, 0.0, 0.56)
			l_arm = Vector3(1.12, 0.0, 0.46)
			l_fore = Vector3(0.0, 0.0, -0.58)
	if _bone_arm_r >= 0:
		_char_skeleton.set_bone_pose_rotation(_bone_arm_r, Quaternion.from_euler(r_arm))
	if _bone_fore_r >= 0:
		_char_skeleton.set_bone_pose_rotation(_bone_fore_r, Quaternion.from_euler(r_fore))
	if _bone_arm_l >= 0:
		_char_skeleton.set_bone_pose_rotation(_bone_arm_l, Quaternion.from_euler(l_arm))
	if _bone_fore_l >= 0:
		_char_skeleton.set_bone_pose_rotation(_bone_fore_l, Quaternion.from_euler(l_fore))


## The imported glTF animations are shared resources, so looping has to be set on
## a per-instance duplicate inside our own library instead of mutating the pack.
func _char_anim_key(anim_name: String, loop: bool) -> String:
	if _char_anim == null or not is_instance_valid(_char_anim):
		return ""
	if not _char_anim.has_animation(anim_name):
		return ""
	if not _char_anim.has_animation_library(CHAR_ANIM_LIB):
		_char_anim.add_animation_library(CHAR_ANIM_LIB, AnimationLibrary.new())
	var library := _char_anim.get_animation_library(CHAR_ANIM_LIB)
	if library == null:
		return ""
	if not library.has_animation(anim_name):
		var source := _char_anim.get_animation(anim_name)
		if source == null:
			return ""
		var copy: Animation = source.duplicate()
		copy.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		if loop:
			_strip_arm_tracks(copy)
		library.add_animation(anim_name, copy)
	var key := CHAR_ANIM_LIB + "/" + anim_name
	if not _char_anim.has_animation(key):
		return ""
	return key


func _play_char_state(anim_name: String, speed_scale: float = 1.0) -> void:
	var key := _char_anim_key(anim_name, true)
	if key.is_empty():
		return
	if _char_state == key and _char_anim.is_playing():
		_char_anim.speed_scale = speed_scale
		return
	_char_state = key
	_char_anim.speed_scale = speed_scale
	_char_anim.play(key, CHAR_STATE_BLEND)


func _play_char_melee() -> void:
	var key := _char_anim_key(CHAR_ANIM_MELEE, false)
	if key.is_empty():
		return
	var anim := _char_anim.get_animation(key)
	_char_state = key
	_char_anim.speed_scale = 1.0
	_char_anim.play(key, CHAR_MELEE_BLEND)
	_char_melee_timer = anim.length if anim != null else 0.45


## Turns the soldier toward the aim line: the model faces +X, so going right is
## yaw 0 and going left is a full 180-degree flip, with the upper body leaning up
## to 18 degrees off that facing toward the cursor.
func _tick_character(delta: float) -> void:
	if _char_root == null or not is_instance_valid(_char_root):
		return
	var dir := get_aim_dir()
	var target := _character_yaw_for(dir)
	_char_yaw = lerp_angle(_char_yaw, target, clampf(delta * CHAR_YAW_TURN, 0.0, 1.0))
	_char_root.rotation = Vector3(0.0, _char_yaw, 0.0)
	_char_melee_timer = maxf(0.0, _char_melee_timer - delta)
	if _char_anim == null or not is_instance_valid(_char_anim):
		return
	if _char_melee_timer > 0.0:
		return
	if moving:
		_play_char_state(CHAR_ANIM_WALK, clampf(0.85 + absf(_velocity_z) * 0.14, 0.85, 1.55))
	else:
		_play_char_state(CHAR_ANIM_IDLE, 1.0)
	_pose_character_arm_bones()


func _character_yaw_for(dir: Vector3) -> float:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return _char_yaw
	var yaw := atan2(-flat.z, flat.x)
	var facing := 0.0
	if absf(angle_difference(0.0, yaw)) > PI * 0.5:
		facing = PI
	var lean := clampf(angle_difference(facing, yaw), -CHAR_YAW_LIMIT, CHAR_YAW_LIMIT)
	return facing + lean


func _build_sprite() -> void:
	var sheet := _load_texture(SPRITE_WALK_SHEET_PATH)
	_using_walk_sheet = sheet != null
	var texture := sheet
	if texture == null:
		texture = _load_texture(SPRITE_PATH)
		if texture != null:
			push_warning("Player: %s missing, falling back to %s" % [SPRITE_WALK_SHEET_PATH, SPRITE_PATH])
	if texture == null:
		texture = _load_texture(SPRITE_FALLBACK_PATH)
		if texture != null:
			push_warning("Player: %s missing, falling back to %s" % [SPRITE_PATH, SPRITE_FALLBACK_PATH])
	if texture == null:
		push_warning("Player: no player sprite found")
		return
	var sprite := Sprite3D.new()
	sprite.name = "Body"
	sprite.texture = texture
	sprite.hframes = SPRITE_WALK_FRAMES if _using_walk_sheet else 1
	sprite.vframes = 1
	sprite.frame = 0
	sprite.pixel_size = SPRITE_WORLD_HEIGHT / float(maxi(1, texture.get_height()))
	sprite.offset = Vector2(0.0, float(texture.get_height()) * 0.5)
	sprite.centered = true
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.double_sided = true
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	_sprite = sprite
	_walk_anim_t = 0.0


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


func _build_aim_line() -> void:
	var beam := CylinderMesh.new()
	beam.top_radius = 0.006
	beam.bottom_radius = 0.006
	beam.height = 1.0
	beam.radial_segments = 6
	beam.rings = 1
	_aim_line = MeshInstance3D.new()
	_aim_line.name = "TacticalAimLine"
	_aim_line.mesh = beam
	_aim_line.material_override = _make_aim_line_material()
	_aim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim_line.visible = false
	add_child(_aim_line)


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


func _build_weapon_pivot() -> void:
	_weapon_pivot = Node3D.new()
	_weapon_pivot.name = "WeaponPivot"
	_weapon_pivot.position = WEAPON_PIVOT_POS
	add_child(_weapon_pivot)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = Vector3(_muzzle_length + 0.02, -0.01, 0.0)
	_muzzle_light.light_color = Color(1.0, 0.72, 0.35)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 3.4
	_muzzle_light.omni_attenuation = 1.6
	_muzzle_light.shadow_enabled = false
	_weapon_pivot.add_child(_muzzle_light)

	var flash := SphereMesh.new()
	flash.radius = 0.09
	flash.height = 0.18
	flash.radial_segments = 8
	flash.rings = 4
	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	_muzzle_flash.mesh = flash
	_muzzle_flash.material_override = _make_emissive(Color(1.0, 0.72, 0.30), 7.0)
	_muzzle_flash.position = Vector3(_muzzle_length + 0.02, 0.0, 0.0)
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.visible = false
	_weapon_pivot.add_child(_muzzle_flash)


## Articulated tactical arms: jacket-fabric upper arms and forearms plus matte
## black gloves, all rebuilt onto `_arms_root` and aimed at the weapon's real
## grip points every frame.
func _build_arms() -> void:
	_arms_root = Node3D.new()
	_arms_root.name = "ArmsRoot"
	# Only show procedural fallback arms when the rigged 3D Soldier isn't present.
	_arms_root.visible = (_char_root == null)
	add_child(_arms_root)

	var jacket := StandardMaterial3D.new()
	jacket.albedo_color = ARM_JACKET_COLOR
	jacket.roughness = 0.92
	jacket.metallic = 0.0
	jacket.rim_enabled = true
	jacket.rim = 0.42
	jacket.rim_tint = 0.72
	var glove := StandardMaterial3D.new()
	glove.albedo_color = ARM_GLOVE_COLOR
	glove.roughness = 0.68
	glove.metallic = 0.08
	glove.rim_enabled = true
	glove.rim = 0.30
	glove.rim_tint = 0.55

	_arm_upper_right = _make_limb("UpperArmR", ARM_UPPER_RADIUS, ARM_UPPER_RADIUS * 0.86, jacket)
	_arm_fore_right = _make_limb("ForearmR", ARM_FORE_RADIUS, ARM_FORE_RADIUS * 0.82, jacket)
	_glove_right = _make_glove("GloveR", glove)
	_arm_upper_left = _make_limb("UpperArmL", ARM_UPPER_RADIUS, ARM_UPPER_RADIUS * 0.86, jacket)
	_arm_fore_left = _make_limb("ForearmL", ARM_FORE_RADIUS, ARM_FORE_RADIUS * 0.82, jacket)
	_glove_left = _make_glove("GloveL", glove)


func _make_limb(node_name: String, top_radius: float, bottom_radius: float,
		material: Material) -> MeshInstance3D:
	var limb := MeshInstance3D.new()
	limb.name = node_name
	var tube := CylinderMesh.new()
	tube.top_radius = top_radius
	tube.bottom_radius = bottom_radius
	tube.height = 1.0
	tube.radial_segments = 10
	tube.rings = 1
	limb.mesh = tube
	limb.material_override = material
	limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arms_root.add_child(limb)
	return limb


func _make_glove(node_name: String, material: Material) -> MeshInstance3D:
	var hand := MeshInstance3D.new()
	hand.name = node_name
	var box := BoxMesh.new()
	box.size = Vector3(0.115, 0.095, 0.090)
	hand.mesh = box
	hand.material_override = material
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arms_root.add_child(hand)
	return hand


func _weapon_pose() -> Dictionary:
	var entry: Variant = WEAPON_POSES.get(weapon_id, null)
	if entry is Dictionary:
		return entry
	return WEAPON_POSES["pistol"]


## Runs after `_tick_weapon_pivot`, so the hands inherit the recoil kick and the
## pump slide instead of lagging behind the model.
func _tick_arms() -> void:
	if _arms_root == null or _weapon_pivot == null or not is_instance_valid(_weapon_pivot):
		return
	var pose := _weapon_pose()
	var pump_slide := 0.0
	if bool(pose.get("pump", false)) and _pump > 0.0:
		pump_slide = float(pose.get("pump_slide", 0.11)) * _pump
	var recoil_offset: Vector3 = _weapon_model.position if (_weapon_model != null and is_instance_valid(_weapon_model)) else Vector3.ZERO
	var right_local: Vector3 = pose.get("right_hand", Vector3(-0.085, -0.045, 0.018)) + recoil_offset
	var left_local: Vector3 = pose.get("left_hand", Vector3(0.300, -0.045, -0.032)) + recoil_offset
	left_local.x -= pump_slide
	var aim_xform := _weapon_pivot.transform
	_pose_arm(_arm_upper_right, _arm_fore_right, _glove_right, SHOULDER_RIGHT,
		aim_xform * right_local, ELBOW_OUT)
	_pose_arm(_arm_upper_left, _arm_fore_left, _glove_left, SHOULDER_LEFT,
		aim_xform * left_local, -ELBOW_OUT)


func _pose_arm(upper: MeshInstance3D, fore: MeshInstance3D, glove: MeshInstance3D,
		shoulder: Vector3, hand: Vector3, elbow_out: float) -> void:
	if upper == null or fore == null or glove == null:
		return
	var elbow := shoulder.lerp(hand, 0.5)
	elbow.y -= ELBOW_DROP
	elbow.z += elbow_out
	_place_limb(upper, shoulder, elbow)
	_place_limb(fore, elbow, hand)
	var wrist := hand - elbow
	if wrist.length_squared() < 0.000001:
		wrist = Vector3.RIGHT
	glove.visible = true
	glove.transform = Transform3D(_basis_along_x(wrist), hand)


func _place_limb(limb: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	if limb == null:
		return
	var span := to - from
	var length := span.length()
	if length < 0.004:
		limb.visible = false
		return
	limb.visible = true
	var dir := span / length
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.985:
		up = Vector3.BACK
	var side := dir.cross(up).normalized()
	var up2 := side.cross(dir).normalized()
	limb.transform = Transform3D(Basis(side, dir * length, up2), (from + to) * 0.5)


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


func _refresh_weapon_model() -> void:
	if _weapon_pivot == null or not is_instance_valid(_weapon_pivot):
		return
	_clear_weapon_model()
	_weapon_pivot.position = _weapon_pose().get("pivot_pos", WEAPON_PIVOT_POS)
	_muzzle_length = maxf(0.18, float(stats.get("muzzle_length", 0.42)))

	var scene := _load_model_scene(get_active_weapon_model_path())
	if scene != null:
		_muzzle_length *= WEAPON_MODEL_SCALE
		var instance := scene.instantiate()
		if instance is Node3D:
			_weapon_model = instance as Node3D
			_weapon_model.scale = Vector3.ONE * WEAPON_MODEL_SCALE
		else:
			instance.free()
	if _weapon_model == null:
		_weapon_model = _build_fallback_weapon()
	_weapon_model.name = "WeaponModel"
	_weapon_model.position = Vector3.ZERO
	_weapon_pivot.add_child(_weapon_model)

	if _muzzle_light != null:
		_muzzle_light.position = Vector3(_muzzle_length + 0.02, -0.01, 0.0)
	if _muzzle_flash != null:
		_muzzle_flash.position = Vector3(_muzzle_length + 0.02, 0.0, 0.0)
	if _weapon_pivot.is_inside_tree():
		_weapon_pivot.basis = _basis_along_x(get_aim_dir())


func _build_fallback_weapon() -> Node3D:
	var root := Node3D.new()
	root.name = "FallbackWeapon"
	var is_rocket := weapon_id == "rpg"
	var material := StandardMaterial3D.new()
	material.albedo_color = stats.get("color", Color(0.62, 0.64, 0.68))
	material.metallic = 0.78
	material.roughness = 0.38

	var length := _muzzle_length
	var receiver_len := clampf(length * 0.48, 0.16, 0.66)
	var barrel_len := maxf(0.08, length - receiver_len)

	var receiver := MeshInstance3D.new()
	receiver.name = "Receiver"
	var box := BoxMesh.new()
	box.size = Vector3(receiver_len, 0.17 if is_rocket else 0.12, 0.16 if is_rocket else 0.11)
	receiver.mesh = box
	receiver.position = Vector3(receiver_len * 0.5, 0.0, 0.0)
	receiver.material_override = material
	root.add_child(receiver)

	var barrel := MeshInstance3D.new()
	barrel.name = "Barrel"
	var tube := CylinderMesh.new()
	var radius := 0.058 if is_rocket else 0.026
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = barrel_len
	tube.radial_segments = 10
	barrel.mesh = tube
	barrel.rotation.z = PI * 0.5
	barrel.position = Vector3(receiver_len + barrel_len * 0.5, 0.0, 0.0)
	barrel.material_override = material
	root.add_child(barrel)

	var grip := MeshInstance3D.new()
	grip.name = "Grip"
	var grip_box := BoxMesh.new()
	grip_box.size = Vector3(0.09, 0.18, 0.09)
	grip.mesh = grip_box
	grip.position = Vector3(0.02, -0.13, 0.0)
	grip.material_override = material
	root.add_child(grip)
	return root


func _clear_weapon_model() -> void:
	if _weapon_model != null and is_instance_valid(_weapon_model):
		if _weapon_model.get_parent() != null:
			_weapon_model.get_parent().remove_child(_weapon_model)
		_weapon_model.queue_free()
	_weapon_model = null


func _load_model_scene(path: String) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var resource: Resource = ResourceLoader.load(path)
	if resource is PackedScene:
		return resource as PackedScene
	return null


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


func _make_aim_line_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.92, 1.0, 0.16)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(0.55, 0.85, 1.0)
	material.emission_energy_multiplier = 0.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	_char_root = null
	_char_anim = null
	_char_state = ""
	_char_yaw = 0.0
	_char_melee_timer = 0.0
	_shadow = null
	_weapon_pivot = null
	_weapon_model = null
	_arms_root = null
	_arm_upper_right = null
	_arm_fore_right = null
	_glove_right = null
	_arm_upper_left = null
	_arm_fore_left = null
	_glove_left = null
	_flashlight = null
	_aim_line = null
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
