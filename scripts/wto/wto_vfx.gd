class_name WtoVfx
extends Node2D

## Wipe Them Out! 2D juicy combat VFX layer:
## - Persistent dark-red hand-drawn blood splatters stamped on BloodLayer (pooled)
## - Floating bold gold/orange/red/cyan damage numbers
## - Glowing jagged electric chain lightning arcs
## - Explosive fireballs & shockwave rings
## - Bullet tracers, muzzle flashes, bouncing brass shell casings
## - Flying scrap gears curving up to the top-left HUD counter
## - Spitter acid globs & melee shove shockwave

const SCRAP_ICON_PATH := "res://assets/wto/icon_scrap.png"
const MAX_BLOOD_DECALS := 90

var _blood_parent: Node2D = null
var _scrap_target: Vector2 = Vector2(54.0, 36.0)
var _scrap_tex: Texture2D = null
var _blood_decals: Array[Node2D] = []

var _tracers: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _chains: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _globs: Array[Dictionary] = []
var _melee_arcs: Array[Dictionary] = []
var _dmg_numbers: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _font: Font = null


func setup(blood_parent: Node2D, scrap_target_screen_pos: Vector2) -> void:
	_blood_parent = blood_parent
	_scrap_target = scrap_target_screen_pos
	_scrap_tex = _load_tex(SCRAP_ICON_PATH)
	_font = ThemeDB.fallback_font
	set_process(true)


func spawn_tracer(from_pos: Vector2, to_pos: Vector2,
		color: Color = Color(1.0, 0.90, 0.55), width: float = 2.4) -> void:
	_tracers.append({
		"from": from_pos,
		"to": to_pos,
		"color": color,
		"width": width,
		"t": 0.0,
		"dur": 0.09,
	})


func spawn_muzzle_flash(pos: Vector2, dir: Vector2, scale_mult: float = 1.0) -> void:
	var udir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	_flashes.append({
		"pos": pos,
		"dir": udir,
		"scale": scale_mult * 1.25,
		"t": 0.0,
		"dur": 0.085,
	})
	# Subtle gunpowder smoke puffs drifting up from barrel
	for i in 3:
		_particles.append({
			"pos": pos + udir * randf_range(4.0, 14.0),
			"vel": udir * randf_range(22.0, 58.0) + Vector2(randf_range(-16.0, 16.0), randf_range(-42.0, -18.0)),
			"gravity": -18.0,
			"r": randf_range(5.0, 10.0) * scale_mult,
			"grow": 14.0,
			"col": Color(0.78, 0.76, 0.72, 0.34),
			"t": 0.0,
			"dur": randf_range(0.28, 0.46),
		})


func spawn_blood(pos: Vector2, dir: Vector2, heavy: bool = false) -> void:
	# Flying blood spray droplets for visceral impact animation
	var udir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var spray_count: int = 10 if heavy else 5
	for i in spray_count:
		var spread: Vector2 = udir.rotated(randf_range(-0.65, 0.65))
		_particles.append({
			"pos": pos,
			"vel": spread * randf_range(75.0, 210.0 if heavy else 145.0) + Vector2(0.0, randf_range(-75.0, -15.0)),
			"gravity": 460.0,
			"r": randf_range(2.8, 6.2 if heavy else 4.4),
			"grow": -2.0,
			"col": Color(randf_range(0.58, 0.78), 0.05, 0.05, 0.92),
			"t": 0.0,
			"dur": randf_range(0.24, 0.44),
		})
	if _blood_parent == null or not is_instance_valid(_blood_parent):
		return
	var decal := _BloodDecal.new()
	decal.position = pos + Vector2(randf_range(-14.0, 14.0), randf_range(8.0, 24.0))
	decal.setup(dir, heavy)
	_blood_parent.add_child(decal)
	_blood_decals.append(decal)
	while _blood_decals.size() > MAX_BLOOD_DECALS:
		var oldest: Node2D = _blood_decals.pop_front()
		if oldest != null and is_instance_valid(oldest):
			if oldest.get_parent() != null:
				oldest.get_parent().remove_child(oldest)
			oldest.queue_free()


func spawn_damage_number(pos: Vector2, amount: int, is_crit: bool = false, is_electric: bool = false) -> void:
	var col: Color = Color(0.99, 0.88, 0.28)
	var size: int = 23
	if is_electric and not is_crit:
		col = Color(0.45, 0.90, 1.0)
		size = 24
	elif is_crit:
		col = Color(1.0, 0.30, 0.16)
		size = 33
	_dmg_numbers.append({
		"pos": pos + Vector2(randf_range(-18.0, 18.0), -26.0),
		"vel": Vector2(randf_range(-28.0, 28.0), -105.0 if is_crit else -76.0),
		"text": str(maxi(1, amount)),
		"color": col,
		"size": size,
		"t": 0.0,
		"dur": 0.78 if is_crit else 0.60,
	})


func spawn_floating_text(pos: Vector2, text: String, col: Color = Color(0.99, 0.84, 0.30)) -> void:
	if text.is_empty():
		return
	_dmg_numbers.append({
		"pos": pos + Vector2(0.0, -34.0),
		"vel": Vector2(0.0, -56.0),
		"text": text,
		"color": col,
		"size": 24,
		"t": 0.0,
		"dur": 1.35,
	})


func spawn_flame_jet(origin: Vector2, dir: Vector2) -> void:
	var base: Vector2 = dir.normalized()
	if base.length_squared() < 0.001:
		base = Vector2.RIGHT
	for i in 12:
		var spread: float = randf_range(-0.24, 0.24)
		var spd: float = randf_range(360.0, 780.0)
		var v: Vector2 = base.rotated(spread) * spd
		var hot: float = randf()
		var col: Color = Color(1.0, 0.88, 0.32, 0.92) if hot > 0.65 else (
			Color(1.0, 0.44, 0.10, 0.86) if hot > 0.22 else Color(0.75, 0.16, 0.06, 0.72)
		)
		_particles.append({
			"pos": origin + base * randf_range(4.0, 18.0),
			"vel": v,
			"grav": -45.0,
			"r": randf_range(5.0, 13.0),
			"col": col,
			"t": 0.0,
			"dur": randf_range(0.18, 0.38),
		})


func spawn_electric_chain(points: Array[Vector2]) -> void:
	if points.size() < 2:
		return
	var jagged := PackedVector2Array()
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var segs: int = 5
		var perp: Vector2 = (b - a).orthogonal().normalized()
		for s in range(segs):
			var frac: float = float(s) / float(segs)
			var jitter: float = 0.0 if s == 0 else randf_range(-12.0, 12.0)
			jagged.append(a.lerp(b, frac) + perp * jitter)
	jagged.append(points[points.size() - 1])
	_chains.append({"pts": jagged, "t": 0.0, "dur": 0.20})


func spawn_explosion(pos: Vector2, radius: float) -> void:
	_explosions.append({
		"pos": pos,
		"radius": maxf(24.0, radius),
		"t": 0.0,
		"dur": 0.34,
	})


func spawn_shell_casing(pos: Vector2) -> void:
	_shells.append({
		"pos": pos,
		"vel": Vector2(randf_range(-58.0, -18.0), randf_range(-78.0, -40.0)),
		"ground_y": pos.y + randf_range(38.0, 56.0),
		"rot": randf_range(0.0, TAU),
		"t": 0.0,
		"dur": 0.85,
	})


func spawn_scrap_pickup(world_pos: Vector2, amount: int, on_arrive: Callable = Callable()) -> void:
	var burst_count: int = clampi(1 + int(amount / 18), 1, 3)
	for i in burst_count:
		_pickups.append({
			"pos": world_pos + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"start": world_pos,
			"burst_vel": Vector2(randf_range(-65.0, 65.0), randf_range(-95.0, -45.0)),
			"t": 0.0,
			"delay": 0.28 + float(i) * 0.06,
			"fly_dur": 0.42,
			"rot": randf_range(0.0, TAU),
			"cb": on_arrive if i == 0 else Callable(),
		})


func spawn_acid_glob(from_pos: Vector2, to_pos: Vector2, on_hit: Callable = Callable()) -> void:
	_globs.append({
		"from": from_pos,
		"to": to_pos,
		"t": 0.0,
		"dur": 0.55,
		"cb": on_hit,
	})


func spawn_melee_arc(origin: Vector2, radius: float) -> void:
	_melee_arcs.append({
		"pos": origin,
		"radius": radius,
		"t": 0.0,
		"dur": 0.22,
	})


func spawn_barricade_splinters(pos: Vector2) -> void:
	for i in 7:
		_particles.append({
			"pos": pos + Vector2(randf_range(-10.0, 10.0), randf_range(-20.0, 4.0)),
			"vel": Vector2(randf_range(-110.0, 110.0), randf_range(-160.0, -40.0)),
			"gravity": 520.0,
			"r": randf_range(2.6, 5.2),
			"grow": -1.5,
			"col": Color(randf_range(0.48, 0.68), randf_range(0.32, 0.46), 0.18, 0.92),
			"t": 0.0,
			"dur": randf_range(0.26, 0.45),
		})


func _process(delta: float) -> void:
	var dirty: bool = false

	dirty = _step_list(_tracers, delta) or dirty
	dirty = _step_list(_flashes, delta) or dirty
	dirty = _step_list(_chains, delta) or dirty
	dirty = _step_list(_explosions, delta) or dirty
	dirty = _step_list(_melee_arcs, delta) or dirty

	for i in range(_shells.size() - 1, -1, -1):
		dirty = true
		var sh: Dictionary = _shells[i]
		sh["t"] = float(sh["t"]) + delta
		var vel: Vector2 = sh["vel"]
		vel.y += 280.0 * delta
		var p: Vector2 = sh["pos"] + vel * delta
		var gy: float = float(sh["ground_y"])
		if p.y > gy:
			p.y = gy
			vel.y = -absf(vel.y) * 0.35
			vel.x *= 0.65
		sh["pos"] = p
		sh["vel"] = vel
		sh["rot"] = float(sh["rot"]) + delta * 14.0
		if float(sh["t"]) >= float(sh["dur"]):
			_shells.remove_at(i)

	for i in range(_dmg_numbers.size() - 1, -1, -1):
		dirty = true
		var dn: Dictionary = _dmg_numbers[i]
		dn["t"] = float(dn["t"]) + delta
		var vel: Vector2 = dn["vel"]
		vel.y += 95.0 * delta
		dn["pos"] = Vector2(dn["pos"]) + vel * delta
		dn["vel"] = vel
		if float(dn["t"]) >= float(dn["dur"]):
			_dmg_numbers.remove_at(i)

	for i in range(_pickups.size() - 1, -1, -1):
		dirty = true
		var pk: Dictionary = _pickups[i]
		pk["t"] = float(pk["t"]) + delta
		var t: float = float(pk["t"])
		var delay: float = float(pk["delay"])
		var fly_dur: float = float(pk["fly_dur"])
		pk["rot"] = float(pk["rot"]) + delta * 8.0
		if t < delay:
			var bv: Vector2 = pk["burst_vel"]
			bv.y += 220.0 * delta
			pk["pos"] = Vector2(pk["pos"]) + bv * delta
			pk["burst_vel"] = bv
			pk["start"] = pk["pos"]
		else:
			var u: float = clampf((t - delay) / fly_dur, 0.0, 1.0)
			var ease_u: float = u * u * (3.0 - 2.0 * u)
			pk["pos"] = Vector2(pk["start"]).lerp(_scrap_target, ease_u)
			if u >= 1.0:
				var cb: Callable = pk["cb"]
				if cb.is_valid():
					cb.call()
				_pickups.remove_at(i)

	for i in range(_globs.size() - 1, -1, -1):
		dirty = true
		var g: Dictionary = _globs[i]
		g["t"] = float(g["t"]) + delta
		if float(g["t"]) >= float(g["dur"]):
			var cb: Callable = g["cb"]
			if cb.is_valid():
				cb.call()
			_globs.remove_at(i)

	for i in range(_particles.size() - 1, -1, -1):
		dirty = true
		var pt: Dictionary = _particles[i]
		pt["t"] = float(pt["t"]) + delta
		var vel: Vector2 = pt["vel"]
		vel.y += float(pt["gravity"]) * delta
		pt["pos"] = Vector2(pt["pos"]) + vel * delta
		pt["vel"] = vel
		pt["r"] = maxf(0.8, float(pt["r"]) + float(pt["grow"]) * delta)
		if float(pt["t"]) >= float(pt["dur"]):
			_particles.remove_at(i)

	if dirty:
		queue_redraw()


func _step_list(list: Array[Dictionary], delta: float) -> bool:
	if list.is_empty():
		return false
	for i in range(list.size() - 1, -1, -1):
		var item: Dictionary = list[i]
		item["t"] = float(item["t"]) + delta
		if float(item["t"]) >= float(item["dur"]):
			list.remove_at(i)
	return true


func _draw() -> void:
	for tr in _tracers:
		var a: float = 1.0 - clampf(float(tr["t"]) / float(tr["dur"]), 0.0, 1.0)
		var col: Color = tr["color"]
		col.a = a
		draw_line(tr["from"], tr["to"], col, float(tr["width"]), true)

	for fl in _flashes:
		var a: float = 1.0 - clampf(float(fl["t"]) / float(fl["dur"]), 0.0, 1.0)
		var pos: Vector2 = fl["pos"]
		var dir: Vector2 = fl["dir"]
		var sc: float = float(fl["scale"])
		draw_circle(pos + dir * 6.0, 12.0 * sc * a, Color(1.0, 0.62, 0.14, a * 0.72))
		draw_circle(pos + dir * 4.0, 6.0 * sc * a, Color(1.0, 0.96, 0.78, a))

	for ch in _chains:
		var a: float = 1.0 - clampf(float(ch["t"]) / float(ch["dur"]), 0.0, 1.0)
		var pts: PackedVector2Array = ch["pts"]
		draw_polyline(pts, Color(0.22, 0.68, 1.0, a * 0.55), 6.5, true)
		draw_polyline(pts, Color(0.86, 0.97, 1.0, a), 2.4, true)

	for ex in _explosions:
		var u: float = clampf(float(ex["t"]) / float(ex["dur"]), 0.0, 1.0)
		var pos: Vector2 = ex["pos"]
		var rad: float = float(ex["radius"]) * (0.28 + 0.78 * u)
		draw_circle(pos, rad * 0.72, Color(1.0, 0.48, 0.12, (1.0 - u) * 0.55))
		draw_arc(pos, rad, 0.0, TAU, 28, Color(1.0, 0.85, 0.35, (1.0 - u) * 0.95), 4.5, true)

	for ma in _melee_arcs:
		var u: float = clampf(float(ma["t"]) / float(ma["dur"]), 0.0, 1.0)
		var pos: Vector2 = ma["pos"]
		var rad: float = float(ma["radius"]) * (0.45 + 0.65 * u)
		draw_arc(pos, rad, -0.35, 1.45, 20, Color(0.96, 0.92, 0.78, (1.0 - u) * 0.85), 5.0, true)

	for sh in _shells:
		var a: float = 1.0 - clampf(float(sh["t"]) / float(sh["dur"]), 0.0, 1.0)
		var p: Vector2 = sh["pos"]
		var r: float = float(sh["rot"])
		var d: Vector2 = Vector2(cos(r), sin(r)) * 3.5
		draw_line(p - d, p + d, Color(0.95, 0.78, 0.32, a), 2.2)

	for g in _globs:
		var u: float = clampf(float(g["t"]) / float(g["dur"]), 0.0, 1.0)
		var p: Vector2 = Vector2(g["from"]).lerp(Vector2(g["to"]), u)
		p.y -= sin(u * PI) * 58.0
		draw_circle(p, 9.0, Color(0.24, 0.95, 0.28, 0.55))
		draw_circle(p, 5.0, Color(0.75, 1.0, 0.52, 0.98))

	for pk in _pickups:
		var p: Vector2 = pk["pos"]
		if _scrap_tex != null:
			var side: float = 26.0
			draw_texture_rect(_scrap_tex, Rect2(p - Vector2(side, side) * 0.5, Vector2(side, side)),
				false, Color(1.0, 0.90, 0.45, 0.96))
		else:
			draw_circle(p, 7.0, Color(1.0, 0.82, 0.25, 0.95))

	for pt in _particles:
		var u: float = clampf(float(pt["t"]) / float(pt["dur"]), 0.0, 1.0)
		var col: Color = pt["col"]
		col.a *= (1.0 - u)
		draw_circle(Vector2(pt["pos"]), float(pt["r"]), col)

	if _font != null:
		for dn in _dmg_numbers:
			var u: float = clampf(float(dn["t"]) / float(dn["dur"]), 0.0, 1.0)
			var a: float = 1.0 if u < 0.65 else clampf(1.0 - (u - 0.65) / 0.35, 0.0, 1.0)
			var p: Vector2 = dn["pos"]
			var txt: String = String(dn["text"])
			var fsz: int = int(dn["size"])
			var col: Color = dn["color"]
			col.a = a
			draw_string(_font, p + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, Color(0.05, 0.04, 0.04, a * 0.9))
			draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, col)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


class _BloodDecal extends Node2D:
	var _blobs: Array[Dictionary] = []

	func setup(dir: Vector2, heavy: bool) -> void:
		var count: int = randi_range(4, 7) if heavy else randi_range(2, 4)
		var push: Vector2 = dir.normalized() * (14.0 if heavy else 7.0)
		for i in count:
			var spread: Vector2 = Vector2(randf_range(-16.0, 16.0), randf_range(-8.0, 8.0))
			_blobs.append({
				"pos": push * randf_range(0.2, 1.2) + spread,
				"rx": randf_range(5.0, 15.0 if heavy else 9.0),
				"ry": randf_range(3.0, 8.0 if heavy else 5.0),
				"col": Color(randf_range(0.30, 0.46), 0.04, 0.04, randf_range(0.55, 0.80)),
			})
		queue_redraw()

	func _draw() -> void:
		for b in _blobs:
			var pts := PackedVector2Array()
			var c: Vector2 = b["pos"]
			var rx: float = float(b["rx"])
			var ry: float = float(b["ry"])
			for k in 10:
				var ang: float = float(k) * TAU / 10.0
				pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
			draw_colored_polygon(pts, b["col"])
