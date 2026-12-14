extends Node2D
## Audio presentation only. Combat and flight state remain owned by their systems.
## Both replacement music streams must be configured to loop with equal lengths
## and matched beat positions. The original generated prototype is the fallback.

const SYNTH = preload("res://scripts/prototype_audio.gd")
const VOICE_COUNT: int = 16
@export_range(-40.0, 0.0, 1.0) var music_volume_db: float = -9.0
@export_range(-40.0, 0.0, 1.0) var effects_volume_db: float = -12.0
@export var atmosphere_override: AudioStream
@export var combat_override: AudioStream
@export var combat_fade_in: float = 1.4
@export var combat_fade_out: float = 3.0
@export var combat_hold_seconds: float = 3.5

var score: AudioStreamSynchronized
var music_player: AudioStreamPlayer
var effects: Dictionary = {}
var voices: Array[AudioStreamPlayer2D] = []
var next_voice: int = 0
var combat_blend: float = 0.0
var combat_hold: float = 0.0
var engaged: bool = false
var nearby_threat: bool = false
var was_boosting: bool = false

func _ready() -> void:
	var atmosphere: AudioStream = atmosphere_override
	var combat_layer: AudioStream = combat_override
	if atmosphere == null or combat_layer == null or absf(atmosphere.get_length() - combat_layer.get_length()) > 0.01:
		if atmosphere_override != null or combat_override != null:
			push_warning("FlightAudio: provide two equal-length looping music layers; using the original prototype instead.")
		atmosphere = SYNTH.make_atmosphere()
		combat_layer = SYNTH.make_combat()
	score = AudioStreamSynchronized.new()
	score.stream_count = 2
	score.set_sync_stream(0, atmosphere)
	score.set_sync_stream(1, combat_layer)
	score.set_sync_stream_volume(0, 0.0)
	score.set_sync_stream_volume(1, -80.0)
	music_player = AudioStreamPlayer.new()
	music_player.name = "AdaptiveMusic"
	music_player.stream = score
	music_player.volume_db = music_volume_db
	add_child(music_player)
	music_player.play()

	for cue in [&"cannon", &"missile", &"scan", &"hostile_fire", &"impact", &"missile_hit", &"shield_hit", &"hull_hit", &"explosion", &"boost"]:
		effects[cue] = SYNTH.make_effect(cue)
	for i in range(VOICE_COUNT):
		var voice := AudioStreamPlayer2D.new()
		voice.name = "EffectVoice%02d" % i
		voice.max_distance = 1800.0
		voice.attenuation = 1.0
		add_child(voice)
		voices.append(voice)

func on_audio_cue(cue: StringName, world_position: Vector2) -> void:
	match cue:
		&"hostile_fire", &"shield_hit", &"hull_hit":
			engaged = true
			combat_hold = combat_hold_seconds
		&"cannon", &"missile", &"impact", &"missile_hit", &"explosion":
			if nearby_threat:
				engaged = true
				combat_hold = combat_hold_seconds
	play_effect(cue, world_position)

func play_effect(cue: StringName, world_position: Vector2) -> void:
	if not effects.has(cue) or voices.is_empty():
		return
	var voice: AudioStreamPlayer2D = voices[next_voice]
	for i in range(voices.size()):
		var index := (next_voice + i) % voices.size()
		if not voices[index].playing:
			voice = voices[index]
			next_voice = index
			break
	next_voice = (next_voice + 1) % voices.size()
	if voice.playing:
		voice.stop()
	voice.stream = effects[cue] as AudioStream
	voice.global_position = world_position
	voice.volume_db = effects_volume_db
	if cue == &"impact" or cue == &"hostile_fire":
		voice.volume_db -= 4.0
	elif cue == &"explosion":
		voice.volume_db += 2.0
	voice.play()

func update_mix(delta: float, player_position: Vector2, threat_in_range: bool, disabled: bool, boosting: bool) -> void:
	nearby_threat = threat_in_range
	combat_hold = maxf(0.0, combat_hold - delta)
	if disabled or (not nearby_threat and combat_hold <= 0.0):
		engaged = false
	var target := 1.0 if engaged else 0.0
	var fade_time := combat_fade_in if target > combat_blend else combat_fade_out
	combat_blend = move_toward(combat_blend, target, delta / maxf(fade_time, 0.05))
	if score != null:
		# Add the rhythmic layer without restarting either synchronized stream.
		score.set_sync_stream_volume(0, linear_to_db(lerpf(1.0, 0.72, combat_blend)))
		score.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, combat_blend)))
		music_player.volume_db = music_volume_db
	if boosting and not was_boosting:
		play_effect(&"boost", player_position)
	was_boosting = boosting

func reset_exercise() -> void:
	engaged = false
	nearby_threat = false
	combat_hold = 0.0
	was_boosting = false
	for voice in voices:
		voice.stop()
