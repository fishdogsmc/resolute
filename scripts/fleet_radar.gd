extends "res://scripts/tactical_radar.gd"
## Fleet radar uses a cyan/blue instrument palette; contact semantics are inherited.

const FLEET_GRID: Color = Color(0.16, 0.66, 0.82, 0.30)
const FLEET_BORDER: Color = Color(0.20, 0.73, 0.88, 0.78)
const FLEET_TEXT: Color = Color("bceefa")

func draw_symbol(point: Vector2, kind: String, locked: bool = false) -> void:
	if kind == "friendly":
		draw_rect(Rect2(point - Vector2(4, 4), Vector2(8, 8)), Color("42d5ef"), false, 1.7)
		draw_string(ThemeDB.fallback_font, point + Vector2(7, -5), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("a8f1ff"))
	elif kind == "disabled_friendly":
		draw_line(point - Vector2(4, 4), point + Vector2(4, 4), Color("ffb45c"), 1.8, true)
		draw_line(point + Vector2(-4, 4), point + Vector2(4, -4), Color("ffb45c"), 1.8, true)
	else:
		super.draw_symbol(point, kind, locked)

func draw_key(point: Vector2, kind: String, caption: String) -> void:
	draw_symbol(point, kind)
	draw_string(ThemeDB.fallback_font, point + Vector2(9, 4), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FLEET_TEXT)

func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.43)
	var radius := minf(size.x * 0.40, size.y * 0.32)
	if radius <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.035, 0.065, 0.92))
	draw_rect(Rect2(Vector2.ZERO, size), FLEET_BORDER, false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(12, 18), "TACTICAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, FLEET_TEXT)
	draw_string(ThemeDB.fallback_font, Vector2(12, size.y - 40.0), "RNG %.0f u  /  FIXED AXIS" % detection_range, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("86bbce"))
	draw_circle(center, radius, Color(0.018, 0.052, 0.085, 0.96))
	for fraction in [0.33, 0.67]:
		draw_arc(center, radius * fraction, 0.0, TAU, 64, FLEET_GRID, 1.0, true)
	draw_arc(center, radius, 0.0, TAU, 96, FLEET_BORDER, 1.4, true)
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), FLEET_GRID, 1.0, true)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), FLEET_GRID, 1.0, true)
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		var direction := Vector2.from_angle(angle)
		var tick_length := 7.0 if i % 6 == 0 else 3.0
		draw_line(center + direction * (radius - tick_length), center + direction * radius, FLEET_BORDER, 1.0, true)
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
			var marker_color := Color("63d9f0") if kind == "home" else Color("f0c27b")
			draw_string(ThemeDB.fallback_font, point + Vector2(-4, -8), marker_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, marker_color)
	var nose := own_heading.normalized()
	var side := nose.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		center + nose * 10.0,
		center - nose * 6.0 + side * 5.0,
		center - nose * 3.0,
		center - nose * 6.0 - side * 5.0
	]), Color("d8f8ff"))
	draw_key(Vector2(10, size.y - 24.0), "hostile", "HOSTILE")
	draw_key(Vector2(82, size.y - 24.0), "target", "TARGET")
	draw_key(Vector2(151, size.y - 24.0), "nav", "NAV")
	draw_key(Vector2(10, size.y - 8.0), "unknown", "UNKNOWN")
	draw_key(Vector2(108, size.y - 8.0), "identified", "IDENT")
