extends Node

const MIX_RATE := 22050
const POOL_SIZE := 6

var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _cache: Dictionary = {}

# Pentatonic scale frequencies (C5, D5, E5, G5, A5, C6, D6, E6)
const PENTATONIC: Array[float] = [
	523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66, 1318.51
]


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_prebuild_sounds()


func _prebuild_sounds() -> void:
	_cache["tap"] = _make_tone(640.0, 0.045, 0.16, true, 0.0)
	_cache["note"] = _make_tone(920.0, 0.038, 0.12, true, 0.0)
	_cache["erase"] = _make_tone(310.0, 0.065, 0.16, true, -90.0)
	_cache["error"] = _make_double_tone(210.0, 165.0, 0.16, 0.24)
	_cache["unit"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.50], 0.055, 0.24, 0.22)
	_cache["win"] = _make_arpeggio([523.25, 659.25, 783.99, 987.77, 1046.50, 1318.51], 0.075, 0.35, 0.24)
	for i in range(PENTATONIC.size()):
		_cache["place_%d" % i] = _make_marimba(PENTATONIC[i], 0.14, 0.24)


func _play_stream(stream: AudioStream, volume_db: float = -4.0) -> void:
	if not ThemeManager.sound_enabled or stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func play_tap() -> void:
	_play_stream(_cache.get("tap"), -8.0)


func play_note() -> void:
	_play_stream(_cache.get("note"), -10.0)


func play_erase() -> void:
	_play_stream(_cache.get("erase"), -7.0)


func play_place(streak: int = 1) -> void:
	var idx: int = clampi(streak - 1, 0, PENTATONIC.size() - 1)
	_play_stream(_cache.get("place_%d" % idx), -5.0)


func play_error() -> void:
	_play_stream(_cache.get("error"), -4.0)


func play_unit_complete() -> void:
	_play_stream(_cache.get("unit"), -3.5)


func play_win() -> void:
	_play_stream(_cache.get("win"), -2.5)


func haptic(ms: int = 18) -> void:
	if not ThemeManager.haptics_enabled:
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(ms)


func _make_tone(
	freq: float,
	duration: float,
	amp: float,
	soft: bool,
	freq_slide: float
) -> AudioStreamWAV:
	var count: int = maxi(1, int(MIX_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var progress: float = float(i) / float(count)
		var env: float = exp(-progress * 6.5) * minf(1.0, t / 0.004)
		var f: float = maxf(40.0, freq + freq_slide * progress)
		phase += TAU * f / float(MIX_RATE)
		var wave: float = sin(phase)
		if not soft:
			wave = wave * 0.75 + sin(phase * 2.0) * 0.25
		var s: int = clampi(int(wave * env * amp * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, s)
	return _wrap_wav(bytes)


func _make_marimba(freq: float, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(MIX_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var attack: float = minf(1.0, t / 0.004)
		var env: float = attack * exp(-t * 24.0)
		var overtone_env: float = attack * exp(-t * 55.0)
		var wave: float = (
			sin(TAU * freq * t) * 0.78
			+ sin(TAU * freq * 2.0 * t) * 0.16 * overtone_env
			+ sin(TAU * freq * 4.0 * t) * 0.06 * overtone_env
		)
		var s: int = clampi(int(wave * env * amp * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, s)
	return _wrap_wav(bytes)


func _make_double_tone(f1: float, f2: float, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(MIX_RATE * duration))
	var half: int = int(count / 2.0)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var local_i: int = i if i < half else (i - half)
		var f: float = f1 if i < half else f2
		var t: float = float(local_i) / float(MIX_RATE)
		var env: float = minf(1.0, t / 0.005) * exp(-t * 28.0)
		var wave: float = sin(TAU * f * t) * 0.7 + sin(TAU * f * 1.5 * t) * 0.3
		var s: int = clampi(int(wave * env * amp * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, s)
	return _wrap_wav(bytes)


func _make_arpeggio(freqs: Array, step_sec: float, tail_sec: float, amp: float) -> AudioStreamWAV:
	var total_sec: float = step_sec * float(maxi(0, freqs.size() - 1)) + tail_sec
	var count: int = maxi(1, int(MIX_RATE * total_sec))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var acc: float = 0.0
		for n in range(freqs.size()):
			var start_t: float = float(n) * step_sec
			if t >= start_t:
				var dt: float = t - start_t
				var f: float = float(freqs[n])
				var env: float = minf(1.0, dt / 0.005) * exp(-dt * 13.0)
				acc += (sin(TAU * f * dt) * 0.8 + sin(TAU * f * 2.0 * dt) * 0.2 * exp(-dt * 24.0)) * env
		acc = clampf(acc * amp * 0.55, -0.95, 0.95)
		bytes.encode_s16(i * 2, int(acc * 32767.0))
	return _wrap_wav(bytes)


func _wrap_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
