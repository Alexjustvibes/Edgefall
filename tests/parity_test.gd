extends SceneTree
## Parity test: the same scripted 3 seconds of input as the browser version, frame for frame.
## Run:  Godot_console.exe --headless --path edgefall-godot --script res://tests/parity_test.gd
## Prints a position trace to compare against the prototype's numbers.

const PlayerScript := preload("res://scripts/player.gd")


static func input_for(f: int) -> Dictionary:
	return {
		"w": f < 150,
		"sprint": f >= 60 and f < 150,
		"d": f >= 150 and f < 230,
		"a": f >= 260 and f < 300,
		"jump": f == 24 or f == 140 or f == 200,
	}


func _init() -> void:
	var p := PlayerScript.new()
	p.platforms = Stage.platforms()
	p.b.pos = Vector3(-3, 9, 7)
	p.yaw = 0.3
	var trace := []
	for f in 360:
		if f == 120:
			p.yaw += 0.9
		if f == 250:
			p.yaw -= 2.0
		p.sim_step(1.0 / 120.0, input_for(f))
		if f % 30 == 29:
			trace.append([f + 1, snappedf(p.b.pos.x, 0.001), snappedf(p.b.pos.y, 0.001), snappedf(p.b.pos.z, 0.001)])
	print("PARITY ", JSON.stringify(trace))
	p.free()
	quit()
