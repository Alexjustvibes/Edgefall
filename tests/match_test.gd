extends SceneTree
## Match flow test: menu → countdown → FIGHT! → KOs → results → rematch, driven headless.

func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame   # let _ready() build everything
	var log := []
	log.append("start: " + main.state)
	main.start_match()
	var banners := []
	var can_attack_in_countdown: bool = main.player.start_aim("normal")
	for i in 380:   # 3.17 s at 120 Hz
		var before: String = main.banner.text
		main._update_match(1.0 / 120.0)
		if main.banner.text != before:
			banners.append(main.banner.text)
	log.append("countdown banners: " + ", ".join(banners) + " → " + main.state)
	log.append("attack during countdown blocked: " + str(not can_attack_in_countdown))
	log.append("attack during fight allowed: " + str(main.player.start_aim("normal")))
	main.player.aim.active = false
	# KO the bot three times
	for k in 3:
		main.bot.knock_out()
		log.append("bot KO %d → banner %s, state %s" % [k + 1, main.banner.text, main.state])
	log.append("won: %s, results rows: %d, title: %s" % [main.won, main.results_grid.get_child_count() / 2, "VICTORY" if main.won else "DEFEATED"])
	log.append("attack after match blocked: " + str(not main.player.start_aim("normal")))
	# rematch, then lose 3 stocks
	main.start_match()
	log.append("rematch: state %s, stocks %d/%d, bot %% %d" % [main.state, main.player.b.stocks, main.bot.b.stocks, main.bot.b.damage])
	for k in 3:
		main.player.respawn(true)
	log.append("after 3 ring-outs: state %s, won %s" % [main.state, main.won])
	print("MATCH\n  " + "\n  ".join(log))
	quit()
