class_name GameData
extends RefCounted

const ARENA_W := 1920.0
const ARENA_H := 1080.0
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
## Wipe Them Out! nights are split into three escalating horde waves.
const WAVES_PER_NIGHT := 3

const DIFFICULTY_ORDER: Array[String] = ["normal", "hard", "nightmare"]
const DIFFICULTIES: Dictionary = {
	"normal": {
		"id": "normal",
		"name_key": "diff.normal.name",
		"desc_key": "diff.normal.desc",
		"hp_mult": 1.0,
		"speed_mult": 1.0,
		"damage_mult": 1.0,
		"scrap_mult": 1.0,
	},
	"hard": {
		"id": "hard",
		"name_key": "diff.hard.name",
		"desc_key": "diff.hard.desc",
		"hp_mult": 1.35,
		"speed_mult": 1.15,
		"damage_mult": 1.25,
		"scrap_mult": 1.30,
	},
	"nightmare": {
		"id": "nightmare",
		"name_key": "diff.nightmare.name",
		"desc_key": "diff.nightmare.desc",
		"hp_mult": 1.75,
		"speed_mult": 1.30,
		"damage_mult": 1.50,
		"scrap_mult": 1.65,
	},
}

const BIOME_ORDER: Array[String] = ["camp", "highway", "city"]
const BIOMES: Dictionary = {
	"camp": {
		"id": "camp",
		"name_key": "biome.camp.name",
		"stage_path": "res://assets/wto/diorama_battle_hd.jpg",
	},
	"highway": {
		"id": "highway",
		"name_key": "biome.highway.name",
		"stage_path": "res://assets/wto/diorama_battle_highway.jpg",
	},
	"city": {
		"id": "city",
		"name_key": "biome.city.name",
		"stage_path": "res://assets/wto/diorama_battle_city.jpg",
	},
}

const TRAP_ORDER: Array[String] = ["landmine", "spike_strip"]
const TRAPS: Dictionary = {
	"landmine": {
		"id": "landmine",
		"name_key": "trap.landmine.name",
		"desc_key": "trap.landmine.desc",
		"icon_path": "res://assets/wto/icon_landmine.png",
		"cost": 25,
		"max_owned": 4,
		"damage": 135.0,
		"radius": 138.0,
	},
	"spike_strip": {
		"id": "spike_strip",
		"name_key": "trap.spike_strip.name",
		"desc_key": "trap.spike_strip.desc",
		"icon_path": "res://assets/wto/icon_spikes.png",
		"cost": 30,
		"max_owned": 3,
		"slow_mult": 0.48,
		"slow_duration": 2.2,
		"tick_damage": 10.0,
	},
}

const THROWABLE_ORDER: Array[String] = ["grenade", "molotov"]
const THROWABLES: Dictionary = {
	"grenade": {
		"id": "grenade",
		"name_key": "tactical.grenade.name",
		"short_key": "tactical.grenade.short",
		"desc_key": "tactical.grenade.desc",
		"key_label": "G",
		"cost": 20,
		"max_owned": 5,
		"start_owned": 2,
		"daily_min": 1,
		"cooldown": 3.5,
		"damage": 185.0,
		"radius": 170.0,
		"knockback": 68.0,
		"stun_duration": 0.55,
	},
	"molotov": {
		"id": "molotov",
		"name_key": "tactical.molotov.name",
		"short_key": "tactical.molotov.short",
		"desc_key": "tactical.molotov.desc",
		"key_label": "F",
		"cost": 25,
		"max_owned": 5,
		"start_owned": 1,
		"daily_min": 1,
		"cooldown": 4.5,
		"impact_damage": 32.0,
		"pool_radius": 116.0,
		"pool_duration": 6.0,
		"pool_dps": 44.0,
		"burn_dps": 22.0,
		"burn_duration": 3.2,
		"slow_mult": 0.78,
	},
}

const ACHIEVEMENT_ORDER: Array[String] = [
	"first_blood",
	"sharpshooter_25",
	"sharpshooter_100",
	"combo_king",
	"flawless_night",
	"boss_slayer",
	"crate_hunter",
	"fortress_max",
	"full_squad",
	"arsenal_master",
]
const ACHIEVEMENTS: Dictionary = {
	"first_blood": {"id": "first_blood", "name_key": "ach.first_blood.name", "desc_key": "ach.first_blood.desc", "reward": 15},
	"sharpshooter_25": {"id": "sharpshooter_25", "name_key": "ach.sharpshooter_25.name", "desc_key": "ach.sharpshooter_25.desc", "reward": 35},
	"sharpshooter_100": {"id": "sharpshooter_100", "name_key": "ach.sharpshooter_100.name", "desc_key": "ach.sharpshooter_100.desc", "reward": 90},
	"combo_king": {"id": "combo_king", "name_key": "ach.combo_king.name", "desc_key": "ach.combo_king.desc", "reward": 50},
	"flawless_night": {"id": "flawless_night", "name_key": "ach.flawless_night.name", "desc_key": "ach.flawless_night.desc", "reward": 45},
	"boss_slayer": {"id": "boss_slayer", "name_key": "ach.boss_slayer.name", "desc_key": "ach.boss_slayer.desc", "reward": 60},
	"crate_hunter": {"id": "crate_hunter", "name_key": "ach.crate_hunter.name", "desc_key": "ach.crate_hunter.desc", "reward": 40},
	"fortress_max": {"id": "fortress_max", "name_key": "ach.fortress_max.name", "desc_key": "ach.fortress_max.desc", "reward": 75},
	"full_squad": {"id": "full_squad", "name_key": "ach.full_squad.name", "desc_key": "ach.full_squad.desc", "reward": 60},
	"arsenal_master": {"id": "arsenal_master", "name_key": "ach.arsenal_master.name", "desc_key": "ach.arsenal_master.desc", "reward": 80},
}


static func get_biome_for_day(day: int) -> String:
	var d := maxi(1, day)
	var idx: int = int((d - 1) / 5) % BIOME_ORDER.size()
	return BIOME_ORDER[idx]

const WEAPON_ORDER: Array[String] = [
	"pistol",
	"shotgun",
	"smg",
	"rifle",
	"assault_rifle",
	"sniper",
	"flamethrower",
	"rpg",
]

const ATTACHMENT_ORDER: Array[String] = [
	"laser",
	"red_dot",
	"flash_hider",
	"extended_mag",
	"heavy_barrel",
]

## Realistic per-weapon attachment compatibility:
## - No flash hider on shotgun, pistol, flamethrower, or RPG
## - No red dot on already-scoped marksman rifle or .50 sniper
## - No laser/red_dot/flash_hider on flamethrower (only larger tank + heavy nozzle)
## - RPG only accepts reinforced heavy warhead/barrel (no red dot, mag, laser, flash hider)
const WEAPON_COMPATIBLE_ATTACHMENTS: Dictionary = {
	"pistol": ["laser", "red_dot", "extended_mag", "heavy_barrel"],
	"smg": ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"],
	"shotgun": ["laser", "red_dot", "extended_mag", "heavy_barrel"],
	"rifle": ["flash_hider", "extended_mag", "heavy_barrel"],
	"assault_rifle": ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"],
	"sniper": ["flash_hider", "extended_mag", "heavy_barrel"],
	"flamethrower": ["extended_mag", "heavy_barrel"],
	"rpg": ["heavy_barrel"],
}


static func get_compatible_attachments(weapon_id: String) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = WEAPON_COMPATIBLE_ATTACHMENTS.get(weapon_id, ATTACHMENT_ORDER)
	if raw is Array:
		for entry in (raw as Array):
			var aid: String = String(entry)
			if ATTACHMENTS.has(aid) and not out.has(aid):
				out.append(aid)
	return out


static func is_attachment_compatible(weapon_id: String, att_id: String) -> bool:
	if not WEAPONS.has(weapon_id) or not ATTACHMENTS.has(att_id):
		return false
	return get_compatible_attachments(weapon_id).has(att_id)

const WEAPONS: Dictionary = {
	"pistol": {
		"id": "pistol",
		"name": "9mm Pistol",
		"name_key": "weapon.pistol.name",
		"desc_key": "weapon.pistol.desc",
		"trait_key": "weapon.trait.pistol",
		"icon_path": "res://assets/ui/weapons/pistol.png",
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
		"start_reserve": 144,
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
		"name_key": "weapon.shotgun.name",
		"desc_key": "weapon.shotgun.desc",
		"trait_key": "weapon.trait.shotgun",
		"icon_path": "res://assets/ui/weapons/shotgun.png",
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
		"knockback": 32.0,
		"close_range": 350.0,
		"close_knockback_mult": 2.35,
		"stagger_duration": 0.36,
		"world_knockback": 1.60,
		"world_blast_radius": 0.0,
		"start_reserve": 32,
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
		"name_key": "weapon.smg.name",
		"desc_key": "weapon.smg.desc",
		"trait_key": "weapon.trait.smg",
		"icon_path": "res://assets/ui/weapons/smg.png",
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
		"move_speed_mult": 1.25,
		"world_knockback": 0.22,
		"world_blast_radius": 0.0,
		"start_reserve": 160,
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
		"name_key": "weapon.rifle.name",
		"desc_key": "weapon.rifle.desc",
		"trait_key": "weapon.trait.rifle",
		"icon_path": "res://assets/ui/weapons/rifle.png",
		"damage": 82.0,
		"fire_rate": 1.7,
		"mag_size": 8,
		"reload_time": 1.75,
		"spread_deg": 0.8,
		"recoil": 4.8,
		"pellets": 1,
		"pierce": 3,
		"armor_pierce": 0.35,
		"blast_radius": 0.0,
		"headshot_mult": 2.6,
		"knockback": 22.0,
		"world_knockback": 1.10,
		"world_blast_radius": 0.0,
		"start_reserve": 44,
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
		"name_key": "weapon.assault_rifle.name",
		"desc_key": "weapon.assault_rifle.desc",
		"trait_key": "weapon.trait.assault_rifle",
		"icon_path": "res://assets/ui/weapons/assault_rifle.png",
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
		"start_reserve": 135,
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
	"sniper": {
		"id": "sniper",
		"name": "Anti-Materiel Sniper",
		"name_key": "weapon.sniper.name",
		"desc_key": "weapon.sniper.desc",
		"trait_key": "weapon.trait.sniper",
		"icon_path": "res://assets/ui/weapons/sniper.png",
		"damage": 135.0,
		"fire_rate": 0.95,
		"mag_size": 5,
		"reload_time": 2.15,
		"spread_deg": 0.35,
		"recoil": 6.8,
		"pellets": 1,
		"pierce": 4,
		"armor_pierce": 0.75,
		"blast_radius": 0.0,
		"headshot_mult": 3.2,
		"knockback": 32.0,
		"world_knockback": 1.80,
		"world_blast_radius": 0.0,
		"start_reserve": 20,
		"ammo_pack_amount": 10,
		"ammo_cost": 32,
		"unlock_cost": 290,
		"unlock_day": 8,
		"auto": false,
		"sfx": "sniper",
		"length": 44.0,
		"color": Color(0.46, 0.54, 0.44),
		"weapon_model_path": "res://assets/models/wpn_rifle.glb",
		"muzzle_length": 1.18,
	},
	"flamethrower": {
		"id": "flamethrower",
		"name": "Incinerator",
		"name_key": "weapon.flamethrower.name",
		"desc_key": "weapon.flamethrower.desc",
		"trait_key": "weapon.trait.flamethrower",
		"icon_path": "res://assets/ui/weapons/flamethrower.png",
		"damage": 16.0,
		"fire_rate": 12.5,
		"mag_size": 60,
		"reload_time": 2.25,
		"spread_deg": 14.0,
		"recoil": 0.9,
		"pellets": 2,
		"pierce": 3,
		"blast_radius": 0.0,
		"headshot_mult": 1.1,
		"knockback": 3.0,
		"world_knockback": 0.15,
		"world_blast_radius": 0.0,
		"burn_dps": 24.0,
		"burn_duration": 3.4,
		"ground_fire_radius": 58.0,
		"ground_fire_duration": 3.2,
		"ground_fire_dps": 26.0,
		"max_range": 450.0,
		"start_reserve": 150,
		"ammo_pack_amount": 90,
		"ammo_cost": 34,
		"unlock_cost": 310,
		"unlock_day": 9,
		"auto": true,
		"sfx": "flamethrower",
		"length": 40.0,
		"color": Color(0.86, 0.44, 0.18),
		"weapon_model_path": "res://assets/models/wpn_rpg.glb",
		"muzzle_length": 1.05,
	},
	"rpg": {
		"id": "rpg",
		"name": "RPG Launcher",
		"name_key": "weapon.rpg.name",
		"desc_key": "weapon.rpg.desc",
		"trait_key": "weapon.trait.rpg",
		"icon_path": "res://assets/ui/weapons/rpg.png",
		"damage": 220.0,
		"fire_rate": 0.55,
		"mag_size": 1,
		"reload_time": 2.4,
		"spread_deg": 1.5,
		"recoil": 9.0,
		"pellets": 1,
		"pierce": 1,
		"armor_pierce": 1.0,
		"blast_radius": 135.0,
		"headshot_mult": 1.0,
		"knockback": 45.0,
		"world_knockback": 3.40,
		"world_blast_radius": 3.2,
		"start_reserve": 3,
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
		"name_key": "attachment.laser.name",
		"desc_key": "attachment.laser.desc",
		"cost": 45,
		"icon_path": "res://assets/ui/attachments/laser.png",
		"desc": "Tightens spread by 28% and steadies recoil, but the extra rail hardware slows reloads by 4%.",
		"spread_mult": 0.72,
		"recoil_mult": 0.88,
		"damage_mult": 1.0,
		"mag_mult": 1.0,
		"reload_mult": 1.04,
		"fire_rate_mult": 1.0,
		"headshot_bonus": 0.0,
		"blast_mult": 1.0,
		"stat_deltas": [
			{"stat": "accuracy", "delta": 2.0, "text_key": "stat.accuracy", "value_text": "+2", "positive": true},
			{"stat": "stability", "delta": 1.0, "text_key": "stat.stability", "value_text": "+1", "positive": true},
			{"stat": "handling", "delta": -1.0, "text_key": "stat.handling", "value_text": "-1", "positive": false},
		],
	},
	"red_dot": {
		"id": "red_dot",
		"name": "Red Dot Optic",
		"name_key": "attachment.red_dot.name",
		"desc_key": "attachment.red_dot.desc",
		"cost": 55,
		"icon_path": "res://assets/ui/attachments/red_dot.png",
		"desc": "Best accuracy in the game (+3) and +0.25x headshot, at the cost of 6% slower reloads.",
		"spread_mult": 0.62,
		"recoil_mult": 1.0,
		"damage_mult": 1.0,
		"mag_mult": 1.0,
		"reload_mult": 1.06,
		"fire_rate_mult": 1.0,
		"headshot_bonus": 0.25,
		"blast_mult": 1.0,
		"stat_deltas": [
			{"stat": "accuracy", "delta": 3.0, "text_key": "stat.accuracy", "value_text": "+3", "positive": true},
			{"stat": "headshot", "delta": 0.25, "text_key": "stat.headshot", "value_text": "+0.25x", "positive": true},
			{"stat": "handling", "delta": -1.0, "text_key": "stat.handling", "value_text": "-1", "positive": false},
		],
	},
	"flash_hider": {
		"id": "flash_hider",
		"name": "Flash Hider",
		"name_key": "attachment.flash_hider.name",
		"desc_key": "attachment.flash_hider.desc",
		"cost": 50,
		"icon_path": "res://assets/ui/attachments/flash_hider.png",
		"desc": "Cuts recoil by 32% and hides the muzzle flash, but the pressure bleed costs 4% damage.",
		"spread_mult": 0.88,
		"recoil_mult": 0.68,
		"damage_mult": 0.96,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"fire_rate_mult": 1.0,
		"headshot_bonus": 0.0,
		"blast_mult": 1.0,
		"stat_deltas": [
			{"stat": "stability", "delta": 2.0, "text_key": "stat.stability", "value_text": "+2", "positive": true},
			{"stat": "accuracy", "delta": 1.0, "text_key": "stat.accuracy", "value_text": "+1", "positive": true},
			{"stat": "damage", "delta": -4.0, "text_key": "stat.damage", "value_text": "-4%", "positive": false},
		],
	},
	"extended_mag": {
		"id": "extended_mag",
		"name": "Extended Mag",
		"name_key": "attachment.extended_mag.name",
		"desc_key": "attachment.extended_mag.desc",
		"cost": 65,
		"icon_path": "res://assets/ui/attachments/extended_mag.png",
		"desc": "+50% magazine capacity, but the heavier drum slows reloads by 18%.",
		"spread_mult": 1.0,
		"recoil_mult": 1.0,
		"damage_mult": 1.0,
		"mag_mult": 1.50,
		"reload_mult": 1.18,
		"fire_rate_mult": 1.0,
		"headshot_bonus": 0.0,
		"blast_mult": 1.0,
		"stat_deltas": [
			{"stat": "magazine", "delta": 50.0, "text_key": "stat.magazine", "value_text": "+50%", "positive": true},
			{"stat": "reload", "delta": -18.0, "text_key": "stat.reload", "value_text": "-18%", "positive": false},
		],
	},
	"heavy_barrel": {
		"id": "heavy_barrel",
		"name": "Heavy Barrel",
		"name_key": "attachment.heavy_barrel.name",
		"desc_key": "attachment.heavy_barrel.desc",
		"cost": 80,
		"icon_path": "res://assets/ui/attachments/heavy_barrel.png",
		"desc": "+22% damage and +15% blast, paid for with 8% fire rate and 12% more recoil.",
		"spread_mult": 1.0,
		"recoil_mult": 1.12,
		"damage_mult": 1.22,
		"mag_mult": 1.0,
		"reload_mult": 1.0,
		"fire_rate_mult": 0.92,
		"headshot_bonus": 0.0,
		"blast_mult": 1.15,
		"stat_deltas": [
			{"stat": "damage", "delta": 22.0, "text_key": "stat.damage", "value_text": "+22%", "positive": true},
			{"stat": "blast", "delta": 15.0, "text_key": "stat.blast", "value_text": "+15%", "positive": true},
			{"stat": "fire_rate", "delta": -8.0, "text_key": "stat.fire_rate", "value_text": "-8%", "positive": false},
			{"stat": "stability", "delta": -1.0, "text_key": "stat.stability", "value_text": "-1", "positive": false},
		],
	},
}

const BARRICADE_TIERS: Array[Dictionary] = [
	{
		"tier": 0,
		"name": "Wood Barricade",
		"name_key": "barricade.t0.name",
		"desc_key": "barricade.t0.desc",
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
		"name_key": "barricade.t1.name",
		"desc_key": "barricade.t1.desc",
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
		"name_key": "barricade.t2.name",
		"desc_key": "barricade.t2.desc",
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
		"name_key": "barricade.t3.name",
		"desc_key": "barricade.t3.desc",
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
		"max_hp": 76.0,
		"speed": 46.0,
		"attack_damage": 16.0,
		"attack_interval": 1.0,
		"attack_range": 26.0,
		"scrap_reward": 4,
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
		"sprite_path": "res://assets/wto/zombie_walker.png",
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
		"max_hp": 52.0,
		"speed": 115.0,
		"attack_damage": 12.0,
		"attack_interval": 0.65,
		"attack_range": 24.0,
		"scrap_reward": 6,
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
		"sprite_path": "res://assets/wto/zombie_runner.png",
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
		"max_hp": 330.0,
		"speed": 30.0,
		"attack_damage": 38.0,
		"attack_interval": 1.5,
		"attack_range": 34.0,
		"scrap_reward": 14,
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
		"sprite_path": "res://assets/wto/zombie_brute.png",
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
		"max_hp": 74.0,
		"speed": 42.0,
		"attack_damage": 19.0,
		"attack_interval": 2.0,
		"attack_range": 310.0,
		"scrap_reward": 9,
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
		"sprite_path": "res://assets/wto/zombie_spitter.png",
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
		"max_hp": 180.0,
		"speed": 34.0,
		"attack_damage": 28.0,
		"attack_interval": 1.4,
		"attack_range": 28.0,
		"scrap_reward": 12,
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
		"sprite_path": "res://assets/wto/zombie_bloater.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_bloater_sheet.png",
		"world_height": 2.05,
		"world_radius": 0.58,
		"world_speed": 1.1,
		"world_attack_range": 0.85,
		"world_explode_radius": 2.8,
	},
	# Gate Boss: the diorama's wall-breaker. Appears on waves 3, 6, 9, 12, 15
	# and on every 3rd endless wave, escorted by a full-width horde.
	"boss": {
		"id": "boss",
		"name": "Gate Boss",
		"name_key": "zombie.boss.name",
		"subtitle_key": "zombie.boss.subtitle",
		"role_key": "zombie.boss.role",
		"hp_label_key": "zombie.boss.hp_label",
		"speed_label_key": "zombie.boss.speed_label",
		"threat_key": "zombie.boss.threat",
		"tip_key": "zombie.boss.tip",
		"ability_key": "zombie.boss.ability",
		"boss_banner_key": "wto.boss_incoming",
		"max_hp": 620.0,
		"speed": 26.0,
		"attack_damage": 52.0,
		"attack_interval": 1.9,
		"attack_range": 40.0,
		"scrap_reward": 60,
		"radius": 34.0,
		"height": 112.0,
		"head_offset_y": -88.0,
		"head_radius": 16.0,
		"color": Color(0.16, 0.13, 0.13),
		"accent_color": Color(0.86, 0.20, 0.18),
		"explodes": false,
		"explode_radius": 0.0,
		"explode_damage": 0.0,
		"ranged": false,
		"projectile_speed": 0.0,
		"armor": 0.25,
		"is_boss": true,
		"sprite_path": "res://assets/wto/zombie_boss.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_boss_sheet.png",
		"world_height": 3.10,
		"world_radius": 0.95,
		"world_speed": 0.82,
		"world_attack_range": 1.20,
		"world_explode_radius": 0.0,
	},
	# Acid Titan: 2nd Boss archetype appearing on nights 6, 12, and alternating endless bosses.
	"acid_titan": {
		"id": "acid_titan",
		"name": "Acid Titan",
		"name_key": "zombie.acid_titan.name",
		"subtitle_key": "zombie.acid_titan.subtitle",
		"role_key": "zombie.acid_titan.role",
		"hp_label_key": "zombie.acid_titan.hp_label",
		"speed_label_key": "zombie.acid_titan.speed_label",
		"threat_key": "zombie.acid_titan.threat",
		"tip_key": "zombie.acid_titan.tip",
		"ability_key": "zombie.acid_titan.ability",
		"boss_banner_key": "wto.boss_incoming",
		"max_hp": 720.0,
		"speed": 24.0,
		"attack_damage": 36.0,
		"attack_interval": 2.1,
		"attack_range": 42.0,
		"scrap_reward": 75,
		"radius": 35.0,
		"height": 114.0,
		"head_offset_y": -88.0,
		"head_radius": 16.0,
		"color": Color(0.14, 0.24, 0.14),
		"accent_color": Color(0.42, 0.96, 0.28),
		"explodes": true,
		"explode_radius": 140.0,
		"explode_damage": 40.0,
		"ranged": true,
		"acid_volleys": 3,
		"projectile_speed": 240.0,
		"armor": 0.30,
		"is_boss": true,
		"sprite_path": "res://assets/wto/zombie_acid_titan.png",
		"anim_sheet_path": "res://assets/sprites/anim/zombie_boss_sheet.png",
		"world_height": 3.15,
		"world_radius": 0.98,
		"world_speed": 0.78,
		"world_attack_range": 1.25,
		"world_explode_radius": 3.0,
	},
	"shielder": {
		"id": "shielder",
		"name": "Riot Shielder",
		"name_key": "zombie.shielder.name",
		"subtitle_key": "zombie.shielder.subtitle",
		"role_key": "zombie.shielder.role",
		"hp_label_key": "zombie.shielder.hp_label",
		"speed_label_key": "zombie.shielder.speed_label",
		"threat_key": "zombie.shielder.threat",
		"tip_key": "zombie.shielder.tip",
		"ability_key": "zombie.shielder.ability",
		"max_hp": 155.0,
		"speed": 26.0,
		"attack_damage": 14.0,
		"attack_interval": 1.35,
		"attack_range": 30.0,
		"scrap_reward": 24,
		"radius": 24.0,
		"height": 84.0,
		"head_offset_y": -64.0,
		"head_radius": 11.0,
		"color": Color(0.24, 0.28, 0.30),
		"accent_color": Color(0.92, 0.74, 0.22),
		"explodes": false,
		"ranged": false,
		"armor": 0.78,
		"has_shield": true,
		"sprite_path": "res://assets/wto/zombie_shielder.png",
		"world_height": 2.05,
		"world_radius": 0.56,
		"world_speed": 1.05,
		"world_attack_range": 0.95,
		"world_explode_radius": 0.0,
	},
	"howler": {
		"id": "howler",
		"name": "Horde Howler",
		"name_key": "zombie.howler.name",
		"subtitle_key": "zombie.howler.subtitle",
		"role_key": "zombie.howler.role",
		"hp_label_key": "zombie.howler.hp_label",
		"speed_label_key": "zombie.howler.speed_label",
		"threat_key": "zombie.howler.threat",
		"tip_key": "zombie.howler.tip",
		"ability_key": "zombie.howler.ability",
		"max_hp": 92.0,
		"speed": 34.0,
		"attack_damage": 8.0,
		"attack_interval": 1.5,
		"attack_range": 26.0,
		"scrap_reward": 26,
		"radius": 20.0,
		"height": 76.0,
		"head_offset_y": -58.0,
		"head_radius": 10.0,
		"color": Color(0.26, 0.22, 0.24),
		"accent_color": Color(1.0, 0.34, 0.16),
		"explodes": false,
		"ranged": false,
		"is_howler": true,
		"howl_interval": 6.5,
		"howl_radius": 380.0,
		"howl_speed_mult": 1.38,
		"howl_duration": 4.5,
		"armor": 0.0,
		"sprite_path": "res://assets/wto/zombie_howler.png",
		"world_height": 1.85,
		"world_radius": 0.44,
		"world_speed": 1.42,
		"world_attack_range": 0.85,
		"world_explode_radius": 0.0,
	},
}


const SKILL_MAX_LEVEL := 5
const SKILL_COSTS: Array[int] = [45, 75, 115, 165, 230]

const PLAYER_SKILL_ORDER: Array[String] = [
	"marksmanship",
	"fast_hands",
	"fortification",
	"scavenger",
]

## Survivor attributes: 4 skills, level 0..5, cost table shared by all four.
const PLAYER_SKILLS: Dictionary = {
	"marksmanship": {
		"id": "marksmanship",
		"name": "Marksmanship",
		"name_key": "skill.marksmanship.name",
		"desc_key": "skill.marksmanship.desc",
		"max_level": SKILL_MAX_LEVEL,
		"costs": SKILL_COSTS,
		"spread_mult_per_level": 0.92,
		"headshot_bonus_per_level": 0.08,
	},
	"fast_hands": {
		"id": "fast_hands",
		"name": "Fast Hands",
		"name_key": "skill.fast_hands.name",
		"desc_key": "skill.fast_hands.desc",
		"max_level": SKILL_MAX_LEVEL,
		"costs": SKILL_COSTS,
		"reload_mult_per_level": 0.91,
	},
	"fortification": {
		"id": "fortification",
		"name": "Fortification",
		"name_key": "skill.fortification.name",
		"desc_key": "skill.fortification.desc",
		"max_level": SKILL_MAX_LEVEL,
		"costs": SKILL_COSTS,
		"barricade_hp_bonus_per_level": 0.15,
		"repair_cost_reduction_per_level": 0.10,
		"repair_cost_floor": 0.50,
	},
	"scavenger": {
		"id": "scavenger",
		"name": "Scavenger",
		"name_key": "skill.scavenger.name",
		"desc_key": "skill.scavenger.desc",
		"max_level": SKILL_MAX_LEVEL,
		"costs": SKILL_COSTS,
		"scrap_bonus_per_level": 0.12,
		"ammo_pack_bonus_per_level": 0.15,
	},
}


## Wipe Them Out! Phase 2 — branching upgrade tree, in display order.
## Two roots (`dmg_boost`, `wall_hp`) open an orthogonal 7x4 grid:
## the top branch is weapons/firepower, the middle is electricity,
## the right branch is barricade/turret, and Dax/Mia hang off the wall line.
const UPGRADE_TREE_ORDER: Array[String] = [
	"dmg_boost",
	"fire_rate",
	"crit_chance",
	"explosive_unlock",
	"explosive_power",
	"electric_unlock",
	"electric_chance",
	"electric_chain",
	"reload_speed",
	"scrap_gain",
	"wall_hp",
	"wall_regen",
	"turret_unlock",
	"turret_fire",
	"turret_range",
	"turret_twin",
	"wall_thorns",
	"recruit_dax",
	"recruit_mia",
]

const UPGRADE_TREE: Dictionary = {
	"dmg_boost": {
		"id": "dmg_boost",
		"name_key": "tree.dmg_boost.name",
		"desc_key": "tree.dmg_boost.desc",
		"icon_path": "res://assets/wto/tree/dmg_boost.png",
		"max_level": 8,
		"base_cost": 20,
		"cost_step": 18,
		"requires": [],
		"grid_pos": Vector2(3, 1),
	},
	"fire_rate": {
		"id": "fire_rate",
		"name_key": "tree.fire_rate.name",
		"desc_key": "tree.fire_rate.desc",
		"icon_path": "res://assets/wto/tree/fire_rate.png",
		"max_level": 6,
		"base_cost": 25,
		"cost_step": 22,
		"requires": ["dmg_boost"],
		"grid_pos": Vector2(3, 0),
	},
	"crit_chance": {
		"id": "crit_chance",
		"name_key": "tree.crit_chance.name",
		"desc_key": "tree.crit_chance.desc",
		"icon_path": "res://assets/wto/tree/crit_chance.png",
		"max_level": 6,
		"base_cost": 30,
		"cost_step": 25,
		"requires": ["fire_rate"],
		"grid_pos": Vector2(2, 0),
	},
	"explosive_unlock": {
		"id": "explosive_unlock",
		"name_key": "tree.explosive_unlock.name",
		"desc_key": "tree.explosive_unlock.desc",
		"icon_path": "res://assets/wto/tree/explosive_unlock.png",
		"max_level": 1,
		"base_cost": 80,
		"cost_step": 0,
		"requires": ["crit_chance"],
		"grid_pos": Vector2(1, 0),
	},
	"explosive_power": {
		"id": "explosive_power",
		"name_key": "tree.explosive_power.name",
		"desc_key": "tree.explosive_power.desc",
		"icon_path": "res://assets/wto/tree/explosive_power.png",
		"max_level": 5,
		"base_cost": 45,
		"cost_step": 35,
		"requires": ["explosive_unlock"],
		"grid_pos": Vector2(0, 0),
	},
	"electric_unlock": {
		"id": "electric_unlock",
		"name_key": "tree.electric_unlock.name",
		"desc_key": "tree.electric_unlock.desc",
		"icon_path": "res://assets/wto/tree/electric_unlock.png",
		"max_level": 1,
		"base_cost": 70,
		"cost_step": 0,
		"requires": ["dmg_boost"],
		"grid_pos": Vector2(2, 1),
	},
	"electric_chance": {
		"id": "electric_chance",
		"name_key": "tree.electric_chance.name",
		"desc_key": "tree.electric_chance.desc",
		"icon_path": "res://assets/wto/tree/electric_chance.png",
		"max_level": 5,
		"base_cost": 35,
		"cost_step": 28,
		"requires": ["electric_unlock"],
		"grid_pos": Vector2(1, 1),
	},
	"electric_chain": {
		"id": "electric_chain",
		"name_key": "tree.electric_chain.name",
		"desc_key": "tree.electric_chain.desc",
		"icon_path": "res://assets/wto/tree/electric_chain.png",
		"max_level": 4,
		"base_cost": 50,
		"cost_step": 40,
		"requires": ["electric_chance"],
		"grid_pos": Vector2(0, 1),
	},
	"reload_speed": {
		"id": "reload_speed",
		"name_key": "tree.reload_speed.name",
		"desc_key": "tree.reload_speed.desc",
		"icon_path": "res://assets/wto/tree/reload_speed.png",
		"max_level": 5,
		"base_cost": 25,
		"cost_step": 20,
		"requires": ["dmg_boost"],
		"grid_pos": Vector2(3, 2),
	},
	"scrap_gain": {
		"id": "scrap_gain",
		"name_key": "tree.scrap_gain.name",
		"desc_key": "tree.scrap_gain.desc",
		"icon_path": "res://assets/wto/tree/scrap_gain.png",
		"max_level": 6,
		"base_cost": 30,
		"cost_step": 25,
		"requires": ["reload_speed"],
		"grid_pos": Vector2(2, 2),
	},
	"wall_hp": {
		"id": "wall_hp",
		"name_key": "tree.wall_hp.name",
		"desc_key": "tree.wall_hp.desc",
		"icon_path": "res://assets/wto/tree/wall_hp.png",
		"max_level": 8,
		"base_cost": 20,
		"cost_step": 18,
		"requires": [],
		"grid_pos": Vector2(4, 1),
	},
	"wall_regen": {
		"id": "wall_regen",
		"name_key": "tree.wall_regen.name",
		"desc_key": "tree.wall_regen.desc",
		"icon_path": "res://assets/wto/tree/wall_regen.png",
		"max_level": 4,
		"base_cost": 40,
		"cost_step": 32,
		"requires": ["wall_hp"],
		"grid_pos": Vector2(5, 1),
	},
	"turret_unlock": {
		"id": "turret_unlock",
		"name_key": "tree.turret_unlock.name",
		"desc_key": "tree.turret_unlock.desc",
		"icon_path": "res://assets/wto/tree/turret_unlock.png",
		"max_level": 1,
		"base_cost": 95,
		"cost_step": 0,
		"requires": ["wall_regen"],
		"grid_pos": Vector2(6, 1),
	},
	"turret_fire": {
		"id": "turret_fire",
		"name_key": "tree.turret_fire.name",
		"desc_key": "tree.turret_fire.desc",
		"icon_path": "res://assets/wto/tree/turret_fire.png",
		"max_level": 4,
		"base_cost": 45,
		"cost_step": 35,
		"requires": ["turret_unlock"],
		"grid_pos": Vector2(6, 0),
	},
	"turret_range": {
		"id": "turret_range",
		"name_key": "tree.turret_range.name",
		"desc_key": "tree.turret_range.desc",
		"icon_path": "res://assets/wto/tree/turret_range.png",
		"max_level": 3,
		"base_cost": 40,
		"cost_step": 30,
		"requires": ["turret_unlock"],
		"grid_pos": Vector2(6, 2),
	},
	"turret_twin": {
		"id": "turret_twin",
		"name_key": "tree.turret_twin.name",
		"desc_key": "tree.turret_twin.desc",
		"icon_path": "res://assets/wto/tree/turret_twin.png",
		"max_level": 1,
		"base_cost": 160,
		"cost_step": 0,
		"requires": ["turret_range"],
		"grid_pos": Vector2(6, 3),
	},
	"wall_thorns": {
		"id": "wall_thorns",
		"name_key": "tree.wall_thorns.name",
		"desc_key": "tree.wall_thorns.desc",
		"icon_path": "res://assets/wto/tree/wall_thorns.png",
		"max_level": 3,
		"base_cost": 45,
		"cost_step": 35,
		"requires": ["wall_hp"],
		"grid_pos": Vector2(5, 2),
	},
	"recruit_dax": {
		"id": "recruit_dax",
		"name_key": "tree.recruit_dax.name",
		"desc_key": "tree.recruit_dax.desc",
		"icon_path": "res://assets/wto/tree/recruit_dax.png",
		"max_level": 1,
		"base_cost": 90,
		"cost_step": 0,
		"requires": ["wall_hp"],
		"grid_pos": Vector2(4, 2),
	},
	"recruit_mia": {
		"id": "recruit_mia",
		"name_key": "tree.recruit_mia.name",
		"desc_key": "tree.recruit_mia.desc",
		"icon_path": "res://assets/wto/tree/recruit_mia.png",
		"max_level": 1,
		"base_cost": 130,
		"cost_step": 0,
		"requires": ["recruit_dax"],
		"grid_pos": Vector2(4, 3),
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
		stats["damage"] = float(stats["damage"]) * float(att.get("damage_mult", 1.0))
		stats["spread_deg"] = float(stats["spread_deg"]) * float(att.get("spread_mult", 1.0))
		stats["recoil"] = float(stats["recoil"]) * float(att.get("recoil_mult", 1.0))
		stats["headshot_mult"] = float(stats["headshot_mult"]) + float(att.get("headshot_bonus", 0.0))
		stats["reload_time"] = float(stats["reload_time"]) * float(att.get("reload_mult", 1.0))
		stats["fire_rate"] = float(stats["fire_rate"]) * float(att.get("fire_rate_mult", 1.0))
		stats["blast_radius"] = float(stats["blast_radius"]) * float(att.get("blast_mult", 1.0))
		stats["world_blast_radius"] = float(stats["world_blast_radius"]) * float(att.get("blast_mult", 1.0))
		mag_mult_total *= float(att.get("mag_mult", 1.0))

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


## Gate Boss nights: campaign waves 3, 6, 9, 12, 15 and every 3rd endless wave.
static func is_boss_day(day: int) -> bool:
	var d := maxi(1, day)
	if d > CAMPAIGN_DAYS:
		return (d - CAMPAIGN_DAYS) % 3 == 0
	return d >= 3 and d % 3 == 0


## Splits a night's horde into WAVES_PER_NIGHT escalating slices (last one is
## always the fattest so the night ends on the heaviest push).
static func get_wave_sizes(total: int) -> Array[int]:
	var waves := WAVES_PER_NIGHT
	var sizes: Array[int] = []
	var safe_total: int = maxi(waves, total)
	var weight_sum: int = 0
	for index in waves:
		weight_sum += index + 1
	var allocated: int = 0
	for index in waves:
		var part: int = (safe_total * (index + 1)) / weight_sum
		sizes.append(maxi(1, part))
		allocated += part
	sizes[waves - 1] = maxi(1, sizes[waves - 1] + (safe_total - allocated))
	return sizes


# --- Night Modifiers (escalating tactical pressure from Day 4+) ---
const NIGHT_EVENTS: Dictionary = {
	"blood_moon": {
		"id": "blood_moon",
		"name_key": "event.blood_moon.name",
		"desc_key": "event.blood_moon.desc",
		"count_mult": 1.35,
		"speed_mult": 1.32,
		"hp_mult": 1.10,
		"interval_mult": 0.80,
		"scrap_mult": 1.25,
		"elite_bonus": 0.08,
		"fog_amount": 0.68,
		"tint": Color(0.75, 0.10, 0.08, 0.22),
	},
	"runner_rush": {
		"id": "runner_rush",
		"name_key": "event.runner_rush.name",
		"desc_key": "event.runner_rush.desc",
		"count_mult": 1.28,
		"speed_mult": 1.22,
		"hp_mult": 1.0,
		"interval_mult": 0.76,
		"scrap_mult": 1.15,
		"elite_bonus": 0.06,
		"fog_amount": 0.62,
		"force_weights": {"runner": 0.52, "walker": 0.22, "spitter": 0.12, "howler": 0.08, "bloater": 0.06},
	},
	"armored_push": {
		"id": "armored_push",
		"name_key": "event.armored_push.name",
		"desc_key": "event.armored_push.desc",
		"count_mult": 1.12,
		"speed_mult": 1.04,
		"hp_mult": 1.32,
		"interval_mult": 0.90,
		"scrap_mult": 1.20,
		"elite_bonus": 0.14,
		"fog_amount": 0.64,
		"force_weights": {"brute": 0.28, "shielder": 0.22, "bloater": 0.20, "walker": 0.16, "spitter": 0.14},
	},
	"dense_fog": {
		"id": "dense_fog",
		"name_key": "event.dense_fog.name",
		"desc_key": "event.dense_fog.desc",
		"count_mult": 1.22,
		"speed_mult": 1.16,
		"hp_mult": 1.12,
		"interval_mult": 0.84,
		"scrap_mult": 1.25,
		"elite_bonus": 0.18,
		"fog_amount": 0.90,
		"tint": Color(0.06, 0.09, 0.12, 0.30),
	},
}

const NIGHT_EVENT_SCHEDULE: Dictionary = {
	4: "blood_moon",
	5: "runner_rush",
	7: "armored_push",
	8: "dense_fog",
	10: "blood_moon",
	11: "runner_rush",
	13: "armored_push",
	14: "dense_fog",
}


static func get_night_event(day: int) -> Dictionary:
	var d := maxi(1, day)
	if is_boss_day(d):
		return {}
	if NIGHT_EVENT_SCHEDULE.has(d):
		var eid: String = String(NIGHT_EVENT_SCHEDULE[d])
		return (NIGHT_EVENTS[eid] as Dictionary).duplicate(true)
	if d > CAMPAIGN_DAYS:
		var cycle: Array[String] = ["blood_moon", "runner_rush", "armored_push", "dense_fog"]
		var pick: String = cycle[(d - CAMPAIGN_DAYS) % cycle.size()]
		return (NIGHT_EVENTS[pick] as Dictionary).duplicate(true)
	return {}


static func get_wave_config(day: int) -> Dictionary:
	var d := maxi(1, day)
	var is_final := (d == CAMPAIGN_DAYS)
	var is_endless := (d > CAMPAIGN_DAYS)
	var boss_day := is_boss_day(d)
	var night_event: Dictionary = get_night_event(d)

	# True survival horde density: 30 zombies Night 1 -> 96+ Night 15 -> steep endless escalation
	var base_count: int
	if is_endless:
		base_count = 104 + (d - CAMPAIGN_DAYS) * 10
	else:
		base_count = 30 + int(round(float(d - 1) * 4.5)) + (8 if is_final else 0)
	var total_count: int = maxi(16, int(round(float(base_count) * float(night_event.get("count_mult", 1.0)))))

	var spawn_interval := maxf(0.14, (0.82 - float(d - 1) * 0.046) * float(night_event.get("interval_mult", 1.0)))

	# Steep HP curve matching player tree/weapon/squad/turret DPS progression:
	# Day 1 = 1.0x, Day 5 = 1.60x, Day 10 = 2.90x, Day 15 = 5.00x, Endless +0.65x/night
	var hp_scale: float
	if d <= 5:
		hp_scale = 1.0 + float(d - 1) * 0.15
	elif d <= 10:
		hp_scale = 1.60 + float(d - 5) * 0.26
	elif d <= CAMPAIGN_DAYS:
		hp_scale = 2.90 + float(d - 10) * 0.42
	else:
		hp_scale = 5.00 + float(d - CAMPAIGN_DAYS) * 0.65
	hp_scale *= float(night_event.get("hp_mult", 1.0))

	var weights: Dictionary
	if night_event.has("force_weights"):
		weights = (night_event["force_weights"] as Dictionary).duplicate(true)
	elif d == 1:
		weights = {"walker": 0.80, "runner": 0.20}
	elif d == 2:
		weights = {"walker": 0.64, "runner": 0.30, "spitter": 0.06}
	elif d <= 4:
		weights = {"walker": 0.44, "runner": 0.28, "spitter": 0.16, "shielder": 0.12}
	elif d <= 6:
		weights = {"walker": 0.30, "runner": 0.24, "spitter": 0.14, "brute": 0.12, "shielder": 0.12, "howler": 0.08}
	elif d <= 9:
		weights = {"walker": 0.22, "runner": 0.22, "spitter": 0.14, "brute": 0.14, "bloater": 0.10, "shielder": 0.10, "howler": 0.08}
	elif d <= 14:
		weights = {"walker": 0.16, "runner": 0.22, "spitter": 0.14, "brute": 0.16, "bloater": 0.12, "shielder": 0.11, "howler": 0.09}
	else:
		weights = {"walker": 0.12, "runner": 0.22, "spitter": 0.14, "brute": 0.18, "bloater": 0.12, "shielder": 0.12, "howler": 0.10}

	var elite_chance: float = 0.0 if d <= 1 else clampf(0.05 + float(d - 2) * 0.016 + float(night_event.get("elite_bonus", 0.0)), 0.0, 0.45)
	var wave_sizes := get_wave_sizes(total_count - (1 if boss_day else 0))

	var boss_type_name := ""
	if boss_day:
		var boss_cycle := int(d / 3)
		boss_type_name = "acid_titan" if (boss_cycle % 2 == 0) else "boss"

	return {
		"day": d,
		"total_count": total_count,
		"spawn_interval": spawn_interval,
		"weights": weights,
		"is_final": is_final,
		"is_endless": is_endless,
		"hp_scale": hp_scale,
		"wave_count": WAVES_PER_NIGHT,
		"wave_sizes": wave_sizes,
		"is_boss_day": boss_day,
		"boss_type": boss_type_name,
		"boss_wave": WAVES_PER_NIGHT if boss_day else 0,
		"elite_chance": elite_chance,
		"night_event": night_event,
	}


# --- Phase 5: Playable Daytime Scavenging / Extraction Loot Raids ---

const LOOT_ZONE_ORDER: Array[String] = ["market", "police", "convoy"]

const LOOT_ZONES: Dictionary = {
	"market": {
		"id": "market",
		"name_key": "raid.zone.market.name",
		"desc_key": "raid.zone.market.desc",
		"risk_key": "raid.risk.low",
		"risk_level": 1,
		"unlock_day": 1,
		"duration": 60.0,
		"map_path": "res://assets/wto/loot/zone_market.jpg",
		"bounds": Rect2(240.0, 220.0, 1480.0, 680.0),
		"extract_pos": Vector2(430.0, 680.0),
		"spawn_pos": Vector2(470.0, 650.0),
		"scrap_range": Vector2i(18, 32),
		"ammo_chance": 0.45,
		"repair_chance": 0.32,
		"trap_chance": 0.18,
		"containers": [
			{"pos": Vector2(360.0, 420.0), "kind": "crate"},
			{"pos": Vector2(680.0, 310.0), "kind": "locker"},
			{"pos": Vector2(960.0, 260.0), "kind": "medbox"},
			{"pos": Vector2(1240.0, 320.0), "kind": "crate"},
			{"pos": Vector2(1580.0, 420.0), "kind": "locker"},
			{"pos": Vector2(1380.0, 660.0), "kind": "ammo_case"},
			{"pos": Vector2(920.0, 760.0), "kind": "trunk"},
		],
		"zombies": [
			{"type": "walker", "pos": Vector2(740.0, 460.0)},
			{"type": "walker", "pos": Vector2(1040.0, 350.0)},
			{"type": "walker", "pos": Vector2(1360.0, 420.0)},
			{"type": "runner", "pos": Vector2(1220.0, 640.0)},
			{"type": "walker", "pos": Vector2(960.0, 720.0)},
		],
	},
	"police": {
		"id": "police",
		"name_key": "raid.zone.police.name",
		"desc_key": "raid.zone.police.desc",
		"risk_key": "raid.risk.medium",
		"risk_level": 2,
		"unlock_day": 3,
		"duration": 55.0,
		"map_path": "res://assets/wto/loot/zone_police.jpg",
		"bounds": Rect2(360.0, 210.0, 1340.0, 640.0),
		"extract_pos": Vector2(520.0, 690.0),
		"spawn_pos": Vector2(560.0, 660.0),
		"scrap_range": Vector2i(30, 48),
		"ammo_chance": 0.58,
		"repair_chance": 0.34,
		"trap_chance": 0.32,
		"containers": [
			{"pos": Vector2(540.0, 400.0), "kind": "ammo_case"},
			{"pos": Vector2(820.0, 280.0), "kind": "crate"},
			{"pos": Vector2(1180.0, 250.0), "kind": "locker"},
			{"pos": Vector2(1440.0, 340.0), "kind": "ammo_case"},
			{"pos": Vector2(1610.0, 470.0), "kind": "medbox"},
			{"pos": Vector2(1460.0, 690.0), "kind": "crate"},
			{"pos": Vector2(1140.0, 760.0), "kind": "trunk"},
			{"pos": Vector2(900.0, 520.0), "kind": "crate"},
		],
		"zombies": [
			{"type": "walker", "pos": Vector2(780.0, 440.0)},
			{"type": "runner", "pos": Vector2(1020.0, 340.0)},
			{"type": "walker", "pos": Vector2(1180.0, 540.0)},
			{"type": "spitter", "pos": Vector2(1380.0, 320.0)},
			{"type": "brute", "pos": Vector2(1480.0, 490.0)},
			{"type": "runner", "pos": Vector2(1320.0, 700.0)},
			{"type": "walker", "pos": Vector2(960.0, 740.0)},
		],
	},
	"convoy": {
		"id": "convoy",
		"name_key": "raid.zone.convoy.name",
		"desc_key": "raid.zone.convoy.desc",
		"risk_key": "raid.risk.high",
		"risk_level": 3,
		"unlock_day": 6,
		"duration": 50.0,
		"map_path": "res://assets/wto/loot/zone_convoy.jpg",
		"bounds": Rect2(260.0, 210.0, 1440.0, 670.0),
		"extract_pos": Vector2(450.0, 350.0),
		"spawn_pos": Vector2(490.0, 380.0),
		"scrap_range": Vector2i(46, 72),
		"ammo_chance": 0.68,
		"repair_chance": 0.36,
		"trap_chance": 0.45,
		"containers": [
			{"pos": Vector2(680.0, 250.0), "kind": "ammo_case"},
			{"pos": Vector2(1040.0, 255.0), "kind": "crate"},
			{"pos": Vector2(1460.0, 360.0), "kind": "ammo_case"},
			{"pos": Vector2(1590.0, 550.0), "kind": "medbox"},
			{"pos": Vector2(1380.0, 755.0), "kind": "ammo_case"},
			{"pos": Vector2(990.0, 730.0), "kind": "trunk"},
			{"pos": Vector2(640.0, 680.0), "kind": "crate"},
			{"pos": Vector2(400.0, 560.0), "kind": "medbox"},
			{"pos": Vector2(1060.0, 510.0), "kind": "ammo_case"},
		],
		"zombies": [
			{"type": "walker", "pos": Vector2(780.0, 360.0)},
			{"type": "runner", "pos": Vector2(1060.0, 340.0)},
			{"type": "brute", "pos": Vector2(1360.0, 410.0)},
			{"type": "spitter", "pos": Vector2(1480.0, 610.0)},
			{"type": "runner", "pos": Vector2(1240.0, 670.0)},
			{"type": "brute", "pos": Vector2(960.0, 650.0)},
			{"type": "walker", "pos": Vector2(680.0, 600.0)},
			{"type": "spitter", "pos": Vector2(1140.0, 480.0)},
			{"type": "runner", "pos": Vector2(1540.0, 430.0)},
		],
	},
}


static func get_radio_dispatch(day: int, endless: bool = false) -> Dictionary:
	var d: int = maxi(1, day)
	if endless or d > CAMPAIGN_DAYS:
		return {
			"sender_key": "radio.sender.endless",
			"msg_key": "radio.day.endless",
			"urgent": true,
			"days_left": 0,
		}
	var urgent: bool = (d == 1 or d == 3 or d == 6 or d == 9 or d == 11 or d == 12 or d == 15)
	return {
		"sender_key": "radio.sender.evac" if d >= 14 else ("radio.sender.alert" if urgent else "radio.sender.watch"),
		"msg_key": "radio.day.%d" % clampi(d, 1, CAMPAIGN_DAYS),
		"urgent": urgent,
		"days_left": maxi(0, CAMPAIGN_DAYS - d),
	}
