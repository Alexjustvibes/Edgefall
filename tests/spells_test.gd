extends SceneTree
## MQ2 spells test: each left-hand spell vs a target where it should hit, and where it shouldn't.

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const DT := 1.0 / 120.0

var p: Node
var proj: Node
var foe: Body


## You at (0, y, 0) facing −z. Foe at `at` (relative to you). Cast, run 1 s, report.
func cast(base: String, drag: Vector2, at: Vector3, air := false, pitch := 0.0, invuln := 0.0) -> Dictionary:
	proj.clear()
	p.b.pos = Vector3(0, 6.0 if air else 0.0, 0)
	p.b.grounded = not air
	p.b.vel = Vector3()
	p.yaw = 0.0
	p.pitch = pitch
	p.swing.phase = "idle"
	foe.pos = p.b.pos + at
	foe.vel = Vector3()
	foe.damage = 0.0
	foe.invuln = invuln
	foe.grounded = at.y == 0.0 and not air
	p.start_aim(base)
	p._add_aim(drag.x, drag.y)
	var r: Dictionary = p.release_aim()
	var first_hit := -1.0
	for i in 120:
		p.update_swing(DT)
		proj.tick(DT)
		if foe.damage > 0.0 and first_hit < 0.0:
			first_hit = (i + 1) * DT
	return {"name": r.name, "hit": foe.damage > 0.0, "dmg": foe.damage, "vel": foe.vel,
		"when": snappedf(first_hit, 0.01)}


func line(label: String, r: Dictionary, extra := "") -> String:
	return "%-44s %-16s hit %-5s %s%s" % [label, r.name, r.hit,
		("at %.2f s, %d%%" % [r.when, r.dmg]) if r.hit else "", extra]


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "wizard"
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	var o := []
	var r: Dictionary
	# FIREBALL: up at 70°, short range: an anti-air
	r = cast("normal", Vector2(0, -40), Vector3(0, 2.0, -1.2))
	o.append(line("fireball, foe 2 m up & 1.2 m ahead:", r, "  launched up %s" % (r.vel.y > 0.0)))
	o.append(line("fireball, foe standing 3 m ahead (too flat):", cast("normal", Vector2(0, -40), Vector3(0, 0, -3.0))))
	o.append(line("fireball, foe 9 m up (out of range):", cast("normal", Vector2(0, -40), Vector3(0, 9.0, -3.0))))
	# ICICLES: erupt 2.2 m ahead
	r = cast("normal", Vector2(0, 40), Vector3(0, 0, -2.2))
	o.append(line("icicles, foe 2.2 m ahead:", r, "  launched up %s" % (r.vel.y > 0.0)))
	o.append(line("icicles, foe right next to you (0.4 m):", cast("normal", Vector2(0, 40), Vector3(0, 0, -0.4))))
	o.append(line("icicles, foe behind you:", cast("normal", Vector2(0, 40), Vector3(0, 0, 2.2))))
	# MANA SHOT: straight down, spikes
	r = cast("normal", Vector2(0, 40), Vector3(0.3, -4.0, 0), true)
	o.append(line("mana shot, foe 4 m below:", r, "  spiked down %s" % (r.vel.y < 0.0)))
	o.append(line("mana shot, foe 3 m to the side:", cast("normal", Vector2(0, 40), Vector3(3.0, -3.0, 0), true)))
	# MANA BURST: just above your head
	r = cast("normal", Vector2(0, -40), Vector3(0, 1.8, -0.3), true)
	o.append(line("mana burst, foe just above you:", r, "  popped up %s" % (r.vel.y > 0.0)))
	o.append(line("mana burst, foe 3 m ahead, level:", cast("normal", Vector2(0, -40), Vector3(0, 0, -3.0), true)))
	# RIPPLING FIRE: along your aim, more range, knocks sideways
	r = cast("normal", Vector2(40, 0), Vector3(0, 0, -5.0), true)
	o.append(line("rippling fire →, foe 5 m ahead:", r, "  knocked right %s" % (r.vel.x > 0.0)))
	r = cast("normal", Vector2(-40, 0), Vector3(0, 0, -5.0), true)
	o.append(line("rippling fire ←, foe 5 m ahead:", r, "  knocked left %s" % (r.vel.x < 0.0)))
	o.append(line("rippling fire, foe 9 m ahead (out of range):", cast("normal", Vector2(40, 0), Vector3(0, 0, -9.0), true)))
	o.append(line("rippling fire aimed down at a foe 4 m below:", cast("normal", Vector2(40, 0), Vector3(0, -3.0, -3.0), true, -0.75)))
	# rules every spell follows
	o.append(line("fireball vs a foe with respawn invulnerability:", cast("normal", Vector2(0, -40), Vector3(0, 2.0, -1.2), false, 0.0, 1.0)))
	cast("normal", Vector2(0, 40), Vector3(0.3, -30.0, 0), true)   # mana shot from y 6 into the solid main stage
	p.b.pos = Vector3(0, 1.5, 0)
	proj.clear()
	o.append("mana shot fired into the solid stage: gone in %s" % _life_into_floor())
	print("SPELLS\n  " + "\n  ".join(o))
	p.free()
	proj.free()
	quit()


func _life_into_floor() -> String:
	p.b.pos = Vector3(0, 0.5, 0)
	p.b.grounded = false
	foe.pos = Vector3(50, 50, 50)
	p.swing.phase = "idle"
	p.start_aim("normal")
	p._add_aim(0, 40)
	p.release_aim()
	var ticks := 0
	var cast_seen := false
	for i in 120:
		p.update_swing(DT)
		proj.tick(DT)
		if proj.live.size() > 0:
			cast_seen = true
		if cast_seen and proj.live.is_empty():
			return "%.2f s (its full life is 0.40 s)" % (ticks * DT)
		if cast_seen:
			ticks += 1
	return "never"
