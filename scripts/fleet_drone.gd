extends "res://scripts/specter.gd"
## A fleet platform retains its own flight, equipment and service state.
## Only the selected platform may enter direct control.

@export var heavy_frame: bool = false
var pilot_selected: bool = false

func set_pilot_selected(selected: bool) -> void:
	pilot_selected = selected
	set_command_menu(false)
	if not selected and flight_mode == ACTIVE:
		hold_position()
	queue_redraw()

func scroll_equipment(direction: int) -> void:
	if equipment_open:
		selected_equipment = posmod(selected_equipment + direction, EQUIPMENT_NAMES.size())

func _physics_process(delta: float) -> void:
	# A launch can finish after the pilot has selected another drone.
	# It must enter station keeping rather than read global input.
	if not pilot_selected and flight_mode == ACTIVE:
		hold_position()
	super._physics_process(delta)

func _draw() -> void:
	if heavy_frame:
		for side in [-1.0, 1.0]:
			var panel := PackedVector2Array([
				Vector2(22, side * 18.0), Vector2(-5, side * 33.0),
				Vector2(-34, side * 28.0), Vector2(-31, side * 14.0)
			])
			draw_colored_polygon(panel, Color("263644"))
			panel.append(panel[0])
			draw_polyline(panel, Color("54b7d5"), 1.8, true)
	super._draw()
	if heavy_frame:
		for side in [-1.0, 1.0]:
			draw_line(Vector2(-8, side * 27.0), Vector2(-25, side * 25.0), Color("e5ae72"), 3.0, true)
	if pilot_selected:
		var bracket_color := Color("42d5ef")
		for start_angle in [deg_to_rad(205.0), deg_to_rad(295.0), deg_to_rad(25.0), deg_to_rad(115.0)]:
			draw_arc(Vector2.ZERO, 48.0, start_angle, start_angle + deg_to_rad(22.0), 14, bracket_color, 1.4, true)
		var heat := float(cannon_heat)
		var heat_color := Color("36c9e9").lerp(Color("ffb45c"), clampf((heat - 0.55) / 0.35, 0.0, 1.0))
		if cannons_overheated:
			heat_color = Color("ff625f")
		draw_gauge("S", deg_to_rad(205.0), deg_to_rad(50.0), shield_percent() / 100.0, Color("39d9f3"))
		draw_gauge("H", deg_to_rad(115.0), deg_to_rad(50.0), hull_percent() / 100.0, Color("438cff"))
		draw_gauge("HT", deg_to_rad(295.0), deg_to_rad(50.0), heat, heat_color)
		draw_gauge("B", deg_to_rad(25.0), deg_to_rad(50.0), boost_reserve, Color("3f9fff"))
		draw_arc(Vector2.ZERO, 48.0, deg_to_rad(266.0), deg_to_rad(276.0), 8, Color("a66bff"), 2.0, true)

	draw_line(Vector2(14, -7), Vector2(-18, -17), Color("39c8e8"), 1.25, true)
	draw_line(Vector2(14, 7), Vector2(-18, 17), Color("39c8e8"), 1.25, true)
	draw_circle(Vector2(21, 0), 2.0, Color("c8f7ff"))

func draw_gauge(label: String, start_angle: float, span: float, value: float, color: Color) -> void:
	var radius := 61.0
	draw_arc(Vector2.ZERO, radius, start_angle, start_angle + span, 40, Color(0.12, 0.25, 0.34, 0.78), 2.8, true)
	var segments := 8
	for i in range(segments):
		var fill := clampf(value * float(segments) - float(i), 0.0, 1.0)
		if fill <= 0.0:
			continue
		var segment_start := start_angle + span * (float(i) + 0.12) / float(segments)
		var segment_end := start_angle + span * (float(i) + 0.78) / float(segments)
		draw_arc(Vector2.ZERO, radius, segment_start, lerpf(segment_start, segment_end, fill), 8, color, 2.8, true)
	var label_angle := start_angle + span * 0.5
	var label_position := Vector2.from_angle(label_angle) * 76.0 + Vector2(-3, 4)
	draw_string(ThemeDB.fallback_font, label_position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)
