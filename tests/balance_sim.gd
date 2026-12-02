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
	bot.aware = fighter == "wizard"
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


func _init() -> void:
	var seeds := [101, 202, 303, 404, 505, 606, 707, 808]
	print("BALANCE (8 matches each vs the same bot, same seeds)")
	summary("hammer", seeds)
	summary("wizard", seeds)
	quit()
