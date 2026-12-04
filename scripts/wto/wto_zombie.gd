class_name WtoZombie
extends Node2D

## Hand-drawn 2D isometric zombie with 60 FPS articulated 6-part cutout rig
## (arm_back, leg_back, leg_front, torso, head, arm_front) and 2-bone bendable
## knee/elbow Polygon2D meshes so every archetype walks, sprints, lunges, reacts
## to headshots, and collapses smoothly with zero frame popping or foot sliding.

signal died(zombie: WtoZombie, was_headshot: bool, scrap_reward: int)
signal attacked(zombie: WtoZombie, damage: float, hit_pos: Vector2)
signal spit_fired(origin: Vector2, target_pos: Vector2, damage: float)
signal exploded(pos: Vector2, radius: float, damage: float, source: WtoZombie)
signal boss_enraged(boss: WtoZombie)
signal boss_special(boss: WtoZombie, special_kind: String)
signal howled(howler: WtoZombie, world_pos: Vector2, radius: float, speed_mult: float, duration: float)
signal shield_deflected(hit_pos: Vector2)

const SPRITE_PATTERN := "res://assets/wto/zombie_%s.png"
const RIG_META_PATH := "res://assets/wto/rig/rig_meta.json"
const RIG_PART_PATTERN := "res://assets/wto/rig/%s/%s.png"

## Calibrated Full-HD 1920x1080 diorama heights, hit radii, and speeds.
const HEIGHTS := {
	"walker": 134.0,
	"runner": 126.0,
	"brute": 172.0,
	"spitter": 134.0,
	"bloater": 156.0,
	"shielder": 158.0,
	"howler": 138.0,
	"boss": 265.0,
	"acid_titan": 272.0,
}
const HIT_RADII := {
	"walker": 34.0,
	"runner": 30.0,
	"brute": 48.0,
	"spitter": 34.0,
	"bloater": 46.0,
	"shielder": 44.0,
	"howler": 34.0,
	"boss": 78.0,
	"acid_titan": 80.0,
}
const BASE_SPEEDS := {
	"walker": 92.0,
	"runner": 178.0,
	"brute": 68.0,
	"spitter": 98.0,
	"bloater": 76.0,
	"shielder": 64.0,
	"howler": 96.0,
	"boss": 56.0,
	"acid_titan": 54.0,
}

## Biomechanical gait profiles per zombie archetype (radians / pixels in rig space).
## At sin(phase) = +1 the rig sits near its natural drawn left-forward pose;
## at sin(phase) = -1 legs & arms swing cleanly through to the opposite stride.
const GAIT_PROFILES := {
	"walker": {
		"freq": 4.9,
		"limp": 0.24,
		"hip_back_fwd": -0.10, "hip_back_back": 0.56,
		"hip_front_fwd": -0.58, "hip_front_back": 0.12,
		"knee_lift": 0.42, "knee_push": -0.14,
		"arm_swing": 0.24, "arm_reach": 0.16, "elbow_flex": 0.22,
		"torso_lean": -0.05, "torso_rock": 0.085,
		"head_nod": 0.15, "hop_px": 7.5, "pelvis_sway": 4.5,
	},
	"runner": {
		"freq": 10.6,
		"limp": 0.0,
		"hip_back_fwd": -0.14, "hip_back_back": 0.78,
		"hip_front_fwd": -0.82, "hip_front_back": 0.16,
		"knee_lift": 0.62, "knee_push": -0.26,
		"arm_swing": 0.62, "arm_reach": 0.0, "elbow_flex": 0.40,
		"torso_lean": -0.11, "torso_rock": 0.10,
		"head_nod": 0.14, "hop_px": 9.0, "pelvis_sway": 5.5,
	},
	"brute": {
		"freq": 3.9,
		"limp": 0.08,
		"hip_back_fwd": -0.12, "hip_back_back": 0.50,
		"hip_front_fwd": -0.52, "hip_front_back": 0.12,
		"knee_lift": 0.34, "knee_push": -0.12,
		"arm_swing": 0.36, "arm_reach": 0.0, "elbow_flex": 0.20,
		"torso_lean": -0.04, "torso_rock": 0.105,
		"head_nod": 0.10, "hop_px": 8.0, "pelvis_sway": 7.0,
	},
	"spitter": {
		"freq": 5.6,
		"limp": 0.14,
		"hip_back_fwd": -0.12, "hip_back_back": 0.54,
		"hip_front_fwd": -0.58, "hip_front_back": 0.12,
		"knee_lift": 0.40, "knee_push": -0.14,
		"arm_swing": 0.28, "arm_reach": 0.08, "elbow_flex": 0.24,
		"torso_lean": -0.08, "torso_rock": 0.09,
		"head_nod": 0.18, "hop_px": 7.0, "pelvis_sway": 5.0,
	},
	"bloater": {
		"freq": 3.6,
		"limp": 0.10,
		"hip_back_fwd": -0.10, "hip_back_back": 0.38,
		"hip_front_fwd": -0.40, "hip_front_back": 0.10,
		"knee_lift": 0.24, "knee_push": -0.08,
		"arm_swing": 0.24, "arm_reach": 0.0, "elbow_flex": 0.16,
		"torso_lean": 0.0, "torso_rock": 0.12,
		"head_nod": 0.10, "hop_px": 6.5, "pelvis_sway": 8.0,
	},
	"boss": {
		"freq": 3.3,
		"limp": 0.06,
		"hip_back_fwd": -0.12, "hip_back_back": 0.46,
		"hip_front_fwd": -0.48, "hip_front_back": 0.12,
		"knee_lift": 0.32, "knee_push": -0.12,
		"arm_swing": 0.34, "arm_reach": 0.0, "elbow_flex": 0.22,
		"torso_lean": -0.05, "torso_rock": 0.09,
		"head_nod": 0.11, "hop_px": 9.0, "pelvis_sway": 8.0,
	},
	"acid_titan": {
		"freq": 3.1,
		"limp": 0.05,
		"hip_back_fwd": -0.12, "hip_back_back": 0.44,
		"hip_front_fwd": -0.46, "hip_front_back": 0.12,
		"knee_lift": 0.30, "knee_push": -0.10,
		"arm_swing": 0.32, "arm_reach": 0.06, "elbow_flex": 0.20,
		"torso_lean": -0.04, "torso_rock": 0.095,
		"head_nod": 0.12, "hop_px": 8.5, "pelvis_sway": 8.5,
	},
}

const DEATH_DURATION := 0.52

static var _rig_meta_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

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

var _rig_root: Node2D = null
var _pelvis: Node2D = null
var _torso_pivot: Node2D = null
var _head_pivot: Node2D = null
var _arm_back_pivot: Node2D = null
var _arm_front_pivot: Node2D = null
var _leg_back_pivot: Node2D = null
var _knee_back_pivot: Node2D = null
var _leg_front_pivot: Node2D = null
var _knee_front_pivot: Node2D = null
var _fallback_sprite: Sprite2D = null
var _using_rig: bool = false

var _rig_scale: float = 0.38
var _pelvis_rest: Vector2 = Vector2.ZERO

var _speed: float = 76.0
var _attack_damage: float = 12.0
var _attack_interval: float = 1.1
var _attack_cd: float = 0.0
var _ranged: bool = false
var _ranged_stop_dist: float = 310.0
var _walk_phase: float = 0.0
var _sway_phase: float = 0.0
var _sway_speed: float = 1.6
var _sway_amp: float = 14.0
var _flash: float = 0.0
var _shock_flash: float = 0.0
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick: float = 0.0
var _slow_timer: float = 0.0
var _slow_mult: float = 1.0
var _hit_react: float = 0.0
var _head_hit_react: float = 0.0
var _lunge: float = 0.0
var _attack_anim_t: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _death_timer: float = -1.0
var _moving: bool = true
var _time: float = 0.0
var raid_alerted: bool = false
var is_elite: bool = false
var boss_phase: int = 1
var _boss_special_cd: float = 9.5
var _is_howler: bool = false
var _has_shield: bool = false
var _howl_cd: float = 3.8
var _howl_pulse: float = 0.0
var _haste_timer: float = 0.0
var _haste_mult: float = 1.0
var _patrol_home: Vector2 = Vector2.ZERO
var _patrol_target: Vector2 = Vector2.ZERO
var _patrol_wait: float = 0.0


func setup(p_type: String, p_lane_t: float, p_target_t: float, hp_scale: float = 1.0,
		speed_scale: float = 1.0, dmg_scale: float = 1.0) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rig_root = null
	_pelvis = null
	_torso_pivot = null
	_head_pivot = null
	_arm_back_pivot = null
	_arm_front_pivot = null
	_leg_back_pivot = null
	_knee_back_pivot = null
	_leg_front_pivot = null
	_knee_front_pivot = null
	_fallback_sprite = null
	_using_rig = false

	zombie_type = p_type if GameData.ZOMBIES.has(p_type) else "walker"
	stats = GameData.ZOMBIES[zombie_type]
	is_boss = bool(stats.get("is_boss", false)) or zombie_type == "boss" or zombie_type == "acid_titan"
	lane_t = clampf(p_lane_t, 0.04, 0.96)
	target_t = clampf(p_target_t, 0.06, 0.94)

	max_hp = maxf(1.0, float(stats.get("max_hp", 70.0)) * maxf(0.1, hp_scale))
	hp = max_hp
	is_alive = true
	is_elite = false
	stun_timer = 0.0
	sprite_height = float(HEIGHTS.get(zombie_type, 134.0))
	hit_radius = float(HIT_RADII.get(zombie_type, 34.0))
	_speed = float(BASE_SPEEDS.get(zombie_type, 76.0)) * randf_range(0.92, 1.08) * maxf(0.4, speed_scale)
	_attack_damage = float(stats.get("attack_damage", 12.0)) * maxf(0.4, dmg_scale)
	_attack_interval = maxf(0.25, float(stats.get("attack_interval", 1.1)))
	_attack_cd = randf_range(0.05, 0.35)
	_ranged = bool(stats.get("ranged", false))
	_ranged_stop_dist = (360.0 if is_boss else 310.0) if _ranged else 0.0
	_walk_phase = randf_range(0.0, TAU)
	_sway_phase = randf_range(0.0, TAU)
	_sway_speed = randf_range(1.2, 2.1)
	_sway_amp = 5.0 if is_boss else randf_range(7.0, 15.0)
	_flash = 0.0
	_shock_flash = 0.0
	_burn_timer = 0.0
	_burn_dps = 0.0
	_burn_tick = 0.0
	_slow_timer = 0.0
	_slow_mult = 1.0
	_hit_react = 0.0
	_head_hit_react = 0.0
	_lunge = 0.0
	_attack_anim_t = 0.0
	_knockback_vel = Vector2.ZERO
	boss_phase = 1
	_boss_special_cd = 9.5
	_is_howler = bool(stats.get("is_howler", false))
	_has_shield = bool(stats.get("has_shield", false))
	_howl_cd = 3.2
	_howl_pulse = 0.0
	_haste_timer = 0.0
	_haste_mult = 1.0
	_death_timer = -1.0
	_moving = true
	_time = 0.0

	position = IsoMath.spawn_point(lane_t)
	_build_visual()
	_animate_rig(0.0)
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_alive and _death_timer >= 0.0:
		_death_timer -= delta
		var t: float = clampf(1.0 - (_death_timer / DEATH_DURATION), 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
		if _using_rig and _rig_root != null and is_instance_valid(_rig_root):
			_rig_root.rotation = lerpf(0.0, 1.42, ease_t)
			_rig_root.position = Vector2(24.0 * ease_t, 16.0 * ease_t)
			_rig_root.modulate = Color(0.76, 0.36, 0.36, 1.0 - pow(t, 1.6))
			if _leg_back_pivot != null:
				_leg_back_pivot.rotation = lerpf(_leg_back_pivot.rotation, 0.45, delta * 9.0)
			if _leg_front_pivot != null:
				_leg_front_pivot.rotation = lerpf(_leg_front_pivot.rotation, -0.35, delta * 9.0)
			if _arm_front_pivot != null:
				_arm_front_pivot.rotation = lerpf(_arm_front_pivot.rotation, 0.75, delta * 10.0)
			if _head_pivot != null:
				_head_pivot.rotation = lerpf(_head_pivot.rotation, 0.55, delta * 10.0)
			if _knee_back_pivot != null:
				_knee_back_pivot.rotation = 0.72 * ease_t
			if _knee_front_pivot != null:
				_knee_front_pivot.rotation = 0.62 * ease_t
		elif _fallback_sprite != null and is_instance_valid(_fallback_sprite):
			_fallback_sprite.rotation = lerpf(0.0, 1.38, ease_t)
			_fallback_sprite.position = Vector2(24.0 * ease_t, 18.0 * ease_t)
			_fallback_sprite.modulate = Color(0.75, 0.32, 0.32, 1.0 - t)
		queue_redraw()
		if _death_timer <= 0.0:
			queue_free()


func _build_visual() -> void:
	var all_meta: Dictionary = _load_rig_meta()
	if all_meta.has(zombie_type) and _build_articulated_rig(all_meta[zombie_type] as Dictionary):
		_using_rig = true
		return
	_build_fallback_sprite()


func _build_articulated_rig(meta: Dictionary) -> bool:
	var parts_meta: Variant = meta.get("parts", null)
	if not (parts_meta is Dictionary):
		return false
	var parts_dict: Dictionary = parts_meta as Dictionary
	var part_textures: Dictionary = {}
	for pname in ["arm_back", "thigh_back", "shin_back", "thigh_front", "shin_front", "torso", "head", "arm_front"]:
		var tex: Texture2D = _load_tex(RIG_PART_PATTERN % [zombie_type, pname])
		if tex == null or not parts_dict.has(pname):
			return false
		part_textures[pname] = tex

	var foot_y: float = maxf(1.0, float(meta.get("foot_y", meta.get("h", 350.0))))
	var canvas_w: float = float(meta.get("w", 280.0))
	var pelvis_px: Vector2 = _vec2(meta.get("pelvis", [canvas_w * 0.5, foot_y * 0.58]))
	var root_origin_px: Vector2 = Vector2(pelvis_px.x, foot_y)
	_rig_scale = sprite_height / foot_y

	_rig_root = Node2D.new()
	_rig_root.name = "RigRoot"
	_rig_root.scale = Vector2(_rig_scale, _rig_scale)
	add_child(_rig_root)

	_pelvis_rest = pelvis_px - root_origin_px
	_pelvis = Node2D.new()
	_pelvis.name = "Pelvis"
	_pelvis.position = _pelvis_rest
	_rig_root.add_child(_pelvis)

	var hip_back_px: Vector2 = _vec2(meta.get("hip_back", pelvis_px))
	var knee_back_px: Vector2 = _vec2(meta.get("knee_back", hip_back_px + Vector2(-10.0, 60.0)))
	var hip_front_px: Vector2 = _vec2(meta.get("hip_front", pelvis_px))
	var knee_front_px: Vector2 = _vec2(meta.get("knee_front", hip_front_px + Vector2(18.0, 60.0)))
	var neck_px: Vector2 = _vec2(meta.get("neck", pelvis_px + Vector2(-10.0, -110.0)))
	var sh_back_px: Vector2 = _vec2(meta.get("shoulder_back", pelvis_px + Vector2(-35.0, -100.0)))
	var sh_front_px: Vector2 = _vec2(meta.get("shoulder_front", pelvis_px + Vector2(20.0, -100.0)))

	# 1) Back leg: HipPivot -> ThighSprite + KneePivot -> ShinSprite (pure Sprite2D, zero WebGL warnings!)
	_leg_back_pivot = Node2D.new()
	_leg_back_pivot.name = "LegBackPivot"
	_leg_back_pivot.position = hip_back_px - pelvis_px
	_leg_back_pivot.z_index = 1
	_pelvis.add_child(_leg_back_pivot)
	_attach_part_sprite(_leg_back_pivot, "ThighBackSprite", part_textures["thigh_back"],
		parts_dict["thigh_back"] as Dictionary, hip_back_px, 1)
	_knee_back_pivot = Node2D.new()
	_knee_back_pivot.name = "KneeBackPivot"
	_knee_back_pivot.position = knee_back_px - hip_back_px
	_leg_back_pivot.add_child(_knee_back_pivot)
	_attach_part_sprite(_knee_back_pivot, "ShinBackSprite", part_textures["shin_back"],
		parts_dict["shin_back"] as Dictionary, knee_back_px, 0)

	# 2) Front leg: HipPivot -> ThighSprite + KneePivot -> ShinSprite
	_leg_front_pivot = Node2D.new()
	_leg_front_pivot.name = "LegFrontPivot"
	_leg_front_pivot.position = hip_front_px - pelvis_px
	_leg_front_pivot.z_index = 2
	_pelvis.add_child(_leg_front_pivot)
	_attach_part_sprite(_leg_front_pivot, "ThighFrontSprite", part_textures["thigh_front"],
		parts_dict["thigh_front"] as Dictionary, hip_front_px, 1)
	_knee_front_pivot = Node2D.new()
	_knee_front_pivot.name = "KneeFrontPivot"
	_knee_front_pivot.position = knee_front_px - hip_front_px
	_leg_front_pivot.add_child(_knee_front_pivot)
	_attach_part_sprite(_knee_front_pivot, "ShinFrontSprite", part_textures["shin_front"],
		parts_dict["shin_front"] as Dictionary, knee_front_px, 0)

	# 3) Torso parented to Pelvis (z = 3, jacket/belt/belly cleanly covers hip joints)
	_torso_pivot = Node2D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector2.ZERO
	_torso_pivot.z_index = 3
	_pelvis.add_child(_torso_pivot)
	_attach_part_sprite(_torso_pivot, "TorsoSprite", part_textures["torso"],
		parts_dict["torso"] as Dictionary, pelvis_px, 0)

	# 4) Back arm parented to TorsoPivot behind torso
	_arm_back_pivot = Node2D.new()
	_arm_back_pivot.name = "ArmBackPivot"
	_arm_back_pivot.position = sh_back_px - pelvis_px
	_arm_back_pivot.z_index = -3
	_torso_pivot.add_child(_arm_back_pivot)
	_attach_part_sprite(_arm_back_pivot, "ArmBackSprite", part_textures["arm_back"],
		parts_dict["arm_back"] as Dictionary, sh_back_px, 0)

	# 5) Head parented to TorsoPivot
	_head_pivot = Node2D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = neck_px - pelvis_px
	_head_pivot.z_index = 1
	_torso_pivot.add_child(_head_pivot)
	_attach_part_sprite(_head_pivot, "HeadSprite", part_textures["head"],
		parts_dict["head"] as Dictionary, neck_px, 0)

	# 6) Front arm parented to TorsoPivot
	_arm_front_pivot = Node2D.new()
	_arm_front_pivot.name = "ArmFrontPivot"
	_arm_front_pivot.position = sh_front_px - pelvis_px
	_arm_front_pivot.z_index = 2
	_torso_pivot.add_child(_arm_front_pivot)
	_attach_part_sprite(_arm_front_pivot, "ArmFrontSprite", part_textures["arm_front"],
		parts_dict["arm_front"] as Dictionary, sh_front_px, 0)

	return true


func _attach_part_sprite(parent: Node2D, node_name: String, tex: Texture2D,
		pmeta: Dictionary, pivot_px: Vector2, z_idx: int) -> void:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture = tex
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.position = Vector2(float(pmeta.get("ox", 0.0)), float(pmeta.get("oy", 0.0))) - pivot_px
	sp.z_index = z_idx
	parent.add_child(sp)


func _build_fallback_sprite() -> void:
	var tex: Texture2D = _load_tex(SPRITE_PATTERN % zombie_type)
	if tex == null:
		tex = _load_tex(SPRITE_PATTERN % "walker")
	var sp := Sprite2D.new()
	sp.name = "Body"
	sp.centered = true
	sp.texture = tex
	if tex != null:
		var th: float = maxf(1.0, float(tex.get_height()))
		var s: float = sprite_height / th
		sp.scale = Vector2(s, s)
		sp.offset = Vector2(0.0, -th * 0.48)
	add_child(sp)
	_fallback_sprite = sp


func tick_zombie(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 5.2)
	_shock_flash = maxf(0.0, _shock_flash - delta * 3.0)
	_hit_react = maxf(0.0, _hit_react - delta * 7.0)
	_head_hit_react = maxf(0.0, _head_hit_react - delta * 6.5)
	_lunge = maxf(0.0, _lunge - delta * 3.4)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)

	if not is_alive:
		return

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick += delta
		if _burn_tick >= 0.35:
			var burn_dmg: float = _burn_dps * _burn_tick
			_burn_tick = 0.0
			take_damage(burn_dmg, true, 0.0, false)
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
		_animate_rig(delta)
		queue_redraw()
		return

	var target_pos: Vector2 = IsoMath.barricade_point(target_t)
	var dist_barricade: float = IsoMath.dist_to_barricade(position)
	var stop_dist: float = 350.0 if _is_howler else (_ranged_stop_dist if _ranged else (30.0 if is_boss else 14.0))

	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_mult = 1.0
	if _haste_timer > 0.0:
		_haste_timer = maxf(0.0, _haste_timer - delta)
		if _haste_timer <= 0.0:
			_haste_mult = 1.0
	if _howl_pulse > 0.0:
		_howl_pulse = maxf(0.0, _howl_pulse - delta * 1.45)

	if dist_barricade > stop_dist:
		_moving = true
		var to_target: Vector2 = target_pos - position
		var dist: float = to_target.length()
		var dir: Vector2 = to_target / maxf(0.001, dist)
		var lateral: Vector2 = Vector2(-dir.y, dir.x)
		var sway_fade: float = clampf((dist_barricade - stop_dist) / 210.0, 0.0, 1.0)
		var sway_v: float = cos(_time * _sway_speed + _sway_phase) * _sway_amp * sway_fade
		var eff_speed: float = _speed * _slow_mult * _haste_mult
		position += (dir * eff_speed + lateral * sway_v * _slow_mult) * delta

		var gait: Dictionary = GAIT_PROFILES.get(zombie_type, GAIT_PROFILES["walker"])
		var base_spd: float = maxf(1.0, float(BASE_SPEEDS.get(zombie_type, 76.0)))
		var freq: float = float(gait.get("freq", 5.0)) * (eff_speed / base_spd)
		_walk_phase += delta * freq
	else:
		_moving = false
		if _is_howler:
			_howl_cd -= delta
			if _howl_cd <= 0.0:
				_howl_cd = float(stats.get("howl_interval", 6.5))
				_howl_pulse = 1.0
				_lunge = 0.85
				howled.emit(self, position, float(stats.get("howl_radius", 380.0)),
					float(stats.get("howl_speed_mult", 1.38)), float(stats.get("howl_duration", 4.5)))
		elif _attack_cd <= 0.0:
			_attack_cd = _attack_interval
			_lunge = 1.0
			_attack_anim_t = 0.44
			if _ranged:
				var volleys: int = maxi(1, int(stats.get("acid_volleys", 1)))
				if is_boss and boss_phase >= 2:
					volleys = maxi(volleys + 2, 5)
				if volleys <= 1:
					spit_fired.emit(get_head_pos(), target_pos + Vector2(0.0, -24.0), _attack_damage)
				else:
					for v in volleys:
						var spread_t: float = clampf(target_t + (float(v) - float(volleys - 1) * 0.5) * 0.16, 0.08, 0.92)
						var aim_b: Vector2 = IsoMath.barricade_point(spread_t) + Vector2(0.0, -24.0)
						spit_fired.emit(get_head_pos(), aim_b, _attack_damage * 0.55)
			else:
				attacked.emit(self, _attack_damage, target_pos)

	if is_boss and boss_phase >= 2:
		_boss_special_cd -= delta
		if _boss_special_cd <= 0.0:
			_boss_special_cd = 11.5
			_lunge = 1.0
			_attack_anim_t = 0.52
			var spec_kind: String = "acid_rain" if zombie_type == "acid_titan" else "slam_summon"
			boss_special.emit(self, spec_kind)

	_animate_rig(delta)
	queue_redraw()


func make_elite() -> void:
	if is_elite or is_boss:
		return
	is_elite = true
	max_hp *= 2.4
	hp = max_hp
	_speed *= 1.24
	_attack_damage *= 1.35
	sprite_height *= 1.12
	hit_radius *= 1.10
	_rig_scale *= 1.12
	if _rig_root != null and is_instance_valid(_rig_root):
		var sign_x: float = -1.0 if _rig_root.scale.x < 0.0 else 1.0
		_rig_root.scale = Vector2(sign_x * _rig_scale, _rig_scale)
	elif _fallback_sprite != null and is_instance_valid(_fallback_sprite):
		_fallback_sprite.scale *= 1.12
	queue_redraw()


func setup_raid_patrol(home_pos: Vector2) -> void:
	position = home_pos
	_patrol_home = home_pos
	_patrol_target = home_pos
	_patrol_wait = randf_range(0.4, 1.6)
	raid_alerted = false


func alert_to_raid() -> void:
	raid_alerted = true


func tick_chase(delta: float, target_pos: Vector2, bounds: Rect2, aggro_range: float = 340.0) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 5.2)
	_shock_flash = maxf(0.0, _shock_flash - delta * 3.0)
	_hit_react = maxf(0.0, _hit_react - delta * 7.0)
	_head_hit_react = maxf(0.0, _head_hit_react - delta * 6.5)
	_lunge = maxf(0.0, _lunge - delta * 3.4)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)

	if not is_alive:
		return

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick += delta
		if _burn_tick >= 0.35:
			var burn_dmg: float = _burn_dps * _burn_tick
			_burn_tick = 0.0
			take_damage(burn_dmg, true, 0.0, false)
			if not is_alive:
				return

	if _knockback_vel.length_squared() > 1.0:
		position += _knockback_vel * delta
		_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
		position.x = clampf(position.x, bounds.position.x, bounds.end.x)
		position.y = clampf(position.y, bounds.position.y, bounds.end.y)

	_attack_cd = maxf(0.0, _attack_cd - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		_moving = false
		_animate_rig(delta)
		queue_redraw()
		return

	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_mult = 1.0

	var to_player: Vector2 = target_pos - position
	var dist_player: float = to_player.length()
	if not raid_alerted and (dist_player <= aggro_range or hp < max_hp - 0.5):
		raid_alerted = true

	var move_goal: Vector2 = target_pos
	var speed_mult: float = 1.0
	if not raid_alerted:
		speed_mult = 0.48
		if _patrol_wait > 0.0:
			_patrol_wait -= delta
			_moving = false
			_animate_rig(delta)
			queue_redraw()
			return
		if position.distance_to(_patrol_target) <= 18.0:
			_patrol_wait = randf_range(0.9, 2.4)
			var ang: float = randf() * TAU
			var rad: float = randf_range(55.0, 140.0)
			_patrol_target = Vector2(
				clampf(_patrol_home.x + cos(ang) * rad, bounds.position.x + 20.0, bounds.end.x - 20.0),
				clampf(_patrol_home.y + sin(ang) * rad * 0.72, bounds.position.y + 20.0, bounds.end.y - 20.0)
			)
			_moving = false
			_animate_rig(delta)
			queue_redraw()
			return
		move_goal = _patrol_target

	var stop_dist: float = (260.0 if _ranged else 54.0) if raid_alerted else 14.0
	var to_goal: Vector2 = move_goal - position
	var dist_goal: float = to_goal.length()

	# Face toward movement/target cleanly (native zombie art faces LEFT)
	if absf(to_goal.x) > 10.0:
		var sx: float = -_rig_scale if to_goal.x > 0.0 else _rig_scale
		if _using_rig and _rig_root != null and is_instance_valid(_rig_root):
			_rig_root.scale.x = sx
		elif _fallback_sprite != null and is_instance_valid(_fallback_sprite):
			var base_s: float = absf(_fallback_sprite.scale.x)
			_fallback_sprite.scale.x = -base_s if to_goal.x > 0.0 else base_s

	if dist_goal > stop_dist:
		_moving = true
		var dir: Vector2 = to_goal / maxf(0.001, dist_goal)
		var eff_speed: float = _speed * _slow_mult * speed_mult * 1.12
		position += dir * eff_speed * delta
		position.x = clampf(position.x, bounds.position.x, bounds.end.x)
		position.y = clampf(position.y, bounds.position.y, bounds.end.y)
		var gait: Dictionary = GAIT_PROFILES.get(zombie_type, GAIT_PROFILES["walker"])
		var base_spd: float = maxf(1.0, float(BASE_SPEEDS.get(zombie_type, 76.0)))
		var freq: float = float(gait.get("freq", 5.0)) * (eff_speed / base_spd)
		_walk_phase += delta * freq
	elif raid_alerted:
		_moving = false
		if _attack_cd <= 0.0:
			_attack_cd = _attack_interval
			_lunge = 1.0
			_attack_anim_t = 0.44
			if _ranged:
				spit_fired.emit(get_head_pos(), target_pos + Vector2(0.0, -32.0), _attack_damage)
			else:
				attacked.emit(self, _attack_damage, target_pos)

	_animate_rig(delta)
	queue_redraw()


func _animate_rig(_delta: float) -> void:
	var tint: Color = Color(1.24, 0.80, 0.76, 1.0) if is_elite else Color.WHITE
	if _burn_timer > 0.0:
		var pulse: float = 0.42 + 0.18 * sin(_time * 18.0)
		tint = tint.lerp(Color(1.42, 0.58, 0.18, 1.0), pulse)
	if _flash > 0.01:
		tint = tint.lerp(Color(1.48, 0.42, 0.36, 1.0), clampf(_flash, 0.0, 1.0))
	if stun_timer > 0.0 or _shock_flash > 0.01:
		var elec: float = maxf(0.55 if stun_timer > 0.0 else 0.0, _shock_flash)
		tint = tint.lerp(Color(0.52, 1.28, 1.60, 1.0), clampf(elec, 0.0, 1.0))

	if not _using_rig or _rig_root == null or not is_instance_valid(_rig_root):
		if _fallback_sprite != null and is_instance_valid(_fallback_sprite):
			var bob_y: float = -absf(sin(_walk_phase)) * (6.5 if _moving else 1.5)
			var lean_rot: float = sin(_walk_phase) * (0.055 if _moving else 0.015) + _hit_react * 0.14 - _lunge * 0.10
			var lunge_v: Vector2 = IsoMath.approach_dir() * (_lunge * 14.0)
			_fallback_sprite.position = Vector2(0.0, -sprite_height * 0.5 + bob_y) + lunge_v
			_fallback_sprite.rotation = lean_rot
			_fallback_sprite.modulate = tint
		return

	var g: Dictionary = GAIT_PROFILES.get(zombie_type, GAIT_PROFILES["walker"])
	var limp: float = float(g.get("limp", 0.0))
	var raw_phase: float = _walk_phase + limp * sin(_walk_phase)
	var s: float = sin(raw_phase)
	var c: float = cos(raw_phase)

	# Normalized stride weight: u = 1.0 -> left-forward peak (natural pose), u = 0.0 -> right-forward peak.
	var u: float = 0.5 * (s + 1.0)
	var move_amt: float = 1.0 if _moving else 0.0

	# 1) Leg hip swings + knee bends (60 FPS smooth alternating left/right steps!)
	var hb_fwd: float = float(g.get("hip_back_fwd", -0.10))
	var hb_back: float = float(g.get("hip_back_back", 0.52))
	var hf_fwd: float = float(g.get("hip_front_fwd", -0.54))
	var hf_back: float = float(g.get("hip_front_back", 0.12))
	var knee_lift: float = float(g.get("knee_lift", 0.40))
	var knee_push: float = float(g.get("knee_push", -0.14))

	var leg_back_rot: float = lerpf(hb_back, hb_fwd, u) * move_amt
	var leg_front_rot: float = lerpf(hf_fwd, hf_back, u) * move_amt

	# Knee bends when swinging forward (c > 0 for leg_back, c < 0 for leg_front), straightens on plant.
	var lb_swing: float = maxf(0.0, c)
	var lf_swing: float = maxf(0.0, -c)
	var lb_knee: float = (lb_swing * knee_lift + (1.0 - u) * knee_push) * move_amt
	var lf_knee: float = (lf_swing * knee_lift + u * knee_push) * move_amt

	# For Runner, natural pose already has leg_back knee bent forward; unbend it as it pushes behind.
	if zombie_type == "runner":
		lb_knee = (-(1.0 - u) * 0.42 + lb_swing * 0.28) * move_amt
		lf_knee = ((1.0 - u) * 0.56 + lf_swing * 0.34) * move_amt

	if _leg_back_pivot != null:
		_leg_back_pivot.rotation = leg_back_rot
	if _leg_front_pivot != null:
		_leg_front_pivot.rotation = leg_front_rot
	if _knee_back_pivot != null:
		_knee_back_pivot.rotation = lb_knee
	if _knee_front_pivot != null:
		_knee_front_pivot.rotation = lf_knee

	# 2) Pelvis vertical bounce (double frequency: rises on passing phase, drops on foot strike)
	var hop_px: float = float(g.get("hop_px", 7.5))
	var sway_px: float = float(g.get("pelvis_sway", 5.0))
	var bounce_y: float = -absf(c) * hop_px * move_amt + sin(_time * 3.2) * 1.8 * (1.0 - move_amt)
	var sway_x: float = s * sway_px * 0.45 * move_amt
	if _pelvis != null:
		_pelvis.position = _pelvis_rest + Vector2(sway_x, bounce_y)

	# 3) Attack windup -> strike overlay
	var atk_torso: float = 0.0
	var atk_arm: float = 0.0
	var atk_head: float = 0.0
	if _attack_anim_t > 0.0:
		var atk_norm: float = clampf(_attack_anim_t / 0.44, 0.0, 1.0)
		if atk_norm > 0.55:
			# Windup: rear back & raise claws
			var w: float = (atk_norm - 0.55) / 0.45
			var smooth_w: float = sin(w * PI * 0.5)
			atk_torso = 0.16 * smooth_w
			atk_arm = 0.68 * smooth_w
			atk_head = 0.18 * smooth_w
		else:
			# Strike: slam claws down & lunge torso forward
			var st: float = 1.0 - (atk_norm / 0.55)
			var snap: float = sin(st * PI)
			atk_torso = -0.22 * snap
			atk_arm = -0.58 * snap
			atk_head = -0.14 * snap

	# 4) Torso lean, rock, breathing & hit recoil
	var torso_lean: float = float(g.get("torso_lean", -0.05)) * move_amt
	var torso_rock: float = s * float(g.get("torso_rock", 0.08)) * move_amt
	var idle_rock: float = sin(_time * 2.6 + _sway_phase) * 0.035 * (1.0 - move_amt)
	if _torso_pivot != null:
		_torso_pivot.rotation = torso_lean + torso_rock + idle_rock + atk_torso + _hit_react * 0.24
		if zombie_type == "bloater":
			var breath: float = 1.0 + sin(_time * 4.4 + raw_phase) * 0.035
			_torso_pivot.scale = Vector2(breath, 2.0 - breath)
		else:
			_torso_pivot.scale = Vector2.ONE

	# 5) Head delayed zombie bob + dramatic headshot snap-back
	var head_nod: float = float(g.get("head_nod", 0.14))
	var head_sway: float = sin(raw_phase - 0.75) * head_nod * move_amt + sin(_time * 3.1) * 0.05 * (1.0 - move_amt)
	if _head_pivot != null:
		_head_pivot.rotation = head_sway + atk_head + _head_hit_react * 0.52 + _hit_react * 0.16

	# 6) Arms: opposite phase to legs for natural counter-balance, plus claw attack swing
	var arm_swing: float = float(g.get("arm_swing", 0.28))
	var arm_reach: float = float(g.get("arm_reach", 0.0))
	var elbow_flex: float = float(g.get("elbow_flex", 0.24))
	var ab_rot: float = (-s * arm_swing + sin(_time * 2.4) * arm_reach) * move_amt + atk_arm * 0.85 + _hit_react * 0.20
	var af_rot: float = (s * arm_swing + cos(_time * 2.1) * arm_reach) * move_amt + atk_arm + _hit_react * 0.28
	if not _moving:
		ab_rot += sin(_time * 3.0) * 0.06
		af_rot += cos(_time * 2.8) * 0.06
	if _arm_back_pivot != null:
		_arm_back_pivot.rotation = ab_rot
	if _arm_front_pivot != null:
		_arm_front_pivot.rotation = af_rot

	# 7) Root lunge displacement & flash/electric tint
	var lunge_dir: Vector2 = IsoMath.approach_dir()
	var lunge_px: float = 24.0 if is_boss else 14.0
	_rig_root.position = lunge_dir * (_lunge * lunge_px)
	_rig_root.rotation = 0.0
	_rig_root.modulate = tint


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

	if _howl_pulse > 0.01:
		var h_u: float = 1.0 - _howl_pulse
		var h_r: float = lerpf(36.0, float(stats.get("howl_radius", 380.0)), h_u)
		draw_set_transform(Vector2(0.0, -18.0), 0.0, Vector2(1.0, 0.52))
		draw_arc(Vector2.ZERO, h_r, 0.0, TAU, 36, Color(1.0, 0.34, 0.16, _howl_pulse * 0.78), 5.0, true)
		draw_arc(Vector2.ZERO, h_r * 0.72, 0.0, TAU, 28, Color(1.0, 0.76, 0.24, _howl_pulse * 0.45), 2.8, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _haste_timer > 0.0:
		var hpulse: float = 0.5 + 0.5 * sin(_time * 9.0)
		draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.46))
		draw_arc(Vector2.ZERO, hit_radius * 1.28, 0.0, TAU, 20, Color(1.0, 0.44, 0.16, 0.45 + 0.35 * hpulse), 2.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_elite:
		var epulse: float = 0.55 + 0.45 * sin(_time * 6.5)
		draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.46))
		draw_arc(Vector2.ZERO, hit_radius * 1.38, 0.0, TAU, 24, Color(0.98, 0.22, 0.16, 0.72 + 0.26 * epulse), 3.4, true)
		draw_arc(Vector2.ZERO, hit_radius * 1.16, 0.0, TAU, 24, Color(0.98, 0.78, 0.24, 0.45 + 0.35 * epulse), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ew: float = 78.0
		var eh: float = 8.0
		var etop: float = -sprite_height - 16.0
		var eratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(-ew * 0.5 - 2.0, etop - 2.0, ew + 4.0, eh + 4.0), Color(0.05, 0.03, 0.03, 0.92))
		draw_rect(Rect2(-ew * 0.5, etop, ew * eratio, eh), Color(1.0, 0.32, 0.18, 1.0))
		draw_rect(Rect2(-ew * 0.5 - 2.0, etop - 2.0, ew + 4.0, eh + 4.0), Color(0.98, 0.78, 0.28, 0.90), false, 1.4)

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
		if boss_phase >= 2:
			var bpulse: float = 0.55 + 0.45 * sin(_time * 8.5)
			draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.46))
			draw_arc(Vector2.ZERO, hit_radius * 1.46, 0.0, TAU, 28, Color(1.0, 0.24, 0.10, 0.78 + 0.20 * bpulse), 4.6, true)
			draw_arc(Vector2.ZERO, hit_radius * 1.24, 0.0, TAU, 28, Color(1.0, 0.76, 0.18, 0.55 + 0.35 * bpulse), 2.6, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var bw: float = 152.0
		var bh: float = 12.0
		var top_y: float = -sprite_height - 22.0
		var ratio_b: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 2.0, top_y - 2.0, bw + 4.0, bh + 4.0), Color(0.05, 0.04, 0.04, 0.90))
		draw_rect(Rect2(-bw * 0.5, top_y, bw * ratio_b, bh), Color(1.0, 0.38, 0.10, 1.0) if boss_phase >= 2 else Color(0.94, 0.18, 0.14, 1.0))
		# 50% Phase 2 threshold notch
		draw_line(Vector2(0.0, top_y - 2.0), Vector2(0.0, top_y + bh + 2.0), Color(0.98, 0.84, 0.34, 0.95), 2.0)


func take_damage(amount: float, is_headshot: bool = false, knockback: float = 0.0, shock: bool = false, armor_pierce: float = 0.0) -> void:
	if not is_alive or amount <= 0.0:
		return
	var applied: float = amount
	if not is_headshot:
		var raw_armor: float = clampf(float(stats.get("armor", 0.0)), 0.0, 0.80)
		var eff_armor: float = raw_armor * (1.0 - clampf(armor_pierce, 0.0, 1.0))
		applied *= 1.0 - eff_armor
		if _has_shield and eff_armor >= 0.45:
			shield_deflected.emit(get_body_pos())
	hp = maxf(0.0, hp - applied)
	_flash = 1.0
	_hit_react = 1.0
	if is_headshot:
		_head_hit_react = 1.0
	if shock:
		_shock_flash = 0.9
	if knockback > 0.0:
		var kb_scale: float = 0.18 if is_boss else (0.45 if zombie_type == "brute" else 1.0)
		_knockback_vel += IsoMath.fire_dir() * (knockback * 2.8 * kb_scale)
	if hp <= 0.0:
		_die(is_headshot)
	elif is_boss and boss_phase == 1 and hp <= max_hp * 0.50:
		boss_phase = 2
		_speed *= 1.28
		_attack_interval = maxf(0.55, _attack_interval * 0.78)
		_attack_damage *= 1.18
		_boss_special_cd = 1.6
		boss_enraged.emit(self)
	queue_redraw()


func apply_stagger(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	var mult: float = 0.30 if is_boss else (0.60 if zombie_type == "brute" else 1.0)
	stun_timer = maxf(stun_timer, duration * mult)
	_hit_react = maxf(_hit_react, 1.2)
	queue_redraw()


func apply_stun(duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	var mult: float = 0.35 if is_boss else 1.0
	stun_timer = maxf(stun_timer, duration * mult)
	_shock_flash = 1.0
	queue_redraw()


func apply_burn(dps: float, duration: float) -> void:
	if not is_alive or dps <= 0.0 or duration <= 0.0:
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)
	queue_redraw()


func apply_slow(speed_mult: float, duration: float) -> void:
	if not is_alive or duration <= 0.0:
		return
	var clamped: float = clampf(speed_mult, 0.25, 1.0)
	if is_boss:
		clamped = lerpf(clamped, 1.0, 0.45)
	_slow_mult = minf(_slow_mult, clamped)
	_slow_timer = maxf(_slow_timer, duration)


func apply_haste(speed_mult: float, duration: float) -> void:
	if not is_alive or duration <= 0.0 or speed_mult <= 1.0:
		return
	_haste_mult = maxf(_haste_mult, clampf(speed_mult, 1.0, 1.65))
	_haste_timer = maxf(_haste_timer, duration)
	queue_redraw()


func _die(was_headshot: bool) -> void:
	if not is_alive:
		return
	is_alive = false
	hp = 0.0
	_death_timer = DEATH_DURATION
	set_process(true)
	var reward: int = int(stats.get("scrap_reward", 10)) * (2 if is_elite else 1)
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


static func _vec2(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		var arr: Array = raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	if raw is Vector2:
		return raw as Vector2
	return Vector2.ZERO


static func _load_rig_meta() -> Dictionary:
	if not _rig_meta_cache.is_empty():
		return _rig_meta_cache
	if not FileAccess.file_exists(RIG_META_PATH):
		return {}
	var text: String = FileAccess.get_file_as_string(RIG_META_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_rig_meta_cache = parsed as Dictionary
	return _rig_meta_cache


static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[path] = tex
	return tex
