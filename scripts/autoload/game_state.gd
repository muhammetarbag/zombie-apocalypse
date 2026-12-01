extends Node

## Persistent campaign state for one run.
## Autoloaded as `GameState` - deliberately no `class_name` so the autoload
## name stays the only global handle (Godot 4 autoload contract).

signal state_changed()

const DEFAULT_SAVE_PATH := "user://save_zombie_apocalypse.json"
const SAVE_VERSION := 1
const WEAPON_SLOTS := 2
const BASE_SCRAP := 40
const ALLY_NAMES := ["Rex", "Mira", "Cole", "Vega"]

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
var save_path: String = "user://save_zombie_apocalypse.json"

var _night_snapshot: Dictionary = {}


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	day = 1
	endless_mode = false
	campaign_won = false
	scrap = BASE_SCRAP
	barricade_tier = 0
	var tier_data: Dictionary = get_barricade_tier_data()
	barricade_max_hp = float(tier_data.get("max_hp", 300.0))
	barricade_hp = barricade_max_hp
	unlocked_weapons = ["pistol"]
	equipped_slots = ["pistol", ""]
	active_slot = 0
	weapon_mag.clear()
	weapon_reserve.clear()
	weapon_attachments.clear()
	allies.clear()
	total_kills = 0
	total_headshots = 0
	_night_snapshot.clear()
	for weapon_id in GameData.WEAPON_ORDER:
		_init_weapon_entry(String(weapon_id), true)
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


func get_weapon_stats(weapon_id: String) -> Dictionary:
	if not GameData.WEAPONS.has(weapon_id):
		return {}
	var installed: Array = []
	if weapon_attachments.has(weapon_id) and weapon_attachments[weapon_id] is Array:
		installed = weapon_attachments[weapon_id]
	return GameData.get_effective_weapon_stats(weapon_id, installed)


func has_attachment(weapon_id: String, att_id: String) -> bool:
	if not weapon_attachments.has(weapon_id):
		return false
	if not (weapon_attachments[weapon_id] is Array):
		return false
	return weapon_attachments[weapon_id].has(att_id)


func buy_weapon(weapon_id: String) -> bool:
	if not GameData.WEAPONS.has(weapon_id):
		return false
	if unlocked_weapons.has(weapon_id):
		return false
	var stats: Dictionary = GameData.WEAPONS[weapon_id]
	if day < int(stats.get("unlock_day", 1)):
		return false
	var cost: int = int(stats.get("unlock_cost", 0))
	if scrap < cost:
		return false
	scrap -= cost
	unlocked_weapons.append(weapon_id)
	_init_weapon_entry(weapon_id, true)
	var reserve: int = int(weapon_reserve.get(weapon_id, 0))
	if reserve <= 0:
		weapon_reserve[weapon_id] = int(stats.get("start_reserve", 0))
	state_changed.emit()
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
	if not GameData.ATTACHMENTS.has(att_id):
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
	var amount: int = int(stats.get("ammo_pack_amount", 0))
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
	barricade_max_hp = float(next_data.get("max_hp", barricade_max_hp))
	barricade_hp = barricade_max_hp
	state_changed.emit()
	return true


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


func add_scrap(amount: int) -> void:
	if amount == 0:
		return
	scrap = maxi(0, scrap + amount)
	state_changed.emit()


func advance_day() -> void:
	day += 1
	if not endless_mode and day > GameData.CAMPAIGN_DAYS:
		campaign_won = true
	save_game()
	state_changed.emit()


func start_endless() -> void:
	endless_mode = true
	campaign_won = false
	save_game()
	state_changed.emit()


func take_night_snapshot() -> void:
	_night_snapshot = {
		"barricade_hp": barricade_hp,
		"scrap": scrap,
		"weapon_mag": weapon_mag.duplicate(true),
		"weapon_reserve": weapon_reserve.duplicate(true),
		"total_kills": total_kills,
		"total_headshots": total_headshots,
	}


func has_night_snapshot() -> bool:
	return not _night_snapshot.is_empty()


func restore_night_snapshot() -> bool:
	if _night_snapshot.is_empty():
		return false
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

	barricade_tier = clampi(int(data.get("barricade_tier", 0)), 0, _max_tier_index())
	var tier_data: Dictionary = get_barricade_tier_data()
	barricade_max_hp = float(tier_data.get("max_hp", 300.0))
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
				if GameData.ATTACHMENTS.has(att_id) and not installed.has(att_id):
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
