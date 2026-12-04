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
	## Exact pixel-measured wooden fence posts on diorama_battle_hd.jpg (1920x1080):
	## each entry is [ground_base, post_top] tracing the curved 8-bay perimeter fence.
	const FENCE_POSTS: Array = [
		[Vector2(194.0, 668.0), Vector2(194.0, 566.0)],
		[Vector2(388.0, 626.0), Vector2(388.0, 522.0)],
		[Vector2(552.0, 576.0), Vector2(552.0, 472.0)],
		[Vector2(744.0, 484.0), Vector2(744.0, 392.0)],
		[Vector2(804.0, 456.0), Vector2(804.0, 366.0)],
		[Vector2(914.0, 392.0), Vector2(914.0, 308.0)],
		[Vector2(980.0, 326.0), Vector2(980.0, 244.0)],
		[Vector2(1078.0, 224.0), Vector2(1078.0, 138.0)],
		[Vector2(1128.0, 128.0), Vector2(1128.0, 32.0)],
	]

	var tier: int = 0
	var hp_ratio: float = 1.0
	var _time: float = 0.0
	var _smoke: Array[Dictionary] = []
	var _smoke_cd: float = 0.0

	func _fence_point(frac: float, height_u: float = 0.5) -> Vector2:
		var segs: int = FENCE_POSTS.size() - 1
		var scaled: float = clampf(frac, 0.0, 1.0) * float(segs)
		var idx: int = clampi(int(scaled), 0, segs - 1)
		var local_t: float = clampf(scaled - float(idx), 0.0, 1.0)
		var b0: Vector2 = FENCE_POSTS[idx][0]
		var t0: Vector2 = FENCE_POSTS[idx][1]
		var b1: Vector2 = FENCE_POSTS[idx + 1][0]
		var t1: Vector2 = FENCE_POSTS[idx + 1][1]
		return b0.lerp(t0, height_u).lerp(b1.lerp(t1, height_u), local_t)

	func _process(delta: float) -> void:
		_time += delta
		var need_redraw: bool = tier >= 3 or hp_ratio < 0.75
		if hp_ratio < 0.72:
			_smoke_cd -= delta
			if _smoke_cd <= 0.0:
				_smoke_cd = lerpf(0.08, 0.34, clampf(hp_ratio / 0.72, 0.0, 1.0))
				var base_p: Vector2 = _fence_point(randf_range(0.08, 0.92), randf_range(0.45, 0.85))
				_smoke.append({
					"pos": base_p,
					"vel": Vector2(randf_range(-10.0, 16.0), randf_range(-40.0, -22.0)),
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
		var ink := Color(0.055, 0.050, 0.045, 0.98)
		var bay_count: int = FENCE_POSTS.size() - 1

		# Tier 1+: Opaque comic-inked weathered steel armor plates bolted cleanly between wooden posts
		if tier >= 1:
			for i in bay_count:
				var b0: Vector2 = FENCE_POSTS[i][0]
				var t0: Vector2 = FENCE_POSTS[i][1]
				var b1: Vector2 = FENCE_POSTS[i + 1][0]
				var t1: Vector2 = FENCE_POSTS[i + 1][1]
				var span_len: float = maxf(1.0, b0.distance_to(b1))
				var pad: float = clampf(9.0 / span_len, 0.04, 0.16)
				# Bays 2 & 5 sit behind stacked sandbags; keep their bottom tucked above the sandbags
				var bot_u: float = 0.34 if (i == 2 or i == 5) else 0.12
				var bot_l: Vector2 = b0.lerp(t0, bot_u).lerp(b1.lerp(t1, bot_u), pad)
				var bot_r: Vector2 = b0.lerp(t0, bot_u).lerp(b1.lerp(t1, bot_u), 1.0 - pad)
				var top_l: Vector2 = b0.lerp(t0, 0.90).lerp(b1.lerp(t1, 0.90), pad)
				var top_r: Vector2 = b0.lerp(t0, 0.90).lerp(b1.lerp(t1, 0.90), 1.0 - pad)

				# Opaque weathered dark-iron armor panel (matches diorama barrel & RV palette)
				var base_iron := Color(0.24, 0.25, 0.23, 0.96) if (i % 2 == 0) else Color(0.21, 0.23, 0.22, 0.96)
				var quad := PackedVector2Array([top_l, top_r, bot_r, bot_l])
				draw_colored_polygon(quad, base_iron)

				# Lower weathered rust / grime wash
				var mid_l: Vector2 = top_l.lerp(bot_l, 0.56)
				var mid_r: Vector2 = top_r.lerp(bot_r, 0.56)
				draw_colored_polygon(PackedVector2Array([mid_l, mid_r, bot_r, bot_l]), Color(0.34, 0.20, 0.12, 0.36))

				# Welded horizontal stiffening ribs + diagonal brace
				var rib1_l: Vector2 = top_l.lerp(bot_l, 0.34)
				var rib1_r: Vector2 = top_r.lerp(bot_r, 0.34)
				var rib2_l: Vector2 = top_l.lerp(bot_l, 0.68)
				var rib2_r: Vector2 = top_r.lerp(bot_r, 0.68)
				draw_line(rib1_l, rib1_r, Color(0.11, 0.11, 0.10, 0.80), 2.4, true)
				draw_line(rib1_l + Vector2(0.0, -2.0), rib1_r + Vector2(0.0, -2.0), Color(0.42, 0.44, 0.40, 0.50), 1.4, true)
				draw_line(rib2_l, rib2_r, Color(0.11, 0.11, 0.10, 0.80), 2.4, true)
				draw_line(top_l.lerp(top_r, 0.08), bot_l.lerp(bot_r, 0.92), Color(0.14, 0.14, 0.13, 0.55), 3.0, true)

				# Tier 3 industrial hazard yellow-black stencil stripe on center bays
				if tier >= 3 and (i == 1 or i == 4 or i == 6):
					var hz_l: Vector2 = top_l.lerp(bot_l, 0.72).lerp(top_r.lerp(bot_r, 0.72), 0.18)
					var hz_r: Vector2 = top_l.lerp(bot_l, 0.72).lerp(top_r.lerp(bot_r, 0.72), 0.82)
					draw_line(hz_l, hz_r, Color(0.86, 0.68, 0.16, 0.88), 5.0, true)
					for k in 4:
						var f0: float = (float(k) + 0.15) / 4.0
						var f1: float = (float(k) + 0.55) / 4.0
						draw_line(hz_l.lerp(hz_r, f0), hz_l.lerp(hz_r, f1), ink, 5.0, true)

				# Top bevel highlight + crisp thick comic-ink border
				draw_line(top_l + Vector2(0.0, 2.5), top_r + Vector2(0.0, 2.5), Color(0.50, 0.52, 0.47, 0.62), 2.0, true)
				draw_polyline(PackedVector2Array([top_l, top_r, bot_r, bot_l, top_l]), ink, 2.8, true)

				# 4 hand-inked steel corner bolts
				for uv in [Vector2(0.12, 0.18), Vector2(0.88, 0.18), Vector2(0.12, 0.82), Vector2(0.88, 0.82)]:
					var bp: Vector2 = top_l.lerp(bot_l, uv.y).lerp(top_r.lerp(bot_r, uv.y), uv.x)
					draw_circle(bp, 3.0, ink)
					draw_circle(bp + Vector2(-0.5, -0.5), 1.6, Color(0.56, 0.58, 0.54, 0.92))

		# Tier 2+: Angled steel brackets on every fence post + taut rusty barbed wire & razor coils
		if tier >= 2:
			var bracket_tips: Array[Vector2] = []
			var bracket_mids: Array[Vector2] = []
			for i in FENCE_POSTS.size():
				var ptop: Vector2 = FENCE_POSTS[i][1]
				var out_arm := Vector2(13.0, -24.0)
				var tip: Vector2 = ptop + out_arm
				var mid: Vector2 = ptop + out_arm * 0.52
				bracket_tips.append(tip)
				bracket_mids.append(mid)
				# Bolted iron extension bracket on top of wooden post
				draw_line(ptop + Vector2(0.0, 8.0), tip, ink, 6.2, true)
				draw_line(ptop + Vector2(0.0, 8.0), tip, Color(0.32, 0.31, 0.28, 0.98), 3.0, true)

			for i in bay_count:
				var t0: Vector2 = FENCE_POSTS[i][1]
				var t1: Vector2 = FENCE_POSTS[i + 1][1]
				var m0: Vector2 = bracket_mids[i]
				var m1: Vector2 = bracket_mids[i + 1]
				var u0: Vector2 = bracket_tips[i]
				var u1: Vector2 = bracket_tips[i + 1]

				# 3 taut rusty barbed-wire strands
				for pair in [[t0 + Vector2(4.0, -4.0), t1 + Vector2(4.0, -4.0)], [m0, m1], [u0, u1]]:
					var s0: Vector2 = pair[0]
					var s1: Vector2 = pair[1]
					draw_line(s0, s1, ink, 2.8, true)
					draw_line(s0, s1, Color(0.52, 0.50, 0.46, 0.92), 1.2, true)

				# Tight razor-wire concertina loops & X-barbs along each bay
				var bay_len: float = maxf(1.0, u0.distance_to(u1))
				var coils: int = maxi(2, int(bay_len / 26.0))
				for c in coils:
					var f: float = (float(c) + 0.5) / float(coils)
					var cc: Vector2 = m0.lerp(m1, f) + Vector2(0.0, -2.0)
					draw_arc(cc, 9.5, 0.0, TAU, 14, ink, 2.4, true)
					draw_arc(cc, 9.5, 0.2, PI + 0.5, 10, Color(0.58, 0.58, 0.54, 0.85), 1.1, true)
					# Sharp crossed steel barbs
					var bp: Vector2 = u0.lerp(u1, f)
					draw_line(bp + Vector2(-4.0, -4.0), bp + Vector2(4.0, 4.0), ink, 1.8, true)
					draw_line(bp + Vector2(-4.0, 4.0), bp + Vector2(4.0, -4.0), ink, 1.8, true)

		# Tier 3: Bolted Tesla shock insulators on alternating posts + live crackling cyan arcs!
		if tier >= 3:
			var pylon_indices: Array[int] = [0, 2, 4, 6, 8]
			var tips: Array[Vector2] = []
			for pi in pylon_indices:
				var ptop: Vector2 = FENCE_POSTS[pi][1]
				var base_p: Vector2 = ptop + Vector2(0.0, 12.0)
				var lift_y: float = -22.0 if pi == 8 else -40.0
				var tip_p: Vector2 = ptop + Vector2(-2.0, lift_y)
				tips.append(tip_p)
				# Heavy steel post housing + 2 copper insulator rings
				draw_line(base_p, tip_p, ink, 9.5, true)
				draw_line(base_p, tip_p, Color(0.24, 0.26, 0.28, 1.0), 5.2, true)
				for rf in [0.42, 0.68]:
					var rp: Vector2 = base_p.lerp(tip_p, rf)
					draw_line(rp + Vector2(-7.0, 0.0), rp + Vector2(7.0, 0.0), ink, 5.5, true)
					draw_line(rp + Vector2(-6.0, 0.0), rp + Vector2(6.0, 0.0), Color(0.68, 0.42, 0.22, 0.96), 2.8, true)
				# Glowing cyan ceramic Tesla orb
				var glow: float = 0.22 + 0.14 * sin(_time * 11.0 + float(pi))
				draw_circle(tip_p, 13.0, Color(0.16, 0.84, 1.0, glow))
				draw_circle(tip_p, 6.2, ink)
				draw_circle(tip_p, 4.4, Color(0.32, 0.92, 1.0, 0.98))

			for i in range(tips.size() - 1):
				var p0: Vector2 = tips[i]
				var p1: Vector2 = tips[i + 1]
				var arc := PackedVector2Array()
				var segs: int = 8
				for s in range(segs + 1):
					var f: float = float(s) / float(segs)
					var pt: Vector2 = p0.lerp(p1, f)
					if s > 0 and s < segs:
						var jitter: float = sin(_time * 26.0 + float(i * 13 + s * 7)) * 7.0
						pt += Vector2(jitter * 0.4, jitter)
					arc.append(pt)
				draw_polyline(arc, Color(0.18, 0.74, 1.0, 0.36), 6.0, true)
				draw_polyline(arc, Color(0.86, 0.98, 1.0, 0.94), 2.0, true)

		# Scorched battle cracks & rising dark smoke when barricade is below 75% HP
		if hp_ratio < 0.75:
			var cracks: int = int((1.0 - hp_ratio) * 8.0)
			for i in cracks:
				var frac: float = fmod(0.11 + float(i) * 0.19, 0.88)
				var p: Vector2 = _fence_point(frac, 0.55)
				draw_line(p + Vector2(-10.0, -12.0), p + Vector2(4.0, 2.0), Color(0.06, 0.04, 0.04, 0.88), 2.6, true)
				draw_line(p + Vector2(4.0, 2.0), p + Vector2(-4.0, 13.0), Color(0.06, 0.04, 0.04, 0.88), 2.0, true)

		for pt in _smoke:
			var u: float = clampf(float(pt["t"]) / float(pt["dur"]), 0.0, 1.0)
			var col := Color(0.14, 0.13, 0.12, (1.0 - u) * 0.36)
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

	func configure(day_num: int, event_tint: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
		_day = maxi(1, day_num)
		_lightning_cd = randf_range(7.0, 14.0)
		if _canvas != null:
			_canvas.set_rain_intensity(clampf(0.28 + float(_day - 1) * 0.12, 0.28, 1.0))
			_canvas.set_event_tint(event_tint)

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
	var _event_tint: Color = Color(0.0, 0.0, 0.0, 0.0)

	func set_event_tint(col: Color) -> void:
		_event_tint = col
		queue_redraw()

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

		# Event atmospheric wash (e.g. Blood Moon crimson sky / Dense Fog mist)
		if _event_tint.a > 0.01:
			draw_rect(Rect2(0.0, 0.0, 1920.0, 1080.0), _event_tint)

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


class RocketProjectile extends Node2D:
	signal detonated(rocket: Node2D, pos: Vector2, radius: float, damage: float, direct_target: Node2D)

	const SPEED := 900.0
	const HIT_PAD := 15.0

	var is_active: bool = true
	var damage: float = 160.0
	var blast_radius: float = 148.0
	var _dir: Vector2 = Vector2.RIGHT
	var _traveled: float = 0.0
	var _target_dist: float = 420.0
	var _time: float = 0.0
	var _smoke_cd: float = 0.0
	var _smoke: Array[Dictionary] = []

	func setup(origin: Vector2, target_pos: Vector2, p_damage: float, p_blast_radius: float) -> void:
		position = origin
		damage = p_damage
		blast_radius = p_blast_radius
		var delta_v: Vector2 = target_pos - origin
		var dist: float = delta_v.length()
		_dir = delta_v.normalized() if dist > 1.0 else IsoMath.fire_dir()
		_target_dist = clampf(dist, 110.0, 1500.0)
		is_active = true
		_traveled = 0.0
		_time = 0.0
		_smoke_cd = 0.0
		_smoke.clear()
		z_index = 6
		queue_redraw()

	func tick_projectile(delta: float, zombies: Array, crates: Array) -> void:
		if not is_active:
			return
		var dt: float = clampf(delta, 0.0, 0.1)
		_time += dt

		# Update billowing smoke trail puffs
		for i in range(_smoke.size() - 1, -1, -1):
			var puff: Dictionary = _smoke[i]
			puff["t"] = float(puff["t"]) + dt
			if float(puff["t"]) >= float(puff["dur"]):
				_smoke.remove_at(i)
				continue
			puff["pos"] = Vector2(puff["pos"]) + Vector2(puff["vel"]) * dt
			puff["r"] = float(puff["r"]) + dt * 22.0

		_smoke_cd -= dt
		if _smoke_cd <= 0.0:
			_smoke_cd = 0.015
			_smoke.append({
				"pos": position - _dir * 20.0 + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
				"vel": -_dir * randf_range(25.0, 65.0) + Vector2(randf_range(-14.0, 14.0), randf_range(-26.0, -8.0)),
				"r": randf_range(5.5, 9.0),
				"t": 0.0,
				"dur": randf_range(0.32, 0.50),
			})

		var prev_pos: Vector2 = position
		var step: float = SPEED * dt
		position += _dir * step
		_traveled += step

		# Sweep segment against supply crates first
		for crate in crates:
			if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
				continue
			var cpos: Vector2 = crate.call("get_center_pos")
			if _dist_point_to_segment(cpos, prev_pos, position) <= 36.0:
				_detonate(cpos, crate)
				return

		# Sweep segment against alive zombies
		var best_z: Node2D = null
		var best_proj: float = 1e9
		for z in zombies:
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			var bpos: Vector2 = z.get_body_pos()
			var hr: float = float(z.hit_radius) + HIT_PAD
			if _dist_point_to_segment(bpos, prev_pos, position) <= hr:
				var along: float = (bpos - prev_pos).dot(_dir)
				if along < best_proj:
					best_proj = along
					best_z = z
		if best_z != null:
			_detonate(best_z.get_body_pos(), best_z)
			return

		# Detonate on reaching aimed ground point
		if _traveled >= _target_dist:
			_detonate(position, null)
			return

		# Safety cull outside arena
		if position.x < -140.0 or position.x > GameData.ARENA_W + 140.0 \
				or position.y < -140.0 or position.y > GameData.ARENA_H + 140.0:
			is_active = false
			queue_free()
			return

		queue_redraw()

	func _detonate(impact_pos: Vector2, direct_target: Node2D) -> void:
		if not is_active:
			return
		is_active = false
		position = impact_pos
		detonated.emit(self, impact_pos, blast_radius, damage, direct_target)
		queue_free()

	static func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
		var ab: Vector2 = b - a
		var len_sq: float = ab.length_squared()
		if len_sq <= 0.0001:
			return p.distance_to(a)
		var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		return p.distance_to(a + ab * t)

	func _draw() -> void:
		if not is_active:
			return
		# Billowing white-grey smoke wake in world space mapped to local space
		for puff in _smoke:
			var u: float = clampf(float(puff["t"]) / maxf(0.05, float(puff["dur"])), 0.0, 1.0)
			var lp: Vector2 = Vector2(puff["pos"]) - position
			var r: float = float(puff["r"])
			var a: float = (1.0 - u) * 0.56
			draw_circle(lp, r * 1.15, Color(0.28, 0.27, 0.26, a * 0.55))
			draw_circle(lp, r * 0.80, Color(0.82, 0.80, 0.76, a))

		draw_set_transform(Vector2.ZERO, _dir.angle(), Vector2.ONE)

		# Flickering rocket thruster flame behind tail
		var flicker: float = 0.82 + 0.36 * sin(_time * 72.0)
		var flame_len: float = 28.0 * flicker
		var outer_flame := PackedVector2Array([
			Vector2(-15.0, -5.2),
			Vector2(-15.0 - flame_len, 0.0),
			Vector2(-15.0, 5.2),
		])
		draw_colored_polygon(outer_flame, Color(1.0, 0.44, 0.08, 0.92))
		var inner_flame := PackedVector2Array([
			Vector2(-14.0, -2.8),
			Vector2(-14.0 - flame_len * 0.62, 0.0),
			Vector2(-14.0, 2.8),
		])
		draw_colored_polygon(inner_flame, Color(1.0, 0.96, 0.64, 0.98))

		# Stabilizing steel fins
		var fin_col := Color(0.20, 0.22, 0.20, 0.98)
		var ink := Color(0.06, 0.06, 0.06, 0.98)
		var top_fin := PackedVector2Array([Vector2(-16.0, -2.0), Vector2(-19.0, -8.5), Vector2(-9.0, -2.0)])
		var bot_fin := PackedVector2Array([Vector2(-16.0, 2.0), Vector2(-19.0, 8.5), Vector2(-9.0, 2.0)])
		draw_colored_polygon(top_fin, fin_col)
		draw_colored_polygon(bot_fin, fin_col)
		draw_polyline(top_fin, ink, 1.5, true)
		draw_polyline(bot_fin, ink, 1.5, true)

		# Booster tail tube
		draw_rect(Rect2(-16.0, -2.6, 18.0, 5.2), Color(0.28, 0.32, 0.25, 0.98))
		draw_rect(Rect2(-16.0, -2.6, 18.0, 5.2), ink, false, 1.5)

		# Iconic olive-green RPG-7 conical bulbous warhead
		var warhead := PackedVector2Array([
			Vector2(1.0, -3.5),
			Vector2(9.0, -7.2),
			Vector2(22.0, -1.6),
			Vector2(22.0, 1.6),
			Vector2(9.0, 7.2),
			Vector2(1.0, 3.5),
		])
		draw_colored_polygon(warhead, Color(0.30, 0.42, 0.22, 1.0))
		draw_polyline(PackedVector2Array([
			Vector2(1.0, -3.5), Vector2(9.0, -7.2), Vector2(22.0, -1.6),
			Vector2(22.0, 1.6), Vector2(9.0, 7.2), Vector2(1.0, 3.5), Vector2(1.0, -3.5),
		]), ink, 1.8, true)
		# Brass nose fuse + top specular glint
		draw_circle(Vector2(22.5, 0.0), 2.3, Color(0.86, 0.68, 0.28, 1.0))
		draw_line(Vector2(5.0, -3.6), Vector2(16.5, -1.6), Color(0.68, 0.80, 0.56, 0.72), 1.6, true)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class FlamePacket extends Node2D:
	var is_active: bool = true
	var damage: float = 11.0
	var burn_dps: float = 18.0
	var burn_dur: float = 3.2
	var radius: float = 14.0
	var _dir: Vector2 = Vector2.RIGHT
	var _start_speed: float = 820.0
	var _end_speed: float = 420.0
	var _traveled: float = 0.0
	var _max_dist: float = 440.0
	var _age: float = 0.0
	var _max_age: float = 0.70
	var _seed: float = 0.0
	var _hit_ids: Dictionary = {}

	func setup(origin: Vector2, dir: Vector2, p_damage: float, p_burn_dps: float,
			p_burn_dur: float, p_max_dist: float = 440.0) -> void:
		position = origin
		_dir = dir.normalized() if dir.length_squared() > 0.001 else IsoMath.fire_dir()
		damage = p_damage
		burn_dps = p_burn_dps
		burn_dur = p_burn_dur
		_max_dist = maxf(80.0, p_max_dist)
		_start_speed = randf_range(780.0, 880.0)
		_end_speed = randf_range(380.0, 480.0)
		_age = 0.0
		_traveled = 0.0
		_max_age = _max_dist / ((_start_speed + _end_speed) * 0.5)
		radius = 13.0
		_seed = randf() * TAU
		_hit_ids.clear()
		is_active = true
		z_index = 5
		queue_redraw()

	func tick_flame(delta: float, zombies: Array, crates: Array, on_hit_cb: Callable) -> void:
		if not is_active:
			return
		var dt: float = clampf(delta, 0.0, 0.1)
		_age += dt
		var u: float = clampf(_age / maxf(0.05, _max_age), 0.0, 1.0)
		var spd: float = lerpf(_start_speed, _end_speed, u)
		var step: float = spd * dt
		# Gentle upward heat buoyancy as the flame billows outward
		position += _dir * step + Vector2(0.0, -32.0 * u * dt)
		_traveled += step
		radius = lerpf(13.0, 38.0, pow(u, 0.75))

		# Physical contact check: ONLY damages when visible flame cloud touches target!
		if u < 0.94 and on_hit_cb.is_valid():
			for crate in crates:
				if crate == null or not is_instance_valid(crate) or not bool(crate.get("is_alive")):
					continue
				var cid: int = crate.get_instance_id()
				if _hit_ids.has(cid):
					continue
				var cpos: Vector2 = crate.call("get_center_pos")
				if position.distance_to(cpos) <= radius + 24.0:
					_hit_ids[cid] = true
					on_hit_cb.call(crate, cpos, damage, 0.0, 0.0)

			for z in zombies:
				if z == null or not is_instance_valid(z) or not z.is_alive:
					continue
				var zid: int = z.get_instance_id()
				if _hit_ids.has(zid):
					continue
				var bpos: Vector2 = z.get_body_pos()
				if position.distance_to(bpos) <= radius + float(z.hit_radius):
					_hit_ids[zid] = true
					on_hit_cb.call(z, bpos, damage, burn_dps, burn_dur)

		if _age >= _max_age or _traveled >= _max_dist:
			is_active = false
			queue_free()
			return

		queue_redraw()

	func _draw() -> void:
		if not is_active:
			return
		var u: float = clampf(_age / maxf(0.05, _max_age), 0.0, 1.0)
		var alpha: float = clampf(0.55 + u * 4.5, 0.0, 1.0) * (1.0 - pow(u, 1.75))
		if alpha <= 0.02:
			return
		var w1: Vector2 = Vector2(cos(_seed + _age * 16.0), sin(_seed * 1.3 + _age * 14.0)) * (radius * 0.22)
		var w2: Vector2 = Vector2(cos(_seed * 2.1 - _age * 13.0), sin(_seed + _age * 18.0)) * (radius * 0.18)

		# Outer soot/crimson heat bloom matching exact collision radius
		var outer_col: Color = Color(0.86, 0.20, 0.05, alpha * 0.54).lerp(
			Color(0.24, 0.18, 0.16, alpha * 0.42), clampf((u - 0.55) / 0.45, 0.0, 1.0))
		draw_circle(w1, radius * 1.06, outer_col)
		# Mid vivid flame orange
		draw_circle(w2, radius * 0.78, Color(1.0, 0.48, 0.08, alpha * 0.78))
		# Hot golden inner blaze
		if u < 0.78:
			var core_a: float = alpha * (1.0 - u / 0.78)
			draw_circle(Vector2.ZERO, radius * 0.50, Color(1.0, 0.86, 0.28, core_a * 0.90))
			if u < 0.42:
				draw_circle(Vector2.ZERO, radius * 0.26, Color(1.0, 0.98, 0.82, core_a * 0.95))


class FirePool extends Node2D:
	## Isometric ground fire zone created by Molotovs, Flamethrower pools, and Explosive Barrels.
	var is_active: bool = true
	var radius: float = 96.0
	var dps: float = 38.0
	var burn_dps: float = 20.0
	var burn_dur: float = 3.0
	var slow_mult: float = 0.82
	var _duration: float = 5.5
	var _age: float = 0.0
	var _tick_cd: float = 0.12
	var _seed: float = 0.0
	var _tongues: Array[Dictionary] = []

	func setup(world_pos: Vector2, p_radius: float, p_duration: float, p_dps: float,
			p_burn_dps: float = 20.0, p_burn_dur: float = 3.0, p_slow_mult: float = 0.82) -> void:
		position = world_pos
		z_index = -1
		radius = maxf(36.0, p_radius)
		_duration = maxf(0.8, p_duration)
		dps = maxf(4.0, p_dps)
		burn_dps = maxf(0.0, p_burn_dps)
		burn_dur = maxf(0.0, p_burn_dur)
		slow_mult = clampf(p_slow_mult, 0.45, 1.0)
		_age = 0.0
		_tick_cd = 0.10
		_seed = randf() * TAU
		is_active = true
		_tongues.clear()
		var count: int = clampi(int(radius / 10.0), 6, 14)
		for i in count:
			var ang: float = (float(i) / float(count)) * TAU + randf_range(-0.28, 0.28)
			var dist_u: float = sqrt(randf_range(0.08, 0.82))
			_tongues.append({
				"ox": cos(ang) * radius * dist_u,
				"oy": sin(ang) * radius * 0.52 * dist_u,
				"h": randf_range(22.0, 44.0) * clampf(radius / 95.0, 0.65, 1.25),
				"w": randf_range(10.0, 18.0) * clampf(radius / 95.0, 0.65, 1.25),
				"phase": randf() * TAU,
				"freq": randf_range(9.0, 15.0),
			})
		queue_redraw()

	func tick_pool(delta: float, zombies: Array, barrels: Array, on_damage_cb: Callable) -> void:
		if not is_active:
			return
		var dt: float = clampf(delta, 0.0, 0.1)
		_age += dt
		if _age >= _duration:
			is_active = false
			queue_free()
			return
		_tick_cd -= dt
		if _tick_cd <= 0.0:
			var interval: float = 0.35
			_tick_cd = interval
			var rx: float = radius * 1.06
			var ry: float = radius * 0.62
			for z in zombies:
				if z == null or not is_instance_valid(z) or not z.is_alive:
					continue
				var rel: Vector2 = z.position - position
				var ell: float = (rel.x * rel.x) / (rx * rx) + (rel.y * rel.y) / (ry * ry)
				if ell <= 1.0:
					var dmg: float = dps * interval
					z.take_damage(dmg, false, 0.0, false, 0.5)
					if burn_dps > 0.0 and burn_dur > 0.0 and z.is_alive:
						z.apply_burn(burn_dps, burn_dur)
					if slow_mult < 0.99 and z.is_alive and z.has_method("apply_slow"):
						z.apply_slow(slow_mult, 0.65)
					if on_damage_cb.is_valid():
						on_damage_cb.call(z.get_body_pos(), dmg)
			for barrel in barrels:
				if barrel == null or not is_instance_valid(barrel) or not bool(barrel.get("is_alive")):
					continue
				var brel: Vector2 = barrel.position - position
				var bell: float = (brel.x * brel.x) / (rx * rx) + (brel.y * brel.y) / (ry * ry)
				if bell <= 1.0:
					barrel.call("take_damage", 16.0)
		queue_redraw()

	func _draw() -> void:
		if not is_active:
			return
		var fade_in: float = clampf(_age / 0.22, 0.0, 1.0)
		var fade_out: float = clampf((_duration - _age) / 0.85, 0.0, 1.0)
		var intensity: float = fade_in * fade_out
		if intensity <= 0.02:
			return
		var ink := Color(0.08, 0.05, 0.04, 0.85 * intensity)

		# Isometric charred asphalt & ember base
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.54))
		draw_circle(Vector2.ZERO, radius * 1.02, Color(0.07, 0.05, 0.04, 0.52 * intensity))
		draw_circle(Vector2.ZERO, radius * 0.86, Color(0.76, 0.20, 0.05, 0.36 * intensity))
		draw_circle(Vector2.ZERO, radius * 0.58, Color(1.0, 0.48, 0.10, 0.42 * intensity))
		draw_arc(Vector2.ZERO, radius * 0.96, 0.0, TAU, 28, Color(1.0, 0.55, 0.14, 0.40 * intensity), 2.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Hand-drawn comic-ink flickering flame tongues
		for t in _tongues:
			var ox: float = float(t["ox"])
			var oy: float = float(t["oy"])
			var phase: float = float(t["phase"])
			var freq: float = float(t["freq"])
			var flick: float = 0.78 + 0.28 * sin(_age * freq + phase)
			var sway: float = sin(_age * (freq * 0.7) + phase * 1.4) * 5.5
			var h: float = float(t["h"]) * flick * intensity
			var w: float = float(t["w"]) * (0.85 + 0.15 * flick)
			var base := Vector2(ox, oy)
			var outer := PackedVector2Array([
				base + Vector2(-w * 0.60, 2.0),
				base + Vector2(-w * 0.28 + sway * 0.4, -h * 0.55),
				base + Vector2(sway, -h),
				base + Vector2(w * 0.30 + sway * 0.4, -h * 0.52),
				base + Vector2(w * 0.60, 2.0),
			])
			draw_colored_polygon(outer, Color(0.96, 0.34, 0.06, 0.86 * intensity))
			draw_polyline(outer, ink, 1.4, true)
			var inner := PackedVector2Array([
				base + Vector2(-w * 0.32, 0.0),
				base + Vector2(sway * 0.6, -h * 0.62),
				base + Vector2(w * 0.32, 0.0),
			])
			draw_colored_polygon(inner, Color(1.0, 0.86, 0.28, 0.92 * intensity))

		# Rising comic embers
		for e in 5:
			var eu: float = fmod(_age * 1.35 + float(e) * 0.21 + _seed, 1.0)
			var ex: float = cos(_seed + float(e) * 1.7) * radius * 0.58 + sin(_age * 5.0 + float(e)) * 8.0
			var ey: float = sin(_seed + float(e) * 2.1) * radius * 0.26 - eu * 62.0
			draw_circle(Vector2(ex, ey), lerpf(3.2, 1.1, eu), Color(1.0, 0.78, 0.26, (1.0 - eu) * 0.88 * intensity))


class ThrownProjectile extends Node2D:
	## Arcing Frag Grenade or Molotov Cocktail with ground target telegraph ring.
	signal detonated(proj: Node2D, pos: Vector2, kind: String)

	var is_active: bool = true
	var kind: String = "grenade"
	var blast_radius: float = 165.0
	var _start: Vector2 = Vector2.ZERO
	var _target: Vector2 = Vector2.ZERO
	var _arc_h: float = 120.0
	var _duration: float = 0.52
	var _age: float = 0.0
	var _spin: float = 0.0
	var _sparks: Array[Dictionary] = []

	func setup(origin: Vector2, target_pos: Vector2, p_kind: String, p_radius: float) -> void:
		_start = origin
		_target = target_pos
		position = origin
		kind = p_kind
		blast_radius = maxf(64.0, p_radius)
		var dist: float = origin.distance_to(target_pos)
		_arc_h = clampf(dist * 0.26, 75.0, 190.0)
		_duration = clampf(0.36 + dist / 1650.0, 0.38, 0.68)
		_age = 0.0
		_spin = 0.0
		_sparks.clear()
		is_active = true
		z_index = 8
		queue_redraw()

	func tick_thrown(delta: float) -> void:
		if not is_active:
			return
		var dt: float = clampf(delta, 0.0, 0.1)
		_age += dt
		var u: float = clampf(_age / maxf(0.05, _duration), 0.0, 1.0)
		var ground_p: Vector2 = _start.lerp(_target, u)
		var arc_y: float = -4.0 * _arc_h * u * (1.0 - u)
		position = ground_p + Vector2(0.0, arc_y)
		_spin += dt * (11.0 if kind == "molotov" else 9.0)

		for i in range(_sparks.size() - 1, -1, -1):
			var sp: Dictionary = _sparks[i]
			sp["t"] = float(sp["t"]) + dt
			if float(sp["t"]) >= float(sp["dur"]):
				_sparks.remove_at(i)
				continue
			sp["pos"] = Vector2(sp["pos"]) + Vector2(sp["vel"]) * dt
		if randf() < (0.85 if kind == "molotov" else 0.45):
			_sparks.append({
				"pos": position,
				"vel": Vector2(randf_range(-28.0, 28.0), randf_range(-42.0, -10.0)),
				"t": 0.0,
				"dur": 0.22 if kind == "molotov" else 0.16,
			})

		if u >= 1.0:
			is_active = false
			position = _target
			detonated.emit(self, _target, kind)
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_active:
			return
		var u: float = clampf(_age / maxf(0.05, _duration), 0.0, 1.0)
		var ground_rel: Vector2 = _start.lerp(_target, u) - position
		var target_rel: Vector2 = _target - position

		# Target impact AoE telegraph ellipse on the ground
		var ring_col: Color = Color(1.0, 0.46, 0.12, 0.34 + 0.38 * u) if kind == "molotov" \
			else Color(0.98, 0.24, 0.16, 0.34 + 0.42 * u)
		draw_set_transform(target_rel, 0.0, Vector2(1.0, 0.54))
		draw_circle(Vector2.ZERO, blast_radius * lerpf(0.25, 1.0, u), Color(ring_col.r, ring_col.g, ring_col.b, 0.12))
		draw_arc(Vector2.ZERO, blast_radius, 0.0, TAU, 30, ring_col, 2.4, true)
		draw_arc(Vector2.ZERO, blast_radius * (1.0 - u * 0.72), 0.0, TAU, 22, Color(1.0, 0.90, 0.56, 0.55), 1.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Moving drop shadow directly beneath projectile
		var sh_r: float = lerpf(11.0, 7.0, sin(u * PI))
		draw_set_transform(ground_rel, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, sh_r, Color(0.04, 0.04, 0.04, 0.44))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Trailing fuse/flame sparks
		for sp in _sparks:
			var su: float = clampf(float(sp["t"]) / maxf(0.04, float(sp["dur"])), 0.0, 1.0)
			var lp: Vector2 = Vector2(sp["pos"]) - position
			var col: Color = Color(1.0, 0.56, 0.12, (1.0 - su) * 0.88) if kind == "molotov" \
				else Color(1.0, 0.88, 0.42, (1.0 - su) * 0.75)
			draw_circle(lp, lerpf(5.0, 1.5, su), col)

		# Projectile body (comic-ink outline)
		var ink := Color(0.07, 0.06, 0.06, 1.0)
		draw_set_transform(Vector2.ZERO, _spin, Vector2.ONE)
		if kind == "molotov":
			# Amber glass bottle + rag wick flame
			var body := Rect2(-5.5, -5.0, 11.0, 16.0)
			draw_rect(body, Color(0.68, 0.36, 0.12, 0.96))
			draw_rect(Rect2(-4.0, 1.0, 8.0, 9.0), Color(0.95, 0.56, 0.14, 0.92))
			draw_rect(body, ink, false, 1.8)
			draw_rect(Rect2(-2.8, -13.0, 5.6, 8.5), Color(0.74, 0.44, 0.18, 0.96))
			draw_rect(Rect2(-2.8, -13.0, 5.6, 8.5), ink, false, 1.6)
			# Blazing cloth rag at bottle neck
			draw_circle(Vector2(0.0, -16.5), 6.2, Color(1.0, 0.42, 0.08, 0.92))
			draw_circle(Vector2(0.0, -16.5), 3.4, Color(1.0, 0.94, 0.56, 0.98))
		else:
			# Olive-drab pineapple frag grenade + metallic spoon + fuse glint
			draw_circle(Vector2.ZERO, 9.5, Color(0.28, 0.36, 0.22, 1.0))
			draw_arc(Vector2.ZERO, 9.5, 0.0, TAU, 18, ink, 2.0, true)
			draw_line(Vector2(-8.0, 0.0), Vector2(8.0, 0.0), ink, 1.3)
			draw_line(Vector2(0.0, -8.0), Vector2(0.0, 8.0), ink, 1.3)
			draw_rect(Rect2(-3.5, -13.5, 7.0, 4.5), Color(0.54, 0.56, 0.54, 1.0))
			draw_rect(Rect2(-3.5, -13.5, 7.0, 4.5), ink, false, 1.5)
			draw_line(Vector2(3.5, -12.0), Vector2(9.0, -5.0), Color(0.62, 0.64, 0.60, 1.0), 2.2, true)
			draw_circle(Vector2(0.0, -14.5), 3.4, Color(1.0, 0.86, 0.34, 0.96))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class ExplosiveBarrel extends Node2D:
	## Shootable comic-ink crimson fuel drum on the zombie approach road.
	## Only detonated by player manual shots, explosives, fire, or chain blasts — AI never wastes it.
	signal exploded(barrel: Node2D, world_pos: Vector2)

	const HIT_RADIUS := 32.0
	const MAX_HP := 34.0
	const BLAST_RADIUS := 195.0
	const BLAST_DAMAGE := 215.0

	var is_alive: bool = true
	var hp: float = MAX_HP
	var _flash: float = 0.0
	var _time: float = 0.0
	var _zombies_near: bool = false
	var _fuse_timer: float = -1.0

	func setup(world_pos: Vector2) -> void:
		position = world_pos
		hp = MAX_HP
		is_alive = true
		_flash = 0.0
		_time = randf() * TAU
		_zombies_near = false
		_fuse_timer = -1.0
		queue_redraw()

	func get_center_pos() -> Vector2:
		return global_position + Vector2(0.0, -28.0)

	func trigger_delayed_blast(delay: float = 0.16) -> void:
		if not is_alive:
			return
		if _fuse_timer < 0.0 or delay < _fuse_timer:
			_fuse_timer = maxf(0.02, delay)
			_flash = 1.0

	func tick_barrel(delta: float, zombies: Array) -> void:
		if not is_alive:
			return
		_time += delta
		_flash = maxf(0.0, _flash - delta * 6.0)
		if _fuse_timer >= 0.0:
			_fuse_timer -= delta
			if _fuse_timer <= 0.0:
				_detonate()
				return
		var near_count: int = 0
		for z in zombies:
			if z == null or not is_instance_valid(z) or not z.is_alive:
				continue
			if position.distance_squared_to(z.position) <= (BLAST_RADIUS * 0.78) * (BLAST_RADIUS * 0.78):
				near_count += 1
				if near_count >= 2:
					break
		_zombies_near = near_count >= 2
		queue_redraw()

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
			_detonate()
			return
		queue_redraw()

	func _detonate() -> void:
		if not is_alive:
			return
		is_alive = false
		var pos: Vector2 = get_center_pos()
		exploded.emit(self, pos)
		queue_free()

	func _draw() -> void:
		if not is_alive:
			return
		var ink := Color(0.07, 0.05, 0.05, 1.0)
		var flash_tint: Color = Color.WHITE.lerp(Color(1.55, 1.15, 0.65, 1.0), _flash)

		# Ground shadow + subtle danger target aura when zombies cluster nearby
		draw_set_transform(Vector2(2.0, 2.0), 0.0, Vector2(1.0, 0.48))
		draw_circle(Vector2.ZERO, 26.0, Color(0.05, 0.04, 0.04, 0.46))
		if _zombies_near or _fuse_timer >= 0.0:
			var pulse: float = 0.45 + 0.55 * sin(_time * (16.0 if _fuse_timer >= 0.0 else 7.0))
			draw_arc(Vector2.ZERO, 34.0 + pulse * 6.0, 0.0, TAU, 24, Color(1.0, 0.36, 0.14, 0.45 + 0.35 * pulse), 2.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Cylindrical comic-ink crimson hazard fuel barrel (44w x 58h, feet at y=0)
		var bw: float = 42.0
		var bh: float = 56.0
		var body_rect := Rect2(-bw * 0.5, -bh, bw, bh)
		var base_red := Color(0.68, 0.13, 0.10, 1.0) * flash_tint
		var shade_red := Color(0.42, 0.08, 0.06, 1.0) * flash_tint
		var hi_red := Color(0.86, 0.24, 0.18, 1.0) * flash_tint

		# Main barrel body + shaded right side + specular left highlight
		draw_rect(body_rect, base_red)
		draw_rect(Rect2(bw * 0.06, -bh, bw * 0.44, bh), shade_red)
		draw_rect(Rect2(-bw * 0.36, -bh + 4.0, 7.0, bh - 8.0), hi_red)

		# Yellow hazard center band with black diagonal stripes
		var band_y: float = -bh * 0.60
		var band_h: float = 16.0
		draw_rect(Rect2(-bw * 0.5, band_y, bw, band_h), Color(0.92, 0.72, 0.16, 1.0) * flash_tint)
		draw_line(Vector2(-bw * 0.5, band_y), Vector2(bw * 0.5, band_y), ink, 1.8)
		draw_line(Vector2(-bw * 0.5, band_y + band_h), Vector2(bw * 0.5, band_y + band_h), ink, 1.8)
		for sx in [-14.0, -2.0, 10.0]:
			draw_line(Vector2(sx, band_y + 1.0), Vector2(sx + 6.0, band_y + band_h - 1.0), ink, 3.2)

		# Ribbed horizontal metal hoops
		for ry in [-bh + 14.0, -14.0]:
			draw_line(Vector2(-bw * 0.5 - 1.5, ry), Vector2(bw * 0.5 + 1.5, ry), Color(0.24, 0.22, 0.22, 1.0), 3.6)
			draw_line(Vector2(-bw * 0.5 - 1.5, ry + 1.8), Vector2(bw * 0.5 + 1.5, ry + 1.8), ink, 1.4)

		# Heavy ink body outline
		draw_rect(body_rect, ink, false, 2.4)

		# Isometric top lid rim + bung cap
		draw_set_transform(Vector2(0.0, -bh), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, bw * 0.5, Color(0.46, 0.10, 0.08, 1.0) * flash_tint)
		draw_arc(Vector2.ZERO, bw * 0.5, 0.0, TAU, 20, ink, 3.2, true)
		draw_circle(Vector2(-6.0, -2.0), 5.0, Color(0.20, 0.20, 0.22, 1.0))
		draw_arc(Vector2(-6.0, -2.0), 5.0, 0.0, TAU, 10, ink, 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Tiny flame warning icon / fuel leak spark if damaged
		if hp < MAX_HP - 0.5 or _fuse_timer >= 0.0:
			var spark_y: float = -bh - 6.0 - sin(_time * 24.0) * 3.0
			draw_circle(Vector2(-6.0, spark_y), 5.5, Color(1.0, 0.48, 0.10, 0.92))
			draw_circle(Vector2(-6.0, spark_y), 2.8, Color(1.0, 0.94, 0.62, 0.98))
			var ratio: float = clampf(hp / MAX_HP, 0.0, 1.0)
			draw_rect(Rect2(-20.0, -bh - 18.0, 40.0, 5.0), Color(0.06, 0.05, 0.05, 0.90))
			draw_rect(Rect2(-19.0, -bh - 17.0, 38.0 * ratio, 3.0), Color(1.0, 0.34, 0.14, 1.0))
