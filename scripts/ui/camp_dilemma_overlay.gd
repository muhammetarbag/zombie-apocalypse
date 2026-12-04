class_name CampDilemmaOverlay
extends Control

## Morning Camp Dilemma card overlay: presents a gritty post-apocalyptic
## choice with clear mechanical risk/reward tags and outcome feedback.

signal resolved(result: Dictionary)

const GOLD := Color(0.98, 0.78, 0.32, 1.0)
const CRIMSON := Color(0.92, 0.24, 0.18, 1.0)
const GOOD := Color(0.46, 0.92, 0.50, 1.0)
const BONE := Color(0.94, 0.92, 0.86, 1.0)
const DIM := Color(0.68, 0.66, 0.62, 1.0)

var _dilemma: Dictionary = {}
var _card: PanelContainer = null
var _box: VBoxContainer = null
var _done: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(dilemma: Dictionary) -> void:
	_dilemma = dilemma.duplicate(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.015, 0.016, 0.022, 0.80)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "DilemmaCard"
	_card.custom_minimum_size = Vector2(740.0, 0.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.068, 0.064, 0.060, 0.98)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 34.0
	st.content_margin_right = 34.0
	st.content_margin_top = 26.0
	st.content_margin_bottom = 26.0
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	st.shadow_size = 22
	_card.add_theme_stylebox_override("panel", st)
	center.add_child(_card)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_card.add_child(_box)

	_build_choice_view()


func _build_choice_view() -> void:
	for ch in _box.get_children():
		ch.queue_free()

	var lang: String = Loc.language
	var tag := Label.new()
	tag.text = Loc.t("dilemma.header", [GameState.day]).to_upper()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", CRIMSON)
	_box.add_child(tag)

	var title := Label.new()
	title.text = CampDilemmas.localized(_dilemma.get("title", {}), lang).to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	_box.add_child(title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(0.54, 0.14, 0.11, 0.85)
	_box.add_child(rule)

	var desc := Label.new()
	desc.text = CampDilemmas.localized(_dilemma.get("description", {}), lang)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", BONE)
	_box.add_child(desc)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0.0, 6.0)
	_box.add_child(sp)

	var options: Array = _dilemma.get("options", [])
	for idx in options.size():
		var opt: Dictionary = options[idx]
		var can_afford: bool = GameState.can_afford_dilemma_option(opt)
		var btn := Button.new()
		btn.name = "DilemmaOpt_%d" % idx
		btn.custom_minimum_size = Vector2(0.0, 66.0)
		btn.disabled = not can_afford
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color(0.13, 0.11, 0.10, 0.98) if can_afford else Color(0.08, 0.08, 0.08, 0.82)
		b_st.border_color = Color(0.68, 0.52, 0.24, 0.90) if can_afford else Color(0.28, 0.26, 0.24, 0.55)
		b_st.set_border_width_all(2 if can_afford else 1)
		b_st.set_corner_radius_all(5)
		b_st.content_margin_left = 18.0
		b_st.content_margin_right = 18.0
		b_st.content_margin_top = 10.0
		b_st.content_margin_bottom = 10.0
		btn.add_theme_stylebox_override("normal", b_st)
		var h_st: StyleBoxFlat = b_st.duplicate() as StyleBoxFlat
		h_st.bg_color = Color(0.22, 0.14, 0.11, 0.98)
		h_st.border_color = GOLD
		btn.add_theme_stylebox_override("hover", h_st)
		btn.add_theme_stylebox_override("pressed", h_st)
		btn.add_theme_stylebox_override("disabled", b_st)

		var opt_text: String = CampDilemmas.localized(opt.get("text", {}), lang)
		var effect_line: String = _format_effects(opt.get("effects", {}))
		btn.text = "%s\n%s" % [opt_text, effect_line]
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", BONE if can_afford else DIM)
		btn.add_theme_color_override("font_hover_color", GOLD)
		btn.pressed.connect(_on_option_chosen.bind(idx))
		_box.add_child(btn)


func _on_option_chosen(option_index: int) -> void:
	if _done:
		return
	_play_click()
	var res: Dictionary = GameState.apply_dilemma_option(_dilemma, option_index)
	_show_outcome(res)


func _show_outcome(res: Dictionary) -> void:
	for ch in _box.get_children():
		ch.queue_free()

	var lang: String = Loc.language
	var title := Label.new()
	title.text = CampDilemmas.localized(_dilemma.get("title", {}), lang).to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", GOLD)
	_box.add_child(title)

	var outcome_lbl := Label.new()
	outcome_lbl.text = String(res.get("outcome_text", ""))
	outcome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outcome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outcome_lbl.add_theme_font_size_override("font_size", 17)
	outcome_lbl.add_theme_color_override("font_color", BONE)
	_box.add_child(outcome_lbl)

	var eff_summary: String = _format_effects(res.get("effects", {}))
	if not eff_summary.is_empty():
		var eff_lbl := Label.new()
		eff_lbl.text = eff_summary
		eff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff_lbl.add_theme_font_size_override("font_size", 14)
		eff_lbl.add_theme_color_override("font_color", GOOD)
		_box.add_child(eff_lbl)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0.0, 8.0)
	_box.add_child(sp)

	var ok := Button.new()
	ok.name = "DilemmaContinueBtn"
	ok.text = Loc.t("dilemma.continue").to_upper()
	ok.custom_minimum_size = Vector2(0.0, 48.0)
	ok.add_theme_font_size_override("font_size", 17)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.48, 0.12, 0.10, 1.0)
	st.border_color = GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	ok.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hv.bg_color = Color(0.62, 0.16, 0.13, 1.0)
	ok.add_theme_stylebox_override("hover", hv)
	ok.add_theme_color_override("font_color", BONE)
	ok.pressed.connect(func() -> void:
		if _done:
			return
		_done = true
		_play_click()
		resolved.emit(res)
	)
	_box.add_child(ok)


func _format_effects(effects: Dictionary) -> String:
	var parts: Array[String] = []
	for raw_k in effects.keys():
		var k: String = String(raw_k)
		var v: Variant = effects[raw_k]
		match k:
			"scrap":
				var n: int = int(v)
				if n != 0:
					parts.append("%s%d %s" % ["+" if n > 0 else "", n, Loc.t("hud.scrap")])
			"ammo_pct":
				var p: int = int(round(float(v)))
				if p != 0:
					parts.append("%s%d%% %s" % ["+" if p > 0 else "", p, Loc.t("raid.hud.ammo_lbl")])
			"grenade":
				var n: int = int(v)
				if n != 0:
					parts.append("%s%d %s" % ["+" if n > 0 else "", n, Loc.t("tactical.grenade.short")])
			"molotov":
				var n: int = int(v)
				if n != 0:
					parts.append("%s%d %s" % ["+" if n > 0 else "", n, Loc.t("tactical.molotov.short")])
			"landmine":
				var n: int = int(v)
				if n != 0:
					parts.append("%s%d %s" % ["+" if n > 0 else "", n, Loc.t("trap.landmine.short")])
			"repair_hp":
				var hp: int = int(round(float(v)))
				if hp != 0:
					parts.append("%s%d %s HP" % ["+" if hp > 0 else "", hp, Loc.t("hud.barricade")])
			"next_night_crates":
				var c: int = int(v)
				if c > 0:
					parts.append(Loc.t("dilemma.eff.crates_plus", [c]))
			"next_night_horde_mult":
				var pct: int = int(round((float(v) - 1.0) * 100.0))
				if pct != 0:
					parts.append(Loc.t("dilemma.eff.horde", ["%s%d%%" % ["+" if pct > 0 else "", pct]]))
			"next_night_scrap_mult":
				var pct: int = int(round((float(v) - 1.0) * 100.0))
				if pct != 0:
					parts.append(Loc.t("dilemma.eff.scrap_mult", ["%s%d%%" % ["+" if pct > 0 else "", pct]]))
			"grant_blueprint":
				if bool(v):
					parts.append(Loc.t("dilemma.eff.blueprint"))
	return "  ·  ".join(parts)


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")
