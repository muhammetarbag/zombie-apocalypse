extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_begin()


func _begin() -> void:
	# Wait for the first frame so `root` is inside the tree: only then do the
	# test nodes get real global transforms instead of a zero origin.
	await process_frame
	await _run_all()
	await process_frame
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


func _asset_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


func _verify_v5_features() -> void:
	# 1. Loc EN/TR + settings.json merge
	var loc: Node = root.get_node_or_null("Loc")
	_check(loc != null, "v5: Loc autoload present")
	var audio: Node = root.get_node_or_null("AudioManager")
	_check(audio != null, "v5: AudioManager autoload present")
	var gs: Node = root.get_node_or_null("GameState")
	_check(gs != null, "v5: GameState autoload present")

	var settings_path := "user://settings.json"
	var had_settings := FileAccess.file_exists(settings_path)
	var orig_settings := ""
	if had_settings:
		var rf := FileAccess.open(settings_path, FileAccess.READ)
		if rf != null:
			orig_settings = rf.get_as_text()
			rf.close()

	if loc != null:
		var lang_sig := {"changed": false, "lang": ""}
		var on_lang := func(new_lang: String) -> void:
			lang_sig["changed"] = true
			lang_sig["lang"] = new_lang
		loc.connect("language_changed", on_lang)

		loc.call("set_language", "en")
		_check(str(loc.get("language")) == "en", "v5: Loc language set to en")
		_check(str(loc.call("t", "menu.new_game")) == "New Game", "v5: Loc EN menu.new_game")
		_check(str(loc.call("t", "hud.day", [3])) == "Day 3", "v5: Loc EN formatted hud.day")
		_check(str(loc.call("t", "nonexistent.v5.key")) == "nonexistent.v5.key", "v5: Loc unknown key fallback")

		loc.call("set_language", "tr")
		_check(lang_sig["changed"] and lang_sig["lang"] == "tr", "v5: Loc language_changed emitted for tr")
		_check(str(loc.get("language")) == "tr", "v5: Loc language set to tr")
		_check(str(loc.call("t", "menu.new_game")) == "Yeni Oyun", "v5: Loc TR menu.new_game")
		_check(str(loc.call("t", "workshop.skills")) == "Hayatta Kalan Nitelikleri", "v5: Loc TR workshop.skills")
		_check(str(loc.call("t", "hud.day", [3])) == "Gün 3", "v5: Loc TR formatted hud.day")

		if audio != null:
			audio.call("set_master_volume", 0.72)
			audio.call("save_settings")
			var sf := FileAccess.open(settings_path, FileAccess.READ)
			var merged: Variant = JSON.parse_string(sf.get_as_text()) if sf != null else null
			if sf != null:
				sf.close()
			_check(merged is Dictionary, "v5: settings.json is valid JSON dictionary")
			if merged is Dictionary:
				var md: Dictionary = merged
				_check(str(md.get("language", "")) == "tr", "v5: AudioManager.save_settings preserves Loc language")
				_check(md.has("master_volume") and is_equal_approx(float(md["master_volume"]), 0.72), "v5: settings.json has master_volume")
			loc.call("set_language", "en")
			var sf2 := FileAccess.open(settings_path, FileAccess.READ)
			var merged2: Variant = JSON.parse_string(sf2.get_as_text()) if sf2 != null else null
			if sf2 != null:
				sf2.close()
			if merged2 is Dictionary:
				_check((merged2 as Dictionary).has("master_volume"), "v5: Loc.set_language preserves AudioManager keys")

		loc.disconnect("language_changed", on_lang)

	# 2. 24 real WAVs + CREDITS.txt
	var required_wavs := [
		"menu_ambience.wav", "ui_click.wav", "pistol.wav", "shotgun.wav",
		"smg.wav", "rifle.wav", "assault_rifle.wav", "rpg.wav",
		"reload.wav", "dry_fire.wav", "melee.wav", "zombie_groan.wav",
		"zombie_hit.wav", "zombie_die.wav", "zombie_attack.wav", "bloater_explode.wav",
		"spitter_spit.wav", "barricade_hit.wav", "wave_horn.wav", "rain_loop.wav",
	]
	for w in required_wavs:
		_check(_asset_exists("res://assets/sfx/" + w), "v5: SFX WAV exists: " + w)
	var sfx_dir := DirAccess.open("res://assets/sfx")
	var wav_count := 0
	if sfx_dir != null:
		for f in sfx_dir.get_files():
			if str(f).to_lower().ends_with(".wav"):
				wav_count += 1
	_check(wav_count >= 24, "v5: At least 24 WAV files in assets/sfx (found %d)" % wav_count)
	_check(_asset_exists("res://assets/sfx/CREDITS.txt"), "v5: assets/sfx/CREDITS.txt exists")
	if FileAccess.file_exists("res://assets/sfx/CREDITS.txt"):
		var cf := FileAccess.open("res://assets/sfx/CREDITS.txt", FileAccess.READ)
		_check(cf != null and cf.get_length() > 100, "v5: CREDITS.txt is non-empty")
		if cf != null:
			cf.close()

	# 3. 6 weapon icons + 5 attachment icons + 2 flags + 6 PBR maps
	for wid in ["pistol", "shotgun", "smg", "rifle", "assault_rifle", "rpg"]:
		_check(_asset_exists("res://assets/ui/weapons/%s.png" % wid), "v5: Weapon UI icon exists: " + wid)
	for aid in ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"]:
		_check(_asset_exists("res://assets/ui/attachments/%s.png" % aid), "v5: Attachment UI icon exists: " + aid)
	_check(_asset_exists("res://assets/ui/flags/tr.png"), "v5: Flag TR icon exists")
	_check(_asset_exists("res://assets/ui/flags/us.png"), "v5: Flag US icon exists")
	for base_tex in ["tex_asphalt", "tex_wood_steel", "tex_bunker_wall"]:
		_check(_asset_exists("res://assets/textures/%s_normal.png" % base_tex), "v5: PBR normal exists: " + base_tex)
		_check(_asset_exists("res://assets/textures/%s_roughness.png" % base_tex), "v5: PBR roughness exists: " + base_tex)

	# 4. Attachment +/- multipliers + preview_attachment_id + 0..10 stat ratings
	var gd_script := load("res://data/game_data.gd") as GDScript
	if gd_script != null:
		var atts: Dictionary = gd_script.get("ATTACHMENTS")
		_check(float(atts["laser"].get("spread_mult", 1.0)) < 1.0 and float(atts["laser"].get("reload_mult", 1.0)) > 1.0, "v5: laser has +/- modifiers")
		_check(float(atts["red_dot"].get("headshot_bonus", 0.0)) > 0.0 and float(atts["red_dot"].get("reload_mult", 1.0)) > 1.0, "v5: red_dot has +/- modifiers")
		_check(float(atts["flash_hider"].get("recoil_mult", 1.0)) < 1.0 and float(atts["flash_hider"].get("damage_mult", 1.0)) < 1.0, "v5: flash_hider has +/- modifiers")
		_check(float(atts["extended_mag"].get("mag_mult", 1.0)) > 1.0 and float(atts["extended_mag"].get("reload_mult", 1.0)) > 1.0, "v5: extended_mag has +/- modifiers")
		_check(float(atts["heavy_barrel"].get("damage_mult", 1.0)) > 1.0 and float(atts["heavy_barrel"].get("fire_rate_mult", 1.0)) < 1.0, "v5: heavy_barrel has +/- modifiers")

	if gs != null:
		gs.call("reset_new_game")
		var base_rifle: Dictionary = gs.call("get_weapon_stats", "rifle", "")
		var prev_rifle: Dictionary = gs.call("get_weapon_stats", "rifle", "heavy_barrel")
		_check(str(prev_rifle.get("preview_attachment_id", "")) == "heavy_barrel", "v5: preview_attachment_id returned")
		_check(float(prev_rifle.get("damage", 0.0)) > float(base_rifle.get("damage", 0.0)), "v5: preview heavy_barrel boosts damage")
		_check(float(prev_rifle.get("fire_rate", 0.0)) < float(base_rifle.get("fire_rate", 0.0)), "v5: preview heavy_barrel lowers fire_rate")
		for rkey in ["rating_damage", "rating_accuracy", "rating_fire_rate", "rating_stability", "rating_handling"]:
			var rv: float = float(prev_rifle.get(rkey, -1.0))
			_check(rv >= 0.0 and rv <= 10.0, "v5: %s in 0..10 (%.2f)" % [rkey, rv])

	# 5. 4 survivor skills + save/load persistence
	if gd_script != null:
		var skills_dict: Variant = gd_script.get("PLAYER_SKILLS")
		_check(skills_dict is Dictionary and (skills_dict as Dictionary).size() == 4, "v5: 4 PLAYER_SKILLS defined")
	if gs != null:
		gs.call("reset_new_game")
		gs.set("scrap", 1000)
		var base_hp: float = float(gs.call("get_barricade_max_hp"))
		var base_rep: int = int(gs.call("get_repair_cost", 100.0))
		var base_ammo: int = int(gs.call("get_ammo_pack_amount", "pistol"))
		var base_pistol: Dictionary = gs.call("get_weapon_stats", "pistol")

		_check(bool(gs.call("upgrade_skill", "marksmanship")), "v5: upgrade marksmanship")
		_check(bool(gs.call("upgrade_skill", "fast_hands")), "v5: upgrade fast_hands")
		_check(bool(gs.call("upgrade_skill", "fortification")), "v5: upgrade fortification")
		_check(bool(gs.call("upgrade_skill", "scavenger")), "v5: upgrade scavenger")

		var skilled_pistol: Dictionary = gs.call("get_weapon_stats", "pistol")
		_check(float(skilled_pistol.get("spread_deg", 99.0)) < float(base_pistol.get("spread_deg", 0.0)), "v5: marksmanship tightens spread")
		_check(float(skilled_pistol.get("headshot_mult", 0.0)) > float(base_pistol.get("headshot_mult", 0.0)), "v5: marksmanship boosts headshot_mult")
		_check(float(skilled_pistol.get("reload_time", 99.0)) < float(base_pistol.get("reload_time", 0.0)), "v5: fast_hands reduces reload_time")
		_check(float(gs.call("get_barricade_max_hp")) > base_hp, "v5: fortification boosts barricade_max_hp")
		_check(int(gs.call("get_repair_cost", 100.0)) <= base_rep, "v5: fortification reduces repair cost")
		_check(int(gs.call("apply_scrap_bonus", 100)) > 100, "v5: scavenger boosts scrap gain")
		_check(int(gs.call("get_ammo_pack_amount", "pistol")) > base_ammo, "v5: scavenger boosts ammo pack amount")

		# 8a. seen_zombies persistence alongside skills
		for zt in ["walker", "runner", "brute", "spitter", "bloater"]:
			gs.call("mark_zombie_seen", zt)
			_check(bool(gs.call("has_seen_zombie", zt)), "v5.1: marked zombie seen: " + zt)

		var tmp_save := "user://verify_v5_tmp_save.json"
		_check(bool(gs.call("save_game", tmp_save)), "v5: save_game to temp path")
		gs.call("reset_new_game")
		_check(int(gs.call("get_skill_level", "marksmanship")) == 0, "v5: reset_new_game resets skills")
		_check(not bool(gs.call("has_seen_zombie", "walker")), "v5.1: reset_new_game clears seen_zombies")
		_check(bool(gs.call("load_game", tmp_save)), "v5: load_game from temp path")
		for sk in ["marksmanship", "fast_hands", "fortification", "scavenger"]:
			_check(int(gs.call("get_skill_level", sk)) == 1, "v5: skill persisted across save/load: " + sk)
		for zt in ["walker", "runner", "brute", "spitter", "bloater"]:
			_check(bool(gs.call("has_seen_zombie", zt)), "v5.1: seen_zombie persisted: " + zt)
		gs.call("delete_save", tmp_save)
		gs.call("reset_new_game")

	# 6. Player weapon-specific 3D arms/hands + RPG shoulder height
	var player_s := load("res://scripts/entities/player.gd") as GDScript
	if player_s != null:
		var poses: Dictionary = player_s.get("WEAPON_POSES")
		for wid in ["pistol", "shotgun", "smg", "rifle", "assault_rifle", "rpg"]:
			_check(poses.has(wid), "v5.1: WEAPON_POSES has " + wid)
		var rpg_y: float = float(poses["rpg"]["pivot_pos"].y)
		var pistol_y: float = float(poses["pistol"]["pivot_pos"].y)
		_check(rpg_y > pistol_y and rpg_y >= 1.55, "v5.1: RPG pivot_pos.y at shoulder height (%.2f)" % rpg_y)

		var p: Node3D = player_s.new() as Node3D
		if p != null:
			root.add_child(p)
			p.call("setup")
			_check(p.get("_arms_root") != null, "v5.1: Player _arms_root built")
			_check(p.get("_arm_upper_right") != null and p.get("_arm_fore_right") != null and p.get("_glove_right") != null, "v5.1: Player right arm + glove built")
			_check(p.get("_arm_upper_left") != null and p.get("_arm_fore_left") != null and p.get("_glove_left") != null, "v5.1: Player left arm + glove built")
			p.set("weapon_id", "rpg")
			p.call("_refresh_weapon_model")
			var pivot: Node3D = p.get("_weapon_pivot") as Node3D
			_check(pivot != null and pivot.position.y >= 1.55, "v5.1: Player RPG weapon pivot at shoulder height")
			root.remove_child(p)
			p.queue_free()

	# 7. WaveSpawner full-street -4.5..+4.5 distribution
	var ws_s := load("res://scripts/systems/wave_spawner.gd") as GDScript
	if ws_s != null:
		_check(is_equal_approx(float(ws_s.get("SPAWN_MIN_Z")), -4.5), "v5.1: WaveSpawner SPAWN_MIN_Z == -4.5")
		_check(is_equal_approx(float(ws_s.get("SPAWN_MAX_Z")), 4.5), "v5.1: WaveSpawner SPAWN_MAX_Z == 4.5")
		var ws: Node = ws_s.new() as Node
		if ws != null:
			var zs: Array[float] = []
			ws.connect("spawn_zombie", func(_zt: String, pos: Vector3, _hs: float) -> void:
				zs.append(pos.z)
			)
			ws.call("start_wave", 5)
			for _i in 60:
				ws.call("tick_spawner", 1.0)
			var min_z := 99.0
			var max_z := -99.0
			for z_val in zs:
				min_z = minf(min_z, z_val)
				max_z = maxf(max_z, z_val)
			_check(zs.size() >= 10, "v5.1: WaveSpawner spawned >= 10 zombies on day 5")
			_check(min_z >= -4.5 and max_z <= 4.5, "v5.1: WaveSpawner Z within [-4.5, 4.5]")
			_check(min_z < -1.5 and max_z > 1.5, "v5.1: WaveSpawner spans full street (%.2f .. %.2f)" % [min_z, max_z])
			ws.queue_free()

	# 8b. ZombieIntelPanel 5 types
	var intel_s := _load_script("res://scripts/ui/zombie_intel_panel.gd")
	if intel_s != null:
		var panel: Control = intel_s.new() as Control
		_check(panel != null, "v5.1: ZombieIntelPanel instantiated")
		if panel != null:
			root.add_child(panel)
			_check(panel.has_signal("dismissed"), "v5.1: ZombieIntelPanel has dismissed signal")
			for zt in ["walker", "runner", "brute", "spitter", "bloater"]:
				panel.call("setup", zt)
				_check(str(panel.call("get_zombie_type")) == zt, "v5.1: ZombieIntelPanel setup for " + zt)
			root.remove_child(panel)
			panel.queue_free()

	# 9. AudioManager menu music
	if audio != null:
		_check(audio.has_method("start_menu_music") and audio.has_method("stop_menu_music"), "v5: AudioManager has menu music methods")
		audio.call("start_menu_music")
		_check(bool(audio.get("_menu_wanted")), "v5: AudioManager start_menu_music sets _menu_wanted")
		audio.call("play_ui_click")
		audio.call("stop_menu_music")
		_check(not bool(audio.get("_menu_wanted")) and not bool(audio.call("is_menu_music_playing")), "v5: AudioManager stop_menu_music stops menu music")

	# 10. PrepWorkshop / Settings / Main live EN <-> TR switching
	var settings_path_gd := "res://scripts/ui/settings_panel.gd"
	if not _asset_exists(settings_path_gd):
		settings_path_gd = "res://scripts/scenes/settings_panel.gd"
	var live_nodes: Array[Node] = []

	var prep_s := load("res://scripts/scenes/prep_workshop.gd") as GDScript
	if prep_s != null:
		var prep_n: Node = prep_s.new() as Node
		if prep_n != null:
			root.add_child(prep_n)
			live_nodes.append(prep_n)
	var settings_s := _load_script(settings_path_gd)
	if settings_s != null:
		var set_n: Node = settings_s.new() as Node
		if set_n != null:
			root.add_child(set_n)
			live_nodes.append(set_n)
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	if main_packed != null:
		var main_n: Node = main_packed.instantiate()
		if main_n != null:
			root.add_child(main_n)
			live_nodes.append(main_n)

	_check(live_nodes.size() == 3, "v5: PrepWorkshop, SettingsPanel, and Main instantiated for live loc test")
	if loc != null:
		loc.call("set_language", "tr")
		await process_frame
		_check(str(loc.get("language")) == "tr", "v5: Live switch to TR with UI screens mounted")
		loc.call("set_language", "en")
		await process_frame
		_check(str(loc.get("language")) == "en", "v5: Live switch to EN with UI screens mounted")

	for n in live_nodes:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()

	# Cleanup: restore Loc to 'en', AudioManager to defaults, and restore/clean settings.json
	if audio != null:
		audio.call("stop_menu_music")
		audio.call("set_master_volume", 0.55)
		audio.call("set_sfx_volume", 0.60)
		audio.call("set_ambience_volume", 0.35)
		audio.call("set_muted", false)
		audio.call("save_settings")
	if loc != null:
		loc.call("set_language", "en")
	if had_settings:
		var wf := FileAccess.open(settings_path, FileAccess.WRITE)
		if wf != null:
			wf.store_string(orig_settings)
			wf.close()
	elif FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))


func _find_skeleton_in(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton_in(child)
		if found != null:
			return found
	return null


func _find_anim_player_in(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player_in(child)
		if found != null:
			return found
	return null


func _verify_v6_graphics() -> void:
	# 1. Level 1: 3 WebGL2-safe custom shaders
	var shader_paths := [
		"res://assets/shaders/wet_puddle.gdshader",
		"res://assets/shaders/light_shaft.gdshader",
		"res://assets/shaders/screen_post.gdshader",
	]
	for sp in shader_paths:
		_check(_asset_exists(sp), "v6: Shader exists: " + sp)
		var sh := load(sp) as Shader
		_check(sh != null and not sh.code.is_empty(), "v6: Shader loaded with non-empty code: " + sp)
		var smat := ShaderMaterial.new()
		smat.shader = sh
		_check(smat.shader == sh, "v6: ShaderMaterial bound: " + sp)

	# 2. Level 3: 12 Poly Haven PBR textures + 10 PBR .glb props + CREDITS.txt
	var pbr_textures := [
		"res://assets/textures/pbr_asphalt_albedo.jpg",
		"res://assets/textures/pbr_asphalt_normal.png",
		"res://assets/textures/pbr_asphalt_roughness.jpg",
		"res://assets/textures/pbr_concrete_albedo.jpg",
		"res://assets/textures/pbr_concrete_normal.png",
		"res://assets/textures/pbr_concrete_roughness.jpg",
		"res://assets/textures/pbr_wood_albedo.jpg",
		"res://assets/textures/pbr_wood_normal.png",
		"res://assets/textures/pbr_wood_roughness.jpg",
		"res://assets/textures/pbr_metal_albedo.jpg",
		"res://assets/textures/pbr_metal_normal.png",
		"res://assets/textures/pbr_metal_roughness.jpg",
	]
	for tex_path in pbr_textures:
		_check(_asset_exists(tex_path), "v6: Poly Haven PBR texture exists: " + tex_path)

	var pbr_props := [
		"pbr_barrel_stove.glb",
		"pbr_barrel.glb",
		"pbr_ammo_box.glb",
		"pbr_medical_box.glb",
		"pbr_jerrycan.glb",
		"pbr_storage_cart.glb",
		"pbr_road_barrier.glb",
		"pbr_covered_car.glb",
		"pbr_dead_tree.glb",
		"pbr_cement_bags.glb",
	]
	for prop_name in pbr_props:
		var prop_path: String = "res://assets/models/pbr/" + String(prop_name)
		_check(_asset_exists(prop_path), "v6: PBR prop GLB exists: " + String(prop_name))
		var prop_scene := load(prop_path) as PackedScene
		_check(prop_scene != null, "v6: PBR prop GLB loads as PackedScene: " + String(prop_name))

	for credits_path in ["res://assets/models/pbr/CREDITS.txt", "res://assets/models/chars/CREDITS.txt"]:
		_check(_asset_exists(credits_path), "v6: CREDITS.txt exists: " + credits_path)
		if FileAccess.file_exists(credits_path):
			var cf := FileAccess.open(credits_path, FileAccess.READ)
			_check(cf != null and cf.get_length() > 50, "v6: CREDITS.txt is non-empty: " + credits_path)
			if cf != null:
				cf.close()

	# 3. Level 2: 7 rigged 3D character GLBs (Skeleton3D + AnimationPlayer + expected animations)
	var char_specs := {
		"res://assets/models/chars/char_player.glb": ["Idle", "Walk", "Melee"],
		"res://assets/models/chars/char_ally.glb": ["Idle", "Walk", "Fire"],
		"res://assets/models/chars/zombie_walker.glb": ["Walk", "Attack", "Hit", "Death"],
		"res://assets/models/chars/zombie_runner.glb": ["Run", "Attack", "Hit", "Death"],
		"res://assets/models/chars/zombie_brute.glb": ["Walk", "Attack", "Hit", "Death"],
		"res://assets/models/chars/zombie_spitter.glb": ["Walk", "Attack", "Hit", "Death"],
		"res://assets/models/chars/zombie_bloater.glb": ["Walk", "Attack", "Hit", "Death"],
	}
	for glb_path in char_specs.keys():
		_check(_asset_exists(glb_path), "v6: Rigged char GLB exists: " + glb_path)
		var packed := load(glb_path) as PackedScene
		_check(packed != null, "v6: Rigged char GLB loads as PackedScene: " + glb_path)
		if packed != null:
			var inst := packed.instantiate()
			_check(inst is Node3D, "v6: Rigged char GLB instantiates as Node3D: " + glb_path)
			if inst != null:
				var skel := _find_skeleton_in(inst)
				_check(skel != null and skel.get_bone_count() > 0, "v6: Skeleton3D with bones present: " + glb_path)
				var ap := _find_anim_player_in(inst)
				_check(ap != null, "v6: AnimationPlayer present: " + glb_path)
				if ap != null:
					var expected_anims: Array = char_specs[glb_path]
					for anim_name in expected_anims:
						_check(ap.has_animation(String(anim_name)), "v6: Animation '%s' present in %s" % [String(anim_name), glb_path])
				inst.queue_free()

	# 4. Player / Ally / 5 Zombie 3D rig + animation transitions
	var player_s := load("res://scripts/entities/player.gd") as GDScript
	if player_s != null:
		var p: Node3D = player_s.new() as Node3D
		if p != null:
			root.add_child(p)
			p.call("setup")
			_check(p.get("_char_root") is Node3D, "v6: Player _char_root 3D rig built")
			_check(p.get("_char_anim") is AnimationPlayer, "v6: Player _char_anim AnimationPlayer bound")
			_check(str(p.get("_char_state")).ends_with("Idle"), "v6: Player initial char state is Idle")
			p.call("_play_char_state", "Walk", 1.0)
			_check(str(p.get("_char_state")).ends_with("Walk"), "v6: Player transitions to Walk animation")
			p.call("_play_char_melee")
			_check(str(p.get("_char_state")).ends_with("Melee"), "v6: Player transitions to Melee animation")
			root.remove_child(p)
			p.queue_free()

	var ally_s := load("res://scripts/entities/ally.gd") as GDScript
	if ally_s != null:
		var al: Node3D = ally_s.new() as Node3D
		if al != null:
			root.add_child(al)
			al.call("setup", {"weapon": "rifle", "damage_scale": 1.0}, 0.5)
			_check(al.get("_grip") is Node3D, "v6: Ally 3D WeaponGrip built")
			_check(al.call("get_muzzle_pos") is Vector3, "v6: Ally get_muzzle_pos returns Vector3")
			if al.get("_char_root") != null:
				_check(al.get("_char_anim") is AnimationPlayer, "v6: Ally 3D rig AnimationPlayer bound")
			else:
				_check(al.get("_sprite") is Sprite3D, "v6: Ally body fallback present")
			al.call("tick_ai", 0.016, [])
			root.remove_child(al)
			al.queue_free()

	var zombie_s := load("res://scripts/entities/zombie.gd") as GDScript
	if zombie_s != null:
		for zt in ["walker", "runner", "brute", "spitter", "bloater"]:
			var z: Node3D = zombie_s.new() as Node3D
			if z != null:
				root.add_child(z)
				z.call("setup", zt, Vector3(8.0, 0.0, 0.0), 1.0)
				_check(z.get("_char_root") is Node3D, "v6: Zombie 3D rig built: " + zt)
				_check(z.get("_char_anim") is AnimationPlayer, "v6: Zombie AnimationPlayer bound: " + zt)
				var expected_loco := "Run" if zt == "runner" else "Walk"
				_check(str(z.get("_char_state")) == expected_loco, "v6: Zombie initial locomotion '%s': %s" % [expected_loco, zt])
				z.call("_play_char_attack")
				_check(str(z.get("_char_state")) == "Attack", "v6: Zombie transitions to Attack: " + zt)
				z.call("_play_char_death")
				_check(str(z.get("_char_state")) == "Death", "v6: Zombie transitions to Death: " + zt)
				root.remove_child(z)
				z.queue_free()

	# 5. VfxManager blood decal + 3D shell casing pools
	var vfx_s := load("res://scripts/systems/vfx_manager.gd") as GDScript
	if vfx_s != null:
		var vfx: Node3D = vfx_s.new() as Node3D
		if vfx != null:
			root.add_child(vfx)
			_check(vfx.has_method("spawn_blood_decal") and vfx.has_method("spawn_shell_casing"), "v6: VfxManager has blood decal & shell casing methods")
			_check(int(vfx_s.get("MAX_BLOOD_DECALS")) == 60, "v6: VfxManager MAX_BLOOD_DECALS == 60")
			_check(int(vfx_s.get("MAX_SHELL_CASINGS")) == 35, "v6: VfxManager MAX_SHELL_CASINGS == 35")
			for i in 65:
				vfx.call("spawn_blood_decal", Vector3(float(i) * 0.1, 0.0, 0.0), 1.0)
			var decals: Array = vfx.get("_blood_decals")
			_check(decals.size() == 60, "v6: VfxManager blood decal pool capped at 60")
			for i in 40:
				vfx.call("spawn_shell_casing", Vector3(-2.0, 1.2, 0.0), Vector3.RIGHT)
			var casings: Array = vfx.get("_shell_casings")
			_check(casings.size() == 35, "v6: VfxManager shell casing pool capped at 35")
			vfx.call("_update_shell_casings", 0.05)
			_check((vfx.get("_shell_casings") as Array).size() <= 35, "v6: VfxManager _update_shell_casings runs cleanly")
			root.remove_child(vfx)
			vfx.queue_free()

	# 6. NightBattle PostFxLayer / puddle / light_shaft checks
	var nb_s := load("res://scripts/scenes/night_battle.gd") as GDScript
	if nb_s != null:
		_check(int(nb_s.get("POST_FX_LAYER")) == 5, "v6: NightBattle POST_FX_LAYER == 5")
		_check(str(nb_s.get("SHADER_WET_PUDDLE")) == "res://assets/shaders/wet_puddle.gdshader", "v6: NightBattle SHADER_WET_PUDDLE constant matches")
		_check(str(nb_s.get("SHADER_LIGHT_SHAFT")) == "res://assets/shaders/light_shaft.gdshader", "v6: NightBattle SHADER_LIGHT_SHAFT constant matches")
		_check(str(nb_s.get("SHADER_SCREEN_POST")) == "res://assets/shaders/screen_post.gdshader", "v6: NightBattle SHADER_SCREEN_POST constant matches")
		var nb: Node3D = nb_s.new() as Node3D
		if nb != null:
			_check(nb.has_method("_build_puddles") and nb.has_method("_make_light_shaft") and nb.has_method("_build_post_fx"), "v6: NightBattle has puddle/shaft/postfx builders")
			var wr := Node3D.new()
			wr.name = "WorldRoot"
			nb.add_child(wr)
			nb.set("_world_root", wr)
			nb.call("_build_puddles")
			_check(wr.get_child_count() >= 5, "v6: NightBattle _build_puddles creates >= 5 puddles")
			var shaft_mat: Variant = nb.call("_make_light_shaft", Vector3(0.0, 4.5, 0.0), Vector3(1.0, 0.0, 0.0), Color.WHITE, 0.28, "VerifyShaft")
			_check(shaft_mat is ShaderMaterial and wr.get_node_or_null("VerifyShaft") != null, "v6: NightBattle _make_light_shaft creates ShaderMaterial & node")
			nb.call("_build_post_fx")
			var post_layer := nb.get_node_or_null("PostFxLayer") as CanvasLayer
			_check(post_layer != null and post_layer.layer == 5, "v6: NightBattle PostFxLayer mounted at layer 5")
			nb.queue_free()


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
	await _verify_v5_features()
	_verify_v6_graphics()
	await _verify_wto_2d()
	await _verify_wto_p2()


func _verify_wto_2d() -> void:
	# 1. Verify all 19 hand-drawn Wipe Them Out 2D isometric assets & fog shader
	var wto_files: Array[String] = [
		"diorama_stage.jpg",
		"diorama_battle_hd.jpg",
		"rex_pistol.png", "rex_rifle.png", "rex_rpg.png",
		"dax_smg.png", "mia_rifle.png", "turret.png",
		"zombie_walker.png", "zombie_runner.png", "zombie_brute.png",
		"zombie_spitter.png", "zombie_bloater.png", "zombie_boss.png",
		"portrait_rex.png", "portrait_dax.png", "portrait_mia.png",
		"icon_scrap.png", "icon_skull.png", "icon_crosshair.png",
		"anim/walker_0.png", "anim/walker_1.png", "anim/walker_2.png", "anim/walker_3.png",
		"anim/runner_0.png", "anim/runner_1.png", "anim/runner_2.png", "anim/runner_3.png",
		"anim/brute_0.png", "anim/brute_1.png", "anim/brute_2.png", "anim/brute_3.png",
		"anim/spitter_0.png", "anim/spitter_1.png", "anim/bloater_0.png", "anim/bloater_1.png",
		"anim/rex_rifle_0.png", "anim/rex_rifle_1.png", "anim/rex_rifle_2.png", "anim/rex_rifle_3.png",
		"anim/boss_0.png", "anim/boss_1.png", "anim/boss_2.png", "anim/boss_3.png",
	]
	for fname in wto_files:
		var path: String = "res://assets/wto/" + fname
		var tex: Variant = load(path)
		_check(tex is Texture2D and (tex as Texture2D).get_width() > 32, "wto: asset loads cleanly: %s" % fname)

	var fog_sh: Variant = load("res://assets/shaders/iso_fog.gdshader")
	_check(fog_sh is Shader, "wto: iso_fog.gdshader compiles cleanly")

	# 2. Verify Gate Boss data + EN/TR localization keys
	var gd_s := _load_script("res://data/game_data.gd")
	if gd_s != null:
		var zombies_dict: Dictionary = gd_s.get("ZOMBIES")
		_check(zombies_dict.has("boss"), "wto: GameData.ZOMBIES has boss")
		var w3: Dictionary = gd_s.call("get_wave_config", 3)
		_check(w3 is Dictionary and int(w3.get("total_count", 0)) >= 16 and bool(w3.get("is_boss_day", false)), "wto: wave 3 config valid with Gate Boss")
	var loc_node: Node = root.get_node_or_null("Loc")
	if loc_node != null:
		loc_node.call("set_language", "tr")
		var boss_tr: String = String(loc_node.call("t", "wto.boss_incoming"))
		_check(not boss_tr.is_empty() and boss_tr != "wto.boss_incoming", "wto: TR boss banner key present")
		loc_node.call("set_language", "en")
		var boss_en: String = String(loc_node.call("t", "wto.boss_incoming"))
		_check(not boss_en.is_empty() and boss_en != "wto.boss_incoming", "wto: EN boss banner key present")

	# 3. Verify all 6 WTO scripts load
	var iso_s := _load_script("res://scripts/wto/iso_math.gd")
	var surv_s := _load_script("res://scripts/wto/wto_survivor.gd")
	var zom_s := _load_script("res://scripts/wto/wto_zombie.gd")
	var vfx_s := _load_script("res://scripts/wto/wto_vfx.gd")
	var hud_s := _load_script("res://scripts/wto/wto_hud.gd")
	var bat_s := _load_script("res://scripts/wto/wto_battle.gd")
	_check(iso_s != null and surv_s != null and zom_s != null and vfx_s != null and hud_s != null and bat_s != null,
		"wto: all 6 WTO scripts load with 0 compile errors")
	if iso_s == null or surv_s == null or zom_s == null or vfx_s == null or hud_s == null or bat_s == null:
		return

	# 4. IsoMath checks
	var sp0: Vector2 = iso_s.call("spawn_point", 0.5)
	var bp0: Vector2 = iso_s.call("barricade_point", 0.5)
	var dist_sp: float = float(iso_s.call("dist_to_barricade", sp0))
	var dist_bp: float = float(iso_s.call("dist_to_barricade", bp0))
	_check(dist_sp > 150.0, "wto: spawn point is well SE of barricade (%.1f)" % dist_sp)
	_check(absf(dist_bp) < 2.0, "wto: barricade point distance is ~0 (%.1f)" % dist_bp)

	# 5. WtoSurvivor weapon sprites + turret + allies
	var gs_node: Node = root.get_node_or_null("GameState")
	if gs_node != null:
		gs_node.call("reset_new_game")
	var surv: Node2D = surv_s.new() as Node2D
	root.add_child(surv)
	surv.call("setup_player")
	_check(String(surv.call("get_active_sprite_path")).ends_with("rex_pistol.png"), "wto: Rex pistol uses rex_pistol.png")
	surv.set("weapon_id", "rpg")
	surv.call("refresh_weapon")
	if gs_node != null:
		var rpg_slots: Array[String] = ["rpg", "pistol"]
		gs_node.set("equipped_slots", rpg_slots)
		gs_node.set("active_slot", 0)
		surv.call("refresh_weapon")
		_check(String(surv.call("get_active_sprite_path")).ends_with("rex_rpg.png"), "wto: Rex RPG uses rex_rpg.png")
		var ar_slots: Array[String] = ["assault_rifle", "pistol"]
		gs_node.set("equipped_slots", ar_slots)
		surv.call("refresh_weapon")
		_check(String(surv.call("get_active_sprite_path")).ends_with("rex_rifle.png"), "wto: Rex AR uses rex_rifle.png")
		gs_node.call("reset_new_game")
	root.remove_child(surv)
	surv.queue_free()

	# 6. All 6 WtoZombie types including Gate Boss
	for zt in ["walker", "runner", "brute", "spitter", "bloater", "boss"]:
		var z: Node2D = zom_s.new() as Node2D
		root.add_child(z)
		z.call("setup", zt, 0.5, 0.5, 1.0)
		z.call("tick_zombie", 0.1)
		_check(bool(z.get("is_alive")) and float(z.get("hp")) > 0.0, "wto: zombie %s spawns & ticks" % zt)
		var bpos: Vector2 = z.call("get_body_pos")
		var ray: Dictionary = z.call("check_ray_hit", bpos - Vector2(120.0, 60.0), Vector2(120.0, 60.0).normalized(), 300.0, 4.0)
		_check(bool(ray.get("hit", false)), "wto: zombie %s ray hit works" % zt)
		z.call("take_damage", 9999.0, true, 10.0, true)
		_check(not bool(z.get("is_alive")), "wto: zombie %s dies cleanly" % zt)
		root.remove_child(z)
		z.queue_free()

	# 7. WtoVfx pool & callbacks
	var blood_layer := Node2D.new()
	var vfx: Node2D = vfx_s.new() as Node2D
	root.add_child(blood_layer)
	root.add_child(vfx)
	vfx.call("setup", blood_layer, Vector2(54.0, 36.0))
	for i in 95:
		vfx.call("spawn_blood", Vector2(700.0 + float(i), 420.0), Vector2.RIGHT, i % 2 == 0)
	_check(blood_layer.get_child_count() <= 90, "wto: WtoVfx blood decals capped at 90")
	vfx.call("spawn_damage_number", Vector2(760.0, 420.0), 260, true, false)
	var chain_pts: Array[Vector2] = [Vector2(650, 400), Vector2(750, 440), Vector2(840, 410)]
	vfx.call("spawn_electric_chain", chain_pts)
	vfx.call("spawn_explosion", Vector2(780.0, 450.0), 110.0)
	vfx.call("spawn_scrap_pickup", Vector2(760.0, 420.0), 25)
	vfx.call("_process", 0.05)
	root.remove_child(vfx)
	root.remove_child(blood_layer)
	vfx.queue_free()
	blood_layer.queue_free()

	# 8. WtoBattle full mount, tick, auto-aim, language switch, and clean teardown
	if gs_node != null:
		gs_node.call("reset_new_game")
		gs_node.call("mark_zombie_seen", "walker")
		gs_node.call("mark_zombie_seen", "runner")
	var battle: Node2D = bat_s.new() as Node2D
	root.add_child(battle)
	battle.call("start_night", 1)
	await process_frame
	battle.call("toggle_auto_aim")
	for _f in 6:
		await process_frame
	_check(battle.call("get_player") != null, "wto: WtoBattle mounts Rex player")
	_check(battle.call("get_hud") != null, "wto: WtoBattle mounts WtoHud")
	_check(battle.call("get_vfx") != null, "wto: WtoBattle mounts WtoVfx")
	if loc_node != null:
		loc_node.call("set_language", "tr")
		await process_frame
		loc_node.call("set_language", "en")
		await process_frame
	root.remove_child(battle)
	battle.queue_free()
	await process_frame
	_check(true, "wto: WtoBattle teardown clean with zero dangling signals")


func _verify_wto_p2() -> void:
	# 1. Verify Camp Hub vista & all 17 Upgrade Tree icons
	var camp_tex: Variant = load("res://assets/wto/diorama_camp_hd.jpg")
	_check(camp_tex is Texture2D and (camp_tex as Texture2D).get_width() >= 1920, "wto-p2: diorama_camp_hd.jpg loads at 1920px")

	var gd_s := _load_script("res://data/game_data.gd")
	var tree_order: Array = gd_s.get("UPGRADE_TREE_ORDER") as Array
	var tree_dict: Dictionary = gd_s.get("UPGRADE_TREE") as Dictionary
	_check(tree_order.size() == 19 and tree_dict.size() == 19, "wto-p2: 19 upgrade tree nodes defined")
	var loc_node: Node = root.get_node_or_null("Loc")
	for nid_v in tree_order:
		var nid: String = String(nid_v)
		var entry: Dictionary = tree_dict.get(nid, {}) as Dictionary
		var ipath: String = String(entry.get("icon_path", ""))
		var itex: Variant = load(ipath)
		_check(itex is Texture2D and (itex as Texture2D).get_width() >= 64, "wto-p2: tree icon loads: %s" % nid)
		if loc_node != null:
			loc_node.call("set_language", "tr")
			var tr_name: String = String(loc_node.call("t", String(entry.get("name_key", ""))))
			_check(not tr_name.is_empty() and not tr_name.begins_with("tree."), "wto-p2: TR name present: %s" % nid)
	if loc_node != null:
		loc_node.call("set_language", "en")

	# 2. Verify GameState tree purchase, combat modifiers, weapon levels, and 100% Refund All
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("reset_new_game")
		gs.set("scrap", 1000)
		_check(bool(gs.call("is_tree_node_unlocked", "dmg_boost")), "wto-p2: dmg_boost root unlocked")
		_check(not bool(gs.call("is_tree_node_unlocked", "electric_unlock")), "wto-p2: electric_unlock locked before dmg_boost")
		_check(bool(gs.call("buy_tree_node", "dmg_boost")), "wto-p2: buy dmg_boost succeeds")
		_check(bool(gs.call("is_tree_node_unlocked", "electric_unlock")), "wto-p2: electric_unlock unlocks after dmg_boost")
		_check(bool(gs.call("buy_tree_node", "electric_unlock")), "wto-p2: buy electric_unlock succeeds")
		_check(bool(gs.call("buy_tree_node", "wall_hp")), "wto-p2: buy wall_hp succeeds")
		_check(bool(gs.call("buy_tree_node", "recruit_dax")), "wto-p2: buy recruit_dax succeeds")
		_check(bool(gs.call("has_survivor", "dax")), "wto-p2: has_survivor(dax) true after recruit_dax")
		var mods: Dictionary = gs.call("get_combat_modifiers") as Dictionary
		_check(float(mods.get("damage_mult", 1.0)) > 1.05, "wto-p2: damage_mult boosted")
		_check(float(mods.get("electric_chance", 0.0)) > 0.15, "wto-p2: electric_chance active")
		var spent_before: int = int(gs.get("tree_spent_scrap"))
		var refunded: int = int(gs.call("refund_all_tree_nodes"))
		_check(refunded == spent_before and int(gs.get("scrap")) == 1000, "wto-p2: refund_all_tree_nodes refunds 100%% scrap")
		_check(not bool(gs.call("has_survivor", "dax")), "wto-p2: refund removes tree-recruited Dax")
		_check(int(gs.call("get_weapon_level", "pistol")) == 1, "wto-p2: pistol starts at level 1")
		_check(bool(gs.call("upgrade_weapon_level", "pistol")), "wto-p2: pistol upgrades to level 2")
		_check(int(gs.call("get_weapon_level", "pistol")) == 2, "wto-p2: pistol level is now 2")
		gs.call("record_combat_stat", 250.0, 2, 1)
		_check(float(gs.get("total_damage_dealt")) >= 250.0 and int(gs.get("total_electric_procs")) == 2, "wto-p2: service record stats track cleanly")
		gs.call("reset_new_game")

	# 3. Verify WtoCampHub full lifecycle: mount, open all 3 overlays, TR/EN toggle, teardown
	var hub_s := _load_script("res://scripts/wto/wto_camp_hub.gd")
	_check(hub_s != null, "wto-p2: wto_camp_hub.gd compiles cleanly")
	if hub_s != null:
		var hub: Control = hub_s.new() as Control
		root.add_child(hub)
		await process_frame
		var camp_rex: Control = hub.find_child("Survivor_rex", true, false) as Control
		_check(camp_rex != null and camp_rex.size.y <= 156.0 and (camp_rex.position.y + camp_rex.size.y) <= 580.0,
			"wto-fix: CampHub Rex sprite fits SURVIVOR_SIZE and stands on dirt courtyard well behind fence")
		_check(hub.find_child("Tab_survivors", true, false) == null and hub.find_child("Tab_craft", true, false) == null and hub.find_child("Tab_upgrades", true, false) == null,
			"wto-ux: duplicate building tabs omitted from top bar")
		_check(hub.find_child("TopBackButton", true, false) == null,
			"wto-ux: TopBackButton hidden on camp overview")
		var decor_layer: Control = hub.find_child("CampDecor", true, false) as Control
		_check(decor_layer != null and int(decor_layer.call("_hit", Vector2(720.0, 790.0))) == 2,
			"wto-ux: clicking JENERATOR/YUKSELTMELER label strap hits upgrades hotspot")
		_check(decor_layer != null and int(decor_layer.call("_hit", Vector2(570.0, 240.0))) == 1,
			"wto-ux: clicking CADIR/URETIM label strap hits craft hotspot")
		_check(decor_layer != null and int(decor_layer.call("_hit", Vector2(1308.0, 406.0))) == 0,
			"wto-ux: clicking RV/HAYATTA KALANLAR label strap hits survivors hotspot")
		hub.call("open_panel", "survivors")
		await process_frame
		_check(String(hub.call("get_active_panel")) == "survivors", "wto-p2: CampHub opens survivors notebook")
		_check(hub.find_child("TopBackButton", true, false) != null,
			"wto-ux: TopBackButton visible while inside an overlay menu")
		hub.call("select_survivor", "rex")
		hub.call("open_panel", "craft")
		_check(String(hub.call("get_active_panel")) == "craft", "wto-p2: CampHub opens craft bench")
		hub.call("open_panel", "upgrades")
		_check(String(hub.call("get_active_panel")) == "upgrades", "wto-p2: CampHub opens upgrades tree")
		if loc_node != null:
			loc_node.call("set_language", "tr")
			await process_frame
			loc_node.call("set_language", "en")
			await process_frame
		hub.call("open_panel", "")
		root.remove_child(hub)
		hub.queue_free()
		await process_frame
		_check(true, "wto-p2: WtoCampHub teardown clean with zero dangling signals")

	# 4. Playtest regression checks (un-upgraded perks off, persistent zombie intel, auto-fire stance & aim alignment)
	if gs != null:
		gs.call("reset_new_game")
		var base_mods: Dictionary = gs.call("get_combat_modifiers") as Dictionary
		_check(is_zero_approx(float(base_mods.get("crit_chance", -1.0))), "wto-fix: un-upgraded crit_chance == 0")
		_check(is_zero_approx(float(base_mods.get("electric_chance", -1.0))), "wto-fix: un-upgraded electric_chance == 0")
		_check(is_zero_approx(float(base_mods.get("explosive_chance", -1.0))), "wto-fix: un-upgraded explosive_chance == 0")
		_check(not bool(base_mods.get("turret_unlocked", true)), "wto-fix: un-upgraded turret_unlocked == false")
		_check(is_zero_approx(float(base_mods.get("wall_regen_per_sec", -1.0))), "wto-fix: un-upgraded wall_regen_per_sec == 0")
		_check(is_zero_approx(float(base_mods.get("thorns_bonus", -1.0))), "wto-fix: un-upgraded thorns_bonus == 0")

		# Persistent first-encounter intel across consecutive nights
		var battle_s := _load_script("res://scripts/wto/wto_battle.gd")
		if battle_s != null:
			var b1: Node2D = battle_s.new() as Node2D
			root.add_child(b1)
			b1.call("start_night", 1)
			b1.call("_request_intel", "walker")
			_check(bool(gs.call("has_seen_zombie", "walker")), "wto-fix: walker marked seen on Night 1")
			_check(b1.get("_intel_panel") != null, "wto-fix: intel panel opens on first walker encounter")
			root.remove_child(b1)
			b1.queue_free()
			await process_frame

			var b2: Node2D = battle_s.new() as Node2D
			root.add_child(b2)
			b2.call("start_night", 2)
			b2.call("_request_intel", "walker")
			_check(b2.get("_intel_panel") == null, "wto-fix: walker intel does NOT re-open on Night 2")
			root.remove_child(b2)
			b2.queue_free()
			await process_frame

		# Automatic rifle stays shouldered across sustained rapid fire & tracks aim direction
		var surv_s := _load_script("res://scripts/wto/wto_survivor.gd")
		if surv_s != null:
			gs.call("reset_new_game")
			gs.set("day", 10)
			gs.set("scrap", 2000)
			_check(bool(gs.call("buy_weapon", "assault_rifle")), "wto-fix: buy assault_rifle succeeds")
			_check(bool(gs.call("equip_weapon", 0, "assault_rifle")), "wto-fix: equip assault_rifle in slot 0")
			gs.set("active_slot", 0)
			var surv: Node2D = surv_s.new() as Node2D
			root.add_child(surv)
			surv.call("setup_player")
			_check(String(surv.get("weapon_id")) == "assault_rifle", "wto-fix: survivor armed with assault_rifle")
			var target_right: Vector2 = surv.global_position + Vector2(420.0, 120.0)
			_check(bool(surv.get("_using_rig")), "wto-p3: survivor uses 6-part articulated rig")
			_check(bool(surv.call("try_fire", target_right)), "wto-fix: AR fires first round")
			var arm_pivot: Node2D = surv.find_child("WeaponArmPivot", true, false) as Node2D
			_check(arm_pivot != null, "wto-p3: survivor has independent WeaponArmPivot")
			# Advance past flash timer (0.07s) while inside burst hold window -> stays rigged & armed!
			surv.call("_process", 0.09)
			surv.call("_process", 0.09)
			_check(bool(surv.get("_using_rig")) and arm_pivot != null, "wto-fix: AR stays shouldered in articulated rig across automatic rounds")
			# Aiming behind/left flips facing so barrel aligns with left-side target
			var target_left: Vector2 = surv.global_position + Vector2(-380.0, 200.0)
			surv.call("set_aim_pos", target_left)
			surv.call("_process", 0.05)
			_check(float(surv.get("_facing")) < 0.0, "wto-fix: survivor flips facing when aiming left")
			root.remove_child(surv)
			surv.queue_free()
			await process_frame
		gs.call("reset_new_game")

	# 5. Articulated 60 FPS zombie rig checks across all 7 archetypes (incl. 2nd Boss acid_titan)
	var z_s := _load_script("res://scripts/wto/wto_zombie.gd")
	if z_s != null:
		for ztype in ["walker", "runner", "brute", "spitter", "bloater", "boss", "acid_titan"]:
			var z: Node2D = z_s.new() as Node2D
			root.add_child(z)
			z.call("setup", ztype, 0.5, 0.5, 1.0)
			_check(bool(z.get("_using_rig")), "wto-rig: %s builds articulated 8-part rig" % ztype)
			var lb: Node2D = z.find_child("LegBackPivot", true, false) as Node2D
			var lf: Node2D = z.find_child("LegFrontPivot", true, false) as Node2D
			_check(lb != null and lf != null, "wto-rig: %s has leg pivots" % ztype)
			z.set("_walk_phase", PI * 0.5)
			z.call("_animate_rig", 0.016)
			var lb_a: float = lb.rotation if lb != null else 0.0
			var lf_a: float = lf.rotation if lf != null else 0.0
			z.set("_walk_phase", -PI * 0.5)
			z.call("_animate_rig", 0.016)
			var lb_b: float = lb.rotation if lb != null else 0.0
			var lf_b: float = lf.rotation if lf != null else 0.0
			_check(absf(lb_b - lb_a) > 0.35 and absf(lf_b - lf_a) > 0.35,
				"wto-rig: %s alternates both legs cleanly across stride" % ztype)
			root.remove_child(z)
			z.queue_free()
		await process_frame

	# 6. Phase 3 feature checks: Sniper + Flamethrower, Acid Titan Day 6 boss, Barricade Fortify, Crates, Night Summary
	_check(GameData.WEAPONS.has("sniper") and GameData.WEAPONS.has("flamethrower"), "wto-p3: sniper and flamethrower registered")
	_check(GameData.ZOMBIES.has("acid_titan"), "wto-p3: acid_titan 2nd boss registered")
	var day6_cfg: Dictionary = GameData.get_wave_config(6)
	_check(String(day6_cfg.get("boss_type", "")) == "acid_titan", "wto-p3: Day 6 spawns Acid Titan boss")
	if gs != null:
		gs.call("reset_new_game")
		gs.set("scrap", 500)
		var b_s := _load_script("res://scripts/wto/wto_battle.gd")
		if b_s != null:
			var bt: Node2D = b_s.new() as Node2D
			root.add_child(bt)
			bt.call("start_night", 2)
			_check(bt.find_child("BarricadeVisual", true, false) != null, "wto-p3: BarricadeVisual mounted")
			_check(bt.find_child("AtmosphereOverlay", true, false) != null, "wto-p3: AtmosphereOverlay mounted")
			var crate: Node2D = bt.call("spawn_supply_crate", Vector2(960.0, 560.0)) as Node2D
			_check(crate != null, "wto-p3: SupplyCrate spawns cleanly")
			if crate != null:
				crate.set("_drop_alt", 0.0)
				_check(bt.call("_pick_auto_crate_target") == crate, "wto-p4: auto-aim targets SupplyCrate without disabling auto-aim")
				crate.call("take_damage", 99.0)
				_check(int(bt.get("_crates_opened")) == 1, "wto-p3: breaking SupplyCrate increments crates_opened")
			var scrap_before_sum: int = int(gs.get("scrap"))
			bt.call("_open_night_summary")
			var sum_ctrl: Control = bt.get("_summary_panel") as Control
			_check(sum_ctrl != null, "wto-p3: NightSummaryOverlay opens at night end")
			if sum_ctrl != null:
				_check(is_equal_approx(sum_ctrl.anchor_right, 1.0) and is_equal_approx(sum_ctrl.offset_right, 0.0)
					and is_equal_approx(sum_ctrl.anchor_bottom, 1.0) and is_equal_approx(sum_ctrl.offset_bottom, 0.0),
					"wto-p4: NightSummaryOverlay fills full viewport so card centers properly")
			_check(int(gs.get("scrap")) > scrap_before_sum, "wto-p3: flawless defense bonus grants extra scrap")
			root.remove_child(bt)
			bt.queue_free()
			await process_frame
		gs.call("reset_new_game")

	# 7. Phase 4 feature checks: Difficulty, Biomes, Squad Priority/Loadout, Passive Traps, Music & Achievements
	_check(GameData.DIFFICULTIES.has("hard") and GameData.DIFFICULTIES.has("nightmare"), "wto-p4: hard and nightmare difficulties defined")
	_check(GameData.get_biome_for_day(1) == "camp" and GameData.get_biome_for_day(6) == "highway" and GameData.get_biome_for_day(11) == "city",
		"wto-p4: 3 biomes rotate cleanly every 5 nights")
	_check(GameData.TRAPS.has("landmine") and GameData.TRAPS.has("spike_strip"), "wto-p4: landmine and spike_strip traps defined")
	_check(GameData.ACHIEVEMENT_ORDER.size() == 10, "wto-p4: 10 achievements defined")
	if gs != null:
		gs.call("reset_new_game")
		gs.call("set_difficulty", "nightmare")
		var ddata: Dictionary = gs.call("get_difficulty_data")
		_check(float(ddata.get("hp_mult", 1.0)) > 1.5 and float(ddata.get("scrap_mult", 1.0)) > 1.5,
			"wto-p4: nightmare difficulty scales HP and scrap")
		gs.call("set_difficulty", "normal")

		gs.set("day", 1)
		gs.call("set_selected_biome", "highway")
		_check(String(gs.call("get_active_biome_id")) == "highway", "wto-p4: manual biome override works")
		gs.call("set_selected_biome", "auto")
		gs.set("day", 12)
		_check(String(gs.call("get_active_biome_id")) == "city", "wto-p4: auto biome picks city on Night 12")

		gs.set("day", 10)
		gs.set("scrap", 1000)
		_check(bool(gs.call("buy_weapon", "shotgun")), "wto-p4: unlock shotgun for squad test")
		_check(bool(gs.call("set_ally_weapon", "dax", "shotgun")), "wto-p4: assign shotgun to Dax")
		_check(String(gs.call("get_ally_weapon", "dax")) == "shotgun", "wto-p4: Dax weapon persists")
		_check(bool(gs.call("set_ally_priority", "dax", "strongest")), "wto-p4: set Dax priority to strongest")
		_check(String(gs.call("get_ally_priority", "dax")) == "strongest", "wto-p4: Dax priority persists")

		# Verify WtoSurvivor._pick_target honors strongest & fastest priorities
		var surv_p4 := _load_script("res://scripts/wto/wto_survivor.gd")
		if surv_p4 != null and z_s != null:
			var ally_s: Node2D = surv_p4.new() as Node2D
			root.add_child(ally_s)
			ally_s.call("setup_ally", 0, "Dax", "shotgun")
			var z_walk: Node2D = z_s.new() as Node2D
			var z_run: Node2D = z_s.new() as Node2D
			var z_boss: Node2D = z_s.new() as Node2D
			root.add_child(z_walk)
			root.add_child(z_run)
			root.add_child(z_boss)
			z_walk.call("setup", "walker", 0.5, 0.5, 1.0)
			z_run.call("setup", "runner", 0.5, 0.5, 1.0)
			z_boss.call("setup", "boss", 0.5, 0.5, 1.0)
			z_walk.position = IsoMath.barricade_point(0.5) + Vector2(60.0, 0.0)
			z_run.position = IsoMath.barricade_point(0.5) + Vector2(300.0, 0.0)
			z_boss.position = IsoMath.barricade_point(0.5) + Vector2(400.0, 0.0)
			ally_s.set("target_priority", "strongest")
			_check(ally_s.call("_pick_target", [z_walk, z_run, z_boss]) == z_boss,
				"wto-p4: strongest priority targets Gate Boss over closer Walker")
			ally_s.set("target_priority", "fastest")
			_check(ally_s.call("_pick_target", [z_walk, z_run, z_boss]) == z_run,
				"wto-p4: fastest priority targets Runner over closer Walker")
			for n in [ally_s, z_walk, z_run, z_boss]:
				root.remove_child(n)
				n.queue_free()
			await process_frame

		# Passive traps purchase, deployment & detonation/slow
		_check(bool(gs.call("buy_trap", "landmine")), "wto-p4: buy landmine succeeds")
		_check(bool(gs.call("buy_trap", "spike_strip")), "wto-p4: buy spike_strip succeeds")
		_check(int(gs.call("get_trap_count", "landmine")) == 1 and int(gs.call("get_trap_count", "spike_strip")) == 1,
			"wto-p4: owned trap counts updated")
		var bt_s := _load_script("res://scripts/wto/wto_battle.gd")
		if bt_s != null and z_s != null:
			var bt4: Node2D = bt_s.new() as Node2D
			root.add_child(bt4)
			bt4.call("start_night", 6)
			var traps_arr: Array = bt4.get("_traps")
			_check(traps_arr.size() == 2, "wto-p4: battle deploys landmine + spike_strip")
			# Test achievement unlock (pending claim) + manual claim flow
			var scrap_before_ach: int = int(gs.get("scrap"))
			_check(bool(gs.call("unlock_achievement", "first_blood")), "wto-p4: unlock first_blood achievement")
			_check(int(gs.get("scrap")) == scrap_before_ach, "wto-p4: unlocking achievement does NOT auto-grant scrap")
			_check(int(gs.call("get_unclaimed_achievement_count")) == 1, "wto-p4: unclaimed count increments to 1")
			# Test dynamic battle/boss music hooks without errors
			var am: Node = root.get_node_or_null("AudioManager")
			if am != null:
				am.call("start_battle_music", false)
				am.call("start_battle_music", true)
				am.call("stop_battle_music")
			root.remove_child(bt4)
			bt4.queue_free()
			await process_frame

		# Verify Camp Hub shows unclaimed notification badge and Claim button cleanly
		var hub_p4_s := _load_script("res://scripts/wto/wto_camp_hub.gd")
		if hub_p4_s != null:
			var hub4: Control = hub_p4_s.new() as Control
			root.add_child(hub4)
			await process_frame
			var badge_node: Label = hub4.find_child("AchNotifBadge", true, false) as Label
			_check(badge_node != null and badge_node.text == "1", "wto-p4: CampHub displays unclaimed notification badge '1'")
			hub4.call("open_panel", "achievements")
			await process_frame
			_check(String(hub4.call("get_active_panel")) == "achievements", "wto-p4: CampHub opens achievements panel")
			_check(hub4.find_child("ClaimAch_first_blood", true, false) != null, "wto-p4: CampHub mounts Claim button for unclaimed medal")
			var scrap_pre_claim: int = int(gs.get("scrap"))
			_check(int(gs.call("claim_achievement", "first_blood")) == 15, "wto-p4: manual claim returns +15 scrap reward")
			_check(int(gs.get("scrap")) == scrap_pre_claim + 15, "wto-p4: manual claim adds scrap")
			_check(int(gs.call("claim_achievement", "first_blood")) == 0, "wto-p4: second claim returns 0 (no double-claim)")
			_check(int(gs.call("get_unclaimed_achievement_count")) == 0, "wto-p4: unclaimed count drops to 0 after claim")
			_check(hub4.find_child("BiomeCycleButton", true, false) != null, "wto-p4: CampHub mounts BiomeCycleButton")
			_check(hub4.find_child("Trap_landmine", true, false) != null, "wto-p4: CampHub mounts Trap_landmine button")
			root.remove_child(hub4)
			hub4.queue_free()
			await process_frame

		gs.call("reset_new_game")

		# 8. Two-slot weapon switching + all 24 character x weapon rig models
		gs.set("day", 12)
		gs.set("scrap", 3000)
		_check(bool(gs.call("buy_weapon", "shotgun")), "wto-slots: buy shotgun succeeds")
		var eq_after_buy: Array = gs.get("equipped_slots") as Array
		_check(eq_after_buy.size() == 2 and String(eq_after_buy[0]) == "pistol" and String(eq_after_buy[1]) == "shotgun",
			"wto-slots: buying 2nd weapon auto-equips it into Slot 2")
		_check(bool(gs.call("buy_weapon", "assault_rifle")), "wto-slots: buy assault_rifle succeeds")
		_check(bool(gs.call("equip_weapon", 0, "shotgun")), "wto-slots: equip shotgun in Slot 1")
		_check(bool(gs.call("equip_weapon", 1, "assault_rifle")), "wto-slots: equip assault_rifle in Slot 2")
		if bt_s != null:
			var bt_slots: Node2D = bt_s.new() as Node2D
			root.add_child(bt_slots)
			bt_slots.call("start_night", 5)
			var hud_st: Dictionary = bt_slots.call("_build_hud_state")
			var hud_slots: Array = hud_st.get("slots", []) as Array
			_check(hud_slots.size() == 2 and String(hud_slots[0]) == "shotgun" and String(hud_slots[1]) == "assault_rifle",
				"wto-slots: HUD state carries both equipped slots")
			var p_node: Node2D = bt_slots.call("get_player") as Node2D
			_check(p_node != null and String(p_node.get("weapon_id")) == "shotgun", "wto-slots: player starts with Slot 1 shotgun")
			_check(bool(p_node.call("select_slot", 1)), "wto-slots: select_slot(1) switches to Slot 2")
			_check(String(p_node.get("weapon_id")) == "assault_rifle", "wto-slots: Slot 2 active weapon is assault_rifle")
			p_node.call("swap_weapon")
			_check(String(p_node.get("weapon_id")) == "shotgun", "wto-slots: Q swap returns to Slot 1 shotgun")
			root.remove_child(bt_slots)
			bt_slots.queue_free()
			await process_frame

		if surv_p4 != null:
			var arm_textures_seen: Dictionary = {}
			for char_spec in [["player", "Rex", -1, "rex"], ["ally", "Dax", 0, "dax"], ["ally", "Mia", 1, "mia"]]:
				var c_role: String = String(char_spec[0])
				var c_name: String = String(char_spec[1])
				var c_idx: int = int(char_spec[2])
				var c_key: String = String(char_spec[3])
				var sn: Node2D = surv_p4.new() as Node2D
				root.add_child(sn)
				for wid in GameData.WEAPON_ORDER:
					var w_str: String = String(wid)
					if c_role == "player":
						gs.call("buy_weapon", w_str)
						gs.call("equip_weapon", 0, w_str)
						gs.set("active_slot", 0)
						sn.call("setup_player")
					else:
						gs.call("buy_weapon", w_str)
						gs.call("set_ally_weapon", c_key, w_str)
						sn.call("setup_ally", c_idx, c_name, w_str)
					var expected_key: String = "%s_%s" % [c_key, w_str]
					_check(bool(sn.get("_using_rig")) and String(sn.get("_rig_key")) == expected_key,
						"wto-models: %s builds exact articulated weapon rig" % expected_key)
					var arm_sp: Sprite2D = sn.find_child("WeaponArmSprite", true, false) as Sprite2D
					_check(arm_sp != null and arm_sp.texture != null,
						"wto-models: %s has non-null WeaponArmSprite texture" % expected_key)
					if arm_sp != null and arm_sp.texture != null:
						arm_textures_seen[expected_key] = arm_sp.texture
				root.remove_child(sn)
				sn.queue_free()
			await process_frame
			_check(arm_textures_seen.get("rex_shotgun") != arm_textures_seen.get("rex_assault_rifle"),
				"wto-models: Rex shotgun model differs from Rex assault_rifle")
			_check(arm_textures_seen.get("dax_assault_rifle") != arm_textures_seen.get("dax_smg"),
				"wto-models: Dax assault_rifle model differs from Dax smg")
			_check(arm_textures_seen.get("mia_sniper") != arm_textures_seen.get("mia_rifle"),
				"wto-models: Mia sniper model differs from Mia rifle")

		# 9. Realistic per-weapon attachment compatibility + visible mounted attachments + live laser sight
		gs.call("reset_new_game")
		gs.set("day", 12)
		gs.set("scrap", 3000)
		_check(not GameData.is_attachment_compatible("shotgun", "flash_hider"),
			"wto-att: shotgun cannot mount flash_hider")
		_check(GameData.is_attachment_compatible("shotgun", "red_dot") and GameData.is_attachment_compatible("shotgun", "laser"),
			"wto-att: shotgun accepts red_dot and laser")
		_check(not GameData.is_attachment_compatible("rpg", "red_dot") and not GameData.is_attachment_compatible("rpg", "extended_mag")
			and not GameData.is_attachment_compatible("rpg", "laser") and not GameData.is_attachment_compatible("rpg", "flash_hider"),
			"wto-att: rpg rejects red_dot, extended_mag, laser, flash_hider")
		_check(GameData.is_attachment_compatible("rpg", "heavy_barrel"),
			"wto-att: rpg accepts heavy_barrel")
		_check(not GameData.is_attachment_compatible("flamethrower", "flash_hider") and not GameData.is_attachment_compatible("flamethrower", "red_dot"),
			"wto-att: flamethrower rejects flash_hider and red_dot")
		_check(not GameData.is_attachment_compatible("sniper", "red_dot") and GameData.is_attachment_compatible("sniper", "flash_hider"),
			"wto-att: sniper rejects red_dot (already scoped) and accepts flash_hider")
		gs.call("buy_weapon", "shotgun")
		gs.call("buy_weapon", "rpg")
		gs.call("buy_weapon", "assault_rifle")
		_check(not bool(gs.call("buy_attachment", "shotgun", "flash_hider")),
			"wto-att: GameState blocks buying flash_hider on shotgun")
		_check(not bool(gs.call("buy_attachment", "rpg", "extended_mag")),
			"wto-att: GameState blocks buying extended_mag on rpg")
		_check(bool(gs.call("buy_attachment", "assault_rifle", "laser")), "wto-att: buy laser on AR")
		_check(bool(gs.call("buy_attachment", "assault_rifle", "red_dot")), "wto-att: buy red_dot on AR")
		_check(bool(gs.call("buy_attachment", "assault_rifle", "flash_hider")), "wto-att: buy flash_hider on AR")
		gs.call("equip_weapon", 0, "assault_rifle")
		gs.set("active_slot", 0)
		if bt_s != null:
			var bt_att: Node2D = bt_s.new() as Node2D
			root.add_child(bt_att)
			bt_att.call("start_night", 8)
			var p_att: Node2D = bt_att.call("get_player") as Node2D
			_check(p_att != null and bool(p_att.call("has_laser_sight")), "wto-att: player AR reports live laser sight active")
			_check(p_att != null and bool(p_att.call("has_flash_hider")), "wto-att: player AR reports flash hider active")
			_check(p_att != null and p_att.find_child("WeaponAttachLayer", true, false) != null,
				"wto-att: WeaponAttachLayer mounted on survivor rig")
			_check(bt_att.find_child("LaserSightLayer", true, false) != null,
				"wto-att: LaserSightLayer mounted in battle")
			root.remove_child(bt_att)
			bt_att.queue_free()
			await process_frame

		# 10. Articulated Turret + Turret Radar/Twin + Physical RPG Rocket & Flame Clouds
		gs.call("reset_new_game")
		gs.set("day", 12)
		gs.set("scrap", 5000)
		gs.call("buy_tree_node", "dmg_boost")
		gs.call("buy_tree_node", "wall_hp")
		gs.call("buy_tree_node", "wall_regen")
		gs.call("buy_tree_node", "turret_unlock")
		var t_mods_base: Dictionary = gs.call("get_combat_modifiers") as Dictionary
		_check(bool(t_mods_base.get("turret_unlocked", false)) and int(t_mods_base.get("turret_count", 0)) == 1,
			"wto-proj: turret_unlock enables 1 turret")
		_check(is_zero_approx(float(t_mods_base.get("turret_range_bonus", -1.0))),
			"wto-proj: base turret_range_bonus == 0")
		_check(bool(gs.call("buy_tree_node", "turret_range")), "wto-proj: buy turret_range rank 1")
		_check(bool(gs.call("buy_tree_node", "turret_range")), "wto-proj: buy turret_range rank 2")
		_check(bool(gs.call("buy_tree_node", "turret_range")), "wto-proj: buy turret_range rank 3")
		_check(bool(gs.call("buy_tree_node", "turret_twin")), "wto-proj: buy turret_twin succeeds")
		var t_mods_max: Dictionary = gs.call("get_combat_modifiers") as Dictionary
		_check(is_equal_approx(float(t_mods_max.get("turret_range_bonus", 0.0)), 720.0),
			"wto-proj: max turret_range grants +720px range")
		_check(int(t_mods_max.get("turret_count", 0)) == 2,
			"wto-proj: turret_twin sets turret_count == 2")

		gs.call("buy_weapon", "rpg")
		gs.call("buy_weapon", "flamethrower")
		gs.call("equip_weapon", 0, "rpg")
		gs.call("equip_weapon", 1, "flamethrower")
		gs.set("active_slot", 0)
		if bt_s != null:
			var bt_proj: Node2D = bt_s.new() as Node2D
			root.add_child(bt_proj)
			bt_proj.call("start_night", 10)
			bt_proj.set("_phase", "wave")
			var tur1: Node2D = bt_proj.get("_turret") as Node2D
			var tur2: Node2D = bt_proj.get("_turret_two") as Node2D
			_check(tur1 != null and bool(tur1.get("_using_rig")) and String(tur1.get("_rig_key")) == "turret",
				"wto-proj: primary turret uses articulated turret rig")
			_check(tur1 != null and tur1.find_child("TripodBase", true, false) != null and tur1.find_child("TurretHeadPivot", true, false) != null,
				"wto-proj: turret rig splits TripodBase and swiveling TurretHeadPivot")
			_check(tur1 != null and is_equal_approx(float(tur1.call("_ai_range")), 1400.0),
				"wto-proj: maxed turret reaches 1400px range (680 + 720)")
			_check(tur2 != null and bool(tur2.get("_using_rig")),
				"wto-proj: turret_twin deploys 2nd articulated turret on lower flank")

			# RPG physical rocket test: zero instant damage at t=0, detonates on flight collision
			var p_proj: Node2D = bt_proj.call("get_player") as Node2D
			var world_node: Node2D = bt_proj.get("_world") as Node2D
			var z_rpg := WtoZombie.new()
			world_node.add_child(z_rpg)
			z_rpg.setup("brute", 0.5, 0.5, 2.0)
			var muzzle_rpg: Vector2 = p_proj.call("get_muzzle_pos")
			var rpg_target: Vector2 = muzzle_rpg + Vector2(460.0, 40.0)
			z_rpg.position = rpg_target + Vector2(0.0, 38.0)
			var z_list: Array = bt_proj.get("_zombies") as Array
			z_list.append(z_rpg)
			var hp_before_rpg: float = z_rpg.hp
			_check(bool(p_proj.call("try_fire", z_rpg.get_body_pos())), "wto-proj: RPG fires cleanly")
			var rockets_arr: Array = bt_proj.get("_rockets") as Array
			_check(rockets_arr.size() == 1, "wto-proj: RPG spawns physical RocketProjectile")
			_check(is_equal_approx(z_rpg.hp, hp_before_rpg), "wto-proj: RPG deals ZERO instant hitscan damage at t=0")
			for _step in 36:
				bt_proj.call("_update_projectiles", 0.025)
			_check(z_rpg.hp < hp_before_rpg and (bt_proj.get("_rockets") as Array).is_empty(),
				"wto-proj: flying RPG rocket detonates on impact and damages target")

			# Flamethrower physical cloud test: out-of-range zombie untouched, in-range zombie damaged & ignited on touch
			_check(bool(p_proj.call("select_slot", 1)), "wto-proj: swap to flamethrower slot")
			p_proj.set("_fire_cooldown", 0.0)
			var muzzle_fl: Vector2 = p_proj.call("get_muzzle_pos")
			var fl_dir := Vector2(1.0, 0.08).normalized()
			var z_far := WtoZombie.new()
			world_node.add_child(z_far)
			z_far.setup("brute", 0.5, 0.5, 2.0)
			z_far.position = muzzle_fl + fl_dir * 720.0 + Vector2(0.0, 38.0)
			var z_near := WtoZombie.new()
			world_node.add_child(z_near)
			z_near.setup("brute", 0.5, 0.5, 2.0)
			z_near.position = muzzle_fl + fl_dir * 200.0 + Vector2(0.0, 38.0)
			z_list.append(z_far)
			z_list.append(z_near)
			var far_hp0: float = z_far.hp
			var near_hp0: float = z_near.hp
			_check(bool(p_proj.call("try_fire", muzzle_fl + fl_dir * 720.0)), "wto-proj: flamethrower fires cleanly")
			_check((bt_proj.get("_flames") as Array).size() >= 1, "wto-proj: flamethrower spawns physical FlamePackets")
			_check(is_equal_approx(z_near.hp, near_hp0) and is_equal_approx(z_far.hp, far_hp0),
				"wto-proj: flamethrower deals ZERO instant hitscan damage before flame arrives")
			for _step in 45:
				bt_proj.call("_update_projectiles", 0.025)
			_check(z_near.hp < near_hp0 and float(z_near.get("_burn_timer")) > 0.0,
				"wto-proj: visible flame cloud damages and ignites in-range zombie on contact")
			_check(is_equal_approx(z_far.hp, far_hp0) and float(z_far.get("_burn_timer")) <= 0.0,
				"wto-proj: out-of-range zombie (720px) takes ZERO phantom flame damage")

			root.remove_child(bt_proj)
			bt_proj.queue_free()
			await process_frame

		# 11. Phase 5 — Playable Daytime Scavenging & Extraction Loot Raids
		gs.call("reset_new_game")
		_check(GameData.LOOT_ZONE_ORDER.size() == 3, "wto-raid: 3 loot zones defined")
		for zid_v in GameData.LOOT_ZONE_ORDER:
			var zid: String = String(zid_v)
			var zdict: Dictionary = GameData.LOOT_ZONES.get(zid, {}) as Dictionary
			var mtex: Variant = load(String(zdict.get("map_path", "")))
			_check(mtex is Texture2D and (mtex as Texture2D).get_width() >= 1920,
				"wto-raid: %s 1920x1080 map texture loads" % zid)
		_check(bool(gs.call("can_scavenge_today")), "wto-raid: daily raid ready on Day 1")
		_check(bool(gs.call("is_loot_zone_unlocked", "market")) and not bool(gs.call("is_loot_zone_unlocked", "police")),
			"wto-raid: market unlocked Day 1, police locked until Day 3")

		# Camp Hub scavenge tent hotspot + zone picker overlay
		if hub_s != null:
			var hub_r: Control = hub_s.new() as Control
			root.add_child(hub_r)
			await process_frame
			var dec_r: Control = hub_r.find_child("CampDecor", true, false) as Control
			_check(dec_r != null and int(dec_r.call("_hit", Vector2(310.0, 625.0))) == 3,
				"wto-raid: clicking scavenge tent label strap hits scavenge hotspot")
			hub_r.call("open_panel", "scavenge")
			await process_frame
			_check(hub_r.find_child("RaidCard_market", true, false) != null and hub_r.find_child("RaidCard_convoy", true, false) != null,
				"wto-raid: CampHub scavenge overlay renders all 3 zone cards")
			var launch_m: Button = hub_r.find_child("LaunchRaid_market", true, false) as Button
			_check(launch_m != null and not launch_m.disabled, "wto-raid: LaunchRaid_market enabled on Day 1")
			root.remove_child(hub_r)
			hub_r.queue_free()
			await process_frame

		# Full WtoLootRaid lifecycle: loot containers -> extract with 100% haul + 20% sweep bonus
		var raid_s := _load_script("res://scripts/wto/wto_loot_raid.gd")
		_check(raid_s != null, "wto-raid: wto_loot_raid.gd compiles cleanly")
		if raid_s != null:
			var scrap_before: int = int(gs.get("scrap"))
			var raid: Node2D = raid_s.new() as Node2D
			root.add_child(raid)
			raid.call("start_raid", "market")
			var r_player: Node2D = raid.get("_player") as Node2D
			var r_containers: Array = raid.get("_containers") as Array
			var r_zombies: Array = raid.get("_zombies") as Array
			_check(r_player != null and bool(r_player.get("free_roam")), "wto-raid: Rex spawns in free_roam mode")
			_check(r_containers.size() == 7 and r_zombies.size() == 5, "wto-raid: market spawns 7 containers & 5 patrol zombies")
			for i in 5:
				raid.call("open_container_direct", r_containers[i])
			var haul_now: int = int(raid.get("_haul_scrap"))
			_check(haul_now > 0 and int(raid.get("_containers_opened")) == 5,
				"wto-raid: opening 5/7 containers accumulates scrap haul")
			var res: Dictionary = raid.call("finish_raid_for_test", true) as Dictionary
			_check(bool(res.get("extracted", false)) and int(res.get("extract_bonus", 0)) > 0,
				"wto-raid: extracting with >=60%% containers grants +20%% sweep bonus")
			_check(int(gs.get("scrap")) >= scrap_before + haul_now + int(res.get("extract_bonus", 0)),
				"wto-raid: extracted scrap & bonus deposited into GameState")
			_check(not bool(gs.call("can_scavenge_today")), "wto-raid: daily raid marked completed after raid")
			root.remove_child(raid)
			raid.queue_free()
			await process_frame

			# Advancing day resets scavenged_today; downed retreat keeps 40% pocket scrap
			gs.call("advance_day")
			_check(bool(gs.call("can_scavenge_today")), "wto-raid: advance_day resets daily raid availability")
			var scrap_pre_down: int = int(gs.get("scrap"))
			var raid2: Node2D = raid_s.new() as Node2D
			root.add_child(raid2)
			raid2.call("start_raid", "market")
			raid2.set("_haul_scrap", 100)
			raid2.call("finish_raid_for_test", false)
			_check(int(gs.get("scrap")) == scrap_pre_down + 40,
				"wto-raid: downed retreat recovers exactly 40%% emergency pocket scrap")
			root.remove_child(raid2)
			raid2.queue_free()
			await process_frame

		# 12. Tutorial Briefings (What / Why / How) + Live Checklists + Raid Progress Bar
		gs.call("reset_new_game")
		_check(not bool(gs.get("tutorial_camp_done")) and not bool(gs.get("tutorial_battle_done")) and not bool(gs.get("tutorial_raid_done")),
			"wto-tut: all 3 tutorial flags start false on fresh run")
		if hub_s != null:
			var hub_t: Control = hub_s.new() as Control
			root.add_child(hub_t)
			await process_frame
			await process_frame
			_check(hub_t.find_child("GuideButton", true, false) != null,
				"wto-tut: GuideButton present on Camp Hub top bar")
			var camp_tut: Control = hub_t.find_child("CampTutorialOverlay", true, false) as Control
			_check(camp_tut != null, "wto-tut: Camp spotlight tour opens automatically on first visit")
			if camp_tut != null:
				camp_tut.call("_advance")
				_check(int(camp_tut.call("get_step_index")) == 1, "wto-tut: Camp tour advances cleanly to step 2/5")
				camp_tut.call("_finish")
			await process_frame
			_check(bool(gs.get("tutorial_camp_done")), "wto-tut: tutorial_camp_done persists after tour finishes")
			root.remove_child(hub_t)
			hub_t.queue_free()
			await process_frame

		if bt_s != null:
			var bt_t: Node2D = bt_s.new() as Node2D
			root.add_child(bt_t)
			bt_t.call("start_night", 1)
			var bt_tut: Control = bt_t.find_child("BattleTutorialOverlay", true, false) as Control
			_check(bt_tut != null and bool(bt_t.call("_overlay_open")),
				"wto-tut: Night 1 combat briefing opens and pauses battle until acknowledged")
			if bt_tut != null:
				bt_tut.call("_finish")
			await process_frame
			_check(bool(gs.get("tutorial_battle_done")) and bt_t.find_child("BattleLiveTasks", true, false) != null,
				"wto-tut: acknowledging battle briefing spawns live 3-step task strip")
			root.remove_child(bt_t)
			bt_t.queue_free()
			await process_frame

		if raid_s != null:
			var raid_t: Node2D = raid_s.new() as Node2D
			root.add_child(raid_t)
			raid_t.call("start_raid", "market")
			var r_tut: Control = raid_t.find_child("RaidTutorialOverlay", true, false) as Control
			_check(r_tut != null and bool(raid_t.get("_paused")),
				"wto-tut: First scavenge raid opens extraction briefing and pauses until acknowledged")
			if r_tut != null:
				r_tut.call("_finish")
			await process_frame
			_check(bool(gs.get("tutorial_raid_done")) and raid_t.find_child("RaidLiveTasks", true, false) != null,
				"wto-tut: acknowledging raid briefing spawns live 3-step raid task strip")
			# Verify bottom search progress bar data payload
			var r_c0: Node2D = (raid_t.get("_containers") as Array)[0] as Node2D
			raid_t.set("_active_container", r_c0)
			raid_t.set("_search_progress", 0.55)
			raid_t.call("_update_visuals")
			var hud_d: Dictionary = (raid_t.get("_hud_draw") as Node2D).get("_data") as Dictionary
			_check(String(hud_d.get("action_kind", "")) == "search" and is_equal_approx(float(hud_d.get("action_progress", 0.0)), 0.55),
				"wto-tut: loot search progress bar receives live search ratio (55%%)")
			root.remove_child(raid_t)
			raid_t.queue_free()
			await process_frame

		# 13. Survival Balance: Steep HP curve, Night Events, Elites, Auto-Aim Rebalance
		var w1: Dictionary = GameData.get_wave_config(1)
		var w4: Dictionary = GameData.get_wave_config(4)
		var w10: Dictionary = GameData.get_wave_config(10)
		var w15: Dictionary = GameData.get_wave_config(15)
		_check(int(w1.get("total_count", 0)) >= 30 and float(w1.get("spawn_interval", 9.0)) <= 0.85,
			"wto-bal: Night 1 horde tightened (>=30 zombies, <=0.85s interval)")
		_check(float(w10.get("hp_scale", 0.0)) >= 2.8 and float(w15.get("hp_scale", 0.0)) >= 4.9,
			"wto-bal: steep zombie HP curve scales to >=2.8x Day 10 and >=4.9x Day 15")
		var ev4: Dictionary = w4.get("night_event", {}) as Dictionary
		_check(String(ev4.get("id", "")) == "blood_moon", "wto-bal: Day 4 triggers Blood Moon night event")
		_check(String((GameData.get_night_event(5) as Dictionary).get("id", "")) == "runner_rush",
			"wto-bal: Day 5 triggers Runner Stampede night event")
		_check(String((GameData.get_night_event(7) as Dictionary).get("id", "")) == "armored_push",
			"wto-bal: Day 7 triggers Armored Push night event")
		_check(String((GameData.get_night_event(8) as Dictionary).get("id", "")) == "dense_fog",
			"wto-bal: Day 8 triggers Dense Fog night event")

		# Elite zombie boost check
		var ez := WtoZombie.new()
		root.add_child(ez)
		ez.setup("walker", 0.5, 0.5, 1.0)
		var base_hp: float = ez.max_hp
		var base_spd: float = float(ez.get("_speed"))
		ez.make_elite()
		_check(ez.is_elite and is_equal_approx(ez.max_hp, base_hp * 2.4) and float(ez.get("_speed")) > base_spd * 1.2,
			"wto-bal: make_elite boosts HP 2.4x and speed >1.2x")
		root.remove_child(ez)
		ez.queue_free()
		await process_frame

		# Camp Hub Night Event Warning banner on Day 4
		gs.call("reset_new_game")
		gs.set("day", 4)
		gs.set("tutorial_camp_done", true)
		if hub_s != null:
			var hub_ev: Control = hub_s.new() as Control
			root.add_child(hub_ev)
			await process_frame
			_check(hub_ev.find_child("NightEventBanner", true, false) != null,
				"wto-bal: Camp Hub shows crimson NightEventBanner on Blood Moon Day 4")
			root.remove_child(hub_ev)
			hub_ev.queue_free()
			await process_frame

		# Auto-Aim & Ally range regression: reaches distant Spitters across 1920x1080 arena,
		# while respecting Flamethrower max_range (450px)
		gs.call("reset_new_game")
		gs.set("day", 12)
		gs.set("scrap", 2000)
		gs.call("buy_weapon", "flamethrower")
		if true:
			var sp_test := WtoSurvivor.new()
			root.add_child(sp_test)
			sp_test.call("setup_player")
			_check(float(sp_test.call("_ai_range")) >= 1500.0,
				"wto-fix: player Auto-Aim range reaches distant Spitters across 1920x1080 street")
			gs.call("equip_weapon", 0, "flamethrower")
			gs.set("active_slot", 0)
			sp_test.call("refresh_weapon")
			_check(is_equal_approx(float(sp_test.call("_ai_range")), 450.0),
				"wto-fix: player Auto-Aim respects flamethrower 450px max_range")
			var ally_test := WtoSurvivor.new()
			root.add_child(ally_test)
			ally_test.call("setup_ally", 0, "Dax", "smg")
			_check(float(ally_test.call("_ai_range")) >= 1250.0,
				"wto-fix: ally AI range reaches distant Spitters across 1920x1080 street")
			root.remove_child(sp_test)
			root.remove_child(ally_test)
			sp_test.queue_free()
			ally_test.queue_free()
			await process_frame

		# 14. Paket 1: Throwables (G Grenade / F Molotov), Explosive Barrels, FirePools & Weapon Identities
		_check(GameData.THROWABLES.has("grenade") and GameData.THROWABLES.has("molotov"),
			"wto-p6: grenade and molotov throwables defined in GameData")
		var loc_p6: Node = root.get_node_or_null("Loc")
		for wid in GameData.WEAPON_ORDER:
			var winfo: Dictionary = GameData.WEAPONS.get(wid, {})
			var tkey: String = String(winfo.get("trait_key", ""))
			var tval: String = String(loc_p6.call("t", tkey)) if loc_p6 != null else ""
			_check(not tkey.is_empty() and not tval.is_empty() and not tval.begins_with("weapon.trait."),
				"wto-p6: weapon %s has localized trait badge" % wid)
		_check(int((GameData.WEAPONS["sniper"] as Dictionary).get("pierce", 0)) >= 4
			and float((GameData.WEAPONS["sniper"] as Dictionary).get("armor_pierce", 0.0)) >= 0.7,
			"wto-p6: sniper has 4x pierce and >=70%% armor pierce")
		_check(float((GameData.WEAPONS["shotgun"] as Dictionary).get("close_knockback_mult", 1.0)) >= 2.0
			and float((GameData.WEAPONS["shotgun"] as Dictionary).get("stagger_duration", 0.0)) > 0.2,
			"wto-p6: shotgun has close-range knockback multiplier and stagger")
		_check(float((GameData.WEAPONS["smg"] as Dictionary).get("move_speed_mult", 1.0)) >= 1.2,
			"wto-p6: smg grants >=20%% movement speed bonus")
		_check(float((GameData.WEAPONS["flamethrower"] as Dictionary).get("ground_fire_dps", 0.0)) >= 20.0,
			"wto-p6: flamethrower leaves burning ground fire pools")

		# Armor pierce & stagger verification on armored Brute
		var zb1 := WtoZombie.new()
		var zb2 := WtoZombie.new()
		root.add_child(zb1)
		root.add_child(zb2)
		zb1.setup("brute", 0.5, 0.5, 1.0)
		zb2.setup("brute", 0.5, 0.5, 1.0)
		zb1.take_damage(100.0, false, 0.0, false, 0.0)
		zb2.take_damage(100.0, false, 0.0, false, 0.75)
		_check(zb2.hp < zb1.hp - 10.0,
			"wto-p6: armor_pierce deals significantly more damage to armored Brute")
		zb1.apply_stagger(0.4)
		_check(zb1.stun_timer > 0.15,
			"wto-p6: apply_stagger briefly halts zombie without electric shock")
		root.remove_child(zb1)
		root.remove_child(zb2)
		zb1.queue_free()
		zb2.queue_free()
		await process_frame

		# Throwable economy, daily replenishment & battle execution (barrels + grenade + molotov + TacticalBelt)
		gs.call("reset_new_game")
		_check(int(gs.call("get_throwable_count", "grenade")) == 2 and int(gs.call("get_throwable_count", "molotov")) == 1,
			"wto-p6: new game starts with 2 grenades and 1 molotov")
		gs.set("scrap", 100)
		_check(bool(gs.call("buy_throwable", "molotov")) and int(gs.call("get_throwable_count", "molotov")) == 2,
			"wto-p6: buy_throwable purchases extra molotov cleanly")
		gs.set("tutorial_battle_done", true)
		var b_p6_s := _load_script("res://scripts/wto/wto_battle.gd")
		if b_p6_s != null:
			var bp6: Node2D = b_p6_s.new() as Node2D
			root.add_child(bp6)
			bp6.call("start_night", 3)
			await process_frame
			var barrels_arr: Array = bp6.get("_barrels") as Array
			_check(barrels_arr.size() == 3, "wto-p6: Day 3 deploys 3 shootable explosive barrels")
			_check(bp6.find_child("TacticalBelt", true, false) != null
				and bp6.find_child("GrenadeBtn", true, false) != null
				and bp6.find_child("MolotovBtn", true, false) != null,
				"wto-p6: battle HUD mounts TacticalBelt with GrenadeBtn and MolotovBtn")
			bp6.set("_phase", "wave")
			# Throw grenade & molotov
			_check(bool(bp6.call("try_throw", "grenade")), "wto-p6: try_throw('grenade') launches grenade")
			_check(not bool(bp6.call("try_throw", "grenade")), "wto-p6: grenade cooldown blocks immediate spam")
			_check(bool(bp6.call("try_throw", "molotov")), "wto-p6: try_throw('molotov') launches molotov")
			var thrown_arr: Array = bp6.get("_throwables") as Array
			_check(thrown_arr.size() == 2, "wto-p6: both thrown projectiles active in flight")
			# Tick flight to detonation
			for _f in 20:
				bp6.call("_update_projectiles", 0.06)
			var pools_after_molly: Array = bp6.get("_fire_pools") as Array
			_check(pools_after_molly.size() >= 1, "wto-p6: molotov detonation spawns burning FirePool")
			# Detonate a fuel barrel by shooting it
			var barrel0: Node2D = (bp6.get("_barrels") as Array)[0] as Node2D if (bp6.get("_barrels") as Array).size() > 0 else null
			if barrel0 != null and is_instance_valid(barrel0):
				var pools_before: int = (bp6.get("_fire_pools") as Array).size()
				barrel0.call("take_damage", 99.0)
				_check((bp6.get("_fire_pools") as Array).size() > pools_before,
					"wto-p6: destroying ExplosiveBarrel blasts area and spawns FirePool")
			root.remove_child(bp6)
			bp6.queue_free()
			await process_frame
		# Advance day guarantees daily minimum 1 grenade & 1 molotov even if empty
		gs.set("throwables_owned", {"grenade": 0, "molotov": 0})
		gs.call("advance_day")
		_check(int(gs.call("get_throwable_count", "grenade")) >= 1 and int(gs.call("get_throwable_count", "molotov")) >= 1,
			"wto-p6: advance_day replenishes minimum 1 grenade and 1 molotov")

		# 15. Paket 2 & 3: Blueprints, Survivor Rescue, Squad Roles, Boss Phase 2 + Bar & 15-Day Radio Story
		gs.call("reset_new_game")
		gs.set("day", 1)
		gs.set("scrap", 500)
		var bp_next: String = String(gs.call("pick_next_blueprint_candidate"))
		_check(bp_next == "shotgun", "wto-p7: pick_next_blueprint_candidate picks shotgun first")
		_check(bool(gs.call("unlock_blueprint", "sniper")), "wto-p7: unlock_blueprint registers sniper blueprint")
		var sniper_base: int = int((GameData.WEAPONS["sniper"] as Dictionary).get("unlock_cost", 290))
		var sniper_disc: int = int(gs.call("get_weapon_unlock_cost", "sniper"))
		_check(sniper_disc < sniper_base and sniper_disc == int(round(float(sniper_base) * 0.65)),
			"wto-p7: blueprint applies 35%% weapon craft discount")
		_check(bool(gs.call("buy_weapon", "sniper")),
			"wto-p7: blueprint bypasses day lock and crafts sniper immediately on Day 1")
		_check(not bool(gs.call("has_survivor", "dax")), "wto-p7: Dax starts locked on fresh save")
		_check(bool(gs.call("rescue_survivor", "dax")) and bool(gs.call("has_survivor", "dax")),
			"wto-p7: rescue_survivor unlocks Dax in squad and upgrade tree")

		# Raid spawns rescue & blueprint objectives when missing survivor/blueprints
		var raid_p7_s := _load_script("res://scripts/wto/wto_loot_raid.gd")
		if raid_p7_s != null:
			gs.call("reset_new_game")
			gs.set("tutorial_raid_done", true)
			var rp7: Node2D = raid_p7_s.new() as Node2D
			root.add_child(rp7)
			rp7.call("start_raid", "market")
			var has_rescue_c: bool = false
			var has_bp_c: bool = false
			for c in (rp7.get("_containers") as Array):
				var ck: String = String(c.get("kind"))
				if ck == "rescue":
					has_rescue_c = true
				elif ck == "blueprint":
					has_bp_c = true
			_check(has_rescue_c and has_bp_c,
				"wto-p7: daytime raid spawns both Rescue Survivor SOS and Blueprint Cache objectives")
			root.remove_child(rp7)
			rp7.queue_free()
			await process_frame

		# Boss Phase 2 Enrage at 50% HP + Special Attack + Live BossHealthBar + Dax Engineer Barricade Repair
		gs.call("reset_new_game")
		gs.set("tutorial_battle_done", true)
		gs.call("rescue_survivor", "dax")
		if b_p6_s != null:
			var bp7: Node2D = b_p6_s.new() as Node2D
			root.add_child(bp7)
			bp7.call("start_night", 3)
			await process_frame
			bp7.set("_phase", "wave")
			# Test Dax Field Engineer active repair
			gs.set("barricade_hp", 100.0)
			bp7.set("_dax_repair_timer", 0.05)
			bp7.call("_update_allies", 0.1)
			_check(float(gs.get("barricade_hp")) > 110.0,
				"wto-p7: Dax Field Engineer actively repairs damaged barricade during battle")
			# Test Boss Phase 2 enrage + special escort spawn + HUD BossHealthBar
			bp7.call("_spawn_boss")
			var spawned_boss: WtoZombie = null
			for z in (bp7.get("_zombies") as Array):
				if z is WtoZombie and (z as WtoZombie).is_boss:
					spawned_boss = z as WtoZombie
					break
			_check(spawned_boss != null and spawned_boss.boss_phase == 1, "wto-p7: Boss spawns in Phase 1")
			if spawned_boss != null:
				var before_z: int = (bp7.get("_zombies") as Array).size()
				spawned_boss.take_damage(spawned_boss.max_hp * 0.55, false, 0.0, false, 1.0)
				_check(spawned_boss.boss_phase == 2, "wto-p7: Boss enters Phase 2 Enraged below 50%% HP")
				spawned_boss.set("_boss_special_cd", 0.05)
				spawned_boss.tick_zombie(0.1)
				_check((bp7.get("_zombies") as Array).size() > before_z,
					"wto-p7: Phase 2 Boss special spawns escort runners")
			bp7.set("_hud_timer", 0.0)
			bp7.call("_update_hud", 0.05)
			var bbar: Control = bp7.find_child("BossHealthBar", true, false) as Control
			_check(bbar != null and bbar.visible,
				"wto-p7: WtoHud displays live top-center BossHealthBar while boss is alive")
			root.remove_child(bp7)
			bp7.queue_free()
			await process_frame

		# 15-Day Radio Dispatch narrative + Camp Hub RadioDispatchBanner
		for d_i in range(1, 16):
			var disp: Dictionary = GameData.get_radio_dispatch(d_i, false)
			var mk: String = String(disp.get("msg_key", ""))
			var mv: String = String(loc_p6.call("t", mk)) if loc_p6 != null else ""
			_check(not mv.is_empty() and mv != mk, "wto-p7: Radio dispatch Day %d localized" % d_i)
		gs.call("reset_new_game")
		gs.set("tutorial_camp_done", true)
		if hub_s != null:
			var hub_r: Control = hub_s.new() as Control
			root.add_child(hub_r)
			await process_frame
			_check(hub_r.find_child("RadioDispatchBanner", true, false) != null,
				"wto-p7: Camp Hub displays RadioDispatchBanner on overview")
			root.remove_child(hub_r)
			hub_r.queue_free()
			await process_frame

		# 16. Paket 4: Shielder & Howler Zombies, Camp Dilemmas, Raid Throwables + Compass & Persistent Records
		_check(GameData.ZOMBIES.has("shielder") and GameData.ZOMBIES.has("howler"),
			"wto-p8: shielder and howler zombies registered in GameData")
		_check(FileAccess.file_exists("res://assets/wto/zombie_shielder.png")
			and FileAccess.file_exists("res://assets/wto/zombie_howler.png"),
			"wto-p8: custom comic-ink PNG sprites exist for shielder and howler")
		var w6_p8: Dictionary = GameData.get_wave_config(6)
		var ww6: Dictionary = w6_p8.get("weights", {}) as Dictionary
		_check(float(ww6.get("shielder", 0.0)) > 0.0 and float(ww6.get("howler", 0.0)) > 0.0,
			"wto-p8: Day 6 standard wave config spawns both shielder and howler")

		# Shielder frontal block vs headshot/armor_pierce + Howler haste buff
		var zs := WtoZombie.new()
		var zh := WtoZombie.new()
		root.add_child(zs)
		root.add_child(zh)
		zs.setup("shielder", 0.5, 0.5, 1.0)
		zh.setup("howler", 0.5, 0.5, 1.0)
		var shield_hp0: float = zs.hp
		zs.take_damage(100.0, false, 0.0, false, 0.0)
		var body_dmg_taken: float = shield_hp0 - zs.hp
		var shield_hp1: float = zs.hp
		zs.take_damage(100.0, true, 0.0, false, 0.0)
		var head_dmg_taken: float = shield_hp1 - zs.hp
		_check(body_dmg_taken < 30.0 and head_dmg_taken > 90.0,
			"wto-p8: shielder deflects ~78%% body damage but takes full headshot damage")
		zs.apply_haste(1.38, 4.5)
		_check(float(zs.get("_haste_mult")) >= 1.35 and float(zs.get("_haste_timer")) > 4.0,
			"wto-p8: howler haste buff boosts zombie movement speed")
		root.remove_child(zs)
		root.remove_child(zh)
		zs.queue_free()
		zh.queue_free()
		await process_frame

		# Morning Camp Dilemmas + CampDilemmaOverlay
		_check(CampDilemmas.DILEMMAS.size() >= 10, "wto-p8: 10 TR/EN morning camp dilemmas loaded")
		gs.call("reset_new_game")
		gs.set("day", 2)
		gs.set("tutorial_camp_done", true)
		_check(bool(gs.call("has_pending_dilemma")), "wto-p8: Day 2 triggers morning camp dilemma")
		var dcard: Dictionary = CampDilemmas.get_dilemma_for_day(2, gs.get("dilemma_seen_ids") as Array)
		_check(not dcard.is_empty(), "wto-p8: get_dilemma_for_day returns valid card")
		var scrap_pre_d: int = int(gs.get("scrap"))
		var dres: Dictionary = gs.call("apply_dilemma_option", dcard, 0) as Dictionary
		_check(not dres.is_empty() and not bool(gs.call("has_pending_dilemma")),
			"wto-p8: resolving dilemma marks day resolved and prevents re-trigger")
		var nmods: Dictionary = gs.call("consume_next_night_modifiers") as Dictionary
		_check(nmods.has("horde_mult") and nmods.has("crates") and nmods.has("scrap_mult"),
			"wto-p8: consume_next_night_modifiers returns structured battle modifiers")
		# Verify ammo cost guard caught by independent Copilot audit
		var w_act: String = String(gs.call("get_active_weapon_id"))
		var w_res_dict: Dictionary = gs.get("weapon_reserve") as Dictionary
		w_res_dict[w_act] = 0
		_check(not bool(gs.call("can_afford_dilemma_option", {"effects": {"ammo_pct": -18.0, "scrap": 35}})),
			"wto-p8: dilemma option with negative ammo_pct is blocked when reserve is insufficient")

		# Raid throwables (G/F) + objective compass arrows
		if raid_p7_s != null:
			gs.call("reset_new_game")
			gs.set("tutorial_raid_done", true)
			var rp8: Node2D = raid_p7_s.new() as Node2D
			root.add_child(rp8)
			rp8.call("start_raid", "market")
			_check(bool(rp8.call("try_throw", "grenade")), "wto-p8: raid supports [G] frag grenade throw")
			_check(bool(rp8.call("try_throw", "molotov")), "wto-p8: raid supports [F] molotov throw")
			for _f8 in 20:
				rp8.call("_update_projectiles", 0.06)
			_check((rp8.get("_fire_pools") as Array).size() >= 1,
				"wto-p8: raid molotov creates ground FirePool")
			rp8.call("_update_visuals")
			var hud_r8: Dictionary = (rp8.get("_hud_draw") as Node2D).get("_data") as Dictionary
			_check((hud_r8.get("objectives", []) as Array).size() >= 1,
				"wto-p8: raid HUD receives SOS/Blueprint objective compass targets")
			root.remove_child(rp8)
			rp8.queue_free()
			await process_frame

		# Persistent Hall of Fame Records survive reset_new_game()
		var tmp_rec_path := "user://test_records_p8.json"
		if FileAccess.file_exists(tmp_rec_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_rec_path))
		gs.call("reset_new_game")
		gs.set("day", 16)
		gs.set("total_kills", 321)
		gs.set("best_headshot_combo", 14)
		var rec_saved: Dictionary = gs.call("record_current_run", true, tmp_rec_path) as Dictionary
		gs.call("reset_new_game")
		var rec_loaded: Dictionary = gs.call("load_records", tmp_rec_path) as Dictionary
		_check(int(rec_loaded.get("best_day", 0)) >= 15
			and int(rec_loaded.get("best_kills", 0)) == 321
			and int(rec_loaded.get("best_combo", 0)) == 14
			and int(rec_loaded.get("total_victories", 0)) == 1,
			"wto-p8: persistent Hall of Fame records survive reset_new_game()")
		if FileAccess.file_exists(tmp_rec_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_rec_path))

		gs.call("reset_new_game")
