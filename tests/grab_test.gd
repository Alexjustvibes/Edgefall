extends SceneTree
## MQ4 GRASPING HAND: targets the opponent, erupts from the stage under them (even in the air),
## dodgeable, fizzles off-stage, hold → combo or 5-way throw, timeout, grabber hit, held bot can't act.

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const BotScript := preload("res://scripts/bot.gd")
const DT := 1.0 / 120.0

var p: Node
var proj: Node
var bot: Node
var held_seen := false
var first_held_at := -1.0
var clock := 0.0


func fresh(bot_at: Vector3) -> void:
	proj.clear()
	p.b.pos = Vector3(0, 0, 4)
	p.b.vel = Vector3()
	p.b.grounded = true
	p.b.hitstun = 0.0
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	var b: Body = bot.b
	b.pos = bot_at
	b.vel = Vector3()
	b.grounded = bot_at.y <= 0.01
	b.damage = 0.0
	b.held_t = 0.0
	b.hitstun = 0.0
	b.invuln = 0.0
	bot.cooldown = 999.0
	bot.atk.phase = "idle"
	held_seen = false
	first_held_at = -1.0
	clock = 0.0


func special(drag: Vector2) -> void:
	p.swing.phase = "idle"
	p.start_aim("special")
	p._add_aim(drag.x, drag.y)
	p.release_aim()


func normal(drag: Vector2) -> void:
	p.swing.phase = "idle"
	p.start_aim("normal")
	p._add_aim(drag.x, drag.y)
	p.release_aim()


## Advance the world. `force` = optional callable run each tick (to move the bot around).
func run(secs: float, force := Callable()) -> void:
	for i in int(secs * 120):
		if force.is_valid():
			force.call()
		p.sim_step(DT, {})
		bot.tick(DT)
		p.update_swing(DT)
		proj.tick(DT)
		clock += DT
		if bot.b.held_t > 0.0:
			if not held_seen:
				first_held_at = clock
			held_seen = true


func grab_until_held() -> bool:
	special(Vector2(0, 40))
	for i in 120:
		run(DT)
		if bot.b.held_t > 0.0:
			return true
	return false


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "wizard"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	bot = BotScript.new()
	bot.platforms = proj.platforms
	bot.target = p.b
	bot.rand = func() -> float: return 0.5
	p.opponent = bot.b
	p.projectiles = proj
	var o := []

	# 1. targets the opponent wherever they are, even behind you; frozen for the hold
	fresh(Vector3(5.0, 0, 9.0))                       # behind and to the side
	special(Vector2(0, 40))
	run(0.9)
	var pos_held: Vector3 = bot.b.pos
	run(0.5)
	o.append("bot behind you, 7 m away: grabbed %s at %.2f s after casting · frozen in place %s" % [held_seen, first_held_at, bot.b.pos.distance_to(pos_held) < 0.01])
	run(1.0)
	o.append("  …after the 1 s hold with no follow-up: let go %s, falls/acts again %s" % [bot.b.held_t <= 0.0, bot.b.held_t <= 0.0])

	# 2. in the air: the hand erupts out of the stage under them and reaches up
	fresh(Vector3(0, 9.0, -4.0))
	special(Vector2(0, 40))
	run(0.9)
	o.append("bot falling from 9 m up: grabbed in mid-air %s (held at y %.1f m above the stage)" % [held_seen, bot.b.held_pos.y])

	# 3. the mark follows them: walking away doesn't escape it…
	fresh(Vector3(0, 0, -4.0))
	special(Vector2(0, 40))
	run(0.9, func() -> void: if bot.b.held_t <= 0.0: bot.b.pos.x += 8.0 * DT)  # walks sideways at 8 m/s
	o.append("bot walking sideways during the delay: grabbed %s (the mark follows them)" % held_seen)
	# …but stepping off the stage before it erupts does
	fresh(Vector3(12.0, 0, 0))
	special(Vector2(0, 40))
	# runs out past the edge (x > 14) at 12 m/s, overriding the AI's own chase
	run(0.9, func() -> void: if bot.b.held_t <= 0.0: bot.b.pos = Vector3(12.0 + clock * 12.0, 2.0, 0))
	o.append("bot runs off the edge before it erupts: grabbed %s (fizzles, no ground under them)" % held_seen)
	# …and so does hitting the Wizard during the startup
	fresh(Vector3(0, 0, -4.0))
	special(Vector2(0, 40))
	run(0.3)
	p.b.hitstun = 0.3
	run(0.6)
	o.append("Wizard gets hit during the startup: grabbed %s (cancelled)" % held_seen)

	# 4. nothing under them: fizzles
	fresh(Vector3(19.0, 2.0, 0))                      # past the stage edge (x > 14)
	special(Vector2(0, 40))
	run(0.9, func() -> void: bot.b.pos = Vector3(19.0, 2.0, 0))
	o.append("bot off-stage with no ground under it: grabbed %s (fizzles)" % held_seen)

	# 5. respawn invulnerability
	fresh(Vector3(0, 0, -4.0))
	bot.b.invuln = 5.0
	special(Vector2(0, 40))
	run(0.9)
	o.append("bot with respawn invulnerability: grabbed %s" % held_seen)

	# 6. held bot can't attack
	fresh(Vector3(0, 0, 2.6))                         # right next to you
	grab_until_held()
	bot.cooldown = 0.0                                # now it's ready to swing (but it's held)
	var swung := false
	for i in 90:
		run(DT)
		if bot.atk.phase != "idle":
			swung = true
	o.append("held bot standing in reach with its attack ready: it swung %s" % swung)

	# 7. the throws
	for t in [["right", Vector2(40, 0)], ["left", Vector2(-40, 0)], ["up", Vector2(0, -40)], ["neutral", Vector2.ZERO]]:
		fresh(Vector3(0, 0, -2.0))
		grab_until_held()
		special(t[1])
		var v: Vector3 = bot.b.vel
		var way: String = {"right": "right" if v.x > 1.0 else "?", "left": "left" if v.x < -1.0 else "?",
			"up": "up" if v.y > 5.0 else "?", "neutral": "forward" if v.z < -1.0 else "?"}[t[0]]
		o.append("grab + throw %-7s: flew %s · %d%% · let go %s" % [t[0], way, bot.b.damage, bot.b.held_t <= 0.0])
	fresh(Vector3(0, 6.0, -2.0))                      # down-throw in the air: a spike
	grab_until_held()
	special(Vector2(0, 40))
	o.append("grab in the air + throw down: spiked %s · %d%%" % [bot.b.vel.y < -3.0, bot.b.damage])

	# 8. combo: grab, then hit them out of it with a normal
	fresh(Vector3(0, 0, 2.3))                         # 1.7 m in front of you
	grab_until_held()
	normal(Vector2.ZERO)                              # DAGGER STAB
	var launched := 0.0
	for i in 60:
		run(DT)
		if bot.b.damage > 0.0 and launched == 0.0:
			launched = bot.b.vel.length()            # speed right as the stab connects
	o.append("grab + DAGGER STAB: hit for %d%%, knocked out of the hold %s (launched at %.1f m/s)" % [bot.b.damage, bot.b.held_t <= 0.0 and launched > 1.0, launched])

	# 9. the grabber gets hit: the grip breaks
	fresh(Vector3(0, 0, -2.0))
	grab_until_held()
	p.b.hitstun = 0.3
	run(0.05)
	o.append("you get hit while holding: grip broken %s" % (bot.b.held_t <= 0.0))
	print("GRAB\n  " + "\n  ".join(o))
	p.free()
	proj.free()
	bot.free()
	quit()
