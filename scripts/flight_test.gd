extends Node2D
## Disposable test range; input action names carry forward into the game.

@onready var specter: CharacterBody2D = $Specter
@onready var status: Label = $HUD/Status
@onready var combat: Node2D = $CombatRange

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

	if not InputMap.has_action("fire_primary"):
		InputMap.add_action("fire_primary", 0.2)
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire_primary", mouse)
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_RIGHT
		trigger.axis_value = 1.0
		InputMap.action_add_event("fire_primary", trigger)
	if not InputMap.has_action("reset_range"):
		InputMap.add_action("reset_range")
		var reset_key := InputEventKey.new()
		reset_key.physical_keycode = KEY_T
		InputMap.action_add_event("reset_range", reset_key)
		var reset_button := InputEventJoypadButton.new()
		reset_button.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event("reset_range", reset_button)

	specter.connect("volley_fired", Callable(combat, "spawn_volley"))
	combat.call("reset_targets", specter.global_position)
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
	if Input.is_action_just_pressed("reset_range"):
		combat.call("reset_targets", specter.global_position)
	var mode := "BOOST" if specter.get("boosting") else "CRUISE"
	var weapon_status := "COOLING LOCKOUT" if specter.get("cannons_overheated") else "READY"
	var remaining := int(combat.call("remaining_targets"))
	var exercise := "RANGE CLEAR - RESET TO REPEAT" if remaining == 0 else "%d / 4 TARGETS REMAIN" % remaining
	status.text = "R-S1 SPECTER  |  FLIGHT TEST 001 - LIVE FIRE\n%s  /  SPEED %04.0f px/s\nPOS  %+.0f / %+.0f\nA: TWIN ENERGY CANNONS  |  HEAT %02.0f%%  |  %s\n%s\n\nWASD + MOUSE / SHIFT BOOST / LMB FIRE / T RESET\nGAMEPAD: L-STICK / R-STICK / RB / RT / BACK RESET" % [mode, specter.velocity.length(), specter.position.x, specter.position.y, float(specter.get("cannon_heat")) * 100.0, weapon_status, exercise]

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
