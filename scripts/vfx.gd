class_name Vfx
extends Node3D
## Procedural 3D combat VFX for EDGEFALL: hit sparks & shockwaves, floating 3D damage popups,
## crescent swing arcs, jump/land rings, Wizard float motes, KO sky-pillar blasts, grab runes,
## and tapered launch trails. Self-updates in _process(dt) with strict particle caps & headless safety.

const MAX_ITEMS := 220

var _items: Array = []          # active transient VFX entries
var _meshes := {}               # cached shared procedural meshes
var _trail_clock := 0.0
var _float_clock := 0.0


func _ready() -> void:
	_ensure_meshes()


func clear() -> void:
	for it: Dictionary in _items:
		var n: Node = it.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_items.clear()
	_trail_clock = 0.0
	_float_clock = 0.0


func _process(dt: float) -> void:
	if _items.is_empty():
		return
	var step := minf(dt, 0.05)
	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		it.age += step
		var life: float = it.life
		var t := clampf(it.age / life, 0.0, 1.0)
		var node: Node3D = it.node
		if not is_instance_valid(node) or it.age >= life:
			if is_instance_valid(node):
				node.queue_free()
			_items.remove_at(i)
			continue
		_update_item(it, node, step, t)


func _update_item(it: Dictionary, node: Node3D, dt: float, t: float) -> void:
	var kind: String = it.kind
	match kind:
		"spark":
			var vel: Vector3 = it.vel
			vel.y += it.grav * dt
			vel *= maxf(0.0, 1.0 - it.drag * dt)
			it.vel = vel
			node.position += vel * dt
			if vel.length_squared() > 0.002:
				node.basis = _basis_along(vel)
			var ease_out := 1.0 - t * t
			var s_len: float = lerpf(it.len0, it.len1, t)
			var s_rad: float = it.rad * maxf(0.05, ease_out)
			node.scale = Vector3(s_rad, s_rad, maxf(0.05, s_len))
			_set_alpha(it, ease_out * it.alpha)
		"ring":
			var ease_t := 1.0 - pow(1.0 - t, 3.0)
			var sc: float = lerpf(it.s0, it.s1, ease_t)
			var thick: float = lerpf(it.thick0, it.thick1, t)
			node.scale = Vector3(sc, thick, sc)
			if it.spin != 0.0:
				node.rotate_object_local(Vector3.UP, it.spin * dt)
			_set_alpha(it, pow(1.0 - t, 1.6) * it.alpha)
		"flash":
			var ease_t := 1.0 - pow(1.0 - t, 2.5)
			var sc: float = lerpf(it.s0, it.s1, ease_t)
			node.scale = Vector3.ONE * sc
			_set_alpha(it, pow(1.0 - t, 2.0) * it.alpha)
		"arc":
			var ease_t := 1.0 - pow(1.0 - t, 2.6)
			var pivot: Node3D = node
			var sweep_ang: float = lerpf(it.ang0, it.ang1, ease_t)
			var base_basis: Basis = it.base_basis
			pivot.basis = base_basis * Basis(Vector3.UP, sweep_ang)
			pivot.position = it.origin + it.forward * lerpf(it.fwd0, it.fwd1, ease_t)
			var sc: float = lerpf(it.s0, it.s1, ease_t)
			pivot.scale = Vector3(sc, it.y_scale, sc)
			var fade := clampf(t / 0.14, 0.0, 1.0) * pow(1.0 - t, 1.7)
			_set_alpha(it, fade * it.alpha)
		"puff":
			var vel: Vector3 = it.vel
			vel.y += it.grav * dt
			vel *= maxf(0.0, 1.0 - it.drag * dt)
			it.vel = vel
			node.position += vel * dt
			var ease_t := 1.0 - pow(1.0 - t, 2.0)
			var sc: float = lerpf(it.s0, it.s1, ease_t)
			node.scale = Vector3(sc, sc * it.flat, sc)
			_set_alpha(it, pow(1.0 - t, 1.45) * it.alpha)
		"mote":
			var vel: Vector3 = it.vel
			var swirl: float = it.swirl
			vel.x += cos(it.age * 7.0 + it.phase) * swirl * dt
			vel.z += sin(it.age * 7.0 + it.phase) * swirl * dt
			it.vel = vel
			node.position += vel * dt
			node.rotate_y(dt * 4.5)
			node.rotate_x(dt * 2.5)
			var pulse := sin(t * PI)
			var sc: float = it.s0 * (0.45 + 0.75 * pulse)
			node.scale = Vector3.ONE * maxf(0.02, sc)
			_set_alpha(it, pulse * it.alpha)
		"dmg":
			var vel: Vector3 = it.vel
			vel.y -= 2.2 * dt
			vel.x *= maxf(0.0, 1.0 - 3.5 * dt)
			vel.z *= maxf(0.0, 1.0 - 3.5 * dt)
			it.vel = vel
			node.position += vel * dt
			# Elastic pop-in, then steady, then fade
			var pop: float = 1.0 + sin(minf(t * 5.0, 1.0) * PI) * 0.45
			var shrink: float = 1.0 - clampf((t - 0.65) / 0.35, 0.0, 1.0) * 0.25
			node.scale = Vector3.ONE * (it.s0 * pop * shrink)
			var a := 1.0 - clampf((t - 0.52) / 0.48, 0.0, 1.0)
			var lbl := node as Label3D
			if lbl:
				var c: Color = it.col
				lbl.modulate = Color(c.r, c.g, c.b, a)
				lbl.outline_modulate = Color(0.04, 0.05, 0.1, a * 0.92)
		"pillar":
			var ease_in := clampf(t / 0.1, 0.0, 1.0)
			var ease_out := pow(1.0 - t, 1.5)
			var rad_sc: float = lerpf(it.s0, it.s1, ease_in) * (0.3 + 0.7 * ease_out)
			var len_sc: float = lerpf(it.h0, it.h1, 1.0 - pow(1.0 - t, 2.2))
			node.scale = Vector3(maxf(0.05, rad_sc), len_sc, maxf(0.05, rad_sc))
			_set_alpha(it, ease_out * it.alpha)
		"light":
			var l := node as OmniLight3D
			if l:
				l.light_energy = it.energy * pow(1.0 - t, 2.2)
		"chunk":
			var vel: Vector3 = it.vel
			vel.y += it.grav * dt
			vel *= maxf(0.0, 1.0 - it.drag * dt)
			it.vel = vel
			node.position += vel * dt
			var spv: Vector3 = it.spin_v
			node.rotate_x(spv.x * dt)
			node.rotate_y(spv.y * dt)
			node.rotate_z(spv.z * dt)
			var shrink := 1.0 - clampf((t - 0.55) / 0.45, 0.0, 1.0)
			var base_s: Vector3 = it.s_vec
			node.scale = base_s * maxf(0.03, shrink)
			_set_alpha(it, (1.0 - clampf((t - 0.6) / 0.4, 0.0, 1.0)) * it.alpha)


func _set_alpha(it: Dictionary, a: float) -> void:
	var mat: StandardMaterial3D = it.get("mat")
	if mat:
		mat.albedo_color.a = clampf(a, 0.0, 1.0)


# ---------- public VFX API ----------

## Impact burst: expanding luminous shockwave ring + directional hot sparks + 3D damage popup.
func hit_burst(pos: Vector3, dir: Vector3, kb: float, special: bool, dmg: float = 0.0) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var n_dir := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var power := clampf(kb / 16.0, 0.45, 2.4)

	# 1. Instant white-hot core flash
	var core_col := Color("#fff9e6") if not special else Color("#ffffff")
	_spawn_flash(pos, 0.15, 0.48 + power * 0.35, 0.11, core_col, 0.95)

	# 2. Expanding luminous shockwave ring oriented perpendicular to knockback direction
	var ring_col := Color("#ffd05c") if not special else Color("#5ce8ff")
	var ring_basis := _basis_from_normal(n_dir)
	_spawn_ring(pos, ring_basis, 0.18, 0.95 + power * 0.72, 0.24, 0.04, 0.22 + power * 0.05, ring_col, 0.92, 6.0)
	if special or kb >= 14.0:
		var ring2_col := Color("#ff6e24") if special else Color("#fff0b5")
		var tilt := ring_basis * Basis(Vector3.RIGHT, 0.55)
		_spawn_ring(pos, tilt, 0.12, 1.25 + power * 0.85, 0.16, 0.02, 0.28 + power * 0.05, ring2_col, 0.78, -8.0)

	# 3. Directional flying hot sparks scaled by kb
	var spark_count := clampi(int(roundf(7.0 + power * 6.5)) + (4 if special else 0), 8, 22)
	var palette: Array[Color]
	if special:
		palette = [Color("#ff6e24"), Color("#4ee6ff"), Color("#fff5d0"), Color("#d97bff")]
	else:
		palette = [Color("#ffd266"), Color("#fff6d6"), Color("#ff9c38"), Color("#ffffff")]

	var t1 := _perp(n_dir)
	var t2 := n_dir.cross(t1).normalized()
	for i in spark_count:
		var cone_spread := randf_range(0.15, 1.15)
		var az := randf() * TAU
		var s_dir := (n_dir * randf_range(0.45, 1.25) + (t1 * cos(az) + t2 * sin(az)) * cone_spread).normalized()
		var spd := randf_range(6.5, 15.0) * (0.7 + power * 0.55)
		var col: Color = palette[i % palette.size()]
		_spawn_spark(
			pos + s_dir * 0.08,
			s_dir * spd,
			0.20 + randf() * 0.24,
			0.035 + randf() * 0.025,
			0.22 + power * 0.22,
			0.05,
			col,
			0.95,
			-14.0,
			4.2
		)

	# 4. Dynamic brief impact light flash
	_spawn_light(pos, Color("#ffae4a") if not special else Color("#6be6ff"), 2.4 + power * 1.4, 5.5 + power * 2.0, 0.14)

	# 5. Floating rising 3D damage number popup (+14%)
	if dmg > 0.0:
		_spawn_damage_popup(pos + Vector3(0, 0.45, 0), n_dir, dmg, special)


## Sleek curved glowing slash/arcane energy wave in world space aligned to attack direction.
## Optional 8th parameter `fighter` selects distinct hero palettes across the full 6-fighter roster.
func swing_arc(origin: Vector3, forward: Vector3, right: Vector3, up: Vector3, dir_name: String, special: bool, wizard: bool, fighter := "") -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var f := forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var r := right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var u := up.normalized() if up.length_squared() > 0.0001 else Vector3.UP

	# Re-orthonormalize frame so Basis is always clean
	r = r - f * r.dot(f)
	if r.length_squared() < 0.0001:
		r = f.cross(u)
	if r.length_squared() < 0.0001:
		r = _perp(f)
	r = r.normalized()
	u = r.cross(f).normalized()
	# In Godot, -Z is forward, +X is right, +Y is up
	var cam_basis := Basis(r, u, -f)

	var hero := fighter if fighter != "" else ("wizard" if wizard else "hammer")
	var is_wiz := hero == "wizard"

	var roll := 0.0
	var ang0 := -1.1
	var ang1 := 1.05
	var s0 := 1.15
	var s1 := 1.65
	var y_scale := 1.0

	match dir_name:
		"left":
			roll = 0.14
			ang0 = -1.25
			ang1 = 1.15
		"right":
			roll = -0.14
			ang0 = 1.25
			ang1 = -1.15
		"up":
			roll = PI * 0.5
			ang0 = -1.15
			ang1 = 1.15
		"down":
			roll = -PI * 0.5
			ang0 = -1.15
			ang1 = 1.15
		_: # neutral: crisp diagonal slash or tight arcane thrust wave
			roll = -0.52 if not is_wiz else 0.35
			ang0 = -0.85
			ang1 = 0.85
			s0 = 0.88 if is_wiz else 1.05
			s1 = 1.35 if is_wiz else 1.55

	if special:
		s0 *= 1.18
		s1 *= 1.28

	var col_main: Color
	var col_edge: Color
	var spark_col: Color = Color("#ffffff")
	var double_arc := special or is_wiz
	match hero:
		"wizard":
			col_main = Color("#5ee8ff") if special else Color("#a98cff")
			col_edge = Color("#e87bff") if special else Color("#7ceeff")
			spark_col = Color("#7ceeff")
		"bender":
			# Jade & elemental wind-gold
			col_main = Color("#48e6a8") if special else Color("#9ef7d4")
			col_edge = Color("#ffd46b") if special else Color("#78f0ff")
			spark_col = Color("#b8ffdc")
			double_arc = true
		"spiderguy":
			# Electric neon teal & pearlescent white silk
			col_main = Color("#24f0d4") if special else Color("#c2fff5")
			col_edge = Color("#ffffff") if special else Color("#34e6cc")
			spark_col = Color("#7ff8e8")
			double_arc = true
			y_scale = 0.86
		"captain":
			# Tactical cyan plasma (Arc Blade special) / warm amber-gold rifle stock (normal)
			col_main = Color("#4be2ff") if special else Color("#ffaa44")
			col_edge = Color("#ffffff") if special else Color("#ffe6a3")
			spark_col = Color("#6beeff") if special else Color("#ffd27a")
			if special:
				s0 *= 1.12
				s1 *= 1.18
				double_arc = true
		"cube":
			# Molten gold & chiseled stone flash
			col_main = Color("#ffb838") if special else Color("#e2a93b")
			col_edge = Color("#fff2ad") if special else Color("#ff8a24")
			spark_col = Color("#ffd970")
			double_arc = true
		"gambler":
			# Velvet crimson & jackpot gold + ivory card shimmer
			col_main = Color("#ff3355") if special else Color("#ffd24a")
			col_edge = Color("#ffd24a") if special else Color("#ff3355")
			spark_col = Color("#fff6e0")
			double_arc = true
		_:
			col_main = Color("#ff8e2b") if special else Color("#ffe9ad")
			col_edge = Color("#fff5cc") if special else Color("#ffffff")
			spark_col = Color("#ffe088")

	var life := 0.22 if special else 0.16
	var arc_basis := cam_basis * Basis(Vector3.FORWARD, roll)
	_spawn_arc_mesh(origin, f, arc_basis, ang0, ang1, 0.25, 0.72 if special else 0.52, s0, s1, y_scale, life, col_main, 0.94)

	# Secondary inner/accent wave for specials, wizard casts, and hero signatures
	if double_arc:
		_spawn_arc_mesh(
			origin, f, arc_basis * Basis(Vector3.FORWARD, 0.12 if not special else -0.18),
			ang0 * 0.85, ang1 * 1.1, 0.32, 0.88 if special else 0.65,
			s0 * 0.76, s1 * 1.08, y_scale * 0.8, life * 1.12, col_edge, 0.76
		)

	# Hero accent sparks along high-energy special slashes (e.g. Arc Blade, silk whips, elemental swats, Chip Swing, Gambler shimmer)
	if (special and hero in ["captain", "bender", "spiderguy", "cube", "gambler"]) or hero == "gambler":
		var count: int = 6 if hero == "captain" else (5 if (hero == "gambler" and special) else (3 if hero == "gambler" else 4))
		for k: int in count:
			var frac: float = float(k) / float(max(1, count - 1))
			var ang: float = lerpf(ang0 * 0.6, ang1 * 0.6, frac)
			var local_d := Vector3(sin(ang), randf_range(-0.12, 0.12), -cos(ang)).normalized()
			var world_d: Vector3 = (arc_basis * local_d).normalized()
			var sc_col: Color = spark_col if k % 2 == 0 else col_edge
			if hero == "gambler" and k % 3 == 2:
				sc_col = Color("#ff3355")
			_spawn_spark(
				origin + world_d * (s0 * 0.75),
				world_d * randf_range(5.5, 10.5),
				0.18 + randf() * 0.08,
				0.032,
				0.28 if hero == "captain" else 0.22,
				0.04,
				sc_col,
				0.94,
				-4.0,
				5.0
			)
		if hero == "captain":
			_spawn_light(origin + f * 0.9, Color("#5ee8ff"), 2.8, 5.5, 0.14)
		elif hero == "gambler" and special:
			_spawn_light(origin + f * 0.9, Color("#ffd24a"), 2.6, 5.6, 0.14)


## Expanding horizontal wind/mana ring at feet on jump (brighter cyan-white double ring on air jump).
func jump_ring(pos: Vector3, air: bool) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var at := pos + Vector3(0, 0.08, 0)
	if air:
		_spawn_ring(at, Basis.IDENTITY, 0.28, 1.55, 0.22, 0.03, 0.28, Color("#7cf0ff"), 0.92, 5.0)
		_spawn_ring(at + Vector3(0, 0.08, 0), Basis.IDENTITY, 0.18, 1.15, 0.16, 0.02, 0.22, Color("#ffffff"), 0.85, -7.0)
		for i in 6:
			var a := i * TAU / 6.0 + randf() * 0.35
			var radial := Vector3(cos(a), 0.35, sin(a)).normalized()
			_spawn_mote(at + Vector3(cos(a), 0, sin(a)) * 0.35, radial * randf_range(2.2, 3.6), 0.28, 0.08, Color("#b8f7ff"), 0.9)
	else:
		_spawn_ring(at, Basis.IDENTITY, 0.25, 1.25, 0.16, 0.03, 0.22, Color("#e8f4ff"), 0.72, 2.5)


## Radial ring of expanding soft dust puffs when landing.
func land_dust(pos: Vector3, strength: float = 1.0) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var st := clampf(strength, 0.4, 2.2)
	var at := pos + Vector3(0, 0.08, 0)
	var count := clampi(int(roundf(6.0 + st * 2.5)), 6, 11)
	for i in count:
		var a := float(i) / float(count) * TAU + randf_range(-0.18, 0.18)
		var out := Vector3(cos(a), 0.0, sin(a))
		var spd := randf_range(2.2, 3.8) * (0.65 + st * 0.4)
		var vel := out * spd + Vector3(0, randf_range(0.5, 1.25) * st, 0)
		var shade := randf_range(0.84, 0.96)
		_spawn_puff(
			at + out * 0.22,
			vel,
			0.34 + randf() * 0.18,
			0.14 * (0.8 + st * 0.2),
			0.44 * (0.8 + st * 0.3),
			0.62,
			Color(shade, shade * 0.97, shade * 0.92, 1.0),
			0.55,
			false,
			-1.4,
			4.8
		)
	if st >= 0.85:
		_spawn_ring(at, Basis.IDENTITY, 0.3, 1.35 * minf(st, 1.5), 0.12, 0.02, 0.24, Color("#f2ece2"), 0.55, 0.0)


## Soft drifting violet-cyan arcane sparkle under a floating Wizard.
func float_mote(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var offset := Vector3(randf_range(-0.42, 0.42), randf_range(-0.08, 0.18), randf_range(-0.42, 0.42))
	var vel := Vector3(randf_range(-0.35, 0.35), randf_range(-1.35, -0.55), randf_range(-0.35, 0.35))
	var col := Color("#b88cff") if randf() < 0.55 else Color("#6beeff")
	_spawn_mote(pos + offset, vel, 0.36 + randf() * 0.22, randf_range(0.065, 0.11), col, 0.88)


## Convenience per-frame helper that emits float_mote at a steady rate while Wizard floats.
func float_tick(pos: Vector3, dt: float) -> void:
	if not is_inside_tree():
		return
	_float_clock -= dt
	if _float_clock <= 0.0:
		_float_clock = 0.042
		float_mote(pos)


## Dramatic massive glowing sky-pillar blast beam + double shockwave ring + starburst sparks on KO!
func ko_explosion(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()

	# Pillar aims inward/upward toward stage center so it's always dramatically visible from the arena!
	var to_center := Vector3(-pos.x, maxf(18.0, 22.0 - pos.y), -pos.z).normalized()
	var pillar_basis := _basis_from_normal(to_center)

	# 1. Massive inner white-hot blast pillar + outer glowing gold/cyan beam
	_spawn_pillar(pos, pillar_basis, 1.1, 2.1, 14.0, 58.0, 0.72, Color("#ffffff"), 0.96)
	_spawn_pillar(pos, pillar_basis, 2.2, 4.4, 12.0, 52.0, 0.85, Color("#5ce8ff"), 0.72)
	_spawn_pillar(pos, pillar_basis * Basis(Vector3.RIGHT, 0.08), 2.8, 5.4, 10.0, 44.0, 0.78, Color("#ffb845"), 0.55)

	# 2. Blinding central core flash
	_spawn_flash(pos, 0.8, 7.5, 0.34, Color("#fff7dc"), 0.98)

	# 3. Double expanding massive shockwave rings
	_spawn_ring(pos, pillar_basis, 0.9, 13.5, 1.25, 0.12, 0.62, Color("#6beeff"), 0.95, 2.2)
	_spawn_ring(pos, pillar_basis * Basis(Vector3.RIGHT, PI * 0.42), 0.7, 11.5, 1.05, 0.10, 0.68, Color("#ffcf56"), 0.88, -2.8)

	# 4. Starburst radial sparks shooting out across the sky
	var cols: Array[Color] = [Color("#ffffff"), Color("#ffcf56"), Color("#5ce8ff"), Color("#ff7b38")]
	for i in 24:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.2), randf_range(-1.0, 1.0)).normalized()
		var spd := randf_range(22.0, 48.0)
		_spawn_spark(
			pos + dir * 0.6,
			dir * spd,
			0.55 + randf() * 0.35,
			0.18 + randf() * 0.14,
			2.6 + randf() * 2.2,
			0.35,
			cols[i % cols.size()],
			0.96,
			-6.0,
			2.2
		)

	# 5. Intense flash light
	_spawn_light(pos, Color("#99e8ff"), 8.0, 32.0, 0.45)


## Violet-magenta expanding rune ring + spectral burst when Grasping Hand locks on.
func grab_pulse(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_spawn_flash(pos, 0.18, 0.95, 0.18, Color("#e4a8ff"), 0.88)
	_spawn_ring(pos, Basis.IDENTITY, 0.25, 1.85, 0.22, 0.03, 0.34, Color("#c96bff"), 0.94, 7.5)
	_spawn_ring(pos, Basis(Vector3.RIGHT, PI * 0.38), 0.22, 1.55, 0.18, 0.02, 0.30, Color("#7ce8ff"), 0.82, -8.5)
	for i in 12:
		var a := i * TAU / 12.0
		var d := Vector3(cos(a), randf_range(-0.35, 0.55), sin(a)).normalized()
		_spawn_spark(
			pos + d * 0.25,
			d * randf_range(4.5, 8.5),
			0.26 + randf() * 0.14,
			0.045,
			0.32,
			0.05,
			Color("#e580ff") if i % 2 == 0 else Color("#8eeeff"),
			0.92,
			-2.0,
			5.0
		)
	_spawn_light(pos, Color("#c76bff"), 3.2, 6.5, 0.22)


## High-speed launch trail: billowing tapered smoke puffs + blazing orange/cyan speed embers.
func trail_tick(dt: float, bodies: Array) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_trail_clock -= dt
	if _trail_clock > 0.0:
		return
	_trail_clock = 0.026

	for tb in bodies:
		if tb == null:
			continue
		var vel: Vector3 = tb.vel
		var sp := vel.length()
		var chest: Vector3 = tb.pos + Vector3(0, 1.0, 0)
		var is_launched: bool = sp > 13.0 and tb.hitstun > 0.0
		var is_blasting: bool = tb.blast_t > 0.0 and sp > 8.0
		if not is_launched and not is_blasting:
			continue

		var back := -vel.normalized() if sp > 0.01 else Vector3.BACK
		var hot := sp > 24.0
		var puff_col: Color
		var additive := false
		if is_blasting and not is_launched:
			puff_col = Color("#ffae4a")
			additive = true
		elif hot:
			puff_col = Color("#ff9f38")
			additive = true
		else:
			puff_col = Color("#f2f6ff")

		# Billowing tapered smoke/plasma puff
		var jitter := Vector3(randf_range(-0.18, 0.18), randf_range(-0.18, 0.18), randf_range(-0.18, 0.18))
		_spawn_puff(
			chest + jitter,
			back * randf_range(1.2, 3.0) + Vector3(0, randf_range(0.2, 0.9), 0),
			0.44 if hot else 0.38,
			0.26 if hot else 0.22,
			0.82 if hot else 0.68,
			1.0,
			puff_col,
			0.68 if hot else 0.56,
			additive,
			0.6,
			3.2
		)

		# Blazing directional speed embers trailing behind
		var ember_count := 2 if (hot or is_blasting) else 1
		for k in ember_count:
			var e_col := Color("#ff6e24") if (hot or is_blasting) else Color("#7ce8ff")
			if k == 1:
				e_col = Color("#ffe58a") if is_blasting else Color("#5ce8ff")
			var spread := Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
			_spawn_spark(
				chest + spread * 0.45,
				back * randf_range(4.0, 8.5) + spread * 2.5,
				0.22 + randf() * 0.16,
				0.036,
				0.34 if hot else 0.22,
				0.04,
				e_col,
				0.92,
				-3.0,
				4.0
			)


## Master Captain Guy's Barrier soak: electric cyan hexagonal energy deflection ripple.
func barrier_hit(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_spawn_flash(pos, 0.18, 0.78, 0.13, Color("#d4f9ff"), 0.86)
	var b1 := Basis(Vector3.RIGHT, PI * 0.45) * Basis(Vector3.UP, randf() * TAU)
	var b2 := Basis(Vector3.RIGHT, -PI * 0.32) * Basis(Vector3.UP, randf() * TAU)
	_spawn_ring(pos, b1, 0.24, 1.35, 0.22, 0.04, 0.26, Color("#4ee6ff"), 0.94, 5.5, "hex_ring")
	_spawn_ring(pos, b2, 0.20, 1.08, 0.16, 0.03, 0.22, Color("#b8f5ff"), 0.82, -7.0, "hex_ring")
	for i in 8:
		var a := i * TAU / 8.0 + randf() * 0.25
		var d := Vector3(cos(a), randf_range(-0.45, 0.55), sin(a)).normalized()
		_spawn_spark(
			pos + d * 0.22,
			d * randf_range(5.5, 10.5),
			0.18 + randf() * 0.10,
			0.034,
			0.26,
			0.04,
			Color("#5ce8ff") if i % 2 == 0 else Color("#ffffff"),
			0.94,
			-4.0,
			5.5
		)
	_spawn_light(pos, Color("#5ce8ff"), 2.8, 5.8, 0.16)


## Master Captain Guy's Barrier depleted: dramatic shattering cyan hex-shield rings + sparks.
func barrier_break(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_spawn_flash(pos, 0.30, 1.65, 0.20, Color("#ffffff"), 0.96)
	_spawn_ring(pos, Basis.IDENTITY, 0.32, 2.35, 0.28, 0.04, 0.34, Color("#4be6ff"), 0.96, 6.5, "hex_ring")
	_spawn_ring(pos, Basis(Vector3.RIGHT, PI * 0.46), 0.28, 2.05, 0.24, 0.03, 0.30, Color("#c8f8ff"), 0.90, -8.5, "hex_ring")
	_spawn_ring(pos, Basis(Vector3.FORWARD, PI * 0.38), 0.24, 1.85, 0.18, 0.03, 0.28, Color("#ff9c38"), 0.80, 9.0, "ring")
	for i in 14:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark(
			pos + d * 0.25,
			d * randf_range(8.0, 16.5),
			0.24 + randf() * 0.16,
			0.040,
			0.36,
			0.05,
			Color("#5ce8ff") if i % 3 != 0 else Color("#ffffff"),
			0.96,
			-9.0,
			4.2
		)
	for i in 7:
		var a := i * TAU / 7.0 + randf() * 0.3
		var d := Vector3(cos(a), randf_range(0.15, 0.85), sin(a)).normalized()
		_spawn_mote(pos + d * 0.3, d * randf_range(4.2, 8.2), 0.38 + randf() * 0.16, randf_range(0.09, 0.15),
			Color("#8ef0ff") if i % 2 == 0 else Color("#e6fbff"), 0.94)
	_spawn_light(pos, Color("#6beeff"), 4.6, 9.0, 0.26)


## Spider-Guy's Hunch: crisp electric-teal sixth-sense diamond pulse.
func hunch_flash(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_spawn_flash(pos, 0.14, 0.72, 0.16, Color("#c8fff4"), 0.90)
	_spawn_ring(pos, Basis.IDENTITY, 0.22, 1.48, 0.18, 0.02, 0.26, Color("#24f0d4"), 0.95, 9.0, "ring")
	_spawn_ring(pos, Basis(Vector3.RIGHT, PI * 0.5), 0.18, 1.22, 0.14, 0.02, 0.22, Color("#e8fff9"), 0.88, -11.0, "hex_ring")
	_spawn_mote(pos, Vector3(0, 0.6, 0), 0.28, 0.22, Color("#66ffea"), 0.95)
	for i in 6:
		var a := i * TAU / 6.0
		var d := Vector3(cos(a), 0.22 if i % 2 == 0 else -0.18, sin(a)).normalized()
		_spawn_spark(
			pos + d * 0.18,
			d * randf_range(5.5, 9.2),
			0.18 + randf() * 0.08,
			0.032,
			0.30,
			0.04,
			Color("#28f2d6") if i % 2 == 0 else Color("#ffffff"),
			0.95,
			0.0,
			5.8
		)
	_spawn_light(pos, Color("#28f0d4"), 2.8, 5.5, 0.18)


## Cube Guy's Burrow Dash entry/exit: erupting earthen dust plume + tumbling rock shards.
func burrow_plume(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var at := pos + Vector3(0, 0.08, 0)
	_spawn_ring(at, Basis.IDENTITY, 0.30, 1.75, 0.18, 0.03, 0.28, Color("#e2a93b"), 0.86, 4.0, "ring")
	for i in 7:
		var a := i * TAU / 7.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel := out * randf_range(2.2, 4.4) + Vector3(0, randf_range(1.6, 3.4), 0)
		var shade := randf_range(0.76, 0.94)
		_spawn_puff(
			at + out * 0.26,
			vel,
			0.38 + randf() * 0.18,
			0.18,
			0.54,
			0.82,
			Color(shade * 0.88, shade * 0.72, shade * 0.54, 1.0),
			0.62,
			false,
			-3.2,
			3.8
		)
	for i in 8:
		var a := i * TAU / 8.0 + randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel := out * randf_range(2.6, 5.8) + Vector3(0, randf_range(4.2, 7.6), 0)
		var c_col := Color("#9e8260") if i % 2 == 0 else Color("#727a82")
		_spawn_chunk(at + out * 0.22, vel, 0.44 + randf() * 0.20, Vector3.ONE * randf_range(0.11, 0.19), c_col, 0.96, -18.0, 1.2)
	for i in 5:
		var a := randf() * TAU
		var d := Vector3(cos(a) * 0.6, 0.8, sin(a) * 0.6).normalized()
		_spawn_spark(at + Vector3(0, 0.15, 0), d * randf_range(5.0, 9.0), 0.22, 0.036, 0.26, 0.04, Color("#ffd466"), 0.92, -10.0, 4.2)


## Cube Guy's placed block break/expire: tumbling chiseled stone chunks + golden runic sparks + dust.
func block_shatter(pos: Vector3, col: Color = Color("#e2a93b")) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	_spawn_flash(pos, 0.22, 1.15, 0.16, Color("#fff0b5"), 0.88)
	_spawn_ring(pos, Basis.IDENTITY, 0.35, 2.05, 0.22, 0.04, 0.30, Color("#ffd266"), 0.92, 5.5, "ring")
	var shades: Array[Color] = [col, col.darkened(0.28), Color("#7d858e"), col.lightened(0.12)]
	for i in 10:
		var off := Vector3(randf_range(-0.55, 0.55), randf_range(-0.45, 0.55), randf_range(-0.55, 0.55))
		var out := (off + Vector3(0, 0.35, 0)).normalized()
		var vel := out * randf_range(3.5, 7.8) + Vector3(0, randf_range(2.2, 5.6), 0)
		var sz := Vector3(randf_range(0.14, 0.26), randf_range(0.12, 0.24), randf_range(0.14, 0.26))
		_spawn_chunk(pos + off, vel, 0.48 + randf() * 0.24, sz, shades[i % shades.size()], 0.98, -18.5, 1.0)
	for i in 8:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.1), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark(pos + d * 0.28, d * randf_range(6.0, 12.0), 0.24 + randf() * 0.14, 0.038, 0.30, 0.04,
			Color("#ffd866") if i % 2 == 0 else Color("#fff4c4"), 0.95, -11.0, 4.0)
	for i in 5:
		var a := i * TAU / 5.0 + randf() * 0.4
		var out := Vector3(cos(a), 0.25, sin(a)).normalized()
		_spawn_puff(pos + out * 0.35, out * randf_range(1.8, 3.6), 0.42, 0.24, 0.68, 0.85,
			Color("#d9c29e"), 0.54, false, -1.5, 3.6)
	_spawn_light(pos, Color("#ffb845"), 3.2, 6.8, 0.20)


## Restless Gambler's Slot Machine buff payoff: celebratory vertical chime rays + colored buff rings.
## buff: "speed" (cyan), "strength" (crimson-orange), "jump" (emerald), "jackpot" (blazing rainbow-gold!).
func slot_burst(pos: Vector3, buff: String) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var at: Vector3 = pos + Vector3(0.0, 0.12, 0.0)
	var is_jackpot: bool = buff == "jackpot"
	var c1: Color
	var c2: Color
	var palette: Array[Color]
	match buff:
		"speed":
			c1 = Color("#38f0ff")
			c2 = Color("#c8fbff")
			palette = [Color("#38f0ff"), Color("#c8fbff"), Color("#ffffff"), Color("#7ce8ff")]
		"strength":
			c1 = Color("#ff3d24")
			c2 = Color("#ff9c28")
			palette = [Color("#ff3355"), Color("#ff7a1a"), Color("#ffd24a"), Color("#fff0b5")]
		"jump":
			c1 = Color("#24f078")
			c2 = Color("#a8ffcb")
			palette = [Color("#24f078"), Color("#a8ffcb"), Color("#ffd24a"), Color("#ffffff")]
		_:
			# "jackpot" (or fallback): blazing rainbow-gold!
			is_jackpot = true
			c1 = Color("#ffd24a")
			c2 = Color("#ff3355")
			palette = [Color("#ffd24a"), Color("#ff3355"), Color("#38f0ff"), Color("#24f078"), Color("#e87bff"), Color("#ffffff")]

	# 1. Celebratory vertical chime rays rising around the Gambler
	_spawn_pillar(at, Basis.IDENTITY, 0.22, 0.48 if is_jackpot else 0.34, 2.2, 7.2 if is_jackpot else 4.8, 0.44 if is_jackpot else 0.34, c1, 0.68)
	var ray_cnt: int = 6 if is_jackpot else 4
	for k: int in ray_cnt:
		var a: float = float(k) * TAU / float(ray_cnt) + 0.25
		var off := Vector3(cos(a) * 0.65, 0.0, sin(a) * 0.65)
		var rcol: Color = palette[k % palette.size()]
		_spawn_pillar(at + off, Basis.IDENTITY, 0.08, 0.16, 1.4, 5.4 if is_jackpot else 3.8, 0.38 if is_jackpot else 0.28, rcol, 0.78)

	# 2. Colored expanding buff rings
	_spawn_ring(at, Basis.IDENTITY, 0.30, 2.35 if is_jackpot else 1.85, 0.22, 0.03, 0.38 if is_jackpot else 0.30, c1, 0.96, 8.0, "ring")
	_spawn_ring(at + Vector3(0.0, 0.65, 0.0), Basis(Vector3.RIGHT, 0.28), 0.24, 1.95 if is_jackpot else 1.50, 0.16, 0.02, 0.34, c2, 0.88, -10.0, "hex_ring")
	if is_jackpot:
		_spawn_ring(at + Vector3(0.0, 1.25, 0.0), Basis(Vector3.FORWARD, -0.32), 0.22, 2.15, 0.18, 0.02, 0.40, Color("#38f0ff"), 0.86, 12.0, "ring")

	# 3. Rising chime motes & sparks + flash light
	var spark_cnt: int = 16 if is_jackpot else 10
	for i: int in spark_cnt:
		var a: float = float(i) * TAU / float(spark_cnt) + randf() * 0.3
		var out := Vector3(cos(a) * randf_range(0.4, 1.0), randf_range(0.8, 1.6), sin(a) * randf_range(0.4, 1.0)).normalized()
		var col: Color = palette[i % palette.size()]
		if i % 2 == 0:
			_spawn_mote(at + Vector3(cos(a) * 0.45, randf_range(0.2, 1.2), sin(a) * 0.45),
				out * randf_range(2.8, 5.8), 0.42 + randf() * 0.18, randf_range(0.09, 0.15), col, 0.94)
		else:
			_spawn_spark(at + Vector3(cos(a) * 0.35, 0.45, sin(a) * 0.35),
				out * randf_range(5.5, 11.5), 0.28 + randf() * 0.14, 0.036, 0.30, 0.04, col, 0.96, -5.0, 4.0)
	_spawn_flash(at + Vector3(0.0, 0.9, 0.0), 0.24, 1.55 if is_jackpot else 1.05, 0.18, c1, 0.88)
	_spawn_light(at + Vector3(0.0, 1.0, 0.0), c1, 4.8 if is_jackpot else 3.4, 9.0 if is_jackpot else 6.8, 0.28)


## Restless Gambler's Roulette Table crash: dramatic emerald/gold/crimson shockwave + flying wooden/gold debris shards.
func roulette_crash(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_ensure_meshes()
	var at: Vector3 = pos + Vector3(0.0, 0.08, 0.0)
	_spawn_flash(at + Vector3(0.0, 0.25, 0.0), 0.36, 2.25, 0.20, Color("#fff4cc"), 0.96)
	# Layered emerald, gold, and crimson shockwaves
	_spawn_ring(at, Basis.IDENTITY, 0.42, 3.10, 0.30, 0.04, 0.38, Color("#ffd24a"), 0.98, 6.0, "ring")
	_spawn_ring(at + Vector3(0.0, 0.10, 0.0), Basis.IDENTITY, 0.34, 2.65, 0.24, 0.03, 0.34, Color("#16e06e"), 0.94, -8.0, "hex_ring")
	_spawn_ring(at + Vector3(0.0, 0.16, 0.0), Basis(Vector3.RIGHT, 0.36), 0.28, 2.25, 0.20, 0.03, 0.30, Color("#ff2244"), 0.88, 10.0, "ring")
	# Flying dark mahogany wood, brass gold, and emerald felt debris shards
	var debris_cols: Array[Color] = [Color("#4a1c12"), Color("#6b2a1a"), Color("#e8b848"), Color("#0f8a48"), Color("#d91e3a")]
	for i: int in 12:
		var a: float = float(i) * TAU / 12.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel: Vector3 = out * randf_range(3.8, 8.8) + Vector3(0.0, randf_range(4.2, 8.6), 0.0)
		var sz := Vector3(randf_range(0.14, 0.28), randf_range(0.08, 0.20), randf_range(0.14, 0.28))
		_spawn_chunk(at + out * 0.45, vel, 0.50 + randf() * 0.24, sz, debris_cols[i % debris_cols.size()], 0.98, -18.5, 1.0)
	# Emerald, gold, and crimson impact sparks
	var sp_cols: Array[Color] = [Color("#18e878"), Color("#ffd24a"), Color("#ff2848"), Color("#fff8e0")]
	for i: int in 14:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.1), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark(at + d * 0.25, d * randf_range(7.0, 15.0), 0.26 + randf() * 0.16, 0.042, 0.34, 0.05,
			sp_cols[i % sp_cols.size()], 0.96, -10.0, 3.8)
	# Dust & felt burst puffs
	for i: int in 6:
		var a: float = float(i) * TAU / 6.0 + randf() * 0.35
		var out := Vector3(cos(a), 0.22, sin(a)).normalized()
		_spawn_puff(at + out * 0.4, out * randf_range(2.2, 4.4), 0.44, 0.26, 0.78, 0.75,
			Color("#d8c8a8"), 0.52, false, -1.5, 3.6)
	_spawn_light(at + Vector3(0.0, 0.45, 0.0), Color("#ffd24a"), 5.2, 11.5, 0.28)


# ---------- internal spawners ----------

func _register(entry: Dictionary) -> void:
	if _items.size() >= MAX_ITEMS:
		var old: Dictionary = _items.pop_front()
		var n: Node = old.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_items.append(entry)


func _mat(col: Color, alpha: float, additive := true, double_sided := false, vtx_col := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if vtx_col:
		m.vertex_color_use_as_albedo = true
	return m


func _spawn_spark(pos: Vector3, vel: Vector3, life: float, rad: float, len0: float, len1: float, col: Color, alpha: float, grav: float, drag: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.spark
	var m := _mat(col, alpha, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	if vel.length_squared() > 0.002:
		mi.basis = _basis_along(vel)
	mi.scale = Vector3(rad, rad, len0)
	add_child(mi)
	_register({
		"kind": "spark", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "rad": rad, "len0": len0, "len1": len1,
		"alpha": alpha, "grav": grav, "drag": drag
	})


func _spawn_ring(pos: Vector3, b: Basis, s0: float, s1: float, thick0: float, thick1: float, life: float, col: Color, alpha: float, spin: float, mesh_key := "ring") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[mesh_key]
	var m := _mat(col, alpha, true, mesh_key != "ring")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.basis = b
	mi.scale = Vector3(s0, thick0, s0)
	add_child(mi)
	_register({
		"kind": "ring", "node": mi, "mat": m, "age": 0.0, "life": life,
		"s0": s0, "s1": s1, "thick0": thick0, "thick1": thick1,
		"alpha": alpha, "spin": spin
	})


func _spawn_chunk(pos: Vector3, vel: Vector3, life: float, s_vec: Vector3, col: Color, alpha: float, grav: float, drag: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.chunk
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = 0.88
	m.metallic = 0.08
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	mi.scale = s_vec
	add_child(mi)
	var spin_v := Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
	_register({
		"kind": "chunk", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "s_vec": s_vec, "alpha": alpha, "grav": grav, "drag": drag, "spin_v": spin_v
	})


func _spawn_flash(pos: Vector3, s0: float, s1: float, life: float, col: Color, alpha: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.sphere
	var m := _mat(col, alpha, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * s0
	add_child(mi)
	_register({
		"kind": "flash", "node": mi, "mat": m, "age": 0.0, "life": life,
		"s0": s0, "s1": s1, "alpha": alpha
	})


func _spawn_arc_mesh(origin: Vector3, forward: Vector3, base_basis: Basis, ang0: float, ang1: float, fwd0: float, fwd1: float, s0: float, s1: float, y_scale: float, life: float, col: Color, alpha: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.arc
	var m := _mat(col, alpha, true, true, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = origin + forward * fwd0
	mi.basis = base_basis * Basis(Vector3.UP, ang0)
	mi.scale = Vector3(s0, y_scale, s0)
	add_child(mi)
	_register({
		"kind": "arc", "node": mi, "mat": m, "age": 0.0, "life": life,
		"origin": origin, "forward": forward, "base_basis": base_basis,
		"ang0": ang0, "ang1": ang1, "fwd0": fwd0, "fwd1": fwd1,
		"s0": s0, "s1": s1, "y_scale": y_scale, "alpha": alpha
	})


func _spawn_puff(pos: Vector3, vel: Vector3, life: float, s0: float, s1: float, flat: float, col: Color, alpha: float, additive: bool, grav: float, drag: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.sphere
	var m := _mat(col, alpha, additive)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(s0, s0 * flat, s0)
	add_child(mi)
	_register({
		"kind": "puff", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "s0": s0, "s1": s1, "flat": flat,
		"alpha": alpha, "grav": grav, "drag": drag
	})


func _spawn_mote(pos: Vector3, vel: Vector3, life: float, s0: float, col: Color, alpha: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.diamond
	var m := _mat(col, alpha, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * s0
	add_child(mi)
	_register({
		"kind": "mote", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "s0": s0, "alpha": alpha,
		"swirl": randf_range(1.5, 3.2), "phase": randf() * TAU
	})


func _spawn_pillar(pos: Vector3, b: Basis, s0: float, s1: float, h0: float, h1: float, life: float, col: Color, alpha: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.pillar
	var m := _mat(col, alpha, true, true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.basis = b
	mi.scale = Vector3(s0, h0, s0)
	add_child(mi)
	_register({
		"kind": "pillar", "node": mi, "mat": m, "age": 0.0, "life": life,
		"s0": s0, "s1": s1, "h0": h0, "h1": h1, "alpha": alpha
	})


func _spawn_light(pos: Vector3, col: Color, energy: float, rng: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = pos
	add_child(l)
	_register({"kind": "light", "node": l, "age": 0.0, "life": life, "energy": energy})


func _spawn_damage_popup(pos: Vector3, dir: Vector3, dmg: float, special: bool) -> void:
	var lbl := Label3D.new()
	lbl.text = "+%d%%" % roundi(dmg)
	lbl.font_size = 46 if special or dmg >= 10.0 else 38
	lbl.outline_size = 10
	lbl.pixel_size = 0.0052
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = false
	lbl.shaded = false
	var col: Color
	if special and dmg >= 10.0:
		col = Color("#ff7b3b")
	elif special:
		col = Color("#6beeff")
	elif dmg >= 10.0:
		col = Color("#ffcf4a")
	else:
		col = Color("#fff4c4")
	lbl.modulate = col
	lbl.outline_modulate = Color(0.04, 0.05, 0.1, 0.92)
	lbl.position = pos + Vector3(randf_range(0.35, 0.65) * (1.0 if randf() < 0.5 else -1.0), 0.55, 0.0)
	add_child(lbl)
	var drift := Vector3(dir.x, 0.0, dir.z)
	if drift.length_squared() > 0.001:
		drift = drift.normalized() * 1.15
	drift += Vector3(randf_range(-0.4, 0.4), 2.35, randf_range(-0.4, 0.4))
	_register({
		"kind": "dmg", "node": lbl, "age": 0.0, "life": 0.68,
		"vel": drift, "s0": 1.12 if special else 0.96, "col": col
	})


# ---------- cached procedural meshes & math helpers ----------

func _ensure_meshes() -> void:
	if not _meshes.is_empty():
		return
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 10
	sp.rings = 6
	_meshes.sphere = sp

	var spark := BoxMesh.new()
	spark.size = Vector3(1.0, 1.0, 1.0)
	_meshes.spark = spark

	var ring := TorusMesh.new()
	ring.inner_radius = 0.84
	ring.outer_radius = 1.0
	ring.rings = 20
	ring.ring_segments = 6
	_meshes.ring = ring

	var diamond := SphereMesh.new()
	diamond.radius = 1.0
	diamond.height = 2.6
	diamond.radial_segments = 4
	diamond.rings = 2
	_meshes.diamond = diamond

	# Tapered cylinder starting at y=0 going up to y=1 for KO sky-pillar
	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	for i in segs:
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var b0 := Vector3(cos(a0) * 0.45, 0.0, sin(a0) * 0.45)
		var b1 := Vector3(cos(a1) * 0.45, 0.0, sin(a1) * 0.45)
		var t0 := Vector3(cos(a0) * 1.15, 1.0, sin(a0) * 1.15)
		var t1 := Vector3(cos(a1) * 1.15, 1.0, sin(a1) * 1.15)
		st_p.add_vertex(b0); st_p.add_vertex(b1); st_p.add_vertex(t1)
		st_p.add_vertex(b0); st_p.add_vertex(t1); st_p.add_vertex(t0)
	_meshes.pillar = st_p.commit()

	# Sleek curved crescent ribbon slash mesh in XZ plane centered around -Z (forward)
	_meshes.arc = _build_crescent_mesh()

	# Crisp hexagonal energy shield ring (XZ plane)
	_meshes.hex_ring = _build_poly_ring_mesh(6, 0.84, 1.0, 0.14)

	# Faceted stone debris chunk for block shatter & burrow plumes
	_meshes.chunk = _build_chunk_mesh()


func _build_poly_ring_mesh(sides: int, inner_r: float, outer_r: float, half_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var a0 := float(i) / float(sides) * TAU
		var a1 := float(i + 1) / float(sides) * TAU
		var o0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var o1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var i0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var i1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		# Horizontal flat ring face
		st.add_vertex(o0); st.add_vertex(o1); st.add_vertex(i1)
		st.add_vertex(o0); st.add_vertex(i1); st.add_vertex(i0)
		# Vertical outer energy band so it reads cleanly edge-on
		var top0 := o0 + Vector3(0, half_h, 0)
		var top1 := o1 + Vector3(0, half_h, 0)
		var bot0 := o0 - Vector3(0, half_h, 0)
		var bot1 := o1 - Vector3(0, half_h, 0)
		st.add_vertex(bot0); st.add_vertex(bot1); st.add_vertex(top1)
		st.add_vertex(bot0); st.add_vertex(top1); st.add_vertex(top0)
	return st.commit()


func _build_chunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.08, 0.72, -0.05)
	var bot := Vector3(-0.06, -0.68, 0.08)
	var ring: Array[Vector3] = [
		Vector3(0.68, 0.14, 0.10),
		Vector3(0.18, -0.08, 0.72),
		Vector3(-0.62, 0.16, 0.24),
		Vector3(-0.34, -0.14, -0.64),
		Vector3(0.42, 0.08, -0.58),
	]
	var cnt := ring.size()
	for i in cnt:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % cnt]
		st.add_vertex(top); st.add_vertex(b); st.add_vertex(a)
		st.add_vertex(bot); st.add_vertex(a); st.add_vertex(b)
	st.generate_normals()
	return st.commit()


func _build_crescent_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	var span := deg_to_rad(132.0)
	var half := span * 0.5
	for i in steps:
		var u0 := float(i) / float(steps)
		var u1 := float(i + 1) / float(steps)
		var a0 := -half + u0 * span
		var a1 := -half + u1 * span
		# Taper width to sharp razor tips at both ends of the crescent
		var w0 := sin(u0 * PI)
		var w1 := sin(u1 * PI)
		var outer_r0 := 1.0 + w0 * 0.14
		var outer_r1 := 1.0 + w1 * 0.14
		var inner_r0 := outer_r0 - (0.04 + w0 * 0.46)
		var inner_r1 := outer_r1 - (0.04 + w1 * 0.46)
		# Forward is -Z, right is +X
		var p_out0 := Vector3(sin(a0) * outer_r0, 0.0, -cos(a0) * outer_r0)
		var p_out1 := Vector3(sin(a1) * outer_r1, 0.0, -cos(a1) * outer_r1)
		var p_in0 := Vector3(sin(a0) * inner_r0, 0.0, -cos(a0) * inner_r0)
		var p_in1 := Vector3(sin(a1) * inner_r1, 0.0, -cos(a1) * inner_r1)
		# Bright hot outer edge, fading smoothly to transparent inner trail
		var c_out0 := Color(1.0, 1.0, 1.0, 0.2 + 0.8 * w0)
		var c_out1 := Color(1.0, 1.0, 1.0, 0.2 + 0.8 * w1)
		var c_in0 := Color(0.85, 0.85, 1.0, 0.0)
		var c_in1 := Color(0.85, 0.85, 1.0, 0.0)

		st.set_color(c_out0); st.add_vertex(p_out0)
		st.set_color(c_out1); st.add_vertex(p_out1)
		st.set_color(c_in1); st.add_vertex(p_in1)

		st.set_color(c_out0); st.add_vertex(p_out0)
		st.set_color(c_in1); st.add_vertex(p_in1)
		st.set_color(c_in0); st.add_vertex(p_in0)
	return st.commit()


func _basis_along(dir: Vector3) -> Basis:
	var n := dir.normalized()
	var up := Vector3.UP if absf(n.y) < 0.98 else Vector3.FORWARD
	return Basis.looking_at(n, up)


func _basis_from_normal(normal: Vector3) -> Basis:
	var y := normal.normalized()
	var x := _perp(y)
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _perp(v: Vector3) -> Vector3:
	var ref := Vector3.UP if absf(v.y) < 0.9 else Vector3.RIGHT
	return ref.cross(v).normalized()
