extends SceneTree
## MASTER CAPTAIN GUY: every move (hits, damage %, knockback direction), the 3-round burst, the ARC PISTOL charge,
## both grenades (bounce, fuse, stick, delay, blast), the BARRIER rules, the lunge, the ground pound, the
## recovery from offstage, and the roster entry.

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const BotScript := preload("res://scripts/bot.gd")
const DT := 1.0 / 120.0
const DRAG := {"neutral": Vector2.ZERO, "up": Vector2(0, -40), "down": Vector2(0, 40), "left": Vector2(-40, 0), "right": Vector2(40, 0)}

var p: Node
var proj: Node
var foe: Body
var passes := 0
var checks := 0
var hits := []                    # [time, dmg] of every projectile hit since the last fresh()
var clock := 0.0


## You at `at` facing −z (yaw 0), foe at `foe_at` (absolute).
func fresh(at: Vector3, foe_at: Vector3, air := false, foe_air := false) -> void:
	proj.clear()
	p.opponent = foe
	p.rival = null
	p.b.pos = at
	p.b.vel = Vector3()
	p.b.grounded = not air
	p.b.air_jumps = 0
	p.b.used_up = false
	p.b.used_side = false
	p.b.blast_t = 0.0
	p.b.hitstun = 0.0
	p.b.invuln = 0.0
	p.b.damage = 0.0
	p.b.slam = false
	p.b.clear_status()
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	p.aim.active = false
	foe.pos = foe_at
	foe.vel = Vector3()
	foe.damage = 0.0
	foe.invuln = 0.0
	foe.hitstun = 0.0
	foe.grounded = not foe_air
	foe.clear_status()
	hits.clear()
	clock = 0.0


func cast(base: String, dir: String) -> String:
	p.swing.phase = "idle"
	p.start_aim(base)
	p._add_aim(DRAG[dir].x, DRAG[dir].y)
	return p.release_aim().name


## Advance: your swing and spells; optionally your movement. The foe is a dummy that doesn't move.
func run(secs: float, move_player := false, inp := {}) -> void:
	for i in int(round(secs * 120)):
		if move_player:
			p.sim_step(DT, inp)
		p.update_swing(DT)
		proj.tick(DT)
		clock += DT


func check(ok: bool, text: String) -> String:
	checks += 1
	passes += int(ok)
	return ("ok   " if ok else "FAIL ") + text


func dmg(kind: String, dir: String) -> float:
	return float(Combat.move("captain", kind, dir).dmg)


func hdist(a: Vector3, c: Vector3) -> float:
	return Vector2(a.x - c.x, a.z - c.z).length()


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "captain"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	proj.hit.connect(func(_kb: float, _s: bool, d: float, _n: String) -> void: hits.append([clock, d]))
	var o := []
	var n: String
	p.sim_step(DT, {})                                    # first tick: armor on, BARRIER full

	# ---------- BURST CARBINE: three fast rounds, one after another ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -8))
	n = cast("normal", "neutral"); run(0.8)
	var spread: float = hits[-1][0] - hits[0][0] if hits.size() > 0 else 0.0
	o.append(check(hits.size() == 3 and foe.damage == 3.0 * dmg("normal", "neutral") and spread > 0.14 and foe.vel.z < 0.0,
		"%s, foe 8 m ahead: %d rounds hit, %d%% total, first to last %.2f s apart (not hitscan), pushed away %s" % [
		n, hits.size(), foe.damage, spread, foe.vel.z < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -8))
	cast("normal", "neutral")
	var live_rounds := 0
	var in_gun := 0
	for i in 14:
		p.update_swing(DT); proj.tick(DT)
		if i == 12:
			live_rounds = proj.live.filter(func(s: Dictionary) -> bool: return s.t >= s.delay).size()
			in_gun = proj.live.size() - live_rounds
	o.append(check(live_rounds == 1 and in_gun == 2, "BURST CARBINE just after the first round leaves: %d in flight, %d still in the gun (%.2f s apart)" % [
		live_rounds, in_gun, Fighters.BURST_CARBINE.proj.gap]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -16))
	cast("normal", "neutral"); run(0.8)
	o.append(check(foe.damage == 0.0, "BURST CARBINE, foe 16 m ahead (out of range): hit %s" % (foe.damage > 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -8))
	cast("normal", "neutral")
	run(0.12)                                             # the first round is out ...
	p.b.hitstun = 0.3                                     # ... then he's hit: the rest of the burst is cancelled
	run(0.6)
	o.append(check(hits.size() == 1, "BURST CARBINE interrupted by a hit after the first round: %d round(s) land" % hits.size()))
	fresh(Vector3(0, 6, 0), Vector3(0, 6, -6), true, true)
	n = cast("normal", "neutral"); run(0.6)
	o.append(check(hits.size() == 3, "%s in the air: %d rounds hit" % [n, hits.size()]))

	# ---------- ARC PISTOL: power grows with the aim held (capped) ----------
	var pistol := []
	for held in [0.0, 0.45, 0.9, 2.0]:
		fresh(Vector3(0, 0, 0), Vector3(0, 0, -9))
		foe.damage = 40.0
		p.start_aim("special")
		for i in int(round(held * 120)):
			p.sim_step(DT, {})
		n = p.release_aim().name
		var t0 := clock
		run(1.0)
		pistol.append({"held": held, "dmg": foe.damage - 40.0, "kb": foe.vel.length(), "t": hits[0][0] - t0 if hits.size() > 0 else -1.0})
	var cm := Fighters.ARC_PISTOL
	o.append(check(pistol[0].dmg == float(cm.dmg) and pistol[1].dmg == 8.0 and pistol[2].dmg == float(cm.dmg_max) and pistol[3].dmg == float(cm.dmg_max),
		"%s held 0 / 0.45 / 0.9 / 2.0 s: %d%% / %d%% / %d%% / %d%% (full at %.1f s, capped)" % [n, pistol[0].dmg, pistol[1].dmg, pistol[2].dmg, pistol[3].dmg, Kit.CHARGE_FULL]))
	o.append(check(pistol[0].kb < pistol[1].kb and pistol[1].kb < pistol[2].kb and absf(pistol[2].kb - pistol[3].kb) < 0.001,
		"ARC PISTOL knockback grows with the charge: %.1f / %.1f / %.1f / %.1f m/s (foe at 40%%)" % [pistol[0].kb, pistol[1].kb, pistol[2].kb, pistol[3].kb]))
	o.append(check(pistol[0].t > 0.5, "ARC PISTOL is a slow bolt: 9 m in %.2f s after release (%.0f m/s)" % [pistol[0].t, cm.proj.speed]))

	# ---------- TUMBLE FRAG: bounces, fixed fuse, area blast ----------
	fresh(Vector3(0, 0, 0), Vector3(0.5, 0, -7.0))
	p.pitch = Kit.lob_pitch(4.5, 0.0 - (Tune.EYE - 0.25), 15.0, 22.0)
	n = cast("normal", "down")
	var max_b := 0
	var boom_at := -1.0
	var frag_pos := Vector3()
	var t_throw := -1.0
	for i in 240:
		p.update_swing(DT); proj.tick(DT); clock += DT
		for s in proj.live:
			if s.shape == "frag":
				if t_throw < 0.0:
					t_throw = clock - DT
				max_b = maxi(max_b, s.get("bounces", 0))
				if s.has("boom_t") and boom_at < 0.0:
					boom_at = clock
					frag_pos = s.pos
	var fuse_t := boom_at - t_throw
	o.append(check(max_b >= 1 and absf(fuse_t - Fighters.TUMBLE_FRAG.proj.fuse) < 0.02 and foe.damage == dmg("normal", "down"),
		"%s: bounced %d×, went off %.2f s after the throw (fuse %.1f s), hit the foe %.1f m from it for %d%%" % [
		n, max_b, fuse_t, Fighters.TUMBLE_FRAG.proj.fuse, hdist(frag_pos, foe.pos), foe.damage]))
	o.append(check(foe.vel.y > 0.0 and Vector2(foe.vel.x, foe.vel.z).dot(Vector2(foe.pos.x - frag_pos.x, foe.pos.z - frag_pos.z)) > 0.0,
		"TUMBLE FRAG blast throws the foe up and away from it (%.1f m/s)" % foe.vel.length()))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -7.0))
	p.pitch = Kit.lob_pitch(4.5, 0.0 - (Tune.EYE - 0.25), 15.0, 22.0)
	cast("normal", "down")
	var early := 0.0
	for i in int(1.1 * 120):
		p.update_swing(DT); proj.tick(DT)
		early = maxf(early, foe.damage)
	o.append(check(early == 0.0, "TUMBLE FRAG doesn't go off on contact: no damage in the first 1.1 s %s" % (early == 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(6.0, 0, -6.0))
	p.pitch = Kit.lob_pitch(3.0, 0.0 - (Tune.EYE - 0.25), 15.0, 22.0)
	cast("normal", "down"); run(2.0)
	o.append(check(foe.damage == 0.0 and proj.live.is_empty(), "TUMBLE FRAG with the foe well outside the blast: no hit %s, gone afterwards %s" % [foe.damage == 0.0, proj.live.is_empty()]))

	# ---------- CLING CHARGE: sticks to the foe (or the floor), goes off after a fixed delay ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.0))
	p.pitch = Kit.lob_pitch(5.0, 0.9 - (Tune.EYE - 0.25), 17.0, 18.0)
	n = cast("special", "down")
	var stick_at := -1.0
	var stuck_dmg := 0.0
	var went := -1.0
	for i in 300:
		p.update_swing(DT); proj.tick(DT); clock += DT
		for s in proj.live:
			if s.shape == "cling" and s.get("stuck", "") == "foe" and stick_at < 0.0:
				stick_at = clock
				stuck_dmg = foe.damage
		if stick_at > 0.0 and clock < stick_at + 0.5:
			foe.pos.x += 6.0 * DT                     # walks off with it stuck on
		if foe.damage > 0.0 and went < 0.0:
			went = clock
	o.append(check(stick_at > 0.0 and stuck_dmg == 0.0 and absf(went - stick_at - Fighters.CAP_MOVES.special.down.proj.fuse) < 0.02 and foe.damage == dmg("special", "down"),
		"%s at a foe 5 m out: stuck to them %s, went off %.2f s later (rule %.1f s) though they walked 3 m, %d%%" % [
		n, stick_at > 0.0, went - stick_at, Fighters.CAP_MOVES.special.down.proj.fuse, foe.damage]))
	fresh(Vector3(0, 0, 0), Vector3(1.2, 0, -5.0))
	p.pitch = Kit.lob_pitch(3.5, 0.0 - (Tune.EYE - 0.25), 17.0, 18.0)
	cast("special", "down")
	var floor_stuck := false
	var floor_hit_t := -1.0
	var stick_t2 := -1.0
	for i in 300:
		p.update_swing(DT); proj.tick(DT); clock += DT
		for s in proj.live:
			if s.shape == "cling" and s.get("stuck", "") == "floor" and stick_t2 < 0.0:
				floor_stuck = true
				stick_t2 = clock
		if foe.damage > 0.0 and floor_hit_t < 0.0:
			floor_hit_t = clock
	o.append(check(floor_stuck and absf(floor_hit_t - stick_t2 - 0.9) < 0.02 and foe.damage == dmg("special", "down") and foe.vel.y > 0.0,
		"CLING CHARGE short of the foe: stuck to the floor %s, went off %.2f s later and caught the foe ~1.5 m away (%d%%, thrown up %s)" % [
		floor_stuck, floor_hit_t - stick_t2, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -8.0))
	p.pitch = Kit.lob_pitch(3.5, 0.0 - (Tune.EYE - 0.25), 17.0, 18.0)
	cast("special", "down"); run(2.0)
	o.append(check(foe.damage == 0.0, "CLING CHARGE on the floor 4.5 m from the foe (blast 2 m): no hit %s" % (foe.damage == 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.0))
	p.pitch = Kit.lob_pitch(5.0, 0.9 - (Tune.EYE - 0.25), 17.0, 18.0)
	cast("special", "down")
	run(0.6)
	foe.invuln = 2.0                                      # evading when it goes off
	run(1.0)
	o.append(check(foe.damage == 0.0, "CLING CHARGE stuck to a foe who is evading when it goes off: no hit %s" % (foe.damage == 0.0)))

	# ---------- the heavy rifle-butt: STOCK SMASH, STOCK LIFT ----------
	fresh(Vector3(0, 0, 0), Vector3(-1.0, 0, -1.8))
	n = cast("normal", "right"); run(0.6)
	o.append(check(foe.damage == dmg("normal", "right") and foe.vel.x > 0.0, "%s, foe 2 m ahead-left: %d%%, knocked right %s" % [n, foe.damage, foe.vel.x > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(1.0, 0, -1.8))
	n = cast("normal", "left")
	var hit_after := -1.0
	for i in 60:
		p.update_swing(DT); proj.tick(DT)
		if foe.damage > 0.0 and hit_after < 0.0:
			hit_after = (i + 1) * DT
	o.append(check(foe.vel.x < 0.0 and hit_after >= 0.16, "%s: knocked left %s · slow: lands %.2f s after release (the hammer's sweep: 0.10)" % [n, foe.vel.x < 0.0, hit_after]))
	var plain := Body.new(); plain.damage = 60.0
	Combat.apply_hit(plain, "normal", "right", 0.0)
	var smash := Body.new(); smash.damage = 60.0
	Combat.apply_hit(smash, "normal", "right", 0.0, "captain")
	o.append(check(smash.vel.length() > plain.vel.length() and smash.damage - 60.0 > plain.damage - 60.0,
		"STOCK SMASH vs the hammer's RIGHT SWEEP at 60%%: %d%% / %.1f m/s vs %d%% / %.1f m/s" % [smash.damage - 60.0, smash.vel.length(), plain.damage - 60.0, plain.vel.length()]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -3.4))
	cast("normal", "right"); run(0.6)
	o.append(check(foe.damage == 0.0, "STOCK SMASH, foe 3.4 m away (out of reach): hit %s" % (foe.damage > 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(0.3, 1.4, -0.8), false, true)
	n = cast("normal", "up"); run(0.5)
	o.append(check(foe.damage == dmg("normal", "up") and foe.vel.y > Vector2(foe.vel.x, foe.vel.z).length(), "%s, foe just above you: %d%%, launched up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(0, 7.6, -0.6), true, true)
	n = cast("normal", "up"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "up") and foe.vel.y > 0.0, "%s (air), foe above: %d%%, popped up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(1.0, 6, -1.8), true, true)
	n = cast("normal", "left"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "left") and foe.vel.x < 0.0, "%s (air), foe ahead-right: %d%%, knocked left %s" % [n, foe.damage, foe.vel.x < 0.0]))

	# ---------- ARC BLADE: a forward lunge that slashes ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -3.2))
	n = cast("special", "right")
	run(0.7, true)
	o.append(check(foe.damage == dmg("special", "right") and foe.vel.x > 0.0 and -p.b.pos.z > 2.0,
		"%s, foe 3.2 m ahead: lunged %.1f m forward, slashed for %d%%, knocked right %s" % [n, -p.b.pos.z, foe.damage, foe.vel.x > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -9.0))
	n = cast("special", "left")
	run(0.7, true)
	var lunge: float = -p.b.pos.z
	o.append(check(foe.damage == 0.0 and lunge > 3.0 and lunge < 4.5 and p.b.grounded,
		"%s at nothing: carries you %.1f m forward on the ground (15 m/s for 0.22 s + the slide), no hit %s" % [n, lunge, foe.damage == 0.0]))

	# ---------- ORBITAL DROP: spike on contact, shockwave on landing ----------
	fresh(Vector3(0, 8, 0), Vector3(0.3, 5.0, -0.3), true, true)
	n = cast("special", "down")
	run(0.6, true)
	o.append(check(foe.damage == dmg("specialAir", "down") and foe.vel.y < 0.0, "%s onto an airborne foe below: %d%%, spiked %s" % [n, foe.damage, foe.vel.y < 0.0]))
	fresh(Vector3(0, 5, 0), Vector3(2.0, 0, 0), true)
	cast("special", "down")
	run(0.8, true)
	o.append(check(foe.damage == float(Fighters.CAP_MOVES.fx.slam.dmg) and foe.vel.x > 0.0 and foe.vel.y > 0.0 and p.b.grounded,
		"ORBITAL DROP onto the floor: a shockwave hits a foe 2 m away for %d%%, thrown up and away %s" % [foe.damage, foe.vel.x > 0.0 and foe.vel.y > 0.0]))
	fresh(Vector3(0, 5, 0), Vector3(5.0, 0, 0), true)
	cast("special", "down")
	run(0.8, true)
	o.append(check(foe.damage == 0.0, "ORBITAL DROP shockwave, foe 5 m away (radius 3 m): hit %s" % (foe.damage > 0.0)))

	# ---------- THRUST HOP / THRUST DODGE ----------
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	n = cast("special", "up")
	var top := 0.0
	for i in 120:
		p.sim_step(DT, {}); p.update_swing(DT)
		top = maxf(top, p.b.pos.y)
	o.append(check(top > 5.0, "%s from the ground: rises %.1f m (a jump: %.1f m)" % [n, top, Tune.JUMP_V * Tune.JUMP_V / 60.0]))
	fresh(Vector3(0, 20, 0), Vector3(50, 0, 50), true)
	cast("special", "up"); run(0.3, true)
	var vy1: float = p.b.vel.y
	run(0.6, true)
	cast("special", "up"); run(0.3, true)
	o.append(check(vy1 > 10.0 and p.b.vel.y < 0.0, "THRUST HOP twice in one jump: the first boosts you (%.1f m/s up), the second doesn't (%.1f)" % [vy1, p.b.vel.y]))
	fresh(Vector3(0, 10, 0), Vector3(50, 0, 50), true)
	n = cast("special", "right")
	var evaded := false
	for i in 72:
		p.sim_step(DT, {}); p.update_swing(DT)
		if p.b.invuln > 0.0:
			evaded = true
	o.append(check(evaded and p.b.pos.x > 3.0 and -p.b.pos.z > 2.0 and p.b.pos.y > 9.0,
		"%s in the air: %.1f m right and %.1f m forward (slanted), held up (y %.1f), evasion %s" % [n, p.b.pos.x, -p.b.pos.z, p.b.pos.y, evaded]))
	fresh(Vector3(0, 10, 0), Vector3(0.6, 10, -0.8), true, true)
	cast("special", "right")
	for i in 10:
		p.sim_step(DT, {}); p.update_swing(DT)
	var wiz := Body.new()
	o.append(check(not Combat.in_reach(wiz, 0.0, 0.0, p.b, "normal", "neutral") and p.b.invuln > 0.0,
		"THRUST DODGE evasion (%.2f s): hits pass through you" % Fighters.THRUST_DODGE_R.dash.evade))

	# ---------- BARRIER: soak, knockback cut, recharge delay, recharge, empty ----------
	var cap := PlayerScript.new()
	cap.fighter = "captain"
	cap.platforms = proj.platforms
	cap.b.pos = Vector3(0, 0, 0); cap.b.grounded = true
	cap.sim_step(DT, {})
	var full: float = cap.b.barrier
	cap.b.damage = 50.0
	var ref := Body.new(); ref.damage = 50.0; ref.grounded = true
	var kb_ref := Combat.apply_hit(ref, "normal", "up", 0.0)
	cap.b.grounded = true
	var kb_cap := Combat.apply_hit(cap.b, "normal", "up", 0.0)
	o.append(check(full == Kit.BARRIER_MAX and cap.b.damage == 54.0 and cap.b.barrier == Kit.BARRIER_MAX - 4.0,
		"BARRIER full (%.0f): a hammer UPPERCUT (8%%) adds only %d%% (soaks %.0f), BARRIER %.0f left" % [full, cap.b.damage - 50.0, 4.0, cap.b.barrier]))
	o.append(check(absf(kb_cap / kb_ref - Kit.BARRIER_KB * Kit.HEAVY_KB) < 0.001 and absf(cap.b.vel.length() / ref.vel.length() - Kit.BARRIER_KB * Kit.HEAVY_KB) < 0.001
		and absf(cap.b.hitstun / ref.hitstun - Kit.BARRIER_KB * Kit.HEAVY_KB) < 0.001,
		"BARRIER up: knockback ×%.3f (%.1f vs %.1f m/s), hitstun scaled the same" % [kb_cap / kb_ref, cap.b.vel.length(), ref.vel.length()]))
	cap.b.barrier = 10.0                                  # (as if it had soaked a few hits)
	var b0: float = cap.b.barrier
	cap.b.vel = Vector3(); cap.b.hitstun = 0.0
	for i in int(2.9 * 120): cap.sim_step(DT, {})
	var b_wait: float = cap.b.barrier
	for i in int(0.1 * 120 + 120): cap.sim_step(DT, {})
	var b_1s: float = cap.b.barrier
	for i in 360: cap.sim_step(DT, {})
	o.append(check(b_wait == b0 and absf(b_1s - minf(Kit.BARRIER_MAX, b0 + Kit.BARRIER_RATE)) < 0.2 and cap.b.barrier == Kit.BARRIER_MAX,
		"BARRIER recharge: still %.0f after 2.9 s, %.1f one second after the 3 s delay, full (%.0f) later" % [b_wait, b_1s, cap.b.barrier]))
	cap.b.barrier = 3.0
	var d0: float = cap.b.damage
	cap.b.grounded = true
	Combat.apply_hit(cap.b, "special", "left", 0.0)              # a 14% GALE SWEEP breaks it
	o.append(check(cap.b.barrier == 0.0 and cap.b.damage - d0 == 11.0 and cap.b.hitstun < 2.0,
		"BARRIER with 3 left takes a 14%% hit: soaks 3, you take %d%%, now empty (%.0f), no stun beyond the knockback's (%.2f s)" % [cap.b.damage - d0, cap.b.barrier, cap.b.hitstun]))
	var e1 := Body.new(); e1.damage = 50.0
	Combat.apply_hit(e1, "normal", "up", 0.0)
	cap.b.damage = 50.0; cap.b.barrier = 0.0
	Combat.apply_hit(cap.b, "normal", "up", 0.0)
	o.append(check(cap.b.damage == 58.0 and absf(cap.b.vel.length() / e1.vel.length() - Kit.HEAVY_KB) < 0.001,
		"BARRIER empty: full damage (%d%%), knockback ×%.2f (armor only)" % [cap.b.damage - 50.0, cap.b.vel.length() / e1.vel.length()]))
	var spg := Body.new(); spg.damage = 50.0
	Combat.apply_hit(cap.b, "normal", "right", 0.0, "spiderguy")   # other fighters' rules still apply under it
	o.append(check(cap.b.barrier == 0.0 and cap.b.vel.x > 0.0, "a SPIDER-GUY WHIP KICK on an empty-BARRIER CAPTAIN still knocks him right %s" % (cap.b.vel.x > 0.0)))
	cap.respawn(true)
	o.append(check(cap.b.barrier == Kit.BARRIER_MAX, "BARRIER refills on respawn: %.0f" % cap.b.barrier))
	var bot: Node = BotScript.new()
	bot.set_fighter("captain")
	o.append(check(bot.b.armored and bot.b.barrier == Kit.BARRIER_MAX, "the bot as CAPTAIN has the BARRIER too: %.0f" % bot.b.barrier))
	bot.set_fighter("hammer")
	o.append(check(not bot.b.armored and bot.b.barrier == 0.0, "switching from CAPTAIN to another fighter drops the armor and BARRIER %s" % (not bot.b.armored)))
	var hb := Body.new()
	o.append(check(not hb.armored and hb.barrier == 0.0, "nobody else is armored (barrier %.0f)" % hb.barrier))

	# ---------- heavy: slower feet ----------
	var walker := PlayerScript.new()
	walker.fighter = "captain"
	walker.platforms = proj.platforms
	walker.b.pos = Vector3(0, 0, 0); walker.b.grounded = true
	for i in 120: walker.sim_step(DT, {"w": true})
	o.append(check(absf(walker.b.vel.length() - 7.6) < 0.01, "walk speed %.1f m/s (the hammer: %.1f)" % [walker.b.vel.length(), Tune.WALK_SPEED]))

	# ---------- recovery from offstage (jumps already spent): THRUST DODGE + THRUST HOP ----------
	for setup in [[Vector3(20.0, -3.0, 0), Vector3(2.0, -6.0, 0), "6 m out, 3 m below the lip"],
			[Vector3(26.0, -1.0, 0), Vector3(3.0, -4.0, 0), "12 m out, 1 m below"],
			[Vector3(23.0, -4.5, 0), Vector3(6.0, -8.0, 0), "9 m out, 4.5 m below, flying away"]]:
		fresh(setup[0], Vector3(50, 0, 50), true)
		p.b.air_jumps = 1
		p.b.vel = setup[1]
		var safe := false
		var used := []
		for i in 900:
			var P: Body = p.b
			var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0
			var pending: String = p.swing.dir if p.swing.phase != "idle" else ""
			var plan := Kit.captain_recovery(P, ready, pending)
			p.yaw = plan.yaw
			var jump := false
			if plan.act == "dodge":
				cast("special", "right"); used.append("dodge")
			elif plan.act == "hop":
				cast("special", "up"); used.append("hop")
			elif plan.act == "jump":
				jump = true
			var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
			var mv := Vector2(home.dot(Combat.right_of(p.yaw)), home.dot(Combat.fwd_of(p.yaw)))
			p.sim_step(DT, {"move": mv, "jump": jump})
			p.update_swing(DT)
			if P.grounded and absf(P.pos.x) < 14.0:
				safe = true
				break
			if P.pos.y < -25.0:
				break
		o.append(check(safe, "recovery (THRUST DODGE + THRUST HOP) from %s: made it back %s (%s)" % [setup[2], safe, ", ".join(used)]))

	o.append(check(Fighters.ORDER.size() >= 5 and Fighters.ORDER[4] == "captain" and Fighters.INFO.captain.name == "MASTER CAPTAIN GUY" \
		and Fighters.INFO.captain.short == "CAPTAIN" and Combat.move_name("specialAir", "up", "captain") == "THRUST HOP",
		"roster: %s / %s (#%d of %d), recovery %s" % [Fighters.INFO.captain.name, Fighters.INFO.captain.short, Fighters.ORDER.find("captain") + 1,
		Fighters.ORDER.size(), Combat.move_name("specialAir", "up", "captain")]))
	print("CAPTAIN %d/%d\n  " % [passes, checks] + "\n  ".join(o))
	p.free()
	proj.free()
	cap.free()
	walker.free()
	bot.free()
	quit()
