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
const MAX_FX := 120                # cap for transient spell trail & impact burst nodes

var platforms: Array = []
var live: Array = []                # active spells
var blocks: Array = []              # CUBE GUY's placed blocks (each also has a solid Phys.Plat in `platforms`)
var _mesh_cache := {}
var _fx: Array = []                 # transient trails & impact bursts


func clear() -> void:
	for s in live:
		if s.get("holding", false) and s.target:
			s.target.held_t = 0.0
		if s.node:
			s.node.queue_free()
	live.clear()
	for k in range(blocks.size() - 1, -1, -1):
		_remove_block(k)
	_clear_fx()


func _exit_tree() -> void:
	_clear_fx()


func _clear_fx() -> void:
	for f: Dictionary in _fx:
		var n: Node = f.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_fx.clear()


func _process(dt: float) -> void:
	if _fx.is_empty():
		return
	var step := minf(dt, 0.05)
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f.age += step
		var node: Node3D = f.node
		if not is_instance_valid(node) or f.age >= f.life:
			if is_instance_valid(node):
				node.queue_free()
			_fx.remove_at(i)
			continue
		var t := clampf(f.age / f.life, 0.0, 1.0)
		var kind: String = f.kind
		match kind:
			"ring":
				var ease_t := 1.0 - pow(1.0 - t, 3.0)
				var sc: float = lerpf(f.s0, f.s1, ease_t)
				var th: float = lerpf(f.th0, f.th1, t)
				node.scale = Vector3(sc, th, sc)
				if f.spin != 0.0:
					node.rotate_object_local(Vector3.UP, f.spin * step)
				var mat: StandardMaterial3D = f.mat
				if mat:
					mat.albedo_color.a = pow(1.0 - t, 1.6) * f.alpha
			"spark":
				var vel: Vector3 = f.vel
				vel.y += f.grav * step
				vel *= maxf(0.0, 1.0 - f.drag * step)
				f.vel = vel
				node.position += vel * step
				if vel.length_squared() > 0.002:
					node.basis = _basis_along(vel)
				var ease_out := 1.0 - t * t
				node.scale = Vector3(f.rad * maxf(0.06, ease_out), f.rad * maxf(0.06, ease_out), maxf(0.05, lerpf(f.len0, f.len1, t)))
				var mat: StandardMaterial3D = f.mat
				if mat:
					mat.albedo_color.a = ease_out * f.alpha
			"puff":
				var vel: Vector3 = f.vel
				vel.y += f.grav * step
				vel *= maxf(0.0, 1.0 - f.drag * step)
				f.vel = vel
				node.position += vel * step
				var sc: float = lerpf(f.s0, f.s1, 1.0 - pow(1.0 - t, 2.0))
				node.scale = Vector3.ONE * maxf(0.02, sc)
				if f.spin != 0.0:
					node.rotate_y(f.spin * step)
					node.rotate_x(f.spin * 0.6 * step)
				var mat: StandardMaterial3D = f.mat
				if mat:
					mat.albedo_color.a = pow(1.0 - t, 1.5) * f.alpha
			"light":
				var l := node as OmniLight3D
				if l:
					l.light_energy = f.energy * pow(1.0 - t, 2.2)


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
	if is_inside_tree() and spec.shape == "burst":
		_spawn_burst_cast_fx(s)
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
					_spawn_bounce_fx(s)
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
			_spawn_end_fx(s, s.get("spent", false))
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
			_spawn_grab_fx(tgt.pos + Vector3(0, 1.0, 0), true)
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
		_spawn_grab_fx(s.pos, false)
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
			_spawn_grab_fx(tgt.pos + Vector3(0, 1.0, 0), true)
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


# ---------- looks & procedural spell FX ----------

func _ensure_mesh_cache() -> void:
	if not _mesh_cache.is_empty():
		return
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 7
	_mesh_cache.sphere = sp

	var sp_lo := SphereMesh.new()
	sp_lo.radius = 1.0
	sp_lo.height = 2.0
	sp_lo.radial_segments = 8
	sp_lo.rings = 5
	_mesh_cache.sphere_lo = sp_lo

	var ring := TorusMesh.new()
	ring.inner_radius = 0.84
	ring.outer_radius = 1.0
	ring.rings = 22
	ring.ring_segments = 6
	_mesh_cache.ring = ring

	var ring_thin := TorusMesh.new()
	ring_thin.inner_radius = 0.91
	ring_thin.outer_radius = 1.0
	ring_thin.rings = 24
	ring_thin.ring_segments = 6
	_mesh_cache.ring_thin = ring_thin

	var spark := BoxMesh.new()
	spark.size = Vector3(1.0, 1.0, 1.0)
	_mesh_cache.spark = spark

	var diamond := SphereMesh.new()
	diamond.radius = 1.0
	diamond.height = 2.6
	diamond.radial_segments = 4
	diamond.rings = 2
	_mesh_cache.diamond = diamond

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	_mesh_cache.cone = cone

	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.0
	crystal.bottom_radius = 1.0
	crystal.height = 1.0
	crystal.radial_segments = 5
	crystal.rings = 1
	_mesh_cache.crystal = crystal

	_mesh_cache.bolt_ring = _build_jagged_ring_mesh(24, 1.0, 0.22, 0.075, 11)
	_mesh_cache.bolt_ring2 = _build_jagged_ring_mesh(20, 1.0, 0.26, 0.06, 37)


func _build_jagged_ring_mesh(segs: int, radius: float, jag: float, width: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pts: Array[Vector3] = []
	for i in segs:
		var a := float(i) / float(segs) * TAU
		var r := radius + rng.randf_range(-jag, jag)
		var y := rng.randf_range(-jag * 0.85, jag * 0.85)
		pts.append(Vector3(cos(a) * r, y, sin(a) * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[(i + 1) % segs]
		var seg := (p1 - p0).normalized()
		var n1 := Vector3.UP.cross(seg)
		if n1.length_squared() < 0.01:
			n1 = Vector3.RIGHT.cross(seg)
		n1 = n1.normalized() * width
		var n2 := seg.cross(n1).normalized() * width
		# Two crossed ribbons per lightning segment so it reads thick & bright from every viewing angle
		for off: Vector3 in [n1, n2]:
			st.add_vertex(p0 - off); st.add_vertex(p1 - off); st.add_vertex(p1 + off)
			st.add_vertex(p0 - off); st.add_vertex(p1 + off); st.add_vertex(p0 + off)
	return st.commit()


func _glow_mat(c: String, alpha := 0.9, additive := true, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, alpha)
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # fire and mana add light, so they glow instead of tinting
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


func _glow_mat_col(c: Color, alpha := 0.9, additive := true, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.scale = scl
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _light(col: String, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(col)
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	return l


func _make_visual(s: Dictionary) -> Node3D:
	if not is_inside_tree():
		return null                              # headless tests: no visuals
	_ensure_mesh_cache()
	var root := Node3D.new()
	add_child(root)
	var color: String = s.spec.get("color", "#ffffff")
	match s.shape:
		"stream":                                   # WATER STREAM: dynamic frothy aqua hydro-jet + foam rings
			var jet_cm := CapsuleMesh.new()
			jet_cm.radius = s.r * 0.48
			jet_cm.height = 1.85
			jet_cm.radial_segments = 10
			jet_cm.rings = 4
			var jet := _mi(jet_cm, _glow_mat(color, 0.72), Vector3(0, 0, 0.15), Vector3.ONE, Vector3(-PI / 2, 0, 0))
			root.add_child(jet)
			var inner_cm := CapsuleMesh.new()
			inner_cm.radius = s.r * 0.24
			inner_cm.height = 1.55
			inner_cm.radial_segments = 8
			inner_cm.rings = 4
			root.add_child(_mi(inner_cm, _glow_mat("#e8fcff", 0.9), Vector3(0, 0, 0.05), Vector3.ONE, Vector3(-PI / 2, 0, 0)))
			# Frothy nose highlight
			root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.92), Vector3(0, 0, -0.72), Vector3(s.r * 0.36, s.r * 0.36, s.r * 0.45)))
			# Scrolling frothy foam rings
			var rings_node := Node3D.new()
			rings_node.name = "FoamRings"
			root.add_child(rings_node)
			for k in 3:
				var fr := _mi(_mesh_cache.ring, _glow_mat("#d8f8ff" if k != 1 else "#7ce6ff", 0.78),
					Vector3(0, 0, -0.5 + k * 0.55), Vector3(s.r * 0.65, 0.14, s.r * 0.65), Vector3(PI / 2, 0, 0))
				fr.name = "R%d" % k
				rings_node.add_child(fr)
			# Orbiting frothy water droplets
			var drops := Node3D.new()
			drops.name = "Drops"
			root.add_child(drops)
			for k in 4:
				var a := k * TAU / 4.0
				drops.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#e6fbff", 0.85),
					Vector3(cos(a) * s.r * 0.58, sin(a) * s.r * 0.58, -0.25 + k * 0.32), Vector3.ONE * (s.r * 0.18)))
			root.add_child(_light("#5cc8ff", 2.2, 5.5))

		"orb":                                      # THUNDER BALL: crackling plasma core + 3 rotating jagged lightning rings
			root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (s.r * 0.42)))
			root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#7ee2ff", 0.65), Vector3.ZERO, Vector3.ONE * (s.r * 0.68)))
			var outer := _mi(_mesh_cache.sphere, _glow_mat("#4da6ff", 0.28), Vector3.ZERO, Vector3.ONE * (s.r * 0.98))
			outer.name = "Outer"
			root.add_child(outer)
			var arcs := Node3D.new()
			arcs.name = "Arcs"
			root.add_child(arcs)
			var arc_specs := [
				[_mesh_cache.bolt_ring, "#fff57a", 0.94, s.r * 0.95, Vector3(0.3, 0.0, 0.2)],
				[_mesh_cache.bolt_ring2, "#7ceeff", 0.90, s.r * 1.08, Vector3(1.4, 0.6, -0.4)],
				[_mesh_cache.bolt_ring, "#ffffff", 0.85, s.r * 0.82, Vector3(-0.9, 0.3, 1.1)],
			]
			for k in 3:
				var spc: Array = arc_specs[k]
				var arc := _mi(spc[0], _glow_mat(spc[1], spc[2], true, true), Vector3.ZERO, Vector3.ONE * float(spc[3]), spc[4])
				arc.name = "A%d" % k
				arcs.add_child(arc)
			var l := _light("#7cd4ff", 3.0, 7.0)
			l.name = "Light"
			root.add_child(l)

		"homing":                                   # MAGIC MISSILE: sleek glowing crystalline dart + rotating star-fin
			# Glowing crystalline nose dart pointing toward -Z
			root.add_child(_mi(_mesh_cache.crystal, _glow_mat("#ffffff", 0.98), Vector3(0, 0, -0.22),
				Vector3(s.r * 0.32, 0.72, s.r * 0.32), Vector3(-PI / 2, 0, 0)))
			root.add_child(_mi(_mesh_cache.crystal, _glow_mat(color, 0.72), Vector3(0, 0, -0.18),
				Vector3(s.r * 0.52, 0.88, s.r * 0.52), Vector3(-PI / 2, 0, 0)))
			# Luminous wake cone pointing toward +Z
			root.add_child(_mi(_mesh_cache.cone, _glow_mat("#b566ff", 0.65), Vector3(0, 0, 0.52),
				Vector3(s.r * 0.44, 0.92, s.r * 0.44), Vector3(PI / 2, 0, 0)))
			# Rotating arcane star-fin + stabilizer ring
			var fins := Node3D.new()
			fins.name = "StarFin"
			fins.position = Vector3(0, 0, 0.22)
			root.add_child(fins)
			fins.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#7ceeff", 0.88), Vector3.ZERO,
				Vector3(s.r * 0.85, 0.14, s.r * 0.85), Vector3(PI / 2, 0, 0)))
			for k in 4:
				var a := k * PI * 0.5
				var fin := _mi(_mesh_cache.spark, _glow_mat("#ff99ff" if k % 2 == 0 else "#7ceeff", 0.9),
					Vector3(cos(a) * s.r * 0.52, sin(a) * s.r * 0.52, 0.08),
					Vector3(s.r * 0.72, 0.055, 0.34), Vector3(0, 0, a))
				fins.add_child(fin)
			root.add_child(_light("#e27bff", 2.4, 5.5))

		"grab":                                     # GRASPING HAND: arcane summoning rune circle + articulated 5-fingered spectral giant hand
			_build_grab_visual(root, s, color)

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

		"ball":                                     # FIREBALL vs MANA SHOT
			var is_mana: bool = s.spec.get("aim", "") == "down"
			if is_mana:
				# MANA SHOT: glowing violet-cyan plasma lance + spinning arcane ring
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#e8f9ff", 0.98), Vector3.ZERO, Vector3.ONE * (s.r * 0.48)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat(color, 0.65), Vector3.ZERO, Vector3.ONE * (s.r * 0.88)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#9a8cff", 0.62), Vector3(0, 0.55, 0),
					Vector3(s.r * 0.58, 1.15, s.r * 0.58)))
				var ring := _mi(_mesh_cache.ring, _glow_mat("#6beeff", 0.88), Vector3(0, 0.12, 0),
					Vector3(s.r * 1.15, 0.16, s.r * 1.15))
				ring.name = "SpinRing"
				root.add_child(ring)
				root.add_child(_light("#7a6cff", 2.4, 5.2))
			else:
				# FIREBALL: molten core + layered flame halo + licking flame tongues + light
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#fff8dc", 0.98), Vector3.ZERO, Vector3.ONE * (s.r * 0.48)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ff8c24", 0.76), Vector3.ZERO, Vector3.ONE * (s.r * 0.78)))
				var halo := _mi(_mesh_cache.sphere, _glow_mat("#ff3b00", 0.42), Vector3.ZERO, Vector3.ONE * (s.r * 1.12))
				halo.name = "Halo"
				root.add_child(halo)
				var flames := Node3D.new()
				flames.name = "Flames"
				root.add_child(flames)
				for k in 3:
					var a := k * TAU / 3.0
					var tongue := _mi(_mesh_cache.cone, _glow_mat(["#ff5a12", "#ff9a2e", "#ffe078"][k], 0.72),
						Vector3(cos(a) * s.r * 0.34, sin(a) * s.r * 0.34, 0.42),
						Vector3(s.r * 0.38, 0.85 + k * 0.12, s.r * 0.38), Vector3(PI / 2, 0, 0))
					tongue.name = "T%d" % k
					flames.add_child(tongue)
				var fl := _light("#ff7a1a", 2.6, 5.8)
				fl.name = "Light"
				root.add_child(fl)

		"burst":                                    # ARCANE POP / MANA BURST / BLAST-OFF: plasma sphere + concentric expanding rings
			var fiery := color == "#ffb35a"
			var accent := "#ff6b1a" if fiery else "#66ecff"
			root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (s.r * 0.42)))
			root.add_child(_mi(_mesh_cache.sphere, _glow_mat(color, 0.68), Vector3.ZERO, Vector3.ONE * (s.r * 0.78)))
			root.add_child(_mi(_mesh_cache.sphere, _glow_mat(accent, 0.32), Vector3.ZERO, Vector3.ONE * (s.r * 1.04)))
			var r1 := _mi(_mesh_cache.ring, _glow_mat(accent, 0.9), Vector3.ZERO, Vector3(s.r * 1.15, 0.18, s.r * 1.15))
			r1.name = "Ring1"
			root.add_child(r1)
			var r2 := _mi(_mesh_cache.ring, _glow_mat(color, 0.82), Vector3.ZERO, Vector3(s.r * 0.92, 0.16, s.r * 0.92), Vector3(PI * 0.42, 0.3, 0.2))
			r2.name = "Ring2"
			root.add_child(r2)
			root.add_child(_light(color, 3.2, 6.8))

		"wave":                                     # RIPPLING FIRE: sculpted jagged flame pillars with yellow cores & orange tips
			var pillars := Node3D.new()
			pillars.name = "Pillars"
			root.add_child(pillars)
			for k in 5:
				var u := float(k - 2) / 2.0        # -1.0 .. +1.0 across the crescent width
				var h_fac := 1.0 - absf(u) * 0.38
				var p_node := Node3D.new()
				p_node.name = "P%d" % k
				p_node.position = Vector3(u * s.r * 0.78, 0.0, absf(u) * 0.34)
				p_node.rotation = Vector3(0.24, 0, -u * 0.18)
				pillars.add_child(p_node)
				var outer_h: float = s.r * 1.65 * h_fac
				var inner_h: float = outer_h * 0.68
				# Outer deep orange-red flame spire
				p_node.add_child(_mi(_mesh_cache.crystal, _glow_mat("#ff5210" if k % 2 == 0 else "#ff8424", 0.78),
					Vector3(0, outer_h * 0.32, 0), Vector3(s.r * 0.34 * h_fac, outer_h, s.r * 0.34 * h_fac)))
				# Bright incandescent yellow core
				p_node.add_child(_mi(_mesh_cache.crystal, _glow_mat("#fff2a6", 0.92),
					Vector3(0, inner_h * 0.25, 0), Vector3(s.r * 0.18 * h_fac, inner_h, s.r * 0.18 * h_fac)))
			# Glowing ember bed beneath the flame wave
			root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ff5a14", 0.45), Vector3(0, 0.0, 0.1), Vector3(s.r * 1.05, s.r * 0.28, s.r * 0.65)))
			var wl := _light("#ff7e24", 2.8, 6.2)
			wl.name = "Light"
			root.add_child(wl)
			root.rotation.y = s.yaw

		"icicles":                                  # ICICLES: multi-shard jagged translucent crystalline frost clusters + ground rune
			var frost_mark := Node3D.new()
			frost_mark.name = "FrostMark"
			frost_mark.position = Vector3(0, 0.03, 0)
			root.add_child(frost_mark)
			frost_mark.add_child(_mi(_mesh_cache.ring, _glow_mat("#8beeff", 0.85), Vector3.ZERO, Vector3(s.r * 0.95, 0.08, s.r * 0.95)))
			frost_mark.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#66d9ff", 0.32), Vector3.ZERO, Vector3(s.r * 0.88, 0.03, s.r * 0.88)))

			var spikes := Node3D.new()
			spikes.name = "Spikes"
			root.add_child(spikes)
			var crystal_mat := _glow_mat("#c8f1ff", 0.86, false)
			var core_mat := _glow_mat("#6ee8ff", 0.88, true)
			var tip_mat := _glow_mat("#eefaff", 0.92, false)
			# Central tall crystalline spear with luminous inner frost core
			var ch: float = s.spec.height * 1.06
			spikes.add_child(_mi(_mesh_cache.crystal, crystal_mat, Vector3(0, ch * 0.5, 0), Vector3(0.28, ch, 0.28)))
			spikes.add_child(_mi(_mesh_cache.crystal, core_mat, Vector3(0, ch * 0.44, 0), Vector3(0.14, ch * 0.82, 0.14)))
			# 6 primary angled jagged crystal shards + 6 smaller needle shards
			for k in 6:
				var a := k * TAU / 6.0
				var h1: float = s.spec.height * (0.76 + 0.22 * float(k % 3) / 2.0)
				var pos1: Vector3 = Vector3(cos(a), 0, sin(a)) * (float(s.r) * 0.56)
				var rot1 := Vector3(sin(a) * 0.28, a, -cos(a) * 0.28)
				spikes.add_child(_mi(_mesh_cache.crystal, crystal_mat, pos1 + Vector3(0, h1 * 0.48, 0), Vector3(0.20, h1, 0.20), rot1))
				spikes.add_child(_mi(_mesh_cache.crystal, core_mat, pos1 + Vector3(0, h1 * 0.40, 0), Vector3(0.095, h1 * 0.72, 0.095), rot1))
				# Secondary outer razor crystal
				var a2 := a + TAU / 12.0
				var h2: float = s.spec.height * (0.42 + 0.18 * float((k + 1) % 2))
				var pos2: Vector3 = Vector3(cos(a2), 0, sin(a2)) * (float(s.r) * 0.78)
				var rot2 := Vector3(sin(a2) * 0.52, a2, -cos(a2) * 0.52)
				spikes.add_child(_mi(_mesh_cache.crystal, tip_mat, pos2 + Vector3(0, h2 * 0.42, 0), Vector3(0.13, h2, 0.13), rot2))
			root.add_child(_light("#7ce8ff", 2.5, 5.8))

	root.position = s.pos
	return root


func _build_grab_visual(root: Node3D, s: Dictionary, color: String) -> void:
	# 1. Intricate glowing summoning rune circle on the floor
	var mark := Node3D.new()
	mark.name = "Mark"
	mark.position = Vector3(0, 0.04, 0)
	root.add_child(mark)
	var mr: float = s.r + 0.34
	var outer_ring := _mi(_mesh_cache.ring_thin, _glow_mat("#d48aff", 0.92), Vector3.ZERO, Vector3(mr, 0.14, mr))
	outer_ring.name = "OuterRing"
	mark.add_child(outer_ring)
	var inner_ring := _mi(_mesh_cache.ring_thin, _glow_mat("#78ecff", 0.85), Vector3(0, 0.02, 0), Vector3(mr * 0.68, 0.12, mr * 0.68))
	inner_ring.name = "InnerRing"
	mark.add_child(inner_ring)
	var runes := Node3D.new()
	runes.name = "Runes"
	mark.add_child(runes)
	for k in 4:
		var bar := _mi(_mesh_cache.spark, _glow_mat("#c678ff", 0.72), Vector3(0, 0.01, 0),
			Vector3(mr * 1.88, 0.025, 0.075), Vector3(0, k * PI * 0.25, 0))
		runes.add_child(bar)
	mark.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#5a1f99", 0.45, false), Vector3(0, -0.01, 0), Vector3(mr * 0.92, 0.02, mr * 0.92)))
	var ml := _light(color, 2.4, 5.2)
	ml.position = Vector3(0, 0.35, 0)
	ml.name = "MarkLight"
	mark.add_child(ml)

	# 2. Ghostly articulated shadow-violet arm rising from the rune circle
	var arm := Node3D.new()
	arm.name = "Arm"
	root.add_child(arm)
	var arm_core_mesh := CylinderMesh.new()
	arm_core_mesh.top_radius = 0.20
	arm_core_mesh.bottom_radius = 0.30
	arm_core_mesh.height = 1.0
	arm_core_mesh.radial_segments = 10
	arm.add_child(_mi(arm_core_mesh, _glow_mat("#240b44", 0.78, false)))
	var arm_aura_mesh := CylinderMesh.new()
	arm_aura_mesh.top_radius = 0.28
	arm_aura_mesh.bottom_radius = 0.40
	arm_aura_mesh.height = 1.0
	arm_aura_mesh.radial_segments = 10
	arm.add_child(_mi(arm_aura_mesh, _glow_mat(color, 0.38, true)))
	arm.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#e07bff", 0.78), Vector3(0, 0.22, 0), Vector3(0.36, 0.10, 0.36)))
	arm.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#7ceeff", 0.72), Vector3(0, -0.20, 0), Vector3(0.42, 0.10, 0.42)))

	# 3. Articulated 5-fingered spectral shadow-violet giant hand with glowing knuckles & palm sigil
	var hand := Node3D.new()
	hand.name = "Hand"
	root.add_child(hand)
	var dark_mat := _glow_mat("#260c4a", 0.84, false)
	var aura_mat := _glow_mat(color, 0.56, true)
	var knuckle_mat := _glow_mat("#f0a8ff", 0.96, true)
	var claw_mat := _glow_mat("#7eeeff", 0.86, true)

	# Sculpted palm (dark core + glowing outer aura + radiant palm sigil orb)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.76, 0.17, 0.66)
	hand.add_child(_mi(pm, dark_mat))
	var pm_aura := BoxMesh.new()
	pm_aura.size = Vector3(0.84, 0.23, 0.74)
	hand.add_child(_mi(pm_aura, aura_mat))
	hand.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ff99ff", 0.94), Vector3(0, 0.08, -0.02), Vector3(0.16, 0.08, 0.16)))
	hand.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#7ceeff", 0.85), Vector3(0, 0.10, -0.02), Vector3(0.24, 0.08, 0.24)))

	# 4 articulated fingers (each with proximal + distal phalanx, glowing knuckles, tapered claws)
	var f_lengths := [0.28, 0.33, 0.31, 0.25]
	for k in 4:
		var flen: float = f_lengths[k]
		var hinge := Node3D.new()
		hinge.name = "F%d" % k
		hinge.position = Vector3(-0.27 + k * 0.18, 0, -0.33)
		hand.add_child(hinge)
		# Glowing base knuckle gem
		hinge.add_child(_mi(_mesh_cache.sphere_lo, knuckle_mat, Vector3.ZERO, Vector3.ONE * 0.085))
		# Proximal segment
		var f1m := BoxMesh.new()
		f1m.size = Vector3(0.125, 0.125, flen)
		hinge.add_child(_mi(f1m, dark_mat, Vector3(0, 0, -flen * 0.5)))
		var f1a := BoxMesh.new()
		f1a.size = Vector3(0.16, 0.16, flen * 1.04)
		hinge.add_child(_mi(f1a, aura_mat, Vector3(0, 0, -flen * 0.5)))
		# Distal joint + tapered claw tip
		var distal := Node3D.new()
		distal.name = "D%d" % k
		distal.position = Vector3(0, 0, -flen)
		hinge.add_child(distal)
		distal.add_child(_mi(_mesh_cache.sphere_lo, knuckle_mat, Vector3.ZERO, Vector3.ONE * 0.068))
		var dlen := flen * 0.85
		distal.add_child(_mi(_mesh_cache.cone, dark_mat, Vector3(0, 0, -dlen * 0.5),
			Vector3(0.068, dlen, 0.068), Vector3(-PI / 2, 0, 0)))
		distal.add_child(_mi(_mesh_cache.cone, claw_mat, Vector3(0, 0, -dlen * 0.54),
			Vector3(0.082, dlen * 1.12, 0.082), Vector3(-PI / 2, 0, 0)))

	# Articulated opposable thumb (F4 + D4)
	var th := Node3D.new()
	th.name = "F4"
	th.position = Vector3(0.39, 0, 0.06)
	th.rotation.y = -0.92
	hand.add_child(th)
	th.add_child(_mi(_mesh_cache.sphere_lo, knuckle_mat, Vector3.ZERO, Vector3.ONE * 0.09))
	var t1m := BoxMesh.new()
	t1m.size = Vector3(0.135, 0.135, 0.25)
	th.add_child(_mi(t1m, dark_mat, Vector3(0, 0, -0.125)))
	var t1a := BoxMesh.new()
	t1a.size = Vector3(0.17, 0.17, 0.27)
	th.add_child(_mi(t1a, aura_mat, Vector3(0, 0, -0.125)))
	var th_dist := Node3D.new()
	th_dist.name = "D4"
	th_dist.position = Vector3(0, 0, -0.25)
	th.add_child(th_dist)
	th_dist.add_child(_mi(_mesh_cache.sphere_lo, knuckle_mat, Vector3.ZERO, Vector3.ONE * 0.072))
	th_dist.add_child(_mi(_mesh_cache.cone, claw_mat, Vector3(0, 0, -0.13),
		Vector3(0.08, 0.26, 0.08), Vector3(-PI / 2, 0, 0)))

	hand.rotation = Vector3(-PI / 2, s.yaw, 0)     # palm faces you, fingers up
	hand.add_child(_light("#c97aff", 2.2, 5.2))

	# 4. Binding energy rings wrapping the target while HELD
	var bind := Node3D.new()
	bind.name = "BindRings"
	bind.visible = false
	root.add_child(bind)
	var b1 := _mi(_mesh_cache.ring_thin, _glow_mat("#e580ff", 0.92), Vector3.ZERO, Vector3(0.92, 0.16, 0.92), Vector3(0.28, 0, 0.12))
	b1.name = "B1"
	bind.add_child(b1)
	var b2 := _mi(_mesh_cache.ring_thin, _glow_mat("#78ecff", 0.86), Vector3.ZERO, Vector3(0.84, 0.14, 0.84), Vector3(-0.34, 0.4, -0.22))
	b2.name = "B2"
	bind.add_child(b2)


func _update_visual(s: Dictionary) -> void:
	var n: Node3D = s.node
	if n == null:
		return
	n.position = s.pos
	var age: float = s.t - s.delay
	match s.shape:
		"icicles":                                 # frost mark glows immediately; spikes snap up fast, then sink
			var frost_mark: Node3D = n.get_node_or_null("FrostMark")
			var spikes: Node3D = n.get_node_or_null("Spikes")
			if frost_mark:
				frost_mark.rotation.y = s.t * 4.0
				var mp := clampf(s.t / maxf(0.01, s.delay), 0.35, 1.0) if age < 0.0 else clampf((s.life - age) / 0.12, 0.0, 1.0)
				frost_mark.scale = Vector3.ONE * mp
			var rise := clampf(age / 0.055, 0.0, 1.0) if age >= 0.0 else 0.0
			var fade := clampf((s.life - age) / 0.1, 0.0, 1.0)
			if spikes:
				spikes.visible = rise > 0.0
				spikes.scale = Vector3(1.0, maxf(0.01, rise * fade), 1.0)
			if age >= 0.0 and not s.get("_ice_burst", false):
				s._ice_burst = true
				_spawn_icicle_erupt_fx(s.pos, s.r, s.spec.height)

		"burst":
			var k := clampf(age / s.life, 0.0, 1.0)
			var ease_k := 1.0 - pow(1.0 - k, 2.2)
			n.scale = Vector3.ONE * (0.42 + ease_k * 0.92)
			var r1: Node3D = n.get_node_or_null("Ring1")
			var r2: Node3D = n.get_node_or_null("Ring2")
			if r1:
				r1.rotation.y = s.t * 12.0
				r1.scale = Vector3(s.r * (0.9 + ease_k * 0.7), 0.18 * (1.0 - k * 0.7), s.r * (0.9 + ease_k * 0.7))
			if r2:
				r2.rotation.z = -s.t * 14.0
				r2.scale = Vector3(s.r * (0.75 + ease_k * 0.65), 0.16 * (1.0 - k * 0.7), s.r * (0.75 + ease_k * 0.65))

		"grab":                                    # summoning rune mark -> erupting giant spectral hand -> binding hold
			n.position = s.base                    # everything is drawn relative to the floor mark
			var hand: Node3D = n.get_node("Hand")
			var arm: Node3D = n.get_node("Arm")
			var mark: Node3D = n.get_node("Mark")
			var bind: Node3D = n.get_node("BindRings")
			var up_to: float = clampf((s.target.pos.y if s.target else s.base.y) + 1.0 - s.base.y, 1.0, s.spec.reach)
			if s.get("holding", false):
				up_to = s.target.pos.y + 1.0 - s.base.y
			var rise := clampf(age / s.spec.rise, 0.0, 1.0) if age >= 0.0 else 0.0
			var h := up_to * rise
			mark.visible = age < s.spec.rise + 0.08 or s.get("holding", false)
			var charge := clampf(s.t / s.delay, 0.0, 1.0) if s.delay > 0.0 else 1.0
			mark.scale = Vector3.ONE * (0.62 + 0.38 * charge + sin(s.t * 28.0) * 0.04)
			var outer_ring: Node3D = mark.get_node_or_null("OuterRing")
			var inner_ring: Node3D = mark.get_node_or_null("InnerRing")
			var runes: Node3D = mark.get_node_or_null("Runes")
			var spin_spd := 2.8 + charge * 7.5
			if outer_ring:
				outer_ring.rotation.y = s.t * spin_spd
			if inner_ring:
				inner_ring.rotation.y = -s.t * spin_spd * 1.4
			if runes:
				runes.rotation.y = s.t * (spin_spd * 0.65)
			arm.visible = rise > 0.0
			arm.scale = Vector3(1.0, maxf(0.01, h), 1.0)
			arm.position.y = h / 2.0
			arm.rotation.y = s.t * 2.5
			hand.visible = rise > 0.0
			hand.position = Vector3(0, h - 0.35, 0)   # wraps around their middle
			hand.scale = Vector3.ONE * 1.7             # bigger than they are, so it visibly grips them
			var curl := -0.18                          # slightly splayed open while rising
			if s.get("holding", false):
				curl = 1.05 + sin(s.t * 14.0) * 0.06   # clenched tightly around them
			elif age >= s.spec.rise:
				curl = lerpf(-0.12, 1.32, clampf((age - s.spec.rise) / s.life, 0.0, 1.0))
			for k in 5:
				var f: Node3D = hand.get_node("F%d" % k)
				var d: Node3D = f.get_node_or_null("D%d" % k)
				if k < 4:
					f.rotation.x = curl
					if d:
						d.rotation.x = clampf(curl * 0.85, 0.0, 1.15)
				else:
					f.rotation.z = maxf(0.0, curl) * 0.62
					if d:
						d.rotation.x = maxf(0.0, curl) * 0.72
			var is_held: bool = s.get("holding", false)
			bind.visible = is_held
			if is_held:
				bind.position = Vector3(0, h - 0.05, 0)
				var b1: Node3D = bind.get_node_or_null("B1")
				var b2: Node3D = bind.get_node_or_null("B2")
				if b1:
					b1.rotation.y = s.t * 7.0
				if b2:
					b2.rotation.y = -s.t * 8.5
				if s.t >= s.get("_vfx_next", 0.0):
					s._vfx_next = s.t + 0.07
					_spawn_puff_fx(s.pos + Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5)),
						Vector3(0, randf_range(1.2, 2.6), 0), 0.32, 0.07, 0.01, Color("#d48aff"), 0.82, true, 0.0, 1.5, 5.0)
			elif age >= 0.0 and not s.get("_grab_erupt_fx", false):
				s._grab_erupt_fx = true
				_spawn_ring_fx(s.base + Vector3(0, 0.08, 0), Basis.IDENTITY, 0.35, 1.85, 0.18, 0.03, 0.28, Color("#c96bff"), 0.9, 6.0)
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
		"shot":                                   # Bender / Spider-Guy / Captain rounds: point along the way it's flying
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

		"stream":                                   # WATER STREAM: scrolling foam rings + hydro splashes
			if s.vel.length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			n.scale = Vector3.ONE * clampf(age / 0.05, 0.35, 1.0)
			var rings_node: Node3D = n.get_node_or_null("FoamRings")
			if rings_node:
				for k in 3:
					var fr: Node3D = rings_node.get_node_or_null("R%d" % k)
					if fr:
						var phase := fmod(s.t * 9.0 + float(k) / 3.0, 1.0)
						fr.position.z = lerpf(-0.72, 0.88, phase)
						var sc: float = float(s.r) * (0.48 + sin(phase * PI) * 0.38)
						fr.scale = Vector3(sc, 0.14, sc)
			var drops: Node3D = n.get_node_or_null("Drops")
			if drops:
				drops.rotation.z = s.t * 14.0
			if age >= 0.0 and s.t >= s.get("_vfx_next", 0.0):
				s._vfx_next = s.t + 0.022
				_spawn_trail_stream(s)

		"homing":                                   # MAGIC MISSILE: spinning star-fin + curving arcane wisps
			if s.vel.length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			n.scale = Vector3.ONE * clampf(age / 0.06, 0.32, 1.0)
			var fins: Node3D = n.get_node_or_null("StarFin")
			if fins:
				fins.rotation.z = s.t * 16.0
			if age >= 0.0 and s.t >= s.get("_vfx_next", 0.0):
				s._vfx_next = s.t + 0.026
				_spawn_trail_homing(s)

		"orb":                                      # THUNDER BALL: rotating crackling lightning rings + electric arcs
			var sc := (0.94 + sin(s.t * 48.0) * 0.08 + randf() * 0.08) * clampf((s.life - age) / 0.5, 0.2, 1.0) \
				* clampf(age / 0.22, 0.18, 1.0)
			n.scale = Vector3.ONE * sc
			var arcs: Node3D = n.get_node_or_null("Arcs")
			if arcs:
				var a0: Node3D = arcs.get_node_or_null("A0")
				var a1: Node3D = arcs.get_node_or_null("A1")
				var a2: Node3D = arcs.get_node_or_null("A2")
				var snap := floorf(s.t * 24.0) * 0.65
				if a0:
					a0.rotation = Vector3(0.3 + snap * 0.4, s.t * 9.5, 0.2 + snap * 0.2)
				if a1:
					a1.rotation = Vector3(1.4 - s.t * 8.0, 0.6 + snap * 0.7, -0.4 + s.t * 5.0)
				if a2:
					a2.rotation = Vector3(-0.9 + s.t * 7.2, 0.3 - snap * 0.5, 1.1 + s.t * 11.0)
			var l: OmniLight3D = n.get_node_or_null("Light")
			if l:
				l.light_energy = 2.4 + randf() * 1.4
			if age >= 0.0 and s.t >= s.get("_vfx_next", 0.0):
				s._vfx_next = s.t + 0.055
				_spawn_trail_orb(s)

		"wave":                                     # RIPPLING FIRE: dancing jagged flame pillars + rising embers
			var g := clampf(age / 0.11, 0.28, 1.0)
			n.scale = Vector3(g, g * 0.72, g) * (1.0 + sin(s.t * 36.0) * 0.07)
			var pillars: Node3D = n.get_node_or_null("Pillars")
			if pillars:
				for k in 5:
					var p_node: Node3D = pillars.get_node_or_null("P%d" % k)
					if p_node:
						var flick := 0.82 + 0.34 * sin(s.t * 34.0 + k * 1.7)
						p_node.scale = Vector3(1.0, flick, 1.0)
			if age >= 0.0 and s.t >= s.get("_vfx_next", 0.0):
				s._vfx_next = s.t + 0.028
				_spawn_trail_wave(s)

		_:                                          # FIREBALL & MANA SHOT
			var is_mana: bool = s.spec.get("aim", "") == "down"
			if not is_mana and s.vel.length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			n.scale = Vector3.ONE * clampf(age / 0.07, 0.32, 1.0) * (1.0 + sin(s.t * 42.0) * 0.09)
			if is_mana:
				var ring: Node3D = n.get_node_or_null("SpinRing")
				if ring:
					ring.rotation = Vector3(0.35, s.t * 14.0, 0.25)
			else:
				var flames: Node3D = n.get_node_or_null("Flames")
				if flames:
					flames.rotation.z = s.t * 12.0
					for k in 3:
						var tongue: Node3D = flames.get_node_or_null("T%d" % k)
						if tongue:
							tongue.scale.y = 0.8 + 0.35 * sin(s.t * 38.0 + k * 2.1)
				var fl: OmniLight3D = n.get_node_or_null("Light")
				if fl:
					fl.light_energy = 2.2 + sin(s.t * 44.0) * 0.65
			if age >= 0.0 and s.t >= s.get("_vfx_next", 0.0):
				s._vfx_next = s.t + 0.026
				_spawn_trail_ball(s, is_mana)


# ---------- transient spell trails & burst spawners ----------

func _reg_fx(entry: Dictionary) -> void:
	if _fx.size() >= MAX_FX:
		var old: Dictionary = _fx.pop_front()
		var n: Node = old.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_fx.append(entry)


func _spawn_ring_fx(pos: Vector3, b: Basis, s0: float, s1: float, th0: float, th1: float, life: float, col: Color, alpha: float, spin: float) -> void:
	if not is_inside_tree():
		return
	_ensure_mesh_cache()
	var m := _glow_mat_col(col, alpha, true)
	var mi := _mi(_mesh_cache.ring, m, pos)
	mi.basis = b
	mi.scale = Vector3(s0, th0, s0)
	add_child(mi)
	_reg_fx({"kind": "ring", "node": mi, "mat": m, "age": 0.0, "life": life,
		"s0": s0, "s1": s1, "th0": th0, "th1": th1, "alpha": alpha, "spin": spin})


func _spawn_spark_fx(pos: Vector3, vel: Vector3, life: float, rad: float, len0: float, len1: float, col: Color, alpha: float, grav: float, drag: float) -> void:
	if not is_inside_tree():
		return
	_ensure_mesh_cache()
	var m := _glow_mat_col(col, alpha, true)
	var mi := _mi(_mesh_cache.spark, m, pos)
	if vel.length_squared() > 0.002:
		mi.basis = _basis_along(vel)
	mi.scale = Vector3(rad, rad, len0)
	add_child(mi)
	_reg_fx({"kind": "spark", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "rad": rad, "len0": len0, "len1": len1, "alpha": alpha, "grav": grav, "drag": drag})


func _spawn_puff_fx(pos: Vector3, vel: Vector3, life: float, s0: float, s1: float, col: Color, alpha: float, additive: bool, grav: float, drag: float, spin := 0.0, mesh_key := "sphere_lo") -> void:
	if not is_inside_tree():
		return
	_ensure_mesh_cache()
	var m := _glow_mat_col(col, alpha, additive)
	var mi := _mi(_mesh_cache[mesh_key], m, pos, Vector3.ONE * s0)
	add_child(mi)
	_reg_fx({"kind": "puff", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "s0": s0, "s1": s1, "alpha": alpha, "grav": grav, "drag": drag, "spin": spin})


func _spawn_light_fx(pos: Vector3, col: Color, energy: float, rng: float, life: float) -> void:
	if not is_inside_tree():
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = pos
	add_child(l)
	_reg_fx({"kind": "light", "node": l, "age": 0.0, "life": life, "energy": energy})


func _spawn_trail_ball(s: Dictionary, is_mana: bool) -> void:
	if not is_inside_tree():
		return
	var jitter := Vector3(randf_range(-0.18, 0.18), randf_range(-0.18, 0.18), randf_range(-0.18, 0.18))
	var back: Vector3 = -(s.vel as Vector3).normalized() if (s.vel as Vector3).length_squared() > 0.01 else Vector3.UP
	if is_mana:
		_spawn_puff_fx(s.pos + jitter * 0.6, back * 1.4, 0.22, 0.11, 0.02, Color("#8a7cff"), 0.85, true, 0.0, 3.0, 7.0, "diamond")
		_spawn_spark_fx(s.pos + jitter, back * 2.5 + jitter * 4.0, 0.18, 0.032, 0.24, 0.04, Color("#6beeff"), 0.9, 0.0, 4.0)
	else:
		_spawn_puff_fx(s.pos + jitter, back * 1.8 + Vector3(0, 1.2, 0), 0.24, 0.20, 0.04, Color("#ff6a14"), 0.72, true, 1.5, 3.2)
		_spawn_spark_fx(s.pos + jitter, back * 3.2 + Vector3(randf_range(-1.8, 1.8), randf_range(0.5, 2.6), randf_range(-1.8, 1.8)),
			0.22, 0.034, 0.22, 0.04, Color("#ffe066"), 0.94, -4.0, 3.5)


func _spawn_trail_wave(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var off: Vector3 = s.side * randf_range(-s.r * 0.7, s.r * 0.7)
	_spawn_puff_fx(s.pos + off, Vector3(randf_range(-0.8, 0.8), randf_range(1.8, 3.5), randf_range(-0.8, 0.8)),
		0.26, 0.18, 0.03, Color("#ff7a1a"), 0.78, true, 1.0, 3.0)
	_spawn_spark_fx(s.pos - off * 0.7, Vector3(randf_range(-1.5, 1.5), randf_range(2.2, 4.5), randf_range(-1.5, 1.5)),
		0.24, 0.03, 0.22, 0.04, Color("#ffeb85"), 0.92, -3.5, 3.2)


func _spawn_trail_stream(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var jitter := Vector3(randf_range(-0.22, 0.22), randf_range(-0.22, 0.22), randf_range(-0.22, 0.22))
	var back: Vector3 = -(s.vel as Vector3).normalized() if (s.vel as Vector3).length_squared() > 0.01 else Vector3.BACK
	_spawn_puff_fx(s.pos + jitter, back * 2.5 + jitter * 5.0, 0.20, 0.14, 0.26, Color("#b8f4ff"), 0.65, true, -6.0, 3.5)
	if randf() < 0.45:
		_spawn_ring_fx(s.pos, _basis_from_normal(s.vel), 0.16, 0.56, 0.09, 0.02, 0.16, Color("#8ee8ff"), 0.72, 5.0)


func _spawn_trail_orb(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var d := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	_spawn_spark_fx(s.pos + d * s.r * 0.55, d * randf_range(3.5, 6.8), 0.16, 0.03, 0.28, 0.04,
		Color("#fff57a") if randf() < 0.5 else Color("#7ceeff"), 0.94, 0.0, 5.0)


func _spawn_trail_homing(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var jitter := Vector3(randf_range(-0.14, 0.14), randf_range(-0.14, 0.14), randf_range(-0.14, 0.14))
	var col := Color("#e27bff") if randf() < 0.6 else Color("#7ceeff")
	_spawn_puff_fx(s.pos + jitter, jitter * 2.2, 0.26, 0.085, 0.015, col, 0.88, true, 0.0, 2.5, 8.0, "diamond")


func _spawn_burst_cast_fx(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var col_s: String = s.spec.get("color", "#c49bff")
	var fiery := col_s == "#ffb35a"
	var c1 := Color("#ff7e24") if fiery else Color(col_s)
	var c2 := Color("#fff09a") if fiery else Color("#6beeff")
	_spawn_ring_fx(s.pos, Basis.IDENTITY, s.r * 0.35, s.r * 1.45, 0.18, 0.03, 0.24, c2, 0.9, 7.0)
	for i in 8:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(s.pos + d * 0.15, d * randf_range(5.0, 10.5), 0.22, 0.036, 0.28, 0.04,
			c1 if i % 2 == 0 else c2, 0.94, -5.0, 4.5)


func _spawn_icicle_erupt_fx(pos: Vector3, r: float, h: float) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(pos + Vector3(0, 0.08, 0), Basis.IDENTITY, 0.35, r * 1.45, 0.16, 0.03, 0.28, Color("#99f0ff"), 0.88, 4.0)
	for i in 7:
		var a := i * TAU / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		_spawn_puff_fx(pos + out * (r * 0.45) + Vector3(0, 0.18, 0),
			out * randf_range(1.6, 3.0) + Vector3(0, randf_range(1.4, 2.8), 0),
			0.38, 0.20, 0.56, Color("#ddf6ff"), 0.46, false, -1.0, 3.5)
	for i in 6:
		var a := randf() * TAU
		var p := pos + Vector3(cos(a) * r * 0.65, randf_range(0.3, h * 0.85), sin(a) * r * 0.65)
		_spawn_puff_fx(p, Vector3(cos(a) * 1.1, randf_range(1.8, 3.8), sin(a) * 1.1),
			0.34, 0.075, 0.015, Color("#b8f5ff"), 0.92, true, -2.5, 2.0, 9.0, "diamond")


func _spawn_bounce_fx(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(s.pos, Basis.IDENTITY, 0.18, 1.15, 0.14, 0.02, 0.24, Color("#e27bff"), 0.92, 8.0)
	for i in 6:
		var a := i * TAU / 6.0
		var d := Vector3(cos(a), 0.7, sin(a)).normalized()
		_spawn_spark_fx(s.pos, d * randf_range(4.5, 7.5), 0.20, 0.035, 0.24, 0.04,
			Color("#7ceeff") if i % 2 == 0 else Color("#e27bff"), 0.92, -10.0, 4.0)


func _spawn_end_fx(s: Dictionary, hit_target: bool) -> void:
	if not is_inside_tree():
		return
	if s.shape == "icicles" or s.shape == "burst":
		return
	var col_s: String = s.spec.get("color", "#ffffff")
	var c1 := Color(col_s)
	var c2 := Color("#ffffff")
	var count := 10 if hit_target else 6
	var r_scale := 1.45 if hit_target else 1.05
	match s.shape:
		"stream":
			c1 = Color("#4ec8ff"); c2 = Color("#e8fcff")
		"orb":
			c1 = Color("#7ceeff"); c2 = Color("#fff57a")
		"homing":
			c1 = Color("#e27bff"); c2 = Color("#7ceeff")
		"wave":
			c1 = Color("#ff701a"); c2 = Color("#ffeb85")
		"ball":
			if s.spec.get("aim", "") == "down":
				c1 = Color("#7a6cff"); c2 = Color("#6beeff")
			else:
				c1 = Color("#ff6b14"); c2 = Color("#ffe57a")
	_spawn_ring_fx(s.pos, _basis_from_normal(s.vel if s.vel.length_squared() > 0.01 else Vector3.UP),
		0.18, s.r * 1.9 * r_scale, 0.18, 0.03, 0.24, c1, 0.9, 6.0)
	_spawn_puff_fx(s.pos, Vector3.ZERO, 0.14, s.r * 0.45, s.r * 1.25 * r_scale, c2, 0.85, true, 0.0, 0.0)
	for i in count:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.7, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(s.pos, d * randf_range(5.0, 11.0), 0.22 + randf() * 0.12, 0.036, 0.26, 0.04,
			c1 if i % 2 == 0 else c2, 0.94, -9.0, 4.2)
	if hit_target:
		_spawn_light_fx(s.pos, c1, 3.0, 6.5, 0.16)


func _spawn_grab_fx(pos: Vector3, locked: bool) -> void:
	if not is_inside_tree():
		return
	var r1 := 1.85 if locked else 1.15
	_spawn_ring_fx(pos, Basis.IDENTITY, 0.25, r1, 0.20, 0.03, 0.30, Color("#d480ff"), 0.92, 7.0)
	if locked:
		_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.42), 0.20, 1.55, 0.16, 0.02, 0.28, Color("#7ceeff"), 0.85, -8.0)
	var cnt := 10 if locked else 6
	for i in cnt:
		var a := i * TAU / float(cnt)
		var d := Vector3(cos(a), randf_range(-0.2, 0.65), sin(a)).normalized()
		_spawn_spark_fx(pos, d * randf_range(4.0, 8.0), 0.24, 0.04, 0.28, 0.04,
			Color("#e07bff") if i % 2 == 0 else Color("#7ceeff"), 0.9, -2.0, 4.5)


func _basis_along(dir: Vector3) -> Basis:
	var n := dir.normalized()
	var up := Vector3.UP if absf(n.y) < 0.98 else Vector3.FORWARD
	return Basis.looking_at(n, up)


func _basis_from_normal(normal: Vector3) -> Basis:
	var y := normal.normalized()
	var ref := Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
