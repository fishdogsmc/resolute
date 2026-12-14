extends "res://scripts/tactical_radar.gd"
## Friendly drone tracks are distinct from navigation and scan contacts.

func draw_symbol(point: Vector2, kind: String, locked: bool = false) -> void:
	if kind == "friendly":
		draw_rect(Rect2(point - Vector2(4, 4), Vector2(8, 8)), Color("7be4b3"), false, 1.6)
		draw_string(ThemeDB.fallback_font, point + Vector2(7, -5), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("7be4b3"))
	elif kind == "disabled_friendly":
		draw_line(point - Vector2(4, 4), point + Vector2(4, 4), Color("ff956c"), 1.8, true)
		draw_line(point + Vector2(-4, 4), point + Vector2(4, -4), Color("ff956c"), 1.8, true)
	else:
		super.draw_symbol(point, kind, locked)
