extends Node2D
## First structured acceptance sortie. Mission logic is separate from drone
## flight, weapons, navigation, audio and recovery systems.

enum Phase { LAUNCH, MANEUVER, BOOST, SCAN, DEBRIS, LIVE_FIRE, COMBAT, RECOVERY, DEBRIEF, FAILED }
const CHECKPOINTS: Array[Vector2] = [Vector2(-900, 700), Vector2(-550, 350)]
const RANGE_CENTER: Vector2 = Vector2.ZERO
const CHECKPOINT_RADIUS: float = 90.0
const BOOST_SECONDS: float = 0.9

@onready var specter: CharacterBody2D = $"../Specter"
@onready var combat: Node2D = $"../CombatRange"
@onready var debris: Node2D = $"../DebrisCourse"

var phase: Phase = Phase.LAUNCH
var checkpoint: int = 0
var debris_checkpoint: int = 0
var boost_seconds: float = 0.0
var elapsed: float = 0.0
var arrival_hull: float = 100.0
var missile_count: int = 0

func _ready() -> void:
	specter.connect("missile_fired", Callable(self, "on_missile_fired"))

func on_missile_fired(_origin: Vector2, _heading: Vector2) -> void:
	if phase != Phase.DEBRIEF and phase != Phase.FAILED:
		missile_count += 1

func reset_exercise() -> void:
	combat.call("clear_exercise")
	phase = Phase.LAUNCH
	checkpoint = 0
	debris_checkpoint = 0
	debris.call("set_course_active", false)
	boost_seconds = 0.0
	elapsed = 0.0
	arrival_hull = 100.0
	missile_count = 0
	queue_redraw()

func advance(next: Phase) -> void:
	phase = next
	debris.call("set_course_active", phase == Phase.DEBRIS)
	match phase:
		Phase.SCAN:
			combat.call("prepare_contacts", RANGE_CENTER)
		Phase.DEBRIS:
			debris_checkpoint = 0
		Phase.LIVE_FIRE:
			combat.call("prepare_targets", RANGE_CENTER, false)
		Phase.COMBAT:
			combat.call("prepare_targets", RANGE_CENTER, true)
	queue_redraw()

func update_exercise(delta: float) -> void:
	if phase == Phase.DEBRIEF or phase == Phase.FAILED:
		return
	var flight_mode := str(specter.get("flight_mode"))
	if bool(specter.get("disabled")):
		advance(Phase.FAILED)
		return
	if phase != Phase.LAUNCH or flight_mode != "DOCKED":
		elapsed += delta
	var direct := flight_mode == "ACTIVE"
	var location := specter.global_position
	match phase:
		Phase.LAUNCH:
			if direct:
				advance(Phase.MANEUVER)
		Phase.MANEUVER:
			if direct and location.distance_to(CHECKPOINTS[checkpoint]) <= CHECKPOINT_RADIUS:
				checkpoint += 1
				if checkpoint >= CHECKPOINTS.size():
					advance(Phase.BOOST)
				else:
					queue_redraw()
		Phase.BOOST:
			if direct and bool(specter.get("boosting")):
				boost_seconds += delta
			if direct and boost_seconds >= BOOST_SECONDS and location.distance_to(RANGE_CENTER) <= 150.0:
				advance(Phase.SCAN)
		Phase.SCAN:
			if int(combat.call("scanned_contacts")) >= 3:
				advance(Phase.DEBRIS)
		Phase.DEBRIS:
			if direct and location.distance_to(Vector2(debris.call("gate_position", debris_checkpoint))) <= float(debris.call("gate_radius")):
				debris_checkpoint += 1
				if debris_checkpoint >= int(debris.call("gate_count")):
					advance(Phase.LIVE_FIRE)
				else:
					queue_redraw()
		Phase.LIVE_FIRE:
			if int(combat.call("remaining_targets")) == 0:
				advance(Phase.COMBAT)
		Phase.COMBAT:
			if int(combat.call("remaining_hostiles")) == 0:
				advance(Phase.RECOVERY)
		Phase.RECOVERY:
			if flight_mode == "DOCKED":
				arrival_hull = float(specter.call("hull_percent"))
				advance(Phase.DEBRIEF)

func has_objective() -> bool:
	return phase == Phase.MANEUVER or phase == Phase.BOOST or phase == Phase.SCAN or phase == Phase.DEBRIS or phase == Phase.LIVE_FIRE or phase == Phase.COMBAT

func objective_position() -> Vector2:
	if phase == Phase.MANEUVER:
		return CHECKPOINTS[clampi(checkpoint, 0, CHECKPOINTS.size() - 1)]
	if phase == Phase.DEBRIS:
		return debris.call("gate_position", debris_checkpoint)
	return RANGE_CENTER

func status_text() -> String:
	var title: String
	var comms: String
	var detail: String = ""
	match phase:
		Phase.LAUNCH:
			title = "01/09  LAUNCH"
			comms = "YARD: Refit complete. Launch Specter with E / A."
			detail = "Acceptance sortie authorized."
		Phase.MANEUVER:
			title = "02/09  MANEUVER"
			comms = "YARD: Verify direct flight. Fly through both gates."
			detail = "Checkpoint %d/%d" % [checkpoint + 1, CHECKPOINTS.size()]
		Phase.BOOST:
			title = "03/09  BOOST"
			comms = "YARD: Test boost (Shift / RB), then reach the range."
			detail = "Boost test %.1f / %.1f s" % [minf(boost_seconds, BOOST_SECONDS), BOOST_SECONDS]
		Phase.SCAN:
			title = "04/09  SENSORS"
			comms = "YARD: Use the active scanner (F / B) on contacts."
			detail = "%d/3 identified" % int(combat.call("scanned_contacts"))
		Phase.DEBRIS:
			title = "05/09  DEBRIS NAVIGATION"
			comms = "YARD: Cross all three gates. Steer around the debris."
			detail = "Gate %d/%d | Solid obstacles" % [debris_checkpoint + 1, int(debris.call("gate_count"))]
		Phase.LIVE_FIRE:
			title = "06/09  LIVE FIRE"
			comms = "YARD: Verify weapons on the two stationary targets."
			detail = "%d targets remaining" % int(combat.call("remaining_targets"))
		Phase.COMBAT:
			title = "07/09  COMBAT"
			comms = "YARD: Training drones are active. Defeat both."
			detail = "%d hostiles remaining" % int(combat.call("remaining_hostiles"))
		Phase.RECOVERY:
			title = "08/09  RECOVERY"
			comms = "YARD: Range clear. C / X, select Return and dock."
			detail = "Return to Resolute (R on radar)."
		Phase.DEBRIEF:
			title = "09/09  ACCEPTANCE COMPLETE"
			comms = "YARD: Specter accepted. Service crew has the drone."
			detail = "Time %d s | Arrival hull %.0f%% | Missiles %d" % [roundi(elapsed), arrival_hull, missile_count]
		Phase.FAILED:
			title = "ACCEPTANCE INCOMPLETE"
			comms = "YARD: Drone disabled. T / Back restarts the test."
			detail = "Sortie ended at %d s." % roundi(elapsed)
		_:
			title = "UNKNOWN"
			comms = ""
	if has_objective():
		detail += " | O: %.0f u" % specter.global_position.distance_to(objective_position())
	return "%s\n%s\n%s" % [title, comms, detail]

func _draw() -> void:
	if not has_objective():
		return
	var center := objective_position()
	var radius := CHECKPOINT_RADIUS if phase == Phase.MANEUVER else 105.0
	if phase == Phase.DEBRIS:
		radius = float(debris.call("gate_radius"))
	var color := Color("f0e8bd")
	for i in range(4):
		var angle := float(i) * PI * 0.5
		draw_arc(center, radius, angle + 0.10, angle + PI * 0.5 - 0.10, 20, color, 2.0, true)
	draw_string(ThemeDB.fallback_font, center + Vector2(-46, -radius - 13), "OBJECTIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
