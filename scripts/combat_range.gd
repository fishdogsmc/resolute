extends Node2D
## Flight-test exercise objects, not the production enemy or collision system.

const BOLT_SPEED: float = 1500.0
const BOLT_LIFE: float = 1.5
const TARGET_RADIUS: float = 22.0
const TARGET_HP: int = 8
const MISSILE_SPEED: float = 760.0
const MISSILE_TURN: float = 5.0
const MISSILE_RANGE: float = 1000.0
const SCAN_RADIUS: float = 650.0
const SCAN_DURATION: float = 0.85
var targets: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var missiles: Array[Dictionary] = []
var contacts: Array[Dictionary] = []
var scan_waves: Array[Dictionary] = []
var target_serial: int = 0

func reset_targets(center: Vector2) -> void:
	targets.clear()
	bolts.clear()
	sparks.clear()
	rings.clear()
	missiles.clear()
	contacts.clear()
	scan_waves.clear()
	target_serial = 0
	add_target(center + Vector2(330, -140), 0.0, 0.0, 0.0)
	add_target(center + Vector2(-320, 130), 0.0, 0.0, 0.0)
	add_target(center + Vector2(285, 165), 85.0, 1.0, 1.4)
	add_target(center + Vector2(-240, -150), 100.0, -0.5, -1.1)
	contacts.append({"position": center + Vector2(210, -310), "label": "RECOVERY BEACON", "revealed": false})
	contacts.append({"position": center + Vector2(-290, -205), "label": "CARGO CONTAINER", "revealed": false})
	contacts.append({"position": center + Vector2(135, 385), "label": "DERELICT TRANSPONDER", "revealed": false})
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
		"flash": 0.0
	})

func remaining_targets() -> int:
	return targets.size()

func spawn_volley(origins: PackedVector2Array, heading: Vector2, inherited_velocity: Vector2) -> void:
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
	missiles.append({
		"position": origin,
		"velocity": heading * MISSILE_SPEED,
		"target_id": lock_target_id(origin, heading),
		"life": 3.0
	})

func spawn_scan(origin: Vector2) -> void:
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
		var phase := float(target["phase"]) + float(target["orbit_rate"]) * delta
		var center: Vector2 = target["center"]
		target["phase"] = phase
		target["position"] = center + Vector2.from_angle(phase) * float(target["radius"])
		target["flash"] = maxf(0.0, float(target["flash"]) - delta)

	update_missiles(delta)
	update_scans(delta)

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
		targets.remove_at(index)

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
		var outline := PackedVector2Array([
			center + Vector2(23, 0), center + Vector2(9, -18),
			center + Vector2(-18, -14), center + Vector2(-25, 0),
			center + Vector2(-18, 14), center + Vector2(9, 18)
		])
		var hull := Color("ddd4e8") if float(target["flash"]) > 0.0 else Color("45303b")
		draw_colored_polygon(outline, hull)
		outline.append(outline[0])
		draw_polyline(outline, Color("eaa66d"), 1.8, true)
		draw_circle(center + Vector2(7, 0), 5.0, Color("ff785d"))
		draw_line(center + Vector2(-18, -9), center + Vector2(-29, -9), Color("ffb36c"), 2.5, true)
		draw_line(center + Vector2(-18, 9), center + Vector2(-29, 9), Color("ffb36c"), 2.5, true)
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
