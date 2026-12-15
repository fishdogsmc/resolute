extends Node2D
## Isolated fleet combat range. The completed single-drone tutorial remains
## a separate scene. Deployed platforms retain individual flight and damage state.

const DRONE_NAMES: Array[String] = ["R-S1 SPECTER", "R-S2 WARDEN"]
const DIRECT_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const WINGMAN_ORDERS: Array[String] = ["RETURN TO RESOLUTE", "HOLD POSITION"]
const MARKERS: Array[Vector2] = [Vector2.ZERO, Vector2(850, -400), Vector2(-900, 700)]
const RANGE_EDGE: int = 5000

@export_range(0.60, 1.0, 0.01) var flight_camera_zoom: float = 0.78
@export_range(0.0, 0.5, 0.01) var camera_lookahead_seconds: float = 0.18
@export_range(0.0, 300.0, 5.0) var camera_lookahead_limit: float = 160.0

@onready var drones: Array[CharacterBody2D] = [$Specter, $Warden]
@onready var carrier: Node2D = $Resolute
@onready var salvage_hulk: Node2D = $SalvageHulk
@onready var combat: Node2D = $CombatRange
@onready var camera: Camera2D = $Camera2D
@onready var radar: Control = $HUD/TacticalRadar
@onready var flight_audio: Node2D = $FlightAudio
@onready var fleet_hud: Control = $HUD/FleetHUD
@onready var equipment_panel: PanelContainer = $HUD/EquipmentPanel
@onready var equipment_label: Label = $HUD/EquipmentPanel/Margin/EquipmentLabel

var selected_index: int = 0
var command_menu_open: bool = false
var command_menu_target: int = -1
var command_choice: int = 0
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
	bind_button("fleet_hold", KEY_H, JOY_BUTTON_DPAD_LEFT)
	bind_button("fleet_return", KEY_R, JOY_BUTTON_DPAD_RIGHT)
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

	remove_key_binding("fleet_cycle", KEY_TAB)
	bind_joy_button("fleet_cycle", JOY_BUTTON_Y)
	if InputMap.has_action("fleet_command_target"):
		InputMap.erase_action("fleet_command_target")
	for i in range(mini(drones.size(), DIRECT_KEYS.size())):
		bind_key("fleet_direct_%d" % i, DIRECT_KEYS[i])
	for drone in drones:
		drone.connect("volley_fired", Callable(combat, "spawn_volley"))
		drone.connect("missile_fired", Callable(combat, "spawn_missile"))
		drone.connect("scan_fired", Callable(combat, "spawn_scan"))
	combat.connect("audio_cue", Callable(flight_audio, "on_audio_cue"))
	camera.zoom = Vector2.ONE * flight_camera_zoom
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
	if key_code != KEY_NONE:
		var key := InputEventKey.new()
		key.physical_keycode = key_code
		InputMap.action_add_event(action, key)
	var button := InputEventJoypadButton.new()
	button.button_index = button_index
	InputMap.action_add_event(action, button)

func bind_joy_button(action: StringName, button_index: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == button_index:
			return
	var button := InputEventJoypadButton.new()
	button.button_index = button_index
	InputMap.action_add_event(action, button)

func remove_key_binding(action: StringName, key_code: Key) -> void:
	if not InputMap.has_action(action):
		return
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.physical_keycode == key_code:
			InputMap.action_erase_event(action, existing)

func bind_key(action: StringName, key_code: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var key := InputEventKey.new()
	key.physical_keycode = key_code
	InputMap.action_add_event(action, key)

func drone_name(index: int) -> String:
	if index >= 0 and index < DRONE_NAMES.size():
		return DRONE_NAMES[index]
	return "R-S%d %s" % [index + 1, str(drones[index].name).to_upper()]

func current_drone() -> CharacterBody2D:
	return drones[selected_index]

func camera_target_position(drone: CharacterBody2D) -> Vector2:
	var look_ahead := (drone.velocity * camera_lookahead_seconds).limit_length(camera_lookahead_limit)
	return drone.global_position + look_ahead

func snap_camera() -> void:
	camera.global_position = camera_target_position(current_drone())
	camera.reset_smoothing()

func reset_test() -> void:
	selected_index = 0
	command_menu_open = false
	command_menu_target = -1
	command_choice = 0
	disabled_notified.clear()
	for i in range(drones.size()):
		drones[i].call("place_at_dock", carrier.call("berth_position", i))
		drones[i].call("set_pilot_selected", i == selected_index)
	combat.set("specter", current_drone())
	combat.call("set_fleet", drones)
	combat.call("reset_targets", Vector2.ZERO)
	flight_audio.call("reset_exercise")
	notice = "E / A: contextual return / dock / launch. 1 / 2: direct select."
	snap_camera()

func drone_state(index: int) -> String:
	var drone: CharacterBody2D = drones[index]
	if bool(drone.get("disabled")):
		return "DISABLED"
	var state := str(drone.get("flight_mode"))
	if state == "DOCKED" and float(drone.get("service_remaining")) > 0.0:
		return "SERVICE %.1fs" % float(drone.get("service_remaining"))
	return state

func selectable(index: int, allow_launch: bool) -> bool:
	var drone: CharacterBody2D = drones[index]
	if bool(drone.get("disabled")):
		return false
	if str(drone.get("flight_mode")) == "DOCKED":
		return allow_launch and bool(drone.call("can_launch"))
	return true

func select_drone(index: int) -> void:
	if command_menu_open:
		close_command_menu()
	if not selectable(index, true):
		notice = drone_name(index) + " unavailable: " + drone_state(index)
		return
	var drone: CharacterBody2D = drones[index]
	var state := str(drone.get("flight_mode"))
	if index != selected_index:
		current_drone().call("set_pilot_selected", false)
		selected_index = index
		drone.call("set_pilot_selected", true)
		combat.set("specter", drone)
		snap_camera()
	if state == "DOCKED":
		drone.call("begin_launch", carrier.call("fleet_launch_route", index))
	elif state != "LAUNCHING" and state != "ACTIVE":
		drone.call("resume_direct")
	notice = "Control: " + drone_name(index)

func cycle_direct(direction: int, allow_launch: bool) -> void:
	# Wheel switches only among platforms already out of the bay. Explicit
	# keys and controller cycle can select and launch a ready docked drone.
	for step in range(1, drones.size()):
		var index := posmod(selected_index + direction * step, drones.size())
		if selectable(index, allow_launch):
			select_drone(index)
			return
	# Explicit fleet cycling can resume the current platform when no other
	# platform is selectable. Plain wheel scrolling remains switch-only.
	var state := str(current_drone().get("flight_mode"))
	if allow_launch and bool(current_drone().call("is_deployed")) and state != "ACTIVE":
		select_drone(selected_index)
		return
	notice = "No other selectable drone."

func wingman_index() -> int:
	for i in range(drones.size()):
		if i != selected_index and bool(drones[i].call("is_deployed")):
			return i
	return -1

func issue_wingman_command(return_to_bay: bool) -> void:
	var target_index := wingman_index()
	if target_index < 0:
		notice = "NO DEPLOYED WINGMAN"
		return
	var wingman: CharacterBody2D = drones[target_index]
	if return_to_bay:
		wingman.call("begin_return", carrier.call("fleet_return_route", wingman.global_position, target_index))
		notice = drone_name(target_index) + " RETURNING"
	else:
		wingman.call("hold_position")
		notice = drone_name(target_index) + " HOLDING"

func open_command_menu() -> void:
	var target_index := wingman_index()
	if target_index < 0:
		notice = "NO DEPLOYED WINGMAN"
		return
	command_menu_target = target_index
	command_choice = 0
	command_menu_open = true
	current_drone().call("set_command_menu", true)
	notice = ""

func close_command_menu() -> void:
	if not command_menu_open:
		return
	command_menu_open = false
	command_menu_target = -1
	current_drone().call("set_command_menu", false)

func cycle_command_choice(direction: int) -> void:
	command_choice = posmod(command_choice + direction, WINGMAN_ORDERS.size())

func execute_command_menu() -> void:
	var target_index := command_menu_target
	if target_index < 0 or target_index >= drones.size():
		close_command_menu()
		notice = "WINGMAN UNAVAILABLE"
		return
	var wingman: CharacterBody2D = drones[target_index]
	if not bool(wingman.call("is_deployed")):
		close_command_menu()
		notice = "WINGMAN NO LONGER DEPLOYED"
		return
	if command_choice == 0:
		wingman.call("begin_return", carrier.call("fleet_return_route", wingman.global_position, target_index))
		notice = drone_name(target_index) + " RETURNING"
	else:
		wingman.call("hold_position")
		notice = drone_name(target_index) + " HOLDING"
	close_command_menu()

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE and command_menu_open:
		close_command_menu()
		notice = "ORDERS CANCELLED"
		get_viewport().set_input_as_handled()
		return

	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed:
		return
	if mouse.button_index == MOUSE_BUTTON_MIDDLE:
		if command_menu_open:
			execute_command_menu()
		else:
			open_command_menu()
		get_viewport().set_input_as_handled()
		return
	if mouse.button_index == MOUSE_BUTTON_RIGHT and command_menu_open:
		close_command_menu()
		notice = "ORDERS CANCELLED"
		get_viewport().set_input_as_handled()
		return

	var direction := 0
	if mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = -1
	elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = 1
	if direction == 0:
		return
	if command_menu_open:
		cycle_command_choice(direction)
	elif bool(current_drone().get("equipment_open")):
		current_drone().call("scroll_equipment", direction)
	else:
		cycle_direct(direction, false)
	get_viewport().set_input_as_handled()

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("reset_range"):
		close_command_menu()
		reset_test()
		return
	for i in range(mini(drones.size(), DIRECT_KEYS.size())):
		if Input.is_action_just_pressed("fleet_direct_%d" % i):
			if command_menu_open:
				close_command_menu()
			select_drone(i)
			return
	if Input.is_action_just_pressed("fleet_cycle"):
		if command_menu_open:
			close_command_menu()
		cycle_direct(1, true)
		return
	if Input.is_action_just_pressed("fleet_return"):
		if command_menu_open:
			close_command_menu()
		issue_wingman_command(true)
		return
	if Input.is_action_just_pressed("fleet_hold"):
		if command_menu_open:
			close_command_menu()
		issue_wingman_command(false)
		return
	if command_menu_open:
		return
	if Input.is_action_just_pressed("interact"):
		interact_with_context()

func pilot_interaction_prompt() -> String:
	var drone := current_drone()
	if bool(drone.get("disabled")):
		return "PILOT DISABLED"
	var mode := str(drone.get("flight_mode"))
	if mode == "DOCKED":
		if float(drone.get("service_remaining")) > 0.0:
			return "RESOLUTE / REFIT IN PROGRESS"
		return "E / A   LAUNCH FROM RESOLUTE"
	if mode == "RETURNING" or mode == "DOCKING":
		return "E / A   CANCEL RETURN"
	if mode == "LAUNCHING":
		return "LAUNCH IN PROGRESS"
	if bool(drone.call("is_deployed")):
		return "E / A   RETURN TO RESOLUTE"
	return ""

func interact_with_context() -> void:
	# E/A acts on the piloted platform. It never requires a fleet handoff.
	var drone := current_drone()
	var mode := str(drone.get("flight_mode"))
	if mode == "DOCKED":
		if bool(drone.call("can_launch")):
			drone.call("begin_launch", carrier.call("fleet_launch_route", selected_index))
			notice = "LAUNCHING " + drone_name(selected_index)
		else:
			notice = "RESOLUTE REFIT IN PROGRESS"
		return
	if mode == "RETURNING" or mode == "DOCKING":
		drone.call("resume_direct")
		notice = drone_name(selected_index) + " RETURN CANCELLED"
		return
	if bool(drone.call("is_deployed")):
		drone.call("begin_return", carrier.call("fleet_return_route", drone.global_position, selected_index))
		notice = drone_name(selected_index) + " RETURNING TO RESOLUTE"
		return
	if bool(drone.get("disabled")):
		notice = drone_name(selected_index) + " DISABLED - RECOVERY REQUIRED"

func equipment_chip(drone: CharacterBody2D, slot_index: int) -> String:
	var equipment := int(drone.get("slot_a")) if slot_index == 0 else (int(drone.get("slot_b")) if slot_index == 1 else int(drone.get("slot_utility")))
	match equipment:
		0:
			return "CANNON %02d%%" % roundi(float(drone.get("cannon_heat")) * 100.0)
		1:
			return "MISSILE %02d" % int(drone.get("missiles_remaining"))
		2:
			return "SCANNER"
	return "EMPTY"

func _process(delta: float) -> void:
	var drone := current_drone()
	camera.global_position = camera_target_position(drone)
	flight_audio.call("update_mix", delta, drone.global_position, bool(combat.call("audio_threat_active")), not bool(combat.call("has_operable_platform")), bool(drone.get("boosting")))
	var heading := Vector2.RIGHT.rotated(drone.global_rotation)
	var tracks: Array[Dictionary] = combat.call("radar_tracks")
	tracks.append({"position": carrier.call("berth_position", selected_index), "kind": "home", "id": -1})
	tracks.append({"position": salvage_hulk.global_position, "kind": "salvage", "id": -1})
	var command_wingman_index := wingman_index()
	for i in range(drones.size()):
		if i == selected_index:
			continue
		var fleet_member: CharacterBody2D = drones[i]
		if bool(fleet_member.get("disabled")) and not disabled_notified.has(i):
			disabled_notified.append(i)
			notice = drone_name(i) + " DISABLED"
		var kind := "disabled_friendly" if bool(fleet_member.get("disabled")) else "friendly"
		tracks.append({"position": fleet_member.global_position, "kind": kind, "id": -1})

	if not bool(combat.call("has_operable_platform")):
		notice = "FLEET DISABLED - T / BACK TO RESET"
	var lock_id: int = -1
	if bool(drone.call("is_deployed")):
		lock_id = int(combat.call("lock_target_id", drone.global_position, heading))
	radar.call("update_picture", drone.global_position, heading, MARKERS, tracks, lock_id)

	var roster: Array[Dictionary] = []
	var deployed_count := 0
	var roster_order: Array[int] = [selected_index]
	if command_wingman_index >= 0:
		roster_order.append(command_wingman_index)
	for i in range(drones.size()):
		if not roster_order.has(i):
			roster_order.append(i)
	for i in roster_order:
		var fleet_member: CharacterBody2D = drones[i]
		var disabled := bool(fleet_member.get("disabled"))
		var flight_mode := str(fleet_member.get("flight_mode"))
		var in_field := not disabled and flight_mode != "DOCKED"
		if in_field:
			deployed_count += 1
		var role := "P" if i == selected_index else ("X" if disabled else ("W" if i == command_wingman_index else ("AI" if in_field else "ST")))
		roster.append({
			"name": drone_name(i),
			"role": role,
			"state": drone_state(i),
			"shield": float(fleet_member.call("shield_percent")),
			"hull": float(fleet_member.call("hull_percent"))
		})

	var hud_state := {
		"pilot_name": drone_name(selected_index),
		"pilot_state": drone_state(selected_index),
		"pilot_speed": drone.velocity.length(),
		"pilot_screen_position": drone.get_global_transform_with_canvas().origin,
		"pilot_shield": float(drone.call("shield_percent")) / 100.0,
		"pilot_hull": float(drone.call("hull_percent")) / 100.0,
		"pilot_heat": float(drone.get("cannon_heat")),
		"pilot_overheated": bool(drone.get("cannons_overheated")),
		"pilot_boost": float(drone.get("boost_reserve")),
		"pilot_a": equipment_chip(drone, 0),
		"pilot_b": equipment_chip(drone, 1),
		"pilot_u": equipment_chip(drone, 2),
		"pilot_interaction": pilot_interaction_prompt(),
		"hostiles": int(combat.call("remaining_hostiles")),
		"targets": int(combat.call("remaining_targets")),
		"contacts": int(combat.call("scanned_contacts")),
		"fleet_roster": roster,
		"deployed_count": deployed_count,
		"command_open": command_menu_open,
		"command_target_name": drone_name(command_menu_target) if command_menu_target >= 0 else "",
		"command_choice": command_choice,
		"notice": notice
	}
	fleet_hud.call("update_state", hud_state)
	equipment_panel.visible = not command_menu_open and bool(drone.get("equipment_open"))
	if equipment_panel.visible:
		equipment_label.text = str(drone.call("equipment_menu_text")).replace("UP / DOWN or D-PAD: select", "Wheel / UP / DOWN / D-PAD: select")

func _draw() -> void:
	for i in range(star_positions.size()):
		draw_circle(star_positions[i], star_sizes[i], Color(0.54, 0.65, 0.85, 0.5), true)
	for i in range(MARKERS.size()):
		var center := MARKERS[i]
		draw_arc(center, 65.0, 0.0, TAU, 64, Color(0.20, 0.72, 0.88, 0.60), 1.5, true)
		draw_line(center - Vector2(9, 0), center + Vector2(9, 0), Color(0.20, 0.72, 0.88, 0.72), 1.0, true)
		draw_line(center - Vector2(0, 9), center + Vector2(0, 9), Color(0.20, 0.72, 0.88, 0.72), 1.0, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(-38, -82), "TEST %02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8de7f7"))
	draw_rect(Rect2(Vector2(-RANGE_EDGE, -RANGE_EDGE), Vector2(RANGE_EDGE * 2, RANGE_EDGE * 2)), Color("353342"), false, 3.0)
