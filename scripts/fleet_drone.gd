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
			draw_colored_polygon(panel, Color("363643"))
			panel.append(panel[0])
			draw_polyline(panel, Color("9694aa"), 1.8, true)
	super._draw()
	if heavy_frame:
		for side in [-1.0, 1.0]:
			draw_line(Vector2(-8, side * 27.0), Vector2(-25, side * 25.0), Color("f0b77b"), 3.0, true)
	if pilot_selected:
		draw_arc(Vector2.ZERO, 48.0, 0.22, 1.25, 20, Color("90d1ed"), 1.4, true)
		draw_arc(Vector2.ZERO, 48.0, PI + 0.22, PI + 1.25, 20, Color("90d1ed"), 1.4, true)
