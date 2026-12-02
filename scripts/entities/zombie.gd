class_name Zombie
extends Node3D

## 3D zombie. The body is the rigged `zombie_<type>.glb` (`Skeleton3D` +
## `AnimationPlayer`, feet on Y=0, modeled facing +X so the actor yaws it by PI
## to face the barricade on -X). Locomotion plays `Walk` (or `Run` for the
## runner) speed-matched to its actual m/s, the lunge plays `Attack`, damage
## plays `Hit` with a red/white material flash on per-instance duplicated
## materials, and death plays `Death` once and holds the crumpled body ~0.75s
## before removal. Casts real shadows. If the `.glb` is missing from the pack the
## old Gemini Neon cutout sheet drives the actor instead, so nothing disappears.
## The hit spheres (`get_head_world_pos`, `get_body_world_pos`, `check_hit`) are
## untouched math on top of the same `world_height`/`world_radius` stats.

signal died(zombie: Zombie, was_headshot: bool, scrap_reward: int)
signal spit_projectile(origin: Vector3, target_pos: Vector3, damage: float, speed: float)
signal exploded(pos: Vector3, radius: float, damage: float, source_zombie: Zombie)
signal attacked(zombie: Zombie, hit_z: float)

const HEALTH_BAR_WIDTH := 0.92
const BAR_OFFSET_Y := 0.24
const DEATH_TIME := 0.9

## The horde owns the full road now, not a narrow centre lane.
const ROAD_MIN_Z := -4.6
const ROAD_MAX_Z := 4.6
const TARGET_Z_MIN := -2.85
const TARGET_Z_MAX := 2.85
const SWAY_SPAN := 3.0
const SWAY_AMPLITUDE := 0.38
## Slight lift + cool bias so the cutout separates from the wet asphalt.
const RIM_TINT := Color(1.07, 1.09, 1.13)

const ANIM_SHEET_PATTERN := "res://assets/sprites/anim/zombie_%s_sheet.png"
const ANIM_SHEET_FRAMES := 8
const ANIM_WALK_FRAMES := 6
const ANIM_ATTACK_START := 6
const ANIM_ATTACK_SWITCH := 0.62
const ANIM_LUNGE_THRESHOLD := 0.25
const ANIM_WALK_FPS := {
	"walker": 6.5,
	"runner": 13.0,
	"brute": 5.0,
	"spitter": 7.5,
	"bloater": 5.5,
}

## Rigged character model. `zombie_<type>.glb` faces +X, so the actor turns it by
## PI to face the barricade; every load is guarded by `ResourceLoader.exists`.
const CHAR_MODEL_PATTERN := "res://assets/models/chars/zombie_%s.glb"
const CHAR_FACING_YAW := PI
const CHAR_ANIM_LIB := "char_anims"
const CHAR_ANIM_WALK := "Walk"
const CHAR_ANIM_RUN := "Run"
const CHAR_ANIM_ATTACK := "Attack"
const CHAR_ANIM_HIT := "Hit"
const CHAR_ANIM_DEATH := "Death"
const DEATH_ANIM_TIME := 0.75
const CHAR_WALK_REF_SPEED := 1.45

var zombie_type: String = "walker"
var stats: Dictionary = {}
var hp: float = 70.0
var max_hp: float = 70.0
var is_alive: bool = true
var stun_timer: float = 0.0

var world_height: float = 1.82
var world_radius: float = 0.42
var sprite_path: String = ""
var anim_sheet_path: String = ""

var _sprite: Sprite3D = null
var _rim_sprite: Sprite3D = null
var _char_root: Node3D = null
var _char_anim: AnimationPlayer = null
var _char_state: String = ""
var _char_one_shot_len: float = 0.0
var _skins: Array = []
var _skin_active: bool = false
var _shadow: Node3D = null
var _bar_root: Node3D = null
var _bar_fill: MeshInstance3D = null
var _bar_fill_material: StandardMaterial3D = null
var _stun_light: OmniLight3D = null
var _speed: float = 1.45
var _attack_cd: float = 0.0
var _attack_interval: float = 1.1
var _attack_damage: float = 12.0
var _attack_range: float = 0.75
var _walk_phase: float = 0.0
var _anim_t: float = 0.0
var _using_anim_sheet: bool = false
var _walk_fps: float = 6.5
var _anim_accum: float = 0.0
var _moving: bool = false
var _flash: float = 0.0
var _stun_flash: float = 0.0
var _lunge: float = 0.0
var _death_rot: float = 0.0
var _dead_timer: float = -1.0
var _head_radius: float = 0.21
var _body_radius: float = 0.42
var _head_y: float = 1.61
var _body_y: float = 0.76
var _target_z: float = 0.0
var _lane_z: float = 0.0
var _sway_phase: float = 0.0
var _sway_speed: float = 0.7


func setup(p_type: String, spawn_pos: Vector3, hp_scale: float = 1.0) -> void:
	_clear_rig()
	zombie_type = p_type if GameData.ZOMBIES.has(p_type) else "walker"
	stats = GameData.ZOMBIES[zombie_type]
	max_hp = maxf(1.0, float(stats.get("max_hp", 70.0)) * maxf(0.05, hp_scale))
	hp = max_hp
	is_alive = true
	stun_timer = 0.0
	world_height = float(stats.get("world_height", 1.82))
	world_radius = float(stats.get("world_radius", 0.42))
	sprite_path = String(stats.get("sprite_path", ""))
	anim_sheet_path = String(stats.get("anim_sheet_path", ANIM_SHEET_PATTERN % zombie_type))
	_walk_fps = float(ANIM_WALK_FPS.get(zombie_type, 6.5))
	_anim_accum = 0.0
	_moving = false
	_speed = float(stats.get("world_speed", 1.45))
	_attack_interval = maxf(0.2, float(stats.get("attack_interval", 1.1)))
	_attack_damage = float(stats.get("attack_damage", 12.0))
	_attack_range = float(stats.get("world_attack_range", 0.75))
	_head_radius = clampf(world_radius * 0.5, 0.13, 0.30)
	_body_radius = world_radius
	_body_y = world_height * 0.52
	_head_y = world_height - _head_radius
	position = Vector3(spawn_pos.x, 0.0, spawn_pos.z)
	# Every zombie picks its own spot on the barricade and a personal sway, so
	# the horde walks in diagonally instead of single file down the middle.
	_target_z = randf_range(TARGET_Z_MIN, TARGET_Z_MAX)
	_lane_z = clampf(spawn_pos.z, ROAD_MIN_Z, ROAD_MAX_Z)
	_sway_phase = randf_range(0.0, TAU)
	_sway_speed = randf_range(0.55, 0.95)
	_dead_timer = -1.0
	_flash = 0.0
	_stun_flash = 0.0
	_lunge = 0.0
	_walk_phase = randf_range(0.0, TAU)
	_build_body()
	_build_shadow()
	_build_health_bar()
	_build_stun_light()
	_apply_bar()
	set_process(true)


func take_damage(amount: float, is_headshot: bool = false, knockback: float = 0.0) -> void:
	if not is_alive or amount <= 0.0:
		return
	var applied := amount
	if not is_headshot:
		applied *= 1.0 - clampf(float(stats.get("armor", 0.0)), 0.0, 0.85)
	hp = maxf(0.0, hp - applied)
	_flash = 1.0
	_lunge = maxf(_lunge, 0.22 if is_headshot else 0.14)
	_apply_bar()
	if knockback > 0.0:
		position.x = minf(GameData.SPAWN_X, position.x + knockback * 0.06)
		position.z = clampf(position.z + randf_range(-0.06, 0.06), ROAD_MIN_Z, ROAD_MAX_Z)
		_lane_z = clampf(_lane_z, ROAD_MIN_Z, ROAD_MAX_Z)
	if hp <= 0.0:
		_die(is_headshot)
	else:
		_play_char_hit()


func apply_stun(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	stun_timer = maxf(stun_timer, duration)
	_stun_flash = 1.0


func get_head_world_pos() -> Vector3:
	return global_position + Vector3(0.0, _head_y, 0.0)


func get_body_world_pos() -> Vector3:
	return global_position + Vector3(0.0, _body_y, 0.0)


func get_head_radius() -> float:
	return _head_radius


func get_body_radius() -> float:
	return _body_radius


func check_hit(point: Vector3, extra_radius: float = 0.0) -> String:
	if not is_alive:
		return ""
	var head_reach := _head_radius + extra_radius
	if point.distance_squared_to(get_head_world_pos()) <= head_reach * head_reach:
		return "head"
	var body_reach := _body_radius + extra_radius
	if point.distance_squared_to(get_body_world_pos()) <= body_reach * body_reach:
		return "body"
	return ""


func tick_zombie(delta: float, barricade: Node) -> void:
	if not is_alive:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		_walk_phase += delta * 9.0
		_moving = false
		return

	var barricade_x := GameData.BARRICADE_X
	if barricade != null and is_instance_valid(barricade):
		barricade_x = float(barricade.global_position.x)
	var ranged := bool(stats.get("ranged", false))
	var stop_x := barricade_x + world_radius + 0.18
	if ranged:
		stop_x = barricade_x + _attack_range + world_radius
	var moving := position.x > stop_x + 0.01
	_moving = moving
	if moving:
		position.x = maxf(stop_x, position.x - _speed * delta)
		# Diagonal approach: steer toward the zombie's own barricade spot while a
		# slow sine sway keeps the line organic, fading out near the gate.
		_lane_z = lerpf(_lane_z, _target_z, clampf(delta * 0.9, 0.0, 1.0))
		var open_road := clampf((position.x - barricade_x - 1.2) / SWAY_SPAN, 0.0, 1.0)
		var sway := sin(_walk_phase * _sway_speed + _sway_phase) * SWAY_AMPLITUDE * open_road
		position.z = clampf(_lane_z + sway, ROAD_MIN_Z, ROAD_MAX_Z)
		_walk_phase += delta * (5.0 + _speed * 2.0)
	elif ranged:
		_settle_lane(delta)
		if _attack_cd <= 0.0:
			_attack_cd = _attack_interval
			_lunge = 1.0
			_play_char_attack()
			var spit_speed := clampf(float(stats.get("projectile_speed", 8.0)) * 0.035, 6.0, 26.0)
			spit_projectile.emit(
				get_head_world_pos(),
				Vector3(barricade_x + 0.35, 1.05, global_position.z * 0.35),
				_attack_damage,
				spit_speed
			)
	else:
		_settle_lane(delta)
		if _attack_cd <= 0.0:
			_attack_cd = _attack_interval
			_lunge = 1.0
			_play_char_attack()
			if barricade != null and is_instance_valid(barricade) and barricade.has_method("apply_damage"):
				barricade.apply_damage(_attack_damage, self, global_position.z)
			attacked.emit(self, global_position.z)


func _settle_lane(delta: float) -> void:
	_lane_z = lerpf(_lane_z, _target_z, clampf(delta * 1.6, 0.0, 1.0))
	position.z = lerpf(position.z, clampf(_lane_z, ROAD_MIN_Z, ROAD_MAX_Z),
		clampf(delta * 2.2, 0.0, 1.0))


func _process(delta: float) -> void:
	if stats.is_empty():
		return
	_anim_t += delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	_stun_flash = maxf(0.0, _stun_flash - delta * 3.0)
	_lunge = maxf(0.0, _lunge - delta * 2.5)
	if not is_alive and _dead_timer >= 0.0:
		_dead_timer -= delta
		_tick_death()
		if _dead_timer <= 0.0:
			queue_free()
			return
	_apply_pose()
	_tick_walk_anim(delta)
	_apply_tint()
	_apply_bar()
	_apply_stun_light()


func _die(was_headshot: bool) -> void:
	if not is_alive:
		return
	is_alive = false
	hp = 0.0
	_dead_timer = DEATH_ANIM_TIME if _char_root != null else DEATH_TIME
	if _char_root != null:
		_play_char_death()
	if _sprite != null:
		_death_rot = _sprite.rotation.z
	if _rim_sprite != null:
		_rim_sprite.visible = false
	if _bar_root != null:
		_bar_root.visible = false
	if _stun_light != null:
		_stun_light.light_energy = 0.0
	var reward := int(stats.get("scrap_reward", 0))
	died.emit(self, was_headshot, reward)
	if bool(stats.get("explodes", false)):
		exploded.emit(
			global_position + Vector3(0.0, _body_y, 0.0),
			float(stats.get("world_explode_radius", 0.0)),
			float(stats.get("explode_damage", 0.0)),
			self
		)


func _tick_death() -> void:
	if _sprite == null:
		return
	var t := clampf((DEATH_TIME - _dead_timer) / DEATH_TIME, 0.0, 1.0)
	_sprite.rotation.z = lerpf(_death_rot, -1.35, t)
	_sprite.position.y = -0.32 * t
	_sprite.position.x = 0.10 * t
	_sprite.modulate = Color(1.0, 1.0, 1.0).lerp(Color(0.32, 0.28, 0.28), t)


func _apply_pose() -> void:
	if _sprite == null or not is_alive:
		return
	var walking := absf(sin(_walk_phase))
	var sway := sin(_walk_phase) * (0.045 + _speed * 0.012)
	_sprite.rotation.z = sway - _lunge * 0.10
	_sprite.position.y = walking * (0.02 + _speed * 0.010) - _lunge * 0.04
	_sprite.position.x = -_lunge * 0.08


func _tick_walk_anim(delta: float) -> void:
	if _char_root != null and is_instance_valid(_char_root):
		_tick_char_anim(delta)
		return
	if not _using_anim_sheet or _sprite == null or not is_instance_valid(_sprite):
		return
	if not is_alive:
		return
	if _lunge > ANIM_LUNGE_THRESHOLD:
		_set_frame(ANIM_ATTACK_START + (0 if _lunge > ANIM_ATTACK_SWITCH else 1))
		return
	if _moving and stun_timer <= 0.0:
		_anim_accum = fmod(_anim_accum + delta * _walk_fps, float(ANIM_WALK_FRAMES))
		_set_frame(int(_anim_accum) % ANIM_WALK_FRAMES)
		return
	_anim_accum = 0.0
	_set_frame(0)


func _set_frame(value: int) -> void:
	if _sprite == null or not is_instance_valid(_sprite) or _sprite.frame == value:
		return
	_sprite.frame = value
	if _rim_sprite != null and is_instance_valid(_rim_sprite):
		_rim_sprite.frame = value


func _apply_tint() -> void:
	if _char_root != null and is_instance_valid(_char_root):
		_apply_char_tint()
		return
	if _sprite == null:
		return
	if not is_alive:
		return
	var tint := RIM_TINT
	if _flash > 0.0:
		tint = tint.lerp(Color(1.0, 0.22, 0.20), clampf(_flash, 0.0, 1.0) * 0.85)
	var stun_amount := 0.0
	if stun_timer > 0.0:
		stun_amount = 0.55
	stun_amount = maxf(stun_amount, _stun_flash)
	if stun_amount > 0.0:
		var pulse := 0.5 + 0.5 * sin(_anim_t * 16.0)
		tint = tint.lerp(Color(0.35, 0.95, 1.0), stun_amount * (0.55 + pulse * 0.45))
	_sprite.modulate = tint


func _apply_bar() -> void:
	if _bar_root == null or _bar_fill == null:
		return
	_bar_root.position = Vector3(0.0, world_height + BAR_OFFSET_Y, 0.0)
	var show := is_alive and hp < max_hp - 0.001
	_bar_root.visible = show
	if not show:
		return
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	_bar_fill.scale = Vector3(maxf(0.02, ratio), 1.0, 1.0)
	_bar_fill.position.x = -HEALTH_BAR_WIDTH * 0.5 * (1.0 - ratio)
	var color := Color(0.36, 0.86, 0.35)
	if ratio < 0.35:
		color = Color(0.92, 0.20, 0.18)
	elif ratio < 0.70:
		color = Color(0.95, 0.74, 0.22)
	if _bar_fill_material != null:
		_bar_fill_material.albedo_color = color
		_bar_fill_material.emission = color


func _apply_stun_light() -> void:
	if _stun_light == null:
		return
	var active := stun_timer > 0.0 or _stun_flash > 0.01
	if not active:
		_stun_light.light_energy = 0.0
		return
	var pulse := 0.5 + 0.5 * sin(_anim_t * 18.0)
	_stun_light.light_energy = 1.2 + pulse * 1.8


func _build_body() -> void:
	var glb_path := CHAR_MODEL_PATTERN % zombie_type
	if ResourceLoader.exists(glb_path):
		var packed := ResourceLoader.load(glb_path)
		if packed is PackedScene:
			var inst := (packed as PackedScene).instantiate()
			if inst is Node3D:
				_char_root = inst as Node3D
				_char_root.name = "RiggedBody"
				_char_root.rotation.y = CHAR_FACING_YAW
				add_child(_char_root)
				_setup_char_rig(_char_root)
				return
			elif inst != null:
				inst.queue_free()
	_build_sprite()


func _setup_char_rig(root: Node3D) -> void:
	_char_anim = null
	_skins.clear()
	_skin_active = false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is AnimationPlayer and _char_anim == null:
			_char_anim = node as AnimationPlayer
		elif node is MeshInstance3D:
			var mi := node as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_duplicate_mesh_materials(mi)
		for child in node.get_children():
			stack.append(child)
	if _char_anim != null:
		_configure_char_loops(_char_anim)
		_play_char_locomotion()


func _duplicate_mesh_materials(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	for surf in mesh.get_surface_count():
		var mat := mi.get_active_material(surf)
		if mat is StandardMaterial3D:
			var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			mi.set_surface_override_material(surf, dup)
			_skins.append({
				"mat": dup,
				"base_albedo": dup.albedo_color,
				"base_em_enabled": dup.emission_enabled,
				"base_em": dup.emission,
				"base_em_energy": dup.emission_energy_multiplier,
			})


func _configure_char_loops(ap: AnimationPlayer) -> void:
	for anim_name in [CHAR_ANIM_WALK, CHAR_ANIM_RUN]:
		if ap.has_animation(anim_name):
			var anim := ap.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
	for anim_name in [CHAR_ANIM_ATTACK, CHAR_ANIM_HIT, CHAR_ANIM_DEATH]:
		if ap.has_animation(anim_name):
			var anim := ap.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE


func _play_char_locomotion() -> void:
	if _char_anim == null or not is_instance_valid(_char_anim):
		return
	var target := CHAR_ANIM_RUN if (zombie_type == "runner" and _char_anim.has_animation(CHAR_ANIM_RUN)) else CHAR_ANIM_WALK
	if not _char_anim.has_animation(target):
		return
	var speed_scale := clampf(_speed / CHAR_WALK_REF_SPEED, 0.75, 2.2)
	if _char_state != target or not _char_anim.is_playing():
		_char_state = target
		_char_anim.play(target, 0.12, speed_scale)
	else:
		_char_anim.speed_scale = speed_scale


func _play_char_attack() -> void:
	if _char_anim == null or not is_instance_valid(_char_anim) or not is_alive:
		return
	if not _char_anim.has_animation(CHAR_ANIM_ATTACK):
		return
	_char_state = CHAR_ANIM_ATTACK
	var anim := _char_anim.get_animation(CHAR_ANIM_ATTACK)
	_char_one_shot_len = anim.length if anim != null else 0.45
	_char_anim.play(CHAR_ANIM_ATTACK, 0.08, 1.15)


func _play_char_hit() -> void:
	if _char_anim == null or not is_instance_valid(_char_anim) or not is_alive:
		return
	if _char_state == CHAR_ANIM_ATTACK and _char_one_shot_len > 0.0:
		return
	if not _char_anim.has_animation(CHAR_ANIM_HIT):
		return
	_char_state = CHAR_ANIM_HIT
	var anim := _char_anim.get_animation(CHAR_ANIM_HIT)
	_char_one_shot_len = minf(anim.length if anim != null else 0.25, 0.28)
	_char_anim.play(CHAR_ANIM_HIT, 0.05, 1.35)


func _play_char_death() -> void:
	if _char_anim == null or not is_instance_valid(_char_anim):
		return
	_char_state = CHAR_ANIM_DEATH
	_char_one_shot_len = 0.0
	if _char_anim.has_animation(CHAR_ANIM_DEATH):
		_char_anim.play(CHAR_ANIM_DEATH, 0.08, 1.15)


func _tick_char_anim(delta: float) -> void:
	if _char_anim == null or not is_instance_valid(_char_anim) or not is_alive:
		return
	if _char_one_shot_len > 0.0:
		_char_one_shot_len = maxf(0.0, _char_one_shot_len - delta)
		if _char_one_shot_len > 0.0:
			return
	if stun_timer > 0.0:
		_char_anim.speed_scale = 0.25
		return
	if _moving:
		_play_char_locomotion()
	elif _char_state != CHAR_ANIM_ATTACK:
		_play_char_locomotion()
		_char_anim.speed_scale = 0.35


func _apply_char_tint() -> void:
	var flash_amt := clampf(_flash, 0.0, 1.0)
	var stun_amt := maxf(0.55 if stun_timer > 0.0 else 0.0, _stun_flash)
	var active := flash_amt > 0.01 or stun_amt > 0.01
	if not active and not _skin_active:
		return
	_skin_active = active
	var pulse := 0.5 + 0.5 * sin(_anim_t * 16.0)
	for entry in _skins:
		var mat: StandardMaterial3D = entry["mat"]
		if mat == null:
			continue
		if not active:
			mat.albedo_color = entry["base_albedo"]
			mat.emission_enabled = bool(entry["base_em_enabled"])
			mat.emission = entry["base_em"]
			mat.emission_energy_multiplier = float(entry["base_em_energy"])
			continue
		var col: Color = entry["base_albedo"]
		if flash_amt > 0.01:
			col = col.lerp(Color(1.0, 0.35, 0.30), flash_amt * 0.75)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.32, 0.25)
			mat.emission_energy_multiplier = flash_amt * 1.4
		if stun_amt > 0.01:
			col = col.lerp(Color(0.35, 0.95, 1.0), stun_amt * (0.45 + pulse * 0.35))
			mat.emission_enabled = true
			mat.emission = Color(0.35, 0.95, 1.0)
			mat.emission_energy_multiplier = stun_amt * (0.8 + pulse * 0.8)
		mat.albedo_color = col


func _build_sprite() -> void:
	var sheet := _load_texture(anim_sheet_path)
	_using_anim_sheet = sheet != null
	var texture := sheet
	if texture == null:
		texture = _load_texture(sprite_path)
		if texture != null:
			push_warning("Zombie: %s missing, falling back to %s" % [anim_sheet_path, sprite_path])
	if texture == null:
		push_warning("Zombie: sprite not found at %s" % sprite_path)
		return
	var sprite := Sprite3D.new()
	sprite.name = "Body"
	sprite.texture = texture
	sprite.hframes = ANIM_SHEET_FRAMES if _using_anim_sheet else 1
	sprite.vframes = 1
	sprite.frame = 0
	sprite.pixel_size = world_height / float(maxi(1, texture.get_height()))
	sprite.offset = Vector2(0.0, float(texture.get_height()) * 0.5)
	sprite.centered = true
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.double_sided = true
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	_sprite = sprite
	_build_rim(sprite, texture)


## Slightly larger copy drawn just behind the body: only the overlapping border
## survives, which reads as a cool bright rim that lifts the zombie off the wet
## asphalt without washing out the painted cutout.
func _build_rim(sprite: Sprite3D, texture: Texture2D) -> void:
	var rim := Sprite3D.new()
	rim.name = "RimLightCutout"
	rim.texture = texture
	rim.hframes = sprite.hframes
	rim.vframes = 1
	rim.frame = 0
	rim.pixel_size = sprite.pixel_size
	rim.offset = sprite.offset
	rim.centered = true
	rim.shaded = true
	rim.transparent = true
	rim.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	rim.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	rim.double_sided = true
	rim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rim.render_priority = -1
	rim.scale = Vector3(1.05, 1.045, 1.0)
	rim.position = Vector3(0.0, 0.0, -0.025)
	rim.modulate = Color(0.60, 0.80, 1.0, 0.55)
	add_child(rim)
	_rim_sprite = rim


func _build_shadow() -> void:
	var root := Node3D.new()
	root.name = "ContactShadow"
	root.position = Vector3(0.0, 0.02, 0.0)
	add_child(root)
	var disc := CylinderMesh.new()
	disc.top_radius = world_radius * 1.15
	disc.bottom_radius = world_radius * 1.15
	disc.height = 0.008
	disc.radial_segments = 20
	disc.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.0, 0.0, 0.0, 0.36)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	_shadow = root


func _build_health_bar() -> void:
	_bar_root = Node3D.new()
	_bar_root.name = "HealthBar"
	_bar_root.position = Vector3(0.0, world_height + BAR_OFFSET_Y, 0.0)
	add_child(_bar_root)

	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(HEALTH_BAR_WIDTH + 0.05, 0.11, 0.02)
	var back_material := StandardMaterial3D.new()
	back_material.albedo_color = Color(0.04, 0.04, 0.05, 0.85)
	back_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	back_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var back := MeshInstance3D.new()
	back.mesh = back_mesh
	back.material_override = back_material
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_root.add_child(back)

	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(HEALTH_BAR_WIDTH, 0.055, 0.035)
	_bar_fill_material = StandardMaterial3D.new()
	_bar_fill_material.albedo_color = Color(0.36, 0.86, 0.35)
	_bar_fill_material.emission_enabled = true
	_bar_fill_material.emission = Color(0.36, 0.86, 0.35)
	_bar_fill_material.emission_energy_multiplier = 1.4
	_bar_fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill = MeshInstance3D.new()
	_bar_fill.mesh = fill_mesh
	_bar_fill.material_override = _bar_fill_material
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_root.add_child(_bar_fill)
	_bar_root.visible = false


func _build_stun_light() -> void:
	_stun_light = OmniLight3D.new()
	_stun_light.name = "StunGlow"
	_stun_light.position = Vector3(0.0, world_height * 0.68, 0.35)
	_stun_light.light_color = Color(0.35, 0.95, 1.0)
	_stun_light.light_energy = 0.0
	_stun_light.omni_range = 2.8
	_stun_light.omni_attenuation = 1.6
	_stun_light.shadow_enabled = false
	add_child(_stun_light)


func _clear_rig() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sprite = null
	_rim_sprite = null
	_char_root = null
	_char_anim = null
	_char_state = ""
	_char_one_shot_len = 0.0
	_skins.clear()
	_skin_active = false
	_shadow = null
	_bar_root = null
	_bar_fill = null
	_bar_fill_material = null
	_stun_light = null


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
