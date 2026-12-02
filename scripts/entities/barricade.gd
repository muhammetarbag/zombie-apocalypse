class_name Barricade
extends Node3D

## Real 3D four-tier KAPI gate at `GameData.BARRICADE_X` (-1.2), built from
## meshes textured with the Gemini Neon surface maps: timber planks and sandbags,
## bolted steel slabs, razor-wire coils and an electrified bunker bulkhead.
## The gate is a waist/chest-high firing line: every tier tops out between 1.02m
## and 1.18m so the defender at `GameData.PLAYER_X` keeps a clear upper torso and
## rotating 3D gun. All vertical posts live at the corners (`Z = ±2.95`) only, so
## nothing tall ever crosses the combat lane and occludes the player.
## Albedo tints are kept mid-light with moderate roughness so the textures stay
## readable under the night lights.

signal damaged(current_hp: float, max_hp: float, hit_pos: Vector3)
signal destroyed()
signal thorns_triggered(attacker: Node, damage: float, stun_duration: float)

const SPAN_Z := 2.8
const WALL_HEIGHT := 1.05
const CORNER_Z := 2.95
const FENCE_EDGE_Z := SPAN_Z + 0.95
const COVER_HEIGHT_TIMBER := 1.02
const COVER_HEIGHT_STEEL := 1.08
const COVER_HEIGHT_RAZOR := 1.15
const COVER_HEIGHT_SHOCK := 1.18
const TOP_CAP_DEPTH := 0.16
const WOOD_TEXTURE := "res://assets/textures/pbr_wood_albedo.jpg"
const WOOD_NORMAL := "res://assets/textures/pbr_wood_normal.png"
const WOOD_ROUGH := "res://assets/textures/pbr_wood_roughness.jpg"
const METAL_TEXTURE := "res://assets/textures/pbr_metal_albedo.jpg"
const METAL_NORMAL := "res://assets/textures/pbr_metal_normal.png"
const METAL_ROUGH := "res://assets/textures/pbr_metal_roughness.jpg"
const CONCRETE_TEXTURE := "res://assets/textures/pbr_concrete_albedo.jpg"
const CONCRETE_NORMAL := "res://assets/textures/pbr_concrete_normal.png"
const CONCRETE_ROUGH := "res://assets/textures/pbr_concrete_roughness.jpg"
const MODEL_CEMENT_BAGS := "res://assets/models/pbr/pbr_cement_bags.glb"

var tier: int = 0
var hp: float = 300.0
var max_hp: float = 300.0

var _body: Node3D = null
var _shock_light: OmniLight3D = null
var _shock_material: StandardMaterial3D = null
var _pulse: float = 0.0
var _flash: float = 0.0

var _wood_material: StandardMaterial3D = null
var _steel_material: StandardMaterial3D = null
var _concrete_material: StandardMaterial3D = null
var _sandbag_material: StandardMaterial3D = null
var _wire_material: StandardMaterial3D = null
var _rivet_material: StandardMaterial3D = null


func setup(p_tier: int, p_hp: float) -> void:
	tier = clampi(p_tier, 0, maxi(0, GameData.BARRICADE_TIERS.size() - 1))
	var data: Dictionary = _tier_data()
	max_hp = maxf(1.0, float(data.get("max_hp", 300.0)))
	hp = max_hp if p_hp < 0.0 else clampf(p_hp, 0.0, max_hp)
	position = Vector3(GameData.BARRICADE_X, 0.0, 0.0)
	_rebuild()


func apply_damage(amount: float, attacker: Node = null, hit_z: float = 0.0) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_flash = 1.0
	var data: Dictionary = _tier_data()
	damaged.emit(hp, max_hp, Vector3(global_position.x + 0.45, 1.0, clampf(hit_z, -SPAN_Z, SPAN_Z)))
	var thorns: float = float(data.get("thorns_damage", 0.0))
	if thorns > 0.0 and attacker != null and is_instance_valid(attacker):
		thorns_triggered.emit(attacker, thorns, float(data.get("stun_duration", 0.0)))
	if hp <= 0.0:
		destroyed.emit()


func get_hp_ratio() -> float:
	if max_hp <= 0.0:
		return 0.0
	return clampf(hp / max_hp, 0.0, 1.0)


func is_destroyed() -> bool:
	return hp <= 0.0


func get_cover_height() -> float:
	match tier:
		0:
			return COVER_HEIGHT_TIMBER
		1:
			return COVER_HEIGHT_STEEL
		2:
			return COVER_HEIGHT_RAZOR
		_:
			return COVER_HEIGHT_SHOCK


func _process(delta: float) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	_pulse += delta
	_body.position.x = sin(_pulse * 70.0) * 0.035 * _flash
	_flash = maxf(0.0, _flash - delta * 3.2)
	if _shock_light != null and is_instance_valid(_shock_light):
		var wave := 0.5 + 0.5 * sin(_pulse * 3.6)
		_shock_light.light_energy = 1.6 + wave * 1.3 + _flash * 7.0
	if _shock_material != null:
		var glow := 0.5 + 0.5 * sin(_pulse * 3.6)
		_shock_material.emission_energy_multiplier = 1.1 + glow * 0.9 + _flash * 4.0


func _tier_data() -> Dictionary:
	if GameData.BARRICADE_TIERS.is_empty():
		return {}
	return GameData.BARRICADE_TIERS[clampi(tier, 0, GameData.BARRICADE_TIERS.size() - 1)]


func _rebuild() -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_body = Node3D.new()
	_body.name = "BarricadeBody"
	add_child(_body)
	_shock_light = null
	_shock_material = null

	_wood_material = _make_material(WOOD_TEXTURE, Vector2(2.4, 1.2), Color(0.86, 0.74, 0.58), 0.0, 0.72, WOOD_NORMAL, WOOD_ROUGH)
	_steel_material = _make_material(METAL_TEXTURE, Vector2(1.8, 1.0), Color(0.80, 0.84, 0.88), 0.62, 0.44, METAL_NORMAL, METAL_ROUGH)
	_concrete_material = _make_material(CONCRETE_TEXTURE, Vector2(2.4, 1.4), Color(0.82, 0.82, 0.80), 0.06, 0.78, CONCRETE_NORMAL, CONCRETE_ROUGH)
	_sandbag_material = _make_material(CONCRETE_TEXTURE, Vector2(1.2, 1.2), Color(0.74, 0.66, 0.50), 0.0, 0.88, CONCRETE_NORMAL, "")
	_wire_material = _make_material("", Vector2.ONE, Color(0.72, 0.75, 0.80), 0.85, 0.32)
	_rivet_material = _make_material("", Vector2.ONE, Color(0.90, 0.92, 0.95), 0.90, 0.24)

	match tier:
		0:
			_build_timber()
		1:
			_build_steel()
		2:
			_build_razor()
		_:
			_build_bunker()

	_build_gate_frame()
	_build_hideout_fence()
	_build_pbr_sandbags()


func _build_gate_frame() -> void:
	for side in [-1.0, 1.0]:
		var z: float = CORNER_Z * float(side)
		_add_box(Vector3(0.38, 1.42, 0.30), Vector3(0.02, 0.71, z), _concrete_material)
		_add_box(Vector3(0.46, 0.16, 0.38), Vector3(0.02, 1.46, z), _steel_material)
		_add_box(Vector3(0.34, 0.08, 0.34), Vector3(0.02, 0.04, z), _steel_material)
	for hinge_y in [0.38, 0.82]:
		_add_box(Vector3(0.24, 0.14, 0.30), Vector3(0.26, float(hinge_y), -CORNER_Z + 0.16), _rivet_material)
	_add_box(Vector3(0.10, 0.34, 0.10), Vector3(0.32, 0.68, CORNER_Z - 0.20), _rivet_material)
	_add_box(Vector3(0.14, 0.09, 0.14), Vector3(0.32, 0.68, CORNER_Z - 0.20), _rivet_material)

	_add_box(Vector3(0.16, 0.12, 0.40), Vector3(0.34, 1.58, CORNER_Z - 0.04), _make_emissive_material(Color(1.0, 0.90, 0.70), 2.6))
	var lamp := OmniLight3D.new()
	lamp.name = "GateLamp"
	lamp.position = Vector3(0.44, 1.54, CORNER_Z - 0.04)
	lamp.light_color = Color(1.0, 0.88, 0.68)
	lamp.light_energy = 0.95
	lamp.omni_range = 9.0
	lamp.omni_attenuation = 1.25
	lamp.shadow_enabled = false
	_body.add_child(lamp)


func _build_hideout_fence() -> void:
	var rail_span := (CORNER_Z - 0.68) * 2.0
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var z: float = CORNER_Z * s
		_add_box(Vector3(0.22, 1.06, 0.22), Vector3(-0.34, 0.53, z), _steel_material)
		_add_box(Vector3(0.26, 0.09, 0.26), Vector3(-0.34, 1.08, z), _rivet_material)
		_add_box(Vector3(0.12, 0.10, 1.24), Vector3(-0.34, 0.86, z - 0.68 * s), _steel_material)
	for rail_y in [0.34, 0.70]:
		_add_box(Vector3(0.06, 0.06, rail_span), Vector3(-0.34, float(rail_y), 0.0), _wire_material)


func _build_timber() -> void:
	_add_box(Vector3(0.74, 0.26, SPAN_Z * 2.0 + 0.12), Vector3(-0.05, 0.13, 0.0), _sandbag_material)
	for i in 6:
		var z := -2.4 + float(i) * 0.96
		var plank := _add_box(Vector3(0.34, 0.86, 0.90), Vector3(0.0, 0.49, z), _wood_material)
		plank.rotation = Vector3(
			deg_to_rad(randf_range(-2.5, 2.5)),
			deg_to_rad(randf_range(-3.0, 3.0)),
			deg_to_rad(randf_range(-1.5, 1.5))
		)
	for y in [0.26, 0.70]:
		var rail := _add_box(Vector3(0.18, 0.16, SPAN_Z * 2.0 + 0.16), Vector3(0.30, float(y), 0.0), _wood_material)
		rail.rotation.x = deg_to_rad(randf_range(-1.2, 1.2))
	for z in [-CORNER_Z, CORNER_Z]:
		var post := _add_box(Vector3(0.24, 1.08, 0.24), Vector3(-0.40, 0.54, float(z)), _wood_material)
		post.rotation.z = deg_to_rad(-9.0)
	for z in [-1.70, 1.70]:
		var brace := _add_box(Vector3(0.16, 0.16, 2.10), Vector3(-0.30, 0.40, float(z)), _wood_material)
		brace.rotation.x = deg_to_rad(30.0 * signf(float(z)))
	for row in 2:
		for i in 7:
			var z := -2.30 + float(i) * 0.76 + (0.36 if row == 1 else 0.0)
			var bag := _add_sphere(0.30, Vector3(0.42 + float(row) * 0.06, 0.16 + float(row) * 0.22, z), _sandbag_material)
			bag.scale = Vector3(1.25, 0.72, 1.0)
			bag.rotation.y = deg_to_rad(randf_range(-22.0, 22.0))
	_add_top_cap(0.46, _wood_material)


func _build_steel() -> void:
	_add_box(Vector3(0.82, 0.24, SPAN_Z * 2.0 + 0.15), Vector3(0.0, 0.12, 0.0), _concrete_material)
	for i in 5:
		var z := -2.28 + float(i) * 1.14
		var slab := _add_box(Vector3(0.50, 0.84, 1.12), Vector3(0.0, 0.54, z), _steel_material)
		slab.rotation.z = deg_to_rad(randf_range(-1.0, 1.0))
		for ry in [0.30, 0.74]:
			for rz in [-0.38, 0.0, 0.38]:
				_add_sphere(0.045, Vector3(0.27, float(ry), z + float(rz)), _rivet_material)
	_add_box(Vector3(0.20, 0.18, SPAN_Z * 2.0 + 0.18), Vector3(0.30, 0.34, 0.0), _steel_material)
	_add_box(Vector3(0.20, 0.18, SPAN_Z * 2.0 + 0.18), Vector3(0.30, 0.80, 0.0), _steel_material)
	for z in [-CORNER_Z, CORNER_Z]:
		_add_box(Vector3(0.34, 1.16, 0.30), Vector3(-0.05, 0.58, float(z)), _steel_material)
	for i in 7:
		var z := -2.30 + float(i) * 0.78
		var bag := _add_sphere(0.30, Vector3(0.40, 0.16, z), _sandbag_material)
		bag.scale = Vector3(1.20, 0.70, 1.0)
	_add_top_cap(0.60, _steel_material)


func _build_razor() -> void:
	_add_box(Vector3(0.88, 0.26, SPAN_Z * 2.0 + 0.15), Vector3(0.0, 0.13, 0.0), _concrete_material)
	for i in 5:
		var z := -2.28 + float(i) * 1.14
		_add_box(Vector3(0.46, 0.86, 1.12), Vector3(0.0, 0.56, z), _steel_material)
	for row in 2:
		var y := 0.90 if row == 0 else 0.52
		var x := 0.50 if row == 0 else 0.55
		for i in 14:
			var z := -2.60 + float(i) * 0.40
			var coil := _add_torus(0.10, 0.24, Vector3(x, y, z), _wire_material)
			coil.rotation = Vector3(PI * 0.5, 0.0, randf_range(-0.4, 0.4))
			coil.scale = Vector3(1.0, 1.0, 0.55)
	for z in [-CORNER_Z, CORNER_Z]:
		_add_box(Vector3(0.30, 1.22, 0.28), Vector3(0.02, 0.61, float(z)), _steel_material)
	_add_top_cap(0.52, _steel_material)


func _build_bunker() -> void:
	_add_box(Vector3(0.96, 0.28, SPAN_Z * 2.0 + 0.20), Vector3(0.0, 0.14, 0.0), _concrete_material)
	_add_box(Vector3(0.62, 1.04, SPAN_Z * 2.0), Vector3(-0.05, 0.55, 0.0), _concrete_material)
	for z in [-1.35, 1.35]:
		_add_box(Vector3(0.20, 0.72, 2.35), Vector3(0.32, 0.40, float(z)), _steel_material)
		for ry in [0.28, 0.56]:
			for rz in [-0.85, -0.28, 0.28, 0.85]:
				_add_sphere(0.05, Vector3(0.44, float(ry), float(z) + float(rz)), _rivet_material)
	_shock_material = _make_emissive_material(Color(0.25, 0.95, 1.0), 2.4)
	for y in [0.36, 0.66, 1.12]:
		var rail := _add_box(Vector3(0.09, 0.08, SPAN_Z * 2.0 - 0.10), Vector3(0.50, float(y), 0.0), _shock_material)
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-1.18, 1.18]:
		var bracket := _add_box(Vector3(0.08, 1.14, 0.08), Vector3(0.50, 0.57, float(z)), _shock_material)
		bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_top_cap(0.74, _steel_material)
	for z in [-CORNER_Z, CORNER_Z]:
		var crown := _add_torus(0.06, 0.16, Vector3(0.02, 1.26, float(z)), _wire_material)
		crown.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_shock_light = OmniLight3D.new()
	_shock_light.name = "ShockGlow"
	_shock_light.position = Vector3(0.90, 0.92, 0.0)
	_shock_light.light_color = Color(0.35, 0.95, 1.0)
	_shock_light.light_energy = 2.4
	_shock_light.omni_range = 6.5
	_shock_light.omni_attenuation = 1.4
	_shock_light.shadow_enabled = false
	_body.add_child(_shock_light)
	var rim := OmniLight3D.new()
	rim.name = "ShockRim"
	rim.position = Vector3(0.55, 1.10, -2.20)
	rim.light_color = Color(0.30, 0.90, 1.0)
	rim.light_energy = 1.2
	rim.omni_range = 4.0
	rim.shadow_enabled = false
	_body.add_child(rim)


func _add_top_cap(depth: float, material: Material) -> void:
	var height := get_cover_height()
	_add_box(
		Vector3(depth, TOP_CAP_DEPTH, SPAN_Z * 2.0 + 0.10),
		Vector3(0.0, height - TOP_CAP_DEPTH * 0.5, 0.0),
		material
	)


func _add_box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	_body.add_child(node)
	return node


func _add_sphere(radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	_body.add_child(node)
	return node


func _add_torus(inner: float, outer: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	_body.add_child(node)
	return node


func _build_pbr_sandbags() -> void:
	if not ResourceLoader.exists(MODEL_CEMENT_BAGS):
		return
	var packed := ResourceLoader.load(MODEL_CEMENT_BAGS)
	if not (packed is PackedScene):
		return
	for entry in [
		{"pos": Vector3(0.44, 0.0, -1.75), "yaw": 84.0},
		{"pos": Vector3(0.46, 0.0, 0.10), "yaw": 95.0},
		{"pos": Vector3(0.44, 0.0, 1.85), "yaw": 80.0},
	]:
		var inst := (packed as PackedScene).instantiate()
		if inst is Node3D:
			var n := inst as Node3D
			n.position = entry["pos"] as Vector3
			n.rotation_degrees = Vector3(0.0, float(entry["yaw"]), 0.0)
			_body.add_child(n)
		elif inst != null:
			inst.queue_free()


func _make_material(texture_path: String, uv_scale: Vector2, tint: Color, metallic: float,
		roughness: float, normal_path: String = "", rough_path: String = "") -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metallic
	material.roughness = roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not texture_path.is_empty():
		var texture := _load_texture(texture_path)
		if texture != null:
			material.albedo_texture = texture
			material.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	if not normal_path.is_empty():
		var norm := _load_texture(normal_path)
		if norm != null:
			material.normal_enabled = true
			material.normal_texture = norm
			material.normal_scale = 0.85
	if not rough_path.is_empty():
		var rough := _load_texture(rough_path)
		if rough != null:
			material.roughness_texture = rough
	return material


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.roughness = 0.35
	return material


func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var resource: Resource = ResourceLoader.load(path)
		if resource is Texture2D:
			return resource
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	if image.get_width() > 0 and image.get_height() > 0:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
