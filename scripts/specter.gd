extends CharacterBody2D
## Flight Test 001: independent flight and heat-limited primary weapon.

signal volley_fired(origins: PackedVector2Array, heading: Vector2, inherited_velocity: Vector2)

@export var cruise_speed: float = 480.0
@export var boost_speed: float = 850.0
@export var acceleration: float = 1000.0
@export var braking: float = 1450.0
@export var turn_speed: float = 12.0
@export var fire_interval: float = 0.14
@export var heat_per_volley: float = 0.075
@export var cooling_rate: float = 0.45

var boosting: bool = false
var controller_aim: bool = false
var aim_direction: Vector2 = Vector2.RIGHT
var cannon_heat: float = 0.0
var cannons_overheated: bool = false
var fire_cooldown: float = 0.0
var muzzle_flash: float = 0.0

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		controller_aim = false

func _physics_process(delta: float) -> void:
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var stick_aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick_aim.length() > 0.25:
		controller_aim = true
		aim_direction = stick_aim.normalized()
	if not controller_aim:
		var mouse_offset := get_global_mouse_position() - global_position
		if mouse_offset.length_squared() > 16.0:
			aim_direction = mouse_offset.normalized()

	boosting = Input.is_action_pressed("boost") and movement.length_squared() > 0.0
	var max_speed := boost_speed if boosting else cruise_speed
	var desired_velocity := movement * max_speed
	var rate := acceleration if movement.length_squared() > 0.0 else braking
	velocity = velocity.move_toward(desired_velocity, rate * delta)
	rotation = rotate_toward(rotation, aim_direction.angle(), turn_speed * delta)
	move_and_slide()
	update_cannons(delta)
	queue_redraw()

func update_cannons(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	muzzle_flash = maxf(0.0, muzzle_flash - delta)
	var trigger_held := Input.is_action_pressed("fire_primary")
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
	draw_colored_polygon(outline, Color("282d3c"))
	outline.append(outline[0])
	draw_polyline(outline, Color("8b95ac"), 1.8, true)
	draw_line(Vector2(14, -7), Vector2(-18, -17), Color("c473ff"), 2.8, true)
	draw_line(Vector2(14, 7), Vector2(-18, 17), Color("c473ff"), 2.8, true)
	draw_circle(Vector2(21, 0), 3.5, Color("d6a5ff"))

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
