class_name SettingsPanel
extends Control

## Dark modal audio-settings card shared by the title screen, the in-battle HUD,
## the pause menu and the shelter workshop.
##
## The panel lives in its own CanvasLayer so it always sits above the HUD canvas
## and any other menu, and it owns the mouse-cursor guarantee: while it is open
## the OS pointer is forced visible, so sliders and buttons are always clickable.
##
## Usage:
##   var panel := SettingsPanel.new()
##   add_child(panel)
##   panel.closed.connect(_on_settings_closed.bind(panel))

signal closed()

const LAYER_INDEX := 90
const CARD_WIDTH := 540.0

const CARD_BG := Color(0.043, 0.058, 0.082, 0.98)
const CARD_EDGE := Color(0.34, 0.66, 0.80, 0.45)
const TRACK_BG := Color(0.10, 0.14, 0.18, 0.95)
const TRACK_FILL := Color(0.42, 0.72, 0.86, 0.95)
const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.54, 0.64, 0.72, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const SECONDARY := Color(0.16, 0.22, 0.28, 1.0)

var _audio: Node = null
var _layer: CanvasLayer = null
var _master_slider: HSlider = null
var _sfx_slider: HSlider = null
var _ambience_slider: HSlider = null
var _master_value: Label = null
var _sfx_value: Label = null
var _ambience_value: Label = null
var _mute_check: CheckBox = null
var _syncing: bool = false
var _closed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_audio = get_node_or_null("/root/AudioManager")
	_build()
	_sync_from_audio()
	_force_cursor_visible()


func _process(_delta: float) -> void:
	if _closed or not is_visible_in_tree():
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		_force_cursor_visible()


func _input(event: InputEvent) -> void:
	if _closed or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Hides the card, persists the mix and lets the owner free the node.
func close() -> void:
	if _closed:
		return
	_closed = true
	_call_audio("save_settings", [])
	if _layer != null:
		_layer.visible = false
	hide()
	closed.emit()


# ----------------------------------------------------------------------- build

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "ModalLayer"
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
	dim.color = Color(0.01, 0.02, 0.03, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	surface.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(center)

	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var box := VBoxContainer.new()
	box.name = "Rows"
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	box.add_child(_build_header())
	box.add_child(_rule())

	var master := _slider_row(box, "MASTER VOLUME", "Overall game output",
		_audio_float("master_volume", 0.55))
	_master_slider = master["slider"]
	_master_value = master["value"]
	_master_slider.value_changed.connect(_on_master_changed)

	var sfx := _slider_row(box, "SFX VOLUME", "Gunshots, reloads and impacts",
		_audio_float("sfx_volume", 0.60))
	_sfx_slider = sfx["slider"]
	_sfx_value = sfx["value"]
	_sfx_slider.value_changed.connect(_on_sfx_changed)

	var ambience := _slider_row(box, "RAIN / AMBIENCE VOLUME", "Street rain bed under the night",
		_audio_float("ambience_volume", 0.35))
	_ambience_slider = ambience["slider"]
	_ambience_value = ambience["value"]
	_ambience_slider.value_changed.connect(_on_ambience_changed)

	box.add_child(_rule())
	box.add_child(_build_mute_row())
	box.add_child(_build_actions())


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var tag := Label.new()
	tag.text = "AUDIO MIX"
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", TEXT_DIM)
	header.add_child(tag)
	return header


func _slider_row(parent: VBoxContainer, title: String, hint: String,
		initial: float) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	row.add_child(head)

	var name_label := Label.new()
	name_label.text = title
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", TEXT_MAIN)
	head.add_child(name_label)

	var value_label := Label.new()
	value_label.text = _percent_text(initial)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.custom_minimum_size = Vector2(54.0, 0.0)
	value_label.add_theme_font_size_override("font_size", 13)
	value_label.add_theme_color_override("font_color", ACCENT)
	head.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = clampf(initial, 0.0, 1.0)
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0.0, 22.0)
	slider.add_theme_stylebox_override("slider", _track_style(TRACK_BG))
	slider.add_theme_stylebox_override("grabber_area", _track_style(TRACK_FILL))
	slider.add_theme_stylebox_override("grabber_area_highlight", _track_style(ACCENT))
	row.add_child(slider)

	var hint_label := Label.new()
	hint_label.text = hint
	hint_label.add_theme_font_size_override("font_size", 10)
	hint_label.add_theme_color_override("font_color", TEXT_DIM)
	row.add_child(hint_label)

	return {"slider": slider, "value": value_label}


func _build_mute_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var name_label := Label.new()
	name_label.text = "MUTE ALL"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", TEXT_MAIN)
	row.add_child(name_label)

	_mute_check = CheckBox.new()
	_mute_check.button_pressed = _audio_bool("muted", false)
	_mute_check.focus_mode = Control.FOCUS_NONE
	_mute_check.mouse_filter = Control.MOUSE_FILTER_STOP
	_mute_check.add_theme_font_size_override("font_size", 12)
	_mute_check.add_theme_color_override("font_color", TEXT_DIM)
	_mute_check.add_theme_color_override("font_hover_color", TEXT_MAIN)
	_mute_check.add_theme_color_override("font_pressed_color", ACCENT)
	_mute_check.add_theme_color_override("icon_normal_color", TEXT_MAIN)
	_mute_check.add_theme_color_override("icon_hover_color", ACCENT)
	_mute_check.add_theme_color_override("icon_pressed_color", ACCENT)
	_mute_check.text = _mute_text(_mute_check.button_pressed)
	_mute_check.toggled.connect(_on_mute_toggled)
	row.add_child(_mute_check)
	return row


func _build_actions() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var test := _button("TEST SOUND", ACCENT, Color(0.06, 0.07, 0.08))
	test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test.pressed.connect(_on_test_sound_pressed)
	row.add_child(test)

	var close_button := _button("CLOSE", SECONDARY, TEXT_MAIN)
	close_button.custom_minimum_size = Vector2(118.0, 40.0)
	close_button.pressed.connect(close)
	row.add_child(close_button)
	return row


# -------------------------------------------------------------------- handlers

func _on_master_changed(value: float) -> void:
	_master_value.text = _percent_text(value)
	if _syncing:
		return
	_call_audio("set_master_volume", [value])


func _on_sfx_changed(value: float) -> void:
	_sfx_value.text = _percent_text(value)
	if _syncing:
		return
	_call_audio("set_sfx_volume", [value])


func _on_ambience_changed(value: float) -> void:
	_ambience_value.text = _percent_text(value)
	if _syncing:
		return
	_call_audio("set_ambience_volume", [value])


func _on_mute_toggled(pressed: bool) -> void:
	if _mute_check != null:
		_mute_check.text = _mute_text(pressed)
	if _syncing:
		return
	_call_audio("set_muted", [pressed])


func _mute_text(muted: bool) -> String:
	return "MUTED" if muted else "SOUND ON"


func _on_test_sound_pressed() -> void:
	if _audio == null or not _audio.has_method("play_sfx"):
		return
	_audio.call("play_sfx", "pistol", 0.0, 0.0)


# ---------------------------------------------------------------------- audio

func _sync_from_audio() -> void:
	_syncing = true
	_master_slider.value = _audio_float("master_volume", 0.55)
	_sfx_slider.value = _audio_float("sfx_volume", 0.60)
	_ambience_slider.value = _audio_float("ambience_volume", 0.35)
	_mute_check.button_pressed = _audio_bool("muted", false)
	_syncing = false
	_master_value.text = _percent_text(_master_slider.value)
	_sfx_value.text = _percent_text(_sfx_slider.value)
	_ambience_value.text = _percent_text(_ambience_slider.value)


func _call_audio(method: String, args: Array) -> void:
	if _audio == null or not _audio.has_method(method):
		return
	_audio.callv(method, args)


func _audio_float(prop: String, fallback: float) -> float:
	if _audio == null:
		return fallback
	var raw: Variant = _audio.get(prop)
	if raw == null:
		return fallback
	return clampf(float(raw), 0.0, 1.0)


func _audio_bool(prop: String, fallback: bool) -> bool:
	if _audio == null:
		return fallback
	var raw: Variant = _audio.get(prop)
	if raw == null:
		return fallback
	return bool(raw)


func _force_cursor_visible() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# ---------------------------------------------------------------------- style

func _card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = CARD_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 24
	return style


func _track_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _button(text: String, background: Color, font_color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 40.0)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color)
	button.add_theme_color_override("font_pressed_color", font_color)
	button.add_theme_stylebox_override("normal", _button_style(background))
	button.add_theme_stylebox_override("hover", _button_style(background.lightened(0.14)))
	button.add_theme_stylebox_override("pressed", _button_style(background.darkened(0.16)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _percent_text(value: float) -> String:
	return "%d%%" % int(round(clampf(value, 0.0, 1.0) * 100.0))
