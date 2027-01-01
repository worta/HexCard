extends Node

class_name SfxPlayer

const SAMPLE_RATE: int = 22050
const SFX_DIR: String = "res://assets/sfx"
const PROCEDURAL_COMBAT_KEYS: Array[String] = ["hit", "heavy_hit", "crit", "spell_fire", "spell_arcane", "spell_shadow"]
const MIN_KEY_COOLDOWN_MS: int = 75

var _player_pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _last_play_ms: Dictionary = {}

func _ready() -> void:
	for _i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_player_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -14.0
	add_child(_music_player)
	_build_streams()
	_load_external_overrides()

func _build_streams() -> void:
	_streams["select"] = _make_tone(420.0, 260.0, 0.06, 0.20, false)
	_streams["click"] = _make_tone(520.0, 320.0, 0.045, 0.16, false)
	_streams["draw"] = _make_noise_burst(0.08, 0.18)
	_streams["move"] = _make_tone(150.0, 95.0, 0.09, 0.28, true)
	_streams["hit"] = _make_thunk(155.0, 42.0, 0.18, 0.62, 0.18)
	_streams["heavy_hit"] = _make_thunk(112.0, 30.0, 0.30, 0.72, 0.22)
	_streams["crit"] = _make_thunk(100.0, 26.0, 0.34, 0.76, 0.20, 220.0)
	_streams["spell_fire"] = _make_whoosh(0.32, 0.42, 0.10)
	_streams["spell_arcane"] = _make_spell_chime([392.0, 587.3, 784.0], 0.36, 0.32, 0.94)
	_streams["spell_shadow"] = _make_spell_chime([196.0, 233.1, 293.7], 0.38, 0.36, 0.86)
	_streams["parry"] = _make_tone(640.0, 420.0, 0.16, 0.40, false)
	_streams["shield"] = _make_tone(330.0, 495.0, 0.18, 0.26, false)
	_streams["heal"] = _make_tone(392.0, 587.0, 0.24, 0.24, false)
	_streams["burn"] = _make_noise_burst(0.16, 0.25)
	_streams["power"] = _make_chord([220.0, 277.2, 330.0, 440.0], 0.45, 0.24)
	_streams["death"] = _make_tone(200.0, 52.0, 0.34, 0.45, true)
	_streams["devour"] = _make_tone(120.0, 48.0, 0.20, 0.38, true)
	_streams["coin"] = _make_chord([987.7, 1318.5], 0.16, 0.20)
	_streams["buy"] = _make_chord([523.2, 659.2, 783.9], 0.22, 0.22)
	_streams["event_open"] = _make_chord([196.0, 233.1, 293.7], 0.42, 0.22)
	_streams["check_pass"] = _make_chord([392.0, 493.9, 587.3], 0.34, 0.24)
	_streams["check_fail"] = _make_chord([196.0, 207.7, 146.8], 0.38, 0.26)

func _load_external_overrides() -> void:
	# Drop any CC0 .ogg or .wav into res://assets/sfx/<key>.ogg (or .wav) to override automatically
	for key in _streams.keys():
		if key in PROCEDURAL_COMBAT_KEYS:
			continue
		for ext in [".ogg", ".wav"]:
			var path := SFX_DIR.path_join(String(key) + ext)
			if ResourceLoader.exists(path):
				var res := load(path)
				if res is AudioStream:
					_streams[key] = res
					break

func play(key: String, pitch_jitter: float = 0.05) -> void:
	if not _streams.has(key):
		return
	var now_ms := Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_ms.get(key, -9999))
	if now_ms - prev_ms < MIN_KEY_COOLDOWN_MS:
		return
	_last_play_ms[key] = now_ms
	var stream: AudioStream = _streams[key]
	var pitch := randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	for p in _player_pool:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.play()
			return
	_player_pool[0].stream = stream
	_player_pool[0].pitch_scale = pitch
	_player_pool[0].play()

func play_music(path: String, target_db: float = -14.0) -> void:
	if _music_player == null or not ResourceLoader.exists(path):
		return
	var res := load(path)
	if not (res is AudioStream):
		return
	var stream := res as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if _music_player.stream == stream and _music_player.playing:
		return
	_music_player.stream = stream
	_music_player.volume_db = -34.0
	_music_player.play()
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_music_player, "volume_db", target_db, 1.2)
	else:
		_music_player.volume_db = target_db

func fade_music(target_db: float = -26.0, duration: float = 0.8) -> void:
	if _music_player == null or not _music_player.playing:
		return
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_music_player, "volume_db", target_db, duration)
	else:
		_music_player.volume_db = target_db

func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()

func _make_tone(start_hz: float, end_hz: float, duration: float, gain: float, add_noise: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var freq := lerpf(start_hz, end_hz, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var s := sin(phase)
		if add_noise:
			s = s * 0.68 + (randf() * 2.0 - 1.0) * 0.32
		var sample := clampi(int(s * env * gain * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _make_thunk(start_hz: float, end_hz: float, duration: float, gain: float, knock_mix: float, ring_hz: float = 0.0) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var ring_phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var freq := lerpf(start_hz, end_hz, pow(t, 0.55))
		phase += TAU * freq / float(SAMPLE_RATE)
		# Soft low-passed knock transient (no harsh buzz)
		var raw_n := randf() * 2.0 - 1.0
		lp += (raw_n - lp) * 0.16
		var knock_env := exp(-t * 28.0)
		var body_env := minf(1.0, t * 85.0) * pow(1.0 - t, 2.2)
		var s := sin(phase) * body_env + lp * knock_env * knock_mix
		if ring_hz > 0.0:
			ring_phase += TAU * lerpf(ring_hz, ring_hz * 0.78, t) / float(SAMPLE_RATE)
			s += sin(ring_phase) * exp(-t * 9.0) * 0.22
		data.encode_s16(i * 2, clampi(int(s * gain * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _make_whoosh(duration: float, gain: float, cutoff: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp1 := 0.0
	var lp2 := 0.0
	var sub_phase := 0.0
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var alpha := clampf(cutoff * (0.45 + 1.15 * sin(t * PI)), 0.02, 0.35)
		var raw_n := randf() * 2.0 - 1.0
		lp1 += (raw_n - lp1) * alpha
		lp2 += (lp1 - lp2) * alpha
		sub_phase += TAU * lerpf(180.0, 72.0, t) / float(SAMPLE_RATE)
		var env := sin(t * PI) * pow(1.0 - t * 0.45, 1.3)
		var s := (lp2 * 2.4 + sin(sub_phase) * 0.28) * env
		data.encode_s16(i * 2, clampi(int(s * gain * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _make_spell_chime(freqs: Array, duration: float, gain: float, bend_ratio: float = 1.0) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phases: Array[float] = []
	for _f in freqs:
		phases.append(0.0)
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var env := minf(1.0, t * 22.0) * pow(1.0 - t, 1.8)
		var s := 0.0
		for j in range(freqs.size()):
			var f := lerpf(float(freqs[j]), float(freqs[j]) * bend_ratio, t)
			phases[j] += TAU * f / float(SAMPLE_RATE)
			s += sin(phases[j])
		s /= float(maxi(1, freqs.size()))
		data.encode_s16(i * 2, clampi(int(s * env * gain * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _make_noise_burst(duration: float, gain: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var env := sin(t * PI) * (1.0 - t * 0.5)
		var s := (randf() * 2.0 - 1.0) * env * gain
		data.encode_s16(i * 2, clampi(int(s * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _make_chord(freqs: Array, duration: float, gain: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var env := minf(1.0, t * 12.0) * (1.0 - t)
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * float(i) / float(SAMPLE_RATE))
		s /= float(maxi(1, freqs.size()))
		data.encode_s16(i * 2, clampi(int(s * env * gain * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
