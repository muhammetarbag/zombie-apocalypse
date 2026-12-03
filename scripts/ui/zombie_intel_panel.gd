class_name ZombieIntelPanel
extends Control

## First-encounter field dossier for a zombie type.
##
## Opens on its own CanvasLayer (85) so it floats above the HUD, the night
## battle canvas and the pause menu, and it keeps processing while the tree is
## paused (night_battle pauses before showing it). Every PNG goes through
## ResourceLoader first so the packed WebGL2 build loads it exactly like a
## desktop run; Image.load_from_file is only the fallback.
##
## Usage:
##   var panel := ZombieIntelPanel.new()
##   add_child(panel)
##   panel.dismissed.connect(_on_intel_dismissed)
##   panel.setup("brute")            # or panel.show_zombie("brute")

signal dismissed()

const LAYER_INDEX := 85
const CARD_WIDTH := 884.0
const PORTRAIT_WIDTH := 300.0
const PORTRAIT_HEIGHT := 352.0
const SPRITE_DIR := "res://assets/sprites/"

const CARD_BG := Color(0.035, 0.048, 0.070, 0.99)
const CARD_EDGE := Color(0.40, 0.62, 0.76, 0.50)
const BOX_BG := Color(0.070, 0.092, 0.120, 0.96)
const BOX_EDGE := Color(0.30, 0.48, 0.60, 0.34)
const TEXT_MAIN := Color(0.90, 0.95, 0.99, 1.0)
const TEXT_DIM := Color(0.56, 0.66, 0.75, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.96, 0.35, 0.28, 1.0)

const THREAT_COLORS: Dictionary = {
	"walker": Color(0.45, 0.88, 0.55, 1.0),
	"runner": Color(0.96, 0.78, 0.32, 1.0),
	"brute": Color(1.00, 0.47, 0.22, 1.0),
	"spitter": Color(1.00, 0.47, 0.22, 1.0),
	"bloater": Color(0.98, 0.26, 0.26, 1.0),
	"boss": Color(0.96, 0.16, 0.16, 1.0),
	"acid_titan": Color(0.44, 0.96, 0.26, 1.0),
}

var _zombie_type: String = ""
var _layer: CanvasLayer = null
var _built: bool = false
var _dismissed: bool = false

var _portrait: TextureRect = null
var _portrait_frame: PanelContainer = null
var _name_label: Label = null
var _type_label: Label = null
var _threat_pill: PanelContainer = null
var _threat_label: Label = null
var _stat_values: Dictionary = {}
var _ability_text: Label = null
var _tip_text: Label = null
var _badge_label: Label = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_built = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not _zombie_type.is_empty():
		_apply()


func _process(_delta: float) -> void:
	if _dismissed or not is_visible_in_tree():
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _input(event: InputEvent) -> void:
	if _dismissed or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if not key_event.pressed or key_event.echo:
			return
		var code: int = key_event.keycode
		if code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_play_click()
			_dismiss()
			return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_play_click()
		_dismiss()


## Fills the dossier for `zombie_type` (walker / runner / brute / spitter / bloater).
func setup(zombie_type: String) -> void:
	_zombie_type = zombie_type.strip_edges().to_lower()
	_dismissed = false
	show()
	if _layer != null:
		_layer.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _built:
		_apply()


func show_zombie(zombie_type: String) -> void:
	setup(zombie_type)


func get_zombie_type() -> String:
	return _zombie_type


# ----------------------------------------------------------------------- build

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "IntelLayer"
	_layer.layer = LAYER_INDEX
	add_child(_layer)

	var surface := Control.new()
	surface.name = "Surface"
	surface.set_anchors_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(surface)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.03, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	surface.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(center)

	var card := PanelContainer.new()
	card.name = "DossierCard"
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(margin)

	var box := VBoxContainer.new()
	box.name = "Rows"
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	box.add_child(_build_header())
	box.add_child(_rule(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.30)))

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	box.add_child(content)
	content.add_child(_build_portrait())
	content.add_child(_build_details())

	box.add_child(_rule(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.18)))
	box.add_child(_build_footer())


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _pill_style(
		Color(DANGER.r, DANGER.g, DANGER.b, 0.16), DANGER, 2))
	header.add_child(badge)

	var badge_margin := MarginContainer.new()
	badge_margin.add_theme_constant_override("margin_left", 12)
	badge_margin.add_theme_constant_override("margin_right", 12)
	badge_margin.add_theme_constant_override("margin_top", 5)
	badge_margin.add_theme_constant_override("margin_bottom", 5)
	badge.add_child(badge_margin)

	_badge_label = Label.new()
	_badge_label.text = Loc.t("intel.badge")
	_badge_label.add_theme_font_size_override("font_size", 12)
	_badge_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.78, 1.0))
	badge_margin.add_child(_badge_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	_type_label = Label.new()
	_type_label.text = ""
	_type_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type_label.add_theme_font_size_override("font_size", 10)
	_type_label.add_theme_color_override("font_color", TEXT_DIM)
	header.add_child(_type_label)
	return header


func _build_portrait() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(PORTRAIT_WIDTH, PORTRAIT_HEIGHT)
	frame.size_flags_vertical = Control.SIZE_FILL
	frame.add_theme_stylebox_override("panel", _portrait_style(BOX_EDGE))
	_portrait_frame = frame

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 3)
	margin.add_theme_constant_override("margin_right", 3)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	frame.add_child(margin)

	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_portrait)
	return frame


func _build_details() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	column.add_child(name_row)

	_name_label = Label.new()
	_name_label.text = ""
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 30)
	_name_label.add_theme_color_override("font_color", TEXT_MAIN)
	name_row.add_child(_name_label)

	_threat_pill = PanelContainer.new()
	_threat_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_threat_pill)

	var threat_margin := MarginContainer.new()
	threat_margin.add_theme_constant_override("margin_left", 12)
	threat_margin.add_theme_constant_override("margin_right", 12)
	threat_margin.add_theme_constant_override("margin_top", 4)
	threat_margin.add_theme_constant_override("margin_bottom", 4)
	_threat_pill.add_child(threat_margin)

	_threat_label = Label.new()
	_threat_label.text = ""
	_threat_label.add_theme_font_size_override("font_size", 11)
	threat_margin.add_child(_threat_label)

	var threat_caption := Label.new()
	threat_caption.text = Loc.t("intel.threat")
	threat_caption.add_theme_font_size_override("font_size", 10)
	threat_caption.add_theme_color_override("font_color", TEXT_DIM)
	column.add_child(threat_caption)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	column.add_child(stats)
	stats.add_child(_stat_box("hp", "intel.hp"))
	stats.add_child(_stat_box("speed", "intel.speed"))
	stats.add_child(_stat_box("damage", "intel.damage"))
	stats.add_child(_stat_box("scrap", "intel.scrap"))

	var ability_block := _text_block("intel.ability_label")
	column.add_child(ability_block["panel"])
	_ability_text = ability_block["text"]

	var tip_block := _text_block("intel.tip_label")
	column.add_child(tip_block["panel"])
	_tip_text = tip_block["text"]

	return column


func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)

	var hint := Label.new()
	hint.text = Loc.t("intel.hint")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", TEXT_DIM)
	footer.add_child(hint)

	var continue_button := Button.new()
	continue_button.text = Loc.t("intel.continue")
	continue_button.custom_minimum_size = Vector2(220.0, 44.0)
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.add_theme_font_size_override("font_size", 14)
	continue_button.add_theme_color_override("font_color", Color(0.06, 0.07, 0.08))
	continue_button.add_theme_color_override("font_hover_color", Color(0.06, 0.07, 0.08))
	continue_button.add_theme_color_override("font_pressed_color", Color(0.06, 0.07, 0.08))
	continue_button.add_theme_stylebox_override("normal", _button_style(ACCENT))
	continue_button.add_theme_stylebox_override("hover", _button_style(ACCENT.lightened(0.16)))
	continue_button.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.16)))
	continue_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	continue_button.pressed.connect(_on_continue_pressed)
	footer.add_child(continue_button)
	return footer


func _stat_box(stat_id: String, label_key: String) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box_style())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	margin.add_child(box)

	var value := Label.new()
	value.text = "0"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	value.add_theme_font_size_override("font_size", 19)
	value.add_theme_color_override("font_color", ACCENT)
	box.add_child(value)
	_stat_values[stat_id] = value

	var caption := Label.new()
	caption.text = Loc.t(label_key)
	caption.add_theme_font_size_override("font_size", 9)
	caption.add_theme_color_override("font_color", TEXT_DIM)
	box.add_child(caption)
	return panel


func _text_block(title_key: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box_style())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)

	var title := Label.new()
	title.text = Loc.t(title_key)
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", ACCENT)
	box.add_child(title)

	var text := Label.new()
	text.text = ""
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 12)
	text.add_theme_color_override("font_color", TEXT_MAIN)
	box.add_child(text)
	return {"panel": panel, "text": text}


# ---------------------------------------------------------------------- apply

func _apply() -> void:
	var zombie_type: String = _zombie_type
	if not GameData.ZOMBIES.has(zombie_type):
		zombie_type = String(GameData.ZOMBIES.keys()[0]) if not GameData.ZOMBIES.is_empty() else "walker"
	var data: Dictionary = GameData.ZOMBIES.get(zombie_type, {})
	var threat_color: Color = THREAT_COLORS.get(zombie_type, DANGER)

	if _name_label != null:
		_name_label.text = Loc.t("zombie.%s.name" % zombie_type)
	if _type_label != null:
		_type_label.text = zombie_type.to_upper()
	if _badge_label != null:
		_badge_label.text = Loc.t("intel.badge")
	if _threat_label != null:
		_threat_label.text = Loc.t("zombie.%s.threat" % zombie_type)
		_threat_label.add_theme_color_override("font_color", threat_color.lightened(0.25))
	if _threat_pill != null:
		_threat_pill.add_theme_stylebox_override("panel", _pill_style(
			Color(threat_color.r, threat_color.g, threat_color.b, 0.18), threat_color, 1))
	if _portrait_frame != null:
		_portrait_frame.add_theme_stylebox_override("panel", _portrait_style(threat_color))
	if _portrait != null:
		_portrait.texture = _load_zombie_portrait(zombie_type, data)
	if _ability_text != null:
		_ability_text.text = Loc.t("zombie.%s.ability" % zombie_type)
	if _tip_text != null:
		_tip_text.text = Loc.t("zombie.%s.tip" % zombie_type)

	_set_stat("hp", int(round(float(data.get("max_hp", 0.0)))))
	_set_stat("speed", int(round(float(data.get("speed", 0.0)))))
	_set_stat("damage", int(round(float(data.get("attack_damage", 0.0)))))
	_set_stat("scrap", int(data.get("scrap_reward", 0)))


func _set_stat(stat_id: String, value: int) -> void:
	if not _stat_values.has(stat_id):
		return
	var label: Label = _stat_values[stat_id]
	label.text = str(value)


func _load_zombie_portrait(zombie_type: String, data: Dictionary) -> Texture2D:
	var texture: Texture2D = _load_texture(SPRITE_DIR + "zombie_" + zombie_type + ".png")
	if texture != null:
		return texture
	texture = _load_texture(String(data.get("sprite_path", "")))
	if texture != null:
		return texture
	var raw_tint: Variant = data.get("accent_color", ACCENT)
	var tint: Color = raw_tint if raw_tint is Color else ACCENT
	return _make_silhouette(tint)


func _make_silhouette(tint: Color) -> Texture2D:
	var width := 256
	var height := 300
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.045, 0.062, 0.078, 1.0))
	image.fill_rect(Rect2i(0, height - 40, width, 40), Color(0.03, 0.04, 0.05, 1.0))
	for step in 8:
		image.fill_rect(Rect2i(0, height - 40 + step * 5, width, 1),
			Color(0.06, 0.08, 0.10, 1.0))
	_fill_circle(image, width / 2, 92, 44, tint.darkened(0.18))
	_fill_circle(image, width / 2 - 14, 86, 5, Color(0.95, 0.35, 0.25, 0.95))
	_fill_circle(image, width / 2 + 14, 86, 5, Color(0.95, 0.35, 0.25, 0.95))
	image.fill_rect(Rect2i(width / 2 - 66, 138, 132, 118), tint.darkened(0.42))
	image.fill_rect(Rect2i(width / 2 - 92, 150, 26, 92), tint.darkened(0.46))
	image.fill_rect(Rect2i(width / 2 + 66, 150, 26, 92), tint.darkened(0.46))
	image.fill_rect(Rect2i(width / 2 - 52, 256, 42, 30), tint.darkened(0.50))
	image.fill_rect(Rect2i(width / 2 + 10, 256, 42, 30), tint.darkened(0.50))
	return ImageTexture.create_from_image(image)


func _fill_circle(image: Image, center_x: int, center_y: int, radius: int, color: Color) -> void:
	var radius_squared := radius * radius
	for y in range(maxi(0, center_y - radius), mini(image.get_height(), center_y + radius + 1)):
		for x in range(maxi(0, center_x - radius), mini(image.get_width(), center_x + radius + 1)):
			var dx := x - center_x
			var dy := y - center_y
			if dx * dx + dy * dy <= radius_squared:
				image.set_pixel(x, y, color)


# -------------------------------------------------------------------- handlers

func _on_continue_pressed() -> void:
	_play_click()
	_dismiss()


func _dismiss() -> void:
	if _dismissed:
		return
	_dismissed = true
	if _layer != null:
		_layer.visible = false
	hide()
	dismissed.emit()


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


# ----------------------------------------------------------------------- style

func _card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = CARD_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	style.shadow_size = 28
	return style


func _portrait_style(edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.020, 0.028, 0.038, 1.0)
	style.border_color = Color(edge.r, edge.g, edge.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style


func _box_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BOX_BG
	style.border_color = BOX_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _pill_style(background: Color, edge: Color, border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(11)
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _rule(color: Color) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = color
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


# -------------------------------------------------------------------- loading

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
