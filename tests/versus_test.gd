extends SceneTree
## Split-screen 2P test: P1 on keyboard, P2 on controller 0, driven with real input events.

var main: Node


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	var log := []
	var p1: Node = main.player
	log.append("2 PLAYERS with no controller connected: allowed %s (it needs one for P2)" % main.set_mode("versus", -1))
	log.append("2 PLAYERS with controller 0: switched %s · P1 uses %s, P2 uses %s (pad %d)" % [main.set_mode("versus", 0), p1.device, main.player2.device, main.player2.joy])
	var p2: Node = main.player2
	log.append("split screen built: two halves %s · main screen 3D off %s · bot hidden %s" % [p1.view_cam != null and p2.view_cam != null, main.get_viewport().disable_3d, not main.bot.visible])
	# fighter picks: keyboard → P1, D-pad → P2
	key(KEY_D, true); key(KEY_D, false)
	for k in Fighters.ORDER.size():          # a full lap of the roster brings P2 back to the hammer
		button(JOY_BUTTON_DPAD_RIGHT, true); button(JOY_BUTTON_DPAD_RIGHT, false)
	log.append("picks: D on keyboard → P1 %s · D-pad right a full lap (%d) on the controller → P2 %s" % [p1.fighter, Fighters.ORDER.size(), p2.fighter])
	# P2 starts the match with A
	button(JOY_BUTTON_A, true); button(JOY_BUTTON_A, false)
	await frames(1)
	log.append("P2 presses A: state %s, playing %s" % [main.state, main.live])
	main.countdown_t = 0.01
	await frames(3)
	# P2's stick moves only P2
	var p1_start: Vector3 = p1.b.pos
	var p2_start: Vector3 = p2.b.pos
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await frames(60)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	log.append("P2's stick forward 0.5 s: P2 moved %.1f m toward P1 · P1 moved %.2f m (must be 0)" % [p2.b.pos.z - p2_start.z, p1.b.pos.distance_to(p1_start)])
	# P1's keys move only P1 (first let P2 coast to a stop: ~0.8 m from a run)
	await frames(40)
	p2_start = p2.b.pos
	key(KEY_W, true)
	await frames(60)
	key(KEY_W, false)
	log.append("P1 holds W 0.5 s: P1 moved %.1f m forward · P2 moved %.2f m (must be ~0)" % [p1_start.z - p1.b.pos.z, Vector2(p2.b.pos.x - p2_start.x, p2.b.pos.z - p2_start.z).length()])
	await frames(30)
	# P2 swings at P1 with RT + flick right; P1 is right there
	p2.b.pos = p1.b.pos + Vector3(0, 0, -1.8)
	p2._prev_pos = p2.b.pos
	p2.yaw = PI
	p2.pitch = 0.0
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await frames(2)
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await frames(2)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await frames(60)
	log.append("P2 RT + flick right at P1: %s · P1 took %d%% · P2 hits counted %d" % [Combat.move_name(p2.swing.kind, p2.swing.dir, p2.fighter), p1.b.damage, main.stats2.hits])
	# P1 swings back (left click + drag, simulated through the aim API)
	await frames(60)
	p1.b.pos = p2.b.pos + Vector3(0, 0, 1.8)
	p1._prev_pos = p1.b.pos
	p1.b.hitstun = 0.0
	p1.yaw = 0.0
	p1.pitch = 0.0
	p2.b.invuln = 0.0
	p1.swing.phase = "idle"
	p1.start_aim("normal")
	p1._add_aim(40, 0)
	p1.release_aim()
	await frames(60)
	log.append("P1 swings back: P2 took %d%% · P1 hits counted %d" % [p2.b.damage, main.stats.hits])
	# P2 runs out of stocks → P1 wins
	for k in 3:
		p2.respawn(true)
	await frames(2)
	log.append("P2 loses 3 stocks: state %s · winner P%d · results rows %d" % [main.state, main.winner, main.results_grid.get_child_count() / 2])
	# back to VS BOT
	main.live = false
	main.set_mode("bot")
	log.append("back to VS BOT: P1 uses %s · bot visible %s · main screen 3D on %s · P2 hidden %s" % [p1.device, main.bot.visible, not main.get_viewport().disable_3d, not p2.visible])
	print("VERSUS\n  " + "\n  ".join(log))
	main.queue_free()
	await frames(1)
	quit()
