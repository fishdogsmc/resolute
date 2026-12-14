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
	if current.y < 180.0:
		if absf(current.x) <= 110.0 and current.y >= 0.0:
			# Back out of an occupied bay before changing approach lane.
			route.append(to_global(Vector2(current.x, APPROACH.y)))
		elif current.y <= -165.0:
			var clear_y := minf(current.y, -225.0)
			route.append(to_global(Vector2(current.x, clear_y)))
			route.append(to_global(Vector2(side * 440.0, clear_y)))
			route.append(to_global(Vector2(side * 440.0, APPROACH.y)))
		else:
			route.append(to_global(Vector2(side * 440.0, current.y)))
			route.append(to_global(Vector2(side * 440.0, APPROACH.y)))
	route.append(to_global(Vector2(x, APPROACH.y)))
	route.append(berth_position(index))
	return route

func _draw() -> void:
	super._draw()
	draw_rect(Rect2(-113, -12, 226, 155), Color("161e29"))
	for i in range(BERTH_X.size()):
		var point := Vector2(BERTH_X[i], DOCK.y)
		draw_rect(Rect2(point - Vector2(49, 40), Vector2(98, 80)), Color("827298"), false, 1.5)
		draw_arc(point, 37.0, 0.0, TAU, 48, Color("4e7892"), 1.2, true)
		draw_string(ThemeDB.fallback_font, point + Vector2(-28, 58), "SPECTER" if i == 0 else "WARDEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("c7c0d8"))
