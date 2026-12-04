class_name WtoLootRaid
extends Node2D

## Phase 5 — Playable Daytime Scavenging & Extraction Raid.
## Reuses WtoSurvivor (free-roam 8-dir WASD), WtoZombie (patrol + chase AI),
## WtoBattleExtras (RocketProjectile, FlamePacket, LaserSightLayer), and WtoVfx.

signal raid_finished(result: Dictionary)
signal return_to_title()

const PLAYER_SPEED := 250.0
const SPRINT_SPEED := 365.0
const PLAYER_MAX_HP := 100.0
const STAMINA_MAX := 100.0
const SEARCH_RANGE := 112.0
const EXTRACT_RADIUS := 92.0
const EXTRACT_TIME := 1.45
const BASE_SEARCH_TIME := 0.72
const MAX_SHOT_DIST := 1800.0

const GOLD := Color(0.98, 0.78, 0.35, 1.0)
const CRIMSON := Color(0.94, 0.28, 0.24, 1.0)
const GOOD := Color(0.46, 0.88, 0.48, 1.0)
const CYAN := Color(0.48, 0.86, 0.98, 1.0)

var _zone_id: String = "market"
var _zone: Dictionary = {}
var _bounds: Rect2 = Rect2(240.0, 220.0, 1480.0, 680.0)
var _extract_pos: Vector2 = Vector2(430.0, 680.0)

var _running: bool = false
var _paused: bool = false
var _finished: bool = false
var _elapsed: float = 0.0
var _time_left: float = 60.0
var _duration: float = 60.0
var _horde_triggered: bool = false
var _horde_spawn_cd: float = 0.0

var _player_hp: float = PLAYER_MAX_HP
var _stamina: float = STAMINA_MAX
var _damage_flash: float = 0.0
var _invuln_timer: float = 0.0
var _trauma: float = 0.0
var _aim_pos: Vector2 = Vector2(960.0, 540.0)

var _active_container: LootContainer = null
var _search_progress: float = 0.0
var _extract_progress: float = 0.0

# Backpack haul accumulated during the raid
var _haul_scrap: int = 0
var _haul_ammo: int = 0
var _haul_repair: float = 0.0
var _haul_mines: int = 0
var _haul_spikes: int = 0
var _haul_grenades: int = 0
var _haul_molotovs: int = 0
var _haul_blueprint: String = ""
var _haul_rescued: String = ""
var _rescue_target_id: String = ""
var _containers_opened: int = 0
var _containers_total: int = 0
var _zombies_killed: int = 0

var _mods: Dictionary = {}

# Scene nodes
var _stage: Sprite2D = null
var _blood_root: Node2D = null
var _extract_pad: ExtractPad = null
var _world: Node2D = null
var _vfx_layer: Node2D = null
var _laser_layer: WtoBattleExtras.LaserSightLayer = null
var _vfx: WtoVfx = null
var _camera: Camera2D = null
var _dusk_draw: DuskLayer = null
var _hud_layer: CanvasLayer = null
var _hud_draw: RaidHudDraw = null
var _overlay_layer: CanvasLayer = null
var _pause_panel: Control = null
var _summary_panel: Control = null
var _tutorial_panel: Control = null
var _task_strip: TutorialOverlay.LiveTaskStrip = null

var _player: WtoSurvivor = null
var _containers: Array[LootContainer] = []
var _zombies: Array[WtoZombie] = []
var _rockets: Array[Node2D] = []
var _flames: Array[Node2D] = []
var _throwables: Array[Node2D] = []
var _fire_pools: Array[Node2D] = []
var _grenade_cd: float = 0.0
var _molotov_cd: float = 0.0


func start_raid(zone_id: String = "market") -> void:
	_zone_id = zone_id if GameData.LOOT_ZONES.has(zone_id) else "market"
	_zone = (GameData.LOOT_ZONES[_zone_id] as Dictionary).duplicate(true)
	_bounds = _zone.get("bounds", Rect2(240.0, 220.0, 1480.0, 680.0))
	_extract_pos = _zone.get("extract_pos", Vector2(430.0, 680.0))
	_duration = maxf(25.0, float(_zone.get("duration", 60.0)))
	_time_left = _duration
	_elapsed = 0.0
	_horde_triggered = false
	_horde_spawn_cd = 0.0

	_player_hp = PLAYER_MAX_HP
	_stamina = STAMINA_MAX
	_damage_flash = 0.0
	_invuln_timer = 0.0
	_trauma = 0.0
	_active_container = null
	_search_progress = 0.0
	_extract_progress = 0.0

	_haul_scrap = 0
	_haul_ammo = 0
	_haul_repair = 0.0
	_haul_mines = 0
	_haul_spikes = 0
	_haul_grenades = 0
	_haul_molotovs = 0
	_haul_blueprint = ""
	_haul_rescued = ""
	_rescue_target_id = ""
	_grenade_cd = 0.0
	_molotov_cd = 0.0
	_containers_opened = 0
	_zombies_killed = 0
	_finished = false
	_paused = false

	_mods = GameState.get_combat_modifiers()
	_build_scene()
	_running = true
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		if audio.has_method("stop_menu_music"):
			audio.call("stop_menu_music")
		if audio.has_method("start_battle_music"):
			audio.call("start_battle_music", false)
	if not GameState.tutorial_raid_done:
		_open_raid_tutorial()


func _exit_tree() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("stop_battle_music"):
		audio.call("stop_battle_music")
	if get_tree() != null:
		get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _build_scene() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_containers.clear()
	_zombies.clear()
	_rockets.clear()
	_flames.clear()

	# 1) Illustrated Comic-Ink Zone Map
	_stage = Sprite2D.new()
	_stage.name = "RaidStage"
	_stage.centered = true
	_stage.position = Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5)
	var map_path: String = String(_zone.get("map_path", "res://assets/wto/loot/zone_market.jpg"))
	var tex: Texture2D = _load_texture(map_path)
	if tex != null:
		_stage.texture = tex
		_stage.scale = Vector2(
			GameData.ARENA_W / maxf(1.0, float(tex.get_width())),
			GameData.ARENA_H / maxf(1.0, float(tex.get_height()))
		)
	add_child(_stage)

	_blood_root = Node2D.new()
	_blood_root.name = "BloodLayer"
	add_child(_blood_root)

	_extract_pad = ExtractPad.new()
	_extract_pad.name = "ExtractPad"
	_extract_pad.position = _extract_pos
	_extract_pad.radius = EXTRACT_RADIUS
	add_child(_extract_pad)

	_world = Node2D.new()
	_world.name = "WorldLayer"
	_world.y_sort_enabled = true
	add_child(_world)

	_vfx_layer = Node2D.new()
	_vfx_layer.name = "VfxLayer"
	_vfx_layer.z_index = 4
	add_child(_vfx_layer)

	_laser_layer = WtoBattleExtras.LaserSightLayer.new()
	_laser_layer.name = "LaserSightLayer"
	_vfx_layer.add_child(_laser_layer)

	_vfx = WtoVfx.new()
	_vfx.name = "WtoVfx"
	add_child(_vfx)
	_vfx.setup(_blood_root, Vector2(180.0, 74.0))

	# Spawn Rex in free-roam mode
	var spawn_pos: Vector2 = _zone.get("spawn_pos", _extract_pos + Vector2(40.0, -20.0))
	_player = WtoSurvivor.new()
	_player.name = "Rex"
	_player.free_roam = true
	_player.position = spawn_pos
	_world.add_child(_player)
	_player.setup_player()
	_player.free_roam = true
	_player.position = spawn_pos
	_player.set_combat_modifiers(_mods)
	_player.fired.connect(_on_player_fired)
	_player.melee_shoved.connect(_on_melee_shoved)
	_player.reload_started.connect(func(_d: float) -> void: _play_sfx("reload"))
	_player.reload_finished.connect(func() -> void: _play_sfx("reload_done"))
	_player.dry_fired.connect(func() -> void: _play_ui_click())

	# Spawn Loot Containers + Special Blueprint Cache & Stranded Survivor Rescue!
	var raw_containers: Array = _zone.get("containers", []) as Array
	var bp_candidate: String = GameState.pick_next_blueprint_candidate()
	if not GameState.has_survivor("dax"):
		_rescue_target_id = "dax"
	elif not GameState.has_survivor("mia"):
		_rescue_target_id = "mia"
	# Promote the two furthest containers from extraction into high-value Blueprint / Rescue objectives
	var furthest_idx: int = -1
	var second_idx: int = -1
	var best_d1: float = -1.0
	var best_d2: float = -1.0
	for i in raw_containers.size():
		var cpos: Vector2 = (raw_containers[i] as Dictionary).get("pos", Vector2(960.0, 540.0))
		var d_ex: float = cpos.distance_to(_extract_pos)
		if d_ex > best_d1:
			best_d2 = best_d1
			second_idx = furthest_idx
			best_d1 = d_ex
			furthest_idx = i
		elif d_ex > best_d2:
			best_d2 = d_ex
			second_idx = i

	for i in raw_containers.size():
		var spec: Dictionary = raw_containers[i] as Dictionary
		var kind_str: String = String(spec.get("kind", "crate"))
		if i == furthest_idx and not _rescue_target_id.is_empty():
			kind_str = "rescue"
		elif (i == second_idx or (i == furthest_idx and _rescue_target_id.is_empty())) and not bp_candidate.is_empty():
			kind_str = "blueprint"
		var c := LootContainer.new()
		c.name = "LootContainer_%d" % i
		c.setup(spec.get("pos", Vector2(960.0, 540.0)), kind_str)
		if kind_str == "rescue":
			c.special_label = _rescue_target_id.to_upper()
		_world.add_child(c)
		_containers.append(c)
	_containers_total = _containers.size()

	# Spawn Patrol Zombies scaled to current day + difficulty
	var diff: Dictionary = GameState.get_difficulty_data()
	var hp_mult: float = (1.02 + float(GameState.day - 1) * 0.08) * float(diff.get("hp_mult", 1.0))
	var spd_mult: float = 1.08 * float(diff.get("speed_mult", 1.0))
	var dmg_mult: float = 1.15 * float(diff.get("damage_mult", 1.0))
	var raw_zombies: Array = _zone.get("zombies", []) as Array
	for i in raw_zombies.size():
		var zspec: Dictionary = raw_zombies[i] as Dictionary
		_spawn_patrol_zombie(String(zspec.get("type", "walker")), zspec.get("pos", Vector2(1200.0, 540.0)),
			hp_mult, spd_mult, dmg_mult, false)

	# Dusk atmosphere + damage flash layer
	var dusk_cl := CanvasLayer.new()
	dusk_cl.name = "DuskCanvas"
	dusk_cl.layer = 5
	add_child(dusk_cl)
	_dusk_draw = DuskLayer.new()
	_dusk_draw.name = "DuskLayer"
	dusk_cl.add_child(_dusk_draw)

	# HUD layer
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "RaidHud"
	_hud_layer.layer = 10
	add_child(_hud_layer)
	_hud_draw = RaidHudDraw.new()
	_hud_draw.name = "RaidHudDraw"
	_hud_layer.add_child(_hud_draw)

	# Overlay layer (pause + end-of-raid summary)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "RaidOverlays"
	_overlay_layer.layer = 80
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)

	_camera = Camera2D.new()
	_camera.name = "RaidCamera"
	_camera.position = Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5)
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	add_child(_camera)
	_camera.make_current()


func _spawn_patrol_zombie(ztype: String, pos: Vector2, hp_m: float, spd_m: float, dmg_m: float,
		alerted: bool) -> WtoZombie:
	var z := WtoZombie.new()
	z.name = "RaidZombie_%s_%d" % [ztype, _zombies.size()]
	_world.add_child(z)
	z.setup(ztype, 0.5, 0.5, hp_m, spd_m, dmg_m)
	z.setup_raid_patrol(pos)
	if alerted:
		z.alert_to_raid()
	z.died.connect(_on_zombie_died)
	z.attacked.connect(_on_zombie_attacked)
	z.spit_fired.connect(_on_zombie_spit)
	z.exploded.connect(_on_zombie_exploded)
	_zombies.append(z)
	return z


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	_elapsed += dt
	_trauma = maxf(0.0, _trauma - dt * 1.9)
	_damage_flash = maxf(0.0, _damage_flash - dt * 2.6)
	_invuln_timer = maxf(0.0, _invuln_timer - dt)
	_grenade_cd = maxf(0.0, _grenade_cd - dt)
	_molotov_cd = maxf(0.0, _molotov_cd - dt)
	_update_camera_shake()

	if not _running or _paused or _finished:
		return

	_tick_sunset(dt)
	_update_player(dt)
	_update_search_and_extract(dt)
	_update_zombies(dt)
	_update_projectiles(dt)
	_update_laser()
	_update_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if not _running or _finished or _pause_panel != null or _tutorial_panel != null:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_open_pause()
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
			_:
				pass
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			get_viewport().set_input_as_handled()
			if _player != null:
				_player.swap_weapon()


# ------------------------------------------------------------------ gameplay loop

func _tick_sunset(dt: float) -> void:
	if _time_left > 0.0:
		_time_left = maxf(0.0, _time_left - dt)
		if _time_left <= 0.0 and not _horde_triggered:
			_horde_triggered = true
			_play_sfx("brute_roar")
			_shake(0.35)
			for z in _zombies:
				if z != null and is_instance_valid(z) and z.is_alive:
					z.alert_to_raid()
	else:
		# Sunset horde pressure: spawn chasing runners from far side until player extracts!
		_horde_spawn_cd -= dt
		if _horde_spawn_cd <= 0.0 and _zombies.size() < 16:
			_horde_spawn_cd = 2.6
			var edge_y: float = randf_range(_bounds.position.y + 40.0, _bounds.end.y - 40.0)
			var spawn_p := Vector2(_bounds.end.x - 24.0, edge_y)
			var diff: Dictionary = GameState.get_difficulty_data()
			_spawn_patrol_zombie("runner", spawn_p,
				0.9 * float(diff.get("hp_mult", 1.0)),
				1.05 * float(diff.get("speed_mult", 1.0)),
				float(diff.get("damage_mult", 1.0)), true)


func _update_player(dt: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0

	var sprinting: bool = Input.is_key_pressed(KEY_SHIFT) and move.length_squared() > 0.01 and _stamina > 6.0
	if sprinting:
		_stamina = maxf(0.0, _stamina - 32.0 * dt)
	else:
		_stamina = minf(STAMINA_MAX, _stamina + 22.0 * dt)

	if move.length_squared() > 0.01:
		var spd: float = SPRINT_SPEED if sprinting else PLAYER_SPEED
		var step: Vector2 = move.normalized() * spd * dt
		# Isometric vertical speed ratio (slightly softer Y speed matches 3/4 view)
		step.y *= 0.84
		_player.position += step
		_player.position.x = clampf(_player.position.x, _bounds.position.x, _bounds.end.x)
		_player.position.y = clampf(_player.position.y, _bounds.position.y, _bounds.end.y)
		_player.pulse_walk(1.0 if sprinting else 0.78)
		if _task_strip != null and is_instance_valid(_task_strip):
			_task_strip.mark_done(0)

	_aim_pos = get_global_mouse_position()
	_player.set_aim_pos(_aim_pos)

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_player.try_fire(_aim_pos)


func _update_search_and_extract(dt: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var ppos: Vector2 = _player.position

	# 1) Nearest unopened container within SEARCH_RANGE
	var nearest: LootContainer = null
	var nearest_d: float = SEARCH_RANGE
	for c in _containers:
		if c == null or not is_instance_valid(c) or c.opened:
			continue
		var d: float = ppos.distance_to(c.position)
		if d < nearest_d:
			nearest_d = d
			nearest = c

	if nearest != _active_container:
		if _active_container != null and is_instance_valid(_active_container):
			_active_container.set_search_ratio(0.0)
		_active_container = nearest
		_search_progress = 0.0

	var holding_e: bool = Input.is_key_pressed(KEY_E)
	if _active_container != null:
		var scav_lvl: int = GameState.get_skill_level("scavenger")
		var search_dur: float = maxf(0.35, BASE_SEARCH_TIME * pow(0.88, float(scav_lvl)))
		if holding_e:
			_search_progress = minf(1.0, _search_progress + dt / search_dur)
			_active_container.set_search_ratio(_search_progress)
			# Rummaging noise wakes zombies very close to the crate
			for z in _zombies:
				if z != null and is_instance_valid(z) and z.is_alive and not z.raid_alerted:
					if z.position.distance_to(ppos) <= 240.0:
						z.alert_to_raid()
			if _search_progress >= 1.0:
				_open_container(_active_container)
				_active_container = null
				_search_progress = 0.0
		else:
			_search_progress = maxf(0.0, _search_progress - dt * 1.8)
			_active_container.set_search_ratio(_search_progress)

	# 2) Extraction pad check: automatic once >=1 container looted, or hold E anytime!
	var in_extract: bool = ppos.distance_to(_extract_pos) <= EXTRACT_RADIUS
	var can_auto_extract: bool = _containers_opened > 0 or _horde_triggered or _time_left <= 15.0
	if in_extract and can_auto_extract and _task_strip != null and is_instance_valid(_task_strip):
		_task_strip.mark_done(2)
	if in_extract and (can_auto_extract or holding_e):
		_extract_progress = minf(1.0, _extract_progress + dt / EXTRACT_TIME)
		if _extract_progress >= 1.0:
			_finish_raid(true)
			return
	else:
		_extract_progress = maxf(0.0, _extract_progress - dt * 1.6)
	if _extract_pad != null:
		_extract_pad.set_state(_extract_progress, in_extract, can_auto_extract)


func open_container_direct(container: LootContainer) -> void:
	if container != null and is_instance_valid(container) and not container.opened:
		_open_container(container)


func _open_container(container: LootContainer) -> void:
	container.mark_opened()
	_containers_opened += 1
	if _task_strip != null and is_instance_valid(_task_strip):
		_task_strip.mark_done(1)
	_play_sfx("crate_open")
	_shake(0.07)

	var sr: Vector2i = _zone.get("scrap_range", Vector2i(24, 40))
	var scav_mult: float = 1.0 + 0.12 * float(GameState.get_skill_level("scavenger"))
	var scrap_gain: int = int(round(float(randi_range(sr.x, sr.y)) * scav_mult))
	_haul_scrap += scrap_gain
	var pop_y: float = -34.0
	_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.scrap", [scrap_gain]), GOLD)
	pop_y -= 26.0

	var kind: String = container.kind
	if kind == "rescue" and not _rescue_target_id.is_empty():
		_haul_rescued = _rescue_target_id
		_play_sfx("wave_horn")
		_spawn_loot_popup(container.position + Vector2(0.0, pop_y),
			Loc.t("raid.pickup.rescue", [_rescue_target_id.to_upper()]), Color(1.0, 0.90, 0.34))
		pop_y -= 28.0
		# Rescued ally also hands over an emergency frag grenade
		_haul_grenades += 1
		_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.grenade"), Color(1.0, 0.54, 0.24))
		return

	if kind == "blueprint":
		var bp_cand: String = GameState.pick_next_blueprint_candidate()
		if not bp_cand.is_empty():
			_haul_blueprint = bp_cand
			var winfo: Dictionary = GameData.WEAPONS.get(bp_cand, {})
			var wname: String = Loc.t(String(winfo.get("name_key", bp_cand)))
			_play_sfx("wave_horn")
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y),
				Loc.t("raid.pickup.blueprint", [wname]), CYAN)
			pop_y -= 28.0
		_haul_molotovs += 1
		_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.molotov"), Color(1.0, 0.56, 0.18))
		pop_y -= 26.0

	var ammo_roll: float = float(_zone.get("ammo_chance", 0.45)) + (0.40 if kind == "ammo_case" else 0.0)
	if randf() < ammo_roll:
		var wid: String = _player.weapon_id if _player != null else GameState.get_active_weapon_id()
		var ammo_amt: int = maxi(8, int(round(float(GameState.get_ammo_pack_amount(wid)) * 0.75)))
		_haul_ammo += ammo_amt
		if _player != null:
			_player.reserve += ammo_amt
		_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.ammo", [ammo_amt]), CYAN)
		pop_y -= 26.0

	if kind == "medbox" or (randf() < 0.25 and _player_hp < PLAYER_MAX_HP - 10.0):
		var heal: float = minf(38.0, PLAYER_MAX_HP - _player_hp)
		if heal > 1.0:
			_player_hp += heal
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.medkit", [int(round(heal))]), GOOD)
			pop_y -= 26.0

	var rep_roll: float = float(_zone.get("repair_chance", 0.30)) + (0.35 if kind == "trunk" else 0.0)
	if randf() < rep_roll:
		var rep_amt: float = float(randi_range(40, 85))
		_haul_repair += rep_amt
		_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.repair", [int(round(rep_amt))]), GOOD)
		pop_y -= 26.0

	var trap_roll: float = float(_zone.get("trap_chance", 0.20)) + (0.25 if kind == "ammo_case" else 0.0)
	if randf() < trap_roll:
		var r_pick: float = randf()
		if r_pick < 0.35:
			_haul_mines += 1
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.mine"), Color(1.0, 0.54, 0.26))
		elif r_pick < 0.62:
			_haul_spikes += 1
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.spikes"), Color(0.84, 0.88, 0.94))
		elif r_pick < 0.82:
			_haul_grenades += 1
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.grenade"), Color(1.0, 0.52, 0.22))
		else:
			_haul_molotovs += 1
			_spawn_loot_popup(container.position + Vector2(0.0, pop_y), Loc.t("raid.pickup.molotov"), Color(1.0, 0.62, 0.18))


func _spawn_loot_popup(pos: Vector2, text: String, col: Color) -> void:
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_floating_text(pos, text, col)


func _update_zombies(dt: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var ppos: Vector2 = _player.position
	for z in _zombies.duplicate():
		if z == null or not is_instance_valid(z):
			_zombies.erase(z)
			continue
		if not z.is_alive:
			continue
		z.tick_chase(dt, ppos, _bounds, 340.0)


func _update_projectiles(dt: float) -> void:
	var empty_crates: Array = []
	for rocket in _rockets.duplicate():
		if rocket == null or not is_instance_valid(rocket) or not bool(rocket.get("is_active")):
			_rockets.erase(rocket)
			continue
		rocket.call("tick_projectile", dt, _zombies, empty_crates)
		if not is_instance_valid(rocket) or not bool(rocket.get("is_active")):
			_rockets.erase(rocket)

	var hit_cb := Callable(self, "_on_flame_hit")
	for flame in _flames.duplicate():
		if flame == null or not is_instance_valid(flame) or not bool(flame.get("is_active")):
			_flames.erase(flame)
			continue
		flame.call("tick_flame", dt, _zombies, empty_crates, hit_cb)
		if not is_instance_valid(flame) or not bool(flame.get("is_active")):
			_flames.erase(flame)

	for th in _throwables.duplicate():
		if th == null or not is_instance_valid(th) or not bool(th.get("is_active")):
			_throwables.erase(th)
			continue
		th.call("tick_thrown", dt)
		if not is_instance_valid(th) or not bool(th.get("is_active")):
			_throwables.erase(th)

	var empty_barrels: Array = []
	var pool_cb := Callable(self, "_on_fire_pool_damage")
	for pool in _fire_pools.duplicate():
		if pool == null or not is_instance_valid(pool) or not bool(pool.get("is_active")):
			_fire_pools.erase(pool)
			continue
		pool.call("tick_pool", dt, _zombies, empty_barrels, pool_cb)
		if not is_instance_valid(pool) or not bool(pool.get("is_active")):
			_fire_pools.erase(pool)


func try_throw(kind: String) -> bool:
	if not _running or _paused or _finished:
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
	var cd: float = float(info.get("cooldown", 3.5))
	if kind == "grenade":
		_grenade_cd = cd
	else:
		_molotov_cd = cd

	var origin: Vector2 = _player.get_muzzle_pos() if (_player != null and is_instance_valid(_player)) else _extract_pos
	var target: Vector2 = Vector2(
		clampf(_aim_pos.x, _bounds.position.x, _bounds.end.x),
		clampf(_aim_pos.y, _bounds.position.y, _bounds.end.y)
	)
	var radius: float = float(info.get("radius", info.get("pool_radius", 130.0)))
	var proj := WtoBattleExtras.ThrownProjectile.new()
	proj.name = "RaidThrown_%s_%d" % [kind, _throwables.size()]
	var parent_n: Node = _vfx_layer if (_vfx_layer != null and is_instance_valid(_vfx_layer)) else self
	parent_n.add_child(proj)
	proj.setup(origin, target, kind, radius)
	proj.detonated.connect(_on_throwable_detonated)
	_throwables.append(proj)
	_play_sfx("melee")
	return true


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
		if _world != null and is_instance_valid(_world):
			var pool := WtoBattleExtras.FirePool.new()
			pool.name = "RaidFirePool_%d" % _fire_pools.size()
			_world.add_child(pool)
			pool.setup(pos, pool_r, pool_dur, pool_dps, burn_dps, burn_dur, slow_m)
			_fire_pools.append(pool)
		for z in _zombies.duplicate():
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			if pos.distance_to(z.position) <= pool_r + float(z.hit_radius):
				z.alert_to_raid()
				z.take_damage(impact_dmg, false, 14.0, false, 0.5)
				z.apply_burn(burn_dps, burn_dur)
				if _vfx != null and is_instance_valid(_vfx):
					_vfx.spawn_damage_number(z.get_body_pos(), int(round(impact_dmg)), false, false)
	else:
		var dmg: float = float(info.get("damage", 185.0)) * float(_mods.get("damage_mult", 1.0))
		var radius: float = float(info.get("radius", 170.0))
		_play_sfx("rpg_boom")
		_apply_splash(pos, radius, dmg)
		# Explosion alerts nearby zombies
		for z in _zombies:
			if z != null and is_instance_valid(z) and z.is_alive:
				if z.position.distance_to(pos) <= 520.0:
					z.alert_to_raid()


func _on_fire_pool_damage(pos: Vector2, dmg: float) -> void:
	GameState.record_combat_stat(dmg)
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.spawn_damage_number(pos, int(round(dmg)), false, false)


func _update_laser() -> void:
	if _laser_layer == null or not is_instance_valid(_laser_layer):
		return
	var beams: Array[Dictionary] = []
	if _running and not _paused and not _finished and _player != null and _player.has_laser_sight() and not _player.is_reloading:
		var origin: Vector2 = _player.get_laser_origin()
		var to_m: Vector2 = _aim_pos - origin
		var dir: Vector2 = to_m.normalized() if to_m.length_squared() > 16.0 else _player.get_laser_dir()
		var best_dist: float = 1200.0
		var end_pt: Vector2 = origin + dir * best_dist
		var hit_any: bool = false
		for z in _zombies:
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			var zres: Dictionary = z.check_ray_hit(origin, dir, best_dist, 2.0)
			if bool(zres.get("hit", false)):
				var zd: float = float(zres.get("dist", best_dist))
				if zd < best_dist:
					best_dist = zd
					end_pt = zres.get("pos", z.get_body_pos())
					hit_any = true
		beams.append({"origin": origin, "end": end_pt, "hit": hit_any})
	_laser_layer.set_beams(beams)


# ------------------------------------------------------------------ combat

func _on_player_fired(_shooter: Node2D, weapon_id: String, muzzle_pos: Vector2,
		target_pos: Vector2, stats: Dictionary) -> void:
	if not _running or _paused or _finished:
		return
	var damage: float = float(stats.get("damage", 10.0)) * float(_mods.get("damage_mult", 1.0))
	var pellets: int = maxi(1, int(stats.get("pellets", 1)))
	var spread_deg: float = float(stats.get("spread_deg", 2.0))
	var pierce: int = maxi(1, int(stats.get("pierce", 1)))
	var blast: float = float(stats.get("blast_radius", 0.0))
	var headshot_mult: float = float(stats.get("headshot_mult", 2.0))
	var knockback: float = float(stats.get("knockback", 8.0))
	var burn_dps: float = float(stats.get("burn_dps", 0.0))
	var burn_dur: float = float(stats.get("burn_duration", 0.0))
	var max_range: float = float(stats.get("max_range", MAX_SHOT_DIST))
	var has_fh: bool = bool(stats.get("has_flash_hider", false))
	var base_dir: Vector2 = (target_pos - muzzle_pos).normalized()
	if base_dir.length_squared() < 0.001:
		base_dir = Vector2.RIGHT

	_play_sfx(String(stats.get("sfx", weapon_id)))
	# Gunshot noise alerts nearby patrol zombies (flash hider reduces noise radius!)
	var noise_radius: float = 340.0 if has_fh else 540.0
	if _player != null:
		for z in _zombies:
			if z != null and is_instance_valid(z) and z.is_alive and not z.raid_alerted:
				if z.position.distance_to(_player.position) <= noise_radius:
					z.alert_to_raid()

	if weapon_id == "rpg":
		_vfx.spawn_muzzle_flash(muzzle_pos, base_dir, 1.45)
		_shake(0.22)
		var rocket := WtoBattleExtras.RocketProjectile.new()
		_vfx_layer.add_child(rocket)
		rocket.setup(muzzle_pos, target_pos, damage, maxf(110.0, blast))
		rocket.detonated.connect(_on_rocket_detonated)
		_rockets.append(rocket)
		return

	if weapon_id == "flamethrower":
		_vfx.spawn_muzzle_flash(muzzle_pos, base_dir, 0.48)
		_shake(0.03)
		for _p in pellets:
			var fdir: Vector2 = base_dir.rotated(deg_to_rad(randf_range(-spread_deg * 0.55, spread_deg * 0.55)))
			var packet := WtoBattleExtras.FlamePacket.new()
			_vfx_layer.add_child(packet)
			packet.setup(muzzle_pos + fdir * 8.0, fdir, damage, burn_dps, burn_dur, max_range)
			_flames.append(packet)
		return

	if not has_fh:
		_vfx.spawn_muzzle_flash(muzzle_pos, base_dir, 1.35 if weapon_id == "sniper" else 1.0)
	_vfx.spawn_shell_casing(muzzle_pos)
	_shake(0.14 if weapon_id == "sniper" else (0.10 if weapon_id == "shotgun" else 0.05))

	var tracer_col: Color = Color(1.0, 0.96, 0.78) if weapon_id == "sniper" else Color(1.0, 0.88, 0.56)
	var tracer_w: float = 3.0 if weapon_id == "sniper" else (1.4 if pellets > 1 else 2.2)
	for _p in pellets:
		var dir: Vector2 = base_dir.rotated(deg_to_rad(randf_range(-spread_deg * 0.5, spread_deg * 0.5)))
		_resolve_shot(muzzle_pos, dir, damage, pierce, headshot_mult, knockback, tracer_col, tracer_w, max_range)


func _resolve_shot(origin: Vector2, dir: Vector2, damage: float, pierce: int,
		headshot_mult: float, knockback: float, tracer_col: Color, tracer_w: float, max_range: float) -> void:
	var hits: Array[Dictionary] = []
	for z in _zombies:
		if z == null or not is_instance_valid(z) or not z.is_alive:
			continue
		var res: Dictionary = z.check_ray_hit(origin, dir, max_range, 4.0)
		if bool(res.get("hit", false)):
			var e: Dictionary = res.duplicate()
			e["zombie"] = z
			hits.append(e)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("dist", 9999.0)) < float(b.get("dist", 9999.0)))

	var end_pt: Vector2 = origin + dir * max_range
	var applied: int = 0
	for hit in hits:
		if applied >= pierce:
			break
		var z: WtoZombie = hit.get("zombie")
		if z == null or not is_instance_valid(z) or not z.is_alive:
			continue
		var hit_pos: Vector2 = hit.get("pos", z.get_body_pos())
		var is_head: bool = String(hit.get("part", "body")) == "head"
		var amount: float = damage * (headshot_mult if is_head else 1.0)
		var crit: bool = randf() < float(_mods.get("crit_chance", 0.0))
		if crit:
			amount *= maxf(1.0, float(_mods.get("crit_mult", 1.6)))
		z.alert_to_raid()
		z.take_damage(amount, is_head, knockback, crit)
		if is_head:
			_play_sfx("headshot")
		GameState.record_combat_stat(amount)
		_vfx.spawn_damage_number(hit_pos, int(round(amount)), crit or is_head, false)
		_vfx.spawn_blood(hit_pos, dir, is_head or crit)
		end_pt = hit_pos
		applied += 1
	_vfx.spawn_tracer(origin, end_pt, tracer_col, tracer_w)


func _on_rocket_detonated(rocket: Node2D, pos: Vector2, radius: float, damage: float, direct_target: Node2D) -> void:
	_rockets.erase(rocket)
	if direct_target is WtoZombie and is_instance_valid(direct_target) and (direct_target as WtoZombie).is_alive:
		(direct_target as WtoZombie).take_damage(damage * 0.35, false, 55.0, true)
	_apply_splash(pos, radius, damage)


func _on_flame_hit(target: Node2D, hit_pos: Vector2, damage: float, burn_dps: float, burn_dur: float) -> void:
	if not (target is WtoZombie) or not is_instance_valid(target):
		return
	var z: WtoZombie = target as WtoZombie
	if not z.is_alive:
		return
	z.alert_to_raid()
	z.take_damage(damage, false, 2.0, false)
	if burn_dps > 0.0 and burn_dur > 0.0 and z.is_alive:
		z.apply_burn(burn_dps, burn_dur)
	GameState.record_combat_stat(damage)
	_vfx.spawn_damage_number(hit_pos, int(round(damage)), false, false)


func _apply_splash(center: Vector2, radius: float, damage: float) -> void:
	_vfx.spawn_explosion(center, radius)
	_shake(0.28)
	_play_sfx("explosion")
	for z in _zombies.duplicate():
		if z == null or not is_instance_valid(z) or not z.is_alive:
			continue
		var dist: float = center.distance_to(z.get_body_pos())
		if dist > radius + z.hit_radius:
			continue
		var falloff: float = 1.0 - clampf(dist / maxf(1.0, radius), 0.0, 1.0) * 0.55
		var dmg: float = damage * falloff
		z.alert_to_raid()
		z.take_damage(dmg, false, 45.0, true)
		_vfx.spawn_damage_number(z.get_body_pos(), int(round(dmg)), false, false)


func _on_melee_shoved(origin: Vector2, radius: float, damage: float) -> void:
	_vfx.spawn_melee_arc(origin, radius)
	_shake(0.12)
	var hit_any: bool = false
	for z in _zombies.duplicate():
		if z == null or not is_instance_valid(z) or not z.is_alive:
			continue
		if origin.distance_to(z.get_body_pos()) <= radius + z.hit_radius + 14.0:
			z.take_damage(damage, false, 180.0, true)
			z.apply_stun(0.55)
			hit_any = true
	if hit_any:
		_play_sfx("melee")


func _on_zombie_attacked(_zombie: WtoZombie, damage: float, _hit_pos: Vector2) -> void:
	_damage_player(damage * 1.15)


func _on_zombie_spit(origin: Vector2, target_pos: Vector2, damage: float) -> void:
	if not _running or _finished:
		return
	_vfx.spawn_acid_glob(origin, target_pos, Callable(self, "_on_acid_hit").bind(target_pos, damage))


func _on_acid_hit(impact_pos: Vector2, damage: float) -> void:
	if _player != null and is_instance_valid(_player) and _player.position.distance_to(impact_pos) <= 72.0:
		_damage_player(damage * 0.65)


func _on_zombie_exploded(pos: Vector2, radius: float, damage: float, _source: WtoZombie) -> void:
	_vfx.spawn_explosion(pos, radius)
	_shake(0.32)
	_play_sfx("explosion")
	if _player != null and is_instance_valid(_player) and _player.position.distance_to(pos) <= radius:
		_damage_player(damage * 0.55)


func _on_zombie_died(zombie: WtoZombie, was_headshot: bool, scrap_reward: int) -> void:
	_zombies.erase(zombie)
	_zombies_killed += 1
	GameState.total_kills += 1
	if was_headshot:
		GameState.total_headshots += 1
	if scrap_reward > 0:
		var drop: int = maxi(2, int(round(float(scrap_reward) * 0.75)))
		_haul_scrap += drop
		_spawn_loot_popup(zombie.get_body_pos(), "+%d" % drop, GOLD)


func _damage_player(amount: float) -> void:
	if _finished or _invuln_timer > 0.0 or amount <= 0.0:
		return
	_player_hp = maxf(0.0, _player_hp - amount)
	_damage_flash = 0.85
	_invuln_timer = 0.42
	_shake(0.22)
	_play_sfx("barricade_hit")
	if _player_hp <= 0.0:
		_finish_raid(false)


# ------------------------------------------------------------------ finish & UI

func finish_raid_for_test(extracted: bool) -> Dictionary:
	return _finish_raid(extracted, true)


func _finish_raid(extracted: bool, headless_skip_ui: bool = false) -> Dictionary:
	if _finished:
		return {}
	_finished = true
	_running = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var sweep_bonus: int = 0
	if extracted and _containers_total > 0 and float(_containers_opened) / float(_containers_total) >= 0.60:
		sweep_bonus = int(round(float(_haul_scrap) * 0.20))
	var result := {
		"zone_id": _zone_id,
		"extracted": extracted,
		"scrap": _haul_scrap,
		"extract_bonus": sweep_bonus,
		"ammo": _haul_ammo,
		"repair": _haul_repair,
		"landmine": _haul_mines,
		"spike_strip": _haul_spikes,
		"grenade": _haul_grenades,
		"molotov": _haul_molotovs,
		"blueprint_weapon": _haul_blueprint,
		"rescued_survivor": _haul_rescued,
		"containers_opened": _containers_opened,
		"containers_total": _containers_total,
		"zombies_killed": _zombies_killed,
	}
	GameState.apply_raid_rewards(result)
	if not headless_skip_ui:
		_open_summary(result)
	else:
		raid_finished.emit(result)
	return result


func _open_summary(result: Dictionary) -> void:
	if _summary_panel != null and is_instance_valid(_summary_panel):
		return
	var panel := RaidSummaryOverlay.new()
	panel.name = "RaidSummaryOverlay"
	_overlay_layer.add_child(panel)
	panel.setup(result)
	panel.confirmed.connect(func() -> void:
		if _summary_panel != null and is_instance_valid(_summary_panel):
			_summary_panel.queue_free()
		_summary_panel = null
		raid_finished.emit(result)
	)
	_summary_panel = panel


func _open_pause() -> void:
	if _pause_panel != null:
		return
	_paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.02, 0.03, 0.72)
	overlay.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400.0, 0.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.065, 0.06, 0.98)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.content_margin_left = 28.0
	st.content_margin_right = 28.0
	st.content_margin_top = 24.0
	st.content_margin_bottom = 24.0
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var title := Label.new()
	title.text = Loc.t("pause.title").to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)

	var resume := _make_btn(Loc.t("pause.resume"), true)
	resume.pressed.connect(func() -> void:
		_play_ui_click()
		_close_pause()
	)
	box.add_child(resume)

	var retreat := _make_btn(Loc.t("summary.return_camp"), false)
	retreat.pressed.connect(func() -> void:
		_play_ui_click()
		_close_pause()
		_finish_raid(false)
	)
	box.add_child(retreat)

	var main_btn := _make_btn(Loc.t("pause.main_menu"), false)
	main_btn.pressed.connect(func() -> void:
		_play_ui_click()
		_close_pause()
		return_to_title.emit()
	)
	box.add_child(main_btn)

	_overlay_layer.add_child(overlay)
	_pause_panel = overlay


func _close_pause() -> void:
	if _pause_panel != null and is_instance_valid(_pause_panel):
		_pause_panel.queue_free()
	_pause_panel = null
	_paused = false
	if _running and not _finished:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _open_raid_tutorial() -> void:
	if _tutorial_panel != null and is_instance_valid(_tutorial_panel):
		return
	_paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var ov := TutorialOverlay.new()
	ov.name = "RaidTutorialOverlay"
	_overlay_layer.add_child(ov)
	ov.setup([{
		"title": Loc.t("tut.raid.title"),
		"what": Loc.t("tut.raid.what"),
		"why": Loc.t("tut.raid.why"),
		"how": Loc.t("tut.raid.how"),
	}])
	ov.finished.connect(func() -> void:
		_tutorial_panel = null
		GameState.tutorial_raid_done = true
		GameState.save_game()
		_paused = false
		if _running and not _finished:
			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		_spawn_raid_task_strip()
	)
	_tutorial_panel = ov


func _spawn_raid_task_strip() -> void:
	if _task_strip != null and is_instance_valid(_task_strip):
		return
	if _hud_layer == null or not is_instance_valid(_hud_layer):
		return
	var strip := TutorialOverlay.LiveTaskStrip.new()
	strip.name = "RaidLiveTasks"
	strip.anchor_pos = Vector2(1460.0, 22.0)
	strip.setup_tasks([
		Loc.t("tut.raid.task1"),
		Loc.t("tut.raid.task2"),
		Loc.t("tut.raid.task3"),
	])
	_hud_layer.add_child(strip)
	_task_strip = strip


func _make_btn(txt: String, accent: bool) -> Button:
	var btn := Button.new()
	btn.text = txt.to_upper()
	btn.custom_minimum_size = Vector2(0.0, 46.0)
	btn.add_theme_font_size_override("font_size", 16)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.46, 0.12, 0.10, 1.0) if accent else Color(0.14, 0.13, 0.12, 1.0)
	st.border_color = GOLD if accent else Color(0.36, 0.34, 0.30, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hv.bg_color = st.bg_color.lightened(0.12)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	return btn


func _update_visuals() -> void:
	var dusk_frac: float = clampf(1.0 - (_time_left / maxf(1.0, _duration)), 0.0, 1.0)
	if _dusk_draw != null:
		_dusk_draw.set_state(dusk_frac, _damage_flash, _horde_triggered)
	if _hud_draw != null and _player != null:
		var prompt: String = ""
		var action_progress: float = 0.0
		var action_kind: String = ""
		if _extract_progress > 0.01:
			prompt = Loc.t("raid.hud.extracting", [int(round(_extract_progress * 100.0))])
			action_progress = _extract_progress
			action_kind = "extract"
		elif _active_container != null:
			if _search_progress > 0.01:
				prompt = Loc.t("raid.hud.searching_pct", [int(round(_search_progress * 100.0))])
				action_progress = _search_progress
				action_kind = "search"
			else:
				prompt = Loc.t("raid.hud.search_hint")
				action_progress = 0.0
				action_kind = "hint"
		var objectives: Array[Dictionary] = []
		for c in _containers:
			if c == null or not is_instance_valid(c) or c.opened:
				continue
			if c.kind == "rescue":
				objectives.append({"pos": c.position, "label": "SOS " + c.special_label, "color": Color(1.0, 0.90, 0.24, 0.96)})
			elif c.kind == "blueprint":
				objectives.append({"pos": c.position, "label": Loc.t("raid.tag.blueprint"), "color": Color(0.32, 0.92, 1.0, 0.96)})
		_hud_draw.update_hud({
			"hp": _player_hp,
			"max_hp": PLAYER_MAX_HP,
			"stamina": _stamina,
			"time_left": _time_left,
			"horde": _horde_triggered,
			"scrap": _haul_scrap,
			"ammo": _haul_ammo,
			"repair": int(round(_haul_repair)),
			"traps": _haul_mines + _haul_spikes,
			"opened": _containers_opened,
			"total": _containers_total,
			"weapon_name": String(_player.stats.get("name", "")),
			"mag": _player.mag,
			"mag_size": int(_player.stats.get("mag_size", 1)),
			"reserve": _player.reserve,
			"reloading": _player.is_reloading,
			"prompt": prompt,
			"action_progress": action_progress,
			"action_kind": action_kind,
			"mouse": get_viewport().get_mouse_position(),
			"player_pos": _player.position,
			"extract_pos": _extract_pos,
			"objectives": objectives,
			"grenade_count": GameState.get_throwable_count("grenade"),
			"molotov_count": GameState.get_throwable_count("molotov"),
			"grenade_cd": _grenade_cd,
			"molotov_cd": _molotov_cd,
			"show_crosshair": _running and not _paused and not _finished,
			"zone_name": Loc.t(String(_zone.get("name_key", ""))),
		})


func _shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func _update_camera_shake() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var base := Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5)
	if _trauma <= 0.01:
		_camera.position = base
		return
	var mag: float = _trauma * _trauma * 18.0
	_camera.position = base + Vector2(randf_range(-mag, mag), randf_range(-mag, mag))


func _play_sfx(sfx_name: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", sfx_name)


func _play_ui_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


# ============================================================ inner classes

class LootContainer extends Node2D:
	var kind: String = "crate"
	var special_label: String = ""
	var opened: bool = false
	var _search_ratio: float = 0.0
	var _time: float = 0.0

	func setup(world_pos: Vector2, p_kind: String) -> void:
		position = world_pos
		kind = p_kind
		opened = false
		_search_ratio = 0.0
		_time = randf() * TAU
		queue_redraw()

	func set_search_ratio(r: float) -> void:
		if absf(_search_ratio - r) > 0.01:
			_search_ratio = clampf(r, 0.0, 1.0)
			queue_redraw()

	func mark_opened() -> void:
		opened = true
		_search_ratio = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not opened:
			_time += delta
			queue_redraw()

	func _draw() -> void:
		var ink := Color(0.06, 0.06, 0.06, 0.96)
		# Ground shadow
		draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 34.0, Color(0.0, 0.0, 0.0, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Pulsing golden loot beacon while unopened
		if not opened:
			var pulse: float = 0.55 + 0.45 * sin(_time * 4.5)
			var ring_col := Color(0.98, 0.78, 0.24, 0.35 + 0.35 * pulse)
			if kind == "ammo_case":
				ring_col = Color(0.45, 0.85, 1.0, 0.35 + 0.35 * pulse)
			elif kind == "medbox":
				ring_col = Color(0.46, 0.94, 0.48, 0.35 + 0.35 * pulse)
			elif kind == "blueprint":
				ring_col = Color(0.32, 0.92, 1.0, 0.50 + 0.42 * pulse)
			elif kind == "rescue":
				ring_col = Color(1.0, 0.90, 0.24, 0.55 + 0.42 * pulse)
			draw_arc(Vector2(0.0, 2.0), 34.0 + pulse * 6.0, 0.0, TAU, 26, ring_col, 3.0 if (kind == "blueprint" or kind == "rescue") else 2.4, true)
			if kind == "blueprint" or kind == "rescue":
				var font_b: Font = ThemeDB.fallback_font
				var tag_txt: String = ("SOS · " + special_label) if kind == "rescue" else Loc.t("raid.tag.blueprint")
				draw_rect(Rect2(-54.0, -76.0, 108.0, 20.0), Color(0.05, 0.06, 0.08, 0.86))
				draw_rect(Rect2(-54.0, -76.0, 108.0, 20.0), ring_col, false, 1.6)
				draw_string(font_b, Vector2(-54.0, -61.0), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, 108.0, 11, ring_col)

		if kind == "rescue":
			if not opened:
				# Stranded survivor kneeling behind cover waving a bright SOS flare
				draw_circle(Vector2(0.0, -34.0), 11.0, Color(0.84, 0.68, 0.54, 1.0))
				draw_arc(Vector2(0.0, -34.0), 11.0, 0.0, TAU, 16, ink, 2.2, true)
				draw_rect(Rect2(-13.0, -23.0, 26.0, 24.0), Color(0.28, 0.38, 0.30, 1.0))
				draw_rect(Rect2(-13.0, -23.0, 26.0, 24.0), ink, false, 2.2)
				# Waving SOS signal flare
				var flare_x: float = 16.0 + sin(_time * 8.0) * 5.0
				draw_line(Vector2(10.0, -18.0), Vector2(flare_x, -38.0), ink, 3.5, true)
				draw_circle(Vector2(flare_x, -42.0), 7.5, Color(1.0, 0.42, 0.14, 0.88))
				draw_circle(Vector2(flare_x, -42.0), 4.0, Color(1.0, 0.96, 0.64, 1.0))
			if _search_ratio > 0.01:
				draw_circle(Vector2(0.0, -96.0), 16.0, Color(0.06, 0.06, 0.06, 0.85))
				draw_arc(Vector2(0.0, -96.0), 13.0, -PI * 0.5, -PI * 0.5 + TAU * _search_ratio,
					24, Color(1.0, 0.90, 0.32, 1.0), 4.0, true)
			return

		var dim: float = 0.48 if opened else 1.0
		var body_col := Color(0.56, 0.40, 0.22, 1.0)
		var top_col := Color(0.68, 0.50, 0.28, 1.0)
		match kind:
			"ammo_case":
				body_col = Color(0.24, 0.34, 0.22, 1.0)
				top_col = Color(0.32, 0.44, 0.28, 1.0)
			"medbox":
				body_col = Color(0.84, 0.82, 0.78, 1.0)
				top_col = Color(0.94, 0.92, 0.88, 1.0)
			"blueprint":
				body_col = Color(0.14, 0.34, 0.48, 1.0)
				top_col = Color(0.24, 0.54, 0.72, 1.0)
			"locker":
				body_col = Color(0.34, 0.38, 0.42, 1.0)
				top_col = Color(0.46, 0.50, 0.54, 1.0)
			"trunk":
				body_col = Color(0.42, 0.30, 0.24, 1.0)
				top_col = Color(0.54, 0.38, 0.30, 1.0)
		body_col = Color(body_col.r * dim, body_col.g * dim, body_col.b * dim, 1.0)
		top_col = Color(top_col.r * dim, top_col.g * dim, top_col.b * dim, 1.0)

		# Hand-drawn isometric box silhouette
		var front := Rect2(-24.0, -28.0, 48.0, 30.0)
		var lid := PackedVector2Array([
			Vector2(-24.0, -28.0), Vector2(-14.0, -38.0),
			Vector2(30.0, -38.0), Vector2(24.0, -28.0),
		])
		draw_rect(front, body_col)
		draw_colored_polygon(lid, top_col)
		draw_rect(front, ink, false, 2.4)
		draw_polyline(PackedVector2Array([lid[0], lid[1], lid[2], lid[3], lid[0]]), ink, 2.2, true)
		if kind == "medbox":
			var red := Color(0.82 * dim, 0.14 * dim, 0.12 * dim, 1.0)
			draw_rect(Rect2(-4.0, -22.0, 8.0, 18.0), red)
			draw_rect(Rect2(-9.0, -17.0, 18.0, 8.0), red)
		elif kind == "ammo_case":
			draw_rect(Rect2(-14.0, -18.0, 28.0, 5.0), Color(0.92 * dim, 0.74 * dim, 0.24 * dim, 1.0))
		else:
			draw_line(Vector2(-20.0, -13.0), Vector2(20.0, -13.0), ink, 1.8)
			draw_rect(Rect2(-5.0, -17.0, 10.0, 7.0), Color(0.85 * dim, 0.72 * dim, 0.30 * dim, 1.0))

		# Radial search progress arc when player holds E
		if _search_ratio > 0.01:
			draw_circle(Vector2(0.0, -54.0), 16.0, Color(0.06, 0.06, 0.06, 0.85))
			draw_arc(Vector2(0.0, -54.0), 13.0, -PI * 0.5, -PI * 0.5 + TAU * _search_ratio,
				24, Color(0.98, 0.80, 0.28, 1.0), 4.0, true)


class ExtractPad extends Node2D:
	var radius: float = 92.0
	var _progress: float = 0.0
	var _inside: bool = false
	var _ready: bool = false
	var _time: float = 0.0

	func set_state(prog: float, inside: bool, ready_flag: bool) -> void:
		_progress = clampf(prog, 0.0, 1.0)
		_inside = inside
		_ready = ready_flag
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
		var base_col := Color(0.32, 0.90, 0.44, 0.24 + 0.14 * pulse) if (_ready or _inside) else Color(0.92, 0.76, 0.30, 0.18 + 0.10 * pulse)
		var edge_col := Color(0.42, 0.98, 0.52, 0.88) if (_ready or _inside) else Color(0.96, 0.78, 0.32, 0.72)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, radius, base_col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, edge_col, 3.5, true)
		if _progress > 0.01:
			draw_arc(Vector2.ZERO, radius - 8.0, -PI * 0.5, -PI * 0.5 + TAU * _progress, 36,
				Color(0.98, 0.96, 0.68, 0.98), 6.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Extraction beacon flares at 4 corners + readable ground label
		for ang in [0.4, 2.7, 3.5, 5.8]:
			var fp := Vector2(cos(ang) * radius * 0.92, sin(ang) * radius * 0.56)
			draw_circle(fp, 5.0, edge_col)
			draw_circle(fp, 11.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.25))
		var font: Font = ThemeDB.fallback_font
		draw_rect(Rect2(-66.0, -13.0, 132.0, 24.0), Color(0.04, 0.05, 0.04, 0.78))
		draw_string(font, Vector2(-66.0, 4.0), Loc.t("raid.hud.extract_zone"),
			HORIZONTAL_ALIGNMENT_CENTER, 132.0, 12, edge_col)


class DuskLayer extends Node2D:
	var _dusk: float = 0.0
	var _dmg: float = 0.0
	var _horde: bool = false
	var _time: float = 0.0

	func set_state(dusk: float, dmg: float, horde: bool) -> void:
		_dusk = clampf(dusk, 0.0, 1.0)
		_dmg = clampf(dmg, 0.0, 1.0)
		_horde = horde
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		if _horde or _dmg > 0.01:
			queue_redraw()

	func _draw() -> void:
		# Progressive golden-orange -> blood dusk sky wash as sunset approaches
		var tint_a: float = _dusk * 0.26
		if tint_a > 0.01:
			var col := Color(0.76, 0.34, 0.12, tint_a).lerp(Color(0.18, 0.06, 0.10, tint_a * 1.45), clampf((_dusk - 0.55) / 0.45, 0.0, 1.0))
			draw_rect(Rect2(0.0, 0.0, 1920.0, 1080.0), col)
		var danger_a: float = _dmg * 0.42
		if _horde:
			danger_a = maxf(danger_a, 0.16 + 0.10 * sin(_time * 6.0))
		if danger_a > 0.01:
			var rc := Color(0.88, 0.10, 0.08, danger_a)
			draw_rect(Rect2(0.0, 0.0, 1920.0, 44.0), rc)
			draw_rect(Rect2(0.0, 1036.0, 1920.0, 44.0), rc)
			draw_rect(Rect2(0.0, 44.0, 44.0, 992.0), rc)
			draw_rect(Rect2(1876.0, 44.0, 44.0, 992.0), rc)


class RaidHudDraw extends Node2D:
	var _data: Dictionary = {}

	func update_hud(d: Dictionary) -> void:
		_data = d
		queue_redraw()

	func _draw() -> void:
		if _data.is_empty():
			return
		var font: Font = ThemeDB.fallback_font
		var hp: float = float(_data.get("hp", 100.0))
		var max_hp: float = maxf(1.0, float(_data.get("max_hp", 100.0)))
		var stam: float = float(_data.get("stamina", 100.0))
		var t_left: float = float(_data.get("time_left", 60.0))
		var horde: bool = bool(_data.get("horde", false))

		# 1) Top-left: Health, Stamina & Backpack Haul card
		draw_rect(Rect2(24.0, 20.0, 350.0, 124.0), Color(0.05, 0.048, 0.046, 0.90))
		draw_rect(Rect2(24.0, 20.0, 350.0, 124.0), Color(0.46, 0.36, 0.26, 0.85), false, 2.0)
		draw_string(font, Vector2(38.0, 42.0), "%s  %d / %d" % [Loc.t("raid.hud.hp"), int(round(hp)), int(round(max_hp))],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.93, 0.88))
		draw_rect(Rect2(38.0, 49.0, 320.0, 14.0), Color(0.14, 0.08, 0.08, 1.0))
		var hp_col := Color(0.46, 0.86, 0.44) if (hp / max_hp) > 0.4 else Color(0.92, 0.24, 0.20)
		draw_rect(Rect2(38.0, 49.0, 320.0 * clampf(hp / max_hp, 0.0, 1.0), 14.0), hp_col)

		draw_rect(Rect2(38.0, 69.0, 320.0, 7.0), Color(0.10, 0.12, 0.14, 1.0))
		draw_rect(Rect2(38.0, 69.0, 320.0 * clampf(stam / 100.0, 0.0, 1.0), 7.0), Color(0.38, 0.78, 0.96))

		var haul_line := "%s: %d  ·  %s" % [
			Loc.t("hud.scrap"), int(_data.get("scrap", 0)),
			Loc.t("raid.hud.containers", [int(_data.get("opened", 0)), int(_data.get("total", 0))])
		]
		draw_string(font, Vector2(38.0, 102.0), haul_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.98, 0.80, 0.36))
		var haul2 := "+%d %s  ·  +%d %s  ·  +%d %s" % [
			int(_data.get("ammo", 0)), Loc.t("raid.hud.ammo_lbl"),
			int(_data.get("repair", 0)), Loc.t("hud.barricade"),
			int(_data.get("traps", 0)), Loc.t("raid.hud.traps_lbl"),
		]
		draw_string(font, Vector2(38.0, 128.0), haul2, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.76, 0.76, 0.72))

		# 2) Top-center: Sunset Timer + Zone Name
		var timer_rect := Rect2(760.0, 18.0, 400.0, 72.0)
		draw_rect(timer_rect, Color(0.05, 0.048, 0.046, 0.92))
		var urgent: bool = horde or t_left <= 15.0
		draw_rect(timer_rect, Color(0.94, 0.24, 0.20) if urgent else Color(0.94, 0.74, 0.32), false, 2.2)
		var mins: int = int(t_left) / 60
		var secs: int = int(t_left) % 60
		var main_txt: String = Loc.t("raid.hud.horde_alert") if horde else ("%02d:%02d  ·  %s" % [mins, secs, Loc.t("raid.hud.sunset")])
		draw_string(font, Vector2(760.0, 52.0), main_txt, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 22 if not horde else 18,
			Color(1.0, 0.36, 0.30) if urgent else Color(0.98, 0.80, 0.36))
		draw_string(font, Vector2(760.0, 76.0), String(_data.get("zone_name", "")).to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, 400.0, 13, Color(0.78, 0.76, 0.72))

		# 3) Directional compass chevrons around Rex for Extract Zone + SOS + Blueprint Cache
		var ppos: Vector2 = _data.get("player_pos", Vector2.ZERO)
		var epos: Vector2 = _data.get("extract_pos", Vector2.ZERO)
		if ppos.distance_to(epos) > 130.0 and (int(_data.get("opened", 0)) > 0 or urgent):
			var edir: Vector2 = (epos - ppos).normalized()
			var tip: Vector2 = ppos + Vector2(0.0, -64.0) + edir * 68.0
			var perp := Vector2(-edir.y, edir.x)
			var tri := PackedVector2Array([tip, tip - edir * 18.0 + perp * 10.0, tip - edir * 18.0 - perp * 10.0])
			draw_colored_polygon(tri, Color(0.38, 0.96, 0.50, 0.92))
			draw_string(font, tip + Vector2(-42.0, -14.0), Loc.t("raid.hud.extract_zone"),
				HORIZONTAL_ALIGNMENT_CENTER, 84.0, 11, Color(0.48, 0.98, 0.56))
		var objs: Variant = _data.get("objectives", [])
		if objs is Array:
			for obj_entry in (objs as Array):
				if not (obj_entry is Dictionary):
					continue
				var od: Dictionary = obj_entry as Dictionary
				var opos: Vector2 = od.get("pos", Vector2.ZERO)
				if ppos.distance_to(opos) <= 135.0:
					continue
				var odir: Vector2 = (opos - ppos).normalized()
				var otip: Vector2 = ppos + Vector2(0.0, -64.0) + odir * 84.0
				var operp := Vector2(-odir.y, odir.x)
				var ocol: Color = od.get("color", Color(1.0, 0.90, 0.24, 0.96))
				var otri := PackedVector2Array([otip, otip - odir * 16.0 + operp * 9.0, otip - odir * 16.0 - operp * 9.0])
				draw_colored_polygon(otri, ocol)
				draw_string(font, otip + Vector2(-48.0, -13.0), String(od.get("label", "")),
					HORIZONTAL_ALIGNMENT_CENTER, 96.0, 11, ocol)

		# 4) Center-bottom interaction prompt + chunky horizontal progress bar!
		var prompt: String = String(_data.get("prompt", ""))
		if not prompt.is_empty():
			var prog: float = clampf(float(_data.get("action_progress", 0.0)), 0.0, 1.0)
			var akind: String = String(_data.get("action_kind", "hint"))
			var is_extract: bool = (akind == "extract")
			var accent: Color = Color(0.38, 0.96, 0.50, 0.98) if is_extract else Color(0.98, 0.78, 0.30, 0.98)
			var bar_box := Rect2(680.0, 902.0, 560.0, 72.0)
			draw_rect(bar_box, Color(0.05, 0.048, 0.046, 0.94))
			draw_rect(bar_box, accent, false, 2.2)
			draw_string(font, Vector2(680.0, 932.0), prompt, HORIZONTAL_ALIGNMENT_CENTER, 560.0, 18,
				Color(0.86, 1.0, 0.88) if is_extract else Color(0.98, 0.94, 0.80))
			# Horizontal progress bar track + glowing fill
			var track := Rect2(704.0, 946.0, 512.0, 16.0)
			draw_rect(track, Color(0.12, 0.11, 0.10, 1.0))
			draw_rect(track, Color(0.36, 0.32, 0.26, 0.90), false, 1.4)
			if prog > 0.005:
				var fill_w: float = (track.size.x - 4.0) * prog
				draw_rect(Rect2(track.position.x + 2.0, track.position.y + 2.0, fill_w, track.size.y - 4.0), accent)
				draw_rect(Rect2(track.position.x + 2.0, track.position.y + 2.0, fill_w, 4.0), Color(1.0, 1.0, 1.0, 0.38))

		# 5) Bottom-left: Weapon ammo + controls bar
		draw_rect(Rect2(24.0, 954.0, 320.0, 100.0), Color(0.05, 0.048, 0.046, 0.90))
		draw_rect(Rect2(24.0, 954.0, 320.0, 100.0), Color(0.46, 0.36, 0.26, 0.85), false, 2.0)
		draw_string(font, Vector2(40.0, 982.0), String(_data.get("weapon_name", "")).to_upper(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.96, 0.94, 0.88))
		var ammo_txt: String = Loc.t("hud.reloading") if bool(_data.get("reloading", false)) \
			else "%d / %d   (%d)" % [int(_data.get("mag", 0)), int(_data.get("mag_size", 1)), int(_data.get("reserve", 0))]
		draw_string(font, Vector2(40.0, 1018.0), ammo_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.98, 0.80, 0.36))
		draw_string(font, Vector2(40.0, 1044.0), "[1]/[2]/[Q] · [R] · [SPACE]",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.62, 0.60, 0.56))

		draw_rect(Rect2(430.0, 1034.0, 1060.0, 28.0), Color(0.04, 0.04, 0.04, 0.78))
		draw_string(font, Vector2(430.0, 1053.0), Loc.t("raid.hud.controls"),
			HORIZONTAL_ALIGNMENT_CENTER, 1060.0, 12, Color(0.90, 0.88, 0.82, 0.96))

		# 5b) Bottom-right: Raid Tactical Gear ([G] Grenade & [F] Molotov)
		var tb_rect := Rect2(1576.0, 954.0, 320.0, 100.0)
		draw_rect(tb_rect, Color(0.05, 0.048, 0.046, 0.90))
		draw_rect(tb_rect, Color(0.46, 0.36, 0.26, 0.85), false, 2.0)
		draw_string(font, Vector2(1576.0, 976.0), Loc.t("tactical.raid_belt"),
			HORIZONTAL_ALIGNMENT_CENTER, 320.0, 11, Color(0.98, 0.80, 0.36))
		var g_cnt: int = int(_data.get("grenade_count", 0))
		var m_cnt: int = int(_data.get("molotov_count", 0))
		var g_cd: float = float(_data.get("grenade_cd", 0.0))
		var m_cd: float = float(_data.get("molotov_cd", 0.0))
		var g_box := Rect2(1588.0, 988.0, 144.0, 54.0)
		var m_box := Rect2(1740.0, 988.0, 144.0, 54.0)
		var g_ready: bool = g_cnt > 0 and g_cd <= 0.05
		var m_ready: bool = m_cnt > 0 and m_cd <= 0.05
		draw_rect(g_box, Color(0.18, 0.09, 0.07, 0.95) if g_ready else Color(0.09, 0.09, 0.09, 0.88))
		draw_rect(g_box, Color(0.84, 0.26, 0.16, 0.95) if g_ready else Color(0.32, 0.30, 0.28, 0.7), false, 2.0)
		var g_txt: String = ("[G] %.1fs" % g_cd) if g_cd > 0.05 else "[G] %s x%d" % [Loc.t("tactical.grenade.short"), g_cnt]
		draw_string(font, Vector2(1588.0, 1020.0), g_txt, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 13,
			Color(0.98, 0.80, 0.36) if g_ready else Color(0.56, 0.54, 0.50))
		draw_rect(m_box, Color(0.18, 0.10, 0.06, 0.95) if m_ready else Color(0.09, 0.09, 0.09, 0.88))
		draw_rect(m_box, Color(0.90, 0.48, 0.14, 0.95) if m_ready else Color(0.32, 0.30, 0.28, 0.7), false, 2.0)
		var m_txt: String = ("[F] %.1fs" % m_cd) if m_cd > 0.05 else "[F] %s x%d" % [Loc.t("tactical.molotov.short"), m_cnt]
		draw_string(font, Vector2(1740.0, 1020.0), m_txt, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 13,
			Color(0.98, 0.80, 0.36) if m_ready else Color(0.56, 0.54, 0.50))

		# 6) Reactive Crosshair
		if bool(_data.get("show_crosshair", false)):
			var m: Vector2 = _data.get("mouse", Vector2.ZERO)
			draw_arc(m, 11.0, 0.0, TAU, 20, Color(0.98, 0.82, 0.36, 0.92), 1.8, true)
			draw_line(m + Vector2(-18.0, 0.0), m + Vector2(-6.0, 0.0), Color(0.98, 0.82, 0.36, 0.95), 2.0)
			draw_line(m + Vector2(6.0, 0.0), m + Vector2(18.0, 0.0), Color(0.98, 0.82, 0.36, 0.95), 2.0)
			draw_line(m + Vector2(0.0, -18.0), m + Vector2(0.0, -6.0), Color(0.98, 0.82, 0.36, 0.95), 2.0)
			draw_line(m + Vector2(0.0, 6.0), m + Vector2(0.0, 18.0), Color(0.98, 0.82, 0.36, 0.95), 2.0)
			draw_circle(m, 2.0, Color(1.0, 0.28, 0.22, 0.96))


class RaidSummaryOverlay extends Control:
	signal confirmed()
	var _done: bool = false

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func setup(data: Dictionary) -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

		var veil := ColorRect.new()
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		veil.color = Color(0.02, 0.022, 0.028, 0.80)
		add_child(veil)

		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var extracted: bool = bool(data.get("extracted", false))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(640.0, 0.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.065, 0.062, 0.060, 0.98)
		st.border_color = Color(0.46, 0.88, 0.48, 0.95) if extracted else Color(0.92, 0.30, 0.24, 0.95)
		st.set_border_width_all(2)
		st.set_corner_radius_all(8)
		st.content_margin_left = 34.0
		st.content_margin_right = 34.0
		st.content_margin_top = 28.0
		st.content_margin_bottom = 26.0
		card.add_theme_stylebox_override("panel", st)
		center.add_child(card)

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 11)
		card.add_child(box)

		var title := Label.new()
		title.text = Loc.t("raid.summary.extracted" if extracted else "raid.summary.downed").to_upper()
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 30)
		title.add_theme_color_override("font_color", Color(0.48, 0.92, 0.50) if extracted else Color(0.96, 0.36, 0.28))
		box.add_child(title)

		var sub := Label.new()
		sub.text = Loc.t("raid.summary.extracted_sub" if extracted else "raid.summary.downed_sub")
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", Color(0.74, 0.72, 0.68))
		box.add_child(sub)

		var rule := ColorRect.new()
		rule.custom_minimum_size = Vector2(0.0, 2.0)
		rule.color = Color(0.54, 0.14, 0.11, 0.85)
		box.add_child(rule)

		var raw_scrap: int = int(data.get("scrap", 0))
		var secured_scrap: int = raw_scrap if extracted else int(round(float(raw_scrap) * 0.40))
		var bonus: int = int(data.get("extract_bonus", 0)) if extracted else 0
		var traps_total: int = (int(data.get("landmine", 0)) + int(data.get("spike_strip", 0))) if extracted else 0

		_add_row(box, Loc.t("raid.summary.containers"), "%d / %d" % [int(data.get("containers_opened", 0)), int(data.get("containers_total", 0))], Color(0.94, 0.92, 0.88))
		_add_row(box, Loc.t("raid.summary.zombies"), str(int(data.get("zombies_killed", 0))), Color(0.94, 0.92, 0.88))
		_add_row(box, Loc.t("raid.summary.scrap"), "+%d" % secured_scrap, Color(0.98, 0.78, 0.32))
		if bonus > 0:
			_add_row(box, Loc.t("raid.summary.bonus"), "+%d" % bonus, Color(0.52, 0.94, 0.48))
		if extracted and int(data.get("ammo", 0)) > 0:
			_add_row(box, Loc.t("raid.summary.ammo"), "+%d" % int(data.get("ammo", 0)), Color(0.48, 0.86, 0.98))
		if extracted and int(round(float(data.get("repair", 0.0)))) > 0:
			_add_row(box, Loc.t("raid.summary.repair"), "+%d HP" % int(round(float(data.get("repair", 0.0)))), Color(0.48, 0.92, 0.50))
		if traps_total > 0:
			_add_row(box, Loc.t("raid.summary.traps"), "+%d" % traps_total, Color(1.0, 0.58, 0.28))
		var throw_total: int = (int(data.get("grenade", 0)) + int(data.get("molotov", 0))) if extracted else 0
		if throw_total > 0:
			_add_row(box, Loc.t("raid.summary.throwables"), "+%d" % throw_total, Color(1.0, 0.52, 0.22))
		var bp_w: String = String(data.get("blueprint_weapon", ""))
		if extracted and not bp_w.is_empty():
			var winfo: Dictionary = GameData.WEAPONS.get(bp_w, {})
			var wname: String = Loc.t(String(winfo.get("name_key", bp_w)))
			_add_row(box, Loc.t("raid.summary.blueprint"), "%s (-35%%)" % wname, Color(0.44, 0.90, 1.0))
		var res_s: String = String(data.get("rescued_survivor", ""))
		if extracted and not res_s.is_empty():
			_add_row(box, Loc.t("raid.summary.rescued"), res_s.to_upper() + "!", Color(1.0, 0.90, 0.36))

		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0.0, 8.0)
		box.add_child(spacer)

		var btn := Button.new()
		btn.name = "ReturnToCampButton"
		btn.text = Loc.t("summary.return_camp").to_upper()
		btn.custom_minimum_size = Vector2(0.0, 50.0)
		btn.add_theme_font_size_override("font_size", 18)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.48, 0.12, 0.10, 1.0)
		bs.border_color = Color(0.96, 0.76, 0.34, 1.0)
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", bs)
		var hv: StyleBoxFlat = bs.duplicate() as StyleBoxFlat
		hv.bg_color = Color(0.62, 0.16, 0.13, 1.0)
		btn.add_theme_stylebox_override("hover", hv)
		btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
		btn.pressed.connect(_finish)
		box.add_child(btn)

	func _add_row(parent: VBoxContainer, k: String, v: String, col: Color) -> void:
		var row := HBoxContainer.new()
		parent.add_child(row)
		var l := Label.new()
		l.text = k
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.76, 0.74, 0.70))
		row.add_child(l)
		var rv := Label.new()
		rv.text = v
		rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rv.add_theme_font_size_override("font_size", 18)
		rv.add_theme_color_override("font_color", col)
		row.add_child(rv)

	func _input(event: InputEvent) -> void:
		if _done or not is_visible_in_tree():
			return
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
				get_viewport().set_input_as_handled()
				_finish()

	func _finish() -> void:
		if _done:
			return
		_done = true
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play_ui_click"):
			audio.call("play_ui_click")
		confirmed.emit()
