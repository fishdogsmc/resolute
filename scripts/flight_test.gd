extends Node2D
## Disposable test range; input action names carry forward into the game.

@onready var specter: CharacterBody2D = $Specter
@onready var status: Label = $HUD/Status

var star_positions: PackedVector2Array = PackedVector2Array()
var star_sizes: PackedFloat32Array = PackedFloat32Array()
const RANGE_EDGE: int = 5000
const MARKERS: Array[Vector2] = [Vector2(0, 0), Vector2(850, -400), Vector2(1600, 450), Vector2(-900, 700)]

func _ready() -> void:
	# Prototype bindings are installed only when missing; the project Input Map
	# can later override them without changing the flight controller.
	bind_axis("move_left", KEY_A, JOY_AXIS_LEFT_X, -1.0)
	bind_axis("move_right", KEY_D, JOY_AXIS_LEFT_X, 1.0)
	bind_axis("move_up", KEY_W, JOY_AXIS_LEFT_Y, -1.0)
	bind_axis("move_down", KEY_S, JOY_AXIS_LEFT_Y, 1.0)
	bind_axis("aim_left", KEY_NONE, JOY_AXIS_RIGHT_X, -1.0)
	bind_axis("aim_right", KEY_NONE, JOY_AXIS_RIGHT_X, 1.0)
	bind_axis("aim_up", KEY_NONE, JOY_AXIS_RIGHT_Y, -1.0)
	bind_axis("aim_down", KEY_NONE, JOY_AXIS_RIGHT_Y, 1.0)
	if not InputMap.has_action("boost"):
		InputMap.add_action("boost")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("boost", key)
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_RIGHT_SHOULDER
		InputMap.action_add_event("boost", button)

	RenderingServer.set_default_clear_color(Color("080b13"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	for i in range(1800):
		star_positions.append(Vector2(rng.randf_range(-RANGE_EDGE, RANGE_EDGE), rng.randf_range(-RANGE_EDGE, RANGE_EDGE)))
		star_sizes.append(rng.randf_range(0.6, 1.7))
	queue_redraw()

func bind_axis(action: StringName, key_code: Key, axis: JoyAxis, direction: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	if key_code != KEY_NONE:
		var key := InputEventKey.new()
		key.physical_keycode = key_code
		InputMap.action_add_event(action, key)
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = direction
	InputMap.action_add_event(action, motion)

func _process(_delta: float) -> void:
	var mode := "BOOST" if specter.get("boosting") else "CRUISE"
	status.text = "R-S1 SPECTER  |  FLIGHT TEST 001\n%s  /  SPEED %04.0f px/s\nPOS  %+.0f / %+.0f\n\nWASD + MOUSE  /  SHIFT BOOST\nGAMEPAD: L-STICK / R-STICK / RB" % [mode, specter.velocity.length(), specter.position.x, specter.position.y]

func _draw() -> void:
	for i in range(star_positions.size()):
		draw_circle(star_positions[i], star_sizes[i], Color(0.54, 0.65, 0.85, 0.5), true)
	for i in range(MARKERS.size()):
		var center := MARKERS[i]
		var color := Color("7550a3")
		draw_arc(center, 65.0, 0.0, TAU, 64, color, 1.5, true)
		draw_arc(center, 85.0, 0.0, TAU, 64, Color(0.45, 0.25, 0.65, 0.3), 1.0, true)
		draw_line(center + Vector2(-9, 0), center + Vector2(9, 0), color, 1.0, true)
		draw_line(center + Vector2(0, -9), center + Vector2(0, 9), color, 1.0, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(-38, -94), "TEST %02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c5a4f1"))
	draw_rect(Rect2(Vector2(-RANGE_EDGE, -RANGE_EDGE), Vector2(RANGE_EDGE * 2, RANGE_EDGE * 2)), Color("353342"), false, 3.0)
