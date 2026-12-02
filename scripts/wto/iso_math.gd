class_name IsoMath
extends RefCounted

## Calibrated 1280x720 diorama geometry for "Wipe Them Out!" Phase 1.
## Every point is expressed in canvas pixels (stretch mode `canvas_items`,
## aspect `keep`), so the numbers below match `diorama_stage.jpg` 1:1.

const BARRICADE_A: Vector2 = Vector2(440.0, 480.0)
const BARRICADE_B: Vector2 = Vector2(865.0, 232.0)
const SURVIVOR_A: Vector2 = Vector2(405.0, 405.0)
const SURVIVOR_B: Vector2 = Vector2(760.0, 200.0)
const SPAWN_A: Vector2 = Vector2(720.0, 645.0)
const SPAWN_B: Vector2 = Vector2(1175.0, 385.0)
const TURRET_POS: Vector2 = Vector2(412.0, 422.0)

## Rex walks the survivor line, allies take the four calibrated slots.
const PLAYER_LANE_T: float = 0.45
const PLAYER_LANE_MIN: float = 0.14
const PLAYER_LANE_MAX: float = 0.84
const ALLY_LANE_TS: Array[float] = [0.72, 0.25, 0.86, 0.12]
const ALLY_NAMES: Array[String] = ["Dax", "Mia", "Cole", "Vega"]

## Walkable slab, clockwise, generous enough to hold every calibrated point
## (survivor line, turret pad, barricade, both spawn corners).
const SLAB_QUAD: Array[Vector2] = [
	Vector2(170.0, 70.0),
	Vector2(1130.0, 150.0),
	Vector2(1250.0, 585.0),
	Vector2(180.0, 720.0),
]
const VIEW_MIN: Vector2 = Vector2(8.0, 8.0)
const VIEW_MAX: Vector2 = Vector2(1272.0, 712.0)


static func barricade_point(t: float) -> Vector2:
	return BARRICADE_A.lerp(BARRICADE_B, clampf(t, 0.0, 1.0))


static func survivor_point(t: float) -> Vector2:
	return SURVIVOR_A.lerp(SURVIVOR_B, clampf(t, 0.0, 1.0))


static func spawn_point(t: float) -> Vector2:
	return SPAWN_A.lerp(SPAWN_B, clampf(t, 0.0, 1.0))


## Unit vector pointing from the cliff edge toward the barricade (~NW).
static func approach_dir() -> Vector2:
	return (BARRICADE_A - SPAWN_A).normalized()


## Unit vector from the barricade toward the cliff edge (~SE).
static func fire_dir() -> Vector2:
	return (SPAWN_A - BARRICADE_A).normalized()


## Unit normal of the barricade line pointing to the zombie side (SE).
static func barricade_normal() -> Vector2:
	var edge: Vector2 = BARRICADE_B - BARRICADE_A
	var normal: Vector2 = Vector2(-edge.y, edge.x).normalized()
	if normal.dot(SPAWN_A - BARRICADE_A) < 0.0:
		normal = -normal
	return normal


## Signed perpendicular distance from the barricade line; `<= 0` means the
## point already sits on (or past) the barricade, i.e. it may strike.
static func dist_to_barricade(pos: Vector2) -> float:
	return (pos - BARRICADE_A).dot(barricade_normal())


## Projects a point onto the barricade line and returns its lane parameter.
static func closest_barricade_t(pos: Vector2) -> float:
	var edge: Vector2 = BARRICADE_B - BARRICADE_A
	var length_sq: float = edge.length_squared()
	if length_sq < 0.0001:
		return 0.0
	return clampf((pos - BARRICADE_A).dot(edge) / length_sq, 0.0, 1.0)


static func survivor_slot_point(ally_index: int) -> Vector2:
	if ALLY_LANE_TS.is_empty():
		return SURVIVOR_A
	var index: int = clampi(ally_index, 0, ALLY_LANE_TS.size() - 1)
	return survivor_point(float(ALLY_LANE_TS[index]))


## Keeps a body inside the diorama slab: convex half-plane projection first,
## then a safe viewport clamp so nothing can drift into the fogged border.
static func clamp_to_slab(pos: Vector2) -> Vector2:
	var result: Vector2 = pos
	var centroid: Vector2 = _quad_centroid()
	for _pass_index in 3:
		for i in SLAB_QUAD.size():
			var a: Vector2 = SLAB_QUAD[i]
			var b: Vector2 = SLAB_QUAD[(i + 1) % SLAB_QUAD.size()]
			var edge: Vector2 = b - a
			if edge.length_squared() < 0.0001:
				continue
			var normal: Vector2 = Vector2(-edge.y, edge.x).normalized()
			if normal.dot(centroid - a) < 0.0:
				normal = -normal
			var offset: float = (result - a).dot(normal)
			if offset < 0.0:
				result -= normal * offset
	result.x = clampf(result.x, VIEW_MIN.x, VIEW_MAX.x)
	result.y = clampf(result.y, VIEW_MIN.y, VIEW_MAX.y)
	return result


static func is_inside_slab(pos: Vector2) -> bool:
	var centroid: Vector2 = _quad_centroid()
	for i in SLAB_QUAD.size():
		var a: Vector2 = SLAB_QUAD[i]
		var b: Vector2 = SLAB_QUAD[(i + 1) % SLAB_QUAD.size()]
		var edge: Vector2 = b - a
		if edge.length_squared() < 0.0001:
			continue
		var normal: Vector2 = Vector2(-edge.y, edge.x).normalized()
		if normal.dot(centroid - a) < 0.0:
			normal = -normal
		if (pos - a).dot(normal) < 0.0:
			return false
	return true


static func _quad_centroid() -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for point in SLAB_QUAD:
		sum += point
	if SLAB_QUAD.is_empty():
		return Vector2(640.0, 360.0)
	return sum / float(SLAB_QUAD.size())
