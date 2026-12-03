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

# ---- kit mode: the bot can also play a ranged kit (the Bender, or the Wizard) instead of the hammer ----
# fighter = "hammer" runs the prototype's bot exactly as before; anything else runs _kit_tick.
const ROOT_REACT := 0.25         # s before a rooted bot jumps out of it
const KIT_COLOR := {"hammer": "#d9534f", "wizard": "#5a3f9e", "bender": "#2c5f66", "spiderguy": "#2f353d", "captain": "#59626d",
	"cube": "#e2a93b"}
const SPACING := {"bender": [3.5, 7.5], "spiderguy": [1.0, 2.4], "captain": [2.0, 4.5], "cube": [1.0, 2.2]}   # kit mode's favourite range (default 3-5.5 m)
const CUBE_FEET := [7.8 / 8.0, 11.8 / 12.0]  # CUBE GUY's walk / sprint over everyone else's
const CUBE_BURROW := 4.8                     # BURROW DASH (ground) carries him about this far
const CUBE_DROP_REACH := 2.6                 # above them: CUBE DROP when this close (the shockwave reaches 3.2 m)
const CAP_FEET := [7.6 / 8.0, 11.4 / 12.0]   # MASTER CAPTAIN GUY's walk / sprint over everyone else's
const CAP_LUNGE := 3.6                       # ARC BLADE carries him this far: never start one that ends past the edge
const SPG_FEET := [8.6 / 8.0, 12.6 / 12.0]   # SPIDER-GUY's walk / sprint over everyone else's
const SPG_KICK_LEAD := 0.06                     # WHIP KICK's windup: start it this early (+ TELL) for a reeled foe
const SPG_CAREFUL := 70.0                      # above this % (vs a caster) he keeps ...
const SPG_EDGE_MARGIN := 4.5                    # ... this far from the edge (everyone else: 2 m)
var fighter := "hammer"
var rival: Node                  # the opponent's node: SPIDER-GUY's HUNCH reads its swing (null = spells only)
var _cling_wait := 0.0
var pitch := 0.0                 # kit mode aims up/down (the hammer bot always swings level)
var respawn_at := RESPAWN        # where it comes back after a KO (bot-vs-bot sims move one of them)
var _root_wait := 0.0
var _strafe_t := 0.0
var _strafe_sign := 1.0
var _chain := 0                  # RIME DARTs left in the current burst

# visuals
var _rig_pivot: Node3D
var _head_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _label: Label3D
var _flash := 0.0
var _prev_pos := Vector3()


static func angle_to(a: float, c: float) -> float:
	return atan2(sin(c - a), cos(c - a))


static func off_main_stage(p: Body) -> bool:
	return absf(p.pos.x) > STAGE.x or absf(p.pos.z) > STAGE.y


func _ready() -> void:
	_build_rig()
	update_label()


func _build_rig() -> void:
	_body_mat = _mat("#d9534f", 0.7)
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.BLACK
	_add_mesh(_cyl(0.4, 0.4, 1.8), _body_mat, Vector3(0, 0.9, 0), self)
	var head := SphereMesh.new()
	head.radius = 0.3
	head.height = 0.6
	_add_mesh(head, _mat("#e8d6c8", 0.8), Vector3(0, 2.05, 0), self)
	var visor := BoxMesh.new()          # shows which way it faces (−z)
	visor.size = Vector3(0.42, 0.1, 0.12)
	var vm := _mat("#111111", 0.5)
	vm.emission_enabled = true
	vm.emission = Color("#220000")
	_add_mesh(visor, vm, Vector3(0, 2.08, -0.25), self)
	_rig_pivot = Node3D.new()
	_rig_pivot.position = Vector3(0.5, 1.3, -0.1)
	add_child(_rig_pivot)
	var handle := _add_mesh(_cyl(0.04, 0.045, 1.1), _mat("#6b4f36", 0.8), Vector3(0, 0, -0.55), _rig_pivot)
	handle.rotation.x = PI / 2
	var hb := BoxMesh.new()
	hb.size = Vector3(0.36, 0.22, 0.22)
	_head_mat = _mat("#9aa3b0", 0.4)
	_head_mat.metallic = 0.5
	_head_mat.emission_enabled = true
	_head_mat.emission = Color.BLACK
	_add_mesh(hb, _head_mat, Vector3(0, 0, -1.05), _rig_pivot)
	_label = Label3D.new()              # floating damage %
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 84
	_label.pixel_size = 0.006
	_label.outline_size = 14
	_label.outline_modulate = Color(0, 0, 0, 0.65)
	_label.position = Vector3(0, 2.4, 0)
	add_child(_label)


func _mat(c: String, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	return m


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


func _add_mesh(mesh: Mesh, mat: Material, at: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## Damage colour heats up white → yellow → orange → red as it climbs.
static func heat_color(dmg: float) -> Color:
	var t := minf(1.0, dmg / 150.0)
	return Color(1.0, (255.0 - 170.0 * t) / 255.0, (255.0 - 235.0 * minf(1.0, t * 1.6)) / 255.0)


func update_label() -> void:
	if _label:
		_label.text = "%d%%" % roundi(b.damage)
		_label.modulate = heat_color(b.damage)


func flash(special: bool) -> void:
	_flash = 0.35 if special else 0.18
	_body_mat.emission = Color("#ff6a00") if special else Color.WHITE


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


## Play a different fighter (kit mode) or the hammer. Recolours the body.
func set_fighter(f: String) -> void:
	fighter = f
	b.light = f == "spiderguy"
	b.hunch = f == "spiderguy"
	b.armored = false                    # (switching away from MASTER CAPTAIN GUY drops his armor)
	b.barrier = 0.0
	if f == "captain":
		Kit.cap_init(b)                  # heavy armor and a full BARRIER
	b.cube_cd = 0.0                      # (switching away from CUBE GUY drops his build/burrow state)
	b.slab_air = false
	b.burrow_t = 0.0
	if _body_mat:
		_body_mat.albedo_color = Color(KIT_COLOR.get(f, "#d9534f"))


## One physics tick.
func tick(dt: float) -> void:
	_prev_pos = b.pos
	if fighter != "hammer":
		_kit_tick(dt)
		return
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
	Kit.tick_status(b, dt)                  # a Bender's element effects wear off (no-op if never touched)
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
			if projectiles != null and not projectiles.blocks.is_empty():   # CUBE GUY's blocks in reach take the swing
				projectiles.melee_blocks(b, yaw, 0.0, "hammer", a.kind, a.dir)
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

	if b.root_t > 0.0:                      # ROOTED by a Bender: no walking; it jumps out after a beat
		wish = _rooted(dt)
	if projectiles != null and not projectiles.blocks.is_empty() and free and projectiles.block_in_way(b, wish):
		b.vel.y = Tune.JUMP_V               # a CUBE GUY block in the way: hop onto it
		b.grounded = false

	# --- move (same rules as you) ---
	var hv := Vector3(b.vel.x, 0, b.vel.z)
	var before := hv.length()
	var acc := ACCEL if b.grounded else AIR_ACCEL
	if b.iced_t > 0.0 and b.grounded:
		acc *= Kit.ICE_ACCEL                # on a Bender's ice patch: slidey
	if b.web_t > 0.0:
		acc *= Kit.WEB_SLOW                 # WEBBED by a SPIDER-GUY: slowed
	hv += wish * acc * dt
	if b.grounded and wish.length_squared() == 0.0:
		var fr := 5.0 if b.hitstun > 0.0 else Tune.FRICTION
		if b.iced_t > 0.0:
			fr *= Kit.ICE_FRICTION
		hv *= maxf(0.0, 1.0 - fr * dt)
	var top := SPRINT_SPEED if aware and (_sprinting or _dodge_t > 0.0) else SPEED
	if b.web_t > 0.0:
		top *= Kit.WEB_SLOW
	var cap := top if (b.grounded and b.hitstun == 0.0) else maxf(top, before - 4.0 * dt)
	if hv.length() > cap:
		hv = hv.normalized() * cap
	if b.root_t > 0.0 and b.grounded:
		hv = Vector3()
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


## Rooted: stand still, then hop out of it (a jump breaks a root). Returns the (empty) walk input.
func _rooted(dt: float) -> Vector3:
	if not b.grounded:
		b.root_t = 0.0
		_root_wait = 0.0
		return Vector3()
	if b.hitstun == 0.0:
		_root_wait += dt
		if _root_wait >= ROOT_REACT:
			_root_wait = 0.0
			b.root_t = 0.0
			b.vel.y = Tune.JUMP_V
			b.grounded = false
	return Vector3()


# ---------- kit mode: the bot plays the Bender or the Wizard ----------
# Same body rules, same telegraph (TELL) on its attacks, same reading of spells when `aware`.
# It keeps its favourite range, shoots at range, uses its close moves up close, and recovers with
# its own kit (Bender: EMBER DASH, double jump, GALE HOP. Wizard: double jump, float, BLAST-OFF).

func _kit_tick(dt: float) -> void:
	if fighter == "captain":
		Kit.cap_init(b)
		Kit.barrier_tick(b, dt)                      # the BARRIER recharges for the bot too
	if b.held_t > 0.0:                      # caught in a GRASPING HAND: frozen, can't act
		b.held_t -= dt
		b.pos = b.held_pos
		b.vel = Vector3()
		atk.phase = "idle"
		if b.held_t <= 0.0:
			b.hitstun = 0.15
		return
	b.hitstun = maxf(0.0, b.hitstun - dt)
	cooldown = maxf(0.0, cooldown - dt)
	Kit.tick_status(b, dt)
	if fighter == "spiderguy":
		b.light = true
		b.hunch = true
		b.invuln = maxf(0.0, b.invuln - dt)          # the HUNCH evasion wears off (bots have no other invuln)
		Kit.hunch_step(b, rival, projectiles, dt)   # HUNCH: a tell, and a sidestep every 8 s
	elif fighter == "captain":
		b.invuln = maxf(0.0, b.invuln - dt)          # THRUST DODGE's evasion wears off
	elif fighter == "cube":
		b.invuln = maxf(0.0, b.invuln - dt)          # BURROW DASH's evasion wears off
		Kit.cube_tick(b, dt, platforms)              # block cooldown, the air stepping stone
	var a := atk
	var dx := target.pos.x - b.pos.x
	var dz := target.pos.z - b.pos.z
	var dist := Vector2(dx, dz).length()
	var dy := target.pos.y - b.pos.y
	var wish := Vector3()
	var free := b.hitstun == 0.0
	var recovering := not b.grounded and (off_main_stage(b) or b.pos.y < -0.5)
	if fighter == "cube" and b.grounded and off_main_stage(b) and Kit.on_block(b, platforms):
		recovering = true                            # standing on his own stepping stone off the stage: head home
	_sprinting = false
	if free:
		var want_yaw := atan2(-dx, -dz)
		if (a.phase == "idle" or a.phase == "windup") and not recovering:
			var turn := angle_to(yaw, want_yaw)
			yaw += signf(turn) * minf(absf(turn), TURN_RATE * dt)
		if a.phase == "idle":
			pitch = clampf(atan2(dy + 0.4, maxf(dist, 0.1)), -0.8, 0.8)    # aim at their chest
		if recovering:
			wish = _kit_recover(a)
		elif fighter == "wizard" and projectiles and projectiles.holding(b):
			projectiles.throw(b, _edge_drag(), yaw)    # holding them: throw toward their nearest edge
			a.phase = "recover"
			a.t = 0.0
			a.kind = "special"
			a.dir = "neutral"
			a.cd = 0.6
			a.no_tell = true
		elif a.phase == "idle":
			wish = _kit_spacing(dist, dt)
			if cooldown == 0.0 and absf(angle_to(yaw, want_yaw)) < CONE and target.invuln == 0.0 and absf(dy) < 6.0:
				if fighter == "bender":
					_bender_pick(a, dist, dy)
				elif fighter == "spiderguy":
					_spider_pick(a, dist, dy)
				elif fighter == "captain":
					_captain_pick(a, dist, dy)
				elif fighter == "cube":
					_cube_pick(a, dist, dy)
				else:
					_wizard_pick(a, dist, dy)
	elif a.phase != "idle":
		a.phase = "idle"                             # getting hit cancels its swing
	if aware and free and a.phase == "idle" and not recovering:
		_read_spells()
		if _dodge_t > 0.0:
			_dodge_t -= dt
			wish = _dodge_dir
	if a.phase != "idle":
		_kit_swing(a, dt)
	if b.root_t > 0.0:
		wish = _rooted(dt)
	if projectiles != null and not projectiles.blocks.is_empty() and free and not recovering \
			and projectiles.block_in_way(b, wish):
		b.vel.y = Tune.JUMP_V                        # a CUBE GUY block in the way: hop onto it
		b.grounded = false
	_kit_move(wish, dt, recovering)


## Its move: windup (telegraphed) → active (cast / hit / move) → recover.
func _kit_swing(a: Dictionary, dt: float) -> void:
	var A := Kit.timing(fighter, a.kind, a.dir, a.get("ramp", 0))
	var m := Combat.move(fighter, a.kind, a.dir)
	var tell := 0.0 if a.get("no_tell", false) else TELL
	a.t += dt
	if a.phase == "windup":
		Kit.windup_fx(b, m)
		if a.t >= A.windup + tell + a.get("hold", 0.0):     # hold = a CAPTAIN charging his ARC PISTOL
			a.phase = "active"
			a.t = 0.0
			if projectiles != null and not projectiles.blocks.is_empty():   # CUBE GUY's blocks in reach take the swing
				projectiles.melee_blocks(b, yaw, pitch, fighter, a.kind, a.dir)
			if fighter == "captain":
				b.charge = clampf(a.get("hold", 0.0) / Kit.CHARGE_FULL, 0.0, 1.0)
			if m.has("proj") and projectiles:
				projectiles.cast(b, yaw, pitch, target, fighter, a.kind, a.dir)
			Kit.wizard_fx(b, m, yaw, pitch)
			if fighter == "bender":
				Kit.active_fx(b, m, yaw, pitch, projectiles, target, fighter, a.dir)
			elif fighter == "spiderguy":
				Kit.silk_active_fx(b, m, yaw, pitch, platforms, a.dir)
			elif fighter == "captain":
				Kit.cap_active_fx(b, m, yaw, a.dir)
			elif fighter == "cube":
				Kit.cube_active_fx(b, m, yaw, a.dir)
	elif a.phase == "active":
		Kit.active_tick(b, m)
		if not a.hit_done and not m.has("proj") and not m.has("nohit") and m.get("dmg", 0) > 0 \
				and Combat.in_reach(b, yaw, pitch, target, a.kind, a.dir, fighter):
			a.hit_done = true
			var kb := Combat.apply_hit(target, a.kind, a.dir, yaw, fighter)
			hit_player.emit(kb, Combat.is_special(a.kind))
		if a.t >= A.active:
			a.phase = "recover"
			a.t = 0.0
	elif a.phase == "recover" and a.t >= A.recover:
		a.phase = "idle"
		a.t = 0.0
		cooldown = a.get("cd", 0.5)
		if fighter == "spiderguy" and m.has("yank") and target.hitstun > 0.0:
			cooldown = 0.0                              # REEL-IN landed: kick them the moment they arrive


## Movement: the hammer bot's rules plus blast/dash flight (no gravity), the Wizard's float,
## the Bender's air control, and the slam.
func _kit_move(wish: Vector3, dt: float, recovering: bool) -> void:
	var hv := Vector3(b.vel.x, 0, b.vel.z)
	var before := hv.length()
	var air_k: float = Fighters.STATS.get(fighter, {}).get("air_accel", Tune.AIR_ACCEL) / Tune.AIR_ACCEL
	var acc: float = ACCEL if b.grounded else AIR_ACCEL * air_k
	if b.iced_t > 0.0 and b.grounded:
		acc *= Kit.ICE_ACCEL
	if b.web_t > 0.0:
		acc *= Kit.WEB_SLOW
	hv += wish * acc * dt
	if b.grounded and wish.length_squared() == 0.0:
		var fr := 5.0 if b.hitstun > 0.0 else Tune.FRICTION
		if b.iced_t > 0.0:
			fr *= Kit.ICE_FRICTION
		hv *= maxf(0.0, 1.0 - fr * dt)
	var top := SPRINT_SPEED if (_sprinting or _dodge_t > 0.0) else SPEED
	if fighter == "spiderguy":                          # his faster feet (8.6 / 12.6 vs 8 / 12), scaled to the bot's pace
		top *= SPG_FEET[1] if (_sprinting or _dodge_t > 0.0) else SPG_FEET[0]
	elif fighter == "captain":                          # heavier feet (7.6 / 11.4 vs 8 / 12)
		top *= CAP_FEET[1] if (_sprinting or _dodge_t > 0.0) else CAP_FEET[0]
	elif fighter == "cube":                             # (7.8 / 11.8 vs 8 / 12)
		top *= CUBE_FEET[1] if (_sprinting or _dodge_t > 0.0) else CUBE_FEET[0]
	if b.web_t > 0.0:
		top *= Kit.WEB_SLOW
	var cap := top if (b.grounded and b.hitstun == 0.0) else maxf(top, before - 4.0 * dt)
	if hv.length() > cap:
		hv = hv.normalized() * cap
	if b.root_t > 0.0 and b.grounded:
		hv = Vector3()
	b.vel.x = hv.x
	b.vel.z = hv.z
	var falls := true
	if fighter == "spiderguy":                          # zip reel, swing arc, wall cling (wish into a wall = cling)
		falls = not Kit.silk_move(b, dt, wish.normalized() if wish.length_squared() > 0.0 else wish, platforms)
	elif fighter == "captain":                          # THRUST DODGE / ARC BLADE hold his velocity
		falls = not Kit.cap_move(b, dt)
	elif fighter == "cube":                             # BURROW DASH holds his velocity, then pops out
		falls = not Kit.cube_move(b, dt, platforms, projectiles, target, yaw, fighter)
	if b.blast_t > 0.0:
		b.blast_t -= dt
	elif falls:
		b.vel.y = maxf(b.vel.y + Tune.GRAVITY * dt, Tune.MAX_FALL)
	if fighter == "wizard":
		Kit.float_step(b, dt, recovering)
	Phys.move(b, dt, platforms)
	if b.slam:
		var kb := Kit.slam_step(b, yaw, target, projectiles, fighter)
		if kb >= 0.0:
			hit_player.emit(kb, true)
	if Phys.out_of_bounds(b):
		knock_out()


## Keep its favourite range: close in when far, back off when crowded (not off the edge), strafe between.
func _kit_spacing(dist: float, dt: float) -> Vector3:
	var lo: float = SPACING.get(fighter, [3.0, 5.5])[0]
	var hi: float = SPACING.get(fighter, [3.0, 5.5])[1]
	var tx := clampf(target.pos.x, -STAGE.x + 1.0, STAGE.x - 1.0)
	var tz := clampf(target.pos.z, -STAGE.y + 1.0, STAGE.y - 1.0)
	var to := Vector3(tx - b.pos.x, 0, tz - b.pos.z)
	if to.length() < 0.05:
		return Vector3()
	var home := Vector3(-b.pos.x, 0, -b.pos.z)
	var margin := 2.0
	if fighter == "spiderguy" and aware and b.damage > SPG_CAREFUL:
		margin = SPG_EDGE_MARGIN                   # light and at KO %: don't get zoned near the edge
	var near_edge := absf(b.pos.x) > STAGE.x - margin or absf(b.pos.z) > STAGE.y - margin
	var w: Vector3
	if fighter == "cube" and not b.grounded and target.pos.y < b.pos.y - 1.0:
		return to.normalized()                     # CUBE GUY in the air above them: get on top for the CUBE DROP
	if fighter == "spiderguy" and aware and dist > hi:
		w = _aware_approach(to.normalized(), to, dist, dt)   # vs a caster: sprint in, zig-zag, around orbs
		_sprinting = true
	elif fighter == "captain" and dist > hi and rival != null and rival.get("fighter") in ["wizard", "bender"]:
		w = _aware_approach(to.normalized(), to, dist, dt)   # CAPTAIN vs a caster: sprint in, zig-zag, around orbs
		_sprinting = true
	elif fighter == "cube" and dist > hi and rival != null and rival.get("fighter") != "hammer":
		w = _aware_approach(to.normalized(), to, dist, dt)   # CUBE GUY vs anyone with shots: sprint in, zig-zag
		_sprinting = true
	elif dist > hi:
		w = to.normalized()
		_sprinting = dist > hi + 3.0
	elif dist < lo and not near_edge:
		w = -to.normalized()
	else:
		_strafe_t -= dt
		if _strafe_t <= 0.0:
			_strafe_t = 1.0
			_strafe_sign = -_strafe_sign
		w = Vector3(-to.z, 0, to.x).normalized() * _strafe_sign * 0.7
	if near_edge and home.length() > 0.1:
		w = (w + home.normalized()).normalized()
	return w


## Off the stage: head home with its own recovery.
func _kit_recover(a: Dictionary) -> Vector3:
	if fighter == "spiderguy":
		return _spider_recover(a)
	if fighter == "captain":
		return _captain_recover(a)
	if fighter == "cube":
		return _cube_recover(a)
	var home := Vector3(-b.pos.x, 0, -b.pos.z).normalized()
	yaw = atan2(b.pos.x, b.pos.z)                           # face the stage
	if a.phase != "idle" or b.hitstun > 0.0:
		return home
	var beyond := maxf(absf(b.pos.x) - STAGE.x, absf(b.pos.z) - STAGE.y)
	if fighter == "bender":
		# jump, then GALE HOP, and keep EMBER DASH for the last stretch (unless it's very far out)
		var dash_now := not b.used_side and b.pos.y > -4.0 \
			and (beyond > 7.0 or (beyond > 1.0 and b.used_up and b.vel.y < 0.0 and b.pos.y < 3.0))
		if dash_now:
			_kit_start(a, "special", "right", 0.3, false)   # EMBER DASH (it slants forward, toward the stage)
		elif b.vel.y < 0.0 and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
		elif b.vel.y < 0.0 and b.pos.y < 1.5 and b.air_jumps >= Tune.MAX_AIR_JUMPS and not b.used_up:
			_kit_start(a, "special", "up", 0.3, false)       # GALE HOP
	else:
		if b.vel.y < 0.0 and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
		elif b.vel.y < 0.0 and b.pos.y < 1.2 and b.air_jumps >= Tune.MAX_AIR_JUMPS and not b.used_up:
			pitch = clampf(atan2(1.5 - b.pos.y, maxf(0.5, beyond + 3.0)), -0.3, 1.2)
			_kit_start(a, "special", "up", 0.3, false)       # BLAST-OFF toward a point inside the edge
	return home


func _kit_start(a: Dictionary, base: String, dir: String, cd: float, tell := true) -> void:
	_start(a, Combat.move_kind(base, b.grounded), dir, 0.0)
	a.cd = cd
	a.no_tell = not tell
	a.ramp = b.ramp
	a.hold = 0.0


## Which sideways move sends the target toward its nearest edge.
func _edge_side() -> String:
	var out := Vector3(target.pos.x / STAGE.x, 0, target.pos.z / STAGE.y)
	return "right" if Combat.right_of(yaw).dot(out) >= 0.0 else "left"


## Throw direction (Wizard's hand) toward the target's nearest edge.
func _edge_drag() -> String:
	var out := Vector3(target.pos.x / STAGE.x, 0, target.pos.z / STAGE.y)
	var f := Combat.fwd_of(yaw)
	var r := Combat.right_of(yaw)
	if f.dot(out) >= absf(r.dot(out)):
		return "neutral"
	return "right" if r.dot(out) > 0.0 else "left"


func _bender_pick(a: Dictionary, dist: float, dy: float) -> void:
	var roll: float = rand.call()
	if b.grounded:
		if _chain > 0 and dist < 12.0:
			_chain -= 1
			_kit_start(a, "normal", "neutral", 0.0)                       # RIME DART burst
		elif dist < 2.6 and absf(dy) < 1.5:
			if dist < 1.7 and roll < 0.3 and target.grounded:
				_kit_start(a, "special", "up", 0.8)                       # GALE HOP: get off me
			else:
				_kit_start(a, "normal", _edge_side(), 0.55)               # GUST PALM toward the edge
		elif dy > 1.5 and dist < 6.0:
			_kit_start(a, "normal", "up", 0.5)                            # CINDER ARC: anti-air
		elif target.root_t > 0.0 and dist > 2.0 and dist < 9.0:
			pitch = -atan2(Tune.EYE, dist)                                # QUARRY PILLAR under the rooted foe
			_kit_start(a, "special", "down", 0.6)
		elif target.damage > 100.0 and dist < 11.0 and roll < 0.6:
			pitch = Kit.lob_pitch(dist, dy + 0.9 - (Tune.EYE - 0.25), 13.0, 4.0)
			_kit_start(a, "special", "neutral", 0.6)                      # QUARRY SHOT to finish
		elif dist > 11.0:
			if roll < 0.4:
				pitch = Kit.lob_pitch(dist, dy + 0.9 - (Tune.EYE - 0.25), 13.0, 4.0)
				_kit_start(a, "special", "neutral", 0.7)
		elif roll < 0.35:
			_chain = 2
			_kit_start(a, "normal", "neutral", 0.0)
		elif roll < 0.6 and dist > 5.0 and dist < 8.5:
			_kit_start(a, "special", "left" if rand.call() < 0.5 else "right", 0.6)   # CINDER CURVE
		elif roll < 0.8 and target.grounded:
			pitch = Kit.lob_pitch(dist, dy + 0.3 - (Tune.EYE - 0.25), 17.0, 26.0)
			_kit_start(a, "normal", "down", 0.6)                          # RIME ROOT
		else:
			pitch = Kit.lob_pitch(dist, dy + 0.9 - (Tune.EYE - 0.25), 13.0, 4.0)
			_kit_start(a, "special", "neutral", 0.7)                      # QUARRY SHOT
	else:
		if dist < 2.3 and absf(dy) < 2.0:
			_kit_start(a, "normal", "neutral", 0.5)                       # GUST RING
		elif dy < -1.0 and dist < 3.0:
			_kit_start(a, "normal", "down", 0.6)                          # QUARRY DROP
		elif dy > 1.0 and dist < 6.0:
			_kit_start(a, "normal", "up", 0.5)                            # CINDER ARC
		elif dist < 7.0:
			_kit_start(a, "normal", _edge_side(), 0.5)                    # SLEET FAN


## SPIDER-GUY off the stage (Kit.spider_recovery decides): cling and jump off the wall, LOOP SWING and the
## double jump to close the distance, TETHER ZIP once the ledge is within the line's reach.
func _spider_recover(a: Dictionary) -> Vector3:
	var home := Vector3(-b.pos.x, 0, -b.pos.z).normalized()
	var plan := Kit.spider_recovery(b, a.phase == "idle" and b.hitstun == 0.0, a.dir if a.phase != "idle" else "")
	yaw = plan.yaw
	if plan.act == "wall_jump":
		Kit.wall_jump(b)
	elif plan.act == "jump":
		b.vel.y = Tune.AIR_JUMP_V
		b.air_jumps += 1
	elif plan.act == "zip":
		pitch = plan.pitch
		_kit_start(a, "special", "up", 0.3, false)                # TETHER ZIP to the ledge
	elif plan.act == "swing":
		_kit_start(a, "special", "right", 0.3, false)             # LOOP SWING, aimed so it carries you home
	return home


## SPIDER-GUY: web them (SILK SHOT bursts, SNARE NET, TRIPLINE), REEL-IN and kick, WHIP KICK toward the edge.
func _spider_pick(a: Dictionary, dist: float, dy: float) -> void:
	var roll: float = rand.call()
	var to := Vector3(target.pos.x - b.pos.x, 0, target.pos.z - b.pos.z)
	var closing := -Vector3(target.vel.x, 0, target.vel.z).dot(to / maxf(dist, 0.01))   # m/s they're coming at us
	if b.grounded and target.hitstun > 0.0 and closing > 2.0 and dist < 2.6 + closing * (SPG_KICK_LEAD + TELL) \
			and dist < 7.0 and absf(dy) < 1.5:
		_kit_start(a, "normal", _edge_side(), 0.35)               # REELED IN: the WHIP KICK meets them as they land
		return
	if b.grounded and not target.grounded and off_main_stage(target):
		# they're recovering: never REEL-IN (that pulls them home). Web them (slower in the air) or net them down.
		if dist < 9.0 and roll < 0.5:
			pitch = Kit.lob_pitch(dist, dy + 0.9 - (Tune.EYE - 0.25), 16.0, 22.0)
			_kit_start(a, "normal", "down", 0.4)                  # SNARE NET: knocks an airborne foe down
		elif dist < 10.0:
			_kit_start(a, "normal", "neutral", 0.3)               # SILK SHOT: WEBBED, pushed away
		return
	if b.grounded:
		if not target.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
			b.vel.y = Tune.JUMP_V                                     # hop up after an airborne foe
			b.grounded = false
			return
		if _chain > 0 and dist < 10.0:
			_chain -= 1
			_kit_start(a, "normal", "neutral", 0.0)                   # SILK SHOT burst
		elif dist < 2.6 and absf(dy) < 1.5:
			if dy > 0.8 or roll < 0.25:
				_kit_start(a, "normal", "up", 0.5)                    # HANDSPRING KICK
			elif target.damage > 80.0 and roll < 0.6:
				_kit_start(a, "special", _edge_side(), 0.6)           # LOOP SWING through them toward the edge
			else:
				_kit_start(a, "normal", _edge_side(), 0.45)           # WHIP KICK toward the edge
		elif dy > 1.5 and dist < 2.0:
			_kit_start(a, "normal", "up", 0.5)                        # HANDSPRING KICK: anti-air
		elif dist < 4.5 and (target.hitstun > 0.0 or target.root_t > 0.0 or roll < 0.5):
			cooldown = 0.1                                            # reeled in / snared / close: step in and kick
		elif (target.root_t > 0.0 or target.web_t > 0.0) and dist > 3.2 and dist < 11.0 and roll < 0.8:
			_kit_start(a, "special", "neutral", 0.15)                 # REEL-IN the snared foe, then kick
		elif dist > 10.0:
			if roll < 0.5:
				_chain = 1
				_kit_start(a, "normal", "neutral", 0.0)
		elif roll < 0.3:
			_chain = 1
			_kit_start(a, "normal", "neutral", 0.0)                   # SILK SHOT x2: webbed
		elif roll < 0.6 and target.grounded and dist < 9.0:
			pitch = Kit.lob_pitch(dist, dy + 0.3 - (Tune.EYE - 0.25), 16.0, 22.0)
			_kit_start(a, "normal", "down", 0.5)                      # SNARE NET
		elif roll < 0.72 and target.grounded and dist > 2.5 and dist < 8.0:
			pitch = -atan2(Tune.EYE, dist)
			_kit_start(a, "special", "down", 0.6)                     # TRIPLINE at their feet
		else:
			_kit_start(a, "special", "neutral", 0.6)                  # REEL-IN
	else:
		if dist < 2.3 and absf(dy) < 2.0:
			_kit_start(a, "normal", "neutral" if roll < 0.4 else _edge_side(), 0.4)   # CORKSCREW / SCISSOR KICK
		elif dy > 1.0 and dist < 2.0:
			_kit_start(a, "normal", "up", 0.4)                        # FLIP KICK
		elif dy < -1.0 and dist < 2.5 and not off_main_stage(b):
			_kit_start(a, "normal", "down", 0.5)                      # DIVE KICK
		elif dy < -1.0 and dist < 4.0:
			_kit_start(a, "special", "down", 0.5)                     # SILK DROP
		elif dist < 9.0:
			_kit_start(a, "special", "neutral", 0.4)                  # REEL-IN


## MASTER CAPTAIN GUY off the stage (Kit.captain_recovery decides): THRUST DODGE toward home when far out,
## then the double jump and THRUST HOP below lip height.
func _captain_recover(a: Dictionary) -> Vector3:
	var home := Vector3(-b.pos.x, 0, -b.pos.z).normalized()
	var plan := Kit.captain_recovery(b, a.phase == "idle" and b.hitstun == 0.0, a.dir if a.phase != "idle" else "")
	yaw = plan.yaw
	if plan.act == "dodge":
		_kit_start(a, "special", "right", 0.3, false)             # THRUST DODGE, yawed so it heads home
	elif plan.act == "jump":
		b.vel.y = Tune.AIR_JUMP_V
		b.air_jumps += 1
	elif plan.act == "hop":
		_kit_start(a, "special", "up", 0.3, false)                # THRUST HOP
	return home


## Would an ARC BLADE started now end safely on the stage?
func _cap_lunge_safe() -> bool:
	var e := b.pos + Combat.fwd_of(yaw) * CAP_LUNGE
	return absf(e.x) < STAGE.x - 1.0 and absf(e.z) < STAGE.y - 1.0


## MASTER CAPTAIN GUY: STOCK SMASH / ARC BLADE toward the edge up close, BURST CARBINE, TUMBLE FRAG and
## CLING CHARGE at mid range, charged ARC PISTOL shots, edge-guards with bolts and frags, ORBITAL DROP from above.
func _captain_pick(a: Dictionary, dist: float, dy: float) -> void:
	var roll: float = rand.call()
	var hand := Tune.EYE - 0.25
	if b.grounded and not target.grounded and off_main_stage(target):
		# they're recovering: a charged bolt, a burst, or a frag where they'll come back
		if dist < 13.0 and roll < 0.45:
			_kit_start(a, "special", "neutral", 0.4)              # ARC PISTOL, half charged
			a.hold = 0.45
		elif dist < 11.0 and roll < 0.8:
			_kit_start(a, "normal", "neutral", 0.35)              # BURST CARBINE
		elif dist < 9.0:
			pitch = Kit.lob_pitch(dist, dy + 0.5 - hand, 15.0, 22.0)
			_kit_start(a, "normal", "down", 0.5)                  # TUMBLE FRAG
		return
	if target.grounded and dy > 2.5 and dist < 5.0:              # they're up on a platform: jump up after them
		if b.grounded:
			b.vel.y = Tune.JUMP_V
			b.grounded = false
		elif b.vel.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
		cooldown = 0.1
		return
	if b.grounded:
		if not target.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
			if dy < 2.6 and dist < 1.8:
				_kit_start(a, "normal", "up", 0.4)                # STOCK LIFT: anti-air
			else:
				b.vel.y = Tune.JUMP_V                             # hop up after an airborne foe
				b.grounded = false
			return
		if dist < 2.4 and absf(dy) < 1.5:
			if dy > 0.8:
				_kit_start(a, "normal", "up", 0.45)               # STOCK LIFT
			elif target.damage > 90.0 and roll < 0.4 and _cap_lunge_safe():
				_kit_start(a, "special", _edge_side(), 0.5)       # ARC BLADE through them toward the edge
			else:
				_kit_start(a, "normal", _edge_side(), 0.45)       # STOCK SMASH toward the edge
		elif dy > 1.5 and dist < 1.8:
			_kit_start(a, "normal", "up", 0.45)                   # STOCK LIFT: anti-air
		elif dist < 4.5 and absf(dy) < 1.2 and roll < 0.4 and _cap_lunge_safe():
			_kit_start(a, "special", _edge_side(), 0.5)           # ARC BLADE: lunge in
		elif dist < 4.5 and roll < 0.75:
			cooldown = 0.1                                        # step in for the STOCK SMASH
		elif target.damage > 100.0 and dist < 13.0 and roll < 0.6:
			if roll < 0.4:
				_kit_start(a, "special", "neutral", 0.5)          # ARC PISTOL, full charge: the finisher
				a.hold = Kit.CHARGE_FULL
			else:
				pitch = Kit.lob_pitch(dist, dy + 0.9 - hand, 17.0, 18.0)
				_kit_start(a, "special", "down", 0.6)             # CLING CHARGE at them
		elif dist > 11.0:
			if roll < 0.5:
				_kit_start(a, "normal", "neutral", 0.4)           # BURST CARBINE while closing in
		elif roll < 0.3:
			_kit_start(a, "normal", "neutral", 0.4)               # BURST CARBINE
		elif roll < 0.5 and target.grounded:
			pitch = Kit.lob_pitch(maxf(1.0, dist - 1.0), dy + 0.2 - hand, 15.0, 22.0)
			_kit_start(a, "normal", "down", 0.6)                  # TUMBLE FRAG (lands short, rolls to them)
		elif roll < 0.65:
			pitch = Kit.lob_pitch(dist, dy + 0.9 - hand, 17.0, 18.0)
			_kit_start(a, "special", "down", 0.7)                 # CLING CHARGE at them
		else:
			_kit_start(a, "special", "neutral", 0.5)              # ARC PISTOL, charged
			a.hold = 0.2 + 0.6 * rand.call()
	else:
		if dist < 2.3 and absf(dy) < 2.0:
			_kit_start(a, "normal", _edge_side(), 0.4)            # STOCK SMASH (air)
		elif dy > 1.0 and dist < 1.8:
			_kit_start(a, "normal", "up", 0.4)                    # STOCK LIFT (air)
		elif dy < -1.5 and dist < 1.6 and not off_main_stage(b):
			_kit_start(a, "special", "down", 0.6)                 # ORBITAL DROP
		elif dist < 10.0:
			_kit_start(a, "normal", "neutral", 0.4)               # BURST CARBINE


## CUBE GUY off the stage (Kit.cube_recovery decides): BURROW DASH toward home when far out, the double jump,
## a SLAB DOWN stepping stone under his feet, BOUNCE LEAP; standing on his stone, he jumps toward home.
func _cube_recover(a: Dictionary) -> Vector3:
	var home := Vector3(-b.pos.x, 0, -b.pos.z).normalized()
	var plan := Kit.cube_recovery(b, a.phase == "idle" and b.hitstun == 0.0, a.dir if a.phase != "idle" else "")
	yaw = plan.yaw
	if plan.act == "dash":
		_kit_start(a, "special", "right", 0.3, false)             # BURROW DASH (air), yawed so it heads home
	elif plan.act == "jump":
		if b.grounded:                                            # off his stepping stone
			b.vel.y = Tune.JUMP_V
			b.grounded = false
		else:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
	elif plan.act == "slab":
		_kit_start(a, "special", "neutral", 0.3, false)           # SLAB DOWN under his feet
	elif plan.act == "leap":
		_kit_start(a, "special", "up", 0.3, false)                # BOUNCE LEAP
	return home


## Would a ground BURROW DASH started now end on the stage? (It stops at the edge anyway; this keeps him off it.)
func _cube_burrow_safe() -> bool:
	var e := b.pos + Combat.fwd_of(yaw) * CUBE_BURROW
	return absf(e.x) < STAGE.x - 1.5 and absf(e.z) < STAGE.y - 1.5


## CUBE GUY: CHIP SWING toward the edge / DIG STRIKE / BLOCK PUNCH up close, BRICK UPPERCUT anti-air, BURROW DASH in
## from mid range, SLAB DOWN cover against a caster, a BOUNCE LEAP onto them that ends in a CUBE DROP.
func _cube_pick(a: Dictionary, dist: float, dy: float) -> void:
	var roll: float = rand.call()
	var caster: bool = rival != null and rival.get("fighter") in ["wizard", "bender", "captain"]
	if b.grounded and not target.grounded and off_main_stage(target):
		# they're recovering: meet them at the ledge with a swing
		if dist < 2.5 and absf(dy) < 1.8:
			_kit_start(a, "normal", _edge_side(), 0.4)            # CHIP SWING
		elif dist < 1.8 and dy > 1.0 and dy < 2.6:
			_kit_start(a, "normal", "up", 0.4)                    # BRICK UPPERCUT
		return
	if target.grounded and dy > 2.5 and dist < 5.0:              # they're up on a platform: jump up after them
		if b.grounded:
			b.vel.y = Tune.JUMP_V
			b.grounded = false
		elif b.vel.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
		cooldown = 0.1
		return
	if b.grounded:
		if not target.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
			if dy < 2.6 and dist < 1.8:
				_kit_start(a, "normal", "up", 0.4)                # BRICK UPPERCUT: anti-air
			else:
				b.vel.y = Tune.JUMP_V                             # hop up after an airborne foe
				b.grounded = false
			return
		if dist < 2.3 and absf(dy) < 1.5:
			if dy > 0.8:
				_kit_start(a, "normal", "up", 0.45)               # BRICK UPPERCUT
			elif roll < 0.6:
				_kit_start(a, "normal", _edge_side(), 0.45)       # CHIP SWING toward the edge
			elif roll < 0.8:
				_kit_start(a, "normal", "down", 0.45)             # DIG STRIKE
			else:
				_kit_start(a, "normal", "neutral", 0.3)           # BLOCK PUNCH
		elif dy > 1.5 and dist < 1.8:
			_kit_start(a, "normal", "up", 0.45)                   # BRICK UPPERCUT: anti-air
		elif dist > 3.4 and dist < 6.2 and absf(dy) < 1.0 and roll < 0.75 and _cube_burrow_safe():
			_kit_start(a, "special", "down", 0.5)                 # BURROW DASH under them, pop out
		elif dist > 3.5 and dist < 7.0 and roll < 0.55 and target.grounded and not off_main_stage(target):
			_kit_start(a, "special", "up", 0.2)                   # BOUNCE LEAP at them (then a CUBE DROP)
		elif caster and dist > 6.0 and roll < 0.8 and b.cube_cd == 0.0 and projectiles and projectiles.block_count(b) < 2:
			_kit_start(a, "special", "neutral", 0.3)              # SLAB DOWN: cover from their shots
		elif dist < 4.5:
			cooldown = 0.1                                        # step in for the CHIP SWING
	else:
		if dy < -1.0 and dist < CUBE_DROP_REACH and target.grounded == (dist > 1.3) and not off_main_stage(b) \
				and not off_main_stage(target):
			_kit_start(a, "special", "down", 0.6)                 # CUBE DROP: onto them, or the shockwave beside them
		elif dist < 2.3 and absf(dy) < 2.0:
			_kit_start(a, "normal", _edge_side() if roll < 0.6 else "neutral", 0.4)   # CHIP SWING / BLOCK PUNCH (air)
		elif dy > 1.0 and dist < 1.8:
			_kit_start(a, "normal", "up", 0.4)                    # CUBE HEADER
		elif dy < -1.0 and dist < 2.0:
			_kit_start(a, "normal", "down", 0.4)                  # BRICK STOMP


func _wizard_pick(a: Dictionary, dist: float, dy: float) -> void:
	var roll: float = rand.call()
	if not b.grounded:
		if dist < 4.0:
			_kit_start(a, "normal", "neutral", 0.5)                       # ARCANE POP
		else:
			_kit_start(a, "special", "right", 0.6)                        # MAGIC MISSILE
	elif dist < 2.3 and absf(dy) < 1.5:
		_kit_start(a, "normal", _edge_side(), 0.5)                        # TOME SMACK toward the edge
	elif dy > 1.5 and dist < 3.5:
		_kit_start(a, "normal", "up", 0.5)                                # FIREBALL
	elif target.damage > 70.0 and not off_main_stage(target) and dist < 12.0:
		_kit_start(a, "special", "down", 1.0)                             # GRASPING HAND, then a throw
	elif roll < 0.55:
		_kit_start(a, "special", "right", 0.5)                            # MAGIC MISSILE
	elif roll < 0.77 and dist < 9.0:
		_kit_start(a, "special", "neutral", 0.45)                         # WATER STREAM
	else:
		_kit_start(a, "special", "left", 0.6)                             # THUNDER BALL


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
	b.pos = respawn_at
	b.clear_status()
	b.blast_t = 0.0
	b.float_left = Tune.FLOAT_TIME
	b.hover_t = 0.0
	_chain = 0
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
	var wobble := sin(Time.get_ticks_msec() / 40.0) * 0.25 if b.hitstun > 0.0 else 0.0   # wobble while stunned
	rotation = Vector3(0, yaw, wobble)
	if _flash > 0.0:
		_flash -= dt
		if _flash <= 0.0:
			_body_mat.emission = Color.BLACK
	# its hammer telegraphs: windup raises toward the attack direction, active swings through
	var A: Dictionary = Combat.ATTACKS[atk.kind] if fighter == "hammer" else Kit.timing(fighter, atk.kind, atk.dir, atk.get("ramp", 0))
	var w: Dictionary = Combat.POSES[atk.dir][0]
	var e: Dictionary = Combat.POSES[atk.dir][1]
	var rest := {"x": -0.5, "y": 0.0, "z": 0.0, "push": 0.0}
	var p := rest
	if atk.phase == "windup": p = Combat.lerp_pose(rest, w, Combat.ease_out(minf(1.0, atk.t / (A.windup + TELL))))
	elif atk.phase == "active": p = Combat.lerp_pose(w, e, Combat.ease_out(minf(1.0, atk.t / A.active)))
	elif atk.phase == "recover": p = Combat.lerp_pose(e, rest, Combat.ease_out(minf(1.0, atk.t / A.recover)))
	_rig_pivot.rotation = Vector3(p.x, p.y, p.z)
	_rig_pivot.position.z = -0.1 - p.push
	var glow: bool = atk.phase == "windup" or atk.phase == "active"
	_head_mat.emission = Color.BLACK if not glow else (Color("#ff5a00") if Combat.is_special(atk.kind) else Color("#aa1111"))
