extends "res://scripts/combat_range.gd"
## Fleet-specific exercise targeting. The accepted single-drone range keeps
## its original script and rules. Camera selection does not determine damage.

var platforms: Array[CharacterBody2D] = []

func set_fleet(roster: Array[CharacterBody2D]) -> void:
	platforms = roster

func has_operable_platform() -> bool:
	for drone in platforms:
		if not bool(drone.get("disabled")):
			return true
	return false

func nearest_deployed(origin: Vector2) -> CharacterBody2D:
	var nearest: CharacterBody2D = null
	var best_distance: float = INF
	for drone in platforms:
		if not bool(drone.call("is_deployed")):
			continue
		var distance := origin.distance_squared_to(drone.global_position)
		if distance < best_distance:
			nearest = drone
			best_distance = distance
	return nearest

func audio_threat_active() -> bool:
	for target in targets:
		if not bool(target["hostile"]):
			continue
		var center: Vector2 = target["position"]
		var victim := nearest_deployed(center)
		if victim != null and victim.global_position.distance_to(center) <= HOSTILE_ENGAGE_RANGE:
			return true
	return false

func update_hostile(target: Dictionary, delta: float) -> void:
	var position_now: Vector2 = target["position"]
	var velocity: Vector2 = target["velocity"]
	var victim := nearest_deployed(position_now)
	var offset := Vector2.ZERO
	if victim != null:
		offset = victim.global_position - position_now
	var distance := offset.length()
	var player_active := victim != null
	var desired_velocity := Vector2.ZERO
	var timer := maxf(0.0, float(target["shot_timer"]) - delta)
	if player_active and distance > 1.0 and distance <= HOSTILE_TRACK_RANGE:
		var heading := offset.normalized()
		target["heading"] = heading
		if distance > 340.0:
			desired_velocity = heading * HOSTILE_SPEED
		else:
			var strafe := heading.orthogonal() * float(target["strafe_sign"])
			desired_velocity = strafe * HOSTILE_SPEED * 0.8
			if distance < 205.0:
				desired_velocity -= heading * HOSTILE_SPEED * 0.8
			desired_velocity = desired_velocity.limit_length(HOSTILE_SPEED)
		if distance <= HOSTILE_ENGAGE_RANGE and timer <= 0.0:
			hostile_bolts.append({
				"position": position_now + heading * 27.0,
				"velocity": heading * HOSTILE_BOLT_SPEED,
				"life": 2.2
			})
			audio_cue.emit(&"hostile_fire", position_now)
			timer = randf_range(1.15, 1.65)
	velocity = velocity.move_toward(desired_velocity, HOSTILE_ACCELERATION * delta)
	target["velocity"] = velocity
	target["position"] = position_now + velocity * delta
	target["shot_timer"] = timer

func platform_radius(drone: CharacterBody2D) -> float:
	var collision := drone.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision != null and collision.shape is CircleShape2D:
		var circle := collision.shape as CircleShape2D
		return circle.radius
	return PLAYER_RADIUS

func hit_fraction(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	# First segment/circle intersection. One projectile strikes only the
	# earliest eligible platform, even if two tracks overlap.
	var step := finish - start
	var offset := start - center
	var a := step.length_squared()
	var c := offset.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	if a <= 0.00001:
		return INF
	var b := offset.dot(step)
	var discriminant := b * b - a * c
	if b >= 0.0 or discriminant < 0.0:
		return INF
	var fraction := (-b - sqrt(discriminant)) / a
	if fraction < 0.0 or fraction > 1.0:
		return INF
	return fraction

func update_hostile_bolts(delta: float) -> void:
	for i in range(hostile_bolts.size() - 1, -1, -1):
		var bolt: Dictionary = hostile_bolts[i]
		var start: Vector2 = bolt["position"]
		var velocity: Vector2 = bolt["velocity"]
		var finish := start + velocity * delta
		var victim: CharacterBody2D = null
		var earliest: float = INF
		for drone in platforms:
			if not bool(drone.call("is_deployed")):
				continue
			var fraction := hit_fraction(start, finish, drone.global_position, platform_radius(drone))
			if fraction < earliest:
				earliest = fraction
				victim = drone
		if victim != null:
			var impact := start.lerp(finish, earliest)
			var shield_before := float(victim.get("shield"))
			victim.call("take_damage", HOSTILE_BOLT_DAMAGE)
			var color := Color("7dccff") if shield_before >= HOSTILE_BOLT_DAMAGE else Color("ff856b")
			spawn_sparks(impact, 10, color, 180.0, 0.25)
			audio_cue.emit(&"shield_hit" if shield_before >= HOSTILE_BOLT_DAMAGE else &"hull_hit", impact)
			if bool(victim.get("disabled")):
				var center := victim.global_position
				audio_cue.emit(&"explosion", center)
				spawn_sparks(center, 30, Color("ffb36c"), 250.0, 0.75)
				rings.append({"position": center, "life": 0.55, "duration": 0.55})
			hostile_bolts.remove_at(i)
			continue
		bolt["position"] = finish
		bolt["life"] = float(bolt["life"]) - delta
		if float(bolt["life"]) <= 0.0:
			hostile_bolts.remove_at(i)
