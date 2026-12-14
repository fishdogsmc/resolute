extends Node2D
## Acceptance range only. Collision geometry is independent of the carrier.
## Obstacles are activated for this exercise, then cleared before live fire.

const GATES: Array[Vector2] = [Vector2(1650, -650), Vector2(2050, -280), Vector2(2500, -650)]
const GATE_RADIUS: float = 75.0
const ROCK_POSITIONS: Array[Vector2] = [
	Vector2(1450, -510), Vector2(1670, -850), Vector2(1845, -465),
	Vector2(1875, -100), Vector2(2240, -425), Vector2(2210, -70),
	Vector2(2500, -870), Vector2(2700, -490), Vector2(2370, -190)
]
const ROCK_RADII: Array[float] = [78.0, 65.0, 80.0, 66.0, 75.0, 65.0, 84.0, 70.0, 55.0]

var bodies: Array[StaticBody2D] = []
var course_active: bool = false

func _ready() -> void:
	for i in range(ROCK_POSITIONS.size()):
		var body := StaticBody2D.new()
		body.name = "Debris%02d" % i
		body.position = ROCK_POSITIONS[i]
		body.collision_layer = 0
		body.collision_mask = 0
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = ROCK_RADII[i]
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
		bodies.append(body)
	set_course_active(false)

func set_course_active(enabled: bool) -> void:
	course_active = enabled
	visible = enabled
	for body in bodies:
		body.collision_layer = 1 if enabled else 0
	queue_redraw()

func gate_count() -> int:
	return GATES.size()

func gate_radius() -> float:
	return GATE_RADIUS

func gate_position(index: int) -> Vector2:
	return to_global(GATES[clampi(index, 0, GATES.size() - 1)])

func radar_tracks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if course_active:
		for point in ROCK_POSITIONS:
			result.append({"position": to_global(point), "kind": "debris", "id": -1})
	return result

func _draw() -> void:
	if not course_active:
		return
	for i in range(ROCK_POSITIONS.size()):
		var center: Vector2 = ROCK_POSITIONS[i]
		var radius: float = ROCK_RADII[i]
		var outline := PackedVector2Array()
		for j in range(10):
			var angle := TAU * float(j) / 10.0
			var variation := 1.12 + 0.11 * sin(float(i * 7 + j * 13))
			outline.append(center + Vector2.from_angle(angle) * radius * variation)
		draw_colored_polygon(outline, Color("302e39"))
		outline.append(outline[0])
		draw_polyline(outline, Color("8b8495"), 1.8, true)
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.75, 0.60, 0.42, 0.36), 1.0, true)
		draw_line(center + Vector2(-0.48, -0.35) * radius, center + Vector2(0.18, 0.28) * radius, Color("55505d"), 2.0, true)
		draw_line(center + Vector2(0.18, 0.28) * radius, center + Vector2(0.52, -0.22) * radius, Color("55505d"), 2.0, true)
	for i in range(GATES.size()):
		var center: Vector2 = GATES[i]
		draw_arc(center, GATE_RADIUS, 0.0, TAU, 48, Color(0.68, 0.72, 0.58, 0.48), 1.3, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(-24, GATE_RADIUS + 19), "GATE %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("cbd4b2"))
