extends Node2D
## Temporary carrier geometry. Broadside recovery deck and clear approach lane.
## Hull blocks player flight; exercise projectiles/targets have their own simulation.
## Coordinates are world units, not a finalized ship scale or art asset.

const DOCK: Vector2 = Vector2(0, 65)
const APPROACH: Vector2 = Vector2(0, 255)
const DEPARTURE: Vector2 = Vector2(0, 355)
const CORE: Rect2 = Rect2(-360, -145, 720, 125)
const LEFT_WING: Rect2 = Rect2(-360, -20, 230, 165)
const RIGHT_WING: Rect2 = Rect2(130, -20, 230, 165)

func _ready() -> void:
	for section in [CORE, LEFT_WING, RIGHT_WING]:
		add_hull_collision(section)

func add_hull_collision(section: Rect2) -> void:
	var body := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = section.size
	collision.shape = shape
	body.position = section.get_center()
	body.add_child(collision)
	add_child(body)

func dock_position() -> Vector2:
	return to_global(DOCK)

func launch_route() -> PackedVector2Array:
	return PackedVector2Array([to_global(APPROACH), to_global(DEPARTURE)])

func recovery_route(origin: Vector2) -> PackedVector2Array:
	var current := to_local(origin)
	var route := PackedVector2Array()
	# An aircraft already inside the open deck can back out along its lane.
	# From above or either end, use a clearance waypoint outside the hull.
	if current.y < 180.0:
		var in_bay := absf(current.x) <= 108.0 and current.y >= 4.0
		if not in_bay:
			var side := -1.0 if current.x < 0.0 else 1.0
			if current.y <= -165.0:
				route.append(to_global(Vector2(side * 440.0, minf(current.y, -225.0))))
			route.append(to_global(Vector2(side * 440.0, APPROACH.y)))
	route.append(to_global(APPROACH))
	route.append(to_global(DOCK))
	return route

func draw_section(section: Rect2) -> void:
	draw_rect(section, Color("242933"))
	draw_rect(section, Color("707889"), false, 2.0)
	draw_rect(section.grow(-8.0), Color("303743"), false, 1.0)

func _draw() -> void:
	# Recovery lane, deck rails and illuminated threshold.
	draw_rect(Rect2(-118, -16, 236, 161), Color("121821"))
	draw_rect(Rect2(-108, -8, 216, 149), Color("394151"), false, 1.5)
	draw_line(Vector2(-104, 8), Vector2(-104, 145), Color("be8a53"), 3.0, true)
	draw_line(Vector2(104, 8), Vector2(104, 145), Color("be8a53"), 3.0, true)
	for i in range(7):
		var y := 150.0 + float(i) * 14.0
		draw_line(Vector2(-90, y), Vector2(-79, y), Color(0.95, 0.61, 0.24, 0.66), 2.0, true)
		draw_line(Vector2(90, y), Vector2(79, y), Color(0.95, 0.61, 0.24, 0.66), 2.0, true)
	draw_arc(DOCK, 46.0, 0.0, TAU, 64, Color("8b6bba"), 1.8, true)
	draw_rect(Rect2(DOCK - Vector2(52, 34), Vector2(104, 68)), Color("5b4b75"), false, 1.5)
	for x in [-63.0, 63.0]:
		draw_circle(Vector2(x, 65), 4.0, Color("ffe0a5"))
	draw_arc(APPROACH, 28.0, 0.0, TAU, 48, Color("65a7b7"), 1.2, true)
	draw_line(APPROACH - Vector2(35, 0), APPROACH + Vector2(35, 0), Color("65a7b7"), 1.2, true)
	draw_string(ThemeDB.fallback_font, APPROACH + Vector2(-34, 46), "APPROACH", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("9ed6db"))

	draw_section(CORE)
	draw_section(LEFT_WING)
	draw_section(RIGHT_WING)
	# Industrial superstructure, integrated gantries and external work lights.
	draw_rect(Rect2(196, -130, 142, 80), Color("343c49"))
	draw_rect(Rect2(216, -120, 102, 19), Color("596578"))
	draw_rect(Rect2(221, -116, 92, 9), Color("6ecfff"))
	draw_rect(Rect2(-340, -128, 130, 83), Color("181f2a"))
	for y in [-112.0, -70.0]:
		draw_rect(Rect2(-352, y, 18, 22), Color("67b7f0"))
	for x in [-330.0, -266.0, -202.0, 154.0, 218.0, 282.0]:
		draw_rect(Rect2(x, 14, 48, 85), Color("1b232e"))
		draw_rect(Rect2(x + 6, 20, 36, 66), Color("4d5363"), false, 1.5)
		draw_line(Vector2(x + 6, 37), Vector2(x + 42, 37), Color("6d588e"), 2.0)
		draw_circle(Vector2(x + 24, 121), 3.0, Color("f8bc79"))
	draw_line(Vector2(-334, -30), Vector2(334, -30), Color("8a63c3"), 3.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(-142, -91), "M/V RESOLUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("d5d9e4"))
	draw_string(ThemeDB.fallback_font, Vector2(-103, -52), "RECOVERY DECK / 01", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a9a2be"))
