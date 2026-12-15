extends Control
## Compact, scalable fleet roster. Keep the center of the viewport for the work.

const PANEL: Color = Color(0.012, 0.028, 0.052, 0.91)
const PANEL_EDGE: Color = Color(0.16, 0.63, 0.78, 0.76)
const CYAN: Color = Color("42d5ef")
const ICE: Color = Color("c8f5ff")
const BLUE: Color = Color("438cff")
const VIOLET: Color = Color("a66bff")
const AMBER: Color = Color("ffb45c")
const RED: Color = Color("ff625f")
const MUTED: Color = Color("82a7b8")
const TRACK: Color = Color(0.12, 0.23, 0.31, 0.95)
const ORDERS: Array[String] = ["RETURN TO RESOLUTE", "HOLD POSITION"]
const PANEL_X: float = 18.0
const PANEL_Y: float = 18.0
const PANEL_WIDTH: float = 320.0
const ROW_START: float = 48.0
const ROW_HEIGHT: float = 24.0

var state: Dictionary = {}

func update_state(next_state: Dictionary) -> void:
	state = next_state.duplicate()
	queue_redraw()

func draw_panel(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, PANEL)
	draw_rect(rect, PANEL_EDGE, false, 1.0)
	draw_line(rect.position + Vector2(1, 1), rect.position + Vector2(rect.size.x - 1, 1), accent, 2.0, true)

func draw_bar(rect: Rect2, value: float, color: Color) -> void:
	draw_rect(rect, TRACK)
	var fill := Rect2(rect.position, Vector2(rect.size.x * clampf(value, 0.0, 1.0), rect.size.y))
	if fill.size.x > 0.0:
		draw_rect(fill, color)
	draw_rect(rect, Color(0.38, 0.67, 0.78, 0.55), false, 0.8)

func draw_chip(rect: Rect2, slot: String, value: String, accent: Color) -> void:
	draw_rect(rect, Color(0.025, 0.075, 0.11, 0.94))
	draw_rect(rect, Color(0.16, 0.48, 0.60, 0.62), false, 1.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(6, 14), slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, accent)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(20, 14), value, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 23.0, 9, ICE)

func draw_segmented_gauge(center: Vector2, radius: float, start_angle: float, span: float, value: float, color: Color) -> void:
	draw_arc(center, radius, start_angle, start_angle + span, 48, TRACK, 2.5, true)
	var segments := 8
	for i in range(segments):
		var fill := clampf(value * float(segments) - float(i), 0.0, 1.0)
		if fill <= 0.0:
			continue
		var segment_start := start_angle + span * (float(i) + 0.12) / float(segments)
		var segment_end := start_angle + span * (float(i) + 0.78) / float(segments)
		draw_arc(center, radius, segment_start, lerpf(segment_start, segment_end, fill), 8, color, 2.8, true)

func draw_pilot_instruments() -> void:
	var center: Vector2 = state.get("pilot_screen_position", size * 0.5)
	var shield := clampf(float(state.get("pilot_shield", 1.0)), 0.0, 1.0)
	var hull := clampf(float(state.get("pilot_hull", 1.0)), 0.0, 1.0)
	var heat := clampf(float(state.get("pilot_heat", 0.0)), 0.0, 1.0)
	var boost := clampf(float(state.get("pilot_boost", 1.0)), 0.0, 1.0)
	var heat_color := CYAN.lerp(AMBER, clampf((heat - 0.55) / 0.35, 0.0, 1.0))
	if bool(state.get("pilot_overheated", false)):
		heat_color = RED

	# Fixed screen-space quadrants: top boost, right shield, bottom hull,
	# left heat. The inner decorative brackets on the drone remain rotational.
	draw_segmented_gauge(center, 64.0, deg_to_rad(230.0), deg_to_rad(80.0), boost, BLUE)
	draw_segmented_gauge(center, 64.0, deg_to_rad(320.0), deg_to_rad(80.0), shield, CYAN)
	draw_segmented_gauge(center, 64.0, deg_to_rad(50.0), deg_to_rad(80.0), hull, BLUE)
	draw_segmented_gauge(center, 64.0, deg_to_rad(140.0), deg_to_rad(80.0), heat, heat_color)

	# Labels are deliberately outside the arcs, upright, and short.
	draw_string(ThemeDB.fallback_font, center + Vector2(-28, -83), "BST %03.0f" % (boost * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 56.0, 8, BLUE)
	draw_string(ThemeDB.fallback_font, center + Vector2(73, 4), "SHD %03.0f" % (shield * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 8, CYAN)
	draw_string(ThemeDB.fallback_font, center + Vector2(-28, 99), "HULL %03.0f" % (hull * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 56.0, 8, BLUE)
	draw_string(ThemeDB.fallback_font, center + Vector2(-128, 4), "HEAT %02.0f" % (heat * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 54.0, 8, heat_color)

func compact_state(value: String) -> String:
	if value.begins_with("SERVICE"):
		return "SERVICE"
	match value:
		"ACTIVE": return "ACTIVE"
		"DOCKED": return "DOCKED"
		"HOLDING": return "HOLD"
		"RETURNING": return "RETURN"
		"DOCKING": return "DOCK"
		"LAUNCHING": return "LAUNCH"
		"DISABLED": return "DISABLED"
	return value

func _draw() -> void:
	if state.is_empty():
		return
	draw_pilot_instruments()
	var roster: Array = state.get("fleet_roster", [])
	var deployed_count := int(state.get("deployed_count", 0))
	var row_count := roster.size()
	var chips_y := ROW_START + float(row_count) * ROW_HEIGHT + 3.0
	var notice := str(state.get("notice", ""))
	var panel_height := chips_y + (42.0 if not notice.is_empty() else 26.0)
	var panel := Rect2(PANEL_X, PANEL_Y, PANEL_WIDTH, panel_height)
	draw_panel(panel, CYAN)

	draw_string(ThemeDB.fallback_font, Vector2(PANEL_X + 12, PANEL_Y + 19), "FLEET %02d/%02d" % [deployed_count, row_count], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ICE)
	draw_string(ThemeDB.fallback_font, Vector2(PANEL_X + 104, PANEL_Y + 19), "SPD %03.0f" % float(state.get("pilot_speed", 0.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CYAN)
	var counters := "T%02d O%02d C%02d" % [int(state.get("hostiles", 0)), int(state.get("targets", 0)), int(state.get("contacts", 0))]
	draw_string(ThemeDB.fallback_font, Vector2(PANEL_X + 176, PANEL_Y + 19), counters, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)

	for i in range(row_count):
		var item: Dictionary = roster[i]
		var y := ROW_START + float(i) * ROW_HEIGHT
		var role := str(item.get("role", "ST"))
		var status := compact_state(str(item.get("state", "UNKNOWN")))
		var is_pilot := role == "P"
		var is_wingman := role == "W"
		var row := Rect2(PANEL_X + 8, y, PANEL_WIDTH - 16, 21)
		if is_pilot:
			draw_rect(row, Color(0.025, 0.14, 0.19, 0.86))
		elif is_wingman:
			draw_rect(row, Color(0.035, 0.09, 0.15, 0.72))
		var role_color := CYAN if is_pilot else (BLUE if is_wingman else (VIOLET if role == "AI" else MUTED))
		draw_rect(Rect2(row.position + Vector2(2, 2), Vector2(17, 17)), Color(role_color.r, role_color.g, role_color.b, 0.16))
		draw_rect(Rect2(row.position + Vector2(2, 2), Vector2(17, 17)), role_color, false, 1.0)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(6, 14), role, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, role_color)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(25, 14), str(item.get("name", "UNKNOWN")), HORIZONTAL_ALIGNMENT_LEFT, 88, 9, ICE)
		var state_color := RED if status == "DISABLED" else (MUTED if status == "DOCKED" or status == "SERVICE" else CYAN)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(116, 14), status, HORIZONTAL_ALIGNMENT_LEFT, 66, 9, state_color)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(185, 14), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, MUTED)
		draw_bar(Rect2(row.position + Vector2(195, 8), Vector2(39, 5)), float(item.get("shield", 0.0)) / 100.0, CYAN)
		draw_string(ThemeDB.fallback_font, row.position + Vector2(240, 14), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, MUTED)
		draw_bar(Rect2(row.position + Vector2(250, 8), Vector2(48, 5)), float(item.get("hull", 0.0)) / 100.0, BLUE)

	draw_chip(Rect2(PANEL_X + 10, chips_y, 96, 21), "A", str(state.get("pilot_a", "")), CYAN)
	draw_chip(Rect2(PANEL_X + 112, chips_y, 96, 21), "B", str(state.get("pilot_b", "")), BLUE)
	draw_chip(Rect2(PANEL_X + 214, chips_y, 96, 21), "U", str(state.get("pilot_u", "")), VIOLET)
	if not notice.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(PANEL_X + 12, chips_y + 37), notice, HORIZONTAL_ALIGNMENT_LEFT, PANEL_WIDTH - 24.0, 9, AMBER)

	if bool(state.get("command_open", false)):
		var menu := Rect2(Vector2(PANEL_X, PANEL_Y + panel_height + 8.0), Vector2(PANEL_WIDTH, 102.0))
		draw_panel(menu, CYAN)
		draw_string(ThemeDB.fallback_font, menu.position + Vector2(12, 18), "WINGMAN ORDERS  /  " + str(state.get("command_target_name", "UNKNOWN")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ICE)
		var selected := int(state.get("command_choice", 0))
		for i in range(ORDERS.size()):
			var row := Rect2(menu.position + Vector2(9, 24 + i * 22), Vector2(menu.size.x - 18, 20))
			if i == selected:
				draw_rect(row, Color(0.035, 0.18, 0.25, 0.96))
				draw_rect(row, CYAN, false, 1.0)
			draw_string(ThemeDB.fallback_font, row.position + Vector2(8, 14), ("> " if i == selected else "  ") + ORDERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ICE if i == selected else MUTED)
		draw_string(ThemeDB.fallback_font, menu.position + Vector2(12, 96), "WHEEL SELECT  /  MMB EXECUTE  /  ESC OR RMB CANCEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, CYAN)
