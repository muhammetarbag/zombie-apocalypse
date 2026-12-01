class_name NightBattle
extends Node2D

## One night on the 2.5D street arena.
## Builds the whole encounter in code: darkened night backdrop with dynamic 2D
## lighting, a y-sorted entity layer, the barricade line, allied survivors, the
## wave spawner, the projectile pool, the VFX layer and the tactical HUD.

signal night_survived(kills: int, headshots: int, scrap_earned: int)
signal shelter_fallen()
signal return_to_title()

const BACKDROP_JPG := "res://assets/art/bg_night_street.jpg"
const BACKDROP_PNG := "res://assets/art/bg_night_street.png"
const ALLY_LANE_START := 466.0
const ALLY_LANE_STEP := 48.0
const BULLET_SPEED := 1450.0
const ROCKET_SPEED := 620.0
const MELEE_KNOCKBACK := 38.0
const MUZZLE_LIGHT_TIME := 0.075

var day: int = 1
var barricade: Barricade = null
var player: Player = null
var wave_spawner: WaveSpawner = null
var vfx: VfxManager = null
var hud: BattleHUD = null

var _world_root: Node2D = null
var _entities: Node2D = null
var _projectiles_root: Node2D = null
var _pause_root: Control = null
var _pause_hint: Label = null
var _shelter_light: PointLight2D = null
var _muzzle_light: PointLight2D = null
var _light_texture: Texture2D = null
var _allies: Array[Ally] = []
var _zombies: Array[Zombie] = []
var _projectiles: Array[Projectile] = []
var _kills: int = 0
var _headshots: int = 0
var _scrap_earned: int = 0
var _zombie_seq: int = 0
var _reload_duration: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _muzzle_flash_energy: float = 0.0
var _time: float = 0.0
var _started: bool = false
var _night_over: bool = false
var _paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_light_texture = _make_light_texture()
	_build_world()
	_build_lights()
	_build_entities()
	_build_hud()
	_build_pause_menu()
	call_deferred("_auto_start")


func _process(delta: float) -> void:
	_time += delta
	_tick_lighting(delta)
	if not _started or _night_over or _paused:
		return
	_tick_battle(delta)


func start_night(p_day: int) -> void:
	day = maxi(p_day, 1)
	GameState.day = day
	GameState.take_night_snapshot()
	_started = true
	_night_over = false
	_paused = false
	if is_inside_tree():
		get_tree().paused = false
	_kills = 0
	_headshots = 0
	_scrap_earned = 0
	_reload_duration = 0.0
	_clear_encounter()
	if barricade != null:
		barricade.setup(GameState.barricade_tier, GameState.barricade_hp)
	if player != null:
		player.setup()
	_spawn_allies()
	if wave_spawner != null:
		wave_spawner.start_wave(day)
	if vfx != null:
		vfx.clear_effects()
	AudioManager.start_rain()
	AudioManager.play_sfx("wave_horn", 0.04, -2.0)
	if hud != null:
		hud.set_cursor_visible(false)
		var config := GameData.get_wave_config(day)
		var subtitle := "%d HOSTILES INBOUND" % int(config.get("total_count", 0))
		if bool(config.get("is_final", false)):
			subtitle += "   -   FINAL STAND"
		hud.show_banner("NIGHT %d" % day, subtitle, 2.8)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not _started or _night_over:
		return
	var wants_pause := false
	if InputMap.has_action("pause") and event.is_action_pressed("pause"):
		wants_pause = true
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			wants_pause = true
	if not wants_pause:
		return
	_set_paused(not _paused)
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	AudioManager.stop_rain()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _auto_start() -> void:
	if _started:
		return
	start_night(GameState.day)


func _tick_battle(delta: float) -> void:
	if wave_spawner != null:
		wave_spawner.tick_spawner(delta)
	for zombie in _zombies.duplicate():
		if is_instance_valid(zombie):
			zombie.tick_zombie(delta, barricade)
	for ally in _allies:
		if is_instance_valid(ally):
			ally.tick_ai(delta, _zombies)
	_tick_projectiles(delta)
	_prune_zombies()
	if vfx != null and _world_root != null:
		_world_root.position = vfx.get_shake_offset()
	_update_hud()
	_check_wave_cleared()


func _tick_projectiles(delta: float) -> void:
	for index in range(_projectiles.size() - 1, -1, -1):
		var projectile: Projectile = _projectiles[index]
		if not is_instance_valid(projectile):
			_projectiles.remove_at(index)
			continue
		var keep := projectile.tick_projectile(delta, _zombies, barricade)
		if not keep:
			projectile.queue_free()
			_projectiles.remove_at(index)


func _prune_zombies() -> void:
	for index in range(_zombies.size() - 1, -1, -1):
		if not is_instance_valid(_zombies[index]):
			_zombies.remove_at(index)


func _check_wave_cleared() -> void:
	if _night_over or wave_spawner == null:
		return
	if wave_spawner.is_active or wave_spawner.get_remaining_to_spawn() > 0:
		return
	for zombie in _zombies:
		if is_instance_valid(zombie) and zombie.is_alive:
			return
	_finish_night()


func _finish_night() -> void:
	if _night_over:
		return
	_night_over = true
	if barricade != null:
		GameState.barricade_hp = barricade.hp
	AudioManager.stop_rain()
	if hud != null:
		hud.show_banner("NIGHT %d SURVIVED" % day,
			"%d KILLS   -   %d HEADSHOTS   -   +%d SCRAP" % [_kills, _headshots, _scrap_earned], 2.4)
	night_survived.emit(_kills, _headshots, _scrap_earned)


func _alive_zombie_count() -> int:
	var count := 0
	for zombie in _zombies:
		if is_instance_valid(zombie) and zombie.is_alive:
			count += 1
	return count


func _update_hud() -> void:
	if hud == null or player == null or barricade == null or wave_spawner == null:
		return
	var weapon_id := GameState.get_active_weapon_id()
	var stats := GameState.get_weapon_stats(weapon_id)
	var mag := int(GameState.weapon_mag.get(weapon_id, 0))
	var reserve := int(GameState.weapon_reserve.get(weapon_id, 0))
	var reload_ratio := 0.0
	if player.is_reloading and _reload_duration > 0.0:
		reload_ratio = clampf(1.0 - player.reload_timer / _reload_duration, 0.0, 1.0)
	var tier_name := "Barricade"
	if not GameData.BARRICADE_TIERS.is_empty():
		var tier_index := clampi(barricade.tier, 0, GameData.BARRICADE_TIERS.size() - 1)
		tier_name = String(GameData.BARRICADE_TIERS[tier_index].get("name", tier_name))
	hud.update_hud({
		"day": day,
		"zombies_left": _alive_zombie_count() + wave_spawner.get_remaining_to_spawn(),
		"zombies_total": wave_spawner.total_to_spawn,
		"barricade_hp": barricade.hp,
		"barricade_max_hp": barricade.max_hp,
		"barricade_tier_name": tier_name,
		"weapon_name": String(stats.get("name", weapon_id)),
		"mag": mag,
		"mag_max": int(stats.get("mag_size", 0)),
		"reserve": reserve,
		"reloading": player.is_reloading,
		"reload_ratio": reload_ratio,
		"slot_weapons": GameState.equipped_slots,
		"active_slot": GameState.active_slot,
		"scrap": GameState.scrap,
		"allies_count": _allies.size(),
		"has_red_dot": bool(stats.get("has_red_dot", false)),
		"spread_deg": player.get_effective_spread_deg(),
		"aim_pos": player.aim_pos,
	})


func _build_world() -> void:
	_world_root = Node2D.new()
	_world_root.name = "World"
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_root)

	var backdrop := Sprite2D.new()
	backdrop.name = "Backdrop"
	backdrop.centered = false
	backdrop.z_index = -100
	var texture := _load_backdrop(BACKDROP_JPG, BACKDROP_PNG)
	if texture == null:
		texture = _make_procedural_backdrop()
	backdrop.texture = texture
	backdrop.scale = Vector2(
		GameData.ARENA_W / maxf(float(texture.get_width()), 1.0),
		GameData.ARENA_H / maxf(float(texture.get_height()), 1.0)
	)
	_world_root.add_child(backdrop)

	_entities = Node2D.new()
	_entities.name = "Entities"
	_entities.y_sort_enabled = true
	_world_root.add_child(_entities)

	_projectiles_root = Node2D.new()
	_projectiles_root.name = "Projectiles"
	_world_root.add_child(_projectiles_root)

	vfx = VfxManager.new()
	vfx.name = "VfxManager"
	_world_root.add_child(vfx)


func _build_lights() -> void:
	var tint := CanvasModulate.new()
	tint.name = "NightTint"
	tint.color = Color(0.2, 0.25, 0.38)
	add_child(tint)

	_shelter_light = _create_light(Vector2(GameData.BARRICADE_X - 40.0, 418.0), Color(1.0, 0.76, 0.45), 1.3, 3.2)
	_create_light(Vector2(952.0, 296.0), Color(0.52, 0.68, 0.95), 0.5, 4.6)
	_muzzle_light = _create_light(Vector2.ZERO, Color(1.0, 0.85, 0.55), 0.0, 1.5)


func _create_light(pos: Vector2, color: Color, energy: float, light_scale: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = _light_texture
	light.color = color
	light.energy = energy
	light.texture_scale = light_scale
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.position = pos
	if _world_root != null:
		_world_root.add_child(light)
	return light


func _build_entities() -> void:
	barricade = Barricade.new()
	barricade.name = "Barricade"
	barricade.position = Vector2(GameData.BARRICADE_X, 520.0)
	_entities.add_child(barricade)
	barricade.damaged.connect(_on_barricade_damaged)
	barricade.destroyed.connect(_on_barricade_destroyed)
	barricade.thorns_triggered.connect(_on_thorns_triggered)

	player = Player.new()
	player.name = "Player"
	_entities.add_child(player)
	player.weapon_fired.connect(_on_player_weapon_fired)
	player.melee_swung.connect(_on_melee_swung)
	player.reload_started.connect(_on_player_reload_started)
	player.reload_finished.connect(_on_player_reload_finished)
	player.dry_fired.connect(_on_player_dry_fired)
	player.weapon_swapped.connect(_on_player_weapon_swapped)

	var flashlight := PointLight2D.new()
	flashlight.name = "Flashlight"
	flashlight.texture = _light_texture
	flashlight.color = Color(1.0, 0.92, 0.72)
	flashlight.energy = 1.1
	flashlight.texture_scale = 2.6
	flashlight.blend_mode = Light2D.BLEND_MODE_ADD
	flashlight.position = Vector2(28.0, -46.0)
	player.add_child(flashlight)

	wave_spawner = WaveSpawner.new()
	wave_spawner.name = "WaveSpawner"
	add_child(wave_spawner)
	wave_spawner.spawn_zombie.connect(_on_spawn_zombie)
	wave_spawner.all_spawned.connect(_on_all_spawned)


func _build_hud() -> void:
	hud = BattleHUD.new()
	hud.name = "BattleHUD"
	add_child(hud)


func _build_pause_menu() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PauseLayer"
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var root := Control.new()
	root.name = "PauseOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	layer.add_child(root)
	_pause_root = root

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320.0, 0.0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.35))
	box.add_child(title)

	_pause_hint = Label.new()
	_pause_hint.text = ""
	_pause_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint.add_theme_font_size_override("font_size", 13)
	_pause_hint.add_theme_color_override("font_color", Color(0.62, 0.72, 0.8))
	box.add_child(_pause_hint)

	box.add_child(_pause_button("RESUME", _on_resume_pressed))
	box.add_child(_pause_button("RESTART NIGHT", _on_restart_pressed))
	box.add_child(_pause_button("QUIT TO TITLE", _on_quit_pressed))


func _pause_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320.0, 44.0)
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(callback)
	return button


func _set_paused(value: bool) -> void:
	if value and _night_over:
		return
	_paused = value
	var tree := get_tree()
	if tree != null:
		tree.paused = _paused
	if _pause_root != null:
		_pause_root.visible = _paused
	if _pause_hint != null:
		_pause_hint.text = "Night %d - the horde is waiting." % day
	if hud != null:
		hud.set_cursor_visible(_paused)


func _on_resume_pressed() -> void:
	_set_paused(false)


func _on_restart_pressed() -> void:
	_set_paused(false)
	if not GameState.restore_night_snapshot():
		GameState.barricade_hp = GameState.barricade_max_hp
	start_night(day)


func _on_quit_pressed() -> void:
	_set_paused(false)
	return_to_title.emit()


func _tick_lighting(delta: float) -> void:
	if _shelter_light != null and _shelter_light.is_inside_tree():
		var flicker := sin(_time * 2.3) * 0.05 + sin(_time * 7.1) * 0.02
		_shelter_light.energy = clampf(1.28 + flicker, 0.4, 2.0)
	if _muzzle_light == null:
		return
	_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
	if _muzzle_flash_timer > 0.0:
		_muzzle_light.energy = _muzzle_flash_energy * (_muzzle_flash_timer / MUZZLE_LIGHT_TIME)
	else:
		_muzzle_light.energy = 0.0


func _flash_muzzle_light(pos: Vector2, reduced: bool) -> void:
	if _muzzle_light == null or not _muzzle_light.is_inside_tree():
		return
	_muzzle_light.global_position = pos
	_muzzle_flash_energy = 0.6 if reduced else 1.8
	_muzzle_flash_timer = MUZZLE_LIGHT_TIME
	_muzzle_light.energy = _muzzle_flash_energy


func _spawn_allies() -> void:
	if _entities == null:
		return
	var roster: Array = GameState.allies
	var count := mini(roster.size(), GameData.MAX_ALLIES)
	for index in count:
		var entry: Variant = roster[index]
		if not (entry is Dictionary):
			continue
		var ally := Ally.new()
		ally.name = "Ally%d" % index
		_entities.add_child(ally)
		ally.setup(entry, ALLY_LANE_START + float(index) * ALLY_LANE_STEP)
		ally.fired.connect(_on_ally_fired)
		_allies.append(ally)


func _clear_encounter() -> void:
	for zombie in _zombies:
		if is_instance_valid(zombie):
			zombie.queue_free()
	_zombies.clear()
	for projectile in _projectiles:
		if is_instance_valid(projectile):
			projectile.queue_free()
	_projectiles.clear()
	for ally in _allies:
		if is_instance_valid(ally):
			ally.queue_free()
	_allies.clear()


func _on_spawn_zombie(zombie_type: String, spawn_pos: Vector2, hp_scale: float) -> void:
	if _entities == null:
		return
	_zombie_seq += 1
	var zombie := Zombie.new()
	zombie.name = "Zombie%d" % _zombie_seq
	zombie.position = spawn_pos
	_entities.add_child(zombie)
	zombie.setup(zombie_type, spawn_pos, hp_scale)
	zombie.died.connect(_on_zombie_died)
	zombie.exploded.connect(_on_zombie_exploded)
	zombie.spit_projectile.connect(_on_spit_projectile)
	_zombies.append(zombie)


func _on_all_spawned() -> void:
	if hud == null or _night_over:
		return
	hud.show_banner("ALL HOSTILES DEPLOYED", "%d STILL BREATHING" % _alive_zombie_count(), 1.4)


func _on_zombie_died(zombie: Zombie, was_headshot: bool, scrap_reward: int) -> void:
	_kills += 1
	if was_headshot:
		_headshots += 1
	var reward := maxi(scrap_reward, 0)
	_scrap_earned += reward
	GameState.add_scrap(reward)
	GameState.total_kills += 1
	if was_headshot:
		GameState.total_headshots += 1
	if vfx != null and is_instance_valid(zombie):
		vfx.spawn_floating_text(zombie.global_position + Vector2(0.0, -78.0),
			"+%d" % reward, Color(0.62, 0.95, 0.55))
	_zombies.erase(zombie)


func _on_zombie_exploded(pos: Vector2, radius: float, damage: float, source_zombie: Zombie) -> void:
	if _night_over:
		return
	if vfx != null:
		vfx.spawn_explosion(pos, radius)
		vfx.add_screen_shake(clampf(radius * 0.09, 3.5, 13.0))
	AudioManager.play_sfx("rpg_boom", 0.05, 0.0)
	_apply_area_damage(pos, radius, damage, source_zombie)
	_damage_barricade_near(pos, radius, damage)


func _damage_barricade_near(pos: Vector2, radius: float, damage: float) -> void:
	if barricade == null or not is_instance_valid(barricade) or barricade.hp <= 0.0:
		return
	var reach := radius + 62.0
	var distance := barricade.global_position.distance_to(pos)
	if distance > reach:
		return
	var falloff := clampf(1.0 - distance / reach, 0.0, 1.0)
	barricade.apply_damage(damage * (0.5 + 0.5 * falloff), null, pos.y)


func _apply_area_damage(center: Vector2, radius: float, damage: float, source: Node) -> void:
	if damage <= 0.0 or radius <= 0.0:
		return
	for zombie in _zombies.duplicate():
		if not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		if source != null and is_instance_valid(source) and zombie == source:
			continue
		var body: Vector2 = zombie.get_body_world_pos()
		var distance := body.distance_to(center)
		if distance > radius + zombie.get_body_radius():
			continue
		var falloff := clampf(1.0 - distance / maxf(radius, 1.0), 0.2, 1.0)
		zombie.take_damage(damage * falloff, false, 16.0 * falloff)


func _on_projectile_hit_zombie(zombie: Zombie, pos: Vector2, damage: float, is_headshot: bool, knockback: float) -> void:
	if vfx != null:
		var direction := Vector2.RIGHT
		if is_instance_valid(zombie):
			var delta := zombie.get_body_world_pos() - pos
			if delta.length_squared() > 0.01:
				direction = delta
		vfx.spawn_blood(pos, direction, is_headshot)
		vfx.add_screen_shake(0.7 if is_headshot else 0.4)
	if is_headshot:
		AudioManager.play_sfx("headshot", 0.05, -2.0)
		if vfx != null:
			vfx.spawn_floating_text(pos + Vector2(0.0, -22.0), "HEADSHOT", Color(1.0, 0.84, 0.36))


@warning_ignore("unused_parameter")
func _on_rocket_exploded(pos: Vector2, radius: float, damage: float) -> void:
	# The projectile already applied the blast damage and its own boom SFX.
	# The battle layer only adds the explosion visuals and the screen shake.
	if vfx != null:
		vfx.spawn_explosion(pos, radius)
		vfx.add_screen_shake(clampf(radius * 0.085, 4.0, 14.0))


func _on_acid_hit_barricade(pos: Vector2, damage: float) -> void:
	if vfx == null:
		return
	vfx.spawn_barricade_sparks(pos, false)
	vfx.spawn_floating_text(pos + Vector2(0.0, -30.0), "ACID %d" % int(round(damage)), Color(0.55, 1.0, 0.45))


func _on_spit_projectile(origin: Vector2, target_pos: Vector2, damage: float, speed: float) -> void:
	if _projectiles_root == null:
		return
	var projectile := Projectile.new()
	projectile.position = origin
	_projectiles_root.add_child(projectile)
	projectile.acid_hit_barricade.connect(_on_acid_hit_barricade)
	projectile.setup_acid(origin, target_pos, speed, damage)
	_projectiles.append(projectile)


func _on_player_weapon_fired(weapon_id: String, origin: Vector2, direction: Vector2, stats: Dictionary) -> void:
	var reduced := bool(stats.get("has_flash_hider", false))
	if vfx != null:
		vfx.spawn_muzzle_flash(origin, direction.angle(), reduced)
	_flash_muzzle_light(origin, reduced)
	var is_rocket := float(stats.get("blast_radius", 0.0)) > 0.0
	var pellets := maxi(int(stats.get("pellets", 1)), 1)
	var spread_half := deg_to_rad(float(stats.get("spread_deg", 0.0))) * 0.5
	for index in pellets:
		var shot_dir := direction
		if pellets > 1 and spread_half > 0.0001:
			shot_dir = direction.rotated(randf_range(-spread_half, spread_half))
		_spawn_bullet(origin, shot_dir, stats, is_rocket)
	if is_rocket and vfx != null:
		vfx.add_screen_shake(4.5)


func _spawn_bullet(origin: Vector2, direction: Vector2, stats: Dictionary, is_rocket: bool) -> void:
	if _projectiles_root == null:
		return
	var projectile := Projectile.new()
	projectile.position = origin
	_projectiles_root.add_child(projectile)
	projectile.hit_zombie.connect(_on_projectile_hit_zombie)
	projectile.rocket_exploded.connect(_on_rocket_exploded)
	projectile.acid_hit_barricade.connect(_on_acid_hit_barricade)
	projectile.setup_bullet(
		origin,
		direction,
		ROCKET_SPEED if is_rocket else BULLET_SPEED,
		float(stats.get("damage", 10.0)),
		float(stats.get("headshot_mult", 2.0)),
		float(stats.get("knockback", 0.0)),
		maxi(int(stats.get("pierce", 1)) - 1, 0),
		is_rocket,
		float(stats.get("blast_radius", 0.0)),
		stats.get("color", Color.WHITE)
	)
	_projectiles.append(projectile)


func _on_melee_swung(origin: Vector2, range_px: float, damage: float) -> void:
	var connected := false
	for zombie in _zombies.duplicate():
		if not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var body: Vector2 = zombie.get_body_world_pos()
		var offset := body - origin
		if offset.length() > range_px + zombie.get_body_radius():
			continue
		if offset.x < -12.0:
			continue
		zombie.take_damage(damage, false, MELEE_KNOCKBACK)
		connected = true
		if vfx != null:
			vfx.spawn_blood(body, offset, false)
	if not connected:
		return
	AudioManager.play_sfx("zombie_hit", 0.14, -3.0)
	if vfx != null:
		vfx.add_screen_shake(2.6)


func _on_ally_fired(origin: Vector2, target_pos: Vector2, weapon_id: String) -> void:
	if vfx == null:
		return
	vfx.spawn_muzzle_flash(origin, (target_pos - origin).angle(), true)
	vfx.spawn_tracer(origin, target_pos, Color(1.0, 0.86, 0.52, 0.8))


func _on_player_reload_started(duration: float) -> void:
	_reload_duration = maxf(duration, 0.05)


func _on_player_reload_finished() -> void:
	_reload_duration = 0.0


func _on_player_dry_fired() -> void:
	if vfx == null or player == null:
		return
	vfx.spawn_floating_text(player.global_position + Vector2(30.0, -96.0), "CLICK", Color(0.95, 0.7, 0.35))


func _on_player_weapon_swapped(slot_index: int, weapon_id: String) -> void:
	if hud == null:
		return
	var label := weapon_id
	if GameData.WEAPONS.has(weapon_id):
		label = String(GameData.WEAPONS[weapon_id].get("name", weapon_id))
	hud.show_banner("SLOT %d" % (slot_index + 1), label.to_upper(), 0.9)


func _on_barricade_damaged(current_hp: float, max_hp: float, hit_pos: Vector2) -> void:
	GameState.barricade_hp = current_hp
	if vfx == null:
		return
	vfx.spawn_barricade_sparks(hit_pos, barricade != null and barricade.tier >= 3)
	vfx.add_screen_shake(1.4)


func _on_barricade_destroyed() -> void:
	if _night_over:
		return
	_night_over = true
	GameState.barricade_hp = 0.0
	if vfx != null and barricade != null:
		vfx.spawn_explosion(barricade.global_position, 130.0)
		vfx.add_screen_shake(16.0)
	AudioManager.play_sfx("rpg_boom", 0.05, 0.0)
	AudioManager.stop_rain()
	if hud != null:
		hud.show_banner("THE SHELTER HAS FALLEN", "NIGHT %d LOST" % day, 2.6)
	shelter_fallen.emit()


func _on_thorns_triggered(attacker: Node, damage: float, stun_duration: float) -> void:
	if vfx == null or attacker == null or not is_instance_valid(attacker):
		return
	var target := attacker as Node2D
	if target == null:
		return
	if stun_duration > 0.0:
		AudioManager.play_sfx("barricade_shock", 0.08, -2.0)
	vfx.spawn_barricade_sparks(target.global_position, stun_duration > 0.0)
	vfx.spawn_floating_text(target.global_position + Vector2(0.0, -74.0),
		"%d THORNS" % int(round(damage)), Color(0.6, 0.95, 1.0))


func _load_backdrop(jpg_path: String, png_path: String) -> Texture2D:
	var candidates: Array[String] = [jpg_path, png_path]
	for path in candidates:
		if ResourceLoader.exists(path):
			var resource: Resource = load(path)
			if resource is Texture2D:
				return resource
		if FileAccess.file_exists(path):
			var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if image != null and image.get_width() > 0:
				return ImageTexture.create_from_image(image)
	return null


func _make_light_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.68, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.62),
		Color(1.0, 1.0, 1.0, 0.22),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


func _make_procedural_backdrop() -> Texture2D:
	var width := 320
	var height := 180
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)

	for y in height:
		var ratio := float(y) / float(maxi(height - 1, 1))
		var sky := Color(0.015, 0.022, 0.045).lerp(Color(0.06, 0.08, 0.14), clampf(ratio * 1.9, 0.0, 1.0))
		if ratio > 0.36:
			var haze := clampf((ratio - 0.36) / 0.24, 0.0, 1.0)
			sky = sky.lerp(Color(0.11, 0.12, 0.14), haze * 0.55)
		image.fill_rect(Rect2i(0, y, width, 1), sky)

	var horizon := int(float(height) * 0.52)
	image.fill_rect(Rect2i(0, horizon, width, height - horizon), Color(0.028, 0.032, 0.04))

	var cursor := 0
	while cursor < width:
		var building_w := rng.randi_range(12, 34)
		var building_h := rng.randi_range(22, 74)
		var top := maxi(horizon - building_h, 0)
		image.fill_rect(Rect2i(cursor, top, building_w, horizon - top), Color(0.02, 0.024, 0.036))
		var rows := int(float(building_h) / 9.0)
		for row in rows:
			for column in 2:
				if rng.randf() < 0.34:
					var window_x := cursor + 3 + column * 7
					var window_y := top + 5 + row * 9
					if window_x + 2 < cursor + building_w and window_y + 3 < horizon:
						image.fill_rect(Rect2i(window_x, window_y, 2, 3),
							Color(0.92, 0.74, 0.42, rng.randf_range(0.25, 0.6)))
		cursor += building_w + rng.randi_range(2, 7)

	for y in range(horizon, height):
		var ratio := float(y - horizon) / float(maxi(height - horizon - 1, 1))
		image.fill_rect(Rect2i(0, y, width, 1), Color(0.03, 0.035, 0.045).lerp(Color(0.015, 0.018, 0.024), ratio))

	for index in 18:
		var streak_x := rng.randi_range(0, width - 1)
		var streak_y := rng.randi_range(horizon + 2, height - 2)
		var streak_w := rng.randi_range(3, 14)
		image.fill_rect(Rect2i(streak_x, streak_y, streak_w, 1),
			Color(0.24, 0.32, 0.4, rng.randf_range(0.1, 0.3)))

	for index in 6:
		var glow_x := rng.randi_range(20, width - 20)
		var glow_y := rng.randi_range(horizon + 6, height - 10)
		image.fill_rect(Rect2i(glow_x - 6, glow_y, 12, 2), Color(0.95, 0.72, 0.36, 0.16))
		image.fill_rect(Rect2i(glow_x - 2, glow_y, 4, 2), Color(1.0, 0.85, 0.55, 0.32))

	return ImageTexture.create_from_image(image)
