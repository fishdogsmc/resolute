extends Control
## Passive, fixed-world-orientation tactical radar.
## Presentation only: the sensor source owns contact discovery and identity.

@export_range(400.0, 5000.0, 100.0) var detection_range: float = 1600.0

const GRID: Color = Color(0.42, 0.34, 0.62, 0.32)
const BORDER: Color = Color(0.53, 0.40, 0.76, 0.82)
const FRIENDLY: Color = Color(0.82, 0.93, 1.0)
const HOSTILE: Color = Color(1.0, 0.31, 0.30)
const TARGET: Color = Color(0.95, 0.66, 0.37)
const NAV: Color = Color(0.39, 0.80, 0.94)
const UNKNOWN: Color = Color(0.63, 0.60, 0.75)
const IDENTIFIED: Color = Color(0.82, 0.54, 1.0)

var own_position: Vector2 = Vector2.ZERO
var own_heading: Vector2 = Vector2.RIGHT
var navigation_points: Array[Vector2] = []
var tracks: Array[Dictionary] = []
var locked_id: int = -1

func update_picture(origin: Vector2, heading: Vector2, markers: Array[Vector2], sensor_tracks: Array[Dictionary], lock_id: int) -> void:
	own_position = origin
	own_heading = heading
	navigation_points = markers
	tracks = sensor_tracks
	locked_id = lock_id
	queue_redraw()

func radar_point(world_position: Vector2, center: Vector2, radius: float) -> Vector2:
	return center + (world_position - own_position) * radius / maxf(detection_range, 1.0)

func is_in_range(world_position: Vector2) -> bool:
	return world_position.distance_squared_to(own_position) <= detection_range * detection_range

func draw_symbol(point: Vector2, kind: String, locked: bool = false) -> void:
	match kind:
		"hostile":
			draw_colored_polygon(PackedVector2Array([
				point + Vector2(0, -5), point + Vector2(5, 4), point + Vector2(-5, 4)
			]), HOSTILE)
		"target":
			draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6)), TARGET, false, 1.5)
		"debris":
			draw_circle(point, 3.0, Color("a9a4b3"))
		"objective":
			draw_arc(point, 6.0, 0.0, TAU, 32, Color("f0e8bd"), 1.8, true)
			draw_circle(point, 1.6, Color("f0e8bd"))
		"home":
			draw_rect(Rect2(point - Vector2(6, 4), Vector2(12, 8)), NAV, false, 1.8)
			draw_line(point + Vector2(-3, 4), point + Vector2(-3, 7), NAV, 1.5, true)
			draw_line(point + Vector2(3, 4), point + Vector2(3, 7), NAV, 1.5, true)
		"nav":
			draw_line(point - Vector2(4, 0), point + Vector2(4, 0), NAV, 1.5, true)
			draw_line(point - Vector2(0, 4), point + Vector2(0, 4), NAV, 1.5, true)
		"unknown", "identified":
			var diamond := PackedVector2Array([
				point + Vector2(0, -4), point + Vector2(4, 0),
				point + Vector2(0, 4), point + Vector2(-4, 0)
			])
			if kind == "identified":
				draw_colored_polygon(diamond, IDENTIFIED)
			else:
				diamond.append(diamond[0])
				draw_polyline(diamond, UNKNOWN, 1.5, true)
	if locked:
		draw_arc(point, 9.0, 0.0, TAU, 24, FRIENDLY, 1.4, true)

func draw_key(point: Vector2, kind: String, caption: String) -> void:
	draw_symbol(point, kind)
	draw_string(ThemeDB.fallback_font, point + Vector2(10, 4), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c2b6d7"))

func _draw() -> void:
	var center := Vector2(size.x * 0.5, 123.0)
	var radius := minf(size.x * 0.5 - 16.0, 96.0)
	if radius <= 0.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.035, 0.075, 0.88))
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(12, 18), "TACTICAL / PASSIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, FRIENDLY)
	draw_string(ThemeDB.fallback_font, Vector2(12, 232), "RNG %.0f u   |   FIXED AXIS" % detection_range, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("a89ac6"))

	draw_circle(center, radius, Color(0.075, 0.055, 0.13, 0.76))
	for fraction in [0.33, 0.67]:
		draw_arc(center, radius * fraction, 0.0, TAU, 64, GRID, 1.0, true)
	draw_arc(center, radius, 0.0, TAU, 96, BORDER, 1.5, true)
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), GRID, 1.0, true)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), GRID, 1.0, true)
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		var direction := Vector2.from_angle(angle)
		var tick_length := 7.0 if i % 6 == 0 else 3.0
		draw_line(center + direction * (radius - tick_length), center + direction * radius, BORDER, 1.0, true)

	for marker in navigation_points:
		if is_in_range(marker):
			draw_symbol(radar_point(marker, center, radius - 7.0), "nav")
	for track in tracks:
		var world_position: Vector2 = track["position"]
		var kind := str(track["kind"])
		if not is_in_range(world_position) and kind != "home" and kind != "objective":
			continue
		var point := radar_point(world_position, center, radius - 7.0)
		if kind == "home" or kind == "objective":
			point = center + (point - center).limit_length(radius - 9.0)
		var locked := locked_id >= 0 and int(track["id"]) == locked_id
		draw_symbol(point, kind, locked)
		if (kind == "home" or kind == "objective") and point.distance_to(center) > 15.0:
			var marker_label := "R" if kind == "home" else "O"
			draw_string(ThemeDB.fallback_font, point + Vector2(-4, -8), marker_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, NAV if kind == "home" else Color("f0e8bd"))

	# Ownship stays centered; its heading rotates but the map never does.
	var nose := own_heading.normalized()
	var side := nose.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		center + nose * 10.0,
		center - nose * 6.0 + side * 5.0,
		center - nose * 3.0,
		center - nose * 6.0 - side * 5.0
	]), FRIENDLY)

	draw_key(Vector2(16, 247), "hostile", "HOSTILE")
	draw_key(Vector2(100, 247), "target", "TARGET")
	draw_key(Vector2(180, 247), "nav", "NAV")
	draw_key(Vector2(16, 263), "unknown", "UNKNOWN")
	draw_key(Vector2(124, 263), "identified", "IDENTIFIED")
