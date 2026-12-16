class_name Kit
## Mechanics for the kits that aren't the hammer: the Bender's element rules, his movement specials,
## the bits of the Wizard's kit the BOT needs when it plays him (the player runs those in player.gd),
## and SPIDER-GUY's rules (WEBBED, YANK, TETHER ZIP, LOOP SWING, wall CLING, HUNCH; bottom of the file).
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

# ---- SPIDER-GUY (see his section of fighters.gd) ----
const WEB_SLOW := 0.6         # WEBBED: walk/sprint/air speed and acceleration ×0.6
const LIGHT_KB := 1.0       # he is as heavy as everyone for knockback taken (was 1.04 before the buff)
const YANK_MAX := 22.0        # REEL-IN: fastest horizontal pull (m/s)
const YANK_STUN := 0.25       # ... hitstun from the tug (the hop itself lasts ~0.4 s)
const ZIP_SPEED := 26.0       # TETHER ZIP: reel speed
const ZIP_REACH := 16.0       # ... how far the line reaches for an anchor
const ZIP_CONE := 40.0        # ... anchors within this many degrees of your aim count
const ZIP_MAX_T := 0.7        # ... longest reel
const ZIP_FREE := 9.0         # ... no anchor in reach: a free zip this far along your aim
const ZIP_LIP_UP := 0.9       # ... a ledge zip ends this far above the lip ...
const ZIP_LIP_IN := 0.7       # ... and this far in from the edge
const SWING_SPEED := 16.0     # LOOP SWING
const SWING_FWD := 0.55       # ... forward share of its direction (with 0.85 sideways: slanted ~33° forward)
const SWING_FROM_AIR := -35.0 # ... the arc's angle (degrees above level) goes from this ...
const SWING_FROM_GROUND := 10.0
const SWING_TO := 40.0        # ... to this
const CLING_TIME := 0.8       # wall cling: longest hold
const CLING_MAX := 2          # ... clings per trip into the air
const WALL_JUMP_UP := 13.0    # jump off the wall: up ...
const WALL_JUMP_OUT := 2.5    # ... and a little away from it
const HUNCH_LEAD := 0.10      # HUNCH: a melee hit this close (s) to going active, already in reach
const HUNCH_PROJ := 0.15      # ... or a spell this close (s) to reaching you
const HUNCH_CUE := 0.4        # ... shows the tell this long
const HUNCH_COOLDOWN := 4.0   # ... the sidestep: at most once every 4 s
const HUNCH_EVADE := 0.3      # ... s of evasion (hits pass through you)
const HUNCH_STEP := 9.0       # ... sidestep speed (m/s), toward the middle of the stage

# ---- MASTER CAPTAIN GUY (see his section of fighters.gd) ----
const HEAVY_KB := 0.95        # armor: he always takes ×0.95 knockback
const BARRIER_MAX := 30.0     # BARRIER: points when full
const BARRIER_SOAK := 0.5     # ... while it has charge it soaks this share of each hit's damage % (up to what's left)
const BARRIER_KB := 0.8       # ... and the hit's knockback is ×0.8 (on top of the armor)
const BARRIER_DELAY := 3.0    # ... it starts recharging this long after the last hit taken
const BARRIER_RATE := 16.0    # ... at this many points/s (empty → full in ~1.9 s)
const CHARGE_FULL := 0.9      # ARC PISTOL: s of aim-hold for a full charge

# ---- CUBE GUY (see his section of fighters.gd) ----
const CUBE_CHIP_BARRIER := 2.0  # a CHIP SWING on a MASTER CAPTAIN GUY: isn't soaked, drains ×2 its damage from his BARRIER
const CUBE_SIZE := 1.5        # every placed block is a 1.5 m cube (solid: chest-high cover, and footing)
const CUBE_MAX := 3           # blocks alive per CUBE GUY at once (placing more removes his oldest)
const CUBE_LIFE := 6.0        # s a block lasts
const CUBE_COOLDOWN := 0.8    # s between placements (a placement that places nothing doesn't count)
const CUBE_HP := 14.0         # damage % a block soaks before it breaks (a CHIP SWING breaks it in one hit)
const CUBE_AHEAD := 1.8       # SLAB DOWN on the ground: the block's centre is this far in front of you
const CUBE_STAIR_AHEAD := 2.0 # STAIR RAISE: the first step's centre this far out (then 1.5 m out and up per step)
const BURROW_POP := 6.0       # BURROW DASH (ground): m/s up when he pops out
const BURROW_SINK := 1.0      # ... how far his view/body dips under the floor line while burrowing (looks only)
const BURROW_EDGE := 0.7      # ... it stops when there's no floor this far ahead (it never takes him off the stage)

# ---- RESTLESS GAMBLER (see his section of fighters.gd) ----
const GAM_BUFF_TIME := 9.0    # s a SLOT MACHINE buff lasts
const GAM_SLOT_CD := 5.0      # s cooldown between SLOT MACHINE spins
const GAM_SPEED_MULT := 1.35  # SPEED / JACKPOT movement speed & air-accel multiplier
const GAM_STR_MULT := 1.35    # STRENGTH / JACKPOT damage & knockback multiplier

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
	if b.web_t > 0.0:
		b.web_t = maxf(0.0, b.web_t - dt)


## Knockback multiplier from the target's own state (ice patch, stoneskin, light). 1.0 for everyone else.
static func kb_scale(t: Body) -> float:
	var k := 1.0
	if t.iced_t > 0.0:
		k *= ICE_KB
	if t.brace_t > 0.0:
		k *= BRACE_KB
	if t.light:
		k *= LIGHT_KB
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
			or m.has("slam") or (m.has("blast") and not b.used_up) \
			or (m.has("zip") and not b.used_up) or (m.has("swing") and not b.used_side) or m.has("dive") \
		or (m.has("burrow") and m.burrow.get("air", false) and not b.used_side):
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
			var slam_kind := "normalAir" if fighter == "gambler" else "specialAir"
			var mult := gambler_strength_mult(b) if fighter == "gambler" else 1.0
			var kb := Combat.apply_hit(target, slam_kind, "down", yaw, fighter, 0.0, mult)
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


# ==================== SPIDER-GUY ====================

## A SPIDER-GUY move lands (`m` has "silk"). Called from Combat.apply_hit. Returns the launch speed.
## Same as a plain hit, plus WEBBED (a slow) and the Bender's ROOT rules for grounded foes.
static func silk_hit(target: Body, m: Dictionary, kind: String, dir: String, yaw: float, fighter: String) -> float:
	target.damage = minf(999.0, target.damage + float(m.dmg))
	last_dealt = float(m.dmg)
	var speed: float = (m.base + m.growth * target.damage) * kb_scale(target)
	target.used_up = false
	target.used_side = false
	target.held_t = 0.0
	target.slam = false
	target.zip_t = 0.0
	target.swing_t = 0.0
	target.cling_t = 0.0
	target.root_t = 0.0                                # any hit breaks a root ...
	if m.get("web", 0.0) > 0.0:
		target.web_t = maxf(target.web_t, m.web)       # WEBBED: slowed, never stopped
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


## REEL-IN: pull the target toward `to` (the caster) in a short hop that lands them `y.stop` m in front.
## They're in hitstun for the hop, so they can act again the moment they land. Returns the pull speed.
static func yank(tgt: Body, to: Vector3, y: Dictionary) -> float:
	var rel := Vector3(to.x - tgt.pos.x, 0, to.z - tgt.pos.z)
	var d := rel.length()
	var g := -Tune.GRAVITY
	var above := maxf(0.0, tgt.pos.y - to.y)         # time of the hop, down to the caster's height
	var air: float = (y.up + sqrt(y.up * y.up + 2.0 * g * above)) / g
	var hs := 0.0
	if d > 0.01:
		hs = minf(YANK_MAX, maxf(0.0, d - y.stop) / air)
		rel = rel / d
	tgt.vel = rel * hs + Vector3(0, y.up, 0)
	tgt.grounded = false
	tgt.root_t = 0.0
	tgt.hitstun = minf(air - 0.02, YANK_STUN)       # a tug, not a lock: they can act before they land
	return maxf(hs, ROOT_KB)


## Once, when a SPIDER-GUY move goes active: TETHER ZIP, LOOP SWING, DIVE KICK.
static func silk_active_fx(b: Body, m: Dictionary, yaw: float, pitch: float, platforms: Array, dir: String) -> void:
	if m.has("zip") and not b.used_up:                 # once per trip into the air (a ground zip counts)
		b.used_up = true
		var a := zip_anchor(b, yaw, pitch, platforms)
		b.zip_to = a.to
		b.zip_ledge = a.ledge
		b.zip_t = ZIP_MAX_T
		b.swing_t = 0.0
		b.cling_t = 0.0
		b.root_t = 0.0
		b.grounded = false
		b.vel = ((a.to as Vector3) - b.pos).normalized() * ZIP_SPEED
	if m.has("swing") and not b.used_side:             # once per trip into the air (a ground swing counts)
		b.used_side = true
		var sgn := 1.0 if dir == "right" else -1.0
		b.swing_h = (Combat.fwd_of(yaw) * SWING_FWD + Combat.right_of(yaw) * sgn * sqrt(1.0 - SWING_FWD * SWING_FWD)).normalized()
		b.swing_air = not b.grounded
		b.swing_len = m.t[1]
		b.swing_t = m.t[1]
		b.zip_t = 0.0
		b.cling_t = 0.0
		b.root_t = 0.0
		b.grounded = false
	if m.has("dive"):
		b.vel = Combat.fwd_of(yaw) * m.dive.fwd + Vector3(0, -m.dive.down, 0)
		b.zip_t = 0.0
		b.swing_t = 0.0
		b.cling_t = 0.0


## Where a TETHER ZIP pulls you. Every platform offers one anchor: the point of its top nearest your eye
## (for the solid stage that's always on its rim: the LEDGE). The anchor closest to your aim wins, if it's
## within ZIP_CONE° of your aim and ZIP_REACH m. You're pulled to just above it and a little in from the edge,
## so you land on top. No anchor: a free zip ZIP_FREE m along your aim.
static func zip_anchor(b: Body, yaw: float, pitch: float, platforms: Array) -> Dictionary:
	var eye := b.pos + Vector3(0, Tune.EYE, 0)
	var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
	var best := deg_to_rad(ZIP_CONE)
	var out := {"to": b.pos + look * ZIP_FREE, "ledge": false}
	for pl: Phys.Plat in platforms:
		var q := Vector3(clampf(eye.x, pl.min.x, pl.max.x), pl.max.y, clampf(eye.z, pl.min.z, pl.max.z))
		var inside := eye.x > pl.min.x and eye.x < pl.max.x and eye.z > pl.min.z and eye.z < pl.max.z
		if inside and not pl.soft:                     # over/under the solid stage: its nearest rim
			var e := [eye.x - pl.min.x, pl.max.x - eye.x, eye.z - pl.min.z, pl.max.z - eye.z]
			var k := e.find(e.min())
			if k == 0: q.x = pl.min.x
			elif k == 1: q.x = pl.max.x
			elif k == 2: q.z = pl.min.z
			else: q.z = pl.max.z
		var rel := q - eye
		if rel.length() > ZIP_REACH or rel.length() < 0.5:
			continue
		var ang := look.angle_to(rel)
		if ang <= best:
			best = ang
			var inward := Vector3((pl.min.x + pl.max.x) / 2.0 - q.x, 0, (pl.min.z + pl.max.z) / 2.0 - q.z)
			var step := inward.normalized() * minf(ZIP_LIP_IN, inward.length()) if inward.length() > 0.01 else Vector3()
			out = {"to": q + Vector3(0, ZIP_LIP_UP, 0) + step, "ledge": true}
	return out


## Outward normal of a solid stage wall you're right up against (beside it, not above or far below), else ZERO.
static func wall_normal(b: Body, platforms: Array) -> Vector3:
	var r := Tune.RADIUS
	for pl: Phys.Plat in platforms:
		if pl.soft or b.pos.y > pl.max.y - 0.05 or b.pos.y < pl.min.y - 1.6:
			continue
		if b.pos.z > pl.min.z and b.pos.z < pl.max.z:
			if absf(b.pos.x - (pl.max.x + r)) < 0.3: return Vector3(1, 0, 0)
			if absf(b.pos.x - (pl.min.x - r)) < 0.3: return Vector3(-1, 0, 0)
		if b.pos.x > pl.min.x and b.pos.x < pl.max.x:
			if absf(b.pos.z - (pl.max.z + r)) < 0.3: return Vector3(0, 0, 1)
			if absf(b.pos.z - (pl.min.z - r)) < 0.3: return Vector3(0, 0, -1)
	return Vector3.ZERO


## Jump off the wall you're clinging to (doesn't use your air jump).
static func wall_jump(b: Body) -> void:
	b.vel = Vector3(0, WALL_JUMP_UP, 0) + b.cling_n * WALL_JUMP_OUT
	b.cling_t = 0.0
	b.grounded = false


## SPIDER-GUY's movement each tick, after walking/air control and before gravity: the zip reel, the swing arc,
## and the wall cling. `wish` = the direction you're steering (world, normalized). Returns true if it owns
## your flight this tick (no gravity).
static func silk_move(b: Body, dt: float, wish: Vector3, platforms: Array) -> bool:
	if b.grounded:
		b.clings = 0
		b.cling_t = 0.0
		b.zip_t = 0.0
		b.swing_t = 0.0
		return false
	if b.hitstun > 0.0 or b.held_t > 0.0:
		b.zip_t = 0.0
		b.swing_t = 0.0
		b.cling_t = 0.0
		return false
	if b.zip_t > 0.0:                                  # TETHER ZIP: reel toward the anchor
		b.zip_t -= dt
		var rel := b.zip_to - b.pos
		if rel.length() < 0.5 or b.zip_t <= 0.0:
			b.zip_t = 0.0
			var h := Vector3(rel.x, 0, rel.z)
			if b.zip_ledge:                            # pop up onto the ledge
				b.vel = (h.normalized() * 4.0 if h.length() > 0.05 else Vector3()) + Vector3(0, 2.0, 0)
			else:                                      # a free zip keeps some momentum
				b.vel = b.vel.normalized() * 10.0
			return false
		b.vel = rel.normalized() * ZIP_SPEED
		return true
	if b.swing_t > 0.0:                                # LOOP SWING: dip, then rise along the arc
		b.swing_t = maxf(0.0, b.swing_t - dt)
		var u := clampf(1.0 - b.swing_t / b.swing_len, 0.0, 1.0)
		var th := deg_to_rad(lerpf(SWING_FROM_AIR if b.swing_air else SWING_FROM_GROUND, SWING_TO, u))
		b.vel = b.swing_h * cos(th) * SWING_SPEED + Vector3.UP * sin(th) * SWING_SPEED
		return true
	if b.cling_t > 0.0:                                # clinging: hold toward the wall to stay
		b.cling_t -= dt
		if b.cling_t <= 0.0 or wish.dot(-b.cling_n) <= 0.3:
			b.cling_t = 0.0
			return false
		b.vel = Vector3()
		return true
	if b.clings < CLING_MAX and b.vel.y <= 1.0 and wish.length_squared() > 0.0:
		var n := wall_normal(b, platforms)
		if n != Vector3.ZERO and wish.dot(-n) > 0.5:   # pressing into a wall: grab on
			b.cling_t = CLING_TIME
			b.cling_n = n
			b.clings += 1
			b.vel = Vector3()
			return true
	return false


## SPIDER-GUY's recovery plan, for auto-players (the bot and the balance sim). Returns {yaw, pitch, act} with
## act = "" | "wall_jump" | "jump" | "zip" | "swing". `ready` = free to start a move; `pending` = the drag
## direction of a move already under way (a LOOP SWING keeps its aim while it winds up).
##   1. clinging: hang a beat, then jump off the wall
##   2. TETHER ZIP once the ledge is within the line's reach and you're below lip height (or far out)
##   3. double jump when falling below lip height
##   4. LOOP SWING to close the distance (yawed so its forward slant points home) if the ledge is out of reach
##   5. nothing else left: a TETHER ZIP toward the ledge anyway (a free zip if it's out of reach)
const STAGE_HALF := Vector2(14, 11)
static func spider_recovery(b: Body, ready: bool, pending: String) -> Dictionary:
	var lip := Vector3(clampf(b.pos.x, -STAGE_HALF.x, STAGE_HALF.x), 0.0, clampf(b.pos.z, -STAGE_HALF.y, STAGE_HALF.y))
	var to := Vector3(lip.x - b.pos.x, 0, lip.z - b.pos.z)
	var face := atan2(-to.x, -to.z) if to.length() > 0.05 else atan2(b.pos.x, b.pos.z)
	var swing_yaw := face + atan2(sqrt(1.0 - SWING_FWD * SWING_FWD), SWING_FWD)   # a right swing heads home
	var out := {"yaw": face, "pitch": 0.0, "act": ""}
	if pending == "right":
		out.yaw = swing_yaw
		return out
	if b.cling_t > 0.0:
		if b.cling_t < CLING_TIME - 0.1:
			out.act = "wall_jump"
		return out
	if not ready:
		return out
	var eye := b.pos + Vector3(0, Tune.EYE, 0)
	var in_reach := (lip - eye).length() <= ZIP_REACH - 0.5
	var beyond := maxf(absf(b.pos.x) - STAGE_HALF.x, absf(b.pos.z) - STAGE_HALF.y)
	var falling := b.vel.y < 0.0
	out.pitch = clampf(atan2(lip.y - eye.y, maxf(0.3, to.length())), -1.2, 1.2)
	if not b.used_up and in_reach and (b.pos.y < 0.5 or beyond > 7.0):
		out.act = "zip"
	elif falling and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
		out.act = "jump"
	elif not b.used_side and beyond > 2.0 and falling and (not in_reach or b.used_up):
		out.act = "swing"
		out.yaw = swing_yaw
	elif not b.used_up and falling and b.air_jumps >= Tune.MAX_AIR_JUMPS and b.used_side:
		out.act = "zip"
	return out


## The length of the bot's TELL (bot.gd), so the HUNCH times a bot's swing the way the bot does.
const BOT_TELL := 0.18


## HUNCH, SPIDER-GUY's sense. Exact rule, checked every tick (before anyone's swing resolves):
##   a THREAT is (a) the rival's melee move (not a spell, not a no-hit move) that is within HUNCH_LEAD s of going
##   active, or is active and hasn't hit yet, while you're in its reach (Combat.in_reach, or within 3.2 m
##   and in front of them), or (b) a spell flying at you whose closest approach is within HUNCH_PROJ s
##   and passing within (its radius + 0.4 + 1.4 m) of your chest (your capsule's half-height + a 0.5 m margin).
##   On a threat: the TELL shows for HUNCH_CUE s. If the sidestep is ready (it has a HUNCH_COOLDOWN s
##   cooldown) and you're not launched, held or already evading: HUNCH_EVADE s of evasion (hits pass through, the
##   same as respawn safety) and a HUNCH_STEP m/s sidestep across the threat, toward the middle of the stage.
static func hunch_step(b: Body, rival: Node, proj: Node, dt: float) -> void:
	b.hunch_cd = maxf(0.0, b.hunch_cd - dt)
	b.hunch_t = maxf(0.0, b.hunch_t - dt)
	if b.hitstun > 0.0 or b.held_t > 0.0 or b.invuln > 0.0:
		return
	var threat := hunch_threat(b, rival, proj)
	if threat == Vector3.ZERO:
		return
	b.hunch_t = HUNCH_CUE
	if b.hunch_cd > 0.0:
		return
	b.hunch_cd = HUNCH_COOLDOWN
	b.invuln = HUNCH_EVADE
	var side := Vector3(-threat.z, 0, threat.x).normalized()
	if side.dot(Vector3(-b.pos.x, 0, -b.pos.z)) < 0.0:
		side = -side                                   # step toward the middle, never off the edge
	b.vel.x = side.x * HUNCH_STEP
	b.vel.z = side.z * HUNCH_STEP


## The direction a threat is coming from (horizontal, pointing at you), or ZERO if nothing is about to land.
static func hunch_threat(b: Body, rival: Node, proj: Node) -> Vector3:
	if rival != null:
		var bot_atk: Variant = rival.get("atk")
		var sw: Dictionary = bot_atk if bot_atk != null else rival.get("swing")
		var f: String = rival.get("fighter")
		var ab: Body = rival.get("b")
		if sw.phase in ["windup", "active"] and sw.kind != "throw":
			var tell := 0.0
			if bot_atk != null and not sw.get("no_tell", false):
				tell = BOT_TELL
			var wind: float = timing(f, sw.kind, sw.dir, sw.get("ramp", 0)).windup + tell
			var due: bool = (sw.phase == "windup" and wind - sw.t <= HUNCH_LEAD) or (sw.phase == "active" and not sw.hit_done)
			var m := Combat.move(f, sw.kind, sw.dir)
			if due and not m.has("proj") and not m.has("nohit") and float(m.get("dmg", 0)) > 0.0:
				var ryaw: float = rival.get("yaw")
				var rpitch: float = rival.get("pitch") if rival.get("pitch") != null else 0.0
				var to := b.pos - ab.pos
				var h := Vector2(to.x, to.z)
				var f2 := Vector2(-sin(ryaw), -cos(ryaw))
				var near := h.length() < 3.2 and absf(to.y) < 2.5 and (h.length() < 0.01 or h.normalized().dot(f2) > 0.5)
				if near or Combat.in_reach(ab, ryaw, rpitch, b, sw.kind, sw.dir, f):
					return Vector3(to.x, 0, to.z).normalized() if h.length() > 0.01 else Vector3(f2.x, 0, f2.y)
	if proj != null:
		var chest := b.pos + Vector3(0, 0.9, 0)
		for s in proj.live:
			if s.target != b or s.get("spent", false) or s.t < s.delay:
				continue
			if s.shape == "frag" or s.shape == "cling":         # a CAPTAIN's grenade: about to go off with you in it
				var left := fuse_left(s)
				var at: Vector3 = s.pos
				if left <= HUNCH_PROJ and (s.get("stuck", "") == "foe" or chest.distance_to(at) <= s.spec.blast + 1.4):
					var away := Vector3(b.pos.x - at.x, 0, b.pos.z - at.z)
					return away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
				continue
			var v: Vector3 = s.vel
			if v.length_squared() < 0.25:
				continue
			var rel: Vector3 = chest - s.pos
			var tc := rel.dot(v) / v.length_squared()
			if tc < 0.0 or tc > HUNCH_PROJ:
				continue
			if (rel - v * tc).length() > s.r + Tune.RADIUS + 1.4:   # 0.9 to the capsule's ends + 0.5 margin
				continue
			var hv := Vector3(v.x, 0, v.z)
			return hv.normalized() if hv.length() > 0.1 else Vector3(1, 0, 0)
	return Vector3.ZERO


# ==================== MASTER CAPTAIN GUY ====================

## Make `b` a CAPTAIN (armored, full BARRIER). Called once (set_fighter, or lazily on his first tick).
static func cap_init(b: Body) -> void:
	if not b.armored:
		b.armored = true
		b.barrier = BARRIER_MAX
		b.barrier_wait = 0.0


## A hit on an armored CAPTAIN. Exact rule:
##   the hit lands with everyone's normal rules (Combat.hit_core), then
##   - if the BARRIER had charge when the hit landed: it soaks BARRIER_SOAK of the damage % the hit added
##     (never more than it has left; the soaked part is taken off your % again), and knockback (and the
##     hitstun that follows from it) is ×BARRIER_KB;
##   - always: knockback ×HEAVY_KB (armor);
##   - the BARRIER stops recharging for BARRIER_DELAY s; an empty BARRIER just stays empty (no stun).
## Knockback is computed from the hit's full damage (before the soak). Any THRUST/lunge in progress is cut off.
static func armored_hit(target: Body, kind: String, dir: String, yaw: float, fighter: String, bonus: float, dmg_mult := 1.0) -> float:
	var before := target.damage
	var shielded := target.barrier > 0.0
	var speed := Combat.hit_core(target, kind, dir, yaw, fighter, bonus, dmg_mult)
	var dealt := target.damage - before
	var soak := 0.0
	if shielded and Combat.move(fighter, kind, dir).get("chip", false):
		target.barrier = maxf(0.0, target.barrier - dealt * CUBE_CHIP_BARRIER)   # CUBE GUY's CHIP SWING cracks the
		shielded = false                                                         # BARRIER: no soak, no knockback cut
	if shielded and dealt > 0.0:
		soak = minf(target.barrier, dealt * BARRIER_SOAK)
		target.barrier -= soak
		target.damage -= soak
	if dealt > 0.0:
		last_dealt = dealt - soak
	var k := HEAVY_KB * (BARRIER_KB if shielded else 1.0)
	target.vel *= k
	target.hitstun *= k
	target.barrier_wait = BARRIER_DELAY
	target.thrust_t = 0.0
	target.blast_t = 0.0
	return speed * k


## BARRIER recharge, every tick for a CAPTAIN.
static func barrier_tick(b: Body, dt: float) -> void:
	if b.barrier_wait > 0.0:
		b.barrier_wait = maxf(0.0, b.barrier_wait - dt)
	elif b.barrier < BARRIER_MAX:
		b.barrier = minf(BARRIER_MAX, b.barrier + BARRIER_RATE * dt)


## ARC PISTOL numbers at charge c (0-1): linear from the base numbers to the *_max ones. Damage rounds to whole %.
static func charged(m: Dictionary, c: float) -> Dictionary:
	c = clampf(c, 0.0, 1.0)
	return {"dmg": roundf(lerpf(float(m.dmg), float(m.dmg_max), c)), "base": lerpf(m.base, m.base_max, c),
		"growth": lerpf(m.growth, m.growth_max, c)}


## A charged ARC PISTOL bolt lands (charge c). A plain hit with the charged numbers.
static func charged_hit(target: Body, m: Dictionary, kind: String, dir: String, yaw: float, fighter: String, c: float) -> float:
	var n := charged(m, c)
	target.damage = minf(999.0, target.damage + n.dmg)
	last_dealt = n.dmg
	var speed: float = n.base + n.growth * target.damage
	if target.iced_t > 0.0 or target.brace_t > 0.0 or target.light:
		speed *= kb_scale(target)
	target.root_t = 0.0
	target.slam = false
	target.vel = Combat.knock_dir(kind, dir, target, yaw, fighter) * speed
	if target.vel.y > 0.0:
		target.grounded = false
	target.hitstun = speed * 0.03
	target.used_up = false
	target.used_side = false
	target.held_t = 0.0
	return speed


## Once, when a CAPTAIN move goes active: THRUST HOP, THRUST DODGE, ARC BLADE, ORBITAL DROP.
static func cap_active_fx(b: Body, m: Dictionary, yaw: float, dir: String) -> void:
	var f := Combat.fwd_of(yaw)
	if m.has("hop") and not b.used_up:                 # THRUST HOP: once per trip into the air
		b.used_up = true
		b.vel = Vector3(f.x * m.hop.fwd, m.hop.up, f.z * m.hop.fwd)
		b.grounded = false
		b.root_t = 0.0
		b.thrust_t = 0.0
	if m.has("dash") and not b.used_side:              # THRUST DODGE: once per trip into the air
		b.used_side = true
		var sgn := 1.0 if dir == "right" else -1.0
		var ang := deg_to_rad(m.dash.fwd_deg)
		var r: Vector3 = (Combat.right_of(yaw) * sgn * cos(ang) + f * sin(ang)) * m.dash.speed
		b.thrust_v = Vector3(r.x, m.dash.up, r.z)
		b.thrust_t = m.dash.time
		b.vel = b.thrust_v
		b.invuln = maxf(b.invuln, m.dash.evade)        # a short evasion: hits pass through
		b.root_t = 0.0
	if m.has("lunge"):                                 # ARC BLADE: drive forward with the blade out
		b.thrust_v = f * m.lunge.speed
		b.thrust_t = m.lunge.time
		b.vel.x = b.thrust_v.x
		b.vel.z = b.thrust_v.z
		b.root_t = 0.0
	if m.has("slam"):                                  # ORBITAL DROP: dive (Kit.slam_step does the rest)
		b.vel = Vector3(b.vel.x * 0.3, -m.slam.speed, b.vel.z * 0.3)
		b.blast_t = 0.0
		b.thrust_t = 0.0
		b.slam = true


## A CAPTAIN's movement each tick, after walking/air control and before gravity: the thrust of THRUST DODGE /
## ARC BLADE holds your velocity. Returns true if it owns your flight this tick (no gravity).
static func cap_move(b: Body, dt: float) -> bool:
	if b.thrust_t <= 0.0:
		return false
	if b.hitstun > 0.0 or b.held_t > 0.0:
		b.thrust_t = 0.0
		return false
	b.thrust_t = maxf(0.0, b.thrust_t - dt)
	b.vel.x = b.thrust_v.x
	b.vel.z = b.thrust_v.z
	if b.grounded:
		return false                                   # a ground lunge stays on the ground
	b.vel.y = b.thrust_v.y
	return true


## Seconds until a CAPTAIN grenade (frag / cling projectile dict) goes off (INF once it has).
static func fuse_left(s: Dictionary) -> float:
	if s.has("boom_t"):
		return INF
	if s.shape == "frag":
		return s.spec.fuse - s.t
	if s.get("stuck", "") != "":
		return s.stick_t + s.spec.fuse - s.t
	return s.spec.life - s.t


## MASTER CAPTAIN GUY's recovery plan, for auto-players (the bot and the balance sim). Returns {yaw, act} with
## act = "" | "dodge" | "jump" | "hop". `ready` = free to start a move; `pending` = the drag direction of a move
## already under way (a THRUST DODGE keeps its yaw while it winds up).
##   1. THRUST DODGE first if you're more than CAP_DODGE_OUT m out (yawed so its forward slant points home)
##   2. double jump when falling below lip height
##   3. THRUST HOP when falling below lip height with the jump spent
const CAP_DODGE_OUT := 2.0
static func captain_recovery(b: Body, ready: bool, pending: String) -> Dictionary:
	var lip := Vector3(clampf(b.pos.x, -STAGE_HALF.x, STAGE_HALF.x), 0.0, clampf(b.pos.z, -STAGE_HALF.y, STAGE_HALF.y))
	var to := Vector3(lip.x - b.pos.x, 0, lip.z - b.pos.z)
	var face := atan2(-to.x, -to.z) if to.length() > 0.05 else atan2(b.pos.x, b.pos.z)
	var dodge_yaw := face + PI / 2.0 - deg_to_rad(Fighters.THRUST_DODGE_R.dash.fwd_deg)   # a right dodge heads home
	var out := {"yaw": face, "act": ""}
	if pending == "right":
		out.yaw = dodge_yaw
		return out
	if not ready:
		return out
	var beyond := maxf(absf(b.pos.x) - STAGE_HALF.x, absf(b.pos.z) - STAGE_HALF.y)
	var falling := b.vel.y < 0.0
	if not b.used_side and beyond > CAP_DODGE_OUT:
		out.act = "dodge"
		out.yaw = dodge_yaw
	elif falling and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
		out.act = "jump"
	elif falling and b.pos.y < 1.0 and not b.used_up:
		out.act = "hop"
	return out


# ==================== CUBE GUY ====================

## Top of the highest platform under point `p` (at or below it, within 0.05 m), or NAN.
static func ground_top(platforms: Array, p: Vector3) -> float:
	var best := NAN
	for pl: Phys.Plat in platforms:
		if p.x > pl.min.x and p.x < pl.max.x and p.z > pl.min.z and p.z < pl.max.z and pl.max.y <= p.y + 0.05:
			if is_nan(best) or pl.max.y > best:
				best = pl.max.y
	return best


## Is `b` standing on a CUBE GUY block (not on the stage or a floating platform)?
static func on_block(b: Body, platforms: Array) -> bool:
	if not b.grounded:
		return false
	var r := Tune.RADIUS
	var real := false
	var block := false
	for pl: Phys.Plat in platforms:
		if absf(b.pos.y - pl.max.y) > 0.01:
			continue
		if b.pos.x > pl.min.x - r and b.pos.x < pl.max.x + r and b.pos.z > pl.min.z - r and b.pos.z < pl.max.z + r:
			if pl.cube:
				block = true
			else:
				real = true
	return block and not real


## Every tick for a CUBE GUY: the placement cooldown, and the air stepping stone comes back once he stands on
## real ground (the stage or a floating platform; a block doesn't count).
static func cube_tick(b: Body, dt: float, platforms: Array) -> void:
	if b.cube_cd > 0.0:
		b.cube_cd = maxf(0.0, b.cube_cd - dt)
	if b.slab_air and b.grounded and not on_block(b, platforms):
		b.slab_air = false


## Once, when a CUBE GUY move goes active: BOUNCE LEAP, BURROW DASH (ground / air), CUBE DROP.
static func cube_active_fx(b: Body, m: Dictionary, yaw: float, dir: String) -> void:
	var f := Combat.fwd_of(yaw)
	if m.has("hop") and not b.used_up:                 # BOUNCE LEAP: once per trip into the air
		b.used_up = true
		b.vel = Vector3(f.x * m.hop.fwd, m.hop.up, f.z * m.hop.fwd)
		b.grounded = false
		b.root_t = 0.0
		b.burrow_t = 0.0
	if m.has("burrow"):
		var bw: Dictionary = m.burrow
		if bw.get("air", false):                       # the air dash: once per trip into the air
			if not b.used_side and not b.grounded:
				b.used_side = true
				var sgn := 1.0 if dir == "right" else -1.0
				var ang := deg_to_rad(bw.fwd_deg)
				var r: Vector3 = (Combat.right_of(yaw) * sgn * cos(ang) + f * sin(ang)) * bw.speed
				b.burrow_v = Vector3(r.x, -bw.down, r.z)
				b.burrow_t = bw.time
				b.burrow_air = true
				b.vel = b.burrow_v
				b.root_t = 0.0
		elif b.grounded:                               # the ground dash: under the floor line, hits pass over him
			b.burrow_v = f * bw.speed
			b.burrow_t = bw.time
			b.burrow_air = false
			b.vel.x = b.burrow_v.x
			b.vel.z = b.burrow_v.z
			b.invuln = maxf(b.invuln, bw.time)
			b.root_t = 0.0
	if m.has("slam"):                                  # CUBE DROP: curl up and slam (Kit.slam_step does the rest)
		b.vel = Vector3(b.vel.x * 0.2, -m.slam.speed, b.vel.z * 0.2)
		b.blast_t = 0.0
		b.burrow_t = 0.0
		b.slam = true


## A CUBE GUY's movement each tick, after walking/air control and before gravity: the BURROW DASH holds his
## velocity. The ground dash stops at the stage's edge (never off it); when a dash ends it pops out with a burst
## (proj fx "burrow" / "dive"). Returns true if it owns his flight this tick (no gravity).
static func cube_move(b: Body, dt: float, platforms: Array, proj: Node, target: Body, yaw: float, fighter: String) -> bool:
	if b.burrow_t <= 0.0:
		return false
	if b.hitstun > 0.0 or b.held_t > 0.0:              # hit out of it: no burst
		b.burrow_t = 0.0
		return false
	b.burrow_t = maxf(0.0, b.burrow_t - dt)
	var done := b.burrow_t <= 0.0
	if b.burrow_air:
		if b.grounded:
			done = true                                # touched down: the dash ends here
		else:
			b.vel = b.burrow_v
	else:
		var h := Vector3(b.burrow_v.x, 0, b.burrow_v.z).normalized()
		var ahead := b.pos + h * BURROW_EDGE + Vector3(0, 0.05, 0)
		if not b.grounded or is_nan(ground_top(platforms, ahead)) or ground_top(platforms, ahead) < b.pos.y - 0.1:
			done = true                                # the floor ends: stop at the edge, never go off it
			b.vel.x = 0.0
			b.vel.z = 0.0
		else:
			b.vel.x = b.burrow_v.x
			b.vel.z = b.burrow_v.z
	if done:
		var air := b.burrow_air
		b.burrow_t = 0.0
		if air:
			b.vel = b.burrow_v * 0.5
		else:
			b.vel.x *= 0.1
			b.vel.z *= 0.1
			b.vel.y = BURROW_POP
			b.grounded = false
		if proj:
			proj.cast(b, yaw, 0.0, target, fighter, "fx", "dive" if air else "burrow")
		return air
	return b.burrow_air


## CUBE GUY's recovery plan, for auto-players (the bot and the balance sim). Returns {yaw, act} with
## act = "" | "dash" | "jump" | "leap" | "slab". `ready` = free to start a move; `pending` = the drag direction of
## a move already under way (a BURROW DASH keeps its yaw while it winds up).
##   0. standing on one of his blocks off the stage: jump toward home (everything is fresh again)
##   1. BOUNCE LEAP first if he's falling more than -CUBE_LEAP_BELOW m below the lip while still clear of the
##      stage's side (the air BURROW DASH slants down, so dashing in from down there ends under the stage)
##   2. BURROW DASH if he's more than CUBE_DASH_OUT m out (yawed so its forward slant points home); after a
##      BOUNCE LEAP it waits for the top of the leap so the dash doesn't throw the climb away
##   3. double jump when falling below lip height
##   4. SLAB DOWN under his feet (a stepping stone) when falling below lip height with the jump spent and room
##      beside the stage for the block; landing on it gives the jump, leap and dash back
##   5. BOUNCE LEAP when falling below lip height with nothing else left
const CUBE_DASH_OUT := 2.0
const CUBE_LEAP_BELOW := -2.0
static func cube_recovery(b: Body, ready: bool, pending: String) -> Dictionary:
	var lip := Vector3(clampf(b.pos.x, -STAGE_HALF.x, STAGE_HALF.x), 0.0, clampf(b.pos.z, -STAGE_HALF.y, STAGE_HALF.y))
	var to := Vector3(lip.x - b.pos.x, 0, lip.z - b.pos.z)
	var face := atan2(-to.x, -to.z) if to.length() > 0.05 else atan2(b.pos.x, b.pos.z)
	var dash_yaw := face + PI / 2.0 - deg_to_rad(Fighters.BURROW_DIVE_R.burrow.fwd_deg)   # a right dash heads home
	var out := {"yaw": face, "act": ""}
	if pending == "right":
		out.yaw = dash_yaw
		return out
	if not ready:
		return out
	var beyond := maxf(absf(b.pos.x) - STAGE_HALF.x, absf(b.pos.z) - STAGE_HALF.y)
	var falling := b.vel.y < 0.0
	var room := beyond > CUBE_SIZE / 2.0 + 0.05                # the stepping stone must not cut into the stage
	if b.grounded:
		out.act = "jump"
	elif falling and b.pos.y < CUBE_LEAP_BELOW and not b.used_up and beyond > CUBE_SIZE / 2.0:
		out.act = "leap"                                       # deep below the lip: climb first, out in the open
	elif not b.used_side and beyond > CUBE_DASH_OUT and b.pos.y > -6.0 and not (b.used_up and b.vel.y > 1.0):
		out.act = "dash"
		out.yaw = dash_yaw
	elif falling and b.pos.y < 1.0 and b.air_jumps < Tune.MAX_AIR_JUMPS:
		out.act = "jump"
	elif falling and b.pos.y < 0.5 and room and not b.slab_air and b.cube_cd <= 0.0:
		out.act = "slab"
	elif falling and b.pos.y < 1.0 and not b.used_up:
		out.act = "leap"
	return out


# ==================== RESTLESS GAMBLER ====================

## Count down RESTLESS GAMBLER's buff, slot cooldown, and Russian Roulette flash timers.
static func gambler_tick(b: Body, dt: float) -> void:
	if b.gamble_buff_t > 0.0:
		b.gamble_buff_t -= dt
		if b.gamble_buff_t <= 0.0:
			b.gamble_buff_t = 0.0
			b.gamble_buff = ""
	if b.slot_cd > 0.0:
		b.slot_cd = maxf(0.0, b.slot_cd - dt)
	if b.rr_flash_t > 0.0:
		b.rr_flash_t = maxf(0.0, b.rr_flash_t - dt)


## Spin the SLOT MACHINE. Returns the rolled buff ("speed" | "strength" | "jump" | "jackpot"), or "" if on cooldown.
## Pass r in [0, 1) for deterministic rolls in tests.
static func gambler_roll_slot(b: Body, r := -1.0) -> String:
	if b.slot_cd > 0.0:
		return ""
	var roll: float = randf() if r < 0.0 else r
	var buff := "jackpot"
	if roll < 0.29:
		buff = "speed"
	elif roll < 0.58:
		buff = "strength"
	elif roll < 0.88:
		buff = "jump"
	b.gamble_buff = buff
	b.gamble_buff_t = GAM_BUFF_TIME
	b.slot_cd = GAM_SLOT_CD
	if buff == "jump" or buff == "jackpot":
		b.air_jumps = 0
	return buff


## Air jump cap for RESTLESS GAMBLER: +1 extra air jump while JUMP or JACKPOT is active.
static func gambler_max_air_jumps(b: Body) -> int:
	if b.gamble_buff_t > 0.0 and (b.gamble_buff == "jump" or b.gamble_buff == "jackpot"):
		return Tune.MAX_AIR_JUMPS + 1
	return Tune.MAX_AIR_JUMPS


## Movement speed / air-accel multiplier from SPEED or JACKPOT buff (1.0 otherwise).
static func gambler_speed_mult(b: Body) -> float:
	if b.gamble_buff_t > 0.0 and (b.gamble_buff == "speed" or b.gamble_buff == "jackpot"):
		return GAM_SPEED_MULT
	return 1.0


## Damage & knockback multiplier from STRENGTH or JACKPOT buff (1.0 otherwise).
static func gambler_strength_mult(b: Body) -> float:
	if b.gamble_buff_t > 0.0 and (b.gamble_buff == "strength" or b.gamble_buff == "jackpot"):
		return GAM_STR_MULT
	return 1.0


## Pull the RUSSIAN ROULETTE trigger: 1 / rr_chambers chance of a live shot (escalating 1/6 → 1/1).
## Live resets rr_chambers to 6 and sets rr_last = "bang"; blank decrements rr_chambers and sets rr_last = "click".
static func gambler_russian_roulette(b: Body, r := -1.0) -> bool:
	var chambers := maxi(1, b.rr_chambers)
	var roll: float = randf() if r < 0.0 else r
	var live := chambers <= 1 or roll < (1.0 / float(chambers))
	b.rr_flash_t = 0.65
	if live:
		b.rr_last = "bang"
		b.rr_chambers = 6
	else:
		b.rr_last = "click"
		b.rr_chambers = maxi(1, chambers - 1)
	return live


## Once, when a RESTLESS GAMBLER move goes active: CARD SPLASH hop, SLOT MACHINE roll, air KICKSLAM dive,
## or RUSSIAN ROULETTE trigger. Returns {"slot": buff, "rr": "" | "click" | "bang"} for audio/VFX cues.
static func gambler_active_fx(b: Body, m: Dictionary, yaw: float, pitch: float, proj: Node, target: Body, fighter: String, _dir: String, r := -1.0) -> Dictionary:
	var out := {"slot": "", "rr": ""}
	if m.has("hop") and not b.used_up:                 # CARD SPLASH: once per trip into the air
		var f := Combat.fwd_of(yaw)
		b.used_up = true
		b.vel = Vector3(f.x * float(m.hop.fwd), float(m.hop.up), f.z * float(m.hop.fwd))
		b.grounded = false
		b.root_t = 0.0
	if m.get("slot", false):                           # SLOT MACHINE: roll a buff (respects slot_cd)
		var buff := gambler_roll_slot(b, r)
		out.slot = buff
		if buff != "" and proj:
			proj.cast(b, yaw, 0.0, target, fighter, "fx", "slot")
	if m.has("slam"):                                  # air KICKSLAM: fast-fall dive (Kit.slam_step does the rest)
		b.vel = Vector3(b.vel.x * 0.3, -float(m.slam.speed), b.vel.z * 0.3)
		b.blast_t = 0.0
		b.slam = true
	if m.get("roulette_gun", false):                   # RUSSIAN ROULETTE: escalating live chamber
		var live := gambler_russian_roulette(b, r)
		out.rr = "bang" if live else "click"
		if proj:
			proj.cast(b, yaw, pitch, target, fighter, "fx", "rr_live" if live else "rr_blank")
	return out


## RESTLESS GAMBLER's recovery plan, for auto-players (the bot and the balance sim). Returns {yaw, act} with
## act = "" | "jump" | "hop". Uses all available air jumps (including JUMP/JACKPOT bonus) + CARD SPLASH up.
static func gambler_recovery(b: Body, ready: bool, _pending: String) -> Dictionary:
	var lip := Vector3(clampf(b.pos.x, -STAGE_HALF.x, STAGE_HALF.x), 0.0, clampf(b.pos.z, -STAGE_HALF.y, STAGE_HALF.y))
	var to := Vector3(lip.x - b.pos.x, 0, lip.z - b.pos.z)
	var face := atan2(-to.x, -to.z) if to.length() > 0.05 else atan2(b.pos.x, b.pos.z)
	var out := {"yaw": face, "act": ""}
	if not ready:
		return out
	var falling := b.vel.y < 0.0
	var max_jumps := gambler_max_air_jumps(b)
	if b.grounded:
		out.act = "jump"
	elif falling and b.pos.y < 1.0 and b.air_jumps < max_jumps:
		out.act = "jump"
	elif (falling or b.pos.y < -2.5) and b.pos.y < 1.0 and not b.used_up:
		out.act = "hop"
	return out
