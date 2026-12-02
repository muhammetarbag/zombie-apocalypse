class_name PrepWorkshop
extends Control

## Between-night shelter workshop, full-width 1280x720 layout.
##
## Left column (~34%): barricade repair/upgrade, the four survivor attributes
## with visual level pips and the ally roster. Right column (~64%): graphical
## armory with the Blender weapon renders, a showcase card whose five stat bars
## preview attachment trade-offs live (green gain / red loss) while hovering an
## attachment, the five attachment cards with their 3D renders and +/- chips,
## slot 1/2 equip, scavenger-boosted ammo and the defend button.
##
## Every string is localized and the whole screen live-refreshes on
## Loc.language_changed. PNGs always go through ResourceLoader.exists() ->
## load() first for packed WebGL2 builds, with Image.load_from_file as fallback.

signal start_next_night()
signal return_to_title()

const BACKDROP_JPG := "res://assets/art/bg_night_street.jpg"
const BACKDROP_PNG := "res://assets/art/bg_night_street.png"
const TITLE_BACKDROP_JPG := "res://assets/art/bg_title.jpg"
const SETTINGS_PANEL_SCRIPT := preload("res://scripts/ui/settings_panel.gd")
const WEAPON_ICON_DIR := "res://assets/ui/weapons/"
const ATTACHMENT_ICON_DIR := "res://assets/ui/attachments/"
const LEFT_COLUMN_WIDTH := 424.0
const REPAIR_RATIO := 0.25

const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.56, 0.66, 0.74, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.36, 0.30, 1.0)
const SAFE := Color(0.45, 0.88, 0.55, 1.0)
const COLD := Color(0.42, 0.66, 0.86, 1.0)

var _selected_weapon_id: String = "pistol"
var _preview_attachment_id: String = ""
var _weapon_strip: HBoxContainer = null
var _showcase_body: VBoxContainer = null
var _attachment_row: HBoxContainer = null
var _action_row: HBoxContainer = null
var _barricade_body: VBoxContainer = null
var _skills_body: VBoxContainer = null
var _allies_body: VBoxContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _scrap_label: Label = null
var _night_label: Label = null
var _settings_button: Button = null
var _menu_button: Button = null
var _hint_label: Label = null
var _section_titles: Dictionary = {}
var _preview_note: Label = null
var _settings_panel: Control = null
var _refresh_queued: bool = false
var _attachment_cards: Dictionary = {}


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport()
	if vp != null:
		size = vp.get_visible_rect().size
		if not vp.size_changed.is_connected(_on_viewport_resized):
			vp.size_changed.connect(_on_viewport_resized)
	_selected_weapon_id = GameState.get_active_weapon_id()
	_build_backdrop()
	_build_layout()
	GameState.state_changed.connect(_on_state_changed)
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	_refresh()


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	if vp != null:
		size = vp.get_visible_rect().size


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.disconnect(_on_viewport_resized)
	if GameState.state_changed.is_connected(_on_state_changed):
		GameState.state_changed.disconnect(_on_state_changed)
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)


func _build_backdrop() -> void:
	var backdrop := TextureRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture = _load_backdrop()
	add_child(backdrop)

	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(0.02, 0.03, 0.05, 0.80)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.name = "RootMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.name = "Root"
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	root.add_child(_build_header())

	var body := HBoxContainer.new()
	body.name = "WorkshopBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)
	body.add_child(_build_left_column())
	body.add_child(_build_right_column())

	_hint_label = Label.new()
	_hint_label.name = "FooterHint"
	_hint_label.text = Loc.t("workshop.hover_hint")
	_hint_label.add_theme_font_size_override("font_size", 9)
	_hint_label.add_theme_color_override("font_color", TEXT_DIM)
	root.add_child(_hint_label)


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 1)
	row.add_child(titles)

	_title_label = Label.new()
	_title_label.text = Loc.t("workshop.title")
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", ACCENT)
	titles.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = ""
	_subtitle_label.add_theme_font_size_override("font_size", 11)
	_subtitle_label.add_theme_color_override("font_color", TEXT_DIM)
	titles.add_child(_subtitle_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var readout := VBoxContainer.new()
	readout.add_theme_constant_override("separation", 0)
	readout.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(readout)

	_scrap_label = Label.new()
	_scrap_label.text = ""
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scrap_label.add_theme_font_size_override("font_size", 21)
	_scrap_label.add_theme_color_override("font_color", ACCENT)
	readout.add_child(_scrap_label)

	_night_label = Label.new()
	_night_label.text = ""
	_night_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_night_label.add_theme_font_size_override("font_size", 10)
	_night_label.add_theme_color_override("font_color", TEXT_DIM)
	readout.add_child(_night_label)

	_settings_button = _flat_button(Loc.t("settings.title"), 96.0)
	_settings_button.pressed.connect(_on_settings_pressed)
	row.add_child(_settings_button)

	_menu_button = _flat_button(Loc.t("pause.main_menu"), 116.0)
	_menu_button.pressed.connect(_on_main_menu_pressed)
	row.add_child(_menu_button)
	return row


func _build_left_column() -> Control:
	var column := VBoxContainer.new()
	column.name = "LeftColumn"
	column.custom_minimum_size = Vector2(LEFT_COLUMN_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 8)

	_barricade_body = _make_section(column, "workshop.barricade", false)
	_skills_body = _make_section(column, "workshop.skills", false)
	_allies_body = _make_section(column, "workshop.survivors", true)
	return column


func _build_right_column() -> Control:
	var column := VBoxContainer.new()
	column.name = "RightColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	column.add_child(_build_weapon_strip())
	column.add_child(_build_showcase())
	column.add_child(_build_attachment_panel())
	_action_row = HBoxContainer.new()
	_action_row.name = "ActionRow"
	_action_row.add_theme_constant_override("separation", 8)
	column.add_child(_action_row)
	return column


func _build_weapon_strip() -> Control:
	var panel := PanelContainer.new()
	panel.name = "WeaponStrip"
	panel.add_theme_stylebox_override("panel", _panel_style())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	margin.add_child(box)

	var caption := Label.new()
	caption.text = Loc.t("workshop.weapon_select")
	caption.add_theme_font_size_override("font_size", 10)
	caption.add_theme_color_override("font_color", TEXT_DIM)
	box.add_child(caption)
	_section_titles["workshop.weapon_select"] = caption

	_weapon_strip = HBoxContainer.new()
	_weapon_strip.name = "WeaponRow"
	_weapon_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_strip.add_theme_constant_override("separation", 8)
	box.add_child(_weapon_strip)
	return panel


func _build_showcase() -> Control:
	var panel := PanelContainer.new()
	panel.name = "Showcase"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_style())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)

	_showcase_body = VBoxContainer.new()
	_showcase_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_showcase_body.add_theme_constant_override("separation", 6)
	margin.add_child(_showcase_body)
	return panel


func _build_attachment_panel() -> Control:
	var panel := PanelContainer.new()
	panel.name = "AttachmentPanel"
	panel.add_theme_stylebox_override("panel", _panel_style())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)

	var caption := Label.new()
	caption.text = Loc.t("workshop.attachments")
	caption.add_theme_font_size_override("font_size", 10)
	caption.add_theme_color_override("font_color", TEXT_DIM)
	header.add_child(caption)
	_section_titles["workshop.attachments"] = caption

	var preview_caption := Label.new()
	preview_caption.text = Loc.t("workshop.hover_hint")
	preview_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	preview_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_caption.add_theme_font_size_override("font_size", 9)
	preview_caption.add_theme_color_override("font_color", Color(TEXT_DIM.r, TEXT_DIM.g, TEXT_DIM.b, 0.75))
	header.add_child(preview_caption)
	_section_titles["workshop.hover_hint"] = preview_caption

	_attachment_row = HBoxContainer.new()
	_attachment_row.name = "AttachmentRow"
	_attachment_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attachment_row.add_theme_constant_override("separation", 8)
	box.add_child(_attachment_row)
	return panel


func _make_section(parent: Node, title_key: String, expand: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	if expand:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var header := Label.new()
	header.text = Loc.t(title_key)
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", ACCENT)
	box.add_child(header)
	_section_titles[title_key] = header
	return box


# --------------------------------------------------------------------- refresh

func _on_state_changed() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_refresh")


func _refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	if not GameData.WEAPONS.has(_selected_weapon_id):
		_selected_weapon_id = GameState.get_active_weapon_id()
	_apply_static_texts()
	_refresh_header()
	_refresh_barricade()
	_refresh_skills()
	_refresh_allies()
	_refresh_weapon_strip()
	_refresh_showcase()
	_refresh_attachments()
	_refresh_actions()


func _apply_static_texts() -> void:
	if _title_label != null:
		_title_label.text = Loc.t("workshop.title")
	for key in _section_titles:
		var raw: Variant = _section_titles[key]
		if is_instance_valid(raw) and raw is Label:
			(raw as Label).text = Loc.t(String(key))
	if _settings_button != null:
		_settings_button.text = Loc.t("settings.title")
	if _menu_button != null:
		_menu_button.text = Loc.t("pause.main_menu")
	if _hint_label != null:
		_hint_label.text = Loc.t("workshop.subtitle")


func _refresh_header() -> void:
	if _scrap_label != null:
		_scrap_label.text = "%s %d" % [Loc.t("hud.scrap"), GameState.scrap]
	if _night_label != null:
		if GameState.endless_mode:
			_night_label.text = Loc.t("banner.endless_wave", [GameState.day])
		else:
			_night_label.text = Loc.t("hud.day", [GameState.day])
	if _subtitle_label != null:
		var config := GameData.get_wave_config(GameState.day)
		var text: String
		if GameState.endless_mode:
			text = "%s   ·   %s" % [Loc.t("banner.endless_wave", [GameState.day]),
				Loc.t("hud.remaining", [int(config.get("total_count", 0))])]
		else:
			text = Loc.t("workshop.night_expected", [GameState.day, GameData.CAMPAIGN_DAYS,
				int(config.get("total_count", 0))])
		if bool(config.get("is_final", false)):
			text += "   ·   " + Loc.t("banner.final_wave")
		_subtitle_label.text = text


func _refresh_barricade() -> void:
	if _barricade_body == null:
		return
	_clear(_barricade_body)
	var tier_data := GameState.get_barricade_tier_data()
	var name_key := String(tier_data.get("name_key", ""))
	var tier_name := Loc.t(name_key) if not name_key.is_empty() \
		else String(tier_data.get("name", ""))
	var max_hp := maxf(GameState.barricade_max_hp, 1.0)
	var hp := clampf(GameState.barricade_hp, 0.0, max_hp)
	var ratio := hp / max_hp

	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = tier_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", TEXT_MAIN)
	row.add_child(name_label)
	var tier_label := Label.new()
	tier_label.text = Loc.t("workshop.tier", [GameState.barricade_tier])
	tier_label.add_theme_font_size_override("font_size", 10)
	tier_label.add_theme_color_override("font_color", TEXT_DIM)
	row.add_child(tier_label)
	_barricade_body.add_child(row)

	var progress := ProgressBar.new()
	progress.min_value = 0.0
	progress.max_value = max_hp
	progress.value = hp
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0.0, 10.0)
	progress.add_theme_stylebox_override("background", _bar_style(Color(0.0, 0.0, 0.0, 0.55)))
	progress.add_theme_stylebox_override("fill", _bar_style(_hp_color(ratio)))
	_barricade_body.add_child(progress)

	var hp_label := Label.new()
	hp_label.text = "%s   ·   %d%%" % [Loc.t("hud.integrity", [int(round(hp)),
		int(round(max_hp))]), int(round(ratio * 100.0))]
	hp_label.add_theme_font_size_override("font_size", 10)
	hp_label.add_theme_color_override("font_color", _hp_color(ratio))
	_barricade_body.add_child(hp_label)

	var desc_key := String(tier_data.get("desc_key", ""))
	if not desc_key.is_empty():
		var desc := Label.new()
		desc.text = Loc.t(desc_key)
		desc.add_theme_font_size_override("font_size", 9)
		desc.add_theme_color_override("font_color", TEXT_DIM)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_barricade_body.add_child(desc)

	var missing := max_hp - hp
	if missing > 0.5:
		var amount := minf(ceil(max_hp * REPAIR_RATIO), missing)
		var repair_cost := GameState.get_repair_cost(amount)
		var repair := _action_button("%s   +%d HP" % [Loc.t("workshop.repair", [repair_cost]),
			int(amount)], _on_repair_pressed.bind(amount, repair_cost))
		repair.disabled = GameState.scrap < repair_cost
		_barricade_body.add_child(repair)
	else:
		var full := _action_button(Loc.t("workshop.full_integrity"), Callable())
		full.disabled = true
		_barricade_body.add_child(full)

	var next_tier := GameState.barricade_tier + 1
	if next_tier < GameData.BARRICADE_TIERS.size():
		var next_data: Dictionary = GameData.BARRICADE_TIERS[next_tier]
		var next_key := String(next_data.get("name_key", ""))
		var next_name := Loc.t(next_key) if not next_key.is_empty() \
			else String(next_data.get("name", ""))
		var upgrade_cost := int(next_data.get("upgrade_cost", 0))
		var upgrade := _action_button("%s  ->  %s   %s" % [Loc.t("workshop.upgrade"),
			next_name, Loc.t("workshop.cost", [upgrade_cost])], _on_upgrade_pressed)
		upgrade.disabled = GameState.scrap < upgrade_cost
		_barricade_body.add_child(upgrade)
	else:
		var maxed := _action_button(Loc.t("workshop.max_tier"), Callable())
		maxed.disabled = true
		_barricade_body.add_child(maxed)


func _refresh_skills() -> void:
	if _skills_body == null:
		return
	_clear(_skills_body)
	for raw_id in GameData.PLAYER_SKILL_ORDER:
		var skill_id := String(raw_id)
		var skill: Dictionary = GameData.PLAYER_SKILLS.get(skill_id, {})
		var name_key := String(skill.get("name_key", ""))
		var desc_key := String(skill.get("desc_key", ""))
		var level := GameState.get_skill_level(skill_id)
		var max_level := GameData.SKILL_MAX_LEVEL
		var cost := GameState.get_skill_cost(skill_id)

		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		_skills_body.add_child(row)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		row.add_child(top)

		var name_label := Label.new()
		name_label.text = Loc.t(name_key) if not name_key.is_empty() else skill_id
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", TEXT_MAIN)
		top.add_child(name_label)

		var pips_row := HBoxContainer.new()
		pips_row.add_theme_constant_override("separation", 3)
		pips_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for pip_idx in max_level:
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(9.0, 9.0)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var pip_style := StyleBoxFlat.new()
			pip_style.bg_color = ACCENT if pip_idx < level else Color(0.11, 0.16, 0.22, 0.95)
			pip_style.border_color = ACCENT if pip_idx < level else Color(0.32, 0.44, 0.56, 0.65)
			pip_style.set_border_width_all(1)
			pip_style.set_corner_radius_all(2)
			pip.add_theme_stylebox_override("panel", pip_style)
			pips_row.add_child(pip)
		top.add_child(pips_row)

		var level_label := Label.new()
		level_label.text = "%d/%d" % [level, max_level]
		level_label.add_theme_font_size_override("font_size", 9)
		level_label.add_theme_color_override("font_color", TEXT_DIM)
		top.add_child(level_label)

		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 6)
		row.add_child(bottom)

		var desc := Label.new()
		desc.text = Loc.t(desc_key) if not desc_key.is_empty() else ""
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", TEXT_DIM)
		bottom.add_child(desc)

		var upgrade := _action_button(Loc.t("workshop.maxed") if cost < 0
			else "+%d %s" % [cost, Loc.t("hud.scrap")], _on_skill_upgrade.bind(skill_id))
		upgrade.custom_minimum_size = Vector2(86.0, 22.0)
		upgrade.add_theme_font_size_override("font_size", 9)
		upgrade.disabled = cost < 0 or GameState.scrap < cost
		bottom.add_child(upgrade)


func _refresh_allies() -> void:
	if _allies_body == null:
		return
	_clear(_allies_body)
	if GameState.allies.is_empty():
		var empty := Label.new()
		empty.text = Loc.t("workshop.no_survivors")
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", TEXT_DIM)
		_allies_body.add_child(empty)
	for entry in GameState.allies:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = String(entry.get("name", ""))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", TEXT_MAIN)
		row.add_child(name_label)

		var weapon_id := String(entry.get("weapon_id", "pistol"))
		var weapon_name := weapon_id
		if GameData.WEAPONS.has(weapon_id):
			var name_key := String((GameData.WEAPONS[weapon_id] as Dictionary).get("name_key", ""))
			weapon_name = Loc.t(name_key) if not name_key.is_empty() else weapon_id
		var weapon_label := Label.new()
		weapon_label.text = Loc.t("workshop.ally_status", [weapon_name,
			"%d%%" % int(round(float(entry.get("accuracy", 0.0)) * 100.0))])
		weapon_label.add_theme_font_size_override("font_size", 9)
		weapon_label.add_theme_color_override("font_color", TEXT_DIM)
		row.add_child(weapon_label)
		_allies_body.add_child(row)

	if GameState.allies.size() >= GameData.MAX_ALLIES:
		var full := _action_button(Loc.t("workshop.allies_max", [GameState.allies.size(),
			GameData.MAX_ALLIES]), Callable())
		full.disabled = true
		_allies_body.add_child(full)
	else:
		var recruit := _action_button(Loc.t("workshop.recruit"), _on_recruit_pressed)
		_allies_body.add_child(recruit)


func _refresh_weapon_strip() -> void:
	if _weapon_strip == null:
		return
	_clear(_weapon_strip)
	for raw_id in GameData.WEAPON_ORDER:
		var weapon_id := String(raw_id)
		var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
		var owned := _is_owned(weapon_id)
		var selected := weapon_id == _selected_weapon_id

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 64.0)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", _select_style(selected, owned))
		_weapon_strip.add_child(card)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 4)
		margin.add_theme_constant_override("margin_right", 4)
		margin.add_theme_constant_override("margin_top", 3)
		margin.add_theme_constant_override("margin_bottom", 3)
		card.add_child(margin)

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		margin.add_child(box)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(0.0, 40.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = _weapon_icon(weapon_id, base)
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if owned else Color(0.55, 0.55, 0.58, 0.85)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)

		var name_key := String(base.get("name_key", ""))
		var name_label := Label.new()
		name_label.text = Loc.t(name_key) if not name_key.is_empty() else weapon_id
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_text = true
		name_label.add_theme_font_size_override("font_size", 8)
		name_label.add_theme_color_override("font_color", ACCENT if selected else
			(TEXT_MAIN if owned else TEXT_DIM))
		box.add_child(name_label)

		card.gui_input.connect(_on_weapon_card_input.bind(weapon_id))


func _refresh_showcase() -> void:
	if _showcase_body == null:
		return
	_clear(_showcase_body)
	var base: Dictionary = GameData.WEAPONS.get(_selected_weapon_id, {})
	if base.is_empty():
		return
	var owned := _is_owned(_selected_weapon_id)
	var stats := GameState.get_weapon_stats(_selected_weapon_id)
	if stats.is_empty():
		stats = base
	var preview := stats
	if not _preview_attachment_id.is_empty():
		var candidate := GameState.get_weapon_stats(_selected_weapon_id, _preview_attachment_id)
		if not candidate.is_empty():
			preview = candidate

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	_showcase_body.add_child(content)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300.0, 0.0)
	left.add_theme_constant_override("separation", 4)
	content.add_child(left)

	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(300.0, 150.0)
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = _weapon_icon(_selected_weapon_id, base)
	left.add_child(image)

	var status := Label.new()
	status.text = _weapon_status(base)
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", SAFE if owned else DANGER)
	left.add_child(status)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	content.add_child(right)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	right.add_child(title_row)

	var name_key := String(base.get("name_key", ""))
	var name_label := Label.new()
	name_label.text = Loc.t(name_key) if not name_key.is_empty() else _selected_weapon_id
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", TEXT_MAIN)
	title_row.add_child(name_label)

	if not owned:
		var unlock_day := int(base.get("unlock_day", 1))
		var unlock := Label.new()
		unlock.text = Loc.t("workshop.unlock_day", [unlock_day])
		unlock.add_theme_font_size_override("font_size", 9)
		unlock.add_theme_color_override("font_color", DANGER)
		title_row.add_child(unlock)

	var desc_key := String(base.get("desc_key", ""))
	var desc := Label.new()
	desc.text = Loc.t(desc_key) if not desc_key.is_empty() else ""
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", TEXT_DIM)
	right.add_child(desc)

	var bars := ArmoryStatBar.new()
	bars.custom_minimum_size = Vector2(0.0, 92.0)
	bars.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bars.set_rows(
		[Loc.t("stat.damage"), Loc.t("stat.accuracy"), Loc.t("stat.fire_rate"),
			Loc.t("stat.stability"), Loc.t("stat.handling")],
		[float(stats.get("rating_damage", 0.0)), float(stats.get("rating_accuracy", 0.0)),
			float(stats.get("rating_fire_rate", 0.0)), float(stats.get("rating_stability", 0.0)),
			float(stats.get("rating_handling", 0.0))],
		[float(preview.get("rating_damage", 0.0)), float(preview.get("rating_accuracy", 0.0)),
			float(preview.get("rating_fire_rate", 0.0)), float(preview.get("rating_stability", 0.0)),
			float(preview.get("rating_handling", 0.0))])
	right.add_child(bars)

	_preview_note = Label.new()
	if _preview_attachment_id.is_empty():
		_preview_note.text = Loc.t("workshop.hover_hint")
		_preview_note.add_theme_color_override("font_color", TEXT_DIM)
	else:
		var att: Dictionary = GameData.ATTACHMENTS.get(_preview_attachment_id, {})
		var att_key := String(att.get("name_key", ""))
		_preview_note.text = "%s: %s" % [Loc.t("workshop.stat_preview"),
			Loc.t(att_key) if not att_key.is_empty() else _preview_attachment_id]
		_preview_note.add_theme_color_override("font_color", ACCENT)
	_preview_note.add_theme_font_size_override("font_size", 9)
	right.add_child(_preview_note)

	if not owned:
		var day := int(base.get("unlock_day", 1))
		var cost := int(base.get("unlock_cost", 0))
		var buy_text := Loc.t("workshop.buy")
		if GameState.day < day:
			buy_text = Loc.t("workshop.unlock_day", [day])
		else:
			buy_text = "%s   %s" % [Loc.t("workshop.buy"), Loc.t("workshop.cost", [cost])]
		var buy := _action_button(buy_text, _on_buy_weapon.bind(_selected_weapon_id))
		buy.custom_minimum_size = Vector2(0.0, 28.0)
		buy.disabled = GameState.day < day or GameState.scrap < cost
		buy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		right.add_child(buy)


func _refresh_attachments() -> void:
	if _attachment_row == null:
		return
	_clear(_attachment_row)
	_attachment_cards.clear()
	for raw_id in GameData.ATTACHMENT_ORDER:
		var att_id := String(raw_id)
		var data: Dictionary = GameData.ATTACHMENTS.get(att_id, {})
		var installed := GameState.has_attachment(_selected_weapon_id, att_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 148.0)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", _attachment_style(installed, false))
		_attachment_row.add_child(card)
		_attachment_cards[att_id] = card

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 6)
		margin.add_theme_constant_override("margin_right", 6)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_bottom", 6)
		card.add_child(margin)

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		margin.add_child(box)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(0.0, 52.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = _attachment_icon(att_id, data)
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if installed else Color(0.86, 0.88, 0.92, 1.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)

		var name_key := String(data.get("name_key", ""))
		var name_label := Label.new()
		name_label.text = Loc.t(name_key) if not name_key.is_empty() else att_id
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.custom_minimum_size = Vector2(0.0, 22.0)
		name_label.add_theme_font_size_override("font_size", 9)
		name_label.add_theme_color_override("font_color", TEXT_MAIN)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)

		var price := Label.new()
		price.text = Loc.t("workshop.installed") if installed \
			else Loc.t("workshop.cost", [int(data.get("cost", 0))])
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.add_theme_font_size_override("font_size", 9)
		price.add_theme_color_override("font_color", SAFE if installed
			else (ACCENT if GameState.scrap >= int(data.get("cost", 0)) else DANGER))
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(price)

		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 4)
		chips.add_theme_constant_override("v_separation", 0)
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(chips)
		for raw_delta in data.get("stat_deltas", []):
			if not (raw_delta is Dictionary):
				continue
			var delta: Dictionary = raw_delta
			var chip := Label.new()
			var delta_key := String(delta.get("text_key", ""))
			var delta_label := Loc.t(delta_key) if not delta_key.is_empty() else ""
			chip.text = "%s %s" % [String(delta.get("value_text", "")), delta_label]
			chip.add_theme_font_size_override("font_size", 8)
			chip.add_theme_color_override("font_color", SAFE if bool(delta.get("positive", true))
				else DANGER)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chips.add_child(chip)

		card.gui_input.connect(_on_attachment_input.bind(att_id))
		card.mouse_entered.connect(_on_attachment_hover.bind(att_id, true))
		card.mouse_exited.connect(_on_attachment_hover.bind(att_id, false))


func _refresh_actions() -> void:
	if _action_row == null:
		return
	_clear(_action_row)
	var owned := _is_owned(_selected_weapon_id)

	for slot_index in 2:
		var slot_key := "workshop.slot_%d" % (slot_index + 1)
		var slot_name := String(GameState.equipped_slots[slot_index]) \
			if slot_index < GameState.equipped_slots.size() else ""
		var active := slot_name == _selected_weapon_id
		var slot_button := _action_button("%s  ·  %s" % [Loc.t("workshop.equip"),
			Loc.t(slot_key)], _on_equip.bind(_selected_weapon_id, slot_index))
		slot_button.custom_minimum_size = Vector2(128.0, 34.0)
		slot_button.disabled = not owned or active
		if active:
			slot_button.text = "%s  ·  %s" % [Loc.t("workshop.equipped"), Loc.t(slot_key)]
		_action_row.add_child(slot_button)

	if GameData.WEAPONS.has(_selected_weapon_id):
		var weapon: Dictionary = GameData.WEAPONS[_selected_weapon_id]
		var ammo_amount := GameState.get_ammo_pack_amount(_selected_weapon_id)
		var ammo_cost := int(weapon.get("ammo_cost", 0))
		var ammo := _action_button(Loc.t("workshop.buy_ammo", [ammo_amount, ammo_cost]),
			_on_buy_ammo.bind(_selected_weapon_id))
		ammo.custom_minimum_size = Vector2(160.0, 34.0)
		ammo.disabled = not owned or GameState.scrap < ammo_cost
		_action_row.add_child(ammo)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_row.add_child(spacer)

	var defend := _action_button(Loc.t("workshop.defend_night", [GameState.day]),
		_on_defend_pressed)
	defend.custom_minimum_size = Vector2(240.0, 38.0)
	defend.add_theme_font_size_override("font_size", 14)
	defend.add_theme_color_override("font_color", Color(0.06, 0.07, 0.08))
	defend.add_theme_color_override("font_hover_color", Color(0.06, 0.07, 0.08))
	defend.add_theme_color_override("font_pressed_color", Color(0.06, 0.07, 0.08))
	defend.add_theme_stylebox_override("normal", _button_style(ACCENT))
	defend.add_theme_stylebox_override("hover", _button_style(ACCENT.lightened(0.15)))
	defend.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.16)))
	_action_row.add_child(defend)


# -------------------------------------------------------------------- handlers

func _on_language_changed(_lang: String) -> void:
	_preview_attachment_id = ""
	_refresh()


func _on_weapon_card_input(event: InputEvent, weapon_id: String) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = event
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	_play_click()
	if _selected_weapon_id == weapon_id:
		return
	_selected_weapon_id = weapon_id
	_preview_attachment_id = ""
	_refresh()


func _on_attachment_input(event: InputEvent, att_id: String) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = event
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	_play_click()
	if GameState.has_attachment(_selected_weapon_id, att_id):
		return
	GameState.buy_attachment(_selected_weapon_id, att_id)


func _on_attachment_hover(att_id: String, hovered: bool) -> void:
	if _attachment_cards.has(att_id):
		var card: PanelContainer = _attachment_cards[att_id]
		if is_instance_valid(card):
			var installed := GameState.has_attachment(_selected_weapon_id, att_id)
			card.add_theme_stylebox_override("panel", _attachment_style(installed, hovered))
	var next := att_id if hovered else ""
	if next == _preview_attachment_id:
		return
	if not hovered and _preview_attachment_id != att_id:
		return
	_preview_attachment_id = next
	_refresh_showcase()


func _on_repair_pressed(amount: float, cost: int) -> void:
	_play_click()
	GameState.repair_barricade(amount, cost)


func _on_upgrade_pressed() -> void:
	_play_click()
	GameState.upgrade_barricade()


func _on_skill_upgrade(skill_id: String) -> void:
	_play_click()
	GameState.upgrade_skill(skill_id)


func _on_recruit_pressed() -> void:
	_play_click()
	GameState.recruit_ally()


func _on_buy_weapon(weapon_id: String) -> void:
	_play_click()
	GameState.buy_weapon(weapon_id)
	if _is_owned(weapon_id):
		_selected_weapon_id = weapon_id
	_refresh()


func _on_equip(weapon_id: String, slot_index: int) -> void:
	_play_click()
	GameState.equip_weapon(slot_index, weapon_id)


func _on_buy_ammo(weapon_id: String) -> void:
	_play_click()
	GameState.buy_ammo(weapon_id)


func _on_defend_pressed() -> void:
	_play_click()
	GameState.save_game()
	start_next_night.emit()


func _on_settings_pressed() -> void:
	_play_click()
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.show()
		return
	var panel: Control = SETTINGS_PANEL_SCRIPT.new()
	panel.name = "SettingsPanel"
	add_child(panel)
	panel.closed.connect(_on_settings_closed.bind(panel))
	_settings_panel = panel


func _on_settings_closed(panel: Control) -> void:
	if _settings_panel == panel:
		_settings_panel = null
	if is_instance_valid(panel):
		panel.queue_free()


func _on_main_menu_pressed() -> void:
	_play_click()
	GameState.save_game()
	return_to_title.emit()


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


# ---------------------------------------------------------------------- helpers

func _is_owned(weapon_id: String) -> bool:
	return GameState.unlocked_weapons.has(weapon_id)


func _weapon_status(base: Dictionary) -> String:
	if not _is_owned(_selected_weapon_id):
		return Loc.t("workshop.locked")
	for index in GameState.equipped_slots.size():
		if String(GameState.equipped_slots[index]) == _selected_weapon_id:
			return "%s  ·  %s" % [Loc.t("workshop.equipped"),
				Loc.t("workshop.slot_active", [index + 1])]
	return Loc.t("workshop.equip")


func _weapon_icon(weapon_id: String, base: Dictionary) -> Texture2D:
	var path := String(base.get("icon_path", WEAPON_ICON_DIR + weapon_id + ".png"))
	var texture := _load_texture(path)
	if texture == null:
		texture = _load_texture(WEAPON_ICON_DIR + weapon_id + ".png")
	if texture == null:
		texture = _make_placeholder(320, 180, COLD)
	return texture


func _attachment_icon(att_id: String, data: Dictionary) -> Texture2D:
	var path := String(data.get("icon_path", ATTACHMENT_ICON_DIR + att_id + ".png"))
	var texture := _load_texture(path)
	if texture == null:
		texture = _load_texture(ATTACHMENT_ICON_DIR + att_id + ".png")
	if texture == null:
		texture = _make_placeholder(160, 160, ACCENT)
	return texture


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _flat_button(text: String, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 32.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_stylebox_override("normal", _button_style(Color(0.14, 0.19, 0.25)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.2, 0.27, 0.33)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.1, 0.15, 0.19)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _action_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 28.0)
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_stylebox_override("normal", _button_style(Color(0.13, 0.18, 0.24)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.19, 0.25, 0.32)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.09, 0.13, 0.17)))
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.09, 0.11, 0.14)))
	if callback.is_valid():
		button.pressed.connect(callback)
	return button


func _hp_color(ratio: float) -> Color:
	if ratio < 0.35:
		return DANGER
	if ratio < 0.65:
		return Color(0.95, 0.72, 0.28, 1.0)
	return SAFE


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.052, 0.075, 0.90)
	style.border_color = Color(0.30, 0.55, 0.68, 0.32)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _select_style(selected: bool, owned: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.05, 0.95) if selected \
		else Color(0.05, 0.075, 0.10, 0.92)
	style.border_color = ACCENT if selected else Color(0.28, 0.48, 0.60, 0.30)
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(4)
	if not owned:
		style.bg_color = Color(0.035, 0.045, 0.06, 0.9)
	return style


func _attachment_style(installed: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.075, 0.10, 0.94)
	style.border_color = Color(0.28, 0.48, 0.60, 0.32)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	if installed:
		style.border_color = Color(SAFE.r, SAFE.g, SAFE.b, 0.62)
		style.bg_color = Color(0.045, 0.085, 0.075, 0.94)
	if hovered:
		style.border_color = ACCENT
		style.set_border_width_all(2)
		style.bg_color = Color(0.10, 0.105, 0.075, 0.96)
	return style


func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(2)
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


# ---------------------------------------------------------------------- assets

func _load_backdrop() -> Texture2D:
	var candidates: Array[String] = [BACKDROP_JPG, BACKDROP_PNG, TITLE_BACKDROP_JPG]
	for path in candidates:
		var texture := _load_texture(path)
		if texture != null:
			return texture
	return _make_placeholder(240, 135, COLD)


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


func _make_placeholder(width: int, height: int, tint: Color) -> Texture2D:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.055, 0.075, 0.095, 1.0))
	for y in height:
		for x in width:
			if (x + y) % 18 < 2:
				image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, 0.16))
	image.fill_rect(Rect2i(0, 0, width, 1), Color(tint.r, tint.g, tint.b, 0.45))
	image.fill_rect(Rect2i(0, height - 1, width, 1), Color(tint.r, tint.g, tint.b, 0.45))
	image.fill_rect(Rect2i(0, 0, 1, height), Color(tint.r, tint.g, tint.b, 0.45))
	image.fill_rect(Rect2i(width - 1, 0, 1, height), Color(tint.r, tint.g, tint.b, 0.45))
	return ImageTexture.create_from_image(image)


# ------------------------------------------------------------------ stat bars

class ArmoryStatBar extends Control:
	## Five normalized weapon ratings, with the hovered attachment's delta
	## drawn as a green (gain) or red (loss) segment after the base bar.

	const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
	const TEXT_DIM := Color(0.56, 0.66, 0.74, 1.0)
	const BASE_FILL := Color(0.28, 0.54, 0.76, 0.95)
	const POSITIVE := Color(0.42, 0.90, 0.52, 1.0)
	const NEGATIVE := Color(0.95, 0.34, 0.28, 1.0)

	var labels: Array[String] = []
	var base_values: Array[float] = []
	var live_values: Array[float] = []

	func set_rows(row_labels: Array, base_ratings: Array, live_ratings: Array) -> void:
		labels.clear()
		base_values.clear()
		live_values.clear()
		for index in row_labels.size():
			labels.append(String(row_labels[index]))
			var base_rating := 0.0
			var live_rating := 0.0
			if index < base_ratings.size():
				base_rating = float(base_ratings[index])
			if index < live_ratings.size():
				live_rating = float(live_ratings[index])
			base_values.append(clampf(base_rating, 0.0, 10.0))
			live_values.append(clampf(live_rating, 0.0, 10.0))
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var rows := mini(labels.size(), mini(base_values.size(), live_values.size()))
		if rows <= 0:
			return
		var row_height := size.y / float(rows)
		for index in rows:
			var center_y := row_height * (float(index) + 0.5)
			var baseline := center_y + 3.5
			draw_string(font, Vector2(0.0, baseline), labels[index],
				HORIZONTAL_ALIGNMENT_LEFT, 80.0, 10, TEXT_DIM)

			var track_x := 84.0
			var track_width := maxf(size.x - track_x - 42.0, 24.0)
			var track := Rect2(track_x, center_y - 4.0, track_width, 8.0)
			draw_rect(track, Color(0.045, 0.065, 0.09, 0.95), true)

			var base_ratio := base_values[index] / 10.0
			var live_ratio := live_values[index] / 10.0
			draw_rect(Rect2(track_x, center_y - 4.0, track_width * base_ratio, 8.0),
				BASE_FILL, true)
			if live_ratio > base_ratio + 0.004:
				draw_rect(Rect2(track_x + track_width * base_ratio, center_y - 4.0,
					track_width * (live_ratio - base_ratio), 8.0), POSITIVE, true)
			elif live_ratio < base_ratio - 0.004:
				draw_rect(Rect2(track_x + track_width * live_ratio, center_y - 4.0,
					track_width * (base_ratio - live_ratio), 8.0), NEGATIVE, true)

			for tick in 3:
				var tick_x := track_x + track_width * (float(tick + 1) / 4.0)
				draw_line(Vector2(tick_x, center_y - 4.0), Vector2(tick_x, center_y + 4.0),
					Color(0.02, 0.03, 0.04, 0.55), 1.0)
			draw_rect(track, Color(0.0, 0.0, 0.0, 0.45), false, 1.0)

			var delta := live_values[index] - base_values[index]
			var value_color := TEXT_MAIN
			if delta > 0.05:
				value_color = POSITIVE
			elif delta < -0.05:
				value_color = NEGATIVE
			draw_string(font, Vector2(size.x - 40.0, baseline),
				"%.1f" % live_values[index], HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 10,
				value_color)
