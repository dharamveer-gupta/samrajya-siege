extends Node

## Procedural synthesized 16-bit AudioStreamWAV SFX engine (zero copyrighted audio!).
## Plays war horns, sword clashes, bow twangs, cannon booms, stone collapses,
## trap snaps, build thuds, hero ability chords, and victory/defeat fanfare.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

var _players: Array = []
var _next_idx: int = 0
var _streams: Dictionary = {}
var _muted: bool = false


func _ready() -> void:
	for i in range(POOL_SIZE):
		var ap: AudioStreamPlayer = AudioStreamPlayer.new()
		ap.volume_db = -6.0
		add_child(ap)
		_players.append(ap)
	_build_all_sfx()


func play(sfx_name: String, pitch_jitter: float = 0.08, vol_db: float = -6.0) -> void:
	if _muted or not _streams.has(sfx_name):
		return
	var ap: AudioStreamPlayer = _players[_next_idx] as AudioStreamPlayer
	_next_idx = (_next_idx + 1) % POOL_SIZE
	ap.stream = _streams[sfx_name] as AudioStreamWAV
	ap.volume_db = vol_db
	ap.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	ap.play()


func set_muted(m: bool) -> void:
	_muted = m


func _build_all_sfx() -> void:
	_streams["deploy"] = _gen_tone(0.18, 220.0, 310.0, 0.35, "saw")
	_streams["rally"] = _gen_horn(0.38, 196.0, 293.6)
	_streams["sword"] = _gen_noise_burst(0.12, 0.55, 0.015)
	_streams["arrow"] = _gen_tone(0.11, 520.0, 190.0, 0.25, "tri")
	_streams["cannon"] = _gen_boom(0.42, 110.0, 32.0, 0.85)
	_streams["collapse"] = _gen_boom(0.55, 95.0, 26.0, 0.78)
	_streams["trap"] = _gen_noise_burst(0.2, 0.65, 0.04)
	_streams["build"] = _gen_tone(0.16, 150.0, 95.0, 0.45, "sq")
	_streams["hero"] = _gen_chord(0.6, [261.6, 329.6, 392.0, 523.2])
	_streams["victory"] = _gen_arpeggio(0.85, [261.6, 329.6, 392.0, 523.2])
	_streams["defeat"] = _gen_arpeggio(0.75, [293.6, 261.6, 220.0, 174.6])
	_streams["horn"] = _gen_horn(0.72, 146.8, 220.0)


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		buf.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = buf
	return wav


func _gen_tone(dur: float, f0: float, f1: float, amp: float, shape: String) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, t)
		phase += TAU * f / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * minf(1.0, t * 18.0)
		var s: float = sin(phase)
		if shape == "saw":
			s = fmod(phase / PI, 2.0) - 1.0
		elif shape == "sq":
			s = 1.0 if s >= 0.0 else -1.0
		elif shape == "tri":
			s = asin(sin(phase)) * 0.636
		out[i] = s * env * amp
	return _to_wav(out)


func _gen_noise_burst(dur: float, amp: float, attack: float) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, 1.8) * minf(1.0, t / maxf(0.01, attack / dur))
		var white: float = randf_range(-1.0, 1.0)
		prev = lerpf(prev, white, 0.45)
		out[i] = (white * 0.65 - prev * 0.35) * env * amp
	return _to_wav(out)


func _gen_boom(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, sqrt(t))
		phase += TAU * f / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
		var env: float = pow(1.0 - t, 1.45)
		out[i] = (sin(phase) * 0.6 + lp * 0.7) * env * amp
	return _to_wav(out)


func _gen_horn(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		p1 += TAU * f0 / float(SAMPLE_RATE)
		p2 += TAU * f1 / float(SAMPLE_RATE)
		var env: float = minf(1.0, t * 7.0) * pow(1.0 - t, 0.75)
		var s: float = (sin(p1) + 0.45 * sin(p1 * 2.0) + 0.55 * sin(p2) + 0.25 * sin(p2 * 2.0)) * 0.22
		out[i] = s * env
	return _to_wav(out)


func _gen_chord(dur: float, freqs: Array) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t * 12.0) * pow(1.0 - t, 1.1)
		var sum: float = 0.0
		for f in freqs:
			sum += sin(TAU * float(f) * sec)
		out[i] = (sum / float(freqs.size())) * 0.45 * env
	return _to_wav(out)


func _gen_arpeggio(dur: float, notes: Array) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var step_len: float = dur / float(notes.size())
	for i in range(n):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var idx: int = mini(notes.size() - 1, int(sec / step_len))
		var local_t: float = (sec - float(idx) * step_len) / step_len
		var f: float = float(notes[idx])
		var env: float = minf(1.0, local_t * 14.0) * (1.0 - local_t * 0.65)
		out[i] = (sin(TAU * f * sec) + 0.3 * sin(TAU * f * 2.0 * sec)) * 0.3 * env
	return _to_wav(out)
