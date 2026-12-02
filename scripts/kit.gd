class_name Kit
## Mechanics for the kits that aren't the hammer: the Bender's element rules, his movement specials,
## and the bits of the Wizard's kit the BOT needs when it plays him (the player runs those in player.gd).
## The hammer never calls anything here except the status timers, which do nothing on an untouched Body.

# ---- element rules (see the Bender section of fighters.gd) ----
const SCORCH_TIME := 5.0      # s a cinder hit marks them
const SEAR_BONUS := 3.0       # extra % from a cinder hit on a scorched foe
const GUST_AIR_KB := 1.3      # gust knockback on an airborne foe
const ICE_KB := 1.2           # knockback taken while standing on an ice patch
const ICE_FRICTION := 0.2     # ice: friction ×0.2 (you slide)
const ICE_ACCEL := 0.4        # ice: ground acceleration ×0.4 (hard to change direction)
const BRACE_KB := 0.5         # STONESKIN: half knockback
const BRACE_HOLD := 0.05      # s it lingers after the brace ends
const RAMP_MAX := 3           # RIME DART stacks
const RAMP_STEP := 0.10       # each stack: 10% shorter timings
const RAMP_SPEED := 0.10      # ... and 10% faster darts
const RAMP_WINDOW := 0.9      # s to fire the next dart before the stacks drop
const SLING_REACH := 8.0      # a gust catches your QUARRY SHOTs this far out in front of you
const SLING_CONE := 30.0      # ... within this many degrees of your aim
const SLING_SPEED := 28.0
const SLING_LIFE := 0.8
const SLING_BONUS := 3.0
const ROOT_KB := 2.0          # the "launch speed" a root reports (for hit-stop/shake/sound)

## Damage dealt by the last element hit (base + any SEAR/sling bonus). Projectiles report it.
static var last_dealt := 0.0


## Count down element timers. Called every tick for every fighter; an untouched Body skips everything.
static func tick_status(b: Body, dt: float) -> void:
	if b.scorch_t > 0.0:
		b.scorch_t = maxf(0.0, b.scorch_t - dt)
	if b.iced_t > 0.0:
		b.iced_t = maxf(0.0, b.iced_t - dt)
	if b.brace_t > 0.0:
		b.brace_t = maxf(0.0, b.brace_t - dt)
	if b.root_t > 0.0:
		b.root_t = maxf(0.0, b.root_t - dt)
	if b.ramp_t > 0.0:
		b.ramp_t -= dt
		if b.ramp_t <= 0.0:
			b.ramp_t = 0.0
			b.ramp = 0


## Knockback multiplier from the target's own state (ice patch, stoneskin). 1.0 for everyone else.
static func kb_scale(t: Body) -> float:
	var k := 1.0
	if t.iced_t > 0.0:
		k *= ICE_KB
	if t.brace_t > 0.0:
		k *= BRACE_KB
	return k


## Move timing with the RIME DART ramp applied (`ramp` = stacks when the move was started).
static func timing(fighter: String, kind: String, dir: String, ramp := 0) -> Dictionary:
	var A := Combat.timing(fighter, kind, dir)
	if ramp > 0 and Combat.move(fighter, kind, dir).get("ramp", false):
		var k := 1.0 - RAMP_STEP * ramp
		return {"windup": A.windup * k, "active": A.active * k, "recover": A.recover * k}
	return A


## A Bender move lands (`m` has "elem"). Called from Combat.apply_hit. Returns the launch speed.
static func elem_hit(target: Body, m: Dictionary, kind: String, dir: String, yaw: float, fighter: String, bonus: float) -> float:
	var dealt: float = float(m.dmg) + bonus
	if m.elem == "cinder":
		if target.scorch_t > 0.0:
			dealt += SEAR_BONUS                        # SEAR: a cinder hit on a scorched foe
		target.scorch_t = SCORCH_TIME
	target.damage = minf(999.0, target.damage + dealt)
	last_dealt = dealt
	var speed: float = m.base + m.growth * target.damage
	if m.elem == "gust" and not target.grounded:
		speed *= GUST_AIR_KB
	speed *= kb_scale(target)
	target.used_up = false
	target.used_side = false
	target.held_t = 0.0
	target.slam = false
	target.root_t = 0.0                                # any hit breaks a root ...
	if m.get("root", 0.0) > 0.0 and target.grounded:   # ... except a root landing on someone standing
		target.vel = Vector3()
		target.root_t = m.root
		target.hitstun = 0.0                           # roots never stop you attacking
		return ROOT_KB
	target.vel = Combat.knock_dir(kind, dir, target, yaw, fighter) * speed
	if target.vel.y > 0.0:
		target.grounded = false
	target.hitstun = speed * 0.03
	return speed


## Each tick of a windup.
static func windup_fx(b: Body, m: Dictionary) -> void:
	if m.has("brace"):
		b.brace_t = maxf(b.brace_t, BRACE_HOLD)        # STONESKIN while bracing
	if (m.has("hop") and not b.used_up and not b.grounded) or (m.has("dash") and not b.used_side) \
			or m.has("slam") or (m.has("blast") and not b.used_up):
		b.vel.y = maxf(b.vel.y, -1.5)                  # hang in the air while it charges (like UPDRAFT)


## While a stone special is active, STONESKIN holds too.
static func active_tick(b: Body, m: Dictionary) -> void:
	if m.has("brace"):
		b.brace_t = maxf(b.brace_t, BRACE_HOLD)


## Once, when a Bender move goes active (after its projectile, if any, has been cast).
static func active_fx(b: Body, m: Dictionary, yaw: float, pitch: float, proj: Node, target: Body, fighter: String, dir: String) -> void:
	if m.get("ramp", false):
		b.ramp = mini(RAMP_MAX, b.ramp + 1)
		b.ramp_t = RAMP_WINDOW
	if m.has("hop") and not b.used_up:                 # GALE HOP: once per trip into the air
		var from_ground := b.grounded
		var f := Combat.fwd_of(yaw)
		b.used_up = true
		b.vel = Vector3(f.x * m.hop.fwd, m.hop.up, f.z * m.hop.fwd)
		b.grounded = false
		b.root_t = 0.0
		if from_ground and proj:
			proj.cast(b, yaw, 0.0, target, fighter, "fx", "hop")
	if m.has("dash") and not b.used_side:              # EMBER DASH: once per trip into the air
		b.used_side = true
		var sgn := 1.0 if dir == "right" else -1.0
		var ang := deg_to_rad(m.dash.get("fwd_deg", 0.0))   # slanted forward, so it also works facing the stage
		var r: Vector3 = (Combat.right_of(yaw) * sgn * cos(ang) + Combat.fwd_of(yaw) * sin(ang)) * m.dash.speed
		b.vel = Vector3(r.x, m.dash.up, r.z)
		b.blast_t = m.dash.time                        # no gravity during the dash
		b.root_t = 0.0
	if m.has("slam"):                                  # QUARRY SLAM: dive
		b.vel = Vector3(b.vel.x * 0.3, -m.slam.speed, b.vel.z * 0.3)
		b.blast_t = 0.0
		b.slam = true
	if m.get("elem", "") == "gust" and not m.has("proj") and not m.has("nohit") and proj:
		proj.gust(b, yaw, pitch)                       # a gust slings your own stones along your aim


## After movement each tick: a QUARRY SLAM in progress spikes whoever it drops onto, or shockwaves on the floor.
## Returns the launch speed if it hit someone directly, else -1.
static func slam_step(b: Body, yaw: float, target: Body, proj: Node, fighter: String) -> float:
	if not b.slam:
		return -1.0
	if b.hitstun > 0.0:
		b.slam = false
		return -1.0
	if b.grounded:
		b.slam = false
		if proj:
			proj.cast(b, yaw, 0.0, target, fighter, "fx", "slam")
		return -1.0
	if target and target.invuln <= 0.0:
		var hd := Vector2(target.pos.x - b.pos.x, target.pos.z - b.pos.z).length()
		var dy := target.pos.y - b.pos.y
		if hd < 1.3 and dy > -2.2 and dy < 0.9:
			b.slam = false
			var kb := Combat.apply_hit(target, "specialAir", "down", yaw, fighter)
			b.vel = Vector3()
			b.blast_t = 0.3                            # hang at the impact a beat, then fall
			return kb
	return -1.0


## The Wizard's self-moving spells, for the bot (the player does this inline in player.gd).
static func wizard_fx(b: Body, m: Dictionary, yaw: float, pitch: float) -> void:
	if m.has("blast") and not b.used_up:
		b.used_up = true
		var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
		b.vel = look * m.blast.speed
		b.blast_t = m.blast.time
		b.grounded = false
		b.hover_t = 0.0
	if m.has("self"):
		var fx: Dictionary = m.self
		b.vel += Combat.fwd_of(yaw) * fx.get("fwd", 0.0)
		b.vel.y = maxf(b.vel.y, fx.get("up", b.vel.y))
		b.hover_t = maxf(b.hover_t, fx.get("hover", 0.0))


## The Wizard's float, for the bot (same rule as player.gd's _float).
static func float_step(b: Body, dt: float, holding: bool) -> void:
	b.floating = false
	if b.grounded or b.hitstun > 0.0:
		b.hover_t = 0.0
		return
	if b.hover_t > 0.0:
		b.hover_t -= dt
		b.vel.y = maxf(b.vel.y, Tune.FLOAT_SINK)
		b.floating = true
	elif holding and b.vel.y <= 0.0 and b.float_left > 0.0:
		b.float_left -= dt
		b.vel.y = maxf(b.vel.y, Tune.FLOAT_SINK)
		b.floating = true


## Pitch that drops a shot (speed v, gravity g) onto a point `d` m away and `dy` m above the hand.
## A plain deterministic search, for auto-players.
static func lob_pitch(d: float, dy: float, v: float, g: float) -> float:
	var best := 0.0
	var err := INF
	for i in 81:
		var p := -0.6 + i * 0.02
		var vx := v * cos(p)
		if vx <= 0.1:
			continue
		var t := d / vx
		var y := v * sin(p) * t - 0.5 * g * t * t
		if absf(y - dy) < err:
			err = absf(y - dy)
			best = p
	return best
