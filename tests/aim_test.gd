extends SceneTree
## Aim parity test: the same mouse drags, clicks and swings as the browser version.
## Run:  Godot_console.exe --headless --path edgefall-godot --script res://tests/aim_test.gd

const PlayerScript := preload("res://scripts/player.gd")

## Same script as the browser test: [op, args...]
const SCRIPT := [
	["look", 5, 3], ["look", 5, 3], ["look", -12, 4],
	["press", "normal"], ["look", 3, -2], ["note"], ["look", 4, -6], ["look", 2, -9], ["note"],
	["look", 40, 0], ["look", 30, 2], ["note"], ["release"], ["tick", 60],
	["air"], ["press", "special"], ["look", 0, 25], ["note"], ["release"], ["tick", 100],
	["ground"], ["press", "normal"], ["look", 6, 5], ["note"], ["release"], ["tick", 50],
	["press", "special"], ["look", -500, 0], ["look", -20, 1], ["note"], ["release"], ["tick", 5],
]


func _init() -> void:
	var p := PlayerScript.new()
	p.b.grounded = true
	var out := []
	for step: Array in SCRIPT:
		match step[0]:
			"look": p.on_mouse_move(step[1], step[2])
			"press": p.start_aim(step[1])
			"release": out.append(["swing", p.release_aim().get("name", "")])
			"air": p.b.grounded = false
			"ground": p.b.grounded = true
			"note": out.append(["aim", p.aim.dir, Combat.move_name(p.aim_kind(), p.aim.dir), snappedf(p.yaw, 0.0001), snappedf(p.pitch, 0.0001)])
			"tick":
				var phases := []
				for i in step[1]:
					p.update_swing(1.0 / 120.0)
					if i % 10 == 9: phases.append(p.swing.phase)
				out.append(["phases", phases])
	print("AIM ", JSON.stringify(out))
	p.free()
	quit()
