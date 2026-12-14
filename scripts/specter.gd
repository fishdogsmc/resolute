extends CharacterBody2D
## Flight Test 001: independent flight, equipment, propulsion and defensive systems.

signal volley_fired(origins: PackedVector2Array, heading: Vector2, inherited_velocity: Vector2)
signal missile_fired(origin: Vector2, heading: Vector2)
signal scan_fired(origin: Vector2)

const CANNONS: int = 0
const MISSILES: int = 1
const SCANNER: int = 2
const EQUIPMENT_NAMES: Array[String] = ["Twin energy cannons", "Guided missiles", "Active scanner"]

@export var cruise_speed: float = 480.0
@export var boost_speed: float = 850.0
@export var acceleration: float = 1000.0
@export var braking: float = 1450.0
@export var turn_speed: float = 12.0
@export var fire_interval: float = 0.14
@export var heat_per_volley: float = 0.075
@export var cooling_rate: float = 0.45
@export var missile_capacity: int = 6
@export var missile_interval: float = 0.6
@export var scan_interval: float = 4.0
@export var shield_capacity: float = 100.0
@export var hull_capacity: float = 100.0
@export var shield_recharge_delay: float = 3.0
@export var shield_recharge_rate: float = 24.0
@export var boost_drain_rate: float = 0.30
@export var boost_recharge_rate: float = 0.24

var boosting: bool = false
var controller_aim: bool = false
var aim_direction: Vector2 = Vector2.RIGHT
var cannon_heat: float = 0.0
var cannons_overheated: bool = false
var fire_cooldown: float = 0.0
var muzzle_flash: float = 0.0
var slot_a: int = CANNONS
var slot_b: int = MISSILES
var slot_utility: int = SCANNER
var equipment_message: String = ""
var equipment_open: bool = false
var selected_equipment: int = 0
var triggers_armed: bool = true
var missiles_remaining: int = 0
var missile_cooldown: float = 0.0
var scan_cooldown: float = 0.0
var shield: float = 100.0
var hull: float = 100.0
var shield_delay_remaining: float = 0.0
var hit_flash: float = 0.0
var shield_hit: bool = false
var disabled: bool = false
var boost_reserve: float = 1.0
var boost_lockout: bool = false

# Autonomous flight never operates weapons or mission tools.
const ACTIVE: String = "ACTIVE"
const HOLDING: String = "HOLDING"
const RETURNING: String = "RETURNING"
const DOCKING: String = "DOCKING"
const DOCKED: String = "DOCKED"
const LAUNCHING: String = "LAUNCHING"
@export var return_speed: float = 320.0
@export var docking_speed: float = 100.0
@export var service_seconds: float = 2.5
var flight_mode: String = ACTIVE
var command_menu_open: bool = false
var flight_route: PackedVector2Array = PackedVector2Array()
var service_remaining: float = 0.0

func _ready() -> void:
	reset_equipment()
	reset_flight_state()

func reset_equipment() -> void:
	missiles_remaining = missile_capacity
	missile_cooldown = 0.0
	scan_cooldown = 0.0
	cannon_heat = 0.0
	cannons_overheated = false
	fire_cooldown = 0.0
	muzzle_flash = 0.0

func reset_flight_state() -> void:
	shield = shield_capacity
	hull = hull_capacity
	shield_delay_remaining = 0.0
	hit_flash = 0.0
	shield_hit = false
	disabled = false
	boost_reserve = 1.0
	boost_lockout = false
	boosting = false
	velocity = Vector2.ZERO
	equipment_open = false
	triggers_armed = false

func place_at_dock(dock_position: Vector2) -> void:
	reset_equipment()
	reset_flight_state()
	flight_route.clear()
	global_position = dock_position
	rotation = PI * 0.5
	aim_direction = Vector2.DOWN
	flight_mode = DOCKED
	service_remaining = 0.0
	command_menu_open = false
	queue_redraw()

func is_deployed() -> bool:
	return not disabled and flight_mode != DOCKED and flight_mode != LAUNCHING

func set_command_menu(open: bool) -> void:
	command_menu_open = open
	equipment_open = false
	triggers_armed = false

func can_launch() -> bool:
	return flight_mode == DOCKED and service_remaining <= 0.0 and not disabled

func begin_launch(route: PackedVector2Array) -> void:
	if not can_launch() or route.is_empty():
		return
	flight_mode = LAUNCHING
	flight_route = route
	set_command_menu(false)

func begin_return(route: PackedVector2Array) -> void:
	if not is_deployed() or route.is_empty():
		return
	flight_mode = RETURNING
	flight_route = route
	set_command_menu(false)

func hold_position() -> void:
	if not is_deployed():
		return
	flight_route.clear()
	flight_mode = HOLDING
	set_command_menu(false)

func resume_direct() -> void:
	if not is_deployed():
		return
	flight_route.clear()
	flight_mode = ACTIVE
	set_command_menu(false)

func update_autonomous(delta: float) -> void:
	update_boost(delta, false)
	update_cannons(delta, false)
	missile_cooldown = maxf(0.0, missile_cooldown - delta)
	scan_cooldown = maxf(0.0, scan_cooldown - delta)
	if flight_mode == DOCKED:
		velocity = Vector2.ZERO
		if service_remaining > 0.0:
			service_remaining = maxf(0.0, service_remaining - delta)
			if service_remaining <= 0.0:
				reset_equipment()
				reset_flight_state()
		return
	if flight_mode == HOLDING or flight_route.is_empty():
		velocity = velocity.move_toward(Vector2.ZERO, braking * delta)
		move_and_slide()
		return

	var destination := flight_route[0]
	var offset := destination - global_position
	var distance := offset.length()
	if distance <= 3.0 and velocity.length() <= 40.0:
		global_position = destination
		velocity = Vector2.ZERO
		flight_route.remove_at(0)
		if flight_mode == RETURNING and flight_route.size() == 1:
			flight_mode = DOCKING
		elif flight_route.is_empty():
			if flight_mode == DOCKING or flight_mode == RETURNING:
				flight_mode = DOCKED
				rotation = PI * 0.5
				aim_direction = Vector2.DOWN
				command_menu_open = false
				service_remaining = maxf(service_seconds, 0.05)
			else:
				flight_mode = ACTIVE
				triggers_armed = false
		return

	var speed_limit := return_speed if flight_mode == RETURNING else docking_speed
	var stopping_speed := sqrt(2.0 * braking * distance)
	var wanted_speed := minf(speed_limit, minf(stopping_speed, distance / maxf(delta, 0.001)))
	var direction := offset.normalized()
	var wanted_velocity := direction * wanted_speed
	velocity = velocity.move_toward(wanted_velocity, acceleration * delta)
	# Bound the final step to avoid oscillation across a waypoint.
	if velocity.length() * delta > distance:
		velocity = velocity.limit_length(distance / maxf(delta, 0.001))
	aim_direction = direction if flight_mode == RETURNING else Vector2.DOWN
	rotation = rotate_toward(rotation, aim_direction.angle(), turn_speed * delta)
	move_and_slide()

func take_damage(amount: float) -> void:
	if not is_deployed() or amount <= 0.0:
		return
	var absorbed := minf(shield, amount)
	shield -= absorbed
	hull = maxf(0.0, hull - (amount - absorbed))
	shield_delay_remaining = shield_recharge_delay
	hit_flash = 0.22
	shield_hit = absorbed >= amount
	if hull <= 0.0:
		disabled = true
		boosting = false
		velocity = Vector2.ZERO
		equipment_open = false
		command_menu_open = false
		flight_route.clear()

func update_defenses(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	if disabled:
		return
	shield_delay_remaining = maxf(0.0, shield_delay_remaining - delta)
	if shield_delay_remaining <= 0.0:
		shield = minf(shield_capacity, shield + shield_recharge_rate * delta)

func update_boost(delta: float, requested: bool) -> void:
	if not requested and boost_reserve >= 0.15:
		boost_lockout = false
	boosting = requested and not boost_lockout and boost_reserve > 0.0
	if boosting:
		boost_reserve = maxf(0.0, boost_reserve - boost_drain_rate * delta)
		if boost_reserve <= 0.0:
			boost_lockout = true
	else:
		boost_reserve = minf(1.0, boost_reserve + boost_recharge_rate * delta)

func shield_percent() -> float:
	return 100.0 * shield / maxf(shield_capacity, 0.001)

func hull_percent() -> float:
	return 100.0 * hull / maxf(hull_capacity, 0.001)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		controller_aim = false

func _physics_process(delta: float) -> void:
	update_defenses(delta)
	if disabled:
		muzzle_flash = 0.0
		queue_redraw()
		return
	if flight_mode != ACTIVE:
		update_autonomous(delta)
		queue_redraw()
		return
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var stick_aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick_aim.length() > 0.25:
		controller_aim = true
		aim_direction = stick_aim.normalized()
	if not controller_aim:
		var mouse_offset := get_global_mouse_position() - global_position
		if mouse_offset.length_squared() > 16.0:
			aim_direction = mouse_offset.normalized()

	update_boost(delta, Input.is_action_pressed("boost") and movement.length_squared() > 0.0)
	var max_speed := boost_speed if boosting else cruise_speed
	var desired_velocity := movement * max_speed
	var rate := acceleration if movement.length_squared() > 0.0 else braking
	velocity = velocity.move_toward(desired_velocity, rate * delta)
	rotation = rotate_toward(rotation, aim_direction.angle(), turn_speed * delta)
	move_and_slide()
	update_equipment(delta)
	queue_redraw()

func update_equipment(delta: float) -> void:
	missile_cooldown = maxf(0.0, missile_cooldown - delta)
	scan_cooldown = maxf(0.0, scan_cooldown - delta)
	if command_menu_open:
		update_cannons(delta, false)
		return
	var a_held := Input.is_action_pressed("fire_primary")
	var b_held := Input.is_action_pressed("fire_secondary")
	var utility_held := Input.is_action_pressed("activate_utility")
	if Input.is_action_just_pressed("equipment_menu"):
		equipment_open = not equipment_open
		triggers_armed = false
		if equipment_open:
			selected_equipment = slot_a
			equipment_message = ""

	if equipment_open:
		if Input.is_action_just_pressed("equipment_previous"):
			selected_equipment = posmod(selected_equipment - 1, EQUIPMENT_NAMES.size())
		if Input.is_action_just_pressed("equipment_next"):
			selected_equipment = posmod(selected_equipment + 1, EQUIPMENT_NAMES.size())
		if Input.is_action_just_pressed("fire_primary"):
			assign_equipment(0)
		if Input.is_action_just_pressed("fire_secondary"):
			assign_equipment(1)
		if Input.is_action_just_pressed("activate_utility"):
			assign_equipment(2)
		update_cannons(delta, false)
		return

	if not triggers_armed:
		if not a_held and not b_held and not utility_held:
			triggers_armed = true
		update_cannons(delta, false)
		return

	var cannon_requested := (a_held and slot_a == CANNONS) or (b_held and slot_b == CANNONS)
	update_cannons(delta, cannon_requested)
	if Input.is_action_just_pressed("fire_primary"):
		activate_equipment(slot_a)
	if Input.is_action_just_pressed("fire_secondary"):
		activate_equipment(slot_b)
	if Input.is_action_just_pressed("activate_utility"):
		activate_equipment(slot_utility)

func assign_equipment(slot_index: int) -> void:
	# Utility equipment never displaces a weapon. Weapon slots may swap.
	var is_utility := selected_equipment == SCANNER
	if slot_index == 2:
		if not is_utility:
			equipment_message = "Select auxiliary equipment for U."
			return
		slot_utility = selected_equipment
		equipment_message = "Utility assigned."
		return
	if is_utility:
		equipment_message = "Auxiliary equipment belongs in U."
		return
	if slot_index == 0:
		if selected_equipment == slot_b:
			slot_b = slot_a
		slot_a = selected_equipment
	elif slot_index == 1:
		if selected_equipment == slot_a:
			slot_a = slot_b
		slot_b = selected_equipment
	equipment_message = "Weapon assigned."

func activate_equipment(equipment: int) -> void:
	match equipment:
		MISSILES:
			if missiles_remaining > 0 and missile_cooldown <= 0.0:
				missiles_remaining -= 1
				missile_cooldown = missile_interval
				missile_fired.emit(to_global(Vector2(36, 0)), Vector2.RIGHT.rotated(global_rotation))
		SCANNER:
			if scan_cooldown <= 0.0:
				scan_cooldown = scan_interval
				scan_fired.emit(global_position)

func slot_status(slot_index: int) -> String:
	var equipment := slot_a if slot_index == 0 else (slot_b if slot_index == 1 else slot_utility)
	match equipment:
		CANNONS:
			var state := "LOCKOUT" if cannons_overheated else "READY"
			return "%s  |  HEAT %02.0f%%  %s" % [EQUIPMENT_NAMES[equipment], cannon_heat * 100.0, state]
		MISSILES:
			return "%s  |  %d / %d" % [EQUIPMENT_NAMES[equipment], missiles_remaining, missile_capacity]
		SCANNER:
			return "%s  |  %s" % [EQUIPMENT_NAMES[equipment], "READY" if scan_cooldown <= 0.0 else "%.1fs" % scan_cooldown]
	return "EMPTY"

func equipment_menu_text() -> String:
	var lines := PackedStringArray(["EQUIPMENT SELECTION", "", "WEAPONS"])
	for i in range(EQUIPMENT_NAMES.size()):
		if i == SCANNER:
			lines.append("")
			lines.append("AUXILIARY EQUIPMENT")
		var marker := ">> " if i == selected_equipment else "    "
		var assigned := "  [A]" if i == slot_a else ("  [B]" if i == slot_b else ("  [U]" if i == slot_utility else ""))
		lines.append(marker + EQUIPMENT_NAMES[i] + assigned)
	lines.append("")
	lines.append("UP / DOWN or D-PAD: select")
	lines.append("LMB / RT: assign A    RMB / LT: assign B")
	lines.append("F / B button: assign U    Q / LB: close")
	lines.append(equipment_message)
	return "\n".join(lines)

func update_cannons(delta: float, trigger_held: bool) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	muzzle_flash = maxf(0.0, muzzle_flash - delta)
	if not trigger_held or cannons_overheated:
		cannon_heat = maxf(0.0, cannon_heat - cooling_rate * delta)
	if cannons_overheated and cannon_heat <= 0.30:
		cannons_overheated = false
	if not trigger_held or cannons_overheated or fire_cooldown > 0.0:
		return
	var origins := PackedVector2Array([to_global(Vector2(17, -13)), to_global(Vector2(17, 13))])
	volley_fired.emit(origins, Vector2.RIGHT.rotated(global_rotation), velocity)
	fire_cooldown = fire_interval
	muzzle_flash = 0.055
	cannon_heat = minf(1.0, cannon_heat + heat_per_volley)
	if cannon_heat >= 1.0:
		cannons_overheated = true

func _draw() -> void:
	# Placeholder hull points toward +X. Colors follow the fleet concept.
	var outline := PackedVector2Array([
		Vector2(37, 0), Vector2(-4, -23), Vector2(-25, -18),
		Vector2(-22, -7), Vector2(-29, 0), Vector2(-22, 7),
		Vector2(-25, 18), Vector2(-4, 23)
	])
	var hull_color := Color("17191e") if disabled else (Color("ff8a75") if hit_flash > 0.0 and not shield_hit else Color("282d3c"))
	if hit_flash > 0.0 and shield_hit:
		var alpha := clampf(hit_flash / 0.22, 0.0, 1.0)
		draw_circle(Vector2.ZERO, 44.0, Color(0.22, 0.62, 1.0, alpha * 0.15))
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 64, Color(0.42, 0.82, 1.0, alpha), 2.5, true)
	draw_colored_polygon(outline, hull_color)
	outline.append(outline[0])
	draw_polyline(outline, Color("8b95ac"), 1.8, true)
	draw_line(Vector2(14, -7), Vector2(-18, -17), Color("c473ff"), 2.8, true)
	draw_line(Vector2(14, 7), Vector2(-18, 17), Color("c473ff"), 2.8, true)
	draw_circle(Vector2(21, 0), 3.5, Color("d6a5ff") if not disabled else Color("75403b"))
	if flight_mode == DOCKED:
		return
	if disabled:
		draw_line(Vector2(-15, -9), Vector2(15, 9), Color("ff785d"), 2.5, true)
		draw_line(Vector2(-15, 9), Vector2(15, -9), Color("ff785d"), 2.5, true)
		return

	var engine_length := 12.0 + velocity.length() * 0.035
	if boosting:
		engine_length *= 1.5
	for y in [-12.0, 12.0]:
		var port := Vector2(-23, y)
		draw_line(port, port + Vector2(-engine_length, 0), Color(0.16, 0.55, 1.0, 0.23), 9.0, true)
		draw_line(port, port + Vector2(-engine_length * 0.75, 0), Color("62c8ff"), 3.5, true)
		draw_circle(port, 3.5, Color("d6f4ff"))

	# Both fixed forward cannon ports flash when a volley is fired.
	for y in [-13.0, 13.0]:
		var port := Vector2(17, y)
		draw_line(port - Vector2(8, 0), port, Color("9b7ce3"), 3.0, true)
		if muzzle_flash > 0.0:
			draw_line(port, port + Vector2(17, 0), Color("f3ddff"), 4.0, true)
			draw_circle(port, 5.0, Color("e8b7ff"))

	# Separate aim indicator shows the requested heading during turns.
	var local_aim := aim_direction.rotated(-rotation)
	draw_line(local_aim * 43.0, local_aim * 62.0, Color("d6a5ff"), 1.5, true)
