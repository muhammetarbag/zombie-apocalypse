class_name WtoCampHub
extends Control

## Wipe Them Out! Phase 2 - the between-wave Camp Hub (1920x1080).
##
## The camp is a live diorama plate (diorama_camp_hd.jpg) with three clickable
## hotspots that open the three station overlays:
##
##   RV            -> SURVIVORS  (Rex / Dax / Mia survivor notebook + service record)
##   Military Tent -> CRAFT      (weapon craft bench + attachment row)
##   Generator     -> UPGRADES   (17 node branching skill tree, Refund All)
##
## Everything is drawn inside a 1920x1080 design surface that is uniformly
## scaled to fit the window, so the grunge frames never overflow or reflow.
## The look is weathered iron plates, torn paper, crimson borders, a gold scrap
## counter and hand-drawn crimson pipes between the tree nodes.
##
## Signals and the public API mirror PrepWorkshop 1:1 so main.gd can swap the
## screens without touching the rest of the flow.

signal start_next_night()
signal start_loot_raid(zone_id: String)
signal return_to_title()

# ------------------------------------------------------------------- assets

const CAMP_BG_PATH := "res://assets/wto/diorama_camp_hd.jpg"
const FOG_SHADER_PATH := "res://assets/shaders/iso_fog.gdshader"
const SETTINGS_PANEL_PATH := "res://scripts/ui/settings_panel.gd"
const FLAG_TR_PATH := "res://assets/ui/flags/tr.png"
const FLAG_US_PATH := "res://assets/ui/flags/us.png"
const SCRAP_ICON_PATH := "res://assets/wto/icon_scrap.png"
const LANDMINE_ICON_PATH := "res://assets/wto/icon_landmine.png"
const SPIKES_ICON_PATH := "res://assets/wto/icon_spikes.png"
const SURVIVOR_SPRITE_PATHS: Dictionary = {
	"rex": "res://assets/wto/rex_pistol.png",
	"dax": "res://assets/wto/dax_smg.png",
	"mia": "res://assets/wto/mia_rifle.png",
}
const PORTRAIT_PATHS: Dictionary = {
	"rex": "res://assets/wto/portrait_rex.png",
	"dax": "res://assets/wto/portrait_dax.png",
	"mia": "res://assets/wto/portrait_mia.png",
}
const SURVIVOR_ORDER: Array[String] = ["rex", "dax", "mia"]
const SURVIVOR_ROLE_EN: Dictionary = {
	"rex": "Point man · 9mm pistol",
	"dax": "Breacher · Tactical SMG",
	"mia": "Overwatch · Marksman rifle",
}
const SURVIVOR_ROLE_TR: Dictionary = {
	"rex": "Öncü · 9mm tabanca",
	"dax": "Kırıcı · Taktik hafif makineli",
	"mia": "Gözetleme · Nişancı tüfeği",
}

# ------------------------------------------------------------------ layout

const DESIGN := Vector2(1920.0, 1080.0)
const PANEL_RECT := Rect2(26.0, 160.0, 1868.0, 760.0)
const TAB_WIDTH := 184.0
const TAB_HEIGHT := 52.0
const TAB_GAP := 10.0

## Camp hotspots, exactly as specified by the Phase 2 contract.
const HOTSPOT_RV := Rect2(840.0, 40.0, 580.0, 400.0)
const HOTSPOT_TENT := Rect2(450.0, 175.0, 420.0, 320.0)
const HOTSPOT_GENERATOR := Rect2(595.0, 535.0, 280.0, 220.0)
const HOTSPOT_SCAVENGE := Rect2(195.0, 315.0, 250.0, 275.0)
const HOTSPOT_PANELS: Array[String] = ["survivors", "craft", "upgrades", "scavenge"]
const PANEL_TABS: Array[String] = ["survivors", "craft", "upgrades", "achievements", "scavenge"]

## Survivor standing anchors on the vista (feet position) and label straps.
## Placed squarely on the open dirt courtyard well behind the wooden fence.
const SURVIVOR_REX := Vector2(935.0, 565.0)
const SURVIVOR_DAX := Vector2(1015.0, 505.0)
const SURVIVOR_MIA := Vector2(845.0, 520.0)
const SURVIVOR_SIZE := Vector2(104.0, 148.0)

const LABEL_RV := Rect2(1210.0, 380.0, 196.0, 52.0)
const LABEL_TENT := Rect2(472.0, 214.0, 196.0, 52.0)
const LABEL_GENERATOR := Rect2(604.0, 764.0, 232.0, 52.0)
const LABEL_SCAVENGE := Rect2(196.0, 600.0, 238.0, 52.0)

# ----------------------------------------------------------------- palette

const IRON_BLACK := Color(0.043, 0.041, 0.043, 0.985)
const IRON := Color(0.086, 0.082, 0.082, 0.985)
const IRON_LIGHT := Color(0.137, 0.129, 0.122, 0.985)
const IRON_EDGE := Color(0.243, 0.227, 0.212, 1.0)
const CRIMSON := Color(0.541, 0.114, 0.098, 1.0)
const CRIMSON_BRIGHT := Color(0.898, 0.235, 0.176, 1.0)
const GOLD := Color(0.960, 0.760, 0.337, 1.0)
const GOLD_DIM := Color(0.639, 0.514, 0.259, 1.0)
const BONE := Color(0.902, 0.875, 0.808, 1.0)
const BONE_DIM := Color(0.612, 0.592, 0.553, 1.0)
const STEEL := Color(0.451, 0.478, 0.510, 1.0)
const BLOOD := Color(0.549, 0.086, 0.067, 1.0)
const PAPER := Color(0.788, 0.749, 0.639, 1.0)
const INK := Color(0.129, 0.110, 0.090, 1.0)
const INK_DIM := Color(0.302, 0.278, 0.243, 1.0)
const GOOD := Color(0.475, 0.729, 0.400, 1.0)
const BAD := Color(0.831, 0.310, 0.259, 1.0)
const LOCKED_TINT := Color(0.55, 0.55, 0.58, 1.0)

# ------------------------------------------------------------------- state

var _panel: String = ""
var _survivor: String = "rex"
var _weapon: String = "pistol"
var _tree_node: String = "dmg_boost"
var _hover_index: int = -1
var _hover_glow: float = 0.0
var _elapsed: float = 0.0
var _rebuild_queued: bool = false

var _design: Control = null
var _camp_root: Control = null
var _overlay_host: Control = null
var _top_root: Control = null
var _bottom_root: Control = null
var _panel_root: Control = null
var _veil: ColorRect = null
var _camp_layer: CampLayer = null
var _survivor_nodes: Array[Dictionary] = []
var _tab_buttons: Dictionary = {}
var _flag_buttons: Dictionary = {}
var _scrap_value: Label = null
var _hp_value: Label = null
var _hp_meter: Meter = null
var _repair_button: Button = null
var _settings_panel: Control = null
var _textures: Dictionary = {}
var _toast_panel: Control = null
var _toast_label: Label = null
var _toast_timer: float = 0.0
var _tutorial_layer: CanvasLayer = null
var _tutorial_overlay: TutorialOverlay = null


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon = GameState.get_active_weapon_id()
	_build_shell()
	_build_panel()
	_fit_design()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	if not GameState.state_changed.is_connected(_on_state_changed):
		GameState.state_changed.connect(_on_state_changed)
	if not GameState.achievement_unlocked.is_connected(_on_achievement_unlocked):
		GameState.achievement_unlocked.connect(_on_achievement_unlocked)
	set_process(true)
	if not GameState.tutorial_camp_done:
		call_deferred("open_camp_tutorial", false)
	elif GameState.has_pending_dilemma():
		call_deferred("open_morning_dilemma")


func open_morning_dilemma() -> void:
	if _overlay_host == null or not is_instance_valid(_overlay_host):
		return
	if _overlay_host.find_child("CampDilemmaOverlay", true, false) != null:
		return
	var card_data: Dictionary = CampDilemmas.get_dilemma_for_day(GameState.day, GameState.dilemma_seen_ids)
	if card_data.is_empty():
		return
	var ov := CampDilemmaOverlay.new()
	ov.name = "CampDilemmaOverlay"
	_overlay_host.add_child(ov)
	ov.setup(card_data)
	ov.resolved.connect(func(_res: Dictionary) -> void:
		if is_instance_valid(ov):
			ov.queue_free()
		_rebuild()
	)


func _exit_tree() -> void:
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)
	if GameState.state_changed.is_connected(_on_state_changed):
		GameState.state_changed.disconnect(_on_state_changed)
	if GameState.achievement_unlocked.is_connected(_on_achievement_unlocked):
		GameState.achievement_unlocked.disconnect(_on_achievement_unlocked)
	if resized.is_connected(_on_resized):
		resized.disconnect(_on_resized)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	_elapsed += delta
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_panel != null and is_instance_valid(_toast_panel):
			_toast_panel.visible = _toast_timer > 0.0
			_toast_panel.modulate.a = clampf(_toast_timer / 0.5, 0.0, 1.0)
	var target: float = 1.0 if _hover_index >= 0 else 0.0
	_hover_glow = move_toward(_hover_glow, target, delta * 6.0)
	if _camp_layer != null and is_instance_valid(_camp_layer):
		_camp_layer.hover_glow = _hover_glow
		if _hover_glow > 0.001 and _hover_glow < 0.999:
			_camp_layer.queue_redraw()
	for entry in _survivor_nodes:
		var raw_node: Variant = entry.get("node", null)
		if not (raw_node is TextureRect):
			continue
		var sprite: TextureRect = raw_node
		if not is_instance_valid(sprite):
			continue
		var base_y: float = float(entry.get("base_y", 0.0))
		var phase: float = float(entry.get("phase", 0.0))
		sprite.position.y = base_y + sin(_elapsed * 1.7 + phase) * 1.8


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _panel.is_empty():
		open_panel("")
		accept_event()


# --------------------------------------------------------------- public API

## Opens one of the station overlays. `""` returns to the camp vista.
func open_panel(panel_name: String) -> void:
	var normalized: String = panel_name.strip_edges().to_lower()
	if normalized != "" and not PANEL_TABS.has(normalized):
		return
	if normalized == _panel:
		return
	_panel = normalized
	_hover_index = -1
	_play_click()
	_rebuild()


func get_active_panel() -> String:
	return _panel


func select_survivor(survivor_id: String) -> void:
	var key: String = survivor_id.strip_edges().to_lower()
	if not SURVIVOR_ORDER.has(key):
		return
	_survivor = key
	_panel = "survivors"
	_rebuild()


func select_weapon(weapon_id: String) -> void:
	if not GameData.WEAPONS.has(weapon_id):
		return
	_weapon = weapon_id
	_rebuild()


# ------------------------------------------------------------------ signals

func _on_language_changed(_lang: String) -> void:
	_rebuild()


func _on_state_changed() -> void:
	_rebuild()


func _on_resized() -> void:
	_fit_design()


func _rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_run_rebuild")


func _run_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	_build_shell()
	_build_panel()
	_fit_design()


func _fit_design() -> void:
	if _design == null or not is_instance_valid(_design):
		return
	var area: Vector2 = size
	if area.x < 4.0 or area.y < 4.0:
		area = DESIGN
	var factor: float = minf(area.x / DESIGN.x, area.y / DESIGN.y)
	if factor <= 0.0:
		factor = 1.0
	_design.scale = Vector2(factor, factor)
	_design.position = Vector2((area.x - DESIGN.x * factor) * 0.5,
		(area.y - DESIGN.y * factor) * 0.5)


# -------------------------------------------------------------------- shell

func _build_shell() -> void:
	if _design == null or not is_instance_valid(_design):
		_design = Control.new()
		_design.name = "DesignSurface"
		_design.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_design.size = DESIGN
		_design.pivot_offset = Vector2.ZERO
		add_child(_design)
	_release_children(_design)
	_camp_root = null
	_overlay_host = null
	_top_root = null
	_bottom_root = null
	_panel_root = null
	_veil = null
	_camp_layer = null
	_survivor_nodes.clear()
	_tab_buttons.clear()
	_flag_buttons.clear()
	_build_camp()
	_overlay_host = _stage_control("OverlayHost")
	_overlay_host.z_index = 20
	_build_top_bar()
	_top_root.z_index = 30
	_build_bottom_bar()
	_bottom_root.z_index = 30
	_build_toast_overlay()
	_toast_panel.z_index = 40


func _build_toast_overlay() -> void:
	_toast_panel = Control.new()
	_toast_panel.name = "AchievementToast"
	_toast_panel.position = Vector2(610.0, 114.0)
	_toast_panel.size = Vector2(700.0, 44.0)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = _toast_timer > 0.0
	_design.add_child(_toast_panel)
	var plate := Plate.new()
	plate.position = Vector2.ZERO
	plate.size = _toast_panel.size
	plate.fill = Color(0.16, 0.12, 0.04, 0.96)
	plate.edge = GOLD
	plate.edge_width = 2.5
	plate.seeds = 409
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(plate)
	var prev_text := _toast_label.text if (_toast_label != null and is_instance_valid(_toast_label)) else ""
	_toast_label = _label(_toast_panel, Rect2(14.0, 8.0, 672.0, 28.0), prev_text, 14, GOLD)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_panel() -> void:
	if _overlay_host == null or not is_instance_valid(_overlay_host):
		return
	_release_children(_overlay_host)
	_panel_root = null
	_veil = null
	if _panel.is_empty():
		return
	_veil = ColorRect.new()
	_veil.name = "CampVeil"
	_veil.color = Color(0.02, 0.018, 0.016, 0.62)
	_veil.position = Vector2.ZERO
	_veil.size = DESIGN
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_host.add_child(_veil)

	_panel_root = Control.new()
	_panel_root.name = "Panel_" + _panel
	_panel_root.position = PANEL_RECT.position
	_panel_root.size = PANEL_RECT.size
	_panel_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_host.add_child(_panel_root)
	match _panel:
		"survivors":
			_build_survivor_panel()
		"craft":
			_build_craft_panel()
		"upgrades":
			_build_upgrade_panel()
		"achievements":
			_build_achievements_panel()
		"scavenge":
			_build_scavenge_panel()
		_:
			pass


func _build_camp() -> void:
	_camp_root = _stage_control("CampVista")
	_build_camp_backdrop(_camp_root)
	var shadows: CampLayer = CampLayer.new()
	shadows.name = "CampShadows"
	shadows.layer_mode = CampLayer.LAYER_SHADOWS
	shadows.size = DESIGN
	shadows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadows.shadow_points = _survivor_shadow_points()
	_camp_root.add_child(shadows)
	_build_survivors(_camp_root)

	_camp_layer = CampLayer.new()
	_camp_layer.name = "CampDecor"
	_camp_layer.layer_mode = CampLayer.LAYER_FENCE
	_camp_layer.size = DESIGN
	_camp_layer.hotspots = [HOTSPOT_RV, HOTSPOT_TENT, HOTSPOT_GENERATOR, HOTSPOT_SCAVENGE]
	_camp_layer.straps = [LABEL_RV, LABEL_TENT, LABEL_GENERATOR, LABEL_SCAVENGE]
	_camp_layer.hover_index = _hover_index
	_camp_layer.hover_glow = _hover_glow
	_camp_layer.hotspot_chosen.connect(_on_hotspot_chosen)
	_camp_layer.hotspot_hovered.connect(_on_hotspot_hovered)
	_camp_root.add_child(_camp_layer)

	_build_camp_labels(_camp_root)
	_build_radio_banner(_camp_root)


func _build_radio_banner(parent: Control) -> void:
	var disp: Dictionary = GameData.get_radio_dispatch(GameState.day, GameState.endless_mode)
	var urgent: bool = bool(disp.get("urgent", false))
	var days_left: int = int(disp.get("days_left", 0))
	var banner := Panel.new()
	banner.name = "RadioDispatchBanner"
	banner.position = Vector2(390.0, 88.0)
	banner.size = Vector2(1140.0, 56.0)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", _style(
		Color(0.11, 0.05, 0.05, 0.90) if urgent else Color(0.05, 0.06, 0.06, 0.88),
		CRIMSON_BRIGHT if urgent else Color(0.36, 0.72, 0.44, 0.82), 4, 1))
	parent.add_child(banner)

	var freq_col: Color = CRIMSON_BRIGHT if urgent else Color(0.46, 0.92, 0.54)
	var countdown_txt: String = Loc.t("radio.countdown_final") if (not GameState.endless_mode and days_left <= 0) \
		else (Loc.t("radio.countdown_endless") if GameState.endless_mode else Loc.t("radio.countdown_days", [days_left]))
	var head := _label(banner, Rect2(16.0, 4.0, 1108.0, 18.0),
		"● 142.8 MHz  ·  %s  ·  %s" % [Loc.t(String(disp.get("sender_key", "radio.sender.watch"))), countdown_txt],
		11, freq_col)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var body := _label(banner, Rect2(16.0, 24.0, 1108.0, 26.0),
		Loc.t(String(disp.get("msg_key", "radio.day.1"))), 13, BONE)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_camp_backdrop(parent: Control) -> void:
	var backdrop := TextureRect.new()
	backdrop.name = "CampPlate"
	backdrop.texture = _texture(CAMP_BG_PATH)
	backdrop.position = Vector2.ZERO
	backdrop.size = DESIGN
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(backdrop)

	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 1.0))
	var fog := TextureRect.new()
	fog.name = "IsoFog"
	fog.texture = ImageTexture.create_from_image(image)
	fog.position = Vector2(-40.0, -40.0)
	fog.size = DESIGN + Vector2(80.0, 80.0)
	fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fog.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: ShaderMaterial = _fog_material()
	if material != null:
		fog.material = material
	parent.add_child(fog)

	var edge: CampLayer = CampLayer.new()
	edge.name = "CampEdge"
	edge.layer_mode = CampLayer.LAYER_EDGE
	edge.size = DESIGN
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(edge)


func _fog_material() -> ShaderMaterial:
	if not ResourceLoader.exists(FOG_SHADER_PATH):
		return null
	var resource: Resource = load(FOG_SHADER_PATH)
	if not (resource is Shader):
		return null
	var material := ShaderMaterial.new()
	material.shader = resource as Shader
	material.set_shader_parameter("fog_amount", 0.62)
	material.set_shader_parameter("fog_color", Color(0.035, 0.040, 0.055, 1.0))
	return material


func _build_survivors(parent: Control) -> void:
	var anchors: Dictionary = {
		"rex": SURVIVOR_REX,
		"dax": SURVIVOR_DAX,
		"mia": SURVIVOR_MIA,
	}
	var phases: Dictionary = {"rex": 0.0, "dax": 1.7, "mia": 3.1}
	for survivor_id in SURVIVOR_ORDER:
		if not GameState.has_survivor(survivor_id):
			continue
		var anchor: Vector2 = anchors.get(survivor_id, SURVIVOR_REX)
		var holder := Control.new()
		holder.name = "Survivor_" + survivor_id
		holder.position = Vector2(anchor.x - SURVIVOR_SIZE.x * 0.5,
			anchor.y - SURVIVOR_SIZE.y)
		holder.size = SURVIVOR_SIZE
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(holder)

		var rig := WtoSurvivor.new()
		rig.name = "CampRig_" + survivor_id
		rig.position = Vector2(SURVIVOR_SIZE.x * 0.5, SURVIVOR_SIZE.y)
		rig.modulate = Color(0.94, 0.92, 0.88, 1.0)
		holder.add_child(rig)
		if survivor_id == "rex":
			rig.setup_player()
			rig.position = Vector2(SURVIVOR_SIZE.x * 0.5, SURVIVOR_SIZE.y)
		else:
			var wpn_id: String = GameState.get_ally_weapon(survivor_id)
			rig.setup_ally(0 if survivor_id == "dax" else 1, survivor_id.capitalize(), wpn_id)
			rig.position = Vector2(SURVIVOR_SIZE.x * 0.5, SURVIVOR_SIZE.y)
		rig.input_enabled = false
		rig.auto_aim = false
		rig.set_aim_pos(rig.global_position + Vector2(260.0, 75.0))
		_survivor_nodes.append({
			"node": holder,
			"base_y": holder.position.y,
			"phase": float(phases.get(survivor_id, 0.0)),
		})


func _survivor_shadow_points() -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	if GameState.has_survivor("rex"):
		points.append({"pos": SURVIVOR_REX, "width": 64.0})
	if GameState.has_survivor("dax"):
		points.append({"pos": SURVIVOR_DAX, "width": 60.0})
	if GameState.has_survivor("mia"):
		points.append({"pos": SURVIVOR_MIA, "width": 58.0})
	return points


func _build_camp_labels(parent: Control) -> void:
	var specs: Array[Dictionary] = [
		{
			"rect": LABEL_RV,
			"caption": "RV",
			"title": _loc("camp.hotspot_survivors", "SURVIVORS", "HAYATTA KALANLAR"),
		},
		{
			"rect": LABEL_TENT,
			"caption": _loc("camp.caption_tent", "TENT", "ÇADIR"),
			"title": _loc("camp.tab_craft", "CRAFT", "ÜRETİM"),
		},
		{
			"rect": LABEL_GENERATOR,
			"caption": _loc("camp.caption_generator", "GENERATOR", "JENERATÖR"),
			"title": _loc("camp.tab_upgrades", "UPGRADES", "YÜKSELTMELER"),
		},
		{
			"rect": LABEL_SCAVENGE,
			"caption": "%s · %s" % [
				_loc("camp.caption_scavenge", "SUPPLY RUN", "İKMAL ÇADIRI"),
				("READY" if Loc.language == "en" else "HAZIR") if GameState.can_scavenge_today() else ("DONE" if Loc.language == "en" else "TAMAM")
			],
			"title": _loc("camp.tab_scavenge", "SCAVENGE", "YAĞMA / KEŞİF"),
		},
	]
	for spec in specs:
		var rect: Rect2 = spec.get("rect", Rect2())
		var caption := _label(parent, Rect2(rect.position.x + 14.0, rect.position.y + 8.0,
			rect.size.x - 28.0, 16.0), String(spec.get("caption", "")), 9, GOLD_DIM)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var title := _label(parent, Rect2(rect.position.x + 14.0, rect.position.y + 22.0,
			rect.size.x - 28.0, 24.0), String(spec.get("title", "")), 16, BONE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.9))
		title.add_theme_constant_override("outline_size", 6)


# ----------------------------------------------------------------- top bar

func _build_top_bar() -> void:
	_top_root = _stage_control("TopBar")
	var strip := Panel.new()
	strip.name = "TopStrip"
	strip.position = Vector2.ZERO
	strip.size = Vector2(DESIGN.x, 112.0)
	strip.add_theme_stylebox_override("panel", _strip_style())
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_root.add_child(strip)

	_build_scrap_plate(_top_root)
	_build_barricade_plate(_top_root)
	_build_tabs(_top_root)
	_build_top_right(_top_root)


func _build_scrap_plate(parent: Control) -> void:
	_plate(parent, Rect2(26.0, 18.0, 380.0, 66.0), 11)
	var icon_rect := TextureRect.new()
	icon_rect.name = "ScrapIcon"
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.position = Vector2(40.0, 32.0)
	icon_rect.size = Vector2(38.0, 38.0)
	icon_rect.texture = _texture(SCRAP_ICON_PATH)
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon_rect)
	if icon_rect.texture == null:
		var glyph: GearGlyph = GearGlyph.new()
		glyph.position = icon_rect.position
		glyph.size = icon_rect.size
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(glyph)
	var caption := _label(parent, Rect2(88.0, 26.0, 280.0, 16.0),
		_loc("camp.scrap_gear", "SCRAP GEAR", "HURDA DONANIM"), 10, BONE_DIM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_scrap_value = _label(parent, Rect2(88.0, 40.0, 220.0, 38.0),
		_format_int(GameState.scrap), 30, GOLD)
	_scrap_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_scrap_value.add_theme_color_override("font_outline_color", Color(0.18, 0.10, 0.02, 1.0))
	_scrap_value.add_theme_constant_override("outline_size", 4)


func _build_barricade_plate(parent: Control) -> void:
	_plate(parent, Rect2(26.0, 92.0, 586.0, 62.0), 17)
	var caption := _label(parent, Rect2(40.0, 100.0, 96.0, 16.0),
		_loc("hud.barricade", "BARRICADE", "BARİKAT"), 10, BONE_DIM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tier_data: Dictionary = GameState.get_barricade_tier_data()
	var tier_name: String = _loc(String(tier_data.get("name_key", "")),
		String(tier_data.get("name", "Barricade")), String(tier_data.get("name", "Barricade")))
	var tier := _label(parent, Rect2(138.0, 100.0, 152.0, 16.0), tier_name.to_upper(), 10,
		GOLD_DIM)
	tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var maximum: float = maxf(1.0, GameState.barricade_max_hp)
	var ratio: float = clampf(GameState.barricade_hp / maximum, 0.0, 1.0)
	_hp_meter = Meter.new()
	_hp_meter.name = "BarricadeMeter"
	_hp_meter.position = Vector2(40.0, 124.0)
	_hp_meter.size = Vector2(236.0, 12.0)
	_hp_meter.ratio = ratio
	_hp_meter.fill = _hp_color(ratio)
	_hp_meter.back = Color(0.09, 0.08, 0.07, 1.0)
	_hp_meter.edge = IRON_EDGE
	_hp_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_hp_meter)

	_hp_value = _label(parent, Rect2(40.0, 138.0, 236.0, 14.0),
		"%d / %d" % [int(round(GameState.barricade_hp)), int(round(maximum))], 10, BONE_DIM)
	_hp_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var missing: float = maxf(0.0, GameState.barricade_max_hp - GameState.barricade_hp)
	var cost: int = GameState.get_repair_cost(missing)
	var repair_text: String = _loc("camp.repair", "REPAIR", "TAMİR")
	if missing <= 0.5:
		repair_text = _loc("camp.repair_full", "FULL", "TAM")
	else:
		repair_text = "%s %d" % [repair_text, cost]
	_repair_button = _button(parent, Rect2(288.0, 106.0, 134.0, 34.0), repair_text, "crimson",
		_on_repair_pressed, 11)
	_repair_button.disabled = missing <= 0.5 or GameState.scrap < cost

	# Barricade Tier Fortification button (Wood -> Steel -> Barbed Wire -> Shock Bunker)
	var next_tier: int = int(GameState.barricade_tier) + 1
	var fortify_text: String = _loc("camp.barricade_max", "MAX TIER", "SON SEVİYE")
	var fortify_enabled: bool = false
	if next_tier < GameData.BARRICADE_TIERS.size():
		var next_data: Dictionary = GameData.BARRICADE_TIERS[next_tier]
		var up_cost: int = int(next_data.get("upgrade_cost", 0))
		fortify_text = Loc.t("camp.barricade_upgrade", [up_cost])
		fortify_enabled = GameState.scrap >= up_cost
	var fortify_button := _button(parent, Rect2(430.0, 106.0, 168.0, 34.0), fortify_text,
		"gold" if fortify_enabled else "iron", _on_fortify_barricade_pressed, 11)
	fortify_button.name = "FortifyBarricadeButton"
	fortify_button.disabled = not fortify_enabled


func _build_tabs(parent: Control) -> void:
	# Buildings on the camp diorama already carry diegetic labels for
	# Survivors (RV), Craft (Tent), and Upgrades (Generator), so we avoid
	# repeating them in the top bar. Show a clean Back-to-Camp button only
	# when an overlay menu is open, plus the Achievements tab (no building).
	if not _panel.is_empty():
		var back_btn := _button(parent, Rect2(810.0, 28.0, 240.0, TAB_HEIGHT),
			_loc("camp.back_to_camp", "< BACK TO CAMP", "< KAMPA DÖN"), "crimson",
			_on_back_pressed, 14)
		back_btn.name = "TopBackButton"

	var unclaimed: int = GameState.get_unclaimed_achievement_count()
	var ach_count: String = "%s %d/%d" % [
		Loc.t("ach.tab"), GameState.unlocked_achievements.size(), GameData.ACHIEVEMENT_ORDER.size()
	]
	var ach_w: float = 208.0
	var ach_x: float = 1236.0
	var active: bool = _panel == "achievements"
	var kind: String = "tab_active" if active else ("gold" if unclaimed > 0 else "tab")
	var button := _button(parent, Rect2(ach_x, 28.0, ach_w, TAB_HEIGHT),
		ach_count, kind, _on_tab_pressed.bind("achievements"), 13)
	button.name = "Tab_achievements"
	_tab_buttons["achievements"] = button

	if unclaimed > 0:
		var pill := Label.new()
		pill.name = "AchNotifBadge"
		pill.text = str(unclaimed)
		pill.position = Vector2(ach_x + ach_w - 22.0, 15.0)
		pill.size = Vector2(30.0, 26.0)
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_theme_font_size_override("font_size", 14)
		pill.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
		var pill_style := StyleBoxFlat.new()
		pill_style.bg_color = Color(0.84, 0.14, 0.11, 1.0)
		pill_style.border_color = GOLD
		pill_style.set_border_width_all(2)
		pill_style.set_corner_radius_all(12)
		pill.add_theme_stylebox_override("normal", pill_style)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(pill)


func _build_top_right(parent: Control) -> void:
	var guide_button := _button(parent, Rect2(1106.0, 30.0, 118.0, 44.0),
		"? " + Loc.t("tut.guide_btn"), "iron", open_camp_tutorial.bind(true), 12)
	guide_button.name = "GuideButton"
	var settings_button := _button(parent, Rect2(1456.0, 30.0, 140.0, 44.0),
		_loc("menu.settings", "Settings", "Ayarlar"), "iron", _open_settings, 12)
	settings_button.name = "SettingsButton"
	var menu_button := _button(parent, Rect2(1606.0, 30.0, 140.0, 44.0),
		_loc("pause.main_menu", "Main Menu", "Ana Menü"), "iron", _on_main_menu_pressed, 12)
	menu_button.name = "MainMenuButton"
	_add_flag_button(parent, "tr", FLAG_TR_PATH, Rect2(1786.0, 32.0, 54.0, 40.0))
	_add_flag_button(parent, "en", FLAG_US_PATH, Rect2(1846.0, 32.0, 54.0, 40.0))


func _add_flag_button(parent: Control, lang: String, path: String, rect: Rect2) -> void:
	var active: bool = Loc.language == lang
	var button := Button.new()
	button.name = "Flag_" + lang
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.clip_contents = true
	button.add_theme_stylebox_override("normal", _style(Color(0.10, 0.09, 0.08, 0.98),
		CRIMSON_BRIGHT if active else IRON_EDGE, 3, 2 if active else 1))
	button.add_theme_stylebox_override("hover", _style(Color(0.16, 0.13, 0.10, 0.98),
		CRIMSON_BRIGHT if active else GOLD_DIM, 3, 2))
	button.add_theme_stylebox_override("pressed", _style(Color(0.06, 0.05, 0.04, 0.98),
		GOLD, 3, 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	button.pressed.connect(_on_flag_pressed.bind(lang))
	parent.add_child(button)
	_flag_buttons[lang] = button

	var flag := TextureRect.new()
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.stretch_mode = TextureRect.STRETCH_SCALE
	flag.texture = _texture(path)
	flag.position = Vector2(4.0, 4.0)
	flag.size = rect.size - Vector2(8.0, 8.0)
	flag.custom_minimum_size = rect.size - Vector2(8.0, 8.0)
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.62, 0.60, 0.58, 1.0)
	button.add_child(flag)


func _build_bottom_bar() -> void:
	_bottom_root = _stage_control("BottomBar")
	var wave: Dictionary = GameData.get_wave_config(GameState.day)
	var hostiles: int = int(wave.get("total_count", 0))
	var night_ev: Dictionary = wave.get("night_event", {}) as Dictionary
	var stamp_txt: String = _night_stamp_text(hostiles)
	var stamp_col: Color = GOLD_DIM
	if not night_ev.is_empty():
		stamp_txt = "%s  ·  %s: %s (%s)" % [
			stamp_txt,
			Loc.t("event.warning_prefix"),
			Loc.t(String(night_ev.get("name_key", ""))),
			Loc.t(String(night_ev.get("desc_key", ""))),
		]
		stamp_col = CRIMSON_BRIGHT
		var warn_bg := Panel.new()
		warn_bg.name = "NightEventBanner"
		warn_bg.position = Vector2(560.0, 922.0)
		warn_bg.size = Vector2(800.0, 26.0)
		warn_bg.add_theme_stylebox_override("panel", _style(Color(0.22, 0.04, 0.04, 0.92), CRIMSON_BRIGHT, 4, 1))
		warn_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bottom_root.add_child(warn_bg)
	var status := _label(_bottom_root, Rect2(560.0, 926.0, 800.0, 22.0),
		stamp_txt, 11, stamp_col)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var start := _button(_bottom_root, Rect2(740.0, 954.0, 440.0, 88.0),
		_loc("camp.start", "START", "BAŞLA"), "start", _on_start_pressed, 36)
	start.name = "StartButton"

	# Left plate: Biome / Zone selector + active Difficulty badge
	_plate(_bottom_root, Rect2(26.0, 954.0, 678.0, 88.0), 71)
	var zone_cap := _label(_bottom_root, Rect2(40.0, 962.0, 440.0, 16.0),
		Loc.t("biome.label"), 10, GOLD_DIM)
	zone_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var active_biome_id: String = GameState.get_active_biome_id()
	var active_biome_data: Dictionary = GameData.BIOMES.get(active_biome_id, {})
	var biome_name: String = Loc.t(String(active_biome_data.get("name_key", "biome.camp.name")))
	var biome_btn_text: String = "%s (%s)" % [Loc.t("biome.auto"), biome_name] \
		if GameState.selected_biome == "auto" else biome_name
	var biome_btn := _button(_bottom_root, Rect2(38.0, 982.0, 444.0, 48.0),
		biome_btn_text.to_upper(), "iron", _on_cycle_biome_pressed, 13)
	biome_btn.name = "BiomeCycleButton"

	var diff_cap := _label(_bottom_root, Rect2(494.0, 962.0, 198.0, 16.0),
		Loc.t("diff.label"), 10, GOLD_DIM)
	diff_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var diff_data: Dictionary = GameState.get_difficulty_data()
	var diff_color: Color = GOOD if GameState.difficulty == "normal" \
		else (GOLD if GameState.difficulty == "hard" else CRIMSON_BRIGHT)
	var diff_lbl := _label(_bottom_root, Rect2(494.0, 986.0, 198.0, 40.0),
		Loc.t(String(diff_data.get("name_key", "diff.normal.name"))).to_upper(), 16, diff_color)
	diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Right plate: Tactical Supplies (Landmine, Spike Strip, Frag Grenade, Molotov)
	_plate(_bottom_root, Rect2(1216.0, 954.0, 678.0, 88.0), 83)
	var trap_cap := _label(_bottom_root, Rect2(1230.0, 962.0, 650.0, 16.0),
		Loc.t("trap.title"), 10, GOLD_DIM)
	trap_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_build_trap_button(_bottom_root, Rect2(1226.0, 982.0, 160.0, 48.0), "landmine", LANDMINE_ICON_PATH)
	_build_trap_button(_bottom_root, Rect2(1392.0, 982.0, 160.0, 48.0), "spike_strip", SPIKES_ICON_PATH)
	_build_throwable_button(_bottom_root, Rect2(1558.0, 982.0, 160.0, 48.0), "grenade")
	_build_throwable_button(_bottom_root, Rect2(1724.0, 982.0, 160.0, 48.0), "molotov")


func _build_trap_button(parent: Control, rect: Rect2, trap_id: String, icon_path: String) -> void:
	var info: Dictionary = GameData.TRAPS.get(trap_id, {})
	var owned: int = GameState.get_trap_count(trap_id)
	var max_owned: int = int(info.get("max_owned", 3))
	var cost: int = int(info.get("cost", 25))
	var can_buy: bool = owned < max_owned and GameState.scrap >= cost
	var short_key: String = "trap.%s.short" % trap_id
	var trap_name: String = Loc.t(short_key)
	var label_text: String = "     %s %d/%d · %d" % [trap_name, owned, max_owned, cost] \
		if owned < max_owned else "     %s %d/%d" % [trap_name, owned, max_owned]
	var btn := _button(parent, rect, label_text, "gold" if can_buy else "iron",
		_on_buy_trap_pressed.bind(trap_id), 10)
	btn.name = "Trap_" + trap_id
	btn.disabled = not can_buy
	_icon(btn, Rect2(6.0, 11.0, 24.0, 24.0), icon_path)


func _build_throwable_button(parent: Control, rect: Rect2, kind: String) -> void:
	var info: Dictionary = GameData.THROWABLES.get(kind, {})
	var owned: int = GameState.get_throwable_count(kind)
	var max_owned: int = int(info.get("max_owned", 5))
	var cost: int = int(info.get("cost", 20))
	var can_buy: bool = owned < max_owned and GameState.scrap >= cost
	var key_lbl: String = String(info.get("key_label", "G"))
	var short_name: String = Loc.t(String(info.get("short_key", kind)))
	var label_text: String = "[%s] %s %d/%d · %d" % [key_lbl, short_name, owned, max_owned, cost] \
		if owned < max_owned else "[%s] %s %d/%d" % [key_lbl, short_name, owned, max_owned]
	var btn := _button(parent, rect, label_text, "gold" if can_buy else "iron",
		_on_buy_throwable_pressed.bind(kind), 10)
	btn.name = "Throwable_" + kind
	btn.disabled = not can_buy


func _night_stamp_text(hostiles: int) -> String:
	var stamp: String = _loc("camp.night_stamp", "NIGHT", "GECE")
	return "%s %d  ·  %d %s" % [stamp, GameState.day, hostiles,
		_loc("camp.hostiles", "HOSTILES INCOMING", "DÜŞMAN GELİYOR")]

# ------------------------------------------------------------ survivor panel

func _build_survivor_panel() -> void:
	_build_panel_header("camp.title_survivors", "SURVIVOR NOTEBOOK", "SURVIVOR DEFTERİ")
	_build_survivor_tabs()
	_build_weapon_list()
	_build_inventory()
	_build_service_record()
	_place_close_button()


func _build_survivor_tabs() -> void:
	for index in SURVIVOR_ORDER.size():
		var survivor_id: String = SURVIVOR_ORDER[index]
		var unlocked: bool = GameState.has_survivor(survivor_id)
		var rect := Rect2(560.0 + float(index) * 170.0, 8.0, 160.0, 40.0)
		var active: bool = _survivor == survivor_id
		var button := _button(_panel_root, rect, survivor_id.to_upper(),
			"tab_active" if active else "tab", _on_survivor_tab.bind(survivor_id), 14)
		button.name = "SurvivorTab_" + survivor_id
		if not unlocked:
			button.add_theme_color_override("font_color", LOCKED_TINT)
			var padlock: Padlock = Padlock.new()
			padlock.position = Vector2(rect.size.x - 26.0, 12.0)
			padlock.size = Vector2(13.0, 16.0)
			padlock.tint = LOCKED_TINT
			padlock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(padlock)


func _build_weapon_list() -> void:
	var caption := _label(_panel_root, Rect2(24.0, 72.0, 396.0, 18.0),
		_loc("camp.weapons_attachments", "WEAPONS & ATTACHMENTS", "SİLAHLAR VE EKLENTİLER"),
		10, GOLD_DIM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for index in GameData.WEAPON_ORDER.size():
		var weapon_id: String = String(GameData.WEAPON_ORDER[index])
		var data: Dictionary = GameData.WEAPONS.get(weapon_id, {})
		var owned: bool = GameState.unlocked_weapons.has(weapon_id)
		var equipped_slot: int = _equipped_slot(weapon_id)
		var row_rect := Rect2(24.0, 92.0 + float(index) * 43.0, 396.0, 40.0)
		var row := _row_button(row_rect, weapon_id == _weapon)
		row.pressed.connect(_on_weapon_row_pressed.bind(weapon_id))
		_icon(row, Rect2(8.0, 5.0, 52.0, 30.0), String(data.get("icon_path", "")))
		var name_text: String = _weapon_name(weapon_id)
		var name_label := _label(row, Rect2(68.0, 3.0, 218.0, 18.0), name_text.to_upper(), 12,
			BONE if owned else LOCKED_TINT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var status_text: String = ""
		if not owned:
			status_text = "%s %d" % [_loc("camp.unlock_day", "UNLOCKS DAY",
				"AÇILIŞ GÜNÜ"), int(data.get("unlock_day", 1))]
		elif equipped_slot >= 0:
			status_text = "%s %d" % [_loc("camp.slot", "SLOT", "YUVA"), equipped_slot + 1]
		else:
			status_text = "%s %d" % ["LVL", GameState.get_weapon_level(weapon_id)]
		var status := _label(row, Rect2(68.0, 20.0, 218.0, 16.0), status_text, 9,
			GOLD_DIM if equipped_slot >= 0 else BONE_DIM)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var flag_text: String = ""
		if not owned:
			flag_text = _format_int(int(data.get("unlock_cost", 0)))
		elif equipped_slot >= 0:
			flag_text = _loc("workshop.equipped", "EQUIPPED", "KUŞANILDI").to_upper()
		var flag_label := _label(row, Rect2(292.0, 10.0, 96.0, 20.0), flag_text, 10,
			GOLD if equipped_slot >= 0 else GOLD_DIM)
		flag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var attach_caption := _label(_panel_root, Rect2(24.0, 440.0, 396.0, 18.0),
		_loc("workshop.attachments", "ATTACHMENTS", "EKLENTİLER").to_upper(), 10, GOLD_DIM)
	attach_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var compat_atts: Array[String] = GameData.get_compatible_attachments(_weapon)
	for index in compat_atts.size():
		var att_id: String = compat_atts[index]
		var att: Dictionary = GameData.ATTACHMENTS.get(att_id, {})
		var installed: bool = GameState.has_attachment(_weapon, att_id)
		var row_rect := Rect2(24.0, 464.0 + float(index) * 50.0, 396.0, 46.0)
		var row := _row_button(row_rect, installed)
		row.pressed.connect(_on_attachment_row_pressed.bind(att_id))
		_icon(row, Rect2(8.0, 6.0, 44.0, 34.0), String(att.get("icon_path", "")))
		var att_name: String = _attachment_name(att_id)
		var name_label := _label(row, Rect2(60.0, 4.0, 190.0, 18.0), att_name.to_upper(), 11,
			BONE if installed else LOCKED_TINT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var positive: String = ""
		var negative: String = ""
		var deltas: Array = att.get("stat_deltas", [])
		for raw_delta in deltas:
			if not (raw_delta is Dictionary):
				continue
			var delta: Dictionary = raw_delta
			var chunk: String = "%s %s" % [String(delta.get("value_text", "")),
				_stat_short(String(delta.get("stat", "")))]
			if bool(delta.get("positive", true)):
				positive = chunk if positive.is_empty() else positive + "  " + chunk
			else:
				negative = chunk if negative.is_empty() else negative + "  " + chunk
		var pos_label := _label(row, Rect2(60.0, 22.0, 130.0, 16.0), positive, 9, GOOD)
		pos_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var neg_label := _label(row, Rect2(196.0, 22.0, 96.0, 16.0), negative, 9, BAD)
		neg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var status_text: String = _loc("workshop.installed", "INSTALLED", "TAKILI").to_upper()
		if not installed:
			status_text = "%s %d" % [_loc("workshop.buy", "BUY", "SATIN AL").to_upper(),
				int(att.get("cost", 0))]
		var status := _label(row, Rect2(300.0, 12.0, 92.0, 22.0), status_text, 10,
			GOLD if installed else GOLD_DIM)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_inventory() -> void:
	var data: Dictionary = GameData.WEAPONS.get(_weapon, {})
	var stats: Dictionary = GameState.get_weapon_stats(_weapon)
	_plate(_panel_root, Rect2(456.0, 72.0, 820.0, 274.0), 23)
	var render := TextureRect.new()
	render.name = "WeaponRender"
	render.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	render.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	render.texture = _texture(String(data.get("icon_path", "")))
	render.position = Vector2(474.0, 88.0)
	render.size = Vector2(784.0, 242.0)
	render.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(render)

	var att_preview := WeaponAttachPreview.new()
	att_preview.name = "WeaponAttachPreview"
	att_preview.position = render.position
	att_preview.size = render.size
	att_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	att_preview.configure(_weapon, true)
	_panel_root.add_child(att_preview)

	var title := _label(_panel_root, Rect2(456.0, 352.0, 700.0, 30.0),
		_weapon_name(_weapon).to_upper(), 20, BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var level := _label(_panel_root, Rect2(1180.0, 356.0, 96.0, 22.0),
		"%s %d" % ["LVL", GameState.get_weapon_level(_weapon)], 13, GOLD)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var mods: Dictionary = GameState.get_combat_modifiers()
	var rows: Array[Dictionary] = _stat_rows(stats, mods)
	for index in rows.size():
		var row_spec: Dictionary = rows[index]
		var column: int = index % 2
		var line: int = index / 2
		var x: float = 456.0 + float(column) * 408.0
		var y: float = 386.0 + float(line) * 46.0
		var stat_label := _label(_panel_root, Rect2(x, y + 6.0, 112.0, 20.0),
			String(row_spec.get("label", "")), 10, BONE_DIM)
		stat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var meter: Meter = Meter.new()
		meter.position = Vector2(x + 114.0, y + 13.0)
		meter.size = Vector2(158.0, 8.0)
		meter.ratio = float(row_spec.get("ratio", 0.0))
		meter.fill = Color(row_spec.get("color", GOLD))
		meter.back = Color(0.09, 0.08, 0.07, 1.0)
		meter.edge = IRON_EDGE
		meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel_root.add_child(meter)
		var value := _label(_panel_root, Rect2(x + 284.0, y + 2.0, 116.0, 24.0),
			String(row_spec.get("value", "")), 14, BONE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var upgrade_cost: int = GameState.get_weapon_upgrade_cost(_weapon)
	var upgrade_text: String = _loc("workshop.upgrade", "UPGRADE", "YÜKSELT")
	if upgrade_cost < 0:
		upgrade_text = _loc("workshop.maxed", "MAX", "MAKS")
	else:
		upgrade_text = "%s %d" % [upgrade_text, upgrade_cost]
	var upgrade_button := _button(_panel_root, Rect2(459.0, 592.0, 196.0, 52.0),
		upgrade_text, "gold", _on_weapon_upgrade_pressed, 12)
	upgrade_button.name = "UpgradeButton"
	upgrade_button.disabled = upgrade_cost < 0 or GameState.scrap < upgrade_cost

	var ammo_amount: int = GameState.get_ammo_pack_amount(_weapon)
	var ammo_cost: int = int(data.get("ammo_cost", 0))
	var ammo_button := _button(_panel_root, Rect2(665.0, 592.0, 196.0, 52.0),
		"%s +%d" % [_loc("camp.ammo", "AMMO", "CEPHANE"), ammo_amount], "crimson",
		_on_buy_ammo_pressed, 12)
	ammo_button.disabled = GameState.scrap < ammo_cost or ammo_amount <= 0

	var slot_one := _button(_panel_root, Rect2(871.0, 592.0, 196.0, 52.0),
		_loc("camp.equip_slot_1", "EQUIP SLOT 1", "YUVA 1 KUŞAN"), "iron",
		_on_equip_pressed.bind(0), 11)
	if GameState.equipped_slots.size() > 0 and String(GameState.equipped_slots[0]) == _weapon:
		slot_one.disabled = true
		slot_one.text = _loc("camp.on_slot_1", "ON SLOT 1", "YUVA 1'DE")
	var slot_two := _button(_panel_root, Rect2(1077.0, 592.0, 196.0, 52.0),
		_loc("camp.equip_slot_2", "EQUIP SLOT 2", "YUVA 2 KUŞAN"), "iron",
		_on_equip_pressed.bind(1), 11)
	if GameState.equipped_slots.size() > 1 and String(GameState.equipped_slots[1]) == _weapon:
		slot_two.disabled = true
		slot_two.text = _loc("camp.on_slot_2", "ON SLOT 2", "YUVA 2'DE")
	if not GameState.unlocked_weapons.has(_weapon):
		upgrade_button.disabled = true
		ammo_button.disabled = true
		slot_one.disabled = true
		slot_two.disabled = true

	_plate(_panel_root, Rect2(456.0, 660.0, 820.0, 72.0), 29)
	if _survivor != "rex" and GameState.has_survivor(_survivor):
		var ally_cap := _label(_panel_root, Rect2(470.0, 666.0, 792.0, 16.0),
			"%s · %s: %s" % [
				Loc.t("squad.loadout"),
				_survivor.to_upper(),
				_weapon_name(GameState.get_ally_weapon(_survivor)).to_upper(),
			], 10, GOLD)
		ally_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var assigned_wpn: String = GameState.get_ally_weapon(_survivor)
		var can_assign: bool = GameState.unlocked_weapons.has(_weapon) and assigned_wpn != _weapon
		var assign_text: String = Loc.t("squad.assigned") if assigned_wpn == _weapon \
			else Loc.t("squad.assign_weapon")
		var assign_btn := _button(_panel_root, Rect2(470.0, 686.0, 286.0, 38.0),
			assign_text, "gold" if can_assign else "iron",
			_on_assign_ally_weapon_pressed, 11)
		assign_btn.name = "AssignAllyWeaponButton"
		assign_btn.disabled = not can_assign

		var cur_prio: String = GameState.get_ally_priority(_survivor)
		var prios: Array[String] = ["closest", "strongest", "fastest"]
		for p_idx in prios.size():
			var pid: String = prios[p_idx]
			var active_p: bool = cur_prio == pid
			var pbtn := _button(_panel_root, Rect2(772.0 + float(p_idx) * 164.0, 686.0, 156.0, 38.0),
				Loc.t("squad.prio." + pid), "tab_active" if active_p else "iron",
				_on_ally_priority_pressed.bind(pid), 11)
			pbtn.name = "AllyPrio_" + pid
	else:
		var bonus_caption := _label(_panel_root, Rect2(470.0, 668.0, 300.0, 16.0),
			_loc("camp.tree_bonus", "TREE BONUS", "AĞAÇ BONUSU"), 10, GOLD_DIM)
		bonus_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bonus := _label(_panel_root, Rect2(470.0, 686.0, 792.0, 40.0), _modifier_line(mods),
			11, BONE)
		bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_service_record() -> void:
	var unlocked: bool = GameState.has_survivor(_survivor)
	var portrait_paper: TornPaper = TornPaper.new()
	portrait_paper.name = "PortraitPaper"
	portrait_paper.position = Vector2(1292.0, 72.0)
	portrait_paper.size = Vector2(556.0, 296.0)
	portrait_paper.paper = PAPER
	portrait_paper.seed_value = 31
	portrait_paper.tape = true
	portrait_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(portrait_paper)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture = _texture(String(PORTRAIT_PATHS.get(_survivor, "")))
	portrait.position = Vector2(1310.0, 88.0)
	portrait.size = Vector2(520.0, 244.0)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.modulate = Color(0.86, 0.84, 0.80, 1.0) if unlocked else Color(0.42, 0.42, 0.44, 1.0)
	_panel_root.add_child(portrait)

	var record_paper: TornPaper = TornPaper.new()
	record_paper.name = "RecordPaper"
	record_paper.position = Vector2(1292.0, 384.0)
	record_paper.size = Vector2(556.0, 356.0)
	record_paper.paper = PAPER
	record_paper.seed_value = 57
	record_paper.blood = true
	record_paper.tape = false
	record_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(record_paper)

	var header := _label(_panel_root, Rect2(1312.0, 398.0, 360.0, 24.0),
		_loc("camp.service_record", "SERVICE RECORD", "HİZMET KAYDI"), 14, INK)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var sub := _label(_panel_root, Rect2(1312.0, 422.0, 500.0, 20.0),
		"%s · %s" % [_survivor.to_upper(), _survivor_role(_survivor)], 10, INK_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var rows: Array[Dictionary] = _service_rows(_survivor, unlocked)
	for index in rows.size():
		var row_spec: Dictionary = rows[index]
		var y: float = 452.0 + float(index) * 36.0
		var row_label := _label(_panel_root, Rect2(1312.0, y, 260.0, 30.0),
			String(row_spec.get("label", "")), 10, INK_DIM)
		row_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var value := _label(_panel_root, Rect2(1580.0, y, 248.0, 30.0),
			String(row_spec.get("value", "")), 13, Color(row_spec.get("color", INK)))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# --------------------------------------------------------------- craft panel

func _build_craft_panel() -> void:
	_build_panel_header("camp.title_craft", "WEAPON CRAFT BENCH", "SİLAH ÜRETİM TEZGÂHI")
	_place_close_button()
	var chip := _label(_panel_root, Rect2(1540.0, 14.0, 244.0, 28.0),
		"%s %s" % [_loc("camp.scrap_gear", "SCRAP", "HURDA").to_upper(),
		_format_int(GameState.scrap)], 13, GOLD)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	for index in GameData.WEAPON_ORDER.size():
		var weapon_id: String = String(GameData.WEAPON_ORDER[index])
		var column: int = index % 4
		var line: int = index / 4
		var cell := Rect2(20.0 + float(column) * 460.0, 72.0 + float(line) * 222.0, 448.0, 214.0)
		_build_weapon_cell(cell, weapon_id)

	var caption := _label(_panel_root, Rect2(20.0, 522.0, 900.0, 22.0),
		"%s · %s" % [_loc("workshop.attachments", "ATTACHMENTS", "EKLENTİLER").to_upper(),
		_weapon_name(_weapon).to_upper()], 11, GOLD_DIM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var compat_craft: Array[String] = GameData.get_compatible_attachments(_weapon)
	for index in compat_craft.size():
		var att_id: String = compat_craft[index]
		var cell := Rect2(20.0 + float(index) * 367.0, 552.0, 357.0, 188.0)
		_build_attachment_cell(cell, att_id)


func _build_weapon_cell(rect: Rect2, weapon_id: String) -> void:
	var data: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	var owned: bool = GameState.unlocked_weapons.has(weapon_id)
	var slot: int = _equipped_slot(weapon_id)
	var selected: bool = weapon_id == _weapon

	var cell := Control.new()
	cell.position = rect.position
	cell.size = rect.size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel_root.add_child(cell)

	var plate := Plate.new()
	plate.position = Vector2.ZERO
	plate.size = rect.size
	plate.fill = IRON_LIGHT if selected else IRON
	plate.edge = CRIMSON_BRIGHT if selected else IRON_EDGE
	plate.edge_width = 2.0
	plate.seeds = 900 + weapon_id.length() * 17
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(plate)

	var pick := Button.new()
	pick.name = "Pick_" + weapon_id
	pick.position = Vector2.ZERO
	pick.size = rect.size
	pick.text = ""
	pick.flat = true
	pick.focus_mode = Control.FOCUS_NONE
	pick.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	pick.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	pick.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	pick.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pick.pressed.connect(_on_weapon_row_pressed.bind(weapon_id))
	cell.add_child(pick)

	_icon(cell, Rect2(10.0, 14.0, 134.0, 82.0), String(data.get("icon_path", "")),
		Color(1.0, 1.0, 1.0, 1.0) if owned else LOCKED_TINT)
	if owned:
		var cell_att := WeaponAttachPreview.new()
		cell_att.position = Vector2(10.0, 14.0)
		cell_att.size = Vector2(134.0, 82.0)
		cell_att.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell_att.configure(weapon_id, false)
		cell.add_child(cell_att)
	var name_label := _label(cell, Rect2(152.0, 8.0, 286.0, 26.0), _weapon_name(weapon_id), 14,
		BONE if owned else LOCKED_TINT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var stats: Dictionary = GameState.get_weapon_stats(weapon_id)
	var chips := _label(cell, Rect2(152.0, 36.0, 286.0, 18.0),
		"DMG %d   RATE %.1f   ACC %.1f" % [int(round(float(stats.get("damage", 0.0)))),
		float(stats.get("fire_rate", 0.0)), float(stats.get("rating_accuracy", 0.0))],
		10, BONE_DIM)
	chips.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var info := _label(cell, Rect2(152.0, 56.0, 286.0, 18.0),
		"%s %d  ·  %s %d" % [_loc("workshop.ammo", "AMMO", "CEPHANE"),
		int(data.get("ammo_pack_amount", 0)), _loc("hud.scrap", "SCRAP", "HURDA"),
		int(data.get("ammo_cost", 0))], 10, BONE_DIM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var level := _label(cell, Rect2(152.0, 76.0, 286.0, 18.0),
		"%s %d / %d" % ["LVL", GameState.get_weapon_level(weapon_id), 10], 10, GOLD_DIM)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var trait_key: String = String(data.get("trait_key", ""))
	if not trait_key.is_empty():
		var trait_lbl := _label(cell, Rect2(14.0, 96.0, 420.0, 18.0),
			Loc.t(trait_key), 10, Color(0.98, 0.78, 0.36))
		trait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var action: String = "owned"
	var action_text: String = ""
	var enabled: bool = true
	var kind: String = "iron"
	if not owned:
		var unlock_day: int = int(data.get("unlock_day", 1))
		var has_bp: bool = GameState.has_blueprint(weapon_id)
		var unlock_cost: int = GameState.get_weapon_unlock_cost(weapon_id)
		if not has_bp and GameState.day < unlock_day:
			action = "locked"
			action_text = "%s %d" % [_loc("camp.locked_day", "LOCKED · DAY", "KİLİTLİ · GÜN"),
				unlock_day]
			enabled = false
		else:
			action = "craft"
			action_text = "%s %d (%s)" % [_loc("camp.craft", "CRAFT", "ÜRET"), unlock_cost, Loc.t("raid.tag.blueprint")] \
				if has_bp else "%s %d" % [_loc("camp.craft", "CRAFT", "ÜRET"), unlock_cost]
			enabled = GameState.scrap >= unlock_cost
			if enabled:
				kind = "gold"
		var button := _button(cell, Rect2(14.0, 118.0, 420.0, 44.0), action_text, kind,
			_on_craft_weapon_pressed.bind(weapon_id), 12)
		button.disabled = not enabled
	else:
		if slot >= 0:
			action = "equipped"
		var s1_active: bool = slot == 0
		var s2_active: bool = slot == 1
		var b1_text: String = _loc("camp.on_slot_1", "ON SLOT 1", "YUVA 1'DE") if s1_active \
			else _loc("camp.equip_slot_1", "EQUIP SLOT 1", "YUVA 1 KUŞAN")
		var b2_text: String = _loc("camp.on_slot_2", "ON SLOT 2", "YUVA 2'DE") if s2_active \
			else _loc("camp.equip_slot_2", "EQUIP SLOT 2", "YUVA 2 KUŞAN")
		var b1 := _button(cell, Rect2(14.0, 118.0, 206.0, 44.0), b1_text,
			"gold" if s1_active else "iron", _on_craft_equip_slot.bind(0, weapon_id), 11)
		b1.disabled = s1_active
		var b2 := _button(cell, Rect2(228.0, 118.0, 206.0, 44.0), b2_text,
			"gold" if s2_active else "iron", _on_craft_equip_slot.bind(1, weapon_id), 11)
		b2.disabled = s2_active

	var status_text: String = _loc("camp.ready", "Ready for tonight", "Bu gece için hazır")
	if action == "locked":
		status_text = _loc("camp.need_day", "Reach the unlock night first",
			"Önce açılış gecesine ulaş")
	elif action == "craft" and not enabled:
		status_text = _loc("camp.need_scrap", "Not enough scrap", "Yeterli hurda yok")
	elif action == "equipped":
		status_text = _loc("camp.equipped_note", "Already on your back",
			"Zaten sırtında")
	var status := _label(cell, Rect2(14.0, 168.0, 420.0, 18.0), status_text, 10, BONE_DIM)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_attachment_cell(rect: Rect2, att_id: String) -> void:
	var att: Dictionary = GameData.ATTACHMENTS.get(att_id, {})
	var installed: bool = GameState.has_attachment(_weapon, att_id)
	var weapon_owned: bool = GameState.unlocked_weapons.has(_weapon)
	var cost: int = int(att.get("cost", 0))
	var affordable: bool = GameState.scrap >= cost and weapon_owned

	var cell := Control.new()
	cell.position = rect.position
	cell.size = rect.size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel_root.add_child(cell)
	var plate := Plate.new()
	plate.position = Vector2.ZERO
	plate.size = rect.size
	plate.fill = IRON
	plate.edge = CRIMSON if installed else IRON_EDGE
	plate.edge_width = 2.0
	plate.seeds = 1200 + att_id.length() * 13
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(plate)

	_icon(cell, Rect2(10.0, 10.0, 120.0, 84.0), String(att.get("icon_path", "")),
		Color(1.0, 1.0, 1.0, 1.0) if installed else Color(0.78, 0.78, 0.80, 1.0))
	var name_label := _label(cell, Rect2(138.0, 8.0, 209.0, 20.0), _attachment_name(att_id), 11,
		BONE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var positive: String = ""
	var negative: String = ""
	var deltas: Array = att.get("stat_deltas", [])
	for raw_delta in deltas:
		if not (raw_delta is Dictionary):
			continue
		var delta: Dictionary = raw_delta
		var chunk: String = "%s %s" % [String(delta.get("value_text", "")),
			_stat_short(String(delta.get("stat", "")))]
		if bool(delta.get("positive", true)):
			positive = chunk if positive.is_empty() else positive + "  " + chunk
		else:
			negative = chunk if negative.is_empty() else negative + "  " + chunk
	var pos_label := _label(cell, Rect2(138.0, 32.0, 209.0, 18.0), positive, 9, GOOD)
	pos_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var neg_label := _label(cell, Rect2(138.0, 52.0, 209.0, 18.0), negative, 9, BAD)
	neg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var price := _label(cell, Rect2(10.0, 104.0, 337.0, 20.0),
		"%s %d" % [_loc("camp.cost", "COST", "BEDEL"), cost], 10, GOLD_DIM)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var button_text: String = _loc("workshop.buy", "BUY", "SATIN AL")
	var kind: String = "crimson"
	if installed:
		button_text = _loc("workshop.installed", "INSTALLED", "TAKILI")
		kind = "iron"
	elif not affordable:
		kind = "iron"
	var button := _button(cell, Rect2(10.0, 130.0, 337.0, 46.0), button_text, kind,
		_on_buy_attachment_pressed.bind(att_id), 12)
	button.disabled = installed or not affordable


# -------------------------------------------------------------- upgrade tree

func _build_upgrade_panel() -> void:
	_build_panel_header("camp.title_upgrades", "UPGRADES", "YÜKSELTMELER")
	_place_close_button()
	var chip := _label(_panel_root, Rect2(1500.0, 14.0, 260.0, 28.0),
		"%s %s" % [_loc("camp.tree_spent", "TREE SPENT", "AĞACA HARCANAN"),
		_format_int(GameState.tree_spent_scrap)], 12, GOLD)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var specs: Array[Dictionary] = _tree_node_specs()
	var canvas: TreeCanvas = TreeCanvas.new()
	canvas.name = "TreeCanvas"
	canvas.position = Vector2(12.0, 64.0)
	canvas.size = Vector2(1844.0, 456.0)
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.nodes = specs
	canvas.edges = _tree_edges(specs)
	canvas.selected_id = _tree_node
	canvas.node_chosen.connect(_on_tree_node_chosen)
	_panel_root.add_child(canvas)

	for entry in specs:
		var node_id: String = String(entry.get("id", ""))
		var center: Vector2 = entry.get("center", Vector2.ZERO)
		var level: int = int(entry.get("level", 0))
		var max_level: int = int(entry.get("max", 1))
		var pill := _label(canvas, Rect2(center.x + 12.0, center.y - 58.0, 44.0, 18.0),
			"%d/%d" % [level, max_level], 9, GOLD if level > 0 else BONE_DIM)
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_theme_stylebox_override("normal", _style(Color(0.06, 0.05, 0.05, 0.92),
			CRIMSON if level > 0 else IRON_EDGE, 2, 1))
		var name_label := _label(canvas, Rect2(center.x - 88.0, center.y + 32.0, 176.0, 16.0),
			_node_name(node_id).to_upper(), 10, BONE if level > 0 else BONE_DIM)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_build_tree_detail()


func _build_tree_detail() -> void:
	_plate(_panel_root, Rect2(12.0, 530.0, 1844.0, 210.0), 41)
	var node: Dictionary = GameData.UPGRADE_TREE.get(_tree_node, {})
	var level: int = GameState.get_tree_level(_tree_node)
	var max_level: int = int(node.get("max_level", 1))
	var unlocked: bool = GameState.is_tree_node_unlocked(_tree_node)
	var cost: int = GameState.get_tree_node_cost(_tree_node)

	_icon(_panel_root, Rect2(24.0, 548.0, 118.0, 118.0), String(node.get("icon_path", "")),
		Color(1.0, 1.0, 1.0, 1.0) if level > 0 else Color(0.72, 0.72, 0.74, 1.0))
	var name_label := _label(_panel_root, Rect2(158.0, 540.0, 760.0, 30.0),
		_node_name(_tree_node).to_upper(), 21, GOLD if level > 0 else BONE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var desc := _label(_panel_root, Rect2(158.0, 572.0, 760.0, 44.0), _node_desc(_tree_node),
		11, BONE_DIM)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rank := _label(_panel_root, Rect2(158.0, 620.0, 760.0, 22.0),
		"%s · %s" % [_loc("camp.per_rank", "PER RANK", "KADEME BAŞINA"),
		_node_rank_text(_tree_node)], 11, GOLD)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var state_text: String = "%s %d / %d" % [_loc("camp.level", "LEVEL", "SEVİYE"), level,
		max_level]
	if not unlocked:
		state_text += "  ·  %s %s" % [_loc("camp.requires", "REQUIRES", "GEREKLİ"),
			_node_name(_node_requirement(_tree_node)).to_upper()]
	elif level >= max_level:
		state_text += "  ·  " + _loc("camp.maxed_out", "MAXED OUT", "TAMAMLANDI")
	else:
		state_text += "  ·  %s %d" % [_loc("camp.cost", "COST", "BEDEL"), cost]
	var state := _label(_panel_root, Rect2(158.0, 646.0, 760.0, 22.0), state_text, 11, BONE_DIM)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var buy_text: String = _loc("camp.buy_node", "CRAFT", "AL")
	if level >= max_level:
		buy_text = _loc("workshop.maxed", "MAXED", "MAKS")
	elif not unlocked:
		buy_text = _loc("workshop.locked", "LOCKED", "KİLİTLİ")
	elif cost >= 0 and GameState.scrap >= cost:
		buy_text = "%s %d" % [_loc("camp.buy_node", "CRAFT", "AL"), cost]
	var buy := _button(_panel_root, Rect2(1408.0, 548.0, 236.0, 64.0), buy_text, "gold",
		_on_tree_buy_pressed, 15)
	buy.name = "BuyNodeButton"
	buy.disabled = cost < 0 or not unlocked or GameState.scrap < cost
	var hint := _label(_panel_root, Rect2(940.0, 618.0, 700.0, 40.0),
		_loc("camp.refund_hint", "Refund returns every scrap spent in the tree.",
			"İade, ağaca harcanan tüm hurdayı geri verir."), 10, BONE_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var back := _button(_panel_root, Rect2(1656.0, 548.0, 176.0, 34.0),
		_loc("common.back", "BACK", "GERİ"), "iron", _on_back_pressed, 11)
	back.name = "BackButton"
	var refund := _button(_panel_root, Rect2(1656.0, 590.0, 176.0, 34.0),
		_loc("camp.refund_all", "REFUND ALL", "TÜMÜNÜ İADE"), "crimson",
		_on_refund_pressed, 10)
	refund.name = "RefundButton"
	refund.disabled = GameState.tree_spent_scrap <= 0


func _tree_node_specs() -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	var col_width: float = 1808.0 / 7.0
	var row_height: float = 456.0 / 4.0
	for raw_id in GameData.UPGRADE_TREE_ORDER:
		var node_id: String = String(raw_id)
		if not GameData.UPGRADE_TREE.has(node_id):
			continue
		var node: Dictionary = GameData.UPGRADE_TREE[node_id]
		var grid: Vector2 = node.get("grid_pos", Vector2.ZERO)
		var center := Vector2(18.0 + (grid.x + 0.5) * col_width,
			(grid.y + 0.5) * row_height - 4.0)
		var level: int = GameState.get_tree_level(node_id)
		var max_level: int = maxi(1, int(node.get("max_level", 1)))
		var unlocked: bool = GameState.is_tree_node_unlocked(node_id)
		var cost: int = GameState.get_tree_node_cost(node_id)
		specs.append({
			"id": node_id,
			"center": center,
			"level": level,
			"max": max_level,
			"unlocked": unlocked,
			"affordable": unlocked and cost >= 0 and GameState.scrap >= cost,
			"texture": _texture(String(node.get("icon_path", ""))),
		})
	return specs


func _tree_edges(specs: Array[Dictionary]) -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	var centers: Dictionary = {}
	var levels: Dictionary = {}
	for entry in specs:
		var node_id: String = String(entry.get("id", ""))
		centers[node_id] = entry.get("center", Vector2.ZERO)
		levels[node_id] = int(entry.get("level", 0))
	for raw_id in GameData.UPGRADE_TREE_ORDER:
		var node_id: String = String(raw_id)
		if not GameData.UPGRADE_TREE.has(node_id):
			continue
		var node: Dictionary = GameData.UPGRADE_TREE[node_id]
		var requires: Array = node.get("requires", [])
		for raw_parent in requires:
			var parent_id: String = String(raw_parent)
			if not centers.has(parent_id):
				continue
			var from: Vector2 = centers[parent_id]
			var to: Vector2 = centers[node_id]
			edges.append({
				"from": _pipe_anchor(from, to),
				"to": _pipe_anchor(to, from),
				"active": int(levels.get(parent_id, 0)) > 0 and int(levels.get(node_id, 0)) > 0,
				"half": int(levels.get(parent_id, 0)) > 0,
			})
	return edges


func _pipe_anchor(from: Vector2, to: Vector2) -> Vector2:
	var icon_half: float = 40.0
	if absf(from.y - to.y) <= absf(from.x - to.x):
		var dir_x: float = 1.0 if to.x >= from.x else -1.0
		return Vector2(from.x + dir_x * icon_half, from.y)
	var dir_y: float = 1.0 if to.y >= from.y else -1.0
	return Vector2(from.x, from.y + dir_y * icon_half)


func _build_achievements_panel() -> void:
	_build_panel_header("ach.title", "FIELD MEDALS & ACHIEVEMENTS", "SAHA MADALYALARI VE BAŞARIMLAR")
	_place_close_button()
	var unclaimed: int = GameState.get_unclaimed_achievement_count()
	var header_txt: String = "%d %s  ·  %d / %d" % [
		unclaimed, Loc.t("ach.ready"),
		GameState.claimed_achievements.size(), GameData.ACHIEVEMENT_ORDER.size(),
	] if unclaimed > 0 else "%d / %d %s" % [
		GameState.claimed_achievements.size(),
		GameData.ACHIEVEMENT_ORDER.size(),
		Loc.t("ach.claimed"),
	]
	var count_lbl := _label(_panel_root, Rect2(1320.0, 14.0, 460.0, 28.0),
		header_txt, 13, GOLD if unclaimed > 0 else GOOD)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	for index in GameData.ACHIEVEMENT_ORDER.size():
		var ach_id: String = GameData.ACHIEVEMENT_ORDER[index]
		var info: Dictionary = GameData.ACHIEVEMENTS.get(ach_id, {})
		var unlocked: bool = GameState.has_achievement(ach_id)
		var claimed: bool = GameState.is_achievement_claimed(ach_id)
		var claimable: bool = unlocked and not claimed
		var col: int = index % 2
		var row: int = int(index / 2)
		var rect := Rect2(24.0 + float(col) * 922.0, 74.0 + float(row) * 132.0, 898.0, 120.0)

		var card := Control.new()
		card.name = "Ach_" + ach_id
		card.position = rect.position
		card.size = rect.size
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		_panel_root.add_child(card)

		var plate := Plate.new()
		plate.position = Vector2.ZERO
		plate.size = rect.size
		plate.fill = Color(0.18, 0.14, 0.05, 0.98) if claimable else (Color(0.09, 0.12, 0.08, 0.98) if claimed else IRON)
		plate.edge = GOLD if claimable else (GOOD if claimed else IRON_EDGE)
		plate.edge_width = 2.8 if claimable else (2.0 if claimed else 1.5)
		plate.seeds = 1500 + index * 37
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(plate)

		var badge_plate := Plate.new()
		badge_plate.position = Vector2(18.0, 26.0)
		badge_plate.size = Vector2(58.0, 68.0)
		badge_plate.fill = Color(0.76, 0.14, 0.10, 0.98) if claimable else (Color(0.12, 0.24, 0.11, 0.98) if claimed else Color(0.09, 0.085, 0.082, 0.98))
		badge_plate.edge = GOLD if claimable else (GOOD if claimed else IRON_EDGE)
		badge_plate.edge_width = 2.0
		badge_plate.seeds = 1700 + index * 19
		badge_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(badge_plate)

		var badge_txt: String = "!" if claimable else ("OK" if claimed else ("%02d" % [index + 1]))
		var badge_col: Color = GOLD if claimable else (GOOD if claimed else LOCKED_TINT)
		var badge_lbl := _label(card, Rect2(18.0, 26.0, 58.0, 68.0), badge_txt, 22 if claimable else 20, badge_col)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var title := _label(card, Rect2(92.0, 16.0, 560.0, 26.0),
			Loc.t(String(info.get("name_key", ach_id))).to_upper(), 16,
			GOLD if claimable else (GOOD if claimed else BONE))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var desc := _label(card, Rect2(92.0, 44.0, 560.0, 38.0),
			Loc.t(String(info.get("desc_key", ""))), 11, BONE if unlocked else BONE_DIM)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var prog_text: String = _achievement_progress_text(ach_id)
		var prog := _label(card, Rect2(92.0, 86.0, 440.0, 20.0), prog_text, 10,
			GOLD if claimable else (GOOD if claimed else GOLD_DIM))
		prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var reward_val: int = int(info.get("reward", 0))
		if claimable:
			var ready_lbl := _label(card, Rect2(666.0, 14.0, 214.0, 22.0),
				Loc.t("ach.ready"), 11, GOLD)
			ready_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var claim_btn := _button(card, Rect2(666.0, 42.0, 214.0, 56.0),
				Loc.t("ach.claim", [reward_val]), "gold",
				_on_claim_achievement_pressed.bind(ach_id), 14)
			claim_btn.name = "ClaimAch_" + ach_id
		else:
			var status_text: String = Loc.t("ach.claimed") if claimed else Loc.t("ach.locked")
			var status_lbl := _label(card, Rect2(688.0, 18.0, 192.0, 24.0), status_text, 12,
				GOOD if claimed else LOCKED_TINT)
			status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

			var reward_lbl := _label(card, Rect2(688.0, 50.0, 192.0, 32.0),
				"+%d %s" % [reward_val, Loc.t("hud.scrap").to_upper()], 15,
				GOOD if claimed else GOLD_DIM)
			reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _achievement_progress_text(ach_id: String) -> String:
	match ach_id:
		"first_blood":
			return "%d / 1" % mini(1, GameState.total_kills)
		"sharpshooter_25":
			return "%d / 25" % mini(25, GameState.total_headshots)
		"sharpshooter_100":
			return "%d / 100" % mini(100, GameState.total_headshots)
		"combo_king":
			return "%d / 10" % mini(10, GameState.best_headshot_combo)
		"flawless_night":
			return "%d / 1" % mini(1, GameState.flawless_nights)
		"boss_slayer":
			return "%d / 1" % mini(1, GameState.total_bosses_killed)
		"crate_hunter":
			return "%d / 5" % mini(5, GameState.total_crates_opened)
		"fortress_max":
			return "%d / 3" % mini(3, GameState.barricade_tier)
		"full_squad":
			var s_count: int = (1 if GameState.has_survivor("dax") else 0) + (1 if GameState.has_survivor("mia") else 0)
			return "%d / 2" % s_count
		"arsenal_master":
			return "%d / 5" % mini(5, GameState.unlocked_weapons.size())
		_:
			return ""


func _build_scavenge_panel() -> void:
	_build_panel_header("raid.panel_title", "DAYTIME SCAVENGE RAID", "GÜNDÜZ YAĞMA BASKINI")
	_place_close_button()

	var can_raid: bool = GameState.can_scavenge_today()
	var status_txt: String = Loc.t("raid.ready_today") if can_raid else Loc.t("raid.done_today")
	var status_lbl := _label(_panel_root, Rect2(26.0, 66.0, 1180.0, 24.0), status_txt, 14,
		GOOD if can_raid else CRIMSON_BRIGHT)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var sub := _label(_panel_root, Rect2(26.0, 92.0, 1780.0, 22.0), Loc.t("raid.panel_sub"), 12, BONE_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var card_w: float = 576.0
	var card_h: float = 590.0
	var gap: float = 40.0
	var start_x: float = 30.0
	var start_y: float = 132.0

	for idx in GameData.LOOT_ZONE_ORDER.size():
		var zid: String = String(GameData.LOOT_ZONE_ORDER[idx])
		var zinfo: Dictionary = GameData.LOOT_ZONES[zid] as Dictionary
		var unlocked: bool = GameState.is_loot_zone_unlocked(zid)
		var unlock_day: int = int(zinfo.get("unlock_day", 1))
		var risk_lvl: int = int(zinfo.get("risk_level", 1))
		var cx: float = start_x + float(idx) * (card_w + gap)

		var card := Control.new()
		card.name = "RaidCard_" + zid
		card.position = Vector2(cx, start_y)
		card.size = Vector2(card_w, card_h)
		_panel_root.add_child(card)

		var plate := Plate.new()
		plate.size = card.size
		plate.fill = Color(0.088, 0.082, 0.076, 0.98) if unlocked else Color(0.062, 0.060, 0.060, 0.94)
		plate.edge = GOLD if (unlocked and can_raid) else IRON_EDGE
		plate.edge_width = 2.0
		plate.seeds = 2300 + idx * 41
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(plate)

		# Live map preview thumbnail
		var map_frame := Panel.new()
		map_frame.position = Vector2(18.0, 18.0)
		map_frame.size = Vector2(card_w - 36.0, 260.0)
		map_frame.add_theme_stylebox_override("panel", _style(Color(0.04, 0.04, 0.04, 1.0), IRON_EDGE, 4, 2))
		map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(map_frame)

		var preview := TextureRect.new()
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.position = Vector2(22.0, 22.0)
		preview.size = Vector2(card_w - 44.0, 252.0)
		preview.texture = _texture(String(zinfo.get("map_path", "")))
		preview.modulate = Color.WHITE if unlocked else Color(0.45, 0.45, 0.48, 0.85)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(preview)

		# Risk pill on top-right of preview
		var risk_col: Color = GOOD if risk_lvl == 1 else (GOLD if risk_lvl == 2 else CRIMSON_BRIGHT)
		var risk_lbl := _label(card, Rect2(card_w - 178.0, 30.0, 148.0, 26.0),
			Loc.t(String(zinfo.get("risk_key", "raid.risk.low"))), 12, risk_col)
		risk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		risk_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 1.0))
		risk_lbl.add_theme_constant_override("outline_size", 5)

		var zname := _label(card, Rect2(22.0, 294.0, card_w - 44.0, 32.0),
			Loc.t(String(zinfo.get("name_key", zid))).to_upper(), 22, GOLD if unlocked else LOCKED_TINT)
		zname.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var zdesc := _label(card, Rect2(22.0, 330.0, card_w - 52.0, 80.0),
			Loc.t(String(zinfo.get("desc_key", ""))), 12, BONE if unlocked else BONE_DIM)
		zdesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		zdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		zdesc.clip_text = true

		var containers_n: int = (zinfo.get("containers", []) as Array).size()
		var zombies_n: int = (zinfo.get("zombies", []) as Array).size()
		var dur_s: int = int(round(float(zinfo.get("duration", 60.0))))
		var sr: Vector2i = zinfo.get("scrap_range", Vector2i(22, 38))
		var stats_txt := "%ds %s  ·  %d %s  ·  %d-%d %s" % [
			dur_s, Loc.t("raid.hud.sunset"),
			containers_n, Loc.t("raid.card.containers"),
			sr.x * containers_n, sr.y * containers_n, Loc.t("hud.scrap")
		]
		var stats_lbl := _label(card, Rect2(22.0, 422.0, card_w - 44.0, 24.0), stats_txt, 12, GOLD_DIM)
		stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var patrol_txt := "%s: %d" % [Loc.t("raid.card.patrols"), zombies_n]
		var patrol_lbl := _label(card, Rect2(22.0, 450.0, card_w - 44.0, 22.0), patrol_txt, 12, BONE_DIM)
		patrol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		var btn_txt: String = Loc.t("raid.launch") if unlocked else Loc.t("raid.locked_day", [unlock_day])
		var can_go: bool = unlocked and can_raid
		var launch_btn := _button(card, Rect2(22.0, 502.0, card_w - 44.0, 62.0),
			btn_txt.to_upper(), "gold" if can_go else "iron",
			_on_launch_raid_pressed.bind(zid), 18)
		launch_btn.name = "LaunchRaid_" + zid
		launch_btn.disabled = not can_go


func _on_launch_raid_pressed(zone_id: String) -> void:
	if not GameState.can_scavenge_today() or not GameState.is_loot_zone_unlocked(zone_id):
		return
	_play_click()
	start_loot_raid.emit(zone_id)


func open_camp_tutorial(force: bool = true) -> void:
	if not force and GameState.tutorial_camp_done:
		return
	if _tutorial_overlay != null and is_instance_valid(_tutorial_overlay):
		return
	if not _panel.is_empty():
		_panel = ""
		_rebuild()
	if _tutorial_layer == null or not is_instance_valid(_tutorial_layer):
		_tutorial_layer = CanvasLayer.new()
		_tutorial_layer.name = "CampTutorialLayer"
		_tutorial_layer.layer = 70
		add_child(_tutorial_layer)
	var steps: Array[Dictionary] = [
		{
			"title": Loc.t("tut.camp.1.title"),
			"what": Loc.t("tut.camp.1.what"),
			"why": Loc.t("tut.camp.1.why"),
			"how": Loc.t("tut.camp.1.how"),
			"spotlight": Rect2(730.0, 944.0, 460.0, 108.0),
		},
		{
			"title": Loc.t("tut.camp.2.title"),
			"what": Loc.t("tut.camp.2.what"),
			"why": Loc.t("tut.camp.2.why"),
			"how": Loc.t("tut.camp.2.how"),
			"spotlight": Rect2(184.0, 305.0, 276.0, 355.0),
		},
		{
			"title": Loc.t("tut.camp.3.title"),
			"what": Loc.t("tut.camp.3.what"),
			"why": Loc.t("tut.camp.3.why"),
			"how": Loc.t("tut.camp.3.how"),
			"spotlight": Rect2(444.0, 170.0, 430.0, 326.0),
		},
		{
			"title": Loc.t("tut.camp.4.title"),
			"what": Loc.t("tut.camp.4.what"),
			"why": Loc.t("tut.camp.4.why"),
			"how": Loc.t("tut.camp.4.how"),
			"spotlight": Rect2(588.0, 530.0, 294.0, 294.0),
		},
		{
			"title": Loc.t("tut.camp.5.title"),
			"what": Loc.t("tut.camp.5.what"),
			"why": Loc.t("tut.camp.5.why"),
			"how": Loc.t("tut.camp.5.how"),
			"spotlight": Rect2(835.0, 38.0, 590.0, 405.0),
		},
	]
	var ov := TutorialOverlay.new()
	ov.name = "CampTutorialOverlay"
	_tutorial_layer.add_child(ov)
	ov.setup(steps)
	ov.finished.connect(func() -> void:
		_tutorial_overlay = null
		if not GameState.tutorial_camp_done:
			GameState.tutorial_camp_done = true
			GameState.save_game()
	)
	_tutorial_overlay = ov


# ------------------------------------------------------------- panel chrome

func _build_panel_header(key: String, en: String, tr: String) -> void:
	var header := Panel.new()
	header.name = "PanelHeader"
	header.position = Vector2.ZERO
	header.size = Vector2(PANEL_RECT.size.x, 56.0)
	header.add_theme_stylebox_override("panel", _header_style())
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(header)
	var title := _label(_panel_root, Rect2(24.0, 10.0, 520.0, 34.0),
		_loc(key, en, tr).to_upper(), 20, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.02, 1.0))
	title.add_theme_constant_override("outline_size", 4)


func _place_close_button() -> void:
	var close := _button(_panel_root, Rect2(1802.0, 10.0, 42.0, 36.0), "X", "iron",
		_on_close_pressed, 14)
	close.name = "CloseButton"


# ---------------------------------------------------------------- handlers

func _on_hotspot_chosen(index: int) -> void:
	if index < 0 or index >= HOTSPOT_PANELS.size():
		return
	open_panel(String(HOTSPOT_PANELS[index]))


func _on_hotspot_hovered(index: int) -> void:
	if _hover_index == index:
		return
	_hover_index = index
	if _camp_layer != null and is_instance_valid(_camp_layer):
		_camp_layer.hover_index = index
		_camp_layer.queue_redraw()


func _on_tab_pressed(panel_id: String) -> void:
	if _panel == panel_id:
		open_panel("")
		return
	open_panel(panel_id)


func _on_close_pressed() -> void:
	open_panel("")


func _on_back_pressed() -> void:
	open_panel("")


func _on_start_pressed() -> void:
	_play_click()
	start_next_night.emit()


func _on_main_menu_pressed() -> void:
	_play_click()
	return_to_title.emit()


func _on_flag_pressed(lang: String) -> void:
	_play_click()
	if Loc.language == lang:
		return
	Loc.set_language(lang)


func _on_survivor_tab(survivor_id: String) -> void:
	_play_click()
	_survivor = survivor_id
	_panel = "survivors"
	_rebuild()


func _on_weapon_row_pressed(weapon_id: String) -> void:
	_play_click()
	_weapon = weapon_id
	_rebuild()


func _on_attachment_row_pressed(att_id: String) -> void:
	_play_click()
	if GameState.has_attachment(_weapon, att_id):
		return
	GameState.buy_attachment(_weapon, att_id)


func _on_weapon_upgrade_pressed() -> void:
	_play_click()
	GameState.upgrade_weapon_level(_weapon)


func _on_fortify_barricade_pressed() -> void:
	_play_click()
	if GameState.upgrade_barricade():
		_rebuild()


func _on_cycle_biome_pressed() -> void:
	_play_click()
	var order: Array[String] = ["auto", "camp", "highway", "city"]
	var idx: int = order.find(GameState.selected_biome)
	var next_id: String = order[(idx + 1) % order.size()]
	GameState.set_selected_biome(next_id)
	_rebuild()


func _on_buy_trap_pressed(trap_id: String) -> void:
	_play_click()
	if GameState.buy_trap(trap_id):
		_rebuild()


func _on_buy_throwable_pressed(kind: String) -> void:
	_play_click()
	if GameState.buy_throwable(kind):
		_rebuild()


func _on_assign_ally_weapon_pressed() -> void:
	_play_click()
	if _survivor != "rex" and GameState.set_ally_weapon(_survivor, _weapon):
		_rebuild()


func _on_ally_priority_pressed(prio: String) -> void:
	_play_click()
	if _survivor != "rex" and GameState.set_ally_priority(_survivor, prio):
		_rebuild()


func _on_claim_achievement_pressed(ach_id: String) -> void:
	_play_click()
	if GameState.claim_achievement(ach_id) > 0:
		_rebuild()


func _on_achievement_unlocked(ach_id: String, reward: int) -> void:
	var info: Dictionary = GameData.ACHIEVEMENTS.get(ach_id, {})
	var ach_name: String = Loc.t(String(info.get("name_key", ach_id)))
	_toast_timer = 3.4
	if _toast_label != null and is_instance_valid(_toast_label):
		_toast_label.text = Loc.t("ach.unlocked_toast", [ach_name, reward])
	if _toast_panel != null and is_instance_valid(_toast_panel):
		_toast_panel.visible = true
		_toast_panel.modulate.a = 1.0


func _on_buy_ammo_pressed() -> void:
	_play_click()
	GameState.buy_ammo(_weapon)


func _on_equip_pressed(slot: int) -> void:
	_play_click()
	GameState.equip_weapon(slot, _weapon)


func _on_craft_weapon_pressed(weapon_id: String) -> void:
	_play_click()
	if GameState.unlocked_weapons.has(weapon_id):
		if _equipped_slot(weapon_id) < 0:
			var target_slot: int = 1 if (GameState.equipped_slots.size() > 1 and String(GameState.equipped_slots[1]).is_empty()) else 0
			GameState.equip_weapon(target_slot, weapon_id)
		return
	GameState.buy_weapon(weapon_id)
	_weapon = weapon_id


func _on_craft_equip_slot(slot_index: int, weapon_id: String) -> void:
	_play_click()
	_weapon = weapon_id
	GameState.equip_weapon(slot_index, weapon_id)


func _on_buy_attachment_pressed(att_id: String) -> void:
	_play_click()
	GameState.buy_attachment(_weapon, att_id)


func _on_tree_node_chosen(node_id: String) -> void:
	_play_click()
	if not GameData.UPGRADE_TREE.has(node_id):
		return
	_tree_node = node_id
	_rebuild()


func _on_tree_buy_pressed() -> void:
	_play_click()
	GameState.buy_tree_node(_tree_node)


func _on_refund_pressed() -> void:
	_play_click()
	GameState.refund_all_tree_nodes()


func _on_repair_pressed() -> void:
	_play_click()
	var missing: float = maxf(0.0, GameState.barricade_max_hp - GameState.barricade_hp)
	if missing <= 0.5:
		return
	var cost: int = GameState.get_repair_cost(missing)
	var amount: float = missing
	if GameState.scrap < cost:
		cost = GameState.scrap
		amount = clampf(float(cost) / maxf(0.01, GameState.REPAIR_COST_PER_HP) * 0.95, 0.0,
			missing)
		if amount < 1.0:
			return
	GameState.repair_barricade(amount, cost)


func _open_settings() -> void:
	_play_click()
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.show()
		return
	if not ResourceLoader.exists(SETTINGS_PANEL_PATH):
		return
	var resource: Resource = load(SETTINGS_PANEL_PATH)
	if resource == null:
		return
	var instance: Variant = resource.call("new")
	if not (instance is Control):
		return
	var panel: Control = instance
	panel.name = "SettingsPanel"
	add_child(panel)
	panel.closed.connect(_on_settings_closed.bind(panel))
	_settings_panel = panel


func _on_settings_closed(panel: Control) -> void:
	if _settings_panel == panel:
		_settings_panel = null
	if is_instance_valid(panel):
		panel.queue_free()

# ------------------------------------------------------------------ helpers

func _stage_control(node_name: String) -> Control:
	var control := Control.new()
	control.name = node_name
	control.position = Vector2.ZERO
	control.size = DESIGN
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(control)
	return control


func _release_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _plate(parent: Control, rect: Rect2, seeds: int) -> Plate:
	var plate := Plate.new()
	plate.position = rect.position
	plate.size = rect.size
	plate.fill = IRON
	plate.edge = IRON_EDGE
	plate.edge_width = 2.0
	plate.seeds = seeds
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(plate)
	return plate


func _label(parent: Node, rect: Rect2, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, rect: Rect2, text: String, kind: String, callback: Callable,
		font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _button_style(kind, "normal"))
	button.add_theme_stylebox_override("hover", _button_style(kind, "hover"))
	button.add_theme_stylebox_override("pressed", _button_style(kind, "pressed"))
	button.add_theme_stylebox_override("disabled", _button_style(kind, "disabled"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", _button_text_color(kind, false))
	button.add_theme_color_override("font_hover_color", _button_text_color(kind, true))
	button.add_theme_color_override("font_pressed_color", _button_text_color(kind, true))
	button.add_theme_color_override("font_disabled_color", Color(0.42, 0.41, 0.39, 1.0))
	button.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	button.add_theme_constant_override("outline_size", 3)
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _row_button(rect: Rect2, selected: bool) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_stylebox_override("normal", _style(
		Color(0.117, 0.106, 0.098, 0.98) if selected else Color(0.066, 0.062, 0.058, 0.98),
		CRIMSON_BRIGHT if selected else IRON_EDGE, 3, 2 if selected else 1))
	button.add_theme_stylebox_override("hover", _style(Color(0.16, 0.13, 0.10, 0.99),
		CRIMSON_BRIGHT, 3, 2))
	button.add_theme_stylebox_override("pressed", _style(Color(0.09, 0.07, 0.05, 0.99),
		GOLD, 3, 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	_panel_root.add_child(button)
	return button


func _icon(parent: Node, rect: Rect2, path: String,
		modulate: Color = Color(1.0, 1.0, 1.0, 1.0)) -> TextureRect:
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _texture(path)
	icon.position = rect.position
	icon.size = rect.size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = modulate
	parent.add_child(icon)
	return icon


func _style(fill: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _button_style(kind: String, state: String) -> StyleBoxFlat:
	var fill := Color(0.104, 0.098, 0.094, 0.98)
	var border := IRON_EDGE
	var radius := 3
	var width := 1
	match kind:
		"gold":
			fill = Color(0.20, 0.16, 0.09, 0.99)
			border = GOLD
			width = 2
		"crimson":
			fill = Color(0.19, 0.08, 0.07, 0.99)
			border = CRIMSON
			width = 2
		"start":
			fill = Color(0.26, 0.10, 0.08, 0.99)
			border = GOLD
			width = 3
			radius = 4
		"tab":
			fill = Color(0.07, 0.065, 0.062, 0.96)
			border = IRON_EDGE
			width = 1
		"tab_active":
			fill = Color(0.20, 0.075, 0.06, 0.98)
			border = CRIMSON_BRIGHT
			width = 2
		_:
			fill = Color(0.104, 0.098, 0.094, 0.98)
			border = IRON_EDGE
	if state == "hover":
		fill = fill.lightened(0.10)
		border = border.lightened(0.18)
	elif state == "pressed":
		fill = fill.darkened(0.18)
		border = border.lightened(0.30)
	elif state == "disabled":
		fill = Color(0.075, 0.071, 0.068, 0.94)
		border = Color(0.24, 0.23, 0.22, 1.0)
	if kind == "start" and state == "hover":
		fill = Color(0.34, 0.13, 0.09, 1.0)
		border = GOLD.lightened(0.12)
	var style := _style(fill, border, radius, width)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 6 if kind != "tab" else 0
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _button_text_color(kind: String, hovered: bool) -> Color:
	match kind:
		"gold":
			return GOLD.lightened(0.15) if hovered else GOLD
		"crimson":
			return GOLD if hovered else BONE
		"start":
			return GOLD if hovered else BONE
		"tab_active":
			return GOLD
		_:
			return BONE if hovered else BONE_DIM


func _strip_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.043, 0.039, 0.036, 0.94)
	style.border_color = Color(0.42, 0.11, 0.09, 0.85)
	style.border_width_bottom = 2
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 12
	return style


func _header_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.068, 0.064, 0.98)
	style.border_color = Color(0.46, 0.13, 0.10, 0.90)
	style.border_width_bottom = 2
	return style


func _hp_color(ratio: float) -> Color:
	if ratio > 0.6:
		return Color(0.55, 0.68, 0.42, 1.0)
	if ratio > 0.3:
		return GOLD
	return CRIMSON_BRIGHT


func _equipped_slot(weapon_id: String) -> int:
	for index in GameState.equipped_slots.size():
		if String(GameState.equipped_slots[index]) == weapon_id:
			return index
	return -1


func _weapon_name(weapon_id: String) -> String:
	var data: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	return _loc(String(data.get("name_key", "")), String(data.get("name", weapon_id)),
		String(data.get("name", weapon_id)))


func _attachment_name(att_id: String) -> String:
	var data: Dictionary = GameData.ATTACHMENTS.get(att_id, {})
	return _loc(String(data.get("name_key", "")), String(data.get("name", att_id)),
		String(data.get("name", att_id)))


func _survivor_role(survivor_id: String) -> String:
	var table: Dictionary = SURVIVOR_ROLE_TR if Loc.language == "tr" else SURVIVOR_ROLE_EN
	return String(table.get(survivor_id, ""))


func _stat_short(stat_id: String) -> String:
	match stat_id:
		"accuracy":
			return "ACC"
		"stability":
			return "STAB"
		"handling":
			return "HND"
		"damage":
			return "DMG"
		"magazine":
			return "MAG"
		"reload":
			return "RLD"
		"fire_rate":
			return "ROF"
		"headshot":
			return "HS"
		"blast":
			return "BLST"
		_:
			return stat_id.to_upper()


func _format_int(value: int) -> String:
	var text: String = str(absi(value))
	var result: String = ""
	var counter: int = 0
	for index in range(text.length() - 1, -1, -1):
		result = text.substr(index, 1) + result
		counter += 1
		if counter % 3 == 0 and index > 0:
			result = "," + result
	if value < 0:
		return "-" + result
	return result


func _stat_rows(stats: Dictionary, mods: Dictionary) -> Array[Dictionary]:
	var damage: float = float(stats.get("damage", 0.0)) * float(mods.get("damage_mult", 1.0))
	var fire_rate: float = float(stats.get("fire_rate", 0.0)) \
		* float(mods.get("fire_rate_mult", 1.0))
	var accuracy: float = float(stats.get("rating_accuracy", 0.0))
	var crit_chance: float = float(mods.get("crit_chance", 0.0))
	var crit_mult: float = float(mods.get("crit_mult", 1.0))
	var electric: float = float(mods.get("electric_chance", 0.0))
	var chains: int = int(mods.get("electric_chains", 0))
	var explosive: float = float(mods.get("explosive_chance", 0.0))
	var explosive_mult: float = float(mods.get("explosive_dmg_mult", 1.0))
	var level: int = GameState.get_weapon_level(_weapon)
	var reserve: int = int(GameState.weapon_reserve.get(_weapon, 0))
	var rows: Array[Dictionary] = [
		{"label": "DMG", "value": "%d" % int(round(damage)),
			"ratio": clampf(damage / 320.0, 0.0, 1.0), "color": GOLD},
		{"label": "FIRE RATE", "value": "%.1f" % fire_rate,
			"ratio": clampf(fire_rate / 12.0, 0.0, 1.0), "color": GOLD},
		{"label": "ACCURACY", "value": "%.1f" % accuracy,
			"ratio": clampf(accuracy / 10.0, 0.0, 1.0), "color": GOLD},
		{"label": "CRIT", "value": "%d%% x%.2f" % [int(round(crit_chance * 100.0)), crit_mult],
			"ratio": clampf(crit_chance, 0.0, 1.0), "color": CRIMSON_BRIGHT},
		{"label": "ELECTRIC", "value": "%d%% %d" % [int(round(electric * 100.0)), chains],
			"ratio": clampf(electric, 0.0, 1.0), "color": Color(0.42, 0.70, 0.95, 1.0)},
		{"label": "EXPLOSIVE", "value": "%d%% x%.2f" % [int(round(explosive * 100.0)),
			explosive_mult], "ratio": clampf(explosive, 0.0, 1.0),
			"color": Color(0.90, 0.55, 0.24, 1.0)},
		{"label": "LVL", "value": "%d / 10" % level, "ratio": float(level) / 10.0, "color": GOLD},
		{"label": "MAG", "value": "%d · %d" % [int(stats.get("mag_size", 0)), reserve],
			"ratio": clampf(float(stats.get("mag_size", 0)) / 60.0, 0.0, 1.0), "color": STEEL},
	]
	return rows


func _modifier_line(mods: Dictionary) -> String:
	var parts: Array[String] = []
	parts.append("DMG +%d%%" % int(round((float(mods.get("damage_mult", 1.0)) - 1.0) * 100.0)))
	parts.append("RATE +%d%%" % int(round((float(mods.get("fire_rate_mult", 1.0)) - 1.0) * 100.0)))
	parts.append("CRIT %d%%" % int(round(float(mods.get("crit_chance", 0.0)) * 100.0)))
	parts.append("ELEC %d%%" % int(round(float(mods.get("electric_chance", 0.0)) * 100.0)))
	parts.append("EXPL %d%%" % int(round(float(mods.get("explosive_chance", 0.0)) * 100.0)))
	parts.append("RELOAD -%d%%" % int(round((1.0 - float(mods.get("reload_mult", 1.0))) * 100.0)))
	return "  ·  ".join(parts)


func _service_rows(survivor_id: String, unlocked: bool) -> Array[Dictionary]:
	var share: float = 1.0
	if survivor_id == "dax":
		share = 0.38
	elif survivor_id == "mia":
		share = 0.27
	var rows: Array[Dictionary] = []
	rows.append({"label": Loc.t("squad.role.label"),
		"value": Loc.t("squad.role.%s" % survivor_id),
		"color": BLOOD})
	rows.append({"label": Loc.t("squad.passive.label"),
		"value": Loc.t("squad.passive.%s" % survivor_id),
		"color": INK})
	if not unlocked:
		rows.append({"label": _loc("camp.status", "STATUS", "DURUM"),
			"value": _loc("camp.not_recruited", "NOT YET RECRUITED", "HENÜZ KATILMADI"),
			"color": BLOOD})
		rows.append({"label": _loc("camp.hint", "HINT", "İPUCU"),
			"value": Loc.t("squad.recruit_hint_raid"),
			"color": INK_DIM})
		return rows
	rows.append({"label": _loc("camp.nights", "NIGHTS SURVIVED", "ATLATILAN GECE"),
		"value": str(maxi(0, GameState.day - 1)), "color": INK})
	rows.append({"label": _loc("hud.kills", "KILLS", "ÖLDÜRME").to_upper(),
		"value": _format_int(int(round(float(GameState.total_kills) * share))), "color": INK})
	rows.append({"label": _loc("hud.headshots", "HEADSHOTS", "KAFA VURUŞU").to_upper(),
		"value": _format_int(int(round(float(GameState.total_headshots) * share))), "color": INK})
	rows.append({"label": _loc("camp.damage", "DAMAGE", "HASAR").to_upper(),
		"value": _format_int(int(round(float(GameState.total_damage_dealt) * share))),
		"color": BLOOD})
	rows.append({"label": _loc("hud.scrap", "SCRAP EARNED", "HURDA").to_upper(),
		"value": _format_int(int(round(float(GameState.total_scrap_earned) * share))),
		"color": INK})
	return rows


func _node_name(node_id: String) -> String:
	var node: Dictionary = GameData.UPGRADE_TREE.get(node_id, {})
	var key: String = String(node.get("name_key", ""))
	if not key.is_empty() and Loc.has_key(key):
		return Loc.t(key)
	return _pair(TREE_TEXT.get(node_id, {}), "name_en", "name_tr")


func _node_desc(node_id: String) -> String:
	var node: Dictionary = GameData.UPGRADE_TREE.get(node_id, {})
	var key: String = String(node.get("desc_key", ""))
	if not key.is_empty() and Loc.has_key(key):
		return Loc.t(key)
	return _pair(TREE_TEXT.get(node_id, {}), "desc_en", "desc_tr")


func _node_rank_text(node_id: String) -> String:
	return _pair(TREE_TEXT.get(node_id, {}), "rank_en", "rank_tr")


func _node_requirement(node_id: String) -> String:
	var node: Dictionary = GameData.UPGRADE_TREE.get(node_id, {})
	var requires: Array = node.get("requires", [])
	if requires.is_empty():
		return ""
	return String(requires[0])


func _pair(entry: Dictionary, en_key: String, tr_key: String) -> String:
	if Loc.language == "tr":
		var tr_value: String = String(entry.get(tr_key, ""))
		if not tr_value.is_empty():
			return tr_value
	return String(entry.get(en_key, ""))


func _loc(key: String, en: String, tr: String) -> String:
	if not key.is_empty() and Loc.has_key(key):
		return Loc.t(key)
	return tr if Loc.language == "tr" else en


# ------------------------------------------------------------------ assets

func _texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _textures.has(path):
		var cached: Variant = _textures[path]
		if cached is Texture2D:
			return cached as Texture2D
		return null
	var texture: Texture2D = _load_texture(path)
	_textures[path] = texture
	return texture


func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is Texture2D:
			return resource as Texture2D
	var global_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global_path):
		var image: Image = Image.load_from_file(global_path)
		if image != null and not image.is_empty() and image.get_width() > 0:
			return ImageTexture.create_from_image(image)
	return null


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio == null or not audio.has_method("play_ui_click"):
		return
	audio.call("play_ui_click")


# -------------------------------------------------------------------- text

const TREE_TEXT: Dictionary = {
	"dmg_boost": {
		"name_en": "Damage Boost", "name_tr": "Hasar Güçlendirme",
		"desc_en": "Every rank hardens the whole loadout: +12% weapon damage.",
		"desc_tr": "Her kademe tüm donanımı sertleştirir: +%12 silah hasarı.",
		"rank_en": "+12% DAMAGE", "rank_tr": "+%12 HASAR",
	},
	"fire_rate": {
		"name_en": "Fire Rate", "name_tr": "Atış Hızı",
		"desc_en": "Faster trigger work on every weapon in the camp.",
		"desc_tr": "Kamptaki her silahta daha hızlı tetik.",
		"rank_en": "+10% FIRE RATE", "rank_tr": "+%10 ATIŞ HIZI",
	},
	"crit_chance": {
		"name_en": "Crit Chance", "name_tr": "Kritik Şansı",
		"desc_en": "Sharper hits: more crit chance and heavier crit damage.",
		"desc_tr": "Daha keskin vuruşlar: daha çok kritik ve daha ağır kritik hasarı.",
		"rank_en": "+8% CRIT · +20% CRIT DMG", "rank_tr": "+%8 KRİTİK · +%20 KRİTİK HASARI",
	},
	"explosive_unlock": {
		"name_en": "Explosive Rounds", "name_tr": "Patlayıcı Mermi",
		"desc_en": "Unlocks 18% explosive rounds on every bullet fired.",
		"desc_tr": "Sıkılan her kurşunda %18 patlayıcı mermi açar.",
		"rank_en": "UNLOCKS 18% EXPLOSIVE", "rank_tr": "%18 PATLAYICI AÇAR",
	},
	"explosive_power": {
		"name_en": "Explosive Power", "name_tr": "Patlama Gücü",
		"desc_en": "Bigger blasts: proc chance, blast damage and radius all climb.",
		"desc_tr": "Daha büyük patlamalar: tetiklenme, hasar ve yarıçap birlikte artar.",
		"rank_en": "+6% PROC · +25% BLAST", "rank_tr": "+%6 TETİK · +%25 PATLAMA",
	},
	"electric_unlock": {
		"name_en": "Chain Lightning", "name_tr": "Zincir Yıldırım",
		"desc_en": "Unlocks 20% chain lightning that arcs to the next body.",
		"desc_tr": "Bir sonraki gövdeye atlayan %20 zincir yıldırım açar.",
		"rank_en": "UNLOCKS 20% CHAIN", "rank_tr": "%20 ZİNCİR AÇAR",
	},
	"electric_chance": {
		"name_en": "Chain Chance", "name_tr": "Zincir Şansı",
		"desc_en": "Every rank adds 8% chance for the arc to trigger.",
		"desc_tr": "Her kademe arkın tetiklenme şansına %8 ekler.",
		"rank_en": "+8% CHAIN CHANCE", "rank_tr": "+%8 ZİNCİR ŞANSI",
	},
	"electric_chain": {
		"name_en": "Extra Jumps", "name_tr": "Ek Sekme",
		"desc_en": "The lightning jumps to one more target per rank.",
		"desc_tr": "Yıldırım her kademede bir hedefe daha seker.",
		"rank_en": "+1 JUMP", "rank_tr": "+1 SEKME",
	},
	"reload_speed": {
		"name_en": "Reload Speed", "name_tr": "Şarjör Hızı",
		"desc_en": "Hands move faster: 12% quicker reloads per rank.",
		"desc_tr": "Eller hızlanır: kademe başına %12 daha hızlı şarjör.",
		"rank_en": "+12% RELOAD", "rank_tr": "+%12 ŞARJÖR",
	},
	"scrap_gain": {
		"name_en": "Scrap Gain", "name_tr": "Hurda Kazancı",
		"desc_en": "Every night pays better: +20% scrap earned per rank.",
		"desc_tr": "Her gece daha iyi öder: kademe başına +%20 hurda.",
		"rank_en": "+20% SCRAP", "rank_tr": "+%20 HURDA",
	},
	"wall_hp": {
		"name_en": "Barricade HP", "name_tr": "Barikat Canı",
		"desc_en": "Timber, steel and wire: +80 max barricade HP per rank.",
		"desc_tr": "Kalas, çelik ve tel: kademe başına +80 barikat canı.",
		"rank_en": "+80 MAX HP", "rank_tr": "+80 MAKS CAN",
	},
	"wall_regen": {
		"name_en": "Auto Repair", "name_tr": "Oto Tamir",
		"desc_en": "The barricade patches itself during the night, 5 HP per second.",
		"desc_tr": "Barikat gece boyunca kendini onarır, saniyede 5 can.",
		"rank_en": "+5 HP / SEC", "rank_tr": "+5 CAN / SN",
	},
	"turret_unlock": {
		"name_en": "Auto-Turret", "name_tr": "Oto Taret",
		"desc_en": "Bolts the crate turret together for every night.",
		"desc_tr": "Sandık taretini her gece için monte eder.",
		"rank_en": "TURRET DEPLOYED", "rank_tr": "TARET KURULUR",
	},
	"turret_fire": {
		"name_en": "Turret Fire", "name_tr": "Taret Ateşi",
		"desc_en": "Hotter barrels on the turret: +25% rate and damage per rank.",
		"desc_tr": "Taretin namlusu kızar: kademe başına +%25 hız ve hasar.",
		"rank_en": "+25% TURRET RATE & DMG", "rank_tr": "+%25 TARET HIZI VE HASARI",
	},
	"turret_range": {
		"name_en": "Turret Radar", "name_tr": "Taret Radarı",
		"desc_en": "Long-range tracking sensor: +240px turret range per rank.",
		"desc_tr": "Uzun menzilli hedef radarı: kademe başına +240px taret menzili.",
		"rank_en": "+240px TURRET RANGE", "rank_tr": "+240px TARET MENZİLİ",
	},
	"turret_twin": {
		"name_en": "Twin Turret", "name_tr": "İkinci Taret",
		"desc_en": "Deploys a second heavy turret on the lower barricade flank.",
		"desc_tr": "Alt barikat kanadına ikinci bir ağır taret kurar.",
		"rank_en": "2ND TURRET DEPLOYED", "rank_tr": "2. TARET KURULUR",
	},
	"wall_thorns": {
		"name_en": "Barbed Wall", "name_tr": "Dikenli Duvar",
		"desc_en": "Barbed wire bites back: +14 reflect damage and a stun.",
		"desc_tr": "Dikenli tel ısırır: +14 yansıma hasarı ve sersemletme.",
		"rank_en": "+14 REFLECT DMG", "rank_tr": "+14 YANSIMA HASARI",
	},
	"recruit_dax": {
		"name_en": "Recruit Dax", "name_tr": "Dax'ı Al",
		"desc_en": "Dax joins the camp behind the fence with a Tactical SMG.",
		"desc_tr": "Dax, Taktik Hafif Makineli ile çitin arkasında kampa katılır.",
		"rank_en": "DAX · TACTICAL SMG", "rank_tr": "DAX · TAKTİK MAKİNELİ",
	},
	"recruit_mia": {
		"name_en": "Recruit Mia", "name_tr": "Mia'yı Al",
		"desc_en": "Mia climbs the RV roof with a Marksman Rifle and holds overwatch.",
		"desc_tr": "Mia, Nişancı Tüfeği ile RV çatısına çıkıp gözetlemeyi tutar.",
		"rank_en": "MIA · MARKSMAN RIFLE", "rank_tr": "MIA · NİŞANCI TÜFEĞİ",
	},
}


# ------------------------------------------------------------ inner classes

class Plate:
	extends Control

	## Weathered iron plate: flat fill, steel edge, scratches, stains, brackets.

	var fill: Color = Color(0.086, 0.082, 0.082, 0.985)
	var edge: Color = Color(0.243, 0.227, 0.212, 1.0)
	var edge_width: float = 2.0
	var seeds: int = 7
	var scratches: int = 16

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = edge
		style.set_border_width_all(int(maxf(1.0, edge_width)))
		style.set_corner_radius_all(3)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
		style.shadow_size = 6
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		var rng := RandomNumberGenerator.new()
		rng.seed = seeds
		for _index in scratches:
			var start := Vector2(rng.randf_range(6.0, maxf(7.0, size.x - 6.0)),
				rng.randf_range(4.0, maxf(5.0, size.y - 4.0)))
			var length: float = rng.randf_range(10.0, 46.0)
			var tilt: float = rng.randf_range(-0.35, 0.35)
			var end: Vector2 = start + Vector2(length, length * tilt)
			var alpha: float = rng.randf_range(0.03, 0.10)
			var tone: Color = Color(1.0, 0.97, 0.90, alpha) if rng.randf() > 0.45 \
				else Color(0.0, 0.0, 0.0, alpha * 1.6)
			draw_line(start, end, tone, rng.randf_range(0.6, 1.6))
		var stain := Color(0.02, 0.018, 0.016, 0.20)
		draw_circle(Vector2(size.x * 0.22, size.y * 0.78), minf(size.y * 0.16, 26.0), stain)
		draw_circle(Vector2(size.x * 0.81, size.y * 0.22), minf(size.y * 0.12, 20.0), stain)
		var bracket: Color = Color(edge.r, edge.g, edge.b, 0.55)
		var inset: float = 5.0
		var arm: float = minf(14.0, minf(size.x, size.y) * 0.18)
		draw_line(Vector2(inset, inset), Vector2(inset + arm, inset), bracket, 1.4)
		draw_line(Vector2(inset, inset), Vector2(inset, inset + arm), bracket, 1.4)
		draw_line(Vector2(size.x - inset, size.y - inset),
			Vector2(size.x - inset - arm, size.y - inset), bracket, 1.4)
		draw_line(Vector2(size.x - inset, size.y - inset),
			Vector2(size.x - inset, size.y - inset - arm), bracket, 1.4)


class TornPaper:
	extends Control

	## Torn notebook paper: jittered edges, creases, tape strips, blood spatter.

	var paper: Color = Color(0.788, 0.749, 0.639, 1.0)
	var seed_value: int = 3
	var torn_depth: float = 7.0
	var tape: bool = true
	var blood: bool = false

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var points := PackedVector2Array()
		var steps: int = 22
		var width: float = size.x
		var height: float = size.y
		for index in steps:
			var t: float = float(index) / float(steps)
			points.append(Vector2(t * width, rng.randf_range(0.0, torn_depth)))
		for index in steps:
			var t: float = float(index) / float(steps)
			points.append(Vector2(width - rng.randf_range(0.0, torn_depth), t * height))
		for index in steps:
			var t: float = float(index) / float(steps)
			points.append(Vector2(width - t * width, height - rng.randf_range(0.0, torn_depth)))
		for index in steps:
			var t: float = float(index) / float(steps)
			points.append(Vector2(rng.randf_range(0.0, torn_depth), height - t * height))
		draw_colored_polygon(points, paper)
		var outline := PackedVector2Array(points)
		outline.append(points[0])
		draw_polyline(outline, paper.darkened(0.45), 1.4, true)
		var crease: Color = Color(0.45, 0.40, 0.32, 0.18)
		draw_line(Vector2(width * 0.12, height * 0.34), Vector2(width * 0.92, height * 0.30),
			crease, 1.2)
		draw_line(Vector2(width * 0.18, height * 0.72), Vector2(width * 0.88, height * 0.76),
			crease, 1.0)
		for _index in 6:
			var stain := Vector2(rng.randf_range(12.0, width - 12.0),
				rng.randf_range(10.0, height - 10.0))
			draw_circle(stain, rng.randf_range(3.0, 12.0), Color(0.36, 0.30, 0.20, 0.07))
		if blood:
			var origin := Vector2(width * 0.62, height * 0.26)
			draw_circle(origin, 26.0, Color(0.44, 0.06, 0.05, 0.20))
			draw_circle(origin + Vector2(22.0, 12.0), 12.0, Color(0.44, 0.06, 0.05, 0.18))
			draw_circle(origin + Vector2(-24.0, 16.0), 9.0, Color(0.44, 0.06, 0.05, 0.16))
			for index in 3:
				var drip_x: float = origin.x + float(index - 1) * 16.0
				draw_line(Vector2(drip_x, origin.y + 18.0),
					Vector2(drip_x, origin.y + 54.0 + float(index) * 12.0),
					Color(0.44, 0.06, 0.05, 0.20), 3.0)
		if tape:
			var tape_color := Color(0.86, 0.82, 0.68, 0.55)
			draw_colored_polygon(PackedVector2Array([
				Vector2(-8.0, 16.0), Vector2(58.0, 10.0), Vector2(60.0, 30.0),
				Vector2(-6.0, 36.0),
			]), tape_color)
			draw_colored_polygon(PackedVector2Array([
				Vector2(width - 62.0, 12.0), Vector2(width + 6.0, 18.0),
				Vector2(width + 4.0, 38.0), Vector2(width - 64.0, 32.0),
			]), tape_color)


class Meter:
	extends Control

	## Flat bar used for the barricade HP and the weapon stat ratings.

	var ratio: float = 0.5
	var fill: Color = Color(0.960, 0.760, 0.337, 1.0)
	var back: Color = Color(0.09, 0.08, 0.07, 1.0)
	var edge: Color = Color(0.243, 0.227, 0.212, 1.0)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, back, true)
		var clamped: float = clampf(ratio, 0.0, 1.0)
		var filled := Rect2(Vector2.ZERO, Vector2(size.x * clamped, size.y))
		if filled.size.x > 0.5:
			draw_rect(filled, fill, true)
			draw_rect(Rect2(Vector2.ZERO, Vector2(filled.size.x, maxf(1.0, size.y * 0.3))),
				fill.lightened(0.25), true)
		draw_rect(rect, edge, false, 1.0)


class GearGlyph:
	extends Control

	## Fallback gold gear for the scrap counter when icon_scrap.png is missing.

	var tint: Color = Color(0.960, 0.760, 0.337, 1.0)

	func _draw() -> void:
		var center := size * 0.5
		var radius: float = minf(size.x, size.y) * 0.42
		for index in 8:
			var angle: float = TAU * float(index) / 8.0
			var outer := center + Vector2(cos(angle), sin(angle)) * radius
			draw_line(center + Vector2(cos(angle), sin(angle)) * radius * 0.55, outer, tint, 4.0)
		draw_arc(center, radius, 0.0, TAU, 24, tint, 3.0, true)
		draw_circle(center, radius * 0.40, tint)


class Padlock:
	extends Control

	## Small drawn padlock for locked survivor tabs.

	var tint: Color = Color(0.55, 0.55, 0.58, 1.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2(0.0, size.y * 0.42), Vector2(size.x, size.y * 0.58)), tint, true)
		draw_arc(Vector2(size.x * 0.5, size.y * 0.42), size.x * 0.30, PI, TAU, 12, tint, 2.0, true)
		draw_circle(Vector2(size.x * 0.5, size.y * 0.68), 1.6, Color(0.06, 0.06, 0.06, 1.0))


class CampLayer:
	extends Control

	## Camp vista decoration: ground shadows, wooden fence, hotspot glow and the
	## torn grunge straps that sit behind the hotspot labels.

	enum { LAYER_SHADOWS, LAYER_EDGE, LAYER_FENCE }

	signal hotspot_chosen(index: int)
	signal hotspot_hovered(index: int)

	var layer_mode: int = LAYER_FENCE
	var shadow_points: Array[Dictionary] = []
	var hotspots: Array[Rect2] = []
	var straps: Array[Rect2] = []
	var hover_index: int = -1
	var hover_glow: float = 0.0

	func _ready() -> void:
		if layer_mode == LAYER_FENCE:
			mouse_filter = Control.MOUSE_FILTER_STOP
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		match layer_mode:
			LAYER_SHADOWS:
				_draw_shadows()
			LAYER_EDGE:
				_draw_edges()
			LAYER_FENCE:
				_draw_hotspots()
				_draw_straps()

	func _draw_shadows() -> void:
		for entry in shadow_points:
			var point: Vector2 = entry.get("pos", Vector2.ZERO)
			var width: float = float(entry.get("width", 70.0))
			draw_set_transform(Vector2(point.x, point.y), 0.0, Vector2(1.0, 0.32))
			draw_circle(Vector2.ZERO, width * 0.5, Color(0.0, 0.0, 0.0, 0.40))
			draw_circle(Vector2.ZERO, width * 0.34, Color(0.0, 0.0, 0.0, 0.30))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_edges() -> void:
		var bands: Array[Dictionary] = [
			{"rect": Rect2(0.0, 0.0, 1920.0, 130.0), "from": 0.55, "to": 0.0},
			{"rect": Rect2(0.0, 950.0, 1920.0, 130.0), "from": 0.0, "to": 0.55},
			{"rect": Rect2(0.0, 0.0, 130.0, 1080.0), "from": 0.45, "to": 0.0},
			{"rect": Rect2(1790.0, 0.0, 130.0, 1080.0), "from": 0.0, "to": 0.45},
		]
		for band in bands:
			var rect: Rect2 = band.get("rect", Rect2())
			var top_alpha: float = float(band.get("from", 0.0))
			var bottom_alpha: float = float(band.get("to", 0.0))
			var steps: int = 10
			for index in steps:
				var t0: float = float(index) / float(steps)
				var t1: float = float(index + 1) / float(steps)
				var alpha: float = lerpf(top_alpha, bottom_alpha, (t0 + t1) * 0.5)
				var slice := Rect2(rect.position.x, rect.position.y + rect.size.y * t0,
					rect.size.x, rect.size.y / float(steps) + 1.0)
				draw_rect(slice, Color(0.020, 0.024, 0.034, alpha))

	func _draw_fence() -> void:
		var rail := Color(0.20, 0.15, 0.10, 0.95)
		var rail_light := Color(0.30, 0.23, 0.15, 0.95)
		var left: float = 700.0
		var right: float = 1560.0
		var top: float = 676.0
		var bottom: float = 748.0
		draw_rect(Rect2(left, top, right - left, 8.0), rail)
		draw_rect(Rect2(left, top + 3.0, right - left, 3.0), rail_light)
		draw_rect(Rect2(left, bottom - 18.0, right - left, 7.0), rail)
		var x: float = left
		while x <= right:
			draw_rect(Rect2(x, top - 6.0, 9.0, bottom - top + 16.0), rail)
			draw_rect(Rect2(x + 1.0, top - 4.0, 2.0, bottom - top + 12.0), rail_light)
			x += 46.0
		draw_rect(Rect2(left, bottom + 4.0, right - left, 5.0), Color(0.0, 0.0, 0.0, 0.35))

	func _draw_hotspots() -> void:
		for index in hotspots.size():
			var rect: Rect2 = hotspots[index]
			var strength: float = clampf(hover_glow, 0.0, 1.0) if index == hover_index else 0.0
			if strength > 0.02:
				draw_rect(rect.grow(6.0), Color(0.898, 0.235, 0.176, 0.10 * strength), true)
				draw_rect(rect, Color(0.898, 0.235, 0.176, 0.06 * strength), true)
			var edge_color: Color = Color(0.898, 0.235, 0.176, 0.22)
			if strength > 0.02:
				edge_color = Color(0.898, 0.235, 0.176, 0.50 + 0.45 * strength)
			var arm: float = 30.0
			var inset: float = 4.0
			_draw_bracket(rect.position + Vector2(inset, inset), arm, edge_color, 1.0, 1.0)
			_draw_bracket(Vector2(rect.end.x - inset, rect.position.y + inset), arm, edge_color,
				-1.0, 1.0)
			_draw_bracket(Vector2(rect.position.x + inset, rect.end.y - inset), arm, edge_color,
				1.0, -1.0)
			_draw_bracket(rect.end - Vector2(inset, inset), arm, edge_color, -1.0, -1.0)

	func _draw_bracket(corner: Vector2, arm: float, color: Color, dir_x: float,
			dir_y: float) -> void:
		draw_line(corner, corner + Vector2(arm * dir_x, 0.0), color, 2.0, true)
		draw_line(corner, corner + Vector2(0.0, arm * dir_y), color, 2.0, true)

	func _draw_straps() -> void:
		for index in straps.size():
			var rect: Rect2 = straps[index]
			var strength: float = clampf(hover_glow, 0.0, 1.0) if index == hover_index else 0.0
			var rng := RandomNumberGenerator.new()
			rng.seed = 400 + index * 31
			var points := PackedVector2Array()
			var steps: int = 8
			for step in steps:
				var t: float = float(step) / float(steps)
				points.append(rect.position + Vector2(t * rect.size.x, rng.randf_range(0.0, 3.0)))
			for step in steps:
				var t: float = float(step) / float(steps)
				points.append(rect.position + Vector2(rect.size.x - rng.randf_range(0.0, 3.0),
					t * rect.size.y))
			for step in steps:
				var t: float = float(step) / float(steps)
				points.append(rect.position + Vector2(rect.size.x - t * rect.size.x,
					rect.size.y - rng.randf_range(0.0, 3.0)))
			for step in steps:
				var t: float = float(step) / float(steps)
				points.append(rect.position + Vector2(rng.randf_range(0.0, 3.0),
					rect.size.y - t * rect.size.y))
			var tint: Color = Color(0.055, 0.050, 0.046, 0.900 + 0.060 * strength)
			draw_colored_polygon(points, tint)
			var outline := PackedVector2Array(points)
			outline.append(points[0])
			draw_polyline(outline, Color(0.60, 0.16, 0.12, 0.55 + 0.35 * strength), 1.6, true)
			draw_rect(Rect2(rect.position.x + 8.0, rect.position.y + rect.size.y - 5.0,
				34.0, 2.0), Color(0.96, 0.76, 0.34, 0.70))

	func _gui_input(event: InputEvent) -> void:
		if layer_mode != LAYER_FENCE:
			return
		if event is InputEventMouseMotion:
			var motion := event as InputEventMouseMotion
			var hovered: int = _hit(motion.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 else Control.CURSOR_ARROW
			if hovered != hover_index:
				hover_index = hovered
				hotspot_hovered.emit(hovered)
				queue_redraw()
			return
		if event is InputEventMouseButton:
			var click := event as InputEventMouseButton
			if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
				var hit: int = _hit(click.position)
				if hit >= 0:
					hotspot_chosen.emit(hit)
					accept_event()

	func _hit(point: Vector2) -> int:
		for index in straps.size():
			if (straps[index] as Rect2).grow(4.0).has_point(point):
				return index
		for index in hotspots.size():
			if (hotspots[index] as Rect2).has_point(point):
				return index
		return -1

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and hover_index != -1:
			hover_index = -1
			hotspot_hovered.emit(-1)
			queue_redraw()


class TreeCanvas:
	extends Control

	## Dark slate canvas that draws the crimson orthogonal pipes between
	## prerequisite and child nodes, plus the 17 framed icon nodes.

	const NODE_GOLD := Color(0.960, 0.760, 0.337, 1.0)
	const NODE_CRIMSON := Color(0.898, 0.235, 0.176, 1.0)

	signal node_chosen(node_id: String)
	signal node_hovered(node_id: String)

	var nodes: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var selected_id: String = ""
	var hovered_id: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		_draw_slate()
		for edge in edges:
			_draw_pipe(edge)
		for entry in nodes:
			_draw_node(entry)

	func _draw_slate() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.047, 0.047, 0.055, 1.0), true)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8123
		for _index in 70:
			var start := Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y))
			var length: float = rng.randf_range(20.0, 120.0)
			var angle: float = rng.randf_range(-0.6, 0.6)
			var end := start + Vector2(length, length * angle)
			draw_line(start, end, Color(1.0, 0.98, 0.94, rng.randf_range(0.012, 0.05)),
				rng.randf_range(0.6, 1.8))
		for _index in 8:
			draw_circle(Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y)),
				rng.randf_range(20.0, 70.0), Color(0.0, 0.0, 0.0, 0.10))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.10, 0.08, 0.55), false, 1.5)

	func _draw_pipe(edge: Dictionary) -> void:
		var from: Vector2 = edge.get("from", Vector2.ZERO)
		var to: Vector2 = edge.get("to", Vector2.ZERO)
		var active: bool = bool(edge.get("active", false))
		var half: bool = bool(edge.get("half", false))
		var points := _pipe_points(from, to)
		draw_polyline(points, Color(0.015, 0.014, 0.016, 0.95), 9.0, true)
		var core := Color(0.322, 0.180, 0.168, 0.85)
		if active:
			core = Color(0.972, 0.320, 0.235, 1.0)
		elif half:
			core = Color(0.612, 0.180, 0.145, 0.95)
		draw_polyline(points, core, 3.6, true)
		if active:
			draw_polyline(points, Color(0.972, 0.320, 0.235, 0.20), 9.0, true)
		for index in points.size():
			draw_circle(points[index], 4.2, Color(0.026, 0.024, 0.026, 1.0))
			draw_circle(points[index], 2.2, core)

	func _pipe_points(from: Vector2, to: Vector2) -> PackedVector2Array:
		var points := PackedVector2Array()
		points.append(from)
		if absf(from.y - to.y) > 1.0 and absf(from.x - to.x) > 1.0:
			points.append(Vector2(to.x, from.y))
		points.append(to)
		return points

	func _draw_node(entry: Dictionary) -> void:
		var node_id: String = String(entry.get("id", ""))
		var center: Vector2 = entry.get("center", Vector2.ZERO)
		var level: int = int(entry.get("level", 0))
		var unlocked: bool = bool(entry.get("unlocked", false))
		var affordable: bool = bool(entry.get("affordable", false))
		var active: bool = level > 0
		var selected: bool = node_id == selected_id
		var hovered: bool = node_id == hovered_id
		var icon := Rect2(center - Vector2(40.0, 40.0), Vector2(80.0, 80.0))
		if active:
			draw_rect(icon.grow(12.0), Color(0.898, 0.235, 0.176, 0.10), true)
			draw_rect(icon.grow(7.0), Color(0.898, 0.235, 0.176, 0.16), true)
			draw_rect(icon.grow(3.0), Color(0.898, 0.235, 0.176, 0.24), true)
		draw_rect(icon.grow(4.0), Color(0.035, 0.033, 0.036, 1.0), true)
		var border := Color(0.451, 0.427, 0.400, 1.0)
		var width: float = 2.0
		if not unlocked:
			border = Color(0.235, 0.227, 0.220, 1.0)
		elif affordable:
			border = NODE_GOLD
			width = 3.0
		elif active:
			border = NODE_CRIMSON
			width = 2.5
		if selected:
			border = NODE_GOLD
			width = 3.5
		if hovered:
			width += 1.0
		draw_rect(icon.grow(2.0), border, false, width)
		var texture: Variant = entry.get("texture", null)
		if texture is Texture2D:
			var modulate := Color(1.0, 1.0, 1.0, 1.0)
			if not unlocked:
				modulate = Color(0.34, 0.34, 0.36, 1.0)
			elif not active and not affordable:
				modulate = Color(0.62, 0.61, 0.58, 1.0)
			draw_texture_rect(texture as Texture2D, icon, false, modulate)
		else:
			draw_rect(icon, Color(0.10, 0.10, 0.11, 1.0), true)
			draw_circle(center, 12.0, Color(0.55, 0.50, 0.36, 1.0))
		if not unlocked:
			var lock_center := center + Vector2(26.0, -26.0)
			draw_circle(lock_center, 9.0, Color(0.06, 0.06, 0.07, 0.92))
			draw_rect(Rect2(lock_center + Vector2(-4.0, -1.0), Vector2(8.0, 6.0)),
				Color(0.62, 0.60, 0.57, 1.0), true)
			draw_arc(lock_center + Vector2(0.0, -1.0), 3.0, PI, TAU, 8,
				Color(0.62, 0.60, 0.57, 1.0), 1.4, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var motion := event as InputEventMouseMotion
			var hovered: String = _hit(motion.position)
			if hovered != hovered_id:
				hovered_id = hovered
				node_hovered.emit(hovered)
				queue_redraw()
			return
		if event is InputEventMouseButton:
			var click := event as InputEventMouseButton
			if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
				var hit: String = _hit(click.position)
				if not hit.is_empty():
					node_chosen.emit(hit)
					accept_event()

	func _hit(point: Vector2) -> String:
		for entry in nodes:
			var center: Vector2 = entry.get("center", Vector2.ZERO)
			var rect := Rect2(center - Vector2(64.0, 58.0), Vector2(128.0, 116.0))
			if rect.has_point(point):
				return String(entry.get("id", ""))
		return ""

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and not hovered_id.is_empty():
			hovered_id = ""
			node_hovered.emit("")
			queue_redraw()


class WeaponAttachPreview extends Control:
	const UI_MOUNTS_PATH := "res://assets/wto/survivor_rig/weapon_ui_mounts.json"
	static var _ui_mounts_cache: Dictionary = {}

	var weapon_id: String = "pistol"
	var show_laser_beam: bool = false

	func configure(p_weapon_id: String, p_show_beam: bool) -> void:
		weapon_id = p_weapon_id
		show_laser_beam = p_show_beam
		queue_redraw()

	static func _load_ui_mounts() -> Dictionary:
		if not _ui_mounts_cache.is_empty():
			return _ui_mounts_cache
		if not FileAccess.file_exists(UI_MOUNTS_PATH):
			return {}
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UI_MOUNTS_PATH))
		if parsed is Dictionary:
			_ui_mounts_cache = parsed as Dictionary
		return _ui_mounts_cache

	func _draw() -> void:
		var installed: Dictionary = {
			"laser": GameState.has_attachment(weapon_id, "laser"),
			"red_dot": GameState.has_attachment(weapon_id, "red_dot"),
			"flash_hider": GameState.has_attachment(weapon_id, "flash_hider"),
			"extended_mag": GameState.has_attachment(weapon_id, "extended_mag"),
			"heavy_barrel": GameState.has_attachment(weapon_id, "heavy_barrel"),
		}
		var any_on: bool = false
		for v in installed.values():
			if bool(v):
				any_on = true
				break
		if not any_on:
			return
		var all_mounts: Dictionary = _load_ui_mounts()
		if not all_mounts.has(weapon_id) or not (all_mounts[weapon_id] is Dictionary):
			return
		var raw: Dictionary = all_mounts[weapon_id] as Dictionary
		# Match TextureRect STRETCH_KEEP_ASPECT_CENTERED for 320x180 weapon icon inside self.size
		var aspect: float = 320.0 / 180.0
		var draw_w: float = size.x
		var draw_h: float = draw_w / aspect
		if draw_h > size.y:
			draw_h = size.y
			draw_w = draw_h * aspect
		var off := Vector2((size.x - draw_w) * 0.5, (size.y - draw_h) * 0.5)
		var mounts_px: Dictionary = {}
		for mkey in ["red_dot", "laser", "flash_hider", "extended_mag", "heavy_barrel"]:
			var pt: Variant = raw.get(mkey, null)
			if pt is Array and (pt as Array).size() >= 2:
				mounts_px[mkey] = off + Vector2(float((pt as Array)[0]) * draw_w, float((pt as Array)[1]) * draw_h)
		var unit_s: float = draw_w / 220.0
		WtoSurvivor.draw_weapon_attachments(self, weapon_id, installed, mounts_px, 0.0, unit_s, show_laser_beam)
