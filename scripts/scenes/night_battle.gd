class_name NightBattle
extends Node3D

## A single night on the street, framed from a 3/4 oblique side angle: the open
## warm Hideout camp fills the left of the frame, the lit KAPI gate holds the
## middle-left and the rainy street runs away to the right where the horde
## streams out of the mist.
##
## The world root stays PAUSABLE while the HUD and the pause card stay ALWAYS,
## so ESC freezes the fight without freezing the menus.

signal night_survived(kills: int, headshots: int, scrap_earned: int)
signal shelter_fallen()
signal return_to_title()

const AIM_PLANE_Y := 1.15
const BULLET_SPEED := 92.0
const ROCKET_SPEED := 26.0

## Balanced elevated oblique camera: the warm Hideout camp holds the upper-left,
## the angled KAPI gate sits just left of centre and the rainy street opens up
## across the lower-right without the over-twisted diagonal yaw of the first pass.
const CAMERA_POSITION := Vector3(2.8, 9.4, 13.6)
const CAMERA_TARGET := Vector3(-0.4, 0.45, 0.0)
const CAMERA_FOV := 38.0

const HIDEOUT_BACK_X := -10.5
const ALLY_X := -3.4
const PLAYER_X := -2.55
const BARRICADE_X := -1.2
const SPAWN_X := 14.5
const LANE_MIN_Z := -2.35
const LANE_MAX_Z := 2.35

## The aim point can never slide back behind the gate, so every bullet keeps to
## a level corridor down the street instead of cutting across the Hideout.
const AIM_MIN_X := BARRICADE_X + 0.6

const ASPHALT_TEX := "res://assets/textures/tex_asphalt.jpg"
const ASPHALT_NORMAL := "res://assets/textures/tex_asphalt_normal.png"
const ASPHALT_ROUGH := "res://assets/textures/tex_asphalt_roughness.png"
const BUNKER_TEX := "res://assets/textures/tex_bunker_wall.jpg"
const BUNKER_NORMAL := "res://assets/textures/tex_bunker_wall_normal.png"
const BUNKER_ROUGH := "res://assets/textures/tex_bunker_wall_roughness.png"
const RUINS_TEX := "res://assets/textures/tex_building_ruins.jpg"
const SKYLINE_TEX := "res://assets/art/bg_night_street.jpg"

const MODEL_CARAVAN := "res://assets/models/caravan.glb"
const MODEL_FIRE_BARREL := "res://assets/models/fire_barrel.glb"
const MODEL_WORKBENCH := "res://assets/models/workbench.glb"
const MODEL_BARRELS := "res://assets/models/barrels_cluster.glb"
const MODEL_WATCHTOWER := "res://assets/models/watchtower.glb"
const MODEL_CAMP_TENT := "res://assets/models/camp_tent_gear.glb"
const MODEL_WRECKED_CAR := "res://assets/models/wrecked_car.glb"
const MODEL_DUMPSTER := "res://assets/models/street_dumpster.glb"
const MODEL_BUS_STOP := "res://assets/models/bus_stop.glb"
const MODEL_BARRIERS := "res://assets/models/street_barriers.glb"
const MODEL_DEAD_TREE := "res://assets/models/dead_tree.glb"

## Level 3: Poly Haven CC0 1K PBR texture sets (albedo JPG + normal PNG + roughness).
const PBR_ASPHALT_ALBEDO := "res://assets/textures/pbr_asphalt_albedo.jpg"
const PBR_ASPHALT_NORMAL := "res://assets/textures/pbr_asphalt_normal.png"
const PBR_ASPHALT_ROUGH := "res://assets/textures/pbr_asphalt_roughness.jpg"
const PBR_CONCRETE_ALBEDO := "res://assets/textures/pbr_concrete_albedo.jpg"
const PBR_CONCRETE_NORMAL := "res://assets/textures/pbr_concrete_normal.png"
const PBR_CONCRETE_ROUGH := "res://assets/textures/pbr_concrete_roughness.jpg"
const PBR_WOOD_ALBEDO := "res://assets/textures/pbr_wood_albedo.jpg"
const PBR_WOOD_NORMAL := "res://assets/textures/pbr_wood_normal.png"
const PBR_WOOD_ROUGH := "res://assets/textures/pbr_wood_roughness.jpg"
const PBR_METAL_ALBEDO := "res://assets/textures/pbr_metal_albedo.jpg"
const PBR_METAL_NORMAL := "res://assets/textures/pbr_metal_normal.png"
const PBR_METAL_ROUGH := "res://assets/textures/pbr_metal_roughness.jpg"

## Level 3: ten Poly Haven photogrammetry props (pivot at bottom-centre, Y = 0).
const MODEL_PBR_BARREL_STOVE := "res://assets/models/pbr/pbr_barrel_stove.glb"
const MODEL_PBR_BARREL := "res://assets/models/pbr/pbr_barrel.glb"
const MODEL_PBR_AMMO_BOX := "res://assets/models/pbr/pbr_ammo_box.glb"
const MODEL_PBR_MEDICAL_BOX := "res://assets/models/pbr/pbr_medical_box.glb"
const MODEL_PBR_JERRYCAN := "res://assets/models/pbr/pbr_jerrycan.glb"
const MODEL_PBR_STORAGE_CART := "res://assets/models/pbr/pbr_storage_cart.glb"
const MODEL_PBR_CEMENT_BAGS := "res://assets/models/pbr/pbr_cement_bags.glb"
const MODEL_PBR_ROAD_BARRIER := "res://assets/models/pbr/pbr_road_barrier.glb"
const MODEL_PBR_COVERED_CAR := "res://assets/models/pbr/pbr_covered_car.glb"
const MODEL_PBR_DEAD_TREE := "res://assets/models/pbr/pbr_dead_tree.glb"

## Level 1: custom WebGL2-safe shaders.
const SHADER_WET_PUDDLE := "res://assets/shaders/wet_puddle.gdshader"
const SHADER_LIGHT_SHAFT := "res://assets/shaders/light_shaft.gdshader"
const SHADER_SCREEN_POST := "res://assets/shaders/screen_post.gdshader"

## Post overlay sits UNDER the HUD canvas layer (10) so HUD text stays crisp.
const POST_FX_LAYER := 5
const SHAFT_HEIGHT := 4.5
const SHAFT_TOP_RADIUS := 0.18
const SHAFT_BOTTOM_RADIUS := 2.1
const BEAM_WARM := Color(1.0, 0.82, 0.55)
const BEAM_SODIUM := Color(0.78, 0.88, 1.0)
const DANGER_HP_RATIO := 0.35

const SETTINGS_PANEL_PATH := "res://scripts/ui/settings_panel.gd"
const ZOMBIE_INTEL_PATH := "res://scripts/ui/zombie_intel_panel.gd"
const INTEL_TRIGGER_X := 14.6

const FIRE_POSITION := Vector3(-4.8, 0.0, -0.3)
const FIRE_LIGHT_ENERGY := 3.5
const FIRE_LIGHT_RANGE := 9.0
const EMBER_COUNT := 22

## The lookout stands behind the gate line and throws a warm cone down the KAPI
## throat, so the tower is not just a silhouette but an active guard post.
const WATCHTOWER_POS := Vector3(-3.6, 0.0, -3.5)
const WATCHTOWER_HEAD := Vector3(-3.6, 5.05, -3.5)
const WATCHTOWER_LIGHT_ENERGY := 3.6

## Dim amber four-way hazards on the abandoned wreck at the far kerb.
const HAZARD_POS := Vector3(5.2, 1.12, -4.1)
const HAZARD_LIGHT_ENERGY := 1.8
const HAZARD_RANGE := 4.8

const PANEL_BG := Color(0.03, 0.05, 0.08, 0.9)
const PANEL_EDGE := Color(0.34, 0.66, 0.8, 0.4)
const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.56, 0.66, 0.74, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)

var _world_root: Node3D = null
var _actor_root: Node3D = null
var _zombie_root: Node3D = null
var _projectile_root: Node3D = null
var _camera: Camera3D = null
var _vfx: VfxManager = null
var _barricade: Barricade = null
var _player: Player = null
var _spawner: WaveSpawner = null
var _hud: BattleHUD = null
var _pause_layer: CanvasLayer = null
var _pause_root: Control = null
var _pause_title: Label = null
var _pause_status: Label = null
var _pause_hint: Label = null
var _pause_buttons: Dictionary = {}
var _settings_layer: CanvasLayer = null
var _settings_panel: Control = null
var _settings_from_pause: bool = false
var _intel_panel: Control = null
var _groan_cd: float = 2.8
var _attack_sfx_cd: float = 0.0

var _allies: Array[Ally] = []
var _zombies: Array[Zombie] = []
var _projectiles: Array[Projectile] = []
var _lamp_lights: Array[Dictionary] = []
var _fire_light: OmniLight3D = null
var _caravan_light: OmniLight3D = null
var _gate_light: SpotLight3D = null
var _watchtower_light: SpotLight3D = null
var _hazard_light: OmniLight3D = null
var _hazard_material: StandardMaterial3D = null
var _city_fire_lights: Array[OmniLight3D] = []
var _city_fire_materials: Array[StandardMaterial3D] = []
var _flames: Array[MeshInstance3D] = []
var _embers: Array[Dictionary] = []
var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_material: ShaderMaterial = null
var _danger_pulse: float = 0.0
var _danger_applied: float = -1.0

var _day: int = 1
var _running: bool = false
var _finishing: bool = false
var _spawn_finished: bool = false
var _kills: int = 0
var _headshots: int = 0
var _scrap_earned: int = 0
var _wave_total: int = 0
var _zombie_serial: int = 0
var _aim_world: Vector3 = Vector3(2.0, AIM_PLANE_Y, 0.0)
var _aim_pick: Vector3 = Vector3.ZERO
var _reload_time_left: float = 0.0
var _reload_duration: float = 0.0
var _clock: float = 0.0
var _materials: Dictionary = {}
var _textures: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start_night(day: int) -> void:
	_day = maxi(1, day)
	_teardown()
	_kills = 0
	_headshots = 0
	_scrap_earned = 0
	_zombie_serial = 0
	_finishing = false
	_spawn_finished = false
	_reload_time_left = 0.0
	_reload_duration = 0.0
	_clock = 0.0
	_aim_world = Vector3(2.0, AIM_PLANE_Y, 0.0)
	GameState.take_night_snapshot()

	_build_world()
	_build_entities()
	_build_hud()
	_build_post_fx()
	_build_pause_layer()
	_build_settings_layer()

	if AudioManager.has_method("stop_menu_music"):
		AudioManager.stop_menu_music()
	AudioManager.start_rain()
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	_running = true
	_groan_cd = randf_range(2.2, 4.0)
	_attack_sfx_cd = 0.0
	if _player != null and is_instance_valid(_player):
		_player.set_aim_world_pos(_aim_world)

	var config := GameData.get_wave_config(_day)
	var total_hostiles := int(config.get("total_count", 0))
	var subtitle := Loc.t("hud.hostiles_street", [total_hostiles])
	if bool(config.get("is_final", false)):
		subtitle = "%s  -  %s" % [Loc.t("banner.final_wave"), subtitle]
	if _hud != null:
		_hud.update_hud(_hud_data())
		_hud.show_banner(Loc.t("hud.night_title", [_day]), subtitle, 2.8)
	_sync_cursor()


func _exit_tree() -> void:
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	# Leaving the battle must always hand the OS pointer back, even mid-fight.
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_cursor()
	AudioManager.stop_rain()


func _process(delta: float) -> void:
	if not _running or get_tree().paused:
		return
	_clock += delta
	if _reload_time_left > 0.0:
		_reload_time_left = maxf(0.0, _reload_time_left - delta)
	if _attack_sfx_cd > 0.0:
		_attack_sfx_cd = maxf(0.0, _attack_sfx_cd - delta)
	_groan_cd -= delta
	if _groan_cd <= 0.0 and not _zombies.is_empty():
		AudioManager.play_sfx("zombie_groan", 0.14, -7.0)
		_groan_cd = randf_range(3.5, 6.5)
	_update_aim()
	_update_camera()
	_update_lamp_flicker()
	_update_fire_fx(delta)
	_tick_actors(delta)
	_check_first_encounter_intel()
	_update_hud()
	_update_post_fx(delta)
	_check_wave_cleared()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and not _finishing:
		if _intel_open():
			return
		if _settings_open():
			_close_settings()
		else:
			_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- world build

func _build_world() -> void:
	_world_root = Node3D.new()
	_world_root.name = "World"
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_root)
	_build_camera()
	_build_world_environment()
	_build_ground()
	_build_hideout_yard()
	_build_hideout_props()
	_build_hideout_lights()
	_build_fire_fx()
	_build_ruins()
	_build_streetlamps()
	_build_skyline()
	_build_street_props()
	_build_street_details()
	_build_pbr_props()
	_build_vfx()


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "ActionCamera"
	_camera.fov = CAMERA_FOV
	_camera.near = 0.1
	_camera.far = 160.0
	_camera.current = true
	_world_root.add_child(_camera)
	_camera.position = CAMERA_POSITION
	_camera.look_at(CAMERA_TARGET, Vector3.UP)


func _build_world_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.014, 0.024, 0.042)
	sky_material.sky_horizon_color = Color(0.068, 0.086, 0.118)
	sky_material.ground_bottom_color = Color(0.008, 0.010, 0.016)
	sky_material.ground_horizon_color = Color(0.044, 0.054, 0.072)
	sky_material.sun_angle_max = 0.0
	sky_material.energy_multiplier = 0.55

	var sky := Sky.new()
	sky.sky_material = sky_material

	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.35
	environment.ambient_light_energy = 0.6
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.12
	environment.glow_hdr_threshold = 0.9
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.19, 0.27, 0.37)
	environment.fog_light_energy = 0.75
	environment.fog_density = 0.022
	environment.fog_aerial_perspective = 0.35
	environment.fog_sky_affect = 0.7
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 0.92

	var world_environment := WorldEnvironment.new()
	world_environment.name = "NightEnvironment"
	world_environment.environment = environment
	_world_root.add_child(world_environment)

	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.52, 0.66, 0.90)
	moon.light_energy = 0.65
	moon.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	_world_root.add_child(moon)


func _build_ground() -> void:
	# Real Poly Haven asphalt: albedo + normal (scale 1.0) + roughness map, wet-tuned.
	var asphalt := _make_pbr_material(PBR_ASPHALT_ALBEDO, PBR_ASPHALT_NORMAL, PBR_ASPHALT_ROUGH,
		Color(1.0, 1.0, 1.0), Vector3(8.0, 3.0, 1.0), 0.75, 1.0, 0.28)

	var street := MeshInstance3D.new()
	var street_mesh := PlaneMesh.new()
	street_mesh.size = Vector2(36.0, 11.2)
	street.mesh = street_mesh
	street.material_override = asphalt
	street.position = Vector3(13.0, 0.0, 0.0)
	street.name = "WetAsphalt"
	_world_root.add_child(street)

	var concrete := _make_pbr_material(PBR_CONCRETE_ALBEDO, PBR_CONCRETE_NORMAL,
		PBR_CONCRETE_ROUGH, Color(0.78, 0.79, 0.80), Vector3(10.0, 1.6, 1.0), 0.92, 1.0)
	var curb_material := _make_pbr_material(PBR_CONCRETE_ALBEDO, PBR_CONCRETE_NORMAL,
		PBR_CONCRETE_ROUGH, Color(0.44, 0.46, 0.50), Vector3(12.0, 1.0, 1.0), 0.95, 0.9)

	_world_root.add_child(_make_box(Vector3(34.0, 0.18, 3.4), Vector3(15.5, 0.09, -4.45), concrete, "FarSidewalk"))
	_world_root.add_child(_make_box(Vector3(34.0, 0.18, 3.4), Vector3(15.5, 0.09, 4.45), concrete, "NearSidewalk"))
	_world_root.add_child(_make_box(Vector3(34.0, 0.24, 0.22), Vector3(15.5, 0.12, -2.72), curb_material, "FarCurb"))
	_world_root.add_child(_make_box(Vector3(34.0, 0.24, 0.22), Vector3(15.5, 0.12, 2.72), curb_material, "NearCurb"))

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.46, 0.40, 0.24)
	paint.roughness = 0.48
	for index in 8:
		var dash := _make_box(Vector3(1.10, 0.012, 0.10),
			Vector3(0.9 + float(index) * 1.9, 0.014, 0.0), paint, "LaneDash%d" % index)
		_world_root.add_child(dash)

	_build_puddles()

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.17, 0.19)
	metal.metallic = 0.8
	metal.roughness = 0.35
	var manhole := MeshInstance3D.new()
	var cover := CylinderMesh.new()
	cover.top_radius = 0.45
	cover.bottom_radius = 0.45
	cover.height = 0.03
	cover.radial_segments = 20
	manhole.mesh = cover
	manhole.material_override = metal
	manhole.position = Vector3(5.4, 0.017, 1.2)
	manhole.name = "Manhole"
	_world_root.add_child(manhole)


func _build_hideout_yard() -> void:
	# The closed concrete box is gone: an open, warm gravel courtyard fenced at
	# the back reads as a lived-in camp while the camera keeps a clear view in.
	# Warm planks and poured concrete instead of the flat bunker wall texture.
	var yard_material := _make_pbr_material(PBR_WOOD_ALBEDO, PBR_WOOD_NORMAL, PBR_WOOD_ROUGH,
		Color(1.0, 0.86, 0.68), Vector3(4.0, 5.0, 1.0), 0.88, 0.9)

	var yard := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	yard.mesh = plane
	yard.material_override = yard_material
	yard.position = Vector3(-8.2, 0.025, 0.0)
	yard.name = "HideoutYardFloor"
	_world_root.add_child(yard)

	var gravel := StandardMaterial3D.new()
	gravel.albedo_color = Color(0.30, 0.24, 0.17)
	gravel.roughness = 0.96
	var gravel_spots := [
		Vector3(-6.9, 0.028, -3.9), Vector3(-9.4, 0.028, 2.3), Vector3(-3.6, 0.028, -2.6),
	]
	for index in gravel_spots.size():
		var patch := MeshInstance3D.new()
		var patch_mesh := PlaneMesh.new()
		patch_mesh.size = Vector2(2.6 - float(index) * 0.4, 1.6 + float(index) * 0.3)
		patch.mesh = patch_mesh
		patch.material_override = gravel
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.position = gravel_spots[index]
		patch.rotation_degrees = Vector3(0.0, float(index) * 21.0, 0.0)
		patch.name = "YardGravel%d" % index
		_world_root.add_child(patch)

	var concrete := _make_pbr_material(PBR_CONCRETE_ALBEDO, PBR_CONCRETE_NORMAL,
		PBR_CONCRETE_ROUGH, Color(0.80, 0.78, 0.74), Vector3(3.0, 1.0, 1.0), 0.90, 1.0)
	_world_root.add_child(_make_box(Vector3(0.45, 0.70, 13.0),
		Vector3(HIDEOUT_BACK_X, 0.35, 0.0), concrete, "HideoutBackBase"))

	var sheet := _make_pbr_material(PBR_METAL_ALBEDO, PBR_METAL_NORMAL, PBR_METAL_ROUGH,
		Color(0.72, 0.72, 0.74), Vector3(2.0, 3.0, 1.0), 0.58, 1.0, 0.62)
	for index in 9:
		var lean := float(index % 2) * 0.06 - 0.03
		var panel := _make_box(Vector3(0.08, 1.90, 1.38),
			Vector3(HIDEOUT_BACK_X + lean, 1.66, -5.62 + float(index) * 1.40), sheet,
			"FencePanel%d" % index)
		panel.rotation_degrees = Vector3(0.0, float(index % 2) * 2.0 - 1.0, 0.0)
		_world_root.add_child(panel)

	var post_material := _make_pbr_material(PBR_METAL_ALBEDO, PBR_METAL_NORMAL,
		PBR_METAL_ROUGH, Color(0.50, 0.51, 0.54), Vector3(1.0, 3.0, 1.0), 0.50, 1.0, 0.70)
	for index in 10:
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.06
		post_mesh.bottom_radius = 0.075
		post_mesh.height = 2.70
		post_mesh.radial_segments = 8
		post.mesh = post_mesh
		post.material_override = post_material
		post.position = Vector3(HIDEOUT_BACK_X + 0.03, 1.35, -6.30 + float(index) * 1.40)
		post.name = "FencePost%d" % index
		_world_root.add_child(post)

	_world_root.add_child(_make_box(Vector3(0.10, 0.10, 12.9),
		Vector3(HIDEOUT_BACK_X, 2.62, 0.0), post_material, "FenceTopRail"))

	# Short returns only at the far corners: the near edge stays open so nothing
	# ever stands between the camera and the courtyard.
	for edge in [-1.0, 1.0]:
		_world_root.add_child(_make_box(Vector3(2.20, 2.40, 0.09),
			Vector3(HIDEOUT_BACK_X + 1.10, 1.20, 6.35 * float(edge)), sheet, "FenceReturn"))

	var sign_label := Label3D.new()
	sign_label.name = "HideoutSign"
	sign_label.text = "HIDEOUT 07"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.010
	sign_label.modulate = Color(0.96, 0.84, 0.56, 1.0)
	sign_label.outline_size = 10
	sign_label.outline_modulate = Color(0.02, 0.02, 0.02, 0.9)
	sign_label.position = Vector3(HIDEOUT_BACK_X + 0.10, 2.10, 3.90)
	sign_label.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_world_root.add_child(sign_label)

	# One strung line of bulbs keeps the camp readable from the road.
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color(0.35, 0.24, 0.10)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.70, 0.34)
	bulb_material.emission_energy_multiplier = 2.6
	var wire_material := StandardMaterial3D.new()
	wire_material.albedo_color = Color(0.10, 0.10, 0.11)
	wire_material.roughness = 0.85
	var from_point := Vector3(-8.60, 2.95, 1.30)
	var to_point := Vector3(-4.20, 3.10, -1.10)
	var previous := from_point
	for index in 7:
		var t := (float(index) + 0.5) / 7.0
		var point := from_point.lerp(to_point, t) + Vector3(0.0, -0.28 * sin(PI * t), 0.0)
		var bulb := MeshInstance3D.new()
		var bulb_mesh := SphereMesh.new()
		bulb_mesh.radius = 0.055
		bulb_mesh.height = 0.11
		bulb_mesh.radial_segments = 6
		bulb_mesh.rings = 4
		bulb.mesh = bulb_mesh
		bulb.material_override = bulb_material
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = point
		bulb.name = "StringBulb%d" % index
		_world_root.add_child(bulb)
		if index > 0:
			var span := previous.distance_to(point)
			var wire := _make_box(Vector3(0.018, 0.018, span), (previous + point) * 0.5,
				wire_material, "StringWire%d" % index)
			wire.look_at_from_position((previous + point) * 0.5, point, Vector3.UP)
			_world_root.add_child(wire)
		previous = point


func _build_hideout_props() -> void:
	var placements: Array[Dictionary] = [
		{"path": MODEL_CARAVAN, "pos": Vector3(-6.7, 0.0, -2.0), "yaw": 14.0,
			"fallback": Vector3(4.6, 2.3, 2.1)},
		# The burn barrel is now the scanned Poly Haven barrel stove; the v5 drum
		# stays as the fallback so the campfire never loses its body.
		{"path": MODEL_PBR_BARREL_STOVE, "pos": FIRE_POSITION, "yaw": 0.0,
			"fallback": Vector3(0.76, 1.05, 0.76), "fallback_path": MODEL_FIRE_BARREL},
		{"path": MODEL_WORKBENCH, "pos": Vector3(-7.4, 0.0, 1.45), "yaw": -28.0,
			"fallback": Vector3(2.2, 1.55, 0.95)},
		{"path": MODEL_BARRELS, "pos": Vector3(-4.4, 0.0, 1.85), "yaw": 24.0,
			"fallback": Vector3(1.9, 1.15, 1.3)},
		{"path": MODEL_BARRELS, "pos": Vector3(-8.8, 0.0, -0.2), "yaw": -58.0,
			"fallback": Vector3(1.9, 1.15, 1.3)},
		# Guard post looking straight down the KAPI throat (yaw 34 deg faces the gate).
		{"path": MODEL_WATCHTOWER, "pos": WATCHTOWER_POS, "yaw": 34.0,
			"fallback": Vector3(1.9, 5.0, 1.9)},
		# Tarp lean-to with the solar panel, battery box and rain collector.
		{"path": MODEL_CAMP_TENT, "pos": Vector3(-8.8, 0.0, 2.2), "yaw": -12.0,
			"fallback": Vector3(3.4, 1.75, 2.9)},
		{"path": MODEL_DEAD_TREE, "pos": Vector3(-9.8, 0.0, -3.9), "yaw": 47.0,
			"fallback": Vector3(1.2, 3.1, 1.2)},
	]
	for index in placements.size():
		var entry: Dictionary = placements[index]
		var anchor := Node3D.new()
		anchor.name = "HideoutProp%d" % index
		anchor.position = entry["pos"] as Vector3
		anchor.rotation_degrees = Vector3(0.0, float(entry["yaw"]), 0.0)
		_world_root.add_child(anchor)
		var model := _instantiate_glb(String(entry["path"]))
		if model == null and entry.has("fallback_path"):
			model = _instantiate_glb(String(entry["fallback_path"]))
		if model == null:
			model = _hideout_placeholder(entry["fallback"] as Vector3, index)
		if model != null:
			anchor.add_child(model)


func _instantiate_glb(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var resource: Resource = load(path)
	if resource == null:
		return null
	var scene := resource as PackedScene
	if scene == null:
		return null
	var instance: Node = scene.instantiate()
	if instance is Node3D:
		return instance as Node3D
	if instance != null:
		instance.queue_free()
	return null


## Dev stand-in so the courtyard still reads when the .glb files are missing.
func _hideout_placeholder(size: Vector3, index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "HideoutPlaceholder%d" % index
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.17, 0.14)
	material.roughness = 0.74
	root.add_child(_make_box(size, Vector3(0.0, size.y * 0.5, 0.0), material, "Body"))
	if index == 0 or index == 1:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.30, 0.18, 0.06)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.62, 0.24)
		glow.emission_energy_multiplier = 2.0
		root.add_child(_make_box(Vector3(size.x * 0.45, size.y * 0.18, 0.06),
			Vector3(0.0, size.y * 0.62, size.z * 0.5), glow, "Window"))
	return root


func _build_hideout_lights() -> void:
	_fire_light = OmniLight3D.new()
	_fire_light.name = "FireBarrelLight"
	_fire_light.light_color = Color(1.0, 0.52, 0.20)
	_fire_light.light_energy = FIRE_LIGHT_ENERGY
	_fire_light.omni_range = FIRE_LIGHT_RANGE
	_fire_light.omni_attenuation = 1.25
	_fire_light.shadow_enabled = false
	_fire_light.position = FIRE_POSITION + Vector3(0.0, 1.15, 0.0)
	_world_root.add_child(_fire_light)

	_caravan_light = OmniLight3D.new()
	_caravan_light.name = "CaravanWindowLight"
	_caravan_light.light_color = Color(1.0, 0.66, 0.32)
	_caravan_light.light_energy = 2.2
	_caravan_light.omni_range = 7.5
	_caravan_light.omni_attenuation = 1.45
	_caravan_light.shadow_enabled = false
	_caravan_light.position = Vector3(-6.7, 1.55, -0.62)
	_world_root.add_child(_caravan_light)

	# Gate floodlight: the 4-tier barricade texture has to read from the road.
	var housing := StandardMaterial3D.new()
	housing.albedo_color = Color(0.11, 0.12, 0.13)
	housing.metallic = 0.7
	housing.roughness = 0.45
	_world_root.add_child(_make_box(Vector3(0.14, 1.50, 0.14),
		Vector3(BARRICADE_X - 0.08, 3.45, 0.20), housing, "GateLightMast"))
	_world_root.add_child(_make_box(Vector3(0.52, 0.24, 0.44),
		Vector3(BARRICADE_X + 0.06, 4.20, 0.20), housing, "GateLightHousing"))
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(0.30, 0.25, 0.14)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.86, 0.62)
	lens.emission_energy_multiplier = 3.0
	_world_root.add_child(_make_box(Vector3(0.10, 0.17, 0.34),
		Vector3(BARRICADE_X + 0.34, 4.19, 0.20), lens, "GateLightLens"))

	_gate_light = SpotLight3D.new()
	_gate_light.name = "GateFloodlight"
	_gate_light.light_color = Color(1.0, 0.88, 0.66)
	_gate_light.light_energy = 4.2
	_gate_light.spot_range = 15.0
	_gate_light.spot_angle = 58.0
	_gate_light.spot_angle_attenuation = 1.15
	_gate_light.spot_attenuation = 0.9
	_gate_light.shadow_enabled = true
	_world_root.add_child(_gate_light)
	_gate_light.position = Vector3(BARRICADE_X, 4.2, 0.2)
	_gate_light.look_at(Vector3(BARRICADE_X + 1.7, 0.85, 0.2), Vector3.UP)

	# Warm amber volumetric cone hanging under the gate floodlight.
	_make_light_shaft(Vector3(BARRICADE_X, 4.2, 0.2), Vector3(BARRICADE_X + 1.7, 0.04, 0.2),
		BEAM_WARM, 0.26, "GateLightShaft")

	var fill := OmniLight3D.new()
	fill.name = "HideoutFill"
	fill.light_color = Color(1.0, 0.78, 0.56)
	fill.light_energy = 1.95
	fill.omni_range = 12.5
	fill.omni_attenuation = 1.15
	fill.shadow_enabled = false
	fill.position = Vector3(-6.8, 3.2, 1.4)
	_world_root.add_child(fill)


func _build_fire_fx() -> void:
	_flames.clear()
	for index in 3:
		var flame := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.17
		sphere.height = 0.34
		sphere.radial_segments = 10
		sphere.rings = 6
		flame.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.disable_receive_shadows = true
		material.disable_ambient_light = true
		material.albedo_color = Color(1.0, 0.55, 0.18, 0.80 - float(index) * 0.16)
		flame.material_override = material
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = FIRE_POSITION + Vector3(float(index - 1) * 0.07, 1.02, 0.0)
		flame.scale = Vector3(0.90 - float(index) * 0.16, 1.90 - float(index) * 0.35,
			0.90 - float(index) * 0.16)
		flame.name = "Flame%d" % index
		_world_root.add_child(flame)
		_flames.append(flame)

	_embers.clear()
	for index in EMBER_COUNT:
		var ember := MeshInstance3D.new()
		var spark := SphereMesh.new()
		spark.radius = 0.026
		spark.height = 0.052
		spark.radial_segments = 6
		spark.rings = 3
		ember.mesh = spark
		var ember_material := StandardMaterial3D.new()
		ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ember_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ember_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ember_material.disable_receive_shadows = true
		ember_material.disable_ambient_light = true
		ember_material.albedo_color = Color(1.0, 0.58, 0.18, 0.9)
		ember.material_override = ember_material
		ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ember.name = "FireEmber%d" % index
		_world_root.add_child(ember)
		var entry := {
			"node": ember,
			"material": ember_material,
			"velocity": Vector3.ZERO,
			"life": 0.0,
			"duration": 1.0,
			"scale": 1.0,
		}
		_embers.append(entry)
		_respawn_ember(entry)
		entry["life"] = randf_range(0.0, float(entry["duration"]))


func _respawn_ember(ember: Dictionary) -> void:
	var node: MeshInstance3D = ember["node"] as MeshInstance3D
	if node == null or not is_instance_valid(node):
		return
	node.position = FIRE_POSITION + Vector3(randf_range(-0.22, 0.22), 0.92,
		randf_range(-0.22, 0.22))
	ember["velocity"] = Vector3(randf_range(-0.34, 0.34), randf_range(0.95, 1.95),
		randf_range(-0.34, 0.34))
	ember["duration"] = randf_range(0.9, 1.9)
	ember["life"] = 0.0
	ember["scale"] = randf_range(0.55, 1.30)


func _update_fire_fx(delta: float) -> void:
	for ember in _embers:
		var node: MeshInstance3D = ember["node"] as MeshInstance3D
		if node == null or not is_instance_valid(node):
			continue
		var duration := maxf(float(ember["duration"]), 0.05)
		var life := float(ember["life"]) + delta
		if life >= duration:
			_respawn_ember(ember)
			continue
		ember["life"] = life
		var velocity: Vector3 = ember["velocity"]
		velocity.y += 0.55 * delta
		velocity.x += sin(_clock * 3.1 + life * 5.0) * 0.30 * delta
		ember["velocity"] = velocity
		node.position += velocity * delta
		var fade := clampf(life / duration, 0.0, 1.0)
		var material: StandardMaterial3D = ember["material"] as StandardMaterial3D
		if material != null:
			material.albedo_color = Color(1.0, 0.62 - 0.30 * fade, 0.18, (1.0 - fade) * 0.95)
		node.scale = Vector3.ONE * (float(ember["scale"]) * (1.0 - 0.55 * fade))

	for index in _flames.size():
		var flame: MeshInstance3D = _flames[index]
		if flame == null or not is_instance_valid(flame):
			continue
		var phase := float(index) * 2.1
		var wobble := sin(_clock * 9.5 + phase) * 0.5 + sin(_clock * 23.7 + phase * 1.7) * 0.5
		flame.position = FIRE_POSITION + Vector3(float(index - 1) * 0.07 + 0.05 * wobble,
			1.02 + 0.09 * wobble, 0.03 * wobble)
		flame.scale = Vector3(0.86 - float(index) * 0.15,
			1.85 - float(index) * 0.32 + 0.32 * wobble, 0.86 - float(index) * 0.15)


func _build_ruins() -> void:
	var ruin_texture := _load_texture(RUINS_TEX)
	var ruin := StandardMaterial3D.new()
	ruin.albedo_texture = ruin_texture
	ruin.albedo_color = Color(1.0, 1.0, 1.0) if ruin_texture != null else Color(0.17, 0.18, 0.20)
	ruin.roughness = 0.86
	ruin.uv1_scale = Vector3(2.0, 2.0, 1.0)

	var layout := [
		[Vector2(-19.0, -14.0), Vector3(6.0, 8.5, 5.0), 3.5],
		[Vector2(-12.0, -16.0), Vector3(8.0, 13.0, 7.0), -3.0],
		[Vector2(-4.0, -18.0), Vector3(6.5, 17.0, 6.0), 2.0],
		[Vector2(2.5, -14.5), Vector3(7.5, 11.0, 6.5), 0.0],
		[Vector2(10.0, -17.0), Vector3(8.0, 15.0, 7.0), 4.0],
		[Vector2(18.5, -15.0), Vector3(7.0, 10.0, 6.0), -2.5],
		[Vector2(0.0, -24.0), Vector3(12.0, 21.0, 8.0), 0.0],
		[Vector2(13.0, -25.0), Vector3(10.0, 18.0, 8.0), 1.5],
		[Vector2(-11.0, -26.0), Vector3(11.0, 16.0, 8.0), -1.5],
	]

	for index in layout.size():
		var entry: Array = layout[index]
		var base: Vector2 = entry[0]
		var size: Vector3 = entry[1]
		var tilt: float = entry[2]
		var building := _make_box(size, Vector3(base.x, size.y * 0.5, base.y), ruin,
			"Ruin%d" % index)
		building.rotation_degrees = Vector3(0.0, 0.0, tilt)
		_world_root.add_child(building)

		var window_material := StandardMaterial3D.new()
		window_material.albedo_color = Color(0.04, 0.05, 0.06)
		window_material.emission_enabled = true
		window_material.emission = Color(0.85, 0.62, 0.30) if index % 3 == 0 else Color(0.32, 0.48, 0.68)
		window_material.emission_energy_multiplier = 0.55
		for floor_index in 3:
			var window_box := _make_box(Vector3(0.06, 0.55, 0.42),
				Vector3(base.x - size.x * 0.25 + float(floor_index) * size.x * 0.22,
					size.y * (0.28 + 0.17 * float(floor_index)),
					base.y + size.z * 0.5), window_material, "RuinWindow%d_%d" % [index, floor_index])
			_world_root.add_child(window_box)

		if index % 2 == 0:
			var rubble := _make_box(Vector3(size.x * 0.45, 0.9, 1.6),
				Vector3(base.x + size.x * 0.35, 0.45, base.y + size.z * 0.5 + 0.8), ruin,
				"Rubble%d" % index)
			rubble.rotation_degrees = Vector3(0.0, float(index) * 14.0, 0.0)
			_world_root.add_child(rubble)


func _build_streetlamps() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.15, 0.17, 0.19)
	metal.metallic = 0.75
	metal.roughness = 0.45

	# Brighter pools so the horde and the wet asphalt never vanish in the dark.
	var lamps := [
		{"x": 0.9, "z": -3.45, "tilt": 8.0, "yaw": 180.0, "energy": 4.5, "broken": false},
		{"x": 6.2, "z": -3.45, "tilt": -6.0, "yaw": 180.0, "energy": 4.5, "broken": false},
		{"x": 11.4, "z": -3.45, "tilt": 5.0, "yaw": 180.0, "energy": 4.5, "broken": true},
		{"x": 15.2, "z": 3.45, "tilt": -4.0, "yaw": 0.0, "energy": 4.5, "broken": false},
	]

	for index in lamps.size():
		var entry: Dictionary = lamps[index]
		var x := float(entry["x"])
		var z := float(entry["z"])
		var tilt := float(entry["tilt"])
		var yaw := float(entry["yaw"])

		var pole := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.055
		pole_mesh.bottom_radius = 0.095
		pole_mesh.height = 4.9
		pole_mesh.radial_segments = 10
		pole.mesh = pole_mesh
		pole.material_override = metal
		pole.position = Vector3(x, 2.45, z)
		pole.rotation_degrees = Vector3(0.0, 0.0, tilt)
		pole.name = "LampPole%d" % index
		_world_root.add_child(pole)

		var arm_sign := -1.0 if z < 0.0 else 1.0
		var head := _make_box(Vector3(1.0, 0.12, 0.26),
			Vector3(x + 0.42, 4.82, z + 0.10 * arm_sign), metal, "LampHead%d" % index)
		head.rotation_degrees = Vector3(0.0, 0.0, tilt)
		_world_root.add_child(head)

		var bulb := MeshInstance3D.new()
		var bulb_mesh := SphereMesh.new()
		bulb_mesh.radius = 0.10
		bulb_mesh.height = 0.20
		bulb_mesh.radial_segments = 8
		bulb_mesh.rings = 4
		bulb.mesh = bulb_mesh
		var bulb_material := StandardMaterial3D.new()
		bulb_material.albedo_color = Color(0.28, 0.22, 0.12)
		bulb_material.emission_enabled = true
		bulb_material.emission = Color(1.0, 0.72, 0.38)
		bulb_material.emission_energy_multiplier = 2.4
		bulb.material_override = bulb_material
		bulb.position = Vector3(x + 0.86, 4.74, z + 0.10 * arm_sign)
		bulb.name = "LampBulb%d" % index
		_world_root.add_child(bulb)

		var spot := SpotLight3D.new()
		spot.name = "LampSpot%d" % index
		spot.position = Vector3(x + 0.86, 4.70, z + 0.10 * arm_sign)
		spot.rotation_degrees = Vector3(-58.0, yaw, 0.0)
		spot.light_color = Color(1.0, 0.72, 0.38)
		spot.light_energy = float(entry["energy"])
		spot.spot_range = 17.0
		spot.spot_angle = 52.0
		spot.spot_angle_attenuation = 1.25
		spot.spot_attenuation = 1.1
		spot.shadow_enabled = false
		_world_root.add_child(spot)
		# Cold sodium haze cone on the first three lamps only: the near-kerb lamp
		# stays beamless so the foreground never washes out.
		var shaft: ShaderMaterial = null
		var beam_intensity := 0.0
		if index < 3:
			beam_intensity = 0.22 + 0.02 * float(index)
			shaft = _make_light_shaft(Vector3(x + 0.86, 4.70, z + 0.10 * arm_sign),
				Vector3(x + 1.45, 0.04, z - 1.6 * arm_sign), BEAM_SODIUM, beam_intensity,
				"LampShaft%d" % index)
		_lamp_lights.append({
			"light": spot,
			"energy": float(entry["energy"]),
			"broken": bool(entry["broken"]),
			"phase": float(index) * 1.7,
			"shaft": shaft,
			"shaft_intensity": beam_intensity,
		})

		var pool := MeshInstance3D.new()
		var pool_mesh := PlaneMesh.new()
		pool_mesh.size = Vector2(3.4, 3.4)
		pool.mesh = pool_mesh
		var pool_material := StandardMaterial3D.new()
		pool_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pool_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pool_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pool_material.albedo_color = Color(1.0, 0.68, 0.32, 0.12)
		pool_material.disable_receive_shadows = true
		pool.material_override = pool_material
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.position = Vector3(x + 1.4, 0.02, z - 1.6 * arm_sign)
		pool.name = "LampPool%d" % index
		_world_root.add_child(pool)


func _build_skyline() -> void:
	var texture := _load_texture(SKYLINE_TEX)
	if texture == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color(0.62, 0.68, 0.78, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_receive_shadows = true
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(78.0, 28.0)
	backdrop.mesh = quad
	backdrop.material_override = material
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.position = Vector3(2.5, 9.6, -37.0)
	backdrop.name = "MistySkyline"
	_world_root.add_child(backdrop)


func _build_street_props() -> void:
	var placements: Array[Dictionary] = [
		{"path": MODEL_WRECKED_CAR, "pos": Vector3(5.2, 0.0, -4.1), "yaw": 12.0},
		{"path": MODEL_DUMPSTER, "pos": Vector3(1.6, 0.0, -4.2), "yaw": -24.0},
		{"path": MODEL_BUS_STOP, "pos": Vector3(9.8, 0.0, -4.3), "yaw": 0.0},
		{"path": MODEL_BARRIERS, "pos": Vector3(7.5, 0.0, -3.6), "yaw": 8.0},
		{"path": MODEL_BARRIERS, "pos": Vector3(12.4, 0.0, -3.8), "yaw": -14.0},
		{"path": MODEL_DEAD_TREE, "pos": Vector3(3.3, 0.0, -4.7), "yaw": 31.0},
		{"path": MODEL_DEAD_TREE, "pos": Vector3(11.8, 0.0, -4.8), "yaw": -52.0},
	]
	for index in placements.size():
		var entry: Dictionary = placements[index]
		var model := _instantiate_glb(String(entry["path"]))
		if model == null:
			continue
		var anchor := Node3D.new()
		anchor.name = "StreetProp%d" % index
		anchor.position = entry["pos"] as Vector3
		anchor.rotation_degrees = Vector3(0.0, float(entry["yaw"]), 0.0)
		_world_root.add_child(anchor)
		anchor.add_child(model)

	_hazard_light = OmniLight3D.new()
	_hazard_light.name = "WreckHazardLight"
	_hazard_light.position = HAZARD_POS
	_hazard_light.light_color = Color(1.0, 0.56, 0.14)
	_hazard_light.light_energy = HAZARD_LIGHT_ENERGY
	_hazard_light.omni_range = HAZARD_RANGE
	_hazard_light.shadow_enabled = false
	_world_root.add_child(_hazard_light)

	_watchtower_light = SpotLight3D.new()
	_watchtower_light.name = "WatchtowerSpotlight"
	_watchtower_light.position = WATCHTOWER_HEAD
	_watchtower_light.light_color = Color(1.0, 0.88, 0.68)
	_watchtower_light.light_energy = WATCHTOWER_LIGHT_ENERGY
	_watchtower_light.spot_range = 16.0
	_watchtower_light.spot_angle = 44.0
	_watchtower_light.shadow_enabled = false
	_world_root.add_child(_watchtower_light)
	_watchtower_light.look_at(Vector3(BARRICADE_X + 2.0, 0.4, 0.2), Vector3.UP)

	# Warm amber conic beam from the tower head down the KAPI throat.
	_make_light_shaft(WATCHTOWER_HEAD, Vector3(BARRICADE_X + 2.0, 0.04, 0.2),
		BEAM_WARM, 0.30, "WatchtowerLightShaft")


func _build_street_details() -> void:
	# Nothing tall or wide lives in the foreground any more: only low kerb
	# clutter outside the walking lane so the horde path stays fully clear.
	var debris_material := StandardMaterial3D.new()
	debris_material.albedo_color = Color(0.17, 0.18, 0.17)
	debris_material.roughness = 0.9
	var spots := [
		Vector3(1.4, 0.08, -3.35), Vector3(3.8, 0.08, 3.30), Vector3(6.6, 0.08, -3.45),
		Vector3(9.8, 0.08, 3.35), Vector3(12.6, 0.08, -3.40), Vector3(15.4, 0.08, 3.30),
	]
	for index in spots.size():
		var chunk := _make_box(Vector3(0.42 + float(index % 3) * 0.24, 0.13 + float(index % 2) * 0.08,
			0.34), spots[index], debris_material, "KerbDebris%d" % index)
		chunk.rotation_degrees = Vector3(0.0, float(index) * 37.0, 0.0)
		_world_root.add_child(chunk)


func _build_vfx() -> void:
	_vfx = VfxManager.new()
	_vfx.name = "VfxManager"
	_world_root.add_child(_vfx)


# ------------------------------------------------------- shaders & PBR assets

## Street + kerb puddles. Flat planes carrying the wet_puddle shader: its FBM
## mask dies well inside the quad and the yaw differs per puddle, so no straight
## rectangular edge can ever read on the asphalt.
func _build_puddles() -> void:
	var shader: Shader = null
	if ResourceLoader.exists(SHADER_WET_PUDDLE):
		shader = load(SHADER_WET_PUDDLE) as Shader
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color(0.08, 0.12, 0.18, 0.72)
	fallback.roughness = 0.05
	fallback.metallic = 0.45
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var spots: Array[Dictionary] = [
		{"pos": Vector3(0.30, 0.018, -1.55), "size": Vector2(3.8, 2.4), "yaw": -13.0,
			"radius": 0.68, "density": 4.2, "speed": 1.45, "strength": 1.05, "softness": 0.24},
		{"pos": Vector3(1.70, 0.018, 1.30), "size": Vector2(4.6, 2.4), "yaw": 8.0,
			"radius": 0.70, "density": 3.0, "speed": 1.05, "strength": 0.95, "softness": 0.22},
		{"pos": Vector3(5.60, 0.018, -1.15), "size": Vector2(5.2, 2.8), "yaw": -9.0,
			"radius": 0.64, "density": 3.6, "speed": 1.25, "strength": 1.0, "softness": 0.26},
		{"pos": Vector3(9.90, 0.018, 1.05), "size": Vector2(4.1, 2.5), "yaw": 14.0,
			"radius": 0.72, "density": 2.7, "speed": 0.95, "strength": 0.90, "softness": 0.20},
		{"pos": Vector3(13.60, 0.018, -1.25), "size": Vector2(4.8, 2.6), "yaw": -5.0,
			"radius": 0.66, "density": 3.9, "speed": 1.35, "strength": 1.02, "softness": 0.24},
		{"pos": Vector3(18.40, 0.018, 0.95), "size": Vector2(5.0, 2.7), "yaw": 19.0,
			"radius": 0.62, "density": 3.3, "speed": 1.15, "strength": 0.88, "softness": 0.26},
	]
	for index in spots.size():
		var entry: Dictionary = spots[index]
		var puddle := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = entry["size"] as Vector2
		puddle.mesh = plane
		puddle.material_override = fallback
		if shader != null:
			puddle.material_override = _make_puddle_material(shader, entry)
		puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puddle.position = entry["pos"] as Vector3
		puddle.rotation_degrees = Vector3(0.0, float(entry["yaw"]), 0.0)
		puddle.name = "Puddle%d" % index
		_world_root.add_child(puddle)


func _make_puddle_material(shader: Shader, entry: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("puddle_tint", Color(0.026, 0.033, 0.045))
	material.set_shader_parameter("puddle_opacity", 0.94)
	material.set_shader_parameter("puddle_radius", float(entry["radius"]))
	material.set_shader_parameter("edge_softness", float(entry["softness"]))
	material.set_shader_parameter("edge_warp", 0.22)
	material.set_shader_parameter("ripple_density", float(entry["density"]))
	material.set_shader_parameter("ripple_speed", float(entry["speed"]))
	material.set_shader_parameter("ripple_strength", float(entry["strength"]))
	return material


## Real Poly Haven PBR set (albedo + normal + roughness) resolved through
## ResourceLoader; a missing file just leaves a tinted flat surface behind.
func _make_pbr_material(albedo_path: String, normal_path: String, roughness_path: String,
		tint: Color, uv_scale: Vector3, roughness: float, normal_strength: float = 1.0,
		metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var albedo := _load_texture(albedo_path)
	material.albedo_texture = albedo
	material.albedo_color = tint if albedo != null else tint.darkened(0.62)
	var normal := _load_texture(normal_path)
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
		material.normal_scale = normal_strength
	var rough := _load_texture(roughness_path)
	if rough != null:
		material.roughness_texture = rough
	material.roughness = roughness
	material.metallic = metallic
	material.uv1_scale = uv_scale
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


## Conic light shaft: CylinderMesh (top = lamp, bottom = ground) with the
## additive light_shaft shader. The mesh height is stretched to reach the
## ground while cone_height stays the mesh height, so the falloff stays right.
## Returns the material so a flickering lamp can dim its own beam.
func _make_light_shaft(tip: Vector3, ground_target: Vector3, beam_color: Color,
		intensity: float, shaft_name: String) -> ShaderMaterial:
	if not ResourceLoader.exists(SHADER_LIGHT_SHAFT):
		return null
	var shader := load(SHADER_LIGHT_SHAFT) as Shader
	if shader == null:
		return null

	var cone := CylinderMesh.new()
	cone.top_radius = SHAFT_TOP_RADIUS
	cone.bottom_radius = SHAFT_BOTTOM_RADIUS
	cone.height = SHAFT_HEIGHT
	cone.radial_segments = 22
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false

	var beam_dir := ground_target - tip
	if beam_dir.length_squared() < 0.0001:
		beam_dir = Vector3.DOWN
	beam_dir = beam_dir.normalized()
	var length := maxf(tip.distance_to(ground_target), 0.6)

	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("beam_color", beam_color)
	material.set_shader_parameter("beam_intensity", clampf(intensity, 0.22, 0.34))
	material.set_shader_parameter("cone_height", SHAFT_HEIGHT)
	material.set_shader_parameter("opacity", 0.30)
	material.set_shader_parameter("falloff_power", 1.7)
	material.set_shader_parameter("edge_power", 1.6)
	material.set_shader_parameter("mist_strength", 0.28)
	material.set_shader_parameter("rain_shimmer", 0.22)

	var shaft := MeshInstance3D.new()
	shaft.name = shaft_name
	shaft.mesh = cone
	shaft.material_override = material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Local +Y runs from the ground up to the lamp, so -Y is the beam direction.
	var y_axis := -beam_dir
	var reference := Vector3.FORWARD if absf(y_axis.dot(Vector3.UP)) > 0.985 else Vector3.UP
	var x_axis := reference.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	shaft.transform = Transform3D(Basis(x_axis, y_axis, z_axis), tip + beam_dir * length * 0.5)
	shaft.scale = Vector3(1.0, length / SHAFT_HEIGHT, 1.0)
	_world_root.add_child(shaft)
	return material


## Ten Poly Haven photogrammetry props. The camp clutter stays inside the
## courtyard; the street props sit behind the far kerb (z <= -3.4) so the
## combat lane from the gate to the spawn never closes up.
func _build_pbr_props() -> void:
	var placements: Array[Dictionary] = [
		# --- Hideout courtyard ---
		{"path": MODEL_PBR_BARREL, "pos": Vector3(-5.95, 0.0, 2.55), "yaw": 24.0},
		{"path": MODEL_PBR_BARREL, "pos": Vector3(-9.95, 0.0, -1.60), "yaw": -51.0},
		{"path": MODEL_PBR_AMMO_BOX, "pos": Vector3(-2.05, 0.0, 2.90), "yaw": -18.0},
		{"path": MODEL_PBR_MEDICAL_BOX, "pos": Vector3(-7.05, 0.0, 2.15), "yaw": 11.0},
		{"path": MODEL_PBR_JERRYCAN, "pos": Vector3(-4.35, 0.0, -0.95), "yaw": 37.0},
		{"path": MODEL_PBR_JERRYCAN, "pos": Vector3(-5.35, 0.0, 0.45), "yaw": -22.0},
		{"path": MODEL_PBR_STORAGE_CART, "pos": Vector3(-6.25, 0.0, 3.75), "yaw": 8.0},
		{"path": MODEL_PBR_CEMENT_BAGS, "pos": Vector3(-1.95, 0.0, -3.25), "yaw": 14.0},
		{"path": MODEL_PBR_CEMENT_BAGS, "pos": Vector3(-2.15, 0.0, 3.15), "yaw": -27.0},
		# --- Far kerb dressing (never in the combat lane) ---
		{"path": MODEL_PBR_COVERED_CAR, "pos": Vector3(14.60, 0.0, -5.00), "yaw": -7.0},
		{"path": MODEL_PBR_ROAD_BARRIER, "pos": Vector3(0.40, 0.0, -3.55), "yaw": 6.0},
		{"path": MODEL_PBR_ROAD_BARRIER, "pos": Vector3(3.90, 0.0, -3.60), "yaw": -9.0},
		{"path": MODEL_PBR_DEAD_TREE, "pos": Vector3(0.60, 0.0, -5.15), "yaw": 38.0},
		{"path": MODEL_PBR_DEAD_TREE, "pos": Vector3(16.40, 0.0, -5.05), "yaw": -23.0},
		{"path": MODEL_PBR_BARREL, "pos": Vector3(13.90, 0.0, -4.55), "yaw": 41.0},
	]
	for index in placements.size():
		var entry: Dictionary = placements[index]
		_add_pbr_prop(String(entry["path"]), entry["pos"] as Vector3, float(entry["yaw"]),
			"PbrProp%d" % index)


func _add_pbr_prop(path: String, pos: Vector3, yaw: float, node_name: String) -> void:
	var model := _instantiate_glb(path)
	if model == null:
		return
	var anchor := Node3D.new()
	anchor.name = node_name
	anchor.position = pos
	anchor.rotation_degrees = Vector3(0.0, yaw, 0.0)
	_world_root.add_child(anchor)
	anchor.add_child(model)


## Cinematic post overlay on its own CanvasLayer below the HUD (layer 5 vs 10),
## so the vignette never blurs the HUD text.
func _build_post_fx() -> void:
	if not ResourceLoader.exists(SHADER_SCREEN_POST):
		return
	var shader := load(SHADER_SCREEN_POST) as Shader
	if shader == null:
		return
	_post_layer = CanvasLayer.new()
	_post_layer.name = "PostFxLayer"
	_post_layer.layer = POST_FX_LAYER
	_post_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_post_layer)

	_post_material = ShaderMaterial.new()
	_post_material.shader = shader
	_post_material.set_shader_parameter("danger_pulse", 0.0)

	_post_rect = ColorRect.new()
	_post_rect.name = "ScreenPost"
	_post_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.material = _post_material
	_post_layer.add_child(_post_rect)
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Below 35% barricade HP the red heartbeat border eases in, 0.0 -> 1.0, and
## eases back out once the wall is patched up.
func _update_post_fx(delta: float) -> void:
	if _post_material == null:
		return
	var target := 0.0
	if _barricade != null and is_instance_valid(_barricade) and _barricade.max_hp > 0.0:
		var ratio := clampf(_barricade.hp / maxf(_barricade.max_hp, 1.0), 0.0, 1.0)
		if ratio < DANGER_HP_RATIO:
			target = clampf((DANGER_HP_RATIO - ratio) / DANGER_HP_RATIO, 0.0, 1.0)
			target *= 0.84 + 0.16 * sin(_clock * 2.6)
	_danger_pulse = lerpf(_danger_pulse, target, clampf(delta * 2.8, 0.0, 1.0))
	if absf(_danger_pulse - _danger_applied) > 0.002:
		_danger_applied = _danger_pulse
		_post_material.set_shader_parameter("danger_pulse", _danger_pulse)


# ------------------------------------------------------------------- entities

func _build_entities() -> void:
	_actor_root = Node3D.new()
	_actor_root.name = "Actors"
	_world_root.add_child(_actor_root)
	_zombie_root = Node3D.new()
	_zombie_root.name = "Zombies"
	_world_root.add_child(_zombie_root)
	_projectile_root = Node3D.new()
	_projectile_root.name = "Projectiles"
	_world_root.add_child(_projectile_root)

	_build_barricade()
	_build_player()
	_build_allies()
	_build_spawner()


func _build_barricade() -> void:
	_barricade = Barricade.new()
	_barricade.name = "Barricade"
	_actor_root.add_child(_barricade)
	_barricade.setup(GameState.barricade_tier, GameState.barricade_hp)
	_barricade.position = Vector3(BARRICADE_X, 0.0, 0.0)
	_barricade.damaged.connect(_on_barricade_damaged)
	_barricade.destroyed.connect(_on_barricade_destroyed)
	_barricade.thorns_triggered.connect(_on_barricade_thorns)


func _build_player() -> void:
	_player = Player.new()
	_player.name = "Player"
	_actor_root.add_child(_player)
	_player.setup()
	_player.position = Vector3(PLAYER_X, 0.0, 0.0)
	_player.weapon_fired.connect(_on_weapon_fired)
	_player.melee_swung.connect(_on_melee_swung)
	_player.reload_started.connect(_on_reload_started)
	_player.reload_finished.connect(_on_reload_finished)
	_player.dry_fired.connect(_on_dry_fired)
	_player.weapon_swapped.connect(_on_weapon_swapped)


func _build_allies() -> void:
	_allies.clear()
	var roster: Array = GameState.allies
	var count := mini(roster.size(), GameData.MAX_ALLIES)
	var span := LANE_MAX_Z - LANE_MIN_Z
	for index in count:
		var data: Dictionary = roster[index] as Dictionary
		var lane_z := LANE_MIN_Z + span * (float(index) + 0.5) / float(maxi(count, 1))
		var ally := Ally.new()
		ally.name = "Ally%d" % index
		_actor_root.add_child(ally)
		ally.setup(data, lane_z)
		ally.position = Vector3(ALLY_X, 0.0, lane_z)
		ally.fired.connect(_on_ally_fired)
		_allies.append(ally)


func _build_spawner() -> void:
	_spawner = WaveSpawner.new()
	_spawner.name = "WaveSpawner"
	_world_root.add_child(_spawner)
	_spawner.spawn_zombie.connect(_on_spawn_zombie)
	_spawner.all_spawned.connect(_on_all_spawned)
	var config := GameData.get_wave_config(_day)
	_wave_total = int(config.get("total_count", 0))
	_spawner.start_wave(_day)


func _on_spawn_zombie(zombie_type: String, spawn_pos: Vector3, hp_scale: float) -> void:
	if _zombie_root == null:
		return
	var zombie := Zombie.new()
	_zombie_serial += 1
	zombie.name = "Zombie_%s_%d" % [zombie_type, _zombie_serial]
	_zombie_root.add_child(zombie)
	zombie.setup(zombie_type, spawn_pos, hp_scale)
	zombie.died.connect(_on_zombie_died)
	zombie.spit_projectile.connect(_on_spit_projectile)
	zombie.exploded.connect(_on_bloater_exploded, CONNECT_ONE_SHOT)
	_zombies.append(zombie)


func _on_all_spawned() -> void:
	_spawn_finished = true


# --------------------------------------------------------------------- combat

func _update_aim() -> void:
	if _camera == null or _player == null or not is_instance_valid(_player):
		return
	var mouse := get_viewport().get_mouse_position()
	var origin := _camera.project_ray_origin(mouse)
	var normal := _camera.project_ray_normal(mouse)
	var ray := normal.normalized()
	if ray.length_squared() < 0.000001:
		return
	var muzzle := Vector3(PLAYER_X, AIM_PLANE_Y, 0.0)
	if _player.has_method("get_muzzle_pos"):
		muzzle = _player.get_muzzle_pos()
	var hit := Vector3(muzzle.x + 6.0, muzzle.y, 0.0)
	if _pick_zombie_head_screen(mouse):
		# Cursor is over a skull: shoot exactly at that skull.
		hit = _aim_pick
	else:
		# Otherwise stay on the level muzzle plane so the bullet runs the
		# corridor flat instead of diving at the road surface.
		if absf(ray.y) > 0.0001:
			var distance := (muzzle.y - origin.y) / ray.y
			if distance > 0.0:
				hit = origin + ray * distance
		hit.y = muzzle.y
	hit.x = clampf(hit.x, AIM_MIN_X, SPAWN_X + 6.0)
	hit.z = clampf(hit.z, LANE_MIN_Z - 3.0, LANE_MAX_Z + 3.0)
	_aim_world = hit
	_player.set_aim_world_pos(hit)


## Screen-space head pick: while the cursor sits inside a zombie's projected
## head circle the shot is taken straight at the skull, and the street keeps
## its level corridor everywhere else.
func _pick_zombie_head_screen(mouse: Vector2) -> bool:
	var best := INF
	var best_point := Vector3.ZERO
	var found := false
	for zombie in _zombies:
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var head: Vector3 = zombie.get_head_world_pos()
		if head.x <= AIM_MIN_X or _camera.is_position_behind(head):
			continue
		var radius: float = zombie.get_head_radius()
		var center_px := _camera.unproject_position(head)
		var radius_px := 7.0
		if not _camera.is_position_behind(head + Vector3.UP * radius):
			radius_px = maxf(center_px.distance_to(
				_camera.unproject_position(head + Vector3.UP * radius)) * 1.15, 7.0)
		var offset := center_px.distance_to(mouse)
		if offset > radius_px or offset >= best:
			continue
		best = offset
		best_point = head
		found = true
	if found:
		_aim_pick = best_point
	return found


func _update_camera() -> void:
	if _camera == null or _vfx == null:
		return
	_camera.position = CAMERA_POSITION + _vfx.get_shake_offset()
	_camera.look_at(CAMERA_TARGET, Vector3.UP)


func _update_lamp_flicker() -> void:
	for entry in _lamp_lights:
		var light: SpotLight3D = entry["light"] as SpotLight3D
		if light == null or not is_instance_valid(light):
			continue
		var base := float(entry["energy"])
		if bool(entry["broken"]):
			var wave := absf(sin(_clock * 6.7 + float(entry["phase"])))
			light.light_energy = base * (0.35 + 0.65 * wave)
		else:
			light.light_energy = base
		# A dying lamp drags its own light shaft down with it.
		var shaft: ShaderMaterial = null
		if entry.has("shaft"):
			shaft = entry["shaft"] as ShaderMaterial
		if shaft != null:
			var beam := float(entry.get("shaft_intensity", 0.0))
			shaft.set_shader_parameter("beam_intensity",
				beam * clampf(light.light_energy / maxf(base, 0.001), 0.0, 1.1))

	if _fire_light != null and is_instance_valid(_fire_light):
		var flicker := 0.84 + 0.11 * sin(_clock * 11.3) + 0.05 * sin(_clock * 27.7 + 1.1)
		_fire_light.light_energy = FIRE_LIGHT_ENERGY * clampf(flicker, 0.55, 1.12)
	if _caravan_light != null and is_instance_valid(_caravan_light):
		_caravan_light.light_energy = 2.2 * (0.96 + 0.04 * sin(_clock * 1.7))
	if _gate_light != null and is_instance_valid(_gate_light):
		_gate_light.light_energy = 4.2 * (0.99 + 0.01 * sin(_clock * 5.1))
	if _hazard_light != null and is_instance_valid(_hazard_light):
		var blink_on := fmod(_clock, 1.4) < 0.65
		_hazard_light.light_energy = HAZARD_LIGHT_ENERGY if blink_on else 0.08


func _tick_actors(delta: float) -> void:
	_tick_zombies(delta)
	_tick_allies(delta)
	_tick_projectiles(delta)
	if _spawner != null and is_instance_valid(_spawner):
		_spawner.tick_spawner(delta)


func _tick_zombies(delta: float) -> void:
	var index := _zombies.size() - 1
	while index >= 0:
		var zombie := _zombies[index]
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			_zombies.remove_at(index)
		else:
			zombie.tick_zombie(delta, _barricade)
		index -= 1


func _tick_allies(delta: float) -> void:
	for ally in _allies:
		if ally == null or not is_instance_valid(ally):
			continue
		ally.tick_ai(delta, _zombies)


func _tick_projectiles(delta: float) -> void:
	var index := _projectiles.size() - 1
	while index >= 0:
		var projectile := _projectiles[index]
		var finished := true
		if projectile != null and is_instance_valid(projectile):
			finished = projectile.tick_projectile(delta, _zombies, _barricade, _camera)
		if finished:
			if projectile != null and is_instance_valid(projectile):
				projectile.queue_free()
			_projectiles.remove_at(index)
		index -= 1


func _on_weapon_fired(weapon_id: String, origin: Vector3, dir: Vector3, stats: Dictionary) -> void:
	if _vfx == null:
		return
	var direction := dir.normalized() if dir.length_squared() > 0.000001 else Vector3.FORWARD
	var is_rocket := weapon_id == "rpg"
	var pierce := maxi(1, int(stats.get("pierce", 1)))
	var pellets := maxi(1, int(stats.get("pellets", 1)))
	var damage := float(stats.get("damage", 10.0))
	var headshot_mult := float(stats.get("headshot_mult", 1.0))
	var knockback := _world_knockback(stats)
	var blast_radius := _world_blast_radius(stats, is_rocket)
	var color: Color = stats.get("color", Color(0.9, 0.92, 1.0))
	var spread := deg_to_rad(maxf(float(stats.get("spread_deg", 0.0)), 0.0))
	var speed := ROCKET_SPEED if is_rocket else BULLET_SPEED

	for pellet in pellets:
		var shot_dir := direction
		if spread > 0.0001 and pellets > 1:
			shot_dir = _spread_direction(direction, spread)
		elif spread > 0.0001:
			shot_dir = _spread_direction(direction, spread * 0.5)
		var projectile := Projectile.new()
		_projectile_root.add_child(projectile)
		projectile.setup_bullet(origin, shot_dir, speed, damage, headshot_mult, knockback,
			pierce, is_rocket, blast_radius, color)
		projectile.hit_zombie.connect(_on_hit_zombie)
		projectile.rocket_exploded.connect(_on_rocket_exploded, CONNECT_ONE_SHOT)
		_projectiles.append(projectile)

	var reduced := bool(stats.get("has_flash_hider", false))
	_vfx.spawn_muzzle_flash(origin, direction, reduced)
	# Ballistic weapons kick a real brass casing out of the port; the RPG does not.
	if not is_rocket:
		_vfx.spawn_shell_casing(origin, direction)
	_vfx.add_screen_shake(clampf(float(stats.get("recoil", 1.0)) * 0.02, 0.01, 0.14))
	var sfx := String(stats.get("sfx", weapon_id))
	if sfx.is_empty():
		sfx = "pistol"
	AudioManager.play_sfx(sfx, 0.06, 0.0)


func _on_melee_swung(origin: Vector3, range_m: float, damage: float) -> void:
	var reach := maxf(range_m, 0.5)
	for zombie in _zombies.duplicate():
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var body: Vector3 = zombie.get_body_world_pos()
		if origin.distance_to(body) <= reach + zombie.get_body_radius():
			zombie.take_damage(damage, false, 2.0)
			if _vfx != null:
				_vfx.spawn_blood(body, (body - origin).normalized(), false)
				_vfx.spawn_blood_decal(body, 0.85)
	AudioManager.play_sfx("melee", 0.08, -2.0)
	if _vfx != null:
		_vfx.add_screen_shake(0.05)


func _on_hit_zombie(zombie: Zombie, pos: Vector3, damage: float, is_headshot: bool,
		knockback: float) -> void:
	if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
		return
	zombie.take_damage(damage, is_headshot, knockback)
	var direction := Vector3.FORWARD
	if _camera != null:
		direction = (pos - _camera.position).normalized()
	if _vfx != null:
		_vfx.spawn_blood(pos, direction, is_headshot)
		# Persistent asphalt splatter: small spatter on hits, big pools on kills.
		_vfx.spawn_blood_decal(pos, 0.95 if is_headshot else 0.72)
	if is_headshot:
		_vfx.add_screen_shake(0.06)
		_spawn_popup(zombie.get_head_world_pos() + Vector3.UP * 0.20,
			"HEADSHOT  %d" % int(round(damage)), Color(1.0, 0.84, 0.36))
		AudioManager.play_sfx("headshot", 0.06, 0.0)
	else:
		_spawn_popup(zombie.get_body_world_pos() + Vector3.UP * 0.25,
			"%d" % int(round(damage)), Color(0.90, 0.93, 0.97))
		AudioManager.play_sfx("zombie_hit", 0.12, -4.0)


func _on_rocket_exploded(pos: Vector3, radius: float, damage: float) -> void:
	var blast := maxf(radius, _world_blast_radius({}, true))
	if _vfx != null:
		_vfx.spawn_explosion(pos, blast)
		_vfx.add_screen_shake(0.60)
	_apply_area_damage(pos, blast, damage, 9.0)
	AudioManager.play_sfx("rpg_boom", 0.03, 2.0)


func _on_bloater_exploded(pos: Vector3, radius: float, damage: float,
		source_zombie: Zombie) -> void:
	var blast := maxf(radius, 2.8)
	if _vfx != null:
		_vfx.spawn_explosion(pos, blast)
		_vfx.add_screen_shake(0.45)
	for zombie in _zombies.duplicate():
		if zombie == source_zombie:
			continue
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var body: Vector3 = zombie.get_body_world_pos()
		var distance := pos.distance_to(body)
		if distance > blast + zombie.get_body_radius():
			continue
		var falloff := clampf(1.0 - distance / maxf(blast, 0.001), 0.25, 1.0)
		zombie.take_damage(damage * falloff, false, 5.0)
	if _barricade != null and is_instance_valid(_barricade):
		var gap := absf(pos.x - BARRICADE_X)
		if gap <= blast:
			_barricade.apply_damage(damage * 0.55 * (1.0 - gap / maxf(blast, 0.001)),
				source_zombie, pos.z)
	AudioManager.play_sfx("bloater_explode", 0.06, -1.0)


func _apply_area_damage(pos: Vector3, radius: float, damage: float, knockback: float) -> void:
	for zombie in _zombies.duplicate():
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		var body: Vector3 = zombie.get_body_world_pos()
		var distance := pos.distance_to(body)
		if distance > radius + zombie.get_body_radius():
			continue
		var falloff := clampf(1.0 - distance / maxf(radius, 0.001), 0.25, 1.0)
		zombie.take_damage(damage * falloff, false, knockback)


func _on_zombie_died(zombie: Zombie, was_headshot: bool, scrap_reward: int) -> void:
	if zombie != null:
		_zombies.erase(zombie)
		if is_instance_valid(zombie):
			if _vfx != null:
				_vfx.spawn_blood(zombie.get_body_world_pos(), Vector3(0.0, 0.35, 0.0),
					was_headshot)
				_vfx.spawn_blood_decal(zombie.get_body_world_pos(), 1.35)
			_free_later(zombie, 0.95)
	_kills += 1
	if was_headshot:
		_headshots += 1
		GameState.total_headshots += 1
	var final_scrap := GameState.apply_scrap_bonus(maxi(scrap_reward, 0)) if GameState.has_method("apply_scrap_bonus") else maxi(scrap_reward, 0)
	_scrap_earned += final_scrap
	GameState.total_kills += 1
	if final_scrap > 0:
		GameState.add_scrap(final_scrap)
	AudioManager.play_sfx("zombie_die", 0.14, -3.5)


func _on_spit_projectile(origin: Vector3, target_pos: Vector3, damage: float,
		speed: float) -> void:
	if _projectile_root == null:
		return
	var projectile := Projectile.new()
	_projectile_root.add_child(projectile)
	projectile.setup_acid(origin, target_pos, speed, damage)
	projectile.acid_hit_barricade.connect(_on_acid_hit_barricade)
	_projectiles.append(projectile)
	AudioManager.play_sfx("spitter_spit", 0.10, -4.0)


func _on_acid_hit_barricade(pos: Vector3, damage: float) -> void:
	if _barricade != null and is_instance_valid(_barricade):
		_barricade.apply_damage(damage, null, pos.z)
	if _vfx != null:
		_vfx.spawn_barricade_sparks(pos, false)
	AudioManager.play_sfx("barricade_hit", 0.12, -3.0)


func _on_barricade_damaged(hp_value: float, max_hp_value: float, hit_pos: Vector3) -> void:
	GameState.barricade_hp = hp_value
	GameState.barricade_max_hp = max_hp_value
	if _vfx != null:
		_vfx.spawn_barricade_sparks(hit_pos, false)
		_vfx.add_screen_shake(0.14)
	AudioManager.play_sfx("barricade_hit", 0.10, -5.0)
	if _attack_sfx_cd <= 0.0:
		AudioManager.play_sfx("zombie_attack", 0.12, -5.5)
		_attack_sfx_cd = 0.65


func _on_barricade_thorns(attacker: Node, damage: float, stun_duration: float) -> void:
	var is_shock := stun_duration > 0.0
	var spark_pos := Vector3(BARRICADE_X + 0.2, 0.95, 0.0)
	if attacker != null and is_instance_valid(attacker):
		if attacker.has_method("apply_stun") and is_shock:
			attacker.call("apply_stun", stun_duration)
		if attacker.has_method("take_damage") and damage > 0.0:
			attacker.call("take_damage", damage, false, 0.0)
		if attacker.has_method("get_body_world_pos"):
			spark_pos = attacker.call("get_body_world_pos")
	if _vfx != null:
		_vfx.spawn_barricade_sparks(spark_pos, is_shock)
	if is_shock:
		AudioManager.play_sfx("barricade_shock", 0.06, 0.0)
	else:
		AudioManager.play_sfx("barricade_hit", 0.10, -2.0)


func _on_barricade_destroyed() -> void:
	_finish_defeat()


func _on_ally_fired(origin: Vector3, target_pos: Vector3, weapon_id: String) -> void:
	if _vfx == null:
		return
	var color := Color(1.0, 0.86, 0.58)
	var sfx := "pistol"
	if GameData.WEAPONS.has(weapon_id):
		var entry: Dictionary = GameData.WEAPONS[weapon_id]
		color = entry.get("color", color)
		sfx = String(entry.get("sfx", "pistol"))
	var direction := (target_pos - origin).normalized()
	if direction.length_squared() < 0.0001:
		direction = Vector3.FORWARD
	_vfx.spawn_tracer(origin, target_pos, color)
	_vfx.spawn_muzzle_flash(origin, direction, true)
	_vfx.spawn_blood(target_pos, -direction, false)
	AudioManager.play_sfx(sfx, 0.10, -9.0)


func _on_reload_started(duration: float) -> void:
	_reload_duration = maxf(duration, 0.01)
	_reload_time_left = _reload_duration
	AudioManager.play_sfx("reload", 0.05, -2.0)


func _on_reload_finished() -> void:
	_reload_time_left = 0.0
	_reload_duration = 0.0


func _on_dry_fired() -> void:
	AudioManager.play_sfx("dry_fire", 0.05, -1.0)
	if _hud != null:
		_hud.show_banner(Loc.t("banner.out_of_ammo"), Loc.t("hud.no_ammo_sub"), 0.7)


func _on_weapon_swapped(_slot_index: int, _weapon_id: String) -> void:
	_reload_time_left = 0.0
	_reload_duration = 0.0
	AudioManager.play_sfx("reload", 0.10, -6.0)


# --------------------------------------------------------------- night flow

func _check_wave_cleared() -> void:
	if _finishing:
		return
	if not _spawn_finished and _spawner != null and is_instance_valid(_spawner):
		_spawn_finished = _spawner.get_remaining_to_spawn() <= 0
	if not _spawn_finished:
		return
	if not _zombies.is_empty():
		return
	_finish_victory()


func _finish_victory() -> void:
	if _finishing:
		return
	_finishing = true
	_running = false
	_show_cursor()
	if _hud != null:
		_hud.show_banner(Loc.t("banner.day_cleared", [_day]),
			Loc.t("hud.night_held_sub", [_kills, _headshots, _scrap_earned]),
			2.6)
	AudioManager.play_sfx("wave_horn", 0.04, -3.0)
	await get_tree().create_timer(3.0).timeout
	AudioManager.stop_rain()
	night_survived.emit(_kills, _headshots, _scrap_earned)


func _finish_defeat() -> void:
	if _finishing:
		return
	_finishing = true
	_running = false
	_show_cursor()
	if _vfx != null:
		_vfx.add_screen_shake(0.9)
	if _hud != null:
		_hud.show_banner(Loc.t("banner.barricade_breached"), Loc.t("hud.barricade_lost_sub", [_day]), 2.6)
	AudioManager.play_sfx("wave_horn", 0.02, -2.0)
	await get_tree().create_timer(2.4).timeout
	AudioManager.stop_rain()
	shelter_fallen.emit()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		_refresh_pause_texts()
	if _pause_root != null:
		_pause_root.visible = paused and not _settings_open() and not _intel_open()
	_sync_cursor()


func _build_settings_layer() -> void:
	_settings_layer = CanvasLayer.new()
	_settings_layer.name = "SettingsLayer"
	_settings_layer.layer = 30
	_settings_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_settings_layer)
	_settings_panel = null


func _settings_open() -> bool:
	return _settings_panel != null and is_instance_valid(_settings_panel)


func _intel_open() -> bool:
	return _intel_panel != null and is_instance_valid(_intel_panel)


func _check_first_encounter_intel() -> void:
	if _intel_open() or _settings_open() or _finishing or not _running:
		return
	for zombie in _zombies:
		if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
			continue
		if zombie.position.x > INTEL_TRIGGER_X:
			continue
		var ztype := String(zombie.zombie_type)
		if ztype.is_empty() or GameState.has_seen_zombie(ztype):
			continue
		GameState.mark_zombie_seen(ztype)
		_open_zombie_intel(ztype)
		return


func _open_zombie_intel(zombie_type: String) -> void:
	if _intel_open():
		return
	if not ResourceLoader.exists(ZOMBIE_INTEL_PATH):
		return
	var script_res := load(ZOMBIE_INTEL_PATH) as GDScript
	if script_res == null:
		return
	var panel: Node = script_res.new()
	if not (panel is Control):
		if panel != null:
			panel.queue_free()
		return
	get_tree().paused = true
	if _pause_root != null:
		_pause_root.visible = false
	_intel_panel = panel as Control
	if _intel_panel.has_signal("dismissed"):
		_intel_panel.connect("dismissed", _close_zombie_intel)
	add_child(_intel_panel)
	if _intel_panel.has_method("show_zombie"):
		_intel_panel.call("show_zombie", zombie_type)
	elif _intel_panel.has_method("setup"):
		_intel_panel.call("setup", zombie_type)
	if AudioManager.has_method("play_ui_click"):
		AudioManager.play_ui_click()
	_show_cursor()


func _close_zombie_intel() -> void:
	if _intel_panel != null and is_instance_valid(_intel_panel):
		_intel_panel.queue_free()
	_intel_panel = null
	get_tree().paused = false
	_sync_cursor()


func _open_settings() -> void:
	if _settings_open() or _intel_open():
		return
	if not ResourceLoader.exists(SETTINGS_PANEL_PATH):
		return
	var script_res := load(SETTINGS_PANEL_PATH) as GDScript
	if script_res == null:
		return
	var panel: Node = script_res.new()
	if not (panel is Control):
		if panel != null:
			panel.queue_free()
		return
	_settings_from_pause = (_pause_root != null and _pause_root.visible)
	get_tree().paused = true
	if _pause_root != null:
		_pause_root.visible = false
	_settings_panel = panel as Control
	if _settings_panel.has_signal("closed"):
		_settings_panel.connect("closed", _close_settings)
	add_child(_settings_panel)
	_show_cursor()


func _close_settings() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.queue_free()
	_settings_panel = null
	if _settings_from_pause and _pause_root != null:
		_settings_from_pause = false
		_refresh_pause_texts()
		_pause_root.visible = true
		get_tree().paused = true
	else:
		_settings_from_pause = false
		if _pause_root != null:
			_pause_root.visible = false
		get_tree().paused = false
	_sync_cursor()


func _show_cursor() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _hud != null and is_instance_valid(_hud):
		_hud.set_cursor_visible(true)


func _sync_cursor() -> void:
	var tree := get_tree()
	var menu_visible := (not _running) or _finishing or _settings_open() or _intel_open() or (tree != null and tree.paused)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if menu_visible else Input.MOUSE_MODE_HIDDEN)
	if _hud != null and is_instance_valid(_hud):
		_hud.set_cursor_visible(menu_visible)


func _on_language_changed(_lang: String) -> void:
	_refresh_pause_texts()
	_update_hud()


func _restart_night() -> void:
	get_tree().paused = false
	if not GameState.restore_night_snapshot():
		GameState.barricade_hp = GameState.barricade_max_hp
	AudioManager.stop_rain()
	start_night(_day)


func _return_to_title() -> void:
	get_tree().paused = false
	AudioManager.stop_rain()
	return_to_title.emit()


# ----------------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = BattleHUD.new()
	_hud.name = "BattleHUD"
	_hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_hud)
	if _hud.has_signal("settings_requested"):
		_hud.connect("settings_requested", _open_settings)
	_hud.set_cursor_visible(false)


func _update_hud() -> void:
	if _hud == null or not is_instance_valid(_hud):
		return
	_hud.update_hud(_hud_data())


func _hud_data() -> Dictionary:
	var weapon_id := GameState.get_active_weapon_id()
	var stats: Dictionary = GameState.get_weapon_stats(weapon_id)
	if stats.is_empty():
		stats = GameData.WEAPONS.get(weapon_id, {})
	var barricade_hp := GameState.barricade_hp
	var barricade_max := maxf(GameState.barricade_max_hp, 1.0)
	if _barricade != null and is_instance_valid(_barricade):
		barricade_hp = _barricade.hp
		barricade_max = maxf(_barricade.max_hp, 1.0)
	var spawn_left := 0
	if _spawner != null and is_instance_valid(_spawner):
		spawn_left = _spawner.get_remaining_to_spawn()
	var reloading := _reload_time_left > 0.0
	var reload_ratio := 0.0
	if reloading and _reload_duration > 0.0:
		reload_ratio = clampf(1.0 - _reload_time_left / _reload_duration, 0.0, 1.0)
	var spread := 0.0
	if _player != null and is_instance_valid(_player) and _player.has_method("get_effective_spread_deg"):
		spread = _player.get_effective_spread_deg()
	return {
		"day": _day,
		"zombies_left": _zombies.size() + spawn_left,
		"zombies_total": _wave_total,
		"kills": _kills,
		"headshots": _headshots,
		"scrap": GameState.scrap,
		"scrap_earned": _scrap_earned,
		"barricade_hp": barricade_hp,
		"barricade_max_hp": barricade_max,
		"barricade_tier": GameState.barricade_tier,
		"barricade_tier_name": String(GameState.get_barricade_tier_data().get("name", "Barricade")),
		"allies_count": _allies.size(),
		"slot_weapons": GameState.equipped_slots,
		"active_slot": GameState.active_slot,
		"weapon_id": weapon_id,
		"weapon_name": String(stats.get("name", weapon_id)),
		"mag": int(GameState.weapon_mag.get(weapon_id, 0)),
		"mag_max": int(stats.get("mag_size", 0)),
		"reserve": int(GameState.weapon_reserve.get(weapon_id, 0)),
		"reloading": reloading,
		"reload_ratio": reload_ratio,
		"aim_pos": get_viewport().get_mouse_position(),
		"has_red_dot": bool(stats.get("has_red_dot", false)),
		"has_laser": bool(stats.get("has_laser", false)),
		"spread_deg": spread,
		"paused": get_tree().paused,
	}


func _spawn_popup(world_pos: Vector3, text: String, color: Color) -> void:
	if _camera == null or _hud == null or not is_instance_valid(_hud):
		return
	if _camera.is_position_behind(world_pos):
		return
	var screen_pos := _camera.unproject_position(world_pos)
	_hud.spawn_floating_text(screen_pos, text, color)


# ---------------------------------------------------------------- pause card

func _build_pause_layer() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseLayer"
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	_pause_root = Control.new()
	_pause_root.name = "PauseRoot"
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.visible = false
	_pause_layer.add_child(_pause_root)

	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.02, 0.035, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(center)

	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = PANEL_BG
	card_style.border_color = PANEL_EDGE
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(4)
	card_style.content_margin_left = 28.0
	card_style.content_margin_right = 28.0
	card_style.content_margin_top = 22.0
	card_style.content_margin_bottom = 22.0
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)

	_pause_title = Label.new()
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title.add_theme_font_size_override("font_size", 26)
	_pause_title.add_theme_color_override("font_color", ACCENT)
	column.add_child(_pause_title)

	_pause_status = Label.new()
	_pause_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_status.add_theme_font_size_override("font_size", 12)
	_pause_status.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(_pause_status)

	_pause_buttons.clear()
	_pause_buttons["resume"] = _pause_button(Loc.t("pause.resume"), func() -> void: _set_paused(false), true)
	_pause_buttons["settings"] = _pause_button(Loc.t("pause.settings"), _open_settings, false)
	_pause_buttons["restart"] = _pause_button(Loc.t("pause.restart"), _restart_night, false)
	_pause_buttons["menu"] = _pause_button(Loc.t("pause.main_menu"), _return_to_title, false)
	for key in ["resume", "settings", "restart", "menu"]:
		column.add_child(_pause_buttons[key])

	_pause_hint = Label.new()
	_pause_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint.add_theme_font_size_override("font_size", 10)
	_pause_hint.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(_pause_hint)
	_refresh_pause_texts()


func _refresh_pause_texts() -> void:
	if _pause_title != null and is_instance_valid(_pause_title):
		_pause_title.text = "%s · %s" % [Loc.t("hud.night_title", [_day]), Loc.t("pause.title").to_upper()]
	if _pause_status != null and is_instance_valid(_pause_status):
		var left := _zombies.size() + (0 if _spawner == null else _spawner.get_remaining_to_spawn())
		_pause_status.text = Loc.t("pause.status", [
			int(round(GameState.barricade_hp)), int(round(GameState.barricade_max_hp)), left,
		])
	if _pause_hint != null and is_instance_valid(_pause_hint):
		_pause_hint.text = Loc.t("pause.esc_hint")
	var key_map := {
		"resume": "pause.resume",
		"settings": "pause.settings",
		"restart": "pause.restart",
		"menu": "pause.main_menu",
	}
	for id in key_map:
		var btn: Variant = _pause_buttons.get(id, null)
		if is_instance_valid(btn) and btn is Button:
			(btn as Button).text = Loc.t(String(key_map[id]))


func _pause_button(text: String, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(260.0, 44.0)
	button.add_theme_font_size_override("font_size", 15)
	if primary:
		button.add_theme_color_override("font_color", Color(0.05, 0.06, 0.07))
		button.add_theme_stylebox_override("normal", _button_style(ACCENT))
		button.add_theme_stylebox_override("hover", _button_style(ACCENT.lightened(0.15)))
		button.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.18)))
	else:
		button.add_theme_color_override("font_color", TEXT_MAIN)
		button.add_theme_stylebox_override("normal", _button_style(Color(0.10, 0.14, 0.18, 0.95)))
		button.add_theme_stylebox_override("hover", _button_style(Color(0.16, 0.22, 0.27, 1.0)))
		button.add_theme_stylebox_override("pressed", _button_style(Color(0.07, 0.10, 0.13, 1.0)))
	button.pressed.connect(callback)
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


# -------------------------------------------------------------------- helpers

func _make_box(size: Vector3, position: Vector3, material: Material,
		node_name: String) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = material
	box.position = position
	box.name = node_name
	return box


func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _textures.has(path):
		return _textures[path]
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is Texture2D:
			texture = resource
	if texture == null and FileAccess.file_exists(path):
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty() and image.get_width() > 0:
			texture = ImageTexture.create_from_image(image)
	_textures[path] = texture
	return texture


func _world_knockback(stats: Dictionary) -> float:
	if stats.has("world_knockback"):
		return float(stats["world_knockback"])
	return clampf(float(stats.get("knockback", 0.0)) / 22.0, 0.0, 6.0)


func _world_blast_radius(stats: Dictionary, is_rocket: bool) -> float:
	if stats.has("world_blast_radius"):
		return maxf(float(stats["world_blast_radius"]), 0.0)
	if is_rocket:
		return 3.2
	return 0.0


func _spread_direction(direction: Vector3, spread_radians: float) -> Vector3:
	if spread_radians <= 0.0001:
		return direction
	var reference := Vector3.UP if absf(direction.y) < 0.95 else Vector3.RIGHT
	var right := direction.cross(reference).normalized()
	var up := right.cross(direction).normalized()
	var angle := randf_range(0.0, TAU)
	var radius := sqrt(randf()) * spread_radians
	var offset := (right * cos(angle) + up * sin(angle)) * tan(radius)
	return (direction + offset).normalized()


func _free_later(node: Node, seconds: float) -> void:
	if node == null or not is_instance_valid(node):
		return
	var timer := get_tree().create_timer(maxf(seconds, 0.01))
	timer.timeout.connect(func() -> void:
		if is_instance_valid(node):
			node.queue_free()
	)


func _teardown() -> void:
	get_tree().paused = false
	_running = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_allies.clear()
	_zombies.clear()
	_projectiles.clear()
	_lamp_lights.clear()
	_flames.clear()
	_embers.clear()
	_fire_light = null
	_caravan_light = null
	_gate_light = null
	_world_root = null
	_actor_root = null
	_zombie_root = null
	_projectile_root = null
	_camera = null
	_vfx = null
	_barricade = null
	_player = null
	_spawner = null
	_hud = null
	_pause_layer = null
	_pause_root = null
	_post_layer = null
	_post_rect = null
	_post_material = null
	_danger_pulse = 0.0
	_danger_applied = -1.0
