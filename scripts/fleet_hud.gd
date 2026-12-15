extends Control
## Integrated fleet instruments. The viewport remains the dominant surface.

const CYAN: Color = Color("42d5ef")
const ICE: Color = Color("c8f5ff")
const BLUE: Color = Color("438cff")
const VIOLET: Color = Color("a66bff")
const AMBER: Color = Color("ffb45c")
const RED: Color = Color("ff625f")
const MUTED: Color = Color("82a7b8")
const TRACK: Color = Color(0.12, 0.23, 0.31, 0.72)
const ORDERS: Array[String] = ["RETURN TO RESOLUTE", "HOLD POSITION"]
const HUD_X: float = 20.0
const HUD_Y: float = 18.0
const HUD_WIDTH: float = 320.0
const ROW_START: float = 55.0
const ROW_HEIGHT: float = 22.0

var state: Dictionary = {}

func update_state(next_state: Dictionary) -> void:
	state = next_state.duplicate()
	queue_redraw()

func draw_text_shadow(value: String, draw_origin: Vector2, font_size: int, color: Color, width: float = -1.0, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, draw_origin + Vector2(1, 1), value, alignment, width, font_size, Color(0.0, 0.008, 0.018, 0.92))
	draw_string(ThemeDB.fallback_font, draw_origin, value, alignment, width, font_size, color)

func draw_rule(y: float, accent: Color = CYAN) -> void:
	draw_line(Vector2(HUD_X, y), Vector2(HUD_X + HUD_WIDTH, y), Color(accent.r, accent.g, accent.b, 0.30), 1.0, true)
	draw_line(Vector2(HUD_X, y), Vector2(HUD_X, y + 8.0), accent, 1.8, true)
	draw_line(Vector2(HUD_X + HUD_WIDTH, y), Vector2(HUD_X + HUD_WIDTH - 12.0, y), Color(accent.r, accent.g, accent.b, 0.55), 1.2, true)

func draw_bar(rect: Rect2, value: float, color: Color) -> void:
	var start := rect.position
	var finish := rect.position + Vector2(rect.size.x, 0.0)
	draw_line(start, finish, TRACK, rect.size.y, true)
	var fill_width := rect.size.x * clampf(value, 0.0, 1.0)
	if fill_width > 0.0:
		draw_line(start, start + Vector2(fill_width, 0.0), color, rect.size.y, true)
	draw_line(start + Vector2(0.0, -2.0), start + Vector2(0.0, 2.0), Color(0.65, 0.86, 0.94, 0.45), 1.0, true)
	draw_line(finish + Vector2(0.0, -2.0), finish + Vector2(0.0, 2.0), Color(0.65, 0.86, 0.94, 0.45), 1.0, true)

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
	# Fixed screen-space gauges follow the pilot's position, never its heading.
	draw_segmented_gauge(center, 64.0, deg_to_rad(230.0), deg_to_rad(80.0), boost, BLUE)
	draw_segmented_gauge(center, 64.0, deg_to_rad(320.0), deg_to_rad(80.0), shield, CYAN)
	draw_segmented_gauge(center, 64.0, deg_to_rad(50.0), deg_to_rad(80.0), hull, BLUE)
	draw_segmented_gauge(center, 64.0, deg_to_rad(140.0), deg_to_rad(80.0), heat, heat_color)
	draw_text_shadow("BST %03.0f" % (boost * 100.0), center + Vector2(-28, -83), 8, BLUE, 56.0, HORIZONTAL_ALIGNMENT_CENTER)
	draw_text_shadow("SHD %03.0f" % (shield * 100.0), center + Vector2(73, 4), 8, CYAN, 54.0)
	draw_text_shadow("HULL %03.0f" % (hull * 100.0), center + Vector2(-28, 99), 8, BLUE, 56.0, HORIZONTAL_ALIGNMENT_CENTER)
	draw_text_shadow("HEAT %02.0f" % (heat * 100.0), center + Vector2(-128, 4), 8, heat_color, 54.0, HORIZONTAL_ALIGNMENT_RIGHT)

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

func draw_equipment_item(draw_origin: Vector2, slot: String, value: String, accent: Color) -> void:
	draw_text_shadow(slot, draw_origin, 9, accent)
	draw_text_shadow(value, draw_origin + Vector2(13, 0), 9, ICE, 88.0)

func _draw() -> void:
	if state.is_empty():
		return
	draw_pilot_instruments()
	var roster: Array = state.get("fleet_roster", [])
	var deployed_count := int(state.get("deployed_count", 0))
	var row_count := roster.size()
	var notice := str(state.get("notice", ""))
	var interaction := str(state.get("pilot_interaction", ""))
	draw_rule(HUD_Y, CYAN)
	draw_text_shadow("FLEET %02d/%02d" % [deployed_count, row_count], Vector2(HUD_X + 8, HUD_Y + 20), 10, ICE)
	draw_text_shadow("SPD %03.0f" % float(state.get("pilot_speed", 0.0)), Vector2(HUD_X + 112, HUD_Y + 20), 9, CYAN)
	var counters := "T%02d  O%02d  C%02d" % [int(state.get("hostiles", 0)), int(state.get("targets", 0)), int(state.get("contacts", 0))]
	draw_text_shadow(counters, Vector2(HUD_X + 194, HUD_Y + 20), 9, MUTED)
	draw_line(Vector2(HUD_X + 4, HUD_Y + 29), Vector2(HUD_X + HUD_WIDTH - 4, HUD_Y + 29), Color(0.25, 0.55, 0.66, 0.25), 1.0, true)

	for i in range(row_count):
		var item: Dictionary = roster[i]
		var y := ROW_START + float(i) * ROW_HEIGHT
		var role := str(item.get("role", "ST"))
		var status := compact_state(str(item.get("state", "UNKNOWN")))
		var is_pilot := role == "P"
		var is_wingman := role == "W"
		var role_color := CYAN if is_pilot else (BLUE if is_wingman else (VIOLET if role == "AI" else MUTED))
		draw_line(Vector2(HUD_X + 4, y - 2), Vector2(HUD_X + 4, y + 14), role_color, 2.0, true)
		draw_text_shadow(role, Vector2(HUD_X + 11, y + 11), 8, role_color)
		draw_text_shadow(str(item.get("name", "UNKNOWN")), Vector2(HUD_X + 31, y + 11), 9, ICE, 100.0)
		var state_color := RED if status == "DISABLED" else (MUTED if status == "DOCKED" or status == "SERVICE" else CYAN)
		draw_text_shadow(status, Vector2(HUD_X + 139, y + 11), 8, state_color, 54.0)
		draw_text_shadow("S", Vector2(HUD_X + 198, y + 11), 8, MUTED)
		draw_bar(Rect2(HUD_X + 209, y + 7, 38, 3), float(item.get("shield", 0.0)) / 100.0, CYAN)
		draw_text_shadow("H", Vector2(HUD_X + 253, y + 11), 8, MUTED)
		draw_bar(Rect2(HUD_X + 264, y + 7, 46, 3), float(item.get("hull", 0.0)) / 100.0, BLUE)
		if i < row_count - 1:
			draw_line(Vector2(HUD_X + 10, y + 16), Vector2(HUD_X + HUD_WIDTH - 5, y + 16), Color(0.28, 0.52, 0.62, 0.15), 1.0, true)

	var chips_y := ROW_START + float(row_count) * ROW_HEIGHT + 4.0
	draw_rule(chips_y + 2.0, Color(0.18, 0.55, 0.68, 0.48))
	draw_equipment_item(Vector2(HUD_X + 8, chips_y + 17), "A", str(state.get("pilot_a", "")), CYAN)
	draw_equipment_item(Vector2(HUD_X + 112, chips_y + 17), "B", str(state.get("pilot_b", "")), BLUE)
	draw_equipment_item(Vector2(HUD_X + 218, chips_y + 17), "U", str(state.get("pilot_u", "")), VIOLET)

	var prompt_y := chips_y + 39.0
	if not interaction.is_empty():
		draw_text_shadow(interaction, Vector2(HUD_X + 8, prompt_y), 9, CYAN, HUD_WIDTH - 16.0)
	if not notice.is_empty():
		draw_text_shadow(notice, Vector2(HUD_X + 8, prompt_y + (16.0 if not interaction.is_empty() else 0.0)), 9, AMBER, HUD_WIDTH - 16.0)

	if bool(state.get("command_open", false)):
		var menu_y := prompt_y + (20.0 if not interaction.is_empty() or not notice.is_empty() else 4.0)
		draw_rule(menu_y, CYAN)
		draw_text_shadow("WINGMAN ORDERS / " + str(state.get("command_target_name", "UNKNOWN")), Vector2(HUD_X + 8, menu_y + 17.0), 9, ICE, HUD_WIDTH - 16.0)
		var selected := int(state.get("command_choice", 0))
		for i in range(ORDERS.size()):
			var y := menu_y + 38.0 + float(i) * 21.0
			if i == selected:
				draw_line(Vector2(HUD_X + 6, y - 9.0), Vector2(HUD_X + 6, y + 5.0), CYAN, 2.0, true)
				draw_line(Vector2(HUD_X + 14, y + 7.0), Vector2(HUD_X + 160, y + 7.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.45), 1.0, true)
			draw_text_shadow(ORDERS[i], Vector2(HUD_X + 16, y), 9, ICE if i == selected else MUTED)
		draw_text_shadow("WHEEL SELECT  /  MMB EXECUTE  /  ESC OR RMB CANCEL", Vector2(HUD_X + 8, menu_y + 82.0), 8, CYAN, HUD_WIDTH - 16.0)
