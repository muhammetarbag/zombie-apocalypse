extends Node

## Persistent campaign state for one run.
## Autoloaded as `GameState` - deliberately no `class_name` so the autoload
## name stays the only global handle (Godot 4 autoload contract).

signal state_changed()
signal achievement_unlocked(ach_id: String, reward_scrap: int)

const DEFAULT_SAVE_PATH := "user://save_zombie_apocalypse.json"
const RECORDS_PATH := "user://records_zombie_apocalypse.json"
const SAVE_VERSION := 1
const WEAPON_SLOTS := 2
const BASE_SCRAP := 40
const ALLY_NAMES := ["Rex", "Mira", "Cole", "Vega"]
const REPAIR_COST_PER_HP := 0.22

# Rating normalisation references (all UI bars are 0.0 .. 10.0).
const RATING_DAMAGE_REF := 240.0
const RATING_SPREAD_REF := 18.0
const RATING_FIRE_RATE_REF := 12.0
const RATING_RECOIL_REF := 10.0
const RATING_RELOAD_MIN := 0.55
const RATING_RELOAD_REF := 2.75

# --- Phase 2 tuning: branching upgrade tree ---
const TREE_CRIT_BASE_CHANCE := 0.0
const TREE_CRIT_PER_LEVEL := 0.08
const CRIT_BASE_MULT := 1.6
const CRIT_MULT_PER_LEVEL := 0.20
const TREE_DMG_PER_LEVEL := 0.12
const TREE_FIRE_RATE_PER_LEVEL := 0.10
const TREE_RELOAD_PER_LEVEL := 0.12
const TREE_SCRAP_PER_LEVEL := 0.20
const TREE_WALL_HP_PER_LEVEL := 80.0
const TREE_WALL_REGEN_PER_LEVEL := 5.0
const TREE_THORNS_PER_LEVEL := 14.0
const TREE_TURRET_FIRE_PER_LEVEL := 0.25
const EXPLOSIVE_BASE_CHANCE := 0.18
const EXPLOSIVE_CHANCE_PER_LEVEL := 0.06
const EXPLOSIVE_BASE_RADIUS := 72.0
const EXPLOSIVE_RADIUS_PER_LEVEL := 0.25
const EXPLOSIVE_DMG_PER_LEVEL := 0.25
const ELECTRIC_BASE_CHANCE := 0.20
const ELECTRIC_CHANCE_PER_LEVEL := 0.08
const ELECTRIC_BASE_CHAINS := 1

# --- Phase 2 tuning: per-weapon levelling (1 .. 10) ---
const WEAPON_LEVEL_MIN := 1
const WEAPON_LEVEL_MAX := 10
const WEAPON_LEVEL_BASE_COST := 30
const WEAPON_LEVEL_COST_STEP := 18
const WEAPON_DAMAGE_PER_LEVEL := 0.06

var day: int = 1
var endless_mode: bool = false
var campaign_won: bool = false
var scrap: int = 40
var barricade_tier: int = 0
var barricade_hp: float = 300.0
var barricade_max_hp: float = 300.0
var unlocked_weapons: Array[String] = ["pistol"]
var equipped_slots: Array[String] = ["pistol", ""]
var active_slot: int = 0
var weapon_mag: Dictionary = {}
var weapon_reserve: Dictionary = {}
var weapon_attachments: Dictionary = {}
var allies: Array[Dictionary] = []
var total_kills: int = 0
var total_headshots: int = 0
var player_skills: Dictionary = {
	"marksmanship": 0,
	"fast_hands": 0,
	"fortification": 0,
	"scavenger": 0,
}
var seen_zombies: Array[String] = []
var save_path: String = "user://save_zombie_apocalypse.json"

# --- Phase 2 progression state ---
var upgrade_tree: Dictionary = {}
var weapon_levels: Dictionary = {}
var total_damage_dealt: float = 0.0
var total_electric_procs: int = 0
var total_explosive_procs: int = 0
var total_scrap_earned: int = 0
var tree_spent_scrap: int = 0

# --- Phase 4 progression state: difficulty, squad loadout/priority, traps, biomes, achievements ---
var difficulty: String = "normal"
var selected_biome: String = "auto"
var ally_loadouts: Dictionary = {"dax": "smg", "mia": "rifle"}
var ally_priorities: Dictionary = {"dax": "closest", "mia": "strongest"}
var traps_owned: Dictionary = {"landmine": 0, "spike_strip": 0}
var throwables_owned: Dictionary = {"grenade": 2, "molotov": 1}
var unlocked_blueprints: Array[String] = []
var unlocked_achievements: Array[String] = []
var claimed_achievements: Array[String] = []
var total_bosses_killed: int = 0
var total_crates_opened: int = 0
var best_headshot_combo: int = 0
var flawless_nights: int = 0
var scavenged_today: bool = false
var total_raids_completed: int = 0
var total_loot_containers: int = 0
var tutorial_camp_done: bool = false
var tutorial_battle_done: bool = false
var tutorial_raid_done: bool = false
var dilemma_seen_ids: Array[String] = []
var dilemma_resolved_day: int = 0
var next_night_crates: int = 0
var next_night_horde_mult: float = 1.0
var next_night_scrap_mult: float = 1.0

var _night_snapshot: Dictionary = {}


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	day = 1
	endless_mode = false
	campaign_won = false
	scrap = BASE_SCRAP
	barricade_tier = 0
	player_skills = _sanitize_skills({})
	barricade_max_hp = get_barricade_max_hp()
	barricade_hp = barricade_max_hp
	unlocked_weapons = ["pistol"]
	equipped_slots = ["pistol", ""]
	active_slot = 0
	weapon_mag.clear()
	weapon_reserve.clear()
	weapon_attachments.clear()
	allies.clear()
	seen_zombies.clear()
	total_kills = 0
	total_headshots = 0
	_night_snapshot.clear()
	upgrade_tree.clear()
	weapon_levels.clear()
	total_damage_dealt = 0.0
	total_electric_procs = 0
	total_explosive_procs = 0
	total_scrap_earned = 0
	tree_spent_scrap = 0
	selected_biome = "auto"
	ally_loadouts = {"dax": "smg", "mia": "rifle"}
	ally_priorities = {"dax": "closest", "mia": "strongest"}
	traps_owned = {"landmine": 0, "spike_strip": 0}
	throwables_owned = {"grenade": 2, "molotov": 1}
	unlocked_blueprints.clear()
	unlocked_achievements.clear()
	claimed_achievements.clear()
	total_bosses_killed = 0
	total_crates_opened = 0
	best_headshot_combo = 0
	flawless_nights = 0
	scavenged_today = false
	total_raids_completed = 0
	total_loot_containers = 0
	tutorial_camp_done = false
	tutorial_battle_done = false
	tutorial_raid_done = false
	dilemma_seen_ids.clear()
	dilemma_resolved_day = 0
	next_night_crates = 0
	next_night_horde_mult = 1.0
	next_night_scrap_mult = 1.0
	for weapon_id in GameData.WEAPON_ORDER:
		var key: String = String(weapon_id)
		weapon_levels[key] = WEAPON_LEVEL_MIN
		_init_weapon_entry(key, true)
	state_changed.emit()


func new_game() -> void:
	reset_new_game()


func has_seen_zombie(zombie_type: String) -> bool:
	return seen_zombies.has(zombie_type)


func mark_zombie_seen(zombie_type: String) -> void:
	if zombie_type.is_empty() or seen_zombies.has(zombie_type):
		return
	seen_zombies.append(zombie_type)
	state_changed.emit()


func get_active_weapon_id() -> String:
	if equipped_slots.is_empty():
		return "pistol"
	var index: int = clampi(active_slot, 0, equipped_slots.size() - 1)
	var weapon_id: String = String(equipped_slots[index])
	if weapon_id.is_empty() and not equipped_slots.is_empty():
		weapon_id = String(equipped_slots[0])
	if weapon_id.is_empty():
		weapon_id = String(unlocked_weapons[0]) if not unlocked_weapons.is_empty() else "pistol"
	return weapon_id


func get_installed_attachments(weapon_id: String) -> Array:
	if not weapon_attachments.has(weapon_id):
		return []
	if not (weapon_attachments[weapon_id] is Array):
		return []
	return (weapon_attachments[weapon_id] as Array).duplicate()


func get_weapon_stats(weapon_id: String, preview_attachment_id: String = "") -> Dictionary:
	if not GameData.WEAPONS.has(weapon_id):
		return {}
	var installed: Array = get_installed_attachments(weapon_id)
	var active: Array = installed.duplicate()
	var preview_id: String = preview_attachment_id.strip_edges()
	if not preview_id.is_empty() and GameData.ATTACHMENTS.has(preview_id) and not active.has(preview_id):
		active.append(preview_id)

	var stats: Dictionary = GameData.get_effective_weapon_stats(weapon_id, active)
	if stats.is_empty():
		return stats

	# Survivor skills: marksmanship tightens spread + headshot, fast hands reload.
	var marksmanship: int = get_skill_level("marksmanship")
	var fast_hands: int = get_skill_level("fast_hands")
	if marksmanship > 0:
		var spread_step: float = float(_skill_stat("marksmanship", "spread_mult_per_level", 0.92))
		var headshot_step: float = float(_skill_stat("marksmanship", "headshot_bonus_per_level", 0.08))
		stats["spread_deg"] = float(stats["spread_deg"]) * pow(spread_step, float(marksmanship))
		stats["headshot_mult"] = float(stats["headshot_mult"]) + headshot_step * float(marksmanship)
	if fast_hands > 0:
		var reload_step: float = float(_skill_stat("fast_hands", "reload_mult_per_level", 0.91))
		stats["reload_time"] = float(stats["reload_time"]) * pow(reload_step, float(fast_hands))

	# Bench levelling: +6% damage per level above 1 (max level 10 -> +54%).
	var weapon_level: int = get_weapon_level(weapon_id)
	if weapon_level > WEAPON_LEVEL_MIN:
		stats["damage"] = float(stats["damage"]) * (1.0 + WEAPON_DAMAGE_PER_LEVEL
			* float(weapon_level - WEAPON_LEVEL_MIN))
	stats["weapon_level"] = weapon_level

	stats["mag_size"] = maxi(1, int(stats.get("mag_size", 1)))
	stats["attachments"] = active
	stats["installed_attachments"] = installed
	stats["preview_attachment_id"] = preview_id
	stats["skill_marksmanship"] = marksmanship
	stats["skill_fast_hands"] = fast_hands

	# 0.0 .. 10.0 UI bar ratings so the workshop can draw base/current/delta.
	stats["rating_damage"] = _rate_damage(stats)
	stats["rating_accuracy"] = _rate_accuracy(stats)
	stats["rating_fire_rate"] = _rate_fire_rate(stats)
	stats["rating_stability"] = _rate_stability(stats)
	stats["rating_handling"] = _rate_handling(stats)
	return stats


func has_attachment(weapon_id: String, att_id: String) -> bool:
	if not weapon_attachments.has(weapon_id):
		return false
	if not (weapon_attachments[weapon_id] is Array):
		return false
	return weapon_attachments[weapon_id].has(att_id)


func get_skill_level(skill_id: String) -> int:
	if not GameData.PLAYER_SKILLS.has(skill_id):
		return 0
	return clampi(int(player_skills.get(skill_id, 0)), 0, GameData.SKILL_MAX_LEVEL)


func get_skill_cost(skill_id: String) -> int:
	if not GameData.PLAYER_SKILLS.has(skill_id):
		return -1
	var level: int = get_skill_level(skill_id)
	var skill: Dictionary = GameData.PLAYER_SKILLS[skill_id]
	var costs: Array = skill.get("costs", GameData.SKILL_COSTS)
	if level < 0 or level >= costs.size():
		return -1
	return int(costs[level])


func upgrade_skill(skill_id: String) -> bool:
	if not GameData.PLAYER_SKILLS.has(skill_id):
		return false
	var level: int = get_skill_level(skill_id)
	if level >= GameData.SKILL_MAX_LEVEL:
		return false
	var cost: int = get_skill_cost(skill_id)
	if cost < 0 or scrap < cost:
		return false
	scrap -= cost
	player_skills[skill_id] = level + 1
	if skill_id == "fortification":
		_refresh_barricade_max_hp(true)
	state_changed.emit()
	return true


func get_repair_cost(missing_hp: float = -1.0) -> int:
	var missing: float = missing_hp
	if missing < 0.0:
		missing = barricade_max_hp - barricade_hp
	missing = maxf(0.0, missing)
	if missing <= 0.0:
		return 0
	var reduction: float = float(_skill_stat("fortification", "repair_cost_reduction_per_level", 0.10))
	var floor_mult: float = float(_skill_stat("fortification", "repair_cost_floor", 0.50))
	var mult: float = clampf(1.0 - reduction * float(get_skill_level("fortification")), floor_mult, 1.0)
	return maxi(1, int(ceil(missing * REPAIR_COST_PER_HP * mult)))


func get_ammo_pack_amount(weapon_id: String) -> int:
	if not GameData.WEAPONS.has(weapon_id):
		return 0
	var weapon: Dictionary = GameData.WEAPONS[weapon_id]
	var base_amount: int = int(weapon.get("ammo_pack_amount", 0))
	if base_amount <= 0:
		return 0
	var per_level: float = float(_skill_stat("scavenger", "ammo_pack_bonus_per_level", 0.15))
	var mult: float = 1.0 + per_level * float(get_skill_level("scavenger"))
	return maxi(1, int(ceil(float(base_amount) * mult)))


func apply_scrap_bonus(amount: int) -> int:
	if amount <= 0:
		return amount
	var per_level: float = float(_skill_stat("scavenger", "scrap_bonus_per_level", 0.12))
	var mult: float = 1.0 + per_level * float(get_skill_level("scavenger"))
	return int(round(float(amount) * mult))


# ------------------------------------------------- Branching upgrade tree (P2)

func get_tree_level(node_id: String) -> int:
	if not GameData.UPGRADE_TREE.has(node_id):
		return 0
	var node: Dictionary = GameData.UPGRADE_TREE[node_id]
	var max_level: int = maxi(1, int(node.get("max_level", 1)))
	if not upgrade_tree.has(node_id):
		return 0
	return clampi(int(upgrade_tree[node_id]), 0, max_level)


func is_tree_node_unlocked(node_id: String) -> bool:
	if not GameData.UPGRADE_TREE.has(node_id):
		return false
	var node: Dictionary = GameData.UPGRADE_TREE[node_id]
	var requires: Variant = node.get("requires", [])
	if not (requires is Array):
		return true
	for raw_id in (requires as Array):
		if get_tree_level(String(raw_id)) <= 0:
			return false
	return true


func get_tree_node_cost(node_id: String) -> int:
	if not GameData.UPGRADE_TREE.has(node_id):
		return -1
	var node: Dictionary = GameData.UPGRADE_TREE[node_id]
	var level: int = get_tree_level(node_id)
	if level >= maxi(1, int(node.get("max_level", 1))):
		return -1
	var base_cost: int = int(node.get("base_cost", 0))
	var step: int = int(node.get("cost_step", 0))
	return maxi(0, base_cost + step * level)


func buy_tree_node(node_id: String) -> bool:
	if not GameData.UPGRADE_TREE.has(node_id):
		return false
	if not is_tree_node_unlocked(node_id):
		return false
	var cost: int = get_tree_node_cost(node_id)
	if cost < 0 or scrap < cost:
		return false
	scrap -= cost
	tree_spent_scrap += cost
	upgrade_tree[node_id] = get_tree_level(node_id) + 1
	if node_id == "wall_hp":
		_refresh_barricade_max_hp(true)
	elif node_id == "recruit_dax" or node_id == "recruit_mia":
		_add_tree_survivor(node_id)
	state_changed.emit()
	check_achievements()
	return true


func refund_all_tree_nodes() -> int:
	var refunded: int = maxi(0, tree_spent_scrap)
	if refunded > 0:
		scrap += refunded
	upgrade_tree.clear()
	tree_spent_scrap = 0
	_prune_tree_survivors()
	_refresh_barricade_max_hp(true)
	state_changed.emit()
	return refunded


func get_combat_modifiers() -> Dictionary:
	var dmg_level: int = get_tree_level("dmg_boost")
	var fire_level: int = get_tree_level("fire_rate")
	var crit_level: int = get_tree_level("crit_chance")
	var reload_level: int = get_tree_level("reload_speed")
	var scrap_level: int = get_tree_level("scrap_gain")
	var wall_regen_level: int = get_tree_level("wall_regen")
	var thorns_level: int = get_tree_level("wall_thorns")
	var turret_fire_level: int = get_tree_level("turret_fire")
	var turret_range_level: int = get_tree_level("turret_range")
	var turret_twin_level: int = get_tree_level("turret_twin")
	var explosive_power: int = get_tree_level("explosive_power")
	var electric_chance_level: int = get_tree_level("electric_chance")
	var electric_chain_level: int = get_tree_level("electric_chain")

	var explosive_chance: float = 0.0
	var explosive_radius: float = 0.0
	var explosive_dmg_mult: float = 1.0
	if get_tree_level("explosive_unlock") > 0:
		explosive_chance = clampf(EXPLOSIVE_BASE_CHANCE
			+ EXPLOSIVE_CHANCE_PER_LEVEL * float(explosive_power), 0.0, 1.0)
		explosive_radius = EXPLOSIVE_BASE_RADIUS * (1.0 + EXPLOSIVE_RADIUS_PER_LEVEL
			* float(explosive_power))
		explosive_dmg_mult = 1.0 + EXPLOSIVE_DMG_PER_LEVEL * float(explosive_power)

	var electric_chance: float = 0.0
	var electric_chains: int = 0
	if get_tree_level("electric_unlock") > 0:
		electric_chance = clampf(ELECTRIC_BASE_CHANCE
			+ ELECTRIC_CHANCE_PER_LEVEL * float(electric_chance_level), 0.0, 1.0)
		electric_chains = ELECTRIC_BASE_CHAINS + electric_chain_level

	return {
		"damage_mult": 1.0 + TREE_DMG_PER_LEVEL * float(dmg_level),
		"fire_rate_mult": 1.0 + TREE_FIRE_RATE_PER_LEVEL * float(fire_level),
		"crit_chance": clampf(TREE_CRIT_BASE_CHANCE + TREE_CRIT_PER_LEVEL * float(crit_level), 0.0, 0.95),
		"crit_mult": CRIT_BASE_MULT * (1.0 + CRIT_MULT_PER_LEVEL * float(crit_level)),
		"electric_chance": electric_chance,
		"electric_chains": electric_chains,
		"explosive_chance": explosive_chance,
		"explosive_radius": explosive_radius,
		"explosive_dmg_mult": explosive_dmg_mult,
		"wall_regen_per_sec": TREE_WALL_REGEN_PER_LEVEL * float(wall_regen_level),
		"thorns_bonus": TREE_THORNS_PER_LEVEL * float(thorns_level),
		"turret_unlocked": get_tree_level("turret_unlock") > 0,
		"turret_fire_mult": 1.0 + TREE_TURRET_FIRE_PER_LEVEL * float(turret_fire_level),
		"turret_range_bonus": 240.0 * float(turret_range_level),
		"turret_count": (2 if (get_tree_level("turret_unlock") > 0 and turret_twin_level > 0) else (1 if get_tree_level("turret_unlock") > 0 else 0)),
		"scrap_mult": 1.0 + TREE_SCRAP_PER_LEVEL * float(scrap_level),
		"reload_mult": 1.0 / (1.0 + TREE_RELOAD_PER_LEVEL * float(reload_level)),
	}


func record_combat_stat(damage_dealt: float, electric_inc: int = 0, explosive_inc: int = 0) -> void:
	if damage_dealt > 0.0:
		total_damage_dealt += damage_dealt
	if electric_inc > 0:
		total_electric_procs += electric_inc
	if explosive_inc > 0:
		total_explosive_procs += explosive_inc
	state_changed.emit()


func has_survivor(survivor_id: String) -> bool:
	var key: String = survivor_id.strip_edges().to_lower()
	if key == "rex":
		return true
	if key != "dax" and key != "mia":
		return false
	if get_tree_level("recruit_" + key) > 0:
		return true
	for ally in allies:
		var ally_name: String = String(ally.get("name", "")).strip_edges().to_lower()
		if ally_name == key:
			return true
	return false


# ------------------------------------------------------------ Weapon levelling

func get_weapon_level(weapon_id: String) -> int:
	if not GameData.WEAPONS.has(weapon_id):
		return WEAPON_LEVEL_MIN
	var raw: Variant = weapon_levels.get(weapon_id, WEAPON_LEVEL_MIN)
	return clampi(int(raw), WEAPON_LEVEL_MIN, WEAPON_LEVEL_MAX)


func get_weapon_upgrade_cost(weapon_id: String) -> int:
	if not GameData.WEAPONS.has(weapon_id):
		return -1
	if not unlocked_weapons.has(weapon_id):
		return -1
	var level: int = get_weapon_level(weapon_id)
	if level >= WEAPON_LEVEL_MAX:
		return -1
	return WEAPON_LEVEL_BASE_COST + WEAPON_LEVEL_COST_STEP * (level - WEAPON_LEVEL_MIN)


func upgrade_weapon_level(weapon_id: String) -> bool:
	if not GameData.WEAPONS.has(weapon_id):
		return false
	var cost: int = get_weapon_upgrade_cost(weapon_id)
	if cost < 0 or scrap < cost:
		return false
	scrap -= cost
	weapon_levels[weapon_id] = get_weapon_level(weapon_id) + 1
	state_changed.emit()
	return true


func has_blueprint(weapon_id: String) -> bool:
	return unlocked_blueprints.has(weapon_id)


func unlock_blueprint(weapon_id: String) -> bool:
	if not GameData.WEAPONS.has(weapon_id):
		return false
	if unlocked_weapons.has(weapon_id) or unlocked_blueprints.has(weapon_id):
		return false
	unlocked_blueprints.append(weapon_id)
	state_changed.emit()
	return true


func pick_next_blueprint_candidate() -> String:
	for wid in GameData.WEAPON_ORDER:
		var k: String = String(wid)
		if k == "pistol":
			continue
		if not unlocked_weapons.has(k) and not unlocked_blueprints.has(k):
			return k
	return ""


func get_weapon_unlock_cost(weapon_id: String) -> int:
	if not GameData.WEAPONS.has(weapon_id):
		return 0
	var base_cost: int = int((GameData.WEAPONS[weapon_id] as Dictionary).get("unlock_cost", 0))
	if has_blueprint(weapon_id):
		return maxi(10, int(round(float(base_cost) * 0.65)))
	return base_cost


func rescue_survivor(survivor_id: String) -> bool:
	var key: String = survivor_id.strip_edges().to_lower()
	if key != "dax" and key != "mia":
		return false
	if has_survivor(key):
		return false
	var node_id: String = "recruit_" + key
	upgrade_tree[node_id] = 1
	_add_tree_survivor(node_id)
	check_achievements()
	state_changed.emit()
	return true


func buy_weapon(weapon_id: String) -> bool:
	if not GameData.WEAPONS.has(weapon_id):
		return false
	if unlocked_weapons.has(weapon_id):
		return false
	var stats: Dictionary = GameData.WEAPONS[weapon_id]
	var has_bp: bool = has_blueprint(weapon_id)
	if not has_bp and day < int(stats.get("unlock_day", 1)):
		return false
	var cost: int = get_weapon_unlock_cost(weapon_id)
	if scrap < cost:
		return false
	scrap -= cost
	unlocked_weapons.append(weapon_id)
	if has_bp:
		unlocked_blueprints.erase(weapon_id)
	_init_weapon_entry(weapon_id, true)
	var reserve: int = int(weapon_reserve.get(weapon_id, 0))
	if reserve <= 0:
		weapon_reserve[weapon_id] = int(stats.get("start_reserve", 0))
	_ensure_slot_array()
	if equipped_slots[1].is_empty() and equipped_slots[0] != weapon_id:
		equipped_slots[1] = weapon_id
	state_changed.emit()
	check_achievements()
	return true


func equip_weapon(slot_index: int, weapon_id: String) -> bool:
	if slot_index < 0 or slot_index >= WEAPON_SLOTS:
		return false
	if not weapon_id.is_empty() and not unlocked_weapons.has(weapon_id):
		return false
	_ensure_slot_array()
	var other: int = (slot_index + 1) % WEAPON_SLOTS
	if not weapon_id.is_empty() and equipped_slots[other] == weapon_id:
		equipped_slots[other] = equipped_slots[slot_index]
	equipped_slots[slot_index] = weapon_id
	if equipped_slots[0].is_empty() and equipped_slots[1].is_empty():
		equipped_slots[0] = String(unlocked_weapons[0]) if not unlocked_weapons.is_empty() else "pistol"
	if equipped_slots[active_slot].is_empty():
		active_slot = 0 if not equipped_slots[0].is_empty() else 1
	state_changed.emit()
	return true


func buy_attachment(weapon_id: String, att_id: String) -> bool:
	if not GameData.is_attachment_compatible(weapon_id, att_id):
		return false
	if not unlocked_weapons.has(weapon_id):
		return false
	if has_attachment(weapon_id, att_id):
		return false
	var att: Dictionary = GameData.ATTACHMENTS[att_id]
	var cost: int = int(att.get("cost", 0))
	if scrap < cost:
		return false
	scrap -= cost
	if not weapon_attachments.has(weapon_id) or not (weapon_attachments[weapon_id] is Array):
		weapon_attachments[weapon_id] = []
	weapon_attachments[weapon_id].append(att_id)
	if att_id == "extended_mag":
		var new_stats: Dictionary = get_weapon_stats(weapon_id)
		weapon_mag[weapon_id] = int(new_stats.get("mag_size", weapon_mag.get(weapon_id, 0)))
	state_changed.emit()
	return true


func buy_ammo(weapon_id: String) -> bool:
	if not GameData.WEAPONS.has(weapon_id):
		return false
	if not unlocked_weapons.has(weapon_id):
		return false
	var stats: Dictionary = GameData.WEAPONS[weapon_id]
	var cost: int = int(stats.get("ammo_cost", 0))
	var amount: int = get_ammo_pack_amount(weapon_id)
	if amount <= 0:
		return false
	if scrap < cost:
		return false
	scrap -= cost
	weapon_reserve[weapon_id] = int(weapon_reserve.get(weapon_id, 0)) + amount
	state_changed.emit()
	return true


func repair_barricade(amount: float, scrap_cost: int) -> bool:
	if amount <= 0.0:
		return false
	if barricade_hp >= barricade_max_hp:
		return false
	var cost: int = maxi(0, scrap_cost)
	if scrap < cost:
		return false
	scrap -= cost
	barricade_hp = minf(barricade_max_hp, barricade_hp + amount)
	state_changed.emit()
	check_achievements()
	return true


func upgrade_barricade() -> bool:
	if barricade_tier + 1 >= GameData.BARRICADE_TIERS.size():
		return false
	var next_tier: int = barricade_tier + 1
	var next_data: Dictionary = GameData.BARRICADE_TIERS[next_tier]
	var cost: int = int(next_data.get("upgrade_cost", 0))
	if scrap < cost:
		return false
	scrap -= cost
	barricade_tier = next_tier
	barricade_max_hp = get_barricade_max_hp()
	barricade_hp = barricade_max_hp
	state_changed.emit()
	check_achievements()
	return true


# ----------------------------------------- Phase 4: Difficulty, Squad, Traps, Biomes, Achievements

func set_difficulty(diff: String) -> void:
	var key: String = diff.strip_edges().to_lower()
	if not GameData.DIFFICULTIES.has(key):
		key = "normal"
	difficulty = key
	state_changed.emit()


func get_difficulty_data() -> Dictionary:
	return GameData.DIFFICULTIES.get(difficulty, GameData.DIFFICULTIES["normal"]) as Dictionary


func set_selected_biome(biome_id: String) -> void:
	var key: String = biome_id.strip_edges().to_lower()
	if key != "auto" and not GameData.BIOMES.has(key):
		key = "auto"
	selected_biome = key
	state_changed.emit()


func get_active_biome_id() -> String:
	if selected_biome != "auto" and GameData.BIOMES.has(selected_biome):
		return selected_biome
	return GameData.get_biome_for_day(day)


func get_ally_weapon(survivor_id: String) -> String:
	var key: String = survivor_id.strip_edges().to_lower()
	var fallback: String = "smg" if key == "dax" else "rifle"
	var chosen: String = String(ally_loadouts.get(key, fallback))
	if not GameData.WEAPONS.has(chosen):
		return fallback
	return chosen


func set_ally_weapon(survivor_id: String, weapon_id: String) -> bool:
	var key: String = survivor_id.strip_edges().to_lower()
	if key != "dax" and key != "mia":
		return false
	if not GameData.WEAPONS.has(weapon_id) or not unlocked_weapons.has(weapon_id):
		return false
	ally_loadouts[key] = weapon_id
	state_changed.emit()
	return true


func get_ally_priority(survivor_id: String) -> String:
	var key: String = survivor_id.strip_edges().to_lower()
	var fallback: String = "closest" if key == "dax" else "strongest"
	var prio: String = String(ally_priorities.get(key, fallback))
	if prio != "closest" and prio != "strongest" and prio != "fastest":
		return fallback
	return prio


func set_ally_priority(survivor_id: String, prio: String) -> bool:
	var key: String = survivor_id.strip_edges().to_lower()
	var p: String = prio.strip_edges().to_lower()
	if (key != "dax" and key != "mia") or (p != "closest" and p != "strongest" and p != "fastest"):
		return false
	ally_priorities[key] = p
	state_changed.emit()
	return true


func get_trap_count(trap_id: String) -> int:
	if not GameData.TRAPS.has(trap_id):
		return 0
	var max_n: int = int((GameData.TRAPS[trap_id] as Dictionary).get("max_owned", 4))
	return clampi(int(traps_owned.get(trap_id, 0)), 0, max_n)


func buy_trap(trap_id: String) -> bool:
	if not GameData.TRAPS.has(trap_id):
		return false
	var data: Dictionary = GameData.TRAPS[trap_id]
	var cur: int = get_trap_count(trap_id)
	var max_n: int = int(data.get("max_owned", 4))
	var cost: int = int(data.get("cost", 25))
	if cur >= max_n or scrap < cost:
		return false
	scrap -= cost
	traps_owned[trap_id] = cur + 1
	state_changed.emit()
	return true


func consume_trap(trap_id: String) -> bool:
	var cur: int = get_trap_count(trap_id)
	if cur <= 0:
		return false
	traps_owned[trap_id] = cur - 1
	state_changed.emit()
	return true


func get_throwable_count(kind: String) -> int:
	if not GameData.THROWABLES.has(kind):
		return 0
	var max_n: int = int((GameData.THROWABLES[kind] as Dictionary).get("max_owned", 5))
	return clampi(int(throwables_owned.get(kind, 0)), 0, max_n)


func buy_throwable(kind: String) -> bool:
	if not GameData.THROWABLES.has(kind):
		return false
	var data: Dictionary = GameData.THROWABLES[kind]
	var cur: int = get_throwable_count(kind)
	var max_n: int = int(data.get("max_owned", 5))
	var cost: int = int(data.get("cost", 20))
	if cur >= max_n or scrap < cost:
		return false
	scrap -= cost
	throwables_owned[kind] = cur + 1
	state_changed.emit()
	return true


func consume_throwable(kind: String) -> bool:
	var cur: int = get_throwable_count(kind)
	if cur <= 0:
		return false
	throwables_owned[kind] = cur - 1
	state_changed.emit()
	return true


func has_achievement(ach_id: String) -> bool:
	return unlocked_achievements.has(ach_id)


func is_achievement_claimed(ach_id: String) -> bool:
	return claimed_achievements.has(ach_id)


func get_unclaimed_achievement_count() -> int:
	var count: int = 0
	for ach_id in unlocked_achievements:
		if not claimed_achievements.has(ach_id):
			count += 1
	return count


func unlock_achievement(ach_id: String) -> bool:
	if not GameData.ACHIEVEMENTS.has(ach_id) or unlocked_achievements.has(ach_id):
		return false
	unlocked_achievements.append(ach_id)
	var reward: int = int((GameData.ACHIEVEMENTS[ach_id] as Dictionary).get("reward", 0))
	achievement_unlocked.emit(ach_id, reward)
	state_changed.emit()
	return true


func claim_achievement(ach_id: String) -> int:
	if not GameData.ACHIEVEMENTS.has(ach_id):
		return 0
	if not unlocked_achievements.has(ach_id) or claimed_achievements.has(ach_id):
		return 0
	claimed_achievements.append(ach_id)
	var reward: int = int((GameData.ACHIEVEMENTS[ach_id] as Dictionary).get("reward", 0))
	if reward > 0:
		scrap += reward
		total_scrap_earned += reward
	save_game()
	state_changed.emit()
	return reward


func check_achievements() -> void:
	if total_kills >= 1:
		unlock_achievement("first_blood")
	if total_headshots >= 25:
		unlock_achievement("sharpshooter_25")
	if total_headshots >= 100:
		unlock_achievement("sharpshooter_100")
	if best_headshot_combo >= 10:
		unlock_achievement("combo_king")
	if flawless_nights >= 1:
		unlock_achievement("flawless_night")
	if total_bosses_killed >= 1:
		unlock_achievement("boss_slayer")
	if total_crates_opened >= 5:
		unlock_achievement("crate_hunter")
	if barricade_tier >= GameData.BARRICADE_TIERS.size() - 1:
		unlock_achievement("fortress_max")
	if has_survivor("dax") and has_survivor("mia"):
		unlock_achievement("full_squad")
	if unlocked_weapons.size() >= 5:
		unlock_achievement("arsenal_master")


func recruit_ally(ally_name: String = "") -> bool:
	if allies.size() >= GameData.MAX_ALLIES:
		return false
	var picked: String = ally_name.strip_edges()
	if picked.is_empty():
		picked = String(ALLY_NAMES[allies.size() % ALLY_NAMES.size()])
	var candidates: Array[String] = []
	for weapon_id in unlocked_weapons:
		var stats: Dictionary = GameData.WEAPONS.get(weapon_id, {})
		if int(stats.get("mag_size", 1)) > 1:
			candidates.append(String(weapon_id))
	if candidates.is_empty():
		candidates.append("pistol")
	var weapon_pick: String = String(candidates[randi() % candidates.size()])
	allies.append({
		"name": picked,
		"weapon_id": weapon_pick,
		"accuracy": randf_range(0.62, 0.82),
		"fire_rate_mult": randf_range(0.85, 1.15),
	})
	state_changed.emit()
	return true


func add_scrap(amount: int, apply_scrap_skill: bool = true) -> void:
	if amount == 0:
		return
	var delta: int = apply_scrap_bonus(amount) if apply_scrap_skill else amount
	scrap = maxi(0, scrap + delta)
	if delta > 0:
		total_scrap_earned += delta
	state_changed.emit()


func advance_day() -> void:
	day += 1
	scavenged_today = false
	for kind in GameData.THROWABLE_ORDER:
		var info: Dictionary = GameData.THROWABLES.get(kind, {})
		var daily_min: int = int(info.get("daily_min", 1))
		throwables_owned[kind] = maxi(get_throwable_count(kind), daily_min)
	if not endless_mode and day > GameData.CAMPAIGN_DAYS:
		campaign_won = true
	save_game()
	state_changed.emit()


func can_scavenge_today() -> bool:
	return not scavenged_today


func is_loot_zone_unlocked(zone_id: String) -> bool:
	if not GameData.LOOT_ZONES.has(zone_id):
		return false
	var zdata: Dictionary = GameData.LOOT_ZONES[zone_id]
	return day >= int(zdata.get("unlock_day", 1))


func apply_raid_rewards(result: Dictionary) -> void:
	scavenged_today = true
	var extracted: bool = bool(result.get("extracted", false))
	var looted_scrap: int = maxi(0, int(result.get("scrap", 0)))
	var bonus_scrap: int = maxi(0, int(result.get("extract_bonus", 0)))
	var ammo_gain: int = maxi(0, int(result.get("ammo", 0)))
	var repair_gain: float = maxf(0.0, float(result.get("repair", 0.0)))
	var mines_gain: int = maxi(0, int(result.get("landmine", 0)))
	var spikes_gain: int = maxi(0, int(result.get("spike_strip", 0)))
	var grenades_gain: int = maxi(0, int(result.get("grenade", 0)))
	var molotovs_gain: int = maxi(0, int(result.get("molotov", 0)))
	var bp_weapon: String = String(result.get("blueprint_weapon", ""))
	var rescued: String = String(result.get("rescued_survivor", ""))
	var containers_opened: int = maxi(0, int(result.get("containers_opened", 0)))

	total_loot_containers += containers_opened
	if extracted:
		total_raids_completed += 1
		if looted_scrap + bonus_scrap > 0:
			add_scrap(looted_scrap + bonus_scrap, false)
		if ammo_gain > 0:
			var active_w: String = get_active_weapon_id()
			weapon_reserve[active_w] = int(weapon_reserve.get(active_w, 0)) + ammo_gain
		if repair_gain > 0.0:
			barricade_hp = minf(barricade_max_hp, barricade_hp + repair_gain)
		if mines_gain > 0:
			var max_m: int = int((GameData.TRAPS.get("landmine", {}) as Dictionary).get("max_owned", 4))
			traps_owned["landmine"] = mini(max_m, get_trap_count("landmine") + mines_gain)
		if spikes_gain > 0:
			var max_s: int = int((GameData.TRAPS.get("spike_strip", {}) as Dictionary).get("max_owned", 3))
			traps_owned["spike_strip"] = mini(max_s, get_trap_count("spike_strip") + spikes_gain)
		if grenades_gain > 0:
			var max_g: int = int((GameData.THROWABLES.get("grenade", {}) as Dictionary).get("max_owned", 5))
			throwables_owned["grenade"] = mini(max_g, get_throwable_count("grenade") + grenades_gain)
		if molotovs_gain > 0:
			var max_f: int = int((GameData.THROWABLES.get("molotov", {}) as Dictionary).get("max_owned", 5))
			throwables_owned["molotov"] = mini(max_f, get_throwable_count("molotov") + molotovs_gain)
		if not bp_weapon.is_empty():
			unlock_blueprint(bp_weapon)
		if not rescued.is_empty():
			rescue_survivor(rescued)
	else:
		# Downed: recover 40% emergency pocket scrap, lose heavy backpack items
		var pocket_scrap: int = int(round(float(looted_scrap) * 0.40))
		if pocket_scrap > 0:
			add_scrap(pocket_scrap, false)
	check_achievements()
	save_game()
	state_changed.emit()


func start_endless() -> void:
	endless_mode = true
	campaign_won = false
	save_game()
	state_changed.emit()


# ------------------------------------------------------- Morning Camp Dilemmas

func has_pending_dilemma() -> bool:
	if day < 2:
		return false
	if dilemma_resolved_day >= day:
		return false
	# Trigger on even days (2, 4, 6, 8, 10, 12, 14, 16...) so camp stays punchy without feeling spammy
	return day % 2 == 0


func can_afford_dilemma_option(option: Dictionary) -> bool:
	var effects: Dictionary = option.get("effects", {}) as Dictionary
	if int(effects.get("scrap", 0)) < 0 and scrap < -int(effects.get("scrap", 0)):
		return false
	if int(effects.get("grenade", 0)) < 0 and get_throwable_count("grenade") < -int(effects.get("grenade", 0)):
		return false
	if int(effects.get("molotov", 0)) < 0 and get_throwable_count("molotov") < -int(effects.get("molotov", 0)):
		return false
	if int(effects.get("landmine", 0)) < 0 and get_trap_count("landmine") < -int(effects.get("landmine", 0)):
		return false
	if float(effects.get("ammo_pct", 0.0)) < 0.0:
		var wid: String = get_active_weapon_id()
		var cur_r: int = int(weapon_reserve.get(wid, 0))
		var pack: int = maxi(12, get_ammo_pack_amount(wid))
		var needed: int = maxi(1, int(ceil(float(pack) * (absf(float(effects.get("ammo_pct", 0.0))) / 20.0))))
		if cur_r < needed:
			return false
	return true


func apply_dilemma_option(dilemma: Dictionary, option_index: int) -> Dictionary:
	var options: Array = dilemma.get("options", [])
	if option_index < 0 or option_index >= options.size():
		return {}
	var opt: Dictionary = options[option_index]
	var effects: Dictionary = (opt.get("effects", {}) as Dictionary).duplicate(true)
	var d_id: String = String(dilemma.get("id", ""))
	if not d_id.is_empty() and not dilemma_seen_ids.has(d_id):
		dilemma_seen_ids.append(d_id)
	dilemma_resolved_day = day

	for raw_k in effects.keys():
		var k: String = String(raw_k)
		var v: Variant = effects[raw_k]
		match k:
			"scrap":
				var amt: int = int(v)
				if amt > 0:
					add_scrap(amt, false)
				elif amt < 0:
					scrap = maxi(0, scrap + amt)
			"ammo_pct":
				var wid: String = get_active_weapon_id()
				var cur_r: int = int(weapon_reserve.get(wid, 0))
				var pack: int = maxi(12, get_ammo_pack_amount(wid))
				var delta_ammo: int = int(round(float(pack) * (float(v) / 20.0)))
				weapon_reserve[wid] = maxi(0, cur_r + delta_ammo)
			"grenade":
				var max_g: int = int((GameData.THROWABLES.get("grenade", {}) as Dictionary).get("max_owned", 5))
				throwables_owned["grenade"] = clampi(get_throwable_count("grenade") + int(v), 0, max_g)
			"molotov":
				var max_m: int = int((GameData.THROWABLES.get("molotov", {}) as Dictionary).get("max_owned", 5))
				throwables_owned["molotov"] = clampi(get_throwable_count("molotov") + int(v), 0, max_m)
			"landmine":
				var max_l: int = int((GameData.TRAPS.get("landmine", {}) as Dictionary).get("max_owned", 4))
				traps_owned["landmine"] = clampi(get_trap_count("landmine") + int(v), 0, max_l)
			"repair_hp":
				barricade_hp = clampf(barricade_hp + float(v), maxf(25.0, barricade_max_hp * 0.15), barricade_max_hp)
			"next_night_crates":
				next_night_crates = clampi(next_night_crates + int(v), 0, 3)
			"next_night_horde_mult":
				next_night_horde_mult = clampf(next_night_horde_mult * float(v), 0.70, 1.50)
			"next_night_scrap_mult":
				next_night_scrap_mult = clampf(next_night_scrap_mult * float(v), 0.75, 1.50)
			"grant_blueprint":
				if bool(v):
					var bp: String = pick_next_blueprint_candidate()
					if not bp.is_empty():
						unlock_blueprint(bp)
					else:
						add_scrap(50, false)

	save_game()
	state_changed.emit()
	return {
		"dilemma_id": d_id,
		"option_index": option_index,
		"effects": effects,
		"outcome_text": CampDilemmas.localized(opt.get("outcome", {}), Loc.language),
	}


func consume_next_night_modifiers() -> Dictionary:
	var out := {
		"crates": next_night_crates,
		"horde_mult": next_night_horde_mult,
		"scrap_mult": next_night_scrap_mult,
	}
	next_night_crates = 0
	next_night_horde_mult = 1.0
	next_night_scrap_mult = 1.0
	return out


# ------------------------------------------------------- Persistent Hall of Fame

func load_records(custom_path: String = "") -> Dictionary:
	var target: String = RECORDS_PATH if custom_path.is_empty() else custom_path
	var defaults := {
		"version": 1,
		"best_day": 0,
		"best_endless_day": 0,
		"best_kills": 0,
		"best_headshots": 0,
		"best_combo": 0,
		"best_scrap": 0,
		"total_victories": 0,
		"total_runs": 0,
	}
	if not FileAccess.file_exists(target):
		return defaults
	var f: FileAccess = FileAccess.open(target, FileAccess.READ)
	if f == null:
		return defaults
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return defaults
	var d: Dictionary = parsed as Dictionary
	for k in defaults.keys():
		defaults[k] = maxi(0, int(d.get(k, defaults[k])))
	defaults["version"] = maxi(1, int(d.get("version", 1)))
	return defaults


func save_records(records: Dictionary, custom_path: String = "") -> bool:
	var target: String = RECORDS_PATH if custom_path.is_empty() else custom_path
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(records, "\t"))
	f.close()
	return true


func record_current_run(victory: bool = false, custom_path: String = "") -> Dictionary:
	var rec: Dictionary = load_records(custom_path)
	var survived_days: int = maxi(1, day - 1) if not victory else maxi(day - 1, GameData.CAMPAIGN_DAYS)
	rec["best_day"] = maxi(int(rec.get("best_day", 0)), survived_days)
	if endless_mode or survived_days > GameData.CAMPAIGN_DAYS:
		rec["best_endless_day"] = maxi(int(rec.get("best_endless_day", 0)), survived_days)
	rec["best_kills"] = maxi(int(rec.get("best_kills", 0)), total_kills)
	rec["best_headshots"] = maxi(int(rec.get("best_headshots", 0)), total_headshots)
	rec["best_combo"] = maxi(int(rec.get("best_combo", 0)), best_headshot_combo)
	rec["best_scrap"] = maxi(int(rec.get("best_scrap", 0)), total_scrap_earned)
	rec["total_runs"] = int(rec.get("total_runs", 0)) + 1
	if victory:
		rec["total_victories"] = int(rec.get("total_victories", 0)) + 1
	save_records(rec, custom_path)
	return rec


func take_night_snapshot() -> void:
	_night_snapshot = {
		"barricade_hp": barricade_hp,
		"barricade_max_hp": barricade_max_hp,
		"scrap": scrap,
		"weapon_mag": weapon_mag.duplicate(true),
		"weapon_reserve": weapon_reserve.duplicate(true),
		"total_kills": total_kills,
		"total_headshots": total_headshots,
		"player_skills": player_skills.duplicate(true),
		"seen_zombies": seen_zombies.duplicate(),
	}


func snapshot_night_start() -> void:
	take_night_snapshot()


func has_night_snapshot() -> bool:
	return not _night_snapshot.is_empty()


func restore_night_snapshot() -> bool:
	if _night_snapshot.is_empty():
		return false
	var saved_skills: Variant = _night_snapshot.get("player_skills", null)
	if saved_skills is Dictionary:
		player_skills = _sanitize_skills(saved_skills)
	var saved_seen: Variant = _night_snapshot.get("seen_zombies", null)
	if saved_seen is Array:
		seen_zombies = _to_string_array(saved_seen)
	barricade_max_hp = maxf(1.0, float(_night_snapshot.get("barricade_max_hp", barricade_max_hp)))
	barricade_hp = clampf(float(_night_snapshot.get("barricade_hp", barricade_hp)), 0.0, barricade_max_hp)
	scrap = maxi(0, int(_night_snapshot.get("scrap", scrap)))
	total_kills = maxi(0, int(_night_snapshot.get("total_kills", total_kills)))
	total_headshots = maxi(0, int(_night_snapshot.get("total_headshots", total_headshots)))
	var saved_mag: Variant = _night_snapshot.get("weapon_mag", null)
	if saved_mag is Dictionary:
		weapon_mag = (saved_mag as Dictionary).duplicate(true)
	var saved_reserve: Variant = _night_snapshot.get("weapon_reserve", null)
	if saved_reserve is Dictionary:
		weapon_reserve = (saved_reserve as Dictionary).duplicate(true)
	state_changed.emit()
	return true


func save_game(custom_path: String = "") -> bool:
	var target: String = _resolve_path(custom_path)
	var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: cannot write save file %s" % target)
		return false
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"day": day,
		"endless_mode": endless_mode,
		"campaign_won": campaign_won,
		"scrap": scrap,
		"barricade_tier": barricade_tier,
		"barricade_hp": barricade_hp,
		"barricade_max_hp": barricade_max_hp,
		"unlocked_weapons": unlocked_weapons,
		"equipped_slots": equipped_slots,
		"active_slot": active_slot,
		"weapon_mag": weapon_mag,
		"weapon_reserve": weapon_reserve,
		"weapon_attachments": weapon_attachments,
		"allies": allies,
		"total_kills": total_kills,
		"total_headshots": total_headshots,
		"player_skills": player_skills,
		"seen_zombies": seen_zombies,
		"upgrade_tree": upgrade_tree,
		"weapon_levels": weapon_levels,
		"total_damage_dealt": total_damage_dealt,
		"total_electric_procs": total_electric_procs,
		"total_explosive_procs": total_explosive_procs,
		"total_scrap_earned": total_scrap_earned,
		"tree_spent_scrap": tree_spent_scrap,
		"difficulty": difficulty,
		"selected_biome": selected_biome,
		"ally_loadouts": ally_loadouts,
		"ally_priorities": ally_priorities,
		"traps_owned": traps_owned,
		"throwables_owned": throwables_owned,
		"unlocked_blueprints": unlocked_blueprints,
		"unlocked_achievements": unlocked_achievements,
		"claimed_achievements": claimed_achievements,
		"total_bosses_killed": total_bosses_killed,
		"total_crates_opened": total_crates_opened,
		"best_headshot_combo": best_headshot_combo,
		"flawless_nights": flawless_nights,
		"scavenged_today": scavenged_today,
		"total_raids_completed": total_raids_completed,
		"total_loot_containers": total_loot_containers,
		"tutorial_camp_done": tutorial_camp_done,
		"tutorial_battle_done": tutorial_battle_done,
		"tutorial_raid_done": tutorial_raid_done,
		"dilemma_seen_ids": dilemma_seen_ids,
		"dilemma_resolved_day": dilemma_resolved_day,
		"next_night_crates": next_night_crates,
		"next_night_horde_mult": next_night_horde_mult,
		"next_night_scrap_mult": next_night_scrap_mult,
	}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func load_game(custom_path: String = "") -> bool:
	var target: String = _resolve_path(custom_path)
	if not FileAccess.file_exists(target):
		return false
	var file: FileAccess = FileAccess.open(target, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	_night_snapshot.clear()

	day = maxi(1, int(data.get("day", 1)))
	endless_mode = bool(data.get("endless_mode", false))
	campaign_won = bool(data.get("campaign_won", false))
	scrap = maxi(0, int(data.get("scrap", BASE_SCRAP)))
	total_kills = maxi(0, int(data.get("total_kills", 0)))
	total_headshots = maxi(0, int(data.get("total_headshots", 0)))
	player_skills = _sanitize_skills(data.get("player_skills", {}))
	seen_zombies = _to_string_array(data.get("seen_zombies", []))

	# v1 saves simply have none of these keys and fall back to a clean tree.
	upgrade_tree = _sanitize_upgrade_tree(data.get("upgrade_tree", {}))
	weapon_levels = _sanitize_weapon_levels(data.get("weapon_levels", {}))
	total_damage_dealt = maxf(0.0, float(data.get("total_damage_dealt", 0.0)))
	total_electric_procs = maxi(0, int(data.get("total_electric_procs", 0)))
	total_explosive_procs = maxi(0, int(data.get("total_explosive_procs", 0)))
	total_scrap_earned = maxi(0, int(data.get("total_scrap_earned", 0)))
	tree_spent_scrap = maxi(0, int(data.get("tree_spent_scrap", 0)))
	var saved_diff: String = String(data.get("difficulty", "normal"))
	difficulty = saved_diff if GameData.DIFFICULTIES.has(saved_diff) else "normal"
	var saved_biome: String = String(data.get("selected_biome", "auto"))
	selected_biome = saved_biome if (saved_biome == "auto" or GameData.BIOMES.has(saved_biome)) else "auto"
	var raw_loadouts: Variant = data.get("ally_loadouts", {})
	ally_loadouts = {"dax": "smg", "mia": "rifle"}
	if raw_loadouts is Dictionary:
		for k in ["dax", "mia"]:
			if (raw_loadouts as Dictionary).has(k):
				ally_loadouts[k] = String((raw_loadouts as Dictionary)[k])
	var raw_prios: Variant = data.get("ally_priorities", {})
	ally_priorities = {"dax": "closest", "mia": "strongest"}
	if raw_prios is Dictionary:
		for k in ["dax", "mia"]:
			if (raw_prios as Dictionary).has(k):
				ally_priorities[k] = String((raw_prios as Dictionary)[k])
	var raw_traps: Variant = data.get("traps_owned", {})
	traps_owned = {"landmine": 0, "spike_strip": 0}
	if raw_traps is Dictionary:
		for k in GameData.TRAP_ORDER:
			traps_owned[k] = maxi(0, int((raw_traps as Dictionary).get(k, 0)))
	var raw_throwables: Variant = data.get("throwables_owned", {})
	throwables_owned = {"grenade": 2, "molotov": 1}
	if raw_throwables is Dictionary and not (raw_throwables as Dictionary).is_empty():
		for k in GameData.THROWABLE_ORDER:
			var info: Dictionary = GameData.THROWABLES.get(k, {})
			var max_n: int = int(info.get("max_owned", 5))
			throwables_owned[k] = clampi(int((raw_throwables as Dictionary).get(k, int(info.get("start_owned", 1)))), 0, max_n)
	unlocked_blueprints = _to_string_array(data.get("unlocked_blueprints", []))
	unlocked_achievements = _to_string_array(data.get("unlocked_achievements", []))
	if data.has("claimed_achievements"):
		claimed_achievements = _to_string_array(data.get("claimed_achievements", []))
	else:
		claimed_achievements = unlocked_achievements.duplicate()
	total_bosses_killed = maxi(0, int(data.get("total_bosses_killed", 0)))
	total_crates_opened = maxi(0, int(data.get("total_crates_opened", 0)))
	best_headshot_combo = maxi(0, int(data.get("best_headshot_combo", 0)))
	flawless_nights = maxi(0, int(data.get("flawless_nights", 0)))
	scavenged_today = bool(data.get("scavenged_today", false))
	total_raids_completed = maxi(0, int(data.get("total_raids_completed", 0)))
	total_loot_containers = maxi(0, int(data.get("total_loot_containers", 0)))
	tutorial_camp_done = bool(data.get("tutorial_camp_done", false))
	tutorial_battle_done = bool(data.get("tutorial_battle_done", false))
	tutorial_raid_done = bool(data.get("tutorial_raid_done", false))
	dilemma_seen_ids = _to_string_array(data.get("dilemma_seen_ids", []))
	dilemma_resolved_day = maxi(0, int(data.get("dilemma_resolved_day", 0)))
	next_night_crates = clampi(int(data.get("next_night_crates", 0)), 0, 3)
	next_night_horde_mult = clampf(float(data.get("next_night_horde_mult", 1.0)), 0.70, 1.50)
	next_night_scrap_mult = clampf(float(data.get("next_night_scrap_mult", 1.0)), 0.75, 1.50)

	barricade_tier = clampi(int(data.get("barricade_tier", 0)), 0, _max_tier_index())
	barricade_max_hp = get_barricade_max_hp()
	barricade_hp = clampf(float(data.get("barricade_hp", barricade_max_hp)), 0.0, barricade_max_hp)

	var saved_weapons: Array[String] = _to_string_array(data.get("unlocked_weapons", []))
	unlocked_weapons = []
	for weapon_id in saved_weapons:
		if GameData.WEAPONS.has(weapon_id) and not unlocked_weapons.has(weapon_id):
			unlocked_weapons.append(weapon_id)
	if not unlocked_weapons.has("pistol"):
		unlocked_weapons.push_front("pistol")

	var saved_slots: Array[String] = _to_string_array(data.get("equipped_slots", []))
	while saved_slots.size() < WEAPON_SLOTS:
		saved_slots.append("")
	if saved_slots.size() > WEAPON_SLOTS:
		saved_slots.resize(WEAPON_SLOTS)
	for index in saved_slots.size():
		if not saved_slots[index].is_empty() and not unlocked_weapons.has(saved_slots[index]):
			saved_slots[index] = ""
	if saved_slots[0].is_empty() and saved_slots[1].is_empty():
		saved_slots[0] = "pistol"
	equipped_slots = saved_slots
	active_slot = clampi(int(data.get("active_slot", 0)), 0, WEAPON_SLOTS - 1)

	var raw_mag: Variant = data.get("weapon_mag", {})
	var raw_reserve: Variant = data.get("weapon_reserve", {})
	var raw_attachments: Variant = data.get("weapon_attachments", {})
	weapon_mag.clear()
	weapon_reserve.clear()
	weapon_attachments.clear()
	for weapon_id in GameData.WEAPON_ORDER:
		var key: String = String(weapon_id)
		var stats: Dictionary = GameData.WEAPONS.get(key, {})
		var base_mag: int = int(stats.get("mag_size", 0))
		var base_reserve: int = int(stats.get("start_reserve", 0))
		var mag_value: int = base_mag
		if raw_mag is Dictionary and raw_mag.has(key):
			mag_value = int(raw_mag[key])
		weapon_mag[key] = maxi(0, mag_value)
		var reserve_value: int = base_reserve
		if raw_reserve is Dictionary and raw_reserve.has(key):
			reserve_value = int(raw_reserve[key])
		weapon_reserve[key] = maxi(0, reserve_value)
		var installed: Array[String] = []
		if raw_attachments is Dictionary and raw_attachments.has(key):
			for att_id in _to_string_array(raw_attachments[key]):
				if GameData.is_attachment_compatible(key, att_id) and not installed.has(att_id):
					installed.append(att_id)
		weapon_attachments[key] = installed

	var loaded_allies: Array[Dictionary] = []
	var raw_allies: Variant = data.get("allies", [])
	if raw_allies is Array:
		for entry in raw_allies:
			if not (entry is Dictionary):
				continue
			loaded_allies.append({
				"name": String(entry.get("name", "Ally")),
				"weapon_id": String(entry.get("weapon_id", "pistol")),
				"accuracy": clampf(float(entry.get("accuracy", 0.7)), 0.0, 1.0),
				"fire_rate_mult": maxf(0.1, float(entry.get("fire_rate_mult", 1.0))),
				"source": String(entry.get("source", "")),
			})
			if loaded_allies.size() >= GameData.MAX_ALLIES:
				break
	allies = loaded_allies

	state_changed.emit()
	return true


func has_save(custom_path: String = "") -> bool:
	return FileAccess.file_exists(_resolve_path(custom_path))


func delete_save(custom_path: String = "") -> void:
	var target: String = _resolve_path(custom_path)
	if not FileAccess.file_exists(target):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


func get_barricade_tier_data() -> Dictionary:
	if GameData.BARRICADE_TIERS.is_empty():
		return {}
	var index: int = clampi(barricade_tier, 0, GameData.BARRICADE_TIERS.size() - 1)
	return GameData.BARRICADE_TIERS[index]


func get_barricade_max_hp() -> float:
	var tier_data: Dictionary = get_barricade_tier_data()
	var base_hp: float = float(tier_data.get("max_hp", 300.0))
	var per_level: float = float(_skill_stat("fortification", "barricade_hp_bonus_per_level", 0.15))
	var bonus: float = per_level * float(get_skill_level("fortification"))
	var tree_hp: float = TREE_WALL_HP_PER_LEVEL * float(get_tree_level("wall_hp"))
	return maxf(1.0, base_hp * (1.0 + bonus) + tree_hp)


func _refresh_barricade_max_hp(keep_ratio: bool) -> void:
	var ratio: float = 1.0
	if barricade_max_hp > 0.0:
		ratio = clampf(barricade_hp / barricade_max_hp, 0.0, 1.0)
	barricade_max_hp = get_barricade_max_hp()
	if keep_ratio:
		barricade_hp = clampf(barricade_max_hp * ratio, 0.0, barricade_max_hp)
	else:
		barricade_hp = barricade_max_hp


func _sanitize_skills(source: Variant) -> Dictionary:
	var result: Dictionary = {}
	for skill_id in GameData.PLAYER_SKILL_ORDER:
		var key: String = String(skill_id)
		var level: int = 0
		if source is Dictionary and (source as Dictionary).has(key):
			level = int(source[key])
		result[key] = clampi(level, 0, GameData.SKILL_MAX_LEVEL)
	return result


func _sanitize_upgrade_tree(source: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not (source is Dictionary):
		return result
	var table: Dictionary = source
	for node_id in GameData.UPGRADE_TREE_ORDER:
		var key: String = String(node_id)
		if not table.has(key):
			continue
		var node: Dictionary = GameData.UPGRADE_TREE[key]
		var max_level: int = maxi(1, int(node.get("max_level", 1)))
		var level: int = clampi(int(table[key]), 0, max_level)
		if level > 0:
			result[key] = level
	return result


func _sanitize_weapon_levels(source: Variant) -> Dictionary:
	var result: Dictionary = {}
	for weapon_id in GameData.WEAPON_ORDER:
		var key: String = String(weapon_id)
		var level: int = WEAPON_LEVEL_MIN
		if source is Dictionary and (source as Dictionary).has(key):
			level = int(source[key])
		result[key] = clampi(level, WEAPON_LEVEL_MIN, WEAPON_LEVEL_MAX)
	return result


func _add_tree_survivor(node_id: String) -> void:
	var survivor_name: String = ""
	var weapon_id: String = ""
	match node_id:
		"recruit_dax":
			survivor_name = "Dax"
			weapon_id = "smg"
		"recruit_mia":
			survivor_name = "Mia"
			weapon_id = "rifle"
		_:
			return
	for ally in allies:
		if String(ally.get("name", "")).strip_edges().to_lower() == survivor_name.to_lower():
			return
	if allies.size() >= GameData.MAX_ALLIES:
		return
	allies.append({
		"name": survivor_name,
		"weapon_id": weapon_id,
		"accuracy": 0.80 if node_id == "recruit_mia" else 0.72,
		"fire_rate_mult": 1.0,
		"source": "tree",
	})


func _prune_tree_survivors() -> void:
	var kept: Array[Dictionary] = []
	for ally in allies:
		var from_tree: bool = String(ally.get("source", "")) == "tree"
		if from_tree:
			continue
		kept.append(ally)
	allies = kept


func _skill_stat(skill_id: String, stat_key: String, fallback: float) -> float:
	if not GameData.PLAYER_SKILLS.has(skill_id):
		return fallback
	var skill: Dictionary = GameData.PLAYER_SKILLS[skill_id]
	return float(skill.get(stat_key, fallback))


func _rate_damage(stats: Dictionary) -> float:
	var per_shot: float = float(stats.get("damage", 0.0)) * float(maxi(1, int(stats.get("pellets", 1))))
	var blast: float = float(stats.get("blast_radius", 0.0))
	if blast > 0.0:
		per_shot += blast * 0.12
	var normalized: float = sqrt(clampf(per_shot / RATING_DAMAGE_REF, 0.0, 1.0))
	return snappedf(clampf(normalized * 10.0, 0.0, 10.0), 0.1)


func _rate_accuracy(stats: Dictionary) -> float:
	var spread: float = maxf(0.05, float(stats.get("spread_deg", 0.0)))
	var normalized: float = 1.0 - clampf(spread / RATING_SPREAD_REF, 0.0, 1.0)
	return snappedf(clampf(normalized * 10.0, 0.0, 10.0), 0.1)


func _rate_fire_rate(stats: Dictionary) -> float:
	var rate: float = maxf(0.0, float(stats.get("fire_rate", 0.0)))
	var normalized: float = pow(clampf(rate / RATING_FIRE_RATE_REF, 0.0, 1.0), 0.55)
	return snappedf(clampf(normalized * 10.0, 0.0, 10.0), 0.1)


func _rate_stability(stats: Dictionary) -> float:
	var recoil: float = maxf(0.0, float(stats.get("recoil", 0.0)))
	var normalized: float = 1.0 - clampf(recoil / RATING_RECOIL_REF, 0.0, 1.0)
	return snappedf(clampf(normalized * 10.0, 0.0, 10.0), 0.1)


func _rate_handling(stats: Dictionary) -> float:
	var reload_time: float = maxf(RATING_RELOAD_MIN, float(stats.get("reload_time", RATING_RELOAD_MIN)))
	var span: float = maxf(0.1, RATING_RELOAD_REF - RATING_RELOAD_MIN)
	var normalized: float = 1.0 - clampf((reload_time - RATING_RELOAD_MIN) / span, 0.0, 1.0)
	return snappedf(clampf(normalized * 10.0, 0.0, 10.0), 0.1)


func _max_tier_index() -> int:
	return maxi(0, GameData.BARRICADE_TIERS.size() - 1)


func _init_weapon_entry(weapon_id: String, fill_mag: bool) -> void:
	var stats: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if not weapon_reserve.has(weapon_id):
		weapon_reserve[weapon_id] = int(stats.get("start_reserve", 0))
	if fill_mag or not weapon_mag.has(weapon_id):
		weapon_mag[weapon_id] = int(stats.get("mag_size", 0))
	if not weapon_attachments.has(weapon_id) or not (weapon_attachments[weapon_id] is Array):
		weapon_attachments[weapon_id] = []


func _ensure_slot_array() -> void:
	while equipped_slots.size() < WEAPON_SLOTS:
		equipped_slots.append("")
	if equipped_slots.size() > WEAPON_SLOTS:
		equipped_slots.resize(WEAPON_SLOTS)
	active_slot = clampi(active_slot, 0, WEAPON_SLOTS - 1)


func _to_string_array(source: Variant) -> Array[String]:
	var result: Array[String] = []
	if source is Array:
		for entry in source:
			result.append(String(entry))
	return result


func _resolve_path(custom_path: String) -> String:
	return save_path if custom_path.is_empty() else custom_path
