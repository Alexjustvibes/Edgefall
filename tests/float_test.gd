extends SceneTree
## Wizard float (hold jump), MANA SHOT recoil, and ARCANE POP (ranged air poke).

const PlayerScript := preload("res://scripts/player.gd")
const ProjScript := preload("res://scripts/projectiles.gd")
const DT := 1.0 / 120.0

var p: Node
var proj: Node
var foe: Body


func fresh(fighter: String, y := 10.0) -> void:
	p.set("fighter", fighter)
	p.b.pos = Vector3(0, y, 0)
	p.b.vel = Vector3()
	p.b.grounded = false
	p.b.float_left = Tune.FLOAT_TIME
	p.b.air_jumps = 0
	p.b.hover_t = 0.0
	p.b.hitstun = 0.0
	p.yaw = 0.0
	p.pitch = 0.0
	p.swing.phase = "idle"
	proj.clear()


## Jump from high up, optionally holding jump the whole time. Returns how long until y drops 6 m.
func drop(fighter: String, hold: bool) -> Dictionary:
	fresh(fighter, 20.0)
	var t := 0.0
	var floated := 0.0
	var slowest := -99.0
	p.sim_step(DT, {"jump": true, "hold_jump": hold})   # air jump to start the arc
	while p.b.pos.y > 14.0 and t < 10.0:
		p.sim_step(DT, {"hold_jump": hold})
		t += DT
		if p.b.floating:
			floated += DT
			slowest = maxf(slowest, -p.b.vel.y)   # sink speed while floating
	return {"secs": snappedf(t, 0.01), "floated": snappedf(floated, 0.01), "sink": snappedf(slowest, 0.1)}


func cast_air(drag: Vector2, foe_at: Vector3, pitch := 0.0) -> Dictionary:
	fresh("wizard", 6.0)
	p.pitch = pitch
	foe.pos = p.b.pos + foe_at
	foe.damage = 0.0
	foe.vel = Vector3()
	foe.grounded = false
	p.start_aim("normal")
	p._add_aim(drag.x, drag.y)
	var r: Dictionary = p.release_aim()
	var max_fwd := 0.0
	var hover_min_vy := 99.0
	var float_meter_after := 0.0
	for i in 90:
		p.update_swing(DT)
		p.sim_step(DT, {})
		proj.tick(DT)
		max_fwd = maxf(max_fwd, -p.b.vel.z)
		if p.b.hover_t > 0.0:
			hover_min_vy = minf(hover_min_vy, p.b.vel.y)
	return {"name": r.name, "hit": foe.damage > 0.0, "fwd": snappedf(max_fwd, 0.1),
		"hover_vy": snappedf(hover_min_vy, 0.1), "meter": p.b.float_left}


func _init() -> void:
	p = PlayerScript.new()
	proj = ProjScript.new()
	proj.platforms = Stage.platforms()
	p.platforms = proj.platforms
	foe = Body.new()
	p.opponent = foe
	p.projectiles = proj
	var o := []
	var plain := drop("wizard", false)
	var held := drop("wizard", true)
	var hammer := drop("hammer", true)
	o.append("Wizard falls 6 m (after a jump):  not holding %.2f s · holding jump %.2f s (floated %.2f s at %.1f m/s)" % [plain.secs, held.secs, held.floated, held.sink])
	o.append("Hammer holding jump: %.2f s, floated %.2f s (no float in his kit)" % [hammer.secs, hammer.floated])
	# float meter refills on landing, and is spent across one trip into the air
	fresh("wizard", 0.6)
	for i in 30: p.sim_step(DT, {"hold_jump": true})
	var spent: float = Tune.FLOAT_TIME - p.b.float_left
	for i in 60: p.sim_step(DT, {})
	o.append("float meter: %.2f s used on a short hop, %.2f s after landing (refilled)" % [spent, p.b.float_left])
	# MANA SHOT recoil
	var ms := cast_air(Vector2(0, 40), Vector3(0, -4.0, 0))
	o.append("MANA SHOT: hit %s · pushed you forward up to %.1f m/s · free float sink %.1f m/s · float meter untouched %s" % [ms.hit, ms.fwd, ms.hover_vy, is_equal_approx(ms.meter, Tune.FLOAT_TIME)])
	# ARCANE POP: a ranged poke
	o.append("ARCANE POP, foe 3 m ahead: %s hit %s" % [cast_air(Vector2.ZERO, Vector3(0, -1.0, -3.0)).name, cast_air(Vector2.ZERO, Vector3(0, -1.0, -3.0)).hit])
	o.append("ARCANE POP, foe right next to you (1 m): hit %s (it pops out at range)" % cast_air(Vector2.ZERO, Vector3(0, -1.0, -1.0)).hit)
	o.append("ARCANE POP, foe behind you: hit %s" % cast_air(Vector2.ZERO, Vector3(0, -1.0, 3.0)).hit)
	o.append("ARCANE POP aimed down at a foe below-ahead: hit %s" % cast_air(Vector2.ZERO, Vector3(0, -3.5, -1.8), -0.9).hit)
	print("FLOAT\n  " + "\n  ".join(o))
	p.free()
	proj.free()
	quit()
