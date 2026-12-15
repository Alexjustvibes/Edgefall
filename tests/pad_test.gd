extends SceneTree
## Controller test: feeds real joypad events (sticks, triggers, buttons) into the running game.

var main: Node


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()   # deliver now, not on the next main-loop pass


func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()   # deliver now, not on the next main-loop pass


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	var log := []
	var p: Node = main.player

	button(JOY_BUTTON_A, true)
	await frames(1)
	button(JOY_BUTTON_A, false)
	log.append("A on the title screen → state %s, playing %s" % [main.state, main.live])
	main.countdown_t = 0.01                     # skip the 3 s countdown
	await frames(3)
	log.append("after countdown → %s" % main.state)

	var z0: float = p.b.pos.z
	axis(JOY_AXIS_LEFT_Y, -1.0)                 # left stick forward for 0.5 s
	await frames(60)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	log.append("left stick forward 0.5 s → moved %.2f m forward" % (z0 - p.b.pos.z))
	var x0: float = p.b.pos.x
	axis(JOY_AXIS_LEFT_X, 0.7)                  # diagonal-ish: proves it's analog, not 8-way
	axis(JOY_AXIS_LEFT_Y, -0.3)
	await frames(30)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	log.append("stick at (0.7, -0.3) → moved %.2f m right" % (p.b.pos.x - x0))

	var yaw0: float = p.yaw
	axis(JOY_AXIS_RIGHT_X, 1.0)                 # look right for ~0.25 s
	await frames(30)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	log.append("right stick look → turned %.2f rad right" % (yaw0 - p.yaw))

	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)           # hold RT…
	await frames(2)
	log.append("RT held → aiming %s (%s)" % [p.aim.active, p.aim.kind])
	axis(JOY_AXIS_RIGHT_X, 1.0)                 # …flick right…
	await frames(2)
	axis(JOY_AXIS_RIGHT_X, 0.0)                 # …stick snaps back to centre…
	await frames(2)
	log.append("flicked right, stick back to centre → still aiming %s" % p.aim.dir)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)           # …release to swing
	await frames(2)
	log.append("RT released → swing %s %s" % [p.swing.phase, Combat.move_name(p.swing.kind, p.swing.dir)])
	await frames(90)

	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)            # LT + flick up = special up
	await frames(2)
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	await frames(2)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await frames(2)
	log.append("LT + flick up → %s" % Combat.move_name(p.swing.kind, p.swing.dir))
	await frames(120)

	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)           # RT with no flick = neutral
	await frames(3)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await frames(2)
	log.append("RT tap, no flick → %s" % Combat.move_name(p.swing.kind, p.swing.dir))
	await frames(60)

	button(JOY_BUTTON_A, true)                  # jump
	await frames(2)
	button(JOY_BUTTON_A, false)
	await frames(10)
	log.append("A in a fight → jumped, y = %.2f" % p.b.pos.y)

	button(JOY_BUTTON_START, true)              # pause
	await frames(1)
	button(JOY_BUTTON_START, false)
	await frames(1)
	var paused_at: float = main.stats.time
	await frames(60)
	log.append("Start → paused %s, match clock frozen %s" % [not main.live, is_equal_approx(paused_at, main.stats.time)])
	button(JOY_BUTTON_A, true)                  # resume
	await frames(1)
	button(JOY_BUTTON_A, false)
	await frames(2)
	log.append("A → resumed %s, still %s" % [main.live, main.state])
	print("PAD\n  " + "\n  ".join(log))
	main.queue_free()
	await frames(1)
	quit()
