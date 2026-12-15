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
	# Main hull is a rendered SVG child behind this overlay. Keep only
	# operational lighting, selection marks and live effects in code.
	if hit_flash > 0.0 and shield_hit:
		var alpha := clampf(hit_flash / 0.22, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 49.0, 0.0, TAU, 64, Color(0.42, 0.82, 1.0, alpha), 2.0, true)
	if pilot_selected:
		var bracket_color := Color("42d5ef")
		for start_angle in [deg_to_rad(205.0), deg_to_rad(295.0), deg_to_rad(25.0), deg_to_rad(115.0)]:
			draw_arc(Vector2.ZERO, 54.0, start_angle, start_angle + deg_to_rad(22.0), 14, bracket_color, 1.4, true)
		draw_arc(Vector2.ZERO, 54.0, deg_to_rad(266.0), deg_to_rad(276.0), 8, Color("a66bff"), 1.8, true)
	if disabled:
		draw_line(Vector2(-18, -12), Vector2(18, 12), Color("ff625f"), 2.6, true)
		draw_line(Vector2(-18, 12), Vector2(18, -12), Color("ff625f"), 2.6, true)
		return
	if flight_mode != DOCKED:
		var engine_length := 11.0 + velocity.length() * 0.026
		if boosting:
			engine_length *= 1.55
		var engine_y := 13.0 if not heavy_frame else 21.0
		var engine_x := -35.0 if not heavy_frame else -48.0
		for y in [-engine_y, engine_y]:
			var port := Vector2(engine_x, y)
			draw_line(port, port - Vector2(engine_length, 0), Color(0.16, 0.62, 1.0, 0.22), 8.0, true)
			draw_line(port, port - Vector2(engine_length * 0.72, 0), Color("62c8ff"), 2.8, true)
			draw_circle(port, 2.8, Color("d6f4ff"))
		var cannon_y := 13.0 if not heavy_frame else 20.0
		var cannon_x := 17.0 if not heavy_frame else 26.0
		for y in [-cannon_y, cannon_y]:
			var port := Vector2(cannon_x, y)
			if muzzle_flash > 0.0:
				draw_line(port, port + Vector2(14, 0), Color("e8faff"), 3.2, true)
				draw_circle(port + Vector2(12, 0), 3.2, Color("b9f3ff"))
			else:
				draw_circle(port, 1.8, Color("a9eaff"))
	var local_aim := aim_direction.rotated(-rotation)
	draw_line(local_aim * 58.0, local_aim * 68.0, Color(0.78, 0.92, 1.0, 0.75), 1.2, true)
