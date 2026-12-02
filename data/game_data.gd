class_name GameData
extends RefCounted

const ARENA_W := 1280.0
const ARENA_H := 720.0
const LANE_MIN_Y := 390.0
const LANE_MAX_Y := 665.0

# --- 3D street coordinates (meters, Y = 0 is the asphalt) ---
# Left ~42% Hideout camp, middle-left KAPI / barricade, right ~55% street.
const HIDEOUT_BACK_X := -10.5
const SHELTER_WALL_X := HIDEOUT_BACK_X
const ALLY_X := -3.4
const PLAYER_X := -2.55
const BARRICADE_X := -1.2
const SPAWN_X := 14.5
const LANE_MIN_Z := -2.35
const LANE_MAX_Z := 2.35

const CAMPAIGN_DAYS := 15
const MAX_ALLIES := 4

const WEAPON_ORDER: Array[String] = [
	"pistol",
	"shotgun",
	"smg",
	"rifle",
	"assault_rifle",
	"rpg",
]

const ATTACHMENT_ORDER: Array[String] = [
	"laser",
	"red_dot",
	"flash_hider",
	"extended_mag",
	"heavy_barrel",
]

const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name": "9mm Pistol",
		"damage": 28.0,
		"fire_rate": 4.2,
		"mag_size": 12,
		"reload_time": 1.15,
		"spread_deg": 2.5,
		"recoil": 2.0,
		"pellets": 1,
		"pierce": 1,
		"blast_radius": 0.0,
		"headshot_mult": 2.2,
		"knockback": 10.0,
		"world_knockback": 0.35,
		"world_blast_radius": 0.0,
		"start_reserve": 120,
		"ammo_pack_amount": 36,
		"ammo_cost": 10,
		"unlock_cost": 0,
		"unlock_day": 1,
		"auto": false,
		"sfx": "pistol",
		"length": 20.0,
		"color": Color(0.85, 0.85, 0.9),
		"weapon_model_path": "res://assets/models/wpn_pistol.glb",
		"muzzle_length": 0.42,
	},
	"shotgun": {
		"id": "shotgun",
		"name": "Pump Shotgun",
		"damage": 18.0,
		"fire_rate": 1.15,
		"mag_size": 6,
		"reload_time": 1.85,
		"spread_deg": 11.0,
		"recoil": 6.5,
		"pellets": 7,
		"pierce": 1,
		"blast_radius": 0.0,
		"headshot_mult": 1.6,
		"knockback": 28.0,
		"world_knockback": 1.60,
		"world_blast_radius": 0.0,
		"start_reserve": 48,
		"ammo_pack_amount": 16,
		"ammo_cost": 18,
		"unlock_cost": 75,
		"unlock_day": 2,
		"auto": false,
		"sfx": "shotgun",
		"length": 34.0,
		"color": Color(0.75, 0.55, 0.35),
		"weapon_model_path": "res://assets/models/wpn_shotgun.glb",
		"muzzle_length": 0.92,
	},
	"smg": {
		"id": "smg",
		"name": "Tactical SMG",
		"damage": 19.0,
		"fire_rate": 11.0,
		"mag_size": 32,
		"reload_time": 1.45,
		"spread_deg": 5.2,
		"recoil": 1.6,
		"pellets": 1,
		"pierce": 1,
		"blast_radius": 0.0,
		"headshot_mult": 1.8,
		"knockback": 6.0,
		"world_knockback": 0.22,
		"world_blast_radius": 0.0,
		"start_reserve": 224,
		"ammo_pack_amount": 64,
		"ammo_cost": 20,
		"unlock_cost": 110,
		"unlock_day": 3,
		"auto": true,
		"sfx": "smg",
		"length": 26.0,
		"color": Color(0.55, 0.65, 0.75),
		"weapon_model_path": "res://assets/models/wpn_smg.glb",
		"muzzle_length": 0.65,
	},
	"rifle": {
		"id": "rifle",
		"name": "Marksman Rifle",
		"damage": 82.0,
		"fire_rate": 1.7,
		"mag_size": 8,
		"reload_time": 1.75,
		"spread_deg": 0.8,
		"recoil": 4.8,
		"pellets": 1,
		"pierce": 3,
		"blast_radius": 0.0,
		"headshot_mult": 2.6,
		"knockback": 22.0,
		"world_knockback": 1.10,
		"world_blast_radius": 0.0,
		"start_reserve": 64,
		"ammo_pack_amount": 20,
		"ammo_cost": 24,
		"unlock_cost": 165,
		"unlock_day": 5,
		"auto": false,
		"sfx": "rifle",
		"length": 42.0,
		"color": Color(0.65, 0.72, 0.58),
		"weapon_model_path": "res://assets/models/wpn_rifle.glb",
		"muzzle_length": 1.24,
	},
	"assault_rifle": {
		"id": "assault_rifle",
		"name": "Assault Rifle",
		"damage": 34.0,
		"fire_rate": 8.2,
		"mag_size": 30,
		"reload_time": 1.65,
		"spread_deg": 2.8,
		"recoil": 2.4,
		"pellets": 1,
		"pierce": 2,
		"blast_radius": 0.0,
		"headshot_mult": 2.1,
		"knockback": 12.0,
		"world_knockback": 0.45,
		"world_blast_radius": 0.0,
		"start_reserve": 210,
		"ammo_pack_amount": 60,
		"ammo_cost": 28,
		"unlock_cost": 240,
		"unlock_day": 7,
		"auto": true,
		"sfx": "assault_rifle",
		"length": 38.0,
		"color": Color(0.45, 0.52, 0.58),
		"weapon_model_path": "res://assets/models/wpn_assault_rifle.glb",
		"muzzle_length": 0.96,
	},
	"rpg": {
		"id": "rpg",
		"name": "RPG Launcher",
		"damage": 220.0,
		"fire_rate": 0.55,
		"mag_size": 1,
		"reload_time": 2.4,
		"spread_deg": 1.5,
		"recoil": 9.0,
		"pellets": 1,
		"pierce": 1,
		"blast_radius": 135.0,
		"headshot_mult": 1.0,
		"knockback": 45.0,
		"world_knockback": 3.40,
		"world_blast_radius": 3.2,
		"start_reserve": 4,
		"ammo_pack_amount": 2,
		"ammo_cost": 45,
		"unlock_cost": 360,
		"unlock_day": 10,
		"auto": false,
		"sfx": "rpg_fire",
		"length": 46.0,
		"color": Color(0.48, 0.58, 0.36),
		"weapon_model_path": "res://assets/models/wpn_rpg.glb",
		"muzzle_length": 1.28,
	},
}

const ATTACHMENTS: Dictionary = {
	"laser": {
		"id": "laser",
		"name": "Laser Sight",
		"cost": 45,
		"desc": "Tightens spread by 35% and projects a visible red aim beam.",
		"spread_mult": 0.65,
		"recoil_mult": 1.0,
		"headshot_bonus": 0.0,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"damage_mult": 1.0,
		"blast_mult": 1.0,
	},
	"red_dot": {
		"id": "red_dot",
		"name": "Red Dot Optic",
		"cost": 55,
		"desc": "Precision optic reticle, +0.35x headshot multiplier, -15% spread.",
		"spread_mult": 0.85,
		"recoil_mult": 1.0,
		"headshot_bonus": 0.35,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"damage_mult": 1.0,
		"blast_mult": 1.0,
	},
	"flash_hider": {
		"id": "flash_hider",
		"name": "Flash Hider",
		"cost": 50,
		"desc": "Cuts recoil by 40% and suppresses muzzle flash.",
		"spread_mult": 0.92,
		"recoil_mult": 0.60,
		"headshot_bonus": 0.0,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"damage_mult": 1.0,
		"blast_mult": 1.0,
	},
	"extended_mag": {
		"id": "extended_mag",
		"name": "Extended Mag",
		"cost": 65,
		"desc": "+40% magazine capacity and 12% faster reloads.",
		"spread_mult": 1.0,
		"recoil_mult": 1.0,
		"headshot_bonus": 0.0,
		"mag_mult": 1.40,
		"reload_mult": 0.88,
		"damage_mult": 1.0,
		"blast_mult": 1.0,
	},
	"heavy_barrel": {
		"id": "heavy_barrel",
		"name": "Heavy Barrel",
		"cost": 80,
		"desc": "+20% bullet damage and +15% blast radius.",
		"spread_mult": 0.95,
		"recoil_mult": 1.05,
		"headshot_bonus": 0.0,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"damage_mult": 1.20,
		"blast_mult": 1.15,
	},
}

const BARRICADE_TIERS: Array[Dictionary] = [
	{
		"tier": 0,
		"name": "Wood Barricade",
		"max_hp": 300.0,
		"thorns_damage": 0.0,
		"stun_duration": 0.0,
		"upgrade_cost": 0,
		"color": Color(0.45, 0.30, 0.18),
		"accent_color": Color(0.62, 0.44, 0.26),
		"desc": "Reinforced timber planks holding the street entrance.",
	},
	{
		"tier": 1,
		"name": "Steel Plating",
		"max_hp": 550.0,
		"thorns_damage": 0.0,
		"stun_duration": 0.0,
		"upgrade_cost": 120,
		"color": Color(0.36, 0.40, 0.45),
		"accent_color": Color(0.60, 0.65, 0.72),
		"desc": "Bolted sheet steel plates for heavy impact resistance.",
	},
	{
		"tier": 2,
		"name": "Barbed Wire",
		"max_hp": 800.0,
		"thorns_damage": 15.0,
		"stun_duration": 0.0,
		"upgrade_cost": 220,
		"color": Color(0.30, 0.34, 0.38),
		"accent_color": Color(0.75, 0.78, 0.82),
		"desc": "Razor coils shred melee attackers for 15 thorns damage.",
	},
	{
		"tier": 3,
		"name": "Shock Bunker Door",
		"max_hp": 1150.0,
		"thorns_damage": 22.0,
		"stun_duration": 0.9,
		"upgrade_cost": 360,
		"color": Color(0.22, 0.28, 0.34),
		"accent_color": Color(0.25, 0.85, 0.95),
		"desc": "Electrified bunker bulkhead: 22 thorns damage and 0.9s stun.",
	},
]

const ZOMBIES: Dictionary = {
	"walker": {
		"id": "walker",
		"name": "Walker",
		"max_hp": 70.0,
		"speed": 46.0,
		"attack_damage": 12.0,
		"attack_interval": 1.1,
		"attack_range": 26.0,
		"scrap_reward": 6,
		"radius": 18.0,
		"height": 68.0,
		"head_offset_y": -52.0,
		"head_radius": 11.0,
		"color": Color(0.20, 0.26, 0.22),
		"accent_color": Color(0.45, 0.56, 0.42),
		"explodes": false,
		"explode_radius": 0.0,
		"explode_damage": 0.0,
		"ranged": false,
		"projectile_speed": 0.0,
		"armor": 0.0,
		"sprite_path": "res://assets/sprites/zombie_walker.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_walker_sheet.png",
		"world_height": 1.82,
		"world_radius": 0.42,
		"world_speed": 1.45,
		"world_attack_range": 0.75,
		"world_explode_radius": 0.0,
	},
	"runner": {
		"id": "runner",
		"name": "Runner",
		"max_hp": 45.0,
		"speed": 115.0,
		"attack_damage": 9.0,
		"attack_interval": 0.7,
		"attack_range": 24.0,
		"scrap_reward": 8,
		"radius": 15.0,
		"height": 60.0,
		"head_offset_y": -46.0,
		"head_radius": 10.0,
		"color": Color(0.28, 0.16, 0.16),
		"accent_color": Color(0.78, 0.28, 0.24),
		"explodes": false,
		"explode_radius": 0.0,
		"explode_damage": 0.0,
		"ranged": false,
		"projectile_speed": 0.0,
		"armor": 0.0,
		"sprite_path": "res://assets/sprites/zombie_runner.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_runner_sheet.png",
		"world_height": 1.68,
		"world_radius": 0.38,
		"world_speed": 3.1,
		"world_attack_range": 0.7,
		"world_explode_radius": 0.0,
	},
	"brute": {
		"id": "brute",
		"name": "Brute",
		"max_hp": 290.0,
		"speed": 30.0,
		"attack_damage": 28.0,
		"attack_interval": 1.6,
		"attack_range": 34.0,
		"scrap_reward": 18,
		"radius": 26.0,
		"height": 88.0,
		"head_offset_y": -68.0,
		"head_radius": 13.0,
		"color": Color(0.18, 0.20, 0.24),
		"accent_color": Color(0.55, 0.60, 0.68),
		"explodes": false,
		"explode_radius": 0.0,
		"explode_damage": 0.0,
		"ranged": false,
		"projectile_speed": 0.0,
		"armor": 0.35,
		"sprite_path": "res://assets/sprites/zombie_brute.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_brute_sheet.png",
		"world_height": 2.45,
		"world_radius": 0.68,
		"world_speed": 1.05,
		"world_attack_range": 0.95,
		"world_explode_radius": 0.0,
	},
	"spitter": {
		"id": "spitter",
		"name": "Spitter",
		"max_hp": 65.0,
		"speed": 42.0,
		"attack_damage": 14.0,
		"attack_interval": 2.3,
		"attack_range": 310.0,
		"scrap_reward": 12,
		"radius": 17.0,
		"height": 66.0,
		"head_offset_y": -50.0,
		"head_radius": 11.0,
		"color": Color(0.16, 0.26, 0.18),
		"accent_color": Color(0.35, 0.92, 0.32),
		"explodes": false,
		"explode_radius": 0.0,
		"explode_damage": 0.0,
		"ranged": true,
		"projectile_speed": 360.0,
		"armor": 0.0,
		"sprite_path": "res://assets/sprites/zombie_spitter.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_spitter_sheet.png",
		"world_height": 1.78,
		"world_radius": 0.42,
		"world_speed": 1.35,
		"world_attack_range": 5.8,
		"world_explode_radius": 0.0,
	},
	"bloater": {
		"id": "bloater",
		"name": "Bloater",
		"max_hp": 155.0,
		"speed": 34.0,
		"attack_damage": 22.0,
		"attack_interval": 1.5,
		"attack_range": 28.0,
		"scrap_reward": 15,
		"radius": 24.0,
		"height": 76.0,
		"head_offset_y": -56.0,
		"head_radius": 12.0,
		"color": Color(0.24, 0.22, 0.14),
		"accent_color": Color(0.88, 0.72, 0.22),
		"explodes": true,
		"explode_radius": 105.0,
		"explode_damage": 45.0,
		"ranged": false,
		"projectile_speed": 0.0,
		"armor": 0.1,
		"sprite_path": "res://assets/sprites/zombie_bloater.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_bloater_sheet.png",
		"world_height": 2.05,
		"world_radius": 0.58,
		"world_speed": 1.1,
		"world_attack_range": 0.85,
		"world_explode_radius": 2.8,
	},
}


static func get_effective_weapon_stats(weapon_id: String, attachments: Array) -> Dictionary:
	if not WEAPONS.has(weapon_id):
		return {}

	var stats: Dictionary = (WEAPONS[weapon_id] as Dictionary).duplicate(true)
	var mag_mult_total := 1.0

	for raw_id in attachments:
		var att_id := str(raw_id)
		if not ATTACHMENTS.has(att_id):
			continue
		var att: Dictionary = ATTACHMENTS[att_id]
		stats["damage"] = float(stats["damage"]) * float(att["damage_mult"])
		stats["spread_deg"] = float(stats["spread_deg"]) * float(att["spread_mult"])
		stats["recoil"] = float(stats["recoil"]) * float(att["recoil_mult"])
		stats["headshot_mult"] = float(stats["headshot_mult"]) + float(att["headshot_bonus"])
		stats["reload_time"] = float(stats["reload_time"]) * float(att["reload_mult"])
		stats["blast_radius"] = float(stats["blast_radius"]) * float(att["blast_mult"])
		stats["world_blast_radius"] = float(stats["world_blast_radius"]) * float(att["blast_mult"])
		mag_mult_total *= float(att["mag_mult"])

	var base_mag := int(stats["mag_size"])
	if mag_mult_total > 1.0:
		stats["mag_size"] = maxi(1, ceili(float(base_mag) * mag_mult_total))
	else:
		stats["mag_size"] = maxi(1, roundi(float(base_mag) * mag_mult_total))

	stats["has_laser"] = attachments.has("laser")
	stats["has_red_dot"] = attachments.has("red_dot")
	stats["has_flash_hider"] = attachments.has("flash_hider")
	stats["has_extended_mag"] = attachments.has("extended_mag")
	stats["has_heavy_barrel"] = attachments.has("heavy_barrel")
	return stats


static func get_wave_config(day: int) -> Dictionary:
	var d := maxi(1, day)
	var is_final := (d == CAMPAIGN_DAYS)
	var is_endless := (d > CAMPAIGN_DAYS)

	var total_count: int
	if is_endless:
		total_count = 72 + (d - CAMPAIGN_DAYS) * 8
	else:
		total_count = 10 + (d - 1) * 4 + (10 if is_final else 0)

	var spawn_interval := maxf(0.32, 2.1 - float(d - 1) * 0.105)

	var hp_scale: float
	if d <= 5:
		hp_scale = 1.0 + float(d - 1) * 0.05
	elif d <= CAMPAIGN_DAYS:
		hp_scale = 1.2 + float(d - 5) * 0.08
	else:
		hp_scale = 2.0 + float(d - CAMPAIGN_DAYS) * 0.18

	var weights: Dictionary
	if d == 1:
		weights = {"walker": 1.0}
	elif d == 2:
		weights = {"walker": 0.78, "runner": 0.22}
	elif d <= 4:
		weights = {"walker": 0.55, "runner": 0.28, "spitter": 0.17}
	elif d <= 6:
		weights = {"walker": 0.42, "runner": 0.26, "spitter": 0.18, "brute": 0.14}
	elif d <= 9:
		weights = {"walker": 0.34, "runner": 0.24, "spitter": 0.17, "brute": 0.14, "bloater": 0.11}
	elif d <= 14:
		weights = {"walker": 0.24, "runner": 0.26, "spitter": 0.18, "brute": 0.18, "bloater": 0.14}
	else:
		weights = {"walker": 0.18, "runner": 0.27, "spitter": 0.18, "brute": 0.21, "bloater": 0.16}

	return {
		"day": d,
		"total_count": total_count,
		"spawn_interval": spawn_interval,
		"weights": weights,
		"is_final": is_final,
		"is_endless": is_endless,
		"hp_scale": hp_scale,
	}
