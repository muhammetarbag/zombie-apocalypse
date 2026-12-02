extends Node

## Game flow owner: title -> night battle -> shelter workshop -> ...
## Ends the campaign after night 15 with an endless continuation, and offers a
## snapshot-backed retry when the barricade falls.

const TITLE_BG_JPG := "res://assets/art/bg_title.jpg"
const TITLE_BG_PNG := "res://assets/art/bg_title.png"
const NIGHT_BG_JPG := "res://assets/art/bg_night_street.jpg"
const NIGHT_BG_PNG := "res://assets/art/bg_night_street.png"
const MAX_WIDTH := 660.0
const SETTINGS_PANEL_SCRIPT := preload("res://scripts/ui/settings_panel.gd")

const TEXT_MAIN := Color(0.90, 0.95, 0.99, 1.0)
const TEXT_DIM := Color(0.58, 0.68, 0.76, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.36, 0.30, 1.0)
const COLD := Color(0.55, 0.76, 0.92, 1.0)

var _battle: NightBattle = null
var _settings_panel: Control = null


func _ready() -> void:
	show_title()


func show_title() -> void:
	_show_title()


func _show_title() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)

	_heading(column, "ZOMBIE APOCALYPSE", 54, ACCENT)
	_subheading(column, "THE CITY FELL. ONE STREET IS STILL YOURS.", 13, TEXT_DIM)
	_spacer(column, 6)
	_decor_rule(column, ACCENT)
	_spacer(column, 16)
	_body(column, "Hold the barricade for %d nights. Scavenge scrap from the dead, "
		% GameData.CAMPAIGN_DAYS
		+ "rebuild the shelter between waves and keep the horde outside the door.")
	_spacer(column, 8)

	var status := _status_line()
	if not status.is_empty():
		_subheading(column, status, 12, COLD)
	_spacer(column, 18)

	_menu_button(column, "NEW GAME", _start_new_game, true)
	var continue_button := _menu_button(column, "CONTINUE", _continue_game, false)
	continue_button.disabled = not GameState.has_save()
	_menu_button(column, "SETTINGS", _open_settings, false)
	_menu_button(column, "QUIT", _quit_game, false)
	_spacer(column, 12)
	_subheading(column, "W/S MOVE   AIM MOUSE   FIRE LMB   RELOAD R   SWAP Q   MELEE SPACE   PAUSE ESC",
		10, TEXT_DIM)


func show_workshop() -> void:
	_show_workshop()


func _show_workshop() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_clear_screen()
	var workshop := PrepWorkshop.new()
	workshop.name = "PrepWorkshop"
	add_child(workshop)
	workshop.start_next_night.connect(_start_battle, CONNECT_DEFERRED)
	workshop.return_to_title.connect(show_title, CONNECT_DEFERRED)


func _start_new_game() -> void:
	GameState.reset_new_game()
	_start_battle()


func _continue_game() -> void:
	if not GameState.load_game():
		GameState.reset_new_game()
	if GameState.campaign_won:
		_show_victory(0, 0, 0, false)
		return
	_start_battle()


func _start_battle() -> void:
	_clear_screen()
	var battle := NightBattle.new()
	battle.name = "NightBattle"
	add_child(battle)
	battle.night_survived.connect(_on_night_survived, CONNECT_DEFERRED)
	battle.shelter_fallen.connect(_on_shelter_fallen, CONNECT_DEFERRED)
	battle.return_to_title.connect(show_title, CONNECT_DEFERRED)
	battle.start_night(GameState.day)
	_battle = battle


func _on_night_survived(kills: int, headshots: int, scrap_earned: int) -> void:
	GameState.advance_day()
	if GameState.campaign_won:
		_show_victory(kills, headshots, scrap_earned)
	else:
		show_workshop()


func _on_shelter_fallen() -> void:
	_show_game_over()


func _show_victory(kills: int, headshots: int, scrap_earned: int,
		show_last_stand: bool = true) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)
	_heading(column, "THE STREET HELD", 46, ACCENT)
	_subheading(column, "FIFTEEN NIGHTS. THE SHELTER IS STILL STANDING.", 12, TEXT_DIM)
	_spacer(column, 16)
	if show_last_stand:
		_body(column, "Last stand: %d kills, %d headshots, %d scrap earned.\n"
			% [kills, headshots, scrap_earned]
			+ "Campaign total: %d kills, %d headshots."
			% [GameState.total_kills, GameState.total_headshots])
	else:
		_body(column, "Campaign total: %d kills, %d headshots.\nScrap banked: %d."
			% [GameState.total_kills, GameState.total_headshots, GameState.scrap])
	_spacer(column, 20)
	_menu_button(column, "CONTINUE ENDLESS MODE", _start_endless, true)
	_menu_button(column, "SETTINGS", _open_settings, false)
	_menu_button(column, "MAIN MENU", show_title, false)


func _start_endless() -> void:
	GameState.start_endless()
	show_workshop()


func _show_game_over() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_clear_screen()
	var screen := _new_screen(TITLE_BG_JPG)
	var column := _menu_column(screen)
	_heading(column, "THE SHELTER HAS FALLEN", 38, DANGER)
	_subheading(column, "NIGHT %d WAS ONE TOO MANY" % GameState.day, 12, TEXT_DIM)
	_spacer(column, 16)
	_body(column, "The barricade came down and the street belongs to the dead.\n"
		+ "Scrap banked: %d   -   Kills: %d" % [GameState.scrap, GameState.total_kills])
	_spacer(column, 20)
	_menu_button(column, "RETRY NIGHT %d" % GameState.day, _retry_night, true)
	_menu_button(column, "SETTINGS", _open_settings, false)
	_menu_button(column, "MAIN MENU", show_title, false)


func _retry_night() -> void:
	if not GameState.restore_night_snapshot():
		GameState.barricade_hp = GameState.barricade_max_hp
	GameState.save_game()
	_start_battle()


func _open_settings() -> void:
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


func _quit_game() -> void:
	get_tree().quit()


func _status_line() -> String:
	if not GameState.has_save():
		return ""
	var label := "CAMPAIGN CLEARED   -   %d KILLS   -   %d SCRAP" % [
		GameState.total_kills, GameState.scrap]
	if GameState.campaign_won:
		return label
	if GameState.endless_mode:
		return "ENDLESS MODE   -   NIGHT %d   -   %d SCRAP" % [GameState.day, GameState.scrap]
	return "NIGHT %d OF %d   -   %d SCRAP" % [GameState.day, GameData.CAMPAIGN_DAYS, GameState.scrap]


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


func _load_backdrop(background_path: String) -> Texture2D:
	var candidates: Array[String] = [
		background_path, TITLE_BG_JPG, TITLE_BG_PNG, NIGHT_BG_JPG, NIGHT_BG_PNG,
	]
	for path in candidates:
		if path.is_empty():
			continue
		if ResourceLoader.exists(path):
			var resource: Resource = load(path)
			if resource is Texture2D:
				return resource
		if FileAccess.file_exists(path):
			var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if image != null and not image.is_empty() and image.get_width() > 0:
				return ImageTexture.create_from_image(image)
	return _make_procedural_backdrop()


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
