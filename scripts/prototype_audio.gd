extends RefCounted
## Original, deliberately replaceable prototype audio. No external recordings.
## 120 BPM, eight bars, D minor. Both stems have the same 16-second loop.
## PCM is rendered once at scene initialization rather than synthesized per frame.

const RATE: int = 22050
const BEAT: float = 0.5
const LOOP_SECONDS: float = 16.0
const CHORDS = [[50, 57, 60, 64, 65], [46, 53, 57, 60, 62], [43, 50, 53, 57, 58], [45, 52, 55, 58, 61]]
const ROOTS: Array[int] = [38, 34, 31, 33]
const ARPS = [[62, 69, 65, 64, 60, 69, 65, 64], [62, 65, 69, 60, 58, 65, 60, 57], [62, 67, 65, 69, 58, 62, 65, 57], [61, 64, 67, 70, 64, 67, 61, 57]]

static func buffer_for(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(seconds * RATE))
	return samples

static func hz(pitch: int) -> float:
	return 440.0 * pow(2.0, (float(pitch) - 69.0) / 12.0)

static func note(samples: PackedFloat32Array, start: float, duration: float, pitch: int, gain: float, voice: int, attack: float, release: float) -> void:
	var count := roundi(duration * RATE)
	var first := roundi(start * RATE)
	var frequency := hz(pitch)
	var angular_step := TAU * frequency / RATE
	for i in range(count):
		var t := float(i) / RATE
		var phase := float(i) * angular_step
		var envelope := minf(1.0, t / maxf(attack, 0.001)) * minf(1.0, maxf(0.0, duration - t) / maxf(release, 0.001))
		var value: float = 0.0
		match voice:
			0:
				# Detuned additive pad with a slow spectral swell.
				value = (sin(phase) + 0.65 * sin(phase * 1.0037) + 0.34 * sin(phase * 2.0 + sin(t * 1.5)) + 0.15 * sin(phase * 3.0)) * 0.46
				envelope *= 0.83 + 0.17 * sin(t * 1.8)
			1:
				# Glassy pluck with falling harmonic content.
				value = sin(phase) * 0.64 + sin(phase * 2.0 + 1.7 * exp(-t * 14.0) * sin(phase * 3.0)) * 0.28
				envelope *= exp(-t * 4.4)
			2:
				# Dark, pulse-like bass, band-limited additive harmonics.
				value = sin(phase) * 0.70 + sin(phase * 2.0) * 0.24 + sin(phase * 3.0) * 0.16 + sin(phase * 5.0) * 0.07
				envelope *= 0.65 + 0.35 * exp(-t * 15.0)
			3:
				# Short syncopated synth stabs.
				value = sin(phase) * 0.58 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.11 + sin(phase * 5.0) * 0.06
				envelope *= exp(-t * 6.5)
		var index := posmod(first + i, samples.size())
		samples[index] += value * gain * envelope

static func drum(samples: PackedFloat32Array, start: float, kind: int, gain: float, rng: RandomNumberGenerator) -> void:
	var duration := 0.27 if kind == 0 else (0.19 if kind == 1 else 0.085)
	var count := roundi(duration * RATE)
	var first := roundi(start * RATE)
	var last_noise: float = 0.0
	var phase: float = 0.0
	for i in range(count):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var high := (noise - last_noise) * 0.5
		last_noise = noise
		var value: float = 0.0
		match kind:
			0:
				phase += TAU * (48.0 + 110.0 * exp(-t * 42.0)) / RATE
				value = sin(phase) * exp(-t * 13.0) + 0.12 * high * exp(-t * 85.0)
			1:
				value = high * 0.78 * exp(-t * 26.0) + sin(TAU * 174.0 * t) * 0.26 * exp(-t * 30.0)
			2:
				value = high * exp(-t * 58.0)
		var edge := minf(1.0, t / 0.002) * minf(1.0, (duration - t) / 0.018)
		var index := posmod(first + i, samples.size())
		samples[index] += value * gain * edge

static func pcm(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var peak: float = 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var scale := minf(1.0, 0.85 / maxf(peak, 0.001))
	for i in range(samples.size()):
		data.encode_s16(i * 2, roundi(clampf(samples[i] * scale, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream

static func make_atmosphere() -> AudioStreamWAV:
	var samples := buffer_for(LOOP_SECONDS)
	for phrase in range(4):
		var chord: Array = CHORDS[phrase]
		var start := float(phrase) * 4.0
		note(samples, start, 4.55, ROOTS[phrase] - 12, 0.13, 0, 0.70, 0.95)
		for pitch in chord:
			note(samples, start, 4.55, int(pitch), 0.044, 0, 0.65, 1.05)
		var arp: Array = ARPS[phrase]
		# Sparse resonant pulses and their beat-aligned echo.
		for step in range(8):
			var onset := start + float(step) * BEAT + 0.125
			var pitch := int(arp[step])
			var gain := 0.072 if step % 2 == 0 else 0.037
			note(samples, onset, 0.76, pitch + 12, gain, 1, 0.009, 0.20)
			note(samples, onset + 0.375, 0.68, pitch + 12, gain * 0.28, 1, 0.012, 0.24)
	return pcm(samples, true)

static func make_combat() -> AudioStreamWAV:
	var samples := buffer_for(LOOP_SECONDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8122026
	for beat_index in range(32):
		var start := float(beat_index) * BEAT
		var phrase := int(floor(float(beat_index) / 8.0))
		var root := ROOTS[phrase]
		drum(samples, start, 0, 0.31, rng)
		if beat_index % 2 == 1:
			drum(samples, start, 1, 0.20, rng)
		drum(samples, start + 0.25, 2, 0.13, rng)
		if beat_index % 4 == 3:
			drum(samples, start + 0.375, 2, 0.065, rng)
		# Off-beat bass leaves space for each downbeat kick.
		note(samples, start + 0.125, 0.145, root, 0.28, 2, 0.007, 0.026)
		note(samples, start + 0.30, 0.19, root + (12 if beat_index % 4 == 3 else 0), 0.25, 2, 0.007, 0.028)
		var arp: Array = ARPS[phrase]
		var pitch := int(arp[beat_index % 8])
		note(samples, start + 0.125, 0.22, pitch, 0.12, 3, 0.005, 0.04)
		note(samples, start + 0.375, 0.12, pitch + 12, 0.065, 3, 0.004, 0.025)
	return pcm(samples, true)

static func make_effect(cue: StringName) -> AudioStreamWAV:
	var duration: float = 0.22
	match cue:
		&"cannon": duration = 0.145
		&"missile": duration = 0.46
		&"scan": duration = 0.85
		&"hostile_fire": duration = 0.17
		&"impact": duration = 0.13
		&"missile_hit": duration = 0.43
		&"shield_hit": duration = 0.24
		&"hull_hit": duration = 0.23
		&"explosion": duration = 0.80
		&"boost": duration = 0.55
	var samples := buffer_for(duration)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8721 + int(cue.hash())
	var phase: float = 0.0
	var low_noise: float = 0.0
	for i in range(samples.size()):
		var t := float(i) / RATE
		var u := t / duration
		var noise := rng.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, noise, 0.09)
		var high_noise := noise - low_noise
		var value: float = 0.0
		match cue:
			&"cannon":
				phase += TAU * (240.0 + 1550.0 * exp(-t * 25.0)) / RATE
				value = (sin(phase) * 0.57 + sin(phase * 2.02) * 0.19 + high_noise * 0.16) * exp(-t * 22.0)
			&"missile":
				phase += TAU * (85.0 + u * 290.0) / RATE
				value = (low_noise * 1.6 + sin(phase) * 0.38 + high_noise * 0.11) * (1.0 - u)
			&"scan":
				phase += TAU * (410.0 + u * 1100.0) / RATE
				value = (sin(phase + 0.7 * sin(TAU * 18.0 * t)) + sin(phase * 1.5) * 0.34) * sin(PI * u) * 0.46
			&"hostile_fire":
				phase += TAU * (130.0 + 650.0 * exp(-t * 20.0)) / RATE
				value = (sin(phase) * 0.65 + high_noise * 0.28) * exp(-t * 18.0)
			&"impact":
				value = (high_noise * 0.46 + sin(TAU * 470.0 * t) * 0.35 + sin(TAU * 110.0 * t) * 0.22) * exp(-t * 40.0)
			&"shield_hit":
				phase += TAU * (450.0 + 520.0 * exp(-t * 16.0)) / RATE
				value = (sin(phase) * 0.43 + sin(phase * 1.49) * 0.27 + high_noise * 0.15) * exp(-t * 13.0)
			&"hull_hit":
				value = (low_noise * 1.7 + high_noise * 0.28 + sin(TAU * 100.0 * t) * 0.30) * exp(-t * 16.0)
			&"missile_hit", &"explosion":
				phase += TAU * (35.0 + 125.0 * exp(-t * 24.0)) / RATE
				value = (sin(phase) * 0.48 + low_noise * 1.7 + high_noise * 0.2) * exp(-t * (5.0 if cue == &"explosion" else 9.0))
			&"boost":
				phase += TAU * (70.0 + u * 210.0) / RATE
				value = (low_noise * 1.4 + sin(phase) * 0.40 + high_noise * 0.08) * sin(PI * u)
		var edge := minf(1.0, t / 0.003) * minf(1.0, maxf(0.0, duration - t) / 0.035)
		samples[i] = value * edge
	return pcm(samples, false)
