extends Node
## Procedural audio engine for EDGEFALL: zero external audio assets, 100% synthesized.
## Core combat sounds are pre-rendered one per frame via `_warm_queue` so fights never hitch;
## elemental spells, UI cues, combos, and the optional synth battle groove are lazy-cached on demand.

const RATE := 22050
const VOICES := 16
const KB_STEP := 3      # hit sounds are quantized in knockback steps of 3 m/s
const DEFAULT_DB := -3.5
const MUSIC_DB := -16.5
const MUSIC_STEP_SAMPLES := 2450   # 135.0 BPM exact 16th-note at 22050 Hz

# Rising C-major pentatonic scale for combo_ping(1..12)
const COMBO_NOTES := [
	523.25, 587.33, 659.25, 783.99, 880.00, 1046.50,
	1174.66, 1318.51, 1567.98, 1760.00, 2093.00, 2349.32,
]

var muted := false

var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV
var _music_want := false
var _cache := {}
var _rng := RandomNumberGenerator.new()       # deterministic RNG for buffer synthesis
var _play_rng := RandomNumberGenerator.new()  # runtime RNG for subtle organic pitch variation
var _warm_queue: Array[Callable] = []


func _init() -> void:
	_rng.seed = 99
	_play_rng.seed = 1337
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = DEFAULT_DB
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = MUSIC_DB
	add_child(_music_player)
	# Pre-render core match sounds one per frame so the first hit never hitches
	for special in [false, true]:
		_warm_queue.append(swing.bind(special, true))
		_warm_queue.append(jump.bind(special, true))
		_warm_queue.append(beep.bind(special, true))
		_warm_queue.append(end.bind(special, true))
		for on_you in [false, true]:
			for k in range(0, 61, KB_STEP):
				_warm_queue.append(hit.bind(float(k), special, on_you, true))
	_warm_queue.append(ko.bind(true))


func _enter_tree() -> void:
	if _music_want and not muted and _can_play_music():
		if _music_stream == null:
			_music_stream = _build_music()
		_music_player.stream = _music_stream
		if not _music_player.playing:
			_music_player.play()


func _process(_dt: float) -> void:
	if not _warm_queue.is_empty():
		_warm_queue.pop_front().call()


func warmed() -> bool:
	return _warm_queue.is_empty()


# ---------- core combat & match sounds (strict API compatibility) ----------

func swing(special: bool, silent := false) -> void:
	_play(silent, "swing%s" % special, 0.06, -4.0, 1.2, func(buf: PackedFloat32Array) -> void:
		if special:
			_noise(buf, 0.29, 0.44, "band", 520.0, 3600.0, 0.0, 0.032)
			_noise(buf, 0.25, 0.34, "low", 580.0, 130.0, 0.008, 0.028)
			_fm(buf, 430.0, 860.0, 3.01, 2.2, 0.25, 0.21, 0.16, 0.015, 0.022)
			_tone(buf, "sine", 185.0, 82.0, 0.18, 0.17, 0.01, 0.014)
		else:
			_noise(buf, 0.17, 0.34, "band", 740.0, 2900.0, 0.0, 0.020)
			_noise(buf, 0.14, 0.25, "low", 480.0, 155.0, 0.005, 0.016)
			_tone(buf, "sine", 245.0, 112.0, 0.11, 0.10, 0.008, 0.010))


func hit(kb: float, special: bool, on_you: bool, silent := false) -> void:
	var k := clampi(roundi(kb / KB_STEP) * KB_STEP, 0, 60)
	var drive := 1.45 if (special or k > 20) else 1.25
	var vol_db := -2.0 if k > 20 else -3.0
	_play(silent, "hit%d%s%s" % [k, special, on_you], 0.055, vol_db, drive, func(buf: PackedFloat32Array) -> void:
		var power := clampf(float(k) / 45.0, 0.0, 1.0)
		var v := minf(0.95, 0.38 + k * 0.016)
		# 1. Meaty sub-bass punch with warm harmonics
		_tone(buf, "warm", (138.0 if special else 178.0) + power * 24.0, 38.0, 0.16 + k * 0.0045, v * 0.84, 0.0, 0.001)
		if k >= 12:
			_tone(buf, "sine", 92.0, 30.0, 0.20 + power * 0.14, 0.24 + power * 0.34, 0.0, 0.002)
		# 2. Crisp transient crack + solid body smack
		_noise(buf, 0.042, v * 0.62, "high", 1800.0, 4400.0, 0.0, 0.0005)
		_noise(buf, 0.085, v * 0.56, "low", 3400.0, 350.0, 0.0, 0.001)
		# 3. Special electric / arcane bite
		if special:
			_fm(buf, 520.0 + power * 180.0, 195.0, 2.73, 4.4, 0.35, 0.15 + power * 0.10, 0.24 + power * 0.16, 0.004, 0.001)
			_tone(buf, "saw", 255.0, 82.0, 0.11, 0.17, 0.0, 0.001)
		# 4. Receiving damage body thump
		if on_you:
			_tone(buf, "pulse", 118.0, 48.0, 0.16, 0.21, 0.0, 0.001)
		# 5. Heavy launch (> 20 m/s): soaring metallic ring + supersonic air-blast
		if k > 20:
			var heavy := clampf(float(k - 20) / 40.0, 0.15, 1.0)
			_fm(buf, 980.0 + heavy * 260.0, 460.0, 2.76, 2.2, 0.14, 0.28 + heavy * 0.18, 0.18 + heavy * 0.20, 0.018, 0.002)
			_tone(buf, "triangle", 1480.0 + heavy * 320.0, 920.0, 0.24 + heavy * 0.14, 0.12 + heavy * 0.12, 0.022, 0.003)
			_noise(buf, 0.26 + heavy * 0.18, 0.28 + heavy * 0.24, "band", 440.0, 2900.0 + heavy * 1100.0, 0.020, 0.024))


func jump(air: bool, silent := false) -> void:
	_play(silent, "jump%s" % air, 0.05, -5.0, 1.1, func(buf: PackedFloat32Array) -> void:
		if air:
			_tone(buf, "sine", 390.0, 860.0, 0.11, 0.18, 0.0, 0.003)
			_tone(buf, "triangle", 780.0, 1340.0, 0.10, 0.09, 0.012, 0.004)
			_noise(buf, 0.075, 0.18, "band", 1200.0, 3400.0, 0.0, 0.008)
		else:
			_tone(buf, "warm", 215.0, 490.0, 0.095, 0.17, 0.0, 0.003)
			_noise(buf, 0.055, 0.16, "low", 680.0, 210.0, 0.0, 0.003))


func ko(silent := false) -> void:
	_play(silent, "ko", 0.0, -2.0, 1.55, func(buf: PackedFloat32Array) -> void:
		# Massive blast-zone sub drop
		_tone(buf, "warm", 115.0, 26.0, 0.95, 0.72, 0.0, 0.003)
		_tone(buf, "sine", 68.0, 22.0, 1.05, 0.55, 0.02, 0.010)
		# Initial explosive crack + roaring shockwave sweep
		_noise(buf, 0.15, 0.62, "high", 2600.0, 620.0, 0.0, 0.001)
		_noise(buf, 1.05, 0.68, "low", 1450.0, 65.0, 0.010, 0.012)
		_noise(buf, 0.62, 0.30, "band", 1800.0, 220.0, 0.035, 0.028)
		# Heroic stadium-chime sting ringing above the blast
		_fm(buf, 587.33, 587.33, 2.0, 1.5, 0.08, 0.54, 0.24, 0.048, 0.004)
		_fm(buf, 880.0, 880.0, 2.0, 1.35, 0.06, 0.60, 0.22, 0.078, 0.004)
		_tone(buf, "triangle", 1174.66, 1174.66, 0.52, 0.14, 0.108, 0.005))


func beep(hi: bool, silent := false) -> void:
	_play(silent, "beep%s" % hi, 0.0, -3.5, 1.2, func(buf: PackedFloat32Array) -> void:
		if hi:
			# FIGHT!: punchy heroic A-major power chord burst
			_chord(buf, "warm", [440.0, 659.25, 880.0], 0.36, 0.18, 0.0, 0.003, 0.003)
			_tone(buf, "pulse", 1108.73, 1108.73, 0.32, 0.09, 0.008, 0.004)
			_noise(buf, 0.06, 0.22, "high", 2200.0, 4800.0, 0.0, 0.001)
		else:
			# 3, 2, 1: crisp warm synth countdown blip
			_tone(buf, "warm", 440.0, 440.0, 0.13, 0.22, 0.0, 0.002)
			_tone(buf, "triangle", 880.0, 880.0, 0.09, 0.10, 0.0, 0.002)
			_noise(buf, 0.015, 0.14, "high", 2400.0, 4200.0, 0.0, 0.001))


func end(won: bool, silent := false) -> void:
	_play(silent, "end%s" % won, 0.0, -3.0, 1.25, func(buf: PackedFloat32Array) -> void:
		if won:
			# Triumphant rising hero fanfare + warm C-major resolve chord
			var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
			for i in notes.size():
				var d := i * 0.115
				var last := i == notes.size() - 1
				var len_s := 0.56 if last else 0.19
				_tone(buf, "warm", notes[i], notes[i], len_s, 0.22, d, 0.004)
				_tone(buf, "triangle", notes[i] * 2.0, notes[i] * 2.0, len_s * 0.75, 0.07, d + 0.004, 0.005)
			_chord(buf, "warm", [261.63, 523.25, 659.25, 783.99], 0.62, 0.13, 0.345, 0.012, 0.004)
		else:
			# Dramatic descending C-minor defeat cadence
			var notes: Array[float] = [392.00, 349.23, 311.13, 261.63]
			for i in notes.size():
				var d := i * 0.155
				var last := i == notes.size() - 1
				var len_s := 0.64 if last else 0.23
				_tone(buf, "warm", notes[i], notes[i] * (0.985 if last else 1.0), len_s, 0.20, d, 0.006)
			_chord(buf, "triangle", [130.81, 196.00, 311.13], 0.68, 0.14, 0.465, 0.018, 0.003))


# ---------- on-demand sound palette (lazy-cached, zero warm-up cost) ----------

## Distinct procedural audio for moves & spells across all 7 fighters (accepts snake_case or display names).
func cast(spell: String, silent := false) -> void:
	var norm := _norm_spell(spell)
	var heavy_cast := norm in ["cube_drop", "grenade", "card_explosion", "rr_bang", "kickslam"]
	var vol_db := -2.5 if heavy_cast else -3.5
	var drive := 1.45 if heavy_cast else 1.3
	var fn := func(buf: PackedFloat32Array) -> void:
		match norm:
			"fireball":
				_tone(buf, "warm", 190.0, 56.0, 0.14, 0.48, 0.0, 0.002)
				_noise(buf, 0.30, 0.56, "band", 340.0, 1950.0, 0.005, 0.024)
				_noise(buf, 0.34, 0.46, "low", 1150.0, 180.0, 0.0, 0.014)
				_noise(buf, 0.18, 0.24, "high", 2800.0, 5200.0, 0.020, 0.010)
			"icicles":
				_tone(buf, "warm", 145.0, 48.0, 0.12, 0.42, 0.0, 0.002)
				_fm(buf, 1680.0, 1520.0, 2.41, 2.2, 0.15, 0.24, 0.26, 0.008, 0.001)
				_fm(buf, 2240.0, 2060.0, 2.76, 1.9, 0.10, 0.22, 0.22, 0.030, 0.001)
				_fm(buf, 2980.0, 2740.0, 3.17, 1.6, 0.08, 0.20, 0.18, 0.052, 0.001)
				_noise(buf, 0.18, 0.38, "high", 3600.0, 6800.0, 0.006, 0.004)
			"arcane_pop":
				_tone(buf, "sine", 280.0, 920.0, 0.045, 0.42, 0.0, 0.001)
				_fm(buf, 840.0, 260.0, 2.5, 3.2, 0.20, 0.11, 0.36, 0.020, 0.001)
				_noise(buf, 0.06, 0.44, "band", 1200.0, 4200.0, 0.016, 0.002)
			"mana_burst":
				_tone(buf, "warm", 170.0, 52.0, 0.18, 0.54, 0.0, 0.002)
				_fm(buf, 420.0, 1180.0, 2.0, 3.0, 0.30, 0.22, 0.32, 0.006, 0.012)
				_tone(buf, "triangle", 1320.0, 1760.0, 0.16, 0.16, 0.024, 0.010)
				_noise(buf, 0.18, 0.38, "band", 650.0, 3400.0, 0.004, 0.010)
			"mana_shot":
				_fm(buf, 1480.0, 220.0, 1.5, 4.2, 0.40, 0.15, 0.44, 0.0, 0.001)
				_tone(buf, "pulse", 880.0, 160.0, 0.13, 0.28, 0.0, 0.001)
				_noise(buf, 0.055, 0.34, "high", 2600.0, 5800.0, 0.0, 0.001)
			"rippling_fire":
				_noise(buf, 0.22, 0.46, "band", 420.0, 2100.0, 0.0, 0.024)
				_noise(buf, 0.24, 0.42, "band", 1600.0, 520.0, 0.085, 0.024)
				_noise(buf, 0.36, 0.36, "low", 950.0, 220.0, 0.0, 0.014)
				_fm(buf, 310.0, 540.0, 2.02, 2.2, 0.60, 0.26, 0.22, 0.010, 0.018)
			"water_stream":
				_noise(buf, 0.30, 0.56, "band", 900.0, 3200.0, 0.0, 0.014)
				_noise(buf, 0.28, 0.38, "high", 2400.0, 5200.0, 0.006, 0.018)
				_noise(buf, 0.24, 0.34, "low", 820.0, 280.0, 0.0, 0.012)
				_fm(buf, 360.0, 680.0, 1.49, 1.8, 0.40, 0.18, 0.18, 0.008, 0.010)
			"thunder_ball":
				_fm(buf, 620.0, 210.0, 3.71, 7.5, 1.2, 0.14, 0.38, 0.0, 0.001)
				_fm(buf, 940.0, 340.0, 4.13, 6.0, 0.8, 0.16, 0.30, 0.052, 0.002)
				_tone(buf, "saw", 120.0, 96.0, 0.30, 0.24, 0.010, 0.014)
				_noise(buf, 0.20, 0.36, "high", 3200.0, 7200.0, 0.004, 0.003)
			"magic_missile":
				_fm(buf, 784.0, 1174.66, 2.0, 1.6, 0.20, 0.12, 0.26, 0.0, 0.004)
				_fm(buf, 1174.66, 1567.98, 2.0, 1.4, 0.15, 0.15, 0.24, 0.044, 0.004)
				_noise(buf, 0.18, 0.26, "band", 1600.0, 4200.0, 0.005, 0.018)
			"blast_off":
				_tone(buf, "warm", 155.0, 34.0, 0.30, 0.68, 0.0, 0.002)
				_noise(buf, 0.10, 0.56, "high", 2200.0, 700.0, 0.0, 0.001)
				_noise(buf, 0.36, 0.58, "low", 1600.0, 140.0, 0.008, 0.012)
				_fm(buf, 280.0, 960.0, 1.5, 2.4, 0.60, 0.28, 0.24, 0.015, 0.024)
			"grasping_hand":
				_tone(buf, "warm", 105.0, 42.0, 0.32, 0.52, 0.0, 0.020)
				_fm(buf, 233.08, 164.81, 1.414, 3.8, 1.2, 0.30, 0.28, 0.015, 0.024)
				_noise(buf, 0.28, 0.34, "band", 950.0, 320.0, 0.010, 0.028)
			# --- The Bender ---
			"stone":
				# Deep rocky rumble + granite fracture crunch
				_tone(buf, "warm", 118.0, 34.0, 0.24, 0.64, 0.0, 0.002)
				_tone(buf, "sine", 74.0, 28.0, 0.30, 0.42, 0.014, 0.006)
				_noise(buf, 0.075, 0.56, "band", 1400.0, 520.0, 0.0, 0.001)
				_noise(buf, 0.24, 0.48, "low", 920.0, 140.0, 0.012, 0.008)
				_fm(buf, 290.0, 115.0, 2.37, 4.2, 0.80, 0.12, 0.24, 0.004, 0.001)
			"rime":
				# Sparkling crystalline shatter + icy snap
				_noise(buf, 0.045, 0.42, "high", 4200.0, 7600.0, 0.0, 0.0005)
				_fm(buf, 2093.0, 1980.0, 2.76, 2.4, 0.12, 0.18, 0.26, 0.0, 0.001)
				_fm(buf, 2793.8, 2660.0, 3.17, 1.9, 0.08, 0.16, 0.22, 0.024, 0.001)
				_tone(buf, "triangle", 3520.0, 3135.9, 0.14, 0.13, 0.042, 0.001)
				_noise(buf, 0.16, 0.28, "band", 2800.0, 5400.0, 0.005, 0.006)
			"cinder":
				# Fiery roar + crackling ember bursts
				_tone(buf, "warm", 210.0, 62.0, 0.15, 0.46, 0.0, 0.002)
				_noise(buf, 0.28, 0.56, "band", 480.0, 2400.0, 0.004, 0.018)
				_noise(buf, 0.30, 0.44, "low", 1300.0, 210.0, 0.0, 0.010)
				_noise(buf, 0.032, 0.40, "high", 3400.0, 6600.0, 0.018, 0.0005)
				_noise(buf, 0.028, 0.34, "high", 3800.0, 7000.0, 0.072, 0.0005)
				_fm(buf, 420.0, 690.0, 2.13, 3.1, 0.70, 0.16, 0.18, 0.008, 0.008)
			"gust":
				# Sweeping airy wind vortex whoosh
				_noise(buf, 0.24, 0.54, "band", 620.0, 3800.0, 0.0, 0.022)
				_noise(buf, 0.22, 0.36, "band", 2600.0, 720.0, 0.055, 0.024)
				_noise(buf, 0.18, 0.24, "high", 2400.0, 5200.0, 0.010, 0.016)
				_tone(buf, "sine", 340.0, 780.0, 0.17, 0.16, 0.008, 0.018)
			# --- Spider-Guy ---
			"silk":
				# Crisp pressurized silk thwip!
				_tone(buf, "sine", 420.0, 1950.0, 0.038, 0.36, 0.0, 0.0005)
				_noise(buf, 0.055, 0.58, "high", 2600.0, 6800.0, 0.004, 0.0005)
				_noise(buf, 0.095, 0.52, "band", 1200.0, 4600.0, 0.006, 0.003)
				_fm(buf, 1180.0, 480.0, 1.5, 2.6, 0.20, 0.085, 0.26, 0.012, 0.001)
			"zip":
				# Taut high-tech silk reel whine & anchor snap
				_noise(buf, 0.032, 0.48, "high", 3000.0, 6400.0, 0.0, 0.0005)
				_tone(buf, "warm", 190.0, 95.0, 0.08, 0.28, 0.0, 0.001)
				_fm(buf, 480.0, 1860.0, 2.0, 2.8, 0.60, 0.22, 0.32, 0.008, 0.006)
				_tone(buf, "triangle", 760.0, 2240.0, 0.20, 0.18, 0.012, 0.008)
				_noise(buf, 0.23, 0.44, "band", 950.0, 4800.0, 0.006, 0.012)
			# --- Master Captain Guy ---
			"carbine":
				# Punchy crisp tactical rifle snap + metallic bolt action
				_noise(buf, 0.032, 0.68, "high", 2200.0, 6400.0, 0.0, 0.0004)
				_noise(buf, 0.095, 0.56, "band", 1800.0, 360.0, 0.0, 0.0005)
				_tone(buf, "warm", 220.0, 52.0, 0.085, 0.54, 0.0, 0.0005)
				_fm(buf, 1650.0, 1280.0, 3.41, 3.2, 0.40, 0.042, 0.22, 0.036, 0.0005)
				_noise(buf, 0.025, 0.34, "band", 2400.0, 900.0, 0.068, 0.0005)
			"arc_pistol":
				# Charged sci-fi plasma bolt zap + sub punch
				_fm(buf, 2100.0, 260.0, 2.5, 5.2, 0.45, 0.18, 0.42, 0.0, 0.0008)
				_tone(buf, "pulse", 1320.0, 190.0, 0.16, 0.28, 0.0, 0.001)
				_tone(buf, "warm", 165.0, 48.0, 0.14, 0.46, 0.004, 0.001)
				_noise(buf, 0.08, 0.38, "high", 3200.0, 7200.0, 0.0, 0.001)
			"grenade":
				# Metallic pin/casing clink + deep explosive blast
				_fm(buf, 2480.0, 2120.0, 3.73, 2.6, 0.30, 0.055, 0.26, 0.0, 0.0005)
				_noise(buf, 0.065, 0.62, "high", 2800.0, 900.0, 0.032, 0.0005)
				_tone(buf, "warm", 140.0, 28.0, 0.36, 0.72, 0.030, 0.001)
				_noise(buf, 0.38, 0.64, "low", 1600.0, 95.0, 0.034, 0.006)
				_noise(buf, 0.20, 0.36, "band", 2200.0, 420.0, 0.038, 0.004)
			"arc_blade":
				# Resonant electric plasma blade hum-slash
				_fm(buf, 340.0, 1180.0, 3.02, 4.6, 1.10, 0.22, 0.38, 0.0, 0.004)
				_tone(buf, "saw", 180.0, 440.0, 0.20, 0.24, 0.005, 0.006)
				_noise(buf, 0.22, 0.48, "band", 800.0, 4400.0, 0.0, 0.012)
				_noise(buf, 0.14, 0.32, "high", 3600.0, 7000.0, 0.024, 0.004)
			# --- Cube Guy ---
			"cube_place":
				# Heavy resonant stone block thump-clack
				_tone(buf, "warm", 155.0, 52.0, 0.12, 0.56, 0.0, 0.001)
				_fm(buf, 540.0, 290.0, 2.23, 2.8, 0.30, 0.068, 0.34, 0.018, 0.0005)
				_noise(buf, 0.055, 0.44, "band", 1600.0, 620.0, 0.0, 0.001)
				_tone(buf, "triangle", 820.0, 410.0, 0.045, 0.20, 0.022, 0.0005)
			"chip":
				# Sharp stone chisel strike
				_fm(buf, 1920.0, 980.0, 3.57, 4.4, 0.50, 0.085, 0.38, 0.0, 0.0004)
				_noise(buf, 0.042, 0.56, "high", 2800.0, 6600.0, 0.0, 0.0004)
				_tone(buf, "warm", 240.0, 76.0, 0.09, 0.44, 0.0, 0.001)
				_noise(buf, 0.095, 0.30, "band", 2200.0, 750.0, 0.016, 0.003)
			"burrow":
				# Subterranean seismic dirt & rock rumble
				_tone(buf, "warm", 86.0, 32.0, 0.34, 0.58, 0.0, 0.014)
				_noise(buf, 0.34, 0.60, "low", 720.0, 120.0, 0.0, 0.018)
				_noise(buf, 0.26, 0.40, "band", 380.0, 1250.0, 0.015, 0.020)
				_tone(buf, "sine", 145.0, 58.0, 0.11, 0.36, 0.15, 0.002)
			"bounce":
				# Heavy springy hydraulic/stone launch
				_tone(buf, "warm", 115.0, 460.0, 0.19, 0.54, 0.0, 0.002)
				_fm(buf, 220.0, 720.0, 2.0, 2.4, 0.35, 0.18, 0.30, 0.006, 0.004)
				_noise(buf, 0.13, 0.38, "band", 650.0, 2800.0, 0.0, 0.006)
				_tone(buf, "sine", 95.0, 42.0, 0.08, 0.36, 0.0, 0.001)
			"cube_drop":
				# Massive meteoric stone anvil slam
				_tone(buf, "warm", 125.0, 24.0, 0.48, 0.80, 0.0, 0.001)
				_tone(buf, "sine", 68.0, 22.0, 0.52, 0.58, 0.012, 0.004)
				_fm(buf, 420.0, 140.0, 2.76, 5.0, 0.60, 0.24, 0.36, 0.0, 0.0005)
				_noise(buf, 0.11, 0.66, "high", 2400.0, 780.0, 0.0, 0.0005)
				_noise(buf, 0.46, 0.64, "low", 1450.0, 75.0, 0.008, 0.006)
			# --- Restless Gambler ---
			"poker_chips":
				# Crisp ceramic/clay casino chip clink-clatter-flick!
				_noise(buf, 0.018, 0.48, "high", 3400.0, 7200.0, 0.0, 0.0003)
				_noise(buf, 0.048, 0.36, "band", 1500.0, 4400.0, 0.002, 0.001)
				_fm(buf, 3180.0, 3040.0, 2.76, 3.0, 0.35, 0.068, 0.34, 0.006, 0.0003)
				_fm(buf, 4420.0, 4260.0, 1.63, 1.8, 0.20, 0.048, 0.22, 0.006, 0.0003)
				_fm(buf, 3620.0, 3480.0, 2.41, 2.5, 0.30, 0.058, 0.28, 0.030, 0.0003)
				_noise(buf, 0.012, 0.26, "high", 3800.0, 7400.0, 0.029, 0.0003)
				_fm(buf, 2940.0, 2820.0, 2.87, 2.2, 0.25, 0.052, 0.22, 0.056, 0.0003)
				_noise(buf, 0.012, 0.22, "high", 3200.0, 6800.0, 0.054, 0.0003)
			"card_uppercut":
				# Rapid playing-card riffle flutter (frrrt!) + sharp rising paper-razor slice
				for i in 6:
					var d := i * 0.013
					var f_cut := 1800.0 + float(i) * 440.0
					_noise(buf, 0.018, 0.34, "band", f_cut, f_cut * 1.45, d, 0.0004)
					_tone(buf, "triangle", 520.0 + float(i) * 140.0, 260.0 + float(i) * 70.0, 0.014, 0.14, d, 0.0004)
				_tone(buf, "warm", 180.0, 460.0, 0.12, 0.28, 0.042, 0.008)
				_noise(buf, 0.16, 0.50, "band", 900.0, 5800.0, 0.046, 0.010)
				_noise(buf, 0.12, 0.42, "high", 3600.0, 7800.0, 0.052, 0.004)
				_fm(buf, 780.0, 2460.0, 2.14, 2.8, 0.45, 0.14, 0.28, 0.048, 0.004)
			"kickslam":
				# Heavy athletic martial whoosh + deep sub-bass heel impact slam
				_noise(buf, 0.13, 0.46, "band", 480.0, 3100.0, 0.0, 0.012)
				_noise(buf, 0.10, 0.32, "low", 720.0, 190.0, 0.004, 0.008)
				_tone(buf, "warm", 142.0, 28.0, 0.34, 0.78, 0.048, 0.001)
				_tone(buf, "sine", 76.0, 24.0, 0.38, 0.54, 0.052, 0.004)
				_noise(buf, 0.048, 0.62, "high", 2200.0, 6200.0, 0.048, 0.0004)
				_noise(buf, 0.30, 0.58, "low", 1500.0, 95.0, 0.050, 0.004)
				_fm(buf, 410.0, 150.0, 2.37, 3.6, 0.40, 0.14, 0.24, 0.048, 0.0005)
			"card_splash":
				# Dramatic cascading deck-fountain flutter + rising shimmery gold whoosh
				for i in 8:
					var d := i * 0.020
					var f_cut := 1600.0 + float(i) * 460.0
					_noise(buf, 0.022, 0.30, "band", f_cut, f_cut * 1.4, d, 0.0005)
					_noise(buf, 0.012, 0.20, "high", 3200.0 + float(i) * 350.0, 6800.0, d + 0.003, 0.0004)
				_tone(buf, "warm", 175.0, 390.0, 0.22, 0.26, 0.010, 0.016)
				_noise(buf, 0.30, 0.46, "band", 520.0, 4600.0, 0.015, 0.024)
				_noise(buf, 0.26, 0.30, "high", 3000.0, 7200.0, 0.030, 0.020)
				var gold_notes: Array[float] = [1046.50, 1318.51, 1567.98, 1975.53, 2093.00]
				for i in gold_notes.size():
					var gd := 0.045 + i * 0.034
					_fm(buf, gold_notes[i], gold_notes[i], 2.0, 1.5, 0.12, 0.18 + i * 0.015, 0.16, gd, 0.002)
			"card_explosion":
				# Booming concussive deck blast + spraying razor-card flutter + sparkling gold chime tail
				_tone(buf, "warm", 138.0, 26.0, 0.42, 0.80, 0.0, 0.001)
				_tone(buf, "sine", 72.0, 22.0, 0.48, 0.56, 0.008, 0.004)
				_noise(buf, 0.085, 0.66, "high", 2800.0, 780.0, 0.0, 0.0004)
				_noise(buf, 0.42, 0.64, "low", 1700.0, 85.0, 0.006, 0.005)
				var spray_times: Array[float] = [0.032, 0.056, 0.084, 0.114, 0.148, 0.184, 0.222]
				for i in spray_times.size():
					var sd := spray_times[i]
					var sf := 2000.0 + float(i) * 420.0
					_noise(buf, 0.024, 0.34 - i * 0.025, "band", sf, sf * 1.5, sd, 0.0004)
					_fm(buf, 1320.0 + float(i) * 180.0, 2480.0 + float(i) * 160.0, 2.21, 2.2, 0.3, 0.036, 0.16, sd, 0.0005)
				var chime_notes: Array[float] = [1567.98, 2093.00, 2637.02, 3135.96]
				for i in chime_notes.size():
					var cd := 0.095 + i * 0.042
					_fm(buf, chime_notes[i], chime_notes[i], 2.0, 1.6, 0.10, 0.24 + i * 0.02, 0.16, cd, 0.002)
			"roulette_table":
				# Rapid spinning wooden roulette wheel clacks + whistling heavy table drop
				var clack_times: Array[float] = [0.0, 0.026, 0.054, 0.084, 0.116, 0.152, 0.192]
				for i in clack_times.size():
					var cd := clack_times[i]
					var cf := 1780.0 - float(i) * 55.0
					_fm(buf, cf, cf * 0.56, 2.31, 2.8, 0.30, 0.024, 0.30, cd, 0.0003)
					_noise(buf, 0.014, 0.26, "band", 2300.0, 950.0, cd, 0.0003)
				_tone(buf, "sine", 1260.0, 240.0, 0.26, 0.24, 0.11, 0.012)
				_tone(buf, "triangle", 630.0, 140.0, 0.25, 0.12, 0.11, 0.012)
				_noise(buf, 0.28, 0.44, "band", 2400.0, 380.0, 0.12, 0.020)
				_noise(buf, 0.26, 0.34, "low", 920.0, 160.0, 0.14, 0.016)
			"slot_machine":
				# Classic rapid mechanical slot-reel clicks + bright 3-note casino jackpot arpeggio
				for i in 7:
					var td := i * 0.024
					var tf := 1120.0 + float(i % 3) * 140.0
					_fm(buf, tf, tf * 0.55, 3.17, 3.2, 0.30, 0.018, 0.26, td, 0.0003)
					_noise(buf, 0.009, 0.24, "high", 3000.0, 6600.0, td, 0.0002)
				var arp: Array[float] = [1046.50, 1318.51, 1567.98]
				for i in arp.size():
					var ad := 0.172 + i * 0.062
					var last := i == arp.size() - 1
					_fm(buf, arp[i], arp[i], 2.0, 2.2, 0.15, 0.30 if last else 0.19, 0.26, ad, 0.002)
					_tone(buf, "triangle", arp[i] * 2.0, arp[i] * 2.0, 0.22 if last else 0.14, 0.10, ad + 0.003, 0.002)
			"rr_click":
				_synth_rr_click(buf)
			"rr_bang":
				_synth_rr_bang(buf)
			_:
				_fm(buf, 520.0, 980.0, 2.0, 2.4, 0.30, 0.18, 0.30, 0.0, 0.008)
				_noise(buf, 0.16, 0.28, "band", 900.0, 3000.0, 0.0, 0.014)
	_play(silent, "cast_" + norm, 0.055, vol_db, drive, fn)


## Solid stone footstep / heavy landing thud.
func land(hard: bool = false, silent := false) -> void:
	_play(silent, "land%s" % hard, 0.06, -3.5 if hard else -6.5, 1.2, func(buf: PackedFloat32Array) -> void:
		if hard:
			_tone(buf, "warm", 132.0, 36.0, 0.14, 0.54, 0.0, 0.001)
			_noise(buf, 0.11, 0.44, "low", 1400.0, 180.0, 0.0, 0.001)
			_noise(buf, 0.05, 0.24, "band", 900.0, 2400.0, 0.004, 0.002)
		else:
			_tone(buf, "sine", 112.0, 48.0, 0.065, 0.30, 0.0, 0.001)
			_noise(buf, 0.048, 0.22, "low", 900.0, 220.0, 0.0, 0.001))


## Dark arcane snare lock-on snap when Grasping Hand catches a fighter.
func grab(silent := false) -> void:
	_play(silent, "grab", 0.04, -3.0, 1.35, func(buf: PackedFloat32Array) -> void:
		_tone(buf, "warm", 140.0, 58.0, 0.14, 0.50, 0.0, 0.001)
		_fm(buf, 310.0, 620.0, 2.41, 3.6, 0.40, 0.18, 0.32, 0.008, 0.002)
		_noise(buf, 0.055, 0.44, "high", 2000.0, 5200.0, 0.0, 0.001)
		_tone(buf, "pulse", 220.0, 440.0, 0.12, 0.16, 0.015, 0.003))


## Powerful throw launch impulse & ripping air tear.
func throw_sfx(silent := false) -> void:
	_play(silent, "throw", 0.05, -2.5, 1.35, func(buf: PackedFloat32Array) -> void:
		_tone(buf, "warm", 195.0, 46.0, 0.16, 0.58, 0.0, 0.001)
		_noise(buf, 0.24, 0.56, "band", 460.0, 3500.0, 0.004, 0.012)
		_noise(buf, 0.075, 0.46, "high", 2200.0, 5600.0, 0.0, 0.001)
		_fm(buf, 540.0, 1280.0, 2.0, 2.4, 0.25, 0.18, 0.22, 0.012, 0.006))


## Crisp tactile menu navigation click.
func ui_move(silent := false) -> void:
	_play(silent, "ui_move", 0.0, -7.5, 1.05, func(buf: PackedFloat32Array) -> void:
		_tone(buf, "triangle", 720.0, 920.0, 0.036, 0.24, 0.0, 0.001)
		_noise(buf, 0.010, 0.16, "high", 2800.0, 5400.0, 0.0, 0.0005))


## Crisp satisfying menu confirm chime.
func ui_confirm(silent := false) -> void:
	_play(silent, "ui_confirm", 0.0, -5.5, 1.1, func(buf: PackedFloat32Array) -> void:
		_tone(buf, "warm", 587.33, 587.33, 0.09, 0.22, 0.0, 0.002)
		_tone(buf, "warm", 880.0, 880.0, 0.16, 0.24, 0.048, 0.002)
		_tone(buf, "triangle", 1760.0, 1760.0, 0.12, 0.08, 0.052, 0.003))


## Rising pentatonic sparkle chime as combo count climbs.
func combo_ping(count: int, silent := false) -> void:
	var c := clampi(count, 1, COMBO_NOTES.size())
	var f: float = COMBO_NOTES[c - 1]
	_play(silent, "combo_%d" % c, 0.0, -6.0, 1.1, func(buf: PackedFloat32Array) -> void:
		_fm(buf, f, f, 2.0, 1.5, 0.10, 0.18 + c * 0.01, 0.26, 0.0, 0.002)
		_tone(buf, "triangle", f * 1.5, f * 1.5, 0.13, 0.10, 0.014, 0.003)
		if c >= 4:
			_tone(buf, "sine", f * 2.0, f * 2.0, 0.20, 0.11, 0.024, 0.004))


## Resonant cyan energy shield absorption hum when Master Captain Guy's barrier soaks a hit.
func barrier_hit(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_fm(buf, 520.0, 390.0, 2.0, 2.8, 0.40, 0.20, 0.36, 0.0, 0.002)
		_chord(buf, "sine", [440.0, 659.25, 880.0], 0.19, 0.14, 0.004, 0.004, 0.005)
		_noise(buf, 0.08, 0.28, "band", 1400.0, 3800.0, 0.0, 0.002)
		_tone(buf, "warm", 140.0, 68.0, 0.11, 0.32, 0.0, 0.001)
	_play(silent, "barrier_hit", 0.05, -3.5, 1.2, fn)


## Dramatic crystalline-electric shield shatter when Master Captain Guy's barrier breaks.
func barrier_break(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_noise(buf, 0.14, 0.62, "high", 3200.0, 7600.0, 0.0, 0.0005)
		_fm(buf, 2640.0, 1420.0, 2.76, 4.2, 0.40, 0.26, 0.34, 0.0, 0.0005)
		_fm(buf, 1980.0, 960.0, 3.17, 3.6, 0.30, 0.24, 0.28, 0.028, 0.0008)
		_fm(buf, 1480.0, 620.0, 2.41, 3.2, 0.20, 0.24, 0.24, 0.058, 0.001)
		_tone(buf, "saw", 640.0, 95.0, 0.34, 0.28, 0.010, 0.002)
		_tone(buf, "warm", 150.0, 34.0, 0.32, 0.56, 0.0, 0.001)
		_noise(buf, 0.28, 0.38, "band", 4400.0, 1100.0, 0.020, 0.006)
	_play(silent, "barrier_break", 0.02, -2.5, 1.4, fn)


## Sharp eerie sixth-sense danger chime for Spider-Guy's Hunch trigger.
func hunch_ping(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_fm(buf, 1567.98, 1661.22, 2.414, 2.6, 0.18, 0.22, 0.30, 0.0, 0.0008)
		_tone(buf, "sine", 2217.46, 2349.32, 0.20, 0.20, 0.012, 0.002)
		_tone(buf, "triangle", 3135.96, 3135.96, 0.14, 0.10, 0.026, 0.002)
		_noise(buf, 0.08, 0.18, "high", 4600.0, 7800.0, 0.0, 0.002)
	_play(silent, "hunch_ping", 0.02, -4.5, 1.1, fn)


## Chunky stone block placement thump-click for Cube Guy's blocks.
func block_place(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_tone(buf, "warm", 150.0, 50.0, 0.12, 0.56, 0.0, 0.001)
		_fm(buf, 580.0, 310.0, 2.23, 2.6, 0.25, 0.065, 0.34, 0.015, 0.0005)
		_noise(buf, 0.05, 0.42, "band", 1700.0, 650.0, 0.0, 0.001)
		_tone(buf, "triangle", 920.0, 480.0, 0.04, 0.18, 0.018, 0.0005)
	_play(silent, "block_place", 0.06, -3.5, 1.25, fn)


## Crumbling stone block shatter burst when a placed block is destroyed.
func block_break(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_noise(buf, 0.055, 0.62, "high", 2600.0, 6400.0, 0.0, 0.0005)
		_tone(buf, "warm", 135.0, 38.0, 0.18, 0.56, 0.0, 0.001)
		_fm(buf, 680.0, 320.0, 2.71, 3.4, 0.40, 0.075, 0.30, 0.008, 0.0005)
		_fm(buf, 520.0, 240.0, 2.39, 3.0, 0.30, 0.070, 0.24, 0.044, 0.0005)
		_fm(buf, 410.0, 190.0, 2.57, 2.6, 0.30, 0.065, 0.18, 0.082, 0.0005)
		_noise(buf, 0.24, 0.46, "low", 1400.0, 180.0, 0.010, 0.004)
	_play(silent, "block_break", 0.06, -3.0, 1.35, fn)


## Mechanical casino slot-reel spin resolving into a bright major triad chime (or dazzling 777 jackpot fanfare).
func slot_spin(jackpot := false, silent := false) -> void:
	var vol_db := -2.5 if jackpot else -3.5
	var drive := 1.35 if jackpot else 1.2
	var fn := func(buf: PackedFloat32Array) -> void:
		if jackpot:
			# Accelerated reel ticks + 7-7-7 lock bells
			for i in 5:
				var td := i * 0.022
				_fm(buf, 1220.0 + float(i) * 90.0, 660.0, 3.17, 3.0, 0.30, 0.016, 0.24, td, 0.0003)
				_noise(buf, 0.008, 0.22, "high", 3200.0, 6800.0, td, 0.0002)
			var locks: Array[float] = [783.99, 1046.50, 1318.51]
			for i in locks.size():
				var ld := 0.050 + i * 0.042
				_fm(buf, locks[i], locks[i], 2.0, 2.4, 0.20, 0.16, 0.24, ld, 0.001)
			# Dazzling cascading 777 jackpot fanfare arpeggio
			var fanfare: Array[float] = [1046.50, 1318.51, 1567.98, 1975.53, 2093.00, 2637.02, 3135.96]
			for i in fanfare.size():
				var fd := 0.175 + i * 0.048
				var last := i == fanfare.size() - 1
				_fm(buf, fanfare[i], fanfare[i], 2.0, 2.2, 0.14, 0.46 if last else 0.26, 0.22, fd, 0.002)
				_tone(buf, "triangle", fanfare[i] * 0.5, fanfare[i] * 0.5, 0.42 if last else 0.20, 0.10, fd + 0.003, 0.003)
			# Triumphant golden casino resolve chord
			_chord(buf, "warm", [261.63, 523.25, 659.25, 783.99, 1046.50], 0.58, 0.12, 0.38, 0.010, 0.004)
			# Cascading ceramic/metallic coin payout shower
			var coin_freqs: Array[float] = [3320.0, 3980.0, 3560.0, 4420.0, 3780.0, 4860.0, 3440.0, 4240.0, 4680.0, 5120.0]
			for i in coin_freqs.size():
				var cd := 0.24 + i * 0.056
				var cf := coin_freqs[i]
				_fm(buf, cf, cf * 0.97, 2.76, 2.4, 0.20, 0.058, 0.18 - i * 0.008, cd, 0.0003)
				_noise(buf, 0.010, 0.16, "high", 4000.0, 7600.0, cd, 0.0003)
		else:
			# Decelerating mechanical reel ticks
			var ticks: Array[float] = [0.0, 0.020, 0.042, 0.068, 0.098, 0.132]
			for i in ticks.size():
				var td := ticks[i]
				var tf := 1180.0 + float(i % 3) * 140.0
				_fm(buf, tf, tf * 0.54, 3.17, 3.0, 0.30, 0.018, 0.26, td, 0.0003)
				_noise(buf, 0.009, 0.22, "high", 3000.0, 6600.0, td, 0.0002)
			# Bright C-major triad chime resolution
			var triad: Array[float] = [1046.50, 1318.51, 1567.98]
			for i in triad.size():
				var ad := 0.162 + i * 0.060
				var last := i == triad.size() - 1
				_fm(buf, triad[i], triad[i], 2.0, 2.0, 0.14, 0.34 if last else 0.20, 0.24, ad, 0.002)
				_tone(buf, "triangle", triad[i] * 2.0, triad[i] * 2.0, 0.24 if last else 0.14, 0.09, ad + 0.003, 0.002)
			_chord(buf, "warm", [523.25, 659.25, 783.99], 0.34, 0.11, 0.282, 0.008, 0.003)
	_play(silent, "slot_spin_%s" % jackpot, 0.02, vol_db, drive, fn)


## Crisp metallic revolver cylinder spin ticks + sharp dry hammer CLICK! (Russian Roulette).
func rr_click(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_synth_rr_click(buf)
	_play(silent, "rr_click", 0.03, -3.0, 1.25, fn)


## Thunderous high-caliber magnum gunshot crack + massive sub-bass boom + triumphant golden brass ring!
func rr_bang(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		_synth_rr_bang(buf)
	_play(silent, "rr_bang", 0.025, -2.0, 1.5, fn)


## Heavy wooden/brass roulette table smash + cascading ceramic chip scatter clatter!
func roulette_crash(silent := false) -> void:
	var fn := func(buf: PackedFloat32Array) -> void:
		# Massive wooden/brass table impact smash
		_tone(buf, "warm", 128.0, 26.0, 0.38, 0.78, 0.0, 0.001)
		_tone(buf, "sine", 68.0, 22.0, 0.42, 0.52, 0.008, 0.004)
		_noise(buf, 0.065, 0.58, "high", 2600.0, 6200.0, 0.0, 0.0004)
		_noise(buf, 0.16, 0.64, "band", 1650.0, 340.0, 0.0, 0.0004)
		_noise(buf, 0.34, 0.58, "low", 1350.0, 90.0, 0.006, 0.004)
		# Brass roulette rim clang
		_fm(buf, 620.0, 285.0, 2.76, 4.6, 0.55, 0.28, 0.34, 0.004, 0.0005)
		_fm(buf, 1180.0, 940.0, 3.17, 2.8, 0.30, 0.22, 0.20, 0.012, 0.0005)
		# Cascading ceramic casino chip scatter clatter
		var chip_times: Array[float] = [0.048, 0.072, 0.095, 0.124, 0.156, 0.192, 0.232, 0.278, 0.328, 0.384]
		var chip_freqs: Array[float] = [3260.0, 3840.0, 2980.0, 4320.0, 3520.0, 4120.0, 2860.0, 3680.0, 4480.0, 3140.0]
		for i in chip_times.size():
			var cd := chip_times[i]
			var cf := chip_freqs[i]
			var cvol := 0.28 - float(i) * 0.018
			_fm(buf, cf, cf * 0.96, 2.72 + float(i % 3) * 0.08, 2.6, 0.25, 0.056, cvol, cd, 0.0003)
			_noise(buf, 0.011, cvol * 0.85, "high", 3400.0, 7200.0, cd, 0.0003)
	_play(silent, "roulette_crash", 0.04, -2.5, 1.4, fn)


func _synth_rr_click(buf: PackedFloat32Array) -> void:
	# Metallic revolver cylinder spin ratchet ticks
	var spin_times: Array[float] = [0.0, 0.018, 0.038, 0.060, 0.086, 0.116]
	for i in spin_times.size():
		var sd := spin_times[i]
		var sf := 3420.0 + float(i % 3) * 340.0
		_fm(buf, sf, sf * 0.62, 3.83, 3.4, 0.40, 0.015, 0.22, sd, 0.0002)
		_noise(buf, 0.007, 0.24, "high", 4400.0, 7800.0, sd, 0.0002)
	# Sharp sear snap + dry metallic hammer CLICK!
	_noise(buf, 0.012, 0.48, "high", 3200.0, 7400.0, 0.168, 0.0002)
	_fm(buf, 2850.0, 1420.0, 3.41, 4.2, 0.50, 0.026, 0.36, 0.168, 0.0002)
	_noise(buf, 0.018, 0.56, "high", 2600.0, 6800.0, 0.184, 0.0002)
	_fm(buf, 2140.0, 960.0, 2.93, 3.8, 0.30, 0.048, 0.44, 0.184, 0.0002)
	_tone(buf, "triangle", 620.0, 280.0, 0.025, 0.24, 0.184, 0.0003)


func _synth_rr_bang(buf: PackedFloat32Array) -> void:
	# Split-second steel firing pin snap
	_fm(buf, 2600.0, 1400.0, 3.41, 3.6, 0.40, 0.014, 0.34, 0.0, 0.0002)
	# Thunderous high-caliber magnum gunshot crack + massive sub-bass boom
	_noise(buf, 0.075, 0.85, "high", 2600.0, 7800.0, 0.010, 0.0002)
	_noise(buf, 0.22, 0.72, "band", 2400.0, 340.0, 0.010, 0.0003)
	_tone(buf, "warm", 155.0, 24.0, 0.46, 0.88, 0.010, 0.0005)
	_tone(buf, "sine", 82.0, 20.0, 0.52, 0.64, 0.014, 0.002)
	_noise(buf, 0.52, 0.66, "low", 1900.0, 72.0, 0.012, 0.002)
	# Triumphant golden brass ring cutting through the smoke (D major)
	_fm(buf, 587.33, 587.33, 2.0, 2.4, 0.35, 0.50, 0.24, 0.052, 0.006)
	_fm(buf, 880.00, 880.00, 2.0, 2.0, 0.28, 0.54, 0.22, 0.072, 0.006)
	_fm(buf, 1174.66, 1174.66, 2.0, 1.6, 0.15, 0.56, 0.18, 0.092, 0.006)
	_chord(buf, "warm", [293.66, 440.00, 587.33, 739.99], 0.46, 0.11, 0.060, 0.012, 0.004)


# ---------- procedural battle groove & mute controls ----------

## Toggle the optional low-volume procedural retro-fantasy battle synth loop.
func set_music(on: bool) -> void:
	_music_want = on
	if not on:
		if _music_player.playing:
			_music_player.stop()
		return
	if _music_stream == null:
		_music_stream = _build_music()
	_music_player.stream = _music_stream
	if not muted and _can_play_music() and not _music_player.playing:
		_music_player.play()


## Alias for set_music(on) for caller convenience.
func set_music_playing(on: bool) -> void:
	set_music(on)


## Toggle global audio mute (SFX + battle music). Returns the new muted state.
func toggle_mute() -> bool:
	muted = not muted
	if muted:
		for p in _players:
			if p.playing:
				p.stop()
		if _music_player.playing:
			_music_player.stop()
	elif _music_want and _can_play_music():
		if _music_stream == null:
			_music_stream = _build_music()
		_music_player.stream = _music_stream
		if not _music_player.playing:
			_music_player.play()
	return muted


func _can_play_music() -> bool:
	return _music_player.is_inside_tree() and DisplayServer.get_name() != "headless"


func _norm_spell(spell: String) -> String:
	var s := spell.to_lower().strip_edges()
	for ch: String in ["←", "→", "↑", "↓"]:
		s = s.replace(ch, "")
	s = s.strip_edges().replace("-", "_").replace(" ", "_")
	while s.contains("__"):
		s = s.replace("__", "_")
	s = s.trim_suffix("_")
	# Preserve exact Wizard-Ranger spell keys first
	match s:
		"fireball", "icicles", "arcane_pop", "mana_burst", "mana_shot", "rippling_fire":
			return s
		"water_stream", "thunder_ball", "magic_missile", "blast_off", "grasping_hand":
			return s
	# Restless Gambler (checked before generic chip/kick keywords so POKER CHIPS & KICKSLAM never collide)
	match s:
		"poker_chips", "card_uppercut", "kickslam", "card_splash", "card_explosion":
			return s
		"roulette_table", "slot_machine", "rr_click", "rr_bang":
			return s
	if s.contains("poker") or s.contains("chip_throw") or s.contains("chips"):
		return "poker_chips"
	if s.contains("card_uppercut") or s.contains("uppercut"):
		return "card_uppercut"
	if s.contains("kickslam") or s.contains("kick_slam"):
		return "kickslam"
	if s.contains("card_splash") or s.contains("splash"):
		return "card_splash"
	if s.contains("card_explosion") or s.contains("explosion") or s.contains("deck_blast"):
		return "card_explosion"
	if s.contains("roulette_table") or s.contains("table"):
		return "roulette_table"
	if s.contains("slot_machine") or s.contains("slot"):
		return "slot_machine"
	if s.contains("rr_bang") or s.contains("magnum") or s.contains("revolver_bang"):
		return "rr_bang"
	if s.contains("rr_click") or s.contains("russian_roulette") or s.contains("roulette"):
		return "rr_click"
	if s.contains("card"):
		return "card_uppercut"
	# Cube Guy (check specific compound names before generic keywords)
	if s.contains("cube_drop") or s.contains("orbital") or s.contains("meteor") or s.contains("comet"):
		return "cube_drop"
	if s.contains("chip") or s.contains("dig"):
		return "chip"
	if s.contains("burrow"):
		return "burrow"
	if s.contains("bounce"):
		return "bounce"
	if s.contains("slab") or s.contains("stair") or s.contains("block") or s.contains("cube"):
		return "cube_place"
	# Master Captain Guy
	if s.contains("arc_blade") or s.contains("blade"):
		return "arc_blade"
	if s.contains("arc_pistol") or s.contains("arc_shot") or s.contains("pistol"):
		return "arc_pistol"
	if s.contains("carbine") or s.contains("burst") or s.contains("stock"):
		return "carbine"
	if s.contains("grenade") or s.contains("frag") or s.contains("cling"):
		return "grenade"
	if s.contains("thrust"):
		return "blast_off"
	# Spider-Guy
	if s.contains("silk") or s.contains("web") or s.contains("snare") or s.contains("reel") or s.contains("tripline"):
		return "silk"
	if s.contains("zip") or s.contains("tether") or s.contains("swing"):
		return "zip"
	# The Bender (check rime before root so RIME ROOT -> rime)
	if s.contains("rime") or s.contains("ice") or s.contains("frost") or s.contains("sleet"):
		return "rime"
	if s.contains("cinder") or s.contains("sear") or s.contains("scorch") or s.contains("ember"):
		return "cinder"
	if s.contains("gust") or s.contains("gale") or s.contains("wind") or s.contains("updraft") or s.contains("kick"):
		return "gust"
	if s.contains("stone") or s.contains("quarry") or s.contains("pillar") or s.contains("earth") or s.contains("root") or s.contains("brick") or s.contains("ground_pound") or s.contains("shockwave"):
		return "stone"
	return s


# ---------- voice playback & synthesis ----------

func _play(silent: bool, key: String, pitch_jitter: float, vol_db: float, drive: float, build: Callable) -> void:
	if not _cache.has(key):
		var buf := PackedFloat32Array()
		build.call(buf)
		_cache[key] = _to_wav(buf, drive, false)
	if silent or muted:
		return
	var voice: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			voice = p
			break
	if voice == null:
		voice = _players[0]
		var best_pos := -1.0
		for p in _players:
			var pos := p.get_playback_position()
			if pos > best_pos:
				best_pos = pos
				voice = p
	voice.stream = _cache[key]
	voice.volume_db = vol_db
	voice.pitch_scale = _play_rng.randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	if voice.is_inside_tree():
		voice.play()


func _grow(buf: PackedFloat32Array, n: int) -> void:
	if buf.size() < n:
		var old := buf.size()
		buf.resize(n)
		for i in range(old, n):
			buf[i] = 0.0


## Synthesize a gliding tone with micro-attack and exponential decay.
## Shapes: "sine", "triangle", "square", "saw", "pulse", "warm" (fundamental + 2nd + 3rd harmonic).
func _tone(buf: PackedFloat32Array, type: String, f0: float, f1: float, dur: float, vol: float, delay := 0.0, attack := 0.002) -> void:
	if vol <= 0.0001 or dur <= 0.001:
		return
	var start := maxi(0, int(delay * RATE))
	var n := int((dur + 0.015) * RATE)
	_grow(buf, start + n)
	f0 = maxf(20.0, f0)
	f1 = maxf(20.0, f1)
	var step_count := maxi(1, int(dur * RATE))
	var steps := float(step_count)
	var f := f0
	var g := vol
	var f_mul := pow(f1 / f0, 1.0 / steps)
	var g_mul := pow(minf(0.0005, vol * 0.01) / vol, 1.0 / steps)
	var att_n := maxi(1, int(attack * RATE))
	var inv_att := 1.0 / float(att_n)
	var phase := 0.0
	var shape := 0
	if type == "triangle": shape = 1
	elif type == "square": shape = 2
	elif type == "saw": shape = 3
	elif type == "pulse": shape = 4
	elif type == "warm": shape = 5
	for i in n:
		phase += f / RATE
		if phase >= 1.0:
			phase -= 1.0
		var s: float
		if shape == 0:
			s = sin(phase * TAU)
		elif shape == 1:
			s = 4.0 * absf(phase - 0.5) - 1.0
		elif shape == 2:
			s = 1.0 if phase < 0.5 else -1.0
		elif shape == 3:
			s = 2.0 * phase - 1.0
		elif shape == 4:
			s = 1.0 if phase < 0.25 else -0.3333
		else:
			var a := phase * TAU
			var s1 := sin(a)
			var c1 := cos(a)
			s = s1 * 0.80 + (2.0 * s1 * c1) * 0.26 + s1 * (3.0 - 4.0 * s1 * s1) * 0.08
		var env := g * (float(i) * inv_att if i < att_n else 1.0)
		buf[start + i] += s * env
		if i < step_count:
			f *= f_mul
			g *= g_mul


## 2-operator FM voice: metallic chimes, electric arcs, ice crystals, and arcane shimmers in one fast loop.
func _fm(buf: PackedFloat32Array, f0: float, f1: float, mod_ratio: float, idx0: float, idx1: float, dur: float, vol: float, delay := 0.0, attack := 0.001) -> void:
	if vol <= 0.0001 or dur <= 0.001:
		return
	var start := maxi(0, int(delay * RATE))
	var n := int((dur + 0.015) * RATE)
	_grow(buf, start + n)
	f0 = maxf(20.0, f0)
	f1 = maxf(20.0, f1)
	var step_count := maxi(1, int(dur * RATE))
	var steps := float(step_count)
	var f := f0
	var g := vol
	var idx := idx0
	var f_mul := pow(f1 / f0, 1.0 / steps)
	var g_mul := pow(minf(0.0005, vol * 0.01) / vol, 1.0 / steps)
	var idx_step := (idx1 - idx0) / steps
	var att_n := maxi(1, int(attack * RATE))
	var inv_att := 1.0 / float(att_n)
	var c_phase := 0.0
	var m_phase := 0.0
	for i in n:
		c_phase += f / RATE
		m_phase += (f * mod_ratio) / RATE
		if c_phase >= 1.0:
			c_phase -= floorf(c_phase)
		if m_phase >= 1.0:
			m_phase -= floorf(m_phase)
		var s := sin(c_phase * TAU + idx * sin(m_phase * TAU))
		var env := g * (float(i) * inv_att if i < att_n else 1.0)
		buf[start + i] += s * env
		if i < step_count:
			f *= f_mul
			g *= g_mul
			idx += idx_step


## Sweeping filtered noise: "low" (2-pole warm rumble), "high" (crisp transient crack), "band" (air-cut whoosh).
func _noise(buf: PackedFloat32Array, dur: float, vol: float, filter: String, f0: float, f1: float, delay := 0.0, attack := 0.002) -> void:
	if vol <= 0.0001 or dur <= 0.001:
		return
	var start := maxi(0, int(delay * RATE))
	var n := int((dur + 0.015) * RATE)
	_grow(buf, start + n)
	f0 = clampf(f0, 25.0, RATE * 0.45)
	f1 = clampf(f1, 25.0, RATE * 0.45)
	var step_count := maxi(1, int(dur * RATE))
	var steps := float(step_count)
	var fc := f0
	var g := vol
	var f_mul := pow(f1 / f0, 1.0 / steps)
	var g_mul := pow(minf(0.0005, vol * 0.01) / vol, 1.0 / steps)
	var att_n := maxi(1, int(attack * RATE))
	var inv_att := 1.0 / float(att_n)
	var mode := 0 if filter == "low" else (2 if filter == "high" else 1)
	var lo1 := 0.0
	var lo2 := 0.0
	var w := TAU / RATE
	for i in n:
		var x := _rng.randf() * 2.0 - 1.0
		var s: float
		if mode == 0:
			var a := minf(0.95, w * fc)
			lo1 += a * (x - lo1)
			lo2 += a * (lo1 - lo2)
			s = lo2 * 1.15
		elif mode == 2:
			var a := minf(0.95, w * fc)
			lo1 += a * (x - lo1)
			s = (x - lo1) * 0.85
		else:
			var a1 := minf(0.95, w * minf(fc * 1.45, RATE * 0.45))
			var a2 := minf(0.95, w * (fc * 0.68))
			lo1 += a1 * (x - lo1)
			lo2 += a2 * (x - lo2)
			s = (lo1 - lo2) * 1.75
		var env := g * (float(i) * inv_att if i < att_n else 1.0)
		buf[start + i] += s * env
		if i < step_count:
			fc *= f_mul
			g *= g_mul


## Layered harmonic chord helper with subtle chorus detuning for warmth.
func _chord(buf: PackedFloat32Array, type: String, freqs: Array, dur: float, vol: float, delay := 0.0, attack := 0.006, detune := 0.003) -> void:
	for i in freqs.size():
		var f: float = freqs[i]
		var spread := (1.0 - detune) if (i % 2 == 0) else (1.0 + detune)
		_tone(buf, type, f * spread, f * spread, dur, vol, delay, attack)


# ---------- procedural retro-fantasy battle groove (lazy-built once) ----------

func _build_music() -> AudioStreamWAV:
	const STEPS := 64   # 4 bars of 16th notes (Am -> F -> G -> Em/E)
	var total := STEPS * MUSIC_STEP_SAMPLES
	var buf := PackedFloat32Array()
	buf.resize(total)
	for i in total:
		buf[i] = 0.0

	var bass_roots: Array[float] = [110.0, 87.31, 98.00, 82.41]          # A2, F2, G2, E2
	var turnaround: Array[float] = [98.00, 110.00, 123.47, 164.81]
	var arp_chords := [
		[220.0, 261.63, 329.63, 440.0, 329.63, 261.63, 392.0, 329.63],   # Am7
		[174.61, 220.0, 261.63, 349.23, 261.63, 220.0, 329.63, 261.63],  # Fmaj7
		[196.00, 246.94, 293.66, 392.00, 293.66, 246.94, 349.23, 293.66],# G6/7
		[164.81, 196.00, 246.94, 329.63, 246.94, 293.66, 329.63, 392.00],# Em7 turnaround
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 404

	for step in STEPS:
		var bar := step >> 4
		var sub := step & 15
		var start := step * MUSIC_STEP_SAMPLES

		# 1. Punchy synth kick on downbeats + energetic syncopation
		if sub == 0 or sub == 6 or sub == 8 or (sub == 14 and bar == 3):
			_wrap_kick(buf, start, total, 0.34 if (sub == 0 or sub == 8) else 0.24)

		# 2. Crisp retro snare on beats 2 & 4
		if sub == 4 or sub == 12:
			_wrap_snare(buf, start, total, 0.20, rng)

		# 3. Light driving 16th hi-hats
		if sub % 2 == 0 or sub == 15:
			_wrap_hat(buf, start, total, 0.075 if (sub % 4 == 2) else 0.042, rng)

		# 4. Driving octave-bouncing synth bass
		var root := bass_roots[bar]
		var bf := root * (2.0 if (sub % 2 == 1) else 1.0)
		if bar == 3 and sub >= 12:
			bf = turnaround[sub - 12]
		var bass_vol := 0.24 if (sub % 2 == 0) else 0.16
		_wrap_synth(buf, start, total, bf, MUSIC_STEP_SAMPLES * 0.92, bass_vol, true)

		# 5. Soft sparkling fantasy arpeggio
		var chord: Array = arp_chords[bar]
		var af: float = chord[sub % chord.size()]
		if sub >= 8 and (sub % 4 == 3):
			af *= 2.0
		_wrap_synth(buf, start, total, af, MUSIC_STEP_SAMPLES * 1.45, 0.085, false)

	return _to_wav(buf, 1.15, true)


func _wrap_kick(buf: PackedFloat32Array, start: int, total: int, vol: float) -> void:
	var n := int(0.13 * RATE)
	var f := 118.0
	var f_mul := pow(40.0 / 118.0, 1.0 / float(n))
	var g := vol
	var g_mul := pow(0.002, 1.0 / float(n))
	var phase := 0.0
	for i in n:
		phase += f / RATE
		if phase >= 1.0:
			phase -= 1.0
		var idx := (start + i) % total
		buf[idx] += sin(phase * TAU) * g
		f *= f_mul
		g *= g_mul


func _wrap_snare(buf: PackedFloat32Array, start: int, total: int, vol: float, rng: RandomNumberGenerator) -> void:
	var n := int(0.11 * RATE)
	var g := vol
	var g_mul := pow(0.002, 1.0 / float(n))
	var body_g := 0.45
	var lo := 0.0
	var phase := 0.0
	for i in n:
		var x := rng.randf() * 2.0 - 1.0
		lo += 0.35 * (x - lo)
		phase += 195.0 / RATE
		if phase >= 1.0:
			phase -= 1.0
		var body := sin(phase * TAU) * body_g
		var idx := (start + i) % total
		buf[idx] += ((x - lo) * 0.9 + body) * g
		g *= g_mul
		body_g *= 0.994


func _wrap_hat(buf: PackedFloat32Array, start: int, total: int, vol: float, rng: RandomNumberGenerator) -> void:
	var n := int(0.032 * RATE)
	var g := vol
	var g_mul := pow(0.004, 1.0 / float(n))
	var lo := 0.0
	for i in n:
		var x := rng.randf() * 2.0 - 1.0
		lo += 0.62 * (x - lo)
		var idx := (start + i) % total
		buf[idx] += (x - lo) * g
		g *= g_mul


func _wrap_synth(buf: PackedFloat32Array, start: int, total: int, freq: float, length_samples: float, vol: float, is_bass: bool) -> void:
	var n := maxi(1, int(length_samples))
	var g := vol
	var g_mul := pow(0.012 if is_bass else 0.006, 1.0 / float(n))
	var att := 45 if is_bass else 80
	var inv_att := 1.0 / float(att)
	var phase := 0.0
	var step := freq / RATE
	for i in n:
		phase += step
		if phase >= 1.0:
			phase -= 1.0
		var s: float
		if is_bass:
			var a := phase * TAU
			var tri := 4.0 * absf(phase - 0.5) - 1.0
			var pulse := 1.0 if phase < 0.25 else -0.3333
			s = sin(a) * 0.50 + tri * 0.32 + pulse * 0.18
		else:
			var a := phase * TAU
			s = sin(a) * 0.72 + (4.0 * absf(phase - 0.5) - 1.0) * 0.28
		var env := g * (float(i) * inv_att if i < att else 1.0)
		var idx := (start + i) % total
		buf[idx] += s * env
		g *= g_mul


## Convert float mix buffer to 16-bit PCM WAV with warm tanh soft saturation (zero harsh clipping).
func _to_wav(buf: PackedFloat32Array, drive := 1.25, loop := false) -> AudioStreamWAV:
	var sz := buf.size()
	var bytes := PackedByteArray()
	bytes.resize(sz * 2)
	var tail := mini(24, sz)
	for i in sz:
		var x := tanh(buf[i] * drive) * 0.96
		if not loop and i >= sz - tail:
			x *= float(sz - 1 - i) / float(tail)
		bytes.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop and sz > 0:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = sz
	return w
