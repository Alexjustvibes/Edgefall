extends Node3D
## Spells that leave your hand: they fly, erupt from the ground or burst in place, and each hits once.
## Ticked on the physics clock (after swings), so a spell is as deterministic as a hammer swing.
##
## Shapes (from a move's "proj" spec in Fighters):
##   ball   = flies in a straight line (fireball, mana shot)
##   wave   = flies forward along your aim, rippling side to side (rippling fire)
##   burst  = a short blast in place, offset from you (mana burst)
##   icicles = after a short delay, a ring of ice erupts from the ground ahead of you
##   stream = a fast jet of water along your aim (water stream)
##   orb    = drifts slowly along your aim and lingers (thunder ball)
##   homing = steers toward the target at a limited turn rate (magic missile)
##   grab   = marks the stage under the target; after a delay a hand erupts there and reaches up;
##            a fighter still over the mark is HELD (grasping hand)
##   shot   = the Bender's element shots: fly along your aim and can curve up, down (lobbed) or sideways;
##            stop on the floor (see the Bender section of fighters.gd for its options)
##   pillar = a stone pillar erupts where your crosshair meets your floor, after a warning (quarry pillar)
##   patch  = an ice patch on the floor; the target standing on it slides and takes more knockback (rime root)
##   trap   = SPIDER-GUY's TRIPLINE: strung where your crosshair meets the floor, arms after `delay`, and the
##            first grounded target to stand in it is hit (rooted). "shot" with silk = his silk globs and nets.
##   frag   = MASTER CAPTAIN GUY's TUMBLE FRAG: bounces on the stage, goes off after a fixed fuse (area blast)
##   cling  = his CLING CHARGE: sticks to the foe or the floor, goes off a fixed delay later
##            "shot" with burst + gap = his BURST CARBINE rounds; with a "charge" move = his ARC PISTOL bolt
## Spec extras: hand = "wand" (cast from the right hand), max_alive = how many of this spell may exist
## at once (the oldest is removed), kb_travel = knock back along the spell's travel direction,
## kb_away = knock back away from the spell's centre, bounces = how many times it rebounds off the
## ground before the next touch ends it.

signal hit(kb: float, special: bool, dmg: float, move_name: String)
signal grabbed(target: Body)
signal struck(target: Body, kb: float, special: bool, dmg: float)   # same as hit, plus who got hit (split screen)

const BODY_R := Tune.RADIUS        # fighters are capsules: radius 0.4, height 1.8

var platforms: Array = []
var live: Array = []                # active spells
var blocks: Array = []              # CUBE GUY's placed blocks (each also has a solid Phys.Plat in `platforms`)
var _mesh_cache := {}


func clear() -> void:
	for s in live:
		if s.get("holding", false) and s.target:
			s.target.held_t = 0.0
		if s.node:
			s.node.queue_free()
	live.clear()
	for k in range(blocks.size() - 1, -1, -1):
		_remove_block(k)


## Cast a spell for `move` (owner body, facing yaw/pitch) at `target`.
func cast(owner: Body, yaw: float, pitch: float, target: Body, fighter: String, kind: String, dir: String) -> void:
	var m := Combat.move(fighter, kind, dir)
	var spec: Dictionary = m.proj
	if spec.shape == "block":                                               # CUBE GUY's SLAB DOWN / STAIR RAISE
		place_blocks(owner, yaw, target, spec, dir)
		return
	var fwd := Combat.fwd_of(yaw)
	var right := Combat.right_of(yaw)
	var side := 0.25 if spec.get("hand", "") == "wand" else -0.25          # wand = right hand, else left
	var hand := owner.pos + Vector3(0, Tune.EYE - 0.25, 0) + fwd * 0.55 + right * side
	var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
	if spec.has("max_alive"):                                               # one at a time: the old one fizzles
		var mine := live.filter(func(o: Dictionary) -> bool: return o.owner == owner and o.kind == kind and o.dir == dir)
		while mine.size() >= int(spec.max_alive):
			var old: Dictionary = mine.pop_front()
			if old.node:
				old.node.queue_free()
			live.erase(old)
	var s := {"spec": spec, "shape": spec.shape, "owner": owner, "target": target, "fighter": fighter,
		"kind": kind, "dir": dir, "yaw": yaw, "t": 0.0, "life": spec.life, "delay": spec.get("delay", 0.0),
		"r": spec.radius, "pos": hand, "vel": Vector3(), "node": null, "side": Vector3()}
	match spec.shape:
		"ball":
			if spec.get("aim", "") == "down":
				s.pos = owner.pos + Vector3(0, 0.6, 0) + fwd * 0.3
				s.vel = Vector3(0, -spec.speed, 0)
			else:                                    # fixed launch angle above the horizon, in your facing
				var a := deg_to_rad(spec.angle)
				s.vel = (fwd * cos(a) + Vector3.UP * sin(a)) * spec.speed
		"wave":
			var aimv := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
			s.vel = aimv * spec.speed
			s.side = right
		"grab":                                        # the stage right under the target
			s.ground = _ground_y(target.pos) if target else NAN
			if is_nan(s.ground):
				s.ground = owner.pos.y                 # no stage under them right now (may change before it erupts)
				s.no_ground = true
			s.pos = Vector3(target.pos.x if target else hand.x, s.ground, target.pos.z if target else hand.z)
			s.base = s.pos
		"burst":
			if spec.has("dist"):                       # out along your aim (ARCANE POP)
				s.pos = owner.pos + Vector3(0, Tune.EYE, 0) + look * spec.dist
			else:                                      # above your head (MANA BURST)
				s.pos = owner.pos + Vector3(0, spec.up, 0) + fwd * spec.get("ahead", 0.0)
		"icicles":
			s.pos = owner.pos + fwd * spec.ahead      # on the ground in front of you
		"shot":
			_cast_shots(s, m, owner, look, fwd, right, dir)
			return
		"frag", "cling":                              # MASTER CAPTAIN GUY's grenades: thrown along your aim
			s.vel = look * spec.speed
			s.stuck = ""
		"pillar":                                     # where your crosshair meets your floor (level aim = max range)
			var d: float = spec.max
			if look.y < -0.02:
				d = clampf(Tune.EYE * Vector2(look.x, look.z).length() / -look.y, spec.min, spec.max)
			var spot := owner.pos + fwd * d
			var g := _ground_y(spot + Vector3(0, 0.5, 0))
			s.no_ground = is_nan(g)                   # past the edge: nothing to raise a pillar from
			s.pos = Vector3(spot.x, owner.pos.y if s.no_ground else g, spot.z)
		"trap":                                       # SPIDER-GUY's TRIPLINE: strung where your crosshair meets the floor
			var d2: float = spec.max
			if look.y < -0.02:
				d2 = clampf(Tune.EYE * Vector2(look.x, look.z).length() / -look.y, spec.min, spec.max)
			var at := owner.pos + fwd * d2
			var g2 := _ground_y(at + Vector3(0, 0.5, 0))
			s.no_ground = is_nan(g2)                  # past the edge: nothing to string it on
			s.pos = Vector3(at.x, owner.pos.y if s.no_ground else g2, at.z)
		"stream", "orb", "homing":
			s.vel = look * spec.speed
			s.pos += look * spec.get("lead", 0.0)        # appear a little way out, not in your face
	s.base = s.pos
	s.node = _make_visual(s)
	live.append(s)


## The Bender's element shots: along your aim (or dropped ahead), optionally lobbed, curving up,
## curving to one side (leaves `swing`° to the far side and bends back across your aim `cross` m out),
## or fanned (`count` shots `spread`° apart). RIME DART flies faster with each ramp stack.
func _cast_shots(base: Dictionary, m: Dictionary, owner: Body, look: Vector3, fwd: Vector3, right: Vector3, dir: String) -> void:
	var spec: Dictionary = m.proj
	var aimv := look
	if spec.get("aim", "") == "drop":
		aimv = (fwd * 0.35 + Vector3.DOWN).normalized()
	var speed: float = spec.speed
	if m.get("ramp", false):
		speed *= 1.0 + Kit.RAMP_SPEED * owner.ramp
	var sgn := -1.0 if dir == "left" else 1.0
	var swing := deg_to_rad(spec.get("swing", 0.0))
	var side_acc := 0.0
	if swing > 0.0:
		var t_cross: float = spec.cross / (speed * cos(swing))
		side_acc = 2.0 * speed * sin(swing) / t_cross
	var n: int = spec.get("count", 1)
	var rounds: int = spec.get("burst", 1)                  # MASTER CAPTAIN GUY's BURST CARBINE: rounds in a row
	for k in n * rounds:
		var v := aimv.rotated(Vector3.UP, sgn * swing)
		if n > 1:
			v = v.rotated(Vector3.UP, deg_to_rad(spec.spread) * (k - (n - 1) / 2.0))
		var s := base.duplicate()
		s.vel = v * speed + Vector3.UP * spec.get("loft", 0.0)
		s.acc = Vector3(0, spec.get("curve_up", 0.0) - spec.get("grav", 0.0), 0) + right * sgn * side_acc
		s.pos = (base.pos as Vector3) + v * spec.get("lead", 0.0)
		if rounds > 1:                                      # round k leaves the muzzle k × gap later, from wherever you are
			s.delay = k * spec.gap
			s.rel = (s.pos as Vector3) - owner.pos
		if m.has("charge"):                                 # ARC PISTOL: the bolt grows with its charge
			s.charge = owner.charge
			s.r = lerpf(spec.radius, spec.radius_max, owner.charge)
		s.base = s.pos
		s.node = _make_visual(s)
		live.append(s)


## An ice patch on the floor at `at`, left by a RIME ROOT (each Bender keeps at most 2).
func _spawn_patch(from: Dictionary, at: Vector3) -> void:
	var ps: Dictionary = from.spec.patch
	var mine := live.filter(func(o: Dictionary) -> bool: return o.owner == from.owner and o.shape == "patch")
	while mine.size() >= 2:
		var old: Dictionary = mine.pop_front()
		if old.node:
			old.node.queue_free()
		live.erase(old)
	var s := {"spec": ps, "shape": "patch", "owner": from.owner, "target": from.target, "fighter": from.fighter,
		"kind": from.kind, "dir": from.dir, "yaw": from.yaw, "t": 0.0, "life": ps.life, "delay": 0.0,
		"r": ps.radius, "pos": at, "base": at, "vel": Vector3(), "node": null, "side": Vector3()}
	s.node = _make_visual(s)
	live.append(s)


## The patch ices whoever it's aimed at while they stand on it.
func _tick_patch(s: Dictionary, i: int) -> void:
	var tgt: Body = s.target
	if tgt and tgt.grounded and absf(tgt.pos.y - s.pos.y) < 0.3 \
			and Vector2(tgt.pos.x - s.pos.x, tgt.pos.z - s.pos.z).length() <= s.r:
		tgt.iced_t = maxf(tgt.iced_t, 0.15)
	_update_visual(s)
	if s.t >= s.life:
		if s.node:
			s.node.queue_free()
		live.remove_at(i)


## MASTER CAPTAIN GUY's grenades.
##   frag  (TUMBLE FRAG): flies under gravity, bounces off floors (vertical speed × bounce, horizontal × keep;
##         a soft landing under 3 m/s just rolls and slows), and goes off `fuse` s after the throw wherever it is.
##   cling (CLING CHARGE): flies under gravity; touching the foe = stuck to them; touching a floor or the stage's
##         side = stuck there. It goes off `fuse` s after sticking, or when its `life` of flight runs out.
## Going off: stuck to the foe = it hits them (unless they're evading); otherwise everyone's capsule within
## `blast` m of it is hit, blown away from it. The thrower is never hurt. The flash shows for BOOM_SHOW s.
const BOOM_SHOW := 0.18
func _tick_grenade(s: Dictionary, i: int, dt: float) -> void:
	var spec: Dictionary = s.spec
	var tgt: Body = s.target
	if s.has("boom_t"):                                  # gone off: the flash fades, then it's removed
		s.boom_t += dt
		_update_visual(s)
		if s.boom_t >= BOOM_SHOW:
			if s.node:
				s.node.queue_free()
			live.remove_at(i)
		return
	if s.stuck == "foe":
		s.pos = tgt.pos + Vector3(0, 1.0, 0)
	elif s.stuck == "":
		var before: Vector3 = s.pos
		s.vel.y -= spec.grav * dt
		s.pos += s.vel * dt
		var fl := _ground_under(before, s.pos)
		if not is_nan(fl):
			s.pos.y = fl
			if s.shape == "cling":
				_stick(s, "floor")
			elif s.vel.y < -3.0:                         # a frag bounces ...
				s.vel.y = -s.vel.y * spec.bounce
				s.vel.x *= spec.keep
				s.vel.z *= spec.keep
				s.bounces = s.get("bounces", 0) + 1
			else:                                        # ... then rolls to a stop
				s.vel.y = 0.0
				s.vel.x *= maxf(0.0, 1.0 - 4.0 * dt)
				s.vel.z *= maxf(0.0, 1.0 - 4.0 * dt)
		elif _in_solid(s.pos):                           # into the stage's side
			s.pos = before
			if s.shape == "cling":
				_stick(s, "floor")
			else:
				s.vel.x *= -0.4
				s.vel.z *= -0.4
		if s.shape == "cling" and s.stuck == "" and _touches(s, tgt):
			_stick(s, "foe")
			s.pos = tgt.pos + Vector3(0, 1.0, 0)
	if Kit.fuse_left(s) <= 0.0:
		_detonate(s)
	_update_visual(s)


func _stick(s: Dictionary, what: String) -> void:
	s.stuck = what
	s.stick_t = s.t
	s.vel = Vector3()


func _detonate(s: Dictionary) -> void:
	var tgt: Body = s.target
	var spec: Dictionary = s.spec
	var p: Vector3 = s.pos
	var hit_it := false
	var kyaw: float = s.yaw                              # stuck to them: blown along the throw
	if s.stuck == "foe":
		hit_it = tgt != null and tgt.invuln <= 0.0
	else:
		hit_it = _in_blast(p, spec.blast, tgt)
		if hit_it and Vector2(tgt.pos.x - p.x, tgt.pos.z - p.z).length() > 0.01:
			kyaw = atan2(-(tgt.pos.x - p.x), -(tgt.pos.z - p.z))   # blown away from the blast
	s.boom_t = 0.0
	s.vel = Vector3()
	if hit_it:
		var kb := Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter)
		var dealt := float(Combat.move(s.fighter, s.kind, s.dir).dmg)
		hit.emit(kb, Combat.is_special(s.kind), dealt, Combat.move_name(s.kind, s.dir, s.fighter))
		struck.emit(tgt, kb, Combat.is_special(s.kind), dealt)


## Is `tgt`'s capsule within `r` m of point `p`?
func _in_blast(p: Vector3, r: float, tgt: Body) -> bool:
	if tgt == null or tgt.invuln > 0.0:
		return false
	var closest := Vector3(tgt.pos.x, clampf(p.y, tgt.pos.y, tgt.pos.y + Tune.HEIGHT), tgt.pos.z)
	return p.distance_to(closest) <= r + BODY_R


## A gust (the Bender's wind melee) catches his own QUARRY SHOTs out in front of him and slings them
## along his aim: faster, flatter, and +3% on the hit.
func gust(owner: Body, yaw: float, pitch: float) -> void:
	var eye := owner.pos + Vector3(0, Tune.EYE, 0)
	var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
	for s in live:
		if s.owner != owner or not s.spec.get("sling", false) or s.get("spent", false):
			continue
		var to: Vector3 = s.pos - eye
		if to.length() > Kit.SLING_REACH or to.normalized().dot(look) < cos(deg_to_rad(Kit.SLING_CONE)):
			continue
		s.vel = look * Kit.SLING_SPEED
		s.acc = Vector3()
		s.slung = true
		s.life = (s.t - s.delay) + Kit.SLING_LIFE


func tick(dt: float) -> void:
	if not blocks.is_empty():
		_tick_blocks(dt)
	for i in range(live.size() - 1, -1, -1):
		var s: Dictionary = live[i]
		s.t += dt
		if s.shape == "grab":
			_tick_grab(s, i)
			continue
		if s.shape == "patch":
			_tick_patch(s, i)
			continue
		if s.shape == "frag" or s.shape == "cling":
			_tick_grenade(s, i, dt)
			continue
		if s.has("rel") and s.t < s.delay:          # a BURST CARBINE round still in the gun
			if s.owner.hitstun > 0.0:                  # the CAPTAIN got hit: the rest of the burst is cancelled
				if s.node:
					s.node.queue_free()
				live.remove_at(i)
				continue
			s.pos = s.owner.pos + s.rel
		if (s.shape == "pillar" or s.shape == "trap") and s.get("no_ground", false):
			if s.node:                                 # nothing under the spot: it fizzles
				s.node.queue_free()
			live.remove_at(i)
			continue
		if s.t < s.delay:
			_update_visual(s)
			continue
		var age: float = s.t - s.delay
		if s.get("steer_wait", 0.0) > 0.0:
			s.steer_wait -= dt                         # just bounced: fly straight for a moment
		elif s.shape == "homing" and s.target:        # turn toward their chest, but only so fast
			var want: Vector3 = (s.target.pos + Vector3(0, 1.0, 0) - s.pos).normalized()
			var cur: Vector3 = s.vel.normalized()
			var ang := cur.angle_to(want)
			if ang > 0.0001:
				# rotate toward the target about the axis between them; if the target is (nearly) straight
				# behind, that axis is undefined, so turn sideways (about "up") instead of diving into the floor
				var axis := cur.cross(want)
				if axis.length() < 0.05:
					axis = Vector3.UP
				cur = cur.rotated(axis.normalized(), minf(ang, s.spec.turn * dt)).normalized()
			s.vel = cur * s.spec.speed
		if s.shape in ["ball", "stream", "orb", "homing"]:
			var before: Vector3 = s.pos
			s.pos += s.vel * dt
			if s.spec.get("bounces", 0) > s.get("bounced", 0):
				var top := _ground_under(before, s.pos)
				if not is_nan(top):                    # rebound off the floor
					s.bounced = s.get("bounced", 0) + 1
					s.pos.y = top + 0.05
					s.vel.y = absf(s.vel.y)
					s.steer_wait = 0.25
		elif s.shape == "wave":
			s.base += s.vel * dt                    # the wave ripples side to side as it travels
			s.pos = s.base + s.side * sin(age * 22.0) * s.spec.wobble
		var landed := false
		if s.shape == "shot":                       # element shots curve (acc), and stop on any floor
			var before_shot: Vector3 = s.pos
			s.vel += s.acc * dt
			s.pos += s.vel * dt
			var floor_y := _ground_under(before_shot, s.pos)
			if not is_nan(floor_y):
				s.pos.y = floor_y
				landed = true
		var done: bool = age >= s.life or _in_solid(s.pos) and s.shape != "icicles" and s.shape != "pillar"
		if not done and not s.get("spent", false) and _touches(s, s.target):
			s.spent = true
			var tgt: Body = s.target
			var kyaw: float = s.yaw
			if s.spec.get("kb_travel", false) and Vector2(s.vel.x, s.vel.z).length() > 0.01:
				kyaw = atan2(-s.vel.x, -s.vel.z)        # knocked along the way the spell was flying
			if s.spec.get("kb_away", false) and Vector2(tgt.pos.x - s.pos.x, tgt.pos.z - s.pos.z).length() > 0.01:
				kyaw = atan2(-(tgt.pos.x - s.pos.x), -(tgt.pos.z - s.pos.z))   # blown away from the centre
			var kb: float
			var dealt: float
			var m := Combat.move(s.fighter, s.kind, s.dir)
			if m.has("elem"):                           # the Bender: SEAR / sling bonuses change the damage
				kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, Kit.SLING_BONUS if s.get("slung", false) else 0.0)
				dealt = Kit.last_dealt
				if s.spec.has("patch") and tgt.grounded:
					_spawn_patch(s, Vector3(tgt.pos.x, tgt.pos.y, tgt.pos.z))
			elif m.has("charge"):                       # MASTER CAPTAIN GUY's ARC PISTOL: the bolt's charge sets its power
				kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, s.charge)
				dealt = Kit.charged(m, s.charge).dmg
			else:
				kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter)
				dealt = float(m.dmg)
				if m.has("yank"):                       # SPIDER-GUY's REEL-IN: pulled in toward him
					kb = Kit.yank(tgt, s.owner.pos, m.yank)
			hit.emit(kb, Combat.is_special(s.kind), dealt, Combat.move_name(s.kind, s.dir, s.fighter))
			struck.emit(tgt, kb, Combat.is_special(s.kind), dealt)
			if s.shape != "icicles" and s.shape != "burst" and s.shape != "pillar":
				done = true                       # a flying spell stops on the hit
		if landed and not done:
			done = true
			if s.spec.has("patch"):                 # RIME ROOT: the ice spreads where it lands
				_spawn_patch(s, s.pos)
		if done and not blocks.is_empty() and not s.get("spent", false):
			_chip_at(s.pos, float(Combat.move(s.fighter, s.kind, s.dir).dmg))   # stopped by a CUBE GUY block: it takes the hit
		_update_visual(s)
		if done:
			if s.node:
				s.node.queue_free()
			live.remove_at(i)


## The hand: closes on whoever is in reach during its short window, then holds them.
func _tick_grab(s: Dictionary, i: int) -> void:
	var age: float = s.t - s.delay
	var tgt: Body = s.target
	var done := false
	if not s.get("holding", false) and s.owner.hitstun > 0.0:
		done = true                                # the Wizard got hit during the startup: the hand fizzles
	elif age < s.spec.rise and not s.get("holding", false):
		# the mark (and the rising hand) follow them across the stage until the hand closes
		var g := _ground_y(tgt.pos)
		s.no_ground = is_nan(g)
		if not s.no_ground:
			s.ground = g
			s.base = Vector3(tgt.pos.x, g, tgt.pos.z)
		s.pos = s.base
	elif not s.get("holding", false):
		var erupted: bool = age >= s.spec.rise
		if s.get("no_ground", false):
			done = true                            # nothing under them when it erupts: fizzle
		elif erupted and age <= s.spec.rise + s.life and _in_column(s, tgt):
			s.holding = true                       # caught
			tgt.held_t = s.spec.hold
			tgt.held_pos = tgt.pos
			tgt.vel = Vector3()
			tgt.hitstun = 0.0
			s.hold_start = age
			grabbed.emit(tgt)
		elif age > s.spec.rise + s.life:
			done = true                            # erupted under empty air: a whiff
	else:
		s.pos = tgt.pos + Vector3(0, 1.0, 0)       # the hand stays wrapped around their chest
		if s.owner.hitstun > 0.0:                  # the grabber got hit: the grip breaks
			tgt.held_t = 0.0
			done = true
		elif tgt.held_t <= 0.0:                    # thrown, hit out of it, or time ran out
			done = true
	_update_visual(s)
	if done:
		if s.node:
			s.node.queue_free()
		live.remove_at(i)


## A pillar of reach above the mark: still over it (within radius), and between the stage and `reach` up.
func _in_column(s: Dictionary, tgt: Body) -> bool:
	if tgt == null or tgt.invuln > 0.0:
		return false
	var hd := Vector2(tgt.pos.x - s.base.x, tgt.pos.z - s.base.z).length()
	return hd <= s.r + BODY_R and tgt.pos.y >= s.ground - 0.3 and tgt.pos.y <= s.ground + s.spec.reach


## Top of the highest platform under point `p` (at or below it), or NAN if there's only sky below.
func _ground_y(p: Vector3) -> float:
	var best := NAN
	for pl: Phys.Plat in platforms:
		if p.x > pl.min.x and p.x < pl.max.x and p.z > pl.min.z and p.z < pl.max.z and pl.max.y <= p.y + 0.05:
			if is_nan(best) or pl.max.y > best:
				best = pl.max.y
	return best


## Is `owner` holding someone right now?
func holding(owner: Body) -> bool:
	for s in live:
		if s.owner == owner and s.get("holding", false) and s.target.held_t > 0.0:
			return true
	return false


## Throw whoever `owner` is holding, in drag direction `dir` (relative to `yaw`).
func throw(owner: Body, dir: String, yaw: float) -> void:
	for i in range(live.size() - 1, -1, -1):
		var s: Dictionary = live[i]
		if s.owner == owner and s.get("holding", false):
			var tgt: Body = s.target
			tgt.held_t = 0.0
			tgt.grounded = false
			var kb := Combat.apply_hit(tgt, "throw", dir, yaw, s.fighter)
			var m := Combat.move(s.fighter, "throw", dir)
			hit.emit(kb, true, float(m.dmg), Combat.move_name("throw", dir, s.fighter))
			struck.emit(tgt, kb, true, float(m.dmg))
			if s.node:
				s.node.queue_free()
			live.remove_at(i)
			return


func _touches(s: Dictionary, tgt: Body) -> bool:
	if tgt == null or tgt.invuln > 0.0:
		return false
	var p: Vector3 = s.pos
	if s.shape == "trap":                              # a tripline: someone standing on it
		return tgt.grounded and absf(tgt.pos.y - p.y) < 0.3 \
			and Vector2(tgt.pos.x - p.x, tgt.pos.z - p.z).length() <= s.r + BODY_R
	if s.shape == "icicles" or s.shape == "pillar":   # a column: radius around the spot, up to its height
		var hd := Vector2(tgt.pos.x - p.x, tgt.pos.z - p.z).length()
		return hd <= s.r + BODY_R and tgt.pos.y > p.y - Tune.HEIGHT and tgt.pos.y < p.y + s.spec.height
	# a sphere vs the fighter's capsule
	var closest := Vector3(tgt.pos.x, clampf(p.y, tgt.pos.y, tgt.pos.y + Tune.HEIGHT), tgt.pos.z)
	return p.distance_to(closest) <= s.r + BODY_R


## The floor height if moving from `a` to `b` hit the top of a platform (or ended inside a solid one), else NAN.
func _ground_under(a: Vector3, b: Vector3) -> float:
	for pl: Phys.Plat in platforms:
		var in_xz := b.x > pl.min.x and b.x < pl.max.x and b.z > pl.min.z and b.z < pl.max.z
		if not in_xz:
			continue
		if a.y >= pl.max.y and b.y < pl.max.y:
			return pl.max.y                          # crossed the top surface going down
		if not pl.soft and b.y < pl.max.y and b.y > pl.min.y:
			return pl.max.y                          # ended up inside a solid platform
	return NAN


func _in_solid(p: Vector3) -> bool:
	for pl: Phys.Plat in platforms:
		if not pl.soft and p.x > pl.min.x and p.x < pl.max.x and p.y > pl.min.y and p.y < pl.max.y \
				and p.z > pl.min.z and p.z < pl.max.z:
			return true
	return false


# ---------- CUBE GUY's blocks ----------
# Exact rules (numbers in Kit.CUBE_*):
#   SLAB DOWN on the ground: one block, centre CUBE_AHEAD m in front of you, standing on the floor under that spot
#     (past the edge, or over a drop of more than 2 m: level with your feet, a bridge). In the air: one block right
#     under your feet (a stepping stone), once until you stand on real ground again (a block doesn't count).
#   STAIR RAISE: `stairs` blocks slanted 45° toward the drag side, each 1.5 m further out and 1.5 m higher.
#   A block is never placed where it would overlap a fighter (you or the foe) or anything solid (the stage, another
#     block): that block is skipped. A placement that placed nothing costs nothing (no cooldown).
#   Each placement starts a CUBE_COOLDOWN s cooldown. At most CUBE_MAX blocks per owner: his oldest goes.
#   A block lasts CUBE_LIFE s and soaks CUBE_HP damage % of hits (melee in reach, spells stopped by it); a
#     CHIP SWING breaks it in one hit. It's solid for everyone: fighters stand on it and are pushed out of its sides
#     (Phys's normal rules), spells stop on it. Blocks never move, so they can't crush anyone.

## Place blocks for a SLAB DOWN / STAIR RAISE. Returns how many were placed.
func place_blocks(owner: Body, yaw: float, target: Body, spec: Dictionary, dir: String) -> int:
	if owner.cube_cd > 0.0:
		return 0
	var S := Kit.CUBE_SIZE
	var f := Combat.fwd_of(yaw)
	var spots: Array = []                                   # (centre x, bottom y, centre z) of each block
	var air := not owner.grounded
	var n: int = spec.get("stairs", 0)
	if n > 0:
		var sgn := 1.0 if dir == "right" else -1.0
		var d := (f + Combat.right_of(yaw) * sgn).normalized()
		var g := _ground_y(owner.pos + d * Kit.CUBE_STAIR_AHEAD + Vector3(0, 0.5, 0))
		var base_y := owner.pos.y if is_nan(g) or g < owner.pos.y - 2.0 else g
		for k in n:
			var c := owner.pos + d * (Kit.CUBE_STAIR_AHEAD + k * S)
			spots.append(Vector3(c.x, base_y + k * S, c.z))
	elif air:
		if owner.slab_air:
			return 0
		spots.append(Vector3(owner.pos.x, owner.pos.y - 0.02 - S, owner.pos.z))
	else:
		var c2 := owner.pos + f * Kit.CUBE_AHEAD
		var g2 := _ground_y(c2 + Vector3(0, 0.5, 0))
		spots.append(Vector3(c2.x, owner.pos.y if is_nan(g2) or g2 < owner.pos.y - 2.0 else g2, c2.z))
	var placed := 0
	for c: Vector3 in spots:
		var mn := Vector3(c.x - S / 2.0, c.y, c.z - S / 2.0)
		var mx := Vector3(c.x + S / 2.0, c.y + S, c.z + S / 2.0)
		if _box_hits_body(mn, mx, owner) or _box_hits_body(mn, mx, target) or _box_hits_solid(mn, mx):
			continue
		var pl := Phys.Plat.new(mn, mx, false)
		pl.cube = true
		platforms.append(pl)
		var blk := {"owner": owner, "plat": pl, "t": 0.0, "life": float(spec.life), "hp": Kit.CUBE_HP, "node": null,
			"pos": Vector3(c.x, c.y, c.z), "color": spec.get("color", Fighters.CUBE_CLAY)}
		blk.node = _make_block_visual(blk)
		blocks.append(blk)
		placed += 1
		var mine := 0
		for blk2: Dictionary in blocks:
			mine += int(blk2.owner == owner)
		if mine > Kit.CUBE_MAX:                             # too many: his oldest goes
			for k in blocks.size():
				if blocks[k].owner == owner:
					_remove_block(k)
					break
	if placed > 0:
		owner.cube_cd = Kit.CUBE_COOLDOWN
		if air and n == 0:
			owner.slab_air = true
	return placed


## Does the box (mn, mx) overlap fighter `b`'s capsule (as its bounding box)?
func _box_hits_body(mn: Vector3, mx: Vector3, b: Body) -> bool:
	if b == null:
		return false
	var e := 0.001
	return b.pos.x + BODY_R > mn.x + e and b.pos.x - BODY_R < mx.x - e and b.pos.z + BODY_R > mn.z + e \
		and b.pos.z - BODY_R < mx.z - e and b.pos.y + Tune.HEIGHT > mn.y + e and b.pos.y < mx.y - e


## Does the box (mn, mx) cut into anything solid (the stage, another block)? Touching a face is fine.
func _box_hits_solid(mn: Vector3, mx: Vector3) -> bool:
	var e := 0.001
	for pl: Phys.Plat in platforms:
		if pl.soft:
			continue
		if mx.x > pl.min.x + e and mn.x < pl.max.x - e and mx.y > pl.min.y + e and mn.y < pl.max.y - e \
				and mx.z > pl.min.z + e and mn.z < pl.max.z - e:
			return true
	return false


func _remove_block(k: int) -> void:
	var blk: Dictionary = blocks[k]
	platforms.erase(blk.plat)
	if blk.node:
		blk.node.queue_free()
	blocks.remove_at(k)


## Age the blocks; remove the expired and the broken ones.
func _tick_blocks(dt: float) -> void:
	for k in range(blocks.size() - 1, -1, -1):
		var blk: Dictionary = blocks[k]
		blk.t += dt
		if blk.t >= blk.life or blk.hp <= 0.0:
			_remove_block(k)
		else:
			_update_block_visual(blk)


## A spell that stopped at point `p`: if it's in (or on) a block, the block takes its damage.
func _chip_at(p: Vector3, dmg: float) -> void:
	for blk: Dictionary in blocks:
		var pl: Phys.Plat = blk.plat
		var e := 0.06
		if p.x > pl.min.x - e and p.x < pl.max.x + e and p.y > pl.min.y - e and p.y < pl.max.y + e \
				and p.z > pl.min.z - e and p.z < pl.max.z + e:
			blk.hp -= dmg
			return


## A melee move going active: every block in its reach takes its damage % (a "chip" move breaks it outright).
## Called by whoever swings, only while blocks exist. Returns how many blocks were hit.
func melee_blocks(att: Body, yaw: float, pitch: float, fighter: String, kind: String, dir: String) -> int:
	var m := Combat.move(fighter, kind, dir)
	if m.has("proj") or m.has("nohit") or float(m.get("dmg", 0)) <= 0.0:
		return 0
	var shape: String = m.get("shape", "")
	if shape == "" and Combat.is_air(kind):
		shape = {"down": "below", "up": "above", "neutral": "spin"}.get(dir, "cone")
	var eye := att.pos + Vector3(0, Tune.EYE, 0)
	var chest := att.pos + Vector3(0, 0.9, 0)
	var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
	var cone := cos(deg_to_rad(m.get("cone", 70.0)))
	var n := 0
	for blk: Dictionary in blocks:
		var pl: Phys.Plat = blk.plat
		if shape in ["below", "above", "spin", "body", "lunge"]:      # all-round moves: anything right next to you
			var q := Vector3(clampf(chest.x, pl.min.x, pl.max.x), clampf(chest.y, pl.min.y, pl.max.y), clampf(chest.z, pl.min.z, pl.max.z))
			if chest.distance_to(q) > 2.0:
				continue
		else:                                                          # a swing: in reach and in front of you
			var q2 := Vector3(clampf(eye.x, pl.min.x, pl.max.x), clampf(eye.y, pl.min.y, pl.max.y), clampf(eye.z, pl.min.z, pl.max.z))
			var to := q2 - eye
			if to.length() > m.get("reach", 2.8):
				continue
			var centre := (pl.min + pl.max) / 2.0 - eye
			if to.length() > 0.05 and to.normalized().dot(look) < cone and centre.normalized().dot(look) < cone:
				continue
		blk.hp = 0.0 if m.get("chip", false) else blk.hp - float(m.dmg)
		n += 1
	return n


## Is a block right in front of a grounded fighter walking along `wish`? (Bots hop over it.)
func block_in_way(b: Body, wish: Vector3) -> bool:
	if not b.grounded or wish.length_squared() < 0.01:
		return false
	var p := b.pos + Vector3(wish.x, 0, wish.z).normalized() * (BODY_R + 0.3) + Vector3(0, 0.6, 0)
	for blk: Dictionary in blocks:
		var pl: Phys.Plat = blk.plat
		if p.x > pl.min.x and p.x < pl.max.x and p.y > pl.min.y and p.y < pl.max.y and p.z > pl.min.z and p.z < pl.max.z:
			return true
	return false


## How many blocks `owner` has out right now.
func block_count(owner: Body) -> int:
	var n := 0
	for blk: Dictionary in blocks:
		n += int(blk.owner == owner)
	return n


## A block: a flat-shaded clay cube with a darker rim; it darkens as it's chipped and blinks before it goes.
func _make_block_visual(blk: Dictionary) -> Node3D:
	if not is_inside_tree():
		return null
	var S := Kit.CUBE_SIZE
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	body.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(S, S, S)
	body.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(blk.color)
	mat.roughness = 1.0
	body.material_override = mat
	body.position.y = S / 2.0
	root.add_child(body)
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color(blk.color).darkened(0.45)
	rim.roughness = 1.0
	for k in 4:                                                    # dark edge bars round the top and bottom
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(S + 0.02, 0.06, 0.06) if k % 2 == 0 else Vector3(0.06, 0.06, S + 0.02)
		bar.mesh = bb
		bar.material_override = rim
		var off := S / 2.0 * (1.0 if k < 2 else -1.0)
		bar.position = Vector3(0 if k % 2 == 0 else off, S - 0.03, off if k % 2 == 0 else 0)
		root.add_child(bar)
		var bar2 := bar.duplicate() as MeshInstance3D
		bar2.position.y = 0.03
		root.add_child(bar2)
	root.position = blk.pos
	return root


func _update_block_visual(blk: Dictionary) -> void:
	var n: Node3D = blk.node
	if n == null:
		return
	var body: MeshInstance3D = n.get_node("Body")
	var mat := body.material_override as StandardMaterial3D
	mat.albedo_color = Color(blk.color).darkened(0.5 * (1.0 - clampf(blk.hp / Kit.CUBE_HP, 0.0, 1.0)))
	var left: float = blk.life - blk.t
	n.visible = left > 0.8 or fmod(left, 0.2) > 0.07              # blinks in its last 0.8 s


# ---------- looks ----------

func _glow_mat(c: String, alpha := 0.9, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, alpha)
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # fire and mana add light, so they glow instead of tinting
	m.no_depth_test = false
	return m


func _make_visual(s: Dictionary) -> Node3D:
	if not is_inside_tree():
		return null                              # headless tests: no visuals
	var root := Node3D.new()
	add_child(root)
	var color: String = s.spec.get("color", "#ffffff")
	match s.shape:
		"stream":                                   # a jet: a stretched glowing droplet
			var jet := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = s.r * 0.55
			cm.height = 1.6
			jet.mesh = cm
			jet.material_override = _glow_mat(color, 0.75)
			jet.rotation.x = -PI / 2
			root.add_child(jet)
		"orb":                                      # thunder: a bright core inside a crackling shell
			var core := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = s.r * 0.45
			sm.height = s.r * 0.9
			core.mesh = sm
			core.material_override = _glow_mat("#ffffff", 0.95)
			root.add_child(core)
			for k in 3:
				var shell := MeshInstance3D.new()
				var shm := SphereMesh.new()
				shm.radius = s.r * (0.75 + k * 0.15)
				shm.height = shm.radius * 2
				shell.mesh = shm
				shell.material_override = _glow_mat(color if k != 1 else "#fff27a", 0.35 - k * 0.08)
				root.add_child(shell)
		"homing":                                   # a violet dart with a glowing head
			var head := MeshInstance3D.new()
			var hs := SphereMesh.new()
			hs.radius = s.r * 0.5
			hs.height = s.r
			head.mesh = hs
			head.material_override = _glow_mat("#ffffff", 0.95)
			root.add_child(head)
			var tail := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = s.r * 0.45
			tm.bottom_radius = 0.0
			tm.height = 0.9
			tail.mesh = tm
			tail.material_override = _glow_mat(color, 0.7)
			tail.rotation.x = PI / 2
			tail.position.z = 0.45
			root.add_child(tail)
		"grab":
			var hand := Node3D.new()
			hand.name = "Hand"
			root.add_child(hand)
			var mat := _glow_mat(color, 0.6)
			var palm := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.75, 0.16, 0.65)
			palm.mesh = pm
			palm.material_override = mat
			hand.add_child(palm)
			for k in 4:                                # fingers, hinged at the palm's far edge
				var hinge := Node3D.new()
				hinge.name = "F%d" % k
				hinge.position = Vector3(-0.27 + k * 0.18, 0, -0.32)
				hand.add_child(hinge)
				var f := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(0.13, 0.13, 0.5)
				f.mesh = fm
				f.material_override = mat
				f.position.z = -0.25
				hinge.add_child(f)
			var th := Node3D.new()                     # thumb
			th.name = "F4"
			th.position = Vector3(0.38, 0, 0.05)
			th.rotation.y = -0.9
			hand.add_child(th)
			var tf := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.14, 0.14, 0.42)
			tf.mesh = tm
			tf.material_override = mat
			tf.position.z = -0.21
			th.add_child(tf)
			hand.rotation = Vector3(-PI / 2, s.yaw, 0)  # palm faces you, fingers up
			var arm := MeshInstance3D.new()            # the ghostly arm reaching up out of the stage
			arm.name = "Arm"
			var am := CylinderMesh.new()
			am.top_radius = 0.22
			am.bottom_radius = 0.32
			am.height = 1.0
			arm.mesh = am
			arm.material_override = _glow_mat(color, 0.35)
			root.add_child(arm)
			var mark := MeshInstance3D.new()           # the mark on the floor: "it's coming from here"
			mark.name = "Mark"
			var mm := CylinderMesh.new()
			mm.top_radius = s.r + 0.3
			mm.bottom_radius = s.r + 0.3
			mm.height = 0.03
			mark.mesh = mm
			mark.material_override = _glow_mat(color, 0.6)
			root.add_child(mark)
		"trap":                                         # SPIDER-GUY's tripline: a faint ring + crossed silk strands
			var ring := MeshInstance3D.new()
			ring.name = "Ring"
			var rm2 := TorusMesh.new()
			rm2.inner_radius = s.r - 0.06
			rm2.outer_radius = s.r
			ring.mesh = rm2
			ring.material_override = _glow_mat(color, 0.6)
			ring.position.y = 0.03
			root.add_child(ring)
			for k in 3:
				var strand := MeshInstance3D.new()
				var bm2 := BoxMesh.new()
				bm2.size = Vector3(s.r * 2.0, 0.015, 0.03)
				strand.mesh = bm2
				strand.material_override = _glow_mat("#e8fff9", 0.55, false)
				strand.position.y = 0.04
				strand.rotation.y = k * PI / 3.0
				root.add_child(strand)
		"frag", "cling":                                 # MASTER CAPTAIN GUY's grenades + the flash when they go off
			var shell := MeshInstance3D.new()
			shell.name = "Shell"
			var gm2 := SphereMesh.new()
			gm2.radius = s.r
			gm2.height = s.r * (1.5 if s.shape == "frag" else 2.0)
			gm2.radial_segments = 10
			gm2.rings = 5
			shell.mesh = gm2
			if s.shape == "frag":                       # a dark slate body with a glowing orange band
				var fm2 := StandardMaterial3D.new()
				fm2.albedo_color = Color("#3a4048")
				fm2.roughness = 0.6
				fm2.metallic = 0.4
				shell.material_override = fm2
				var band := MeshInstance3D.new()
				var bm3 := CylinderMesh.new()
				bm3.top_radius = s.r * 1.02
				bm3.bottom_radius = s.r * 1.02
				bm3.height = s.r * 0.35
				band.mesh = bm3
				band.material_override = _glow_mat(color, 0.9)
				shell.add_child(band)
			else:                                       # a glowing charge: pale blue shell, white core
				shell.material_override = _glow_mat(color, 0.75)
				var core2 := MeshInstance3D.new()
				var cm3 := SphereMesh.new()
				cm3.radius = s.r * 0.45
				cm3.height = s.r * 0.9
				core2.mesh = cm3
				core2.material_override = _glow_mat("#ffffff", 0.95)
				shell.add_child(core2)
			root.add_child(shell)
			var flash := MeshInstance3D.new()            # the blast (hidden until it goes off)
			flash.name = "Boom"
			var bmesh := SphereMesh.new()
			bmesh.radius = s.spec.blast
			bmesh.height = s.spec.blast * 2.0
			flash.mesh = bmesh
			flash.material_override = _glow_mat("#ffb070", 0.5)
			flash.visible = false
			root.add_child(flash)
		"shot" when s.spec.get("silk", false):          # SPIDER-GUY's silk: a pale glob, or a flat spread net
			var glob := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = s.r * (0.9 if s.spec.get("net", false) else 0.6)
			gm.height = gm.radius * (0.5 if s.spec.get("net", false) else 2.0)
			gm.radial_segments = 8
			gm.rings = 4
			glob.mesh = gm
			glob.material_override = _glow_mat(color, 0.8, false)
			root.add_child(glob)
			if s.spec.get("tether", false):              # REEL-IN: a line back to the hand that threw it
				var line := MeshInstance3D.new()
				line.name = "Line"
				var lm := CylinderMesh.new()
				lm.top_radius = 0.012
				lm.bottom_radius = 0.012
				lm.height = 1.0
				lm.radial_segments = 6
				line.mesh = lm
				line.material_override = _glow_mat("#e8fff9", 0.8, false)
				line.top_level = true
				root.add_child(line)
		"shot":
			if s.spec.get("rock", false):               # stone: a solid, rough lump (lit, not glowing)
				var rock := MeshInstance3D.new()
				var rm := SphereMesh.new()
				rm.radius = s.r * 0.85
				rm.height = s.r * 1.5
				rm.radial_segments = 6
				rm.rings = 3
				rock.mesh = rm
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(color)
				mat.roughness = 1.0
				rock.material_override = mat
				root.add_child(rock)
			else:                                       # rime / cinder: a glowing streak
				var head := MeshInstance3D.new()
				var hm2 := SphereMesh.new()
				hm2.radius = s.r * 0.55
				hm2.height = s.r * 1.1
				head.mesh = hm2
				head.material_override = _glow_mat("#ffffff", 0.9)
				root.add_child(head)
				var trail := MeshInstance3D.new()
				var tm2 := CylinderMesh.new()
				tm2.top_radius = s.r * 0.6
				tm2.bottom_radius = 0.0
				tm2.height = 0.9
				trail.mesh = tm2
				trail.material_override = _glow_mat(color, 0.6)
				trail.rotation.x = PI / 2
				trail.position.z = 0.4
				root.add_child(trail)
		"pillar":
			var col := MeshInstance3D.new()
			col.name = "Column"
			var bm := BoxMesh.new()
			bm.size = Vector3(s.r * 1.5, s.spec.height, s.r * 1.5)
			col.mesh = bm
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(color)
			smat.roughness = 1.0
			col.material_override = smat
			col.position.y = s.spec.height / 2.0
			root.add_child(col)
			var warn := MeshInstance3D.new()             # the warning ring on the floor
			warn.name = "Mark"
			var wm := CylinderMesh.new()
			wm.top_radius = s.r + 0.2
			wm.bottom_radius = s.r + 0.2
			wm.height = 0.03
			warn.mesh = wm
			warn.material_override = _glow_mat("#ffcf8a", 0.55)
			root.add_child(warn)
		"patch":
			var ice := MeshInstance3D.new()
			var im := CylinderMesh.new()
			im.top_radius = s.r
			im.bottom_radius = s.r
			im.height = 0.04
			ice.mesh = im
			ice.material_override = _glow_mat(color, 0.45, false)
			ice.position.y = 0.03
			root.add_child(ice)
		"burst" when s.spec.get("cube", false):         # CUBE GUY's shockwaves: a glowing cube + a square on the floor
			var box := MeshInstance3D.new()
			var bxm := BoxMesh.new()
			bxm.size = Vector3.ONE * s.r * 1.1
			box.mesh = bxm
			box.material_override = _glow_mat(color, 0.45)
			root.add_child(box)
			var square := MeshInstance3D.new()
			var sqm := BoxMesh.new()
			sqm.size = Vector3(s.r * 2.0, 0.05, s.r * 2.0)
			square.mesh = sqm
			square.material_override = _glow_mat(color, 0.35)
			square.position.y = -float(s.spec.get("up", 0.0)) + 0.03
			root.add_child(square)
			root.rotation.y = s.yaw
		"ball", "burst":
			var core := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = s.r * 0.6
			sm.height = s.r * 1.2
			core.mesh = sm
			core.material_override = _glow_mat("#fff3d0" if s.shape == "ball" else color, 0.95)
			root.add_child(core)
			var halo := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = s.r
			hm.height = s.r * 2
			halo.mesh = hm
			halo.material_override = _glow_mat(color, 0.45)
			root.add_child(halo)
		"wave":
			for k in 3:                            # three overlapping flame tongues
				var f := MeshInstance3D.new()
				var fm := SphereMesh.new()
				fm.radius = s.r * (1.0 - k * 0.22)
				fm.height = s.r * 0.9
				f.mesh = fm
				f.material_override = _glow_mat(["#ff5a1a", "#ff9a3c", "#ffe08a"][k], 0.55 + k * 0.15)
				f.position.z = k * 0.25
				root.add_child(f)
			root.rotation.y = s.yaw
		"icicles":
			for k in 7:                            # a ring of ice spikes plus one in the middle
				var ice := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.16 if k > 0 else 0.24
				cm.height = s.spec.height * (0.75 + 0.25 * float(k % 3) / 2.0) if k > 0 else s.spec.height
				cm.radial_segments = 6
				ice.mesh = cm
				ice.material_override = _glow_mat("#bfe9ff", 0.9, false)
				var a := k * TAU / 6.0
				ice.position = Vector3(cos(a), 0, sin(a)) * (s.r * 0.6 if k > 0 else 0.0) + Vector3(0, cm.height / 2, 0)
				ice.rotation = Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25) if k > 0 else Vector3.ZERO
				root.add_child(ice)
	root.position = s.pos
	return root


func _update_visual(s: Dictionary) -> void:
	var n: Node3D = s.node
	if n == null:
		return
	n.position = s.pos
	var age: float = s.t - s.delay
	match s.shape:
		"icicles":                                 # rise out of the ground fast, then sink and fade
			var rise := clampf(age / 0.06, 0.0, 1.0) if age >= 0.0 else 0.0
			var fade := clampf((s.life - age) / 0.1, 0.0, 1.0)
			n.scale = Vector3(1, maxf(0.01, rise * fade), 1)
		"burst":
			var k := clampf(age / s.life, 0.0, 1.0)
			n.scale = Vector3.ONE * (0.4 + k * 0.9)
		"grab":                                    # mark on the floor, then erupt up to them, open, clench
			n.position = s.base                    # everything is drawn relative to the floor mark
			var hand: Node3D = n.get_node("Hand")
			var arm: MeshInstance3D = n.get_node("Arm")
			var mark: MeshInstance3D = n.get_node("Mark")
			var up_to: float = clampf((s.target.pos.y if s.target else s.base.y) + 1.0 - s.base.y, 1.0, s.spec.reach)
			if s.get("holding", false):
				up_to = s.target.pos.y + 1.0 - s.base.y
			var rise := clampf(age / s.spec.rise, 0.0, 1.0) if age >= 0.0 else 0.0
			var h := up_to * rise
			mark.visible = age < s.spec.rise + 0.05
			mark.scale = Vector3.ONE * (0.6 + 0.4 * clampf(s.t / s.delay, 0.0, 1.0)) if s.delay > 0.0 else Vector3.ONE
			arm.visible = rise > 0.0
			arm.scale = Vector3(1, maxf(0.01, h), 1)
			arm.position.y = h / 2.0
			hand.visible = rise > 0.0
			hand.position = Vector3(0, h - 0.35, 0)   # wraps around their middle
			hand.scale = Vector3.ONE * 1.7             # bigger than they are, so it visibly grips them
			var curl := 0.0
			if s.get("holding", false):
				curl = 1.1                             # clenched around them
			elif age >= s.spec.rise:
				curl = clampf((age - s.spec.rise) / s.life, 0.0, 1.0) * 1.3   # closing on empty air
			for k in 5:
				var f: Node3D = hand.get_node("F%d" % k)
				f.rotation.x = curl if k < 4 else 0.0
				if k == 4:
					f.rotation.z = curl * 0.6
			n.scale = Vector3.ONE
		"pillar":                                  # warning ring, then the column punches up and sinks back
			var col: Node3D = n.get_node("Column")
			var rise := clampf(age / 0.06, 0.0, 1.0) if age >= 0.0 else 0.0
			var fade := clampf((s.life - age) / 0.1, 0.0, 1.0)
			col.scale = Vector3(1, maxf(0.01, rise * fade), 1)
			col.position.y = s.spec.height * col.scale.y / 2.0
			(n.get_node("Mark") as Node3D).visible = age < 0.05
		"frag", "cling":                           # blinks faster as the fuse runs down; then the blast flash
			var shell: Node3D = n.get_node("Shell")
			var boom: Node3D = n.get_node("Boom")
			if s.has("boom_t"):
				shell.visible = false
				boom.visible = true
				boom.scale = Vector3.ONE * (0.3 + 0.7 * clampf(s.boom_t / BOOM_SHOW, 0.0, 1.0))
			else:
				var left := Kit.fuse_left(s)
				shell.scale = Vector3.ONE * (1.0 + (0.25 if fmod(left, 0.3 if left > 0.4 else 0.1) < 0.05 else 0.0))
		"patch":                                   # melts away in its last half-second
			n.scale = Vector3.ONE * clampf((s.life - s.t) / 0.5, 0.05, 1.0)
		"trap":                                    # armed: brighter; fades in its last half-second
			var armed: bool = s.t >= s.delay
			n.scale = Vector3.ONE * (1.0 if armed else 0.6 + 0.4 * s.t / maxf(0.01, s.delay)) \
				* clampf((s.life + s.delay - s.t) / 0.5, 0.05, 1.0)
		"stream", "homing", "shot":                # point along the way it's flying
			if s.has("rel"):                       # a BURST CARBINE round: hidden until it leaves the gun
				n.visible = s.t >= s.delay
			if s.vel.length() > 0.01:
				n.look_at(s.pos + s.vel, Vector3.UP if absf(s.vel.normalized().y) < 0.99 else Vector3.FORWARD)
			n.scale = Vector3.ONE * clampf(age / 0.06, 0.3, 1.0)
			if n.has_node("Line"):                 # REEL-IN's line: from the thrower's wrist to the glob
				var line: MeshInstance3D = n.get_node("Line")
				var from: Vector3 = s.owner.pos + Vector3(0, Tune.EYE - 0.25, 0)
				var d: Vector3 = s.pos - from
				line.visible = d.length() > 0.1
				if line.visible:
					line.global_transform = Transform3D(Basis.looking_at(d.normalized(),
						Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD) * Basis(Vector3.RIGHT, PI / 2) \
						* Basis.from_scale(Vector3(1, d.length(), 1)), from + d * 0.5)
		"orb":                                     # crackle: jittery size, fades in its last half-second
			n.scale = Vector3.ONE * (0.9 + randf() * 0.25) * clampf((s.life - age) / 0.5, 0.2, 1.0) \
				* clampf(age / 0.25, 0.15, 1.0)            # grows in as it forms
		"wave":                                    # grows as it leaves your hand, flattened into a sheet of flame
			var g := clampf(age / 0.12, 0.25, 1.0)
			n.scale = Vector3(g, g * 0.55, g) * (1.0 + sin(s.t * 40.0) * 0.08)
		_:                                         # grows as it leaves your hand, with a little flicker
			n.scale = Vector3.ONE * clampf(age / 0.08, 0.3, 1.0) * (1.0 + sin(s.t * 40.0) * 0.08)
