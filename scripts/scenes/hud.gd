class_name BattleHUD
extends CanvasLayer

## Tactical HUD for a night battle.
## Mission readouts, barricade integrity, two weapon slots, ammo state and a
## fully custom-drawn reticle that swaps to a sharp red-dot optic whenever the
## active weapon carries the Red Dot attachment.

const HUD_LAYER := 10
const PANEL_BG := Color(0.03, 0.05, 0.08, 0.8)
const PANEL_EDGE := Color(0.34, 0.66, 0.8, 0.34)
const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.54, 0.64, 0.72, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.32, 0.26, 1.0)
const SAFE := Color(0.45, 0.88, 0.55, 1.0)
const CROSSHAIR := Color(0.74, 0.95, 1.0, 0.85)
const RED_DOT := Color(1.0, 0.16, 0.1, 1.0)


class HudCanvas extends Control:
	var hud = null

	func _draw() -> void:
		if hud != null:
			hud._render_hud(self)


var _data: Dictionary = {}
var _canvas = null
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_timer: float = 0.0
var _banner_duration: float = 1.0


func _ready() -> void:
	layer = HUD_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = HudCanvas.new()
	_canvas.name = "HudCanvas"
	_canvas.hud = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	set_cursor_visible(false)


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


func set_cursor_visible(visible: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN)


func _render_hud(canvas: CanvasItem) -> void:
	_draw_vignette(canvas)
	_draw_status_panel(canvas)
	_draw_scrap_panel(canvas)
	_draw_weapon_panel(canvas)
	_draw_hint_line(canvas)
	_draw_banner(canvas)
	_draw_crosshair(canvas)


func _panel(canvas: CanvasItem, rect: Rect2, edge: Color) -> void:
	canvas.draw_rect(rect, PANEL_BG, true)
	canvas.draw_rect(rect, edge, false, 1.0)
	var corner := 12.0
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


func _draw_vignette(canvas: CanvasItem) -> void:
	var width := GameData.ARENA_W
	var height := GameData.ARENA_H
	for step in 5:
		var inset := float(step) * 9.0
		var alpha := 0.05 * (1.0 - float(step) * 0.18)
		canvas.draw_rect(Rect2(0.0, inset, width, 9.0), Color(0.0, 0.0, 0.0, alpha), true)
		canvas.draw_rect(Rect2(0.0, height - inset - 9.0, width, 9.0), Color(0.0, 0.0, 0.0, alpha), true)
		canvas.draw_rect(Rect2(inset, 0.0, 9.0, height), Color(0.0, 0.0, 0.0, alpha), true)
		canvas.draw_rect(Rect2(width - inset - 9.0, 0.0, 9.0, height), Color(0.0, 0.0, 0.0, alpha), true)


func _draw_status_panel(canvas: CanvasItem) -> void:
	var rect := Rect2(24.0, 18.0, 348.0, 104.0)
	_panel(canvas, rect, PANEL_EDGE)
	var day := int(_data.get("day", 1))
	var left := int(_data.get("zombies_left", 0))
	var total := int(_data.get("zombies_total", 0))
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 31.0), "NIGHT %d" % day, 21, ACCENT)
	var hostiles_color := DANGER if left > 0 else SAFE
	_text(canvas, Vector2(rect.position.x + 124.0, rect.position.y + 30.0),
		"%d / %d HOSTILES" % [left, total], 13, hostiles_color)

	var tier_name := String(_data.get("barricade_tier_name", "Barricade")).to_upper()
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 55.0), tier_name, 12, TEXT_DIM)
	var hp := float(_data.get("barricade_hp", 0.0))
	var hp_max := maxf(float(_data.get("barricade_max_hp", 1.0)), 1.0)
	var ratio := clampf(hp / hp_max, 0.0, 1.0)
	var bar := Rect2(rect.position.x + 16.0, rect.position.y + 63.0, rect.size.x - 32.0, 10.0)
	canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.6), true)
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), _barricade_color(ratio), true)
	for tick in 4:
		var tick_x := bar.position.x + bar.size.x * float(tick + 1) / 5.0
		canvas.draw_line(Vector2(tick_x, bar.position.y), Vector2(tick_x, bar.end.y),
			Color(0.02, 0.03, 0.04, 0.5), 1.0)
	canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.55), false, 1.0)
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 94.0),
		"INTEGRITY %d / %d" % [int(round(hp)), int(round(hp_max))], 12, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 200.0, rect.position.y + 94.0),
		"%d%%" % int(round(ratio * 100.0)), 12, _barricade_color(ratio),
		HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 216.0)


func _barricade_color(ratio: float) -> Color:
	if ratio < 0.35:
		return DANGER
	if ratio < 0.65:
		return Color(0.95, 0.72, 0.28, 1.0)
	return SAFE


func _draw_scrap_panel(canvas: CanvasItem) -> void:
	var rect := Rect2(GameData.ARENA_W - 268.0, 18.0, 244.0, 78.0)
	_panel(canvas, rect, PANEL_EDGE)
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 30.0), "SCRAP", 12, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 58.0), "%d" % int(_data.get("scrap", 0)), 24, ACCENT)
	var allies := int(_data.get("allies_count", 0))
	_text(canvas, Vector2(rect.position.x + 132.0, rect.position.y + 30.0), "SURVIVORS", 12, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 132.0, rect.position.y + 55.0),
		"%d / %d" % [allies, GameData.MAX_ALLIES], 17, TEXT_MAIN)


func _draw_weapon_panel(canvas: CanvasItem) -> void:
	var rect := Rect2(24.0, GameData.ARENA_H - 130.0, 452.0, 112.0)
	_panel(canvas, rect, PANEL_EDGE)
	var slots: Array = _data.get("slot_weapons", [])
	var active := int(_data.get("active_slot", 0))
	for index in 2:
		var chip := Rect2(rect.position.x + 16.0 + float(index) * 214.0, rect.position.y + 12.0, 202.0, 26.0)
		var is_active := index == active
		var label := "SLOT %d" % (index + 1)
		var weapon_id := ""
		if index < slots.size():
			weapon_id = String(slots[index])
		if not weapon_id.is_empty() and GameData.WEAPONS.has(weapon_id):
			label += "  " + String(GameData.WEAPONS[weapon_id].get("name", weapon_id))
		else:
			label += "  EMPTY"
		canvas.draw_rect(chip, Color(0.06, 0.1, 0.14, 0.9) if not is_active else Color(0.16, 0.22, 0.24, 0.95), true)
		canvas.draw_rect(chip, ACCENT if is_active else PANEL_EDGE, false, 1.5 if is_active else 1.0)
		_text(canvas, Vector2(chip.position.x + 10.0, chip.position.y + 18.0), label,
			11, ACCENT if is_active else TEXT_DIM)

	var weapon_name := String(_data.get("weapon_name", "No Weapon"))
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 60.0), weapon_name.to_upper(), 16, TEXT_MAIN)
	var mag := int(_data.get("mag", 0))
	var mag_max := int(_data.get("mag_max", 0))
	var reserve := int(_data.get("reserve", 0))
	var ammo_color := TEXT_MAIN
	if mag <= 0:
		ammo_color = DANGER
	elif mag <= maxi(1, int(mag_max / 4)):
		ammo_color = Color(0.95, 0.7, 0.3, 1.0)
	_text(canvas, Vector2(rect.position.x + 16.0, rect.position.y + 90.0), "%d" % mag, 26, ammo_color)
	var mag_width := 26.0 + 18.0 * float(str(maxi(mag_max, 0)).length())
	_text(canvas, Vector2(rect.position.x + mag_width, rect.position.y + 88.0),
		"/ %d MAG" % mag_max, 13, TEXT_DIM)
	_text(canvas, Vector2(rect.position.x + 214.0, rect.position.y + 88.0),
		"%d RESERVE" % reserve, 13, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 122.0)

	var reloading := bool(_data.get("reloading", false))
	if reloading:
		var reload_ratio := clampf(float(_data.get("reload_ratio", 0.0)), 0.0, 1.0)
		var bar := Rect2(rect.position.x + 350.0, rect.position.y + 74.0, 86.0, 8.0)
		canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.6), true)
		canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * reload_ratio, bar.size.y)),
			Color(0.45, 0.85, 1.0, 0.95), true)
		canvas.draw_rect(bar, Color(0.0, 0.0, 0.0, 0.5), false, 1.0)
		_text(canvas, Vector2(bar.position.x, bar.position.y - 6.0), "RELOADING", 10, Color(0.45, 0.85, 1.0, 0.95))


func _draw_hint_line(canvas: CanvasItem) -> void:
	_text(canvas, Vector2(0.0, GameData.ARENA_H - 18.0),
		"WASD MOVE   LMB FIRE   R RELOAD   Q SWAP   SPACE MELEE   ESC PAUSE",
		11, Color(0.6, 0.7, 0.78, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, GameData.ARENA_W - 24.0)


func _draw_banner(canvas: CanvasItem) -> void:
	if _banner_timer <= 0.0 or _banner_text.is_empty():
		return
	var elapsed := _banner_duration - _banner_timer
	var alpha := clampf(minf(elapsed / 0.18, _banner_timer / 0.4), 0.0, 1.0)
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var center_x := GameData.ARENA_W * 0.5
	var color := Color(ACCENT.r, ACCENT.g, ACCENT.b, alpha)
	canvas.draw_string(font, Vector2(0.0, 150.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER,
		GameData.ARENA_W, 40, Color(0.0, 0.0, 0.0, alpha * 0.6))
	canvas.draw_string(font, Vector2(0.0, 148.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER,
		GameData.ARENA_W, 40, color)
	var rule_width := minf(float(_banner_text.length()) * 18.0, 420.0)
	canvas.draw_line(Vector2(center_x - rule_width * 0.5, 160.0), Vector2(center_x + rule_width * 0.5, 160.0),
		Color(ACCENT.r, ACCENT.g, ACCENT.b, alpha * 0.45), 1.5, true)
	if not _banner_sub.is_empty():
		canvas.draw_string(font, Vector2(0.0, 186.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER,
			GameData.ARENA_W, 16, Color(TEXT_MAIN.r, TEXT_MAIN.g, TEXT_MAIN.b, alpha * 0.85))


func _draw_crosshair(canvas: CanvasItem) -> void:
	var aim: Vector2 = _data.get("aim_pos", Vector2(GameData.ARENA_W * 0.5, GameData.ARENA_H * 0.5))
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
			Color(0.05, 0.08, 0.1, 0.75), 3.0, true)
		canvas.draw_line(aim + direction * gap, aim + direction * (gap + tick), CROSSHAIR, 1.6, true)
	for index in 4:
		var angle := TAU * float(index) / 4.0 + PI * 0.25
		var direction := Vector2(cos(angle), sin(angle))
		var perp := Vector2(-direction.y, direction.x)
		var anchor := aim + direction * (gap + 12.0)
		canvas.draw_line(anchor, anchor + perp * 4.0, Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.45), 1.2, true)
		canvas.draw_line(anchor, anchor - direction * 4.0, Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.45), 1.2, true)
	canvas.draw_circle(aim, 2.6, Color(0.03, 0.05, 0.06, 0.65))
	canvas.draw_circle(aim, 1.4, CROSSHAIR)
	canvas.draw_arc(aim, gap + tick + 6.0, 0.0, TAU, 24, Color(CROSSHAIR.r, CROSSHAIR.g, CROSSHAIR.b, 0.1), 1.0, true)


func _draw_red_dot(canvas: CanvasItem, aim: Vector2) -> void:
	canvas.draw_circle(aim, 10.0, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.1))
	canvas.draw_circle(aim, 5.0, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.22))
	canvas.draw_arc(aim, 26.0, 0.0, TAU, 52, Color(0.02, 0.03, 0.04, 0.7), 4.0, true)
	canvas.draw_arc(aim, 24.2, 0.0, TAU, 52, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.35), 1.4, true)
	for index in 4:
		var angle := TAU * float(index) / 4.0
		var direction := Vector2(cos(angle), sin(angle))
		canvas.draw_line(aim + direction * 30.0, aim + direction * 37.0,
			Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.45), 1.6, true)
	canvas.draw_circle(aim, 2.2, Color(RED_DOT.r, RED_DOT.g, RED_DOT.b, 0.85))
	canvas.draw_circle(aim, 1.2, Color(1.0, 0.62, 0.56, 1.0))
	canvas.draw_circle(aim + Vector2(-0.5, -0.6), 0.45, Color(1.0, 1.0, 1.0, 0.95))
