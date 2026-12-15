extends SceneTree
## MQ3 wand specials: water stream, thunder ball, magic missile, blast-off (incl. as a recovery).

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const DT := 1.0 / 120.0

var p: Node
var proj: Node
var foe: Body


func fresh(at: Vector3, air := false) -> void:
	proj.clear()
	p.b.pos = at
	p.b.vel = Vector3()
	p.b.grounded = not air
	p.b.air_jumps = 0
	p.b.used_up = false
	p.b.blast_t = 0.0
	p.b.hitstun = 0.0
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	foe.damage = 0.0
	foe.vel = Vector3()
	foe.invuln = 0.0
	foe.hitstun = 0.0


func cast(dir: String) -> String:
	p.swing.phase = "idle"
	p.start_aim("special")
	p._add_aim({"neutral": Vector2.ZERO, "up": Vector2(0, -40), "left": Vector2(-40, 0), "right": Vector2(40, 0)}[dir].x,
		{"neutral": Vector2.ZERO, "up": Vector2(0, -40), "left": Vector2(-40, 0), "right": Vector2(40, 0)}[dir].y)
	return p.release_aim().name


## Advance the world. `foe_vel` moves the foe each tick (to test dodging).
func run(secs: float, foe_vel := Vector3(), move_player := false) -> void:
	for i in int(secs * 120):
		if move_player:
			p.sim_step(DT, {})
		p.update_swing(DT)
		foe.pos += foe_vel * DT
		proj.tick(DT)


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "wizard"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	var o := []

	# --- WATER STREAM: fast, long range, pushes back ---
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -8.0); foe.grounded = true
	var n := cast("neutral"); run(1.0)
	o.append("%s, foe 8 m ahead: hit %s for %d%%, pushed away %s" % [n, foe.damage > 0, foe.damage, foe.vel.z < 0.0])
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -12.0)
	cast("neutral"); run(1.0)
	o.append("WATER STREAM, foe 12 m ahead (out of range): hit %s" % (foe.damage > 0))

	# --- THUNDER BALL: slow, lingers, one at a time ---
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(50, 0, 50)
	n = cast("left"); run(2.0)
	var ball: Dictionary = proj.live[0] if proj.live.size() > 0 else {}
	var dist: float = (ball.pos as Vector3).distance_to(Vector3(0, Tune.EYE - 0.25, 0)) if ball else 0.0
	run(1.5)
	var alive_35: int = proj.live.size()
	run(1.0)
	o.append("%s: drifted %.1f m in 2 s · still there at 3.5 s %s · gone by 4.5 s %s" % [n, dist, alive_35 == 1, proj.live.is_empty()])
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(50, 0, 50)
	cast("left"); run(0.6); cast("left"); run(0.6)
	o.append("THUNDER BALL cast twice: %d on the field (no cap)" % proj.live.size())
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(3.0, 0, -6.0); foe.grounded = true
	cast("left"); run(0.5)
	run(2.0, Vector3(-3.0, 0, 0))                     # the foe walks across its path
	o.append("THUNDER BALL hanging in the air, foe walks into it: hit %s for %d%%" % [foe.damage > 0, foe.damage])

	# --- MAGIC MISSILE: homes in, but you can outrun it ---
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(5.0, 0, -6.0); foe.grounded = true
	n = cast("right"); run(3.0)
	o.append("%s, foe 6 m ahead and 5 m to the side (not where you aimed): hit %s" % [n, foe.damage > 0])
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -6.0)
	cast("right"); run(3.5, Vector3(12.0, 0, 0))     # sprints sideways
	o.append("MAGIC MISSILE vs a foe sprinting sideways (12 m/s): hit %s (dodged)" % (foe.damage > 0))
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -6.0)
	cast("right"); run(3.5, Vector3(0, 0, -8.0))      # walks straight away
	o.append("MAGIC MISSILE vs a foe walking away (8 m/s): hit %s (it's slower than walking)" % (foe.damage > 0))
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -9.0)
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, 90.0)   # far out of reach, so nothing gets used up on a hit
	for i in 8:                                       # spam: thunder balls and missiles keep coming
		cast("right" if i % 2 else "left"); run(0.55)
	var balls: int = proj.live.filter(func(x: Dictionary) -> bool: return x.dir == "left").size()
	var missiles: int = proj.live.filter(func(x: Dictionary) -> bool: return x.dir == "right").size()
	o.append("8 casts in a row (4 thunder balls, 4 missiles): %d balls and %d missiles on the field together" % [balls, missiles])

	# MAGIC MISSILE bounces off the ground once: fire it into the floor, target far off so it can't hit
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0, 0, -40)
	p.pitch = -1.2
	cast("right")
	var lowest := 99.0
	var after_bounce_rise := false
	var bounced_at := -1.0
	var gone_at := -1.0
	for i in 480:
		p.update_swing(DT); proj.tick(DT)
		if proj.live.size() > 0:
			var m: Dictionary = proj.live[0]
			lowest = minf(lowest, m.pos.y)
			if m.get("bounced", 0) == 1 and bounced_at < 0.0:
				bounced_at = i * DT
			if bounced_at > 0.0 and m.vel.y > 0.0:
				after_bounce_rise = true
		elif bounced_at > 0.0 and gone_at < 0.0:
			gone_at = i * DT
	o.append("MAGIC MISSILE fired into the floor: bounced at %.2f s, rose back up %s, never went below the floor %s, lived on until %s" % [bounced_at, after_bounce_rise, lowest >= -0.01, ("%.2f s" % gone_at) if gone_at > 0.0 else "its 3 s lifetime"])

	# --- BLAST-OFF: explosion at your feet, then fly where the camera points ---
	fresh(Vector3(0, 0, 0)); foe.pos = Vector3(0.8, 0, -0.6); foe.grounded = true
	p.pitch = 0.6
	n = cast("up")
	run(0.2, Vector3(), true)
	var start: Vector3 = p.b.pos
	run(0.35, Vector3(), true)
	var flew: Vector3 = p.b.pos - start
	o.append("%s from the ground, camera tilted up 34°: explosion hit a foe at your feet %s · flew %.1f m forward and %.1f m up in 0.35 s" % [n, foe.damage > 0, -flew.z, flew.y])
	run(1.5, Vector3(), true)
	fresh(Vector3(0, 20, 0), true); foe.pos = Vector3(50, 0, 50)
	cast("up"); run(0.6, Vector3(), true)
	var y1: float = p.b.pos.y
	cast("up"); run(0.6, Vector3(), true)
	o.append("BLAST-OFF twice in one jump: the second one launches you %s (once per trip into the air)" % (p.b.vel.y > 5.0 and p.b.pos.y > y1))

	# BLAST-OFF as a recovery: knocked 6 m off the side and below the lip, out of jumps
	for setup in [[Vector3(20.0, -3.0, 0), 0.35, "6 m out, 3 m below the lip"], [Vector3(26.0, -1.0, 0), 0.25, "12 m out, 1 m below"]]:
		fresh(setup[0], true)
		p.b.air_jumps = 1
		p.b.vel = Vector3(2.0, -6.0, 0)
		p.yaw = PI / 2                                  # face back toward the stage (−x)
		p.pitch = setup[1]
		foe.pos = Vector3(50, 0, 50)
		cast("up")
		var safe := false
		for i in 600:
			p.sim_step(DT, {"w": true})
			p.update_swing(DT)
			if p.b.grounded and absf(p.b.pos.x) < 14.0:
				safe = true
				break
		o.append("BLAST-OFF recovery from %s: made it back %s" % [setup[2], safe])
	print("WAND\n  " + "\n  ".join(o))
	p.free()
	proj.free()
	quit()
