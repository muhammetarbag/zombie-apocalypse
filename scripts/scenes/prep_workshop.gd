class_name PrepWorkshop
extends Control

## Between-night shelter workshop.
## Repair or upgrade the barricade, buy weapons and ammo, equip the two active
## slots, install the five attachment types with a live stat preview, recruit
## survivors and launch the next night.
##
## The armory lives in a SIZE_EXPAND_FILL scroll container so six weapon cards
## plus their attachment rows stay reachable on short screens.

signal start_next_night()
signal return_to_title()

const BACKDROP_JPG := "res://assets/art/bg_night_street.jpg"
const BACKDROP_PNG := "res://assets/art/bg_night_street.png"
const TITLE_BACKDROP_JPG := "res://assets/art/bg_title.jpg"
const REPAIR_RATIO := 0.25
const REPAIR_BASE_COST := 12
const SETTINGS_PANEL_SCRIPT := preload("res://scripts/ui/settings_panel.gd")

const TEXT_MAIN := Color(0.88, 0.94, 0.98, 1.0)
const TEXT_DIM := Color(0.56, 0.66, 0.74, 1.0)
const ACCENT := Color(0.98, 0.78, 0.35, 1.0)
const DANGER := Color(0.95, 0.36, 0.30, 1.0)
const SAFE := Color(0.45, 0.88, 0.55, 1.0)

var _night_label: Label = null
var _scrap_label: Label = null
var _subtitle_label: Label = null
var _barricade_body: VBoxContainer = null
var _survivor_body: VBoxContainer = null
var _weapon_list: VBoxContainer = null
var _defend_button: Button = null
var _settings_panel: Control = null
var _refresh_queued: bool = false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_backdrop()
	_build_layout()
	GameState.state_changed.connect(_on_state_changed)
	_refresh()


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
	veil.color = Color(0.02, 0.03, 0.05, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	root.add_child(_build_header())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)
	body.add_child(_build_left_column())
	body.add_child(_build_armory_column())

	root.add_child(_build_footer())


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	row.add_child(titles)

	var title := Label.new()
	title.text = "SHELTER WORKSHOP"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", ACCENT)
	titles.add_child(title)

	_subtitle_label = Label.new()
	_subtitle_label.text = ""
	_subtitle_label.add_theme_font_size_override("font_size", 13)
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
	_scrap_label.text = "SCRAP 0"
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scrap_label.add_theme_font_size_override("font_size", 24)
	_scrap_label.add_theme_color_override("font_color", ACCENT)
	readout.add_child(_scrap_label)

	_night_label = Label.new()
	_night_label.text = "NIGHT 1"
	_night_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_night_label.add_theme_font_size_override("font_size", 12)
	_night_label.add_theme_color_override("font_color", TEXT_DIM)
	readout.add_child(_night_label)

	var settings_button := Button.new()
	settings_button.text = "SETTINGS"
	settings_button.custom_minimum_size = Vector2(104.0, 36.0)
	settings_button.add_theme_font_size_override("font_size", 12)
	settings_button.add_theme_color_override("font_color", TEXT_MAIN)
	settings_button.add_theme_stylebox_override("normal", _button_style(Color(0.14, 0.19, 0.25)))
	settings_button.add_theme_stylebox_override("hover", _button_style(Color(0.2, 0.27, 0.33)))
	settings_button.add_theme_stylebox_override("pressed", _button_style(Color(0.1, 0.15, 0.19)))
	settings_button.pressed.connect(_on_settings_pressed)
	row.add_child(settings_button)

	var menu := Button.new()
	menu.text = "MAIN MENU"
	menu.custom_minimum_size = Vector2(120.0, 36.0)
	menu.add_theme_font_size_override("font_size", 12)
	menu.pressed.connect(_on_main_menu_pressed)
	row.add_child(menu)

	return row


func _build_left_column() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(380.0, 0.0)
	column.add_theme_constant_override("separation", 12)

	_barricade_body = _make_panel(column, "BARRICADE")
	_survivor_body = _make_panel(column, "SURVIVORS")

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(filler)
	return column


func _build_armory_column() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)

	var armory := _make_panel(column, "ARMORY", true)

	var hint := Label.new()
	hint.text = "Buy weapons, equip slot 1 or 2, restock ammo and install attachments. Stats update live."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	armory.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.name = "ArmoryScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	armory.add_child(scroll)

	_weapon_list = VBoxContainer.new()
	_weapon_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_weapon_list)

	return column


func _build_footer() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var hint := Label.new()
	hint.text = "Scrap is earned by dropping the horde. Everything you buy here carries into the next night."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", TEXT_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hint)

	_defend_button = Button.new()
	_defend_button.text = "DEFEND NIGHT 1"
	_defend_button.custom_minimum_size = Vector2(280.0, 52.0)
	_defend_button.add_theme_font_size_override("font_size", 18)
	_defend_button.add_theme_color_override("font_color", Color(0.06, 0.07, 0.08))
	_defend_button.add_theme_stylebox_override("normal", _button_style(ACCENT))
	_defend_button.add_theme_stylebox_override("hover", _button_style(ACCENT.lightened(0.15)))
	_defend_button.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.15)))
	_defend_button.pressed.connect(_on_defend_pressed)
	row.add_child(_defend_button)

	return row


func _make_panel(parent: Node, title_text: String, expand: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	if expand:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var header := Label.new()
	header.text = title_text
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", ACCENT)
	box.add_child(header)
	return box


func _on_state_changed() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_refresh")


func _refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	_refresh_header()
	_refresh_barricade()
	_refresh_survivors()
	_refresh_weapons()


func _refresh_header() -> void:
	if _scrap_label != null:
		_scrap_label.text = "SCRAP %d" % GameState.scrap
	if _night_label != null:
		var total := "ENDLESS" if GameState.endless_mode else "%d" % GameData.CAMPAIGN_DAYS
		_night_label.text = "NIGHT %d OF %s" % [GameState.day, total]
	if _subtitle_label != null:
		var config := GameData.get_wave_config(GameState.day)
		var text := "Night %d of %s  -  %d hostiles expected" % [
			GameState.day,
			"the endless horde" if GameState.endless_mode else str(GameData.CAMPAIGN_DAYS),
			int(config.get("total_count", 0)),
		]
		if bool(config.get("is_final", false)):
			text += "  -  FINAL STAND"
		_subtitle_label.text = text
	if _defend_button != null:
		_defend_button.text = "DEFEND NIGHT %d" % GameState.day


func _refresh_barricade() -> void:
	if _barricade_body == null:
		return
	_clear(_barricade_body)
	var tier_data := GameState.get_barricade_tier_data()
	var max_hp := maxf(GameState.barricade_max_hp, 1.0)
	var hp := clampf(GameState.barricade_hp, 0.0, max_hp)
	var ratio := hp / max_hp

	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = String(tier_data.get("name", "Barricade"))
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", TEXT_MAIN)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var tier_label := Label.new()
	tier_label.text = "TIER %d / %d" % [GameState.barricade_tier,
		maxi(GameData.BARRICADE_TIERS.size() - 1, 0)]
	tier_label.add_theme_font_size_override("font_size", 12)
	tier_label.add_theme_color_override("font_color", TEXT_DIM)
	row.add_child(tier_label)
	_barricade_body.add_child(row)

	var progress := ProgressBar.new()
	progress.min_value = 0.0
	progress.max_value = max_hp
	progress.value = hp
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0.0, 12.0)
	progress.add_theme_stylebox_override("background", _bar_style(Color(0.0, 0.0, 0.0, 0.55)))
	progress.add_theme_stylebox_override("fill", _bar_style(_hp_color(ratio)))
	_barricade_body.add_child(progress)

	var hp_label := Label.new()
	hp_label.text = "Integrity %d / %d  (%d%%)" % [int(round(hp)), int(round(max_hp)),
		int(round(ratio * 100.0))]
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.add_theme_color_override("font_color", _hp_color(ratio))
	_barricade_body.add_child(hp_label)

	var desc := Label.new()
	desc.text = String(tier_data.get("desc", ""))
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_barricade_body.add_child(desc)

	var missing := max_hp - hp
	var repair_cost := REPAIR_BASE_COST + GameState.barricade_tier * 6
	var repair_amount := minf(ceil(max_hp * REPAIR_RATIO), missing)
	var repair := _action_button("REPAIR +%d HP   (%d SCRAP)" % [int(repair_amount), repair_cost],
		_on_repair_pressed)
	if missing <= 0.5:
		repair.text = "BARRICADE AT FULL INTEGRITY"
		repair.disabled = true
	else:
		repair.disabled = GameState.scrap < repair_cost
	_barricade_body.add_child(repair)

	var next_tier := GameState.barricade_tier + 1
	if next_tier < GameData.BARRICADE_TIERS.size():
		var next_data: Dictionary = GameData.BARRICADE_TIERS[next_tier]
		var upgrade_cost := int(next_data.get("upgrade_cost", 0))
		var upgrade := _action_button("UPGRADE -> %s   (%d SCRAP)" % [
			String(next_data.get("name", "")), upgrade_cost], _on_upgrade_pressed)
		upgrade.disabled = GameState.scrap < upgrade_cost
		upgrade.tooltip_text = String(next_data.get("desc", ""))
		_barricade_body.add_child(upgrade)
	else:
		var maxed := _action_button("MAXIMUM TIER REACHED", Callable())
		maxed.disabled = true
		_barricade_body.add_child(maxed)


func _refresh_survivors() -> void:
	if _survivor_body == null:
		return
	_clear(_survivor_body)
	if GameState.allies.is_empty():
		var empty := Label.new()
		empty.text = "No survivors yet. Recruit an AI companion to cover the line."
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", TEXT_DIM)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_survivor_body.add_child(empty)
	for entry in GameState.allies:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = String(entry.get("name", "Survivor"))
		name_label.add_theme_font_size_override("font_size", 14)
		name_label.add_theme_color_override("font_color", TEXT_MAIN)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var weapon_id := String(entry.get("weapon_id", "pistol"))
		var weapon_name := weapon_id
		if GameData.WEAPONS.has(weapon_id):
			weapon_name = String(GameData.WEAPONS[weapon_id].get("name", weapon_id))
		var weapon_label := Label.new()
		weapon_label.text = "%s   %d%% ACC" % [weapon_name,
			int(round(float(entry.get("accuracy", 0.0)) * 100.0))]
		weapon_label.add_theme_font_size_override("font_size", 11)
		weapon_label.add_theme_color_override("font_color", TEXT_DIM)
		row.add_child(weapon_label)
		_survivor_body.add_child(row)

	var recruit := _action_button("RECRUIT SURVIVOR   (%d / %d)" % [
		GameState.allies.size(), GameData.MAX_ALLIES], _on_recruit_pressed)
	recruit.disabled = GameState.allies.size() >= GameData.MAX_ALLIES
	_survivor_body.add_child(recruit)


func _refresh_weapons() -> void:
	if _weapon_list == null:
		return
	_clear(_weapon_list)
	for weapon_id in GameData.WEAPON_ORDER:
		_weapon_list.add_child(_build_weapon_card(String(weapon_id)))


func _build_weapon_card(weapon_id: String) -> Control:
	var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	var owned := GameState.unlocked_weapons.has(weapon_id)
	var effective := GameState.get_weapon_stats(weapon_id)
	if effective.is_empty():
		effective = base

	var card := PanelContainer.new()
	var style := _panel_style()
	style.bg_color = Color(0.05, 0.08, 0.11, 0.9) if owned else Color(0.04, 0.05, 0.07, 0.85)
	style.border_color = Color(0.75, 0.62, 0.32, 0.5) if _is_equipped(weapon_id) \
		else Color(0.3, 0.55, 0.68, 0.28)
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var header := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = String(base.get("name", weapon_id)).to_upper()
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", TEXT_MAIN if owned else TEXT_DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)

	var status := Label.new()
	status.add_theme_font_size_override("font_size", 11)
	if owned:
		status.text = "EQUIPPED" if _is_equipped(weapon_id) else "OWNED"
		status.add_theme_color_override("font_color", ACCENT if _is_equipped(weapon_id) else SAFE)
	else:
		status.text = "LOCKED - NIGHT %d" % int(base.get("unlock_day", 1))
		status.add_theme_color_override("font_color", DANGER)
	header.add_child(status)
	box.add_child(header)

	var stats_row := HFlowContainer.new()
	stats_row.add_theme_constant_override("h_separation", 14)
	stats_row.add_theme_constant_override("v_separation", 2)
	_add_stat_chip(stats_row, "DMG", float(base.get("damage", 0.0)),
		float(effective.get("damage", 0.0)), "", 1)
	_add_stat_chip(stats_row, "MAG", float(base.get("mag_size", 0)),
		float(effective.get("mag_size", 0)), "", 0)
	_add_stat_chip(stats_row, "SPREAD", float(base.get("spread_deg", 0.0)),
		float(effective.get("spread_deg", 0.0)), " deg", 1)
	_add_stat_chip(stats_row, "RECOIL", float(base.get("recoil", 0.0)),
		float(effective.get("recoil", 0.0)), "", 1)
	_add_stat_chip(stats_row, "RELOAD", float(base.get("reload_time", 0.0)),
		float(effective.get("reload_time", 0.0)), "s", 2)
	_add_stat_row_fixed(stats_row, "ROF", "%.1f/s" % float(base.get("fire_rate", 0.0)))
	_add_stat_row_fixed(stats_row, "HEAD", "x%.2f" % float(effective.get("headshot_mult", 1.0)))
	var blast := float(effective.get("world_blast_radius", 0.0))
	if blast > 0.0:
		_add_stat_row_fixed(stats_row, "BLAST", String.num(blast, 1) + " m")
	box.add_child(stats_row)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)

	if not owned:
		var cost := int(base.get("unlock_cost", 0))
		var unlock_day := int(base.get("unlock_day", 1))
		if GameState.day < unlock_day:
			var locked := _small_button("UNLOCKS NIGHT %d" % unlock_day, Callable())
			locked.disabled = true
			actions.add_child(locked)
		else:
			var buy := _small_button("BUY  %d SCRAP" % cost, _on_buy_weapon.bind(weapon_id))
			buy.disabled = GameState.scrap < cost
			actions.add_child(buy)
	else:
		var slot_one := _small_button("EQUIP SLOT 1", _on_equip.bind(weapon_id, 0))
		slot_one.disabled = _slot_weapon_id(0) == weapon_id
		actions.add_child(slot_one)

		var slot_two := _small_button("EQUIP SLOT 2", _on_equip.bind(weapon_id, 1))
		slot_two.disabled = _slot_weapon_id(1) == weapon_id
		actions.add_child(slot_two)

		var ammo_cost := int(base.get("ammo_cost", 0))
		var ammo_amount := int(base.get("ammo_pack_amount", 0))
		var ammo := _small_button("+%d AMMO  %d SCRAP" % [ammo_amount, ammo_cost],
			_on_buy_ammo.bind(weapon_id))
		ammo.disabled = GameState.scrap < ammo_cost
		actions.add_child(ammo)

	var reserve_label := Label.new()
	reserve_label.text = "RESERVE %d   MAG %d / %d" % [
		int(GameState.weapon_reserve.get(weapon_id, 0)),
		int(GameState.weapon_mag.get(weapon_id, 0)),
		int(effective.get("mag_size", 0)),
	]
	reserve_label.add_theme_font_size_override("font_size", 11)
	reserve_label.add_theme_color_override("font_color", TEXT_DIM)
	box.add_child(reserve_label)

	var mods := HFlowContainer.new()
	mods.add_theme_constant_override("h_separation", 6)
	mods.add_theme_constant_override("v_separation", 4)
	box.add_child(mods)
	for att_id in GameData.ATTACHMENT_ORDER:
		mods.add_child(_attachment_button(weapon_id, String(att_id), owned))

	return card


func _attachment_button(weapon_id: String, att_id: String, weapon_owned: bool) -> Button:
	var data: Dictionary = GameData.ATTACHMENTS.get(att_id, {})
	var installed := GameState.has_attachment(weapon_id, att_id)
	var cost := int(data.get("cost", 0))
	var button := Button.new()
	button.custom_minimum_size = Vector2(0.0, 26.0)
	button.add_theme_font_size_override("font_size", 11)
	button.tooltip_text = String(data.get("desc", ""))
	if installed:
		button.text = "%s  [INSTALLED]" % String(data.get("name", att_id))
		button.add_theme_color_override("font_color", SAFE)
		button.disabled = true
	else:
		button.text = "%s  %d" % [String(data.get("name", att_id)), cost]
		button.disabled = not weapon_owned or GameState.scrap < cost
		if weapon_owned:
			button.pressed.connect(_on_buy_attachment.bind(weapon_id, att_id))
	return button


func _add_stat_chip(row: HFlowContainer, label_text: String, base_value: float, value: float,
		suffix: String, decimals: int) -> void:
	var changed := not is_equal_approx(base_value, value)
	var text := "%s %s%s" % [label_text, _format_number(value, decimals), suffix]
	if changed:
		text = "%s %s%s -> %s%s" % [label_text, _format_number(base_value, decimals), suffix,
			_format_number(value, decimals), suffix]
	var chip := Label.new()
	chip.text = text
	chip.add_theme_font_size_override("font_size", 11)
	chip.add_theme_color_override("font_color", ACCENT if changed else TEXT_DIM)
	row.add_child(chip)


func _add_stat_row_fixed(row: HFlowContainer, label_text: String, value_text: String) -> void:
	var chip := Label.new()
	chip.text = "%s %s" % [label_text, value_text]
	chip.add_theme_font_size_override("font_size", 11)
	chip.add_theme_color_override("font_color", TEXT_DIM)
	row.add_child(chip)


func _format_number(value: float, decimals: int) -> String:
	if decimals <= 0:
		return str(int(round(value)))
	return String.num(value, decimals)


func _slot_weapon_id(index: int) -> String:
	if index < 0 or index >= GameState.equipped_slots.size():
		return ""
	return String(GameState.equipped_slots[index])


func _is_equipped(weapon_id: String) -> bool:
	for slot in GameState.equipped_slots:
		if String(slot) == weapon_id:
			return true
	return false


func _on_repair_pressed() -> void:
	var missing := GameState.barricade_max_hp - GameState.barricade_hp
	if missing <= 0.5:
		return
	var amount := minf(ceil(GameState.barricade_max_hp * REPAIR_RATIO), missing)
	GameState.repair_barricade(amount, REPAIR_BASE_COST + GameState.barricade_tier * 6)


func _on_upgrade_pressed() -> void:
	GameState.upgrade_barricade()


func _on_recruit_pressed() -> void:
	GameState.recruit_ally()


func _on_buy_weapon(weapon_id: String) -> void:
	GameState.buy_weapon(weapon_id)


func _on_equip(weapon_id: String, slot_index: int) -> void:
	GameState.equip_weapon(slot_index, weapon_id)


func _on_buy_ammo(weapon_id: String) -> void:
	GameState.buy_ammo(weapon_id)


func _on_buy_attachment(weapon_id: String, att_id: String) -> void:
	GameState.buy_attachment(weapon_id, att_id)


func _on_defend_pressed() -> void:
	GameState.save_game()
	start_next_night.emit()


func _on_settings_pressed() -> void:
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
	GameState.save_game()
	return_to_title.emit()


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _action_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 34.0)
	button.add_theme_font_size_override("font_size", 13)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button


func _small_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 28.0)
	button.add_theme_font_size_override("font_size", 11)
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
	style.bg_color = Color(0.04, 0.06, 0.09, 0.88)
	style.border_color = Color(0.3, 0.55, 0.68, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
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
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	return style


func _load_backdrop() -> Texture2D:
	var candidates: Array[String] = [BACKDROP_JPG, BACKDROP_PNG, TITLE_BACKDROP_JPG]
	for path in candidates:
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
		var color := Color(0.02, 0.03, 0.05).lerp(Color(0.06, 0.065, 0.09),
			clampf(ratio * 1.5, 0.0, 1.0))
		image.fill_rect(Rect2i(0, y, width, 1), color)
	image.fill_rect(Rect2i(0, 96, width, height - 96), Color(0.025, 0.028, 0.035))
	for index in 12:
		var block_x := (index * 37) % width
		image.fill_rect(Rect2i(block_x, 40 + (index * 13) % 46, 16, 56),
			Color(0.02, 0.024, 0.032))
	return ImageTexture.create_from_image(image)
