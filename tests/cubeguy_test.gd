extends SceneTree
## CUBE GUY: every move (hits, damage %, knockback direction), the block rules (place, limit, lifetime, cooldown,
## cover, footing, breaking, no trapping), STAIR RAISE, BOUNCE LEAP, BURROW DASH (travel, exit hit, edge stop),
## CUBE DROP (spike + shockwave), recovery from offstage, the roster entry and menu cycling.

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
var hits := []
var clock := 0.0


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


func cast(base: String, dir: String, who: Node = null) -> String:
	var q: Node = who if who else p
	q.swing.phase = "idle"
	q.start_aim(base)
	q._add_aim(DRAG[dir].x, DRAG[dir].y)
	return q.release_aim().name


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
	return float(Combat.move("cube", kind, dir).dmg)


func inside_any_block(b: Body) -> bool:
	for blk: Dictionary in proj.blocks:
		var pl: Phys.Plat = blk.plat
		if b.pos.x + Tune.RADIUS > pl.min.x + 0.01 and b.pos.x - Tune.RADIUS < pl.max.x - 0.01 and b.pos.z + Tune.RADIUS > pl.min.z + 0.01 \
				and b.pos.z - Tune.RADIUS < pl.max.z - 0.01 and b.pos.y + Tune.HEIGHT > pl.min.y + 0.01 and b.pos.y < pl.max.y - 0.01:
			return true
	return false


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "cube"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	proj.hit.connect(func(_kb: float, _s: bool, d: float, _n: String) -> void: hits.append([clock, d]))
	var o := []
	var n: String
	var base_plats: int = proj.platforms.size()
	var S := Kit.CUBE_SIZE

	# ---------- punches and the CHIPPER ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.6))
	n = cast("normal", "neutral"); run(0.4)
	o.append(check(foe.damage == dmg("normal", "neutral") and foe.vel.z < 0.0, "%s, foe 1.6 m ahead: %d%%, pushed away %s" % [n, foe.damage, foe.vel.z < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -3.0))
	cast("normal", "neutral"); run(0.4)
	o.append(check(foe.damage == 0.0, "BLOCK PUNCH, foe 3 m away (reach 2.3): hit %s" % (foe.damage > 0.0)))
	fresh(Vector3(0, 0, 0), Vector3(-1.0, 0, -1.6))
	n = cast("normal", "right")
	var hit_after := -1.0
	for i in 60:
		p.update_swing(DT); proj.tick(DT)
		if foe.damage > 0.0 and hit_after < 0.0:
			hit_after = (i + 1) * DT
	o.append(check(foe.damage == dmg("normal", "right") and foe.vel.x > 0.0 and absf(hit_after - Fighters.CUBE_MOVES.normal.right.t[0]) < 0.02,
		"%s, foe ahead-left: %d%%, knocked right %s, lands %.2f s after release (windup %.2f s)" % [n, foe.damage, foe.vel.x > 0.0, hit_after, Fighters.CUBE_MOVES.normal.right.t[0]]))
	fresh(Vector3(0, 0, 0), Vector3(1.0, 0, -1.6))
	n = cast("normal", "left"); run(0.5)
	o.append(check(foe.damage == dmg("normal", "left") and foe.vel.x < 0.0, "%s: %d%%, knocked left %s" % [n, foe.damage, foe.vel.x < 0.0]))
	var ham_reach := Body.new()
	var far := Body.new(); far.pos = Vector3(0, 0, -2.75)
	o.append(check(Combat.in_reach(ham_reach, 0.0, 0.0, far, "normal", "right") and not Combat.in_reach(ham_reach, 0.0, 0.0, far, "normal", "right", "cube"),
		"reach: the hammer's RIGHT SWEEP hits a foe 2.75 m away, CHIP SWING doesn't (2.5 m, a little shorter)"))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.6))
	n = cast("normal", "down"); run(0.5)
	o.append(check(foe.damage == dmg("normal", "down") and foe.vel.y > 0.0 and foe.vel.z < 0.0, "%s: %d%%, popped up and away %s" % [n, foe.damage, foe.vel.y > 0.0 and foe.vel.z < 0.0]))
	fresh(Vector3(0, 0, 0), Vector3(0.3, 1.4, -0.8), false, true)
	n = cast("normal", "up"); run(0.5)
	o.append(check(foe.damage == dmg("normal", "up") and foe.vel.y > Vector2(foe.vel.x, foe.vel.z).length(), "%s, foe just above: %d%%, launched up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(0, 6, -1.6), true, true)
	n = cast("normal", "neutral"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "neutral") and foe.vel.z < 0.0, "%s (air): %d%%, pushed away %s" % [n, foe.damage, foe.vel.z < 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(0, 7.6, -0.6), true, true)
	n = cast("normal", "up"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "up") and foe.vel.y > 0.0, "%s (air), foe above: %d%%, popped up %s" % [n, foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 8, 0), Vector3(0.3, 6.5, -0.3), true, true)
	n = cast("normal", "down"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "down") and foe.vel.y < 0.0, "%s (air), foe below: %d%%, spiked %s" % [n, foe.damage, foe.vel.y < 0.0]))
	fresh(Vector3(0, 6, 0), Vector3(1.0, 6, -1.6), true, true)
	n = cast("normal", "left"); run(0.4)
	o.append(check(foe.damage == dmg("normalAir", "left") and foe.vel.x < 0.0, "%s (air): %d%%, knocked left %s" % [n, foe.damage, foe.vel.x < 0.0]))

	# ---------- SLAB DOWN: place, limit, cooldown, lifetime ----------
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	n = cast("special", "neutral"); run(0.3, true)
	var blk0: Dictionary = proj.blocks[0] if proj.blocks.size() > 0 else {}
	var pl0: Phys.Plat = blk0.plat if not blk0.is_empty() else null
	o.append(check(proj.blocks.size() == 1 and pl0 != null and absf((pl0.min.z + pl0.max.z) / 2.0 + Kit.CUBE_AHEAD) < 0.01 and pl0.min.y == 0.0
		and absf(pl0.max.y - S) < 0.001 and proj.platforms.size() == base_plats + 1,
		"%s on the ground: one %.1f m cube %.1f m in front, standing on the floor, solid (platforms %d → %d)" % [
		n, S, Kit.CUBE_AHEAD, base_plats, proj.platforms.size()]))
	p.yaw += 1.2                                          # (turn, so the next block has room)
	cast("special", "neutral"); run(0.3, true)
	var during_cd: int = proj.blocks.size()
	run(0.4, true)
	cast("special", "neutral"); run(0.3, true)
	o.append(check(during_cd == 1 and proj.blocks.size() == 2, "cooldown %.1f s: a SLAB DOWN 0.3 s later places nothing (%d), one after the cooldown does (%d)" % [
		Kit.CUBE_COOLDOWN, during_cd, proj.blocks.size()]))
	for k in 2:
		p.yaw += 1.2
		run(0.6, true)
		cast("special", "neutral"); run(0.3, true)
	o.append(check(proj.blocks.size() == Kit.CUBE_MAX and not proj.platforms.has(pl0) and proj.platforms.size() == base_plats + Kit.CUBE_MAX,
		"limit: 4 placements leave %d blocks (max %d), the oldest is gone %s" % [proj.blocks.size(), Kit.CUBE_MAX, not proj.platforms.has(pl0)]))
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral")
	var alive_at := -1.0
	for i in 900:
		p.update_swing(DT); proj.tick(DT); clock += DT
		if not proj.blocks.is_empty():
			alive_at = clock
	var t_place := Fighters.SLAB_DOWN.t[0]
	o.append(check(absf(alive_at - t_place - Kit.CUBE_LIFE) < 0.03 and proj.platforms.size() == base_plats,
		"lifetime: the block lasted %.2f s (rule %.1f s), then it's gone and the stage is back to %d platforms" % [alive_at - t_place, Kit.CUBE_LIFE, proj.platforms.size()]))
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -Kit.CUBE_AHEAD))
	cast("special", "neutral"); run(0.3, true)
	o.append(check(proj.blocks.is_empty() and p.b.cube_cd == 0.0, "SLAB DOWN where the foe stands: nothing placed (never inside a fighter), no cooldown spent %s" % (p.b.cube_cd == 0.0)))
	fresh(Vector3(0, 0, -10.5), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	var bridge: Phys.Plat = proj.blocks[0].plat if proj.blocks.size() > 0 else null
	o.append(check(bridge != null and bridge.min.z < -Kit.STAGE_HALF.y and bridge.min.y == 0.0,
		"SLAB DOWN at the edge: the block sticks out past it at floor level (a ledge you can stand on) %s" % (bridge != null)))

	# ---------- cover: spells stop on a block (and chip it) ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -7.0))
	cast("special", "neutral"); run(0.3, true)
	var wiz_hits := []
	var cover := func() -> void:
		wiz_hits.clear()
		proj.cast(foe, PI, 0.0, p.b, "wizard", "special", "neutral")   # a WATER STREAM at CUBE GUY
		for i in 60:
			proj.tick(DT)
	proj.struck.connect(func(t: Body, _kb: float, _s: bool, _d: float) -> void: wiz_hits.append(t))
	var hp0: float = proj.blocks[0].hp
	cover.call()
	var covered: bool = wiz_hits.is_empty() and p.b.damage == 0.0
	var hp1: float = proj.blocks[0].hp
	proj.clear()
	cover.call()
	o.append(check(covered and hp1 == hp0 - float(Fighters.WATER_STREAM.dmg) and p.b.damage > 0.0,
		"cover: a Wizard's WATER STREAM stops on the block (CUBE GUY takes %s, block %d → %d hp); without it he's hit (%d%%)" % [
		"nothing" if covered else "a hit", hp0, hp1, p.b.damage]))

	# ---------- footing: anyone can stand on a block ----------
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	var walker := PlayerScript.new()
	walker.platforms = proj.platforms
	walker.projectiles = proj
	walker.b.pos = Vector3(0, 4.0, -Kit.CUBE_AHEAD)
	for i in 90: walker.sim_step(DT, {})
	o.append(check(walker.b.grounded and absf(walker.b.pos.y - S) < 0.001, "platform: a hammer dropped onto the block stands on it (y %.2f, grounded %s)" % [walker.b.pos.y, walker.b.grounded]))
	proj.clear()
	for i in 60: walker.sim_step(DT, {})
	o.append(check(walker.b.grounded and walker.b.pos.y == 0.0, "the block goes: he simply drops to the floor (y %.2f)" % walker.b.pos.y))

	# ---------- no trapping: someone inside a block is nudged out ----------
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	walker.b.pos = Vector3(0.1, 0, -Kit.CUBE_AHEAD)
	walker.b.vel = Vector3()
	walker.b.grounded = true
	var stuck_before := inside_any_block(walker.b)
	for i in 2: walker.sim_step(DT, {})
	var out_after := not inside_any_block(walker.b)
	for i in 60: walker.sim_step(DT, {"d": true})
	o.append(check(stuck_before and out_after and walker.b.pos.x > 1.0, "no trapping: a fighter put inside a block is pushed out next tick (%s) and walks away freely (x %.1f)" % [out_after, walker.b.pos.x]))

	# ---------- blocks break ----------
	fresh(Vector3(0, 0, 2.0), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	var blk: Dictionary = proj.blocks[0]
	walker.opponent = foe
	walker.b.pos = Vector3(0, 0, -2.0)
	walker.b.vel = Vector3()
	walker.yaw = PI
	walker.pitch = 0.0
	cast("normal", "neutral", walker)
	for i in 40: walker.update_swing(DT); proj.tick(DT)
	var hp_after_jab: float = blk.hp
	p.swing.phase = "idle"
	cast("normal", "right")
	for i in 40: p.update_swing(DT); proj.tick(DT)
	o.append(check(hp_after_jab == Kit.CUBE_HP - 3.0 and proj.blocks.is_empty() and proj.platforms.size() == base_plats,
		"blocks break: a hammer JAB chips it (%.0f → %.0f hp), a CHIP SWING breaks it in one hit (gone %s)" % [Kit.CUBE_HP, hp_after_jab, proj.blocks.is_empty()]))
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	for i in 5:
		p.b.cube_cd = 0.0
		cast("normal", "neutral")
		for k in 30: p.update_swing(DT); proj.tick(DT)
	o.append(check(proj.blocks.is_empty(), "five BLOCK PUNCHes (4%% each, %.0f hp): the block breaks %s" % [Kit.CUBE_HP, proj.blocks.is_empty()]))

	# ---------- STAIR RAISE ----------
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	n = cast("special", "right"); run(0.4, true)
	var steps: Array = proj.blocks.map(func(x: Dictionary) -> Phys.Plat: return x.plat)
	var stair_ok: bool = steps.size() == 3
	if stair_ok:
		for k in 3:
			var c: Vector3 = (steps[k].min + steps[k].max) / 2.0
			stair_ok = stair_ok and absf(steps[k].min.y - k * S) < 0.001 and c.x > 0.0 and c.z < 0.0
			if k > 0:
				stair_ok = stair_ok and Vector2(c.x, c.z).length() > Vector2((steps[k - 1].min + steps[k - 1].max).x / 2.0, (steps[k - 1].min + steps[k - 1].max).z / 2.0).length()
	o.append(check(stair_ok, "%s: 3 cubes rising %.1f m per step, slanted forward-right, top step %.1f m up" % [n, S, steps[2].max.y if steps.size() == 3 else 0.0]))
	var climber := PlayerScript.new()
	climber.platforms = proj.platforms
	climber.b.pos = Vector3(0, 0, 0)
	climber.b.grounded = true
	climber.yaw = -PI / 4.0
	var top_y := 0.0
	for i in 360:
		var jump := climber.b.grounded and i % 10 == 0
		# a player aims each hop at the next step up: steer toward its middle (and brake once over it)
		var nxt: Vector3 = Vector3()
		for st: Phys.Plat in steps:
			if st.max.y > top_y + 0.01:
				nxt = (st.min + st.max) / 2.0
				break
		var to_step := Vector3(nxt.x - climber.b.pos.x, 0, nxt.z - climber.b.pos.z)
		var hv := Vector3(climber.b.vel.x, 0, climber.b.vel.z)
		var want := to_step * 3.0 - hv * 0.4
		var steer := want.normalized() if want.length() > 0.3 else Vector3()
		var cmv := Vector2(steer.dot(Combat.right_of(climber.yaw)), steer.dot(Combat.fwd_of(climber.yaw)))
		climber.sim_step(DT, {"move": cmv, "jump": jump})
		if climber.b.grounded:
			top_y = maxf(top_y, climber.b.pos.y)
	o.append(check(absf(top_y - 3.0 * S) < 0.01, "climbing: hopping step to step (ordinary jumps, aimed at each next step) reaches the top step (stood at %.1f m)" % top_y))
	climber.free()

	# ---------- air SLAB DOWN: a stepping stone ----------
	fresh(Vector3(0, 4.0, 0), Vector3(50, 0, 50), true)
	p.b.vel = Vector3(0, -2.0, 0)
	cast("special", "neutral")
	var stood := false
	for i in 120:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		if p.b.grounded and p.b.pos.y > 1.0:
			stood = true
	o.append(check(stood and proj.blocks.size() == 1 and p.b.slab_air, "SLAB DOWN in the air: a block right under his feet, he lands on it (y %.1f)" % p.b.pos.y))
	p.b.pos.y += 3.0; p.b.grounded = false; p.b.cube_cd = 0.0
	cast("special", "neutral"); run(0.3, true)
	var second: int = proj.blocks.size()
	o.append(check(second == 1, "a second air SLAB DOWN before touching real ground: refused (%d block)" % second))
	proj.clear()
	for i in 240: p.sim_step(DT, {}); p.update_swing(DT)
	o.append(check(p.b.grounded and p.b.pos.y == 0.0 and not p.b.slab_air, "standing on the stage gives the stepping stone back %s" % (not p.b.slab_air)))

	# ---------- BOUNCE LEAP ----------
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	n = cast("special", "up")
	var top := 0.0
	for i in 150:
		p.sim_step(DT, {}); p.update_swing(DT)
		top = maxf(top, p.b.pos.y)
	o.append(check(top > 6.6, "%s from the ground: rises %.1f m (the hammer's UPDRAFT: 6.0 m; THRUST HOP: 5.7 m)" % [n, top]))
	fresh(Vector3(0, 20, 0), Vector3(50, 0, 50), true)
	cast("special", "up"); run(0.3, true)
	var vy1: float = p.b.vel.y
	run(0.6, true)
	cast("special", "up"); run(0.3, true)
	o.append(check(vy1 > 10.0 and p.b.vel.y < 0.0, "BOUNCE LEAP twice in one trip: the first boosts (%.1f m/s), the second doesn't (%.1f)" % [vy1, p.b.vel.y]))

	# ---------- BURROW DASH ----------
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -5.0))
	n = cast("special", "down")
	var evaded := false
	var hit_t := -1.0
	for i in 120:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT); clock += DT
		if p.b.burrow_t > 0.0 and p.b.invuln > 0.0 and not Combat.in_reach(foe, PI, 0.0, p.b, "normal", "neutral"):
			evaded = true
		if foe.damage > 0.0 and hit_t < 0.0:
			hit_t = clock
	o.append(check(-p.b.pos.z > 4.0 and -p.b.pos.z < 6.0 and evaded, "%s: travels %.1f m under the floor line, attacks pass over him %s" % [n, -p.b.pos.z, evaded]))
	o.append(check(foe.damage == float(Fighters.CUBE_MOVES.fx.burrow.dmg) and foe.vel.y > 0.0, "BURROW DASH exit burst: the foe near where he pops out takes %d%%, thrown up %s" % [foe.damage, foe.vel.y > 0.0]))
	fresh(Vector3(0, 0, -9.0), Vector3(50, 0, 50))
	cast("special", "down")
	var min_z := 0.0
	var ever_off := false
	for i in 240:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		min_z = minf(min_z, p.b.pos.z)
		ever_off = ever_off or p.b.pos.y < -0.5
	o.append(check(min_z > -Kit.STAGE_HALF.y and not ever_off and p.b.grounded,
		"BURROW DASH toward the edge (2 m away): stops at z %.2f (edge -11), never falls off, standing %s" % [min_z, p.b.grounded]))
	fresh(Vector3(0, 8, 0), Vector3(50, 0, 50), true)
	n = cast("special", "right")
	for i in 50: p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
	var air_end: Vector3 = p.b.pos
	o.append(check(air_end.x > 2.0 and air_end.z < -1.0 and air_end.y < 8.0 and air_end.y > 5.0 and p.b.used_side,
		"%s in the air: %.1f m right, %.1f m forward, a little down (y %.1f), once per trip" % [n, air_end.x, -air_end.z, air_end.y]))
	fresh(Vector3(0, 8, 0), Vector3(3.6, 7.2, -2.5), true, true)
	cast("special", "right")
	for i in 60: p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
	o.append(check(foe.damage == float(Fighters.CUBE_MOVES.fx.dive.dmg), "air BURROW DASH exit burst: the foe where it ends takes %d%%" % foe.damage))

	# ---------- CUBE DROP ----------
	o.append(check(Fighters.CUBE_MOVES.specialAir.down.t[0] > Fighters.CAP_MOVES.specialAir.down.t[0],
		"CUBE DROP is slow to start: %.2f s windup (ORBITAL DROP: %.2f s)" % [Fighters.CUBE_MOVES.specialAir.down.t[0], Fighters.CAP_MOVES.specialAir.down.t[0]]))
	fresh(Vector3(0, 8, 0), Vector3(0.3, 5.0, -0.3), true, true)
	n = cast("special", "down")
	run(0.7, true)
	o.append(check(foe.damage == dmg("specialAir", "down") and foe.vel.y < 0.0, "%s onto an airborne foe below: %d%%, spiked %s" % [n, foe.damage, foe.vel.y < 0.0]))
	fresh(Vector3(0, 5, 0), Vector3(2.5, 0, 0), true)
	cast("special", "down")
	var wave_cube := false
	for i in 120:
		p.sim_step(DT, {}); p.update_swing(DT); proj.tick(DT)
		for s in proj.live:
			wave_cube = wave_cube or (s.shape == "burst" and s.spec.get("cube", false) and s.dir == "slam")
	o.append(check(foe.damage == float(Fighters.CUBE_MOVES.fx.slam.dmg) and foe.vel.x > 0.0 and foe.vel.y > 0.0 and p.b.grounded and wave_cube,
		"CUBE DROP onto the floor: a cube-shaped shockwave (%s) hits a foe 2.5 m away for %d%%, up and away %s" % [wave_cube, foe.damage, foe.vel.x > 0.0 and foe.vel.y > 0.0]))
	var w1 := Body.new(); w1.damage = 80.0; w1.grounded = true
	var kb_wave := Combat.apply_hit(w1, "fx", "slam", 0.0, "cube")
	var w2 := Body.new(); w2.damage = 80.0; w2.grounded = true
	var kb_orb := Combat.apply_hit(w2, "fx", "slam", 0.0, "captain")
	o.append(check(kb_wave > kb_orb, "CUBE DROP's shockwave is the bigger punish: %.1f m/s vs ORBITAL DROP's %.1f at 80%%" % [kb_wave, kb_orb]))
	fresh(Vector3(0, 5, 0), Vector3(4.5, 0, 0), true)
	cast("special", "down")
	run(0.9, true)
	o.append(check(foe.damage == 0.0, "CUBE DROP shockwave, foe 4.5 m away (radius %.1f m): hit %s" % [Fighters.CUBE_MOVES.fx.slam.proj.radius, foe.damage > 0.0]))

	# ---------- CHIP SWING vs a MASTER CAPTAIN GUY's BARRIER ----------
	var c1 := Body.new(); Kit.cap_init(c1); c1.grounded = true
	var c2 := Body.new(); Kit.cap_init(c2); c2.grounded = true
	var full_b: float = c1.barrier
	Combat.apply_hit(c1, "normal", "right", 0.0, "cube")
	Combat.apply_hit(c2, "normal", "neutral", 0.0, "cube")
	o.append(check(c1.damage == dmg("normal", "right") and absf(c1.barrier - (full_b - dmg("normal", "right") * Kit.CUBE_CHIP_BARRIER)) < 0.001 \
		and c2.damage == dmg("normal", "neutral") * (1.0 - Kit.BARRIER_SOAK),
		"CHIP SWING cracks a BARRIER: %d%% gets through unsoaked, BARRIER %.0f → %.0f; a BLOCK PUNCH is soaked as usual (%.0f%% of %d)" % [
		c1.damage, full_b, c1.barrier, c2.damage, dmg("normal", "neutral")]))

	# ---------- recovery from offstage (jumps already spent) ----------
	for setup in [[Vector3(20.0, -3.0, 0), Vector3(2.0, -6.0, 0), "6 m out, 3 m below the lip"],
			[Vector3(26.0, -1.0, 0), Vector3(3.0, -4.0, 0), "12 m out, 1 m below"],
			[Vector3(23.0, -4.5, 0), Vector3(6.0, -8.0, 0), "9 m out, 4.5 m below, flying away"]]:
		fresh(setup[0], Vector3(50, 0, 50), true)
		p.b.air_jumps = 1
		p.b.vel = setup[1]
		var safe := false
		var used := []
		var trace := []
		for i in 1200:
			if i % 12 == 0 and OS.get_cmdline_user_args().has("--trace"):
				trace.append("%.1f,%.1f v%.1f/%.1f g%s j%d u%s s%s %s" % [p.b.pos.x, p.b.pos.y, p.b.vel.x, p.b.vel.y, p.b.grounded, p.b.air_jumps, p.b.used_up, p.b.used_side, p.swing.phase])
			var P: Body = p.b
			var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0
			var pending: String = p.swing.dir if p.swing.phase != "idle" else ""
			var plan := Kit.cube_recovery(P, ready, pending)
			p.yaw = plan.yaw
			var jump := false
			if plan.act == "dash":
				cast("special", "right"); used.append("dash")
			elif plan.act == "leap":
				cast("special", "up"); used.append("leap")
			elif plan.act == "slab":
				cast("special", "neutral"); used.append("stone")
			elif plan.act == "jump":
				jump = true
				if P.grounded:
					used.append("jump off stone")
			var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
			var mv := Vector2(home.dot(Combat.right_of(p.yaw)), home.dot(Combat.fwd_of(p.yaw)))
			p.sim_step(DT, {"move": mv, "jump": jump})
			p.update_swing(DT)
			proj.tick(DT)
			if P.grounded and absf(P.pos.x) < 14.0:
				safe = true
				break
			if P.pos.y < -25.0:
				break
		o.append(check(safe, "recovery (BURROW DASH, stepping stone, BOUNCE LEAP) from %s: made it back %s (%s)" % [setup[2], safe, ", ".join(used)]))
		if not trace.is_empty():
			print(" | ".join(trace.slice(0, 40)))

	# ---------- roster, menu cycling, bots ----------
	o.append(check(Fighters.ORDER.size() == 6 and Fighters.ORDER[5] == "cube" and Fighters.INFO.cube.name == "CUBE GUY" \
		and Fighters.INFO.cube.short == "CUBE" and Combat.move_name("specialAir", "down", "cube") == "CUBE DROP",
		"roster: %s / %s (#%d of %d), signature %s" % [Fighters.INFO.cube.name, Fighters.INFO.cube.short, Fighters.ORDER.find("cube") + 1,
		Fighters.ORDER.size(), Combat.move_name("specialAir", "down", "cube")]))
	var mp: Node = PlayerScript.new()                     # a real player with a camera and first-person hands
	mp.cam = Camera3D.new()                               # (_ready isn't run inside SceneTree._init, so give it
	mp.add_child(mp.cam)                                  #  the camera _ready would have made)
	mp.set_fighter("cube")
	mp.b.cube_cd = 0.5; mp.b.slab_air = true; mp.b.burrow_t = 0.2
	mp.set_fighter("hammer")
	var p_clean: bool = mp.b.cube_cd == 0.0 and not mp.b.slab_air and mp.b.burrow_t == 0.0 and mp.rig.has("root") \
		and mp.rig.root != null and mp.fighter == "hammer"
	mp.free()
	var bt: Node = BotScript.new()
	bt.set_fighter("cube")
	bt.b.cube_cd = 0.5; bt.b.slab_air = true; bt.b.burrow_t = 0.2
	bt.set_fighter("wizard")
	var bt_clean: bool = bt.b.cube_cd == 0.0 and not bt.b.slab_air and bt.b.burrow_t == 0.0
	fresh(Vector3(0, 0, 0), Vector3(50, 0, 50))
	cast("special", "neutral"); run(0.3, true)
	proj.clear()
	o.append(check(p_clean and bt_clean and proj.blocks.is_empty() and proj.platforms.size() == base_plats,
		"menu cycling through CUBE GUY leaves nothing behind: player clean %s, bot clean %s, a new match clears every block (%d platforms)" % [
		p_clean, bt_clean, proj.platforms.size()]))
	var hb := BotScript.new()
	hb.platforms = proj.platforms
	hb.projectiles = proj
	hb.target = p.b
	hb.rand = func() -> float: return 0.99
	fresh(Vector3(0, 0, 4.0), Vector3(50, 0, 50))
	p.yaw = PI
	cast("special", "neutral"); run(0.3, true)
	hb.b.pos = Vector3(0, 0, 9.0)
	hb.b.grounded = true
	hb.cooldown = 99.0
	var hb_top := 0.0
	for i in 240:
		hb.tick(DT)
		hb_top = maxf(hb_top, hb.b.pos.y)
	o.append(check(hb_top > S and not inside_any_block(hb.b), "the hammer bot walking into a block hops onto it (rose to %.1f m) instead of pushing at it forever" % hb_top))
	print("CUBE %d/%d\n  " % [passes, checks] + "\n  ".join(o))
	p.free()
	proj.free()
	walker.free()
	bt.free()
	hb.free()
	quit()
