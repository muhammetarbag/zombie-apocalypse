class_name BattleHUD
extends CanvasLayer

## Compact corner HUD for the 3D night battle.
##
## Panels hug the screen corners so the angled 3D barricade (screen-left, around
## 24% width) never sits under a card: night + integrity top-left, scrap + kills
## top-right, one slim weapon strip bottom-left, key hints bottom-right.
## Every label is pulled from the Loc autoload so the whole HUD flips to Turkish
## the moment the language changes.

signal settings_requested()

const HUD_LAYER := 10
const DEFAULT_SIZE := Vector2(1280.0, 720.0)
const PANEL_BG := Color(0.03, 0.05, 0.08, 0.82)
const PANEL_EDGE := Color(0.34, 0.66, 0.8, 0.36)
const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.54, 0.64, 0.72, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.32, 0.26, 1.0)
const SAFE := Color(0.45, 0.88, 0.55, 1.0)
const CROSSHAIR := Color(0.74, 0.95, 1.0, 0.85)
const RED_DOT := Color(1.0, 0.16, 0.10, 1.0)
const MAX_FLOATERS := 28

var _data: Dictionary = {}
var _canvas: Control = null
var _floaters: Control = null
var _settings_button: Button = null
var _cursor_visible: bool = false
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_timer: float = 0.0
var _banner_duration: float = 1.0


func _ready() -> void:
	layer = HUD_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS

	_canvas = Control.new()
	_canvas.name = "HudCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_render_hud.bind(_canvas))

	_floaters = Control.new()
	_floaters.name = "FloatingText"
	_floaters.set_anchors_preset(Control.PRESET_FULL_RECT)
	_floaters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floaters)

	_build_settings_button()

	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)

	if _canvas != null:
		_canvas.queue_redraw()


func _process(delta: float) -> void:
	if _banner_timer <= 0.0:
		return
	_banner_timer = maxf(0.0, _banner_timer - delta)
	if _canvas != null:
		_canvas.queue_redraw()


func update_hud(data: Dictionary) -> void:
	for key in data:
		_data[key] = data[key]
	if _canvas != null:
		_canvas.queue_redraw()


func show_banner(text: String, subtext: String = "", duration: float = 2.2) -> void:
	_banner_text = text
	_banner_sub = subtext
	_banner_duration = maxf(duration, 0.25)
	_banner_timer = _banner_duration
	if _canvas != null:
		_canvas.queue_redraw()


func spawn_floating_text(screen_pos: Vector2, text: String, color: Color) -> void:
	if _floaters == null or text.is_empty():
		return
	while _floaters.get_child_count() >= MAX_FLOATERS:
		var oldest := _floaters.get_child(0)
		_floaters.remove_child(oldest)
		oldest.queue_free()

	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(160.0, 24.0)
	label.position = screen_pos - Vector2(80.0, 12.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 4)
	_floaters.add_child(label)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 46.0, 0.80) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_delay(0.35)
	tween.chain().tween_callback(label.queue_free)


func set_cursor_visible(cursor_visible: bool) -> void:
	_cursor_visible = cursor_visible
	if _settings_button != null:
		_settings_button.modulate.a = 1.0 if cursor_visible else 0.45
	if _canvas != null:
		_canvas.queue_redraw()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if cursor_visible else Input.MOUSE_MODE_HIDDEN)


func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _build_settings_button() -> void:
	_settings_button = Button.new()
	_settings_button.name = "SettingsButton"
	_settings_button.text = Loc.t("settings.title")
	_settings_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_button.focus_mode = Control.FOCUS_NONE
	_settings_button.anchor_left = 1.0
	_settings_button.anchor_right = 1.0
	_settings_button.anchor_top = 0.0
	_settings_button.anchor_bottom = 0.0
	_settings_button.offset_left = -122.0
	_settings_button.offset_top = 118.0
	_settings_button.offset_right = -14.0
	_settings_button.offset_bottom = 146.0
	_settings_button.add_theme_font_size_override("font_size", 10)
	_settings_button.add_theme_color_override("font_color", TEXT_MAIN)
	_settings_button.add_theme_color_override("font_hover_color", ACCENT)
	_settings_button.add_theme_color_override("font_pressed_color", ACCENT)
	_settings_button.add_theme_stylebox_override("normal", _chip_style(PANEL_BG, PANEL_EDGE))
	_settings_button.add_theme_stylebox_override("hover", _chip_style(Color(0.07, 0.11, 0.15, 0.94), ACCENT))
	_settings_button.add_theme_stylebox_override("pressed", _chip_style(Color(0.02, 0.03, 0.05, 0.96), ACCENT))
	_settings_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_settings_button.pressed.connect(_on_settings_button_pressed)
	_settings_button.modulate.a = 1.0 if _cursor_visible else 0.45
	add_child(_settings_button)


func _on_settings_button_pressed() -> void:
	_play_click()
	settings_requested.emit()


func _on_language_changed(_lang: String) -> void:
	if _settings_button != null:
		_settings_button.text = Loc.t("settings.title")
	if _canvas != null:
		_canvas.queue_redraw()


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


func _chip_style(background: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	return style


# ---------------------------------------------------------------- rendering

func _render_hud(canvas: CanvasItem) -> void:
	var size := _viewport_size()
	_draw_vignette(canvas, size)
	_draw_status_panel(canvas)
	_draw_scrap_panel(canvas, size)
	_draw_weapon_strip(canvas, size)
	_draw_hint(canvas, size)
	_draw_banner(canvas, size)
	_draw_crosshair(canvas, size)


func _viewport_size() -> Vector2:
	var viewport := get_viewport()
	if viewport != null:
		var rect := viewport.get_visible_rect().size
		if rect.x > 4.0 and rect.y > 4.0:
			return rect
	return DEFAULT_SIZE


func _panel(canvas: CanvasItem, rect: Rect2, edge: Color) -> void:
	canvas.draw_rect(rect, PANEL_BG, true)
	canvas.draw_rect(rect, edge, false, 1.0)
	var corner := 10.0
	var corners := [
		[rect.position, Vector2.RIGHT, Vector2.DOWN],
		[rect.position + Vector2(rect.size.x, 0.0), Vector2.LEFT, Vector2.DOWN],
		[rect.position + Vector2(0.0, rect.size.y), Vector2.RIGHT, Vector2.UP],
		[rect.end, Vector2.LEFT, Vector2.UP],
	]
	for entry in corners:
		var origin: Vector2 = entry[0]
		var horizontal: Vector2 = entry[1]
		var vertical: Vector2 = entry[2]
		canvas.draw_line(origin, origin + horizontal * corner, edge.lightened(0.25), 2.0, true)
		canvas.draw_line(origin, origin + vertical * corner, edge.lightened(0.25), 2.0, true)


func _text(canvas: CanvasItem, pos: Vector2, text: String, size: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font := ThemeDB.fallback_font
	if font == null or text.is_empty():
		return
	canvas.draw_string(font, pos + Vector2(1.0, 1.0), text, align, width, size,
		Color(0.0, 0.0, 0.0, color.a * 0.55))
	canvas.draw_string(font, pos, text, align, width, size, color)


func _draw_vignette(canvas: CanvasItem, size: Vector2) -> void:
	for step in 4:
		var alpha := 0.10 * (1.0 - float(step) * 0.20)
		var color := Color(0.0, 0.0, 0.0, alpha)
		canvas.draw_rect(Rect2(0.0, float(step) * 7.0, size.x, 7.0), color, true)
		canvas.draw_rect(Rect2(0.0, size.y - float(step) * 7.0 - 7.0, size.x, 7.0), color, true)
		canvas.draw_rect(Rect2(float(step) * 7.0, 0.0, 7.0, size.y), color, true)
		canvas.draw_rect(Rect2(size.x - float(step) * 7.0 - 7.0, 0.0, 7.0, size.y), color, true)


func _draw_status_panel(canvas: CanvasItem) -> void:
	var rect := Rect2(14.0, 14.0, 302.0, 86.0)
	_panel(canvas, rect, PANEL_EDGE)
	var day := int(_data.get("day", 1))
	var left := int(_data.get("zombies_left", 0))
	var total := int(_data.get("zombies_total", 0))

	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 28.0),
		Loc.t("hud.night_title", [day]), 20, ACCENT)
	var hostiles_color := DANGER if left > 0 else SAFE
	_text(canvas, Vector2(rect.position.x + 110.0, rect.position.y + 26.0),
		Loc.t("hud.hostiles", [left, total]), 11, hostiles_color,
		HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 124.0)

	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 46.0),
		_barricade_name(), 10, TEXT_DIM)

	var hp := float(_data.get("barricade_hp", 0.0))
	var hp_max := maxf(float(_data.get("barricade_max_hp", 1.0)), 1.0)
	var ratio := clampf(hp / hp_max, 0.0, 1.0)
	var bar := Rect2(rect.position.x + 14.0, rect.position.y + 53.0, rect.size.x - 28.0, 8.0)
	canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.6), true)
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)),
		_barricade_color(ratio), true)
	for tick in 4:
		var tick_x := bar.position.x + bar.size.x * float(tick + 1) / 5.0
		canvas.draw_line(Vector2(tick_x, bar.position.y), Vector2(tick_x, bar.end.y),
			Color(0.02, 0.03, 0.04, 0.5), 1.0)
	canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.55), false, 1.0)

	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 76.0),
		Loc.t("hud.integrity", [int(round(hp)), int(round(hp_max))]), 9, TEXT_DIM,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 92.0)
	_text(canvas, Vector2(rect.position.x + 210.0, rect.position.y + 76.0),
		"%d%%" % int(round(ratio * 100.0)), 10, _barricade_color(ratio),
		HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 224.0)


func _barricade_name() -> String:
	var tier := int(_data.get("barricade_tier", -1))
	if tier >= 0 and tier < GameData.BARRICADE_TIERS.size():
		return Loc.t("barricade.t%d.name" % tier)
	return String(_data.get("barricade_tier_name", ""))


func _weapon_name() -> String:
	var weapon_id := String(_data.get("weapon_id", ""))
	if not weapon_id.is_empty() and GameData.WEAPONS.has(weapon_id):
		var name_key := String((GameData.WEAPONS[weapon_id] as Dictionary).get("name_key", ""))
		if not name_key.is_empty():
			return Loc.t(name_key)
	return String(_data.get("weapon_name", ""))


func _barricade_color(ratio: float) -> Color:
	if ratio < 0.35:
		return DANGER
	if ratio < 0.65:
		return Color(0.95, 0.72, 0.28, 1.0)
	return SAFE


func _draw_scrap_panel(canvas: CanvasItem, size: Vector2) -> void:
	var rect := Rect2(size.x - 14.0 - 212.0, 14.0, 212.0, 96.0)
	_panel(canvas, rect, PANEL_EDGE)
	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 17.0),
		Loc.t("hud.scrap"), 9, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 45.0),
		"%d" % int(_data.get("scrap", 0)), 22, ACCENT)
	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 63.0),
		"%s %d   %s %d" % [
			Loc.t("hud.kills"), int(_data.get("kills", 0)),
			Loc.t("hud.headshots"), int(_data.get("headshots", 0)),
		], 9, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 14.0, rect.position.y + 82.0),
		Loc.t("hud.survivors", [int(_data.get("allies_count", 0)), GameData.MAX_ALLIES]),
		9, TEXT_MAIN)


func _draw_weapon_strip(canvas: CanvasItem, size: Vector2) -> void:
	var rect := Rect2(14.0, size.y - 14.0 - 76.0, 238.0, 76.0)
	_panel(canvas, rect, PANEL_EDGE)
	_text(canvas, Vector2(rect.position.x + 12.0, rect.position.y + 20.0),
		_weapon_name(), 13, TEXT_MAIN)

	var slots: Array = _data.get("slot_weapons", [])
	var active := int(_data.get("active_slot", 0))
	for index in 2:
		var chip := Rect2(rect.position.x + rect.size.x - 42.0 + float(index) * 17.0,
			rect.position.y + 10.0, 15.0, 15.0)
		var is_active := index == active
		var weapon_id := ""
		if index < slots.size():
			weapon_id = String(slots[index])
		canvas.draw_rect(chip, Color(0.16, 0.22, 0.24, 0.95) if is_active
			else Color(0.05, 0.08, 0.11, 0.9), true)
		canvas.draw_rect(chip, ACCENT if is_active else PANEL_EDGE, false, 1.0)
		_text(canvas, Vector2(chip.position.x + 5.0, chip.position.y + 12.0),
			str(index + 1), 10, ACCENT if is_active else TEXT_DIM)
		if weapon_id.is_empty():
			canvas.draw_line(chip.position + Vector2(3.0, 12.0),
				chip.position + Vector2(12.0, 3.0), Color(0.6, 0.2, 0.2, 0.8), 1.0)

	var mag := int(_data.get("mag", 0))
	var mag_max := int(_data.get("mag_max", 0))
	var reserve := int(_data.get("reserve", 0))
	var ammo_color := TEXT_MAIN
	if mag <= 0:
		ammo_color = DANGER
	elif mag <= maxi(1, int(mag_max / 4)):
		ammo_color = Color(0.95, 0.70, 0.30, 1.0)
	_text(canvas, Vector2(rect.position.x + 12.0, rect.position.y + 50.0), "%d" % mag, 24, ammo_color)
	var mag_width := 30.0 + 12.0 * float(str(mag_max).length())
	_text(canvas, Vector2(rect.position.x + mag_width, rect.position.y + 48.0),
		"/ %d" % mag_max, 10, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 126.0, rect.position.y + 48.0),
		"%d %s" % [reserve, Loc.t("hud.ammo")], 10, TEXT_DIM,
		HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 140.0)

	if bool(_data.get("has_laser", false)):
		_text(canvas, Vector2(rect.position.x + 12.0, rect.position.y + 64.0),
			Loc.t("attachment.laser.name"), 8, Color(1.0, 0.32, 0.28, 0.85),
			HORIZONTAL_ALIGNMENT_LEFT, 100.0)
	if bool(_data.get("has_red_dot", false)):
		_text(canvas, Vector2(rect.position.x + 118.0, rect.position.y + 64.0),
			Loc.t("attachment.red_dot.name"), 8, Color(1.0, 0.32, 0.28, 0.85),
			HORIZONTAL_ALIGNMENT_LEFT, 108.0)

	if bool(_data.get("reloading", false)):
		var reload_rect := Rect2(rect.position.x + 6.0, rect.end.y - 9.0, rect.size.x - 12.0, 4.0)
		canvas.draw_rect(reload_rect, Color(0.0, 0.0, 0.0, 0.7), true)
		canvas.draw_rect(Rect2(reload_rect.position,
			Vector2(reload_rect.size.x * clampf(float(_data.get("reload_ratio", 0.0)), 0.0, 1.0),
				reload_rect.size.y)), Color(0.45, 0.85, 1.0, 0.95), true)


func _draw_hint(canvas: CanvasItem, size: Vector2) -> void:
	_text(canvas, Vector2(0.0, size.y - 14.0), Loc.t("hud.controls"),
		10, Color(0.6, 0.70, 0.78, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16.0)


func _draw_banner(canvas: CanvasItem, size: Vector2) -> void:
	if _banner_timer <= 0.0 or _banner_text.is_empty():
		return
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var elapsed := _banner_duration - _banner_timer
	var alpha := clampf(minf(elapsed / 0.18, _banner_timer / 0.40), 0.0, 1.0)
	var baseline := 118.0
	var color := Color(ACCENT.r, ACCENT.g, ACCENT.b, alpha)
	canvas.draw_string(font, Vector2(0.0, baseline + 2.0), _banner_text,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Color(0.0, 0.0, 0.0, alpha * 0.6))
	canvas.draw_string(font, Vector2(0.0, baseline), _banner_text,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, color)
	var rule_width := minf(float(_banner_text.length()) * 17.0, 430.0)
	var center_x := size.x * 0.5
	canvas.draw_line(Vector2(center_x - rule_width * 0.5, baseline + 10.0),
		Vector2(center_x + rule_width * 0.5, baseline + 10.0),
		Color(ACCENT.r, ACCENT.g, ACCENT.b, alpha * 0.45), 1.5, true)
	if not _banner_sub.is_empty():
		canvas.draw_string(font, Vector2(0.0, baseline + 34.0), _banner_sub,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 13,
			Color(TEXT_MAIN.r, TEXT_MAIN.g, TEXT_MAIN.b, alpha * 0.85))


func _draw_crosshair(canvas: CanvasItem, size: Vector2) -> void:
	if _cursor_visible:
		return
	var aim: Vector2 = _data.get("aim_pos", size * 0.5)
	aim = Vector2(clampf(aim.x, 0.0, size.x), clampf(aim.y, 0.0, size.y))
	if bool(_data.get("has_red_dot", false)):
		_draw_red_dot(canvas, aim)
	else:
		_draw_tactical_reticle(canvas, aim, float(_data.get("spread_deg", 2.0)))


func _draw_tactical_reticle(canvas: CanvasItem, aim: Vector2, spread: float) -> void:
	var gap := clampf(7.0 + spread * 2.2, 6.0, 34.0)
	var tick := 10.0
	for index in 4:
		var angle := TAU * float(index) / 4.0
		var direction := Vector2(cos(angle), sin(angle))
		canvas.draw_line(aim + direction * gap, aim + direction * (gap + tick),
			Color(0.05, 0.08, 0.10, 0.75), 3.0, true)
		canvas.draw_line(aim + direction * gap, aim + direction * (gap + tick),
			CROSSHAIR, 1.6, true)
	for index in 4:
		var angle := TAU * float(index) / 4.0 + PI * 0.25
		var direction := Vector2(cos(angle), sin(angle))
		var perp := Vector2(-direction.y, direction.x)
		var anchor := aim + direction * (gap + 12.0)
		canvas.draw_line(anchor, anchor + perp * 4.0,
			Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.45), 1.2, true)
		canvas.draw_line(anchor, anchor - direction * 4.0,
			Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.45), 1.2, true)
	canvas.draw_circle(aim, 2.6, Color(0.03, 0.05, 0.06, 0.65))
	canvas.draw_circle(aim, 1.4, CROSSHAIR)
	canvas.draw_arc(aim, gap + tick + 6.0, 0.0, TAU, 24,
		Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.10), 1.0, true)


func _draw_red_dot(canvas: CanvasItem, aim: Vector2) -> void:
	canvas.draw_circle(aim, 10.0, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.10))
	canvas.draw_circle(aim, 5.0, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.22))
	canvas.draw_arc(aim, 26.0, 0.0, TAU, 52, Color(0.02, 0.03, 0.04, 0.70), 4.0, true)
	canvas.draw_arc(aim, 24.2, 0.0, TAU, 52, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.35), 1.4, true)
	for index in 4:
		var angle := TAU * float(index) / 4.0
		var direction := Vector2(cos(angle), sin(angle))
		canvas.draw_line(aim + direction * 30.0, aim + direction * 37.0,
			Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.45), 1.6, true)
	canvas.draw_circle(aim, 2.2, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.85))
	canvas.draw_circle(aim, 1.2, Color(1.0, 0.62, 0.56, 1.0))
	canvas.draw_circle(aim + Vector2(-0.5, -0.6), 0.45, Color(1.0, 1.0, 1.0, 0.95))
