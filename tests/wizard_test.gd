extends SceneTree
## Wizard-Ranger MQ1 test: melee reach, cones, speed, aerial poke, and "coming soon" moves that mustn't hit.

const PlayerScript := preload("res://scripts/player.gd")
const DT := 1.0 / 120.0

var p: Node
var foe: Body


## Put the foe `dist` m away at `angle_deg` off your facing (your yaw = 0 faces −z), swing, report.
func swing_at(base: String, drag: Vector2, dist: float, angle_deg := 0.0, air := false, dy := 0.0) -> Dictionary:
	p.b.pos = Vector3(0, 5.0 if air else 0.0, 0)
	p.b.grounded = not air
	p.b.vel = Vector3()
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	var a := deg_to_rad(angle_deg)
	foe.pos = p.b.pos + Vector3(-sin(a) * dist, dy, -cos(a) * dist)
	foe.damage = 0.0
	foe.invuln = 0.0
	p.start_aim(base)
	p._add_aim(drag.x, drag.y)
	var r: Dictionary = p.release_aim()
	var ticks := 0
	while p.swing.phase != "idle" and ticks < 400:
		p.update_swing(DT)
		ticks += 1
	return {"name": r.name, "hit": foe.damage > 0.0, "dmg": foe.damage, "secs": snappedf(ticks * DT, 0.01)}


func _init() -> void:
	p = PlayerScript.new()
	p.fighter = "wizard"
	foe = Body.new()
	p.opponent = foe
	var out := []
	var r := swing_at("normal", Vector2.ZERO, 1.8)
	out.append("dagger stab, 1.8 m ahead: %s, hit %s for %d%%, %.2f s" % [r.name, r.hit, r.dmg, r.secs])
	out.append("dagger stab, 3 m ahead (out of reach): hit %s" % swing_at("normal", Vector2.ZERO, 3.0).hit)
	out.append("dagger stab, 50° off to the side (narrow 40° stab): hit %s" % swing_at("normal", Vector2.ZERO, 1.8, 50.0).hit)
	r = swing_at("normal", Vector2(-40, 0), 1.8, 50.0)
	out.append("tome smack, 50° off (wide 75° swat): %s, hit %s, %.2f s total" % [r.name, r.hit, r.secs])
	var hammer_jab := 0.10 + 0.12 + 0.18
	out.append("tome smack is %.0f%% faster than the hammer's fastest ground swing" % (100.0 * (1.0 - r.secs / hammer_jab)))
	# (the air neutral is now ARCANE POP, a ranged spell: covered in float_test.gd)
	r = swing_at("normal", Vector2(0, -40), 1.8)
	out.append("up normal: %s, hit %s (projectile comes in MQ2)" % [r.name, r.hit])
	r = swing_at("special", Vector2(0, -40), 1.8, 0.0, true)
	out.append("air up special: %s, hit %s, launched upward %s (hammer's UPDRAFT must not leak in)" % [r.name, r.hit, p.b.vel.y > 1.0])
	print("WIZARD\n  " + "\n  ".join(out))
	p.free()
	quit()
