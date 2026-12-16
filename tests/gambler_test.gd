extends SceneTree
## RESTLESS GAMBLER: every move (POKER CHIPS, CARD UPPERCUT, KICKSLAM ground/air, dual-hand LEFT/RIGHT HOOK,
## SLOT MACHINE random buffs [speed/strength/jump/jackpot] + cooldown, CARD SPLASH recovery + burst,
## CARD EXPLOSION 360° blast, ROULETTE TABLE overhead drop, RUSSIAN ROULETTE escalating 6-chamber odds & reload),
## offstage recovery, bot AI, and roster #7 of 7.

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


func cast(base: String, dir: String) -> String:
	p.swing.phase = "idle"
	p.start_aim(base)
	p._add_aim(DRAG[dir].x, DRAG[dir].y)
	return p.release_aim().name


func run(secs: float, inp := {}) -> void:
	var n := int(roundf(secs / DT))
	for i in n:
		p.sim_step(DT, inp)
		p.update_swing(DT)
		proj.tick(DT)


func check(ok: bool, msg: String) -> String:
	checks += 1
	if ok:
		passes += 1
	return ("ok   " if ok else "FAIL ") + msg


func _init() -> void:
	p = PlayerScript.new()
	proj = ProjScript.new()
	var plats := Stage.platforms()
	proj.platforms = plats
	p.platforms = plats
	p.projectiles = proj
	foe = Body.new()
	p.fighter = "gambler"
	# verify first-person rig builds cleanly with a real Camera3D
	var mp: Node = PlayerScript.new()
	mp.cam = Camera3D.new()
	mp.add_child(mp.cam)
	mp.set_fighter("gambler")
	var rig_ok: bool = mp.rig.has("root") and mp.rig.root != null and mp.rig.wand_pivot != null
	mp.free()
	var o: Array[String] = []
	o.append(check(rig_ok, "first-person rig (3 cards in left fist, die in right hand) built cleanly"))

	# 1. Roster check
	o.append(check(Fighters.ORDER.size() >= 7 and Fighters.ORDER[6] == "gambler" \
		and Fighters.INFO.gambler.name == "RESTLESS GAMBLER" and Fighters.INFO.gambler.short == "GAMBLER" \
		and Combat.move_name("specialAir", "up", "gambler") == "CARD SPLASH",
		"roster: %s / %s (#%d of %d), recovery %s" % [Fighters.INFO.gambler.name, Fighters.INFO.gambler.short,
			Fighters.ORDER.find("gambler") + 1, Fighters.ORDER.size(), Combat.move_name("specialAir", "up", "gambler")]))

	# 2. Dual-hand hooks: left uses left hand, right uses right hand
	o.append(check(not p._uses_wand("normal", "left") and p._uses_wand("normal", "right") \
		and not p._uses_wand("normalAir", "left") and p._uses_wand("normalAir", "right"),
		"dual-hand hooks: LEFT HOOK uses left hand, RIGHT HOOK uses right hand"))

	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.8))
	var lh := cast("normal", "left")
	run(0.35)
	o.append(check(lh == "LEFT HOOK" and foe.damage >= 7.0 and foe.vel.x < -2.0,
		"LEFT HOOK: %s · dmg %.0f%% · vx %.1f" % [lh, foe.damage, foe.vel.x]))

	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.8))
	var rh := cast("normal", "right")
	run(0.35)
	o.append(check(rh == "RIGHT HOOK" and foe.damage >= 7.0 and foe.vel.x > 2.0,
		"RIGHT HOOK: %s · dmg %.0f%% · vx %.1f" % [rh, foe.damage, foe.vel.x]))

	# 3. POKER CHIPS (neutral normal): 3-chip spread hits foe at range
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -6.0))
	var pc := cast("normal", "neutral")
	run(0.45)
	o.append(check(pc == "POKER CHIPS" and foe.damage > 0.0,
		"POKER CHIPS at 6 m: %s · dmg %.0f%%" % [pc, foe.damage]))

	# 4. CARD UPPERCUT (up normal): anti-air pops foe upward
	fresh(Vector3(0, 0, 0), Vector3(0, 1.4, -1.0), false, true)
	var cu := cast("normal", "up")
	run(0.35)
	o.append(check(cu == "CARD UPPERCUT" and foe.damage >= 8.0 and foe.vel.y > 4.0,
		"CARD UPPERCUT: %s · dmg %.0f%% · vy %.1f" % [cu, foe.damage, foe.vel.y]))

	# 5. KICKSLAM (ground + air dive spike)
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.8))
	var ks_g := cast("normal", "down")
	run(0.4)
	o.append(check(ks_g == "KICKSLAM" and foe.damage >= 10.0,
		"KICKSLAM (ground): %s · dmg %.0f%%" % [ks_g, foe.damage]))

	fresh(Vector3(0, 5.0, 0), Vector3(0, 2.0, 0), true, true)
	var ks_a := cast("normal", "down")
	run(0.45)
	o.append(check(ks_a == "KICKSLAM" and foe.damage >= 9.0,
		"KICKSLAM (air dive): %s · dmg %.0f%% · vy %.1f" % [ks_a, foe.damage, foe.vel.y]))

	# 6. SLOT MACHINE buffs (speed, strength, extra jump, jackpot) + cooldown
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -10.0))
	var b_spd := Kit.gambler_roll_slot(p.b, 0.1)
	var cd_blocked := Kit.gambler_roll_slot(p.b, 0.5)
	for i in 60:
		p.sim_step(DT, {"w": true})
	var spd_walk := Vector2(p.b.vel.x, p.b.vel.z).length()
	o.append(check(b_spd == "speed" and cd_blocked == "" and spd_walk > 10.5,
		"SLOT MACHINE speed buff: rolled %s · cd blocked '%s' · walk %.1f m/s" % [b_spd, cd_blocked, spd_walk]))

	fresh(Vector3(0, 0, 0), Vector3(0, 0, -1.8))
	var b_str := Kit.gambler_roll_slot(p.b, 0.4)
	cast("normal", "left")
	run(0.35)
	o.append(check(b_str == "strength" and foe.damage > 8.5,
		"SLOT MACHINE strength buff: rolled %s · buffed LEFT HOOK dmg %.1f%% (>7)" % [b_str, foe.damage]))

	fresh(Vector3(0, 3.0, 0), Vector3(0, 0, -10.0), true)
	var b_jmp := Kit.gambler_roll_slot(p.b, 0.7)
	p.do_jump()
	p.do_jump()
	o.append(check(b_jmp == "jump" and p.b.air_jumps == 2 and Kit.gambler_max_air_jumps(p.b) == 2,
		"SLOT MACHINE extra jump buff: rolled %s · air jumps used %d/%d" % [b_jmp, p.b.air_jumps, Kit.gambler_max_air_jumps(p.b)]))

	fresh(Vector3(0, 0, 0), Vector3(0, 0, -10.0))
	var b_jp := Kit.gambler_roll_slot(p.b, 0.95)
	o.append(check(b_jp == "jackpot" and Kit.gambler_speed_mult(p.b) > 1.2 and Kit.gambler_strength_mult(p.b) > 1.2 and Kit.gambler_max_air_jumps(p.b) == 2,
		"SLOT MACHINE 777 jackpot: rolled %s · all 3 buffs active" % b_jp))

	# 7. CARD SPLASH (up special): recovery hop + upward hit
	fresh(Vector3(0, 1.0, 0), Vector3(0, 1.2, -1.4), true, true)
	var cs := cast("special", "up")
	run(0.30)
	o.append(check(cs == "CARD SPLASH" and p.b.used_up and p.b.pos.y > 3.5 and foe.damage >= 8.0,
		"CARD SPLASH: %s · rose to y=%.1f m · foe dmg %.0f%%" % [cs, p.b.pos.y, foe.damage]))

	# 8. CARD EXPLOSION (down special): 360° blast hits foe behind you
	fresh(Vector3(0, 0, 0), Vector3(0, 0, 2.0))
	var ce := cast("special", "down")
	run(0.45)
	o.append(check(ce == "CARD EXPLOSION" and foe.damage >= 13.0 and foe.vel.length() > 8.0,
		"CARD EXPLOSION (360°): %s · hit foe behind · dmg %.0f%% · kb %.1f" % [ce, foe.damage, foe.vel.length()]))

	# 9. ROULETTE TABLE (left special): drops from above onto opponent
	fresh(Vector3(0, 0, 4.0), Vector3(0, 0, -2.0))
	var rt := cast("special", "left")
	run(1.1)
	o.append(check(rt == "ROULETTE TABLE" and foe.damage >= 14.0,
		"ROULETTE TABLE drop: %s · dmg %.0f%%" % [rt, foe.damage]))

	# 10. RUSSIAN ROULETTE (right special): escalating cylinder + blank vs live magnum
	fresh(Vector3(0, 0, 0), Vector3(0, 0, -6.0))
	var live1 := Kit.gambler_russian_roulette(p.b, 0.99)   # miss at 1/6 -> 5 left
	var left_after_click: int = p.b.rr_chambers
	p.b.rr_chambers = 1
	var live_last := Kit.gambler_russian_roulette(p.b, 0.99) # guaranteed at 1/1 -> reloads to 6
	o.append(check(not live1 and left_after_click == 5 and live_last and p.b.rr_chambers == 6,
		"RUSSIAN ROULETTE odds: dry click -> %d left · final chamber live %s -> reloaded %d" % [left_after_click, live_last, p.b.rr_chambers]))

	fresh(Vector3(0, 0, 0), Vector3(0, 0, -6.0))
	p.b.rr_chambers = 1                                    # force LIVE round on next pull
	var rr := cast("special", "right")
	run(0.45)
	o.append(check(rr == "RUSSIAN ROULETTE" and foe.damage >= 18.0 and foe.vel.length() > 14.0 and p.b.rr_chambers == 6,
		"RUSSIAN ROULETTE LIVE BLAST: %s · dmg %.0f%% · kb %.1f · reloaded %d" % [rr, foe.damage, foe.vel.length(), p.b.rr_chambers]))

	# 11. Offstage recovery
	fresh(Vector3(18.0, -3.5, 0), Vector3(0, 0, 0), true)
	var recovered := false
	for i in 480:
		var plan := Kit.gambler_recovery(p.b, p.swing.phase == "idle" and p.b.hitstun == 0.0, p.swing.dir if p.swing.phase != "idle" else "")
		p.yaw = plan.yaw
		var jump := false
		if plan.act == "jump":
			jump = true
		elif plan.act == "hop":
			cast("special", "up")
		var home := Vector3(-p.b.pos.x, 0, -p.b.pos.z).normalized()
		var mv := Vector2(home.dot(Combat.right_of(p.yaw)), home.dot(Combat.fwd_of(p.yaw)))
		p.sim_step(DT, {"move": mv, "jump": jump})
		p.update_swing(DT)
		proj.tick(DT)
		if p.b.grounded and absf(p.b.pos.x) < 14.0:
			recovered = true
			break
	o.append(check(recovered, "offstage recovery (double jump + CARD SPLASH): made it back %s" % recovered))

	# 12. Bot playing Restless Gambler
	var bot: Node = BotScript.new()
	bot.platforms = plats
	bot.projectiles = proj
	bot.target = foe
	bot.set_fighter("gambler")
	bot.b.pos = Vector3(0, 0, -4.0)
	bot.b.grounded = true
	foe.pos = Vector3(0, 0, 2.0)
	foe.grounded = true
	foe.damage = 0.0
	for i in 240:
		bot.tick(DT)
		proj.tick(DT)
	o.append(check(bot.fighter == "gambler" and bot.b.stocks == 3,
		"bot playing RESTLESS GAMBLER ran 2 s cleanly (foe dmg %.0f%%)" % foe.damage))

	print("GAMBLER %d/%d\n  " % [passes, checks] + "\n  ".join(o))
	p.free()
	proj.free()
	bot.free()
	quit(0 if passes == checks else 1)
