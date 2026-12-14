extends Node2D
## Flight-test exercise objects, not the production enemy or collision system.

signal audio_cue(cue: StringName, world_position: Vector2)

const BOLT_SPEED: float = 1500.0
const BOLT_LIFE: float = 1.5
const TARGET_RADIUS: float = 22.0
const TARGET_HP: int = 8
const MISSILE_SPEED: float = 760.0
const MISSILE_TURN: float = 5.0
const MISSILE_RANGE: float = 1000.0
const SCAN_RADIUS: float = 650.0
const SCAN_DURATION: float = 0.85
const HOSTILE_SPEED: float = 185.0
const HOSTILE_ACCELERATION: float = 420.0
const HOSTILE_ENGAGE_RANGE: float = 650.0
const HOSTILE_TRACK_RANGE: float = 1150.0
const HOSTILE_BOLT_SPEED: float = 575.0
const HOSTILE_BOLT_DAMAGE: float = 14.0
const PLAYER_RADIUS: float = 25.0

@onready var specter: CharacterBody2D = $"../Specter"
var targets: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var missiles: Array[Dictionary] = []
var contacts: Array[Dictionary] = []
var scan_waves: Array[Dictionary] = []
var target_serial: int = 0
var hostile_bolts: Array[Dictionary] = []

func clear_exercise() -> void:
	targets.clear()
	bolts.clear()
	hostile_bolts.clear()
	sparks.clear()
	rings.clear()
	missiles.clear()
	contacts.clear()
	scan_waves.clear()
	target_serial = 0
	queue_redraw()

func prepare_contacts(center: Vector2) -> void:
	contacts.clear()
	scan_waves.clear()
	contacts.append({"position": center + Vector2(210, -310), "label": "RECOVERY BEACON", "revealed": false})
	contacts.append({"position": center + Vector2(-290, -205), "label": "CARGO CONTAINER", "revealed": false})
	contacts.append({"position": center + Vector2(135, 385), "label": "DERELICT TRANSPONDER", "revealed": false})
	queue_redraw()

func prepare_targets(center: Vector2, hostile: bool) -> void:
	targets.clear()
	bolts.clear()
	missiles.clear()
	hostile_bolts.clear()
	if hostile:
		add_target(center + Vector2(285, 165), 85.0, 1.0, 1.4)
		add_target(center + Vector2(-240, -150), 100.0, -0.5, -1.1)
	else:
		add_target(center + Vector2(330, -140), 0.0, 0.0, 0.0)
		add_target(center + Vector2(-320, 130), 0.0, 0.0, 0.0)
	queue_redraw()

func reset_targets(center: Vector2) -> void:
	# Retain the original unsequenced range for isolated subsystem testing.
	clear_exercise()
	prepare_contacts(center)
	add_target(center + Vector2(330, -140), 0.0, 0.0, 0.0)
	add_target(center + Vector2(-320, 130), 0.0, 0.0, 0.0)
	add_target(center + Vector2(285, 165), 85.0, 1.0, 1.4)
	add_target(center + Vector2(-240, -150), 100.0, -0.5, -1.1)
	queue_redraw()

func add_target(center: Vector2, radius: float, phase: float, orbit_rate: float) -> void:
	target_serial += 1
	targets.append({
		"id": target_serial,
		"center": center,
		"position": center + Vector2.from_angle(phase) * radius,
		"radius": radius,
		"phase": phase,
		"orbit_rate": orbit_rate,
		"hp": TARGET_HP,
		"flash": 0.0,
		"hostile": radius > 0.0,
		"velocity": Vector2.ZERO,
		"heading": Vector2.RIGHT,
		"shot_timer": 2.0 + float(target_serial - 3) * 0.7,
		"strafe_sign": 1.0 if orbit_rate > 0.0 else -1.0
	})

# Read-only sensor tracks for HUD consumers. Unidentified contacts do not
# expose their actual classification or label before an active scan.
func radar_tracks() -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	for target in targets:
		tracks.append({
			"position": target["position"],
			"kind": "hostile" if bool(target["hostile"]) else "target",
			"id": int(target["id"])
		})
	for contact in contacts:
		tracks.append({
			"position": contact["position"],
			"kind": "identified" if bool(contact["revealed"]) else "unknown",
			"id": -1
		})
	return tracks

func remaining_targets() -> int:
	return targets.size()

func remaining_hostiles() -> int:
	var count: int = 0
	for target in targets:
		if bool(target["hostile"]):
			count += 1
	return count

func audio_threat_active() -> bool:
	if not bool(specter.call("is_deployed")):
		return false
	for target in targets:
		if bool(target["hostile"]):
			var center: Vector2 = target["position"]
			if center.distance_to(specter.global_position) <= HOSTILE_ENGAGE_RANGE:
				return true
	return false

func update_hostile(target: Dictionary, delta: float) -> void:
	var position_now: Vector2 = target["position"]
	var velocity: Vector2 = target["velocity"]
	var offset := specter.global_position - position_now
	var distance := offset.length()
	var player_active := bool(specter.call("is_deployed"))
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

func update_hostile_bolts(delta: float) -> void:
	for i in range(hostile_bolts.size() - 1, -1, -1):
		var bolt: Dictionary = hostile_bolts[i]
		var start: Vector2 = bolt["position"]
		var velocity: Vector2 = bolt["velocity"]
		var finish := start + velocity * delta
		if bool(specter.call("is_deployed")):
			var player_position := specter.global_position
			var impact := Geometry2D.get_closest_point_to_segment(player_position, start, finish)
			if impact.distance_squared_to(player_position) <= PLAYER_RADIUS * PLAYER_RADIUS:
				var shield_before := float(specter.get("shield"))
				specter.call("take_damage", HOSTILE_BOLT_DAMAGE)
				var color := Color("7dccff") if shield_before >= HOSTILE_BOLT_DAMAGE else Color("ff856b")
				spawn_sparks(impact, 10, color, 180.0, 0.25)
				audio_cue.emit(&"shield_hit" if shield_before >= HOSTILE_BOLT_DAMAGE else &"hull_hit", impact)
				if bool(specter.get("disabled")):
					audio_cue.emit(&"explosion", player_position)
					spawn_sparks(player_position, 30, Color("ffb36c"), 250.0, 0.75)
					rings.append({"position": player_position, "life": 0.55, "duration": 0.55})
				hostile_bolts.remove_at(i)
				continue
		bolt["position"] = finish
		bolt["life"] = float(bolt["life"]) - delta
		if float(bolt["life"]) <= 0.0:
			hostile_bolts.remove_at(i)

func spawn_volley(origins: PackedVector2Array, heading: Vector2, inherited_velocity: Vector2) -> void:
	audio_cue.emit(&"cannon", specter.global_position)
	for origin in origins:
		bolts.append({
			"position": origin,
			"velocity": heading * BOLT_SPEED + inherited_velocity,
			"life": BOLT_LIFE
		})

func lock_target_id(origin: Vector2, heading: Vector2) -> int:
	var best_id: int = -1
	var best_distance: float = MISSILE_RANGE
	for target in targets:
		var center: Vector2 = target["position"]
		var offset := center - origin
		var distance := offset.length()
		if distance > 1.0 and distance < best_distance and offset.normalized().dot(heading) >= cos(deg_to_rad(55.0)):
			best_id = int(target["id"])
			best_distance = distance
	return best_id

func spawn_missile(origin: Vector2, heading: Vector2) -> void:
	audio_cue.emit(&"missile", origin)
	missiles.append({
		"position": origin,
		"velocity": heading * MISSILE_SPEED,
		"target_id": lock_target_id(origin, heading),
		"life": 3.0
	})

func spawn_scan(origin: Vector2) -> void:
	audio_cue.emit(&"scan", origin)
	scan_waves.append({"position": origin, "elapsed": 0.0})

func scanned_contacts() -> int:
	var total: int = 0
	for contact in contacts:
		if bool(contact["revealed"]):
			total += 1
	return total

func update_missiles(delta: float) -> void:
	for i in range(missiles.size() - 1, -1, -1):
		var missile: Dictionary = missiles[i]
		var start: Vector2 = missile["position"]
		var velocity: Vector2 = missile["velocity"]
		for target in targets:
			if int(target["id"]) == int(missile["target_id"]):
				var center: Vector2 = target["position"]
				var offset := center - start
				if offset.length_squared() > 1.0:
					velocity = Vector2.from_angle(rotate_toward(velocity.angle(), offset.angle(), MISSILE_TURN * delta)) * MISSILE_SPEED
				break
		var finish := start + velocity * delta
		var hit_index := find_hit(start, finish)
		if hit_index >= 0:
			var center: Vector2 = targets[hit_index]["position"]
			var impact := Geometry2D.get_closest_point_to_segment(center, start, finish)
			spawn_sparks(impact, 16, Color("ffb36c"), 210.0, 0.35)
			damage_target(hit_index, impact, 6)
			missiles.remove_at(i)
			continue
		missile["position"] = finish
		missile["velocity"] = velocity
		missile["life"] = float(missile["life"]) - delta
		if float(missile["life"]) <= 0.0:
			missiles.remove_at(i)

func update_scans(delta: float) -> void:
	for i in range(scan_waves.size() - 1, -1, -1):
		var wave: Dictionary = scan_waves[i]
		var elapsed := minf(float(wave["elapsed"]) + delta, SCAN_DURATION)
		var origin: Vector2 = wave["position"]
		var radius := SCAN_RADIUS * elapsed / SCAN_DURATION
		for contact in contacts:
			var center: Vector2 = contact["position"]
			if origin.distance_to(center) <= radius:
				contact["revealed"] = true
		wave["elapsed"] = elapsed
		if elapsed >= SCAN_DURATION:
			scan_waves.remove_at(i)

func _physics_process(delta: float) -> void:
	for target in targets:
		if bool(target["hostile"]):
			update_hostile(target, delta)
		target["flash"] = maxf(0.0, float(target["flash"]) - delta)

	update_missiles(delta)
	update_scans(delta)
	update_hostile_bolts(delta)

	for i in range(bolts.size() - 1, -1, -1):
		var bolt: Dictionary = bolts[i]
		var start: Vector2 = bolt["position"]
		var velocity: Vector2 = bolt["velocity"]
		var finish := start + velocity * delta
		var hit_index := find_hit(start, finish)
		if hit_index >= 0:
			var center: Vector2 = targets[hit_index]["position"]
			var impact := Geometry2D.get_closest_point_to_segment(center, start, finish)
			damage_target(hit_index, impact)
			bolts.remove_at(i)
			continue
		bolt["position"] = finish
		bolt["life"] = float(bolt["life"]) - delta
		if float(bolt["life"]) <= 0.0:
			bolts.remove_at(i)

	for i in range(sparks.size() - 1, -1, -1):
		var spark: Dictionary = sparks[i]
		var position_now: Vector2 = spark["position"]
		var velocity: Vector2 = spark["velocity"]
		spark["position"] = position_now + velocity * delta
		spark["life"] = float(spark["life"]) - delta
		if float(spark["life"]) <= 0.0:
			sparks.remove_at(i)

	for i in range(rings.size() - 1, -1, -1):
		var ring: Dictionary = rings[i]
		ring["life"] = float(ring["life"]) - delta
		if float(ring["life"]) <= 0.0:
			rings.remove_at(i)

	queue_redraw()

func find_hit(start: Vector2, finish: Vector2) -> int:
	# Sweep the bolt segment so fast projectiles cannot skip through targets.
	var closest_index := -1
	var closest_distance: float = INF
	for i in range(targets.size()):
		var center: Vector2 = targets[i]["position"]
		var closest := Geometry2D.get_closest_point_to_segment(center, start, finish)
		if center.distance_squared_to(closest) <= TARGET_RADIUS * TARGET_RADIUS:
			var distance := start.distance_squared_to(closest)
			if distance < closest_distance:
				closest_index = i
				closest_distance = distance
	return closest_index

func damage_target(index: int, impact: Vector2, amount: int = 1) -> void:
	var target: Dictionary = targets[index]
	target["hp"] = int(target["hp"]) - amount
	target["flash"] = 0.10
	spawn_sparks(impact, 6, Color("ead2ff"), 120.0, 0.18)
	if int(target["hp"]) <= 0:
		var center: Vector2 = target["position"]
		spawn_sparks(center, 26, Color("ffad63"), 280.0, 0.65)
		spawn_sparks(center, 12, Color("e3b6ff"), 200.0, 0.45)
		rings.append({"position": center, "life": 0.45, "duration": 0.45})
		audio_cue.emit(&"explosion", center)
		targets.remove_at(index)
	else:
		audio_cue.emit(&"missile_hit" if amount > 1 else &"impact", impact)

func spawn_sparks(origin: Vector2, count: int, color: Color, max_speed: float, duration: float) -> void:
	for i in range(count):
		var heading := Vector2.from_angle(randf_range(0.0, TAU))
		var life := randf_range(duration * 0.45, duration)
		sparks.append({
			"position": origin,
			"velocity": heading * randf_range(max_speed * 0.3, max_speed),
			"life": life,
			"duration": life,
			"color": color
		})

func _draw() -> void:
	for contact in contacts:
		var center: Vector2 = contact["position"]
		var revealed := bool(contact["revealed"])
		var color := Color("cc90ff") if revealed else Color(0.64, 0.4, 0.8, 0.38)
		var diamond := PackedVector2Array([center + Vector2(0, -12), center + Vector2(12, 0), center + Vector2(0, 12), center + Vector2(-12, 0), center + Vector2(0, -12)])
		draw_polyline(diamond, color, 1.5, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(17, 5), str(contact["label"]) if revealed else "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
	for wave in scan_waves:
		var origin: Vector2 = wave["position"]
		var fraction := float(wave["elapsed"]) / SCAN_DURATION
		var radius := maxf(1.0, SCAN_RADIUS * fraction)
		draw_arc(origin, radius, 0.0, TAU, 96, Color(0.67, 0.31, 1.0, 0.2), 9.0, true)
		draw_arc(origin, radius, 0.0, TAU, 96, Color(0.83, 0.57, 1.0, 0.9), 2.0, true)
	for missile in missiles:
		var point: Vector2 = missile["position"]
		var velocity: Vector2 = missile["velocity"]
		var direction := velocity.normalized()
		draw_line(point - direction * 38.0, point - direction * 5.0, Color(1.0, 0.49, 0.2, 0.38), 8.0, true)
		draw_line(point - direction * 24.0, point, Color("ffba76"), 3.0, true)
		draw_circle(point, 3.5, Color("f3e6db"))
	for target in targets:
		var center: Vector2 = target["position"]
		var is_hostile := bool(target["hostile"])
		var heading: Vector2 = target["heading"]
		var angle := heading.angle()
		var outline := PackedVector2Array([
			Vector2(23, 0), Vector2(9, -18),
			Vector2(-18, -14), Vector2(-25, 0),
			Vector2(-18, 14), Vector2(9, 18)
		])
		for i in range(outline.size()):
			outline[i] = center + outline[i].rotated(angle)
		var hull := Color("ddd4e8") if float(target["flash"]) > 0.0 else Color("45303b")
		var accent := Color("ff655f") if is_hostile else Color("eaa66d")
		draw_colored_polygon(outline, hull)
		outline.append(outline[0])
		draw_polyline(outline, accent, 1.8, true)
		draw_circle(center + Vector2(7, 0).rotated(angle), 5.0, accent)
		draw_line(center + Vector2(-18, -9).rotated(angle), center + Vector2(-29, -9).rotated(angle), Color("ffb36c"), 2.5, true)
		draw_line(center + Vector2(-18, 9).rotated(angle), center + Vector2(-29, 9).rotated(angle), Color("ffb36c"), 2.5, true)
		if is_hostile:
			draw_string(ThemeDB.fallback_font, center + Vector2(-28, -39), "HOSTILE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent)
		var bar_origin := center + Vector2(-22, -31)
		draw_rect(Rect2(bar_origin, Vector2(44, 3)), Color("3f2630"))
		draw_rect(Rect2(bar_origin, Vector2(44.0 * float(target["hp"]) / TARGET_HP, 3)), Color("f5a469"))

	for bolt in bolts:
		var point: Vector2 = bolt["position"]
		var velocity: Vector2 = bolt["velocity"]
		var trail := velocity.normalized() * 26.0
		draw_line(point - trail, point, Color(0.66, 0.25, 1.0, 0.28), 9.0, true)
		draw_line(point - trail, point, Color("c080ff"), 3.5, true)
		draw_line(point - trail * 0.6, point, Color("f7dcff"), 1.5, true)

	for bolt in hostile_bolts:
		var point: Vector2 = bolt["position"]
		var velocity: Vector2 = bolt["velocity"]
		var trail := velocity.normalized() * 20.0
		draw_line(point - trail, point, Color(1.0, 0.28, 0.12, 0.30), 10.0, true)
		draw_line(point - trail, point, Color("ff775b"), 4.0, true)
		draw_circle(point, 2.5, Color("fff0b8"))

	for spark in sparks:
		var position_now: Vector2 = spark["position"]
		var velocity: Vector2 = spark["velocity"]
		var color: Color = spark["color"]
		color.a = float(spark["life"]) / float(spark["duration"])
		draw_line(position_now - velocity.normalized() * 8.0, position_now, color, 2.5, true)

	for ring in rings:
		var center: Vector2 = ring["position"]
		var fraction := float(ring["life"]) / float(ring["duration"])
		draw_arc(center, lerpf(12.0, 90.0, 1.0 - fraction), 0.0, TAU, 40, Color(1.0, 0.55, 0.26, fraction), 2.0, true)
