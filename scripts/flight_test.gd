extends Node2D
## Disposable test range; input action names carry forward into the game.

@onready var specter: CharacterBody2D = $Specter
@onready var status: Label = $HUD/Status
@onready var combat: Node2D = $CombatRange
@onready var radar: Control = $HUD/TacticalRadar
@onready var flight_audio: Node2D = $FlightAudio
@onready var carrier: Node2D = $Resolute
@onready var command_panel: PanelContainer = $HUD/CommandPanel
@onready var command_label: Label = $HUD/CommandPanel/Margin/CommandLabel
@onready var equipment_panel: PanelContainer = $HUD/EquipmentPanel
@onready var equipment_label: Label = $HUD/EquipmentPanel/Margin/EquipmentLabel

var star_positions: PackedVector2Array = PackedVector2Array()
var star_sizes: PackedFloat32Array = PackedFloat32Array()
const COMMANDS: Array[String] = ["Hold position", "Return and dock", "Resume direct control"]
var command_index: int = 0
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
	if not InputMap.has_action("fire_secondary"):
		InputMap.add_action("fire_secondary", 0.2)
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("fire_secondary", mouse)
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value = 1.0
		InputMap.action_add_event("fire_secondary", trigger)
	bind_button("autonomous_menu", KEY_C, JOY_BUTTON_X)
	bind_button("interact", KEY_E, JOY_BUTTON_A)
	bind_button("activate_utility", KEY_F, JOY_BUTTON_B)
	bind_button("equipment_menu", KEY_Q, JOY_BUTTON_LEFT_SHOULDER)
	bind_button("equipment_previous", KEY_UP, JOY_BUTTON_DPAD_UP)
	bind_button("equipment_next", KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	if not InputMap.has_action("reset_range"):
		InputMap.add_action("reset_range")
		var reset_key := InputEventKey.new()
		reset_key.physical_keycode = KEY_T
		InputMap.action_add_event("reset_range", reset_key)
		var reset_button := InputEventJoypadButton.new()
		reset_button.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event("reset_range", reset_button)

	specter.connect("volley_fired", Callable(combat, "spawn_volley"))
	specter.connect("missile_fired", Callable(combat, "spawn_missile"))
	specter.connect("scan_fired", Callable(combat, "spawn_scan"))
	combat.connect("audio_cue", Callable(flight_audio, "on_audio_cue"))
	combat.call("reset_targets", Vector2.ZERO)
	specter.call("place_at_dock", carrier.call("dock_position"))
	var camera: Camera2D = $Specter/Camera2D
	camera.reset_smoothing()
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

func bind_button(action: StringName, key_code: Key, button_index: JoyButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var key := InputEventKey.new()
	key.physical_keycode = key_code
	InputMap.action_add_event(action, key)
	var button := InputEventJoypadButton.new()
	button.button_index = button_index
	InputMap.action_add_event(action, button)

func _physics_process(_delta: float) -> void:
	var mode: String = str(specter.get("flight_mode"))
	if bool(specter.get("disabled")) or mode == "LAUNCHING":
		return
	if mode == "DOCKED":
		if Input.is_action_just_pressed("interact"):
			specter.call("begin_launch", carrier.call("launch_route"))
		return
	if Input.is_action_just_pressed("autonomous_menu"):
		var menu_open := not bool(specter.get("command_menu_open"))
		specter.call("set_command_menu", menu_open)
		if menu_open:
			command_index = 1 if mode == "ACTIVE" or mode == "HOLDING" else 0
		return
	if not bool(specter.get("command_menu_open")):
		return
	if Input.is_action_just_pressed("equipment_previous"):
		command_index = posmod(command_index - 1, COMMANDS.size())
	if Input.is_action_just_pressed("equipment_next"):
		command_index = posmod(command_index + 1, COMMANDS.size())
	if Input.is_action_just_pressed("interact"):
		match command_index:
			0:
				specter.call("hold_position")
			1:
				specter.call("begin_return", carrier.call("recovery_route", specter.global_position))
			2:
				specter.call("resume_direct")

func command_text() -> String:
	var lines := PackedStringArray(["AUTONOMOUS FLIGHT", ""])
	for i in range(COMMANDS.size()):
		lines.append((">> " if i == command_index else "    ") + COMMANDS[i])
	lines.append("")
	lines.append("UP / DOWN or D-PAD: select")
	lines.append("E / A button: execute     C / X: close")
	return "\n".join(lines)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("reset_range"):
		combat.call("reset_targets", Vector2.ZERO)
		specter.call("place_at_dock", carrier.call("dock_position"))
		var camera: Camera2D = $Specter/Camera2D
		camera.reset_smoothing()
		flight_audio.call("reset_exercise")
	flight_audio.call("update_mix", delta, specter.global_position, bool(combat.call("audio_threat_active")), bool(specter.get("disabled")), bool(specter.get("boosting")))
	var mode := "BOOST" if specter.get("boosting") else ("BOOST LOCKOUT" if specter.get("boost_lockout") else "CRUISE")
	var flight_mode: String = str(specter.get("flight_mode"))
	if flight_mode != "ACTIVE":
		mode = flight_mode
	var service_remaining := float(specter.get("service_remaining"))
	var recovery_text := "HOME %.0f u | C / X COMMAND" % specter.global_position.distance_to(carrier.call("dock_position"))
	if flight_mode == "DOCKED":
		recovery_text = "SERVICING %.1fs" % service_remaining if service_remaining > 0.0 else "READY TO LAUNCH - E / A"
	elif flight_mode == "HOLDING":
		recovery_text = "STATION KEEPING - C / X COMMAND"
	elif flight_mode == "LAUNCHING":
		recovery_text = "AUTOMATED DEPARTURE"
	elif flight_mode == "RETURNING" or flight_mode == "DOCKING":
		recovery_text = "AUTO RECOVERY | C / X TO HOLD OR RESUME"
	var hostile_count := int(combat.call("remaining_hostiles"))
	var threat := "%d HOSTILE" % hostile_count if hostile_count > 0 else "THREAT CLEAR"
	var remaining := int(combat.call("remaining_targets"))
	var exercise := "RANGE CLEAR - RESET TO REPEAT" if remaining == 0 else "%d / 4 TARGETS REMAIN" % remaining
	if bool(specter.get("disabled")):
		mode = "DISABLED"
		exercise = "HULL LOST - T / BACK RESET"
	var heading := Vector2.RIGHT.rotated(specter.global_rotation)
	var lock_id := int(combat.call("lock_target_id", specter.global_position, heading))
	if not bool(specter.call("is_deployed")):
		lock_id = -1
	var tracks: Array[Dictionary] = combat.call("radar_tracks")
	tracks.append({"position": carrier.call("dock_position"), "kind": "home", "id": -1})
	radar.call("update_picture", specter.global_position, heading, MARKERS, tracks, lock_id)
	var lock_text := "MISSILE LOCK" if lock_id >= 0 else "NO MISSILE LOCK"
	var scanned := int(combat.call("scanned_contacts"))
	status.text = "R-S1 SPECTER  |  FLIGHT TEST 001 - RECOVERY\n%s  /  SPEED %04.0f px/s  |  %s\nSHIELD %03.0f%%  /  HULL %03.0f%%  /  BOOST %03.0f%%\nPOS  %+.0f / %+.0f\nA: %s\nB: %s\nU: %s\n%s  |  %s  |  CONTACTS %d / 3\n%s\n\nWASD + MOUSE / SHIFT BOOST / LMB A / RMB B\nF UTILITY / Q EQUIPMENT / C COMMAND / E INTERACT / T RESET\nGAMEPAD: L-STICK / R-STICK / RB / RT / LT / B / LB / X / A / BACK" % [mode, specter.velocity.length(), threat, float(specter.call("shield_percent")), float(specter.call("hull_percent")), float(specter.get("boost_reserve")) * 100.0, specter.position.x, specter.position.y, str(specter.call("slot_status", 0)), str(specter.call("slot_status", 1)), str(specter.call("slot_status", 2)), lock_text, exercise, scanned, recovery_text]
	equipment_panel.visible = bool(specter.get("equipment_open"))
	if equipment_panel.visible:
		equipment_label.text = str(specter.call("equipment_menu_text"))
	command_panel.visible = bool(specter.get("command_menu_open"))
	if command_panel.visible:
		command_label.text = command_text()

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
