class_name TutorialOverlay
extends Control

## Reusable What / Why / How onboarding overlay supporting:
##   1) Multi-step spotlight tours (cuts out a glowing window over a real UI/camp hotspot)
##   2) Single-card pre-combat / pre-raid briefings
##   3) Live non-blocking action checklist (`LiveTaskStrip`)

signal finished()

const DESIGN := Vector2(1920.0, 1080.0)
const PORTRAIT_REX := "res://assets/wto/portrait_rex.png"
const GOLD := Color(0.98, 0.78, 0.34, 1.0)
const CRIMSON := Color(0.94, 0.34, 0.26, 1.0)
const CYAN := Color(0.46, 0.86, 0.98, 1.0)
const GOOD := Color(0.46, 0.90, 0.48, 1.0)
const BONE := Color(0.94, 0.92, 0.86, 1.0)
const BONE_DIM := Color(0.72, 0.70, 0.66, 1.0)

var _steps: Array[Dictionary] = []
var _index: int = 0
var _done: bool = false
var _pulse_time: float = 0.0
var _card: PanelContainer = null
var _portrait_tex: Texture2D = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(steps: Array[Dictionary]) -> void:
	_steps = steps.duplicate(true)
	_index = 0
	_done = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if ResourceLoader.exists(PORTRAIT_REX):
		_portrait_tex = ResourceLoader.load(PORTRAIT_REX) as Texture2D
	_build_step()


func get_step_index() -> int:
	return _index


func _process(delta: float) -> void:
	_pulse_time += delta
	queue_redraw()


func _scaled_spotlight() -> Rect2:
	if _index < 0 or _index >= _steps.size():
		return Rect2()
	var raw: Variant = _steps[_index].get("spotlight", Rect2())
	if not (raw is Rect2):
		return Rect2()
	var r: Rect2 = raw as Rect2
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return Rect2()
	var area: Vector2 = size if (size.x > 4.0 and size.y > 4.0) else DESIGN
	var factor: float = minf(area.x / DESIGN.x, area.y / DESIGN.y)
	var offset := Vector2((area.x - DESIGN.x * factor) * 0.5, (area.y - DESIGN.y * factor) * 0.5)
	return Rect2(offset + r.position * factor, r.size * factor)


func _draw() -> void:
	var area: Vector2 = size if (size.x > 4.0 and size.y > 4.0) else DESIGN
	var veil := Color(0.02, 0.022, 0.028, 0.76)
	var spot: Rect2 = _scaled_spotlight()
	if spot.size.x <= 1.0 or spot.size.y <= 1.0:
		draw_rect(Rect2(Vector2.ZERO, area), veil)
		return

	# Draw 4 dark rectangles around the spotlight cutout so the highlighted building stays vivid!
	var x0: float = clampf(spot.position.x, 0.0, area.x)
	var y0: float = clampf(spot.position.y, 0.0, area.y)
	var x1: float = clampf(spot.end.x, 0.0, area.x)
	var y1: float = clampf(spot.end.y, 0.0, area.y)
	if y0 > 0.0:
		draw_rect(Rect2(0.0, 0.0, area.x, y0), veil)
	if y1 < area.y:
		draw_rect(Rect2(0.0, y1, area.x, area.y - y1), veil)
	if x0 > 0.0 and y1 > y0:
		draw_rect(Rect2(0.0, y0, x0, y1 - y0), veil)
	if x1 < area.x and y1 > y0:
		draw_rect(Rect2(x1, y0, area.x - x1, y1 - y0), veil)

	# Glowing animated golden spotlight frame around target
	var pulse: float = 0.65 + 0.35 * sin(_pulse_time * 5.0)
	draw_rect(spot.grow(6.0), Color(0.98, 0.78, 0.32, 0.25 * pulse), false, 6.0)
	draw_rect(spot, Color(0.98, 0.82, 0.36, 0.92), false, 3.0)


func _build_step() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	if _index < 0 or _index >= _steps.size():
		_finish()
		return

	var step: Dictionary = _steps[_index]
	var card := PanelContainer.new()
	card.name = "TutorialCard"
	card.custom_minimum_size = Vector2(720.0, 0.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.062, 0.058, 0.055, 0.98)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 28.0
	st.content_margin_right = 28.0
	st.content_margin_top = 22.0
	st.content_margin_bottom = 22.0
	card.add_theme_stylebox_override("panel", st)
	add_child(card)
	_card = card

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	# Top header row: Rex portrait + Step badge + Title
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 16)
	vbox.add_child(hdr)

	if _portrait_tex != null:
		var pframe := PanelContainer.new()
		var pst := StyleBoxFlat.new()
		pst.bg_color = Color(0.11, 0.10, 0.09, 1.0)
		pst.border_color = GOLD
		pst.set_border_width_all(2)
		pst.set_corner_radius_all(4)
		pframe.add_theme_stylebox_override("panel", pst)
		hdr.add_child(pframe)
		var pr := TextureRect.new()
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pr.custom_minimum_size = Vector2(68.0, 68.0)
		pr.texture = _portrait_tex
		pframe.add_child(pr)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 4)
	hdr.add_child(title_box)

	if _steps.size() > 1:
		var badge := Label.new()
		badge.text = Loc.t("tut.step_fmt", [_index + 1, _steps.size()])
		badge.add_theme_font_size_override("font_size", 12)
		badge.add_theme_color_override("font_color", GOLD)
		title_box.add_child(badge)

	var title_lbl := Label.new()
	title_lbl.text = String(step.get("title", "")).to_upper()
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", BONE)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(title_lbl)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(0.56, 0.15, 0.12, 0.90)
	vbox.add_child(rule)

	# Structured WHAT / WHY / HOW sections
	_add_section(vbox, Loc.t("tut.what"), String(step.get("what", "")), GOLD)
	_add_section(vbox, Loc.t("tut.why"), String(step.get("why", "")), CRIMSON)
	_add_section(vbox, Loc.t("tut.how"), String(step.get("how", "")), CYAN)

	# Bottom action buttons: SKIP + NEXT / GOT IT
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var skip_btn := _make_btn(Loc.t("tut.skip"), false)
	skip_btn.name = "TutorialSkipButton"
	skip_btn.custom_minimum_size = Vector2(140.0, 44.0)
	skip_btn.pressed.connect(_finish)
	btn_row.add_child(skip_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)

	var is_last: bool = (_index >= _steps.size() - 1)
	var next_txt: String = Loc.t("tut.got_it") if is_last else ("%s (%d/%d) >" % [Loc.t("tut.next"), _index + 1, _steps.size()])
	var next_btn := _make_btn(next_txt, true)
	next_btn.name = "TutorialNextButton"
	next_btn.custom_minimum_size = Vector2(240.0, 44.0)
	next_btn.pressed.connect(_advance)
	btn_row.add_child(next_btn)

	call_deferred("_position_card")


func _position_card() -> void:
	if _card == null or not is_instance_valid(_card):
		return
	var area: Vector2 = size if (size.x > 4.0 and size.y > 4.0) else DESIGN
	var csize: Vector2 = _card.get_combined_minimum_size()
	csize.x = maxf(csize.x, 720.0)
	_card.size = csize
	var spot: Rect2 = _scaled_spotlight()
	if spot.size.x <= 1.0 or spot.size.y <= 1.0:
		_card.position = ((area - csize) * 0.5).round()
		return
	# Place card on the opposite horizontal side of the spotlight so the highlighted building stays clear!
	var spot_cx: float = spot.position.x + spot.size.x * 0.5
	var px: float = (area.x - csize.x - 54.0) if spot_cx < area.x * 0.52 else 54.0
	var py: float = clampf((area.y - csize.y) * 0.52, 130.0, area.y - csize.y - 120.0)
	_card.position = Vector2(px, py).round()


func _add_section(parent: VBoxContainer, tag: String, body: String, tag_col: Color) -> void:
	if body.is_empty():
		return
	var panel := PanelContainer.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.095, 0.090, 0.085, 0.94)
	pst.border_color = Color(tag_col.r, tag_col.g, tag_col.b, 0.45)
	pst.border_width_left = 4
	pst.set_corner_radius_all(4)
	pst.content_margin_left = 14.0
	pst.content_margin_right = 14.0
	pst.content_margin_top = 9.0
	pst.content_margin_bottom = 9.0
	panel.add_theme_stylebox_override("panel", pst)
	parent.add_child(panel)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 3)
	panel.add_child(inner)

	var tag_lbl := Label.new()
	tag_lbl.text = tag
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", tag_col)
	inner.add_child(tag_lbl)

	var body_lbl := Label.new()
	body_lbl.text = body
	body_lbl.add_theme_font_size_override("font_size", 15)
	body_lbl.add_theme_color_override("font_color", BONE)
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(body_lbl)


func _make_btn(txt: String, accent: bool) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.50, 0.13, 0.10, 1.0) if accent else Color(0.14, 0.13, 0.12, 1.0)
	st.border_color = GOLD if accent else Color(0.36, 0.34, 0.30, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hv.bg_color = st.bg_color.lightened(0.14)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_color_override("font_color", BONE)
	return btn


func _input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_advance()
		elif ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish()


func _advance() -> void:
	_play_click()
	_index += 1
	if _index >= _steps.size():
		_finish()
	else:
		_build_step()


func _finish() -> void:
	if _done:
		return
	_done = true
	_play_click()
	finished.emit()
	queue_free()


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")


class LiveTaskStrip extends Node2D:
	## Non-blocking live 3-step checklist rendered cleanly during Night 1 or First Raid.
	var _tasks: Array[Dictionary] = []
	var _done_timer: float = -1.0
	var _completed: bool = false
	var anchor_pos: Vector2 = Vector2(1460.0, 118.0)

	func setup_tasks(labels: Array[String]) -> void:
		_tasks.clear()
		for lbl in labels:
			_tasks.append({"text": lbl, "done": false})
		_done_timer = -1.0
		_completed = false
		visible = true
		queue_redraw()

	func mark_done(idx: int) -> void:
		if idx < 0 or idx >= _tasks.size() or bool(_tasks[idx]["done"]):
			return
		_tasks[idx]["done"] = true
		var all_ok: bool = true
		for t in _tasks:
			if not bool(t["done"]):
				all_ok = false
				break
		if all_ok and not _completed:
			_completed = true
			_done_timer = 2.4
		queue_redraw()

	func _process(delta: float) -> void:
		if _done_timer > 0.0:
			_done_timer -= delta
			if _done_timer <= 0.0:
				visible = false
				queue_free()

	func _draw() -> void:
		if _tasks.is_empty():
			return
		var font: Font = ThemeDB.fallback_font
		var w: float = 436.0
		var h: float = 34.0 + float(_tasks.size()) * 28.0 + 12.0
		var box := Rect2(anchor_pos, Vector2(w, h))
		draw_rect(box, Color(0.05, 0.048, 0.046, 0.88))
		draw_rect(box, Color(0.46, 0.90, 0.48, 0.92) if _completed else Color(0.98, 0.78, 0.32, 0.88), false, 2.0)

		var header: String = Loc.t("tut.battle.done") if _completed else Loc.t("tut.guide_btn").to_upper()
		draw_string(font, anchor_pos + Vector2(14.0, 22.0), header, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13,
			Color(0.48, 0.94, 0.50) if _completed else Color(0.98, 0.80, 0.36))

		for i in _tasks.size():
			var t: Dictionary = _tasks[i]
			var done_flag: bool = bool(t["done"])
			var y: float = anchor_pos.y + 48.0 + float(i) * 28.0
			var prefix: String = "[OK] " if done_flag else ("[ %d ] " % [i + 1])
			var col: Color = Color(0.48, 0.92, 0.50) if done_flag else Color(0.92, 0.90, 0.84)
			draw_string(font, Vector2(anchor_pos.x + 14.0, y), prefix + String(t["text"]),
				HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13, col)
