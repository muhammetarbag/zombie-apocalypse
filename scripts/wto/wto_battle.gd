class_name WtoBattle
extends Node2D

## Wipe Them Out! Phase 1 — 1280x720 2D isometric diorama battle controller.
##
## Stage stack (back to front):
##   DioramaStage (diorama_stage.jpg, scaled 1600x900 -> 1280x720)
##   BloodLayer   (ground decals, owned by WtoVfx)
##   WorldLayer   (Y-sorted survivors, turret and zombies)
##   VfxLayer     (tracers, sparks, scrap pickups)
##   IsoFog       (canvas_item shader veil on its own CanvasLayer)
##   Hud          (WtoHud, layer 10)
##
## Signals mirror NightBattle exactly so main.gd plugs straight in.
## Gate Boss waves follow GameData.is_boss_day(): campaign days 3, 6, 9, 12, 15
## and every 3rd endless night.

signal night_survived(kills: int, headshots: int, scrap_earned: int)
signal shelter_fallen()
signal return_to_title()

const STAGE_PATH := "res://assets/wto/diorama_battle_hd.jpg"
const FOG_SHADER_PATH := "res://assets/shaders/iso_fog.gdshader"

const PLAYER_T := 0.48
const PLAYER_T_MIN := 0.14
const PLAYER_T_MAX := 0.86
const PLAYER_MOVE_SPEED := 0.46
const ALLY_SLOTS: Array[float] = [0.72, 0.25, 0.86, 0.12]
const ALLY_ROSTER: Array[String] = ["Dax", "Mia", "Cole", "Vega"]
const ALLY_WEAPONS: Dictionary = {
	"Dax": "smg",
	"Mia": "rifle",
	"Cole": "pistol",
	"Vega": "shotgun",
}

const HUD_REFRESH := 0.05
const MODS_REFRESH := 0.25
const TRAUMA_DECAY := 1.7
const MAX_SHOT_DISTANCE := 2250.0
const SPLASH_FALLOFF := 0.55
const THORNS_STUN := 0.30

const TEXT_DIM := Color(0.58, 0.62, 0.66, 1.0)
const GOLD := Color(0.98, 0.78, 0.35, 1.0)
const CRIMSON := Color(0.95, 0.32, 0.26, 1.0)

var _built: bool = false
var _running: bool = false
var _paused: bool = false
var _pause_menu_open: bool = false
var _phase: String = "idle"

var _stage: Sprite2D = null
var _blood_root: Node2D = null
var _barricade_visual: WtoBattleExtras.BarricadeVisual = null
var _world: Node2D = null
var _vfx_layer: Node2D = null
var _laser_layer: WtoBattleExtras.LaserSightLayer = null
var _fog_layer: CanvasLayer = null
var _atmosphere: WtoBattleExtras.AtmosphereOverlay = null
var _camera: Camera2D = null
var _hud: WtoHud = null
var _vfx: WtoVfx = null
var _overlay_layer: CanvasLayer = null
var _pause_panel: Control = null
var _settings_panel: Control = null
var _intel_panel: Control = null
var _summary_panel: Control = null
var _tutorial_panel: Control = null
var _task_strip: TutorialOverlay.LiveTaskStrip = null

var _pause_title: Label = null
var _pause_status: Label = null
var _pause_resume: Button = null
var _pause_restart: Button = null
var _pause_settings: Button = null
var _pause_menu: Button = null
var _pause_hint: Label = null
var _pause_controls: Label = null

var _player: WtoSurvivor = null
var _allies: Array[WtoSurvivor] = []
var _turret: WtoSurvivor = null
var _turret_two: WtoSurvivor = null
var _zombies: Array[WtoZombie] = []
var _crates: Array[Node2D] = []
var _traps: Array[Node2D] = []
var _rockets: Array[Node2D] = []
var _flames: Array[Node2D] = []
var _throwables: Array[Node2D] = []
var _fire_pools: Array[Node2D] = []
var _barrels: Array[Node2D] = []
var _grenade_cd: float = 0.0
var _molotov_cd: float = 0.0
var _flame_pool_cd: float = 0.0
var _dax_repair_timer: float = 6.5
var _shield_pop_cd: float = 0.0

const COMBO_WINDOW := 4.8
var _hs_combo: int = 0
var _hs_combo_timer: float = 0.0
var _diff_hp_mult: float = 1.0
var _diff_speed_mult: float = 1.0
var _diff_dmg_mult: float = 1.0
var _diff_scrap_mult: float = 1.0
var _event_speed_mult: float = 1.0
var _event_scrap_mult: float = 1.0
var _elite_chance: float = 0.0
var _night_event: Dictionary = {}
var _boss_music_active: bool = false

var _day: int = 1
var _wave_sizes: Array[int] = []
var _wave_index: int = 1
var _wave_total: int = 0
var _wave_spawned: int = 0
var _spawn_left: int = 0
var _spawn_timer: float = 0.0
var _spawn_interval: float = 1.0
var _spawn_weights: Dictionary = {"walker": 1.0}
var _hp_scale: float = 1.0
var _wave_alive: int = 0
var _boss_wave: int = 0
var _boss_type: String = "boss"
var _boss_spawned: bool = false
var _crate_spawned_wave: bool = false
var _crates_opened: int = 0
var _barricade_took_damage: bool = false
var _hit_stop_timer: float = 0.0

var _kills: int = 0
var _headshots: int = 0
var _scrap_earned: int = 0
var _player_slot: int = 0
var _auto_aim: bool = false
var _aim_pos: Vector2 = Vector2(820.0, 420.0)
var _trauma: float = 0.0
var _elapsed: float = 0.0
var _hud_timer: float = 0.0
var _intro_timer: float = 0.0
var _breather_timer: float = 0.0
var _end_timer: float = 0.0
var _intel_seen: Dictionary = {}
var _intel_queue: Array[String] = []
var _lane_deck: Array[int] = []

## Live snapshot of GameState.get_combat_modifiers() for the upgrade tree.
var _mods: Dictionary = {}
var _mods_timer: float = 0.0


func _ready() -> void:
	_refresh_combat_modifiers()
	_ensure_built()
	_running = false


func _process(delta: float) -> void:
	_elapsed += delta
	_decay_trauma(delta)
	_update_camera_shake()
	if not _running:
		return
	if _paused or _overlay_open():
		return
	if _hit_stop_timer > 0.0:
		_hit_stop_timer = maxf(0.0, _hit_stop_timer - delta)
		return

	_tick_combat_modifiers(delta)
	match _phase:
		"intro":
			_tick_intro(delta)
		"wave":
			_tick_wave(delta)
		"breather":
			_tick_breather(delta)
		"ending":
			_tick_ending(delta)
		_:
			pass

	_tick_barricade_regen(delta)
	_grenade_cd = maxf(0.0, _grenade_cd - delta)
	_molotov_cd = maxf(0.0, _molotov_cd - delta)
	_flame_pool_cd = maxf(0.0, _flame_pool_cd - delta)
	_shield_pop_cd = maxf(0.0, _shield_pop_cd - delta)
	if _hs_combo_timer > 0.0:
		_hs_combo_timer = maxf(0.0, _hs_combo_timer - delta)
		if _hs_combo_timer <= 0.0:
			_hs_combo = 0
	_update_player(delta)
	_update_allies(delta)
	_update_zombies(delta)
	_update_projectiles(delta)
	_update_traps(delta)
	_update_barrels(delta)
	_update_crates(delta)
	_update_visual_extras()
	_update_hud(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _running or _overlay_open():
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if not key_event.pressed or key_event.echo:
			return
		match key_event.keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				set_paused(true)
			KEY_R:
				get_viewport().set_input_as_handled()
				if _player != null:
					_player.start_reload()
			KEY_Q:
				get_viewport().set_input_as_handled()
				if _player != null:
					_player.swap_weapon()
			KEY_G:
				get_viewport().set_input_as_handled()
				try_throw("grenade")
			KEY_F:
				get_viewport().set_input_as_handled()
				try_throw("molotov")
			KEY_1, KEY_KP_1:
				get_viewport().set_input_as_handled()
				if _player != null:
					_player.select_slot(0)
			KEY_2, KEY_KP_2:
				get_viewport().set_input_as_handled()
				if _player != null:
					_player.select_slot(1)
			KEY_SPACE:
				get_viewport().set_input_as_handled()
				if _player != null:
					_player.try_melee()
			KEY_TAB:
				get_viewport().set_input_as_handled()
				toggle_auto_aim()
			_:
				pass
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			get_viewport().set_input_as_handled()
			if _player != null:
				_player.swap_weapon()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _auto_aim and not _pointer_over_ui():
			var click_world: Vector2 = get_global_mouse_position()
			var clicked_barrel: Node2D = _barrel_at(click_world)
			if clicked_barrel != null and _player != null and is_instance_valid(_player):
				get_viewport().set_input_as_handled()
				var origin: Vector2 = _player.get_muzzle_pos()
				var bcenter: Vector2 = clicked_barrel.call("get_center_pos")
				_vfx.spawn_tracer(origin, bcenter, Color(1.0, 0.88, 0.45), 2.4)
				_play_sfx(String(_player.stats.get("sfx", _player.weapon_id)))
				clicked_barrel.call("take_damage", maxf(24.0, float(_player.stats.get("damage", 24.0))))


func _exit_tree() -> void:
	_stop_battle_music()
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)
	if get_tree() != null:
		get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# ------------------------------------------------------------------ public API

func start_night(day_number: int) -> void:
	_day = maxi(1, day_number)
	_ensure_built()
	_refresh_combat_modifiers()
	_reset_round()
	_load_intel_seen()
	_apply_biome_stage()

	var diff: Dictionary = GameState.get_difficulty_data()
	_diff_hp_mult = float(diff.get("hp_mult", 1.0))
	_diff_speed_mult = float(diff.get("speed_mult", 1.0))
	_diff_dmg_mult = float(diff.get("damage_mult", 1.0))
	_diff_scrap_mult = float(diff.get("scrap_mult", 1.0))
	_sync_ally_loadouts()
	_deploy_traps()
	_deploy_barrels()
	_set_battle_music(false)

	var config: Dictionary = GameData.get_wave_config(_day)
	_spawn_interval = float(config.get("spawn_interval", 1.2))
	_hp_scale = float(config.get("hp_scale", 1.0))
	var raw_weights: Variant = config.get("weights", {})
	if raw_weights is Dictionary:
		_spawn_weights = (raw_weights as Dictionary).duplicate(true)

	var sizes: Array[int] = []
	var raw_sizes: Variant = config.get("wave_sizes", [])
	if raw_sizes is Array:
		for entry in (raw_sizes as Array):
			sizes.append(maxi(1, int(entry)))
	if sizes.is_empty():
		sizes = GameData.get_wave_sizes(int(config.get("total_count", 24)))
	var dilemma_mods: Dictionary = GameState.consume_next_night_modifiers() if GameState.has_method("consume_next_night_modifiers") else {}
	var d_horde_mult: float = clampf(float(dilemma_mods.get("horde_mult", 1.0)), 0.70, 1.50)
	if not is_equal_approx(d_horde_mult, 1.0):
		for si in sizes.size():
			sizes[si] = maxi(3, int(round(float(sizes[si]) * d_horde_mult)))
	_wave_sizes = sizes
	var bonus_crates: int = maxi(0, int(dilemma_mods.get("crates", 0)))
	for _bc in bonus_crates:
		spawn_supply_crate()
	_boss_wave = int(config.get("boss_wave", 0))
	_boss_type = String(config.get("boss_type", "boss"))
	if _boss_type.is_empty():
		_boss_type = "boss"
	_elite_chance = float(config.get("elite_chance", 0.0))
	var raw_ev: Variant = config.get("night_event", {})
	_night_event = (raw_ev as Dictionary).duplicate(true) if raw_ev is Dictionary else {}
	_event_speed_mult = float(_night_event.get("speed_mult", 1.0))
	_event_scrap_mult = float(_night_event.get("scrap_mult", 1.0)) * clampf(float(dilemma_mods.get("scrap_mult", 1.0)), 0.75, 1.50)
	if _fog_layer != null and is_instance_valid(_fog_layer):
		var fog_rect: ColorRect = _fog_layer.get_node_or_null("IsoFog") as ColorRect
		if fog_rect != null and fog_rect.material is ShaderMaterial:
			(fog_rect.material as ShaderMaterial).set_shader_parameter("fog_amount",
				float(_night_event.get("fog_amount", 0.56)))
	if _atmosphere != null and is_instance_valid(_atmosphere):
		var ev_tint: Color = _night_event.get("tint", Color(0.0, 0.0, 0.0, 0.0))
		_atmosphere.configure(_day, ev_tint)
	_spawn_turret()
	_update_visual_extras()

	_running = true
	_phase = "intro"
	_intro_timer = 0.9
	_paused = false
	_pause_menu_open = false
	get_tree().paused = false
	_apply_mouse_mode()

	var banner_title: String = Loc.t("wto.night_start", [_day])
	var banner_sub: String = Loc.t("wto.night_start_sub")
	var banner_col: Color = GOLD
	if not _night_event.is_empty():
		banner_title = "%s · %s" % [banner_title, Loc.t(String(_night_event.get("name_key", "")))]
		banner_sub = Loc.t(String(_night_event.get("desc_key", "")))
		banner_col = CRIMSON
	_hud.show_wave_banner(banner_title, banner_sub, banner_col)
	_update_hud(1.0)
	if not GameState.tutorial_battle_done:
		_open_battle_tutorial()


func get_active_zombies() -> Array:
	var snapshot: Array = _zombies.duplicate()
	return snapshot


func get_player() -> WtoSurvivor:
	return _player


func get_hud() -> WtoHud:
	return _hud


func get_vfx() -> WtoVfx:
	return _vfx


func toggle_auto_aim() -> void:
	_auto_aim = not _auto_aim
	if _player != null and is_instance_valid(_player):
		_player.auto_aim = _auto_aim
	if _task_strip != null and is_instance_valid(_task_strip):
		_task_strip.mark_done(2)
	_update_hud(1.0)


func set_paused(paused: bool) -> void:
	if paused:
		_open_pause_menu()
	else:
		_close_pause_menu()


# --------------------------------------------------------------------- build

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	_build_stage()
	_build_world()
	_build_hud()
	_build_overlays()
	_build_camera()
	call_deferred("_deferred_vfx_setup")


func _build_stage() -> void:
	_stage = Sprite2D.new()
	_stage.name = "DioramaStage"
	_stage.centered = true
	_stage.position = Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5)
	var texture: Texture2D = _load_texture(STAGE_PATH)
	if texture != null:
		_stage.texture = texture
		_stage.scale = Vector2(GameData.ARENA_W / float(maxi(1, texture.get_width())),
			GameData.ARENA_H / float(maxi(1, texture.get_height())))
	else:
		_stage.texture = _make_stage_fallback()
	add_child(_stage)

	_blood_root = Node2D.new()
	_blood_root.name = "BloodLayer"
	add_child(_blood_root)

	_barricade_visual = WtoBattleExtras.BarricadeVisual.new()
	_barricade_visual.name = "BarricadeVisual"
	add_child(_barricade_visual)

	_vfx_layer = Node2D.new()
	_vfx_layer.name = "VfxLayer"
	_vfx_layer.z_index = 4
	add_child(_vfx_layer)

	_laser_layer = WtoBattleExtras.LaserSightLayer.new()
	_laser_layer.name = "LaserSightLayer"
	_vfx_layer.add_child(_laser_layer)

	_fog_layer = CanvasLayer.new()
	_fog_layer.name = "IsoFogLayer"
	_fog_layer.layer = 4
	add_child(_fog_layer)

	var fog := ColorRect.new()
	fog.name = "IsoFog"
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: ShaderMaterial = _load_fog_material()
	if material != null:
		fog.color = Color(1.0, 1.0, 1.0, 1.0)
		fog.material = material
	else:
		fog.color = Color(0.10, 0.14, 0.16, 0.10)
	_fog_layer.add_child(fog)

	_atmosphere = WtoBattleExtras.AtmosphereOverlay.new()
	_atmosphere.name = "AtmosphereOverlay"
	_atmosphere.thunder_triggered.connect(_on_thunder_triggered)
	add_child(_atmosphere)


func _build_world() -> void:
	_world = Node2D.new()
	_world.name = "WorldLayer"
	_world.y_sort_enabled = true
	add_child(_world)

	_vfx = WtoVfx.new()
	_vfx.name = "WtoVfx"
	add_child(_vfx)

	_player = WtoSurvivor.new()
	_player.name = "Rex"
	_player.position = IsoMath.survivor_point(PLAYER_T)
	_world.add_child(_player)
	_player.setup_player()
	_player.lane_t = PLAYER_T
	_player.position = IsoMath.survivor_point(PLAYER_T)
	_player.set_aim_pos(_aim_pos)
	_connect_survivor(_player)
	_apply_mods_to_survivor(_player)
	_player_slot = clampi(int(GameState.active_slot), 0, 1)

	_spawn_allies()
	_spawn_turret()


func _build_hud() -> void:
	_hud = WtoHud.new()
	_hud.name = "Hud"
	add_child(_hud)
	_hud.settings_requested.connect(_on_settings_requested)
	_hud.auto_aim_toggled.connect(_on_auto_aim_toggled)
	_hud.slot_selected.connect(_on_hud_slot_selected)
	_hud.throwable_requested.connect(_on_hud_throwable_requested)


func _build_overlays() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "Overlays"
	_overlay_layer.layer = 80
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)


func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "DioramaCamera"
	_camera.position = Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5)
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	_camera.position_smoothing_enabled = false
	add_child(_camera)
	_camera.make_current()


func _deferred_vfx_setup() -> void:
	if _vfx != null and is_instance_valid(_vfx) and _hud != null and is_instance_valid(_hud):
		_vfx.setup(_blood_root, _hud.get_scrap_counter_pos())


func _reset_round() -> void:
	for zombie in _zombies:
		if zombie != null and is_instance_valid(zombie):
			zombie.queue_free()
	_zombies.clear()
	for crate in _crates:
		if crate != null and is_instance_valid(crate):
			crate.queue_free()
	_crates.clear()
	for trap in _traps:
		if trap != null and is_instance_valid(trap):
			trap.queue_free()
	_traps.clear()
	for rocket in _rockets:
		if rocket != null and is_instance_valid(rocket):
			rocket.queue_free()
	_rockets.clear()
	for flame in _flames:
		if flame != null and is_instance_valid(flame):
			flame.queue_free()
	_flames.clear()
	for th in _throwables:
		if th != null and is_instance_valid(th):
			th.queue_free()
	_throwables.clear()
	for pool in _fire_pools:
		if pool != null and is_instance_valid(pool):
			pool.queue_free()
	_fire_pools.clear()
	for barrel in _barrels:
		if barrel != null and is_instance_valid(barrel):
			barrel.queue_free()
	_barrels.clear()
	_grenade_cd = 0.0
	_molotov_cd = 0.0
	_flame_pool_cd = 0.0
	_dax_repair_timer = 6.5
	if _summary_panel != null and is_instance_valid(_summary_panel):
		_summary_panel.queue_free()
	_summary_panel = null
	_wave_alive = 0
	_wave_index = 1
	_wave_total = 0
	_wave_spawned = 0
	_spawn_left = 0
	_spawn_timer = 0.0
	_boss_spawned = false
	_crate_spawned_wave = false
	_crates_opened = 0
	_barricade_took_damage = false
	_hit_stop_timer = 0.0
	_hs_combo = 0
	_hs_combo_timer = 0.0
	_boss_music_active = false
	_kills = 0
	_headshots = 0
	_scrap_earned = 0
	_trauma = 0.0
	_auto_aim = false
	if _player != null and is_instance_valid(_player):
		_player.auto_aim = false
		_player.lane_t = PLAYER_T
		_player.position = IsoMath.survivor_point(PLAYER_T)
		_player.refresh_weapon()


# --------------------------------------------------- upgrade tree modifiers

func _refresh_combat_modifiers() -> void:
	_mods = _default_mods()
	if GameState.has_method("get_combat_modifiers"):
		var raw: Variant = GameState.get_combat_modifiers()
		if raw is Dictionary:
			_mods = (raw as Dictionary).duplicate(true)
	_apply_mods_to_combatants()


func _default_mods() -> Dictionary:
	return {
		"damage_mult": 1.0,
		"fire_rate_mult": 1.0,
		"crit_chance": 0.0,
		"crit_mult": 1.6,
		"electric_chance": 0.0,
		"electric_chains": 0,
		"explosive_chance": 0.0,
		"explosive_radius": 0.0,
		"explosive_dmg_mult": 1.0,
		"wall_regen_per_sec": 0.0,
		"thorns_bonus": 0.0,
		"turret_unlocked": false,
		"turret_fire_mult": 1.0,
		"turret_range_bonus": 0.0,
		"turret_count": 0,
		"scrap_mult": 1.0,
		"reload_mult": 1.0,
	}


func _tick_combat_modifiers(delta: float) -> void:
	_mods_timer -= delta
	if _mods_timer > 0.0:
		return
	_mods_timer = MODS_REFRESH
	_refresh_combat_modifiers()


func _mod_float(key: String, fallback: float) -> float:
	if not _mods.has(key):
		return fallback
	return float(_mods[key])


func _mod_int(key: String, fallback: int) -> int:
	if not _mods.has(key):
		return fallback
	return int(_mods[key])


func _mod_bool(key: String, fallback: bool = false) -> bool:
	if not _mods.has(key):
		return fallback
	return bool(_mods[key])


func _apply_mods_to_combatants() -> void:
	_apply_mods_to_survivor(_player)
	for ally in _allies:
		_apply_mods_to_survivor(ally)
	_apply_mods_to_survivor(_turret)
	_apply_mods_to_survivor(_turret_two)


## Survivors own their own fire cadence, so the tree hands them the whole
## modifier block when they know how to take it.
func _apply_mods_to_survivor(survivor: WtoSurvivor) -> void:
	if survivor == null or not is_instance_valid(survivor):
		return
	if survivor.has_method("set_combat_modifiers"):
		survivor.call("set_combat_modifiers", _mods)


func _tick_barricade_regen(delta: float) -> void:
	var rate: float = _mod_float("wall_regen_per_sec", 0.0)
	if rate <= 0.0:
		return
	if _phase != "wave" and _phase != "breather":
		return
	var hp: float = float(GameState.barricade_hp)
	var hp_max: float = maxf(1.0, float(GameState.barricade_max_hp))
	if hp <= 0.0 or hp >= hp_max:
		return
	GameState.barricade_hp = minf(hp_max, hp + rate * delta)


# ------------------------------------------------------------------- survivors

func _connect_survivor(survivor: WtoSurvivor) -> void:
	survivor.fired.connect(_on_survivor_fired)
	survivor.melee_shoved.connect(_on_melee_shoved)
	survivor.reload_started.connect(_on_reload_started)
	survivor.reload_finished.connect(_on_reload_finished)
	survivor.weapon_swapped.connect(_on_weapon_swapped)
	survivor.dry_fired.connect(_on_dry_fired)


func _spawn_allies() -> void:
	_allies.clear()
	var names: Array[String] = _collect_ally_names()
	var count: int = mini(names.size(), ALLY_SLOTS.size())
	for index in count:
		var ally_name: String = names[index]
		var key: String = ally_name.to_lower()
		var weapon_id: String = GameState.get_ally_weapon(key) if (key == "dax" or key == "mia") \
			else String(ALLY_WEAPONS.get(ally_name, "rifle"))
		var ally := WtoSurvivor.new()
		ally.name = "Ally_" + ally_name
		ally.position = IsoMath.survivor_point(ALLY_SLOTS[index])
		_world.add_child(ally)
		ally.setup_ally(index, ally_name, weapon_id)
		ally.target_priority = GameState.get_ally_priority(key) if (key == "dax" or key == "mia") else "closest"
		ally.lane_t = ALLY_SLOTS[index]
		ally.position = IsoMath.survivor_point(ALLY_SLOTS[index])
		_connect_survivor(ally)
		_apply_mods_to_survivor(ally)
		_allies.append(ally)


func _sync_ally_loadouts() -> void:
	for ally in _allies:
		if ally == null or not is_instance_valid(ally):
			continue
		var key: String = ally.survivor_name.to_lower()
		if key == "dax" or key == "mia":
			ally.target_priority = GameState.get_ally_priority(key)
			var wanted_wpn: String = GameState.get_ally_weapon(key)
			if ally.weapon_id != wanted_wpn:
				ally.weapon_id = wanted_wpn
				ally.refresh_weapon()


func _spawn_turret() -> void:
	var count: int = _turret_count()
	if count <= 0:
		if _turret != null and is_instance_valid(_turret):
			_turret.queue_free()
		_turret = null
		if _turret_two != null and is_instance_valid(_turret_two):
			_turret_two.queue_free()
		_turret_two = null
		return
	if _turret == null or not is_instance_valid(_turret):
		_turret = WtoSurvivor.new()
		_turret.name = "AutoTurret"
		_turret.position = IsoMath.TURRET_POS
		_world.add_child(_turret)
		_turret.setup_turret()
		_turret.lane_t = 0.0
		_turret.position = IsoMath.TURRET_POS
		_connect_survivor(_turret)
	_apply_mods_to_survivor(_turret)

	if count >= 2:
		var pos_two: Vector2 = IsoMath.barricade_point(0.84) - IsoMath.barricade_normal() * 58.0
		if _turret_two == null or not is_instance_valid(_turret_two):
			_turret_two = WtoSurvivor.new()
			_turret_two.name = "AutoTurret2"
			_turret_two.position = pos_two
			_world.add_child(_turret_two)
			_turret_two.setup_turret()
			_turret_two.lane_t = 0.84
			_turret_two.position = pos_two
			_connect_survivor(_turret_two)
		_apply_mods_to_survivor(_turret_two)
	elif _turret_two != null and is_instance_valid(_turret_two):
		_turret_two.queue_free()
		_turret_two = null


func _turret_count() -> int:
	return _mod_int("turret_count", 1 if _turret_unlocked() else 0)


func _turret_unlocked() -> bool:
	return _mod_bool("turret_unlocked", false)


func _skill_level(skill_id: String) -> int:
	if GameState.has_method("get_skill_level"):
		return int(GameState.get_skill_level(skill_id))
	return 0


func _collect_ally_names() -> Array[String]:
	var names: Array[String] = []
	# Tree recruits take the first slots so a bought Dax/Mia always deploys.
	_append_tree_survivor(names, "dax", "Dax")
	_append_tree_survivor(names, "mia", "Mia")

	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return names

	for prop in ["allies", "recruited_allies", "ally_roster", "survivors", "squad", "party"]:
		var value: Variant = _property_or_null(gs, String(prop))
		if not (value is Array):
			continue
		for entry in (value as Array):
			var entry_name: String = _ally_name_from(entry)
			if entry_name.is_empty():
				continue
			var canonical: String = _canonical_ally(entry_name)
			if not names.has(canonical):
				names.append(canonical)
		if names.size() > 0:
			break

	if names.is_empty():
		var raw_count: Variant = _property_or_null(gs, "allies_count")
		if raw_count == null:
			raw_count = _property_or_null(gs, "ally_count")
		var count: int = int(raw_count) if raw_count != null else 0
		for index in mini(maxi(count, 0), ALLY_ROSTER.size()):
			names.append(ALLY_ROSTER[index])
	return names


func _append_tree_survivor(names: Array[String], survivor_id: String, display_name: String) -> void:
	if names.has(display_name):
		return
	if not _has_survivor(survivor_id):
		return
	names.append(display_name)


func _has_survivor(survivor_id: String) -> bool:
	if GameState.has_method("has_survivor"):
		return bool(GameState.has_survivor(survivor_id))
	return survivor_id == "rex"


func _ally_name_from(entry: Variant) -> String:
	if entry is String:
		return String(entry).strip_edges()
	if entry is Dictionary:
		var data: Dictionary = entry
		for key in ["name", "ally_name", "id", "survivor_name"]:
			var raw: Variant = data.get(key, null)
			if raw is String and not (raw as String).strip_edges().is_empty():
				return String(raw).strip_edges()
		return ""
	if entry is Object:
		var obj: Object = entry
		for key in ["survivor_name", "name"]:
			var raw: Variant = _property_or_null(obj, key)
			if raw is String and not (raw as String).strip_edges().is_empty():
				return String(raw).strip_edges()
	return ""


func _canonical_ally(raw_name: String) -> String:
	for known in ALLY_ROSTER:
		if known.to_lower() == raw_name.to_lower():
			return known
	return raw_name


func _property_or_null(target: Object, property_name: String) -> Variant:
	if target == null:
		return null
	for info in target.get_property_list():
		if String(info.get("name", "")) == property_name:
			return target.get(property_name)
	return null


# --------------------------------------------------------------------- update

func _update_player(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var direction: float = 0.0
	if Input.is_key_pressed(KEY_W):
		direction += 1.0
	if Input.is_key_pressed(KEY_S):
		direction -= 1.0
	if not is_zero_approx(direction):
		var spd_mult: float = clampf(float(_player.stats.get("move_speed_mult", 1.0)), 0.75, 1.6)
		var next_t: float = clampf(_player.lane_t + direction * PLAYER_MOVE_SPEED * spd_mult * delta,
			PLAYER_T_MIN, PLAYER_T_MAX)
		_player.set_lane_t(next_t)
		_player.position = IsoMath.survivor_point(next_t)
		if _task_strip != null and is_instance_valid(_task_strip):
			_task_strip.mark_done(0)

	_aim_pos = get_global_mouse_position()
	_player.set_aim_pos(_aim_pos)

	var can_fire: bool = (_phase == "wave" or _phase == "breather")
	if not can_fire:
		return
	var manual_fire: bool = not _pointer_over_ui() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if manual_fire:
		_player.set_aim_pos(_aim_pos)
		_player.try_fire(_aim_pos)
		return
	if _auto_aim:
		var crate_target: Node2D = _pick_auto_crate_target()
		if crate_target != null:
			var cpos: Vector2 = crate_target.call("get_center_pos")
			_player.set_aim_pos(cpos)
			_player.try_fire(cpos)
			return
		_player.tick_ai(delta, _zombies)


func _pick_auto_crate_target() -> Node2D:
	if _crates.is_empty():
		return null
	# Don't ignore a zombie chewing right on the barricade.
	for z in _zombies:
		if z != null and is_instance_valid(z) and z.is_alive:
			if IsoMath.dist_to_barricade(z.position) < 95.0:
				return null
	for crate in _crates:
		if crate != null and is_instance_valid(crate) and bool(crate.get("is_alive")):
			if float(crate.get("_drop_alt")) <= 240.0:
				return crate
	return null


func _crate_at(point: Vector2) -> Node2D:
	for crate in _crates:
		if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
			continue
		var cpos: Vector2 = crate.call("get_center_pos")
		if point.distance_to(cpos) <= 44.0:
			return crate
	return null


func _update_allies(delta: float) -> void:
	var dax_node: WtoSurvivor = null
	for ally in _allies:
		if ally == null or not is_instance_valid(ally):
			continue
		ally.tick_ai(delta, _zombies)
		if ally.survivor_name.strip_edges().to_lower() == "dax":
			dax_node = ally
	# Dax active combat role: Field Engineer actively welds +14 HP to damaged barricade every 6.5s
	if dax_node != null and (_phase == "wave" or _phase == "breather"):
		if GameState.barricade_hp < GameState.barricade_max_hp - 1.0:
			_dax_repair_timer -= delta
			if _dax_repair_timer <= 0.0:
				_dax_repair_timer = 6.5
				var heal: float = minf(14.0, GameState.barricade_max_hp - GameState.barricade_hp)
				if heal > 0.5:
					GameState.barricade_hp = minf(GameState.barricade_max_hp, GameState.barricade_hp + heal)
					if _vfx != null and is_instance_valid(_vfx):
						_vfx.spawn_floating_text(dax_node.global_position + Vector2(0.0, -110.0),
							Loc.t("squad.dax.repair_pop", [int(round(heal))]), Color(0.46, 0.94, 0.52))
	if _turret != null and is_instance_valid(_turret):
		_turret.tick_ai(delta, _zombies)
	if _turret_two != null and is_instance_valid(_turret_two):
		_turret_two.tick_ai(delta, _zombies)


func _update_zombies(delta: float) -> void:
	for zombie in _zombies.duplicate():
		if zombie == null or not is_instance_valid(zombie):
			continue
		zombie.tick_zombie(delta)


func _update_hud(delta: float) -> void:
	if _hud == null or not is_instance_valid(_hud):
		return
	_hud_timer -= delta
	var overlay: bool = _overlay_open()
	var spread_px: float = 9.0
	if _player != null and is_instance_valid(_player):
		spread_px += float(_player.stats.get("spread_deg", 2.0)) * 2.4
	_hud.set_crosshair_pos(get_viewport().get_mouse_position(), spread_px,
		_zombie_at(_aim_pos) != null or _crate_at(_aim_pos) != null or _barrel_at(_aim_pos) != null, not overlay and _running)
	if _hud_timer > 0.0:
		return
	_hud_timer = HUD_REFRESH
	_hud.update_state(_build_hud_state())


func _build_hud_state() -> Dictionary:
	var stats: Dictionary = {}
	var weapon_id: String = ""
	var mag: int = 0
	var mag_size: int = 0
	var reserve: int = 0
	var reloading: bool = false
	var reload_progress: float = 0.0
	if _player != null and is_instance_valid(_player):
		stats = _player.stats
		weapon_id = _player.weapon_id
		mag = _player.mag
		mag_size = int(stats.get("mag_size", mag))
		reserve = _player.reserve
		reloading = _player.is_reloading
		reload_progress = _player.get_reload_progress()

	var hp: float = float(GameState.barricade_hp)
	var hp_max: float = maxf(1.0, float(GameState.barricade_max_hp))
	var remaining: int = _spawn_left + _wave_alive
	var wave_total: int = maxi(1, _wave_total)
	var wave_progress: float = clampf(1.0 - float(remaining) / float(wave_total), 0.0, 1.0)

	var boss_alive_bar: bool = false
	var boss_name_bar: String = ""
	var boss_hp_bar: float = 0.0
	var boss_max_hp_bar: float = 1.0
	var boss_phase_bar: int = 1
	for z in _zombies:
		if z != null and is_instance_valid(z) and z.is_alive and z.is_boss:
			boss_alive_bar = true
			boss_name_bar = Loc.t("zombie.%s.name" % z.zombie_type)
			boss_hp_bar = z.hp
			boss_max_hp_bar = maxf(1.0, z.max_hp)
			boss_phase_bar = z.boss_phase
			break

	return {
		"day": _day,
		"scrap": int(GameState.scrap),
		"kills": _kills,
		"headshots": _headshots,
		"remaining": remaining,
		"total_wave": wave_total,
		"wave": _wave_index,
		"wave_count": maxi(1, _wave_sizes.size()),
		"wave_total": wave_total,
		"wave_progress": wave_progress,
		"barricade_hp": hp,
		"barricade_max_hp": hp_max,
		"weapon_name": String(stats.get("name", "")),
		"weapon_id": weapon_id,
		"mag": mag,
		"mag_size": mag_size,
		"reserve": reserve,
		"reloading": reloading,
		"reload_progress": reload_progress,
		"active_slot": clampi(int(GameState.active_slot), 0, 1),
		"slots": GameState.equipped_slots.duplicate(),
		"auto_aim": _auto_aim,
		"allies_count": _allies.size(),
		"turret_active": _turret != null and is_instance_valid(_turret),
		"combo_count": _hs_combo,
		"combo_mult": _combo_scrap_mult(),
		"combo_ratio": clampf(_hs_combo_timer / COMBO_WINDOW, 0.0, 1.0),
		"grenade_count": GameState.get_throwable_count("grenade"),
		"molotov_count": GameState.get_throwable_count("molotov"),
		"grenade_cd": _grenade_cd,
		"molotov_cd": _molotov_cd,
		"grenade_cd_max": float((GameData.THROWABLES.get("grenade", {}) as Dictionary).get("cooldown", 3.5)),
		"molotov_cd_max": float((GameData.THROWABLES.get("molotov", {}) as Dictionary).get("cooldown", 4.5)),
		"boss_alive": boss_alive_bar,
		"boss_name": boss_name_bar,
		"boss_hp": boss_hp_bar,
		"boss_max_hp": boss_max_hp_bar,
		"boss_phase": boss_phase_bar,
	}


# --------------------------------------------------------------------- waves

func _tick_intro(delta: float) -> void:
	_intro_timer -= delta
	if _intro_timer <= 0.0:
		_start_wave(1)


func _start_wave(index: int) -> void:
	if _wave_sizes.is_empty():
		_wave_sizes = GameData.get_wave_sizes(24)
	_wave_index = clampi(index, 1, _wave_sizes.size())
	_wave_total = maxi(1, _wave_sizes[_wave_index - 1])
	_wave_spawned = 0
	_spawn_left = _wave_total
	_spawn_timer = 0.45
	_boss_spawned = false
	_crate_spawned_wave = false
	_phase = "wave"

	var boss_here: bool = _boss_wave > 0 and _wave_index == _boss_wave
	var color: Color = CRIMSON if boss_here else GOLD
	_hud.show_wave_banner(Loc.t("wto.wave_of", [_wave_index, _wave_sizes.size()]),
		Loc.t("wto.remaining", [_wave_total]), color)


func _tick_wave(delta: float) -> void:
	if _spawn_left > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_zombie(_pick_type())
			_spawn_left -= 1
			_wave_spawned += 1
			_spawn_timer = _spawn_interval * randf_range(0.70, 1.20)
	if not _crate_spawned_wave and _wave_spawned >= maxi(2, _wave_total / 2):
		_crate_spawned_wave = true
		spawn_supply_crate()
	if _boss_wave > 0 and _wave_index == _boss_wave and not _boss_spawned \
			and (_wave_spawned >= 2 or _spawn_left <= 0):
		_spawn_boss()
	if _spawn_left <= 0 and _wave_alive <= 0:
		_finish_wave()


func _finish_wave() -> void:
	if _wave_index >= _wave_sizes.size():
		_phase = "ending"
		_end_timer = 1.4
		_hud.show_wave_banner(Loc.t("wto.day_survived", [_day]),
			Loc.t("hud.night_held_sub", [_kills, _headshots, _scrap_earned]), GOLD)
		return
	_phase = "breather"
	_breather_timer = 3.0
	_hud.show_wave_banner(Loc.t("wto.wave_clear"),
		Loc.t("wto.wave_of", [_wave_index, _wave_sizes.size()]), GOLD)


func _tick_breather(delta: float) -> void:
	_breather_timer -= delta
	if _breather_timer <= 0.0:
		_start_wave(_wave_index + 1)


func _tick_ending(delta: float) -> void:
	_end_timer -= delta
	if _end_timer > 0.0:
		return
	_running = false
	_phase = "summary"
	if _hud != null and is_instance_valid(_hud):
		_hud.set_crosshair_pos(Vector2.ZERO, 9.0, false, false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_open_night_summary()


func _open_night_summary() -> void:
	if _summary_panel != null and is_instance_valid(_summary_panel):
		return
	_stop_battle_music()
	var flawless_bonus: int = 0
	if not _barricade_took_damage and GameState.barricade_hp >= GameState.barricade_max_hp - 0.5:
		flawless_bonus = 18 + _day * 6
		_scrap_earned += flawless_bonus
		GameState.add_scrap(flawless_bonus, false)
		GameState.flawless_nights += 1
	GameState.check_achievements()
	var ratio: float = clampf(float(GameState.barricade_hp) / maxf(1.0, float(GameState.barricade_max_hp)), 0.0, 1.0)
	var summary := WtoBattleExtras.NightSummaryOverlay.new()
	summary.name = "NightSummaryOverlay"
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		_overlay_layer.add_child(summary)
	else:
		add_child(summary)
	summary.setup({
		"day": _day,
		"kills": _kills,
		"headshots": _headshots,
		"barricade_ratio": ratio,
		"crates_opened": _crates_opened,
		"scrap_earned": _scrap_earned,
		"flawless_bonus": flawless_bonus,
	})
	summary.confirmed.connect(_on_summary_confirmed)
	_summary_panel = summary


func _on_summary_confirmed() -> void:
	if _summary_panel != null and is_instance_valid(_summary_panel):
		_summary_panel.queue_free()
	_summary_panel = null
	_phase = "done"
	night_survived.emit(_kills, _headshots, _scrap_earned)


func _pick_type() -> String:
	var total: float = 0.0
	for key in _spawn_weights.keys():
		total += float(_spawn_weights[key])
	if total <= 0.0:
		return "walker"
	var roll: float = randf() * total
	for key in _spawn_weights.keys():
		roll -= float(_spawn_weights[key])
		if roll <= 0.0:
			return String(key)
	return "walker"


func _next_lane_t() -> float:
	if _lane_deck.is_empty():
		_lane_deck = [0, 1, 2, 3, 4, 5]
		_lane_deck.shuffle()
	var band: int = _lane_deck.pop_back()
	var lo: float = 0.06 + float(band) * (0.88 / 6.0)
	var hi: float = lo + (0.88 / 6.0)
	return randf_range(lo, hi)


func _spawn_zombie(zombie_type: String) -> void:
	var lane_t: float = _next_lane_t()
	var target_t: float = clampf(lane_t + randf_range(-0.16, 0.16), 0.08, 0.92)
	var zombie := WtoZombie.new()
	zombie.name = "Zombie_%s_%d" % [zombie_type, _zombies.size()]
	zombie.position = IsoMath.spawn_point(lane_t)
	_world.add_child(zombie)
	zombie.setup(zombie_type, lane_t, target_t, _hp_scale * _diff_hp_mult, _diff_speed_mult * _event_speed_mult, _diff_dmg_mult)
	if _elite_chance > 0.0 and randf() < _elite_chance:
		zombie.make_elite()
	zombie.died.connect(_on_zombie_died)
	zombie.attacked.connect(_on_zombie_attacked)
	zombie.spit_fired.connect(_on_zombie_spit)
	zombie.exploded.connect(_on_zombie_exploded)
	zombie.howled.connect(_on_zombie_howled)
	zombie.shield_deflected.connect(_on_shield_deflected)
	_zombies.append(zombie)
	_wave_alive += 1
	_request_intel(zombie_type)


func _on_zombie_howled(howler: WtoZombie, world_pos: Vector2, radius: float, speed_mult: float, duration: float) -> void:
	if not _running:
		return
	_play_sfx("brute_roar")
	_shake(0.16)
	var buffed: int = 0
	for z in _zombies:
		if z == null or not is_instance_valid(z) or not z.is_alive or z == howler:
			continue
		if z.position.distance_to(world_pos) <= radius:
			z.apply_haste(speed_mult, duration)
			buffed += 1
	if _vfx != null and is_instance_valid(_vfx) and howler != null and is_instance_valid(howler):
		_vfx.spawn_floating_text(howler.get_head_pos() + Vector2(0.0, -24.0),
			Loc.t("zombie.howl_pop"), Color(1.0, 0.42, 0.16))


func _on_shield_deflected(hit_pos: Vector2) -> void:
	if _shield_pop_cd > 0.0:
		return
	_shield_pop_cd = 0.55
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_floating_text(hit_pos + Vector2(0.0, -28.0),
			Loc.t("zombie.shield_pop"), Color(0.82, 0.88, 0.96))


func _spawn_boss() -> void:
	_boss_spawned = true
	var btype: String = _boss_type if GameData.ZOMBIES.has(_boss_type) else "boss"
	var lane_t: float = randf_range(0.28, 0.72)
	var target_t: float = clampf(lane_t + randf_range(-0.08, 0.08), 0.15, 0.85)
	var boss := WtoZombie.new()
	boss.name = "GateBoss_" + btype
	boss.position = IsoMath.spawn_point(lane_t)
	_world.add_child(boss)
	boss.setup(btype, lane_t, target_t, maxf(1.0, _hp_scale * 0.85) * _diff_hp_mult, _diff_speed_mult, _diff_dmg_mult)
	boss.died.connect(_on_zombie_died)
	boss.attacked.connect(_on_zombie_attacked)
	boss.spit_fired.connect(_on_zombie_spit)
	boss.exploded.connect(_on_zombie_exploded)
	boss.boss_enraged.connect(_on_boss_enraged)
	boss.boss_special.connect(_on_boss_special)
	_zombies.append(boss)
	_wave_alive += 1

	_shake(0.45)
	_hud.show_boss_banner(Loc.t("zombie.%s.name" % btype))
	_play_sfx("brute_roar")
	_set_battle_music(true)
	_request_intel(btype)


func _on_boss_enraged(boss: WtoZombie) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	_shake(0.42)
	_play_sfx("wave_horn")
	if _hud != null and is_instance_valid(_hud):
		_hud.show_wave_banner(Loc.t("boss.phase2.title"), Loc.t("boss.phase2.sub"), CRIMSON)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_explosion(boss.get_body_pos(), 95.0)
		_vfx.spawn_floating_text(boss.get_head_pos() + Vector2(0.0, -30.0),
			Loc.t("boss.phase2.pop"), Color(1.0, 0.34, 0.14))


func _on_boss_special(boss: WtoZombie, special_kind: String) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_alive or not _running:
		return
	_shake(0.32)
	_play_sfx("brute_roar")
	if special_kind == "acid_rain":
		if _vfx != null and is_instance_valid(_vfx):
			_vfx.spawn_floating_text(boss.get_head_pos() + Vector2(0.0, -28.0),
				Loc.t("boss.special.acid"), Color(0.54, 0.98, 0.32))
		for s in 4:
			var t_bar: float = clampf(0.16 + float(s) * 0.22 + randf_range(-0.04, 0.04), 0.10, 0.90)
			_on_zombie_spit(boss.get_head_pos(), IsoMath.barricade_point(t_bar) + Vector2(0.0, -24.0), 10.0)
		for _i in 2:
			_spawn_bonus_escort("spitter", clampf(boss.lane_t + randf_range(-0.22, 0.22), 0.10, 0.90))
	else:
		if _vfx != null and is_instance_valid(_vfx):
			_vfx.spawn_explosion(boss.position, 110.0)
			_vfx.spawn_floating_text(boss.get_head_pos() + Vector2(0.0, -28.0),
				Loc.t("boss.special.slam"), Color(1.0, 0.56, 0.18))
		for _i in 3:
			_spawn_bonus_escort("runner", clampf(boss.lane_t + randf_range(-0.24, 0.24), 0.10, 0.90))


func _spawn_bonus_escort(ztype: String, lane_t: float) -> void:
	if _world == null or not is_instance_valid(_world):
		return
	var z := WtoZombie.new()
	z.name = "BossEscort_%s_%d" % [ztype, _zombies.size()]
	z.position = IsoMath.spawn_point(lane_t)
	_world.add_child(z)
	z.setup(ztype, lane_t, clampf(lane_t + randf_range(-0.08, 0.08), 0.10, 0.90),
		maxf(0.85, _hp_scale * 0.72) * _diff_hp_mult, _diff_speed_mult * 1.06, _diff_dmg_mult)
	z.died.connect(_on_zombie_died)
	z.attacked.connect(_on_zombie_attacked)
	z.spit_fired.connect(_on_zombie_spit)
	z.exploded.connect(_on_zombie_exploded)
	_zombies.append(z)
	_wave_alive += 1


func _deploy_traps() -> void:
	if _world == null or not is_instance_valid(_world):
		return
	var mines: int = GameState.get_trap_count("landmine")
	for i in mines:
		var lane_t: float = (float(i) + 0.5) / float(maxi(1, mines))
		lane_t = lerpf(0.14, 0.86, lane_t)
		var pos: Vector2 = IsoMath.barricade_point(lane_t).lerp(IsoMath.spawn_point(lane_t), 0.24)
		var trap := WtoBattleExtras.FieldTrap.new()
		trap.name = "Landmine_%d" % i
		_world.add_child(trap)
		trap.setup(pos, "landmine")
		trap.triggered.connect(_on_trap_triggered)
		_traps.append(trap)

	var spikes: int = GameState.get_trap_count("spike_strip")
	for i in spikes:
		var lane_t: float = (float(i) + 0.5) / float(maxi(1, spikes))
		lane_t = lerpf(0.18, 0.82, lane_t)
		var pos: Vector2 = IsoMath.barricade_point(lane_t).lerp(IsoMath.spawn_point(lane_t), 0.38)
		var trap := WtoBattleExtras.FieldTrap.new()
		trap.name = "SpikeStrip_%d" % i
		_world.add_child(trap)
		trap.setup(pos, "spike_strip")
		trap.triggered.connect(_on_trap_triggered)
		_traps.append(trap)


func _update_traps(delta: float) -> void:
	for trap in _traps.duplicate():
		if trap == null or not is_instance_valid(trap):
			_traps.erase(trap)
			continue
		if trap.has_method("tick_trap"):
			trap.call("tick_trap", delta, _zombies)


func _on_trap_triggered(trap: Node2D, world_pos: Vector2, trap_type: String) -> void:
	if trap_type == "landmine":
		_traps.erase(trap)
		GameState.consume_trap("landmine")
		var info: Dictionary = GameData.TRAPS.get("landmine", {})
		_apply_splash(world_pos, float(info.get("radius", 138.0)), float(info.get("damage", 135.0)))
	else:
		if _vfx != null and is_instance_valid(_vfx):
			_vfx.spawn_blood(world_pos, Vector2.UP, false)


func _deploy_barrels() -> void:
	if _world == null or not is_instance_valid(_world):
		return
	var count: int = 2 if _day <= 2 else 3
	var presets: Array[Vector2] = [
		Vector2(0.24, 0.44),
		Vector2(0.68, 0.34),
		Vector2(0.48, 0.62),
	]
	for i in count:
		var spec: Vector2 = presets[i % presets.size()]
		var lane_t: float = clampf(spec.x + randf_range(-0.04, 0.04), 0.16, 0.84)
		var depth_u: float = clampf(spec.y + randf_range(-0.04, 0.04), 0.26, 0.68)
		var pos: Vector2 = IsoMath.barricade_point(lane_t).lerp(IsoMath.spawn_point(lane_t), depth_u)
		var barrel := WtoBattleExtras.ExplosiveBarrel.new()
		barrel.name = "ExplosiveBarrel_%d" % i
		_world.add_child(barrel)
		barrel.setup(pos)
		barrel.exploded.connect(_on_barrel_exploded)
		_barrels.append(barrel)


func _update_barrels(delta: float) -> void:
	for barrel in _barrels.duplicate():
		if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
			_barrels.erase(barrel)
			continue
		if barrel.has_method("tick_barrel"):
			barrel.call("tick_barrel", delta, _zombies)


func _barrel_at(point: Vector2) -> Node2D:
	for barrel in _barrels:
		if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
			continue
		var cpos: Vector2 = barrel.call("get_center_pos")
		if point.distance_to(cpos) <= 44.0:
			return barrel
	return null


func _on_barrel_exploded(barrel: Node2D, world_pos: Vector2) -> void:
	_barrels.erase(barrel)
	_play_sfx("rpg_boom")
	_apply_splash(world_pos, WtoBattleExtras.ExplosiveBarrel.BLAST_RADIUS,
		WtoBattleExtras.ExplosiveBarrel.BLAST_DAMAGE, 78.0, 0.45)
	_shake(0.38)
	_spawn_fire_pool(world_pos + Vector2(0.0, 22.0), 96.0, 4.5, 34.0, 20.0, 2.8, 0.84)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_floating_text(world_pos + Vector2(0.0, -34.0), Loc.t("tactical.barrel_boom"), Color(1.0, 0.56, 0.16))
	# Dramatic chain reaction on nearby barrels
	for other in _barrels.duplicate():
		if other == null or not is_instance_valid(other) or not bool(other.get("is_alive")):
			continue
		var opos: Vector2 = other.call("get_center_pos")
		if world_pos.distance_to(opos) <= WtoBattleExtras.ExplosiveBarrel.BLAST_RADIUS + 42.0:
			other.call("trigger_delayed_blast", 0.16)


func try_throw(kind: String) -> bool:
	if not _running or (_phase != "wave" and _phase != "breather"):
		return false
	if not GameData.THROWABLES.has(kind):
		return false
	var cd_left: float = _grenade_cd if kind == "grenade" else _molotov_cd
	if cd_left > 0.0:
		return false
	if GameState.get_throwable_count(kind) <= 0:
		_play_sfx("dry_fire")
		return false
	if not GameState.consume_throwable(kind):
		return false

	var info: Dictionary = GameData.THROWABLES[kind]
	var cooldown: float = float(info.get("cooldown", 3.5))
	if kind == "grenade":
		_grenade_cd = cooldown
	else:
		_molotov_cd = cooldown

	var origin: Vector2 = _player.get_muzzle_pos() if (_player != null and is_instance_valid(_player)) else IsoMath.survivor_point(PLAYER_T) + Vector2(20.0, -72.0)
	var target: Vector2 = _pick_throw_target()
	var radius: float = float(info.get("radius", info.get("pool_radius", 140.0)))
	var proj := WtoBattleExtras.ThrownProjectile.new()
	proj.name = "Thrown_%s_%d" % [kind, _throwables.size()]
	var parent_node: Node = _vfx_layer if (_vfx_layer != null and is_instance_valid(_vfx_layer)) else self
	parent_node.add_child(proj)
	proj.setup(origin, target, kind, radius)
	proj.detonated.connect(_on_throwable_detonated)
	_throwables.append(proj)
	_play_sfx("melee")
	return true


func _pick_throw_target() -> Vector2:
	if not _auto_aim:
		var aim_clamped: Vector2 = IsoMath.clamp_to_slab(_aim_pos)
		if IsoMath.dist_to_barricade(aim_clamped) < 35.0:
			aim_clamped = IsoMath.barricade_point(0.50).lerp(IsoMath.spawn_point(0.50), 0.35)
		return aim_clamped
	# Smart cluster target for Auto-Aim: aim where the densest zombie group is
	var best_pos: Vector2 = IsoMath.barricade_point(0.50).lerp(IsoMath.spawn_point(0.50), 0.34)
	var best_score: float = -1.0
	for z in _zombies:
		if z == null or not is_instance_valid(z) or not z.is_alive:
			continue
		var score: float = 1.5 if (z.is_boss or z.is_elite) else 1.0
		for other in _zombies:
			if other == null or not is_instance_valid(other) or not other.is_alive or other == z:
				continue
			if z.position.distance_squared_to(other.position) <= 175.0 * 175.0:
				score += 1.0
		# Slight bonus for clusters near the barricade
		var dist_bar: float = IsoMath.dist_to_barricade(z.position)
		score += clampf(1.0 - dist_bar / 900.0, 0.0, 0.8)
		if score > best_score:
			best_score = score
			best_pos = z.position
	return best_pos


func _on_throwable_detonated(proj: Node2D, pos: Vector2, kind: String) -> void:
	_throwables.erase(proj)
	var info: Dictionary = GameData.THROWABLES.get(kind, {})
	if kind == "molotov":
		_play_sfx("flamethrower")
		_shake(0.18)
		var pool_r: float = float(info.get("pool_radius", 116.0))
		var pool_dur: float = float(info.get("pool_duration", 6.0))
		var pool_dps: float = float(info.get("pool_dps", 44.0))
		var burn_dps: float = float(info.get("burn_dps", 22.0))
		var burn_dur: float = float(info.get("burn_duration", 3.2))
		var slow_m: float = float(info.get("slow_mult", 0.78))
		var impact_dmg: float = float(info.get("impact_damage", 32.0))
		_spawn_fire_pool(pos, pool_r, pool_dur, pool_dps, burn_dps, burn_dur, slow_m)
		for z in _zombies.duplicate():
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			if pos.distance_to(z.position) <= pool_r + float(z.hit_radius):
				z.take_damage(impact_dmg, false, 14.0, false, 0.5)
				z.apply_burn(burn_dps, burn_dur)
				GameState.record_combat_stat(impact_dmg)
				if _vfx != null and is_instance_valid(_vfx):
					_vfx.spawn_damage_number(z.get_body_pos(), int(round(impact_dmg)), false, false)
		for barrel in _barrels.duplicate():
			if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
				continue
			if pos.distance_to(barrel.position) <= pool_r + 30.0:
				barrel.call("trigger_delayed_blast", 0.14)
	else:
		var dmg: float = float(info.get("damage", 185.0)) * _mod_float("damage_mult", 1.0)
		var radius: float = float(info.get("radius", 170.0))
		var kb: float = float(info.get("knockback", 68.0))
		var stun_d: float = float(info.get("stun_duration", 0.55))
		_play_sfx("rpg_boom")
		_apply_splash(pos, radius, dmg, kb, stun_d)


func _spawn_fire_pool(world_pos: Vector2, radius: float, duration: float, dps: float,
		burn_dps: float = 20.0, burn_dur: float = 3.0, slow_mult: float = 0.82) -> void:
	if _world == null or not is_instance_valid(_world):
		return
	# Cap active ground fire pools for smooth WebGL performance
	while _fire_pools.size() >= 6:
		var oldest: Node2D = _fire_pools.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()
	var pool := WtoBattleExtras.FirePool.new()
	pool.name = "FirePool_%d" % _fire_pools.size()
	_world.add_child(pool)
	pool.setup(world_pos, radius, duration, dps, burn_dps, burn_dur, slow_mult)
	_fire_pools.append(pool)


func _on_fire_pool_damage(pos: Vector2, dmg: float) -> void:
	GameState.record_combat_stat(dmg)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_damage_number(pos, int(round(dmg)), false, false)


func _on_hud_throwable_requested(kind: String) -> void:
	try_throw(kind)


func spawn_supply_crate(preferred_pos: Vector2 = Vector2.ZERO) -> Node2D:
	if _world == null or not is_instance_valid(_world):
		return null
	var pos: Vector2 = preferred_pos
	if pos == Vector2.ZERO:
		var lane_t: float = randf_range(0.18, 0.82)
		var bar_p: Vector2 = IsoMath.barricade_point(lane_t)
		var sp_p: Vector2 = IsoMath.spawn_point(lane_t)
		pos = bar_p.lerp(sp_p, randf_range(0.32, 0.64))
	var kinds: Array[String] = ["scrap", "ammo", "repair"]
	var pick: String = kinds[randi() % kinds.size()]
	if pick == "repair" and GameState.barricade_hp >= GameState.barricade_max_hp - 10.0:
		pick = "scrap"
	var crate := WtoBattleExtras.SupplyCrate.new()
	crate.name = "SupplyCrate_%d" % _crates.size()
	_world.add_child(crate)
	crate.setup(pos, pick)
	crate.broken.connect(_on_crate_broken)
	_crates.append(crate)
	return crate


func _update_crates(delta: float) -> void:
	for crate in _crates.duplicate():
		if crate == null or not is_instance_valid(crate):
			_crates.erase(crate)
			continue
		if crate.has_method("tick_crate"):
			crate.call("tick_crate", delta)


func _on_crate_broken(crate: Node2D, world_pos: Vector2, reward_kind: String) -> void:
	_crates.erase(crate)
	_crates_opened += 1
	GameState.total_crates_opened += 1
	GameState.check_achievements()
	_play_sfx("crate_open")
	_shake(0.10)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_barricade_splinters(world_pos)
	match reward_kind:
		"ammo":
			var wid: String = _player.weapon_id if (_player != null and is_instance_valid(_player)) else GameState.get_active_weapon_id()
			var amount: int = maxi(12, GameState.get_ammo_pack_amount(wid))
			if _player != null and is_instance_valid(_player):
				_player.reserve += amount
				GameState.weapon_reserve[wid] = _player.reserve
			if _vfx != null and is_instance_valid(_vfx):
				_vfx.spawn_floating_text(world_pos, Loc.t("crate.ammo", [amount]), Color(0.56, 0.88, 1.0))
		"repair":
			var heal: float = minf(65.0, maxf(0.0, GameState.barricade_max_hp - GameState.barricade_hp))
			GameState.barricade_hp = minf(GameState.barricade_max_hp, GameState.barricade_hp + heal)
			if _vfx != null and is_instance_valid(_vfx):
				_vfx.spawn_floating_text(world_pos, Loc.t("crate.repair", [int(round(heal))]), Color(0.48, 0.94, 0.48))
		_:
			var bonus_scrap: int = 20 + _day * 3
			_scrap_earned += bonus_scrap
			GameState.add_scrap(bonus_scrap)
			if _vfx != null and is_instance_valid(_vfx):
				_vfx.spawn_floating_text(world_pos, Loc.t("crate.scrap", [bonus_scrap]), GOLD)
				_vfx.spawn_scrap_pickup(world_pos, bonus_scrap, Callable(self, "_popup_scrap_visual").bind(bonus_scrap))


func _update_visual_extras() -> void:
	var hp_ratio: float = clampf(float(GameState.barricade_hp) / maxf(1.0, float(GameState.barricade_max_hp)), 0.0, 1.0)
	if _barricade_visual != null and is_instance_valid(_barricade_visual):
		_barricade_visual.set_barricade_state(int(GameState.barricade_tier), hp_ratio)
	var boss_alive: bool = false
	for z in _zombies:
		if z != null and is_instance_valid(z) and z.is_alive and z.is_boss:
			boss_alive = true
			break
	if _atmosphere != null and is_instance_valid(_atmosphere):
		_atmosphere.set_combat_mood(boss_alive, hp_ratio)
	_update_laser_beams()


func _update_laser_beams() -> void:
	if _laser_layer == null or not is_instance_valid(_laser_layer):
		return
	var beams: Array[Dictionary] = []
	var can_show: bool = _running and (_phase == "wave" or _phase == "breather") and not _overlay_open()
	if not can_show:
		_laser_layer.set_beams(beams)
		return

	var shooters: Array[WtoSurvivor] = []
	if _player != null and is_instance_valid(_player):
		shooters.append(_player)
	for ally in _allies:
		if ally != null and is_instance_valid(ally):
			shooters.append(ally)

	for s in shooters:
		if not s.has_laser_sight() or s.is_reloading:
			continue
		var origin: Vector2 = s.get_laser_origin()
		var dir: Vector2
		if s == _player and not _auto_aim:
			var to_mouse: Vector2 = _aim_pos - origin
			dir = to_mouse.normalized() if to_mouse.length_squared() > 16.0 else s.get_laser_dir()
		else:
			dir = s.get_laser_dir()
		if dir.length_squared() < 0.0001:
			continue
		var best_dist: float = 1350.0
		var end_pt: Vector2 = origin + dir * best_dist
		var hit_any: bool = false
		for crate in _crates:
			if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
				continue
			var cres: Dictionary = crate.call("check_ray_hit", origin, dir, best_dist)
			if bool(cres.get("hit", false)):
				var cpos: Vector2 = cres.get("pos", crate.global_position)
				var d: float = origin.distance_to(cpos)
				if d < best_dist:
					best_dist = d
					end_pt = cpos
					hit_any = true
		for z in _zombies:
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			var zres: Dictionary = z.check_ray_hit(origin, dir, best_dist, 2.0)
			if bool(zres.get("hit", false)):
				var zdist: float = float(zres.get("dist", best_dist))
				if zdist < best_dist:
					best_dist = zdist
					end_pt = zres.get("pos", z.get_body_pos())
					hit_any = true
		beams.append({"origin": origin, "end": end_pt, "hit": hit_any})
	_laser_layer.set_beams(beams)


func _on_thunder_triggered() -> void:
	_play_sfx("thunder")


# --------------------------------------------------------------------- combat

func _on_survivor_fired(shooter: Node2D, weapon_id: String, muzzle_pos: Vector2,
		target_pos: Vector2, stats: Dictionary) -> void:
	if not _running or (_phase != "wave" and _phase != "breather"):
		return
	if shooter == null or not is_instance_valid(shooter):
		return

	var damage: float = float(stats.get("damage", 10.0))
	damage *= _mod_float("damage_mult", 1.0)
	var is_turret_shooter: bool = (_turret != null and is_instance_valid(_turret) and shooter == _turret) \
		or (_turret_two != null and is_instance_valid(_turret_two) and shooter == _turret_two)
	if is_turret_shooter:
		damage *= _mod_float("turret_fire_mult", 1.0)
	var pellets: int = maxi(1, int(stats.get("pellets", 1)))
	var spread_deg: float = float(stats.get("spread_deg", 2.0))
	var pierce: int = maxi(1, int(stats.get("pierce", 1)))
	var blast: float = float(stats.get("blast_radius", 0.0))
	var headshot_mult: float = float(stats.get("headshot_mult", 2.0))
	var knockback: float = float(stats.get("knockback", 8.0))
	var armor_pierce: float = float(stats.get("armor_pierce", 0.0))
	var close_range: float = float(stats.get("close_range", 0.0))
	var close_kb_mult: float = float(stats.get("close_knockback_mult", 1.0))
	var stagger_dur: float = float(stats.get("stagger_duration", 0.0))
	var elite_bonus_mult: float = 1.0
	var is_player_manual: bool = (shooter == _player and not _auto_aim)
	if shooter is WtoSurvivor and (shooter as WtoSurvivor).role == "ally":
		var aname: String = (shooter as WtoSurvivor).survivor_name.strip_edges().to_lower()
		if aname == "dax":
			# Dax (Field Engineer / Breacher): +45% knockback & close-range crowd control stagger
			knockback *= 1.45
			close_range = maxf(close_range, 360.0)
			stagger_dur = maxf(stagger_dur, 0.22)
		elif aname == "mia":
			# Mia (Elite & Spitter Hunter): 45% armor pierce + 35% bonus vs Spitter/Elite/Boss
			armor_pierce = maxf(armor_pierce, 0.45)
			elite_bonus_mult = 1.35
	var burn_dps: float = float(stats.get("burn_dps", 0.0))
	var burn_dur: float = float(stats.get("burn_duration", 0.0))
	var max_range: float = float(stats.get("max_range", MAX_SHOT_DISTANCE))
	var sfx: String = String(stats.get("sfx", weapon_id))
	var is_flame: bool = (weapon_id == "flamethrower")
	var tracer_color: Color = Color(1.0, 0.90, 0.55)
	if weapon_id == "rpg":
		tracer_color = Color(1.0, 0.62, 0.28)
	elif weapon_id == "sniper":
		tracer_color = Color(1.0, 0.96, 0.78)
	elif is_flame:
		tracer_color = Color(1.0, 0.48, 0.14, 0.45)
	elif weapon_id == "smg" or weapon_id == "assault_rifle":
		tracer_color = Color(1.0, 0.86, 0.62)

	var origin: Vector2 = muzzle_pos
	var base_dir: Vector2 = (target_pos - origin).normalized()
	if base_dir.length_squared() < 0.0001:
		base_dir = IsoMath.fire_dir()

	_play_sfx(sfx)
	var has_flash_hider: bool = bool(stats.get("has_flash_hider", false))

	# RPG launches a physical flying rocket that detonates ONLY on actual impact!
	if weapon_id == "rpg":
		_vfx.spawn_muzzle_flash(origin, base_dir, 1.45)
		_shake(0.22)
		var rocket := WtoBattleExtras.RocketProjectile.new()
		rocket.name = "Rocket_%d" % _rockets.size()
		if _vfx_layer != null and is_instance_valid(_vfx_layer):
			_vfx_layer.add_child(rocket)
		else:
			add_child(rocket)
		rocket.setup(origin, target_pos, damage, maxf(110.0, blast))
		rocket.detonated.connect(_on_rocket_detonated)
		_rockets.append(rocket)
		return

	# Flamethrower fires real billowing flame clouds whose collision matches the visible fire!
	if is_flame:
		_vfx.spawn_muzzle_flash(origin, base_dir, 0.48)
		_shake(0.03)
		var flame_parent: Node = _vfx_layer if (_vfx_layer != null and is_instance_valid(_vfx_layer)) else self
		for _p in pellets:
			var fdir: Vector2 = _spread_dir(base_dir, spread_deg * 0.55)
			var packet := WtoBattleExtras.FlamePacket.new()
			flame_parent.add_child(packet)
			packet.setup(origin + fdir * 8.0, fdir, damage, burn_dps, burn_dur, max_range)
			_flames.append(packet)
		return

	if not has_flash_hider:
		_vfx.spawn_muzzle_flash(origin, base_dir, 1.35 if weapon_id == "sniper" else 1.0)
	_vfx.spawn_shell_casing(origin)
	_shake(0.16 if weapon_id == "sniper" else (0.12 if weapon_id == "shotgun" else 0.06))

	var tracer_width: float = 3.8 if weapon_id == "sniper" else (1.4 if pellets > 1 else 2.4)
	for pellet in pellets:
		var dir: Vector2 = _spread_dir(base_dir, spread_deg * 0.5)
		_resolve_shot(origin, dir, damage, pierce, blast, headshot_mult, knockback,
			tracer_color, tracer_width, max_range, burn_dps, burn_dur, true,
			armor_pierce, close_range, close_kb_mult, stagger_dur, is_player_manual, weapon_id, elite_bonus_mult)


func _update_projectiles(delta: float) -> void:
	for rocket in _rockets.duplicate():
		if rocket == null or not is_instance_valid(rocket) or not bool(rocket.get("is_active")):
			_rockets.erase(rocket)
			continue
		rocket.call("tick_projectile", delta, _zombies, _crates)
		if not is_instance_valid(rocket) or not bool(rocket.get("is_active")):
			_rockets.erase(rocket)

	var hit_cb := Callable(self, "_on_flame_hit")
	for flame in _flames.duplicate():
		if flame == null or not is_instance_valid(flame) or not bool(flame.get("is_active")):
			_flames.erase(flame)
			continue
		var last_pos: Vector2 = flame.position
		flame.call("tick_flame", delta, _zombies, _crates, hit_cb)
		if not is_instance_valid(flame) or not bool(flame.get("is_active")):
			_flames.erase(flame)
			if _flame_pool_cd <= 0.0 and IsoMath.dist_to_barricade(last_pos) > 10.0:
				var fdata: Dictionary = GameData.WEAPONS.get("flamethrower", {})
				_flame_pool_cd = 0.50
				_spawn_fire_pool(IsoMath.clamp_to_slab(last_pos + Vector2(0.0, 26.0)),
					float(fdata.get("ground_fire_radius", 58.0)),
					float(fdata.get("ground_fire_duration", 3.2)),
					float(fdata.get("ground_fire_dps", 26.0)),
					float(fdata.get("burn_dps", 24.0)),
					float(fdata.get("burn_duration", 3.4)), 0.90)

	for th in _throwables.duplicate():
		if th == null or not is_instance_valid(th) or not bool(th.get("is_active")):
			_throwables.erase(th)
			continue
		th.call("tick_thrown", delta)
		if not is_instance_valid(th) or not bool(th.get("is_active")):
			_throwables.erase(th)

	var pool_cb := Callable(self, "_on_fire_pool_damage")
	for pool in _fire_pools.duplicate():
		if pool == null or not is_instance_valid(pool) or not bool(pool.get("is_active")):
			_fire_pools.erase(pool)
			continue
		pool.call("tick_pool", delta, _zombies, _barrels, pool_cb)
		if not is_instance_valid(pool) or not bool(pool.get("is_active")):
			_fire_pools.erase(pool)


func _on_rocket_detonated(rocket: Node2D, pos: Vector2, radius: float, damage: float, direct_target: Node2D) -> void:
	_rockets.erase(rocket)
	if direct_target != null and is_instance_valid(direct_target):
		if direct_target is WtoZombie:
			var z: WtoZombie = direct_target as WtoZombie
			if z.is_alive:
				var direct_bonus: float = damage * 0.35
				var crit: bool = randf() < _crit_chance()
				if crit:
					direct_bonus *= _crit_mult()
				z.take_damage(direct_bonus, false, 55.0, crit)
				GameState.record_combat_stat(direct_bonus)
				if _vfx != null and is_instance_valid(_vfx):
					_vfx.spawn_damage_number(pos, int(round(direct_bonus)), crit, false)
					_vfx.spawn_blood(pos, Vector2.UP, true)
		elif direct_target.has_method("take_damage"):
			direct_target.call("take_damage", damage)

	for crate in _crates.duplicate():
		if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
			continue
		if crate == direct_target:
			continue
		var cpos: Vector2 = crate.call("get_center_pos")
		if pos.distance_to(cpos) <= radius + 32.0:
			crate.call("take_damage", damage)

	_apply_splash(pos, radius, damage)


func _on_flame_hit(target: Node2D, hit_pos: Vector2, damage: float, burn_dps: float, burn_dur: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not (target is WtoZombie):
		if target.has_method("take_damage") and bool(target.get("is_alive")):
			target.call("take_damage", damage)
		return
	var zombie: WtoZombie = target as WtoZombie
	if not zombie.is_alive:
		return
	var amount: float = damage
	var crit: bool = randf() < _crit_chance()
	if crit:
		amount *= _crit_mult()
	zombie.take_damage(amount, false, 2.0, crit, 0.35)
	if burn_dps > 0.0 and burn_dur > 0.0 and zombie.is_alive:
		zombie.apply_burn(burn_dps, burn_dur)
	if _flame_pool_cd <= 0.0:
		var fdata: Dictionary = GameData.WEAPONS.get("flamethrower", {})
		_flame_pool_cd = 0.55
		_spawn_fire_pool(zombie.position,
			float(fdata.get("ground_fire_radius", 58.0)),
			float(fdata.get("ground_fire_duration", 3.2)),
			float(fdata.get("ground_fire_dps", 26.0)),
			burn_dps, burn_dur, 0.90)
	GameState.record_combat_stat(amount)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_damage_number(hit_pos, int(round(amount)), crit, false)
	if _roll_explosive():
		var blast_radius: float = _mod_float("explosive_radius", 72.0)
		var blast_damage: float = amount * _mod_float("explosive_dmg_mult", 1.0) * 0.75
		_apply_splash(hit_pos, blast_radius, blast_damage)
		GameState.record_combat_stat(0.0, 0, 1)
	if _roll_electric():
		_chain_lightning(zombie, amount * 0.45, _mod_int("electric_chains", 1))
		GameState.record_combat_stat(0.0, 1, 0)


func _resolve_shot(origin: Vector2, dir: Vector2, damage: float, pierce: int, blast: float,
		headshot_mult: float, knockback: float, tracer_color: Color,
		tracer_width: float, max_range: float = MAX_SHOT_DISTANCE,
		burn_dps: float = 0.0, burn_dur: float = 0.0, draw_tracer: bool = true,
		armor_pierce: float = 0.0, close_range: float = 0.0, close_kb_mult: float = 1.0,
		stagger_dur: float = 0.0, check_barrels: bool = false, weapon_id: String = "",
		elite_bonus_mult: float = 1.0) -> void:
	# Check Supply Crates first so players can shoot parachuting/landed drops!
	for crate in _crates.duplicate():
		if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
			continue
		var cres: Dictionary = crate.call("check_ray_hit", origin, dir, max_range)
		if bool(cres.get("hit", false)):
			var cpos: Vector2 = cres.get("pos", crate.global_position)
			crate.call("take_damage", damage)
			if draw_tracer:
				_vfx.spawn_tracer(origin, cpos, tracer_color, tracer_width)
			return

	# Manual player shots can detonate explosive fuel barrels on the road!
	if check_barrels:
		for barrel in _barrels.duplicate():
			if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
				continue
			var bres: Dictionary = barrel.call("check_ray_hit", origin, dir, max_range)
			if bool(bres.get("hit", false)):
				var bpos: Vector2 = bres.get("pos", barrel.global_position)
				barrel.call("take_damage", damage)
				if draw_tracer:
					_vfx.spawn_tracer(origin, bpos, tracer_color, tracer_width)
				return

	var hits: Array[Dictionary] = []
	for zombie in _zombies:
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var result: Dictionary = zombie.check_ray_hit(origin, dir, max_range, 4.0)
		if bool(result.get("hit", false)):
			var entry: Dictionary = result.duplicate()
			entry["zombie"] = zombie
			hits.append(entry)

	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("dist", 9999.0)) < float(b.get("dist", 9999.0)))

	var end_point: Vector2 = origin + dir * max_range
	var applied: int = 0
	for hit in hits:
		if applied >= pierce:
			break
		var zombie: WtoZombie = hit.get("zombie")
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var hit_pos: Vector2 = hit.get("pos", zombie.get_body_pos())
		var hit_dist: float = float(hit.get("dist", origin.distance_to(hit_pos)))
		var part: String = String(hit.get("part", "body"))
		var is_head: bool = part == "head"
		var amount: float = damage * (headshot_mult if is_head else 1.0)
		if elite_bonus_mult > 1.0 and (zombie.is_elite or zombie.is_boss or zombie.zombie_type == "spitter"):
			amount *= elite_bonus_mult
		var crit: bool = randf() < _crit_chance()
		if crit:
			amount *= _crit_mult()
		var eff_kb: float = knockback
		if close_range > 0.0 and hit_dist <= close_range:
			eff_kb *= close_kb_mult
		var was_alive: bool = zombie.is_alive
		zombie.take_damage(amount, is_head, eff_kb, crit, armor_pierce)
		if stagger_dur > 0.0 and zombie.is_alive and (close_range <= 0.0 or hit_dist <= close_range):
			zombie.apply_stagger(stagger_dur)
		if _task_strip != null and is_instance_valid(_task_strip):
			_task_strip.mark_done(1)
		if burn_dps > 0.0 and burn_dur > 0.0 and zombie.is_alive:
			zombie.apply_burn(burn_dps, burn_dur)
		if is_head:
			_play_sfx("headshot")
			_hs_combo += 1
			_hs_combo_timer = COMBO_WINDOW
			if _hs_combo > GameState.best_headshot_combo:
				GameState.best_headshot_combo = _hs_combo
			if was_alive and not zombie.is_alive:
				_hit_stop_timer = maxf(_hit_stop_timer, 0.024)
		GameState.record_combat_stat(amount)
		_vfx.spawn_damage_number(hit_pos, int(round(amount)), crit or is_head, false)
		_vfx.spawn_blood(hit_pos, dir, is_head or crit or weapon_id == "sniper")
		if weapon_id == "sniper" and applied >= 1:
			_vfx.spawn_floating_text(hit_pos + Vector2(0.0, -24.0), Loc.t("tactical.pierce_pop"), Color(0.98, 0.92, 0.54))
		if _roll_explosive():
			var blast_radius: float = _mod_float("explosive_radius", 72.0)
			var blast_damage: float = amount * _mod_float("explosive_dmg_mult", 1.0) * 0.75
			_apply_splash(hit_pos, blast_radius, blast_damage)
			GameState.record_combat_stat(0.0, 0, 1)
		if _roll_electric():
			_chain_lightning(zombie, amount * 0.45, _mod_int("electric_chains", 1))
			GameState.record_combat_stat(0.0, 1, 0)
		if blast > 0.0:
			_apply_splash(hit_pos, blast, damage * 0.75)
		end_point = hit_pos
		applied += 1

	if applied == 0 and blast > 0.0:
		var impact: Vector2 = IsoMath.clamp_to_slab(origin + dir * 360.0)
		_apply_splash(impact, blast, damage * 0.60)
		end_point = impact

	if draw_tracer:
		_vfx.spawn_tracer(origin, end_point, tracer_color, tracer_width)


func _spread_dir(dir: Vector2, half_angle_deg: float) -> Vector2:
	if half_angle_deg <= 0.01:
		return dir
	var angle: float = deg_to_rad(randf_range(-half_angle_deg, half_angle_deg))
	return dir.rotated(angle)


func _crit_chance() -> float:
	var tree_chance: float = _mod_float("crit_chance", 0.0)
	var skill_chance: float = 0.02 * float(_skill_level("marksmanship"))
	return clampf(tree_chance + skill_chance, 0.0, 0.95)


func _crit_mult() -> float:
	return maxf(1.0, _mod_float("crit_mult", 1.6))


func _roll_electric() -> bool:
	var chance: float = _mod_float("electric_chance", 0.0)
	return chance > 0.0 and randf() < chance


func _electric_enabled() -> bool:
	return _mod_float("electric_chance", 0.0) > 0.0


func _roll_explosive() -> bool:
	var chance: float = _mod_float("explosive_chance", 0.0)
	return chance > 0.0 and randf() < chance


func _chain_lightning(source: WtoZombie, damage: float, jumps: int = 1) -> void:
	if source == null or not is_instance_valid(source):
		return
	var origin: Vector2 = source.get_body_pos()
	var points: Array[Vector2] = [origin]
	var used: Dictionary = {source.get_instance_id(): true}
	var jumps_total: int = clampi(jumps, 1, 6)
	var dealt: float = 0.0
	var snapshot: Array = _zombies.duplicate()
	for _step in jumps_total:
		var best: WtoZombie = null
		var best_dist: float = 210.0
		for candidate in snapshot:
			if candidate == null or not is_instance_valid(candidate):
				continue
			var other: WtoZombie = candidate
			if not other.is_alive or used.has(other.get_instance_id()):
				continue
			var dist: float = origin.distance_to(other.get_body_pos())
			if dist < best_dist:
				best_dist = dist
				best = other
		if best == null:
			break
		used[best.get_instance_id()] = true
		points.append(best.get_body_pos())
		best.take_damage(damage, false, 0.0, true)
		dealt += damage
		_vfx.spawn_damage_number(best.get_body_pos(), int(round(damage)), false, true)
		origin = best.get_body_pos()
	if points.size() > 1:
		_vfx.spawn_electric_chain(points)
		_play_sfx("electric")
	if dealt > 0.0:
		GameState.record_combat_stat(dealt)


func _apply_splash(center: Vector2, radius: float, damage: float,
		knockback_force: float = 40.0, stun_dur: float = 0.0) -> void:
	_vfx.spawn_explosion(center, radius)
	_shake(0.28)
	_play_sfx("explosion")
	var snapshot: Array = _zombies.duplicate()
	for candidate in snapshot:
		if candidate == null or not is_instance_valid(candidate):
			continue
		var zombie: WtoZombie = candidate
		if not zombie.is_alive:
			continue
		var dist: float = center.distance_to(zombie.get_body_pos())
		if dist > radius + zombie.hit_radius:
			continue
		var falloff: float = 1.0 - clampf(dist / maxf(radius, 1.0), 0.0, 1.0) * SPLASH_FALLOFF
		var splash_dmg: float = damage * falloff
		zombie.take_damage(splash_dmg, false, knockback_force * falloff, true, 0.85)
		if stun_dur > 0.0 and zombie.is_alive:
			zombie.apply_stagger(stun_dur * falloff)
		GameState.record_combat_stat(splash_dmg)
		if _vfx != null and is_instance_valid(_vfx):
			_vfx.spawn_damage_number(zombie.get_body_pos(), int(round(splash_dmg)), false, false)
	for barrel in _barrels.duplicate():
		if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
			continue
		var bpos: Vector2 = barrel.call("get_center_pos")
		if center.distance_to(bpos) <= radius + 34.0:
			barrel.call("trigger_delayed_blast", 0.14)


func _on_melee_shoved(origin: Vector2, radius: float, damage: float) -> void:
	_vfx.spawn_melee_arc(origin, radius)
	_shake(0.12)
	var snapshot: Array = _zombies.duplicate()
	var shoved: int = 0
	for candidate in snapshot:
		if candidate == null or not is_instance_valid(candidate):
			continue
		var zombie: WtoZombie = candidate
		if not zombie.is_alive:
			continue
		if origin.distance_to(zombie.get_body_pos()) > radius + zombie.hit_radius:
			continue
		zombie.take_damage(damage, false, 180.0, true)
		zombie.apply_stun(0.45)
		shoved += 1
	if shoved > 0:
		_play_sfx("melee")


func _on_reload_started(_duration: float) -> void:
	_play_sfx("reload")
	if _task_strip != null and is_instance_valid(_task_strip):
		_task_strip.mark_done(2)


func _on_reload_finished() -> void:
	_play_sfx("reload_done")


func _on_weapon_swapped(slot_index: int, _weapon_id: String) -> void:
	_player_slot = slot_index
	_update_hud(1.0)


func _on_dry_fired() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


# -------------------------------------------------------------------- zombies

func _on_zombie_attacked(zombie: WtoZombie, damage: float, hit_pos: Vector2) -> void:
	if not _running or zombie == null or not is_instance_valid(zombie):
		return
	_damage_barricade(damage)
	_shake(0.24 if zombie.is_boss else 0.12)
	_play_sfx("barricade_hit")
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_barricade_splinters(hit_pos)

	var tier: int = clampi(int(GameState.barricade_tier), 0,
		maxi(0, GameData.BARRICADE_TIERS.size() - 1))
	var bonus_thorns: float = _mod_float("thorns_bonus", 0.0)
	if bonus_thorns > 0.0:
		zombie.take_damage(bonus_thorns, false, 0.0, true)
		zombie.apply_stun(THORNS_STUN)
		GameState.record_combat_stat(bonus_thorns)
	if GameData.BARRICADE_TIERS.is_empty():
		return
	var tier_data: Dictionary = GameData.BARRICADE_TIERS[tier]
	var thorns: float = float(tier_data.get("thorns_damage", 0.0))
	var stun: float = float(tier_data.get("stun_duration", 0.0))
	if thorns > 0.0:
		zombie.take_damage(thorns, false, 0.0, true)
	if stun > 0.0:
		zombie.apply_stun(stun)


func _on_zombie_spit(origin: Vector2, target_pos: Vector2, damage: float) -> void:
	if not _running:
		return
	_vfx.spawn_acid_glob(origin, target_pos, Callable(self, "_on_acid_impact").bind(damage))


func _on_acid_impact(damage: float) -> void:
	_damage_barricade(damage * 0.5)
	_shake(0.08)


func _on_zombie_exploded(pos: Vector2, radius: float, damage: float,
		source: WtoZombie) -> void:
	_vfx.spawn_explosion(pos, radius)
	_shake(0.36)
	_play_sfx("explosion")
	var snapshot: Array = _zombies.duplicate()
	for candidate in snapshot:
		if candidate == null or not is_instance_valid(candidate):
			continue
		var zombie: WtoZombie = candidate
		if zombie == source or not zombie.is_alive:
			continue
		if pos.distance_to(zombie.get_body_pos()) > radius + zombie.hit_radius:
			continue
		zombie.take_damage(damage * 0.55, false, 30.0, true)
	if IsoMath.dist_to_barricade(pos) < radius * 0.6:
		_damage_barricade(damage * 0.35)


func _on_zombie_died(zombie: WtoZombie, was_headshot: bool, scrap_reward: int) -> void:
	if zombie == null:
		return
	var body_pos: Vector2 = zombie.get_body_pos()
	var is_boss: bool = zombie.is_boss
	_zombies.erase(zombie)
	_wave_alive = maxi(0, _wave_alive - 1)
	_kills += 1
	GameState.total_kills += 1
	if was_headshot:
		_headshots += 1
		GameState.total_headshots += 1

	_vfx.spawn_blood(body_pos, Vector2.UP, true)
	var reward: int = 0
	if scrap_reward > 0:
		var total_mult: float = _mod_float("scrap_mult", 1.0) * _diff_scrap_mult * _event_scrap_mult * _combo_scrap_mult()
		reward = int(round(float(scrap_reward) * total_mult))
	if reward > 0:
		_scrap_earned += reward
		GameState.add_scrap(reward)
	_vfx.spawn_scrap_pickup(body_pos, reward, Callable(self, "_popup_scrap_visual").bind(reward))
	if is_boss:
		GameState.total_bosses_killed += 1
		_shake(0.55)
		_hud.show_wave_banner(Loc.t("wto.boss_defeated"), Loc.t("zombie.%s.name" % zombie.zombie_type), CRIMSON)
		var any_boss_left: bool = false
		for z in _zombies:
			if z != null and is_instance_valid(z) and z.is_alive and z.is_boss:
				any_boss_left = true
				break
		if not any_boss_left and _boss_music_active:
			_set_battle_music(false)
	GameState.check_achievements()
	# WtoZombie plays its 0.45s collapse animation and calls queue_free() itself.


func _popup_scrap_visual(amount: int) -> void:
	if amount <= 0:
		return
	if _hud != null and is_instance_valid(_hud):
		_hud.popup_scrap(amount)


func _damage_barricade(amount: float) -> void:
	if amount <= 0.0 or not _running or _phase == "ending" or _phase == "summary" or _phase == "defeat" or _phase == "done":
		return
	_barricade_took_damage = true
	var hp: float = maxf(0.0, float(GameState.barricade_hp) - amount)
	GameState.barricade_hp = hp
	if hp <= 0.0 and _phase != "defeat":
		_trigger_defeat()


func _trigger_defeat() -> void:
	_phase = "defeat"
	_running = false
	_stop_battle_music()
	_shake(0.9)
	if _hud != null and is_instance_valid(_hud):
		_hud.set_crosshair_pos(Vector2.ZERO, 9.0, false, false)
	_hud.show_wave_banner(Loc.t("wto.shelter_fallen"), Loc.t("hud.barricade_lost_sub", [_day]),
		CRIMSON)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.create_timer(1.6).timeout
	if is_inside_tree():
		shelter_fallen.emit()


# ------------------------------------------------------------------ intel/UI

func _request_intel(zombie_type: String) -> void:
	if zombie_type.is_empty():
		return
	if GameState.has_seen_zombie(zombie_type):
		return
	GameState.mark_zombie_seen(zombie_type)
	if _intel_panel != null and is_instance_valid(_intel_panel):
		if not _intel_queue.has(zombie_type):
			_intel_queue.append(zombie_type)
		return
	_show_intel_panel(zombie_type)


func _show_intel_panel(zombie_type: String) -> void:
	if not _running:
		_intel_queue.clear()
		return
	var panel := ZombieIntelPanel.new()
	panel.name = "ZombieIntelPanel"
	add_child(panel)
	panel.dismissed.connect(_on_intel_dismissed.bind(panel))
	_intel_panel = panel
	panel.setup(zombie_type)
	_apply_pause_state()


func _on_intel_dismissed(panel: Control) -> void:
	if _intel_panel == panel:
		_intel_panel = null
	if is_instance_valid(panel):
		panel.queue_free()
	if not _intel_queue.is_empty() and _running:
		var next_type: String = _intel_queue.pop_front()
		call_deferred("_show_intel_panel", next_type)
		return
	_intel_queue.clear()
	_apply_pause_state()


func _load_intel_seen() -> void:
	_intel_seen.clear()
	_intel_queue.clear()


func _on_settings_requested() -> void:
	_open_settings()


func _on_auto_aim_toggled(enabled: bool) -> void:
	_auto_aim = enabled
	if _player != null and is_instance_valid(_player):
		_player.auto_aim = _auto_aim
	_update_hud(1.0)


func _on_hud_slot_selected(slot_index: int) -> void:
	if _player != null and is_instance_valid(_player):
		_player.select_slot(slot_index)
	_update_hud(1.0)


func _open_settings() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.show()
		_apply_pause_state()
		return
	var panel := SettingsPanel.new()
	panel.name = "SettingsPanel"
	add_child(panel)
	panel.closed.connect(_on_settings_closed.bind(panel))
	_settings_panel = panel
	_apply_pause_state()


func _on_settings_closed(panel: Control) -> void:
	if _settings_panel == panel:
		_settings_panel = null
	if is_instance_valid(panel):
		panel.queue_free()
	_apply_pause_state()


func _overlay_open() -> bool:
	var settings_open: bool = _settings_panel != null and is_instance_valid(_settings_panel)
	var intel_open: bool = _intel_panel != null and is_instance_valid(_intel_panel)
	var summary_open: bool = _summary_panel != null and is_instance_valid(_summary_panel)
	var tut_open: bool = _tutorial_panel != null and is_instance_valid(_tutorial_panel)
	return _pause_menu_open or settings_open or intel_open or summary_open or tut_open


func _open_battle_tutorial() -> void:
	if _tutorial_panel != null and is_instance_valid(_tutorial_panel):
		return
	var ov := TutorialOverlay.new()
	ov.name = "BattleTutorialOverlay"
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		_overlay_layer.add_child(ov)
	else:
		add_child(ov)
	ov.setup([{
		"title": Loc.t("tut.battle.title"),
		"what": Loc.t("tut.battle.what"),
		"why": Loc.t("tut.battle.why"),
		"how": Loc.t("tut.battle.how"),
	}])
	ov.finished.connect(func() -> void:
		_tutorial_panel = null
		GameState.tutorial_battle_done = true
		GameState.save_game()
		_apply_pause_state()
		_spawn_battle_task_strip()
	)
	_tutorial_panel = ov
	_apply_pause_state()


func _spawn_battle_task_strip() -> void:
	if _task_strip != null and is_instance_valid(_task_strip):
		return
	if _hud == null or not is_instance_valid(_hud):
		return
	var strip := TutorialOverlay.LiveTaskStrip.new()
	strip.name = "BattleLiveTasks"
	strip.anchor_pos = Vector2(1460.0, 124.0)
	strip.setup_tasks([
		Loc.t("tut.battle.task1"),
		Loc.t("tut.battle.task2"),
		Loc.t("tut.battle.task3"),
	])
	_hud.add_child(strip)
	_task_strip = strip


func _apply_pause_state() -> void:
	var overlay: bool = _overlay_open()
	_paused = overlay
	if get_tree() != null:
		get_tree().paused = overlay
	if _hud != null and is_instance_valid(_hud) and (overlay or not _running):
		_hud.set_crosshair_pos(Vector2.ZERO, 9.0, false, false)
	_apply_mouse_mode()
	if not overlay and _running:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _apply_mouse_mode() -> void:
	if _overlay_open() or not _running:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _pointer_over_ui() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	return hovered != null


func _zombie_at(point: Vector2) -> WtoZombie:
	for zombie in _zombies:
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		if not zombie.check_point_hit(point, 6.0).is_empty():
			return zombie
	return null


# ------------------------------------------------------------------ pause menu

func _open_pause_menu() -> void:
	if _pause_menu_open:
		return
	_pause_menu_open = true
	_build_pause_panel()
	_refresh_pause_texts()
	_pause_panel.visible = true
	_apply_pause_state()


func _close_pause_menu() -> void:
	_pause_menu_open = false
	if _pause_panel != null and is_instance_valid(_pause_panel):
		_pause_panel.visible = false
	_apply_pause_state()
	_play_ui_click()


func _build_pause_panel() -> void:
	if _pause_panel != null and is_instance_valid(_pause_panel):
		return
	_pause_panel = Control.new()
	_pause_panel.name = "PauseMenu"
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_layer.add_child(_pause_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.016, 0.74)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_pause_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.050, 0.046, 0.98)
	style.border_color = Color(0.62, 0.20, 0.16, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 16
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)

	_pause_title = Label.new()
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title.add_theme_font_size_override("font_size", 30)
	_pause_title.add_theme_color_override("font_color", GOLD)
	column.add_child(_pause_title)

	_pause_status = Label.new()
	_pause_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_status.add_theme_font_size_override("font_size", 11)
	_pause_status.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(_pause_status)

	var rule := ColorRect.new()
	rule.color = Color(0.62, 0.20, 0.16, 0.45)
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	column.add_child(rule)

	_pause_resume = _make_menu_button(column, _close_pause_menu, true)
	_pause_restart = _make_menu_button(column, _restart_night, false)
	_pause_settings = _make_menu_button(column, _on_settings_requested, false)
	_pause_menu = _make_menu_button(column, _go_to_title, false)

	_pause_controls = Label.new()
	_pause_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_controls.add_theme_font_size_override("font_size", 9)
	_pause_controls.add_theme_color_override("font_color", TEXT_DIM.darkened(0.20))
	column.add_child(_pause_controls)

	_pause_hint = Label.new()
	_pause_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint.add_theme_font_size_override("font_size", 10)
	_pause_hint.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(_pause_hint)


func _make_menu_button(parent: VBoxContainer, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(340.0, 42.0)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 15)
	var base := GOLD if primary else Color(0.13, 0.12, 0.11, 0.98)
	var text_color := Color(0.07, 0.06, 0.05) if primary else Color(0.92, 0.90, 0.86)
	button.add_theme_stylebox_override("normal", _flat_style(base))
	button.add_theme_stylebox_override("hover", _flat_style(base.lightened(0.14)))
	button.add_theme_stylebox_override("pressed", _flat_style(base.darkened(0.16)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _flat_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _refresh_pause_texts() -> void:
	if _pause_panel == null:
		return
	if _pause_title != null:
		_pause_title.text = Loc.t("pause.title")
	if _pause_resume != null:
		_pause_resume.text = Loc.t("pause.resume")
	if _pause_restart != null:
		_pause_restart.text = Loc.t("pause.restart")
	if _pause_settings != null:
		_pause_settings.text = Loc.t("pause.settings")
	if _pause_menu != null:
		_pause_menu.text = Loc.t("pause.main_menu")
	if _pause_hint != null:
		_pause_hint.text = Loc.t("pause.esc_hint")
	if _pause_controls != null:
		_pause_controls.text = Loc.t("wto.controls")
	if _pause_status != null:
		_pause_status.text = Loc.t("pause.status", [
			int(round(float(GameState.barricade_hp))),
			int(round(float(GameState.barricade_max_hp))),
			_spawn_left + _wave_alive,
		])


func _restart_night() -> void:
	if get_tree() != null:
		get_tree().paused = false
	_pause_menu_open = false
	_running = false
	_paused = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_built = false
	_player = null
	_turret = null
	_allies.clear()
	_zombies.clear()
	_pause_panel = null
	_settings_panel = null
	_intel_panel = null
	_hud = null
	_vfx = null
	_camera = null
	_world = null
	_blood_root = null
	_vfx_layer = null
	_fog_layer = null
	_stage = null
	_overlay_layer = null
	_ensure_built()
	start_night(_day)


func _go_to_title() -> void:
	_stop_battle_music()
	if get_tree() != null:
		get_tree().paused = false
	_running = false
	_pause_menu_open = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	return_to_title.emit()


func _apply_biome_stage() -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	var biome_id: String = GameState.get_active_biome_id()
	var info: Dictionary = GameData.BIOMES.get(biome_id, {})
	var path: String = String(info.get("stage_path", STAGE_PATH))
	var texture: Texture2D = _load_texture(path)
	if texture == null:
		texture = _load_texture(STAGE_PATH)
	if texture != null:
		_stage.texture = texture
		_stage.scale = Vector2(GameData.ARENA_W / float(maxi(1, texture.get_width())),
			GameData.ARENA_H / float(maxi(1, texture.get_height())))


func _combo_scrap_mult() -> float:
	if _hs_combo >= 10:
		return 2.0
	if _hs_combo >= 6:
		return 1.5
	if _hs_combo >= 3:
		return 1.25
	return 1.0


func _set_battle_music(is_boss: bool) -> void:
	_boss_music_active = is_boss
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("start_battle_music"):
		audio.call("start_battle_music", is_boss)


func _stop_battle_music() -> void:
	_boss_music_active = false
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("stop_battle_music"):
		audio.call("stop_battle_music")


func _on_language_changed(_lang: String) -> void:
	_refresh_pause_texts()


# ------------------------------------------------------------------ camera/fx

func _shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _decay_trauma(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * TRAUMA_DECAY)


func _update_camera_shake() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	if _trauma <= 0.001:
		_camera.offset = Vector2.ZERO
		return
	var power: float = _trauma * _trauma
	_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * power * 22.0


func _play_sfx(sound: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio == null or not audio.has_method("play_sfx"):
		return
	audio.call("play_sfx", sound, 0.0, 0.0)


func _play_ui_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


# --------------------------------------------------------------------- assets

func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is Texture2D:
			return resource
	var global_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global_path):
		var image: Image = Image.load_from_file(global_path)
		if image != null and not image.is_empty() and image.get_width() > 0:
			return ImageTexture.create_from_image(image)
	return null


func _load_fog_material() -> ShaderMaterial:
	if not ResourceLoader.exists(FOG_SHADER_PATH):
		return null
	var resource: Resource = load(FOG_SHADER_PATH)
	if resource is Shader:
		var material := ShaderMaterial.new()
		material.shader = resource
		return material
	return null


func _make_stage_fallback() -> Texture2D:
	var width := 320
	var height := 180
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in height:
		var ratio: float = float(y) / float(maxi(height - 1, 1))
		var color := Color(0.047, 0.058, 0.055).lerp(Color(0.10, 0.085, 0.070),
			clampf(ratio * 1.35, 0.0, 1.0))
		image.fill_rect(Rect2i(0, y, width, 1), color)
	# Diorama slab: dirt courtyard wedge and a darker street strip behind the fence.
	for y in range(96, height):
		var inset: int = int(float(y - 96) * 0.35)
		image.fill_rect(Rect2i(inset, y, width - inset * 2, 1), Color(0.14, 0.115, 0.090))
	image.fill_rect(Rect2i(80, 62, 168, 34), Color(0.075, 0.078, 0.082))
	for index in 9:
		var plank_x: int = 86 + index * 18
		image.fill_rect(Rect2i(plank_x, 46, 5, 26), Color(0.24, 0.18, 0.12))
	image.fill_rect(Rect2i(84, 64, 160, 2), Color(0.30, 0.24, 0.17))
	for index in 12:
		image.fill_rect(Rect2i(20 + index * 25, 150 - (index % 3) * 4, 12, 4),
			Color(0.09, 0.10, 0.09))
	return ImageTexture.create_from_image(image)
