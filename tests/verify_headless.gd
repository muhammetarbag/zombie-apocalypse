extends SceneTree

var _failures: Array[String] = []
var _checks: int = 0

var _game_data_script: GDScript
var _game_state: Node
var _audio_manager: Node
var _barricade_script: GDScript
var _zombie_script: GDScript
var _projectile_script: GDScript
var _wave_spawner_script: GDScript


func _initialize() -> void:
	_run_all()
	if _failures.is_empty():
		print("PASS: All %d headless verification checks passed." % _checks)
		quit(0)
	else:
		for msg in _failures:
			print("FAIL: %s" % msg)
		print("FAIL: %d/%d checks failed." % [_failures.size(), _checks])
		quit(1)


func _check(cond: bool, label: String) -> bool:
	_checks += 1
	if not cond:
		_failures.append(label)
	return cond


func _approx(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _run_all() -> void:
	_test_scripts_and_scene()
	if _game_data_script == null or _game_state == null:
		return
	_test_weapons_and_attachments()
	_test_barricade_tiers()
	_test_zombies()
	_test_projectiles()
	_test_wave_spawner()
	_test_game_state_roundtrip()
	_test_assets_on_disk()


func _ensure_autoloads() -> void:
	_game_state = root.get_node_or_null("GameState")
	if _game_state == null:
		var gs_script: Script = load("res://scripts/autoload/game_state.gd")
		if _check(gs_script != null, "Load res://scripts/autoload/game_state.gd"):
			_game_state = gs_script.new()
			_game_state.name = "GameState"
			root.add_child(_game_state)
	_audio_manager = root.get_node_or_null("AudioManager")
	if _audio_manager == null:
		var am_script: Script = load("res://scripts/autoload/audio_manager.gd")
		if _check(am_script != null, "Load res://scripts/autoload/audio_manager.gd"):
			_audio_manager = am_script.new()
			_audio_manager.name = "AudioManager"
			root.add_child(_audio_manager)


func _test_scripts_and_scene() -> void:
	var script_paths: Array[String] = [
		"res://data/game_data.gd",
		"res://scripts/autoload/game_state.gd",
		"res://scripts/autoload/audio_manager.gd",
		"res://scripts/entities/barricade.gd",
		"res://scripts/entities/ally.gd",
		"res://scripts/entities/player.gd",
		"res://scripts/entities/zombie.gd",
		"res://scripts/systems/projectile.gd",
		"res://scripts/systems/wave_spawner.gd",
		"res://scripts/systems/vfx_manager.gd",
		"res://scripts/scenes/night_battle.gd",
		"res://scripts/scenes/hud.gd",
		"res://scripts/scenes/prep_workshop.gd",
		"res://scripts/scenes/main.gd",
	]
	for path in script_paths:
		var exists := FileAccess.file_exists(path)
		_check(exists, "Script exists: %s" % path)
		if not exists:
			continue
		var res: Resource = load(path)
		_check(res != null and res is Script, "Script loads cleanly: %s" % path)

	_game_data_script = load("res://data/game_data.gd") as GDScript
	_barricade_script = load("res://scripts/entities/barricade.gd") as GDScript
	_zombie_script = load("res://scripts/entities/zombie.gd") as GDScript
	_projectile_script = load("res://scripts/systems/projectile.gd") as GDScript
	_wave_spawner_script = load("res://scripts/systems/wave_spawner.gd") as GDScript

	_ensure_autoloads()

	var scene_path := "res://scenes/Main.tscn"
	var scene_exists := FileAccess.file_exists(scene_path)
	if _check(scene_exists, "Main.tscn exists"):
		var packed: PackedScene = load(scene_path) as PackedScene
		if _check(packed != null, "Main.tscn loads as PackedScene"):
			var inst: Node = packed.instantiate()
			_check(inst != null, "Main.tscn instantiates without error")
			if inst != null:
				inst.free()


func _test_weapons_and_attachments() -> void:
	var weapon_order: Array = _game_data_script.WEAPON_ORDER
	var weapons: Dictionary = _game_data_script.WEAPONS
	var att_order: Array = _game_data_script.ATTACHMENT_ORDER
	var attachments: Dictionary = _game_data_script.ATTACHMENTS

	_check(weapon_order.size() == 6, "6 weapons in WEAPON_ORDER (got %d)" % weapon_order.size())
	_check(att_order.size() == 5, "5 attachments in ATTACHMENT_ORDER (got %d)" % att_order.size())
	for wid in weapon_order:
		_check(weapons.has(wid), "WEAPONS has %s" % wid)
	for aid in att_order:
		_check(attachments.has(aid), "ATTACHMENTS has %s" % aid)

	var rpg: Dictionary = weapons.get("rpg", {})
	_check(_approx(float(rpg.get("damage", 0.0)), 220.0), "RPG base damage == 220.0")
	_check(_approx(float(rpg.get("blast_radius", 0.0)), 135.0), "RPG base blast_radius == 135.0")
	_check(int(rpg.get("mag_size", 0)) == 1, "RPG mag_size == 1")
	_check(int(rpg.get("start_reserve", 0)) == 4, "RPG start_reserve == 4")

	var all_atts: Array = ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"]
	var eff: Dictionary = _game_data_script.call("get_effective_weapon_stats", "pistol", all_atts)
	_check(_approx(float(eff.get("damage", 0.0)), 28.0 * 1.20), "Pistol + all attachments damage == 33.6")
	_check(_approx(float(eff.get("spread_deg", 0.0)), 2.5 * 0.65 * 0.85 * 0.92 * 0.95), "Pistol + all attachments spread_deg")
	_check(_approx(float(eff.get("recoil", 0.0)), 2.0 * 0.60 * 1.05), "Pistol + all attachments recoil == 1.26")
	_check(_approx(float(eff.get("headshot_mult", 0.0)), 2.2 + 0.35), "Pistol + red_dot headshot_mult == 2.55")
	_check(int(eff.get("mag_size", 0)) == 17, "Pistol + extended_mag mag_size == 17")
	_check(_approx(float(eff.get("reload_time", 0.0)), 1.15 * 0.88), "Pistol + extended_mag reload_time")
	for flag in ["has_laser", "has_red_dot", "has_flash_hider", "has_extended_mag", "has_heavy_barrel"]:
		_check(bool(eff.get(flag, false)), "Effective stats flag %s == true" % flag)

	var rpg_hb: Dictionary = _game_data_script.call("get_effective_weapon_stats", "rpg", ["heavy_barrel"])
	_check(_approx(float(rpg_hb.get("blast_radius", 0.0)), 135.0 * 1.15), "RPG + heavy_barrel blast_radius == 155.25")


func _test_barricade_tiers() -> void:
	var tiers: Array = _game_data_script.BARRICADE_TIERS
	_check(tiers.size() == 4, "4 barricade tiers defined")
	var expected := [
		{"hp": 300.0, "thorns": 0.0, "stun": 0.0},
		{"hp": 550.0, "thorns": 0.0, "stun": 0.0},
		{"hp": 800.0, "thorns": 15.0, "stun": 0.0},
		{"hp": 1150.0, "thorns": 22.0, "stun": 0.9},
	]
	for i in range(mini(tiers.size(), expected.size())):
		var t: Dictionary = tiers[i]
		_check(_approx(float(t.get("max_hp", 0.0)), expected[i]["hp"]), "Barricade tier %d max_hp" % i)
		_check(_approx(float(t.get("thorns_damage", -1.0)), expected[i]["thorns"]), "Barricade tier %d thorns" % i)
		_check(_approx(float(t.get("stun_duration", -1.0)), expected[i]["stun"]), "Barricade tier %d stun" % i)

	var bar: Node2D = _barricade_script.new()
	var z: Node2D = _zombie_script.new()
	z.setup("walker", Vector2(270.0, 520.0), 1.0)

	var thorns_events: Array = []
	var destroyed_flag := [false]
	bar.thorns_triggered.connect(func(_att, dmg, stun): thorns_events.append({"dmg": dmg, "stun": stun}))
	bar.destroyed.connect(func(): destroyed_flag[0] = true)

	bar.setup(2, 800.0)
	bar.apply_damage(50.0, z, 520.0)
	_check(_approx(float(bar.hp), 750.0), "Barricade tier 2 HP after 50 dmg == 750")
	_check(_approx(float(z.hp), 55.0), "Barricade tier 2 thorns dealt 15 dmg to attacker")
	_check(thorns_events.size() == 1 and _approx(thorns_events[0]["dmg"], 15.0), "Barricade tier 2 thorns_triggered emitted")

	bar.setup(3, 1150.0)
	bar.apply_damage(100.0, z, 520.0)
	_check(_approx(float(bar.hp), 1050.0), "Barricade tier 3 HP after 100 dmg == 1050")
	_check(_approx(float(z.hp), 33.0), "Barricade tier 3 thorns dealt 22 dmg to attacker")
	_check(_approx(float(z.stun_timer), 0.9), "Barricade tier 3 applied 0.9s shock stun")

	bar.apply_damage(2000.0, null, 520.0)
	_check(_approx(float(bar.hp), 0.0) and destroyed_flag[0], "Barricade emits destroyed at 0 HP")

	z.free()
	bar.free()


func _test_zombies() -> void:
	var ztypes := ["walker", "runner", "brute", "spitter", "bloater"]
	for zt in ztypes:
		_check(_game_data_script.ZOMBIES.has(zt), "ZOMBIES has %s" % zt)

	var w: Node2D = _zombie_script.new()
	w.setup("walker", Vector2(800.0, 520.0), 1.0)
	_check(w.check_hit(w.get_head_world_pos()) == "head", "Walker head check_hit == head")
	_check(w.check_hit(w.get_body_world_pos()) == "body", "Walker body check_hit == body")
	_check(w.check_hit(Vector2(100.0, 100.0)) == "", "Walker miss check_hit == empty")
	w.free()

	var brute: Node2D = _zombie_script.new()
	brute.setup("brute", Vector2(800.0, 520.0), 1.0)
	_check(_approx(float(brute.hp), 290.0), "Brute HP == 290")
	brute.take_damage(100.0, false, 0.0)
	_check(_approx(float(brute.hp), 225.0), "Brute body armor 35% reduces 100 dmg to 65 (HP 225)")
	brute.take_damage(100.0, true, 0.0)
	_check(_approx(float(brute.hp), 142.5), "Brute headshot halves armor to 17.5% (HP 142.5)")
	brute.free()

	var spitter: Node2D = _zombie_script.new()
	var bar: Node2D = _barricade_script.new()
	bar.setup(0, 300.0)
	spitter.setup("spitter", Vector2(float(_game_data_script.BARRICADE_X) + 300.0, 520.0), 1.0)
	var spit_data := []
	spitter.spit_projectile.connect(func(origin, target, dmg, spd): spit_data.append({"dmg": dmg, "spd": spd}))
	for _i in range(8):
		spitter.tick_zombie(0.5, bar)
		if not spit_data.is_empty():
			break
	_check(spit_data.size() >= 1, "Spitter emits spit_projectile")
	if not spit_data.is_empty():
		_check(_approx(float(spit_data[0]["dmg"]), 14.0) and _approx(float(spit_data[0]["spd"]), 360.0), "Spitter spit damage=14 speed=360")
	spitter.free()
	bar.free()

	var bloater: Node2D = _zombie_script.new()
	bloater.setup("bloater", Vector2(800.0, 520.0), 1.0)
	var exp_data := []
	var died_flag := [false]
	bloater.exploded.connect(func(_pos, radius, dmg, _src): exp_data.append({"r": radius, "d": dmg}))
	bloater.died.connect(func(_z, _hs, _scrap): died_flag[0] = true)
	bloater.take_damage(500.0, false, 0.0)
	_check(not bloater.is_alive and died_flag[0], "Bloater dies on lethal damage")
	_check(exp_data.size() == 1 and _approx(float(exp_data[0]["r"]), 105.0) and _approx(float(exp_data[0]["d"]), 45.0), "Bloater explodes with radius=105 damage=45")
	bloater.free()


func _test_projectiles() -> void:
	var bar: Node2D = _barricade_script.new()
	bar.setup(0, 300.0)

	# 1) Segment-circle anti-tunneling headshot
	var z1: Node2D = _zombie_script.new()
	z1.setup("walker", Vector2(700.0, 520.0), 1.0)
	var p1: Node2D = _projectile_script.new()
	var hs_hits := []
	p1.hit_zombie.connect(func(_z, _pos, dmg, is_hs, _kb): hs_hits.append({"dmg": dmg, "hs": is_hs}))
	var head_pos: Vector2 = z1.get_head_world_pos()
	p1.setup_bullet(head_pos - Vector2(200.0, 0.0), Vector2.RIGHT, 5000.0, 28.0, 2.2, 0.0, 0, false, 0.0, Color.YELLOW)
	var alive1: bool = p1.tick_projectile(0.1, [z1], bar)
	_check(not alive1, "Fast non-piercing bullet stops on hit")
	_check(hs_hits.size() == 1 and bool(hs_hits[0]["hs"]) and _approx(float(hs_hits[0]["dmg"]), 61.6), "Segment-circle fast bullet hits head with 2.2x damage")
	p1.free()
	z1.free()

	# 2) Pierce across 2 zombies
	var za: Node2D = _zombie_script.new()
	var zb: Node2D = _zombie_script.new()
	za.setup("walker", Vector2(500.0, 520.0), 1.0)
	zb.setup("walker", Vector2(600.0, 520.0), 1.0)
	var p2: Node2D = _projectile_script.new()
	var pierce_hits := []
	p2.hit_zombie.connect(func(z, _pos, _dmg, _hs, _kb): pierce_hits.append(z))
	var body_y: float = za.get_body_world_pos().y
	p2.setup_bullet(Vector2(400.0, body_y), Vector2.RIGHT, 3000.0, 20.0, 2.0, 0.0, 1, false, 0.0, Color.WHITE)
	var alive2: bool = p2.tick_projectile(0.15, [za, zb], bar)
	_check(not alive2 and pierce_hits.size() == 2, "Pierce=1 bullet hits 2 zombies in one sweep")
	_check(_approx(float(za.hp), 50.0) and _approx(float(zb.hp), 50.0), "Both pierced zombies took 20 damage")
	p2.free()
	za.free()
	zb.free()

	# 3) RPG explosion signal + AoE damage
	var zr1: Node2D = _zombie_script.new()
	var zr2: Node2D = _zombie_script.new()
	zr1.setup("walker", Vector2(600.0, 520.0), 1.0)
	zr2.setup("walker", Vector2(660.0, 520.0), 1.0)
	var prpg: Node2D = _projectile_script.new()
	var boom_events := []
	prpg.rocket_exploded.connect(func(_pos, radius, dmg): boom_events.append({"r": radius, "d": dmg}))
	var r_body_y: float = zr1.get_body_world_pos().y
	prpg.setup_bullet(Vector2(500.0, r_body_y), Vector2.RIGHT, 2000.0, 220.0, 1.0, 45.0, 1, true, 135.0, Color.ORANGE)
	var aliver: bool = prpg.tick_projectile(0.1, [zr1, zr2], bar)
	_check(not aliver, "RPG rocket stops on detonation")
	_check(boom_events.size() == 1 and _approx(float(boom_events[0]["r"]), 135.0) and _approx(float(boom_events[0]["d"]), 220.0), "RPG emits rocket_exploded(135, 220)")
	_check(not zr1.is_alive and not zr2.is_alive, "RPG AoE kills both nearby walkers")
	prpg.free()
	zr1.free()
	zr2.free()
	bar.free()


func _test_wave_spawner() -> void:
	for d in range(1, 16):
		var cfg: Dictionary = _game_data_script.call("get_wave_config", d)
		var expected_total := 10 + (d - 1) * 4 + (10 if d == 15 else 0)
		_check(int(cfg.get("total_count", 0)) == expected_total, "Day %d total_count == %d" % [d, expected_total])
		_check(bool(cfg.get("is_final", false)) == (d == 15), "Day %d is_final" % d)
		_check(not bool(cfg.get("is_endless", true)), "Day %d is_endless == false" % d)

	var cfg16: Dictionary = _game_data_script.call("get_wave_config", 16)
	_check(int(cfg16.get("total_count", 0)) == 80, "Day 16 endless total_count == 80")
	_check(bool(cfg16.get("is_endless", false)) and not bool(cfg16.get("is_final", true)), "Day 16 is_endless == true")
	_check(_approx(float(cfg16.get("hp_scale", 0.0)), 2.18), "Day 16 hp_scale == 2.18")

	var spawner: Node = _wave_spawner_script.new()
	var spawned := [0]
	var finished := [false]
	spawner.spawn_zombie.connect(func(_t, _p, _s): spawned[0] += 1)
	spawner.all_spawned.connect(func(): finished[0] = true)
	spawner.start_wave(1)
	_check(int(spawner.total_to_spawn) == 10 and bool(spawner.is_active), "WaveSpawner Day 1 starts active with 10")
	for _i in range(40):
		spawner.tick_spawner(1.0)
		if finished[0]:
			break
	_check(spawned[0] == 10 and finished[0] and int(spawner.get_remaining_to_spawn()) == 0, "WaveSpawner Day 1 spawns all 10 and emits all_spawned")
	spawner.start_wave(16)
	_check(int(spawner.total_to_spawn) == 80 and bool(spawner.is_active), "WaveSpawner Day 16 endless starts with 80")
	spawner.free()


func _test_game_state_roundtrip() -> void:
	var gs := _game_state
	gs.reset_new_game()
	_check(int(gs.day) == 1 and int(gs.scrap) == 40, "GameState reset_new_game defaults")

	gs.day = 5
	gs.add_scrap(1000)
	_check(int(gs.scrap) == 1040, "GameState add_scrap")
	_check(gs.buy_weapon("shotgun"), "GameState buy shotgun")
	_check(gs.buy_weapon("rifle"), "GameState buy rifle")
	_check(gs.equip_weapon(1, "rifle"), "GameState equip rifle in slot 1")
	_check(gs.equipped_slots[1] == "rifle", "GameState slot 1 == rifle")
	_check(gs.buy_attachment("rifle", "red_dot") and gs.has_attachment("rifle", "red_dot"), "GameState buy & has red_dot on rifle")
	_check(gs.buy_ammo("pistol") and int(gs.weapon_reserve.get("pistol", 0)) == 156, "GameState buy_ammo increases pistol reserve to 156")
	_check(gs.recruit_ally("Rex") and gs.allies.size() == 1, "GameState recruit_ally Rex")
	gs.barricade_hp = 200.0
	_check(gs.repair_barricade(50.0, 10) and _approx(float(gs.barricade_hp), 250.0), "GameState repair_barricade")
	_check(gs.upgrade_barricade() and int(gs.barricade_tier) == 1 and _approx(float(gs.barricade_max_hp), 550.0), "GameState upgrade_barricade to tier 1")

	var test_save := "user://verify_headless_test_save.json"
	_check(gs.save_game(test_save) and gs.has_save(test_save), "GameState save_game writes JSON")
	gs.reset_new_game()
	_check(int(gs.day) == 1 and not gs.unlocked_weapons.has("rifle"), "GameState reset clears state before load")
	_check(gs.load_game(test_save), "GameState load_game succeeds")
	_check(int(gs.day) == 5, "Loaded day == 5")
	_check(gs.unlocked_weapons.has("rifle") and gs.equipped_slots[1] == "rifle", "Loaded weapons & slots preserved")
	_check(gs.has_attachment("rifle", "red_dot"), "Loaded attachment preserved")
	_check(gs.allies.size() == 1 and String(gs.allies[0].get("name", "")) == "Rex", "Loaded ally preserved")
	_check(int(gs.barricade_tier) == 1 and _approx(float(gs.barricade_hp), 550.0), "Loaded barricade tier & HP preserved")
	_check(int(gs.weapon_reserve.get("pistol", 0)) == 156, "Loaded weapon_reserve preserved")
	gs.delete_save(test_save)
	gs.reset_new_game()


func _test_assets_on_disk() -> void:
	var sfx_names: Array[String] = [
		"pistol", "shotgun", "smg", "rifle", "assault_rifle",
		"rpg_fire", "rpg_boom", "reload", "dry_fire", "melee",
		"headshot", "zombie_hit", "barricade_hit", "barricade_shock",
		"wave_horn", "rain_loop",
	]
	for sfx in sfx_names:
		var path := "res://assets/sfx/%s.wav" % sfx
		var ok := FileAccess.file_exists(path)
		if ok:
			var f := FileAccess.open(path, FileAccess.READ)
			ok = f != null and f.get_length() > 44
			if f != null:
				f.close()
		_check(ok, "WAV asset exists & valid size: %s" % path)

	for bg in ["bg_night_street", "bg_title"]:
		var png := "res://assets/art/%s.png" % bg
		var jpg := "res://assets/art/%s.jpg" % bg
		_check(FileAccess.file_exists(png) or FileAccess.file_exists(jpg), "Background image exists: %s (.png/.jpg)" % bg)
