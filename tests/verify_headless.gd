extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_begin()


func _begin() -> void:
	# Wait for the first frame so `root` is inside the tree: only then do the
	# test nodes get real global transforms instead of a zero origin.
	await process_frame
	_run_all()
	print("[VERIFY_3D] Passed: %d, Failed: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _load_script(path: String) -> GDScript:
	var exists := ResourceLoader.exists(path) or FileAccess.file_exists(path)
	_check(exists, "Script exists: " + path)
	if not exists:
		return null
	var res := load(path)
	_check(res is GDScript, "Loaded GDScript: " + path)
	return res as GDScript


func _verify_assets() -> void:
	var sprites := [
		"res://assets/sprites/player.png",
		"res://assets/sprites/ally.png",
		"res://assets/sprites/zombie_walker.png",
		"res://assets/sprites/zombie_runner.png",
		"res://assets/sprites/zombie_brute.png",
		"res://assets/sprites/zombie_spitter.png",
		"res://assets/sprites/zombie_bloater.png",
	]
	for sp in sprites:
		_check(FileAccess.file_exists(sp) or ResourceLoader.exists(sp), "Sprite PNG exists: " + sp)

	var textures := [
		"res://assets/textures/tex_asphalt.jpg",
		"res://assets/textures/tex_bunker_wall.jpg",
		"res://assets/textures/tex_building_ruins.jpg",
		"res://assets/textures/tex_wood_steel.jpg",
	]
	for tx in textures:
		_check(FileAccess.file_exists(tx) or ResourceLoader.exists(tx), "Texture JPG exists: " + tx)


func _verify_game_data(gd_script: GDScript) -> Variant:
	if gd_script == null:
		return null
	var gd: Variant = gd_script.new()
	_check(gd != null, "GameData instantiated")

	var weapons: Dictionary = gd_script.get("WEAPONS")
	var expected_weapons := ["pistol", "shotgun", "smg", "rifle", "assault_rifle", "rpg"]
	for w in expected_weapons:
		_check(weapons.has(w), "Weapon exists: " + w)
	if weapons.has("rpg"):
		var rpg: Dictionary = weapons["rpg"]
		_check(float(rpg.get("world_blast_radius", 0.0)) > 0.0, "RPG has world_blast_radius > 0")

	var attachments: Dictionary = gd_script.get("ATTACHMENTS")
	var expected_att := ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"]
	for a in expected_att:
		_check(attachments.has(a), "Attachment exists: " + a)

	if gd.has_method("get_effective_weapon_stats"):
		var eff: Dictionary = gd.call("get_effective_weapon_stats", "rifle", ["laser", "heavy_barrel"])
		_check(not eff.is_empty(), "get_effective_weapon_stats returns stats")

	var tiers: Array = gd_script.get("BARRICADE_TIERS")
	_check(tiers.size() == 4, "4 barricade tiers defined")

	var zombies: Dictionary = gd_script.get("ZOMBIES")
	var expected_z := ["walker", "runner", "brute", "spitter", "bloater"]
	for z in expected_z:
		_check(zombies.has(z), "Zombie type exists: " + z)
		if zombies.has(z):
			var zd: Dictionary = zombies[z]
			_check(float(zd.get("world_height", 0.0)) > 0.0, z + " has world_height")
			_check(float(zd.get("world_radius", 0.0)) > 0.0, z + " has world_radius")
			_check(float(zd.get("world_speed", 0.0)) > 0.0, z + " has world_speed")

	return gd_script


func _verify_barricade(barricade_script: GDScript) -> void:
	if barricade_script == null:
		return
	for tier in range(4):
		var b: Node3D = barricade_script.new() as Node3D
		_check(b != null, "Barricade is Node3D (tier %d)" % tier)
		if b != null:
			root.add_child(b)
			b.call("setup", tier, -1.0)
			_check(b.has_signal("damaged") and b.has_signal("destroyed") and b.has_signal("thorns_triggered"), "Barricade signals exist")
			var before_ratio: float = float(b.call("get_hp_ratio"))
			_check(is_equal_approx(before_ratio, 1.0), "Barricade initial hp ratio == 1.0")
			b.call("apply_damage", 50.0, null, 0.0)
			_check(float(b.call("get_hp_ratio")) < 1.0, "Barricade hp drops after damage")
			root.remove_child(b)
			b.free()


func _verify_player_and_ally(player_script: GDScript, ally_script: GDScript) -> void:
	if player_script != null:
		var p: Node3D = player_script.new() as Node3D
		_check(p != null, "Player is Node3D")
		if p != null:
			root.add_child(p)
			p.call("setup")
			_check(p.has_signal("weapon_fired") and p.has_signal("melee_swung"), "Player signals exist")
			p.call("set_aim_world_pos", Vector3(5.0, 1.1, 0.0))
			var muzzle: Variant = p.call("get_muzzle_pos")
			_check(muzzle is Vector3, "Player get_muzzle_pos returns Vector3")
			var spread: Variant = p.call("get_effective_spread_deg")
			_check(spread is float or spread is int, "Player get_effective_spread_deg returns number")
			root.remove_child(p)
			p.free()

	if ally_script != null:
		var al: Node3D = ally_script.new() as Node3D
		_check(al != null, "Ally is Node3D")
		if al != null:
			al.call("setup", {"weapon": "pistol", "damage_scale": 1.0}, 0.5)
			_check(al.has_signal("fired"), "Ally fired signal exists")
			al.call("tick_ai", 0.016, [])
			al.free()


func _verify_zombies_and_projectile(zombie_script: GDScript, proj_script: GDScript) -> void:
	if zombie_script == null:
		return

	var z_types := ["walker", "runner", "brute", "spitter", "bloater"]
	var spawned_zombies: Array = []

	for zt in z_types:
		var z: Node3D = zombie_script.new() as Node3D
		_check(z != null, "Zombie is Node3D: " + zt)
		if z == null:
			continue
		root.add_child(z)
		z.call("setup", zt, Vector3(8.0, 0.0, 0.0), 1.0)
		_check(z.has_signal("died") and z.has_signal("spit_projectile") and z.has_signal("exploded"), "Zombie signals exist: " + zt)

		var head_pos: Vector3 = z.call("get_head_world_pos")
		var body_pos: Vector3 = z.call("get_body_world_pos")
		var head_r: float = float(z.call("get_head_radius"))
		var body_r: float = float(z.call("get_body_radius"))
		_check(head_pos.y > body_pos.y, "Head above body: " + zt)
		_check(head_r > 0.0 and body_r > 0.0, "Valid head/body radii: " + zt)

		var hit_head: String = str(z.call("check_hit", head_pos, 0.0))
		var hit_body: String = str(z.call("check_hit", body_pos, 0.0))
		var hit_miss: String = str(z.call("check_hit", Vector3(100.0, 100.0, 100.0), 0.0))
		_check(hit_head == "head", "3D head hit detected: " + zt)
		_check(hit_body == "body", "3D body hit detected: " + zt)
		_check(hit_miss == "", "3D miss detected: " + zt)

		z.call("apply_stun", 0.5)
		z.call("take_damage", 5.0, false, 0.1)
		spawned_zombies.append(z)

	# 3D segment-vs-sphere sweep test via Projectile
	if proj_script != null and spawned_zombies.size() > 0:
		var target_z: Node3D = spawned_zombies[0]
		var target_head: Vector3 = target_z.call("get_head_world_pos")
		var proj: Node3D = proj_script.new() as Node3D
		_check(proj != null, "Projectile is Node3D")
		if proj != null:
			_check(proj.has_signal("hit_zombie") and proj.has_signal("rocket_exploded") and proj.has_signal("acid_hit_barricade"), "Projectile signals exist")
			var hit_state := {"hit": false, "headshot": false}
			proj.connect("hit_zombie", func(_zb, _pos, _dmg, is_hs, _kb):
				hit_state["hit"] = true
				hit_state["headshot"] = is_hs
			)
			var origin := target_head - Vector3(2.0, 0.0, 0.0)
			proj.call("setup_bullet", origin, Vector3(1.0, 0.0, 0.0), 100.0, 40.0, 2.0, 0.2, 0, false, 0.0, Color.YELLOW)
			proj.call("tick_projectile", 0.05, [target_z], null)
			_check(hit_state["hit"], "3D segment-sphere sweep hits zombie")
			_check(hit_state["headshot"], "3D segment-sphere sweep prioritizes headshot")
			proj.free()

		var acid: Node3D = proj_script.new() as Node3D
		if acid != null:
			acid.call("setup_acid", Vector3(5.0, 1.2, 0.0), Vector3(-3.2, 1.0, 0.0), 12.0, 15.0)
			acid.free()

	for z in spawned_zombies:
		if is_instance_valid(z):
			root.remove_child(z)
			z.free()


func _verify_systems_and_scenes() -> void:
	var spawner_s := _load_script("res://scripts/systems/wave_spawner.gd")
	if spawner_s != null:
		var ws: Node = spawner_s.new() as Node
		_check(ws != null, "WaveSpawner is Node")
		if ws != null:
			_check(ws.has_signal("spawn_zombie") and ws.has_signal("all_spawned"), "WaveSpawner signals exist")
			ws.call("start_wave", 1)
			_check(int(ws.call("get_remaining_to_spawn")) > 0, "WaveSpawner has zombies on day 1")
			ws.free()

	var vfx_s := _load_script("res://scripts/systems/vfx_manager.gd")
	if vfx_s != null:
		var vfx: Node3D = vfx_s.new() as Node3D
		_check(vfx != null, "VfxManager is Node3D")
		if vfx != null:
			vfx.call("add_screen_shake", 0.4)
			var shake_off: Variant = vfx.call("get_shake_offset")
			_check(shake_off is Vector3, "VfxManager get_shake_offset returns Vector3")
			vfx.free()

	var nb_s := _load_script("res://scripts/scenes/night_battle.gd")
	if nb_s != null:
		var nb: Node3D = nb_s.new() as Node3D
		_check(nb != null, "NightBattle is Node3D")
		if nb != null:
			_check(nb.has_signal("night_survived") and nb.has_signal("shelter_fallen") and nb.has_signal("return_to_title"), "NightBattle signals exist")
			nb.free()

	var hud_s := _load_script("res://scripts/scenes/hud.gd")
	if hud_s != null:
		var hud: CanvasLayer = hud_s.new() as CanvasLayer
		_check(hud != null, "BattleHUD is CanvasLayer")
		if hud != null:
			_check(hud.has_method("update_hud") and hud.has_method("show_banner") and hud.has_method("spawn_floating_text"), "BattleHUD methods exist")
			hud.free()

	var prep_s := _load_script("res://scripts/scenes/prep_workshop.gd")
	if prep_s != null:
		var prep: Node = prep_s.new() as Node
		_check(prep != null, "PrepWorkshop instantiated")
		if prep != null:
			prep.free()

	_load_script("res://scripts/scenes/main.gd")

	var main_exists := ResourceLoader.exists("res://scenes/Main.tscn") or FileAccess.file_exists("res://scenes/Main.tscn")
	_check(main_exists, "Main.tscn exists")
	if main_exists:
		var packed := load("res://scenes/Main.tscn")
		_check(packed is PackedScene, "Main.tscn is PackedScene")


func _run_all() -> void:
	_verify_assets()
	var gd_s := _load_script("res://data/game_data.gd")
	_verify_game_data(gd_s)
	_verify_barricade(_load_script("res://scripts/entities/barricade.gd"))
	_verify_player_and_ally(
		_load_script("res://scripts/entities/player.gd"),
		_load_script("res://scripts/entities/ally.gd")
	)
	_verify_zombies_and_projectile(
		_load_script("res://scripts/entities/zombie.gd"),
		_load_script("res://scripts/systems/projectile.gd")
	)
	_verify_systems_and_scenes()
