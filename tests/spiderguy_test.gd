extends SceneTree
## SPIDER-GUY: every move (hits, damage %, knockback direction), WEBBED slow, roots and how they break,
## REEL-IN's pull, TETHER ZIP recovery from offstage, the wall cling, the HUNCH rule, and the roster entry.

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
	p.b.clear_status()
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	foe.pos = foe_at
	foe.vel = Vector3()
	foe.damage = 0.0
	foe.invuln = 0.0
	foe.hitstun = 0.0
	foe.grounded = not foe_air
	foe.clear_status()


func cast(base: String, dir: String) -> String:
	p.swing.phase = "idle"
	p.start_aim(base)
	p._add_aim(DRAG[dir].x, DRAG[dir].y)
	return p.release_aim().name


## Advance: your swing and spells; optionally your movement. The foe is a dummy that doesn't move.
func run(secs: float, move_player := false, inp := {}) -> void:
	for i in int(secs * 120):
		if move_player:
			p.sim_step(DT, inp)
		p.update_swing(DT)
		proj.tick(DT)


func check(ok: bool, text: String) -> String:
	checks += 1
	passes += int(ok)
	return ("ok   " if ok else "FAIL ") + text


## A move's damage from the table (so tuning doesn't break the test).
func dmg(kind: String, dir: String) -> float:
	return float(Combat.move("spiderguy", kind, dir).dmg)


func hdist(a: Vector3, c: Vector3) -> float:
	return Vector2(a.x - c.x, a.z - c.z).length()


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "spiderguy"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	var o := []
	var n: String

	# ---------- ground normals ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -8))
	n = cast("normal", "neutral"); run(0.6)
	o.append(check(foe.damage == 2.0 and foe.web_t > 0.0 and foe.vel.z < 0.0 and foe.vel.length() < 5.0,
		"%s, foe 8 m ahead: %d%%, WEBBED %.1f s, nudged away at %.1f m/s (not a launch)" % [n, foe.damage, foe.web_t, foe.vel.length()]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -14))
	cast("normal", "neutral"); run(0.6)
	o.append(check(foe.damage == 0.0, "SILK SHOT, foe 14 m ahead (out of range): hit %s" % (foe.damage > 0.0)))
	# WEBBED: a webbed (hammer) player walks slower, and it wears off
	var walker := PlayerScript.new()
	walker.platforms = proj.platforms
	var walked := []
	for webbed in [false, true]:
		walker.b.pos = Vector3(0, 0, 0); walker.b.vel = Vector3(); walker.b.grounded = true
		walker.b.web_t = 1.2 if webbed else 0.0
		for i in 60: walker.sim_step(DT, {"w": true})
		walked.append(-walker.b.pos.z)
	o.append(check(walked[1] < walked[0] * 0.65 and walked[1] > walked[0] * 0.5,
		"WEBBED: walking 0.5 s covers %.1f m (%.1f m unwebbed, ×%.2f) · not stopped" % [walked[1], walked[0], walked[1] / walked[0]]))
	for i in 120: walker.sim_step(DT, {})
	o.append(check(walker.b.web_t == 0.0, "WEBBED wears off on its own (1.2 s): %s" % (walker.b.web_t == 0.0)))

	# HANDSPRING KICK: hits above / right next to you, straight up
	fresh(Vector3(0, 0, 0), Vector3(0.4, 1.4, -0.8), false, true)
	n = cast("normal", "up"); run(0.3)
	o.append(check(foe.damage == dmg("normal", "up") and foe.vel.y > 0.0 and foe.vel.y > Vector2(foe.vel.x, foe.vel.z).length(),
		"%s, foe just above you: %d%%, launched up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -3.0))
	cast("normal", "up"); run(0.3)
	o.append(check(foe.damage == 0.0, "HANDSPRING KICK, foe 3 m ahead (out of reach): hit %s" % (foe.damage > 0.0)))

	# SNARE NET: lobbed; roots a grounded foe (no knockback) and webs; an airborne one is knocked down and webbed
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.5))
	p.pitch = Kit.lob_pitch(5.5, 0.3 - (Tune.EYE - 0.25), 16.0, 22.0)
	n = cast("normal", "down"); run(0.8)
	o.append(check(foe.damage == dmg("normal", "down") and foe.root_t > 0.0 and foe.vel.length() == 0.0 and foe.web_t > 0.0,
		"%s, grounded foe 5.5 m out: %d%%, ROOTED %.2f s, no knockback %s, webbed %s" % [n, foe.damage, foe.root_t, foe.vel.length() == 0.0, foe.web_t > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 2.5, -3.0), false, true)
	p.pitch = 0.4
	cast("normal", "down"); run(0.8)
	o.append(check(foe.damage == dmg("normal", "down") and foe.vel.y < 0.0 and foe.root_t == 0.0 and foe.web_t > 0.0,
		"SNARE NET vs an airborne foe: %d%%, knocked down %s, not rooted %s, webbed %s" % [foe.damage, foe.vel.y < 0.0, foe.root_t == 0.0, foe.web_t > 0.0]))

	# WHIP KICK: wide roundhouse, sideways
	fresh(Vector3(0, 0, 0), Vector3(-1.0, 0, -1.8))
	n = cast("normal", "right"); run(0.4)
	o.append(check(foe.damage == 7.0 and foe.vel.x > 0.0, "%s, foe 2 m ahead-left: %d%%, knocked right %s" % [n, foe.damage, foe.vel.x > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(1.0, 0, -1.8))
	n = cast("normal", "left"); run(0.4)
	o.append(check(foe.damage == 7.0 and foe.vel.x < 0.0, "%s, foe 2 m ahead-right: knocked left %s" % [n, foe.vel.x < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -4.0))
	cast("normal", "right"); run(0.4)
	o.append(check(foe.damage == 0.0, "WHIP KICK, foe 4 m away (out of reach): hit %s" % (foe.damage > 0.0)))

	# ---------- air normals ----------
	fresh(Vector3(0, 6, 0), Vector3(0, 6, 1.8), true, true)
	n = cast("normal", "neutral"); run(0.4)
	o.append(check(foe.damage == 5.0, "%s, foe right behind you in the air: %d%% (spins all the way round)" % [n, foe.damage]))
	fresh(Vector3(0, 6, 0), Vector3(0, 7.8, -0.6), true, true)
	n = cast("normal", "up"); run(0.4)
	o.append(check(foe.damage == 6.0 and foe.vel.y > 0.0, "%s, foe above you: %d%%, popped up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 8, 0), Vector3(0, 6.6, -1.6), true, true)
	n = cast("normal", "down")
	var y0: float = p.b.pos.y
	run(0.35, true)
	o.append(check(foe.damage == dmg("normalAir", "down") and foe.vel.y < 0.0 and p.b.pos.y < y0 - 1.5 and p.b.pos.z < -1.0,
		"%s, airborne foe below-ahead: %d%%, spiked %s · you dove %.1f m down and %.1f m forward" % [n, foe.damage, foe.vel.y < 0.0, y0 - p.b.pos.y, -p.b.pos.z]))
	fresh(Vector3(0, 6, 0), Vector3(1.0, 6, -1.8), true, true)
	n = cast("normal", "left"); run(0.4)
	o.append(check(foe.damage == 5.0 and foe.vel.x < 0.0, "%s, foe ahead-right in the air: %d%%, knocked left %s" % [n, foe.damage, foe.vel.x < 0.0]))

	# ---------- specials ----------
	# REEL-IN: a line that pulls the foe to ~2.6 m in front of you (a moving hammer player, real physics)
	var fp := PlayerScript.new()
	fp.platforms = proj.platforms
	for setup in [[Vector3(0, 0, -9.0), "grounded foe 9 m ahead"], [Vector3(2.0, 3.0, -6.0), "airborne foe 6 m ahead"]]:
		fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
		p.opponent = fp.b
		fp.b.pos = setup[0]; fp.b.vel = Vector3(); fp.b.damage = 0.0; fp.b.grounded = setup[0].y == 0.0
		fp.b.hitstun = 0.0; fp.b.air_jumps = 1
		var d0 := hdist(fp.b.pos, p.b.pos)
		p.yaw = atan2(-fp.b.pos.x, -fp.b.pos.z)
		p.pitch = atan2(fp.b.pos.y + 0.9 - Tune.EYE, d0)
		n = cast("special", "neutral")
		var hit_t := -1.0
		for i in 150:
			p.update_swing(DT); proj.tick(DT)
			if fp.b.damage > 0.0 and hit_t < 0.0:
				hit_t = i * DT
			if hit_t >= 0.0:
				fp.sim_step(DT, {})
			if hit_t >= 0.0 and fp.b.grounded and i * DT > hit_t + 0.1:
				break
		var d1 := hdist(fp.b.pos, p.b.pos)
		o.append(check(fp.b.damage == dmg("special", "neutral") and d1 < 3.0 and d1 < d0 - 2.0,
			"%s, %s: %d%%, pulled from %.1f m to %.1f m in front of you (landed %s)" % [n, setup[1], fp.b.damage, d0, d1, fp.b.grounded]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -15.0))
	cast("special", "neutral"); run(0.6)
	o.append(check(foe.damage == 0.0, "REEL-IN, foe 15 m ahead (out of reach): hit %s" % (foe.damage > 0.0)))

	# TETHER ZIP: from the ground, aimed at the top platform (8.5 m up) → reeled onto it
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	p.pitch = atan2(8.5 - Tune.EYE, 4.0)
	n = cast("special", "up")
	var top := 0.0
	for i in 180:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		top = maxf(top, p.b.pos.y)
	o.append(check(p.b.grounded and absf(p.b.pos.y - 8.5) < 0.01, "%s from the ground, aimed at the top platform: standing on it %s (y %.1f)" % [n, p.b.grounded, p.b.pos.y]))
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	p.yaw = PI                                            # facing the near edge, aim level: the rim is in the cone
	cast("special", "up")
	run(0.15, true)
	var rim: Vector3 = p.b.zip_to
	o.append(check(p.b.zip_ledge and absf(rim.z - (11.0 - Kit.ZIP_LIP_IN)) < 0.01,
		"TETHER ZIP aimed level toward the edge: anchors on the ledge %s (pulls you to z %.1f, just inside the rim)" % [p.b.zip_ledge, rim.z]))
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	p.yaw = PI
	p.pitch = 1.0                                         # aimed up at open sky: no anchor in the cone
	var start: Vector3 = p.b.pos
	cast("special", "up")
	run(0.5, true)
	o.append(check(not p.b.zip_ledge and p.b.pos.distance_to(start) > 6.0, "TETHER ZIP at open sky: a free zip %.1f m along your aim" % p.b.pos.distance_to(start)))
	fresh(Vector3(0, 20, 0), Vector3(50, 0, 50), true)
	p.pitch = 0.6
	cast("special", "up"); run(0.25, true)
	var zipping: bool = p.b.zip_t > 0.0
	run(0.5, true)
	cast("special", "up"); run(0.2, true)
	o.append(check(zipping and p.b.zip_t == 0.0, "TETHER ZIP twice in one jump: first reels you %s, second doesn't %s" % [zipping, p.b.zip_t == 0.0]))

	# TRIPLINE: strung where the crosshair meets the floor; the first grounded foe to step in is rooted
	fresh(Vector3(0, 0, 0), Vector3(3.0, 0, -5.0))
	p.pitch = -atan2(Tune.EYE, 5.0)
	n = cast("special", "down")
	var traps: int = 0
	for i in 72:
		p.update_swing(DT); proj.tick(DT)
		if i == 40:
			traps = proj.live.filter(func(s: Dictionary) -> bool: return s.shape == "trap").size()
		if foe.damage == 0.0 and i > 40:
			foe.pos.x -= 7.2 * DT                         # walks across the line after it's armed
	run(0.6)
	o.append(check(foe.damage == dmg("special", "down") and foe.root_t > 0.0 and foe.web_t > 0.0 and foe.vel.length() == 0.0,
		"%s 5 m out, foe walks into it: %d%%, ROOTED %.2f s, webbed %s, no knockback %s (line was down %s)" % [n, foe.damage, foe.root_t, foe.web_t > 0.0, foe.vel.length() == 0.0, traps == 1]))
	fresh(Vector3(0, 0, 0), Vector3(0, 1.5, -5.0), false, true)
	p.pitch = -atan2(Tune.EYE, 5.0)
	cast("special", "down"); run(0.8)
	o.append(check(foe.damage == 0.0, "TRIPLINE under a foe in the air: triggered %s" % (foe.damage > 0.0)))
	fresh(Vector3(12.0, 0, 0), Vector3(50, 0, 50))
	p.yaw = -PI / 2                                       # facing +x, off the edge
	cast("special", "down"); run(0.4)
	o.append(check(proj.live.is_empty(), "TRIPLINE aimed past the edge: fizzles %s" % proj.live.is_empty()))

	# LOOP SWING: a pendulum arc to the drag side, slanted forward; dips then rises; kicks whoever it passes
	fresh(Vector3(0, 8, 0), Vector3(2.0, 7.0, -1.4), true, true)
	n = cast("special", "right")
	var x0: float = p.b.pos.x
	var z0: float = p.b.pos.z
	var low := 99.0
	for i in 60:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		low = minf(low, p.b.pos.y)
	o.append(check(p.b.pos.x - x0 > 4.0 and z0 - p.b.pos.z > 2.0 and low < 7.8 and p.b.vel.y > 5.0 and foe.damage == dmg("special", "right") and foe.vel.x > 0.0,
		"%s: swung %.1f m right and %.1f m forward, dipped to %.1f m then rising (%.1f m/s up) · kicked a foe on the way for %d%%, knocked right %s" % [
		n, p.b.pos.x - x0, z0 - p.b.pos.z, low, p.b.vel.y, foe.damage, foe.vel.x > 0.0]))
	var vx_after: float = p.b.vel.x
	cast("special", "left"); run(0.3, true)
	o.append(check(p.b.swing_t == 0.0 and p.b.vel.x > 0.0, "LOOP SWING twice in one jump: the second gives no swing (still drifting right at %.1f m/s, was %.1f)" % [p.b.vel.x, vx_after]))

	# SILK DROP: a net flung down and ahead
	fresh(Vector3(0, 6, 0), Vector3(0, 3.0, -1.5), true, true)
	n = cast("special", "down"); run(0.6)
	o.append(check(foe.damage == 6.0 and foe.vel.y < 0.0 and foe.web_t > 0.0, "%s, airborne foe below-ahead: %d%%, spiked %s, webbed %s" % [n, foe.damage, foe.vel.y < 0.0, foe.web_t > 0.0]))
	fresh(Vector3(0, 4, 0), Vector3(0, 0, -1.6), true)
	cast("special", "down"); run(0.8)
	o.append(check(foe.damage == 6.0 and foe.root_t > 0.0, "SILK DROP onto a grounded foe: %d%%, ROOTED %.2f s" % [foe.damage, foe.root_t]))

	# ---------- roots: the Bender's rules (never block attacks; jump / any hit breaks them) ----------
	var rp := PlayerScript.new()
	rp.platforms = proj.platforms
	rp.b.pos = Vector3(0, 0, 0); rp.b.grounded = true
	Combat.apply_hit(rp.b, "normal", "down", 0.0, "spiderguy")        # a SNARE NET lands on them
	o.append(check(rp.b.root_t == 0.5 and rp.b.hitstun == 0.0, "SNARE NET on a standing player: rooted %.1f s, no hitstun %s" % [rp.b.root_t, rp.b.hitstun == 0.0]))
	for i in 30: rp.sim_step(DT, {"w": true})
	o.append(check(rp.b.pos.length() < 0.001, "rooted, holding W for 0.25 s: moved %.2f m" % rp.b.pos.length()))
	o.append(check(rp.start_aim("normal"), "rooted: can still attack %s" % rp.aim.active))
	rp.aim.active = false
	rp.sim_step(DT, {"jump": true, "w": true})
	for i in 20: rp.sim_step(DT, {"w": true})
	o.append(check(rp.b.root_t == 0.0 and rp.b.pos.length() > 0.3, "rooted, jump: root broken %s, moving again (%.1f m)" % [rp.b.root_t == 0.0, rp.b.pos.length()]))
	var hb := Body.new()
	hb.grounded = true
	Combat.apply_hit(hb, "special", "down", 0.0, "spiderguy")         # TRIPLINE's root
	Combat.apply_hit(hb, "normal", "right", 0.0, "spiderguy")         # ... then a WHIP KICK
	o.append(check(hb.root_t == 0.0 and hb.vel.x > 0.0, "rooted, then hit by WHIP KICK: root broken %s, launched %s" % [hb.root_t == 0.0, hb.vel.x > 0.0]))

	# ---------- light ----------
	var t1 := Body.new(); t1.damage = 50.0
	Combat.apply_hit(t1, "normal", "up", 0.0)
	var t2 := Body.new(); t2.damage = 50.0; t2.light = true
	Combat.apply_hit(t2, "normal", "up", 0.0)
	o.append(check(absf(t2.vel.length() / t1.vel.length() - Kit.LIGHT_KB) < 0.001, "LIGHT: a hammer UPPERCUT launches SPIDER-GUY ×%.2f (%.1f vs %.1f m/s)" % [t2.vel.length() / t1.vel.length(), t2.vel.length(), t1.vel.length()]))

	# ---------- wall cling ----------
	fresh(Vector3(14.4, -1.2, 0), Vector3(50, 0, 50), true)
	p.yaw = PI / 2                                        # facing −x, into the stage's side wall
	p.b.air_jumps = 1
	var held := 0
	for i in 60:
		p.sim_step(DT, {"w": true})
		if p.b.cling_t > 0.0:
			held += 1
	var cling_y: float = p.b.pos.y
	o.append(check(held >= 59 and absf(cling_y + 1.2) < 0.05, "CLING: pressing into the stage wall in the air holds you there (%.2f s, y %.2f)" % [held * DT, cling_y]))
	p.sim_step(DT, {"jump": true, "w": true})
	var vy_jump: float = p.b.vel.y
	var jumps_after: int = p.b.air_jumps
	var landed := false
	for i in 120:
		p.sim_step(DT, {"w": true})
		if p.b.grounded:
			landed = true
			break
	o.append(check(vy_jump > 12.0 and jumps_after == 1 and landed and p.b.pos.x < 14.0,
		"CLING + jump: leapt off at %.1f m/s up (doesn't spend an air jump %s), landed on the stage %s" % [vy_jump, jumps_after == 1, landed]))
	fresh(Vector3(14.4, -2.0, 0), Vector3(50, 0, 50), true)
	p.yaw = PI / 2
	var grabs := 0
	var was := false
	for i in 300:
		p.sim_step(DT, {"w": true})
		if p.b.cling_t > 0.0 and not was:
			grabs += 1
		was = p.b.cling_t > 0.0
	o.append(check(grabs == Kit.CLING_MAX, "CLING limit: holding into the wall while sliding down grabs on %d times per trip into the air (max %d)" % [grabs, Kit.CLING_MAX]))
	fresh(Vector3(14.4, -1.2, 0), Vector3(50, 0, 50), true)
	p.yaw = PI / 2
	for i in 30: p.sim_step(DT, {})
	o.append(check(p.b.clings == 0 and p.b.pos.y < -1.5, "no CLING without holding toward the wall: fell past it %s" % (p.b.clings == 0)))

	# ---------- recovery from offstage (jumps already spent): TETHER ZIP to the ledge (+ cling, + swing) ----------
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
			var lip := Vector3(clampf(P.pos.x, -14, 14), 0, clampf(P.pos.z, -11, 11))
			p.yaw = atan2(-(lip.x - P.pos.x), -(lip.z - P.pos.z))      # face the ledge
			var jump := false
			if p.swing.phase == "idle":
				if P.cling_t > 0.0:
					jump = true
					used.append("cling")
				elif not P.used_up:
					p.pitch = atan2(-(P.pos.y + Tune.EYE), hdist(lip, P.pos))
					cast("special", "up")              # TETHER ZIP to the ledge
					used.append("zip")
			p.sim_step(DT, {"w": p.swing.phase == "idle", "jump": jump})
			p.update_swing(DT)
			if P.grounded and absf(P.pos.x) < 14.0:
				safe = true
				break
			if P.pos.y < -25.0:
				break
		o.append(check(safe, "recovery (TETHER ZIP) from %s: made it back %s (%s)" % [setup[2], safe, ", ".join(used)]))

	# ---------- HUNCH: the tell, the sidestep, the cooldown ----------
	var bot: Node = BotScript.new()
	bot.platforms = proj.platforms
	bot.target = p.b
	bot.rand = func() -> float: return 0.5
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	p.opponent = bot.b
	p.rival = bot
	var trigger := -1.0
	var swing_on := -1.0
	var cue := false
	var dodged_to := Vector3()
	for attempt in 2:
		bot.b.pos = p.b.pos + Vector3(0, 0, -1.8)
		bot.b.vel = Vector3(); bot.b.grounded = true; bot.b.hitstun = 0.0
		bot.yaw = atan2(-(p.b.pos.x - bot.b.pos.x), -(p.b.pos.z - bot.b.pos.z))
		bot.atk = {"phase": "windup", "t": 0.0, "kind": "normal", "dir": "neutral", "hit_done": false}
		bot.cooldown = 99.0
		var dmg0: float = p.b.damage
		for i in 90:
			var cd_before: float = p.b.hunch_cd
			p.sim_step(DT, {}); bot.tick(DT); p.update_swing(DT); proj.tick(DT)
			if p.b.hunch_t > 0.0:
				cue = true
			if attempt == 0 and p.b.hunch_cd > cd_before and trigger < 0.0:
				trigger = (i + 1) * DT
				dodged_to = p.b.vel
			if attempt == 0 and bot.atk.phase == "active" and swing_on < 0.0:
				swing_on = (i + 1) * DT
		if attempt == 0:
			o.append(check(p.b.damage == dmg0 and trigger > 0.0 and absf(swing_on - trigger - Kit.HUNCH_LEAD) < 0.02 and p.b.hunch_cd > Kit.HUNCH_COOLDOWN - 2.0 and cue,
				"HUNCH vs a hammer bot's JAB: tell shown %s, sidestep %.2f s before the swing went active (rule: %.2f s) at %.1f m/s · hit dodged %s" % [
				cue, swing_on - trigger, Kit.HUNCH_LEAD, Vector2(dodged_to.x, dodged_to.z).length(), p.b.damage == dmg0]))
		else:
			o.append(check(p.b.damage > dmg0 and cue, "HUNCH on cooldown (%.1f s left): a second JAB right away lands (%d%%) · the tell still shows %s" % [p.b.hunch_cd, p.b.damage - dmg0, cue]))
		cue = false
	# a spell after the cooldown: dodged
	p.rival = null
	p.b.hitstun = 0.0; p.b.vel = Vector3(); p.b.pos = Vector3(0, 0, 0); p.b.grounded = true
	for i in int(Kit.HUNCH_COOLDOWN * 120): p.sim_step(DT, {})
	var wiz := Body.new()
	wiz.pos = Vector3(0, 0, -9.0)
	proj.cast(wiz, PI, 0.0, p.b, "wizard", "special", "neutral")    # WATER STREAM, straight at you
	var dmg1: float = p.b.damage
	for i in 60:
		p.sim_step(DT, {}); proj.tick(DT)
	o.append(check(p.b.damage == dmg1 and p.b.hunch_cd > Kit.HUNCH_COOLDOWN - 2.0, "HUNCH ready again after %.0f s: a WATER STREAM at you is sidestepped (hit %s)" % [Kit.HUNCH_COOLDOWN, p.b.damage > dmg1]))
	var toward := Vector3()
	p.b.hunch_cd = 0.0; p.b.pos = Vector3(10.0, 0, 0); p.b.vel = Vector3(); p.b.invuln = 0.0
	proj.clear()
	wiz.pos = Vector3(10.0, 0, -9.0)
	proj.cast(wiz, PI, 0.0, p.b, "wizard", "special", "neutral")
	for i in 30:
		p.sim_step(DT, {}); proj.tick(DT)
		if p.b.invuln > 0.0 and toward == Vector3():
			toward = p.b.vel
	o.append(check(toward.x < 0.0, "HUNCH sidestep near the +x edge goes toward the middle (%.1f m/s in x)" % toward.x))

	o.append(check(Fighters.ORDER.size() == 4 and Fighters.ORDER[3] == "spiderguy" and Fighters.INFO.spiderguy.name == "SPIDER-GUY" \
		and Combat.move_name("specialAir", "up", "spiderguy") == "TETHER ZIP",
		"roster: %s (#%d of %d), recovery %s" % [Fighters.INFO.spiderguy.name, Fighters.ORDER.find("spiderguy") + 1, Fighters.ORDER.size(), Combat.move_name("specialAir", "up", "spiderguy")]))
	print("SPIDERGUY %d/%d\n  " % [passes, checks] + "\n  ".join(o))
	p.free()
	proj.free()
	walker.free()
	fp.free()
	rp.free()
	bot.free()
	quit()
