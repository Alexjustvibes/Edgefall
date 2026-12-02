extends SceneTree
## The Bender: every move (hits, damage %, knockback direction), roots and how they break, the element
## interactions (SEAR, ice patch, STONESKIN, gust vs airborne, slung stones), and recovery from offstage.

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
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
	p.b.pos = at
	p.b.vel = Vector3()
	p.b.grounded = not air
	p.b.air_jumps = 0
	p.b.used_up = false
	p.b.used_side = false
	p.b.blast_t = 0.0
	p.b.hitstun = 0.0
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


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "bender"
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
	n = cast("normal", "neutral"); run(0.8)
	o.append(check(foe.damage == 3.0 and foe.vel.z < 0.0, "%s (rime), foe 8 m ahead: %d%%, pushed away %s" % [n, foe.damage, foe.vel.z < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -16))
	cast("normal", "neutral"); run(0.8)
	o.append(check(foe.damage == 0.0, "RIME DART, foe 16 m ahead (out of range): hit %s" % (foe.damage > 0.0)))
	# the ramp: chain darts and each comes out faster
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	var cycles := []
	for k in 4:
		cast("normal", "neutral")
		var ticks := 0
		while p.swing.phase != "idle" and ticks < 200:
			p.update_swing(DT); proj.tick(DT); ticks += 1
		cycles.append(ticks * DT)
	o.append(check(cycles[3] < cycles[0] * 0.8 and p.b.ramp == 3, "RIME DART chain (ramp): cycle %.2f → %.2f → %.2f → %.2f s, stacks %d" % [cycles[0], cycles[1], cycles[2], cycles[3], p.b.ramp]))
	for i in 120: p.sim_step(DT, {})
	o.append(check(p.b.ramp == 0, "RIME DART stacks drop after a 1 s pause: %d" % p.b.ramp))

	# CINDER ARC: upcurve, sends them straight up
	fresh(Vector3(0, 0, 0), Vector3(0, 2.5, -4.5), false, true)
	n = cast("normal", "up"); run(0.8)
	var horiz := Vector2(foe.vel.x, foe.vel.z).length()
	o.append(check(foe.damage == 6.0 and foe.vel.y > 0.0 and horiz < 0.01, "%s (cinder), foe 2.5 m up and 4.5 m ahead: %d%%, sent straight up %s, scorched %s" % [n, foe.damage, foe.vel.y > 0.0 and horiz < 0.01, foe.scorch_t > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -7))
	cast("normal", "up"); run(0.8)
	o.append(check(foe.damage == 0.0, "CINDER ARC vs a grounded foe 7 m out: curves up over them, hit %s" % (foe.damage > 0.0)))

	# RIME ROOT: lobbed ice; roots a grounded foe and leaves an ice patch, spikes an airborne one
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.6))
	p.pitch = Kit.lob_pitch(5.6, 0.3 - (Tune.EYE - 0.25), 17.0, 26.0)
	n = cast("normal", "down"); run(0.6)
	var patches: int = proj.live.filter(func(s: Dictionary) -> bool: return s.shape == "patch").size()
	o.append(check(foe.damage == 5.0 and foe.root_t > 0.0 and foe.vel.length() == 0.0 and patches == 1,
		"%s (rime), grounded foe 5.6 m out: %d%%, rooted %.2f s, no knockback %s, ice patch left %s" % [n, foe.damage, foe.root_t, foe.vel.length() == 0.0, patches == 1]))
	run(0.05)
	o.append(check(foe.iced_t > 0.0, "foe standing on the ice patch: iced %s" % (foe.iced_t > 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(0, 3.0, -3.0), false, true)
	p.pitch = 0.5
	cast("normal", "down"); run(0.6)
	o.append(check(foe.damage == 5.0 and foe.vel.y < 0.0 and foe.root_t == 0.0, "RIME ROOT vs an airborne foe: %d%%, spiked down %s, not rooted %s" % [foe.damage, foe.vel.y < 0.0, foe.root_t == 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	p.pitch = -0.3
	cast("normal", "down"); run(0.8)
	patches = proj.live.filter(func(s: Dictionary) -> bool: return s.shape == "patch").size()
	o.append(check(patches == 1, "RIME ROOT that misses: an ice patch where it lands %s" % (patches == 1)))

	# GUST PALM: wide swat, sideways; gust hits harder on airborne foes
	fresh(Vector3(0, 0, 0), Vector3(-1.0, 0, -1.8))
	n = cast("normal", "right"); run(0.4)
	var ground_kb := foe.vel.length()
	o.append(check(foe.damage == 4.0 and foe.vel.x > 0.0, "%s (gust), foe 2 m ahead-left: %d%%, knocked right %s" % [n, foe.damage, foe.vel.x > 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(1.0, 0, -1.8))
	n = cast("normal", "left"); run(0.4)
	o.append(check(foe.damage == 4.0 and foe.vel.x < 0.0, "%s, foe 2 m ahead-right: knocked left %s" % [n, foe.vel.x < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(-1.0, 0.5, -1.8), false, true)
	cast("normal", "right"); run(0.4)
	o.append(check(absf(foe.vel.length() / ground_kb - Kit.GUST_AIR_KB) < 0.01, "GUST PALM vs an airborne foe: knockback ×%.2f (gust bonus)" % (foe.vel.length() / ground_kb)))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -4.0))
	cast("normal", "right"); run(0.4)
	o.append(check(foe.damage == 0.0, "GUST PALM, foe 4 m away (out of reach): hit %s" % (foe.damage > 0.0)))

	# ---------- air normals ----------
	fresh(Vector3(0, 6, 0), Vector3(0, 6, 1.8), true, true)
	n = cast("normal", "neutral"); run(0.4)
	o.append(check(foe.damage == 5.0, "%s (gust), foe right behind you in the air: %d%%" % [n, foe.damage]))
	fresh(Vector3(0, 6, 0), Vector3(0, 3.0, -1.5), true, true)
	n = cast("normal", "down"); run(0.6)
	o.append(check(foe.damage == 9.0 and foe.vel.y < 0.0, "%s (stone downcurve), airborne foe below-ahead: %d%%, spiked %s" % [n, foe.damage, foe.vel.y < 0.0]))
	fresh(Vector3(0, 4, 0), Vector3(0, 0, -1.6), true)
	cast("normal", "down"); run(0.8)
	o.append(check(foe.damage == 9.0 and foe.root_t > 0.0, "QUARRY DROP onto a grounded foe: %d%%, rooted %.2f s" % [foe.damage, foe.root_t]))
	fresh(Vector3(0, 6, 0), Vector3(0, 6, -3.0), true, true)
	n = cast("normal", "left"); run(0.5)
	o.append(check(foe.damage >= 6.0 and foe.vel.x < 0.0, "%s (rime fan of 3), foe 3 m ahead: %d%%, knocked left %s" % [n, foe.damage, foe.vel.x < 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(0, 6, -10.0), true, true)
	cast("normal", "right"); run(0.5)
	o.append(check(foe.damage == 0.0, "SLEET FAN, foe 10 m ahead (out of range): hit %s" % (foe.damage > 0.0)))

	# ---------- specials ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -10.0))
	p.pitch = Kit.lob_pitch(10.0, 0.9 - (Tune.EYE - 0.25), 13.0, 4.0)
	n = cast("special", "neutral")
	var when := -1.0
	for i in 240:
		p.update_swing(DT); proj.tick(DT)
		if foe.damage > 0.0 and when < 0.0:
			when = i * DT
	o.append(check(foe.damage == 12.0 and foe.vel.z < 0.0 and when > 0.8, "%s (stone), foe 10 m ahead: %d%% at %.2f s (slow), knocked away %s" % [n, foe.damage, when, foe.vel.z < 0.0]))

	# STONESKIN: bracing for a stone special halves knockback from a hammer uppercut
	var t1 := Body.new()
	t1.damage = 50.0
	Combat.apply_hit(t1, "normal", "up", 0.0)
	var t2 := Body.new()
	t2.damage = 50.0
	t2.brace_t = 0.05
	Combat.apply_hit(t2, "normal", "up", 0.0)
	o.append(check(absf(t2.vel.length() / t1.vel.length() - 0.5) < 0.001 and t1.damage == t2.damage, "STONESKIN: hammer UPPERCUT knockback %.1f → %.1f m/s while braced (damage unchanged %s)" % [t1.vel.length(), t2.vel.length(), t1.damage == t2.damage]))
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral")
	run(0.1)
	o.append(check(p.b.brace_t > 0.0, "QUARRY SHOT windup braces you (STONESKIN on) %s" % (p.b.brace_t > 0.0)))

	# GALE HOP: high jump + a push-away ring of wind if it starts on the ground
	fresh(Vector3(0, 0, 0), Vector3(1.2, 0, 0))
	n = cast("special", "up")
	var top := 0.0
	for i in 150:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		top = maxf(top, p.b.pos.y)
	o.append(check(top > 6.0 and foe.damage == 4.0 and foe.vel.x > 0.0, "%s (gust) from the ground: rose %.1f m · push hit a foe 1.2 m away for %d%%, blown away %s" % [n, top, foe.damage, foe.vel.x > 0.0]))
	fresh(Vector3(0, 20, 0), Vector3(50, 0, 50), true)
	cast("special", "up"); run(0.4, true)
	var vy1: float = p.b.vel.y
	cast("special", "up"); run(0.25, true)
	o.append(check(vy1 > 10.0 and p.b.vel.y < 5.0, "GALE HOP twice in one jump: first launches (%.1f m/s up), second doesn't (%.1f m/s)" % [vy1, p.b.vel.y]))

	# QUARRY PILLAR: erupts where the crosshair meets the floor, launches straight up
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.0))
	p.pitch = -atan2(Tune.EYE, 5.0)
	n = cast("special", "down"); run(1.0)
	o.append(check(foe.damage == 11.0 and foe.vel.y > 0.0 and Vector2(foe.vel.x, foe.vel.z).length() < 0.6, "%s (stone), crosshair on a foe's feet 5 m out: %d%%, launched straight up at %.1f m/s" % [n, foe.damage, foe.vel.y]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.0))
	p.pitch = -atan2(Tune.EYE, 5.0)
	cast("special", "down")
	for i in 120:
		p.update_swing(DT); proj.tick(DT)
		foe.pos.x += 7.2 * DT                         # walks off the warning ring
	o.append(check(foe.damage == 0.0, "QUARRY PILLAR vs a foe walking away during the warning: hit %s" % (foe.damage > 0.0)))
	fresh(Vector3(12.0, 0, 0), Vector3(50, 0, 50))
	p.yaw = -PI / 2                                     # facing +x, off the edge
	cast("special", "down"); run(0.4)
	o.append(check(proj.live.is_empty(), "QUARRY PILLAR aimed past the edge: fizzles %s" % proj.live.is_empty()))

	# CINDER CURVE: bends across the crosshair ~7 m out; SEAR on the second cinder hit
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -7.0))
	n = cast("special", "left"); run(0.8)
	var first := foe.damage
	var curve_dmg: float = Combat.move("bender", "special", "left").dmg
	o.append(check(first == curve_dmg and foe.scorch_t > 0.0, "%s (cinder), foe 7 m ahead: %d%%, scorched %s" % [n, first, foe.scorch_t > 0.0]))
	foe.pos = Vector3(0, 0, -7.0); foe.vel = Vector3()
	cast("special", "right"); run(0.8)
	o.append(check(foe.damage - first == curve_dmg + Kit.SEAR_BONUS, "SEAR: a second cinder hit on the scorched foe deals %d%% (%d + %d)" % [foe.damage - first, curve_dmg, Kit.SEAR_BONUS]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -7.0))
	p.yaw = 0.0
	var mid_x := 0.0
	cast("special", "left")
	for i in 60:
		p.update_swing(DT); proj.tick(DT)
		for s in proj.live:
			if absf(s.pos.z + 3.5) < 0.2:
				mid_x = s.pos.x
	o.append(check(mid_x > 0.3, "CINDER CURVE ← halfway out is %.1f m to the right of your aim (it swings wide, then bends left)" % mid_x))

	# EMBER DASH: fiery horizontal dash, once per trip into the air, hits what you pass through
	fresh(Vector3(0, 8, 0), Vector3(2.4, 8, -1.6), true, true)
	n = cast("special", "right")
	var x0: float = p.b.pos.x
	var z0: float = p.b.pos.z
	run(0.35, true)
	o.append(check(p.b.pos.x - x0 > 3.0 and p.b.pos.z - z0 < -1.5 and foe.damage == 6.0 and foe.vel.x > 0.0,
		"%s (cinder): dashed %.1f m right and %.1f m forward · hit a foe in the way for %d%%, knocked right %s" % [n, p.b.pos.x - x0, z0 - p.b.pos.z, foe.damage, foe.vel.x > 0.0]))
	cast("special", "left"); run(0.35, true)
	o.append(check(p.b.vel.x > 0.0, "EMBER DASH twice in one jump: the second gives no boost (still drifting right at %.1f m/s)" % p.b.vel.x))

	# QUARRY SLAM: spike on the way down, shockwave on the floor
	fresh(Vector3(0, 8, 0), Vector3(0, 4.5, 0), true, true)
	n = cast("special", "down")
	var hung := false
	for i in 90:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		if foe.damage > 0.0 and p.b.blast_t > 0.0 and p.b.vel.length() < 0.5:
			hung = true
	o.append(check(foe.damage == 9.0 and foe.vel.y < 0.0 and hung, "%s (stone) onto an airborne foe below: %d%%, spiked %s, you hang at the impact %s" % [n, foe.damage, foe.vel.y < 0.0, hung]))
	fresh(Vector3(0, 6, 0), Vector3(1.6, 0, 0), true)
	cast("special", "down")
	for i in 120:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
	o.append(check(foe.damage == 6.0 and foe.vel.x > 0.0 and foe.vel.y > 0.0, "QUARRY SLAM into the floor: shockwave hit a foe 1.6 m away for %d%%, thrown up and away %s" % [foe.damage, foe.vel.x > 0.0 and foe.vel.y > 0.0]))

	# ---------- element interactions ----------
	var a1 := Body.new()
	a1.damage = 40.0
	a1.grounded = true
	Combat.apply_hit(a1, "normal", "neutral", 0.0)
	var a2 := Body.new()
	a2.damage = 40.0
	a2.grounded = true
	a2.iced_t = 0.1
	Combat.apply_hit(a2, "normal", "neutral", 0.0)
	o.append(check(absf(a2.vel.length() / a1.vel.length() - Kit.ICE_KB) < 0.001, "ICE PATCH: a hammer JAB on a foe standing on ice launches ×%.2f" % (a2.vel.length() / a1.vel.length())))
	# sliding on ice: friction ×0.2
	var slider := PlayerScript.new()
	slider.platforms = proj.platforms
	var slid := []
	for iced in [false, true]:
		slider.b.pos = Vector3(0, 0, 0); slider.b.vel = Vector3(0, 0, -8); slider.b.grounded = true
		for i in 30:
			slider.b.iced_t = 0.1 if iced else 0.0
			slider.sim_step(DT, {})
		slid.append(-slider.b.pos.z)
	o.append(check(slid[1] > slid[0] * 2.0, "coasting from 8 m/s for 0.25 s: slid %.1f m on stone, %.1f m on ice" % [slid[0], slid[1]]))
	# slung stone: QUARRY SHOT, then a GUST PALM flings it along your aim
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -14.0))
	p.pitch = 0.05
	cast("special", "neutral")
	while p.swing.phase != "idle":
		p.update_swing(DT); proj.tick(DT)
	cast("normal", "right")
	var fast := 0.0
	for i in 120:
		p.update_swing(DT); proj.tick(DT)
		for s in proj.live:
			fast = maxf(fast, (s.vel as Vector3).length())
	o.append(check(fast > 25.0 and foe.damage == 12.0 + Kit.SLING_BONUS, "SLINGSTONE: GUST PALM right after a QUARRY SHOT flings it at %.0f m/s (was 13) and it hits for %d%% (12 + %d)" % [fast, foe.damage, Kit.SLING_BONUS]))

	# ---------- roots: what breaks them (and what they don't stop) ----------
	var rp := PlayerScript.new()                        # a rooted player
	rp.platforms = proj.platforms
	rp.b.pos = Vector3(0, 0, 0); rp.b.grounded = true
	rp.b.root_t = 0.6
	for i in 30: rp.sim_step(DT, {"w": true})
	o.append(check(rp.b.pos.length() < 0.001, "rooted, holding W for 0.25 s: moved %.2f m" % rp.b.pos.length()))
	o.append(check(rp.start_aim("normal"), "rooted: can still attack %s" % rp.aim.active))
	rp.aim.active = false
	rp.sim_step(DT, {"jump": true, "w": true})
	for i in 20: rp.sim_step(DT, {"w": true})
	o.append(check(rp.b.root_t == 0.0 and rp.b.pos.length() > 0.3, "rooted, jump: root broken %s, moving again (%.1f m)" % [rp.b.root_t == 0.0, rp.b.pos.length()]))
	var hb := Body.new()
	hb.grounded = true
	hb.root_t = 0.6
	Combat.apply_hit(hb, "normal", "left", 0.0)
	o.append(check(hb.root_t == 0.0, "rooted, hit by a hammer sweep: root broken %s" % (hb.root_t == 0.0)))
	rp.b.pos = Vector3(0, 0, 0); rp.b.vel = Vector3(); rp.b.grounded = true; rp.b.root_t = 0.6
	for i in 90: rp.sim_step(DT, {})
	o.append(check(rp.b.root_t == 0.0, "a root wears off on its own (0.6 s): %s" % (rp.b.root_t == 0.0)))

	# ---------- recovery from offstage (jumps already spent) ----------
	for setup in [[Vector3(20.0, -3.0, 0), Vector3(2.0, -6.0, 0), "6 m out, 3 m below the lip"],
			[Vector3(26.0, -1.0, 0), Vector3(3.0, -4.0, 0), "12 m out, 1 m below"],
			[Vector3(23.0, -4.5, 0), Vector3(6.0, -8.0, 0), "9 m out, 4.5 m below, flying away"]]:
		fresh(setup[0], Vector3(50, 0, 50), true)
		p.b.air_jumps = 1
		p.b.vel = setup[1]
		var safe := false
		for i in 900:
			var P: Body = p.b
			p.yaw = atan2(P.pos.x, P.pos.z)            # face the stage
			if p.swing.phase == "idle":
				if absf(P.pos.x) - 14.0 > 3.0 and not P.used_side:
					cast("special", "right")          # EMBER DASH, still facing the stage (it slants forward)
				elif P.vel.y < 0.0 and P.pos.y < 1.0 and not P.used_up:
					cast("special", "up")             # GALE HOP
			p.sim_step(DT, {"w": p.swing.phase == "idle"})
			p.update_swing(DT)
			if P.grounded and absf(P.pos.x) < 14.0:
				safe = true
				break
			if P.pos.y < -25.0:
				break
		o.append(check(safe, "recovery (EMBER DASH + GALE HOP) from %s: made it back %s" % [setup[2], safe]))
	o.append(check(Combat.move_name("special", "up", "bender") == "GALE HOP" and Fighters.INFO.bender.name == "THE BENDER", "roster: %s, recovery %s" % [Fighters.INFO.bender.name, Combat.move_name("specialAir", "up", "bender")]))
	print("BENDER %d/%d\n  " % [passes, checks] + "\n  ".join(o))
	p.free()
	proj.free()
	slider.free()
	rp.free()
	quit()
