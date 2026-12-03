class_name WtoBattleExtras
extends RefCounted

## Phase 3 battle sub-components for Wipe Them Out!:
##   - BarricadeVisual: renders Steel Plating / Barbed Wire / Shock Bunker arcs
##     and dynamic damage cracks/smoke directly along the diorama barricade line.
##   - AtmosphereOverlay: night-escalating rain, ground splashes, lightning
##     flashes, boss crimson alarm vignette, and low-barricade emergency pulse.
##   - SupplyCrate: parachuting field drop that breaks when shot to grant
##     scrap, active weapon ammo, or barricade repair.
##   - NightSummaryOverlay: end-of-night breakdown card with flawless bonus.


class BarricadeVisual extends Node2D:
	var tier: int = 0
	var hp_ratio: float = 1.0
	var _time: float = 0.0
	var _smoke: Array[Dictionary] = []
	var _smoke_cd: float = 0.0

	func _process(delta: float) -> void:
		_time += delta
		var need_redraw: bool = tier >= 3 or hp_ratio < 0.75
		if hp_ratio < 0.72:
			_smoke_cd -= delta
			if _smoke_cd <= 0.0:
				_smoke_cd = lerpf(0.08, 0.34, clampf(hp_ratio / 0.72, 0.0, 1.0))
				var t_lane: float = randf_range(0.08, 0.92)
				var base_p: Vector2 = IsoMath.barricade_point(t_lane) + Vector2(0.0, randf_range(-34.0, -8.0))
				_smoke.append({
					"pos": base_p,
					"vel": Vector2(randf_range(-12.0, 18.0), randf_range(-42.0, -24.0)),
					"r": randf_range(6.0, 14.0),
					"t": 0.0,
					"dur": randf_range(0.75, 1.30),
				})
		for i in range(_smoke.size() - 1, -1, -1):
			var p: Dictionary = _smoke[i]
			p["t"] = float(p["t"]) + delta
			if float(p["t"]) >= float(p["dur"]):
				_smoke.remove_at(i)
				continue
			p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
			p["r"] = float(p["r"]) + delta * 9.0
			need_redraw = true
		if need_redraw:
			queue_redraw()

	func set_barricade_state(p_tier: int, p_hp_ratio: float) -> void:
		var changed: bool = (tier != p_tier) or (absf(hp_ratio - p_hp_ratio) > 0.02)
		tier = clampi(p_tier, 0, 3)
		hp_ratio = clampf(p_hp_ratio, 0.0, 1.0)
		if changed:
			queue_redraw()

	func _draw() -> void:
		var a: Vector2 = IsoMath.BARRICADE_A
		var b: Vector2 = IsoMath.BARRICADE_B
		var normal: Vector2 = IsoMath.barricade_normal()

		# Tier 1+: Bolted steel armor plates along the front of the wooden fence
		if tier >= 1:
			var plate_count: int = 9
			for i in plate_count:
				var t0: float = (float(i) + 0.06) / float(plate_count)
				var t1: float = (float(i) + 0.94) / float(plate_count)
				var p0: Vector2 = a.lerp(b, t0) - normal * 4.0
				var p1: Vector2 = a.lerp(b, t1) - normal * 4.0
				var top0: Vector2 = p0 + Vector2(0.0, -40.0)
				var top1: Vector2 = p1 + Vector2(0.0, -40.0)
				var quad := PackedVector2Array([top0, top1, p1, p0])
				draw_colored_polygon(quad, Color(0.24, 0.28, 0.32, 0.84))
				draw_polyline(PackedVector2Array([top0, top1, p1, p0, top0]), Color(0.10, 0.11, 0.13, 0.92), 2.2, true)
				draw_line(top0 + Vector2(0.0, 3.0), top1 + Vector2(0.0, 3.0), Color(0.56, 0.62, 0.68, 0.65), 1.8, true)
				# Steel rivets
				draw_circle(top0.lerp(p0, 0.28).lerp(top1.lerp(p1, 0.28), 0.18), 2.3, Color(0.72, 0.76, 0.80, 0.85))
				draw_circle(top0.lerp(p0, 0.28).lerp(top1.lerp(p1, 0.28), 0.82), 2.3, Color(0.72, 0.76, 0.80, 0.85))

		# Tier 2+: Razor barbed-wire coils mounted along the top rim
		if tier >= 2:
			var coil_steps: int = 44
			var wire_pts := PackedVector2Array()
			for i in range(coil_steps + 1):
				var frac: float = float(i) / float(coil_steps)
				var base_p: Vector2 = a.lerp(b, frac) + Vector2(0.0, -46.0)
				var wave: float = sin(frac * TAU * 11.0) * 9.0
				var lift: float = cos(frac * TAU * 11.0) * 6.0
				wire_pts.append(base_p + normal * wave + Vector2(0.0, lift))
			draw_polyline(wire_pts, Color(0.14, 0.16, 0.18, 0.95), 3.4, true)
			draw_polyline(wire_pts, Color(0.78, 0.82, 0.86, 0.88), 1.5, true)

		# Tier 3: Electrified Shock Bunker pylons + live crackling cyan arcs!
		if tier >= 3:
			var pylons: Array[Vector2] = []
			for i in 5:
				var frac: float = 0.08 + float(i) * 0.21
				var base_p: Vector2 = a.lerp(b, frac)
				var top_p: Vector2 = base_p + Vector2(0.0, -68.0)
				pylons.append(top_p)
				draw_line(base_p, top_p, Color(0.18, 0.22, 0.26, 0.96), 6.0, true)
				draw_circle(top_p, 6.5, Color(0.16, 0.82, 0.98, 0.92))
				draw_circle(top_p, 11.0, Color(0.16, 0.82, 0.98, 0.22 + 0.14 * sin(_time * 12.0 + float(i))))
			for i in range(pylons.size() - 1):
				var p0: Vector2 = pylons[i]
				var p1: Vector2 = pylons[i + 1]
				var arc := PackedVector2Array()
				var segs: int = 7
				for s in range(segs + 1):
					var f: float = float(s) / float(segs)
					var pt: Vector2 = p0.lerp(p1, f)
					if s > 0 and s < segs:
						var jitter: float = sin(_time * 28.0 + float(i * 11 + s * 5)) * 8.5
						pt += Vector2(jitter * 0.5, jitter)
					arc.append(pt)
				draw_polyline(arc, Color(0.18, 0.72, 1.0, 0.42), 6.0, true)
				draw_polyline(arc, Color(0.84, 0.98, 1.0, 0.95), 2.0, true)

		# Damage cracks & rising smoke when barricade is below 75% HP
		if hp_ratio < 0.75:
			var cracks: int = int((1.0 - hp_ratio) * 8.0)
			for i in cracks:
				var frac: float = fmod(0.13 + float(i) * 0.23, 0.88)
				var p: Vector2 = a.lerp(b, frac) + Vector2(0.0, -18.0)
				draw_line(p + Vector2(-10.0, -14.0), p + Vector2(4.0, 2.0), Color(0.06, 0.04, 0.04, 0.85), 2.5, true)
				draw_line(p + Vector2(4.0, 2.0), p + Vector2(-5.0, 14.0), Color(0.06, 0.04, 0.04, 0.85), 2.0, true)

		for pt in _smoke:
			var u: float = clampf(float(pt["t"]) / float(pt["dur"]), 0.0, 1.0)
			var col := Color(0.16, 0.14, 0.13, (1.0 - u) * 0.34)
			draw_circle(Vector2(pt["pos"]), float(pt["r"]), col)


class AtmosphereOverlay extends CanvasLayer:
	signal thunder_triggered()

	var _canvas: _AtmosDraw = null
	var _day: int = 1
	var _boss_active: bool = false
	var _low_hp_ratio: float = 1.0
	var _lightning_alpha: float = 0.0
	var _lightning_cd: float = 11.0

	func _ready() -> void:
		layer = 6
		_canvas = _AtmosDraw.new()
		_canvas.name = "AtmosDraw"
		add_child(_canvas)

	func configure(day_num: int) -> void:
		_day = maxi(1, day_num)
		_lightning_cd = randf_range(7.0, 14.0)
		if _canvas != null:
			_canvas.set_rain_intensity(clampf(0.28 + float(_day - 1) * 0.12, 0.28, 1.0))

	func set_combat_mood(boss_alive: bool, hp_ratio: float) -> void:
		_boss_active = boss_alive
		_low_hp_ratio = clampf(hp_ratio, 0.0, 1.0)

	func _process(delta: float) -> void:
		if _canvas == null:
			return
		_lightning_alpha = maxf(0.0, _lightning_alpha - delta * 2.8)
		if _day >= 2:
			_lightning_cd -= delta
			if _lightning_cd <= 0.0:
				_lightning_cd = randf_range(11.0, 22.0)
				_lightning_alpha = 0.42
				thunder_triggered.emit()
		_canvas.step(delta, _boss_active, _low_hp_ratio, _lightning_alpha)


class _AtmosDraw extends Node2D:
	var _drops: Array[Dictionary] = []
	var _splashes: Array[Dictionary] = []
	var _intensity: float = 0.35
	var _boss_active: bool = false
	var _low_hp: float = 1.0
	var _flash: float = 0.0
	var _time: float = 0.0

	func set_rain_intensity(intensity: float) -> void:
		_intensity = clampf(intensity, 0.0, 1.0)
		var target_count: int = int(lerpf(36.0, 130.0, _intensity))
		_drops.clear()
		for _i in target_count:
			_drops.append({
				"x": randf_range(-100.0, 2020.0),
				"y": randf_range(-80.0, 1080.0),
				"spd": randf_range(820.0, 1280.0),
				"len": randf_range(16.0, 30.0),
			})

	func step(delta: float, boss_active: bool, low_hp: float, flash: float) -> void:
		_time += delta
		_boss_active = boss_active
		_low_hp = low_hp
		_flash = flash
		for d in _drops:
			var spd: float = float(d["spd"])
			d["x"] = float(d["x"]) - spd * 0.22 * delta
			d["y"] = float(d["y"]) + spd * delta
			if float(d["y"]) > 1090.0 or float(d["x"]) < -120.0:
				if randf() < 0.22 and _splashes.size() < 24:
					_splashes.append({"pos": Vector2(randf_range(180.0, 1820.0), randf_range(240.0, 1020.0)), "t": 0.0, "dur": 0.24})
				d["x"] = randf_range(40.0, 2120.0)
				d["y"] = randf_range(-90.0, -10.0)
		for i in range(_splashes.size() - 1, -1, -1):
			var sp: Dictionary = _splashes[i]
			sp["t"] = float(sp["t"]) + delta
			if float(sp["t"]) >= float(sp["dur"]):
				_splashes.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		# Subtle dark storm tint as nights progress
		var rain_col := Color(0.76, 0.84, 0.96, 0.16 + 0.14 * _intensity)
		for d in _drops:
			var p := Vector2(float(d["x"]), float(d["y"]))
			var l: float = float(d["len"])
			draw_line(p, p + Vector2(-l * 0.22, l), rain_col, 1.35, true)
		for sp in _splashes:
			var u: float = clampf(float(sp["t"]) / float(sp["dur"]), 0.0, 1.0)
			var r: float = 3.0 + u * 10.0
			draw_arc(Vector2(sp["pos"]), r, 0.0, TAU, 10, Color(0.78, 0.86, 0.96, (1.0 - u) * 0.24), 1.2, true)

		# Lightning sky flash
		if _flash > 0.01:
			draw_rect(Rect2(0.0, 0.0, 1920.0, 1080.0), Color(0.84, 0.92, 1.0, _flash * 0.55))

		# Boss crimson alarm / critical barricade edge pulse
		var danger_alpha: float = 0.0
		if _boss_active:
			danger_alpha = maxf(danger_alpha, 0.16 + 0.09 * sin(_time * 4.2))
		if _low_hp < 0.35:
			var sev: float = clampf((0.35 - _low_hp) / 0.35, 0.0, 1.0)
			danger_alpha = maxf(danger_alpha, (0.14 + 0.18 * (0.5 + 0.5 * sin(_time * 7.5))) * sev)
		if danger_alpha > 0.01:
			var c := Color(0.85, 0.08, 0.06, danger_alpha)
			var edge: float = 48.0
			draw_rect(Rect2(0.0, 0.0, 1920.0, edge), c)
			draw_rect(Rect2(0.0, 1080.0 - edge, 1920.0, edge), c)
			draw_rect(Rect2(0.0, edge, edge, 1080.0 - edge * 2.0), c)
			draw_rect(Rect2(1920.0 - edge, edge, edge, 1080.0 - edge * 2.0), c)


class SupplyCrate extends Node2D:
	signal broken(crate: Node2D, world_pos: Vector2, reward_kind: String)

	const CRATE_TEX_PATH := "res://assets/wto/supply_crate.png"
	const HIT_RADIUS := 36.0
	const MAX_HP := 28.0

	var is_alive: bool = true
	var hp: float = MAX_HP
	var reward_kind: String = "scrap"
	var _landing_pos: Vector2 = Vector2.ZERO
	var _drop_alt: float = 440.0
	var _landed: bool = false
	var _lifetime: float = 18.0
	var _flash: float = 0.0
	var _time: float = 0.0
	var _tex: Texture2D = null

	func setup(target_pos: Vector2, p_reward_kind: String) -> void:
		_landing_pos = target_pos
		position = target_pos
		reward_kind = p_reward_kind
		hp = MAX_HP
		is_alive = true
		_drop_alt = 440.0
		_landed = false
		_lifetime = 18.0
		_flash = 0.0
		_time = 0.0
		if ResourceLoader.exists(CRATE_TEX_PATH):
			_tex = ResourceLoader.load(CRATE_TEX_PATH) as Texture2D
		elif FileAccess.file_exists(CRATE_TEX_PATH):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(CRATE_TEX_PATH))
			if img != null and not img.is_empty():
				_tex = ImageTexture.create_from_image(img)
		queue_redraw()

	func tick_crate(delta: float) -> void:
		if not is_alive:
			return
		_time += delta
		_flash = maxf(0.0, _flash - delta * 6.0)
		if not _landed:
			_drop_alt = maxf(0.0, _drop_alt - delta * 150.0)
			if _drop_alt <= 0.01:
				_landed = true
		else:
			_lifetime -= delta
			if _lifetime <= 0.0:
				is_alive = false
				queue_free()
				return
		queue_redraw()

	func get_center_pos() -> Vector2:
		return global_position + Vector2(0.0, -_drop_alt - 26.0)

	func check_ray_hit(origin: Vector2, dir: Vector2, max_dist: float) -> Dictionary:
		if not is_alive:
			return {"hit": false}
		var unit_dir: Vector2 = dir.normalized()
		var center: Vector2 = get_center_pos()
		var to_c: Vector2 = center - origin
		var proj: float = to_c.dot(unit_dir)
		if proj < -HIT_RADIUS or proj > max_dist + HIT_RADIUS:
			return {"hit": false}
		var closest: Vector2 = origin + unit_dir * clampf(proj, 0.0, max_dist)
		if closest.distance_squared_to(center) <= HIT_RADIUS * HIT_RADIUS:
			return {"hit": true, "dist": maxf(0.0, proj), "pos": origin + unit_dir * maxf(0.0, proj)}
		return {"hit": false}

	func take_damage(amount: float) -> void:
		if not is_alive or amount <= 0.0:
			return
		hp = maxf(0.0, hp - amount)
		_flash = 1.0
		if hp <= 0.0:
			is_alive = false
			broken.emit(self, get_center_pos(), reward_kind)
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_alive:
			return
		# Ground shadow & beacon ring
		var sh_scale: float = clampf(1.0 - _drop_alt / 600.0, 0.35, 1.0)
		draw_circle(Vector2.ZERO, 28.0 * sh_scale, Color(0.04, 0.04, 0.04, 0.40 * sh_scale))
		var pulse_r: float = 34.0 + sin(_time * 5.0) * 5.0
		draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 24, Color(0.98, 0.78, 0.24, 0.55), 2.2, true)

		var crate_y: float = -_drop_alt
		var sway_x: float = sin(_time * 3.2) * (10.0 if not _landed else 0.0)
		var base := Vector2(sway_x, crate_y)

		# Parachute canopy while descending
		if not _landed:
			var top := base + Vector2(0.0, -96.0)
			draw_line(base + Vector2(-18.0, -36.0), top + Vector2(-34.0, 8.0), Color(0.84, 0.82, 0.74, 0.85), 1.6, true)
			draw_line(base + Vector2(18.0, -36.0), top + Vector2(34.0, 8.0), Color(0.84, 0.82, 0.74, 0.85), 1.6, true)
			draw_line(base + Vector2(0.0, -36.0), top + Vector2(0.0, 4.0), Color(0.84, 0.82, 0.74, 0.85), 1.5, true)
			var canopy := PackedVector2Array()
			for i in 13:
				var ang: float = lerpf(PI, 0.0, float(i) / 12.0)
				canopy.append(top + Vector2(cos(ang) * 40.0, -sin(ang) * 24.0 + 8.0))
			draw_colored_polygon(canopy, Color(0.82, 0.76, 0.62, 0.94))
			draw_polyline(canopy, Color(0.14, 0.12, 0.10, 0.95), 2.5, true)

		var tint: Color = Color.WHITE.lerp(Color(1.6, 1.35, 0.7, 1.0), _flash)
		if _tex != null:
			var sz := Vector2(68.0, 68.0)
			draw_texture_rect(_tex, Rect2(base + Vector2(-sz.x * 0.5, -sz.y + 8.0), sz), false, tint)
		else:
			draw_rect(Rect2(base + Vector2(-24.0, -48.0), Vector2(48.0, 48.0)), Color(0.55, 0.58, 0.34) * tint)

		# Small HP bar if damaged
		if hp < MAX_HP - 0.1:
			var ratio: float = clampf(hp / MAX_HP, 0.0, 1.0)
			draw_rect(Rect2(base + Vector2(-24.0, -64.0), Vector2(48.0, 6.0)), Color(0.08, 0.07, 0.06, 0.88))
			draw_rect(Rect2(base + Vector2(-23.0, -63.0), Vector2(46.0 * ratio, 4.0)), Color(0.98, 0.78, 0.25, 0.98))


class NightSummaryOverlay extends Control:
	signal confirmed()

	var _done: bool = false

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func setup(data: Dictionary) -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

		var veil := ColorRect.new()
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		veil.color = Color(0.02, 0.022, 0.028, 0.78)
		veil.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(veil)

		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(640.0, 0.0)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.065, 0.062, 0.060, 0.98)
		style.border_color = Color(0.86, 0.64, 0.24, 0.92)
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 34.0
		style.content_margin_right = 34.0
		style.content_margin_top = 28.0
		style.content_margin_bottom = 26.0
		card.add_theme_stylebox_override("panel", style)
		center.add_child(card)

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		card.add_child(box)

		var day_num: int = int(data.get("day", 1))
		var title := Label.new()
		title.text = Loc.t("summary.title", [day_num]).to_upper()
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 32)
		title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.34))
		box.add_child(title)

		var sub := Label.new()
		sub.text = Loc.t("summary.subtitle")
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", Color(0.72, 0.70, 0.66))
		box.add_child(sub)

		var rule := ColorRect.new()
		rule.custom_minimum_size = Vector2(0.0, 2.0)
		rule.color = Color(0.54, 0.14, 0.11, 0.85)
		box.add_child(rule)

		var kills: int = int(data.get("kills", 0))
		var headshots: int = int(data.get("headshots", 0))
		var hs_pct: int = int(round(100.0 * float(headshots) / float(maxi(1, kills))))
		var hp_pct: int = int(round(100.0 * float(data.get("barricade_ratio", 1.0))))
		var crates: int = int(data.get("crates_opened", 0))
		var scrap_earned: int = int(data.get("scrap_earned", 0))
		var bonus: int = int(data.get("flawless_bonus", 0))

		_add_row(box, Loc.t("summary.kills"), str(kills), Color(0.94, 0.92, 0.88))
		_add_row(box, Loc.t("summary.headshots"), "%d (%d%%)" % [headshots, hs_pct], Color(0.98, 0.80, 0.36))
		_add_row(box, Loc.t("summary.barricade"), "%d%%" % hp_pct, Color(0.48, 0.82, 0.44) if hp_pct >= 70 else Color(0.94, 0.44, 0.28))
		_add_row(box, Loc.t("summary.crates"), str(crates), Color(0.94, 0.92, 0.88))
		_add_row(box, Loc.t("summary.scrap_earned"), "+%d" % scrap_earned, Color(0.98, 0.78, 0.32))
		if bonus > 0:
			_add_row(box, Loc.t("summary.flawless_bonus"), "+%d" % bonus, Color(0.52, 0.94, 0.48))

		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0.0, 8.0)
		box.add_child(spacer)

		var btn := Button.new()
		btn.name = "ReturnToCampButton"
		btn.text = Loc.t("summary.return_camp").to_upper()
		btn.custom_minimum_size = Vector2(0.0, 52.0)
		btn.add_theme_font_size_override("font_size", 18)
		var bstyle := StyleBoxFlat.new()
		bstyle.bg_color = Color(0.48, 0.12, 0.10, 1.0)
		bstyle.border_color = Color(0.96, 0.76, 0.34, 1.0)
		bstyle.set_border_width_all(2)
		bstyle.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", bstyle)
		var hstyle: StyleBoxFlat = bstyle.duplicate() as StyleBoxFlat
		hstyle.bg_color = Color(0.62, 0.16, 0.13, 1.0)
		btn.add_theme_stylebox_override("hover", hstyle)
		btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
		btn.pressed.connect(_finish)
		box.add_child(btn)

		var hint := Label.new()
		hint.text = Loc.t("summary.hint")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", 11)
		hint.add_theme_color_override("font_color", Color(0.55, 0.54, 0.52))
		box.add_child(hint)

	func _add_row(parent: VBoxContainer, label_txt: String, value_txt: String, col: Color) -> void:
		var row := HBoxContainer.new()
		parent.add_child(row)
		var l := Label.new()
		l.text = label_txt
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.76, 0.74, 0.70))
		row.add_child(l)
		var v := Label.new()
		v.text = value_txt
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 18)
		v.add_theme_color_override("font_color", col)
		row.add_child(v)

	func _input(event: InputEvent) -> void:
		if _done or not is_visible_in_tree():
			return
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
				get_viewport().set_input_as_handled()
				_finish()

	func _finish() -> void:
		if _done:
			return
		_done = true
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play_ui_click"):
			audio.call("play_ui_click")
		confirmed.emit()


class FieldTrap extends Node2D:
	signal triggered(trap: Node2D, world_pos: Vector2, trap_type: String)

	const LANDMINE_TEX := "res://assets/wto/icon_landmine.png"
	const SPIKES_TEX := "res://assets/wto/icon_spikes.png"

	var trap_type: String = "landmine"
	var is_active: bool = true
	var _time: float = 0.0
	var _tick_cd: float = 0.0
	var _tex: Texture2D = null

	func setup(world_pos: Vector2, p_type: String) -> void:
		position = world_pos
		z_index = -1
		trap_type = p_type
		is_active = true
		_time = randf() * TAU
		_tick_cd = 0.0
		var path: String = SPIKES_TEX if trap_type == "spike_strip" else LANDMINE_TEX
		if ResourceLoader.exists(path):
			_tex = ResourceLoader.load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				_tex = ImageTexture.create_from_image(img)
		queue_redraw()

	func tick_trap(delta: float, zombies: Array) -> void:
		if not is_active:
			return
		_time += delta
		if trap_type == "landmine":
			queue_redraw()
			for z in zombies:
				if z == null or not is_instance_valid(z) or not z.is_alive:
					continue
				if position.distance_to(z.position) <= 46.0:
					is_active = false
					triggered.emit(self, position, "landmine")
					queue_free()
					return
		else:
			_tick_cd -= delta
			if _tick_cd <= 0.0:
				var hit_any: bool = false
				var info: Dictionary = GameData.TRAPS.get("spike_strip", {})
				var slow_mult: float = float(info.get("slow_mult", 0.48))
				var slow_dur: float = float(info.get("slow_duration", 2.2))
				var tick_dmg: float = float(info.get("tick_damage", 10.0))
				for z in zombies:
					if z == null or not is_instance_valid(z) or not z.is_alive:
						continue
					if position.distance_to(z.position) <= 58.0:
						if z.has_method("apply_slow"):
							z.apply_slow(slow_mult, slow_dur)
						z.take_damage(tick_dmg, false, 0.0, false)
						hit_any = true
				if hit_any:
					_tick_cd = 0.65
					triggered.emit(self, position, "spike_strip")
					queue_redraw()

	func _draw() -> void:
		if trap_type == "landmine":
			draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.55))
			draw_circle(Vector2.ZERO, 20.0, Color(0.0, 0.0, 0.0, 0.36))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if _tex != null:
				draw_texture_rect(_tex, Rect2(-22.0, -22.0, 44.0, 44.0), false)
			else:
				draw_circle(Vector2.ZERO, 14.0, Color(0.28, 0.34, 0.24))
			var pulse: float = 0.45 + 0.55 * sin(_time * 7.5)
			draw_circle(Vector2(0.0, -3.0), 4.0, Color(1.0, 0.18, 0.14, pulse))
			draw_circle(Vector2(0.0, -3.0), 9.0, Color(1.0, 0.18, 0.14, pulse * 0.28))
		else:
			draw_set_transform(Vector2(0.0, 4.0), -0.35, Vector2(1.0, 0.5))
			draw_rect(Rect2(-34.0, -14.0, 68.0, 28.0), Color(0.0, 0.0, 0.0, 0.32))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if _tex != null:
				draw_texture_rect(_tex, Rect2(-36.0, -24.0, 72.0, 48.0), false)
			else:
				draw_rect(Rect2(-32.0, -8.0, 64.0, 16.0), Color(0.45, 0.48, 0.52))


class LaserSightLayer extends Node2D:
	var _beams: Array[Dictionary] = []

	func set_beams(beams: Array[Dictionary]) -> void:
		_beams = beams
		queue_redraw()

	func _draw() -> void:
		for b in _beams:
			var p0: Vector2 = b.get("origin", Vector2.ZERO)
			var p1: Vector2 = b.get("end", Vector2.ZERO)
			var hit: bool = bool(b.get("hit", false))
			if p0.distance_squared_to(p1) < 4.0:
				continue
			# Soft crimson atmospheric glow
			draw_line(p0, p1, Color(1.0, 0.08, 0.06, 0.18), 5.0, true)
			# Crisp laser beam core
			draw_line(p0, p1, Color(1.0, 0.22, 0.18, 0.80), 1.5, true)
			# Emitter glint at underbarrel diode
			draw_circle(p0, 2.8, Color(1.0, 0.25, 0.20, 0.92))
			# Bright glowing red laser dot at impact point (brighter on zombie/crate hit!)
			if hit:
				draw_circle(p1, 8.0, Color(1.0, 0.10, 0.08, 0.26))
				draw_circle(p1, 4.0, Color(1.0, 0.20, 0.16, 0.92))
				draw_circle(p1, 1.8, Color(1.0, 0.88, 0.84, 0.98))
			else:
				draw_circle(p1, 4.5, Color(1.0, 0.12, 0.10, 0.22))
				draw_circle(p1, 2.2, Color(1.0, 0.25, 0.20, 0.72))
