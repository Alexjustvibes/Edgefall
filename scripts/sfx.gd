extends Node
## Every sound in EDGEFALL is synthesized: no audio files, same recipes as the prototype's Web Audio.
## Each sound is rendered once into a small buffer (then cached) and played from a pool of voices.

const RATE := 22050
const VOICES := 12
const KB_STEP := 3      # hit sounds are made in knockback steps of 3 m/s

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _rng := RandomNumberGenerator.new()


var _warm_queue: Array[Callable] = []


func _init() -> void:
	_rng.seed = 99
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)
	# pre-render every sound a little at a time (one per frame), so the first hit never hitches
	for special in [false, true]:
		_warm_queue.append(swing.bind(special, true))
		_warm_queue.append(jump.bind(special, true))
		_warm_queue.append(beep.bind(special, true))
		_warm_queue.append(end.bind(special, true))
		for on_you in [false, true]:
			for k in range(0, 61, KB_STEP):
				_warm_queue.append(hit.bind(float(k), special, on_you, true))
	_warm_queue.append(ko.bind(true))


func _process(_dt: float) -> void:
	if not _warm_queue.is_empty():
		_warm_queue.pop_front().call()


func warmed() -> bool:
	return _warm_queue.is_empty()


# ---------- the sounds ----------

func swing(special: bool, silent := false) -> void:
	_play(silent, "swing%s" % special, func(buf: PackedFloat32Array) -> void:
		_noise(buf, 0.28 if special else 0.16, 0.35 if special else 0.22, "band", 600.0, 3200.0 if special else 2400.0))


func hit(kb: float, special: bool, on_you: bool, silent := false) -> void:
	var k := clampi(roundi(kb / KB_STEP) * KB_STEP, 0, 60)
	_play(silent, "hit%d%s%s" % [k, special, on_you], func(buf: PackedFloat32Array) -> void:
		var v := minf(0.9, 0.35 + k * 0.02)
		_tone(buf, "sine", 140.0 if special else 190.0, 45.0, 0.18 + k * 0.006, v)
		_noise(buf, 0.08, v * 0.6, "low", 3000.0, 400.0)
		if on_you:
			_tone(buf, "square", 110.0, 55.0, 0.16, 0.12)
		if k > 20:
			_tone(buf, "triangle", 900.0, 300.0, 0.25, 0.15, 0.03))   # ringing "crack" on launch hits


func jump(air: bool, silent := false) -> void:
	_play(silent, "jump%s" % air, func(buf: PackedFloat32Array) -> void:
		_tone(buf, "sine", 420.0 if air else 300.0, 780.0 if air else 560.0, 0.09, 0.12))


func ko(silent := false) -> void:
	_play(silent, "ko", func(buf: PackedFloat32Array) -> void:
		_noise(buf, 1.1, 0.6, "low", 900.0, 60.0)
		_tone(buf, "sine", 90.0, 30.0, 0.9, 0.5))


func beep(hi: bool, silent := false) -> void:
	_play(silent, "beep%s" % hi, func(buf: PackedFloat32Array) -> void:
		var f := 880.0 if hi else 440.0
		_tone(buf, "square", f, f, 0.3 if hi else 0.12, 0.12))


func end(won: bool, silent := false) -> void:
	_play(silent, "end%s" % won, func(buf: PackedFloat32Array) -> void:
		var notes := [523.0, 659.0, 784.0, 1047.0] if won else [392.0, 330.0, 262.0, 196.0]
		for i in notes.size():
			_tone(buf, "triangle", notes[i], notes[i], 0.22, 0.18, i * 0.13))


# ---------- synthesis ----------

func _play(silent: bool, key: String, build: Callable) -> void:
	if not _cache.has(key):
		var buf := PackedFloat32Array()
		build.call(buf)
		_cache[key] = _to_wav(buf)
	if silent:
		return
	var voice: AudioStreamPlayer = _players[0]
	for p in _players:
		if not p.playing:
			voice = p
			break
	voice.stream = _cache[key]
	voice.play()


func _grow(buf: PackedFloat32Array, n: int) -> void:
	if buf.size() < n:
		var old := buf.size()
		buf.resize(n)
		for i in range(old, n):
			buf[i] = 0.0


## A tone whose pitch and volume both glide exponentially (like Web Audio's exponentialRamp).
func _tone(buf: PackedFloat32Array, type: String, f0: float, f1: float, dur: float, vol: float, delay := 0.0) -> void:
	var start := int(delay * RATE)
	var n := int((dur + 0.02) * RATE)
	_grow(buf, start + n)
	var phase := 0.0
	f1 = maxf(20.0, f1)
	var steps := dur * RATE
	var f := f0
	var g := vol
	var f_mul := pow(f1 / f0, 1.0 / steps)            # glide = multiply a little every sample
	var g_mul := pow(0.0001 / vol, 1.0 / steps)
	var shape := 2 if type == "square" else (1 if type == "triangle" else 0)
	for i in n:
		phase += f / RATE
		if phase >= 1.0:
			phase -= 1.0
		var s: float
		if shape == 2: s = 1.0 if phase < 0.5 else -1.0
		elif shape == 1: s = 4.0 * absf(phase - 0.5) - 1.0
		else: s = sin(phase * TAU)
		buf[start + i] += s * g
		if i < steps:
			f *= f_mul
			g *= g_mul


## Noise through a sweeping filter: "low" = lowpass, "band" = a band around the sweeping frequency.
func _noise(buf: PackedFloat32Array, dur: float, vol: float, filter: String, f0: float, f1: float) -> void:
	var n := int((dur + 0.02) * RATE)
	_grow(buf, n)
	var lo1 := 0.0
	var lo2 := 0.0
	var steps := dur * RATE
	var fc := f0
	var g := vol
	var f_mul := pow(f1 / f0, 1.0 / steps)
	var g_mul := pow(0.0001 / vol, 1.0 / steps)
	var low := filter == "low"
	var w := TAU / RATE
	for i in n:
		var x := _rng.randf() * 2.0 - 1.0
		var s: float
		if low:
			lo1 += minf(1.0, w * fc) * (x - lo1)          # one-pole lowpass (small-angle form)
			s = lo1
		else:
			lo1 += minf(1.0, w * minf(fc * 1.5, RATE * 0.45)) * (x - lo1)
			lo2 += minf(1.0, w * fc / 1.5) * (x - lo2)
			s = (lo1 - lo2) * 1.6
		buf[i] += s * g
		if i < steps:
			fc *= f_mul
			g *= g_mul


func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
