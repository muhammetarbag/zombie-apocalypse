class_name WtoHud
extends CanvasLayer

## Minimal Wipe Them Out! HUD for the 1280x720 isometric diorama.
##
## Layout contract:
##   top-left      scrap icon + count + golden +N popups + day/wave/kill strip
##   top-right     Auto-Aim toggle (Tab), TR / US flag pair, Settings
##   bottom-center crimson / iron barricade HP + wave progress bar
##   bottom-left   active weapon card (name, mag / reserve, reload, slots)
##   center        red Gate Boss banner with the skull icon
##   everywhere    reactive crosshair that hides behind any overlay
##
## The HUD is PROCESS_MODE_ALWAYS so its buttons keep working while the battle
## tree is paused behind the pause menu, the settings card or the intel dossier.
## Every texture goes through ResourceLoader first and falls back to a
## procedurally drawn icon, so a missing PNG never breaks a run.

signal settings_requested()
signal auto_aim_toggled(enabled: bool)
signal slot_selected(slot_index: int)
signal throwable_requested(kind: String)

const LAYER_INDEX := 10

const ICON_SCRAP := "res://assets/wto/icon_scrap.png"
const ICON_SKULL := "res://assets/wto/icon_skull.png"
const ICON_CROSSHAIR := "res://assets/wto/icon_crosshair.png"
const FLAG_TR := "res://assets/ui/flags/tr.png"
const FLAG_US := "res://assets/ui/flags/us.png"

const BG_DEEP := Color(0.040, 0.038, 0.036, 0.88)
const BG_IRON := Color(0.085, 0.079, 0.074, 0.94)
const EDGE_IRON := Color(0.44, 0.38, 0.31, 0.55)
const EDGE_HOT := Color(0.66, 0.22, 0.18, 0.85)
const CRIMSON := Color(0.72, 0.13, 0.11, 0.96)
const CRIMSON_DEEP := Color(0.30, 0.045, 0.040, 0.96)
const GOLD := Color(0.98, 0.75, 0.32, 1.0)
const TEXT_MAIN := Color(0.94, 0.93, 0.90, 1.0)
const TEXT_DIM := Color(0.62, 0.60, 0.56, 1.0)

var _root: Control = null

var _scrap_icon: TextureRect = null
var _scrap_label: Label = null
var _scrap_caption: Label = null
var _scrap_box: Control = null
var _day_label: Label = null
var _wave_label: Label = null
var _kills_label: Label = null
var _allies_label: Label = null
var _turret_label: Label = null

var _auto_aim_button: Button = null
var _settings_button: Button = null
var _flag_panels: Dictionary = {}

var _bar: BarricadeBar = null

var _weapon_card: PanelContainer = null
var _weapon_name: Label = null
var _weapon_meta: Label = null
var _ammo_label: Label = null
var _reload_track: ColorRect = null
var _reload_fill: ColorRect = null
var _reload_label: Label = null
var _slot_buttons: Array[Button] = []
var _slot_active: int = 0

var _tactical_panel: PanelContainer = null
var _tactical_caption: Label = null
var _grenade_btn: Button = null
var _molotov_btn: Button = null

var _boss_banner: Control = null
var _boss_title: Label = null
var _boss_name: Label = null
var _boss_sub: Label = null
var _boss_icon: TextureRect = null
var _boss_tween: Tween = null

var _boss_bar_panel: PanelContainer = null
var _boss_bar_name: Label = null
var _boss_bar_phase: Label = null
var _boss_bar_hp_lbl: Label = null
var _boss_bar_fill: ColorRect = null

var _wave_banner: Control = null
var _wave_title: Label = null
var _wave_sub: Label = null
var _wave_tween: Tween = null

var _combo_panel: PanelContainer = null
var _combo_label: Label = null
var _combo_bar: ColorRect = null

var _ach_panel: PanelContainer = null
var _ach_label: Label = null
var _ach_tween: Tween = null

var _crosshair: Crosshair = null

var _auto_aim_state: bool = false
var _state: Dictionary = {}
var _scrap_value: int = 0
var _popup_serial: int = 0


func _ready() -> void:
	layer = LAYER_INDEX
	process_mode = Node.PROCESS_MODE_ALWAYS

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_scrap_counter()
	_build_top_right()
	_build_barricade_bar()
	_build_weapon_card()
	_build_tactical_belt()
	_build_boss_health_bar()
	_build_boss_banner()
	_build_wave_banner()
	_build_combo_badge()
	_build_achievement_toast()
	_build_controls_hint()
	_build_crosshair()
	_apply_texts()

	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("state_changed"):
		var callback: Callable = Callable(self, "_on_game_state_changed")
		if not gs.is_connected("state_changed", callback):
			gs.connect("state_changed", callback)
	if gs != null and gs.has_signal("achievement_unlocked"):
		var ach_cb: Callable = Callable(self, "show_achievement_toast")
		if not gs.is_connected("achievement_unlocked", ach_cb):
			gs.connect("achievement_unlocked", ach_cb)


func _exit_tree() -> void:
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("state_changed"):
		var callback: Callable = Callable(self, "_on_game_state_changed")
		if gs.is_connected("state_changed", callback):
			gs.disconnect("state_changed", callback)
	if gs != null and gs.has_signal("achievement_unlocked"):
		var ach_cb: Callable = Callable(self, "show_achievement_toast")
		if gs.is_connected("achievement_unlocked", ach_cb):
			gs.disconnect("achievement_unlocked", ach_cb)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# ------------------------------------------------------------------ public API

func update_state(data: Dictionary) -> void:
	_state = data
	var scrap: int = int(data.get("scrap", 0))
	var day: int = int(data.get("day", 1))
	var kills: int = int(data.get("kills", 0))
	var headshots: int = int(data.get("headshots", 0))
	var allies: int = int(data.get("allies_count", 0))
	var wave: int = int(data.get("wave", 1))
	var wave_count: int = int(data.get("wave_count", data.get("total_wave", 1)))
	var remaining: int = int(data.get("remaining", 0))
	var wave_progress: float = float(data.get("wave_progress", 0.0))
	var hp: float = float(data.get("barricade_hp", 0.0))
	var hp_max: float = float(data.get("barricade_max_hp", 1.0))
	var turret_active: bool = bool(data.get("turret_active", false))

	_scrap_value = scrap
	if _scrap_label != null:
		_scrap_label.text = str(scrap)
	if _day_label != null:
		_day_label.text = Loc.t("wto.day_strip", [maxi(1, day)])
	if _wave_label != null:
		_wave_label.text = Loc.t("wto.wave_of", [maxi(1, wave), maxi(1, wave_count)])
	if _kills_label != null:
		var head_tag: String = "  ·  %s %d" % [Loc.t("hud.headshots"), headshots] if headshots > 0 else ""
		_kills_label.text = Loc.t("wto.kills_strip", [kills]) + head_tag
	if _allies_label != null:
		_allies_label.text = Loc.t("wto.allies", [allies])
	if _turret_label != null:
		_turret_label.text = Loc.t("wto.turret") if turret_active else Loc.t("wto.turret_offline")
		_turret_label.add_theme_color_override("font_color", GOLD if turret_active else TEXT_DIM.darkened(0.25))

	if _bar != null:
		_bar.hp_value = int(round(hp))
		_bar.hp_max = maxi(1, int(round(hp_max)))
		_bar.hp_ratio = clampf(hp / maxf(hp_max, 1.0), 0.0, 1.0)
		_bar.wave_ratio = clampf(wave_progress, 0.0, 1.0) if wave_progress > 0.0 \
			else _remaining_ratio(remaining, int(data.get("wave_total", 0)))
		_bar.wave_text = Loc.t("wto.wave_of", [maxi(1, wave), maxi(1, wave_count)])
		_bar.caption_text = Loc.t("wto.barricade_caption")
		_bar.queue_redraw()

	_update_weapon_card(data)
	_update_tactical_belt(data)
	_update_boss_health_bar(data)

	var aim: bool = bool(data.get("auto_aim", false))
	if aim != _auto_aim_state:
		_auto_aim_state = aim
		_refresh_auto_aim_button()

	var combo_count: int = int(data.get("combo_count", 0))
	var combo_mult: float = float(data.get("combo_mult", 1.0))
	var combo_ratio: float = clampf(float(data.get("combo_ratio", 0.0)), 0.0, 1.0)
	if _combo_panel != null and is_instance_valid(_combo_panel):
		_combo_panel.visible = combo_count >= 2
		if combo_count >= 2:
			if _combo_label != null:
				_combo_label.text = Loc.t("combo.badge", [combo_mult, combo_count])
				_combo_label.add_theme_color_override("font_color",
					Color(1.0, 0.36, 0.24) if combo_count >= 10 else GOLD)
			if _combo_bar != null:
				_combo_bar.anchor_right = combo_ratio
				_combo_bar.color = Color(1.0, 0.34, 0.22, 0.95) if combo_count >= 10 else GOLD


func show_achievement_toast(ach_id: String, reward: int) -> void:
	if _ach_panel == null or not is_instance_valid(_ach_panel):
		return
	var info: Dictionary = GameData.ACHIEVEMENTS.get(ach_id, {})
	var ach_name: String = Loc.t(String(info.get("name_key", ach_id)))
	if _ach_label != null:
		_ach_label.text = Loc.t("ach.unlocked_toast", [ach_name, reward])
	if _ach_tween != null and _ach_tween.is_valid():
		_ach_tween.kill()
	_ach_panel.visible = true
	_ach_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_ach_tween = create_tween()
	_ach_tween.tween_property(_ach_panel, "modulate:a", 1.0, 0.18)
	_ach_tween.tween_interval(3.0)
	_ach_tween.tween_property(_ach_panel, "modulate:a", 0.0, 0.45)
	_ach_tween.tween_callback(_ach_panel.hide)


func popup_scrap(amount: int) -> void:
	if amount <= 0 or _scrap_box == null or not is_instance_valid(_scrap_box):
		return
	var popup := Label.new()
	popup.text = "+%d" % amount
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_theme_font_size_override("font_size", 20)
	popup.add_theme_color_override("font_color", GOLD)
	popup.add_theme_color_override("font_outline_color", Color(0.16, 0.09, 0.02, 0.95))
	popup.add_theme_constant_override("outline_size", 6)
	_root.add_child(popup)

	_popup_serial += 1
	var jitter: float = float((_popup_serial * 37) % 19) - 9.0
	var anchor_ctrl: Control = _scrap_label if (_scrap_label != null and is_instance_valid(_scrap_label)) else _scrap_box
	var anchor_rect: Rect2 = anchor_ctrl.get_global_rect()
	var origin: Vector2 = Vector2(anchor_rect.position.x + minf(anchor_rect.size.x, 120.0) + 14.0,
		anchor_rect.position.y + anchor_rect.size.y * 0.35 + jitter)
	popup.position = origin
	popup.scale = Vector2(0.72, 0.72)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(popup, "position", origin + Vector2(18.0, -46.0), 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "scale", Vector2(1.06, 1.06), 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.85).set_delay(0.28)
	tw.tween_callback(popup.queue_free).set_delay(1.20)


func show_boss_banner(boss_name: String = "") -> void:
	if _boss_banner == null:
		return
	var display_name: String = boss_name
	if display_name.is_empty():
		display_name = Loc.t("zombie.boss.name")
	if _boss_title != null:
		_boss_title.text = Loc.t("wto.boss_incoming")
	if _boss_name != null:
		_boss_name.text = display_name.to_upper()
	if _boss_sub != null:
		_boss_sub.text = Loc.t("wto.boss_banner_sub")
	if _boss_tween != null and _boss_tween.is_valid():
		_boss_tween.kill()
	_boss_banner.visible = true
	_boss_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_boss_banner.pivot_offset = _boss_banner.size * 0.5
	_boss_banner.scale = Vector2(0.86, 0.86)

	_boss_tween = create_tween()
	_boss_tween.set_parallel(true)
	_boss_tween.tween_property(_boss_banner, "modulate:a", 1.0, 0.16)
	_boss_tween.tween_property(_boss_banner, "scale", Vector2.ONE, 0.34) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_boss_tween.chain().tween_interval(2.9)
	_boss_tween.chain().tween_property(_boss_banner, "modulate:a", 0.0, 0.42)
	_boss_tween.chain().tween_callback(_boss_banner.hide)


func show_wave_banner(title: String, subtitle: String,
		color: Color = Color(0.95, 0.78, 0.35)) -> void:
	if _wave_banner == null:
		return
	if _wave_title != null:
		_wave_title.text = title
		_wave_title.add_theme_color_override("font_color", color)
	if _wave_sub != null:
		_wave_sub.text = subtitle
	if _wave_tween != null and _wave_tween.is_valid():
		_wave_tween.kill()
	_wave_banner.visible = true
	_wave_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_wave_banner.pivot_offset = _wave_banner.size * 0.5
	_wave_banner.scale = Vector2(0.94, 0.94)

	_wave_tween = create_tween()
	_wave_tween.set_parallel(true)
	_wave_tween.tween_property(_wave_banner, "modulate:a", 1.0, 0.14)
	_wave_tween.tween_property(_wave_banner, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_wave_tween.chain().tween_interval(1.5)
	_wave_tween.chain().tween_property(_wave_banner, "modulate:a", 0.0, 0.34)
	_wave_tween.chain().tween_callback(_wave_banner.hide)


func set_crosshair_pos(screen_pos: Vector2, spread_px: float, locked: bool,
		visible_flag: bool) -> void:
	if _crosshair == null:
		return
	_crosshair.spread = maxf(2.0, spread_px)
	_crosshair.locked = locked
	_crosshair.live = visible_flag
	_crosshair.visible = visible_flag
	_crosshair.position = (screen_pos - _crosshair.size * 0.5).round()
	_crosshair.queue_redraw()


func get_scrap_counter_pos() -> Vector2:
	if _scrap_box != null and is_instance_valid(_scrap_box):
		return _scrap_box.get_global_rect().get_center()
	return Vector2(96.0, 46.0)


func _build_combo_badge() -> void:
	_combo_panel = PanelContainer.new()
	_combo_panel.name = "HeadshotComboBadge"
	_combo_panel.anchor_left = 0.0
	_combo_panel.anchor_right = 0.0
	_combo_panel.anchor_top = 0.0
	_combo_panel.anchor_bottom = 0.0
	_combo_panel.offset_left = 18.0
	_combo_panel.offset_top = 104.0
	_combo_panel.offset_right = 330.0
	_combo_panel.offset_bottom = 148.0
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.06, 0.03, 0.90)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	_combo_panel.add_theme_stylebox_override("panel", st)
	_root.add_child(_combo_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.add_child(vbox)

	_combo_label = Label.new()
	_combo_label.text = ""
	_combo_label.add_theme_font_size_override("font_size", 14)
	_combo_label.add_theme_color_override("font_color", GOLD)
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_combo_label)

	var track := Control.new()
	track.custom_minimum_size = Vector2(280.0, 5.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(track)

	var bg := ColorRect.new()
	bg.color = Color(0.18, 0.16, 0.14, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bg)

	_combo_bar = ColorRect.new()
	_combo_bar.color = GOLD
	_combo_bar.anchor_left = 0.0
	_combo_bar.anchor_top = 0.0
	_combo_bar.anchor_bottom = 1.0
	_combo_bar.anchor_right = 1.0
	_combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_combo_bar)


func _build_achievement_toast() -> void:
	_ach_panel = PanelContainer.new()
	_ach_panel.name = "AchievementToast"
	_ach_panel.anchor_left = 0.5
	_ach_panel.anchor_right = 0.5
	_ach_panel.anchor_top = 0.0
	_ach_panel.anchor_bottom = 0.0
	_ach_panel.offset_left = -330.0
	_ach_panel.offset_right = 330.0
	_ach_panel.offset_top = 14.0
	_ach_panel.offset_bottom = 58.0
	_ach_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ach_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.10, 0.03, 0.96)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(5)
	st.content_margin_left = 14.0
	st.content_margin_right = 14.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	_ach_panel.add_theme_stylebox_override("panel", st)
	_root.add_child(_ach_panel)

	_ach_label = Label.new()
	_ach_label.text = ""
	_ach_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ach_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ach_label.add_theme_font_size_override("font_size", 14)
	_ach_label.add_theme_color_override("font_color", GOLD)
	_ach_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ach_panel.add_child(_ach_label)


# -------------------------------------------------------------------- builders

func _build_scrap_counter() -> void:
	var holder := VBoxContainer.new()
	holder.name = "TopLeft"
	holder.anchor_left = 0.0
	holder.anchor_right = 0.0
	holder.anchor_top = 0.0
	holder.anchor_bottom = 0.0
	holder.offset_left = 18.0
	holder.offset_top = 14.0
	holder.offset_right = 470.0
	holder.offset_bottom = 96.0
	holder.add_theme_constant_override("separation", 6)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)

	var row := HBoxContainer.new()
	row.name = "ScrapRow"
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)

	var icon_wrap := Control.new()
	icon_wrap.name = "ScrapAnchor"
	icon_wrap.custom_minimum_size = Vector2(40.0, 40.0)
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_wrap)

	_scrap_icon = TextureRect.new()
	_scrap_icon.name = "ScrapIcon"
	_scrap_icon.texture = _load_texture(ICON_SCRAP)
	if _scrap_icon.texture == null:
		_scrap_icon.texture = _make_scrap_icon()
	_scrap_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrap_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scrap_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrap_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.add_child(_scrap_icon)

	_scrap_box = row

	var text_box := VBoxContainer.new()
	text_box.add_theme_constant_override("separation", -4)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)

	_scrap_caption = _make_label("SCRAP", 9, TEXT_DIM)
	text_box.add_child(_scrap_caption)

	_scrap_label = _make_label("0", 34, GOLD)
	_scrap_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.02, 0.9))
	_scrap_label.add_theme_constant_override("outline_size", 6)
	text_box.add_child(_scrap_label)

	var strip := PanelContainer.new()
	strip.name = "StateStrip"
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	strip.add_theme_stylebox_override("panel", _panel_style(BG_DEEP, EDGE_IRON, 3, 1))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(strip)

	var strip_margin := MarginContainer.new()
	strip_margin.add_theme_constant_override("margin_left", 9)
	strip_margin.add_theme_constant_override("margin_right", 9)
	strip_margin.add_theme_constant_override("margin_top", 4)
	strip_margin.add_theme_constant_override("margin_bottom", 4)
	strip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(strip_margin)

	var strip_row := HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 10)
	strip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_margin.add_child(strip_row)

	_day_label = _make_label("DAY 1", 11, TEXT_MAIN)
	_wave_label = _make_label("WAVE 1/3", 11, CRIMSON.lightened(0.35))
	_kills_label = _make_label("0 KILLS", 11, TEXT_MAIN)
	_allies_label = _make_label("0 SURVIVORS", 11, TEXT_DIM)
	_turret_label = _make_label("TURRET", 11, TEXT_DIM)
	var strip_labels: Array[Label] = [_day_label, _wave_label, _kills_label, _allies_label,
		_turret_label]
	for index in strip_labels.size():
		strip_row.add_child(strip_labels[index])
		if index < strip_labels.size() - 1:
			strip_row.add_child(_make_label("·", 11, TEXT_DIM.darkened(0.35)))


func _build_top_right() -> void:
	var holder := HBoxContainer.new()
	holder.name = "TopRight"
	holder.anchor_left = 1.0
	holder.anchor_right = 1.0
	holder.anchor_top = 0.0
	holder.anchor_bottom = 0.0
	holder.offset_left = -486.0
	holder.offset_right = -18.0
	holder.offset_top = 14.0
	holder.offset_bottom = 62.0
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.add_theme_constant_override("separation", 8)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)

	_auto_aim_button = Button.new()
	_auto_aim_button.name = "AutoAimButton"
	_auto_aim_button.custom_minimum_size = Vector2(150.0, 38.0)
	_auto_aim_button.focus_mode = Control.FOCUS_NONE
	_auto_aim_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_auto_aim_button.add_theme_font_size_override("font_size", 11)
	_auto_aim_button.add_theme_constant_override("outline_size", 0)
	_auto_aim_button.pressed.connect(_on_auto_aim_pressed)
	holder.add_child(_auto_aim_button)

	var flag_wrap := PanelContainer.new()
	flag_wrap.name = "LanguageSwitcher"
	flag_wrap.add_theme_stylebox_override("panel", _panel_style(BG_IRON, EDGE_IRON, 4, 1))
	flag_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(flag_wrap)

	var flag_margin := MarginContainer.new()
	flag_margin.add_theme_constant_override("margin_left", 5)
	flag_margin.add_theme_constant_override("margin_right", 5)
	flag_margin.add_theme_constant_override("margin_top", 6)
	flag_margin.add_theme_constant_override("margin_bottom", 6)
	flag_wrap.add_child(flag_margin)

	var flag_row := HBoxContainer.new()
	flag_row.add_theme_constant_override("separation", 4)
	flag_margin.add_child(flag_row)
	flag_row.add_child(_flag_button("tr", FLAG_TR, "TR"))
	flag_row.add_child(_flag_button("en", FLAG_US, "EN"))

	_settings_button = Button.new()
	_settings_button.name = "SettingsButton"
	_settings_button.custom_minimum_size = Vector2(104.0, 38.0)
	_settings_button.focus_mode = Control.FOCUS_NONE
	_settings_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_button.add_theme_font_size_override("font_size", 11)
	_settings_button.add_theme_stylebox_override("normal", _panel_style(BG_IRON, EDGE_IRON, 4, 1))
	_settings_button.add_theme_stylebox_override("hover", _panel_style(BG_IRON.lightened(0.10), GOLD, 4, 1))
	_settings_button.add_theme_stylebox_override("pressed", _panel_style(BG_IRON.darkened(0.15), GOLD, 4, 1))
	_settings_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_settings_button.add_theme_color_override("font_color", TEXT_MAIN)
	_settings_button.add_theme_color_override("font_hover_color", GOLD)
	_settings_button.pressed.connect(_on_settings_pressed)
	holder.add_child(_settings_button)


func _build_barricade_bar() -> void:
	_bar = BarricadeBar.new()
	_bar.name = "BarricadeBar"
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_left = -330.0
	_bar.offset_right = 330.0
	_bar.offset_top = -100.0
	_bar.offset_bottom = -16.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar)


func _build_weapon_card() -> void:
	_weapon_card = PanelContainer.new()
	_weapon_card.name = "WeaponCard"
	_weapon_card.anchor_left = 0.0
	_weapon_card.anchor_right = 0.0
	_weapon_card.anchor_top = 1.0
	_weapon_card.anchor_bottom = 1.0
	_weapon_card.offset_left = 18.0
	_weapon_card.offset_right = 336.0
	_weapon_card.offset_top = -114.0
	_weapon_card.offset_bottom = -16.0
	_weapon_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_weapon_card.add_theme_stylebox_override("panel", _panel_style(BG_DEEP, EDGE_IRON, 4, 1))
	_root.add_child(_weapon_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_card.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)

	_weapon_name = _make_label("", 14, TEXT_MAIN)
	_weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_weapon_name)

	for index in 2:
		var slot_btn := Button.new()
		slot_btn.name = "SlotBtn_%d" % (index + 1)
		slot_btn.text = str(index + 1)
		slot_btn.custom_minimum_size = Vector2(26.0, 22.0)
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		slot_btn.add_theme_font_size_override("font_size", 11)
		slot_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		slot_btn.pressed.connect(func(): slot_selected.emit(index))
		head.add_child(slot_btn)
		_slot_buttons.append(slot_btn)

	var ammo_row := HBoxContainer.new()
	ammo_row.add_theme_constant_override("separation", 8)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(ammo_row)

	_ammo_label = _make_label("0 / 0", 24, GOLD)
	ammo_row.add_child(_ammo_label)

	_weapon_meta = _make_label("", 9, TEXT_DIM)
	_weapon_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_meta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_weapon_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_row.add_child(_weapon_meta)

	_reload_track = ColorRect.new()
	_reload_track.name = "ReloadTrack"
	_reload_track.color = Color(0.10, 0.09, 0.08, 0.95)
	_reload_track.custom_minimum_size = Vector2(0.0, 4.0)
	_reload_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_reload_track)

	_reload_fill = ColorRect.new()
	_reload_fill.color = CRIMSON.lightened(0.20)
	_reload_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reload_fill.anchor_right = 0.0
	_reload_fill.offset_right = 0.0
	_reload_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_track.add_child(_reload_fill)

	_reload_label = _make_label("", 9, CRIMSON.lightened(0.45))
	column.add_child(_reload_label)


func _build_tactical_belt() -> void:
	_tactical_panel = PanelContainer.new()
	_tactical_panel.name = "TacticalBelt"
	_tactical_panel.anchor_left = 1.0
	_tactical_panel.anchor_right = 1.0
	_tactical_panel.anchor_top = 1.0
	_tactical_panel.anchor_bottom = 1.0
	_tactical_panel.offset_left = -354.0
	_tactical_panel.offset_right = -18.0
	_tactical_panel.offset_top = -114.0
	_tactical_panel.offset_bottom = -40.0
	_tactical_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_tactical_panel.add_theme_stylebox_override("panel", _panel_style(BG_DEEP, EDGE_IRON, 4, 1))
	_root.add_child(_tactical_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tactical_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	_tactical_caption = _make_label("", 9, GOLD.darkened(0.10))
	_tactical_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_tactical_caption)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)

	_grenade_btn = _make_tactical_button("GrenadeBtn", "grenade")
	row.add_child(_grenade_btn)
	_molotov_btn = _make_tactical_button("MolotovBtn", "molotov")
	row.add_child(_molotov_btn)


func _make_tactical_button(node_name: String, kind: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 38.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(func(): throwable_requested.emit(kind))
	return btn


func _update_tactical_belt(data: Dictionary) -> void:
	if _tactical_caption != null:
		_tactical_caption.text = Loc.t("tactical.hud_caption")
	var g_count: int = int(data.get("grenade_count", 0))
	var m_count: int = int(data.get("molotov_count", 0))
	var g_cd: float = float(data.get("grenade_cd", 0.0))
	var m_cd: float = float(data.get("molotov_cd", 0.0))
	_style_tactical_button(_grenade_btn, "G", Loc.t("tactical.grenade.short"), g_count, g_cd, Color(0.76, 0.24, 0.16, 0.94))
	_style_tactical_button(_molotov_btn, "F", Loc.t("tactical.molotov.short"), m_count, m_cd, Color(0.84, 0.44, 0.12, 0.94))


func _style_tactical_button(btn: Button, key_lbl: String, short_name: String, count: int, cd: float, ready_edge: Color) -> void:
	if btn == null:
		return
	var ready: bool = count > 0 and cd <= 0.05
	if cd > 0.05:
		btn.text = "[%s] %.1fs  (%d)" % [key_lbl, cd, count]
	else:
		btn.text = "[%s] %s  x%d" % [key_lbl, short_name, count]
	var bg: Color = Color(0.18, 0.09, 0.07, 0.96) if ready else Color(0.08, 0.08, 0.08, 0.86)
	var edge: Color = ready_edge if ready else EDGE_IRON.darkened(0.25)
	var normal_st: StyleBoxFlat = _panel_style(bg, edge, 3, 2 if ready else 1)
	var hover_st: StyleBoxFlat = _panel_style(bg.lightened(0.12), GOLD if ready else edge, 3, 2 if ready else 1)
	btn.add_theme_stylebox_override("normal", normal_st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", hover_st)
	btn.add_theme_color_override("font_color", GOLD if ready else TEXT_DIM)
	btn.add_theme_color_override("font_hover_color", TEXT_MAIN if ready else TEXT_DIM)


func _build_boss_health_bar() -> void:
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.name = "BossHealthBar"
	_boss_bar_panel.anchor_left = 0.5
	_boss_bar_panel.anchor_right = 0.5
	_boss_bar_panel.anchor_top = 0.0
	_boss_bar_panel.anchor_bottom = 0.0
	_boss_bar_panel.offset_left = -290.0
	_boss_bar_panel.offset_right = 290.0
	_boss_bar_panel.offset_top = 14.0
	_boss_bar_panel.offset_bottom = 70.0
	_boss_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_panel.visible = false
	_boss_bar_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.02, 0.02, 0.94), Color(0.92, 0.24, 0.16, 0.92), 4, 2))
	_root.add_child(_boss_bar_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)

	_boss_bar_name = _make_label("GATE BOSS", 13, Color(1.0, 0.88, 0.78))
	_boss_bar_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_boss_bar_name)

	_boss_bar_phase = _make_label("PHASE 1", 11, GOLD)
	head.add_child(_boss_bar_phase)

	_boss_bar_hp_lbl = _make_label("0 / 0", 12, TEXT_MAIN)
	head.add_child(_boss_bar_hp_lbl)

	var track := Control.new()
	track.custom_minimum_size = Vector2(0.0, 14.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(track)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.14, 0.04, 0.04, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bg)

	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar_fill.color = Color(0.92, 0.16, 0.12, 1.0)
	_boss_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_boss_bar_fill)

	# 50% Phase 2 threshold marker line
	var notch := ColorRect.new()
	notch.anchor_left = 0.5
	notch.anchor_right = 0.5
	notch.anchor_top = 0.0
	notch.anchor_bottom = 1.0
	notch.offset_left = -1.5
	notch.offset_right = 1.5
	notch.color = GOLD
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(notch)


func _update_boss_health_bar(data: Dictionary) -> void:
	if _boss_bar_panel == null or not is_instance_valid(_boss_bar_panel):
		return
	var alive: bool = bool(data.get("boss_alive", false))
	_boss_bar_panel.visible = alive
	if not alive:
		return
	var bname: String = String(data.get("boss_name", "BOSS")).to_upper()
	var bhp: float = maxf(0.0, float(data.get("boss_hp", 0.0)))
	var bmax: float = maxf(1.0, float(data.get("boss_max_hp", 1.0)))
	var bphase: int = maxi(1, int(data.get("boss_phase", 1)))
	var ratio: float = clampf(bhp / bmax, 0.0, 1.0)
	if _boss_bar_name != null:
		_boss_bar_name.text = bname
	if _boss_bar_phase != null:
		_boss_bar_phase.text = Loc.t("boss.hud.phase2") if bphase >= 2 else Loc.t("boss.hud.phase1")
		_boss_bar_phase.add_theme_color_override("font_color", Color(1.0, 0.36, 0.14) if bphase >= 2 else GOLD)
	if _boss_bar_hp_lbl != null:
		_boss_bar_hp_lbl.text = "%d / %d" % [int(round(bhp)), int(round(bmax))]
	if _boss_bar_fill != null:
		_boss_bar_fill.anchor_right = ratio
		_boss_bar_fill.color = Color(1.0, 0.38, 0.10, 1.0) if bphase >= 2 else Color(0.92, 0.16, 0.12, 1.0)


func _build_boss_banner() -> void:
	_boss_banner = Control.new()
	_boss_banner.name = "BossBanner"
	_boss_banner.anchor_left = 0.5
	_boss_banner.anchor_right = 0.5
	_boss_banner.anchor_top = 0.0
	_boss_banner.anchor_bottom = 0.0
	_boss_banner.offset_left = -336.0
	_boss_banner.offset_right = 336.0
	_boss_banner.offset_top = 84.0
	_boss_banner.offset_bottom = 212.0
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner.visible = false
	_root.add_child(_boss_banner)

	var panel := PanelContainer.new()
	panel.name = "Plate"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _panel_style(Color(0.10, 0.015, 0.012, 0.93), Color(0.95, 0.24, 0.16, 0.92), 3, 2)
	style.shadow_color = Color(0.55, 0.03, 0.03, 0.45)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	_boss_banner.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	_boss_icon = TextureRect.new()
	_boss_icon.name = "Skull"
	_boss_icon.texture = _load_texture(ICON_SKULL)
	if _boss_icon.texture == null:
		_boss_icon.texture = _make_skull_icon()
	_boss_icon.custom_minimum_size = Vector2(66.0, 66.0)
	_boss_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_boss_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_boss_icon)

	var text_box := VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 1)
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)

	_boss_title = _make_label("THE GATE BOSS IS COMING", 18, Color(1.0, 0.86, 0.72, 1.0))
	_boss_title.add_theme_color_override("font_outline_color", Color(0.35, 0.02, 0.02, 0.95))
	_boss_title.add_theme_constant_override("outline_size", 5)
	text_box.add_child(_boss_title)

	_boss_name = _make_label("GATE BOSS", 27, Color(1.0, 0.30, 0.22, 1.0))
	_boss_name.add_theme_color_override("font_outline_color", Color(0.22, 0.01, 0.01, 0.95))
	_boss_name.add_theme_constant_override("outline_size", 6)
	text_box.add_child(_boss_name)

	_boss_sub = _make_label("BREAK THE GATE AND THE LINE FALLS", 9, Color(0.94, 0.66, 0.52, 0.92))
	text_box.add_child(_boss_sub)


func _build_wave_banner() -> void:
	_wave_banner = Control.new()
	_wave_banner.name = "WaveBanner"
	_wave_banner.anchor_left = 0.5
	_wave_banner.anchor_right = 0.5
	_wave_banner.anchor_top = 0.5
	_wave_banner.anchor_bottom = 0.5
	_wave_banner.offset_left = -260.0
	_wave_banner.offset_right = 260.0
	_wave_banner.offset_top = -46.0
	_wave_banner.offset_bottom = 34.0
	_wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_banner.visible = false
	_root.add_child(_wave_banner)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_banner.add_child(box)

	_wave_title = _make_label("", 30, GOLD)
	_wave_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.92))
	_wave_title.add_theme_constant_override("outline_size", 7)
	box.add_child(_wave_title)

	_wave_sub = _make_label("", 11, TEXT_DIM)
	_wave_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_wave_sub)


func _build_controls_hint() -> void:
	var hint := _make_label("", 9, TEXT_DIM.darkened(0.10))
	hint.name = "ControlsHint"
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -780.0
	hint.offset_right = -24.0
	hint.offset_top = -36.0
	hint.offset_bottom = -14.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_root.add_child(hint)


func _build_crosshair() -> void:
	_crosshair = Crosshair.new()
	_crosshair.name = "Crosshair"
	_crosshair.custom_minimum_size = Vector2(64.0, 64.0)
	_crosshair.size = Vector2(64.0, 64.0)
	_crosshair.icon = _load_texture(ICON_CROSSHAIR)
	if _crosshair.icon == null:
		_crosshair.icon = _make_crosshair_icon()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.visible = false
	_root.add_child(_crosshair)


# ---------------------------------------------------------------------- hooks

func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_auto_aim_pressed() -> void:
	auto_aim_toggled.emit(not _auto_aim_state)


func _on_language_changed(_lang: String) -> void:
	_apply_texts()


func _on_game_state_changed() -> void:
	if _scrap_label != null:
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null:
			var scrap: Variant = gs.get("scrap")
			if scrap != null:
				_scrap_value = int(scrap)
				_scrap_label.text = str(_scrap_value)


func _on_flag_pressed(lang: String) -> void:
	if Loc.language == lang:
		return
	Loc.set_language(lang)


# ---------------------------------------------------------------------- texts

func _apply_texts() -> void:
	if _scrap_caption != null:
		_scrap_caption.text = Loc.t("wto.scrap")
	if _settings_button != null:
		_settings_button.text = Loc.t("menu.settings")
	if _auto_aim_button != null:
		_refresh_auto_aim_button()
	var hint := _root.get_node_or_null("ControlsHint")
	if hint is Label:
		(hint as Label).text = Loc.t("wto.controls")
	_refresh_flags()
	if _bar != null:
		_bar.caption_text = Loc.t("wto.barricade_caption")
		_bar.queue_redraw()
	if _tactical_caption != null:
		_tactical_caption.text = Loc.t("tactical.hud_caption")
	if not _state.is_empty():
		update_state(_state)


func _refresh_auto_aim_button() -> void:
	if _auto_aim_button == null:
		return
	var label: String = Loc.t("wto.auto_aim_on") if _auto_aim_state else Loc.t("wto.auto_aim_off")
	_auto_aim_button.text = "%s   [%s]" % [label, Loc.t("wto.auto_aim_hint")]
	var accent: Color = GOLD if _auto_aim_state else TEXT_MAIN
	_auto_aim_button.add_theme_color_override("font_color", accent)
	_auto_aim_button.add_theme_color_override("font_hover_color", GOLD)
	_auto_aim_button.add_theme_color_override("font_pressed_color", GOLD)
	var normal := _panel_style(Color(0.16, 0.12, 0.05, 0.95) if _auto_aim_state else BG_IRON,
		EDGE_HOT if _auto_aim_state else EDGE_IRON, 4, 1)
	_auto_aim_button.add_theme_stylebox_override("normal", normal)
	_auto_aim_button.add_theme_stylebox_override("hover",
		_panel_style(Color(0.20, 0.15, 0.06, 0.98), GOLD, 4, 1))
	_auto_aim_button.add_theme_stylebox_override("pressed",
		_panel_style(Color(0.10, 0.08, 0.03, 0.98), GOLD, 4, 1))
	_auto_aim_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _update_weapon_card(data: Dictionary) -> void:
	var weapon_id: String = String(data.get("weapon_id", ""))
	var weapon_name: String = String(data.get("weapon_name", ""))
	var key: String = "weapon.%s.name" % weapon_id
	if not weapon_id.is_empty() and Loc.has_key(key):
		weapon_name = Loc.t(key)
	if _weapon_name != null:
		_weapon_name.text = weapon_name.to_upper()

	var mag: int = int(data.get("mag", 0))
	var mag_size: int = int(data.get("mag_size", 0))
	var reserve: int = int(data.get("reserve", 0))
	var reloading: bool = bool(data.get("reloading", false))
	var progress: float = clampf(float(data.get("reload_progress", 0.0)), 0.0, 1.0)
	var slot: int = int(data.get("active_slot", 0))

	if _ammo_label != null:
		var ammo_color: Color = CRIMSON.lightened(0.40) if mag <= maxi(1, mag_size / 4) else GOLD
		_ammo_label.text = "%d / %d" % [mag, reserve]
		_ammo_label.add_theme_color_override("font_color", ammo_color)
	if _weapon_meta != null:
		_weapon_meta.text = "%s %d  ·  %s" % [Loc.t("wto.mag"), mag, Loc.t("wto.reserve")] \
			if not reloading else Loc.t("hud.reloading").to_upper()

	if _reload_fill != null:
		var width: float = maxf(_reload_track.size.x, 1.0) if _reload_track != null else 1.0
		_reload_fill.offset_right = width * progress
	if _reload_label != null:
		if reloading:
			_reload_label.text = "%s  %d%%" % [Loc.t("hud.reloading").to_upper(),
				int(round(progress * 100.0))]
		else:
			_reload_label.text = " "

	_slot_active = slot
	var slots_arr: Array = []
	var raw_slots: Variant = data.get("slots", [])
	if raw_slots is Array:
		slots_arr = raw_slots as Array
	for index in _slot_buttons.size():
		var btn: Button = _slot_buttons[index]
		var wid: String = String(slots_arr[index]) if index < slots_arr.size() else ""
		var has_gun: bool = not wid.is_empty()
		var active: bool = index == slot
		btn.disabled = not has_gun
		btn.add_theme_color_override("font_color", GOLD if active else (TEXT_MAIN if has_gun else TEXT_DIM.darkened(0.45)))
		btn.add_theme_stylebox_override("normal", _panel_style(
			Color(0.20, 0.14, 0.04, 0.96) if active else BG_IRON,
			GOLD if active else (EDGE_IRON if has_gun else Color(0.20, 0.18, 0.16, 0.45)), 3, 2 if active else 1))
		btn.add_theme_stylebox_override("hover", _panel_style(Color(0.24, 0.18, 0.06, 0.98), GOLD, 3, 2))
		btn.add_theme_stylebox_override("pressed", _panel_style(Color(0.14, 0.10, 0.03, 0.98), GOLD, 3, 2))
		btn.add_theme_stylebox_override("disabled", _panel_style(Color(0.05, 0.05, 0.05, 0.65), Color(0.18, 0.17, 0.16, 0.35), 3, 1))
	if not reloading and _reload_label != null:
		var other_idx: int = (slot + 1) % 2
		var other_id: String = String(slots_arr[other_idx]) if other_idx < slots_arr.size() else ""
		if not other_id.is_empty():
			var okey: String = "weapon.%s.name" % other_id
			var oname: String = Loc.t(okey) if Loc.has_key(okey) else other_id
			_reload_label.text = "[Q / %d] %s" % [other_idx + 1, oname.to_upper()]
			_reload_label.add_theme_color_override("font_color", TEXT_DIM)
		else:
			_reload_label.text = " "


func _remaining_ratio(remaining: int, wave_total: int) -> float:
	if wave_total <= 0:
		return 0.0
	return clampf(1.0 - float(remaining) / float(wave_total), 0.0, 1.0)


# --------------------------------------------------------------------- widgets

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel_style(background: Color, edge: Color, corner: int, border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(corner)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _flag_button(lang: String, path: String, tag: String) -> Control:
	var wrap := PanelContainer.new()
	wrap.name = "Flag" + tag
	wrap.custom_minimum_size = Vector2(46.0, 26.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.add_theme_stylebox_override("panel", _flag_style(lang, false))
	_flag_panels[lang] = wrap

	var texture: Texture2D = _load_texture(path)
	if texture == null:
		texture = _make_flag_fallback(lang)

	var button := TextureButton.new()
	button.name = "Button"
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.offset_left = 2.0
	button.offset_top = 2.0
	button.offset_right = -2.0
	button.offset_bottom = -2.0
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.tooltip_text = tag
	button.pressed.connect(_on_flag_pressed.bind(lang))
	wrap.add_child(button)
	return wrap


func _flag_style(lang: String, hovered: bool) -> StyleBoxFlat:
	var active: bool = Loc.language == lang
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.05, 0.98) if active else Color(0.07, 0.07, 0.07, 0.95)
	if hovered and not active:
		style.bg_color = Color(0.11, 0.11, 0.11, 0.98)
	style.border_color = GOLD if active else EDGE_IRON
	style.set_border_width_all(2 if active else 1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 1.0
	style.content_margin_right = 1.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	return style


func _refresh_flags() -> void:
	for lang in _flag_panels.keys():
		var panel: Variant = _flag_panels[lang]
		if panel is PanelContainer and is_instance_valid(panel):
			(panel as PanelContainer).add_theme_stylebox_override("panel", _flag_style(String(lang), false))


# ---------------------------------------------------------------------- assets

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


func _make_scrap_icon() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for step in 8:
		var angle: float = TAU * float(step) / 8.0
		var inner := Vector2(32.0, 32.0) + Vector2(cos(angle), sin(angle)) * 16.0
		var outer := Vector2(32.0, 32.0) + Vector2(cos(angle), sin(angle)) * 26.0
		_draw_thick_line(image, inner, outer, 5.0, Color(0.92, 0.72, 0.28, 1.0))
	_fill_circle(image, 32, 32, 14, Color(0.86, 0.64, 0.22, 1.0))
	_fill_circle(image, 32, 32, 6, Color(0.36, 0.26, 0.10, 1.0))
	return ImageTexture.create_from_image(image)


func _make_skull_icon() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_circle(image, 32, 27, 17, Color(0.92, 0.89, 0.84, 1.0))
	image.fill_rect(Rect2i(22, 36, 20, 12), Color(0.92, 0.89, 0.84, 1.0))
	_fill_circle(image, 25, 26, 6, Color(0.10, 0.06, 0.06, 1.0))
	_fill_circle(image, 39, 26, 6, Color(0.10, 0.06, 0.06, 1.0))
	image.fill_rect(Rect2i(30, 33, 4, 5), Color(0.10, 0.06, 0.06, 1.0))
	for tooth in 4:
		image.fill_rect(Rect2i(24 + tooth * 5, 42, 2, 6), Color(0.12, 0.08, 0.08, 1.0))
	return ImageTexture.create_from_image(image)


func _make_crosshair_icon() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var white := Color(0.96, 0.97, 0.98, 0.92)
	image.fill_rect(Rect2i(30, 2, 4, 16), white)
	image.fill_rect(Rect2i(30, 46, 4, 16), white)
	image.fill_rect(Rect2i(2, 30, 16, 4), white)
	image.fill_rect(Rect2i(46, 30, 16, 4), white)
	_fill_circle(image, 32, 32, 2, Color(0.96, 0.24, 0.18, 1.0))
	return ImageTexture.create_from_image(image)


func _make_flag_fallback(lang: String) -> Texture2D:
	var image := Image.create(64, 40, false, Image.FORMAT_RGBA8)
	if lang == "tr":
		image.fill(Color(0.890, 0.039, 0.090, 1.0))
		_fill_circle(image, 24, 20, 11, Color(1.0, 1.0, 1.0, 1.0))
		_fill_circle(image, 27, 20, 8, Color(0.890, 0.039, 0.090, 1.0))
		_fill_circle(image, 38, 20, 4, Color(1.0, 1.0, 1.0, 1.0))
	else:
		for index in 13:
			var top: int = int(float(index) * 40.0 / 13.0)
			var bottom: int = int(float(index + 1) * 40.0 / 13.0)
			var color := Color(0.698, 0.132, 0.203, 1.0) if index % 2 == 0 \
				else Color(1.0, 1.0, 1.0, 1.0)
			image.fill_rect(Rect2i(0, top, 64, maxi(1, bottom - top)), color)
		image.fill_rect(Rect2i(0, 0, 26, 22), Color(0.235, 0.235, 0.431, 1.0))
		for row in 2:
			for column in 3:
				_fill_circle(image, 6 + column * 8, 6 + row * 8, 2, Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(image)


func _draw_thick_line(image: Image, from_pos: Vector2, to_pos: Vector2, width: float,
		color: Color) -> void:
	var steps: int = int(maxf(absf(to_pos.x - from_pos.x), absf(to_pos.y - from_pos.y)))
	steps = maxi(2, steps)
	var radius: int = maxi(1, int(round(width * 0.5)))
	for step in steps + 1:
		var ratio: float = float(step) / float(steps)
		var point: Vector2 = from_pos.lerp(to_pos, ratio)
		_fill_circle(image, int(point.x), int(point.y), radius, color)


func _fill_circle(image: Image, center_x: int, center_y: int, radius: int, color: Color) -> void:
	var radius_squared := radius * radius
	for y in range(maxi(0, center_y - radius), mini(image.get_height(), center_y + radius + 1)):
		for x in range(maxi(0, center_x - radius), mini(image.get_width(), center_x + radius + 1)):
			var dx := x - center_x
			var dy := y - center_y
			if dx * dx + dy * dy <= radius_squared:
				image.set_pixel(x, y, color)


# ------------------------------------------------------------------ inner parts

## Iron frame bar with a crimson HP fill, fence pickets and marching silhouettes.
class BarricadeBar extends Control:
	const CRIMSON := Color(0.72, 0.13, 0.11, 0.96)
	const CRIMSON_DEEP := Color(0.30, 0.045, 0.040, 0.96)
	const GOLD := Color(0.98, 0.75, 0.32, 1.0)
	const TEXT_MAIN := Color(0.94, 0.93, 0.90, 1.0)
	const TEXT_DIM := Color(0.62, 0.60, 0.56, 1.0)
	const FENCE := Color(0.52, 0.46, 0.38, 0.70)

	var hp_ratio: float = 1.0
	var wave_ratio: float = 0.0
	var hp_value: int = 300
	var hp_max: int = 300
	var caption_text: String = "BARRICADE"
	var wave_text: String = "WAVE 1/3"
	var phase: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(660.0, 84.0)

	func _process(delta: float) -> void:
		phase += delta
		queue_redraw()

	func _draw() -> void:
		var width: float = size.x
		var height: float = size.y
		if width < 24.0 or height < 24.0:
			return
		var font: Font = ThemeDB.fallback_font
		var font_size: int = ThemeDB.fallback_font_size

		# Iron backing plate and riveted rim.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.030, 0.029, 0.028, 0.90))
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)),
			Color(0.42, 0.35, 0.28, 0.75), false, 2.0)
		draw_rect(Rect2(Vector2(4.0, 4.0), size - Vector2(8.0, 8.0)),
			Color(0.10, 0.095, 0.09, 0.85), false, 1.0)

		var captions_y: float = 15.0
		draw_string(font, Vector2(12.0, captions_y), caption_text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, font_size - 4, TEXT_DIM)
		var wave_size := font.get_string_size(wave_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size - 4)
		draw_string(font, Vector2(width - 12.0 - wave_size.x, captions_y), wave_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 4, Color(0.90, 0.62, 0.40, 0.95))

		# HP track.
		var track := Rect2(10.0, 24.0, width - 20.0, 28.0)
		draw_rect(track, Color(0.055, 0.048, 0.045, 1.0))
		var fill_width: float = track.size.x * clampf(hp_ratio, 0.0, 1.0)
		if fill_width > 0.5:
			draw_rect(Rect2(track.position, Vector2(fill_width, track.size.y)), CRIMSON)
			draw_rect(Rect2(track.position + Vector2(0.0, track.size.y - 7.0),
				Vector2(fill_width, 7.0)), CRIMSON_DEEP)
			draw_rect(Rect2(track.position, Vector2(fill_width, 2.0)),
				Color(1.0, 0.62, 0.52, 0.55))
		# Fence pickets welded across the whole track.
		var picket_x: float = track.position.x + 6.0
		while picket_x < track.end.x - 4.0:
			draw_line(Vector2(picket_x, track.position.y), Vector2(picket_x, track.end.y),
				FENCE, 1.0)
			picket_x += 22.0
		draw_line(Vector2(track.position.x, track.position.y + 6.0),
			Vector2(track.end.x, track.position.y + 6.0), Color(0.30, 0.26, 0.22, 0.55), 1.0)

		# Marching white silhouettes crawling toward the barricade.
		var markers: int = 6
		var span: float = maxf(track.size.x - 30.0, 1.0)
		for index in markers:
			var offset: float = fmod(phase * 26.0 + float(index) * (span / float(markers)),
				span)
			var marker_x: float = track.end.x - 14.0 - offset
			_draw_silhouette(Vector2(marker_x, track.position.y + track.size.y * 0.5),
				Color(1.0, 1.0, 1.0, 0.22))

		var hp_text: String = "%d / %d" % [hp_value, hp_max]
		var hp_size := font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size + 1)
		draw_string(font, Vector2(track.position.x + (track.size.x - hp_size.x) * 0.5,
			track.position.y + track.size.y - 8.0), hp_text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, font_size + 1, TEXT_MAIN)

		# Wave progress rail beneath the HP track.
		var rail := Rect2(10.0, 60.0, width - 20.0, 6.0)
		draw_rect(rail, Color(0.075, 0.070, 0.066, 0.95))
		var wave_width: float = rail.size.x * clampf(wave_ratio, 0.0, 1.0)
		if wave_width > 0.5:
			draw_rect(Rect2(rail.position, Vector2(wave_width, rail.size.y)),
				Color(0.62, 0.68, 0.74, 0.85))
			draw_rect(Rect2(rail.position, Vector2(wave_width, 2.0)),
				Color(0.96, 0.97, 1.0, 0.55))
		for step in 3:
			var pip_x: float = rail.position.x + rail.size.x * (float(step + 1) / 4.0)
			draw_line(Vector2(pip_x, rail.position.y - 2.0),
				Vector2(pip_x, rail.end.y + 2.0), Color(0.30, 0.27, 0.24, 0.85), 1.0)

		# Low HP warning glow.
		if hp_ratio <= 0.30:
			var pulse: float = 0.30 + 0.28 * sin(phase * 6.0)
			draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)),
				Color(0.95, 0.20, 0.14, pulse), false, 3.0)

	func _draw_silhouette(center: Vector2, color: Color) -> void:
		draw_circle(center + Vector2(0.0, -7.0), 2.6, color)
		draw_rect(Rect2(center + Vector2(-2.4, -4.0), Vector2(4.8, 7.0)), color)
		draw_line(center + Vector2(-1.6, 2.6), center + Vector2(-3.0, 7.0), color, 1.6)
		draw_line(center + Vector2(1.6, 2.6), center + Vector2(3.0, 7.0), color, 1.6)


## Four-tick crosshair that locks red when a hit is available.
class Crosshair extends Control:
	var icon: Texture2D = null
	var spread: float = 10.0
	var locked: bool = false
	var live: bool = true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(64.0, 64.0)

	func _draw() -> void:
		var center: Vector2 = Vector2(32.0, 32.0)
		var tint: Color = Color(1.0, 0.34, 0.26, 0.95) if locked else Color(0.95, 0.97, 1.0, 0.90)
		if icon != null:
			var side: float = 22.0
			draw_texture_rect(icon, Rect2(center - Vector2(side, side) * 0.5,
				Vector2(side, side)), false, tint)
		var gap: float = clampf(spread, 2.0, 26.0)
		var length: float = 9.0 if not locked else 12.0
		var width: float = 1.8 if not locked else 2.4
		draw_line(center + Vector2(0.0, -gap), center + Vector2(0.0, -gap - length), tint, width)
		draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + length), tint, width)
		draw_line(center + Vector2(-gap, 0.0), center + Vector2(-gap - length, 0.0), tint, width)
		draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + length, 0.0), tint, width)
		draw_circle(center, 1.8, tint)
