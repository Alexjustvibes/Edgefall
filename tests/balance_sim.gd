extends SceneTree
## Balance sim: an auto-player plays full matches vs the bot, as the hammer and as the Wizard,
## with the same seeds. Compares win rate, match time, damage taken, KOs, and which moves did the work.
## Run:  Godot_console.exe --headless --path edgefall-godot --script res://tests/balance_sim.gd

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const BotScript := preload("res://scripts/bot.gd")
const DT := 1.0 / 120.0
const MAX_TIME := 240.0
const STAGE := Vector2(14, 11)

var p: Node
var proj: Node
var bot: Node
var cd := 0.0
var pending_release := -1          # ticks until we let go of the aim (hold a beat, like a human)
var move_use := {}
var hits_taken := 0
var hits_landed := 0


func setup(fighter: String, seed_val: int) -> void:
	p = PlayerScript.new()
	p.fighter = fighter
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	bot = BotScript.new()
	bot.platforms = proj.platforms
	bot.target = p.b
	p.opponent = bot.b
	p.projectiles = proj
	bot.projectiles = proj
	p.rival = bot                   # only SPIDER-GUY's HUNCH reads these
	bot.rival = p
	bot.aware = fighter != "hammer"
	var box := [seed_val]
	bot.rand = func() -> float:
		box[0] = (box[0] * 16807) % 2147483647
		return float(box[0] - 1) / 2147483646.0
	p.b.pos = Vector3(0, 0, 6)
	p.b.grounded = true
	bot.b.pos = Vector3(0, 0, -6)
	bot.b.grounded = true
	bot.yaw = PI
	bot.cooldown = 1.0
	cd = 0.0
	pending_release = -1
	dart_chain = 0
	silk_chain = 0
	move_use = {}
	hits_taken = 0
	hits_landed = 0
	p.hit_landed.connect(func(_kb: float, _s: bool, n: String) -> void:
		hits_landed += 1
		move_use[n] = move_use.get(n, 0) + 1)
	proj.hit.connect(func(_kb: float, _s: bool, _d: float, n: String) -> void:
		hits_landed += 1
		move_use[n] = move_use.get(n, 0) + 1)
	bot.hit_player.connect(func(_kb: float, _s: bool) -> void: hits_taken += 1)


func off_stage(b: Body) -> bool:
	return absf(b.pos.x) > STAGE.x or absf(b.pos.z) > STAGE.y


## Which drag direction sends the bot toward its nearest edge (given you're facing it).
func edge_dir() -> String:
	var out := Vector3(bot.b.pos.x / STAGE.x, 0, bot.b.pos.z / STAGE.y)
	var fwd := Combat.fwd_of(p.yaw)
	var right := Combat.right_of(p.yaw)
	var best := "neutral"
	var score := fwd.dot(out)
	if right.dot(out) > score:
		best = "right"
		score = right.dot(out)
	if -right.dot(out) > score:
		best = "left"
	return best


func attack(base: String, dir: String) -> void:
	if p.start_aim(base):
		p._add_aim({"neutral": 0.0, "up": 0.0, "down": 0.0, "left": -40.0, "right": 40.0}[dir],
			{"neutral": 0.0, "up": -40.0, "down": 40.0, "left": 0.0, "right": 0.0}[dir])
		pending_release = 3


## One tick of the auto-player: returns the movement input.
func think(fighter: String) -> Dictionary:
	var P: Body = p.b
	var D: Body = bot.b
	var dx := D.pos.x - P.pos.x
	var dz := D.pos.z - P.pos.z
	var dist := sqrt(dx * dx + dz * dz)
	var dy := D.pos.y - P.pos.y
	var inp := {}
	cd -= DT
	if pending_release >= 0:
		pending_release -= 1
		if pending_release < 0:
			p.release_aim()
	if fighter == "bender":
		return think_bender(P, D, dx, dz, dist, dy)
	if fighter == "spiderguy":
		return think_spiderguy(P, D, dist, dx, dz, dy)
	if fighter == "captain":
		return think_captain(P, D, dist, dx, dz, dy)
	if fighter == "cube":
		return think_cube(P, D, dist, dx, dz, dy)
	# --- recovery: off the stage and in the air → head home ---
	if not P.grounded and (off_stage(P) or P.pos.y < -0.5):
		p.yaw = atan2(P.pos.x, P.pos.z)                       # face the stage
		inp.w = true
		inp.hold_jump = true                                  # the Wizard floats; the hammer ignores it
		if P.vel.y < 0.0 and P.pos.y < 1.0 and P.air_jumps < Tune.MAX_AIR_JUMPS:
			inp.jump = true
		elif P.vel.y < 0.0 and P.pos.y < 1.2 and not P.used_up and p.swing.phase == "idle" and P.hitstun == 0.0:
			# hammer: UPDRAFT. Wizard: BLAST-OFF aimed at a point 3 m inside the edge, 1.5 m up
			var home := Vector2(P.pos.x, P.pos.z)
			var to_edge := maxf(0.5, home.length() - 13.0 + 3.0)
			p.pitch = clampf(atan2(1.5 - P.pos.y, to_edge), -0.3, 1.2)
			attack("special", "up")
		return inp
	# --- face the bot ---
	p.yaw = atan2(-dx, -dz)
	p.pitch = clampf(atan2(dy + 0.3, dist), -0.8, 0.8)
	var edge_close := absf(P.pos.x) > STAGE.x - 1.5 or absf(P.pos.z) > STAGE.y - 1.5
	if fighter == "hammer":
		inp.w = dist > 1.8 and not edge_close
		if dist < 2.4 and cd <= 0.0 and p.swing.phase == "idle" and P.hitstun == 0.0:
			var dir: String
			if not P.grounded and dy < -0.8: dir = "down"
			elif dy > 1.0: dir = "up"
			else: dir = edge_dir() if edge_dir() != "neutral" else "right"
			attack("special" if D.damage > 80.0 else "normal", dir)
			cd = 0.35
		if P.grounded and dy > 1.5 and randf() < 0.02:
			inp.jump = true
		return inp
	# --- the Wizard: kite at range, zone, anti-air, tome up close, grab-throw at KO % ---
	if proj.holding(P):                                        # holding them: throw toward their edge
		if not p.aim.active and pending_release < 0:
			attack("special", edge_dir())
		return inp
	inp.w = dist > 5.5 and not edge_close
	inp.s = dist < 3.0 and not edge_close
	if edge_close:                                            # backed up to the edge: strafe back toward the middle
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		var right := Combat.right_of(p.yaw)
		inp.d = right.dot(home) > 0.2
		inp.a = right.dot(home) < -0.2
		inp.w = Combat.fwd_of(p.yaw).dot(home) > 0.2 or inp.w
	if cd > 0.0 or p.swing.phase != "idle" or P.hitstun > 0.0 or p.aim.active:
		return inp
	var on_stage := not off_stage(D)
	if dist < 2.3:
		attack("normal", "left" if edge_dir() == "left" else "right")   # TOME SMACK toward the edge
		cd = 0.3
	elif dy > 1.5 and dist < 3.5:
		attack("normal", "up")                                 # FIREBALL: anti-air
		cd = 0.4
	elif D.damage > 70.0 and on_stage and D.invuln == 0.0:
		attack("special", "down")                              # GRASPING HAND, then throw
		cd = 1.0
	elif randf() < 0.55:
		attack("special", "right")                             # MAGIC MISSILE
		cd = 0.5
	elif randf() < 0.5:
		attack("special", "neutral")                           # WATER STREAM
		cd = 0.45
	else:
		attack("special", "left")                              # THUNDER BALL
		cd = 0.6
	return inp


## The Bender auto-player: hold mid range (4-8 m), shoot (dart bursts, curves, lobbed roots, stones),
## pillar a rooted bot, anti-air with CINDER ARC, gust palm up close, EMBER DASH + GALE HOP to recover.
var dart_chain := 0

func think_bender(P: Body, D: Body, dx: float, dz: float, dist: float, dy: float) -> Dictionary:
	var inp := {}
	if not P.grounded and (off_stage(P) or P.pos.y < -0.5):
		p.yaw = atan2(P.pos.x, P.pos.z)                       # face the stage
		inp.w = true
		var beyond := maxf(absf(P.pos.x) - STAGE.x, absf(P.pos.z) - STAGE.y)
		var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0 and not p.aim.active
		if ready and beyond > 3.0 and not P.used_side and P.pos.y > -4.0:
			attack("special", "right")                        # EMBER DASH (slants forward, toward the stage)
		elif P.vel.y < 0.0 and P.pos.y < 1.0 and P.air_jumps < Tune.MAX_AIR_JUMPS:
			inp.jump = true
		elif ready and P.vel.y < 0.0 and P.pos.y < 1.2 and not P.used_up:
			attack("special", "up")                           # GALE HOP
		return inp
	if p.swing.phase == "idle" and not p.aim.active:           # hold the aim (lob pitch) until the move is out
		p.yaw = atan2(-dx, -dz)
		p.pitch = clampf(atan2(dy + 0.4, maxf(dist, 0.1)), -0.8, 0.8)
	var edge_close := absf(P.pos.x) > STAGE.x - 1.5 or absf(P.pos.z) > STAGE.y - 1.5
	inp.w = dist > 8.0 and not edge_close
	inp.s = dist < 3.5 and not edge_close
	if edge_close:                                            # backed up to the edge: strafe back toward the middle
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		var right := Combat.right_of(p.yaw)
		inp.d = right.dot(home) > 0.2
		inp.a = right.dot(home) < -0.2
		inp.w = Combat.fwd_of(p.yaw).dot(home) > 0.2 or inp.w
	if cd > 0.0 or p.swing.phase != "idle" or P.hitstun > 0.0 or p.aim.active:
		return inp
	var hand := Tune.EYE - 0.25
	if not P.grounded:
		if dist < 2.3 and absf(dy) < 2.0:
			attack("normal", "neutral")                           # GUST RING
		elif dy < -1.0 and dist < 3.0:
			attack("normal", "down")                              # QUARRY DROP
		elif dy > 1.0 and dist < 6.0:
			attack("normal", "up")                                # CINDER ARC
		else:
			attack("normal", "left" if edge_dir() == "left" else "right")   # SLEET FAN
		cd = 0.3
	elif dart_chain > 0 and dist < 12.0:
		dart_chain -= 1
		attack("normal", "neutral")                               # RIME DART burst (the ramp)
		cd = 0.0
	elif dist < 2.4 and absf(dy) < 1.5:
		attack("normal", "left" if edge_dir() == "left" else "right")       # GUST PALM toward the edge
		cd = 0.3
	elif dy > 1.5 and dist < 6.0:
		attack("normal", "up")                                    # CINDER ARC: anti-air
		cd = 0.35
	elif D.root_t > 0.0 and dist > 2.0 and dist < 9.0:
		p.pitch = -atan2(Tune.EYE, dist)
		attack("special", "down")                                 # QUARRY PILLAR under the rooted bot
		cd = 0.5
	elif D.damage > 100.0 and dist < 11.0 and randf() < 0.6:
		p.pitch = Kit.lob_pitch(dist, dy + 0.9 - hand, 13.0, 4.0)
		attack("special", "neutral")                              # QUARRY SHOT to finish
		cd = 0.5
	elif randf() < 0.35:
		dart_chain = 2
		attack("normal", "neutral")
		cd = 0.0
	elif randf() < 0.45 and dist > 5.0 and dist < 8.5:
		attack("special", "left" if randf() < 0.5 else "right")  # CINDER CURVE
		cd = 0.45
	elif randf() < 0.5 and D.grounded:
		p.pitch = Kit.lob_pitch(dist, dy + 0.3 - hand, 17.0, 26.0)
		attack("normal", "down")                                  # RIME ROOT
		cd = 0.4
	else:
		p.pitch = Kit.lob_pitch(dist, dy + 0.9 - hand, 13.0, 4.0)
		attack("special", "neutral")                              # QUARRY SHOT
		cd = 0.5
	return inp


## The SPIDER-GUY auto-player: hang around 2.5-5 m, web the bot (SILK SHOT bursts, SNARE NET, TRIPLINE),
## REEL-IN a snared bot and kick it toward the edge (WHIP KICK), HANDSPRING KICK as anti-air, LOOP SWING
## through it at KO %. Recovery: wall cling + jump, TETHER ZIP to the ledge, double jump, LOOP SWING.
var silk_chain := 0

func think_spiderguy(P: Body, D: Body, dist: float, dx: float, dz: float, dy: float) -> Dictionary:
	var inp := {}
	if not P.grounded and (off_stage(P) or P.pos.y < -0.5):
		var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0 and not p.aim.active
		var pending: String = p.aim.dir if p.aim.active else (p.swing.dir if p.swing.phase != "idle" else "")
		var plan := Kit.spider_recovery(P, ready, pending)      # the same plan the bot uses
		p.yaw = plan.yaw
		inp.w = plan.act != "swing" and pending != "right"
		if plan.act == "wall_jump" or plan.act == "jump":
			inp.jump = true
		elif plan.act == "zip":
			p.pitch = plan.pitch
			attack("special", "up")                               # TETHER ZIP to the ledge
		elif plan.act == "swing":
			attack("special", "right")                            # LOOP SWING home
		return inp
	if p.swing.phase == "idle" and not p.aim.active:
		p.yaw = atan2(-dx, -dz)
		p.pitch = clampf(atan2(dy + 0.4, maxf(dist, 0.1)), -0.8, 0.8)
	var edge_close := absf(P.pos.x) > STAGE.x - 1.5 or absf(P.pos.z) > STAGE.y - 1.5
	inp.w = dist > 5.0 and not edge_close
	inp.s = dist < 2.0 and not edge_close
	if edge_close:
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		var right := Combat.right_of(p.yaw)
		inp.d = right.dot(home) > 0.2
		inp.a = right.dot(home) < -0.2
		inp.w = Combat.fwd_of(p.yaw).dot(home) > 0.2 or inp.w
	if cd > 0.0 or p.swing.phase != "idle" or P.hitstun > 0.0 or p.aim.active:
		return inp
	var side := "left" if edge_dir() == "left" else "right"
	var hand := Tune.EYE - 0.25
	if not P.grounded:
		if dist < 2.3 and absf(dy) < 2.0:
			attack("normal", "neutral" if randf() < 0.4 else side)    # CORKSCREW / SCISSOR KICK
		elif dy > 1.0 and dist < 2.0:
			attack("normal", "up")                                # FLIP KICK
		elif dy < -1.0 and dist < 2.5 and not off_stage(P):
			attack("normal", "down")                              # DIVE KICK
		elif dy < -1.0 and dist < 4.0:
			attack("special", "down")                             # SILK DROP
		else:
			attack("special", "neutral")                          # REEL-IN
		cd = 0.3
	elif not D.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
		inp.jump = true                                           # hop up after it
	elif silk_chain > 0 and dist < 10.0:
		silk_chain -= 1
		attack("normal", "neutral")                               # SILK SHOT burst
		cd = 0.0
	elif dist < 2.6 and absf(dy) < 1.5:
		if dy > 0.8 or randf() < 0.25:
			attack("normal", "up")                                # HANDSPRING KICK
		elif D.damage > 90.0 and randf() < 0.6:
			attack("special", side)                               # LOOP SWING through it
		else:
			attack("normal", side)                                # WHIP KICK toward the edge
		cd = 0.3
	elif dy > 1.5 and dist < 2.0:
		attack("normal", "up")
		cd = 0.35
	elif (D.root_t > 0.0 or D.web_t > 0.0) and dist > 3.2 and dist < 11.0 and randf() < 0.7:
		attack("special", "neutral")                              # REEL-IN, then kick
		cd = 0.2
	elif randf() < 0.35:
		silk_chain = 2
		attack("normal", "neutral")
		cd = 0.0
	elif randf() < 0.45 and D.grounded and dist < 9.0:
		p.pitch = Kit.lob_pitch(dist, dy + 0.3 - hand, 16.0, 22.0)
		attack("normal", "down")                                  # SNARE NET
		cd = 0.4
	elif randf() < 0.3 and D.grounded and dist > 2.5 and dist < 8.0:
		p.pitch = -atan2(Tune.EYE, dist)
		attack("special", "down")                                 # TRIPLINE
		cd = 0.5
	else:
		attack("special", "neutral")                              # REEL-IN
		cd = 0.3
	return inp


## The MASTER CAPTAIN GUY auto-player: hold 2-4 m, STOCK SMASH toward the edge up close, BURST CARBINE, frags,
## cling charges and charged ARC PISTOL bolts at range, STOCK LIFT anti-air, ORBITAL DROP from above, ARC BLADE
## at KO %. Recovery: Kit.captain_recovery (THRUST DODGE, double jump, THRUST HOP), the same plan the bot uses.
func think_captain(P: Body, D: Body, dist: float, dx: float, dz: float, dy: float) -> Dictionary:
	var inp := {}
	if not P.grounded and (off_stage(P) or P.pos.y < -0.5):
		var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0 and not p.aim.active
		var pending: String = p.aim.dir if p.aim.active else (p.swing.dir if p.swing.phase != "idle" else "")
		var plan := Kit.captain_recovery(P, ready, pending)
		p.yaw = plan.yaw
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		inp.move = Vector2(home.dot(Combat.right_of(p.yaw)), home.dot(Combat.fwd_of(p.yaw)))
		if plan.act == "jump":
			inp.jump = true
		elif plan.act == "dodge":
			attack("special", "right")                            # THRUST DODGE home
		elif plan.act == "hop":
			attack("special", "up")                               # THRUST HOP
		return inp
	if p.swing.phase == "idle" and not p.aim.active:
		p.yaw = atan2(-dx, -dz)
		p.pitch = clampf(atan2(dy + 0.4, maxf(dist, 0.1)), -0.8, 0.8)
	var edge_close := absf(P.pos.x) > STAGE.x - 1.5 or absf(P.pos.z) > STAGE.y - 1.5
	inp.w = dist > 4.0 and not edge_close
	inp.s = dist < 1.6 and not edge_close
	if edge_close:
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		var right := Combat.right_of(p.yaw)
		inp.d = right.dot(home) > 0.2
		inp.a = right.dot(home) < -0.2
		inp.w = Combat.fwd_of(p.yaw).dot(home) > 0.2 or inp.w
	if D.grounded and dy > 2.5 and dist < 5.0 and P.hitstun == 0.0:   # it's up on a platform: jump up after it
		inp.w = dist > 1.0
		if P.grounded or (P.vel.y < 1.0 and P.air_jumps < Tune.MAX_AIR_JUMPS):
			inp.jump = true
		return inp
	if cd > 0.0 or p.swing.phase != "idle" or P.hitstun > 0.0 or p.aim.active:
		return inp
	var side := "left" if edge_dir() == "left" else "right"
	var hand := Tune.EYE - 0.25
	var lunge_end := P.pos + Combat.fwd_of(p.yaw) * 3.6
	var lunge_ok := absf(lunge_end.x) < STAGE.x - 1.0 and absf(lunge_end.z) < STAGE.y - 1.0
	if not P.grounded:
		if dist < 2.3 and absf(dy) < 2.0:
			attack("normal", side)                                # STOCK SMASH (air)
		elif dy > 1.0 and dist < 1.8:
			attack("normal", "up")                                # STOCK LIFT (air)
		elif dy < -1.5 and dist < 1.6 and not off_stage(P):
			attack("special", "down")                             # ORBITAL DROP
		else:
			attack("normal", "neutral")                           # BURST CARBINE
		cd = 0.3
	elif not D.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
		if dy < 2.6 and dist < 1.8:
			attack("normal", "up")                                # STOCK LIFT: anti-air
			cd = 0.3
		else:
			inp.jump = true
	elif dist < 2.4 and absf(dy) < 1.5:
		if D.damage > 90.0 and randf() < 0.4 and lunge_ok:
			attack("special", side)                               # ARC BLADE through it
		else:
			attack("normal", side)                                # STOCK SMASH toward the edge
		cd = 0.3
	elif dy > 1.5 and dist < 1.8:
		attack("normal", "up")
		cd = 0.35
	elif dist < 4.5 and absf(dy) < 1.2 and randf() < 0.35 and lunge_ok:
		attack("special", side)                                   # ARC BLADE: lunge in
		cd = 0.4
	elif randf() < 0.35:
		attack("normal", "neutral")                               # BURST CARBINE
		cd = 0.3
	elif randf() < 0.35 and D.grounded and dist < 10.0:
		p.pitch = Kit.lob_pitch(maxf(1.0, dist - 1.0), dy + 0.2 - hand, 15.0, 22.0)
		attack("normal", "down")                                  # TUMBLE FRAG
		cd = 0.5
	elif randf() < 0.3 and dist < 10.0:
		p.pitch = Kit.lob_pitch(dist, dy + 0.9 - hand, 17.0, 18.0)
		attack("special", "down")                                 # CLING CHARGE
		cd = 0.6
	else:
		attack("special", "neutral")                              # ARC PISTOL, held for a charge
		pending_release = 3 + int(randf() * 90.0)
		cd = 0.4
	return inp


## The CUBE GUY auto-player: hold 1.6-3.6 m, CHIP SWING toward the edge / DIG STRIKE / BLOCK PUNCH up close,
## BRICK UPPERCUT anti-air, BURROW DASH in from mid range, a BOUNCE LEAP onto them that ends in a CUBE DROP.
## Recovery: Kit.cube_recovery (BOUNCE LEAP, BURROW DASH, double jump, SLAB DOWN stepping stone), the same plan
## the bot uses.
func think_cube(P: Body, D: Body, dist: float, dx: float, dz: float, dy: float) -> Dictionary:
	var inp := {}
	var on_stone := P.grounded and off_stage(P) and Kit.on_block(P, proj.platforms)
	if (not P.grounded and (off_stage(P) or P.pos.y < -0.5)) or on_stone:
		var ready: bool = p.swing.phase == "idle" and P.hitstun == 0.0 and not p.aim.active
		var pending: String = p.aim.dir if p.aim.active else (p.swing.dir if p.swing.phase != "idle" else "")
		var plan := Kit.cube_recovery(P, ready, pending)
		p.yaw = plan.yaw
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		inp.move = Vector2(home.dot(Combat.right_of(p.yaw)), home.dot(Combat.fwd_of(p.yaw)))
		if plan.act == "jump":
			inp.jump = true
		elif plan.act == "dash":
			attack("special", "right")                            # BURROW DASH (air) home
		elif plan.act == "leap":
			attack("special", "up")                               # BOUNCE LEAP
		elif plan.act == "slab":
			attack("special", "neutral")                          # SLAB DOWN: a stepping stone
		return inp
	if p.swing.phase == "idle" and not p.aim.active:
		p.yaw = atan2(-dx, -dz)
		p.pitch = clampf(atan2(dy + 0.4, maxf(dist, 0.1)), -0.8, 0.8)
	var edge_close := absf(P.pos.x) > STAGE.x - 1.5 or absf(P.pos.z) > STAGE.y - 1.5
	inp.w = dist > 3.6 and not edge_close
	inp.s = dist < 1.4 and not edge_close
	if edge_close:
		var home := Vector3(-P.pos.x, 0, -P.pos.z).normalized()
		var right := Combat.right_of(p.yaw)
		inp.d = right.dot(home) > 0.2
		inp.a = right.dot(home) < -0.2
		inp.w = Combat.fwd_of(p.yaw).dot(home) > 0.2 or inp.w
	if D.grounded and dy > 2.5 and dist < 5.0 and P.hitstun == 0.0:   # it's up on a platform: jump up after it
		inp.w = dist > 1.0
		if P.grounded or (P.vel.y < 1.0 and P.air_jumps < Tune.MAX_AIR_JUMPS):
			inp.jump = true
		return inp
	if cd > 0.0 or p.swing.phase != "idle" or P.hitstun > 0.0 or p.aim.active:
		return inp
	var side := "left" if edge_dir() == "left" else "right"
	var burrow_end := P.pos + Combat.fwd_of(p.yaw) * 4.8
	var burrow_ok := absf(burrow_end.x) < STAGE.x - 1.5 and absf(burrow_end.z) < STAGE.y - 1.5
	if not P.grounded:
		if dy < -1.2 and dist < 1.3 and not off_stage(P) and not off_stage(D):
			attack("special", "down")                             # CUBE DROP onto it
		elif dist < 2.3 and absf(dy) < 2.0:
			attack("normal", side if randf() < 0.6 else "neutral")   # CHIP SWING / BLOCK PUNCH (air)
		elif dy > 1.0 and dist < 1.8:
			attack("normal", "up")                                # CUBE HEADER
		elif dy < -1.0 and dist < 2.0:
			attack("normal", "down")                              # BRICK STOMP
		cd = 0.3
	elif not D.grounded and dy > 1.6 and dy < 4.0 and dist < 3.0:
		if dy < 2.6 and dist < 1.8:
			attack("normal", "up")                                # BRICK UPPERCUT: anti-air
			cd = 0.3
		else:
			inp.jump = true
	elif dist < 2.3 and absf(dy) < 1.5:
		var r := randf()
		if r < 0.6:
			attack("normal", side)                                # CHIP SWING toward the edge
		elif r < 0.8:
			attack("normal", "down")                              # DIG STRIKE
		else:
			attack("normal", "neutral")                           # BLOCK PUNCH
		cd = 0.3
	elif dy > 1.5 and dist < 1.8:
		attack("normal", "up")
		cd = 0.35
	elif dist > 3.2 and dist < 5.5 and absf(dy) < 1.0 and randf() < 0.35 and burrow_ok:
		attack("special", "down")                                 # BURROW DASH under it, pop out
		cd = 0.5
	elif dist > 3.5 and dist < 7.0 and randf() < 0.4 and D.grounded and not off_stage(D):
		attack("special", "up")                                   # BOUNCE LEAP at it (then a CUBE DROP)
		cd = 0.2
	elif dist > 6.0 and randf() < 0.3 and P.cube_cd == 0.0 and proj.block_count(P) < 2:
		attack("special", "neutral")                              # SLAB DOWN: cover from its shots
		cd = 0.4
	return inp


func play(fighter: String, seed_val: int) -> Dictionary:
	seed(seed_val)
	setup(fighter, seed_val)
	var t := 0.0
	while t < MAX_TIME and p.b.stocks > 0 and bot.b.stocks > 0:
		var inp := think(fighter)
		p.sim_step(DT, inp)
		bot.tick(DT)
		p.update_swing(DT)
		proj.tick(DT)
		t += DT
	var r := {"won": bot.b.stocks <= 0, "lost": p.b.stocks <= 0, "time": t, "my_stocks": p.b.stocks,
		"bot_stocks": bot.b.stocks, "taken": hits_taken, "landed": hits_landed, "moves": move_use.duplicate()}
	p.free()
	proj.free()
	bot.free()
	return r


func summary(fighter: String, seeds: Array) -> Dictionary:
	var wins := 0
	var losses := 0
	var time := 0.0
	var taken := 0
	var landed := 0
	var stocks_left := 0
	var moves := {}
	for s: int in seeds:
		var r := play(fighter, s)
		wins += int(r.won)
		losses += int(r.lost)
		time += r.time
		taken += r.taken
		landed += r.landed
		stocks_left += r.my_stocks
		for k in r.moves:
			moves[k] = moves.get(k, 0) + r.moves[k]
	var n := float(seeds.size())
	var top := moves.keys()
	top.sort_custom(func(a: String, b: String) -> bool: return moves[a] > moves[b])
	var top_s := ", ".join(top.slice(0, 6).map(func(k: String) -> String: return "%s ×%d" % [k, moves[k]]))
	print("%-7s  wins %d/%d  losses %d  timeouts %d  avg match %.0f s  stocks left %.1f  hits landed %.0f  hits taken %.0f  | %s" % [
		fighter.to_upper(), wins, seeds.size(), losses, seeds.size() - wins - losses, time / n, stocks_left / n,
		landed / n, taken / n, top_s])
	return {"wins": wins, "time": time / n, "taken": taken / n}


## Head-to-head: two bots (bot.gd) fight each other, one per fighter, same brain quality on both sides
## (same telegraph, spell-reading on, same movement speeds). `a` starts at +z (and respawns there),
## `b` at −z; `swap` flips the sides. Returns the result from `a`'s point of view.
func duel(fa: String, fb: String, seed_val: int, swap: bool) -> Dictionary:
	var pj: Node = ProjScript.new()
	pj.platforms = Stage.platforms()
	var A: Node = BotScript.new()
	var B: Node = BotScript.new()
	A.set_fighter(fa)
	B.set_fighter(fb)
	for pair: Array in [[A, B, seed_val], [B, A, seed_val * 31 + 7]]:
		var me: Node = pair[0]
		var them: Node = pair[1]
		me.platforms = pj.platforms
		me.target = them.b
		me.projectiles = pj
		me.aware = them.fighter != "hammer"           # reads spells only when the other side casts them
		me.rival = them                               # only SPIDER-GUY's HUNCH reads this
		var box := [pair[2]]
		me.rand = func() -> float:
			box[0] = (box[0] * 16807) % 2147483647
			return float(box[0] - 1) / 2147483646.0
	var za := -6.0 if swap else 6.0
	A.b.pos = Vector3(0, 0, za)
	B.b.pos = Vector3(0, 0, -za)
	A.respawn_at = Vector3(0, 8, za * 0.67)
	B.respawn_at = Vector3(0, 8, -za * 0.67)
	A.yaw = 0.0 if not swap else PI
	B.yaw = PI if not swap else 0.0
	for bt: Node in [A, B]:
		bt.b.grounded = true
		bt.cooldown = 1.0
	var dealt := [0.0, 0.0]
	A.hit_player.connect(func(_kb: float, _s: bool) -> void: dealt[0] += 1.0)
	B.hit_player.connect(func(_kb: float, _s: bool) -> void: dealt[1] += 1.0)
	pj.struck.connect(func(t: Body, _kb: float, _s: bool, _d: float) -> void:
		dealt[0 if t == B.b else 1] += 1.0)
	var t := 0.0
	while t < MAX_TIME and A.b.stocks > 0 and B.b.stocks > 0:
		A.tick(DT)
		B.tick(DT)
		pj.tick(DT)
		t += DT
	var r := {"won": B.b.stocks <= 0, "lost": A.b.stocks <= 0, "time": t, "a_stocks": A.b.stocks, "b_stocks": B.b.stocks,
		"a_hits": dealt[0], "b_hits": dealt[1]}
	A.free()
	B.free()
	pj.free()
	return r


func duel_summary(fa: String, fb: String, seeds: Array) -> void:
	var wins := 0
	var losses := 0
	var time := 0.0
	var a_st := 0
	var b_st := 0
	var a_hits := 0.0
	var b_hits := 0.0
	var n := 0
	for s: int in seeds:
		for swap: bool in [false, true]:
			var r := duel(fa, fb, s, swap)
			wins += int(r.won)
			losses += int(r.lost)
			time += r.time
			a_st += r.a_stocks
			b_st += r.b_stocks
			a_hits += r.a_hits
			b_hits += r.b_hits
			n += 1
	print("%-7s vs %-7s  wins %d/%d  losses %d  timeouts %d  avg match %.0f s  stocks left %.1f vs %.1f  hits landed %.0f vs %.0f" % [
		fa.to_upper(), fb.to_upper(), wins, n, losses, n - wins - losses, time / n, float(a_st) / n, float(b_st) / n,
		a_hits / n, b_hits / n])


func _init() -> void:
	var seeds := [101, 202, 303, 404, 505, 606, 707, 808]
	print("BALANCE (8 matches each vs the same bot, same seeds)")
	summary("hammer", seeds)
	summary("wizard", seeds)
	summary("bender", seeds)
	summary("spiderguy", seeds)
	print("HEAD-TO-HEAD (bot vs bot: both sides played by bot.gd; 8 seeds × both starting sides = 16 matches)")
	duel_summary("bender", "hammer", seeds)
	duel_summary("bender", "wizard", seeds)
	duel_summary("wizard", "hammer", seeds)
	duel_summary("spiderguy", "hammer", seeds)
	duel_summary("spiderguy", "wizard", seeds)
	duel_summary("spiderguy", "bender", seeds)
	print("MASTER CAPTAIN GUY")
	summary("captain", seeds)
	duel_summary("captain", "hammer", seeds)
	duel_summary("captain", "wizard", seeds)
	duel_summary("captain", "bender", seeds)
	duel_summary("captain", "spiderguy", seeds)
	print("CUBE GUY")
	summary("cube", seeds)
	duel_summary("cube", "hammer", seeds)
	duel_summary("cube", "wizard", seeds)
	duel_summary("cube", "bender", seeds)
	duel_summary("cube", "spiderguy", seeds)
	duel_summary("cube", "captain", seeds)
	quit()
