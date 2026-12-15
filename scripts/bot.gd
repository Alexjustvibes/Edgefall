extends Node3D
## The sparring bot, ported line by line from the prototype's `stepBot()`.
## It chases you, picks attacks that send you toward the nearest edge, telegraphs its swings,
## and recovers with a double jump and UPDRAFT, the same as you do.

signal hit_player(kb: float, special: bool)
signal knocked_out

const SPEED := 7.2
const ACCEL := 55.0
const AIR_ACCEL := 20.0
const REACH := 2.4                 # attack range (m)
const CONE := 0.55                 # facing tolerance (rad)
const TURN_RATE := 7.0             # rad/s
const TELL := 0.18                 # extra windup on its swings so you can read and dodge them
const COOLDOWN := [0.7, 1.4]       # pause between its attacks (s)
const SPECIAL_CHANCE := 0.2
const FINISHER_CHANCE := 0.5       # specials more likely once you're at high %
const STAGE := Vector2(14, 11)     # main stage half-extents (x, z)
const RESPAWN := Vector3(0, 8, -4)

var b := Body.new()
var yaw := 0.0
var cooldown := 1.2
var atk := {"phase": "idle", "t": 0.0, "kind": "normal", "dir": "neutral", "hit_done": false}
var target: Body                   # you
var platforms: Array = []
## Random numbers come from here, so a test can make two versions roll the same dice.
var rand: Callable = func() -> float: return randf()

# ---- projectile awareness: switched on only against a ranged fighter (the Wizard) ----
# Hammer matches never turn this on, so the bot there is exactly the prototype's bot.
const DODGE_SKILL := 0.8         # chance it reacts in time to a spell that's on target
const DODGE_LOOKAHEAD := 0.5     # s: how far ahead it reads a spell's path
const DODGE_TIME := 0.35         # s of sidestep once it decides to dodge
const SPRINT_SPEED := 10.0       # chases like a player sprinting, not a walking dummy
const ZIG_PERIOD := 0.7          # s between zig and zag on the approach
const LUNGE := 9.5               # m/s burst into a swing when the target is backing off (a dash attack)
var aware := false
var projectiles: Node            # the field's spells (main sets this)
var _dodge_t := 0.0
var _dodge_dir := Vector3()
var _zig_t := 0.0
var _zig_sign := 1.0
var _sprinting := false

# visuals
var _rig_pivot: Node3D
var _head_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _flash_mats: Array[StandardMaterial3D] = []
var _label: Label3D
var _flash := 0.0
var _flash_max := 0.18
var _flash_color := Color.WHITE
var _prev_pos := Vector3()

var _body_root: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _anim_t := 0.0
var _stride := 0.0
var _squash := 0.0
var _was_grounded := true
var _label_pop := 0.0
var _last_dmg := 0.0


static func angle_to(a: float, c: float) -> float:
	return atan2(sin(c - a), cos(c - a))


static func off_main_stage(p: Body) -> bool:
	return absf(p.pos.x) > STAGE.x or absf(p.pos.z) > STAGE.y


func _ready() -> void:
	_build_rig()
	update_label()


func _build_rig() -> void:
	_flash_mats.clear()
	_body_root = Node3D.new()
	add_child(_body_root)

	var armor := _mat("#c93532", 0.46, 0.36, true)
	var armor_dark := _mat("#222732", 0.42, 0.80, true)
	var steel := _mat("#9aa7b8", 0.26, 0.90, true)
	var steel_bevel := _mat("#5e6a7c", 0.34, 0.86, true)
	var gold := _mat("#db9e38", 0.26, 0.90, true)
	var leather := _mat("#362016", 0.86, 0.0, true)
	var oak := _mat("#563820", 0.76, 0.0, false)
	var bronze := _mat("#a87034", 0.34, 0.86, false)
	var visor_void := _mat("#0b0c12", 0.45, 0.2, false)
	var visor_glow := _emissive("#ff4820", "#ff2a08", 2.6, 0.15, 0.0)
	var forge_core := _emissive("#ff5e1c", "#ff3408", 2.2, 0.2, 0.1)
	_body_mat = armor

	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0, 0.84, 0)
	_body_root.add_child(_pelvis)

	# Armored waist, heavy belt & forge buckle
	_add_mesh(_box(0.46, 0.20, 0.34), armor_dark, Vector3(0, 0.02, 0), _pelvis)
	_add_mesh(_box(0.54, 0.12, 0.39), leather, Vector3(0, 0.06, 0), _pelvis)
	_add_mesh(_box(0.16, 0.14, 0.06), gold, Vector3(0, 0.06, -0.20), _pelvis)
	_add_mesh(_box(0.08, 0.08, 0.07), forge_core, Vector3(0, 0.06, -0.21), _pelvis, Vector3(0, 0, PI / 4.0))

	# 4 angled armored tassets hanging around the waist
	_add_mesh(_box(0.22, 0.28, 0.05), armor, Vector3(-0.14, -0.14, -0.20), _pelvis, Vector3(-0.18, 0.14, 0.06))
	_add_mesh(_box(0.22, 0.28, 0.05), armor, Vector3(0.14, -0.14, -0.20), _pelvis, Vector3(-0.18, -0.14, -0.06))
	_add_mesh(_box(0.05, 0.28, 0.26), armor, Vector3(-0.28, -0.14, 0.0), _pelvis, Vector3(0, 0, -0.20))
	_add_mesh(_box(0.05, 0.28, 0.26), armor, Vector3(0.28, -0.14, 0.0), _pelvis, Vector3(0, 0, 0.20))
	_add_mesh(_box(0.22, 0.04, 0.06), gold, Vector3(-0.14, -0.26, -0.22), _pelvis, Vector3(-0.18, 0.14, 0.06))
	_add_mesh(_box(0.22, 0.04, 0.06), gold, Vector3(0.14, -0.26, -0.22), _pelvis, Vector3(-0.18, -0.14, -0.06))

	# Articulated stride legs (thigh, knee cop, armored greave, sabaton boot)
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.17, -0.04, 0)
	_pelvis.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.17, -0.04, 0)
	_pelvis.add_child(_leg_r)
	for leg: Node3D in [_leg_l, _leg_r]:
		_add_mesh(_cyl(0.125, 0.11, 0.36, 8), armor_dark, Vector3(0, -0.18, 0), leg)
		_add_mesh(_box(0.16, 0.14, 0.16), steel, Vector3(0, -0.38, -0.03), leg)
		_add_mesh(_box(0.17, 0.04, 0.17), gold, Vector3(0, -0.38, -0.035), leg)
		_add_mesh(_cyl(0.115, 0.132, 0.34, 8), armor, Vector3(0, -0.56, 0), leg)
		_add_mesh(_box(0.17, 0.14, 0.29), armor_dark, Vector3(0, -0.73, -0.05), leg)
		_add_mesh(_box(0.16, 0.10, 0.12), steel, Vector3(0, -0.74, -0.16), leg)

	# Armored torso / chestplate with glowing ember forge core & angled shoulder pauldrons
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.10, 0)
	_pelvis.add_child(_torso)
	_add_mesh(_box(0.62, 0.62, 0.40), armor, Vector3(0, 0.34, 0), _torso)
	_add_mesh(_box(0.56, 0.34, 0.45), armor, Vector3(0, 0.44, -0.02), _torso, Vector3(-0.12, 0, 0))
	_add_mesh(_box(0.58, 0.05, 0.46), gold, Vector3(0, 0.28, -0.02), _torso)
	_add_mesh(_box(0.42, 0.46, 0.14), armor_dark, Vector3(0, 0.38, 0.23), _torso)
	_add_mesh(_box(0.30, 0.06, 0.16), gold, Vector3(0, 0.48, 0.23), _torso)
	_add_mesh(_box(0.30, 0.06, 0.16), gold, Vector3(0, 0.32, 0.23), _torso)
	_add_mesh(_cyl(0.22, 0.28, 0.14, 8), armor_dark, Vector3(0, 0.68, 0), _torso)
	_add_mesh(_cyl(0.24, 0.25, 0.04, 8), gold, Vector3(0, 0.69, 0), _torso)

	# Glowing ember forge core on the chestplate
	_add_mesh(_cyl(0.14, 0.16, 0.06, 6), armor_dark, Vector3(0, 0.44, -0.24), _torso, Vector3(-PI / 2.0, 0, 0))
	_add_mesh(_cyl(0.11, 0.12, 0.07, 6), gold, Vector3(0, 0.44, -0.245), _torso, Vector3(-PI / 2.0, 0, 0))
	_add_mesh(_box(0.11, 0.11, 0.06), forge_core, Vector3(0, 0.44, -0.26), _torso, Vector3(0, 0, PI / 4.0))

	# Angled rival shoulder pauldrons
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_box(0.30, 0.24, 0.40), armor, Vector3(sx * 0.44, 0.56, 0), _torso, Vector3(0, 0, -sx * 0.32))
		_add_mesh(_box(0.26, 0.08, 0.42), steel, Vector3(sx * 0.47, 0.65, 0), _torso, Vector3(0, 0, -sx * 0.32))
		_add_mesh(_box(0.32, 0.05, 0.42), gold, Vector3(sx * 0.42, 0.46, 0), _torso, Vector3(0, 0, -sx * 0.32))

	# Heroic crested helmet with glowing red-orange rival visor slit
	_head = Node3D.new()
	_head.position = Vector3(0, 0.76, 0)
	_torso.add_child(_head)
	_add_mesh(_sphere(0.27, 10, 6), steel, Vector3(0, 0.24, 0), _head, Vector3.ZERO, Vector3(0.96, 1.04, 1.06))
	_add_mesh(_box(0.46, 0.10, 0.22), armor, Vector3(0, 0.34, -0.16), _head, Vector3(0.14, 0, 0))
	_add_mesh(_box(0.11, 0.22, 0.26), armor, Vector3(-0.20, 0.15, -0.09), _head)
	_add_mesh(_box(0.11, 0.22, 0.26), armor, Vector3(0.20, 0.15, -0.09), _head)
	_add_mesh(_box(0.28, 0.11, 0.18), armor_dark, Vector3(0, 0.07, -0.17), _head)
	_add_mesh(_box(0.38, 0.12, 0.12), visor_void, Vector3(0, 0.23, -0.22), _head)
	_add_mesh(_box(0.34, 0.052, 0.05), visor_glow, Vector3(0, 0.23, -0.268), _head)
	# Swept rival helmet crest plume
	_add_mesh(_box(0.08, 0.09, 0.44), gold, Vector3(0, 0.48, 0.02), _head)
	_add_mesh(_box(0.055, 0.20, 0.50), armor, Vector3(0, 0.58, 0.06), _head, Vector3(-0.18, 0, 0))
	_add_mesh(_box(0.065, 0.04, 0.50), gold, Vector3(0, 0.66, 0.08), _head, Vector3(-0.18, 0, 0))

	# Left arm with armored forearm bracer & gauntlet
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.46, 0.52, 0)
	_torso.add_child(_arm_l)
	_add_mesh(_cyl(0.095, 0.088, 0.30, 8), armor_dark, Vector3(0, -0.15, 0), _arm_l)
	_add_mesh(_cyl(0.118, 0.098, 0.30, 8), armor, Vector3(0, -0.40, -0.06), _arm_l, Vector3(0.24, 0, 0))
	_add_mesh(_box(0.10, 0.26, 0.14), steel, Vector3(-0.08, -0.40, -0.06), _arm_l, Vector3(0.24, 0, 0))
	_add_mesh(_cyl(0.124, 0.124, 0.04, 8), gold, Vector3(0, -0.50, -0.08), _arm_l, Vector3(0.24, 0, 0))
	_add_mesh(_box(0.15, 0.15, 0.17), steel, Vector3(0, -0.58, -0.11), _arm_l)

	# Right arm & detailed multi-part Rune Warhammer
	_rig_pivot = Node3D.new()
	_rig_pivot.position = Vector3(0.48, 0.52, -0.08)
	_torso.add_child(_rig_pivot)
	var rot_fwd := Vector3(-PI / 2.0, 0.0, 0.0)
	_add_mesh(_cyl(0.095, 0.105, 0.34, 8), armor_dark, Vector3(0, 0, -0.10), _rig_pivot, rot_fwd)
	_add_mesh(_box(0.15, 0.15, 0.16), steel, Vector3(0, 0, -0.24), _rig_pivot)

	_head_mat = _mat("#eb6e24", 0.22, 0.35, false)
	_head_mat.emission_enabled = true
	_head_mat.emission = Color.BLACK
	_head_mat.emission_energy_multiplier = 2.5

	# Haft, leather grip, bronze pommel & iron collars
	_add_mesh(_cyl(0.046, 0.032, 0.07, 8), bronze, Vector3(0, 0, 0.05), _rig_pivot, rot_fwd)
	_add_mesh(_cyl(0.038, 0.044, 1.12, 8), oak, Vector3(0, 0, -0.54), _rig_pivot, rot_fwd)
	_add_mesh(_cyl(0.048, 0.048, 0.32, 8), leather, Vector3(0, 0, -0.22), _rig_pivot, rot_fwd)
	_add_mesh(_cyl(0.056, 0.056, 0.05, 8), armor_dark, Vector3(0, 0, -0.40), _rig_pivot, rot_fwd)
	_add_mesh(_cyl(0.062, 0.048, 0.12, 8), armor_dark, Vector3(0, 0, -0.88), _rig_pivot, rot_fwd)
	_add_mesh(_cyl(0.066, 0.062, 0.025, 8), gold, Vector3(0, 0, -0.94), _rig_pivot, rot_fwd)
	# Beveled warhammer head, gold ornamental bands, finial spike & glowing rune cores
	_add_mesh(_box(0.42, 0.18, 0.25), steel_bevel, Vector3(0, 0, -1.06), _rig_pivot)
	_add_mesh(_box(0.42, 0.25, 0.18), steel_bevel, Vector3(0, 0, -1.06), _rig_pivot)
	_add_mesh(_box(0.39, 0.22, 0.22), steel, Vector3(0, 0, -1.06), _rig_pivot)
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_box(0.04, 0.26, 0.26), steel, Vector3(sx * 0.22, 0, -1.06), _rig_pivot)
		_add_mesh(_box(0.028, 0.26, 0.26), gold, Vector3(sx * 0.13, 0, -1.06), _rig_pivot)
		_add_mesh(_box(0.016, 0.10, 0.10), _head_mat, Vector3(sx * 0.242, 0, -1.06), _rig_pivot, Vector3(PI / 4.0, 0, 0))
	_add_mesh(_box(0.24, 0.26, 0.036), _head_mat, Vector3(0, 0, -1.06), _rig_pivot)
	_add_mesh(_box(0.24, 0.036, 0.26), _head_mat, Vector3(0, 0, -1.06), _rig_pivot)
	_add_mesh(_cyl(0.005, 0.046, 0.10, 4), steel, Vector3(0, 0, -1.21), _rig_pivot, Vector3(-PI / 2.0, 0, PI / 4.0))

	_label = Label3D.new()              # bold floating damage % badge
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 96
	_label.pixel_size = 0.0062
	_label.outline_size = 18
	_label.outline_modulate = Color(0.03, 0.04, 0.08, 0.85)
	_label.position = Vector3(0, 2.68, 0)
	add_child(_label)


func _mat(c: String, rough: float, metal := 0.0, flashable := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	if flashable:
		m.emission_enabled = true
		m.emission = Color.BLACK
		_flash_mats.append(m)
	return m


func _emissive(c: String, emit: String, energy := 2.0, rough := 0.2, metal := 0.1) -> StandardMaterial3D:
	var m := _mat(c, rough, metal, false)
	m.emission_enabled = true
	m.emission = Color(emit)
	m.emission_energy_multiplier = energy
	return m


func _box(x: float, y: float, z: float) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(x, y, z)
	return bm


func _cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	return c


func _sphere(r: float, sides := 10, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = sides
	s.rings = rings
	return s


func _add_mesh(mesh: Mesh, mat: Material, at: Vector3, parent: Node, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Damage colour heats up white → yellow → orange → red as it climbs.
static func heat_color(dmg: float) -> Color:
	var t := minf(1.0, dmg / 150.0)
	return Color(1.0, (255.0 - 170.0 * t) / 255.0, (255.0 - 235.0 * minf(1.0, t * 1.6)) / 255.0)


func update_label() -> void:
	if _label:
		if b.damage > _last_dmg + 0.1:
			_label_pop = maxf(_label_pop, 0.32)
		_last_dmg = b.damage
		_label.text = "%d%%" % roundi(b.damage)
		_label.modulate = heat_color(b.damage)


func flash(special: bool) -> void:
	_flash_max = 0.35 if special else 0.18
	_flash = _flash_max
	_flash_color = Color("#ff7418") if special else Color.WHITE
	_squash = -0.24 if special else -0.14
	_label_pop = 0.42 if special else 0.26
	var energy := 2.2 if special else 1.7
	for m in _flash_mats:
		m.emission = _flash_color
		m.emission_energy_multiplier = energy
	if _body_mat and not _flash_mats.has(_body_mat):
		_body_mat.emission = _flash_color


func choose_attack() -> Dictionary:
	var dy := target.pos.y - b.pos.y
	var dir: String
	if dy > 1.2:
		dir = "up"                                                     # you're above it → uppercut
	elif not target.grounded and off_main_stage(target) and dy < 0.6:
		dir = "down"                                                   # you're off the edge → spike
	else:
		# pick the sweep that sends you toward the nearest edge, or a jab
		var right := Combat.right_of(yaw)
		var out := Vector3(target.pos.x / STAGE.x, 0, target.pos.z / STAGE.y)   # points toward your nearest edge
		var r := right.dot(out)
		dir = "neutral" if (absf(r) < 0.15 and rand.call() < 0.5) else ("right" if r >= 0.0 else "left")
	var kind := "special" if rand.call() < (FINISHER_CHANCE if target.damage > 90.0 else SPECIAL_CHANCE) else "normal"
	return {"kind": Combat.move_kind(kind, b.grounded), "dir": dir}   # airborne bot → aerials, same as you


## One physics tick.
func tick(dt: float) -> void:
	_prev_pos = b.pos
	if b.held_t > 0.0:                      # caught in a GRASPING HAND: frozen, can't act
		b.held_t -= dt
		b.pos = b.held_pos
		b.vel = Vector3()
		atk.phase = "idle"
		if b.held_t <= 0.0:
			b.hitstun = 0.15                # let go: a beat before it can act again
		return
	b.hitstun = maxf(0.0, b.hitstun - dt)
	cooldown = maxf(0.0, cooldown - dt)
	var a := atk
	var A: Dictionary = Combat.ATTACKS[a.kind]
	var dx := target.pos.x - b.pos.x
	var dz := target.pos.z - b.pos.z
	var dist := Vector2(dx, dz).length()
	var wish := Vector3()
	var free := b.hitstun == 0.0

	# --- think ---
	if free:
		var want_yaw := atan2(-dx, -dz)
		if a.phase == "idle" or a.phase == "windup":
			var turn := angle_to(yaw, want_yaw)
			yaw += signf(turn) * minf(absf(turn), TURN_RATE * dt)
		var recovering := not b.grounded and (off_main_stage(b) or b.pos.y < -0.5)
		if recovering:
			# head back toward the stage; burn the air jump once falling below the lip
			wish = Vector3(-b.pos.x, 0, -b.pos.z).normalized()
			if b.vel.y < 0.0 and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
				b.vel.y = Tune.AIR_JUMP_V
				b.air_jumps += 1
			# out of jumps and still sinking: UPDRAFT back up, early, near lip height
			# (too low and it rises into the stage's underside)
			elif b.vel.y < 0.0 and b.pos.y < 1.5 and b.air_jumps >= Tune.MAX_AIR_JUMPS and not b.used_up and a.phase == "idle":
				yaw = atan2(b.pos.x, b.pos.z)          # face the stage so the drift helps
				_start(a, "specialAir", "up", TELL)    # no tell on recovery
		elif a.phase == "idle":
			# chase you, but stop at the edge instead of following you off it
			var tx := clampf(target.pos.x, -STAGE.x + 1.0, STAGE.x - 1.0)
			var tz := clampf(target.pos.z, -STAGE.y + 1.0, STAGE.y - 1.0)
			var to := Vector3(tx - b.pos.x, 0, tz - b.pos.z)
			if dist > REACH * 0.75 and to.length() > 0.3:
				wish = to.normalized()
			if aware:
				wish = _aware_approach(wish, to, dist, dt)
			# follow you up onto platforms
			if b.grounded and target.pos.y - b.pos.y > 2.0 and dist < 5.0:
				b.vel.y = Tune.JUMP_V
			elif not b.grounded and b.vel.y < 1.0 and target.pos.y - b.pos.y > 1.5 and b.air_jumps < Tune.MAX_AIR_JUMPS:
				b.vel.y = Tune.AIR_JUMP_V
				b.air_jumps += 1
			# swing when in range and roughly facing you
			if cooldown == 0.0 and dist < (REACH + 0.8 if aware else REACH) and absf(angle_to(yaw, want_yaw)) < CONE \
					and absf(target.pos.y - b.pos.y) < 2.5 and target.invuln == 0.0:
				var pick := choose_attack()
				_start(a, pick.kind, pick.dir, 0.0)
	elif a.phase != "idle":
		a.phase = "idle"                             # getting hit cancels its swing
	if aware and free and a.phase == "windup" and not Combat.is_air(a.kind):
		var press := Vector3(dx, 0, dz)                 # keep pressing in while it winds up
		if press.length() > 1.6:
			wish = press.normalized()
			_sprinting = true
	if aware and free and a.phase == "idle":
		_read_spells()                               # see a spell coming? maybe dodge it
		if _dodge_t > 0.0:
			_dodge_t -= dt
			wish = _dodge_dir

	# --- its swing: windup (telegraphed) → active (can hit you) → recover ---
	if a.phase != "idle":
		A = Combat.ATTACKS[a.kind]
		a.t += dt
		if a.phase == "windup":
			Combat.windup_fx(b, a.kind, a.dir)
		if a.phase == "windup" and a.t >= A.windup + TELL:
			a.phase = "active"
			a.t = 0.0
			Combat.attack_fx(b, a.kind, a.dir, yaw)
			if aware and b.grounded and Vector2(dx, dz).length() > 1.8:   # they backed off: dash in with the swing
				var f := Combat.fwd_of(yaw)
				b.vel.x = f.x * LUNGE
				b.vel.z = f.z * LUNGE
		elif a.phase == "active":
			var can_hit := Combat.in_reach(b, yaw, 0.0, target, a.kind, a.dir) if Combat.is_air(a.kind) else _can_hit_ground()
			if not a.hit_done and can_hit:
				a.hit_done = true
				var kb := Combat.apply_hit(target, a.kind, a.dir, yaw)
				hit_player.emit(kb, Combat.is_special(a.kind))
			if a.t >= A.active:
				a.phase = "recover"
				a.t = 0.0
		elif a.phase == "recover" and a.t >= A.recover:
			a.phase = "idle"
			a.t = 0.0
			cooldown = COOLDOWN[0] + rand.call() * (COOLDOWN[1] - COOLDOWN[0])

	# --- move (same rules as you) ---
	var hv := Vector3(b.vel.x, 0, b.vel.z)
	var before := hv.length()
	hv += wish * (ACCEL if b.grounded else AIR_ACCEL) * dt
	if b.grounded and wish.length_squared() == 0.0:
		hv *= maxf(0.0, 1.0 - (5.0 if b.hitstun > 0.0 else Tune.FRICTION) * dt)
	var top := SPRINT_SPEED if aware and (_sprinting or _dodge_t > 0.0) else SPEED
	var cap := top if (b.grounded and b.hitstun == 0.0) else maxf(top, before - 4.0 * dt)
	if hv.length() > cap:
		hv = hv.normalized() * cap
	b.vel.x = hv.x
	b.vel.z = hv.z
	b.vel.y = maxf(b.vel.y + Tune.GRAVITY * dt, Tune.MAX_FALL)
	Phys.move(b, dt, platforms)
	if Phys.out_of_bounds(b):
		knock_out()


## Approach a ranged fighter like a player would: sprint when far, zig-zag, walk around thunder balls.
func _aware_approach(wish: Vector3, to: Vector3, dist: float, dt: float) -> Vector3:
	_sprinting = dist > 3.5
	if wish.length_squared() == 0.0:
		return wish
	var out := wish
	if dist > 3.5:
		_zig_t -= dt
		if _zig_t <= 0.0:
			_zig_t = ZIG_PERIOD
			_zig_sign = -_zig_sign
		var perp := Vector3(-to.z, 0, to.x).normalized()
		out = (wish + perp * 0.55 * _zig_sign).normalized()
	if projectiles:                                 # steer around lingering orbs in the way
		for s in projectiles.live:
			if s.shape != "orb" or s.target != b:
				continue
			var rel: Vector3 = s.pos - b.pos
			rel.y = 0.0
			if rel.length() < 2.8 and rel.normalized().dot(out) > 0.3:
				var side := Vector3(-rel.z, 0, rel.x).normalized()
				if side.dot(out) < 0.0:
					side = -side
				out = (out - rel.normalized() * 0.8 + side).normalized()
	return out


## Read the spells flying at it. One that will pass close soon gets a single reaction roll:
## success = sidestep across its path (and hop, if on the ground and it's not dropping from above).
func _read_spells() -> void:
	if projectiles == null or _dodge_t > 0.0:
		return
	var chest := b.pos + Vector3(0, 0.9, 0)
	for s in projectiles.live:
		if s.target != b or s.get("spent", false) or s.get("dodge_rolled", false):
			continue
		if s.shape in ["grab", "icicles", "burst"]:
			continue                                # these erupt in place: nothing to sidestep
		var v: Vector3 = s.vel
		if v.length_squared() < 0.25:
			continue
		var rel: Vector3 = chest - s.pos
		var t_close := rel.dot(v) / v.length_squared()
		if t_close < 0.0 or t_close > DODGE_LOOKAHEAD:
			continue
		var miss := (rel - v * t_close).length()
		if miss > s.r + Tune.RADIUS + 0.4:
			continue
		s.dodge_rolled = true
		if rand.call() > DODGE_SKILL:
			continue                                # too slow this time: it eats the hit
		var across := Vector3(-v.z, 0, v.x)
		if across.length_squared() < 0.01:
			across = Vector3(1, 0, 0)               # straight down at it: any side will do
		across = across.normalized()
		var off: Vector3 = rel - v.normalized() * rel.dot(v.normalized())
		if off.dot(across) < 0.0:
			across = -across                        # step out on the side it's already leaning
		_dodge_dir = across
		_dodge_t = DODGE_TIME
		if b.grounded and v.y > -3.0:
			b.vel.y = Tune.JUMP_V * 0.8             # a hop over low shots
			b.grounded = false
		return


func _start(a: Dictionary, kind: String, dir: String, t0: float) -> void:
	a.kind = kind
	a.dir = dir
	a.phase = "windup"
	a.t = t0
	a.hit_done = false


func _can_hit_ground() -> bool:
	if target.invuln > 0.0:
		return false
	var to := target.pos - b.pos
	if to.length() > REACH + 0.3:
		return false
	to.y = 0.0
	return to.length_squared() < 0.01 or to.normalized().dot(Combat.fwd_of(yaw)) > cos(1.1)


func knock_out() -> void:
	b.held_t = 0.0
	b.stocks = maxi(0, b.stocks - 1)
	b.pos = RESPAWN
	b.vel = Vector3()
	b.damage = 0.0
	b.hitstun = 0.0
	b.air_jumps = 0
	b.used_up = false
	b.used_side = false
	b.invuln = 0.0
	atk.phase = "idle"
	cooldown = 1.5
	_prev_pos = b.pos
	update_label()
	knocked_out.emit()


func _process(dt: float) -> void:
	position = _prev_pos.lerp(b.pos, Engine.get_physics_interpolation_fraction())
	if _body_root == null:
		return
	_anim_t += dt

	# Jump takeoff / landing squash-and-stretch triggers
	if _was_grounded and not b.grounded and b.vel.y > 2.0:
		_squash = 0.18
	elif not _was_grounded and b.grounded:
		_squash = -0.20
	_was_grounded = b.grounded
	_squash *= exp(-12.0 * dt)
	_label_pop *= exp(-11.0 * dt)

	# Hitstun recoil wobble & overall facing
	var stunned := b.hitstun > 0.0
	var wobble := sin(_anim_t * 28.0) * 0.26 if stunned else 0.0
	var stun_pitch := 0.22 if stunned else 0.0
	rotation = Vector3(stun_pitch, yaw, wobble)

	# Hit-flash smooth decay across all armor materials
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt)
		var k := clampf(_flash / maxf(0.01, _flash_max), 0.0, 1.0)
		var c := _flash_color * (k * k) if _flash > 0.0 else Color.BLACK
		for m in _flash_mats:
			m.emission = c

	# Squash-and-stretch body root around feet
	var sy := clampf(1.0 + _squash, 0.72, 1.28)
	var sxz := 1.0 / sqrt(sy)
	_body_root.scale = Vector3(sxz, sy, sxz)

	# Locomotion: idle breathing, running stride, airborne tuck
	var hspeed := Vector2(b.vel.x, b.vel.z).length()
	var run_amt := clampf(hspeed / 8.0, 0.0, 1.15) if b.grounded else 0.0
	if b.grounded and hspeed > 0.4:
		_stride += dt * (4.2 + hspeed * 1.05)

	var breath := sin(_anim_t * 2.8) * 0.025
	var stride_s := sin(_stride)
	var stride_c := cos(_stride)

	if b.grounded:
		var bob := absf(stride_s) * 0.065 * run_amt
		_pelvis.position.y = 0.84 + breath + bob
		_leg_l.rotation.x = stride_s * 0.78 * run_amt
		_leg_r.rotation.x = -stride_s * 0.78 * run_amt
		_torso.rotation.x = -0.18 * run_amt + breath * 0.8
		_torso.rotation.y = -stride_s * 0.14 * run_amt
		_torso.rotation.z = stride_c * 0.04 * run_amt
	else:
		var air_t := clampf(b.vel.y / 14.0, -1.0, 1.0)
		_pelvis.position.y = 0.84 + air_t * 0.06
		_leg_l.rotation.x = lerpf(0.35, -0.55, (air_t + 1.0) * 0.5)
		_leg_r.rotation.x = lerpf(-0.20, 0.40, (air_t + 1.0) * 0.5)
		_torso.rotation.x = -0.10 + air_t * 0.12
		_torso.rotation.y = 0.0
		_torso.rotation.z = 0.0

	_head.rotation.x = -_torso.rotation.x * 0.5 + sin(_anim_t * 2.2) * 0.03
	_arm_l.rotation = Vector3(-stride_s * 0.65 * run_amt + breath * 1.4, 0.0, 0.08 + run_amt * 0.08)

	if _label:
		_label.scale = Vector3.ONE * (1.0 + _label_pop)

	# its hammer telegraphs: windup raises toward the attack direction, active swings through
	var A: Dictionary = Combat.ATTACKS[atk.kind]
	var w: Dictionary = Combat.POSES[atk.dir][0]
	var e: Dictionary = Combat.POSES[atk.dir][1]
	var rest := {"x": -0.5, "y": 0.0, "z": 0.0, "push": 0.0}
	var p := rest
	if atk.phase == "windup": p = Combat.lerp_pose(rest, w, Combat.ease_out(minf(1.0, atk.t / (A.windup + TELL))))
	elif atk.phase == "active": p = Combat.lerp_pose(w, e, Combat.ease_out(minf(1.0, atk.t / A.active)))
	elif atk.phase == "recover": p = Combat.lerp_pose(e, rest, Combat.ease_out(minf(1.0, atk.t / A.recover)))
	_torso.rotation.y += clampf(p.y * 0.22, -0.35, 0.35)
	_rig_pivot.rotation = Vector3(p.x, p.y, p.z)
	_rig_pivot.position.z = -0.08 - p.push
	var glow: bool = atk.phase == "windup" or atk.phase == "active"
	_head_mat.emission = Color.BLACK if not glow else (Color("#ff5a00") if Combat.is_special(atk.kind) else Color("#dd1810"))
