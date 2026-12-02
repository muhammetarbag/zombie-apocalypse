class_name NightBattle
extends Node3D

## A single night on the street: one angled 3D camera, a rainy diorama of wet
## asphalt, a concrete shelter on the left, ruined towers in the fog and the
## horde streaming out of the right-hand mist.
##
## The world root stays PAUSABLE while the HUD and the pause card stay ALWAYS,
## so ESC freezes the fight without freezing the menus.

signal night_survived(kills: int, headshots: int, scrap_earned: int)
signal shelter_fallen()
signal return_to_title()

const AIM_PLANE_Y := 1.15
const BULLET_SPEED := 92.0
const ROCKET_SPEED := 26.0

const CAMERA_POSITION := Vector3(1.2, 4.5, 13.8)
const CAMERA_ROTATION := Vector3(-14.5, 0.0, 0.0)
const CAMERA_FOV := 38.0

const SHELTER_WALL_X := -7.8
const ALLY_X := -5.6
const PLAYER_X := -4.6
const BARRICADE_X := -3.2
const SPAWN_X := 15.5
const LANE_MIN_Z := -2.35
const LANE_MAX_Z := 2.35

const ASPHALT_TEX := "res://assets/textures/tex_asphalt.jpg"
const BUNKER_TEX := "res://assets/textures/tex_bunker_wall.jpg"
const RUINS_TEX := "res://assets/textures/tex_building_ruins.jpg"
const SKYLINE_TEX := "res://assets/art/bg_night_street.jpg"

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

var _allies: Array[Ally] = []
var _zombies: Array[Zombie] = []
var _projectiles: Array[Projectile] = []
var _lamp_lights: Array[Dictionary] = []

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
	_build_pause_layer()

	AudioManager.start_rain()
	_running = true
	if _player != null and is_instance_valid(_player):
		_player.set_aim_world_pos(_aim_world)

	var config := GameData.get_wave_config(_day)
	var subtitle := "%d HOSTILES IN THE STREET" % int(config.get("total_count", 0))
	if bool(config.get("is_final", false)):
		subtitle = "FINAL STAND  -  %d HOSTILES" % int(config.get("total_count", 0))
	if _hud != null:
		_hud.update_hud(_hud_data())
		_hud.show_banner("NIGHT %d" % _day, subtitle, 2.8)


func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	AudioManager.stop_rain()


func _process(delta: float) -> void:
	if not _running or get_tree().paused:
		return
	_clock += delta
	if _reload_time_left > 0.0:
		_reload_time_left = maxf(0.0, _reload_time_left - delta)
	_update_aim()
	_update_camera()
	_update_lamp_flicker()
	_tick_actors(delta)
	_update_hud()
	_check_wave_cleared()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and not _finishing:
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
	_build_shelter()
	_build_ruins()
	_build_streetlamps()
	_build_skyline()
	_build_foreground()
	_build_vfx()


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "ActionCamera"
	_camera.position = CAMERA_POSITION
	_camera.rotation_degrees = CAMERA_ROTATION
	_camera.fov = CAMERA_FOV
	_camera.near = 0.1
	_camera.far = 150.0
	_camera.current = true
	_world_root.add_child(_camera)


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
	moon.light_energy = 0.32
	moon.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	_world_root.add_child(moon)


func _build_ground() -> void:
	var asphalt_texture := _load_texture(ASPHALT_TEX)
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_texture = asphalt_texture
	asphalt.albedo_color = Color(1.0, 1.0, 1.0) if asphalt_texture != null else Color(0.13, 0.15, 0.17)
	asphalt.roughness = 0.22
	asphalt.metallic = 0.35
	asphalt.uv1_scale = Vector3(8.0, 2.0, 1.0)
	asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var street := MeshInstance3D.new()
	var street_mesh := PlaneMesh.new()
	street_mesh.size = Vector2(48.0, 11.2)
	street.mesh = street_mesh
	street.material_override = asphalt
	street.position = Vector3(4.0, 0.0, 0.0)
	street.name = "WetAsphalt"
	_world_root.add_child(street)

	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.20, 0.22, 0.24)
	concrete.roughness = 0.72
	concrete.uv1_scale = Vector3(6.0, 1.0, 1.0)
	var curb_material := StandardMaterial3D.new()
	curb_material.albedo_color = Color(0.30, 0.32, 0.34)
	curb_material.roughness = 0.55

	_world_root.add_child(_make_box(Vector3(48.0, 0.18, 2.6), Vector3(4.0, 0.09, -4.05), concrete, "FarSidewalk"))
	_world_root.add_child(_make_box(Vector3(48.0, 0.18, 2.6), Vector3(4.0, 0.09, 4.05), concrete, "NearSidewalk"))
	_world_root.add_child(_make_box(Vector3(48.0, 0.24, 0.22), Vector3(4.0, 0.12, -2.72), curb_material, "FarCurb"))
	_world_root.add_child(_make_box(Vector3(48.0, 0.24, 0.22), Vector3(4.0, 0.12, 2.72), curb_material, "NearCurb"))

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.46, 0.40, 0.24)
	paint.roughness = 0.48
	for index in 9:
		var dash := _make_box(Vector3(1.10, 0.012, 0.10),
			Vector3(-1.4 + float(index) * 1.9, 0.014, 0.0), paint, "LaneDash%d" % index)
		_world_root.add_child(dash)

	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.08, 0.11, 0.16, 0.85)
	puddle.roughness = 0.05
	puddle.metallic = 0.9
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var puddle_spots := [
		Vector3(-0.6, 0.016, 1.6), Vector3(4.8, 0.016, -1.2),
		Vector3(9.4, 0.016, 1.9), Vector3(13.2, 0.016, -1.8),
		Vector3(2.0, 0.016, -2.1),
	]
	for index in puddle_spots.size():
		var puddle_mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(3.0 + float(index % 3), 1.5 + float(index % 2) * 0.6)
		puddle_mesh.mesh = plane
		puddle_mesh.material_override = puddle
		puddle_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puddle_mesh.position = puddle_spots[index]
		puddle_mesh.name = "Puddle%d" % index
		_world_root.add_child(puddle_mesh)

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


func _build_shelter() -> void:
	var bunker_texture := _load_texture(BUNKER_TEX)
	var wall := StandardMaterial3D.new()
	wall.albedo_texture = bunker_texture
	wall.albedo_color = Color(1.0, 1.0, 1.0) if bunker_texture != null else Color(0.30, 0.31, 0.32)
	wall.roughness = 0.78
	wall.uv1_scale = Vector3(2.5, 2.5, 1.0)

	var block := _make_box(Vector3(6.4, 5.6, 11.6),
		Vector3(SHELTER_WALL_X - 3.2, 2.8, 0.0), wall, "ShelterBlock")
	_world_root.add_child(block)

	var roof_material := StandardMaterial3D.new()
	roof_material.albedo_color = Color(0.18, 0.19, 0.21)
	roof_material.roughness = 0.7
	_world_root.add_child(_make_box(Vector3(7.0, 0.35, 12.2),
		Vector3(SHELTER_WALL_X - 3.25, 5.75, 0.0), roof_material, "ShelterRoof"))

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.20, 0.22, 0.25)
	steel.metallic = 0.65
	steel.roughness = 0.40
	_world_root.add_child(_make_box(Vector3(0.30, 2.90, 2.00),
		Vector3(SHELTER_WALL_X + 0.06, 1.45, 1.30), steel, "DoorFrame"))

	var door_glow := StandardMaterial3D.new()
	door_glow.albedo_color = Color(0.16, 0.10, 0.05)
	door_glow.emission_enabled = true
	door_glow.emission = Color(1.0, 0.62, 0.26)
	door_glow.emission_energy_multiplier = 1.8
	_world_root.add_child(_make_box(Vector3(0.08, 2.40, 1.60),
		Vector3(SHELTER_WALL_X - 0.02, 1.25, 1.30), door_glow, "DoorGlow"))

	var warm_light := OmniLight3D.new()
	warm_light.name = "ShelterInteriorLight"
	warm_light.light_color = Color(1.0, 0.58, 0.24)
	warm_light.light_energy = 3.4
	warm_light.omni_range = 8.0
	warm_light.omni_attenuation = 1.4
	warm_light.shadow_enabled = false
	warm_light.position = Vector3(SHELTER_WALL_X + 0.75, 1.9, 1.30)
	_world_root.add_child(warm_light)

	_world_root.add_child(_make_box(Vector3(1.50, 0.14, 2.40),
		Vector3(SHELTER_WALL_X + 0.72, 3.05, 1.30), roof_material, "DoorCanopy"))

	var sign_label := Label3D.new()
	sign_label.name = "ShelterSign"
	sign_label.text = "SHELTER 07"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.010
	sign_label.modulate = Color(0.95, 0.82, 0.52, 1.0)
	sign_label.outline_size = 10
	sign_label.outline_modulate = Color(0.02, 0.02, 0.02, 0.9)
	sign_label.position = Vector3(SHELTER_WALL_X + 0.08, 3.75, 1.30)
	sign_label.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_world_root.add_child(sign_label)

	var slit_material := StandardMaterial3D.new()
	slit_material.albedo_color = Color(0.05, 0.06, 0.07)
	slit_material.emission_enabled = true
	slit_material.emission = Color(0.42, 0.62, 0.86)
	slit_material.emission_energy_multiplier = 0.7
	_world_root.add_child(_make_box(Vector3(0.06, 0.32, 1.20),
		Vector3(SHELTER_WALL_X + 0.02, 3.35, -2.40), slit_material, "ShelterSlitA"))
	_world_root.add_child(_make_box(Vector3(0.06, 0.32, 1.20),
		Vector3(SHELTER_WALL_X + 0.02, 3.35, -4.30), slit_material, "ShelterSlitB"))

	var sandbag := StandardMaterial3D.new()
	sandbag.albedo_color = Color(0.27, 0.26, 0.20)
	sandbag.roughness = 0.9
	for index in 7:
		var bag := _make_box(Vector3(0.62, 0.34, 0.42),
			Vector3(SHELTER_WALL_X + 0.55 + float(index % 2) * 0.18, 0.17 + float(index / 2) * 0.30,
				2.55 + float(index % 3) * 0.48), sandbag, "Sandbag%d" % index)
		bag.rotation_degrees = Vector3(0.0, float(index) * 11.0, 0.0)
		_world_root.add_child(bag)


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

	var lamps := [
		{"x": -6.4, "z": -3.35, "tilt": 9.0, "energy": 3.2, "broken": false},
		{"x": 2.2, "z": -3.35, "tilt": -6.0, "energy": 2.6, "broken": false},
		{"x": 10.2, "z": -3.35, "tilt": 5.0, "energy": 1.4, "broken": true},
	]

	for index in lamps.size():
		var entry: Dictionary = lamps[index]
		var x := float(entry["x"])
		var z := float(entry["z"])
		var tilt := float(entry["tilt"])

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

		var head := _make_box(Vector3(1.0, 0.12, 0.26),
			Vector3(x + 0.42, 4.82, z), metal, "LampHead%d" % index)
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
		bulb.position = Vector3(x + 0.86, 4.74, z)
		bulb.name = "LampBulb%d" % index
		_world_root.add_child(bulb)

		var spot := SpotLight3D.new()
		spot.name = "LampSpot%d" % index
		spot.position = Vector3(x + 0.86, 4.70, z + 0.25)
		spot.rotation_degrees = Vector3(-62.0, 0.0, 0.0)
		spot.light_color = Color(1.0, 0.72, 0.38)
		spot.light_energy = float(entry["energy"])
		spot.spot_range = 12.0
		spot.spot_angle = 45.0
		spot.spot_angle_attenuation = 1.25
		spot.spot_attenuation = 1.1
		spot.shadow_enabled = false
		_world_root.add_child(spot)
		_lamp_lights.append({
			"light": spot,
			"energy": float(entry["energy"]),
			"broken": bool(entry["broken"]),
			"phase": float(index) * 1.7,
		})

		var pool := MeshInstance3D.new()
		var pool_mesh := PlaneMesh.new()
		pool_mesh.size = Vector2(3.0, 3.0)
		pool.mesh = pool_mesh
		var pool_material := StandardMaterial3D.new()
		pool_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pool_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pool_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pool_material.albedo_color = Color(1.0, 0.68, 0.32, 0.10)
		pool_material.disable_receive_shadows = true
		pool.material_override = pool_material
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.position = Vector3(x + 1.4, 0.02, z + 1.6)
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


func _build_foreground() -> void:
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.13, 0.15, 0.16)
	body_material.metallic = 0.55
	body_material.roughness = 0.45
	var wreck := Node3D.new()
	wreck.name = "WreckedCar"
	wreck.position = Vector3(7.6, 0.0, 3.6)
	wreck.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	_world_root.add_child(wreck)
	wreck.add_child(_make_box(Vector3(3.40, 0.72, 1.55), Vector3(0.0, 0.58, 0.0),
		body_material, "Body"))
	wreck.add_child(_make_box(Vector3(1.70, 0.60, 1.40), Vector3(-0.20, 1.18, 0.0),
		body_material, "Cabin"))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.12, 0.16, 0.7)
	glass.roughness = 0.12
	glass.metallic = 0.4
	var glass_pane := _make_box(Vector3(0.05, 0.42, 1.25), Vector3(0.62, 1.20, 0.0),
		glass, "BrokenGlass")
	wreck.add_child(glass_pane)

	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.07, 0.07, 0.08)
	tyre.roughness = 0.9
	for wheel_index in 4:
		var wheel := MeshInstance3D.new()
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = 0.32
		wheel_mesh.bottom_radius = 0.32
		wheel_mesh.height = 0.18
		wheel_mesh.radial_segments = 12
		wheel.mesh = wheel_mesh
		wheel.material_override = tyre
		wheel.position = Vector3(-1.05 + float(wheel_index % 2) * 2.1, 0.32,
			-0.82 if wheel_index < 2 else 0.82)
		wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wreck.add_child(wheel)

	var debris_material := StandardMaterial3D.new()
	debris_material.albedo_color = Color(0.17, 0.18, 0.17)
	debris_material.roughness = 0.9
	for index in 9:
		var debris := _make_box(Vector3(0.30 + float(index % 4) * 0.16, 0.16,
			0.24 + float(index % 3) * 0.12),
			Vector3(-2.0 + float(index) * 1.9, 0.08, 3.1 - float(index % 3) * 0.35),
			debris_material, "Debris%d" % index)
		debris.rotation_degrees = Vector3(0.0, float(index) * 27.0, 0.0)
		_world_root.add_child(debris)


func _build_vfx() -> void:
	_vfx = VfxManager.new()
	_vfx.name = "VfxManager"
	_world_root.add_child(_vfx)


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
	var hit := Vector3(2.0, AIM_PLANE_Y, 0.0)
	if _pick_zombie_aim(origin, ray):
		hit = _aim_pick
	elif absf(ray.y) > 0.0001:
		var distance := (AIM_PLANE_Y - origin.y) / ray.y
		if distance > 0.0:
			hit = origin + ray * distance
		hit.y = AIM_PLANE_Y
	hit.x = clampf(hit.x, BARRICADE_X - 0.5, SPAWN_X + 6.0)
	hit.z = clampf(hit.z, LANE_MIN_Z - 3.5, LANE_MAX_Z + 3.5)
	_aim_world = hit
	_player.set_aim_world_pos(hit)


## Casts the mouse ray against live zombies: head spheres first so a shot aimed
## at the skull lands on the skull, then the torso spheres.
func _pick_zombie_aim(origin: Vector3, ray: Vector3) -> bool:
	for head_pass in [true, false]:
		var best := INF
		var best_point := Vector3.ZERO
		var found := false
		for zombie in _zombies:
			if zombie == null or not is_instance_valid(zombie) or not zombie.is_alive:
				continue
			var center: Vector3 = zombie.get_body_world_pos()
			var radius: float = zombie.get_body_radius()
			if bool(head_pass):
				center = zombie.get_head_world_pos()
				radius = zombie.get_head_radius()
			var dist := _ray_sphere_distance(origin, ray, center, radius)
			if dist < 0.0 or dist >= best:
				continue
			# Land a hair inside the sphere so floating point cannot push the
			# picked point back outside the hit volume.
			best = dist
			best_point = origin + ray * (dist + minf(radius * 0.05, 0.02))
			found = true
		if found:
			_aim_pick = best_point
			return true
	return false


func _ray_sphere_distance(origin: Vector3, ray: Vector3, center: Vector3, radius: float) -> float:
	var to_center := center - origin
	var along := to_center.dot(ray)
	if along < 0.0:
		return -1.0
	var perp_sq := to_center.length_squared() - along * along
	var radius_sq := radius * radius
	if perp_sq > radius_sq:
		return -1.0
	return maxf(0.0, along - sqrt(maxf(radius_sq - perp_sq, 0.0)))


func _update_camera() -> void:
	if _camera == null or _vfx == null:
		return
	_camera.position = CAMERA_POSITION + _vfx.get_shake_offset()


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
			finished = projectile.tick_projectile(delta, _zombies, _barricade)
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
	AudioManager.play_sfx("melee_swing", 0.08, -2.0)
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
	if is_headshot:
		_vfx.add_screen_shake(0.06)
		_spawn_popup(zombie.get_head_world_pos() + Vector3.UP * 0.20,
			"HEADSHOT  %d" % int(round(damage)), Color(1.0, 0.84, 0.36))
		AudioManager.play_sfx("headshot", 0.06, 0.0)
	else:
		_spawn_popup(zombie.get_body_world_pos() + Vector3.UP * 0.25,
			"%d" % int(round(damage)), Color(0.90, 0.93, 0.97))
		AudioManager.play_sfx("flesh_hit", 0.12, -4.0)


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
	AudioManager.play_sfx("rpg_boom", 0.03, -1.0)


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
			_free_later(zombie, 0.4)
	_kills += 1
	if was_headshot:
		_headshots += 1
		GameState.total_headshots += 1
	_scrap_earned += maxi(scrap_reward, 0)
	GameState.total_kills += 1
	if scrap_reward > 0:
		GameState.add_scrap(scrap_reward)
	AudioManager.play_sfx("zombie_die", 0.12, -3.0)


func _on_spit_projectile(origin: Vector3, target_pos: Vector3, damage: float,
		speed: float) -> void:
	if _projectile_root == null:
		return
	var projectile := Projectile.new()
	_projectile_root.add_child(projectile)
	projectile.setup_acid(origin, target_pos, speed, damage)
	projectile.acid_hit_barricade.connect(_on_acid_hit_barricade)
	_projectiles.append(projectile)


func _on_acid_hit_barricade(pos: Vector3, damage: float) -> void:
	if _barricade != null and is_instance_valid(_barricade):
		_barricade.apply_damage(damage, null, pos.z)
	if _vfx != null:
		_vfx.spawn_barricade_sparks(pos, false)
	AudioManager.play_sfx("acid_splash", 0.12, -3.0)


func _on_barricade_damaged(hp_value: float, max_hp_value: float, hit_pos: Vector3) -> void:
	GameState.barricade_hp = hp_value
	GameState.barricade_max_hp = max_hp_value
	if _vfx != null:
		_vfx.spawn_barricade_sparks(hit_pos, false)
		_vfx.add_screen_shake(0.14)
	AudioManager.play_sfx("barricade_hit", 0.10, -5.0)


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
	AudioManager.play_sfx("empty_click", 0.05, -1.0)
	if _hud != null:
		_hud.show_banner("NO AMMO", "PRESS R TO RELOAD", 0.7)


func _on_weapon_swapped(_slot_index: int, _weapon_id: String) -> void:
	AudioManager.play_sfx("weapon_swap", 0.08, -4.0)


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
	if _hud != null:
		_hud.show_banner("NIGHT %d HELD" % _day,
			"%d KILLS  -  %d HEADSHOTS  -  %d SCRAP" % [_kills, _headshots, _scrap_earned],
			2.6)
	AudioManager.play_sfx("night_survived", 0.04, -2.0)
	await get_tree().create_timer(3.0).timeout
	AudioManager.stop_rain()
	night_survived.emit(_kills, _headshots, _scrap_earned)


func _finish_defeat() -> void:
	if _finishing:
		return
	_finishing = true
	_running = false
	if _vfx != null:
		_vfx.add_screen_shake(0.9)
	if _hud != null:
		_hud.show_banner("THE BARRICADE FELL", "NIGHT %d IS LOST" % _day, 2.6)
	AudioManager.play_sfx("shelter_fallen", 0.0, 0.0)
	await get_tree().create_timer(2.4).timeout
	AudioManager.stop_rain()
	shelter_fallen.emit()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if _pause_root != null:
		_pause_root.visible = paused
	if _hud != null:
		_hud.set_cursor_visible(paused)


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

	var title := Label.new()
	title.text = "NIGHT %d PAUSED" % _day
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", ACCENT)
	column.add_child(title)

	var status := Label.new()
	status.text = "BARRICADE %d / %d   -   %d HOSTILES LEFT" % [
		int(round(GameState.barricade_hp)), int(round(GameState.barricade_max_hp)),
		_zombies.size() + (0 if _spawner == null else _spawner.get_remaining_to_spawn()),
	]
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(status)

	column.add_child(_pause_button("RESUME", func() -> void: _set_paused(false), true))
	column.add_child(_pause_button("RESTART NIGHT", _restart_night, false))
	column.add_child(_pause_button("MAIN MENU", _return_to_title, false))

	var hint := Label.new()
	hint.text = "ESC RESUMES"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(hint)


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
