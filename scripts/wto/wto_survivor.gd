class_name WtoSurvivor
extends Node2D

## Hand-drawn 2D survivor / ally / auto-turret for the "Wipe Them Out!" diorama.
## One feet-anchored Sprite2D is animated (walk bob, breathing, recoil, aim lean)
## so the character never stands still like a T-pose, plus a drawn contact
## shadow and reload ring, and a muzzle-flash layer that sits above the sprite.

signal fired(shooter: Node2D, weapon_id: String, muzzle_pos: Vector2, target_pos: Vector2, stats: Dictionary)
signal melee_shoved(origin: Vector2, radius: float, damage: float)
signal reload_started(duration: float)
signal reload_finished()
signal weapon_swapped(slot_index: int, weapon_id: String)
signal dry_fired()

const PLAYER_HEIGHT := 152.0
const TURRET_HEIGHT := 114.0
const MAX_LEAN_DEG := 28.0
const MAX_ARM_AIM_DEG := 46.0
const AIM_HOLD_DURATION := 0.55
const MELEE_RADIUS := 78.0
const MELEE_COOLDOWN := 0.85
const MELEE_DAMAGE := 26.0
const SURVIVOR_RIG_META_PATH := "res://assets/wto/survivor_rig/rig_meta.json"
const WEAPON_ARMS_META_PATH := "res://assets/wto/survivor_rig/weapon_arms_meta.json"
const TURRET_RIG_META_PATH := "res://assets/wto/survivor_rig/turret/turret_meta.json"
const TURRET_BASE_TEX_PATH := "res://assets/wto/survivor_rig/turret/base.png"
const TURRET_HEAD_TEX_PATH := "res://assets/wto/survivor_rig/turret/head.png"
const SURVIVOR_RIG_PART_PATTERN := "res://assets/wto/survivor_rig/%s/%s.png"

const REX_RIFLE_FRAMES: Array[String] = [
	"res://assets/wto/anim/rex_rifle_0.png",
	"res://assets/wto/anim/rex_rifle_1.png",
	"res://assets/wto/anim/rex_rifle_2.png",
	"res://assets/wto/anim/rex_rifle_3.png",
]

## Weapon id -> hand-drawn sprite. Allies alternate Dax / Mia by slot parity.
const SPRITE_PATHS: Dictionary = {
	"pistol": "res://assets/wto/rex_pistol.png",
	"shotgun": "res://assets/wto/rex_rifle.png",
	"smg": "res://assets/wto/rex_rifle.png",
	"rifle": "res://assets/wto/rex_rifle.png",
	"assault_rifle": "res://assets/wto/rex_rifle.png",
	"sniper": "res://assets/wto/rex_rifle.png",
	"flamethrower": "res://assets/wto/rex_rpg.png",
	"rpg": "res://assets/wto/rex_rpg.png",
	"dax": "res://assets/wto/dax_smg.png",
	"mia": "res://assets/wto/mia_rifle.png",
	"turret": "res://assets/wto/turret.png",
}

## Muzzle anchor as a fraction of the rendered sprite height, measured from the
## feet anchor. Tuned per hand-drawn sprite so the flash sits on the barrel.
const MUZZLE_FRACTIONS: Dictionary = {
	"rex_pistol": Vector2(0.291, -0.713),
	"rex_rifle": Vector2(0.324, -0.596),
	"rex_rifle_0": Vector2(0.303, -0.512),
	"rex_rifle_1": Vector2(0.357, -0.717),
	"rex_rifle_2": Vector2(0.303, -0.533),
	"rex_rifle_3": Vector2(0.294, -0.403),
	"rex_rpg": Vector2(0.356, -0.603),
	"dax_smg": Vector2(0.258, -0.601),
	"mia_rifle": Vector2(0.339, -0.568),
	"turret": Vector2(0.500, -0.568),
}

## Natural drawn barrel angle (degrees clockwise from +X) for each sprite.
const BARREL_BASE_ANGLE_DEG: Dictionary = {
	"rex_pistol": 15.0,
	"rex_rifle": 19.0,
	"rex_rifle_0": 24.0,
	"rex_rifle_1": 7.0,
	"rex_rifle_2": 24.0,
	"rex_rifle_3": 36.0,
	"rex_rpg": 12.0,
	"dax_smg": 8.0,
	"mia_rifle": 21.0,
	"turret": 6.0,
}

const ELLIPSE_Y_SCALE := 0.34


class MuzzleFlash extends Node2D:
	var strength: float = 1.0
	var flash_dir: Vector2 = Vector2.RIGHT
	var flash_seed: int = 0

	func _draw() -> void:
		if strength <= 0.0:
			return
		var s: float = clampf(strength, 0.0, 1.0)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = flash_seed
		var angle: float = flash_dir.angle()
		var gold: Color = Color(1.0, 0.72, 0.22, 0.78 * s)
		var core: Color = Color(1.0, 0.97, 0.74, 0.96 * s)
		for _i in 4:
			var a: float = angle + rng.randf_range(-0.62, 0.62)
			var dist: float = rng.randf_range(9.0, 23.0) * s
			draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * dist, gold, rng.randf_range(2.0, 3.8), true)
		draw_circle(Vector2.ZERO, 7.5 * s, core)
		draw_circle(Vector2.ZERO, 13.0 * s, Color(1.0, 0.85, 0.42, 0.30 * s))


class WeaponAttachLayer extends Node2D:
	var weapon_id: String = "pistol"
	var installed: Dictionary = {}
	var mounts: Dictionary = {}
	var barrel_rad: float = 0.24
	var unit_scale: float = 1.0

	func configure(p_wid: String, p_installed: Dictionary, p_mounts: Dictionary, p_barrel_rad: float, p_scale: float) -> void:
		weapon_id = p_wid
		installed = p_installed.duplicate()
		mounts = p_mounts.duplicate(true)
		barrel_rad = p_barrel_rad
		unit_scale = p_scale
		queue_redraw()

	func _draw() -> void:
		WtoSurvivor.draw_weapon_attachments(self, weapon_id, installed, mounts, barrel_rad, unit_scale, false)


static func draw_weapon_attachments(ci: CanvasItem, p_weapon_id: String, installed: Dictionary,
		mounts: Dictionary, barrel_rad: float, s: float, show_preview_laser: bool = false) -> void:
	var ink := Color(0.08, 0.06, 0.06, 1.0)
	var metal_dark := Color(0.16, 0.18, 0.21, 1.0)
	var metal_mid := Color(0.32, 0.36, 0.41, 1.0)
	var metal_hi := Color(0.58, 0.63, 0.69, 1.0)
	var axis := Vector2(cos(barrel_rad), sin(barrel_rad))
	var perp := Vector2(-axis.y, axis.x) # downward relative to barrel (+Y when barrel_rad == 0)

	# 1. Heavy Barrel (reinforced fluted barrel sleeve / RPG warhead band / flamethrower pressure collar)
	if bool(installed.get("heavy_barrel", false)) and mounts.has("heavy_barrel"):
		var bp: Vector2 = mounts["heavy_barrel"]
		ci.draw_set_transform(bp, barrel_rad, Vector2.ONE)
		if p_weapon_id == "rpg":
			# Reinforced high-explosive warhead jacket + gold band
			var box := Rect2(-10.0 * s, -9.0 * s, 20.0 * s, 18.0 * s)
			ci.draw_rect(box, Color(0.28, 0.34, 0.20, 1.0))
			ci.draw_rect(Rect2(-4.0 * s, -8.5 * s, 8.0 * s, 17.0 * s), Color(0.92, 0.68, 0.18, 1.0))
			ci.draw_rect(box, ink, false, maxf(1.4, 2.0 * s))
		else:
			var blen: float = (18.0 if p_weapon_id == "pistol" else 28.0) * s
			var bh: float = (6.5 if p_weapon_id == "pistol" else 8.0) * s
			var brect := Rect2(-blen * 0.5, -bh * 0.5, blen, bh)
			ci.draw_rect(brect, metal_dark)
			ci.draw_line(Vector2(-blen * 0.44, -bh * 0.22), Vector2(blen * 0.44, -bh * 0.22), metal_hi, maxf(1.2, 1.6 * s))
			ci.draw_rect(brect, ink, false, maxf(1.3, 1.8 * s))
			# Ribbed cooling bands
			for rx in [-0.25, 0.0, 0.25]:
				ci.draw_line(Vector2(blen * rx, -bh * 0.45), Vector2(blen * rx, bh * 0.45), ink, maxf(1.1, 1.5 * s))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Flash Hider (slotted tactical muzzle brake / flash suppressor at barrel tip)
	if bool(installed.get("flash_hider", false)) and mounts.has("flash_hider"):
		var mp: Vector2 = mounts["flash_hider"]
		ci.draw_set_transform(mp, barrel_rad, Vector2.ONE)
		var fh_rect := Rect2(-2.0 * s, -4.6 * s, 15.0 * s, 9.2 * s)
		ci.draw_rect(fh_rect, metal_dark)
		ci.draw_rect(Rect2(1.0 * s, -2.6 * s, 4.0 * s, 5.2 * s), metal_hi)
		ci.draw_rect(Rect2(7.0 * s, -2.6 * s, 4.0 * s, 5.2 * s), metal_hi)
		ci.draw_rect(fh_rect, ink, false, maxf(1.3, 1.8 * s))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Extended Magazine / Extended Shotgun Shell Tube / Twin Flamethrower Tank
	if bool(installed.get("extended_mag", false)) and mounts.has("extended_mag"):
		var egp: Vector2 = mounts["extended_mag"]
		ci.draw_set_transform(egp, barrel_rad, Vector2.ONE)
		if p_weapon_id == "shotgun":
			# Extended under-barrel shell tube extending forward
			var tube := Rect2(-4.0 * s, -3.5 * s, 26.0 * s, 7.0 * s)
			ci.draw_rect(tube, metal_mid)
			ci.draw_line(Vector2(-2.0 * s, -1.5 * s), Vector2(20.0 * s, -1.5 * s), metal_hi, maxf(1.1, 1.4 * s))
			ci.draw_rect(tube, ink, false, maxf(1.3, 1.8 * s))
		elif p_weapon_id == "flamethrower":
			# Oversized pressurized twin auxiliary fuel canister underneath
			var tank := Rect2(-22.0 * s, -4.0 * s, 44.0 * s, 14.0 * s)
			ci.draw_rect(tank, Color(0.76, 0.28, 0.12, 1.0))
			ci.draw_line(Vector2(-16.0 * s, -1.0 * s), Vector2(16.0 * s, -1.0 * s), Color(0.95, 0.56, 0.24, 1.0), maxf(1.5, 2.2 * s))
			for tx in [-10.0, 0.0, 10.0]:
				ci.draw_line(Vector2(tx * s, -3.5 * s), Vector2((tx - 3.0) * s, 9.5 * s), Color(0.96, 0.80, 0.22, 1.0), maxf(1.4, 2.0 * s))
			ci.draw_rect(tank, ink, false, maxf(1.4, 2.0 * s))
		else:
			# Extended tactical magazine / drum baseplate protruding downward
			var mag_w: float = (7.5 if p_weapon_id == "pistol" else 11.0) * s
			var mag_h: float = (13.0 if p_weapon_id == "pistol" else 18.0) * s
			var mag_poly := PackedVector2Array([
				Vector2(-mag_w * 0.5, -2.0 * s),
				Vector2(mag_w * 0.5, -2.0 * s),
				Vector2(mag_w * 0.65, mag_h),
				Vector2(-mag_w * 0.35, mag_h),
			])
			ci.draw_colored_polygon(mag_poly, metal_mid)
			ci.draw_polyline(PackedVector2Array([mag_poly[0], mag_poly[1], mag_poly[2], mag_poly[3], mag_poly[0]]), ink, maxf(1.3, 1.8 * s), true)
			# Polymer basepad accent
			ci.draw_line(mag_poly[3] + Vector2(0.0, -2.0 * s), mag_poly[2] + Vector2(0.0, -2.0 * s), Color(0.86, 0.64, 0.24, 1.0), maxf(1.4, 2.2 * s))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Red Dot Optic (reflex sight housing on top rail with glowing crimson LED dot!)
	if bool(installed.get("red_dot", false)) and mounts.has("red_dot"):
		var rp: Vector2 = mounts["red_dot"]
		ci.draw_set_transform(rp, barrel_rad, Vector2.ONE)
		var rw: float = (13.0 if p_weapon_id == "pistol" else 19.0) * s
		var rh: float = (9.0 if p_weapon_id == "pistol" else 12.0) * s
		# Rail mount base
		var base_r := Rect2(-rw * 0.5, -3.5 * s, rw, 4.0 * s)
		ci.draw_rect(base_r, metal_dark)
		ci.draw_rect(base_r, ink, false, maxf(1.2, 1.6 * s))
		# Reflex optic hood
		var hood_r := Rect2(-rw * 0.44, -rh, rw * 0.88, rh - 2.5 * s)
		ci.draw_rect(hood_r, Color(0.14, 0.16, 0.19, 0.96))
		ci.draw_rect(Rect2(-rw * 0.30, -rh + 2.0 * s, rw * 0.60, rh - 5.5 * s), Color(0.24, 0.44, 0.54, 0.55))
		ci.draw_rect(hood_r, ink, false, maxf(1.3, 1.8 * s))
		# Glowing red LED reticle dot inside the lens!
		var dot_pos := Vector2(0.0, -rh * 0.55)
		ci.draw_circle(dot_pos, maxf(1.6, 2.2 * s), Color(1.0, 0.14, 0.10, 0.96))
		ci.draw_circle(dot_pos, maxf(3.0, 4.4 * s), Color(1.0, 0.18, 0.12, 0.32))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Underbarrel Tactical Laser Sight Module (with glowing red emitter lens)
	if bool(installed.get("laser", false)) and mounts.has("laser"):
		var lp: Vector2 = mounts["laser"]
		ci.draw_set_transform(lp, barrel_rad, Vector2.ONE)
		var lw: float = (13.0 if p_weapon_id == "pistol" else 18.0) * s
		var lh: float = (6.5 if p_weapon_id == "pistol" else 7.5) * s
		var lrect := Rect2(-lw * 0.5, -lh * 0.35, lw, lh)
		ci.draw_rect(lrect, metal_dark)
		ci.draw_line(Vector2(-lw * 0.38, -lh * 0.1), Vector2(lw * 0.25, -lh * 0.1), metal_hi, maxf(1.1, 1.4 * s))
		ci.draw_rect(lrect, ink, false, maxf(1.3, 1.8 * s))
		# Emitter diode lens at front tip
		var emit_p := Vector2(lw * 0.52, lh * 0.15)
		ci.draw_circle(emit_p, maxf(1.6, 2.1 * s), Color(1.0, 0.16, 0.12, 1.0))
		ci.draw_circle(emit_p, maxf(3.4, 4.6 * s), Color(1.0, 0.12, 0.08, 0.34))
		if show_preview_laser:
			var beam_len: float = 175.0 * s
			ci.draw_line(emit_p, emit_p + Vector2(beam_len, 0.0), Color(1.0, 0.12, 0.08, 0.24), maxf(3.2, 4.2 * s), true)
			ci.draw_line(emit_p, emit_p + Vector2(beam_len, 0.0), Color(1.0, 0.26, 0.20, 0.85), maxf(1.2, 1.5 * s), true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var role: String = "player"
var survivor_name: String = "Rex"
var weapon_id: String = "pistol"
var stats: Dictionary = {}
var mag: int = 0
var reserve: int = 0
var is_reloading: bool = false
var lane_t: float = 0.45
var auto_aim: bool = false
var input_enabled: bool = true
var aim_pos: Vector2 = Vector2.ZERO

var ally_index: int = -1
var target_priority: String = "closest"
var auto_reload: bool = true
var accuracy: float = 0.78
var sprite_height: float = PLAYER_HEIGHT
var aim_lean: float = 0.0

static var _surv_rig_meta_cache: Dictionary = {}
static var _weapon_arms_meta_cache: Dictionary = {}
static var _turret_rig_meta_cache: Dictionary = {}
static var _surv_tex_cache: Dictionary = {}
var _turret_range_bonus: float = 0.0

var _rig: Node2D = null
var _sprite: Sprite2D = null
var _rig_parts_root: Node2D = null
var _pelvis_pivot: Node2D = null
var _body_pivot: Node2D = null
var _arm_pivot: Node2D = null
var _leg_back_pivot: Node2D = null
var _knee_back_pivot: Node2D = null
var _leg_front_pivot: Node2D = null
var _knee_front_pivot: Node2D = null
var _muzzle_marker: Node2D = null
var _laser_marker: Node2D = null
var _attach_visual: WeaponAttachLayer = null
var _rig_mounts_local: Dictionary = {}
var _using_rig: bool = false
var _rig_key: String = ""
var _rig_scale: float = 0.45
var _rig_pelvis_rest: Vector2 = Vector2.ZERO
var _rig_shoulder_rest: Vector2 = Vector2.ZERO
var _rig_barrel_base_deg: float = 15.0
var _arm_aim_deg: float = 0.0
var _flash_layer: MuzzleFlash = null
var _texture: Texture2D = null
var _sprite_path: String = ""
var _muzzle_local: Vector2 = Vector2(24.0, -66.0)
var _aim_dir: Vector2 = IsoMath.fire_dir()
var _facing: float = 1.0
var _has_aim: bool = false
var _fire_cooldown: float = 0.0
var _fire_rate_mult: float = 1.0
var _reload_timer: float = 0.0
var _reload_duration: float = 1.2
var _recoil_kick: float = 0.0
var _aim_hold_timer: float = 0.0
var _flash_timer: float = 0.0
var _flash_dir: Vector2 = IsoMath.fire_dir()
var _flash_seed: int = 0
var _melee_timer: float = 0.0
var _melee_cooldown: float = 0.0
var _walk_phase: float = 0.0
var _walk_impulse: float = 0.0
var _breath_phase: float = 0.0
var _anim_time: float = 0.0
var _phase_offset: float = 0.0
var _applied_lane_t: float = -1.0
var _last_weapon_id: String = ""
var _ammo_initialised: bool = false
var free_roam: bool = false


func _ready() -> void:
	_ensure_nodes()
	queue_redraw()


func _process(delta: float) -> void:
	_ensure_nodes()
	var dt: float = clampf(delta, 0.0, 0.1)
	_anim_time += dt
	_breath_phase += dt * 1.65
	_fire_cooldown = maxf(0.0, _fire_cooldown - dt)
	_melee_cooldown = maxf(0.0, _melee_cooldown - dt)
	_melee_timer = maxf(0.0, _melee_timer - dt)
	_flash_timer = maxf(0.0, _flash_timer - dt)
	_aim_hold_timer = maxf(0.0, _aim_hold_timer - dt)
	_recoil_kick = maxf(0.0, _recoil_kick - dt * 14.0)
	_walk_impulse = maxf(0.0, _walk_impulse - dt * 2.2)
	_update_reload(dt)
	_sync_lane()
	_update_lean(dt)
	_update_animation(dt)
	_update_flash_layer()
	queue_redraw()


func setup_player() -> void:
	_ensure_nodes()
	role = "player"
	survivor_name = "Rex"
	ally_index = -1
	weapon_id = _read_player_weapon_id()
	lane_t = IsoMath.PLAYER_LANE_T
	_applied_lane_t = lane_t
	global_position = IsoMath.survivor_point(lane_t)
	auto_aim = false
	input_enabled = true
	auto_reload = true
	accuracy = 1.0
	_fire_rate_mult = 1.0
	sprite_height = PLAYER_HEIGHT
	_after_setup()


func setup_ally(ally_index: int, p_name: String, p_weapon_id: String) -> void:
	_ensure_nodes()
	role = "ally"
	self.ally_index = clampi(ally_index, 0, 3)
	survivor_name = p_name if not p_name.strip_edges().is_empty() else _default_ally_name(self.ally_index)
	weapon_id = p_weapon_id if GameData.WEAPONS.has(p_weapon_id) else "pistol"
	lane_t = float(IsoMath.ALLY_LANE_TS[self.ally_index])
	_applied_lane_t = lane_t
	global_position = IsoMath.survivor_point(lane_t)
	auto_aim = true
	input_enabled = false
	auto_reload = true
	sprite_height = PLAYER_HEIGHT
	accuracy = 0.72
	_fire_rate_mult = 1.0
	_read_ally_profile(self.ally_index)
	_after_setup()


func setup_turret() -> void:
	_ensure_nodes()
	role = "turret"
	survivor_name = "Auto-Turret"
	weapon_id = "smg"
	ally_index = -1
	lane_t = 0.0
	_applied_lane_t = 0.0
	global_position = IsoMath.TURRET_POS
	auto_aim = true
	input_enabled = false
	auto_reload = true
	accuracy = 0.90
	_fire_rate_mult = 1.25
	sprite_height = TURRET_HEIGHT
	_after_setup()


func refresh_weapon() -> void:
	_ensure_nodes()
	if role == "turret":
		weapon_id = "smg"
	elif role == "player":
		weapon_id = _read_player_weapon_id()
	stats = _build_stats()
	var weapon_changed: bool = _last_weapon_id != weapon_id
	_last_weapon_id = weapon_id
	var mag_size: int = maxi(1, _stat_int("mag_size", 1))
	_reload_duration = maxf(0.1, _stat_float("reload_time", 1.2))
	if weapon_changed:
		is_reloading = false
		_reload_timer = 0.0
	if role == "turret":
		mag = mag_size
		reserve = 9999
	elif role == "ally":
		mag = mag_size
		reserve = 9999
	else:
		_apply_player_ammo(mag_size)
	_ammo_initialised = true
	_apply_sprite()
	queue_redraw()


func set_aim_pos(pos: Vector2) -> void:
	aim_pos = pos
	_has_aim = true
	var shoulder: Vector2 = global_position + Vector2(0.0, -sprite_height * 0.64)
	var to_pos: Vector2 = pos - shoulder
	if to_pos.length_squared() > 4.0:
		_aim_dir = to_pos.normalized()
	if role == "turret":
		_facing = 1.0
	elif to_pos.x < -24.0:
		_facing = -1.0
	elif to_pos.x > 24.0:
		_facing = 1.0


func get_muzzle_pos() -> Vector2:
	_ensure_nodes()
	if _using_rig and _muzzle_marker != null and is_instance_valid(_muzzle_marker):
		return _muzzle_marker.global_position
	if _rig == null or not is_instance_valid(_rig):
		return global_position + Vector2(0.0, -sprite_height * 0.6)
	return _rig.to_global(_muzzle_local)


func has_laser_sight() -> bool:
	return bool(stats.get("has_laser", false))


func has_flash_hider() -> bool:
	return bool(stats.get("has_flash_hider", false))


func get_laser_origin() -> Vector2:
	_ensure_nodes()
	if _using_rig and _laser_marker != null and is_instance_valid(_laser_marker):
		return _laser_marker.global_position
	return get_muzzle_pos() + Vector2(0.0, 4.0)


func get_laser_dir() -> Vector2:
	if _using_rig and _arm_pivot != null and is_instance_valid(_arm_pivot):
		var local_v := Vector2(cos(deg_to_rad(_rig_barrel_base_deg)), sin(deg_to_rad(_rig_barrel_base_deg)))
		var p0: Vector2 = _arm_pivot.to_global(Vector2.ZERO)
		var p1: Vector2 = _arm_pivot.to_global(local_v * 40.0)
		var d: Vector2 = p1 - p0
		if d.length_squared() > 0.01:
			return d.normalized()
	return _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else IsoMath.fire_dir()


func try_fire(target_pos: Vector2, from_auto_ai: bool = false) -> bool:
	_ensure_nodes()
	if is_reloading:
		return false
	if _fire_cooldown > 0.0:
		return false
	var mag_size: int = maxi(1, _stat_int("mag_size", 1))
	if mag <= 0:
		dry_fired.emit()
		_fire_cooldown = 0.18
		if auto_reload:
			start_reload()
		return false
	mag = maxi(0, mag - 1)
	var auto_penalty: float = 0.80 if (from_auto_ai and role == "player") else 1.0
	var rate: float = maxf(0.05, _stat_float("fire_rate", 2.0) * _fire_rate_mult * auto_penalty)
	_fire_cooldown = 1.0 / rate
	_aim_hold_timer = AIM_HOLD_DURATION
	_flash_timer = 0.07
	_flash_seed = int(_anim_time * 1000.0) + randi() % 997
	_recoil_kick = clampf(_stat_float("recoil", 2.0) * 0.22, 0.32, 1.35)
	set_aim_pos(target_pos)
	_sync_rifle_frame(0.0)
	_update_lean(0.35)
	if _using_rig and _rig_parts_root != null and is_instance_valid(_rig_parts_root):
		_rig_parts_root.scale = Vector2((1.0 if role == "turret" else _facing) * _rig_scale, _rig_scale)
		if _arm_pivot != null and is_instance_valid(_arm_pivot):
			_arm_pivot.rotation = deg_to_rad(_arm_aim_deg)
	elif _rig != null and is_instance_valid(_rig):
		_rig.scale.x = _facing * absf(_rig.scale.x) if absf(_rig.scale.x) > 0.01 else _facing
		_rig.rotation = deg_to_rad(aim_lean) * _facing
	var muzzle: Vector2 = get_muzzle_pos()
	var shot_dir: Vector2 = target_pos - muzzle
	if shot_dir.length_squared() > 1.0:
		_flash_dir = shot_dir.normalized()
	else:
		_flash_dir = IsoMath.fire_dir()
	fired.emit(self, weapon_id, muzzle, target_pos, stats)
	_sync_ammo_to_state()
	if mag <= 0 and auto_reload:
		start_reload()
	return true


func start_reload() -> bool:
	_ensure_nodes()
	if is_reloading:
		return false
	var mag_size: int = maxi(1, _stat_int("mag_size", 1))
	if mag >= mag_size:
		return false
	if reserve <= 0:
		return false
	is_reloading = true
	_reload_duration = maxf(0.1, _stat_float("reload_time", 1.2))
	_reload_timer = _reload_duration
	reload_started.emit(_reload_duration)
	return true


func select_slot(slot_index: int) -> bool:
	_ensure_nodes()
	if role != "player":
		return false
	var game_state: Node = _get_game_state()
	if game_state == null:
		return false
	var raw_slots: Variant = game_state.get("equipped_slots")
	if not (raw_slots is Array):
		return false
	var slots: Array = raw_slots as Array
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var target_weapon: String = String(slots[slot_index])
	if target_weapon.is_empty():
		return false
	var current_slot: int = int(game_state.get("active_slot"))
	if slot_index == current_slot and target_weapon == weapon_id:
		return false
	weapon_id = target_weapon
	game_state.set("active_slot", slot_index)
	refresh_weapon()
	weapon_swapped.emit(slot_index, weapon_id)
	return true


func swap_weapon() -> void:
	_ensure_nodes()
	if role != "player":
		return
	var game_state: Node = _get_game_state()
	var slots: Array = []
	var active_slot: int = 0
	if game_state != null:
		var raw_slots: Variant = game_state.get("equipped_slots")
		if raw_slots is Array:
			slots = raw_slots as Array
		var raw_active: Variant = game_state.get("active_slot")
		if raw_active is int:
			active_slot = int(raw_active)
	if slots.size() < 2:
		return
	for step in slots.size():
		var candidate: int = (active_slot + 1 + step) % slots.size()
		var candidate_id: String = String(slots[candidate])
		if not candidate_id.is_empty() and candidate != active_slot:
			select_slot(candidate)
			return


func try_melee() -> bool:
	if _melee_cooldown > 0.0:
		return false
	if is_reloading:
		return false
	_melee_cooldown = MELEE_COOLDOWN
	_melee_timer = 0.24
	_walk_impulse = maxf(_walk_impulse, 0.35)
	_recoil_kick = 1.6
	var shove_origin: Vector2 = global_position + _aim_dir * 16.0 + Vector2(0.0, -sprite_height * 0.35)
	var damage: float = MELEE_DAMAGE + _stat_float("knockback", 0.0) * 0.4
	melee_shoved.emit(shove_origin, MELEE_RADIUS, damage)
	return true


func tick_ai(delta: float, zombies: Array) -> void:
	_ensure_nodes()
	var dt: float = clampf(delta, 0.0, 0.1)
	if role == "player" and not auto_aim:
		return
	var target: Node2D = _pick_target(zombies)
	if target == null:
		if _has_aim:
			_settle_aim(dt)
		return
	var body: Vector2 = _target_body(target)
	var head: Vector2 = _target_head(target)
	# Auto-Aim aims at center mass (manual aiming earns headshots & combo!)
	if role == "player":
		set_aim_pos(body)
	else:
		set_aim_pos(head if global_position.distance_squared_to(head) < global_position.distance_squared_to(body) else body)
	var aim_vec: Vector2 = aim_pos - get_muzzle_pos()
	if aim_vec.length_squared() < 1.0:
		return
	var distance: float = aim_vec.length()
	if distance > _ai_range():
		return
	var spread_rad: float = deg_to_rad(_stat_float("spread_deg", 2.0))
	var wobble_scale: float = 1.65 if role == "player" else (1.35 - clampf(accuracy, 0.35, 1.0))
	var wobble: float = spread_rad * wobble_scale * randf_range(-1.0, 1.0)
	var aim_point: Vector2 = get_muzzle_pos() + aim_vec.rotated(wobble)
	try_fire(aim_point, role == "player")


func get_reload_progress() -> float:
	if not is_reloading:
		return 0.0
	if _reload_duration <= 0.001:
		return 1.0
	return clampf(1.0 - _reload_timer / _reload_duration, 0.0, 1.0)


func get_active_sprite_path() -> String:
	if role == "turret":
		return String(SPRITE_PATHS["turret"])
	if role == "ally":
		if ally_index % 2 == 0:
			return String(SPRITE_PATHS["dax"])
		return String(SPRITE_PATHS["mia"])
	return String(SPRITE_PATHS.get(weapon_id, SPRITE_PATHS["pistol"]))


func set_lane_t(p_t: float) -> void:
	lane_t = clampf(p_t, IsoMath.PLAYER_LANE_MIN, IsoMath.PLAYER_LANE_MAX)
	if role == "player":
		_walk_impulse = 1.0


func move_lane(axis: float, delta: float) -> void:
	if role != "player":
		return
	if absf(axis) < 0.01:
		return
	var speed_mult: float = clampf(_stat_float("move_speed_mult", 1.0), 0.75, 1.6)
	var step: float = axis * delta * 0.42 * speed_mult
	lane_t = clampf(lane_t + step, IsoMath.PLAYER_LANE_MIN, IsoMath.PLAYER_LANE_MAX)
	_walk_impulse = 1.0


func get_spread_px(distance: float) -> float:
	var spread_rad: float = deg_to_rad(_stat_float("spread_deg", 2.0))
	return tan(spread_rad) * maxf(0.0, distance)


func _after_setup() -> void:
	_anim_time = randf() * 10.0
	_breath_phase = randf() * TAU
	_phase_offset = randf() * TAU
	_aim_dir = IsoMath.fire_dir()
	aim_pos = global_position + _aim_dir * 200.0
	_has_aim = true
	refresh_weapon()
	_apply_sprite()
	queue_redraw()


func _build_stats() -> Dictionary:
	if role == "player" or role == "ally":
		var game_state: Node = _get_game_state()
		if game_state != null and game_state.has_method("get_weapon_stats"):
			var live_stats: Variant = game_state.call("get_weapon_stats", weapon_id)
			if live_stats is Dictionary and not (live_stats as Dictionary).is_empty():
				return (live_stats as Dictionary).duplicate(true)
	var base: Dictionary = GameData.get_effective_weapon_stats(weapon_id, [])
	if base.is_empty():
		base = GameData.WEAPONS.get("pistol", {}) as Dictionary
	return base.duplicate(true)


func _apply_player_ammo(mag_size: int) -> void:
	var game_state: Node = _get_game_state()
	if game_state == null:
		mag = mag_size if not _ammo_initialised else clampi(mag, 0, mag_size)
		if not _ammo_initialised:
			reserve = _stat_int("start_reserve", 0)
		return
	var mags: Variant = game_state.get("weapon_mag")
	if mags is Dictionary and (mags as Dictionary).has(weapon_id):
		mag = clampi(int((mags as Dictionary)[weapon_id]), 0, mag_size)
	else:
		mag = mag_size
	var reserves: Variant = game_state.get("weapon_reserve")
	if reserves is Dictionary and (reserves as Dictionary).has(weapon_id):
		reserve = maxi(0, int((reserves as Dictionary)[weapon_id]))
	else:
		reserve = _stat_int("start_reserve", 0)


func _sync_ammo_to_state() -> void:
	if role != "player":
		return
	var game_state: Node = _get_game_state()
	if game_state == null:
		return
	var mags: Variant = game_state.get("weapon_mag")
	if mags is Dictionary:
		(mags as Dictionary)[weapon_id] = mag
	var reserves: Variant = game_state.get("weapon_reserve")
	if reserves is Dictionary:
		(reserves as Dictionary)[weapon_id] = reserve


func _update_reload(dt: float) -> void:
	if not is_reloading:
		return
	_reload_timer = maxf(0.0, _reload_timer - dt)
	if _reload_timer > 0.0:
		return
	_finish_reload()


func _finish_reload() -> void:
	is_reloading = false
	_reload_timer = 0.0
	var mag_size: int = maxi(1, _stat_int("mag_size", 1))
	var needed: int = maxi(0, mag_size - mag)
	if role == "turret":
		mag = mag_size
		reserve = 9999
	else:
		var take: int = mini(needed, reserve)
		mag += take
		reserve -= take
	reload_finished.emit()
	_sync_ammo_to_state()
	queue_redraw()


func _sync_lane() -> void:
	if role == "turret" or free_roam:
		return
	if is_equal_approx(lane_t, _applied_lane_t):
		return
	_applied_lane_t = lane_t
	var lane_position: Vector2 = IsoMath.survivor_point(lane_t)
	global_position = IsoMath.clamp_to_slab(lane_position)
	_walk_impulse = 1.0


func pulse_walk(strength: float = 1.0) -> void:
	_walk_impulse = maxf(_walk_impulse, clampf(strength, 0.0, 1.0))


func _update_lean(dt: float) -> void:
	var desired: float = 0.0
	var desired_arm: float = 0.0
	if _has_aim:
		var shoulder: Vector2 = global_position + Vector2(0.0, -sprite_height * 0.68)
		if _using_rig and _arm_pivot != null and is_instance_valid(_arm_pivot):
			shoulder = _arm_pivot.global_position
		var to_aim: Vector2 = aim_pos - shoulder
		if to_aim.length_squared() > 25.0:
			var local_aim: Vector2 = Vector2(to_aim.x * _facing, to_aim.y)
			var aim_deg: float = rad_to_deg(local_aim.angle())
			var base_deg: float = _rig_barrel_base_deg if _using_rig else _barrel_base_angle_deg(_sprite_path)
			var delta_deg: float = wrapf(aim_deg - base_deg, -180.0, 180.0)
			var max_arm: float = 62.0 if role == "turret" else MAX_ARM_AIM_DEG
			desired = clampf(delta_deg, -MAX_LEAN_DEG, MAX_LEAN_DEG)
			desired_arm = clampf(delta_deg, -max_arm, max_arm)
	var rate: float = clampf(dt * 18.0, 0.0, 1.0)
	aim_lean = lerpf(aim_lean, desired, rate)
	_arm_aim_deg = lerpf(_arm_aim_deg, desired_arm, rate)


func _sync_rifle_frame(moving: float) -> void:
	if _using_rig:
		return
	if role != "player" or weapon_id == "pistol" or weapon_id == "rpg":
		return
	var frame_idx: int = 0
	if is_reloading:
		frame_idx = 3
	elif _aim_hold_timer > 0.0 or _flash_timer > 0.0:
		# Keep the rifle braced at the shoulder across automatic bursts.
		frame_idx = 1
	elif moving > 0.15:
		frame_idx = 2 if sin(_walk_phase) >= 0.0 else 0
	var target_path: String = REX_RIFLE_FRAMES[frame_idx]
	if target_path != _sprite_path and ResourceLoader.exists(target_path):
		_sprite_path = target_path
		_texture = _load_texture(target_path)
		if _sprite != null and _texture != null:
			_sprite.texture = _texture
			var tsz: Vector2 = _texture.get_size()
			var usc: float = sprite_height / maxf(1.0, tsz.y)
			_sprite.offset = Vector2(-tsz.x * 0.5, -tsz.y)
			_sprite.scale = Vector2(usc, usc)
		_muzzle_local = _muzzle_fraction(target_path) * sprite_height


func _update_animation(dt: float) -> void:
	if _rig == null or not is_instance_valid(_rig):
		return
	var moving: float = clampf(_walk_impulse, 0.0, 1.0)
	if role == "turret":
		moving = 0.0
	_walk_phase += dt * (6.2 + 6.5 * moving)

	if _using_rig and _rig_parts_root != null and is_instance_valid(_rig_parts_root):
		if role == "turret":
			_rig_parts_root.position = Vector2.ZERO
			_rig_parts_root.scale = Vector2(_rig_scale, _rig_scale)
			_rig_parts_root.rotation = 0.0
			if _arm_pivot != null:
				var t_rad: float = deg_to_rad(_arm_aim_deg)
				var t_kick: float = _recoil_kick * 5.5
				var t_dir: Vector2 = Vector2.from_angle(t_rad + deg_to_rad(_rig_barrel_base_deg))
				_arm_pivot.position = _rig_shoulder_rest - t_dir * t_kick
				_arm_pivot.rotation = t_rad - _recoil_kick * 0.020
			return
		var s: float = sin(_walk_phase)
		var c: float = cos(_walk_phase)
		var breath_y: float = sin(_breath_phase) * 2.2
		var hop_y: float = -absf(c) * 6.5 * moving

		_rig_parts_root.position = Vector2.ZERO
		_rig_parts_root.scale = Vector2(_facing * _rig_scale, _rig_scale)
		_rig_parts_root.rotation = 0.0

		if _pelvis_pivot != null:
			_pelvis_pivot.position = _rig_pelvis_rest + Vector2(s * 3.0 * moving, hop_y)

		# Articulated legs step cleanly when moving along the barricade lane!
		var lb_rot: float = (s * 0.34 - 0.06) * moving
		var lf_rot: float = (-s * 0.34 + 0.06) * moving
		var lb_knee: float = maxf(0.0, c) * 0.42 * moving
		var lf_knee: float = maxf(0.0, -c) * 0.42 * moving
		if _leg_back_pivot != null:
			_leg_back_pivot.rotation = lb_rot
		if _leg_front_pivot != null:
			_leg_front_pivot.rotation = lf_rot
		if _knee_back_pivot != null:
			_knee_back_pivot.rotation = lb_knee
		if _knee_front_pivot != null:
			_knee_front_pivot.rotation = lf_knee

		# Body stays upright with subtle torso accompaniment + breathing + reload tilt
		var reload_tilt: float = sin(get_reload_progress() * PI) * 0.10 if is_reloading else 0.0
		if _body_pivot != null:
			_body_pivot.position = Vector2(0.0, breath_y * 0.65)
			_body_pivot.rotation = deg_to_rad(_arm_aim_deg * 0.14) + reload_tilt - _recoil_kick * 0.014

		# Weapon arm pivots independently from the shoulder right onto the crosshair!
		if _arm_pivot != null:
			var aim_rad: float = deg_to_rad(_arm_aim_deg * 0.86)
			var reload_arm: float = sin(get_reload_progress() * PI) * 0.36 if is_reloading else 0.0
			var kick_back: float = _recoil_kick * 6.5
			var kick_dir: Vector2 = Vector2.from_angle(aim_rad + deg_to_rad(_rig_barrel_base_deg))
			_arm_pivot.position = _rig_shoulder_rest - kick_dir * kick_back
			_arm_pivot.rotation = aim_rad + reload_arm - _recoil_kick * 0.032
		return

	_sync_rifle_frame(moving)
	var bob: float = -absf(sin(_walk_phase)) * 4.8 * moving
	var step_tilt: float = sin(_walk_phase) * 0.045 * moving
	var breath: float = sin(_breath_phase) * 0.010
	var squash: float = 1.0 + sin(_walk_phase * 2.0) * 0.018 * moving
	var recoil_offset: Vector2 = -_aim_dir * _recoil_kick * 2.6
	var recoil_tilt: float = -_recoil_kick * 0.024 * _facing
	_rig.position = Vector2(sin(_walk_phase * 0.5) * 1.6 * moving, bob) + recoil_offset
	_rig.scale = Vector2(_facing / maxf(0.2, squash + breath * 0.4), squash + breath)
	_rig.rotation = deg_to_rad(aim_lean) * _facing + step_tilt + recoil_tilt


func _update_flash_layer() -> void:
	if _flash_layer == null or not is_instance_valid(_flash_layer):
		return
	if _using_rig and _muzzle_marker != null and is_instance_valid(_muzzle_marker):
		_flash_layer.position = to_local(_muzzle_marker.global_position)
	elif _rig != null and is_instance_valid(_rig):
		_flash_layer.position = _rig.transform * _muzzle_local
	else:
		_flash_layer.position = _muzzle_local
	_flash_layer.visible = _flash_timer > 0.0
	var flash_strength: float = clampf(_flash_timer / 0.07, 0.0, 1.0)
	if has_flash_hider():
		flash_strength *= 0.22
	_flash_layer.strength = flash_strength
	_flash_layer.flash_dir = _flash_dir
	_flash_layer.flash_seed = _flash_seed
	if _flash_timer > 0.0:
		_flash_layer.queue_redraw()


func get_character_key() -> String:
	if role == "player":
		return "rex"
	if role == "ally":
		var low: String = survivor_name.strip_edges().to_lower()
		if low == "dax" or low == "mia":
			return low
		return "dax" if ally_index % 2 == 0 else "mia"
	return "turret"


func get_active_weapon_rig_key() -> String:
	if role == "turret":
		return "turret"
	var wkey: String = weapon_id if GameData.WEAPONS.has(weapon_id) else "pistol"
	return "%s_%s" % [get_character_key(), wkey]


func _apply_sprite() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var path: String = get_active_sprite_path()
	sprite_height = TURRET_HEIGHT if role == "turret" else PLAYER_HEIGHT
	var key: String = get_active_weapon_rig_key()

	if role == "turret" and _try_build_turret_rig():
		_sprite_path = path
		_sprite.visible = false
		return

	if role != "turret" and _try_build_articulated_rig(key):
		_sprite_path = path
		_sprite.visible = false
		return

	_clear_articulated_rig()
	_sprite.visible = true
	if path != _sprite_path or _texture == null:
		_sprite_path = path
		_texture = _load_texture(path)
		_sprite.texture = _texture
	if _texture == null:
		_muzzle_local = Vector2(sprite_height * 0.30, -sprite_height * 0.64)
		return
	var texture_size: Vector2 = _texture.get_size()
	var uniform_scale: float = sprite_height / maxf(1.0, texture_size.y)
	_sprite.centered = false
	_sprite.offset = Vector2(-texture_size.x * 0.5, -texture_size.y)
	_sprite.scale = Vector2(uniform_scale, uniform_scale)
	_muzzle_local = _muzzle_fraction(path) * sprite_height


func _try_build_turret_rig() -> bool:
	if _using_rig and _rig_key == "turret" and _rig_parts_root != null and is_instance_valid(_rig_parts_root):
		return true
	var meta: Dictionary = _load_turret_rig_meta()
	if meta.is_empty():
		return false
	var base_tex: Texture2D = _load_surv_tex(TURRET_BASE_TEX_PATH)
	var head_tex: Texture2D = _load_surv_tex(TURRET_HEAD_TEX_PATH)
	if base_tex == null or head_tex == null:
		return false

	_clear_articulated_rig()
	var foot_y: float = maxf(1.0, float(meta.get("foot_y", 319.0)))
	var pivot_px: Vector2 = _rig_vec2(meta.get("pivot", [172.0, 119.0]))
	var muzzle_px: Vector2 = _rig_vec2(meta.get("muzzle", [341.0, 140.0]))
	var base_meta: Dictionary = meta.get("base", {}) as Dictionary
	var head_meta: Dictionary = meta.get("head", {}) as Dictionary

	_rig_scale = sprite_height / foot_y
	_rig_barrel_base_deg = float(meta.get("barrel_deg", 20.6))
	var root_origin_px := Vector2(pivot_px.x, foot_y)
	_rig_shoulder_rest = pivot_px - root_origin_px

	_rig_parts_root = Node2D.new()
	_rig_parts_root.name = "ArticulatedRig"
	_rig_parts_root.scale = Vector2(_rig_scale, _rig_scale)
	add_child(_rig_parts_root)

	# Rock-solid wooden crate + steel tripod legs bolted to the ground
	_attach_rig_sprite(_rig_parts_root, "TripodBase", base_tex, base_meta, root_origin_px, 0)

	# Independently swiveling heavy machine gun head + exact muzzle marker
	_arm_pivot = Node2D.new()
	_arm_pivot.name = "TurretHeadPivot"
	_arm_pivot.position = _rig_shoulder_rest
	_arm_pivot.z_index = 2
	_rig_parts_root.add_child(_arm_pivot)
	_attach_rig_sprite(_arm_pivot, "TurretHeadSprite", head_tex, head_meta, pivot_px, 0)

	_muzzle_marker = Node2D.new()
	_muzzle_marker.name = "MuzzleMarker"
	_muzzle_marker.position = muzzle_px - pivot_px
	_arm_pivot.add_child(_muzzle_marker)

	_using_rig = true
	_rig_key = "turret"
	return true


static func _load_turret_rig_meta() -> Dictionary:
	if not _turret_rig_meta_cache.is_empty():
		return _turret_rig_meta_cache
	if not FileAccess.file_exists(TURRET_RIG_META_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TURRET_RIG_META_PATH))
	if parsed is Dictionary:
		_turret_rig_meta_cache = parsed as Dictionary
	return _turret_rig_meta_cache


func _try_build_articulated_rig(key: String) -> bool:
	if _using_rig and _rig_key == key and _rig_parts_root != null and is_instance_valid(_rig_parts_root):
		_refresh_attachment_visuals()
		return true
	var all_meta: Dictionary = _load_surv_rig_meta()
	var arms_meta: Dictionary = _load_weapon_arms_meta()
	var arm_entry: Dictionary = {}
	var base_key: String = key
	if arms_meta.has(key) and arms_meta[key] is Dictionary:
		arm_entry = arms_meta[key] as Dictionary
		base_key = String(arm_entry.get("base_rig", key))
	if not all_meta.has(base_key):
		return false
	var meta: Dictionary = all_meta[base_key] as Dictionary
	var parts_meta: Variant = meta.get("parts", null)
	if not (parts_meta is Dictionary):
		return false
	var parts_dict: Dictionary = parts_meta as Dictionary
	var part_tex: Dictionary = {}
	for pname in ["thigh_back", "shin_back", "thigh_front", "shin_front"]:
		var tex: Texture2D = _load_surv_tex(SURVIVOR_RIG_PART_PATTERN % [base_key, pname])
		if tex == null or not parts_dict.has(pname):
			return false
		part_tex[pname] = tex

	var body_path: String = String(arm_entry.get("body_path", SURVIVOR_RIG_PART_PATTERN % [base_key, "body"]))
	var body_tex: Texture2D = _load_surv_tex(body_path)
	if body_tex == null or not parts_dict.has("body"):
		return false
	part_tex["body"] = body_tex

	var arm_path: String = String(arm_entry.get("arm_path", SURVIVOR_RIG_PART_PATTERN % [base_key, "weapon_arm"]))
	var arm_tex: Texture2D = _load_surv_tex(arm_path)
	if arm_tex == null:
		return false
	part_tex["weapon_arm"] = arm_tex
	var arm_pmeta: Dictionary = {
		"ox": float(arm_entry.get("ox", (parts_dict.get("weapon_arm", {}) as Dictionary).get("ox", 0.0))),
		"oy": float(arm_entry.get("oy", (parts_dict.get("weapon_arm", {}) as Dictionary).get("oy", 0.0))),
	}

	_clear_articulated_rig()
	var foot_y: float = maxf(1.0, float(meta.get("foot_y", 334.0)))
	var pelvis_px: Vector2 = _rig_vec2(meta.get("pelvis", [90.0, 178.0]))
	var shoulder_px: Vector2 = _rig_vec2(meta.get("shoulder", [76.0, 94.0]))
	var muzzle_px: Vector2 = _rig_vec2(arm_entry.get("muzzle", meta.get("muzzle", [206.0, 98.0])))
	var hip_back_px: Vector2 = _rig_vec2(meta.get("hip_back", [74.0, 184.0]))
	var knee_back_px: Vector2 = _rig_vec2(meta.get("knee_back", [56.0, 240.0]))
	var hip_front_px: Vector2 = _rig_vec2(meta.get("hip_front", [112.0, 182.0]))
	var knee_front_px: Vector2 = _rig_vec2(meta.get("knee_front", [146.0, 232.0]))

	_rig_scale = sprite_height / foot_y
	_rig_barrel_base_deg = float(arm_entry.get("barrel_deg", meta.get("barrel_deg", 15.0)))
	var root_origin_px := Vector2(pelvis_px.x, foot_y)
	_rig_pelvis_rest = pelvis_px - root_origin_px
	_rig_shoulder_rest = shoulder_px - pelvis_px

	_rig_parts_root = Node2D.new()
	_rig_parts_root.name = "ArticulatedRig"
	_rig_parts_root.scale = Vector2(_facing * _rig_scale, _rig_scale)
	add_child(_rig_parts_root)

	_pelvis_pivot = Node2D.new()
	_pelvis_pivot.name = "Pelvis"
	_pelvis_pivot.position = _rig_pelvis_rest
	_rig_parts_root.add_child(_pelvis_pivot)

	# Back leg
	_leg_back_pivot = Node2D.new()
	_leg_back_pivot.name = "LegBackPivot"
	_leg_back_pivot.position = hip_back_px - pelvis_px
	_leg_back_pivot.z_index = 0
	_pelvis_pivot.add_child(_leg_back_pivot)
	_attach_rig_sprite(_leg_back_pivot, "ThighBack", part_tex["thigh_back"], parts_dict["thigh_back"] as Dictionary, hip_back_px, 1)
	_knee_back_pivot = Node2D.new()
	_knee_back_pivot.name = "KneeBackPivot"
	_knee_back_pivot.position = knee_back_px - hip_back_px
	_leg_back_pivot.add_child(_knee_back_pivot)
	_attach_rig_sprite(_knee_back_pivot, "ShinBack", part_tex["shin_back"], parts_dict["shin_back"] as Dictionary, knee_back_px, 0)

	# Front leg
	_leg_front_pivot = Node2D.new()
	_leg_front_pivot.name = "LegFrontPivot"
	_leg_front_pivot.position = hip_front_px - pelvis_px
	_leg_front_pivot.z_index = 1
	_pelvis_pivot.add_child(_leg_front_pivot)
	_attach_rig_sprite(_leg_front_pivot, "ThighFront", part_tex["thigh_front"], parts_dict["thigh_front"] as Dictionary, hip_front_px, 1)
	_knee_front_pivot = Node2D.new()
	_knee_front_pivot.name = "KneeFrontPivot"
	_knee_front_pivot.position = knee_front_px - hip_front_px
	_leg_front_pivot.add_child(_knee_front_pivot)
	_attach_rig_sprite(_knee_front_pivot, "ShinFront", part_tex["shin_front"], parts_dict["shin_front"] as Dictionary, knee_front_px, 0)

	# Upright Body (torso + head + backpack)
	_body_pivot = Node2D.new()
	_body_pivot.name = "BodyPivot"
	_body_pivot.z_index = 2
	_pelvis_pivot.add_child(_body_pivot)
	_attach_rig_sprite(_body_pivot, "BodySprite", part_tex["body"], parts_dict["body"] as Dictionary, pelvis_px, 0)

	# Independently aiming WeaponArmPivot + MuzzleMarker locked to exact barrel tip
	_arm_pivot = Node2D.new()
	_arm_pivot.name = "WeaponArmPivot"
	_arm_pivot.position = _rig_shoulder_rest
	_arm_pivot.z_index = 1
	_body_pivot.add_child(_arm_pivot)
	_attach_rig_sprite(_arm_pivot, "WeaponArmSprite", part_tex["weapon_arm"], arm_pmeta, shoulder_px, 0)

	_muzzle_marker = Node2D.new()
	_muzzle_marker.name = "MuzzleMarker"
	_muzzle_marker.position = muzzle_px - shoulder_px
	_arm_pivot.add_child(_muzzle_marker)

	_rig_mounts_local.clear()
	var raw_mounts: Variant = arm_entry.get("mounts", null)
	if raw_mounts is Dictionary:
		for mkey in (raw_mounts as Dictionary).keys():
			_rig_mounts_local[String(mkey)] = _rig_vec2((raw_mounts as Dictionary)[mkey]) - shoulder_px
	if not _rig_mounts_local.has("flash_hider"):
		_rig_mounts_local["flash_hider"] = muzzle_px - shoulder_px

	var barrel_rad: float = deg_to_rad(_rig_barrel_base_deg)
	var laser_base: Vector2 = _rig_mounts_local.get("laser", muzzle_px - shoulder_px)
	var emitter_fwd: float = 7.0 if weapon_id == "pistol" else 9.5
	_laser_marker = Node2D.new()
	_laser_marker.name = "LaserMarker"
	_laser_marker.position = laser_base + Vector2(cos(barrel_rad), sin(barrel_rad)) * emitter_fwd
	_arm_pivot.add_child(_laser_marker)

	_attach_visual = WeaponAttachLayer.new()
	_attach_visual.name = "WeaponAttachLayer"
	_attach_visual.z_index = 2
	_arm_pivot.add_child(_attach_visual)

	_using_rig = true
	_rig_key = key
	_refresh_attachment_visuals()
	return true


func _refresh_attachment_visuals() -> void:
	if _attach_visual == null or not is_instance_valid(_attach_visual):
		return
	var installed: Dictionary = {
		"laser": bool(stats.get("has_laser", false)),
		"red_dot": bool(stats.get("has_red_dot", false)),
		"flash_hider": bool(stats.get("has_flash_hider", false)),
		"extended_mag": bool(stats.get("has_extended_mag", false)),
		"heavy_barrel": bool(stats.get("has_heavy_barrel", false)),
	}
	_attach_visual.configure(weapon_id, installed, _rig_mounts_local, deg_to_rad(_rig_barrel_base_deg), 1.0)


func _clear_articulated_rig() -> void:
	if _rig_parts_root != null and is_instance_valid(_rig_parts_root):
		remove_child(_rig_parts_root)
		_rig_parts_root.queue_free()
	_rig_parts_root = null
	_pelvis_pivot = null
	_body_pivot = null
	_arm_pivot = null
	_leg_back_pivot = null
	_knee_back_pivot = null
	_leg_front_pivot = null
	_knee_front_pivot = null
	_muzzle_marker = null
	_laser_marker = null
	_attach_visual = null
	_rig_mounts_local.clear()
	_using_rig = false
	_rig_key = ""


func _attach_rig_sprite(parent: Node2D, node_name: String, tex: Texture2D,
		pmeta: Dictionary, pivot_px: Vector2, z_idx: int) -> void:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture = tex
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.position = Vector2(float(pmeta.get("ox", 0.0)), float(pmeta.get("oy", 0.0))) - pivot_px
	sp.z_index = z_idx
	parent.add_child(sp)


static func _rig_vec2(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		var arr: Array = raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return Vector2.ZERO


static func _load_surv_rig_meta() -> Dictionary:
	if not _surv_rig_meta_cache.is_empty():
		return _surv_rig_meta_cache
	if not FileAccess.file_exists(SURVIVOR_RIG_META_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SURVIVOR_RIG_META_PATH))
	if parsed is Dictionary:
		_surv_rig_meta_cache = parsed as Dictionary
	return _surv_rig_meta_cache


static func _load_weapon_arms_meta() -> Dictionary:
	if not _weapon_arms_meta_cache.is_empty():
		return _weapon_arms_meta_cache
	if not FileAccess.file_exists(WEAPON_ARMS_META_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WEAPON_ARMS_META_PATH))
	if parsed is Dictionary:
		_weapon_arms_meta_cache = parsed as Dictionary
	return _weapon_arms_meta_cache


static func _load_surv_tex(path: String) -> Texture2D:
	if _surv_tex_cache.has(path):
		return _surv_tex_cache[path] as Texture2D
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
		_surv_tex_cache[path] = tex
	return tex


func _muzzle_fraction(path: String) -> Vector2:
	var key: String = path.get_file().get_basename()
	var fraction: Vector2 = MUZZLE_FRACTIONS.get(key, Vector2(0.31, -0.66))
	return fraction


func _barrel_base_angle_deg(path: String) -> float:
	var key: String = path.get_file().get_basename()
	return float(BARREL_BASE_ANGLE_DEG.get(key, 15.0))


func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		return null
	var resource: Resource = load(path)
	if resource is Texture2D:
		return resource as Texture2D
	return null


func _ensure_nodes() -> void:
	if _rig != null and is_instance_valid(_rig) and _sprite != null and is_instance_valid(_sprite):
		if _flash_layer == null or not is_instance_valid(_flash_layer):
			_build_flash_layer()
		return
	_rig = Node2D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rig.add_child(_sprite)
	_build_flash_layer()
	_apply_sprite()


func _build_flash_layer() -> void:
	_flash_layer = MuzzleFlash.new()
	_flash_layer.name = "MuzzleFlash"
	_flash_layer.z_index = 3
	_flash_layer.visible = false
	add_child(_flash_layer)


func _draw() -> void:
	var shadow_width: float = sprite_height * 0.29
	var shadow_height: float = shadow_width * ELLIPSE_Y_SCALE
	var pulse: float = 1.0 + sin(_breath_phase * 0.8) * 0.022
	var shadow_center: Vector2 = Vector2(0.0, 1.5)
	draw_colored_polygon(_ellipse(shadow_center, shadow_width * pulse, shadow_height * pulse, 28), Color(0.04, 0.035, 0.03, 0.30))
	draw_colored_polygon(_ellipse(shadow_center, shadow_width * 0.60 * pulse, shadow_height * 0.58 * pulse, 24), Color(0.02, 0.018, 0.015, 0.28))
	if is_reloading:
		var progress: float = get_reload_progress()
		var ring_center: Vector2 = Vector2(0.0, -3.0)
		draw_arc(ring_center, 15.0, deg_to_rad(198.0), deg_to_rad(342.0), 22, Color(0.03, 0.03, 0.03, 0.55), 5.0, true)
		draw_arc(ring_center, 15.0, deg_to_rad(198.0), deg_to_rad(198.0 + 144.0 * progress), 22, Color(1.0, 0.84, 0.32, 0.95), 3.2, true)
	if _melee_timer > 0.0:
		var swing: float = clampf(1.0 - _melee_timer / 0.24, 0.0, 1.0)
		var base_angle: float = _aim_dir.angle()
		var arc_center: Vector2 = Vector2(0.0, -sprite_height * 0.42)
		draw_arc(arc_center, 32.0 + 14.0 * swing, base_angle - 0.95, base_angle + 0.65, 20, Color(1.0, 0.95, 0.78, 0.55 * (1.0 - swing)), 5.0, true)
		draw_arc(arc_center, 32.0 + 14.0 * swing, base_angle - 0.75, base_angle + 0.45, 20, Color(1.0, 1.0, 0.95, 0.35 * (1.0 - swing)), 2.0, true)


func _ellipse(center: Vector2, radius_x: float, radius_y: float, points: int) -> PackedVector2Array:
	var out_points: PackedVector2Array = PackedVector2Array()
	var count: int = maxi(8, points)
	for i in count:
		var angle: float = TAU * float(i) / float(count)
		out_points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return out_points


func _pick_target(zombies: Array) -> Node2D:
	var best: Node2D = null
	var best_score: float = INF
	for entry in zombies:
		if not is_instance_valid(entry):
			continue
		var zombie: Node2D = entry as Node2D
		if zombie == null:
			continue
		var alive_value: Variant = zombie.get("is_alive")
		if alive_value is bool and not bool(alive_value):
			continue
		var body: Vector2 = _target_body(zombie)
		if body == Vector2.ZERO:
			continue
		var distance: float = global_position.distance_to(body)
		var hp_val: float = float(zombie.get("hp")) if zombie.get("hp") != null else 70.0
		var is_boss_val: bool = bool(zombie.get("is_boss")) if zombie.get("is_boss") != null else false
		var ztype: String = String(zombie.get("zombie_type")) if zombie.get("zombie_type") != null else ""
		var score: float = distance
		match target_priority:
			"strongest":
				# Prioritize Bosses, Brutes, Bloaters, and high-HP targets first
				score = -hp_val * 2.2 - (1200.0 if is_boss_val else 0.0) + distance * 0.25
			"fastest":
				# Prioritize Runners & Spitters racing toward the barricade
				var fast_bonus: float = 900.0 if ztype == "runner" else (420.0 if ztype == "spitter" else 0.0)
				score = distance - fast_bonus
			_:
				score = distance + hp_val * 0.12
		if score < best_score:
			best_score = score
			best = zombie
	return best


func _target_body(zombie: Node2D) -> Vector2:
	if zombie == null or not is_instance_valid(zombie):
		return Vector2.ZERO
	if zombie.has_method("get_body_pos"):
		var body_value: Variant = zombie.call("get_body_pos")
		if body_value is Vector2:
			return body_value as Vector2
	return zombie.global_position


func _target_head(zombie: Node2D) -> Vector2:
	if zombie == null or not is_instance_valid(zombie):
		return Vector2.ZERO
	if zombie.has_method("get_head_pos"):
		var head_value: Variant = zombie.call("get_head_pos")
		if head_value is Vector2:
			return head_value as Vector2
	return _target_body(zombie)


func _settle_aim(dt: float) -> void:
	var rest_point: Vector2 = global_position + IsoMath.fire_dir() * 240.0
	aim_pos = aim_pos.lerp(rest_point, clampf(dt * 1.5, 0.0, 1.0))


func set_combat_modifiers(mods: Dictionary) -> void:
	if role == "turret":
		_turret_range_bonus = maxf(0.0, float(mods.get("turret_range_bonus", 0.0)))
		_fire_rate_mult = 1.25 * maxf(0.2, float(mods.get("turret_fire_mult", 1.0)))


func _ai_range() -> float:
	if role == "turret":
		return 680.0 + _turret_range_bonus
	var weapon_max: float = float(stats.get("max_range", 0.0))
	if weapon_max > 0.0:
		return weapon_max
	if role == "ally":
		return 1350.0
	return 1650.0


func _read_player_weapon_id() -> String:
	var game_state: Node = _get_game_state()
	if game_state != null and game_state.has_method("get_active_weapon_id"):
		var active_value: Variant = game_state.call("get_active_weapon_id")
		if active_value is String and not String(active_value).is_empty():
			return String(active_value)
	return "pistol"


func _read_ally_profile(index: int) -> void:
	var game_state: Node = _get_game_state()
	if game_state == null:
		return
	var allies_value: Variant = game_state.get("allies")
	if not (allies_value is Array):
		return
	var allies: Array = allies_value as Array
	if index < 0 or index >= allies.size():
		return
	var entry: Variant = allies[index]
	if not (entry is Dictionary):
		return
	var profile: Dictionary = entry as Dictionary
	accuracy = clampf(float(profile.get("accuracy", 0.72)), 0.2, 1.0)
	_fire_rate_mult = maxf(0.2, float(profile.get("fire_rate_mult", 1.0)))
	var char_key: String = get_character_key()
	if (char_key == "dax" or char_key == "mia") and game_state.has_method("get_ally_weapon"):
		var assigned: String = String(game_state.call("get_ally_weapon", char_key))
		if GameData.WEAPONS.has(assigned):
			weapon_id = assigned


func _default_ally_name(index: int) -> String:
	if index >= 0 and index < IsoMath.ALLY_NAMES.size():
		return String(IsoMath.ALLY_NAMES[index])
	return "Ally"


func _stat_float(key: String, fallback: float) -> float:
	return float(stats.get(key, fallback))


func _stat_int(key: String, fallback: int) -> int:
	return int(stats.get(key, fallback))


func _get_game_state() -> Node:
	if not is_inside_tree():
		return null
	var root: Node = get_tree().root
	if root == null:
		return null
	var node: Node = root.get_node_or_null("GameState")
	if node != null and is_instance_valid(node):
		return node
	return null
