class_name Phys
## EDGEFALL's platformer physics, ported line by line from the prototype's `move()`.
## Deliberately NOT Godot's physics engine: this is exact, simple, and deterministic
## (the same inputs always give the same result), which rollback netcode will need later.

class Plat:
	var min: Vector3
	var max: Vector3
	var soft: bool   # soft = land on top, pass through from below and the sides
	var cube := false   # a CUBE GUY block (solid; it comes and goes). Only Kit/projectiles read this.

	func _init(mn: Vector3, mx: Vector3, is_soft: bool) -> void:
		min = mn
		max = mx
		soft = is_soft


static func _land(b: Body, y: float) -> void:
	b.pos.y = y
	b.vel.y = 0.0
	b.grounded = true
	b.air_jumps = 0
	b.used_up = false
	b.used_side = false
	b.float_left = Tune.FLOAT_TIME
	b.hover_t = 0.0
	b.blast_t = 0.0


## Integrate one step and collide with every platform.
static func move(b: Body, dt: float, platforms: Array) -> void:
	var prev_y := b.pos.y
	b.pos += b.vel * dt
	b.grounded = false
	var r := Tune.RADIUS
	for pl: Plat in platforms:
		var mn := pl.min
		var mx := pl.max
		var in_xz := b.pos.x > mn.x - r and b.pos.x < mx.x + r and b.pos.z > mn.z - r and b.pos.z < mx.z + r
		if not in_xz:
			continue
		# landing on top (feet crossed the top surface while falling)
		if b.vel.y <= 0.0 and prev_y >= mx.y - 0.001 and b.pos.y <= mx.y:
			_land(b, mx.y)
			continue
		if pl.soft:
			continue
		var feet := b.pos.y
		var head := b.pos.y + Tune.HEIGHT
		# step-up: only slightly below the top? stand on it instead of being shoved sideways
		if feet < mx.y and mx.y - feet < 0.35 and b.vel.y <= 0.0:
			_land(b, mx.y)
			continue
		# solid sides / bottom: push out along the smallest overlap
		if head > mn.y and feet < mx.y:
			var ox1 := (mx.x + r) - b.pos.x
			var ox2 := b.pos.x - (mn.x - r)
			var oz1 := (mx.z + r) - b.pos.z
			var oz2 := b.pos.z - (mn.z - r)
			var oy := head - mn.y
			var m := minf(minf(minf(ox1, ox2), minf(oz1, oz2)), oy)
			if m == oy and b.vel.y > 0.0:
				b.pos.y = mn.y - Tune.HEIGHT
				b.vel.y = 0.0
			elif m == ox1:
				b.pos.x = mx.x + r
				b.vel.x = 0.0
			elif m == ox2:
				b.pos.x = mn.x - r
				b.vel.x = 0.0
			elif m == oz1:
				b.pos.z = mx.z + r
				b.vel.z = 0.0
			elif m == oz2:
				b.pos.z = mn.z - r
				b.vel.z = 0.0


static func out_of_bounds(b: Body) -> bool:
	return b.pos.y < Tune.BLAST_Y or b.pos.y > Tune.BLAST_TOP \
		or absf(b.pos.x) > Tune.BLAST_XZ or absf(b.pos.z) > Tune.BLAST_XZ
