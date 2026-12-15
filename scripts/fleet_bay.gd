extends "res://scripts/resolute_bay.gd"
## Two independent berths in the provisional recovery deck.
## The original acceptance carrier is not changed.

const BERTH_X: Array[float] = [-60.0, 60.0]

func berth_position(index: int) -> Vector2:
	return to_global(Vector2(BERTH_X[index], DOCK.y))

func fleet_launch_route(index: int) -> PackedVector2Array:
	var x := BERTH_X[index]
	return PackedVector2Array([to_global(Vector2(x, APPROACH.y)), to_global(Vector2(x, DEPARTURE.y))])

func fleet_return_route(origin: Vector2, index: int) -> PackedVector2Array:
	var current := to_local(origin)
	var x := BERTH_X[index]
	var route := PackedVector2Array()
	var side := -1.0 if current.x < 0.0 else 1.0
	var inside_bay_lane := absf(current.x) <= 110.0 and current.y >= 0.0
	if inside_bay_lane:
		# Back out along the clear central lane before settling into the berth.
		route.append(to_global(Vector2(current.x, APPROACH.y)))
	elif current.y < 180.0:
		# Approach from above or from either side without crossing the hull.
		var clear_y := minf(current.y, -225.0) if current.y <= -165.0 else current.y
		route.append(to_global(Vector2(side * 440.0, clear_y)))
		route.append(to_global(Vector2(side * 440.0, APPROACH.y)))
	elif absf(current.x) > 110.0:
		# A drone below the ship but outside the hangar lane must clear the
		# wing before moving laterally toward the central approach.
		route.append(to_global(Vector2(side * 440.0, maxf(current.y, APPROACH.y))))
		route.append(to_global(Vector2(side * 440.0, APPROACH.y)))
	route.append(to_global(Vector2(x, APPROACH.y)))
	route.append(berth_position(index))
	return route

func _draw() -> void:
	# The rendered carrier sprite supplies the hull. These are only live
	# docking guides and berth lights layered over the artwork.
	draw_line(Vector2(-106, 8), Vector2(-106, 145), Color(0.18, 0.72, 0.88, 0.72), 2.0, true)
	draw_line(Vector2(106, 8), Vector2(106, 145), Color(0.18, 0.72, 0.88, 0.72), 2.0, true)
	draw_line(Vector2(-106, 8), Vector2(-82, 8), Color("ffb45c"), 2.0, true)
	draw_line(Vector2(106, 8), Vector2(82, 8), Color("ffb45c"), 2.0, true)
	for i in range(BERTH_X.size()):
		var point := Vector2(BERTH_X[i], DOCK.y)
		draw_arc(point, 31.0, 0.0, TAU, 48, Color(0.20, 0.73, 0.88, 0.70), 1.3, true)
		draw_circle(point + Vector2(-27, 0), 3.0, Color("c8f7ff"))
		draw_circle(point + Vector2(27, 0), 3.0, Color("c8f7ff"))
	draw_arc(APPROACH, 28.0, 0.0, TAU, 48, Color(0.20, 0.73, 0.88, 0.60), 1.2, true)
	draw_line(APPROACH - Vector2(36, 0), APPROACH + Vector2(36, 0), Color(0.20, 0.73, 0.88, 0.60), 1.2, true)
	draw_string(ThemeDB.fallback_font, APPROACH + Vector2(-34, 47), "APPROACH", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("9ed6db"))
