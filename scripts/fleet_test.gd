extends Node2D
## Isolated fleet combat range. The completed single-drone tutorial remains
## a separate scene. Deployed platforms retain individual flight and damage state.

enum Menu { NONE, FLEET, COMMAND_TARGET, COMMAND_ACTION }
const DRONE_NAMES: Array[String] = ["R-S1 SPECTER", "R-S2 WARDEN"]
const COMMANDS: Array[String] = ["Hold / cancel return", "Return and dock"]
const MARKERS: Array[Vector2] = [Vector2.ZERO, Vector2(850, -400), Vector2(-900, 700)]
const RANGE_EDGE: int = 5000

@onready var drones: Array[CharacterBody2D] = [$Specter, $Warden]
@onready var carrier: Node2D = $Resolute
@onready var combat: Node2D = $CombatRange
@onready var camera: Camera2D = $Camera2D
@onready var radar: Control = $HUD/TacticalRadar
@onready var flight_audio: Node2D = $FlightAudio
@onready var status: Label = $HUD/Status
@onready var menu_panel: PanelContainer = $HUD/CommandPanel
@onready var menu_label: Label = $HUD/CommandPanel/Margin/CommandLabel
@onready var equipment_panel: PanelContainer = $HUD/EquipmentPanel
@onready var equipment_label: Label = $HUD/EquipmentPanel/Margin/EquipmentLabel

var selected_index: int = 0
var menu: Menu = Menu.NONE
var choice: int = 0
var command_target: int = 0
var notice: String = ""
var disabled_notified: Array[int] = []
var star_positions: PackedVector2Array = PackedVector2Array()
var star_sizes: PackedFloat32Array = PackedFloat32Array()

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

	bind_button("fleet_menu", KEY_TAB, JOY_BUTTON_Y)
	for drone in drones:
		drone.connect("volley_fired", Callable(combat, "spawn_volley"))
		drone.connect("missile_fired", Callable(combat, "spawn_missile"))
		drone.connect("scan_fired", Callable(combat, "spawn_scan"))
	combat.connect("audio_cue", Callable(flight_audio, "on_audio_cue"))
	RenderingServer.set_default_clear_color(Color("080b13"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	for i in range(1800):
		star_positions.append(Vector2(rng.randf_range(-RANGE_EDGE, RANGE_EDGE), rng.randf_range(-RANGE_EDGE, RANGE_EDGE)))
		star_sizes.append(rng.randf_range(0.6, 1.7))
	reset_test()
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

func current_drone() -> CharacterBody2D:
	return drones[selected_index]

func snap_camera() -> void:
	camera.global_position = current_drone().global_position
	camera.reset_smoothing()

func reset_test() -> void:
	menu = Menu.NONE
	selected_index = 0
	disabled_notified.clear()
	for i in range(drones.size()):
		drones[i].call("place_at_dock", carrier.call("berth_position", i))
		drones[i].call("set_pilot_selected", i == selected_index)
	combat.set("specter", current_drone())
	combat.call("set_fleet", drones)
	combat.call("reset_targets", Vector2.ZERO)
	flight_audio.call("reset_exercise")
	notice = "E / A launch. Both deployed drones can take fire."
	snap_camera()

func drone_state(index: int) -> String:
	var drone: CharacterBody2D = drones[index]
	if bool(drone.get("disabled")):
		return "DISABLED"
	var state := str(drone.get("flight_mode"))
	if state == "DOCKED" and float(drone.get("service_remaining")) > 0.0:
		return "SERVICE %.1fs" % float(drone.get("service_remaining"))
	return state

func close_menu() -> void:
	menu = Menu.NONE
	current_drone().call("set_command_menu", false)

func open_menu(next: Menu) -> void:
	menu = next
	choice = selected_index
	current_drone().call("set_command_menu", true)

func select_drone(index: int) -> void:
	var drone: CharacterBody2D = drones[index]
	var state := str(drone.get("flight_mode"))
	if bool(drone.get("disabled")):
		notice = DRONE_NAMES[index] + " is disabled."
		return
	if state == "DOCKED" and not bool(drone.call("can_launch")):
		notice = DRONE_NAMES[index] + " is still servicing."
		return
	close_menu()
	if index != selected_index:
		current_drone().call("set_pilot_selected", false)
		selected_index = index
		drone.call("set_pilot_selected", true)
		combat.set("specter", drone)
		snap_camera()
	if state == "DOCKED":
		drone.call("begin_launch", carrier.call("fleet_launch_route", index))
	elif state != "LAUNCHING":
		drone.call("resume_direct")
	notice = "Control assigned to " + DRONE_NAMES[index]

func issue_command() -> void:
	var drone: CharacterBody2D = drones[command_target]
	if not bool(drone.call("is_deployed")):
		notice = DRONE_NAMES[command_target] + " is not deployed."
		return
	if choice == 0:
		drone.call("hold_position")
		notice = DRONE_NAMES[command_target] + ": station keeping."
	else:
		drone.call("begin_return", carrier.call("fleet_return_route", drone.global_position, command_target))
		notice = DRONE_NAMES[command_target] + ": returning."
	close_menu()

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("reset_range"):
		reset_test()
		return
	if Input.is_action_just_pressed("fleet_menu"):
		if menu == Menu.FLEET:
			close_menu()
		else:
			open_menu(Menu.FLEET)
		return
	if Input.is_action_just_pressed("autonomous_menu"):
		if menu == Menu.COMMAND_TARGET or menu == Menu.COMMAND_ACTION:
			close_menu()
		else:
			open_menu(Menu.COMMAND_TARGET)
		return
	if menu == Menu.NONE:
		if Input.is_action_just_pressed("interact") and bool(current_drone().call("can_launch")):
			select_drone(selected_index)
		return
	# While a fleet menu is open, direct flight remains available but
	# weapon/utility triggers are inhibited.
	if not bool(current_drone().get("command_menu_open")):
		current_drone().call("set_command_menu", true)
	var count := COMMANDS.size() if menu == Menu.COMMAND_ACTION else drones.size()
	if Input.is_action_just_pressed("equipment_previous"):
		choice = posmod(choice - 1, count)
	if Input.is_action_just_pressed("equipment_next"):
		choice = posmod(choice + 1, count)
	if Input.is_action_just_pressed("interact"):
		match menu:
			Menu.FLEET:
				select_drone(choice)
			Menu.COMMAND_TARGET:
				command_target = choice
				menu = Menu.COMMAND_ACTION
				choice = 1
			Menu.COMMAND_ACTION:
				issue_command()

func menu_text() -> String:
	var lines := PackedStringArray()
	if menu == Menu.FLEET or menu == Menu.COMMAND_TARGET:
		lines.append("DIRECT CONTROL" if menu == Menu.FLEET else "AUTONOMOUS COMMAND TARGET")
		lines.append("")
		for i in range(drones.size()):
			var prefix := ">> " if i == choice else "    "
			lines.append(prefix + DRONE_NAMES[i] + "  |  " + drone_state(i))
	else:
		lines.append("COMMAND: " + DRONE_NAMES[command_target])
		lines.append("")
		for i in range(COMMANDS.size()):
			lines.append((">> " if choice == i else "    ") + COMMANDS[i])
	lines.append("")
	lines.append("UP / DOWN or D-PAD: select")
	lines.append("E / A: confirm   TAB / Y or C / X: close")
	return "\n".join(lines)

func _process(delta: float) -> void:
	var drone := current_drone()
	camera.global_position = drone.global_position
	flight_audio.call("update_mix", delta, drone.global_position, bool(combat.call("audio_threat_active")), not bool(combat.call("has_operable_platform")), bool(drone.get("boosting")))
	var heading := Vector2.RIGHT.rotated(drone.global_rotation)
	var tracks: Array[Dictionary] = combat.call("radar_tracks")
	tracks.append({"position": carrier.call("berth_position", selected_index), "kind": "home", "id": -1})
	for i in range(drones.size()):
		if bool(drones[i].get("disabled")) and not disabled_notified.has(i):
			disabled_notified.append(i)
			notice = DRONE_NAMES[i] + " disabled. Select another drone."
		if i != selected_index:
			var kind := "disabled_friendly" if bool(drones[i].get("disabled")) else "friendly"
			tracks.append({"position": drones[i].global_position, "kind": kind, "id": -1})
	if not bool(combat.call("has_operable_platform")):
		notice = "Fleet disabled. T / Back resets the exercise."
	var lock_id: int = -1
	if bool(drone.call("is_deployed")):
		lock_id = int(combat.call("lock_target_id", drone.global_position, heading))
	radar.call("update_picture", drone.global_position, heading, MARKERS, tracks, lock_id)
	var lines := PackedStringArray(["FLEET COMBAT TEST  |  " + DRONE_NAMES[selected_index]])
	lines.append("%s | SPEED %.0f u/s" % [drone_state(selected_index), drone.velocity.length()])
	lines.append("SHIELD %.0f%% / HULL %.0f%% / BOOST %.0f%%" % [float(drone.call("shield_percent")), float(drone.call("hull_percent")), float(drone.get("boost_reserve")) * 100.0])
	lines.append("A: " + str(drone.call("slot_status", 0)))
	lines.append("B: " + str(drone.call("slot_status", 1)))
	lines.append("U: " + str(drone.call("slot_status", 2)))
	lines.append("MISSILE LOCK" if lock_id >= 0 else "NO MISSILE LOCK")
	lines.append("")
	for i in range(drones.size()):
		var prefix := "> " if i == selected_index else "   "
		var platform: CharacterBody2D = drones[i]
		lines.append(prefix + DRONE_NAMES[i] + " | " + drone_state(i) + " | S %.0f%% H %.0f%%" % [float(platform.call("shield_percent")), float(platform.call("hull_percent"))])
	lines.append("HOSTILES %d | TARGETS %d / 4 | CONTACTS %d / 3" % [int(combat.call("remaining_hostiles")), int(combat.call("remaining_targets")), int(combat.call("scanned_contacts"))])
	lines.append("R: RESOLUTE / F: FRIENDLY / X: DISABLED")
	lines.append(notice)
	lines.append("")
	lines.append("TAB / Y: FLEET    C / X: AUTO COMMAND")
	lines.append("E / A: CONFIRM OR LAUNCH    T / BACK: RESET")
	lines.append("WASD / MOUSE / SHIFT / LMB / RMB / F / Q")
	status.text = "\n".join(lines)
	menu_panel.visible = menu != Menu.NONE
	if menu_panel.visible:
		menu_label.text = menu_text()
	equipment_panel.visible = menu == Menu.NONE and bool(drone.get("equipment_open"))
	if equipment_panel.visible:
		equipment_label.text = str(drone.call("equipment_menu_text"))

func _draw() -> void:
	for i in range(star_positions.size()):
		draw_circle(star_positions[i], star_sizes[i], Color(0.54, 0.65, 0.85, 0.5), true)
	for i in range(MARKERS.size()):
		var center := MARKERS[i]
		draw_arc(center, 65.0, 0.0, TAU, 64, Color("7550a3"), 1.5, true)
		draw_line(center - Vector2(9, 0), center + Vector2(9, 0), Color("7550a3"), 1.0, true)
		draw_line(center - Vector2(0, 9), center + Vector2(0, 9), Color("7550a3"), 1.0, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(-38, -82), "TEST %02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c5a4f1"))
	draw_rect(Rect2(Vector2(-RANGE_EDGE, -RANGE_EDGE), Vector2(RANGE_EDGE * 2, RANGE_EDGE * 2)), Color("353342"), false, 3.0)
