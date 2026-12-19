extends SceneTree
## End-to-end 1v1 LAN multiplayer test: instantiates two full EDGEFALL game instances (Host + Client)
## over ENet on 127.0.0.1, plus UDP auto-discovery, verifying lobby fighter/theme/ready sync,
## match start, remote movement & snapshots, melee & spell combat replication, KO/results, rematch,
## and clean disconnect.

const TEST_PORT := 17777
const TEST_DISC_PORT := 17778


func frames(n: int, host_m: Node = null, client_m: Node = null) -> void:
	for i in n:
		await physics_frame
		if host_m != null and host_m.lan != null:
			host_m.lan.poll_now(1.0 / 120.0)
		if client_m != null and client_m.lan != null:
			client_m.lan.poll_now(1.0 / 120.0)


func fail(msg: String) -> void:
	printerr("LAN TEST FAILED: " + msg)
	quit(1)


func _initialize() -> void:
	var log: Array[String] = []
	var scene: PackedScene = load("res://main.tscn")
	var host_m: Node = scene.instantiate()
	var client_m: Node = scene.instantiate()
	root.add_child(host_m)
	root.add_child(client_m)
	await frames(3, host_m, client_m)

	# 1. Switch both to LAN mode and verify single-screen rival Avatar setup
	if not host_m.set_mode("lan") or not client_m.set_mode("lan"):
		fail("set_mode('lan') returned false")
	if host_m.get_viewport().disable_3d:
		fail("LAN mode must stay full-screen 3D, not split-screen")
	if host_m.bot.visible or client_m.bot.visible:
		fail("bot must be hidden in LAN mode")
	log.append("modes: both in LAN full-screen FP (bot hidden, rival Avatar active)")

	# 2. Host & Client connect over ENet on localhost
	var h_err: Error = host_m.lan_host(TEST_PORT)
	if h_err != OK:
		fail("lan_host failed with err %d" % h_err)
	var c_err: Error = client_m.lan_join("127.0.0.1", TEST_PORT)
	if c_err != OK:
		fail("lan_join failed with err %d" % c_err)

	var waited := 0
	while (not host_m.lan.connected or not client_m.lan.connected) and waited < 180:
		await frames(1, host_m, client_m)
		waited += 1
	if not host_m.lan.connected or not client_m.lan.connected:
		fail("Host/Client did not connect within 180 ticks")
	log.append("connect: Host & Client connected on 127.0.0.1:%d in %d ticks" % [TEST_PORT, waited])

	# 3. Lobby sync: fighter selection, arena theme, and Client ready toggle
	host_m.set_fighter_choice("gambler", 1)
	host_m.cycle_theme(1)  # golden -> dusk
	client_m.set_fighter_choice("wizard", 1)
	client_m.lan_toggle_ready()
	await frames(15, host_m, client_m)

	if host_m._lan_client_fighter != "wizard" or not host_m._lan_client_ready:
		fail("Host did not receive Client fighter/ready (got %s, ready=%s)" % [host_m._lan_client_fighter, str(host_m._lan_client_ready)])
	if client_m._lan_host_fighter != "gambler" or client_m.theme_idx != host_m.theme_idx:
		fail("Client did not receive Host fighter/theme (got %s, theme=%d vs %d)" % [client_m._lan_host_fighter, client_m.theme_idx, host_m.theme_idx])
	log.append("lobby: synced Host=GAMBLER (theme=%s) vs Client=WIZARD (READY)" % World.THEMES[host_m.theme_idx])

	# 4. Host starts the LAN match → countdown → FIGHT!
	host_m.lan_start_match()
	await frames(15, host_m, client_m)
	if host_m.state != "countdown" or client_m.state != "countdown":
		fail("Match did not enter countdown on both peers (host=%s, client=%s)" % [host_m.state, client_m.state])
	if client_m.player.fighter != "wizard" or client_m.player2.fighter != "gambler":
		fail("Client fighters mismatched after start (%s vs %s)" % [client_m.player.fighter, client_m.player2.fighter])

	host_m.countdown_t = 0.02
	await frames(20, host_m, client_m)
	if host_m.state != "fight" or client_m.state != "fight":
		fail("Match did not reach fight on both peers (host=%s, client=%s)" % [host_m.state, client_m.state])
	log.append("start: both entered FIGHT! (Host GAMBLER vs Client WIZARD)")

	# 5. Remote movement: Client streams forward input → Host moves P2 → snapshot replicates back to Client
	var start_z: float = host_m.player2.b.pos.z
	for _k in 40:
		client_m.lan.send_fast({"t": "inp", "d": {"w": true, "s": false, "a": false, "d": false, "sprint": true, "hold_jump": false, "move": Vector2.ZERO, "yaw": PI, "pitch": 0.0}})
		await frames(1, host_m, client_m)
	client_m.lan.send_fast({"t": "inp", "d": {"w": false, "s": false, "a": false, "d": false, "sprint": false, "hold_jump": false, "move": Vector2.ZERO, "yaw": PI, "pitch": 0.0}})
	await frames(10, host_m, client_m)
	var moved_host: float = host_m.player2.b.pos.z - start_z
	var pos_diff: float = client_m.player.b.pos.distance_to(host_m.player2.b.pos)
	if moved_host < 0.8:
		fail("Client remote movement did not advance on Host (moved %.2f m)" % moved_host)
	if pos_diff > 1.0:
		fail("Client local pos diverged from Host snapshot (diff %.2f m)" % pos_diff)
	log.append("movement: Client moved +%.2f m on Host, replicated back within %.2f m" % [moved_host, pos_diff])

	# 6. Host melee attack lands on Client and replicates damage & hit event
	host_m.player.b.pos = Vector3(0.0, 0.0, 2.0)
	host_m.player2.b.pos = Vector3(0.0, 0.0, 0.2)
	host_m.player.yaw = 0.0
	host_m.player.pitch = 0.0
	host_m.player.b.hitstun = 0.0
	host_m.player2.b.invuln = 0.0
	host_m.player.swing.phase = "idle"
	host_m.player.start_aim("normal")
	host_m.player._add_aim(40.0, 0.0)
	host_m.player.release_aim()
	await frames(50, host_m, client_m)
	if host_m.player2.b.damage <= 0.0 or client_m.player.b.damage <= 0.0:
		fail("Host melee did not replicate damage to Client (host=%.1f, client=%.1f)" % [host_m.player2.b.damage, client_m.player.b.damage])
	log.append("melee: Host Gambler hook dealt %.0f%% (Client replicated %.0f%%)" % [host_m.player2.b.damage, client_m.player.b.damage])

	# 7. Client remote spell cast (Wizard Fireball) via reliable release packet → Host casts & replicates visual to Client
	host_m.player2.b.pos = Vector3(0.0, 0.0, -4.0)
	host_m.player2.b.hitstun = 0.0
	host_m.player2.swing.phase = "idle"
	client_m.player.yaw = PI
	client_m.player.pitch = 0.0
	client_m.player.start_aim("normal")
	client_m.player._add_aim(0.0, -40.0)
	client_m.player.release_aim()
	await frames(25, host_m, client_m)
	var host_cast_seen: bool = not host_m.projectiles.live.is_empty() or host_m.player2.swing.phase != "idle"
	if not host_cast_seen:
		fail("Client reliable attack release did not trigger on Host")
	log.append("spell: Client reliable attack release executed on Host (cosmetic_only=%s on Client)" % str(client_m.projectiles.cosmetic_only))

	# 8. KO 3 times → Match End → Results synced to both peers
	for _ko in 3:
		host_m.player2.respawn(true)
		await frames(4, host_m, client_m)
	await frames(15, host_m, client_m)
	if host_m.state != "over" or client_m.state != "over":
		fail("Match end did not sync (host=%s, client=%s)" % [host_m.state, client_m.state])
	if not host_m.won or client_m.won:
		fail("Match winner mismatch (host.won=%s, client.won=%s)" % [str(host_m.won), str(client_m.won)])
	if host_m.results_grid.get_child_count() < 8 or client_m.results_grid.get_child_count() < 8:
		fail("Results grid missing rows (host=%d, client=%d)" % [host_m.results_grid.get_child_count(), client_m.results_grid.get_child_count()])
	log.append("finish: Host won=%s, Client won=%s, results rows=%d/%d" % [str(host_m.won), str(client_m.won), host_m.results_grid.get_child_count() / 2, client_m.results_grid.get_child_count() / 2])

	# 9. Rematch over the same live LAN connection
	host_m.lan_start_match()
	await frames(15, host_m, client_m)
	if host_m.state != "countdown" or client_m.state != "countdown" or host_m.player2.b.stocks != 3:
		fail("Rematch did not reset both peers cleanly")
	log.append("rematch: both returned to countdown with 3/3 stocks")

	# 10. Clean disconnect + UDP LAN discovery verification
	client_m.lan_cancel()
	await frames(25, host_m, client_m)
	if host_m.lan.connected or host_m.state != "menu":
		fail("Host did not cleanly return to open lobby after Client disconnect (connected=%s, state=%s)" % [str(host_m.lan.connected), host_m.state])
	log.append("disconnect: Host cleanly returned to open lobby on Client disconnect")

	# 11. UDP LAN discovery loopback test
	var disc_host := Lan.new()
	var disc_client := Lan.new()
	root.add_child(disc_host)
	root.add_child(disc_client)
	disc_client.start_discovery(TEST_DISC_PORT)
	disc_host.host(TEST_PORT + 2, "gambler", "void", "TestArenaHost")
	disc_host._beacon_port = TEST_DISC_PORT
	disc_host._beacon_timer = 0.0
	for _j in 20:
		await physics_frame
		disc_host.poll_now(0.05)
		disc_client.poll_now(0.05)
	var found: Array = disc_client.get_discovered_games()
	if found.is_empty():
		fail("UDP LAN discovery found 0 hosts")
	log.append("discovery: found %d LAN host(s) (%s · %s)" % [found.size(), str(found[0].get("host_name", "")), str(found[0].get("fighter", ""))])

	disc_host.stop()
	disc_client.stop()
	disc_host.queue_free()
	disc_client.queue_free()
	host_m.lan_cancel()
	client_m.lan_cancel()
	host_m.queue_free()
	client_m.queue_free()
	await physics_frame
	print("LAN\n  " + "\n  ".join(log))
	quit()
