extends Node

## Game flow owner: title -> Wipe Them Out! diorama battle -> shelter workshop -> ...
## Ends the campaign after night 15 with an endless continuation, and offers a
## snapshot-backed retry when the barricade falls.
##
## Every player-visible string goes through the Loc autoload, and the title
## screen carries crisp TR / US flag buttons that switch language live. Menu
## music is driven from the same transitions so the ambience follows the flow.
## The title art is the isometric diorama plate itself, so the menu previews the
## exact stage the run is played on (with the older night art as fallback).

const TITLE_BG_JPG := "res://assets/wto/diorama_stage.jpg"
const TITLE_BG_PNG := "res://assets/art/bg_title.png"
const FALLBACK_BG_JPG := "res://assets/art/bg_title.jpg"
const NIGHT_BG_JPG := "res://assets/art/bg_night_street.jpg"
const NIGHT_BG_PNG := "res://assets/art/bg_night_street.png"
const FLAG_TR := "res://assets/ui/flags/tr.png"
const FLAG_US := "res://assets/ui/flags/us.png"
const MAX_WIDTH := 660.0
const SETTINGS_PANEL_SCRIPT := preload("res://scripts/ui/settings_panel.gd")

const TEXT_MAIN := Color(0.90, 0.95, 0.99, 1.0)
const TEXT_DIM := Color(0.58, 0.68, 0.76, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.36, 0.30, 1.0)
const COLD := Color(0.55, 0.76, 0.92, 1.0)

var _battle: WtoBattle = null
var _settings_panel: Control = null
var _view: String = "title"
var _view_kills: int = 0
var _view_headshots: int = 0
var _view_scrap: int = 0
var _view_last_stand: bool = true
var _refresh_queued: bool = false
var _language_refresh_pending: bool = false


func _ready() -> void:
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	show_title()


func _exit_tree() -> void:
	if Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.disconnect(_on_language_changed)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func show_title() -> void:
	_show_title()


func _show_title() -> void:
	_view = "title"
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_call_audio("stop_battle_music")
	_call_audio("start_menu_music")
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)
	_build_language_switcher(screen)

	_heading(column, Loc.t("app.title"), 54, ACCENT)
	_subheading(column, Loc.t("title.tagline"), 13, TEXT_DIM)
	_spacer(column, 6)
	_decor_rule(column, ACCENT)
	_spacer(column, 12)

	var status := _status_line()
	if not status.is_empty():
		_subheading(column, status, 12, COLD)
	_build_records_strip(column)
	_spacer(column, 8)

	_build_difficulty_selector(column)
	_spacer(column, 12)

	_menu_button(column, Loc.t("menu.new_game"), _start_new_game, true)
	var continue_button := _menu_button(column, Loc.t("menu.continue"), _continue_game, false)
	continue_button.disabled = not GameState.has_save()
	_menu_button(column, Loc.t("menu.settings"), _open_settings, false)
	_menu_button(column, Loc.t("menu.quit"), _quit_game, false)
	_spacer(column, 12)
	_subheading(column, Loc.t("hud.controls"), 10, TEXT_DIM)


func _build_difficulty_selector(column: VBoxContainer) -> void:
	var caption := Label.new()
	caption.text = Loc.t("diff.label")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 11)
	caption.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(caption)

	var row := HBoxContainer.new()
	row.name = "DifficultyRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)

	for diff_id in GameData.DIFFICULTY_ORDER:
		var info: Dictionary = GameData.DIFFICULTIES[diff_id]
		var active: bool = GameState.difficulty == diff_id
		var btn := Button.new()
		btn.name = "Diff_" + diff_id
		btn.text = Loc.t(String(info["name_key"]))
		btn.custom_minimum_size = Vector2(108.0, 36.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_color", ACCENT if active else TEXT_MAIN)
		btn.add_theme_color_override("font_hover_color", ACCENT)
		btn.add_theme_color_override("font_pressed_color", ACCENT)
		btn.add_theme_stylebox_override("normal", _flag_style(active, false))
		btn.add_theme_stylebox_override("hover", _flag_style(active, true))
		btn.add_theme_stylebox_override("pressed", _flag_style(active, true))
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(_set_difficulty.bind(diff_id))
		row.add_child(btn)

	var active_info: Dictionary = GameState.get_difficulty_data()
	var desc := _subheading(column, Loc.t(String(active_info.get("desc_key", "diff.normal.desc"))),
		11, ACCENT if GameState.difficulty != "normal" else TEXT_DIM)
	desc.name = "DifficultyDesc"


func _set_difficulty(diff_id: String) -> void:
	_play_click()
	if GameState.difficulty == diff_id:
		return
	GameState.set_difficulty(diff_id)
	_queue_view_refresh()


func show_workshop() -> void:
	_show_workshop()


func _show_workshop() -> void:
	_view = "workshop"
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_call_audio("stop_battle_music")
	_call_audio("start_menu_music")
	_clear_screen()
	var hub := WtoCampHub.new()
	hub.name = "WtoCampHub"
	add_child(hub)
	hub.start_next_night.connect(_start_battle, CONNECT_DEFERRED)
	hub.start_loot_raid.connect(_start_loot_raid, CONNECT_DEFERRED)
	hub.return_to_title.connect(show_title, CONNECT_DEFERRED)


func _start_loot_raid(zone_id: String) -> void:
	_view = "raid"
	_call_audio("stop_menu_music")
	_clear_screen()
	var raid := WtoLootRaid.new()
	raid.name = "WtoLootRaid"
	add_child(raid)
	raid.raid_finished.connect(_on_raid_finished, CONNECT_DEFERRED)
	raid.return_to_title.connect(show_title, CONNECT_DEFERRED)
	raid.start_raid(zone_id)


func _on_raid_finished(_result: Dictionary) -> void:
	show_workshop()


func _start_new_game() -> void:
	_play_click()
	GameState.reset_new_game()
	show_workshop()


func _continue_game() -> void:
	_play_click()
	if not GameState.load_game():
		GameState.reset_new_game()
	if GameState.campaign_won:
		_show_victory(0, 0, 0, false)
		return
	show_workshop()


func _start_battle() -> void:
	_view = "battle"
	GameState.take_night_snapshot()
	_call_audio("stop_menu_music")
	_clear_screen()
	var battle := WtoBattle.new()
	battle.name = "WtoBattle"
	add_child(battle)
	battle.night_survived.connect(_on_night_survived, CONNECT_DEFERRED)
	battle.shelter_fallen.connect(_on_shelter_fallen, CONNECT_DEFERRED)
	battle.return_to_title.connect(show_title, CONNECT_DEFERRED)
	battle.start_night(GameState.day)
	_battle = battle


func _on_night_survived(kills: int, headshots: int, scrap_earned: int) -> void:
	GameState.advance_day()
	if GameState.campaign_won:
		GameState.record_current_run(true)
		_show_victory(kills, headshots, scrap_earned)
	else:
		if GameState.endless_mode:
			GameState.record_current_run(false)
		show_workshop()


func _on_shelter_fallen() -> void:
	GameState.record_current_run(false)
	_show_game_over()


func _build_records_strip(column: VBoxContainer) -> void:
	var rec: Dictionary = GameState.load_records()
	var best_day: int = int(rec.get("best_day", 0))
	var best_kills: int = int(rec.get("best_kills", 0))
	var best_combo: int = int(rec.get("best_combo", 0))
	var victories: int = int(rec.get("total_victories", 0))
	if best_day <= 0 and best_kills <= 0:
		return
	var panel := PanelContainer.new()
	panel.name = "RecordsStrip"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.062, 0.072, 0.88)
	st.border_color = Color(0.86, 0.66, 0.28, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = 14.0
	st.content_margin_right = 14.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", st)
	column.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = Loc.t("records.title").to_upper()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", ACCENT)
	vbox.add_child(hdr)

	var line := Label.new()
	line.text = Loc.t("records.summary", [best_day, best_kills, best_combo, victories])
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size", 12)
	line.add_theme_color_override("font_color", TEXT_MAIN)
	vbox.add_child(line)


func _show_victory(kills: int, headshots: int, scrap_earned: int,
		show_last_stand: bool = true) -> void:
	_view = "victory"
	_view_kills = kills
	_view_headshots = headshots
	_view_scrap = scrap_earned
	_view_last_stand = show_last_stand
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_call_audio("stop_battle_music")
	_call_audio("start_menu_music")
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)
	_heading(column, Loc.t("victory.title"), 46, ACCENT)
	_subheading(column, Loc.t("victory.evac_banner"), 14, Color(0.46, 0.94, 0.52))
	_subheading(column, Loc.t("victory.body"), 12, TEXT_DIM)
	_spacer(column, 12)

	var lines: Array[String] = []
	if show_last_stand:
		lines.append(Loc.t("hud.night_held_sub", [kills, headshots, scrap_earned]))
	lines.append(Loc.t("victory.days", [GameData.CAMPAIGN_DAYS]))
	lines.append(Loc.t("victory.kills", [GameState.total_kills]))
	lines.append(Loc.t("victory.headshots", [GameState.total_headshots]))
	lines.append("%s %d" % [Loc.t("hud.scrap"), GameState.scrap])
	_body(column, "\n".join(lines))
	_spacer(column, 8)
	_build_records_strip(column)
	_spacer(column, 14)
	_menu_button(column, Loc.t("victory.endless"), _start_endless, true)
	_menu_button(column, Loc.t("menu.settings"), _open_settings, false)
	_menu_button(column, Loc.t("victory.main_menu"), show_title, false)


func _start_endless() -> void:
	_play_click()
	GameState.start_endless()
	show_workshop()


func _show_game_over() -> void:
	_view = "gameover"
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_call_audio("stop_battle_music")
	_call_audio("start_menu_music")
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)
	_heading(column, Loc.t("gameover.title"), 38, DANGER)
	_subheading(column, Loc.t("gameover.body", [GameState.day]), 12, TEXT_DIM)
	_spacer(column, 16)
	_body(column, "%s\n%s" % [
		Loc.t("gameover.day", [GameState.day]),
		Loc.t("gameover.kills", [GameState.total_kills]),
	])
	_spacer(column, 20)
	_menu_button(column, "%s  ·  %s" % [Loc.t("gameover.retry"),
		Loc.t("hud.night_title", [GameState.day])], _retry_night, true)
	_menu_button(column, Loc.t("menu.settings"), _open_settings, false)
	_menu_button(column, Loc.t("gameover.main_menu"), show_title, false)


func _retry_night() -> void:
	_play_click()
	if not GameState.restore_night_snapshot():
		GameState.barricade_hp = GameState.barricade_max_hp
	GameState.save_game()
	_start_battle()


func _open_settings() -> void:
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
	if _language_refresh_pending:
		_language_refresh_pending = false
		_queue_view_refresh()


func _quit_game() -> void:
	_play_click()
	get_tree().quit()


# ------------------------------------------------------------------- language

func _build_language_switcher(screen: Control) -> void:
	var holder := PanelContainer.new()
	holder.name = "LanguageSwitcher"
	holder.anchor_left = 1.0
	holder.anchor_right = 1.0
	holder.anchor_top = 0.0
	holder.anchor_bottom = 0.0
	holder.offset_left = -272.0
	holder.offset_right = -22.0
	holder.offset_top = 18.0
	holder.offset_bottom = 96.0
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_theme_stylebox_override("panel", _switcher_style())
	screen.add_child(holder)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 8)
	holder.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)

	var caption := Label.new()
	caption.text = Loc.t("menu.language")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_theme_font_size_override("font_size", 9)
	caption.add_theme_color_override("font_color", TEXT_DIM)
	box.add_child(caption)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	box.add_child(buttons)
	buttons.add_child(_flag_button("tr", FLAG_TR, "TR"))
	buttons.add_child(_flag_button("en", FLAG_US, "EN"))


func _flag_button(lang: String, path: String, tag: String) -> Button:
	var active: bool = Loc.language == lang
	var button := Button.new()
	button.name = "Flag" + tag
	button.text = tag
	button.custom_minimum_size = Vector2(112.0, 42.0)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", ACCENT if active else TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_constant_override("icon_max_width", 46)
	var flag: Texture2D = _load_png(path)
	if flag == null:
		flag = _make_flag_fallback(lang)
	button.icon = flag
	button.add_theme_stylebox_override("normal", _flag_style(active, false))
	button.add_theme_stylebox_override("hover", _flag_style(active, true))
	button.add_theme_stylebox_override("pressed", _flag_style(active, true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(_set_language.bind(lang))
	return button


func _set_language(lang: String) -> void:
	_play_click()
	if Loc.language == lang:
		return
	Loc.set_language(lang)


func _on_language_changed(_lang: String) -> void:
	if _view != "title" and _view != "victory" and _view != "gameover":
		return
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_language_refresh_pending = true
		return
	_queue_view_refresh()


func _queue_view_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_run_view_refresh")


func _run_view_refresh() -> void:
	_refresh_queued = false
	match _view:
		"title":
			_show_title()
		"victory":
			_show_victory(_view_kills, _view_headshots, _view_scrap, _view_last_stand)
		"gameover":
			_show_game_over()
		_:
			pass


func _status_line() -> String:
	if not GameState.has_save():
		return ""
	var parts: Array[String] = []
	if GameState.campaign_won:
		parts.append(Loc.t("victory.title"))
	elif GameState.endless_mode:
		parts.append(Loc.t("banner.endless_wave", [GameState.day]))
	else:
		parts.append(Loc.t("menu.save_found", [GameState.day]))
	parts.append("%d %s" % [GameState.total_kills, Loc.t("hud.kills")])
	parts.append("%d %s" % [GameState.scrap, Loc.t("hud.scrap")])
	return "   -   ".join(parts)


# --------------------------------------------------------------------- layout

func _clear_screen() -> void:
	_battle = null
	_settings_panel = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _new_screen(background_path: String) -> Control:
	var screen := Control.new()
	screen.name = "Screen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)

	var backdrop := TextureRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture = _load_backdrop(background_path)
	screen.add_child(backdrop)

	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(0.02, 0.03, 0.05, 0.68)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(veil)

	return screen


func _menu_column(screen: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(center)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(MAX_WIDTH, 0.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	center.add_child(column)
	return column


func _heading(column: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	column.add_child(label)
	return label


func _subheading(column: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(MAX_WIDTH, 0.0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	column.add_child(label)
	return label


func _body(column: VBoxContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(MAX_WIDTH, 0.0)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", TEXT_MAIN)
	column.add_child(label)
	return label


func _decor_rule(column: VBoxContainer, color: Color) -> void:
	var rule := ColorRect.new()
	rule.color = Color(color.r, color.g, color.b, 0.45)
	rule.custom_minimum_size = Vector2(260.0, 2.0)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(rule)


func _spacer(column: VBoxContainer, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	column.add_child(spacer)


func _menu_button(column: VBoxContainer, text: String, callback: Callable,
		primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(340.0, 48.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 17)
	if primary:
		button.add_theme_stylebox_override("normal", _button_style(ACCENT))
		button.add_theme_stylebox_override("hover", _button_style(ACCENT.lightened(0.15)))
		button.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.18)))
		button.add_theme_color_override("font_color", Color(0.06, 0.07, 0.08))
		button.add_theme_color_override("font_hover_color", Color(0.06, 0.07, 0.08))
		button.add_theme_color_override("font_pressed_color", Color(0.06, 0.07, 0.08))
	button.pressed.connect(callback)
	column.add_child(button)
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _switcher_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.09, 0.90)
	style.border_color = Color(0.40, 0.60, 0.74, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	return style


func _flag_style(active: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.10, 0.05, 0.98) if active \
		else Color(0.07, 0.10, 0.14, 0.95)
	if hovered and not active:
		style.bg_color = Color(0.10, 0.14, 0.19, 0.98)
	style.border_color = ACCENT if active else Color(0.42, 0.54, 0.64, 0.55)
	style.set_border_width_all(2 if active else 1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


# --------------------------------------------------------------------- assets

func _load_backdrop(background_path: String) -> Texture2D:
	var candidates: Array[String] = [
		background_path, TITLE_BG_JPG, FALLBACK_BG_JPG, TITLE_BG_PNG, NIGHT_BG_JPG,
		NIGHT_BG_PNG,
	]
	for path in candidates:
		if path.is_empty():
			continue
		var texture: Texture2D = _load_png(path)
		if texture != null:
			return texture
	return _make_procedural_backdrop()


func _load_png(path: String) -> Texture2D:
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


func _make_flag_fallback(lang: String) -> Texture2D:
	var width := 128
	var height := 84
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	if lang == "tr":
		image.fill(Color(0.890, 0.039, 0.090, 1.0))
		_fill_circle(image, 48, 42, 22, Color(1.0, 1.0, 1.0, 1.0))
		_fill_circle(image, 54, 42, 17, Color(0.890, 0.039, 0.090, 1.0))
		_fill_circle(image, 76, 42, 8, Color(1.0, 1.0, 1.0, 1.0))
	else:
		for index in 13:
			var top := int(float(index) * float(height) / 13.0)
			var bottom := int(float(index + 1) * float(height) / 13.0)
			var color := Color(0.698, 0.132, 0.203, 1.0) if index % 2 == 0 \
				else Color(1.0, 1.0, 1.0, 1.0)
			image.fill_rect(Rect2i(0, top, width, maxi(1, bottom - top)), color)
		image.fill_rect(Rect2i(0, 0, 52, 46), Color(0.235, 0.235, 0.431, 1.0))
		for row in 4:
			for column in 5:
				_fill_circle(image, 6 + column * 10, 6 + row * 10, 2, Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(image)


func _fill_circle(image: Image, center_x: int, center_y: int, radius: int, color: Color) -> void:
	var radius_squared := radius * radius
	for y in range(maxi(0, center_y - radius), mini(image.get_height(), center_y + radius + 1)):
		for x in range(maxi(0, center_x - radius), mini(image.get_width(), center_x + radius + 1)):
			var dx := x - center_x
			var dy := y - center_y
			if dx * dx + dy * dy <= radius_squared:
				image.set_pixel(x, y, color)


func _make_procedural_backdrop() -> Texture2D:
	var width := 240
	var height := 135
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in height:
		var ratio := float(y) / float(maxi(height - 1, 1))
		var color := Color(0.012, 0.018, 0.032).lerp(Color(0.05, 0.06, 0.085),
			clampf(ratio * 1.6, 0.0, 1.0))
		image.fill_rect(Rect2i(0, y, width, 1), color)
	image.fill_rect(Rect2i(0, 104, width, height - 104), Color(0.02, 0.023, 0.03))
	for index in 14:
		var block_x := (index * 31) % width
		var block_height := 22 + (index * 17) % 58
		image.fill_rect(Rect2i(block_x, 104 - block_height, 18, block_height),
			Color(0.018, 0.021, 0.03))
		image.fill_rect(Rect2i(block_x + 4, 104 - block_height + 6, 3, 4),
			Color(0.82, 0.66, 0.38, 0.5))
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------------------- audio

func _play_click() -> void:
	_call_audio("play_ui_click")


func _call_audio(method: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio == null or not audio.has_method(method):
		return
	audio.call(method)
