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
		# The inner brackets remain hull-relative and rotate with the drone.
		# Readable gauges are drawn separately by the screen-space FleetHUD.
		draw_arc(Vector2.ZERO, 48.0, deg_to_rad(266.0), deg_to_rad(276.0), 8, Color("a66bff"), 2.0, true)

	draw_line(Vector2(14, -7), Vector2(-18, -17), Color("39c8e8"), 1.25, true)
	draw_line(Vector2(14, 7), Vector2(-18, 17), Color("39c8e8"), 1.25, true)
	draw_circle(Vector2(21, 0), 2.0, Color("c8f7ff"))

