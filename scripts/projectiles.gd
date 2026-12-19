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
##   chips  = RESTLESS GAMBLER's POKER CHIPS: fanned 3-chip spread flying straight along aim
##   slot   = visual-only floating holographic 3-reel Slot Machine tracking above the caster
##   cardsplash = upward exploding fountain of spinning playing cards hitting foes around the caster
##   cardboom   = 360° radial detonation of razor playing cards launching nearby foes outward
##   roulette   = warning ring on target + huge hovering Roulette Table that plummets down and shatters
##   rr_shot    = RUSSIAN ROULETTE: blank powder puff poke or devastating golden-crimson live magnum blast
## Spec extras: hand = "wand" (cast from the right hand), max_alive = how many of this spell may exist
## at once (the oldest is removed), kb_travel = knock back along the spell's travel direction,
## kb_away = knock back away from the spell's centre, bounces = how many times it rebounds off the
## ground before the next touch ends it.

signal hit(kb: float, special: bool, dmg: float, move_name: String)
signal grabbed(target: Body)
signal struck(target: Body, kb: float, special: bool, dmg: float)   # same as hit, plus who got hit (split screen)
signal cast_event(owner: Body, fighter: String, kind: String, dir: String, yaw: float, pitch: float, charge: float)

const BODY_R := Tune.RADIUS        # fighters are capsules: radius 0.4, height 1.8
const MAX_FX := 180                # cap for transient spell trail & impact burst nodes

var platforms: Array = []
var live: Array = []                # active spells
var blocks: Array = []              # CUBE GUY's placed blocks (each also has a solid Phys.Plat in `platforms`)
var cosmetic_only := false          # LAN client replay: visuals & FX only (Host is authoritative on hits/blocks)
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
			"chunk":
				var vel: Vector3 = f.vel
				vel.y += f.grav * step
				vel *= maxf(0.0, 1.0 - f.drag * step)
				f.vel = vel
				node.position += vel * step
				var spv: Vector3 = f.spin_v
				node.rotate_x(spv.x * step)
				node.rotate_y(spv.y * step)
				node.rotate_z(spv.z * step)
				var shrink := 1.0 - clampf((t - 0.52) / 0.48, 0.0, 1.0)
				var base_s: Vector3 = f.s_vec
				node.scale = base_s * maxf(0.03, shrink)
				var mat: StandardMaterial3D = f.mat
				if mat:
					mat.albedo_color.a = (1.0 - clampf((t - 0.58) / 0.42, 0.0, 1.0)) * f.alpha
			"shackle":
				var tgt: Body = f.tgt
				if tgt == null or tgt.root_t <= 0.0:
					_spawn_shackle_break_fx(node.position, f.style)
					node.queue_free()
					_fx.remove_at(i)
					continue
				node.position = tgt.pos
				var rise := clampf(f.age / 0.065, 0.0, 1.0)
				var fade := clampf(tgt.root_t / 0.12, 0.25, 1.0)
				node.scale = Vector3(1.0, maxf(0.08, rise * fade), 1.0)
				var ring_n: Node3D = node.get_node_or_null("RuneRing")
				if ring_n:
					ring_n.rotation.y += 4.5 * step


## Cast a spell for `move` (owner body, facing yaw/pitch) at `target`.
func cast(owner: Body, yaw: float, pitch: float, target: Body, fighter: String, kind: String, dir: String) -> void:
	var m := Combat.move(fighter, kind, dir)
	var spec: Dictionary = m.proj
	if spec.shape == "block":                                               # CUBE GUY's SLAB DOWN / STAIR RAISE
		if not cosmetic_only:
			place_blocks(owner, yaw, target, spec, dir)
		return
	if not cosmetic_only:
		cast_event.emit(owner, fighter, kind, dir, yaw, pitch, owner.charge if owner else 0.0)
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
		"kind": kind, "dir": dir, "yaw": yaw, "t": 0.0, "life": float(spec.get("life", 0.5)), "delay": float(spec.get("delay", 0.0)),
		"r": float(spec.get("radius", 0.5)), "pos": hand, "vel": Vector3(), "node": null, "side": Vector3()}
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
		"chips":                                      # RESTLESS GAMBLER's POKER CHIPS: rapid 3-chip fanned spread
			_cast_chips(s, spec, look)
			return
		"slot":                                       # RESTLESS GAMBLER's SLOT MACHINE: visual-only 3-reel hologram
			var ahead_s: float = float(spec.get("ahead", 0.0))
			s.pos = owner.pos + Vector3(0.0, 2.75, 0.0) + fwd * ahead_s
			s.spent = true                            # visual-only: never hits anyone or triggers Hunch
		"cardsplash":                                 # RESTLESS GAMBLER's CARD SPLASH: upward playing-card fountain
			s.r = float(spec.get("radius", 2.2))
			s.life = float(spec.get("life", 0.28))
			s.pos = owner.pos + Vector3(0.0, float(spec.get("up", 0.9)), 0.0) + fwd * float(spec.get("ahead", 0.0))
		"cardboom":                                   # RESTLESS GAMBLER's CARD EXPLOSION: 360° razor-card detonation
			s.r = float(spec.get("radius", 2.9))
			s.life = float(spec.get("life", 0.30))
			s.pos = owner.pos + Vector3(0.0, float(spec.get("up", 1.0)), 0.0) + fwd * float(spec.get("ahead", 0.0))
		"roulette":                                   # RESTLESS GAMBLER's ROULETTE TABLE: overhead casino drop
			var max_rng: float = float(spec.get("max_range", 16.0))
			var ahead_r: float = float(spec.get("ahead", 5.0))
			var drop_h: float = float(spec.get("drop_h", 11.0))
			var spd_r: float = float(spec.get("speed", 30.0))
			s.delay = float(spec.get("delay", 0.34))
			var tx: float = owner.pos.x + fwd.x * ahead_r
			var tz: float = owner.pos.z + fwd.z * ahead_r
			var ref_y: float = owner.pos.y
			if target != null and Vector2(target.pos.x - owner.pos.x, target.pos.z - owner.pos.z).length() <= max_rng:
				tx = target.pos.x
				tz = target.pos.z
				ref_y = target.pos.y
			var gr: float = _ground_y(Vector3(tx, ref_y + 0.5, tz))
			s.has_floor = not is_nan(gr)
			s.ground = ref_y if is_nan(gr) else gr
			s.drop_x = tx
			s.drop_z = tz
			s.drop_y = float(s.ground) + drop_h
			s.pos = Vector3(tx, float(s.drop_y), tz)
			s.vel = Vector3(0.0, -spd_r, 0.0)
			s.base = Vector3(tx, float(s.ground), tz)
		"rr_shot":                                    # RESTLESS GAMBLER's RUSSIAN ROULETTE: blank click or live magnum
			var is_live: bool = bool(spec.get("live", false))
			var spd_rr: float = float(spec.get("speed", 42.0 if is_live else 34.0))
			var lead_rr: float = float(spec.get("lead", 0.55))
			s.live_round = is_live
			s.vel = look * spd_rr
			s.pos = (s.pos as Vector3) + look * lead_rr
			s.prev_pos = s.pos
	if spec.shape != "roulette":
		s.base = s.pos
	s.node = _make_visual(s)
	if is_inside_tree():
		if spec.shape == "burst":
			_spawn_burst_cast_fx(s)
		elif spec.shape == "cardsplash":
			_spawn_cardsplash_cast_fx(s)
		elif spec.shape == "cardboom":
			_spawn_cardboom_cast_fx(s)
		elif spec.shape == "rr_shot":
			_spawn_rr_muzzle_fx(s.pos, look, bool(s.get("live_round", false)))
	live.append(s)


## RESTLESS GAMBLER's POKER CHIPS: crisp rapid 3-chip fanned spread straight along aim.
func _cast_chips(base: Dictionary, spec: Dictionary, look: Vector3) -> void:
	var n: int = int(spec.get("count", 3))
	var spread_deg: float = float(spec.get("spread", 7.5))
	var spd: float = float(spec.get("speed", 26.0))
	var life_c: float = float(spec.get("life", 0.48))
	var rad_c: float = float(spec.get("radius", 0.34))
	var lead_c: float = float(spec.get("lead", 0.45))
	var base_pos: Vector3 = base.pos
	for k: int in n:
		var ang: float = deg_to_rad(spread_deg) * (float(k) - float(n - 1) * 0.5) if n > 1 else 0.0
		var v: Vector3 = look.rotated(Vector3.UP, ang).normalized()
		var s: Dictionary = base.duplicate()
		s.life = life_c
		s.r = rad_c
		s.vel = v * spd
		s.pos = base_pos + v * lead_c
		s.base = s.pos
		s.chip_idx = k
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
	if not cosmetic_only and tgt and tgt.grounded and absf(tgt.pos.y - s.pos.y) < 0.3 \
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
				_spawn_frag_bounce_fx(s.pos)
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
	_spawn_cling_stick_fx(s.pos, what == "foe")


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
	_spawn_grenade_boom_fx(s)
	if hit_it and not cosmetic_only:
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
		_spawn_gust_sling_fx(s.pos, look)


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
		if s.shape == "slot":
			_tick_slot(s, i)
			continue
		if s.shape == "roulette":
			_tick_roulette(s, i, dt)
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
		if s.shape in ["ball", "stream", "orb", "homing", "chips", "rr_shot"]:
			var before: Vector3 = s.pos
			if s.shape == "rr_shot":
				s.prev_pos = before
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
		var ignore_solid: bool = s.shape == "icicles" or s.shape == "pillar" or s.shape == "cardsplash" or s.shape == "cardboom"
		var done: bool = age >= s.life or (_in_solid(s.pos) and not ignore_solid)
		if not done and not s.get("spent", false) and _touches(s, s.target):
			s.spent = true
			var tgt: Body = s.target
			var m := Combat.move(s.fighter, s.kind, s.dir)
			if not cosmetic_only:
				var kyaw: float = s.yaw
				if s.spec.get("kb_travel", false) and Vector2(s.vel.x, s.vel.z).length() > 0.01:
					kyaw = atan2(-s.vel.x, -s.vel.z)        # knocked along the way the spell was flying
				if (s.spec.get("kb_away", false) or s.shape == "cardboom") and Vector2(tgt.pos.x - s.pos.x, tgt.pos.z - s.pos.z).length() > 0.01:
					kyaw = atan2(-(tgt.pos.x - s.pos.x), -(tgt.pos.z - s.pos.z))   # blown away from the centre
				var kb: float
				var dealt: float
				if m.has("elem"):                           # the Bender: SEAR / sling bonuses change the damage
					kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, Kit.SLING_BONUS if s.get("slung", false) else 0.0)
					dealt = Kit.last_dealt
					if s.spec.has("patch") and tgt.grounded:
						_spawn_patch(s, Vector3(tgt.pos.x, tgt.pos.y, tgt.pos.z))
				elif m.has("charge"):                       # MASTER CAPTAIN GUY's ARC PISTOL: the bolt's charge sets its power
					kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, s.charge)
					dealt = Kit.charged(m, s.charge).dmg
				elif s.fighter == "gambler":                # RESTLESS GAMBLER: apply Strength buff multiplier on all projectile hits
					var mult: float = Kit.gambler_strength_mult(s.owner)
					kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, 0.0, mult)
					dealt = float(m.dmg) * mult
				else:
					kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter)
					dealt = float(m.dmg)
					if m.has("yank"):                       # SPIDER-GUY's REEL-IN: pulled in toward him
						kb = Kit.yank(tgt, s.owner.pos, m.yank)
				hit.emit(kb, Combat.is_special(s.kind), dealt, Combat.move_name(s.kind, s.dir, s.fighter))
				struck.emit(tgt, kb, Combat.is_special(s.kind), dealt)
			else:
				if m.has("elem") and s.spec.has("patch") and tgt.grounded:
					_spawn_patch(s, Vector3(tgt.pos.x, tgt.pos.y, tgt.pos.z))
			if m.get("root", 0.0) > 0.0 and (tgt.root_t > 0.0 or cosmetic_only):
				var root_style: String = m.get("elem", "silk" if m.get("silk", false) else "stone")
				_spawn_root_shackles_fx(tgt, root_style, maxf(tgt.root_t, float(m.get("root", 0.0))))
			if m.has("yank"):
				_spawn_reel_connect_fx(tgt.pos + Vector3(0, 1.0, 0), s.owner.pos + Vector3(0, Tune.EYE - 0.25, 0))
			if s.shape != "icicles" and s.shape != "burst" and s.shape != "pillar" and s.shape != "cardsplash" and s.shape != "cardboom":
				done = true                       # a flying spell stops on the hit
		if landed and not done:
			done = true
			if s.spec.has("patch"):                 # RIME ROOT: the ice spreads where it lands
				_spawn_patch(s, s.pos)
		if not cosmetic_only and done and not blocks.is_empty() and not s.get("spent", false):
			_chip_at(s.pos, float(Combat.move(s.fighter, s.kind, s.dir).dmg))   # stopped by a CUBE GUY block: it takes the hit
		_update_visual(s)
		if done:
			_spawn_end_fx(s, s.get("spent", false))
			if s.node:
				s.node.queue_free()
			live.remove_at(i)


## RESTLESS GAMBLER's visual-only floating holographic 3-Reel Slot Machine.
func _tick_slot(s: Dictionary, i: int) -> void:
	var owner: Body = s.owner
	if owner != null:
		var ahead_s: float = float(s.spec.get("ahead", 0.0))
		s.pos = owner.pos + Vector3(0.0, 2.75, 0.0) + Combat.fwd_of(float(s.yaw)) * ahead_s
	_update_visual(s)
	if float(s.t) >= float(s.delay) + float(s.life):
		_spawn_slot_complete_fx(s.pos)
		if s.node:
			s.node.queue_free()
		live.remove_at(i)


## RESTLESS GAMBLER's ROULETTE TABLE: hovers over warning ring during delay, then plummets straight down,
## crushing/spiking anyone it contacts and shattering when it hits the stage floor or expires.
func _tick_roulette(s: Dictionary, i: int, dt: float) -> void:
	var delay_t: float = float(s.delay)
	if float(s.t) < delay_t:
		_update_visual(s)
		return
	var age: float = float(s.t) - delay_t
	var before: Vector3 = s.pos
	s.pos = before + (s.vel as Vector3) * dt
	var tgt: Body = s.target
	var rad: float = float(s.r)
	if not bool(s.get("spent", false)) and tgt != null and tgt.invuln <= 0.0:
		var hd: float = Vector2(tgt.pos.x - (s.pos as Vector3).x, tgt.pos.z - (s.pos as Vector3).z).length()
		var hit_band: bool = hd <= rad + BODY_R and tgt.pos.y <= before.y + 0.55 and tgt.pos.y + Tune.HEIGHT >= (s.pos as Vector3).y - 0.35
		if hit_band:
			_apply_roulette_hit(s, tgt)
	var crashed: bool = false
	var fl: float = _ground_under(before, s.pos)
	if not is_nan(fl):
		var p_crash: Vector3 = s.pos
		p_crash.y = fl
		s.pos = p_crash
		crashed = true
		if not bool(s.get("spent", false)) and tgt != null and tgt.invuln <= 0.0:
			var hd2: float = Vector2(tgt.pos.x - p_crash.x, tgt.pos.z - p_crash.z).length()
			if hd2 <= rad + BODY_R and tgt.pos.y <= p_crash.y + 1.1 and tgt.pos.y + Tune.HEIGHT >= p_crash.y - 0.35:
				_apply_roulette_hit(s, tgt)
		if not cosmetic_only and not blocks.is_empty():
			var m_blk: Dictionary = Combat.move(s.fighter, s.kind, s.dir)
			_chip_at(p_crash, float(m_blk.dmg))
	elif age >= float(s.life):
		crashed = true
	_update_visual(s)
	if crashed:
		_spawn_roulette_crash_fx(s.pos, rad)
		if s.node:
			s.node.queue_free()
		live.remove_at(i)


func _apply_roulette_hit(s: Dictionary, tgt: Body) -> void:
	s.spent = true
	if not cosmetic_only:
		var kyaw: float = float(s.yaw)
		var m: Dictionary = Combat.move(s.fighter, s.kind, s.dir)
		var kb: float
		var dealt: float
		if s.fighter == "gambler":
			var mult: float = Kit.gambler_strength_mult(s.owner)
			kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter, 0.0, mult)
			dealt = float(m.dmg) * mult
		else:
			kb = Combat.apply_hit(tgt, s.kind, s.dir, kyaw, s.fighter)
			dealt = float(m.dmg)
		hit.emit(kb, Combat.is_special(s.kind), dealt, Combat.move_name(s.kind, s.dir, s.fighter))
		struck.emit(tgt, kb, Combat.is_special(s.kind), dealt)
	if is_inside_tree():
		_spawn_ring_fx(tgt.pos + Vector3(0.0, 1.0, 0.0), Basis.IDENTITY, 0.35, float(s.r) * 1.45, 0.24, 0.04, 0.26, Color("#ffd24a"), 0.94, 8.0)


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
			s.hold_start = age
			if not cosmetic_only:
				tgt.held_t = s.spec.hold
				tgt.held_pos = tgt.pos
				tgt.vel = Vector3()
				tgt.hitstun = 0.0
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
	if s.shape == "rr_shot" and s.has("prev_pos"):    # fast magnum round: swept segment vs capsule so it never tunnels
		var a: Vector3 = s.prev_pos
		var ab: Vector3 = p - a
		var ab_len2: float = ab.length_squared()
		var mid_y: float = clampf((a.y + p.y) * 0.5, tgt.pos.y, tgt.pos.y + Tune.HEIGHT)
		var q_tgt := Vector3(tgt.pos.x, mid_y, tgt.pos.z)
		var u: float = clampf((q_tgt - a).dot(ab) / ab_len2, 0.0, 1.0) if ab_len2 > 0.00001 else 1.0
		var pt: Vector3 = a + ab * u
		var closest_rr := Vector3(tgt.pos.x, clampf(pt.y, tgt.pos.y, tgt.pos.y + Tune.HEIGHT), tgt.pos.z)
		return pt.distance_to(closest_rr) <= float(s.r) + BODY_R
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
		_spawn_block_place_fx(blk.pos, Color(blk.color))
		placed += 1
		var mine := 0
		for blk2: Dictionary in blocks:
			mine += int(blk2.owner == owner)
		if mine > Kit.CUBE_MAX:                             # too many: his oldest goes
			for k in blocks.size():
				if blocks[k].owner == owner:
					_remove_block(k, true)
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


func _remove_block(k: int, shatter := false) -> void:
	var blk: Dictionary = blocks[k]
	if shatter and is_inside_tree():
		var bp: Vector3 = blk.pos
		_spawn_block_shatter_fx(bp + Vector3(0, Kit.CUBE_SIZE * 0.5, 0), Color(blk.color), float(blk.hp) <= 0.0)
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
			_remove_block(k, true)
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
			if is_inside_tree():
				_spawn_block_chip_fx(p, Color(blk.color))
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
		if is_inside_tree():
			var bp: Vector3 = blk.pos
			_spawn_block_chip_fx(bp + Vector3(0, Kit.CUBE_SIZE * 0.5, 0), Color(blk.color))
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


## LAN Host: serialize active Cube Guy blocks for replication to Client.
func export_blocks(p1_body: Body) -> Array:
	var out: Array = []
	for blk: Dictionary in blocks:
		out.append({
			"p": blk.pos,
			"hp": float(blk.hp),
			"t": float(blk.t),
			"life": float(blk.life),
			"col": str(blk.color),
			"o": 1 if blk.owner == p1_body else 2,
		})
	return out


## LAN Client: reconcile local block visuals & solid platforms with Host's authoritative list.
func sync_blocks(list: Array, p1_body: Body, p2_body: Body) -> void:
	var S := Kit.CUBE_SIZE
	var used: Array[bool] = []
	used.resize(list.size())
	for k in range(blocks.size() - 1, -1, -1):
		var blk: Dictionary = blocks[k]
		var bp: Vector3 = blk.pos
		var matched := -1
		for j in list.size():
			if used[j]:
				continue
			var d: Dictionary = list[j]
			var dp: Vector3 = d.get("p", Vector3.ZERO)
			if dp.distance_squared_to(bp) < 0.04:
				matched = j
				break
		if matched >= 0:
			used[matched] = true
			var d2: Dictionary = list[matched]
			blk.hp = float(d2.get("hp", Kit.CUBE_HP))
			blk.t = float(d2.get("t", blk.t))
			blk.life = float(d2.get("life", blk.life))
			_update_block_visual(blk)
		else:
			_remove_block(k, true)
	for j in list.size():
		if used[j]:
			continue
		var d3: Dictionary = list[j]
		var c: Vector3 = d3.get("p", Vector3.ZERO)
		var mn := Vector3(c.x - S / 2.0, c.y, c.z - S / 2.0)
		var mx := Vector3(c.x + S / 2.0, c.y + S, c.z + S / 2.0)
		var pl := Phys.Plat.new(mn, mx, false)
		pl.cube = true
		platforms.append(pl)
		var owner_b: Body = p1_body if int(d3.get("o", 1)) == 1 else p2_body
		var blk := {
			"owner": owner_b, "plat": pl,
			"t": float(d3.get("t", 0.0)), "life": float(d3.get("life", 12.0)),
			"hp": float(d3.get("hp", Kit.CUBE_HP)), "node": null,
			"pos": c, "color": str(d3.get("col", Fighters.CUBE_CLAY)),
		}
		blk.node = _make_block_visual(blk)
		blocks.append(blk)
		_spawn_block_place_fx(c, Color(blk.color))


## A Cube Guy block: chiseled beveled stone masonry panels, golden runic corner clasps,
## carved relief medallions, and glowing emissive hairline fracture cracks that intensify as HP drops.
func _make_block_visual(blk: Dictionary) -> Node3D:
	if not is_inside_tree():
		return null
	_ensure_mesh_cache()
	var S := Kit.CUBE_SIZE
	var h := S * 0.5
	var base_col := Color(blk.color)
	var root := Node3D.new()
	add_child(root)

	# 1. Recessed carved inner stone masonry core (kept named "Body")
	var body := MeshInstance3D.new()
	body.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(S * 0.90, S * 0.90, S * 0.90)
	body.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_col
	mat.roughness = 0.88
	mat.metallic = 0.06
	body.material_override = mat
	body.position.y = h
	root.add_child(body)

	# 2. Chiseled beveled outer masonry frame (12 stone edge beams framing the 1.5 m cube)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = base_col.darkened(0.32)
	frame_mat.roughness = 0.92
	frame_mat.metallic = 0.08
	var bar_w := 0.14
	var edge_off := h - bar_w * 0.5
	var bar_x := BoxMesh.new()
	bar_x.size = Vector3(S, bar_w, bar_w)
	var bar_z := BoxMesh.new()
	bar_z.size = Vector3(bar_w, bar_w, S)
	var bar_y := BoxMesh.new()
	bar_y.size = Vector3(bar_w, S, bar_w)
	for sy: float in [-1.0, 1.0]:
		var py := h + sy * edge_off
		for sz: float in [-1.0, 1.0]:
			root.add_child(_mi(bar_x, frame_mat, Vector3(0.0, py, sz * edge_off)))
		for sx: float in [-1.0, 1.0]:
			root.add_child(_mi(bar_z, frame_mat, Vector3(sx * edge_off, py, 0.0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			root.add_child(_mi(bar_y, frame_mat, Vector3(sx * edge_off, h, sz * edge_off)))

	# 3. Recessed carved masonry panel plates + ashlar chisel seams on each face
	var panel_mat := StandardMaterial3D.new()
	panel_mat.albedo_color = base_col.lightened(0.06)
	panel_mat.roughness = 0.84
	var panel_box := BoxMesh.new()
	panel_box.size = Vector3(S * 0.64, S * 0.64, 0.04)
	var seam_box := BoxMesh.new()
	seam_box.size = Vector3(S * 0.84, 0.035, 0.02)
	var face_p := S * 0.455
	for k in 4:
		var ang := k * PI * 0.5
		var fdir := Vector3(sin(ang), 0.0, cos(ang))
		var pnode := _mi(panel_box, panel_mat, Vector3(0, h, 0) + fdir * face_p, Vector3.ONE, Vector3(0, ang, 0))
		root.add_child(pnode)
		# Horizontal ashlar mortar seam
		root.add_child(_mi(seam_box, frame_mat, Vector3(0, h, 0) + fdir * (face_p + 0.015), Vector3.ONE, Vector3(0, ang, 0)))
	# Top stepped masonry cap plate
	var top_panel := BoxMesh.new()
	top_panel.size = Vector3(S * 0.66, 0.04, S * 0.66)
	root.add_child(_mi(top_panel, panel_mat, Vector3(0, S - 0.025, 0)))

	# 4. Golden runic corner clasps (all 8 corners) + carved golden face medallions
	var clasp_mat := StandardMaterial3D.new()
	clasp_mat.albedo_color = Color("#e8b343")
	clasp_mat.metallic = 0.78
	clasp_mat.roughness = 0.26
	clasp_mat.emission_enabled = true
	clasp_mat.emission = Color("#ffb838")
	clasp_mat.emission_energy_multiplier = 0.42
	var clasp_mesh := BoxMesh.new()
	clasp_mesh.size = Vector3(0.21, 0.21, 0.21)
	var c_off := h - 0.095
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				root.add_child(_mi(clasp_mesh, clasp_mat, Vector3(sx * c_off, h + sy * c_off, sz * c_off)))
	# Glowing golden runic emblem diamond on the 4 vertical faces + top center
	var rune_mat := _glow_mat("#ffd266", 0.85, true)
	var rune_box := BoxMesh.new()
	rune_box.size = Vector3(0.18, 0.18, 0.025)
	for k in 4:
		var ang := k * PI * 0.5
		var fdir := Vector3(sin(ang), 0.0, cos(ang))
		root.add_child(_mi(rune_box, rune_mat, Vector3(0, h, 0) + fdir * (face_p + 0.025), Vector3.ONE, Vector3(0, ang, PI * 0.25)))
	root.add_child(_mi(rune_box, rune_mat, Vector3(0, S + 0.004, 0), Vector3.ONE, Vector3(PI * 0.5, 0, PI * 0.25)))

	# 5. Emissive fracture cracks (hidden at full HP; glow bright molten orange-gold as HP drops)
	var cracks := Node3D.new()
	cracks.name = "Cracks"
	cracks.visible = false
	root.add_child(cracks)
	var crack_mat := StandardMaterial3D.new()
	crack_mat.albedo_color = Color("#ff8820")
	crack_mat.emission_enabled = true
	crack_mat.emission = Color("#ff7a14")
	crack_mat.emission_energy_multiplier = 1.4
	crack_mat.roughness = 0.3
	blk._crack_mat = crack_mat
	var c_long := BoxMesh.new()
	c_long.size = Vector3(S * 0.68, 0.045, 0.032)
	var c_short := BoxMesh.new()
	c_short.size = Vector3(S * 0.42, 0.036, 0.032)
	var cf_off := face_p + 0.028
	for k in 4:
		var ang := k * PI * 0.5
		var fdir := Vector3(sin(ang), 0.0, cos(ang))
		var side := Vector3(cos(ang), 0.0, -sin(ang))
		cracks.add_child(_mi(c_long, crack_mat, Vector3(0, h + 0.08, 0) + fdir * cf_off + side * 0.06,
			Vector3.ONE, Vector3(0, ang, 0.58)))
		cracks.add_child(_mi(c_short, crack_mat, Vector3(0, h - 0.14, 0) + fdir * cf_off - side * 0.12,
			Vector3.ONE, Vector3(0, ang, -0.74)))
		cracks.add_child(_mi(c_short, crack_mat, Vector3(0, h + 0.22, 0) + fdir * cf_off - side * 0.16,
			Vector3.ONE, Vector3(0, ang, -0.35)))
	# Top fracture lines
	cracks.add_child(_mi(c_long, crack_mat, Vector3(0.06, S + 0.008, -0.04), Vector3.ONE, Vector3(PI * 0.5, 0.52, 0)))
	cracks.add_child(_mi(c_short, crack_mat, Vector3(-0.14, S + 0.008, 0.14), Vector3.ONE, Vector3(PI * 0.5, -0.82, 0)))

	root.position = blk.pos
	return root


func _update_block_visual(blk: Dictionary) -> void:
	var n: Node3D = blk.node
	if n == null:
		return
	var pop := clampf(float(blk.t) / 0.08, 0.0, 1.0)
	if pop < 1.0:
		var ease_p := 1.0 - pow(1.0 - pop, 3.0)
		n.scale = Vector3(lerpf(0.92, 1.0, ease_p), lerpf(0.28, 1.0, ease_p), lerpf(0.92, 1.0, ease_p))
	else:
		n.scale = Vector3.ONE
	var dmg_frac := 1.0 - clampf(float(blk.hp) / Kit.CUBE_HP, 0.0, 1.0)
	var body: MeshInstance3D = n.get_node("Body")
	var mat := body.material_override as StandardMaterial3D
	mat.albedo_color = Color(blk.color).darkened(0.45 * dmg_frac)
	var cracks: Node3D = n.get_node_or_null("Cracks")
	if cracks:
		cracks.visible = dmg_frac > 0.02
		if cracks.visible:
			var cmat: StandardMaterial3D = blk.get("_crack_mat")
			if cmat:
				var pulse := 0.85 + 0.25 * sin(float(blk.t) * (10.0 + dmg_frac * 20.0))
				var hot_col := Color("#ff9828").lerp(Color("#ffe26e"), dmg_frac)
				cmat.albedo_color = hot_col
				cmat.emission = hot_col
				cmat.emission_energy_multiplier = (1.1 + dmg_frac * 3.4) * pulse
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
	_mesh_cache.boulder = _build_boulder_mesh(17)
	_mesh_cache.boulder2 = _build_boulder_mesh(43)
	_mesh_cache.chunk = _build_chunk_mesh()
	_mesh_cache.hex_ring = _build_poly_ring_mesh(6, 0.85, 1.0, 0.14, 0.0)
	_mesh_cache.hex_disc = _build_poly_disc_mesh(6, 1.0, 0.045)
	_mesh_cache.square_ring = _build_poly_ring_mesh(4, 0.80, 1.0, 0.18, PI * 0.25)

	var canister := CylinderMesh.new()
	canister.top_radius = 0.5
	canister.bottom_radius = 0.5
	canister.height = 1.0
	canister.radial_segments = 8
	canister.rings = 1
	_mesh_cache.canister = canister

	var cyl_seg := CylinderMesh.new()
	cyl_seg.top_radius = 1.0
	cyl_seg.bottom_radius = 1.0
	cyl_seg.height = 1.0
	cyl_seg.radial_segments = 6
	cyl_seg.rings = 1
	_mesh_cache.cyl_seg = cyl_seg

	var chip_cyl := CylinderMesh.new()
	chip_cyl.top_radius = 1.0
	chip_cyl.bottom_radius = 1.0
	chip_cyl.height = 1.0
	chip_cyl.radial_segments = 16
	chip_cyl.rings = 1
	_mesh_cache.chip_cyl = chip_cyl

	var card_m := BoxMesh.new()
	card_m.size = Vector3(0.24, 0.36, 0.018)
	_mesh_cache.card = card_m


func _build_boulder_mesh(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Faceted rocky polyhedron (top pole, upper ring, lower ring, bottom pole) with crisp flat normals
	var top := Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.84, 1.08), rng.randf_range(-0.15, 0.15))
	var bot := Vector3(rng.randf_range(-0.15, 0.15), -rng.randf_range(0.82, 1.05), rng.randf_range(-0.15, 0.15))
	var segs := 7
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	for i in segs:
		var a0 := float(i) / float(segs) * TAU
		var a1 := a0 + TAU / float(segs * 2)
		var r0 := rng.randf_range(0.76, 1.08)
		var r1 := rng.randf_range(0.76, 1.08)
		upper.append(Vector3(cos(a0) * r0, rng.randf_range(0.24, 0.52), sin(a0) * r0))
		lower.append(Vector3(cos(a1) * r1, -rng.randf_range(0.24, 0.52), sin(a1) * r1))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var nxt := (i + 1) % segs
		var u0: Vector3 = upper[i]
		var u1: Vector3 = upper[nxt]
		var l0: Vector3 = lower[i]
		var l1: Vector3 = lower[nxt]
		st.add_vertex(top); st.add_vertex(u1); st.add_vertex(u0)
		st.add_vertex(u0); st.add_vertex(u1); st.add_vertex(l0)
		st.add_vertex(u1); st.add_vertex(l1); st.add_vertex(l0)
		st.add_vertex(bot); st.add_vertex(l0); st.add_vertex(l1)
	st.generate_normals()
	return st.commit()


func _build_chunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.08, 0.72, -0.06)
	var bot := Vector3(-0.06, -0.68, 0.08)
	var ring: Array[Vector3] = [
		Vector3(0.68, 0.14, 0.10),
		Vector3(0.18, -0.10, 0.72),
		Vector3(-0.62, 0.16, 0.24),
		Vector3(-0.34, -0.14, -0.64),
		Vector3(0.44, 0.08, -0.56),
	]
	var cnt := ring.size()
	for i in cnt:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % cnt]
		st.add_vertex(top); st.add_vertex(b); st.add_vertex(a)
		st.add_vertex(bot); st.add_vertex(a); st.add_vertex(b)
	st.generate_normals()
	return st.commit()


func _build_poly_ring_mesh(sides: int, inner_r: float, outer_r: float, half_h: float, phase: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var a0 := phase + float(i) / float(sides) * TAU
		var a1 := phase + float(i + 1) / float(sides) * TAU
		var o0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var o1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var i0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var i1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		st.add_vertex(o0); st.add_vertex(o1); st.add_vertex(i1)
		st.add_vertex(o0); st.add_vertex(i1); st.add_vertex(i0)
		var top0 := o0 + Vector3(0, half_h, 0)
		var top1 := o1 + Vector3(0, half_h, 0)
		var bot0 := o0 - Vector3(0, half_h, 0)
		var bot1 := o1 - Vector3(0, half_h, 0)
		st.add_vertex(bot0); st.add_vertex(bot1); st.add_vertex(top1)
		st.add_vertex(bot0); st.add_vertex(top1); st.add_vertex(top0)
	return st.commit()


func _build_poly_disc_mesh(sides: int, radius: float, thickness: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0, thickness, 0)
	for i in sides:
		var a0 := float(i) / float(sides) * TAU
		var a1 := float(i + 1) / float(sides) * TAU
		var p0 := Vector3(cos(a0) * radius, thickness, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, thickness, sin(a1) * radius)
		var b0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var b1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		st.add_vertex(center); st.add_vertex(p1); st.add_vertex(p0)
		st.add_vertex(b0); st.add_vertex(b1); st.add_vertex(p1)
		st.add_vertex(b0); st.add_vertex(p1); st.add_vertex(p0)
	st.generate_normals()
	return st.commit()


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

		"trap":                                     # SPIDER-GUY's TRIPLINE: radial geometric web snare + glowing teal anchor nodes
			var r_t: float = float(s.r)
			var web := Node3D.new()
			web.name = "Web"
			web.position.y = 0.035
			root.add_child(web)
			# Concentric geometric web rings (outer snare perimeter, mid ring, hub ring)
			var outer_r := _mi(_mesh_cache.hex_ring, _glow_mat("#28f0d4", 0.88, true, true), Vector3.ZERO, Vector3(r_t, 0.14, r_t))
			outer_r.name = "OuterRing"
			web.add_child(outer_r)
			web.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#e8fff9", 0.72, true, true), Vector3(0, 0.01, 0), Vector3(r_t * 0.58, 0.10, r_t * 0.58)))
			web.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#7ff0e0", 0.82), Vector3(0, 0.015, 0), Vector3(r_t * 0.22, 0.09, r_t * 0.22)))
			# 6 radial taut silk spokes + 6 glowing electric-teal anchor nodes pinned into the floor
			var spoke_mesh := BoxMesh.new()
			spoke_mesh.size = Vector3(r_t * 1.98, 0.016, 0.026)
			var spoke_mat := _glow_mat("#e8fff9", 0.76, false)
			for k in 3:
				web.add_child(_mi(spoke_mesh, spoke_mat, Vector3(0, 0.012, 0), Vector3.ONE, Vector3(0, k * PI / 3.0, 0)))
			var anchor_mat := _glow_mat("#28f5d8", 0.96, true)
			var anchor_core := _glow_mat("#ffffff", 0.96, true)
			for k in 6:
				var a := k * TAU / 6.0
				var ap := Vector3(cos(a) * r_t, 0.04, sin(a) * r_t)
				web.add_child(_mi(_mesh_cache.diamond, anchor_mat, ap, Vector3(0.065, 0.095, 0.065)))
				web.add_child(_mi(_mesh_cache.sphere_lo, anchor_core, ap + Vector3(0, 0.03, 0), Vector3.ONE * 0.045))
				web.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#24f0d4", 0.72), Vector3(ap.x, 0.005, ap.z), Vector3(0.14, 0.08, 0.14)))
			# Pulsing central snare core + armed radar pulse ring
			var core_orb := _mi(_mesh_cache.sphere_lo, _glow_mat("#58ffea", 0.94), Vector3(0, 0.06, 0), Vector3(0.14, 0.07, 0.14))
			core_orb.name = "Core"
			web.add_child(core_orb)
			var scan := _mi(_mesh_cache.ring_thin, _glow_mat("#28f5d8", 0.78), Vector3(0, 0.02, 0), Vector3(0.25, 0.10, 0.25))
			scan.name = "Scan"
			scan.visible = false
			web.add_child(scan)
			var tl := _light("#28f0d4", 1.8, 4.2)
			tl.position = Vector3(0, 0.25, 0)
			tl.name = "Light"
			root.add_child(tl)

		"frag", "cling":                            # MASTER CAPTAIN GUY's tactical grenades + armed blinking LED + plasma blast
			var r_g: float = float(s.r)
			var shell := Node3D.new()
			shell.name = "Shell"
			root.add_child(shell)
			var led_mat := _glow_mat("#ff3b24" if s.shape == "frag" else "#4be6ff", 0.96, true)
			s._led_mat = led_mat
			if s.shape == "frag":
				# Faceted gunmetal octagonal tactical frag canister
				var body_mat := StandardMaterial3D.new()
				body_mat.albedo_color = Color("#343b45")
				body_mat.roughness = 0.42
				body_mat.metallic = 0.65
				var cap_mat := StandardMaterial3D.new()
				cap_mat.albedo_color = Color("#586370")
				cap_mat.roughness = 0.36
				cap_mat.metallic = 0.74
				shell.add_child(_mi(_mesh_cache.canister, body_mat, Vector3.ZERO, Vector3(r_g * 1.85, r_g * 1.65, r_g * 1.85)))
				shell.add_child(_mi(_mesh_cache.canister, cap_mat, Vector3(0, r_g * 0.84, 0), Vector3(r_g * 1.45, r_g * 0.34, r_g * 1.45)))
				shell.add_child(_mi(_mesh_cache.canister, cap_mat, Vector3(0, -r_g * 0.84, 0), Vector3(r_g * 1.45, r_g * 0.34, r_g * 1.45)))
				# Glowing amber tactical waist band + 4 armor ribs
				shell.add_child(_mi(_mesh_cache.canister, _glow_mat("#ff8424", 0.92), Vector3.ZERO, Vector3(r_g * 1.98, r_g * 0.38, r_g * 1.98)))
				var rib_mesh := BoxMesh.new()
				rib_mesh.size = Vector3(r_g * 0.24, r_g * 1.35, r_g * 2.08)
				for k in 2:
					shell.add_child(_mi(rib_mesh, cap_mat, Vector3.ZERO, Vector3.ONE, Vector3(0, k * PI * 0.5, 0)))
				# Blinking armed LED beacon on top
				var led := _mi(_mesh_cache.sphere_lo, led_mat, Vector3(0, r_g * 1.08, 0), Vector3.ONE * (r_g * 0.42))
				led.name = "Led"
				shell.add_child(led)
				var ll := _light("#ff5824", 1.8, 3.6)
				ll.name = "LedLight"
				ll.position = Vector3(0, r_g * 1.15, 0)
				shell.add_child(ll)
			else:
				# Tactical metallic-blue Cling Charge plasma pod + 4 magnetic clamp prongs + glowing core
				var pod_mat := StandardMaterial3D.new()
				pod_mat.albedo_color = Color("#39495c")
				pod_mat.roughness = 0.34
				pod_mat.metallic = 0.72
				shell.add_child(_mi(_mesh_cache.canister, pod_mat, Vector3.ZERO, Vector3(r_g * 2.05, r_g * 0.82, r_g * 2.05)))
				shell.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat(color, 0.88), Vector3(0, r_g * 0.28, 0), Vector3(r_g * 0.78, r_g * 0.62, r_g * 0.78)))
				shell.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.96), Vector3(0, r_g * 0.34, 0), Vector3.ONE * (r_g * 0.40)))
				var prong_m := BoxMesh.new()
				prong_m.size = Vector3(r_g * 0.26, r_g * 0.22, r_g * 0.78)
				for k in 4:
					var a := k * PI * 0.5 + PI * 0.25
					shell.add_child(_mi(prong_m, _glow_mat("#6beeff", 0.88),
						Vector3(cos(a) * r_g * 0.92, -r_g * 0.14, sin(a) * r_g * 0.92),
						Vector3.ONE, Vector3(0.28, -a, 0)))
				var led := _mi(_mesh_cache.hex_ring, led_mat, Vector3(0, r_g * 0.42, 0), Vector3(r_g * 1.32, 0.14, r_g * 1.32))
				led.name = "Led"
				shell.add_child(led)
				var ll := _light("#5ce8ff", 2.0, 4.2)
				ll.name = "LedLight"
				ll.position = Vector3(0, r_g * 0.5, 0)
				shell.add_child(ll)
			# Detonation blast dome + outer ring (hidden until detonation)
			var boom := Node3D.new()
			boom.name = "Boom"
			boom.visible = false
			var b_col := "#ff9438" if s.shape == "frag" else "#6beeff"
			var b_in := "#fff6d6" if s.shape == "frag" else "#ffffff"
			var br: float = float(s.spec.blast)
			boom.add_child(_mi(_mesh_cache.sphere, _glow_mat(b_in, 0.85), Vector3.ZERO, Vector3.ONE * (br * 0.58)))
			boom.add_child(_mi(_mesh_cache.sphere, _glow_mat(b_col, 0.44), Vector3.ZERO, Vector3.ONE * br))
			boom.add_child(_mi(_mesh_cache.ring, _glow_mat(b_col, 0.92), Vector3.ZERO, Vector3(br * 1.08, 0.24, br * 1.08)))
			root.add_child(boom)

		"shot" when s.spec.get("silk", false):      # SPIDER-GUY's silk shots: web-bolas, geometric snare net, glowing tether reel
			var r_s: float = float(s.r)
			if s.spec.get("net", false):
				# Spreading geometric spider-web snare net
				var net := Node3D.new()
				net.name = "Spin"
				root.add_child(net)
				net.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#e8fff9", 0.90, true, true), Vector3.ZERO, Vector3(r_s * 0.96, 0.12, r_s * 0.96)))
				net.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#28f0d4", 0.86, true, true), Vector3.ZERO, Vector3(r_s * 0.56, 0.10, r_s * 0.56)))
				var spoke := BoxMesh.new()
				spoke.size = Vector3(r_s * 1.9, 0.022, 0.032)
				for k in 3:
					net.add_child(_mi(spoke, _glow_mat("#f2fffc", 0.86, false), Vector3.ZERO, Vector3.ONE, Vector3(0, k * PI / 3.0, 0)))
				for k in 6:
					var a := k * TAU / 6.0
					net.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#28f5d8", 0.96),
						Vector3(cos(a) * r_s * 0.94, 0, sin(a) * r_s * 0.94), Vector3.ONE * (r_s * 0.13)))
				net.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.96), Vector3.ZERO, Vector3.ONE * (r_s * 0.20)))
				root.add_child(_light("#28f0d4", 1.8, 4.2))
			elif s.spec.get("tether", false):
				# REEL-IN: luminous electric-teal harpoon bolas + taut double-layer glowing silk tether
				var head := Node3D.new()
				head.name = "Spin"
				root.add_child(head)
				head.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (r_s * 0.42)))
				head.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#28f5d8", 0.72), Vector3.ZERO, Vector3.ONE * (r_s * 0.74)))
				head.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#e8fff9", 0.92), Vector3.ZERO,
					Vector3(r_s * 0.95, 0.14, r_s * 0.95), Vector3(PI * 0.5, 0, 0)))
				for k in 4:
					var a := k * PI * 0.5
					head.add_child(_mi(_mesh_cache.crystal, _glow_mat("#48ffe8", 0.92),
						Vector3(cos(a) * r_s * 0.45, sin(a) * r_s * 0.45, 0.12),
						Vector3(r_s * 0.22, r_s * 0.85, r_s * 0.22), Vector3(PI * 0.5, 0, a)))
				root.add_child(_light("#28f5d8", 2.2, 4.8))
				# Taut double-layered glowing silk tether line + traveling energy pulse bead
				var line := Node3D.new()
				line.name = "Line"
				line.top_level = true
				var core_l := _mi(_mesh_cache.cyl_seg, _glow_mat("#ffffff", 0.96, true), Vector3.ZERO, Vector3(0.016, 1.0, 0.016))
				core_l.name = "Core"
				line.add_child(core_l)
				var sheath_l := _mi(_mesh_cache.cyl_seg, _glow_mat("#28f0d4", 0.58, true), Vector3.ZERO, Vector3(0.044, 1.0, 0.044))
				sheath_l.name = "Sheath"
				line.add_child(sheath_l)
				var pulse_l := _mi(_mesh_cache.sphere_lo, _glow_mat("#9effef", 0.96, true), Vector3.ZERO, Vector3(0.075, 0.16, 0.075))
				pulse_l.name = "Pulse"
				line.add_child(pulse_l)
				root.add_child(line)
			else:
				# SILK SHOT: spinning luminous taut web-bolas
				var bolas := Node3D.new()
				bolas.name = "Spin"
				root.add_child(bolas)
				var sep := r_s * 0.72
				bolas.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.96), Vector3(-sep, 0, 0), Vector3.ONE * (r_s * 0.42)))
				bolas.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.96), Vector3(sep, 0, 0), Vector3.ONE * (r_s * 0.42)))
				bolas.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#28f0d4", 0.62), Vector3(-sep, 0, 0), Vector3.ONE * (r_s * 0.62)))
				bolas.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#28f0d4", 0.62), Vector3(sep, 0, 0), Vector3.ONE * (r_s * 0.62)))
				var cord := BoxMesh.new()
				cord.size = Vector3(sep * 2.0, 0.032, 0.032)
				bolas.add_child(_mi(cord, _glow_mat("#6effec", 0.92), Vector3.ZERO))
				bolas.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#e8fff9", 0.55), Vector3.ZERO,
					Vector3(sep * 1.08, 0.08, sep * 1.08), Vector3(PI * 0.5, 0, 0)))
				root.add_child(_light("#28f0d4", 1.6, 3.8))

		"shot":
			var m_shot := Combat.move(s.fighter, s.kind, s.dir)
			var elem: String = m_shot.get("elem", "")
			var r_sh: float = float(s.r)
			if s.spec.get("rock", false) or elem == "stone":
				# BENDER QUARRY BOULDER / QUARRY DROP: faceted rotating jagged boulder + gust-sling comet aura
				var rock := Node3D.new()
				rock.name = "Rock"
				root.add_child(rock)
				var rmat := StandardMaterial3D.new()
				rmat.albedo_color = Color(color)
				rmat.roughness = 0.92
				rmat.metallic = 0.05
				var rmat2 := StandardMaterial3D.new()
				rmat2.albedo_color = Color(color).darkened(0.28)
				rmat2.roughness = 0.96
				rock.add_child(_mi(_mesh_cache.boulder, rmat, Vector3.ZERO, Vector3.ONE * (r_sh * 0.92)))
				rock.add_child(_mi(_mesh_cache.boulder2, rmat2, Vector3(r_sh * 0.22, -r_sh * 0.14, r_sh * 0.16),
					Vector3.ONE * (r_sh * 0.56), Vector3(0.6, 1.1, 0.4)))
				# Subtle glowing mineral vein ring embedded on the stone
				rock.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#e6b667", 0.45), Vector3.ZERO,
					Vector3(r_sh * 0.88, 0.09, r_sh * 0.88), Vector3(0.45, 0.2, 0.35)))
				# Blazing cyan-gold gust-sling comet aura (activates when slung by a gust!)
				var sling_aura := Node3D.new()
				sling_aura.name = "SlingAura"
				sling_aura.visible = false
				root.add_child(sling_aura)
				sling_aura.add_child(_mi(_mesh_cache.cone, _glow_mat("#7cf2ff", 0.72), Vector3(0, 0, -r_sh * 0.38),
					Vector3(r_sh * 1.18, r_sh * 1.9, r_sh * 1.18), Vector3(-PI * 0.5, 0, 0)))
				sling_aura.add_child(_mi(_mesh_cache.cone, _glow_mat("#ffd866", 0.58), Vector3(0, 0, r_sh * 0.95),
					Vector3(r_sh * 1.05, r_sh * 2.4, r_sh * 1.05), Vector3(PI * 0.5, 0, 0)))
				var sr1 := _mi(_mesh_cache.ring, _glow_mat("#6beeff", 0.92), Vector3(0, 0, 0.12),
					Vector3(r_sh * 1.38, 0.18, r_sh * 1.38), Vector3(PI * 0.5, 0, 0))
				sr1.name = "SR1"
				sling_aura.add_child(sr1)
				var sr2 := _mi(_mesh_cache.ring, _glow_mat("#ffd866", 0.88), Vector3(0, 0, 0.55),
					Vector3(r_sh * 1.12, 0.15, r_sh * 1.12), Vector3(PI * 0.5, 0, 0))
				sr2.name = "SR2"
				sling_aura.add_child(sr2)
				sling_aura.add_child(_light("#7cf0ff", 3.0, 6.5))
			elif elem == "rime":
				if s.spec.has("patch"):
					# RIME ROOT: spinning translucent jagged frost-hex crystal core
					var core := Node3D.new()
					core.name = "Spin"
					root.add_child(core)
					core.add_child(_mi(_mesh_cache.boulder, _glow_mat("#d4f6ff", 0.82, false), Vector3.ZERO, Vector3.ONE * (r_sh * 0.78)))
					core.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.96), Vector3.ZERO, Vector3.ONE * (r_sh * 0.40)))
					core.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#6beeff", 0.92, true, true), Vector3.ZERO,
						Vector3(r_sh * 1.18, 0.14, r_sh * 1.18), Vector3(0.4, 0, 0.25)))
					for k in 4:
						var a := k * PI * 0.5
						core.add_child(_mi(_mesh_cache.crystal, _glow_mat("#8ef2ff", 0.88),
							Vector3(cos(a) * r_sh * 0.65, sin(a) * r_sh * 0.65, 0),
							Vector3(r_sh * 0.24, r_sh * 1.05, r_sh * 0.24), Vector3(0, 0, a - PI * 0.5)))
					root.add_child(_light("#7ceeff", 2.2, 5.2))
				else:
					# RIME DART / SLEET FAN: jagged glowing crystalline frost lance
					var lance := Node3D.new()
					lance.name = "Spin"
					root.add_child(lance)
					lance.add_child(_mi(_mesh_cache.crystal, _glow_mat("#ffffff", 0.98), Vector3(0, 0, -0.18),
						Vector3(r_sh * 0.42, 0.88, r_sh * 0.42), Vector3(-PI * 0.5, 0, 0)))
					lance.add_child(_mi(_mesh_cache.crystal, _glow_mat(color, 0.78), Vector3(0, 0, -0.12),
						Vector3(r_sh * 0.72, 1.06, r_sh * 0.72), Vector3(-PI * 0.5, 0, 0)))
					lance.add_child(_mi(_mesh_cache.cone, _glow_mat("#66e4ff", 0.68), Vector3(0, 0, 0.56),
						Vector3(r_sh * 0.52, 0.92, r_sh * 0.52), Vector3(PI * 0.5, 0, 0)))
					for k in 3:
						var a := k * TAU / 3.0
						lance.add_child(_mi(_mesh_cache.crystal, _glow_mat("#e6fbff", 0.90),
							Vector3(cos(a) * r_sh * 0.44, sin(a) * r_sh * 0.44, 0.24),
							Vector3(r_sh * 0.22, 0.46, r_sh * 0.22), Vector3(PI * 0.65, 0, a)))
					root.add_child(_light("#7ceeff", 2.0, 4.6))
			elif elem == "cinder":
				# CINDER ARC / CINDER CURVE: blazing molten fire orb + twisting flame comet
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#fff8dc", 0.98), Vector3.ZERO, Vector3.ONE * (r_sh * 0.46)))
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ff841a", 0.78), Vector3.ZERO, Vector3.ONE * (r_sh * 0.80)))
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ff3800", 0.40), Vector3.ZERO, Vector3.ONE * (r_sh * 1.12)))
				var flames := Node3D.new()
				flames.name = "Spin"
				root.add_child(flames)
				for k in 3:
					var a := k * TAU / 3.0
					var c_t: String = ["#ff5210", "#ff9624", "#ffe47a"][k]
					flames.add_child(_mi(_mesh_cache.cone, _glow_mat(c_t, 0.78),
						Vector3(cos(a) * r_sh * 0.32, sin(a) * r_sh * 0.32, 0.44),
						Vector3(r_sh * 0.38, 0.95 + k * 0.14, r_sh * 0.38), Vector3(PI * 0.5, 0, 0)))
				flames.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#ffd866", 0.82), Vector3(0, 0, 0.10),
					Vector3(r_sh * 1.08, 0.12, r_sh * 1.08), Vector3(PI * 0.5, 0, 0)))
				root.add_child(_light("#ff7a1a", 2.6, 5.8))
			elif elem == "gust":
				# Swirling Gust wind spiral
				var wind := Node3D.new()
				wind.name = "Spin"
				root.add_child(wind)
				wind.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#eafff4", 0.88), Vector3.ZERO, Vector3.ONE * (r_sh * 0.52)))
				wind.add_child(_mi(_mesh_cache.ring, _glow_mat("#6be8b8", 0.88), Vector3(0, 0, -0.10),
					Vector3(r_sh * 1.10, 0.14, r_sh * 1.10), Vector3(PI * 0.5, 0, 0)))
				wind.add_child(_mi(_mesh_cache.ring, _glow_mat("#ffffff", 0.82), Vector3(0, 0, 0.28),
					Vector3(r_sh * 0.86, 0.12, r_sh * 0.86), Vector3(PI * 0.42, 0.3, 0.2)))
				root.add_child(_light("#8ef7cc", 2.0, 4.8))
			elif s.has("charge"):
				# MASTER CAPTAIN GUY's ARC PISTOL: crackling overcharged plasma bolt + spinning electric rings
				var chg := clampf(float(s.get("charge", 0.0)), 0.0, 1.0)
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (r_sh * 0.48)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#5ce8ff", 0.74), Vector3.ZERO, Vector3.ONE * (r_sh * 0.82)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#349eff", 0.34), Vector3.ZERO, Vector3.ONE * (r_sh * 1.12)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#6beeff", 0.70), Vector3(0, 0, 0.45 + chg * 0.35),
					Vector3(r_sh * 0.68, 0.95 + chg * 0.75, r_sh * 0.68), Vector3(PI * 0.5, 0, 0)))
				var arcs := Node3D.new()
				arcs.name = "Arcs"
				root.add_child(arcs)
				var a0 := _mi(_mesh_cache.bolt_ring, _glow_mat("#7ceeff", 0.94, true, true), Vector3.ZERO,
					Vector3.ONE * (r_sh * (1.02 + chg * 0.25)), Vector3(0.4, 0.0, 0.2))
				a0.name = "A0"
				arcs.add_child(a0)
				var a1 := _mi(_mesh_cache.bolt_ring2, _glow_mat("#fff699" if chg > 0.6 else "#ffffff", 0.90, true, true), Vector3.ZERO,
					Vector3.ONE * (r_sh * (0.86 + chg * 0.28)), Vector3(1.3, 0.5, -0.4))
				a1.name = "A1"
				arcs.add_child(a1)
				var al := _light("#5ce8ff", 2.2 + chg * 1.8, 5.0 + chg * 3.0)
				al.name = "Light"
				root.add_child(al)
			elif s.fighter == "captain":
				# MASTER CAPTAIN GUY's BURST CARBINE: high-velocity glowing amber-white tracer slug
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.98), Vector3(0, 0, -0.18),
					Vector3(r_sh * 0.42, r_sh * 0.42, r_sh * 1.15)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#ffaa38", 0.86), Vector3(0, 0, 0.46),
					Vector3(r_sh * 0.58, 1.38, r_sh * 0.58), Vector3(PI * 0.5, 0, 0)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#fff4cc", 0.92), Vector3(0, 0, 0.22),
					Vector3(r_sh * 0.30, 0.92, r_sh * 0.30), Vector3(PI * 0.5, 0, 0)))
				root.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#ff9428", 0.78), Vector3(0, 0, -0.06),
					Vector3(r_sh * 0.92, 0.10, r_sh * 0.92), Vector3(PI * 0.5, 0, 0)))
				root.add_child(_light("#ffb44a", 1.8, 4.0))
			else:
				# Fallback glowing streak
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffffff", 0.95), Vector3.ZERO, Vector3.ONE * (r_sh * 0.55)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat(color, 0.72), Vector3(0, 0, 0.42),
					Vector3(r_sh * 0.62, 0.95, r_sh * 0.62), Vector3(PI * 0.5, 0, 0)))

		"pillar":                                   # BENDER's QUARRY PILLAR: cracked-earth rune warning + layered jagged stone monolith
			var r_p: float = float(s.r)
			var h_p: float = float(s.spec.height)
			# 1. Layered jagged stone monolith (pivoted at floor y=0 so scale.y erupts cleanly upward!)
			var col := Node3D.new()
			col.name = "Column"
			root.add_child(col)
			var st_main := StandardMaterial3D.new()
			st_main.albedo_color = Color(color)
			st_main.roughness = 0.94
			var st_dark := StandardMaterial3D.new()
			st_dark.albedo_color = Color(color).darkened(0.32)
			st_dark.roughness = 0.96
			var st_hi := StandardMaterial3D.new()
			st_hi.albedo_color = Color(color).lightened(0.10)
			st_hi.roughness = 0.88
			# Rugged broad hexagonal base plinth
			var base_cyl := CylinderMesh.new()
			base_cyl.top_radius = r_p * 0.84
			base_cyl.bottom_radius = r_p * 1.08
			base_cyl.height = h_p * 0.24
			base_cyl.radial_segments = 6
			col.add_child(_mi(base_cyl, st_dark, Vector3(0, h_p * 0.12, 0)))
			# Main tapered hexagonal chiseled stone monolith shaft
			var shaft := CylinderMesh.new()
			shaft.top_radius = r_p * 0.62
			shaft.bottom_radius = r_p * 0.86
			shaft.height = h_p * 0.84
			shaft.radial_segments = 6
			col.add_child(_mi(shaft, st_main, Vector3(0, h_p * 0.48, 0)))
			# Jagged faceted crown slabs
			col.add_child(_mi(_mesh_cache.boulder, st_hi, Vector3(0, h_p * 0.88, 0), Vector3(r_p * 0.72, h_p * 0.18, r_p * 0.72)))
			# 4 protruding angled jagged stone ribs + glowing earthen fracture seams
			for k in 4:
				var a := k * PI * 0.5 + 0.35
				var rh := h_p * (0.48 + 0.14 * float(k % 2))
				col.add_child(_mi(_mesh_cache.crystal, st_dark,
					Vector3(cos(a) * r_p * 0.56, rh * 0.46, sin(a) * r_p * 0.56),
					Vector3(r_p * 0.36, rh, r_p * 0.36), Vector3(sin(a) * 0.18, a, -cos(a) * 0.18)))
				# Glowing amber earth-vein seam running up the monolith
				var seam := BoxMesh.new()
				seam.size = Vector3(0.055, h_p * 0.72, 0.055)
				col.add_child(_mi(seam, _glow_mat("#ffbe55", 0.85),
					Vector3(cos(a + 0.4) * r_p * 0.72, h_p * 0.46, sin(a + 0.4) * r_p * 0.72),
					Vector3.ONE, Vector3(0, a, 0.06)))
			# 2. Glowing cracked-earth warning rune ring on the floor
			var warn := Node3D.new()
			warn.name = "Mark"
			warn.position.y = 0.035
			root.add_child(warn)
			var w_out := _mi(_mesh_cache.hex_ring, _glow_mat("#ffbe55", 0.92, true, true), Vector3.ZERO, Vector3(r_p + 0.24, 0.14, r_p + 0.24))
			w_out.name = "OuterRing"
			warn.add_child(w_out)
			var w_in := _mi(_mesh_cache.hex_ring, _glow_mat("#ff8424", 0.82, true, true), Vector3(0, 0.01, 0), Vector3(r_p * 0.64, 0.10, r_p * 0.64))
			w_in.name = "InnerRing"
			warn.add_child(w_in)
			var crack_m := BoxMesh.new()
			crack_m.size = Vector3((r_p + 0.15) * 2.0, 0.02, 0.055)
			for k in 3:
				warn.add_child(_mi(crack_m, _glow_mat("#ffd47a", 0.86), Vector3(0, 0.012, 0), Vector3.ONE, Vector3(0, k * PI / 3.0, 0)))
			warn.add_child(_mi(_mesh_cache.hex_disc, _glow_mat("#b86224", 0.38, false), Vector3(0, -0.01, 0), Vector3(r_p + 0.16, 0.6, r_p + 0.16)))
			warn.add_child(_light("#ffa838", 2.0, 4.6))

		"patch":                                    # BENDER's RIME ROOT ice patch: shimmering translucent crystalline frost-hex field
			var r_i: float = float(s.r)
			var slab := _mi(_mesh_cache.hex_disc, _glow_mat("#aeeeff", 0.44, false), Vector3(0, 0.015, 0), Vector3(r_i, 0.9, r_i))
			slab.name = "Slab"
			root.add_child(slab)
			root.add_child(_mi(_mesh_cache.hex_disc, _glow_mat("#e6fbff", 0.34, true), Vector3(0, 0.048, 0), Vector3(r_i * 0.72, 0.5, r_i * 0.72)))
			var rim := _mi(_mesh_cache.hex_ring, _glow_mat("#8ef4ff", 0.90, true, true), Vector3(0, 0.052, 0), Vector3(r_i, 0.12, r_i))
			rim.name = "Rim"
			root.add_child(rim)
			var inner_hex := _mi(_mesh_cache.hex_ring, _glow_mat("#d8faff", 0.72, true, true), Vector3(0, 0.056, 0), Vector3(r_i * 0.56, 0.08, r_i * 0.56), Vector3(0, PI / 6.0, 0))
			inner_hex.name = "InnerHex"
			root.add_child(inner_hex)
			# Crisp geometric frost lattice ribs + perimeter crystalline ice clusters
			var rib_m := BoxMesh.new()
			rib_m.size = Vector3(r_i * 1.92, 0.018, 0.042)
			for k in 3:
				root.add_child(_mi(rib_m, _glow_mat("#e6fbff", 0.68), Vector3(0, 0.055, 0), Vector3.ONE, Vector3(0, k * PI / 3.0, 0)))
			for k in 6:
				var a := k * TAU / 6.0
				var p_c := Vector3(cos(a) * r_i * 0.86, 0.08, sin(a) * r_i * 0.86)
				root.add_child(_mi(_mesh_cache.crystal, _glow_mat("#d8f8ff", 0.80, false), p_c,
					Vector3(0.11, 0.24 + 0.08 * float(k % 2), 0.11), Vector3(sin(a) * 0.42, a, -cos(a) * 0.42)))
			var pl := _light("#8ef0ff", 1.4, 4.4)
			pl.position = Vector3(0, 0.35, 0)
			root.add_child(pl)

		"burst" when s.spec.get("cube", false):     # CUBE GUY's CUBE DROP / BURROW DASH: seismic golden-stone shockwave
			var r_c: float = float(s.r)
			var floor_y := -float(s.spec.get("up", 0.0)) + 0.05
			var core := Node3D.new()
			core.name = "CoreBox"
			root.add_child(core)
			var bm_in := BoxMesh.new()
			bm_in.size = Vector3.ONE * (r_c * 0.72)
			core.add_child(_mi(bm_in, _glow_mat("#fff4c4", 0.72)))
			var bm_out := BoxMesh.new()
			bm_out.size = Vector3.ONE * (r_c * 1.12)
			core.add_child(_mi(bm_out, _glow_mat(color, 0.44)))
			# Nested beveled square seismic shockwave rings surging along the ground
			var r1 := _mi(_mesh_cache.square_ring, _glow_mat("#ffd866", 0.94, true, true), Vector3(0, floor_y, 0), Vector3(r_c * 1.05, 0.28, r_c * 1.05))
			r1.name = "Ring1"
			root.add_child(r1)
			var r2 := _mi(_mesh_cache.square_ring, _glow_mat(color, 0.84, true, true), Vector3(0, floor_y + 0.12, 0), Vector3(r_c * 0.78, 0.22, r_c * 0.78), Vector3(0, PI * 0.25, 0))
			r2.name = "Ring2"
			root.add_child(r2)
			root.add_child(_light("#ffb838", 3.6, 7.8))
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

		"burst":                                    # ARCANE POP / MANA BURST / BLAST-OFF / GALE HOP / QUARRY SLAM / ORBITAL DROP
			var m_b := Combat.move(s.fighter, s.kind, s.dir)
			var b_elem: String = m_b.get("elem", "")
			var r_b: float = float(s.r)
			if b_elem == "gust":
				# BENDER's GALE HOP takeoff gust: swirling jade-white concentric wind rings
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#eafff4", 0.72), Vector3.ZERO, Vector3(r_b * 0.58, r_b * 0.24, r_b * 0.58)))
				var r1 := _mi(_mesh_cache.ring, _glow_mat("#5ee8b5", 0.92), Vector3.ZERO, Vector3(r_b * 1.08, 0.20, r_b * 1.08))
				r1.name = "Ring1"
				root.add_child(r1)
				var r2 := _mi(_mesh_cache.ring_thin, _glow_mat("#ffffff", 0.86), Vector3(0, 0.16, 0), Vector3(r_b * 0.84, 0.14, r_b * 0.84), Vector3(0.22, 0.3, -0.18))
				r2.name = "Ring2"
				root.add_child(r2)
				root.add_child(_light("#7cf5c8", 2.8, 6.2))
			elif b_elem == "stone":
				# BENDER's QUARRY SLAM shockwave: earthen amber-stone hex shockwave rings + jagged spikes
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffe4a8", 0.78), Vector3.ZERO, Vector3(r_b * 0.52, r_b * 0.28, r_b * 0.52)))
				var r1 := _mi(_mesh_cache.hex_ring, _glow_mat("#ffbe55", 0.92, true, true), Vector3.ZERO, Vector3(r_b * 1.05, 0.24, r_b * 1.05))
				r1.name = "Ring1"
				root.add_child(r1)
				var r2 := _mi(_mesh_cache.hex_ring, _glow_mat("#c9945a", 0.82, true, true), Vector3(0, 0.12, 0), Vector3(r_b * 0.80, 0.18, r_b * 0.80), Vector3(0, PI / 6.0, 0))
				r2.name = "Ring2"
				root.add_child(r2)
				root.add_child(_light("#ffae4a", 3.2, 7.0))
			elif s.fighter == "captain":
				# MASTER CAPTAIN GUY's ORBITAL DROP shockwave: tactical plasma orange & cyan hex shockwaves
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.96), Vector3.ZERO, Vector3.ONE * (r_b * 0.44)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ff9438", 0.62), Vector3.ZERO, Vector3.ONE * (r_b * 0.82)))
				var r1 := _mi(_mesh_cache.hex_ring, _glow_mat("#5ce8ff", 0.92, true, true), Vector3.ZERO, Vector3(r_b * 1.12, 0.22, r_b * 1.12))
				r1.name = "Ring1"
				root.add_child(r1)
				var r2 := _mi(_mesh_cache.ring, _glow_mat("#ff8c24", 0.88), Vector3(0, 0.14, 0), Vector3(r_b * 0.92, 0.18, r_b * 0.92), Vector3(0.28, 0.2, -0.22))
				r2.name = "Ring2"
				root.add_child(r2)
				root.add_child(_light("#ff9c38", 3.6, 7.8))
			elif s.fighter == "gambler":
				# RESTLESS GAMBLER's KICKSLAM shockwave: velvet crimson & jackpot gold rings
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#fff6d6", 0.96), Vector3.ZERO, Vector3.ONE * (r_b * 0.40)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ff2244", 0.58), Vector3.ZERO, Vector3.ONE * (r_b * 0.78)))
				var r1 := _mi(_mesh_cache.ring, _glow_mat("#ffd24a", 0.94), Vector3.ZERO, Vector3(r_b * 1.12, 0.22, r_b * 1.12))
				r1.name = "Ring1"
				root.add_child(r1)
				var r2 := _mi(_mesh_cache.ring, _glow_mat("#ff3355", 0.88), Vector3(0, 0.14, 0), Vector3(r_b * 0.88, 0.18, r_b * 0.88), Vector3(0.26, 0.2, -0.22))
				r2.name = "Ring2"
				root.add_child(r2)
				root.add_child(_light("#ffd24a", 3.6, 7.8))
			else:
				var fiery := color == "#ffb35a"
				var accent := "#ff6b1a" if fiery else "#66ecff"
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (r_b * 0.42)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat(color, 0.68), Vector3.ZERO, Vector3.ONE * (r_b * 0.78)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat(accent, 0.32), Vector3.ZERO, Vector3.ONE * (r_b * 1.04)))
				var r1 := _mi(_mesh_cache.ring, _glow_mat(accent, 0.9), Vector3.ZERO, Vector3(r_b * 1.15, 0.18, r_b * 1.15))
				r1.name = "Ring1"
				root.add_child(r1)
				var r2 := _mi(_mesh_cache.ring, _glow_mat(color, 0.82), Vector3.ZERO, Vector3(r_b * 0.92, 0.16, r_b * 0.92), Vector3(PI * 0.42, 0.3, 0.2))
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

		"chips":                                    # RESTLESS GAMBLER's POKER CHIPS: sculpted spinning casino poker chip
			var r_ch: float = float(s.r)
			var spin_c := Node3D.new()
			spin_c.name = "Spin"
			root.add_child(spin_c)
			var chip_idx: int = int(s.get("chip_idx", 1))
			var rim_hex: String = "#d91e3a" if chip_idx != 1 else "#c41634"
			var rim_mat := StandardMaterial3D.new()
			rim_mat.albedo_color = Color(rim_hex)
			rim_mat.metallic = 0.25
			rim_mat.roughness = 0.32
			rim_mat.emission_enabled = true
			rim_mat.emission = Color("#ff2244")
			rim_mat.emission_energy_multiplier = 0.48
			var ivory_mat := StandardMaterial3D.new()
			ivory_mat.albedo_color = Color("#fff8e6")
			ivory_mat.roughness = 0.28
			ivory_mat.emission_enabled = true
			ivory_mat.emission = Color("#fff2cc")
			ivory_mat.emission_energy_multiplier = 0.38
			var gold_mat := StandardMaterial3D.new()
			gold_mat.albedo_color = Color("#ffd24a")
			gold_mat.metallic = 0.85
			gold_mat.roughness = 0.20
			gold_mat.emission_enabled = true
			gold_mat.emission = Color("#ffb828")
			gold_mat.emission_energy_multiplier = 0.65
			var disc_r: float = r_ch * 0.96
			var disc_h: float = maxf(0.065, r_ch * 0.22)
			# Crimson main casino chip disc
			spin_c.add_child(_mi(_mesh_cache.chip_cyl, rim_mat, Vector3.ZERO, Vector3(disc_r, disc_h, disc_r)))
			# 6 crisp ivory casino edge stripes inlaid around the circumference
			var stripe_m := BoxMesh.new()
			stripe_m.size = Vector3(disc_r * 2.04, disc_h * 1.04, disc_r * 0.26)
			for k: int in 3:
				spin_c.add_child(_mi(stripe_m, ivory_mat, Vector3.ZERO, Vector3.ONE, Vector3(0.0, float(k) * PI / 3.0, 0.0)))
			# Recessed golden trim ring + inner ivory face medallion + glowing center diamond suit
			spin_c.add_child(_mi(_mesh_cache.chip_cyl, gold_mat, Vector3.ZERO, Vector3(disc_r * 0.72, disc_h * 1.12, disc_r * 0.72)))
			spin_c.add_child(_mi(_mesh_cache.chip_cyl, ivory_mat, Vector3.ZERO, Vector3(disc_r * 0.56, disc_h * 1.22, disc_r * 0.56)))
			spin_c.add_child(_mi(_mesh_cache.spark, _glow_mat("#ffd24a", 0.96), Vector3.ZERO,
				Vector3(disc_r * 0.34, disc_h * 1.38, disc_r * 0.34), Vector3(0.0, PI * 0.25, 0.0)))
			# Luminous golden rim halo for fast-motion clarity
			spin_c.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#ffd24a", 0.82), Vector3.ZERO, Vector3(disc_r * 1.12, 0.08, disc_r * 1.12)))
			if chip_idx == 1:
				root.add_child(_light("#ffd24a", 1.8, 4.2))

		"slot":                                     # RESTLESS GAMBLER's SLOT MACHINE: holographic 3-reel arcade cabinet
			_build_slot_visual(root, s)

		"cardsplash":                               # RESTLESS GAMBLER's CARD SPLASH: upward exploding fountain of 12 playing cards
			var r_cs: float = float(s.r)
			var cards_n := Node3D.new()
			cards_n.name = "Cards"
			root.add_child(cards_n)
			var card_list: Array[Dictionary] = []
			var iv_mat := _glow_mat("#fff8ea", 0.95, false)
			var gold_trim := _glow_mat("#ffd24a", 0.94, true)
			var crim_suit := _glow_mat("#ff2244", 0.96, true)
			var gold_suit := _glow_mat("#ffbe28", 0.96, true)
			for k: int in 12:
				var a: float = float(k) * TAU / 12.0 + float(k % 3) * 0.14
				var c_root := Node3D.new()
				c_root.name = "C%d" % k
				c_root.add_child(_mi(_mesh_cache.card, iv_mat))
				c_root.add_child(_mi(_mesh_cache.card, gold_trim, Vector3.ZERO, Vector3(1.08, 1.06, 0.65)))
				var suit_m: Material = crim_suit if k % 2 == 0 else gold_suit
				c_root.add_child(_mi(_mesh_cache.spark, suit_m, Vector3(0.0, 0.0, 0.011), Vector3(0.10, 0.10, 0.008), Vector3(0.0, 0.0, PI * 0.25)))
				c_root.add_child(_mi(_mesh_cache.spark, suit_m, Vector3(0.0, 0.0, -0.011), Vector3(0.10, 0.10, 0.008), Vector3(0.0, 0.0, PI * 0.25)))
				cards_n.add_child(c_root)
				card_list.append({
					"dir": Vector3(cos(a), 0.0, sin(a)),
					"rad": r_cs * (0.45 + 0.50 * float((k * 5) % 4) / 3.0),
					"up_h": 1.65 + 0.42 * float(k % 4),
					"spin": Vector3(10.0 + float(k % 3) * 4.5, 13.0 + float(k % 4) * 3.5, 8.0 + float(k % 2) * 6.0),
					"phase": float(k) * 0.55,
				})
			s._cards = card_list
			var r1 := _mi(_mesh_cache.ring, _glow_mat("#ffd24a", 0.94), Vector3(0.0, -0.35, 0.0), Vector3(r_cs * 0.45, 0.22, r_cs * 0.45))
			r1.name = "Ring1"
			root.add_child(r1)
			var r2 := _mi(_mesh_cache.ring_thin, _glow_mat("#ff3355", 0.86), Vector3(0.0, 0.05, 0.0), Vector3(r_cs * 0.35, 0.16, r_cs * 0.35))
			r2.name = "Ring2"
			root.add_child(r2)
			var core_f := _mi(_mesh_cache.sphere_lo, _glow_mat("#fff0b5", 0.72), Vector3(0.0, 0.1, 0.0), Vector3(r_cs * 0.32, r_cs * 0.55, r_cs * 0.32))
			core_f.name = "Flash"
			root.add_child(core_f)
			var l_cs := _light("#ffd24a", 3.4, 7.2)
			l_cs.name = "Light"
			root.add_child(l_cs)

		"cardboom":                                 # RESTLESS GAMBLER's CARD EXPLOSION: 360° detonation of 16 razor cards
			var r_cb: float = float(s.r)
			var cards_b := Node3D.new()
			cards_b.name = "Cards"
			root.add_child(cards_b)
			var boom_cards: Array[Dictionary] = []
			var iv_b := _glow_mat("#fff8ec", 0.96, false)
			var edge_crim := _glow_mat("#ff2244", 0.96, true)
			var edge_gold := _glow_mat("#ffd24a", 0.96, true)
			for k: int in 16:
				var az: float = float(k) * TAU / 16.0
				var el: float = -0.32 + 0.64 * float(k % 4) / 3.0
				var dir3 := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el)).normalized()
				var c_root := Node3D.new()
				c_root.name = "C%d" % k
				c_root.add_child(_mi(_mesh_cache.card, iv_b, Vector3.ZERO, Vector3(1.18, 1.18, 1.0)))
				c_root.add_child(_mi(_mesh_cache.card, edge_crim if k % 2 == 0 else edge_gold, Vector3.ZERO, Vector3(1.34, 1.30, 0.70)))
				c_root.add_child(_mi(_mesh_cache.spark, edge_gold if k % 2 == 0 else edge_crim, Vector3(0.0, 0.0, 0.013),
					Vector3(0.11, 0.11, 0.008), Vector3(0.0, 0.0, PI * 0.25)))
				cards_b.add_child(c_root)
				boom_cards.append({
					"dir": dir3,
					"dist": r_cb * (0.95 + 0.26 * float(k % 3) / 2.0),
					"spin": Vector3(16.0 + float(k % 3) * 5.0, 22.0 + float(k % 4) * 4.0, 14.0),
				})
			s._cards = boom_cards
			# Double crimson/gold expanding shockwave rings + vertical cross-ring
			var br1 := _mi(_mesh_cache.ring, _glow_mat("#ffd24a", 0.96), Vector3.ZERO, Vector3(r_cb * 0.4, 0.28, r_cb * 0.4))
			br1.name = "Ring1"
			root.add_child(br1)
			var br2 := _mi(_mesh_cache.ring, _glow_mat("#ff2244", 0.92), Vector3.ZERO, Vector3(r_cb * 0.35, 0.24, r_cb * 0.35), Vector3(0.45, 0.2, -0.35))
			br2.name = "Ring2"
			root.add_child(br2)
			# Bright central flash dome
			var flash_b := Node3D.new()
			flash_b.name = "Flash"
			flash_b.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.98), Vector3.ZERO, Vector3.ONE * (r_cb * 0.34)))
			flash_b.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffd24a", 0.72), Vector3.ZERO, Vector3.ONE * (r_cb * 0.62)))
			flash_b.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ff2244", 0.38), Vector3.ZERO, Vector3.ONE * (r_cb * 0.92)))
			root.add_child(flash_b)
			var l_cb := _light("#ffaa28", 5.2, 11.0)
			l_cb.name = "Light"
			root.add_child(l_cb)

		"roulette":                                 # RESTLESS GAMBLER's ROULETTE TABLE: warning target ring + huge spinning casino table
			_build_roulette_visual(root, s)

		"rr_shot":                                  # RESTLESS GAMBLER's RUSSIAN ROULETTE: blank click vs blinding live magnum blast
			var is_live: bool = bool(s.get("live_round", false))
			var r_rr: float = float(s.r)
			if not is_live:
				# Blank / CLICK: tiny snappy silver-white tracer pellet
				root.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#f4f7fc", 0.94), Vector3(0.0, 0.0, -0.06),
					Vector3(r_rr * 0.42, r_rr * 0.42, r_rr * 0.95)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#c2cddb", 0.68), Vector3(0.0, 0.0, 0.24),
					Vector3(r_rr * 0.34, 0.56, r_rr * 0.34), Vector3(PI * 0.5, 0.0, 0.0)))
			else:
				# LIVE ROUND / BANG!: blazing golden core slug + crimson-gold energy lance + 3 spiraling gold rings + flickering light
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffffff", 0.99), Vector3(0.0, 0.0, -0.24),
					Vector3(r_rr * 0.56, r_rr * 0.56, r_rr * 1.45)))
				root.add_child(_mi(_mesh_cache.sphere, _glow_mat("#ffd24a", 0.84), Vector3(0.0, 0.0, -0.18),
					Vector3(r_rr * 0.88, r_rr * 0.88, r_rr * 1.85)))
				# Elongated crimson-gold energy lance (tip pointing -Z, plasma wake trailing +Z)
				root.add_child(_mi(_mesh_cache.crystal, _glow_mat("#fff4cc", 0.96), Vector3(0.0, 0.0, -0.42),
					Vector3(r_rr * 0.48, 1.15, r_rr * 0.48), Vector3(-PI * 0.5, 0.0, 0.0)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#ff2244", 0.82), Vector3(0.0, 0.0, 0.68),
					Vector3(r_rr * 0.84, 2.35, r_rr * 0.84), Vector3(PI * 0.5, 0.0, 0.0)))
				root.add_child(_mi(_mesh_cache.cone, _glow_mat("#ffd24a", 0.92), Vector3(0.0, 0.0, 0.42),
					Vector3(r_rr * 0.44, 1.75, r_rr * 0.44), Vector3(PI * 0.5, 0.0, 0.0)))
				# 3 spiraling golden shockwave rings along the magnum lance
				var rr_rings := Node3D.new()
				rr_rings.name = "Rings"
				root.add_child(rr_rings)
				for k: int in 3:
					var rk := _mi(_mesh_cache.ring, _glow_mat("#ffd24a" if k != 1 else "#ff3355", 0.92),
						Vector3(0.0, 0.0, -0.28 + float(k) * 0.48),
						Vector3(r_rr * (1.25 - float(k) * 0.14), 0.16, r_rr * (1.25 - float(k) * 0.14)),
						Vector3(PI * 0.5 + 0.18 * float(k - 1), 0.0, float(k) * 1.1))
					rk.name = "R%d" % k
					rr_rings.add_child(rk)
				var rr_l := _light("#ffae28", 4.6, 9.2)
				rr_l.name = "Light"
				root.add_child(rr_l)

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


## RESTLESS GAMBLER's floating holographic 3-Reel Slot Machine cabinet.
func _build_slot_visual(root: Node3D, s: Dictionary) -> void:
	root.rotation.y = float(s.yaw)
	var cab := Node3D.new()
	cab.name = "Cabinet"
	root.add_child(cab)

	var body_dark := _glow_mat("#2a0612", 0.86, false)
	var body_crimson := _glow_mat("#d91e3a", 0.78, false)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd24a")
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#ffae24")
	gold_mat.emission_energy_multiplier = 0.78

	# Main ornate arcade cabinet silhouette (body + gold side trim pillars + arched marquee crown + coin tray)
	var main_box := BoxMesh.new()
	main_box.size = Vector3(1.18, 1.06, 0.54)
	cab.add_child(_mi(main_box, body_crimson, Vector3(0.0, 0.0, 0.0)))
	var win_back := BoxMesh.new()
	win_back.size = Vector3(0.98, 0.46, 0.42)
	cab.add_child(_mi(win_back, body_dark, Vector3(0.0, 0.06, -0.10)))
	# Left & right golden trim pillars
	var pillar_m := BoxMesh.new()
	pillar_m.size = Vector3(0.11, 1.14, 0.60)
	cab.add_child(_mi(pillar_m, gold_mat, Vector3(-0.60, 0.0, 0.0)))
	cab.add_child(_mi(pillar_m, gold_mat, Vector3(0.60, 0.0, 0.0)))
	# Top marquee crown & bottom gold coin tray
	var crown_m := BoxMesh.new()
	crown_m.size = Vector3(1.30, 0.16, 0.62)
	cab.add_child(_mi(crown_m, gold_mat, Vector3(0.0, 0.58, 0.0)))
	var crown_glow := BoxMesh.new()
	crown_glow.size = Vector3(0.96, 0.12, 0.64)
	cab.add_child(_mi(crown_glow, _glow_mat("#ff3355", 0.92), Vector3(0.0, 0.58, 0.0)))
	var tray_m := BoxMesh.new()
	tray_m.size = Vector3(1.26, 0.18, 0.70)
	cab.add_child(_mi(tray_m, gold_mat, Vector3(0.0, -0.56, -0.05)))

	# 3 spinning glowing reels (gold / crimson 7 / cyan / emerald symbol bands)
	var reel_cols: Array[String] = ["#ffd24a", "#ff2244", "#38f0ff", "#28f07c"]
	var band_m := BoxMesh.new()
	band_m.size = Vector3(0.24, 0.10, 0.04)
	for r_idx: int in 3:
		var reel := Node3D.new()
		reel.name = "Reel%d" % r_idx
		reel.position = Vector3(-0.30 + float(r_idx) * 0.30, 0.06, -0.14)
		cab.add_child(reel)
		reel.add_child(_mi(_mesh_cache.chip_cyl, _glow_mat("#fff8e6", 0.92, false), Vector3.ZERO,
			Vector3(0.19, 0.25, 0.19), Vector3(0.0, 0.0, PI * 0.5)))
		for b_idx: int in 4:
			var ang: float = float(b_idx) * PI * 0.5 + float(r_idx) * 0.4
			var bcol: String = reel_cols[(b_idx + r_idx) % 4]
			reel.add_child(_mi(band_m, _glow_mat(bcol, 0.96),
				Vector3(0.0, sin(ang) * 0.195, cos(ang) * 0.195), Vector3.ONE, Vector3(-ang, 0.0, 0.0)))

	# Glowing horizontal golden payline bar across the 3 reels (front and back so visible from all angles)
	var pay_m := BoxMesh.new()
	pay_m.size = Vector3(1.02, 0.028, 0.025)
	cab.add_child(_mi(pay_m, _glow_mat("#ffe066", 0.92), Vector3(0.0, 0.06, -0.35)))
	cab.add_child(_mi(pay_m, _glow_mat("#ffe066", 0.92), Vector3(0.0, 0.06, 0.29)))

	# Right-side casino pull-lever arm
	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = Vector3(0.68, -0.12, 0.0)
	cab.add_child(lever)
	var shaft_m := BoxMesh.new()
	shaft_m.size = Vector3(0.055, 0.52, 0.055)
	lever.add_child(_mi(shaft_m, gold_mat, Vector3(0.06, 0.26, 0.0), Vector3.ONE, Vector3(0.0, 0.0, -0.18)))
	lever.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ff2244", 0.98), Vector3(0.11, 0.54, 0.0), Vector3.ONE * 0.11))

	# Top Jackpot Beacon Bulb (flashes wildly!)
	var beacon := Node3D.new()
	beacon.name = "Beacon"
	beacon.position = Vector3(0.0, 0.80, 0.0)
	cab.add_child(beacon)
	beacon.add_child(_mi(_mesh_cache.chip_cyl, gold_mat, Vector3(0.0, -0.10, 0.0), Vector3(0.18, 0.10, 0.18)))
	var bulb := _mi(_mesh_cache.sphere_lo, _glow_mat("#ffe878", 0.98), Vector3.ZERO, Vector3(0.18, 0.22, 0.18))
	bulb.name = "Bulb"
	beacon.add_child(bulb)
	var flare := _mi(_mesh_cache.ring_thin, _glow_mat("#ffd24a", 0.90), Vector3.ZERO, Vector3(0.36, 0.10, 0.36))
	flare.name = "Flare"
	beacon.add_child(flare)
	var bl := _light("#ffd24a", 3.2, 6.8)
	bl.name = "BeaconLight"
	beacon.add_child(bl)

	# Holographic emitter ring underneath the floating cabinet
	var holo_r := _mi(_mesh_cache.ring_thin, _glow_mat("#ffd24a", 0.82), Vector3(0.0, -0.78, 0.0), Vector3(0.76, 0.10, 0.76))
	holo_r.name = "HoloRing"
	root.add_child(holo_r)


## RESTLESS GAMBLER's ROULETTE TABLE: warning target ring on stage + huge sculpted spinning casino table overhead.
func _build_roulette_visual(root: Node3D, s: Dictionary) -> void:
	var tr: float = maxf(float(s.r), 1.35)

	# 1. Huge Sculpted Spinning Casino Roulette Table
	var tbl := Node3D.new()
	tbl.name = "Table"
	root.add_child(tbl)

	var mahog_mat := StandardMaterial3D.new()
	mahog_mat.albedo_color = Color("#421910")
	mahog_mat.roughness = 0.42
	mahog_mat.metallic = 0.18
	var mahog_hi := StandardMaterial3D.new()
	mahog_hi.albedo_color = Color("#632518")
	mahog_hi.roughness = 0.36
	mahog_hi.metallic = 0.22
	var felt_mat := StandardMaterial3D.new()
	felt_mat.albedo_color = Color("#0d7a42")
	felt_mat.roughness = 0.86
	felt_mat.emission_enabled = true
	felt_mat.emission = Color("#0c5e32")
	felt_mat.emission_energy_multiplier = 0.35
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#f0be42")
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#ffbe32")
	gold_mat.emission_energy_multiplier = 0.55

	# Dark mahogany round/octagonal outer table base & raised bumper rim
	tbl.add_child(_mi(_mesh_cache.chip_cyl, mahog_mat, Vector3(0.0, 0.0, 0.0), Vector3(tr * 1.06, 0.36, tr * 1.06)))
	tbl.add_child(_mi(_mesh_cache.ring, mahog_hi, Vector3(0.0, 0.18, 0.0), Vector3(tr * 1.04, 0.28, tr * 1.04)))
	tbl.add_child(_mi(_mesh_cache.ring_thin, gold_mat, Vector3(0.0, 0.22, 0.0), Vector3(tr * 1.08, 0.16, tr * 1.08)))
	# Emerald felt top & glowing gold under-rim (so looking up from below reads unmistakably!)
	tbl.add_child(_mi(_mesh_cache.chip_cyl, felt_mat, Vector3(0.0, 0.16, 0.0), Vector3(tr * 0.90, 0.12, tr * 0.90)))
	tbl.add_child(_mi(_mesh_cache.ring, _glow_mat("#ffd24a", 0.90), Vector3(0.0, -0.20, 0.0), Vector3(tr * 0.96, 0.14, tr * 0.96)))
	tbl.add_child(_mi(_mesh_cache.chip_cyl, _glow_mat("#0e8c4c", 0.55, false), Vector3(0.0, -0.19, 0.0), Vector3(tr * 0.84, 0.04, tr * 0.84)))

	# Spinning roulette wheel bowl: alternating red/black pockets + emerald 0 + golden central turret
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0.0, 0.24, 0.0)
	tbl.add_child(wheel)
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color("#d91e3a")
	red_mat.roughness = 0.35
	red_mat.emission_enabled = true
	red_mat.emission = Color("#ff2244")
	red_mat.emission_energy_multiplier = 0.45
	var blk_mat := StandardMaterial3D.new()
	blk_mat.albedo_color = Color("#16171e")
	blk_mat.roughness = 0.35
	var zero_mat := _glow_mat("#1ce878", 0.96)
	var pocket_m := BoxMesh.new()
	pocket_m.size = Vector3(tr * 0.24, 0.08, tr * 0.22)
	var fret_m := BoxMesh.new()
	fret_m.size = Vector3(0.03, 0.10, tr * 0.56)
	for k: int in 12:
		var a: float = float(k) * TAU / 12.0
		var pmat: Material = zero_mat if k == 0 else (red_mat if k % 2 == 1 else blk_mat)
		wheel.add_child(_mi(pocket_m, pmat,
			Vector3(cos(a) * tr * 0.56, 0.02, sin(a) * tr * 0.56), Vector3.ONE, Vector3(0.0, -a, 0.0)))
	for k: int in 6:
		wheel.add_child(_mi(fret_m, gold_mat, Vector3(0.0, 0.03, 0.0), Vector3.ONE, Vector3(0.0, float(k) * PI / 6.0, 0.0)))
	# Golden central spinner turret + 4 cross-handles
	wheel.add_child(_mi(_mesh_cache.chip_cyl, gold_mat, Vector3(0.0, 0.12, 0.0), Vector3(tr * 0.28, 0.22, tr * 0.28)))
	wheel.add_child(_mi(_mesh_cache.cone, gold_mat, Vector3(0.0, 0.32, 0.0), Vector3(tr * 0.18, 0.28, tr * 0.18)))
	var handle_m := BoxMesh.new()
	handle_m.size = Vector3(tr * 0.52, 0.055, 0.055)
	for k: int in 2:
		wheel.add_child(_mi(handle_m, gold_mat, Vector3(0.0, 0.36, 0.0), Vector3.ONE, Vector3(0.0, float(k) * PI * 0.5, 0.0)))
	for k: int in 4:
		var a: float = float(k) * PI * 0.5
		wheel.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#ffe478", 0.96),
			Vector3(cos(a) * tr * 0.26, 0.36, sin(a) * tr * 0.26), Vector3.ONE * 0.075))

	# Orbiting Ivory Ball counter-spinning on the outer wheel track
	var ball_pivot := Node3D.new()
	ball_pivot.name = "BallPivot"
	ball_pivot.position = Vector3(0.0, 0.30, 0.0)
	tbl.add_child(ball_pivot)
	ball_pivot.add_child(_mi(_mesh_cache.sphere_lo, _glow_mat("#fffdf0", 0.99), Vector3(tr * 0.74, 0.0, 0.0), Vector3.ONE * 0.11))

	var dl := _light("#ffd24a", 3.0, 7.5)
	dl.position = Vector3(0.0, -0.45, 0.0)
	tbl.add_child(dl)

	# 2. Pulsing Crimson-Gold Casino Warning Target Ring on the ground/stage
	var warn := Node3D.new()
	warn.name = "WarnMark"
	warn.top_level = true
	warn.position = (s.base as Vector3) + Vector3(0.0, 0.05, 0.0)
	root.add_child(warn)
	var w_out := _mi(_mesh_cache.ring, _glow_mat("#ffd24a", 0.94), Vector3.ZERO, Vector3(tr * 1.08, 0.16, tr * 1.08))
	w_out.name = "OuterRing"
	warn.add_child(w_out)
	var w_in := _mi(_mesh_cache.ring, _glow_mat("#ff2244", 0.92), Vector3(0.0, 0.02, 0.0), Vector3(tr * 0.72, 0.14, tr * 0.72))
	w_in.name = "InnerRing"
	warn.add_child(w_in)
	warn.add_child(_mi(_mesh_cache.chip_cyl, _glow_mat("#ff2848", 0.28, false), Vector3(0.0, -0.01, 0.0), Vector3(tr * 1.02, 0.02, tr * 1.02)))
	var cross_m := BoxMesh.new()
	cross_m.size = Vector3(tr * 2.1, 0.024, 0.075)
	for k: int in 2:
		warn.add_child(_mi(cross_m, _glow_mat("#ffd24a", 0.85), Vector3(0.0, 0.02, 0.0), Vector3.ONE, Vector3(0.0, float(k) * PI * 0.5, 0.0)))
	# Faint vertical holographic drop-column guide linking warning ring to hovering table
	var beam := _mi(_mesh_cache.chip_cyl, _glow_mat("#ff3355", 0.14, true), Vector3(0.0, 5.5, 0.0), Vector3(tr * 0.86, 11.0, tr * 0.86))
	beam.name = "DropBeam"
	warn.add_child(beam)
	var wl := _light("#ff3355", 2.4, 5.6)
	wl.position = Vector3(0.0, 0.35, 0.0)
	wl.name = "WarnLight"
	warn.add_child(wl)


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
			var r1: Node3D = n.get_node_or_null("Ring1")
			var r2: Node3D = n.get_node_or_null("Ring2")
			if s.spec.get("cube", false):
				# CUBE GUY's seismic golden-stone shockwave: surging square rings + twisting core cube
				n.scale = Vector3.ONE * (0.55 + ease_k * 0.65)
				var core_b: Node3D = n.get_node_or_null("CoreBox")
				if core_b:
					core_b.rotation.y = s.t * 8.0
					core_b.scale = Vector3.ONE * (1.15 - k * 0.55)
				if r1:
					r1.scale = Vector3(float(s.r) * (0.65 + ease_k * 0.75), 0.28 * (1.0 - k * 0.68), float(s.r) * (0.65 + ease_k * 0.75))
				if r2:
					r2.scale = Vector3(float(s.r) * (0.52 + ease_k * 0.68), 0.22 * (1.0 - k * 0.68), float(s.r) * (0.52 + ease_k * 0.68))
			else:
				n.scale = Vector3.ONE * (0.42 + ease_k * 0.92)
				if r1:
					r1.rotation.y = s.t * 12.0
					r1.scale = Vector3(float(s.r) * (0.9 + ease_k * 0.7), 0.18 * (1.0 - k * 0.7), float(s.r) * (0.9 + ease_k * 0.7))
				if r2:
					r2.rotation.z = -s.t * 14.0
					r2.scale = Vector3(float(s.r) * (0.75 + ease_k * 0.65), 0.16 * (1.0 - k * 0.7), float(s.r) * (0.75 + ease_k * 0.65))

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

		"pillar":                                  # cracked-earth rune warning -> erupting jagged stone monolith + rock dust
			var col: Node3D = n.get_node("Column")
			var warn: Node3D = n.get_node("Mark")
			var rise := clampf(age / 0.055, 0.0, 1.0) if age >= 0.0 else 0.0
			var fade := clampf((s.life - age) / 0.10, 0.0, 1.0)
			col.visible = rise > 0.0
			col.scale = Vector3(1.0, maxf(0.01, rise * fade), 1.0)
			warn.visible = age < 0.08
			if warn.visible:
				var charge := clampf(float(s.t) / maxf(0.01, float(s.delay)), 0.0, 1.0)
				warn.scale = Vector3.ONE * (0.72 + 0.28 * charge + sin(float(s.t) * (18.0 + charge * 26.0)) * 0.05)
				var w_out: Node3D = warn.get_node_or_null("OuterRing")
				var w_in: Node3D = warn.get_node_or_null("InnerRing")
				if w_out:
					w_out.rotation.y = float(s.t) * (2.5 + charge * 5.0)
				if w_in:
					w_in.rotation.y = -float(s.t) * (3.5 + charge * 6.5)
			if age >= 0.0 and not s.get("_pillar_erupt", false):
				s._pillar_erupt = true
				_spawn_pillar_erupt_fx(s.pos, float(s.r), float(s.spec.height), Color(s.spec.get("color", "#8f7a5c")))

		"frag", "cling":                           # tumbling tactical canister + accelerating blinking LED -> blast ring
			var shell: Node3D = n.get_node("Shell")
			var boom: Node3D = n.get_node("Boom")
			if s.has("boom_t"):
				shell.visible = false
				boom.visible = true
				var bt := clampf(float(s.boom_t) / BOOM_SHOW, 0.0, 1.0)
				boom.scale = Vector3.ONE * (0.35 + 0.78 * (1.0 - pow(1.0 - bt, 2.2)))
			else:
				var left := Kit.fuse_left(s)
				var period := 0.28 if left > 0.45 else 0.09
				var blink_on := fmod(maxf(0.0, left), period) < period * 0.45
				shell.scale = Vector3.ONE * (1.16 if blink_on else 1.0)
				if s.stuck == "" and (s.vel as Vector3).length_squared() > 0.2:
					var spd: float = (s.vel as Vector3).length()
					shell.rotation = Vector3(float(s.t) * spd * 0.9, float(s.t) * 6.5, float(s.t) * spd * 0.55)
				var led: Node3D = shell.get_node_or_null("Led")
				var ll: OmniLight3D = shell.get_node_or_null("LedLight")
				var lmat: StandardMaterial3D = s.get("_led_mat")
				if led:
					led.scale = Vector3.ONE * ((1.45 if blink_on else 0.72) if s.shape == "frag" else (1.12 if blink_on else 0.92))
				if lmat:
					if s.shape == "frag":
						lmat.albedo_color = Color("#ff3b24", 0.98) if blink_on else Color("#6e1a10", 0.45)
					else:
						lmat.albedo_color = (Color("#ff4438", 0.98) if (s.stuck != "" and blink_on) else Color("#5ce8ff", 0.92 if blink_on else 0.45))
				if ll:
					ll.light_energy = (3.4 if left < 0.45 else 2.2) if blink_on else 0.35

		"patch":                                   # shimmering crystalline frost-hex field + subtle hovering frost sparkles
			var fade_p := clampf((float(s.life) - float(s.t)) / 0.5, 0.05, 1.0)
			var pulse_p := 1.0 + sin(float(s.t) * 6.5) * 0.025
			n.scale = Vector3(fade_p * pulse_p, fade_p, fade_p * pulse_p)
			var inner_h: Node3D = n.get_node_or_null("InnerHex")
			if inner_h:
				inner_h.rotation.y = float(s.t) * 0.85
			if float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + 0.18
				var ang := randf() * TAU
				var rad := randf() * float(s.r) * 0.85
				var sp_pos: Vector3 = (s.pos as Vector3) + Vector3(cos(ang) * rad, 0.10, sin(ang) * rad)
				_spawn_puff_fx(sp_pos, Vector3(randf_range(-0.25, 0.25), randf_range(0.55, 1.25), randf_range(-0.25, 0.25)),
					0.55, 0.065, 0.01, Color("#aef5ff"), 0.88, true, 0.0, 1.8, 7.5, "diamond")
				if randf() < 0.55:
					_spawn_puff_fx(sp_pos + Vector3(0, 0.05, 0), Vector3(randf_range(-0.35, 0.35), 0.35, randf_range(-0.35, 0.35)),
						0.65, 0.22, 0.52, Color("#d8f8ff"), 0.24, false, 0.0, 2.2)

		"trap":                                    # radial geometric web snare: arms bright neon-teal with pulsing sensor
			var armed: bool = float(s.t) >= float(s.delay)
			var arm_s := 1.0 if armed else 0.58 + 0.42 * float(s.t) / maxf(0.01, float(s.delay))
			var fade_t := clampf((float(s.life) + float(s.delay) - float(s.t)) / 0.5, 0.05, 1.0)
			n.scale = Vector3.ONE * arm_s * fade_t
			var web: Node3D = n.get_node_or_null("Web")
			if web:
				var core_orb: Node3D = web.get_node_or_null("Core")
				if core_orb:
					var cp := 0.85 + 0.35 * sin(float(s.t) * (10.0 if armed else 4.0))
					core_orb.scale = Vector3(0.14 * cp, 0.07 * cp, 0.14 * cp)
				var scan: Node3D = web.get_node_or_null("Scan")
				if scan:
					scan.visible = armed
					if armed:
						var phase := fmod(float(s.t) * 1.4, 1.0)
						var sr := lerpf(0.18, float(s.r) * 0.96, phase)
						scan.scale = Vector3(sr, 0.10 * (1.0 - phase * 0.7), sr)
			var tl: OmniLight3D = n.get_node_or_null("Light")
			if tl:
				tl.light_energy = (2.1 + sin(float(s.t) * 9.0) * 0.5) if armed else 0.75
			if armed and float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + 0.34
				var a_idx := randi() % 6
				var a := float(a_idx) * TAU / 6.0
				var np: Vector3 = (s.pos as Vector3) + Vector3(cos(a) * float(s.r), 0.10, sin(a) * float(s.r))
				_spawn_puff_fx(np, Vector3(0, randf_range(0.7, 1.4), 0), 0.36, 0.055, 0.01, Color("#48ffe8"), 0.88, true, 0.0, 2.0, 8.0, "diamond")

		"shot":                                   # Bender / Spider-Guy / Captain shots: animated spin, sling aura, trails & tether
			if s.has("rel"):                       # a BURST CARBINE round: hidden until it leaves the gun
				var was_vis := n.visible
				n.visible = float(s.t) >= float(s.delay)
				if n.visible and not was_vis and not s.get("_muzzle_fx", false):
					s._muzzle_fx = true
					_spawn_carbine_muzzle_fx(s.pos, s.vel)
			if (s.vel as Vector3).length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			var pop_s := clampf(age / 0.055, 0.32, 1.0)
			if s.spec.get("net", false):
				# Snare Net unfurls wide as it arcs
				var unfurl := lerpf(0.55, 1.15, clampf(age / 0.22, 0.0, 1.0))
				n.scale = Vector3(unfurl, 1.0, unfurl)
			else:
				n.scale = Vector3.ONE * pop_s
			var rock: Node3D = n.get_node_or_null("Rock")
			if rock:
				var slung: bool = s.get("slung", false)
				var sp_mult := 2.4 if slung else 1.0
				rock.rotation = Vector3(float(s.t) * 6.5 * sp_mult, float(s.t) * 4.8 * sp_mult, float(s.t) * 3.2 * sp_mult)
				var aura: Node3D = n.get_node_or_null("SlingAura")
				if aura:
					aura.visible = slung
					if slung:
						var sr1: Node3D = aura.get_node_or_null("SR1")
						var sr2: Node3D = aura.get_node_or_null("SR2")
						if sr1:
							sr1.rotation.z = float(s.t) * 18.0
						if sr2:
							sr2.rotation.z = -float(s.t) * 22.0
			var spin_n: Node3D = n.get_node_or_null("Spin")
			if spin_n:
				if s.spec.get("net", false):
					spin_n.rotation.y = float(s.t) * 11.0
				else:
					spin_n.rotation.z = float(s.t) * 18.0
			var arcs: Node3D = n.get_node_or_null("Arcs")
			if arcs:
				var snap := floorf(float(s.t) * 26.0) * 0.72
				var a0: Node3D = arcs.get_node_or_null("A0")
				var a1: Node3D = arcs.get_node_or_null("A1")
				if a0:
					a0.rotation = Vector3(0.4 + snap * 0.5, float(s.t) * 12.0, 0.2 + snap * 0.3)
				if a1:
					a1.rotation = Vector3(1.3 - float(s.t) * 10.5, 0.5 + snap * 0.6, -0.4 + float(s.t) * 9.0)
			if n.has_node("Line"):                 # REEL-IN's glowing double-layer silk tether + traveling pulse
				var line: Node3D = n.get_node("Line")
				var from: Vector3 = (s.owner.pos as Vector3) + Vector3(0, Tune.EYE - 0.25, 0)
				var d: Vector3 = (s.pos as Vector3) - from
				var dist := d.length()
				line.visible = dist > 0.1
				if line.visible:
					var line_b := Basis.looking_at(d.normalized(),
						Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD) * Basis(Vector3.RIGHT, PI * 0.5)
					line.global_transform = Transform3D(line_b, from + d * 0.5)
					var core_l: Node3D = line.get_node_or_null("Core")
					var sheath_l: Node3D = line.get_node_or_null("Sheath")
					var pulse_l: Node3D = line.get_node_or_null("Pulse")
					if core_l:
						core_l.scale = Vector3(0.016, dist, 0.016)
					if sheath_l:
						var th := 0.042 + sin(float(s.t) * 32.0) * 0.010
						sheath_l.scale = Vector3(th, dist, th)
					if pulse_l:
						var p_u := fmod(float(s.t) * 9.0, 1.0) - 0.5
						pulse_l.position = Vector3(0, p_u * dist, 0)
			if age >= 0.0 and n.visible and float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + (0.022 if s.get("slung", false) else 0.032)
				_spawn_trail_shot(s)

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

		"chips":                                    # RESTLESS GAMBLER's POKER CHIPS: rapid frisbee spin + gold spark trail
			if (s.vel as Vector3).length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			n.scale = Vector3.ONE * clampf(age / 0.04, 0.42, 1.0)
			var spin_c: Node3D = n.get_node_or_null("Spin")
			if spin_c:
				spin_c.rotation.y = float(s.t) * 26.0 + float(s.get("chip_idx", 0)) * 1.4
				spin_c.rotation.z = sin(float(s.t) * 14.0) * 0.18
			if age >= 0.0 and float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + 0.032
				_spawn_trail_chips(s)

		"slot":                                     # RESTLESS GAMBLER's SLOT MACHINE: spinning reels + wild flashing beacon
			var life_tot: float = maxf(0.05, float(s.delay) + float(s.life))
			var u_slot: float = clampf(float(s.t) / life_tot, 0.0, 1.0)
			var pop_slot: float = clampf(float(s.t) / 0.08, 0.0, 1.0)
			var ease_pop: float = 1.0 - pow(1.0 - pop_slot, 3.0)
			var fade_slot: float = clampf((life_tot - float(s.t)) / 0.10, 0.2, 1.0)
			n.position = (s.pos as Vector3) + Vector3(0.0, sin(float(s.t) * 7.5) * 0.06, 0.0)
			n.scale = Vector3.ONE * (0.25 + 0.75 * ease_pop) * fade_slot
			var cab: Node3D = n.get_node_or_null("Cabinet")
			if cab:
				# Lever pulls down briskly on cast then snaps back
				var lever: Node3D = cab.get_node_or_null("Lever")
				if lever:
					var pull: float = sin(clampf(float(s.t) / 0.24, 0.0, 1.0) * PI)
					lever.rotation.x = -pull * 1.15
				# 3 reels spin rapidly, locking one by one (staggered casino suspense!)
				var locks: Array[float] = [0.55, 0.75, 0.92]
				for r_idx: int in 3:
					var reel: Node3D = cab.get_node_or_null("Reel%d" % r_idx)
					if reel:
						var lock_t: float = locks[r_idx]
						if u_slot < lock_t:
							reel.rotation.x = float(s.t) * (24.0 + float(r_idx) * 5.0)
						else:
							reel.rotation.x = roundf(lock_t * life_tot * (24.0 + float(r_idx) * 5.0) / (PI * 0.5)) * (PI * 0.5)
				# Top jackpot beacon flashes wildly
				var beacon: Node3D = cab.get_node_or_null("Beacon")
				if beacon:
					var flash_freq: float = 22.0 + u_slot * 36.0
					var pulse: float = 0.5 + 0.5 * sin(float(s.t) * flash_freq)
					var bulb: Node3D = beacon.get_node_or_null("Bulb")
					if bulb:
						bulb.scale = Vector3(0.18, 0.22, 0.18) * (0.85 + pulse * 0.55)
					var flare: Node3D = beacon.get_node_or_null("Flare")
					if flare:
						flare.rotation.y = float(s.t) * 14.0
						flare.scale = Vector3(0.32 + pulse * 0.22, 0.10, 0.32 + pulse * 0.22)
					var bl: OmniLight3D = beacon.get_node_or_null("BeaconLight")
					if bl:
						bl.light_energy = 1.2 + pulse * 3.8
			var holo_r: Node3D = n.get_node_or_null("HoloRing")
			if holo_r:
				holo_r.rotation.y = float(s.t) * 6.0
			if float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + 0.075
				var off_s := Vector3(randf_range(-0.65, 0.65), randf_range(-0.4, 0.6), randf_range(-0.4, 0.4))
				_spawn_puff_fx((s.pos as Vector3) + off_s, Vector3(0.0, randf_range(1.2, 2.4), 0.0),
					0.30, 0.065, 0.01, Color("#ffd24a") if randf() < 0.6 else Color("#ff3355"), 0.90, true, 0.0, 2.0, 9.0, "diamond")

		"cardsplash":                               # RESTLESS GAMBLER's CARD SPLASH: fountain of 12 spinning playing cards
			var k_cs: float = clampf(age / maxf(0.01, float(s.life)), 0.0, 1.0)
			var ease_cs: float = 1.0 - pow(1.0 - k_cs, 2.2)
			var cards_n: Node3D = n.get_node_or_null("Cards")
			var card_list: Array = s.get("_cards", [])
			if cards_n:
				for k: int in card_list.size():
					var c_node: Node3D = cards_n.get_node_or_null("C%d" % k)
					if c_node:
						var cd: Dictionary = card_list[k]
						var cdir: Vector3 = cd.dir
						var crad: float = float(cd.rad)
						var cup: float = float(cd.up_h)
						var cspin: Vector3 = cd.spin
						var arc_y: float = -0.35 + cup * ease_cs - 0.55 * k_cs * k_cs
						c_node.position = cdir * (0.18 + crad * ease_cs) + Vector3(0.0, arc_y, 0.0)
						c_node.rotation = cspin * float(s.t) + Vector3(float(cd.phase), float(cd.phase) * 0.7, 0.0)
						var c_sc: float = clampf(1.0 - maxf(0.0, k_cs - 0.62) / 0.38, 0.08, 1.0)
						c_node.scale = Vector3.ONE * c_sc
			var r1: Node3D = n.get_node_or_null("Ring1")
			if r1:
				var rs1: float = float(s.r) * (0.35 + ease_cs * 0.85)
				r1.scale = Vector3(rs1, 0.22 * (1.0 - k_cs * 0.75), rs1)
				r1.rotation.y = float(s.t) * 10.0
			var r2: Node3D = n.get_node_or_null("Ring2")
			if r2:
				var rs2: float = float(s.r) * (0.28 + ease_cs * 0.72)
				r2.position.y = 0.05 + ease_cs * 0.85
				r2.scale = Vector3(rs2, 0.16 * (1.0 - k_cs * 0.75), rs2)
				r2.rotation.y = -float(s.t) * 13.0
			var fl_cs: Node3D = n.get_node_or_null("Flash")
			if fl_cs:
				var fsc: float = maxf(0.05, 1.0 - k_cs * 0.92)
				fl_cs.scale = Vector3(float(s.r) * 0.38 * fsc, float(s.r) * 0.65 * (0.6 + ease_cs * 0.7) * fsc, float(s.r) * 0.38 * fsc)
			var l_cs: OmniLight3D = n.get_node_or_null("Light")
			if l_cs:
				l_cs.light_energy = 3.4 * pow(1.0 - k_cs, 1.8)

		"cardboom":                                 # RESTLESS GAMBLER's CARD EXPLOSION: 360° detonation of 16 razor cards
			var k_cb: float = clampf(age / maxf(0.01, float(s.life)), 0.0, 1.0)
			var ease_cb: float = 1.0 - pow(1.0 - k_cb, 2.5)
			var cards_b: Node3D = n.get_node_or_null("Cards")
			var boom_list: Array = s.get("_cards", [])
			if cards_b:
				for k: int in boom_list.size():
					var c_node: Node3D = cards_b.get_node_or_null("C%d" % k)
					if c_node:
						var cd: Dictionary = boom_list[k]
						var cdir: Vector3 = cd.dir
						var cdist: float = float(cd.dist)
						var cspin: Vector3 = cd.spin
						c_node.position = cdir * (0.22 + cdist * ease_cb)
						c_node.rotation = cspin * float(s.t)
						var c_sc: float = clampf(1.0 - maxf(0.0, k_cb - 0.58) / 0.42, 0.08, 1.0)
						c_node.scale = Vector3.ONE * c_sc
			var br1: Node3D = n.get_node_or_null("Ring1")
			if br1:
				var s1: float = float(s.r) * (0.35 + ease_cb * 0.95)
				br1.scale = Vector3(s1, 0.28 * (1.0 - k_cb * 0.8), s1)
				br1.rotation.y = float(s.t) * 14.0
			var br2: Node3D = n.get_node_or_null("Ring2")
			if br2:
				var s2: float = float(s.r) * (0.30 + ease_cb * 0.88)
				br2.scale = Vector3(s2, 0.24 * (1.0 - k_cb * 0.8), s2)
				br2.rotation.y = -float(s.t) * 16.0
			var flash_b: Node3D = n.get_node_or_null("Flash")
			if flash_b:
				var fb: float = (0.45 + ease_cb * 0.85) * maxf(0.04, 1.0 - k_cb * 0.96)
				flash_b.scale = Vector3.ONE * fb
			var l_cb: OmniLight3D = n.get_node_or_null("Light")
			if l_cb:
				l_cb.light_energy = 5.2 * pow(1.0 - k_cb, 2.0)

		"roulette":                                 # RESTLESS GAMBLER's ROULETTE TABLE: spinning overhead -> plummeting crush
			var tbl: Node3D = n.get_node_or_null("Table")
			var warn: Node3D = n.get_node_or_null("WarnMark")
			var falling: bool = age >= 0.0
			if tbl:
				var pop_r: float = clampf(float(s.t) / 0.08, 0.25, 1.0)
				tbl.scale = Vector3.ONE * pop_r
				var wheel: Node3D = tbl.get_node_or_null("Wheel")
				if wheel:
					wheel.rotation.y = float(s.t) * (16.0 if falling else 8.5)
				var ball_p: Node3D = tbl.get_node_or_null("BallPivot")
				if ball_p:
					ball_p.rotation.y = -float(s.t) * (26.0 if falling else 14.0)
			if warn:
				var base_p: Vector3 = s.base
				warn.global_position = base_p + Vector3(0.0, 0.05, 0.0)
				var h_above: float = (s.pos as Vector3).y - base_p.y
				warn.visible = h_above > 0.15
				if warn.visible:
					var charge: float = clampf(float(s.t) / maxf(0.01, float(s.delay)), 0.0, 1.0)
					var pulse: float = 1.0 + sin(float(s.t) * (20.0 + charge * 30.0)) * 0.06
					warn.scale = Vector3(pulse, 1.0, pulse)
					var w_out: Node3D = warn.get_node_or_null("OuterRing")
					var w_in: Node3D = warn.get_node_or_null("InnerRing")
					if w_out:
						w_out.rotation.y = float(s.t) * (4.0 + charge * 7.0)
					if w_in:
						w_in.rotation.y = -float(s.t) * (5.5 + charge * 9.0)
					var beam: Node3D = warn.get_node_or_null("DropBeam")
					if beam:
						var tr: float = maxf(float(s.r), 1.35)
						beam.position.y = maxf(0.1, h_above * 0.5)
						beam.scale = Vector3(tr * 0.82, maxf(0.1, h_above), tr * 0.82)
					var wl: OmniLight3D = warn.get_node_or_null("WarnLight")
					if wl:
						wl.light_energy = 1.8 + charge * 2.2 + sin(float(s.t) * 32.0) * 0.6
			if falling and float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + 0.025
				var tr2: float = maxf(float(s.r), 1.35)
				var ang: float = randf() * TAU
				var sp_p: Vector3 = (s.pos as Vector3) + Vector3(cos(ang) * tr2 * 0.85, 0.25, sin(ang) * tr2 * 0.85)
				_spawn_spark_fx(sp_p, Vector3(cos(ang) * 1.2, 8.5, sin(ang) * 1.2), 0.16, 0.036, 0.45, 0.06,
					Color("#ffd24a") if randf() < 0.55 else Color("#18e070"), 0.92, 0.0, 4.0)

		"rr_shot":                                  # RESTLESS GAMBLER's RUSSIAN ROULETTE: blank tracer vs live magnum blast
			var is_live: bool = bool(s.get("live_round", false))
			if (s.vel as Vector3).length_squared() > 0.0001:
				n.basis = _basis_along(s.vel)
			n.scale = Vector3.ONE * clampf(age / 0.035, 0.48, 1.0)
			if is_live:
				var rr_rings: Node3D = n.get_node_or_null("Rings")
				if rr_rings:
					rr_rings.rotation.z = float(s.t) * 28.0
					for k: int in 3:
						var rk: Node3D = rr_rings.get_node_or_null("R%d" % k)
						if rk:
							var phase: float = fmod(float(s.t) * 12.0 + float(k) / 3.0, 1.0)
							rk.position.z = lerpf(-0.42, 0.88, phase)
							var sc: float = float(s.r) * (0.72 + sin(phase * PI) * 0.72)
							rk.scale = Vector3(sc, 0.16, sc)
				var rr_l: OmniLight3D = n.get_node_or_null("Light")
				if rr_l:
					rr_l.light_energy = 3.8 + randf() * 2.2
			if age >= 0.0 and float(s.t) >= float(s.get("_vfx_next", 0.0)):
				s._vfx_next = float(s.t) + (0.018 if is_live else 0.030)
				_spawn_trail_rr(s, is_live)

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


func _spawn_ring_fx(pos: Vector3, b: Basis, s0: float, s1: float, th0: float, th1: float, life: float, col: Color, alpha: float, spin: float, mesh_key := "ring") -> void:
	if not is_inside_tree():
		return
	_ensure_mesh_cache()
	var m := _glow_mat_col(col, alpha, true, mesh_key != "ring")
	var mi := _mi(_mesh_cache[mesh_key], m, pos)
	mi.basis = b
	mi.scale = Vector3(s0, th0, s0)
	add_child(mi)
	_reg_fx({"kind": "ring", "node": mi, "mat": m, "age": 0.0, "life": life,
		"s0": s0, "s1": s1, "th0": th0, "th1": th1, "alpha": alpha, "spin": spin})


func _spawn_chunk_fx(pos: Vector3, vel: Vector3, life: float, s_vec: Vector3, col: Color, alpha: float, grav: float, drag: float, mesh_key := "chunk", emissive := false) -> void:
	if not is_inside_tree():
		return
	_ensure_mesh_cache()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = 0.35 if emissive else 0.90
	m.metallic = 0.25 if emissive else 0.06
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.85
	var mi := _mi(_mesh_cache[mesh_key], m, pos, s_vec, Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
	add_child(mi)
	var spin_v := Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
	_reg_fx({"kind": "chunk", "node": mi, "mat": m, "age": 0.0, "life": life,
		"vel": vel, "s_vec": s_vec, "alpha": alpha, "grav": grav, "drag": drag, "spin_v": spin_v})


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
	var r_b: float = float(s.r)
	if s.spec.get("cube", false):
		# CUBE GUY's CUBE DROP / BURROW DASH: seismic square shockwaves + flying masonry shards + dust
		var floor_p: Vector3 = (s.pos as Vector3) + Vector3(0, -float(s.spec.get("up", 0.0)) + 0.08, 0)
		var base_c := Color(col_s)
		_spawn_ring_fx(floor_p, Basis(Vector3.UP, float(s.yaw)), r_b * 0.35, r_b * 1.48, 0.24, 0.04, 0.30, Color("#ffd866"), 0.94, 0.0, "square_ring")
		_spawn_ring_fx(floor_p + Vector3(0, 0.12, 0), Basis(Vector3.UP, float(s.yaw) + PI * 0.25), r_b * 0.28, r_b * 1.25, 0.18, 0.03, 0.26, base_c, 0.85, 0.0, "square_ring")
		for i in 10:
			var a := i * TAU / 10.0 + randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0.0, sin(a))
			var vel := out * randf_range(3.5, 7.5) + Vector3(0, randf_range(3.8, 7.8), 0)
			var cc := Color("#c98a52") if i % 2 == 0 else Color("#7d858e")
			_spawn_chunk_fx(floor_p + out * (r_b * 0.32), vel, 0.45 + randf() * 0.20,
				Vector3.ONE * randf_range(0.13, 0.24), cc, 0.98, -18.5, 1.0)
		for i in 10:
			var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.0), randf_range(-1.0, 1.0)).normalized()
			_spawn_spark_fx(floor_p + d * 0.2, d * randf_range(6.0, 12.5), 0.24, 0.04, 0.30, 0.04,
				Color("#ffd866") if i % 2 == 0 else Color("#fff4c4"), 0.95, -9.0, 4.2)
		for i in 6:
			var a := i * TAU / 6.0
			var out := Vector3(cos(a), 0, sin(a))
			_spawn_puff_fx(floor_p + out * (r_b * 0.35), out * randf_range(2.2, 4.2) + Vector3(0, 1.4, 0),
				0.42, 0.24, 0.72, Color("#d4b68c"), 0.54, false, -1.2, 3.6)
		return
	var m_b := Combat.move(s.fighter, s.kind, s.dir)
	var b_elem: String = m_b.get("elem", "")
	if b_elem == "gust":
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.30, r_b * 1.42, 0.20, 0.03, 0.26, Color("#5ee8b5"), 0.92, 9.0)
		for i in 8:
			var a := i * TAU / 8.0
			var out := Vector3(cos(a), randf_range(0.15, 0.55), sin(a)).normalized()
			_spawn_spark_fx(s.pos + out * 0.2, out * randf_range(6.0, 11.0), 0.22, 0.034, 0.30, 0.04,
				Color("#b8ffdc") if i % 2 == 0 else Color("#ffffff"), 0.92, 1.0, 4.8)
		return
	if b_elem == "stone":
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.32, r_b * 1.45, 0.22, 0.04, 0.28, Color("#ffbe55"), 0.92, 4.0, "hex_ring")
		for i in 8:
			var a := i * TAU / 8.0
			var out := Vector3(cos(a), 0, sin(a))
			_spawn_chunk_fx((s.pos as Vector3) + out * 0.4, out * randf_range(3.0, 6.5) + Vector3(0, randf_range(3.5, 6.8), 0),
				0.44, Vector3.ONE * randf_range(0.12, 0.22), Color("#9a8468") if i % 2 == 0 else Color("#6e5f4b"), 0.98, -18.0, 1.1)
			_spawn_puff_fx((s.pos as Vector3) + out * 0.45, out * randf_range(2.2, 4.0) + Vector3(0, 1.5, 0),
				0.40, 0.24, 0.68, Color("#cbb390"), 0.52, false, -1.2, 3.6)
		return
	if s.fighter == "captain":
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.32, r_b * 1.48, 0.24, 0.04, 0.28, Color("#5ce8ff"), 0.94, 7.0, "hex_ring")
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.25, r_b * 1.32, 0.20, 0.03, 0.24, Color("#ff9438"), 0.88, -6.0)
		for i in 12:
			var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			_spawn_spark_fx((s.pos as Vector3) + d * 0.2, d * randf_range(6.5, 13.5), 0.24, 0.038, 0.32, 0.04,
				Color("#5ce8ff") if i % 2 == 0 else Color("#ffae4a"), 0.95, -7.0, 4.2)
		return
	if s.fighter == "gambler":
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.30, r_b * 1.48, 0.24, 0.04, 0.28, Color("#ffd24a"), 0.96, 8.0)
		_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.24, r_b * 1.30, 0.20, 0.03, 0.24, Color("#ff3355"), 0.90, -7.0)
		for i: int in 12:
			var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			_spawn_spark_fx((s.pos as Vector3) + d * 0.2, d * randf_range(6.5, 13.0), 0.24, 0.038, 0.32, 0.04,
				Color("#ffd24a") if i % 2 == 0 else Color("#ff3355"), 0.96, -8.0, 4.2)
		return
	var fiery := col_s == "#ffb35a"
	var c1 := Color("#ff7e24") if fiery else Color(col_s)
	var c2 := Color("#fff09a") if fiery else Color("#6beeff")
	_spawn_ring_fx(s.pos, Basis.IDENTITY, r_b * 0.35, r_b * 1.45, 0.18, 0.03, 0.24, c2, 0.9, 7.0)
	for i in 8:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx((s.pos as Vector3) + d * 0.15, d * randf_range(5.0, 10.5), 0.22, 0.036, 0.28, 0.04,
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
	if s.shape == "icicles" or s.shape == "burst" or s.shape == "pillar" \
			or s.shape == "cardsplash" or s.shape == "cardboom" or s.shape == "slot" or s.shape == "roulette":
		return
	if s.shape == "chips":
		_spawn_chips_end_fx(s.pos, hit_target)
		return
	if s.shape == "rr_shot":
		_spawn_rr_end_fx(s.pos, s.vel, bool(s.get("live_round", false)), hit_target)
		return
	var col_s: String = s.spec.get("color", "#ffffff")
	var c1 := Color(col_s)
	var c2 := Color("#ffffff")
	var count := 10 if hit_target else 6
	var r_scale := 1.45 if hit_target else 1.05
	var r_s: float = float(s.r)
	var mesh_ring := "ring"
	if s.shape == "trap":
		c1 = Color("#28f5d8"); c2 = Color("#e8fff9"); mesh_ring = "hex_ring"
	elif s.shape == "shot":
		var m_s := Combat.move(s.fighter, s.kind, s.dir)
		var elem: String = m_s.get("elem", "")
		if s.spec.get("silk", false):
			c1 = Color("#28f5d8"); c2 = Color("#f0fffb"); mesh_ring = "hex_ring"
		elif s.spec.get("rock", false) or elem == "stone":
			var slung: bool = s.get("slung", false)
			c1 = Color("#6beeff") if slung else Color("#d9a868")
			c2 = Color("#ffd866") if slung else Color("#9a8468")
			var chunk_cnt := 7 if hit_target else 5
			for i in chunk_cnt:
				var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.0), randf_range(-1.0, 1.0)).normalized()
				_spawn_chunk_fx(s.pos, d * randf_range(3.5, 7.8), 0.42 + randf() * 0.18,
					Vector3.ONE * randf_range(0.09, 0.17), Color(col_s) if i % 2 == 0 else Color(col_s).darkened(0.3), 0.96, -17.5, 1.2)
			for i in 4:
				var d2 := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 0.8), randf_range(-1.0, 1.0)).normalized()
				_spawn_puff_fx(s.pos, d2 * randf_range(1.5, 3.2), 0.36, 0.18, 0.54, Color("#ccb592"), 0.48, false, -1.0, 3.5)
		elif elem == "rime":
			c1 = Color("#7ceeff"); c2 = Color("#eefaff"); mesh_ring = "hex_ring"
			for i in 5:
				var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
				_spawn_puff_fx(s.pos, d * randf_range(2.5, 5.5), 0.30, 0.08, 0.015, Color("#aef5ff"), 0.92, true, -3.0, 2.5, 9.0, "diamond")
		elif elem == "cinder":
			c1 = Color("#ff6e14"); c2 = Color("#ffe57a")
		elif s.has("charge"):
			var chg := clampf(float(s.get("charge", 0.0)), 0.0, 1.0)
			c1 = Color("#5ce8ff"); c2 = Color("#fff699") if chg > 0.6 else Color("#ffffff")
			r_scale *= 1.0 + chg * 0.6
			count += int(roundf(chg * 6.0))
			mesh_ring = "hex_ring"
		elif s.fighter == "captain":
			c1 = Color("#ff9c28"); c2 = Color("#fff4cc")
			count = 7 if hit_target else 4
	else:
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
	_spawn_ring_fx(s.pos, _basis_from_normal(s.vel if (s.vel as Vector3).length_squared() > 0.01 else Vector3.UP),
		0.18, r_s * 1.9 * r_scale, 0.18, 0.03, 0.24, c1, 0.9, 6.0, mesh_ring)
	_spawn_puff_fx(s.pos, Vector3.ZERO, 0.14, r_s * 0.45, r_s * 1.25 * r_scale, c2, 0.85, true, 0.0, 0.0)
	for i in count:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.7, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(s.pos, d * randf_range(5.0, 11.0), 0.22 + randf() * 0.12, 0.036, 0.26, 0.04,
			c1 if i % 2 == 0 else c2, 0.94, -9.0, 4.2)
	if hit_target:
		_spawn_light_fx(s.pos, c1, 3.0, 6.5, 0.16)


func _spawn_trail_shot(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var vel: Vector3 = s.vel
	var back: Vector3 = -vel.normalized() if vel.length_squared() > 0.01 else Vector3.BACK
	var jitter := Vector3(randf_range(-0.16, 0.16), randf_range(-0.16, 0.16), randf_range(-0.16, 0.16))
	if s.spec.get("silk", false):
		# Spider-Guy luminous white-teal silk wisps
		_spawn_puff_fx(pos + jitter * 0.7, back * 1.6 + jitter * 2.0, 0.22, 0.09, 0.015, Color("#e8fff9"), 0.76, true, 0.0, 3.2, 6.0)
		_spawn_spark_fx(pos + jitter, back * 3.0 + jitter * 3.0, 0.16, 0.022, 0.24, 0.04, Color("#28f5d8"), 0.88, 0.0, 4.5)
		return
	var m_s := Combat.move(s.fighter, s.kind, s.dir)
	var elem: String = m_s.get("elem", "")
	if s.spec.get("rock", false) or elem == "stone":
		if s.get("slung", false):
			# Gust-slung Quarry Stone: blazing cyan-gold comet trail!
			_spawn_puff_fx(pos + jitter, back * 2.2, 0.24, 0.24, 0.04, Color("#6beeff"), 0.78, true, 0.0, 3.0)
			_spawn_spark_fx(pos + jitter, back * 4.5 + jitter * 6.0, 0.20, 0.036, 0.34, 0.05,
				Color("#ffd866") if randf() < 0.5 else Color("#7cf2ff"), 0.96, 0.0, 4.0)
			if randf() < 0.45:
				_spawn_ring_fx(pos, _basis_from_normal(vel), 0.20, 0.72, 0.10, 0.02, 0.16, Color("#7cf2ff"), 0.76, 8.0)
		else:
			# Normal Quarry Boulder: earthen dust trail + occasional rock chip
			_spawn_puff_fx(pos + jitter, back * 1.4 + Vector3(0, 0.5, 0), 0.30, 0.18, 0.46, Color("#bda686"), 0.44, false, -1.2, 3.2)
			if randf() < 0.35:
				_spawn_chunk_fx(pos + jitter, back * 1.6 + jitter * 4.0, 0.26, Vector3.ONE * 0.075, Color("#8a7459"), 0.90, -14.0, 1.5)
	elif elem == "rime":
		# Rime Dart / Sleet Fan / Rime Root: crystalline icy diamond sparkles
		_spawn_puff_fx(pos + jitter * 0.6, back * 1.5 + jitter * 1.8, 0.22, 0.075, 0.012, Color("#aef5ff"), 0.90, true, -1.5, 2.8, 9.0, "diamond")
		if randf() < 0.55:
			_spawn_spark_fx(pos + jitter * 0.5, back * 2.8 + jitter * 3.0, 0.15, 0.024, 0.22, 0.03, Color("#e8fbff"), 0.88, 0.0, 4.5)
	elif elem == "cinder":
		# Cinder Arc / Curve: blazing flame puffs + rising golden embers
		_spawn_puff_fx(pos + jitter, back * 1.8 + Vector3(0, 1.1, 0), 0.22, 0.19, 0.03, Color("#ff6e14"), 0.78, true, 1.4, 3.2)
		_spawn_spark_fx(pos + jitter, back * 3.2 + Vector3(randf_range(-1.6, 1.6), randf_range(0.6, 2.6), randf_range(-1.6, 1.6)),
			0.22, 0.032, 0.24, 0.04, Color("#ffe066"), 0.94, -4.0, 3.5)
	elif elem == "gust":
		_spawn_puff_fx(pos + jitter, back * 2.0, 0.20, 0.16, 0.04, Color("#8ef7cc"), 0.72, true, 0.0, 3.5)
	elif s.has("charge"):
		# Arc Pistol: crackling cyan-white plasma sparks scaled by charge
		var chg := clampf(float(s.get("charge", 0.0)), 0.0, 1.0)
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(pos + d * 0.22, back * 2.5 + d * (2.6 + chg * 3.5), 0.16, 0.028 + chg * 0.012, 0.24 + chg * 0.14, 0.04,
			Color("#5ce8ff") if randf() < 0.65 else Color("#ffffff"), 0.94, 0.0, 5.0)
		if chg > 0.45 and randf() < 0.45:
			_spawn_ring_fx(pos, _basis_from_normal(vel), 0.16, 0.48 + chg * 0.32, 0.08, 0.02, 0.14, Color("#7ceeff"), 0.74, 9.0, "hex_ring")
	elif s.fighter == "captain":
		# Burst Carbine: crisp hot amber tracer spark
		_spawn_spark_fx(pos + jitter * 0.35, back * 3.5 + jitter * 2.5, 0.12, 0.022, 0.26, 0.04, Color("#ffbe55"), 0.90, -2.0, 5.5)


func _spawn_carbine_muzzle_fx(pos: Vector3, vel: Vector3) -> void:
	if not is_inside_tree():
		return
	var fwd := vel.normalized() if vel.length_squared() > 0.01 else Vector3.FORWARD
	_spawn_ring_fx(pos, _basis_from_normal(fwd), 0.08, 0.42, 0.08, 0.02, 0.10, Color("#ffd070"), 0.92, 6.0)
	for i in 3:
		var spread := Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		_spawn_spark_fx(pos, (fwd + spread * 0.6).normalized() * randf_range(5.0, 9.0), 0.10, 0.024, 0.18, 0.03,
			Color("#fff2c0") if i == 0 else Color("#ff9c28"), 0.94, 0.0, 6.0)


func _spawn_gust_sling_fx(pos: Vector3, look: Vector3) -> void:
	if not is_inside_tree():
		return
	var b := _basis_from_normal(look)
	_spawn_ring_fx(pos, b, 0.25, 1.45, 0.18, 0.03, 0.24, Color("#6beeff"), 0.95, 10.0)
	_spawn_ring_fx(pos, b, 0.18, 1.15, 0.14, 0.02, 0.20, Color("#ffd866"), 0.88, -12.0)
	for i in 8:
		var d := (look + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))).normalized()
		_spawn_spark_fx(pos, d * randf_range(6.5, 13.0), 0.22, 0.034, 0.34, 0.04,
			Color("#7cf2ff") if i % 2 == 0 else Color("#ffd866"), 0.95, 0.0, 4.5)
	_spawn_light_fx(pos, Color("#7cf2ff"), 3.2, 6.5, 0.16)


func _spawn_pillar_erupt_fx(pos: Vector3, r: float, h: float, col: Color) -> void:
	if not is_inside_tree():
		return
	var at := pos + Vector3(0, 0.08, 0)
	_spawn_ring_fx(at, Basis.IDENTITY, 0.35, r * 1.55, 0.20, 0.04, 0.30, Color("#ffbe55"), 0.92, 4.0, "hex_ring")
	for i in 8:
		var a := i * TAU / 8.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		_spawn_chunk_fx(at + out * (r * 0.55), out * randf_range(2.6, 5.8) + Vector3(0, randf_range(4.2, 8.0), 0),
			0.48 + randf() * 0.20, Vector3.ONE * randf_range(0.12, 0.22), col if i % 2 == 0 else col.darkened(0.32), 0.98, -18.5, 1.0)
		_spawn_puff_fx(at + out * (r * 0.55), out * randf_range(2.0, 3.8) + Vector3(0, randf_range(1.6, 3.2), 0),
			0.44, 0.24, 0.68, Color("#cbb390"), 0.54, false, -1.2, 3.4)
	for i in 6:
		var a := randf() * TAU
		var p := pos + Vector3(cos(a) * r * 0.65, randf_range(0.3, h * 0.85), sin(a) * r * 0.65)
		_spawn_spark_fx(p, Vector3(cos(a) * 2.5, randf_range(3.0, 6.0), sin(a) * 2.5),
			0.26, 0.036, 0.26, 0.04, Color("#ffd47a"), 0.92, -8.0, 4.0)
	_spawn_light_fx(pos + Vector3(0, 0.6, 0), Color("#ffae4a"), 3.0, 6.5, 0.18)


func _spawn_frag_bounce_fx(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(pos + Vector3(0, 0.04, 0), Basis.IDENTITY, 0.10, 0.52, 0.08, 0.02, 0.14, Color("#ff9c38"), 0.82, 5.0)
	for i in 4:
		var a := i * TAU / 4.0 + randf() * 0.5
		_spawn_spark_fx(pos + Vector3(0, 0.06, 0), Vector3(cos(a) * 3.5, randf_range(2.2, 4.4), sin(a) * 3.5),
			0.16, 0.025, 0.18, 0.03, Color("#ffd470"), 0.92, -12.0, 4.0)


func _spawn_cling_stick_fx(pos: Vector3, on_foe: bool) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(pos, Basis.IDENTITY, 0.14, 0.95 if on_foe else 0.72, 0.14, 0.02, 0.20, Color("#5ce8ff"), 0.94, 8.0, "hex_ring")
	for i in 6:
		var a := i * TAU / 6.0
		var d := Vector3(cos(a), randf_range(-0.2, 0.6), sin(a)).normalized()
		_spawn_spark_fx(pos, d * randf_range(4.0, 7.5), 0.18, 0.030, 0.22, 0.04,
			Color("#6beeff") if i % 2 == 0 else Color("#ffffff"), 0.94, -5.0, 4.8)


func _spawn_grenade_boom_fx(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var br: float = float(s.spec.blast)
	var is_frag: bool = s.shape == "frag"
	var c1 := Color("#ff7e1a") if is_frag else Color("#4be6ff")
	var c2 := Color("#fff2a8") if is_frag else Color("#ffffff")
	var ring_m := "ring" if is_frag else "hex_ring"
	_spawn_ring_fx(pos, Basis.IDENTITY, br * 0.22, br * 1.48, 0.28, 0.04, 0.32, c1, 0.96, 5.5, ring_m)
	_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.42), br * 0.18, br * 1.28, 0.22, 0.03, 0.28, c2, 0.88, -7.5, ring_m)
	for i in 14:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.1), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(pos + d * 0.25, d * randf_range(8.0, 17.5), 0.28 + randf() * 0.16, 0.042, 0.36, 0.05,
			c1 if i % 2 == 0 else c2, 0.96, -10.0, 3.8)
	for i in 6:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 0.9), randf_range(-1.0, 1.0)).normalized()
		var pcol := Color("#4e4238") if is_frag else Color("#8eeeff")
		_spawn_puff_fx(pos + d * 0.4, d * randf_range(2.2, 5.0), 0.46, 0.35, 1.15, pcol, 0.56 if is_frag else 0.42, not is_frag, 1.2, 3.4)
	_spawn_light_fx(pos, c1, 5.2, 11.5, 0.28)


func _spawn_reel_connect_fx(tgt_pos: Vector3, hand_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var d := (hand_pos - tgt_pos).normalized() if hand_pos.distance_squared_to(tgt_pos) > 0.01 else Vector3.UP
	_spawn_ring_fx(tgt_pos, _basis_from_normal(d), 0.20, 1.35, 0.16, 0.03, 0.24, Color("#28f5d8"), 0.95, 9.0, "hex_ring")
	for i in 8:
		var off := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.8), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(tgt_pos, (d * 0.7 + off * 0.8).normalized() * randf_range(5.5, 10.5), 0.20, 0.030, 0.30, 0.04,
			Color("#28f5d8") if i % 2 == 0 else Color("#ffffff"), 0.95, 0.0, 5.0)
	_spawn_light_fx(tgt_pos, Color("#28f5d8"), 2.8, 5.8, 0.16)


## Erupting earthen stone shackles / crystalline frost shackles / silk snare bindings on a rooted foe.
func _spawn_root_shackles_fx(tgt: Body, style: String, duration: float) -> void:
	if not is_inside_tree() or tgt == null:
		return
	_ensure_mesh_cache()
	var root := Node3D.new()
	root.position = tgt.pos
	add_child(root)
	var ring_col := "#ffbe55" if style == "stone" else ("#7ceeff" if style == "rime" else "#28f5d8")
	var ring_n := _mi(_mesh_cache.hex_ring, _glow_mat(ring_col, 0.92, true, true), Vector3(0, 0.08, 0), Vector3(0.76, 0.14, 0.76))
	ring_n.name = "RuneRing"
	root.add_child(ring_n)
	if style == "stone":
		# Jagged earthen stone shackles gripping tightly from below
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color("#8e785a")
		smat.roughness = 0.94
		var smat2 := StandardMaterial3D.new()
		smat2.albedo_color = Color("#5f503d")
		smat2.roughness = 0.96
		for k in 6:
			var a := k * TAU / 6.0
			var h_s := 0.56 + 0.16 * float(k % 2)
			var p := Vector3(cos(a) * 0.50, h_s * 0.42, sin(a) * 0.50)
			# Angled inward toward the target's ankles/shins like gripping stone clamps
			var rot := Vector3(-sin(a) * 0.34, a, cos(a) * 0.34)
			root.add_child(_mi(_mesh_cache.crystal, smat if k % 2 == 0 else smat2, p, Vector3(0.18, h_s, 0.18), rot))
		root.add_child(_mi(_mesh_cache.hex_ring, _glow_mat("#ff9c38", 0.78, true, true), Vector3(0, 0.36, 0), Vector3(0.56, 0.10, 0.56)))
	elif style == "rime":
		# Crystalline frost shackles locking around the boots
		var imat := _glow_mat("#c8f4ff", 0.84, false)
		var cmat := _glow_mat("#6beeff", 0.90, true)
		for k in 6:
			var a := k * TAU / 6.0
			var h_s := 0.58 + 0.14 * float(k % 2)
			var p := Vector3(cos(a) * 0.48, h_s * 0.44, sin(a) * 0.48)
			var rot := Vector3(-sin(a) * 0.28, a, cos(a) * 0.28)
			root.add_child(_mi(_mesh_cache.crystal, imat, p, Vector3(0.15, h_s, 0.15), rot))
			root.add_child(_mi(_mesh_cache.crystal, cmat, p, Vector3(0.08, h_s * 0.78, 0.08), rot))
	else:
		# Glowing electric-teal silk snare bindings
		root.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#e8fff9", 0.92), Vector3(0, 0.24, 0), Vector3(0.56, 0.12, 0.56), Vector3(0.18, 0, 0.12)))
		root.add_child(_mi(_mesh_cache.ring_thin, _glow_mat("#28f5d8", 0.90), Vector3(0, 0.44, 0), Vector3(0.52, 0.12, 0.52), Vector3(-0.22, 0.4, -0.14)))
		var strand_m := BoxMesh.new()
		strand_m.size = Vector3(1.15, 0.025, 0.025)
		for k in 4:
			var a := k * PI * 0.25
			root.add_child(_mi(strand_m, _glow_mat("#e8fff9", 0.85, false), Vector3(0, 0.16, 0), Vector3.ONE, Vector3(0, a, 0.35)))
	_spawn_ring_fx(tgt.pos + Vector3(0, 0.08, 0), Basis.IDENTITY, 0.25, 1.25, 0.16, 0.03, 0.24, Color(ring_col), 0.92, 6.0, "hex_ring")
	_reg_fx({"kind": "shackle", "node": root, "tgt": tgt, "style": style, "age": 0.0, "life": duration + 0.15})


func _spawn_shackle_break_fx(pos: Vector3, style: String) -> void:
	if not is_inside_tree():
		return
	var col := Color("#d9a868") if style == "stone" else (Color("#8ef2ff") if style == "rime" else Color("#28f5d8"))
	_spawn_ring_fx(pos + Vector3(0, 0.14, 0), Basis.IDENTITY, 0.30, 1.15, 0.14, 0.02, 0.20, col, 0.86, 7.0, "hex_ring")
	for i in 6:
		var a := i * TAU / 6.0
		var out := Vector3(cos(a), 0.5, sin(a)).normalized()
		if style == "stone":
			_spawn_chunk_fx(pos + Vector3(cos(a) * 0.35, 0.25, sin(a) * 0.35), out * randf_range(3.0, 6.0),
				0.34, Vector3.ONE * 0.11, Color("#8e785a"), 0.95, -16.0, 1.2)
		else:
			_spawn_spark_fx(pos + Vector3(0, 0.25, 0), out * randf_range(4.0, 7.5), 0.20, 0.032, 0.24, 0.04, col, 0.92, -6.0, 4.5)


func _spawn_block_place_fx(pos: Vector3, col: Color) -> void:
	if not is_inside_tree():
		return
	var at := pos + Vector3(0, 0.06, 0)
	_spawn_ring_fx(at, Basis.IDENTITY, 0.45, 1.38, 0.16, 0.03, 0.22, Color("#ffd866"), 0.86, 0.0, "square_ring")
	for i in 4:
		var a := i * PI * 0.5 + PI * 0.25
		var out := Vector3(cos(a), 0, sin(a))
		_spawn_puff_fx(at + out * 0.55, out * 2.2 + Vector3(0, 0.8, 0), 0.30, 0.16, 0.44, col.lightened(0.2), 0.46, false, -1.0, 4.0)


func _spawn_block_chip_fx(pos: Vector3, col: Color) -> void:
	if not is_inside_tree():
		return
	for i in 5:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_chunk_fx(pos + d * 0.25, d * randf_range(3.2, 6.4), 0.34, Vector3.ONE * randf_range(0.09, 0.15),
			col if i % 2 == 0 else col.darkened(0.28), 0.96, -17.0, 1.1)
	for i in 4:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(pos, d * randf_range(4.5, 8.5), 0.18, 0.032, 0.22, 0.04, Color("#ffd866"), 0.94, -9.0, 4.5)


func _spawn_block_shatter_fx(center: Vector3, col: Color, broken: bool) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(center, Basis.IDENTITY, 0.45, 2.25 if broken else 1.75, 0.24, 0.04, 0.30, Color("#ffd866"), 0.94, 0.0, "square_ring")
	_spawn_puff_fx(center, Vector3.ZERO, 0.16, 0.35, 1.25, Color("#fff2b5"), 0.82, true, 0.0, 0.0)
	var shades: Array[Color] = [col, col.darkened(0.30), Color("#7d858e"), Color("#e8b343")]
	var chunk_cnt := 12 if broken else 8
	for i in chunk_cnt:
		var off := Vector3(randf_range(-0.6, 0.6), randf_range(-0.55, 0.6), randf_range(-0.6, 0.6))
		var out := (off + Vector3(0, 0.35, 0)).normalized()
		var vel := out * randf_range(3.6, 8.2) + Vector3(0, randf_range(2.2, 5.6), 0)
		var sz := Vector3(randf_range(0.14, 0.26), randf_range(0.12, 0.24), randf_range(0.14, 0.26))
		_spawn_chunk_fx(center + off, vel, 0.46 + randf() * 0.24, sz, shades[i % shades.size()], 0.98, -18.5, 1.0)
	var sp_cnt := 10 if broken else 6
	for i in sp_cnt:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.1), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(center + d * 0.3, d * randf_range(5.5, 12.0), 0.24 + randf() * 0.14, 0.038, 0.30, 0.04,
			Color("#ffd866") if i % 2 == 0 else Color("#fff4c4"), 0.96, -10.0, 4.0)
	for i in 5:
		var a := i * TAU / 5.0 + randf() * 0.4
		var out := Vector3(cos(a), 0.25, sin(a)).normalized()
		_spawn_puff_fx(center + out * 0.35, out * randf_range(1.8, 3.6), 0.42, 0.26, 0.72, Color("#d9c29e"), 0.54, false, -1.4, 3.6)
	_spawn_light_fx(center, Color("#ffb838"), 3.4, 7.0, 0.22)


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


# ---------- RESTLESS GAMBLER transient spell FX ----------

func _spawn_trail_chips(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var vel: Vector3 = s.vel
	var back: Vector3 = -vel.normalized() if vel.length_squared() > 0.01 else Vector3.BACK
	var jitter := Vector3(randf_range(-0.10, 0.10), randf_range(-0.10, 0.10), randf_range(-0.10, 0.10))
	_spawn_spark_fx(pos + jitter, back * 3.2 + jitter * 4.0, 0.16, 0.026, 0.24, 0.04,
		Color("#ffd24a") if randf() < 0.7 else Color("#fff4d4"), 0.92, -3.0, 4.8)


func _spawn_chips_end_fx(pos: Vector3, hit_target: bool) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(pos, Basis.IDENTITY, 0.14, 0.95 if hit_target else 0.62, 0.14, 0.02, 0.20, Color("#ffd24a"), 0.92, 9.0)
	if hit_target:
		_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.45), 0.12, 0.80, 0.12, 0.02, 0.18, Color("#ff2244"), 0.88, -11.0)
	var sp_cnt: int = 8 if hit_target else 4
	for i: int in sp_cnt:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 1.0), randf_range(-1.0, 1.0)).normalized()
		var col := Color("#ffd24a") if i % 3 == 0 else (Color("#ff2a4d") if i % 3 == 1 else Color("#fff8e6"))
		_spawn_spark_fx(pos, d * randf_range(4.5, 9.5), 0.20 + randf() * 0.10, 0.032, 0.22, 0.04, col, 0.94, -12.0, 4.0)
	# Clattering mini poker chip fragments
	var chip_cnt: int = 4 if hit_target else 2
	for i: int in chip_cnt:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.0), randf_range(-1.0, 1.0)).normalized()
		_spawn_chunk_fx(pos, d * randf_range(3.2, 6.8), 0.36 + randf() * 0.14,
			Vector3(0.11, 0.03, 0.11), Color("#d91e3a") if i % 2 == 0 else Color("#ffd24a"), 0.96, -18.0, 1.2, "chip_cyl", true)
	if hit_target:
		_spawn_light_fx(pos, Color("#ffd24a"), 2.4, 5.2, 0.14)


func _spawn_slot_complete_fx(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	_spawn_ring_fx(pos, Basis.IDENTITY, 0.28, 1.95, 0.22, 0.03, 0.34, Color("#ffd24a"), 0.96, 8.0)
	_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.36), 0.22, 1.65, 0.16, 0.02, 0.30, Color("#ff3355"), 0.88, -10.0)
	_spawn_puff_fx(pos, Vector3.ZERO, 0.18, 0.32, 1.25, Color("#fff4c4"), 0.90, true, 0.0, 0.0)
	var cols: Array[Color] = [Color("#ffd24a"), Color("#fff8e0"), Color("#ff3355"), Color("#38f0ff"), Color("#28f07c")]
	for i: int in 14:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.1), randf_range(-1.0, 1.0)).normalized()
		var c: Color = cols[i % cols.size()]
		_spawn_spark_fx(pos + d * 0.2, d * randf_range(5.5, 11.5), 0.28 + randf() * 0.16, 0.038, 0.30, 0.04, c, 0.96, -6.0, 4.2)
	_spawn_light_fx(pos, Color("#ffd24a"), 4.2, 8.5, 0.24)


func _spawn_cardsplash_cast_fx(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var r_c: float = float(s.r)
	_spawn_ring_fx(pos + Vector3(0.0, -0.35, 0.0), Basis.IDENTITY, r_c * 0.28, r_c * 1.22, 0.20, 0.03, 0.28, Color("#ffd24a"), 0.94, 9.0)
	for i: int in 10:
		var a: float = float(i) * TAU / 10.0
		var d := Vector3(cos(a) * 0.55, randf_range(0.75, 1.25), sin(a) * 0.55).normalized()
		_spawn_spark_fx(pos + Vector3(cos(a) * 0.35, -0.2, sin(a) * 0.35), d * randf_range(5.5, 10.5),
			0.24 + randf() * 0.10, 0.034, 0.28, 0.04, Color("#ffd24a") if i % 2 == 0 else Color("#fff6e0"), 0.94, -8.0, 4.2)


func _spawn_cardboom_cast_fx(s: Dictionary) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var r_c: float = float(s.r)
	_spawn_ring_fx(pos, Basis.IDENTITY, r_c * 0.25, r_c * 1.38, 0.28, 0.04, 0.32, Color("#ffd24a"), 0.96, 8.0)
	_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.42), r_c * 0.20, r_c * 1.22, 0.24, 0.03, 0.28, Color("#ff2244"), 0.92, -10.0)
	for i: int in 16:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 1.0), randf_range(-1.0, 1.0)).normalized()
		var col := Color("#ffd24a") if i % 3 == 0 else (Color("#ff2244") if i % 3 == 1 else Color("#fff8e6"))
		_spawn_spark_fx(pos + d * 0.2, d * randf_range(8.5, 16.5), 0.26 + randf() * 0.14, 0.040, 0.36, 0.05, col, 0.96, -8.0, 3.8)


func _spawn_roulette_crash_fx(pos: Vector3, r: float) -> void:
	if not is_inside_tree():
		return
	var at: Vector3 = pos + Vector3(0.0, 0.08, 0.0)
	var tr: float = maxf(r, 1.35)
	# Golden, emerald, and crimson shockwave rings + bright impact flash
	_spawn_ring_fx(at, Basis.IDENTITY, tr * 0.32, tr * 1.95, 0.30, 0.04, 0.38, Color("#ffd24a"), 0.98, 6.0)
	_spawn_ring_fx(at + Vector3(0.0, 0.12, 0.0), Basis.IDENTITY, tr * 0.25, tr * 1.65, 0.24, 0.03, 0.34, Color("#16e06e"), 0.92, -8.0, "hex_ring")
	_spawn_ring_fx(at + Vector3(0.0, 0.16, 0.0), Basis(Vector3.RIGHT, 0.35), tr * 0.22, tr * 1.45, 0.20, 0.03, 0.30, Color("#ff2244"), 0.88, 9.0)
	_spawn_puff_fx(at + Vector3(0.0, 0.2, 0.0), Vector3.ZERO, 0.20, tr * 0.42, tr * 1.35, Color("#fff4cc"), 0.90, true, 0.0, 0.0)
	# Shattering mahogany wood chunks + flying casino poker chips + flying playing cards
	var wood_cols: Array[Color] = [Color("#4a1c12"), Color("#6b2a1a"), Color("#e8b848"), Color("#0e8044")]
	for i: int in 8:
		var a: float = float(i) * TAU / 8.0 + randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel: Vector3 = out * randf_range(4.0, 8.8) + Vector3(0.0, randf_range(4.5, 9.0), 0.0)
		var sz := Vector3(randf_range(0.16, 0.28), randf_range(0.10, 0.20), randf_range(0.16, 0.28))
		_spawn_chunk_fx(at + out * (tr * 0.45), vel, 0.52 + randf() * 0.24, sz, wood_cols[i % wood_cols.size()], 0.98, -19.0, 1.0)
	for i: int in 6:
		var a: float = float(i) * TAU / 6.0 + randf() * 0.4
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel: Vector3 = out * randf_range(4.5, 9.5) + Vector3(0.0, randf_range(5.0, 9.5), 0.0)
		_spawn_chunk_fx(at + out * (tr * 0.35), vel, 0.54 + randf() * 0.20,
			Vector3(0.16, 0.04, 0.16), Color("#d91e3a") if i % 2 == 0 else Color("#ffd24a"), 0.98, -17.0, 1.1, "chip_cyl", true)
	for i: int in 6:
		var a: float = float(i) * TAU / 6.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a))
		var vel: Vector3 = out * randf_range(3.5, 8.2) + Vector3(0.0, randf_range(5.5, 10.5), 0.0)
		_spawn_chunk_fx(at + out * (tr * 0.30), vel, 0.58 + randf() * 0.22,
			Vector3(1.0, 1.0, 1.0), Color("#fff8ea") if i % 2 == 0 else Color("#ff3355"), 0.96, -12.0, 2.2, "card", true)
	# Emerald, gold & crimson sparks
	var sp_cols: Array[Color] = [Color("#18e878"), Color("#ffd24a"), Color("#ff2848"), Color("#fff8e0")]
	for i: int in 14:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.1), randf_range(-1.0, 1.0)).normalized()
		_spawn_spark_fx(at + d * 0.3, d * randf_range(7.0, 15.5), 0.28 + randf() * 0.16, 0.042, 0.34, 0.05,
			sp_cols[i % sp_cols.size()], 0.96, -10.0, 3.8)
	_spawn_light_fx(at + Vector3(0.0, 0.5, 0.0), Color("#ffd24a"), 5.5, 12.0, 0.30)


func _spawn_rr_muzzle_fx(pos: Vector3, look: Vector3, is_live: bool) -> void:
	if not is_inside_tree():
		return
	var fwd: Vector3 = look.normalized() if look.length_squared() > 0.01 else Vector3.FORWARD
	var b: Basis = _basis_from_normal(fwd)
	if not is_live:
		# Blank / CLICK: crisp smoky silver-white powder flash puff + tiny metallic sparks
		_spawn_ring_fx(pos, b, 0.08, 0.44, 0.08, 0.02, 0.14, Color("#dce4f0"), 0.84, 5.0)
		for i: int in 4:
			var spread := Vector3(randf_range(-0.5, 0.5), randf_range(-0.4, 0.6), randf_range(-0.5, 0.5))
			_spawn_puff_fx(pos + fwd * 0.12, (fwd * 2.2 + spread * 2.8), 0.32 + randf() * 0.12, 0.14, 0.46,
				Color("#d8e0ea"), 0.52, false, 0.8, 4.2)
		for i: int in 4:
			var spread := Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
			_spawn_spark_fx(pos, (fwd + spread * 0.7).normalized() * randf_range(5.0, 9.5), 0.14, 0.024, 0.20, 0.03,
				Color("#f0f5ff") if i % 2 == 0 else Color("#b8c8dc"), 0.92, -6.0, 5.5)
	else:
		# LIVE ROUND / BANG!: blinding golden-crimson magnum muzzle detonation
		_spawn_ring_fx(pos, b, 0.16, 1.35, 0.22, 0.03, 0.22, Color("#ffd24a"), 0.98, 12.0)
		_spawn_ring_fx(pos + fwd * 0.18, b, 0.12, 1.05, 0.16, 0.02, 0.18, Color("#ff2244"), 0.92, -14.0)
		_spawn_puff_fx(pos, fwd * 1.5, 0.16, 0.28, 0.95, Color("#fff8d6"), 0.96, true, 0.0, 2.0)
		for i: int in 10:
			var spread := Vector3(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7), randf_range(-0.7, 0.7))
			_spawn_spark_fx(pos, (fwd * 1.4 + spread).normalized() * randf_range(9.0, 17.5), 0.20 + randf() * 0.10,
				0.038, 0.38, 0.05, Color("#ffd24a") if i % 2 == 0 else Color("#ff2848"), 0.98, -4.0, 4.2)
		_spawn_light_fx(pos, Color("#ffbe38"), 5.5, 10.5, 0.20)


func _spawn_trail_rr(s: Dictionary, is_live: bool) -> void:
	if not is_inside_tree():
		return
	var pos: Vector3 = s.pos
	var vel: Vector3 = s.vel
	var back: Vector3 = -vel.normalized() if vel.length_squared() > 0.01 else Vector3.BACK
	var jitter := Vector3(randf_range(-0.14, 0.14), randf_range(-0.14, 0.14), randf_range(-0.14, 0.14))
	if not is_live:
		_spawn_puff_fx(pos + jitter * 0.5, back * 1.4 + Vector3(0.0, 0.4, 0.0), 0.22, 0.09, 0.28, Color("#d4dce6"), 0.38, false, 0.5, 4.0)
	else:
		_spawn_spark_fx(pos + jitter, back * 4.5 + jitter * 5.0, 0.18, 0.036, 0.42, 0.05,
			Color("#ffd24a") if randf() < 0.6 else Color("#ff2848"), 0.96, 0.0, 4.2)
		if randf() < 0.55:
			_spawn_ring_fx(pos, _basis_from_normal(vel), 0.18, 0.78, 0.10, 0.02, 0.14, Color("#ffd24a"), 0.84, 12.0)


func _spawn_rr_end_fx(pos: Vector3, vel: Vector3, is_live: bool, hit_target: bool) -> void:
	if not is_inside_tree():
		return
	var norm: Vector3 = vel if vel.length_squared() > 0.01 else Vector3.UP
	var b: Basis = _basis_from_normal(norm)
	if not is_live:
		_spawn_ring_fx(pos, b, 0.10, 0.56 if hit_target else 0.38, 0.09, 0.02, 0.16, Color("#dce4f0"), 0.86, 6.0)
		_spawn_puff_fx(pos, Vector3(0.0, 0.6, 0.0), 0.28, 0.16, 0.48, Color("#d4dce6"), 0.48, false, 0.6, 3.8)
		var cnt: int = 6 if hit_target else 3
		for i: int in cnt:
			var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0)).normalized()
			_spawn_spark_fx(pos, d * randf_range(4.5, 9.0), 0.16, 0.028, 0.22, 0.03,
				Color("#ffffff") if i % 2 == 0 else Color("#bcc8d8"), 0.94, -10.0, 4.5)
	else:
		# Explosive golden-crimson starburst!
		var sc: float = 1.35 if hit_target else 0.95
		_spawn_ring_fx(pos, b, 0.24, 2.35 * sc, 0.28, 0.04, 0.32, Color("#ffd24a"), 0.98, 10.0)
		_spawn_ring_fx(pos, Basis.IDENTITY, 0.22, 2.05 * sc, 0.24, 0.03, 0.30, Color("#ff2244"), 0.94, -12.0)
		_spawn_ring_fx(pos, Basis(Vector3.RIGHT, PI * 0.45), 0.18, 1.75 * sc, 0.20, 0.03, 0.26, Color("#fff4c4"), 0.90, 14.0)
		_spawn_puff_fx(pos, Vector3.ZERO, 0.20, 0.45, 1.85 * sc, Color("#fff8d6"), 0.96, true, 0.0, 0.0)
		var sp_cnt: int = 18 if hit_target else 10
		var cols: Array[Color] = [Color("#ffd24a"), Color("#ff2244"), Color("#ffffff"), Color("#ff8c24")]
		for i: int in sp_cnt:
			var d := Vector3(randf_range(-1.0, 1.0), randf_range(-0.7, 1.0), randf_range(-1.0, 1.0)).normalized()
			_spawn_spark_fx(pos + d * 0.2, d * randf_range(9.0, 19.5), 0.28 + randf() * 0.16, 0.044, 0.44, 0.05,
				cols[i % cols.size()], 0.98, -8.0, 3.6)
		_spawn_light_fx(pos, Color("#ffae28"), 6.2, 13.5, 0.28)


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
