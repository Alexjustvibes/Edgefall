extends SceneTree
## Fight parity test: a scripted auto-player vs the bot for 30 s, with the bot's dice seeded,
## run identically here and in the browser prototype. Compares positions, damage and stocks.
## Run:  Godot_console.exe --headless --path edgefall-godot --script res://tests/fight_test.gd

const PlayerScript := preload("res://scripts/player.gd")
const BotScript := preload("res://scripts/bot.gd")
const DT := 1.0 / 120.0
const DIRS := [["right", 40.0, 0.0], ["left", -40.0, 0.0], ["up", 0.0, -40.0], ["neutral", 0.0, 0.0]]


func _init() -> void:
	var p := PlayerScript.new()
	var bot := BotScript.new()
	p.platforms = Stage.platforms()
	bot.platforms = p.platforms
	bot.target = p.b
	p.opponent = bot.b
	# Park-Miller generator: the same dice the browser test rolls
	var seed_box := [12345]
	bot.rand = func() -> float:
		seed_box[0] = (seed_box[0] * 16807) % 2147483647
		return float(seed_box[0] - 1) / 2147483646.0
	# match start, same as the prototype's startMatch()
	p.b.pos = Vector3(0, 0, 6)
	bot.b.pos = Vector3(0, 0, -6)
	bot.b.grounded = true          # the prototype's bot starts standing
	bot.yaw = PI
	bot.cooldown = 1.0
	var hits := [0, 0]
	p.hit_landed.connect(func(_kb: float, _s: bool, _n: String) -> void: hits[0] += 1)
	bot.hit_player.connect(func(_kb: float, _s: bool) -> void: hits[1] += 1)

	var cd := 0.0
	var swings := 0
	var trace := []
	for f in 3600:
		var P: Body = p.b
		var D: Body = bot.b
		var dx := D.pos.x - P.pos.x
		var dz := D.pos.z - P.pos.z
		var dist := sqrt(dx * dx + dz * dz)
		p.yaw = atan2(-dx, -dz)
		p.pitch = clampf(atan2(D.pos.y - P.pos.y, dist), -0.8, 0.8)
		var jump := f % 50 == 0 and P.grounded and D.pos.y - P.pos.y > 1.5
		if dist < 2.4 and cd <= 0.0 and p.swing.phase == "idle" and P.hitstun == 0.0:
			if p.start_aim("special" if D.damage > 80.0 else "normal"):
				var d: Array = DIRS[swings % 4]
				p._add_aim(d[1], d[2])
				p.release_aim()
				cd = 0.35
				swings += 1
		cd -= DT
		p.sim_step(DT, {"w": dist > 1.8, "jump": jump})
		bot.tick(DT)
		p.update_swing(DT)
		if f % 60 == 59:
			trace.append([f + 1, snappedf(P.pos.x, 0.01), snappedf(P.pos.y, 0.01), snappedf(P.pos.z, 0.01),
				snappedf(D.pos.x, 0.01), snappedf(D.pos.y, 0.01), snappedf(D.pos.z, 0.01),
				roundi(P.damage), roundi(D.damage), P.stocks, D.stocks])
	print("FIGHT ", JSON.stringify({"hits": hits, "swings": swings, "trace": trace}))
	p.free()
	bot.free()
	quit()
