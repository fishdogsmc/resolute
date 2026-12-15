extends Control
## Compact fleet HUD. Central view remains reserved for the work area.

const PANEL: Color = Color(0.012, 0.028, 0.052, 0.91)
const PANEL_EDGE: Color = Color(0.16, 0.63, 0.78, 0.76)
const CYAN: Color = Color("42d5ef")
const ICE: Color = Color("c8f5ff")
const BLUE: Color = Color("438cff")
const VIOLET: Color = Color("a66bff")
const AMBER: Color = Color("ffb45c")
const MUTED: Color = Color("82a7b8")
const TRACK: Color = Color(0.12, 0.23, 0.31, 0.95)
const ORDERS: Array[String] = ["RETURN TO RESOLUTE", "HOLD POSITION"]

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
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(7, 15), slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, accent)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(23, 15), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ICE)

func _draw() -> void:
	if state.is_empty():
		return
	var pilot := Rect2(18, 18, 360, 128)
	draw_panel(pilot, VIOLET)
	draw_string(ThemeDB.fallback_font, Vector2(32, 39), "PILOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(ThemeDB.fallback_font, Vector2(32, 61), str(state.get("pilot_name", "UNKNOWN")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ICE)
	draw_string(ThemeDB.fallback_font, Vector2(32, 80), "%s   /   %.0f u/s" % [str(state.get("pilot_state", "UNKNOWN")), float(state.get("pilot_speed", 0.0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CYAN)
	draw_string(ThemeDB.fallback_font, Vector2(32, 99), "%d THREATS   /   %d OBJECTS   /   %d CONTACTS" % [int(state.get("hostiles", 0)), int(state.get("targets", 0)), int(state.get("contacts", 0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_chip(Rect2(32, 107, 104, 24), "A", str(state.get("pilot_a", "")), CYAN)
	draw_chip(Rect2(144, 107, 104, 24), "B", str(state.get("pilot_b", "")), BLUE)
	draw_chip(Rect2(256, 107, 104, 24), "U", str(state.get("pilot_u", "")), VIOLET)

	var wingman := Rect2(18, 156, 360, 112)
	draw_panel(wingman, CYAN)
	draw_string(ThemeDB.fallback_font, Vector2(32, 177), "WINGMAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(ThemeDB.fallback_font, Vector2(32, 198), str(state.get("wingman_name", "NONE")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ICE)
	var wingman_state := str(state.get("wingman_state", "NO WINGMAN"))
	var wingman_color := CYAN if bool(state.get("wingman_deployed", false)) else MUTED
	draw_string(ThemeDB.fallback_font, Vector2(32, 215), wingman_state, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, wingman_color)
	draw_string(ThemeDB.fallback_font, Vector2(32, 232), "SHD", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
	draw_bar(Rect2(61, 227, 118, 5), float(state.get("wingman_shield", 0.0)) / 100.0, CYAN)
	draw_string(ThemeDB.fallback_font, Vector2(196, 232), "HULL", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
	draw_bar(Rect2(231, 227, 129, 5), float(state.get("wingman_hull", 0.0)) / 100.0, BLUE)
	draw_string(ThemeDB.fallback_font, Vector2(32, 256), "WHEEL PILOT   /   MMB ORDERS   /   R RETURN   /   H HOLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)

	var notice := str(state.get("notice", ""))
	if not notice.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(20, 286), notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, AMBER)

	if bool(state.get("command_open", false)):
		var menu := Rect2(Vector2((size.x - 372.0) * 0.5, size.y - 132.0), Vector2(372, 112))
		draw_panel(menu, CYAN)
		draw_string(ThemeDB.fallback_font, menu.position + Vector2(16, 22), "WINGMAN ORDERS  /  " + str(state.get("command_target_name", "UNKNOWN")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ICE)
		var selected := int(state.get("command_choice", 0))
		for i in range(ORDERS.size()):
			var row := Rect2(menu.position + Vector2(12, 30 + i * 25), Vector2(menu.size.x - 24, 22))
			if i == selected:
				draw_rect(row, Color(0.035, 0.18, 0.25, 0.96))
				draw_rect(row, CYAN, false, 1.0)
			draw_string(ThemeDB.fallback_font, row.position + Vector2(9, 15), ("> " if i == selected else "  ") + ORDERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ICE if i == selected else MUTED)
		draw_string(ThemeDB.fallback_font, menu.position + Vector2(16, 105), "WHEEL SELECT   /   MMB EXECUTE   /   ESC OR RMB CANCEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CYAN)
