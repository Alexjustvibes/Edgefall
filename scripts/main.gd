extends Node3D
## The match: interactive menu → 3, 2, 1, FIGHT! → fight → results → rematch, the juice (hit-stop, shake,
## trails, sound), and input. Three modes:
##   "bot"    = you vs the sparring bot (keyboard + mouse, or a controller)
##   "versus" = local split screen: P1 on keyboard + mouse (top half), P2 on a controller (bottom half)
##   "lan"    = 1v1 LAN multiplayer over ENet + UDP auto-discovery (Host-authoritative, full-screen FP for both)
## Each physics tick runs in the prototype's order: movement → rival/bot → swings resolve → spells.

const PlayerScript := preload("res://scripts/player.gd")
const BotScript := preload("res://scripts/bot.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const ProjectilesScript := preload("res://scripts/projectiles.gd")
const HudScript := preload("res://scripts/hud.gd")
const AvatarScript := preload("res://scripts/avatar.gd")
const VfxScript := preload("res://scripts/vfx.gd")
const LanScript := preload("res://scripts/lan.gd")
const MenuUiScript := preload("res://scripts/menu_ui.gd")

const GOLD := Color("#ffcf4a")
const INK := Color("#e8eefc")
# render layers (bits): the world is layer 1; each player's hands and body get their own layer
const L_P1_HANDS := 1 << 1
const L_P1_BODY := 1 << 2
const L_P2_HANDS := 1 << 3
const L_P2_BODY := 1 << 4
const P1_SPAWN := Vector3(0, 9, 7)
const P2_SPAWN := Vector3(0, 9, -7)
const SPLIT_HAND_RAISE := 0.17     # half-height views see less below the crosshair: lift the hands into view
const LAN_SEND_INTERVAL := 1.0 / 60.0

var mode := "bot"                  # "bot" | "versus" | "lan"
var player: Node3D                 # Local player (P1 in bot/versus/lan-host; P2 in lan-client)
var player2: Node3D                # P2 (split screen) or remote rival (LAN)
var bot: Node3D
var sfx: Node
var projectiles: Node3D
var vfx: Node3D
var lan: Lan
var menu_ui: MenuUi
var avatars: Array = []            # [player's body, player2's body]

# match state, same shape as the prototype's `M`
var state := "menu"                # menu | countdown | fight | over
var countdown_t := 0.0
var last_beep := 0
var stats := {}                    # P1's stats (local in bot/versus/lan-host; Host's in lan-client)
var stats2 := {}                   # P2's stats (P2 in versus; Client's in lan)
var won := false
var winner := 0                    # split screen / LAN: 1 (Host/P1) or 2 (Client/P2)
var live := false                  # playing (not on a menu, results or pause screen)

# LAN lobby & sync state
var _lan_host_fighter := "hammer"
var _lan_client_fighter := "hammer"
var _lan_client_ready := false
var _lan_status_override := ""
var _lan_local_ips: Array[String] = []
var _lan_snap_acc := 0.0
var _lan_inp_acc := 0.0
var _lan_last_blocks_sig := ""

# juice & combo tracking
var hit_stop := 0.0
var _combo := 0
var _combo_t := 0.0
var _combo2 := 0
var _combo2_t := 0.0
var _bot_last_pos := Vector3.ZERO
var bot_pick := "hammer"           # "hammer" | "wizard" | "bender" | "spiderguy" | "captain" | "cube" | "gambler" | "random"
var theme_idx := 0                 # index into World.THEMES
var _burrow_clock := 0.0
var _last_block_count := 0
var _prev_bot_barrier := 0.0

# HUD & backwards-compatible overlay references (wired to menu_ui)
var hud: Node                      # P1's HUD (main screen in bot/lan, top half in split screen)
var hud2: Node                     # P2's HUD (bottom half in split screen)
var banner: Label                  # P1's banner (tests read it)
var _main_hud_layer: CanvasLayer
var _main_hud: Node
var _split_layer: CanvasLayer
var overlay: ColorRect
var title_label: Label
var results_box: VBoxContainer
var results_grid: GridContainer
var prompt_label: Label
var mode_label: Label
var fighter_label: Label
var fighter_blurb: Label
var keys_label: Label
var debug_label: Label

# dev check: `-- --screenshot <file.png> [scene]`
var _shot_path := ""
var _shot_scene := "fight"         # fight | menu | menu_lan | menu_lan_host | pause | results | hit | versus | cast:…
var _shot_ticks := 0


func _ready() -> void:
	Controls.setup()
	World.build(self)
	player = PlayerScript.new()
	player.platforms = Stage.platforms()
	add_child(player)
	bot = BotScript.new()
	bot.platforms = player.platforms
	bot.target = player.b
	player.opponent = bot.b
	player.rival = bot                 # SPIDER-GUY's HUNCH reads the other side's swing
	bot.rival = player
	add_child(bot)
	sfx = SfxScript.new()
	add_child(sfx)
	projectiles = ProjectilesScript.new()
	projectiles.platforms = player.platforms
	add_child(projectiles)
	vfx = VfxScript.new()
	add_child(vfx)
	lan = LanScript.new()
	add_child(lan)
	_lan_local_ips = LanScript.local_ipv4s()
	lan.connected_peer.connect(_on_lan_connected)
	lan.disconnected_peer.connect(_on_lan_disconnected)
	lan.packet_received.connect(_on_lan_packet)
	lan.lan_games_updated.connect(func(_g: Array) -> void: pass)

	player.projectiles = projectiles
	bot.projectiles = projectiles
	_main_hud_layer = CanvasLayer.new()
	add_child(_main_hud_layer)
	hud = HudScript.new()
	add_child(hud)
	hud.build(_main_hud_layer)
	_main_hud = hud
	banner = hud.banner
	_build_overlay()
	player.live = false
	_reset_fighters()
	_set_state("menu")

	player.rang_out.connect(_on_ring_out)
	bot.knocked_out.connect(_on_bot_ko)
	player.hit_landed.connect(_on_player_hit)
	player.aim_released.connect(_on_local_aim_released)
	player.local_jump_pressed.connect(_on_local_jump_pressed)
	projectiles.hit.connect(_on_spell_hit)
	projectiles.struck.connect(_on_spell_struck)
	projectiles.grabbed.connect(_on_grabbed)
	projectiles.cast_event.connect(_on_projectile_cast_event)
	bot.hit_player.connect(_on_bot_hit)
	player.swung.connect(func(special: bool) -> void: sfx.swing(special))
	player.jumped.connect(func(air: bool) -> void:
		sfx.jump(air)
		vfx.jump_ring(player.b.pos, air)
		if _is_lan_host():
			_lan_send_ev({"ev": "jump", "who": 1, "air": air, "pos": player.b.pos}))
	player.landed.connect(func(strength: float) -> void:
		sfx.land(strength > 14.0)
		vfx.land_dust(player.b.pos, clampf(strength / 14.0, 0.55, 1.8))
		if _is_lan_host():
			_lan_send_ev({"ev": "land", "who": 1, "str": strength, "pos": player.b.pos}))
	player.spell_cast.connect(func(spell_name: String) -> void: sfx.cast(spell_name))
	player.thrown_grab.connect(func() -> void:
		sfx.throw_sfx()
		if _is_lan_host():
			_lan_send_ev({"ev": "throw"}))
	player.swing_active.connect(func(kind: String, dir_name: String) -> void:
		_spawn_swing_arc(player, kind, dir_name)
		if _is_lan_host():
			_lan_send_ev({"ev": "swing_fx", "who": 1, "k": kind, "d": dir_name, "yaw": player.yaw, "pitch": player.pitch}))
	player.hunch_triggered.connect(func() -> void:
		sfx.hunch_ping()
		if vfx:
			vfx.hunch_flash(player.b.pos + Vector3(0, 1.0, 0))
		if _is_lan_host():
			_lan_send_ev({"ev": "hunch", "who": 1, "pos": player.b.pos}))
	player.barrier_changed.connect(func(broken: bool) -> void:
		if broken:
			sfx.barrier_break()
			if vfx:
				vfx.barrier_break(player.b.pos + Vector3(0, 1.05, 0))
		else:
			sfx.barrier_hit()
			if vfx:
				vfx.barrier_hit(player.b.pos + Vector3(0, 1.05, 0))
		if _is_lan_host():
			_lan_send_ev({"ev": "barrier", "who": 1, "broken": broken, "pos": player.b.pos}))
	player.slot_rolled.connect(func(buff: String) -> void:
		sfx.slot_spin(buff == "jackpot")
		if vfx:
			vfx.slot_burst(player.b.pos + Combat.fwd_of(player.yaw) * 1.6 + Vector3(0, 0.15, 0), buff)
		if buff == "jackpot":
			hud.flash("777 JACKPOT!")
		if _is_lan_host():
			_lan_send_ev({"ev": "slot", "who": 1, "buff": buff, "pos": player.b.pos, "yaw": player.yaw}))
	player.roulette_fired.connect(func(is_live: bool) -> void:
		if is_live:
			sfx.rr_bang()
			player.shake(0.28)
		else:
			sfx.rr_click()
		if _is_lan_host():
			_lan_send_ev({"ev": "rr", "who": 1, "live": is_live}))

	var args := OS.get_cmdline_user_args()
	var fi := args.find("--fighter")
	if fi >= 0 and fi + 1 < args.size():
		player.set_fighter(args[fi + 1])
		_lan_host_fighter = player.fighter
		_lan_client_fighter = player.fighter
	var bf := args.find("--bot-fighter")
	if bf >= 0 and bf + 1 < args.size():
		bot_pick = args[bf + 1]
		if bot_pick in Fighters.ORDER:
			bot.set_fighter(bot_pick)
	var ti := args.find("--theme")
	if ti >= 0 and ti + 1 < args.size():
		var idx := World.THEMES.find(args[ti + 1])
		if idx >= 0:
			theme_idx = idx
			World.apply_theme(self, World.THEMES[theme_idx])
	var mi := args.find("--mode")
	if mi >= 0 and mi + 1 < args.size():
		set_mode(args[mi + 1])
	var lh := args.find("--lan-host")
	if lh >= 0:
		var lport: int = int(args[lh + 1]) if (lh + 1 < args.size() and args[lh + 1].is_valid_int()) else LanScript.DEFAULT_PORT
		set_mode("lan")
		lan_host(lport)
	var lj := args.find("--lan-join")
	if lj >= 0 and lj + 1 < args.size():
		var lip := args[lj + 1]
		var lport2: int = int(args[lj + 2]) if (lj + 2 < args.size() and args[lj + 2].is_valid_int()) else LanScript.DEFAULT_PORT
		set_mode("lan")
		lan_join(lip, lport2)
	var i := args.find("--screenshot")
	if i >= 0 and i + 1 < args.size():
		_shot_path = args[i + 1]
		if i + 2 < args.size():
			_shot_scene = args[i + 2]


func _is_lan_host() -> bool:
	return mode == "lan" and lan != null and lan.role == "host"


func _is_lan_client() -> bool:
	return mode == "lan" and lan != null and lan.role == "client"


func _is_pvp() -> bool:
	return mode == "versus" or mode == "lan"


# ---------- modes ----------

## Switch between "bot", "versus" (split screen), and "lan" (1v1 LAN multiplayer).
func set_mode(m: String, pad := -2) -> bool:
	if m not in ["bot", "versus", "lan"]:
		return false
	if m == "versus":
		var joy := Controls.first_pad() if pad == -2 else pad
		if joy < 0:
			return false                            # no controller for player 2
		_ensure_player2()
		player2.joy = joy
	if mode == "lan" and m != "lan" and lan != null:
		lan.stop()
		_lan_client_ready = false
		_lan_status_override = ""
	if m == "lan":
		_ensure_player2()
		_lan_local_ips = LanScript.local_ipv4s()
	mode = m
	var versus := m == "versus"
	var is_lan := m == "lan"
	var client := is_lan and lan != null and lan.role == "client"
	player.device = "kbm" if versus else "any"
	player.net_client = client
	player.spawn = P2_SPAWN if client else P1_SPAWN
	player.hand_layers = L_P1_HANDS if versus else 1
	player.hand_raise = SPLIT_HAND_RAISE if versus else 0.0
	player.set_fighter(player.fighter)              # rebuild hands on the right layer
	player.opponent = player2.b if (versus or is_lan) else bot.b
	player.rival = player2 if (versus or is_lan) else bot
	bot.visible = not (versus or is_lan)
	bot.set_process(not (versus or is_lan))
	if player2:
		player2.device = "remote" if is_lan else "pad"
		player2.net_client = false
		player2.spawn = P1_SPAWN if client else P2_SPAWN
		player2.hand_layers = L_P2_HANDS
		player2.hand_raise = SPLIT_HAND_RAISE if versus else 0.0
		player2.set_fighter(player2.fighter)
		player2.visible = versus or is_lan
		player2.set_process(versus)                 # LAN rival uses Avatar, never local pad polling
		player2.set_process_unhandled_input(versus)
		player2.opponent = player.b
		player2.rival = player
	_build_split(versus)
	if is_lan:
		player.cam.cull_mask = 1 | L_P2_BODY        # see world, own hands (layer 1), and rival's 3D Avatar
		if avatars.size() >= 2:
			avatars[0].visible = false
			avatars[1].visible = true
		projectiles.cosmetic_only = client
		if lan.role == "none":
			lan.start_discovery()
		_lan_host_fighter = player.fighter if not client else _lan_host_fighter
		_lan_client_fighter = player.fighter if client else _lan_client_fighter
	else:
		player.cam.cull_mask = 0xFFFFF
		projectiles.cosmetic_only = false
	_reset_fighters()
	return true


func _ensure_player2() -> void:
	if player2:
		return
	player2 = PlayerScript.new()
	player2.platforms = player.platforms
	player2.device = "pad"
	player2.spawn = P2_SPAWN
	player2.hand_layers = L_P2_HANDS
	player2.hand_raise = SPLIT_HAND_RAISE
	add_child(player2)
	player2.cam.current = false
	player2.projectiles = projectiles
	player2.opponent = player.b
	player2.rival = player
	player2.live = false
	player2.rang_out.connect(_on_ring_out_p2)
	player2.hit_landed.connect(_on_p2_hit)
	player2.swung.connect(func(special: bool) -> void: sfx.swing(special))
	player2.jumped.connect(func(air: bool) -> void:
		sfx.jump(air)
		vfx.jump_ring(player2.b.pos, air)
		if _is_lan_host():
			_lan_send_ev({"ev": "jump", "who": 2, "air": air, "pos": player2.b.pos}))
	player2.landed.connect(func(strength: float) -> void:
		sfx.land(strength > 14.0)
		vfx.land_dust(player2.b.pos, clampf(strength / 14.0, 0.55, 1.8))
		if _is_lan_host():
			_lan_send_ev({"ev": "land", "who": 2, "str": strength, "pos": player2.b.pos}))
	player2.spell_cast.connect(func(spell_name: String) -> void: sfx.cast(spell_name))
	player2.thrown_grab.connect(func() -> void:
		sfx.throw_sfx()
		if _is_lan_host():
			_lan_send_ev({"ev": "throw"}))
	player2.swing_active.connect(func(kind: String, dir_name: String) -> void:
		_spawn_swing_arc(player2, kind, dir_name)
		if _is_lan_host():
			_lan_send_ev({"ev": "swing_fx", "who": 2, "k": kind, "d": dir_name, "yaw": player2.yaw, "pitch": player2.pitch}))
	player2.hunch_triggered.connect(func() -> void:
		sfx.hunch_ping()
		if vfx:
			vfx.hunch_flash(player2.b.pos + Vector3(0, 1.0, 0))
		if _is_lan_host():
			_lan_send_ev({"ev": "hunch", "who": 2, "pos": player2.b.pos}))
	player2.barrier_changed.connect(func(broken: bool) -> void:
		if broken:
			sfx.barrier_break()
			if vfx:
				vfx.barrier_break(player2.b.pos + Vector3(0, 1.05, 0))
		else:
			sfx.barrier_hit()
			if vfx:
				vfx.barrier_hit(player2.b.pos + Vector3(0, 1.05, 0))
		if _is_lan_host():
			_lan_send_ev({"ev": "barrier", "who": 2, "broken": broken, "pos": player2.b.pos}))
	player2.slot_rolled.connect(func(buff: String) -> void:
		sfx.slot_spin(buff == "jackpot")
		if vfx:
			vfx.slot_burst(player2.b.pos + Combat.fwd_of(player2.yaw) * 1.6 + Vector3(0, 0.15, 0), buff)
		if buff == "jackpot" and hud2:
			hud2.flash("777 JACKPOT!")
		if _is_lan_host():
			_lan_send_ev({"ev": "slot", "who": 2, "buff": buff, "pos": player2.b.pos, "yaw": player2.yaw}))
	player2.roulette_fired.connect(func(is_live: bool) -> void:
		if is_live:
			sfx.rr_bang()
			player2.shake(0.28)
		else:
			sfx.rr_click()
		if _is_lan_host():
			_lan_send_ev({"ev": "rr", "who": 2, "live": is_live}))
	for pair: Array in [[player, L_P1_BODY], [player2, L_P2_BODY]]:
		var av: Node3D = AvatarScript.new()
		add_child(av)
		av.follow(pair[0], pair[1])
		avatars.append(av)


## Split screen: two views (P1 top, P2 bottom) of the same world, each with its own camera and HUD.
func _build_split(on: bool) -> void:
	if _split_layer:
		player.view_cam = null
		if player2:
			player2.view_cam = null
		_split_layer.queue_free()
		_split_layer = null
	for av: Node3D in avatars:
		av.visible = on
	get_viewport().disable_3d = on                  # the main screen is covered by the two halves
	player.cam.current = not on
	_main_hud_layer.visible = not on
	if not on:
		hud2 = null
		hud = _main_hud
		banner = hud.banner
		return
	_split_layer = CanvasLayer.new()
	add_child(_split_layer)
	var views: Array = []
	for k in 2:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.anchor_left = 0.0
		box.anchor_right = 1.0
		box.anchor_top = k * 0.5
		box.anchor_bottom = (k + 1) * 0.5
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_split_layer.add_child(box)
		var vp := SubViewport.new()
		vp.world_3d = get_viewport().find_world_3d()
		vp.audio_listener_enable_3d = false
		vp.msaa_3d = Viewport.MSAA_2X
		box.add_child(vp)
		var c := Camera3D.new()
		c.keep_aspect = Camera3D.KEEP_WIDTH
		c.fov = 105.0
		c.near = 0.05
		c.far = 500.0
		c.cull_mask = 1 | (L_P1_HANDS | L_P2_BODY if k == 0 else L_P2_HANDS | L_P1_BODY)
		vp.add_child(c)
		c.current = true
		var layer := CanvasLayer.new()
		vp.add_child(layer)
		var h: Node = HudScript.new()
		vp.add_child(h)
		h.build(layer, "P%d" % (k + 1), true)
		views.append({"cam": c, "hud": h})
	var line := ColorRect.new()
	line.color = Color(0.03, 0.05, 0.1)
	line.anchor_left = 0.0
	line.anchor_right = 1.0
	line.anchor_top = 0.5
	line.anchor_bottom = 0.5
	line.offset_top = -2
	line.offset_bottom = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(line)
	player.view_cam = views[0].cam
	player2.view_cam = views[1].cam
	hud = views[0].hud
	hud2 = views[1].hud
	banner = hud.banner


# ---------- LAN session & protocol ----------

func lan_host(bind_port: int = LanScript.DEFAULT_PORT) -> Error:
	if mode != "lan":
		set_mode("lan")
	_lan_client_ready = false
	_lan_status_override = ""
	_lan_host_fighter = player.fighter
	var err: Error = lan.host(bind_port, player.fighter, World.THEMES[theme_idx])
	if err == OK:
		player.net_client = false
		player.spawn = P1_SPAWN
		player2.spawn = P2_SPAWN
		projectiles.cosmetic_only = false
		_reset_fighters()
		sfx.ui_confirm()
	else:
		_lan_status_override = lan.status_text
		sfx.ui_move()
	return err


func lan_join(ip: String, connect_port: int = LanScript.DEFAULT_PORT) -> Error:
	if mode != "lan":
		set_mode("lan")
	_lan_client_ready = false
	_lan_status_override = ""
	_lan_client_fighter = player.fighter
	var err: Error = lan.join(ip, connect_port)
	if err == OK:
		player.net_client = true
		player.spawn = P2_SPAWN
		player2.spawn = P1_SPAWN
		projectiles.cosmetic_only = true
		_reset_fighters()
		sfx.ui_confirm()
	else:
		_lan_status_override = lan.status_text
		sfx.ui_move()
	return err


func lan_cancel() -> void:
	if lan != null:
		lan.stop()
	_lan_client_ready = false
	_lan_status_override = ""
	player.net_client = false
	player.spawn = P1_SPAWN
	if player2:
		player2.spawn = P2_SPAWN
	projectiles.cosmetic_only = false
	if mode == "lan":
		lan.start_discovery()
		_set_state("menu")
		pause()
	sfx.ui_move()


func lan_toggle_ready() -> void:
	if not _is_lan_client() or not lan.connected:
		return
	_lan_client_ready = not _lan_client_ready
	_send_lan_lobby()
	sfx.ui_confirm()


func lan_start_match() -> void:
	if not _is_lan_host() or not lan.connected:
		return
	_lan_host_fighter = player.fighter
	player2.set_fighter(_lan_client_fighter)
	var theme_key: String = World.THEMES[theme_idx]
	lan.update_beacon(player.fighter, theme_key, true)
	lan.send_reliable({
		"t": "start",
		"hf": player.fighter,
		"cf": _lan_client_fighter,
		"theme": theme_key,
	})
	sfx.ui_confirm()
	start_match()
	resume()


func _send_lan_lobby() -> void:
	if mode != "lan" or lan == null or not lan.connected:
		return
	if lan.role == "host":
		_lan_host_fighter = player.fighter
		lan.send_reliable({
			"t": "lobby",
			"fighter": player.fighter,
			"theme": World.THEMES[theme_idx],
		})
	elif lan.role == "client":
		_lan_client_fighter = player.fighter
		lan.send_reliable({
			"t": "lobby",
			"fighter": player.fighter,
			"ready": _lan_client_ready,
		})


func _on_lan_connected() -> void:
	_lan_status_override = ""
	if lan.role == "host":
		_lan_client_ready = false
		_lan_host_fighter = player.fighter
		_send_lan_lobby()
	elif lan.role == "client":
		_lan_client_fighter = player.fighter
		_send_lan_lobby()
	sfx.ui_confirm()


func _on_lan_disconnected(reason: String) -> void:
	_lan_client_ready = false
	_lan_status_override = reason
	if state == "countdown" or state == "fight":
		_set_state("menu")
		pause()
	if mode == "lan":
		if lan.role == "host":
			# Host stays open for a new challenger
			lan.update_beacon(player.fighter, World.THEMES[theme_idx], false)
		else:
			player.net_client = false
			projectiles.cosmetic_only = false
			lan.start_discovery()
	sfx.ui_move()


func _lan_send_ev(ev: Dictionary) -> void:
	if not _is_lan_host() or not lan.connected:
		return
	ev["t"] = "ev"
	lan.send_reliable(ev)


func _on_local_aim_released(base_kind: String, dir_name: String, yaw_val: float, pitch_val: float, held: float) -> void:
	if _is_lan_client() and lan.connected:
		lan.send_reliable({
			"t": "rel",
			"k": base_kind,
			"d": dir_name,
			"yaw": yaw_val,
			"pitch": pitch_val,
			"held": held,
		})


func _on_local_jump_pressed() -> void:
	if _is_lan_client() and lan.connected:
		lan.send_reliable({"t": "jump"})


func _on_projectile_cast_event(owner: Body, fighter: String, kind: String, dir: String, yaw: float, pitch: float, charge: float) -> void:
	if not _is_lan_host() or not lan.connected:
		return
	var who := 1 if owner == player.b else 2
	_lan_send_ev({
		"ev": "cast", "who": who, "f": fighter, "k": kind, "d": dir,
		"yaw": yaw, "pitch": pitch, "ch": charge,
	})


func _on_lan_packet(msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	if t == "lobby":
		if _is_lan_host():
			var cf := str(msg.get("fighter", "hammer"))
			if cf in Fighters.ORDER:
				_lan_client_fighter = cf
				player2.set_fighter(cf)
			_lan_client_ready = bool(msg.get("ready", false))
		elif _is_lan_client():
			var hf := str(msg.get("fighter", "hammer"))
			if hf in Fighters.ORDER:
				_lan_host_fighter = hf
				player2.set_fighter(hf)
			var th := str(msg.get("theme", ""))
			var tidx := World.THEMES.find(th)
			if tidx >= 0 and tidx != theme_idx:
				theme_idx = tidx
				World.apply_theme(self, World.THEMES[theme_idx])
		return
	if t == "start" and _is_lan_client():
		var hf := str(msg.get("hf", "hammer"))
		var cf := str(msg.get("cf", player.fighter))
		var th := str(msg.get("theme", World.THEMES[theme_idx]))
		var tidx := World.THEMES.find(th)
		if tidx >= 0:
			theme_idx = tidx
			World.apply_theme(self, World.THEMES[theme_idx])
		_lan_host_fighter = hf
		_lan_client_fighter = cf
		if cf in Fighters.ORDER:
			player.set_fighter(cf)
		if hf in Fighters.ORDER:
			player2.set_fighter(hf)
		player.net_client = true
		player.spawn = P2_SPAWN
		player2.spawn = P1_SPAWN
		projectiles.cosmetic_only = true
		_lan_client_ready = false
		start_match()
		resume()
		return
	if _is_lan_host():
		if t == "inp":
			var d: Variant = msg.get("d")
			if d is Dictionary:
				player2.apply_remote_input(d as Dictionary)
		elif t == "jump":
			player2.queue_remote_jump()
		elif t == "rel":
			player2.trigger_remote_release(
				str(msg.get("k", "normal")),
				str(msg.get("d", "neutral")),
				float(msg.get("yaw", player2.yaw)),
				float(msg.get("pitch", player2.pitch)),
				float(msg.get("held", 0.0)),
			)
		return
	if _is_lan_client():
		if t == "snap":
			_apply_lan_snapshot(msg)
		elif t == "blocks":
			var list: Variant = msg.get("list")
			if list is Array:
				projectiles.sync_blocks(list as Array, player2.b, player.b)
		elif t == "ev":
			_apply_lan_event(msg)


func _send_lan_snapshot() -> void:
	if not _is_lan_host() or not lan.connected:
		return
	lan.send_fast({
		"t": "snap",
		"p1": LanScript.pack_body_fast(player.b),
		"y1": player.yaw, "p1p": player.pitch,
		"sw1": [player.swing.phase, player.swing.kind, player.swing.dir, float(player.swing.t)],
		"am1": [player.aim.active, player.aim.kind, player.aim.dir],
		"p2": LanScript.pack_body_fast(player2.b),
		"st": state,
		"tm": float(stats.get("time", 0.0)),
	})
	# Replicate Cube Guy blocks whenever count or HP changes
	var bsig := ""
	for blk: Dictionary in projectiles.blocks:
		var bp: Vector3 = blk.pos
		bsig += "%.1f,%.1f,%.1f:%.0f|" % [bp.x, bp.y, bp.z, float(blk.hp)]
	if bsig != _lan_last_blocks_sig:
		_lan_last_blocks_sig = bsig
		lan.send_reliable({"t": "blocks", "list": projectiles.export_blocks(player.b)})


func _apply_lan_snapshot(msg: Dictionary) -> void:
	var p1_d: Variant = msg.get("p1")
	var p2_d: Variant = msg.get("p2")
	if p2_d is Array:
		var old_p: Vector3 = player.b.pos
		LanScript.unpack_body_fast(player.b, p2_d as Array)
		if old_p.distance_to(player.b.pos) > 4.0:
			player._prev_pos = player.b.pos
		else:
			player._prev_pos = old_p
	if p1_d is Array:
		var old_h: Vector3 = player2.b.pos
		LanScript.unpack_body_fast(player2.b, p1_d as Array)
		if old_h.distance_to(player2.b.pos) > 4.0:
			player2._prev_pos = player2.b.pos
		else:
			player2._prev_pos = old_h
		player2.yaw = float(msg.get("y1", player2.yaw))
		player2.pitch = float(msg.get("p1p", player2.pitch))
		var sw1: Variant = msg.get("sw1")
		if sw1 is Array and (sw1 as Array).size() >= 4:
			var sa: Array = sw1 as Array
			player2.swing.phase = str(sa[0])
			player2.swing.kind = str(sa[1])
			player2.swing.dir = str(sa[2])
			player2.swing.t = float(sa[3])
		var am1: Variant = msg.get("am1")
		if am1 is Array and (am1 as Array).size() >= 3:
			var aa: Array = am1 as Array
			player2.aim.active = bool(aa[0])
			player2.aim.kind = str(aa[1])
			player2.aim.dir = str(aa[2])
	stats["time"] = float(msg.get("tm", stats.get("time", 0.0)))
	var remote_st := str(msg.get("st", state))
	if remote_st == "fight" and state == "countdown":
		_set_state("fight")
	elif remote_st == "countdown" and state != "countdown":
		_set_state("countdown")


func _apply_lan_event(msg: Dictionary) -> void:
	var ev := str(msg.get("ev", ""))
	var who := int(msg.get("who", 1))
	# On Client: who == 1 is Host (player2), who == 2 is Client local (player)
	var actor: Node = player2 if who == 1 else player
	var target: Node = player if who == 1 else player2
	match ev:
		"cast":
			var f := str(msg.get("f", actor.fighter))
			var k := str(msg.get("k", "normal"))
			var d := str(msg.get("d", "neutral"))
			var cyaw := float(msg.get("yaw", actor.yaw))
			var cpitch := float(msg.get("pitch", actor.pitch))
			actor.b.charge = float(msg.get("ch", actor.b.charge))
			projectiles.cast(actor.b, cyaw, cpitch, target.b, f, k, d)
			sfx.cast(Combat.move_name(k, d, f))
		"swing_fx":
			var k := str(msg.get("k", "normal"))
			var d := str(msg.get("d", "neutral"))
			actor.yaw = float(msg.get("yaw", actor.yaw))
			actor.pitch = float(msg.get("pitch", actor.pitch))
			_spawn_swing_arc(actor, k, d)
			sfx.swing(Combat.is_special(k))
		"hit":
			var vic_id := int(msg.get("vic", 2))
			var kb := float(msg.get("kb", 8.0))
			var sp := bool(msg.get("sp", false))
			var dmg := float(msg.get("dmg", 0.0))
			var mv := str(msg.get("mv", "HIT"))
			var vpos: Vector3 = msg.get("pos", Vector3.ZERO)
			var vvel: Vector3 = msg.get("vel", Vector3.ZERO)
			var on_me := vic_id == 2
			if vfx:
				vfx.hit_burst(vpos + Vector3(0, 1.05, 0), vvel, kb, sp, 0.0 if on_me else dmg)
			if on_me:
				_combo = 0
				_combo_t = 0.0
				hud.hurt_flash(sp)
			else:
				avatars[1].flash(sp)
				_register_combo(true, mv, dmg, kb)
			_impact(kb, sp, on_me)
		"jump":
			var air := bool(msg.get("air", false))
			var jpos: Vector3 = msg.get("pos", actor.b.pos)
			sfx.jump(air)
			if vfx:
				vfx.jump_ring(jpos, air)
		"land":
			var strn := float(msg.get("str", 10.0))
			var lpos: Vector3 = msg.get("pos", actor.b.pos)
			sfx.land(strn > 14.0)
			if vfx:
				vfx.land_dust(lpos, clampf(strn / 14.0, 0.55, 1.8))
		"ko":
			var kpos: Vector3 = msg.get("pos", Vector3.ZERO)
			sfx.ko()
			player.shake(0.55 if who == 2 else 0.4)
			if vfx:
				vfx.ko_explosion(kpos)
			if who == 2:
				_combo = 0
				_combo_t = 0.0
				hud.flash("RING OUT")
			else:
				hud.flash("KO!")
		"grab":
			var gpos: Vector3 = msg.get("pos", Vector3.ZERO)
			sfx.grab()
			if vfx:
				vfx.grab_pulse(gpos + Vector3(0, 1.0, 0))
			if who == 1:
				avatars[1].flash(true)
			else:
				player.shake(0.08)
		"throw":
			sfx.throw_sfx()
		"slot":
			var buff := str(msg.get("buff", "speed"))
			var spos: Vector3 = msg.get("pos", actor.b.pos)
			var syaw := float(msg.get("yaw", actor.yaw))
			sfx.slot_spin(buff == "jackpot")
			if vfx:
				vfx.slot_burst(spos + Combat.fwd_of(syaw) * 1.6 + Vector3(0, 0.15, 0), buff)
			if buff == "jackpot" and who == 2:
				hud.flash("777 JACKPOT!")
		"rr":
			var is_live := bool(msg.get("live", false))
			if is_live:
				sfx.rr_bang()
				if who == 2:
					player.shake(0.28)
			else:
				sfx.rr_click()
		"barrier":
			var broken := bool(msg.get("broken", false))
			var bpos: Vector3 = msg.get("pos", actor.b.pos)
			if broken:
				sfx.barrier_break()
				if vfx:
					vfx.barrier_break(bpos + Vector3(0, 1.05, 0))
			else:
				sfx.barrier_hit()
				if vfx:
					vfx.barrier_hit(bpos + Vector3(0, 1.05, 0))
		"hunch":
			var hpos: Vector3 = msg.get("pos", actor.b.pos)
			sfx.hunch_ping()
			if vfx:
				vfx.hunch_flash(hpos + Vector3(0, 1.0, 0))
		"banner":
			var txt := str(msg.get("txt", ""))
			var bp := int(msg.get("beep", 0))
			if not txt.is_empty():
				hud.flash(txt)
			if bp == 1:
				sfx.beep(false)
			elif bp == 2:
				_set_state("fight")
				sfx.beep(true)
				sfx.set_music(true)
		"end":
			var w := int(msg.get("winner", 1))
			var s1: Variant = msg.get("s1")
			var s2: Variant = msg.get("s2")
			if s1 is Dictionary:
				stats = (s1 as Dictionary).duplicate()
			if s2 is Dictionary:
				stats2 = (s2 as Dictionary).duplicate()
			# On Client (P2): you won iff winner == 2
			end_match(w == 2)


# ---------- match flow ----------

func _set_state(s: String) -> void:
	state = s
	player.fighting = s == "fight"
	if player2:
		player2.fighting = s == "fight"


func start_match() -> void:
	if mode == "bot" and bot_pick == "random":
		bot.set_fighter(Fighters.ORDER[randi() % Fighters.ORDER.size()])
	_reset_fighters()
	stats = {"hits": 0, "dealt": 0.0, "kos": 0, "max_kb": 0.0, "time": 0.0}
	stats2 = {"hits": 0, "dealt": 0.0, "kos": 0, "max_kb": 0.0, "time": 0.0}
	countdown_t = 3.0
	last_beep = 4
	hit_stop = 0.0
	_combo = 0
	_combo_t = 0.0
	_combo2 = 0
	_combo2_t = 0.0
	_last_block_count = 0
	_lan_last_blocks_sig = ""
	_prev_bot_barrier = bot.b.barrier if bot.b.armored else 0.0
	projectiles.clear()
	if vfx:
		vfx.clear()
	bot.aware = player.fighter != "hammer"     # the bot reads spells only when there are spells to read
	_set_state("countdown")


func _reset_body(p: Node, at: Vector3, face: float) -> void:
	var b: Body = p.b
	b.stocks = 3
	b.pos = at
	b.vel = Vector3()
	b.damage = 0.0
	b.hitstun = 0.0
	b.invuln = 0.0
	b.air_jumps = 0
	b.grounded = true
	b.held_t = 0.0
	b.used_up = false
	b.used_side = false
	b.clear_status()
	p.yaw = face
	p.pitch = 0.0
	p.swing.phase = "idle"
	p.aim.active = false
	p._prev_pos = b.pos


func _reset_fighters() -> void:
	if _is_lan_client():
		_reset_body(player, Vector3(0, 0, -6), PI)
		_reset_body(player2, Vector3(0, 0, 6), 0.0)
		return
	_reset_body(player, Vector3(0, 0, 6), 0.0)
	if _is_pvp():
		_reset_body(player2, Vector3(0, 0, -6), PI)
		return
	var d: Body = bot.b
	d.stocks = 3
	d.pos = Vector3(0, 0, -6)
	d.vel = Vector3()
	d.damage = 0.0
	d.hitstun = 0.0
	d.air_jumps = 0
	d.held_t = 0.0
	d.grounded = true
	d.used_up = false
	d.used_side = false
	d.clear_status()
	bot.yaw = PI
	bot.atk.phase = "idle"
	bot.cooldown = 1.0
	bot._prev_pos = d.pos
	bot.update_label()


func end_match(player_won: bool) -> void:
	won = player_won
	if _is_lan_client():
		winner = 2 if player_won else 1
	else:
		winner = 1 if player_won else 2
	_set_state("over")
	sfx.set_music(false)
	sfx.end(won if (mode == "bot" or mode == "lan") else true)
	if mode == "versus":
		flash("PLAYER %d WINS!" % winner)
	else:
		flash("YOU WIN!" if won else "DEFEATED")
	if _is_lan_host() and lan.connected:
		_lan_send_ev({"ev": "end", "winner": winner, "s1": stats, "s2": stats2})
		lan.update_beacon(player.fighter, World.THEMES[theme_idx], false)
	_fill_results()
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		if state == "over":
			pause())


func _update_match(dt: float) -> void:
	if _is_lan_client():
		return                                  # Host drives countdown & match clock
	if state == "countdown":
		countdown_t -= dt
		var n := ceili(countdown_t)
		if n != last_beep and n > 0:
			last_beep = n
			flash(str(n))
			sfx.beep(false)
			if _is_lan_host():
				_lan_send_ev({"ev": "banner", "txt": str(n), "beep": 1})
		if countdown_t <= 0.0:
			_set_state("fight")
			flash("FIGHT!")
			sfx.beep(true)
			sfx.set_music(true)
			if _is_lan_host():
				_lan_send_ev({"ev": "banner", "txt": "FIGHT!", "beep": 2})
	elif state == "fight":
		stats.time += dt


# ---- results of hits and KOs ----

func _on_ring_out() -> void:                       # P1 lost a stock
	if _is_lan_client():
		return
	sfx.ko()
	player.shake(0.55)
	if vfx:
		vfx.ko_explosion(player.last_ko_pos)
	_combo = 0
	_combo_t = 0.0
	if mode == "lan":
		stats2.kos += 1
		_lan_send_ev({"ev": "ko", "who": 1, "pos": player.last_ko_pos})
		if player.b.stocks <= 0:
			end_match(false)
		else:
			hud.flash("RING OUT")
		return
	if mode == "versus":
		stats2.kos += 1
		if player.b.stocks <= 0:
			end_match(false)
		else:
			hud.flash("RING OUT")
			hud2.flash("KO!")
		return
	if player.b.stocks <= 0:
		end_match(false)
	else:
		flash("RING OUT")


func _on_ring_out_p2() -> void:                    # P2 lost a stock
	if _is_lan_client():
		return
	sfx.ko()
	player2.shake(0.55)
	if vfx:
		vfx.ko_explosion(player2.last_ko_pos)
	_combo2 = 0
	_combo2_t = 0.0
	stats.kos += 1
	if mode == "lan":
		player.shake(0.4)
		_lan_send_ev({"ev": "ko", "who": 2, "pos": player2.last_ko_pos})
		if player2.b.stocks <= 0:
			end_match(true)
		else:
			hud.flash("KO!")
		return
	if player2.b.stocks <= 0:
		end_match(true)
	else:
		hud2.flash("RING OUT")
		hud.flash("KO!")


func _on_bot_ko() -> void:
	stats.kos += 1
	sfx.ko()
	player.shake(0.4)
	if vfx:
		vfx.ko_explosion(_bot_last_pos)
	if bot.b.stocks <= 0:
		end_match(true)
	else:
		flash("KO!")


func _spawn_swing_arc(p: Node, kind: String, dir_name: String) -> void:
	if not vfx:
		return
	var basis := Basis.from_euler(Vector3(p.pitch, p.yaw, 0.0))
	var fwd := basis * Vector3(0, 0, -1)
	var right := basis * Vector3(1, 0, 0)
	var up := basis * Vector3(0, 1, 0)
	var eye: Vector3 = p.b.pos + Vector3(0, Tune.EYE - 0.12, 0)
	vfx.swing_arc(eye, fwd, right, up, dir_name, Combat.is_special(kind), p.fighter == "wizard", p.fighter)


func _register_combo(p1_attacked: bool, move_name: String, dmg: float, kb: float) -> void:
	if p1_attacked:
		_combo = _combo + 1 if _combo_t > 0.0 else 1
		_combo_t = 2.6
		hud.register_hit(_combo, move_name, dmg, kb)
		if _combo >= 2:
			sfx.combo_ping(_combo)
	else:
		_combo2 = _combo2 + 1 if _combo2_t > 0.0 else 1
		_combo2_t = 2.6
		if hud2:
			hud2.register_hit(_combo2, move_name, dmg, kb)
		if _combo2 >= 2 and hud2:
			sfx.combo_ping(_combo2)


func _on_player_hit(kb: float, special: bool, move_name: String) -> void:   # P1's melee landed
	if _is_lan_client():
		return
	var dmg: float = Combat.move(player.fighter, player.swing.kind, player.swing.dir).dmg
	stats.hits += 1
	stats.max_kb = maxf(stats.max_kb, kb)
	stats.dealt += dmg
	if mode == "lan":
		if vfx:
			vfx.hit_burst(player2.b.pos + Vector3(0, 1.05, 0), player2.b.vel, kb, special, dmg)
		_register_combo(true, move_name, dmg, kb)
		avatars[1].flash(special)
		_impact(kb, special, false)
		_lan_send_ev({"ev": "hit", "vic": 2, "kb": kb, "sp": special, "dmg": dmg, "mv": move_name, "pos": player2.b.pos, "vel": player2.b.vel})
		return
	if mode == "versus":
		if vfx:
			vfx.hit_burst(player2.b.pos + Vector3(0, 1.05, 0), player2.b.vel, kb, special, dmg)
		_register_combo(true, move_name, dmg, kb)
		_versus_hit(player2, player, kb, special)
		return
	bot.flash(special)
	bot.update_label()
	if vfx:
		vfx.hit_burst(bot.b.pos + Vector3(0, 1.05, 0), bot.b.vel, kb, special, dmg)
	_register_combo(true, move_name, dmg, kb)
	_impact(kb, special, false)


func _on_p2_hit(kb: float, special: bool, move_name: String) -> void:       # P2's melee landed
	if _is_lan_client():
		return
	var dmg: float = Combat.move(player2.fighter, player2.swing.kind, player2.swing.dir).dmg
	stats2.hits += 1
	stats2.max_kb = maxf(stats2.max_kb, kb)
	stats2.dealt += dmg
	if mode == "lan":
		_combo = 0
		_combo_t = 0.0
		hud.hurt_flash(special)
		if vfx:
			vfx.hit_burst(player.b.pos + Vector3(0, 1.0, 0), player.b.vel, kb, special, 0.0)
		_impact(kb, special, true)
		_lan_send_ev({"ev": "hit", "vic": 1, "kb": kb, "sp": special, "dmg": dmg, "mv": move_name, "pos": player.b.pos, "vel": player.b.vel})
		return
	if vfx:
		vfx.hit_burst(player.b.pos + Vector3(0, 1.05, 0), player.b.vel, kb, special, dmg)
	_register_combo(false, move_name, dmg, kb)
	_versus_hit(player, player2, kb, special)


## A spell connected (bot mode).
func _on_spell_hit(kb: float, special: bool, dmg: float, move_name: String) -> void:
	if _is_pvp():
		return                                     # versus & LAN use _on_spell_struck (knows who got hit)
	if bot.fighter != "hammer":
		return
	_spell_on_bot(kb, special, dmg, move_name)


func _spell_on_bot(kb: float, special: bool, dmg: float, move_name := "SPELL") -> void:
	bot.flash(special)
	bot.update_label()
	stats.hits += 1
	stats.max_kb = maxf(stats.max_kb, kb)
	stats.dealt += dmg
	if vfx:
		vfx.hit_burst(bot.b.pos + Vector3(0, 1.05, 0), bot.b.vel, kb, special, dmg)
	_register_combo(true, move_name, dmg, kb)
	_impact(kb, special, false)


func _on_spell_struck(target: Body, kb: float, special: bool, dmg: float) -> void:
	if _is_lan_client():
		return
	if not _is_pvp():
		if bot.fighter != "hammer":
			if target == bot.b:
				_spell_on_bot(kb, special, dmg)
			else:
				_on_bot_hit(kb, special)
		return
	var victim: Node = player if target == player.b else player2
	var attacker: Node = player2 if victim == player else player
	var st: Dictionary = stats if attacker == player else stats2
	st.hits += 1
	st.max_kb = maxf(st.max_kb, kb)
	st.dealt += dmg
	if mode == "lan":
		var on_me := victim == player
		if vfx:
			vfx.hit_burst(target.pos + Vector3(0, 1.05, 0), target.vel, kb, special, 0.0 if on_me else dmg)
		if on_me:
			_combo = 0
			_combo_t = 0.0
			hud.hurt_flash(special)
		else:
			avatars[1].flash(special)
			_register_combo(true, "SPELL", dmg, kb)
		_impact(kb, special, on_me)
		_lan_send_ev({"ev": "hit", "vic": 1 if victim == player else 2, "kb": kb, "sp": special, "dmg": dmg, "mv": "SPELL", "pos": target.pos, "vel": target.vel})
		return
	if vfx:
		vfx.hit_burst(target.pos + Vector3(0, 1.05, 0), target.vel, kb, special, dmg)
	_register_combo(attacker == player, "SPELL", dmg, kb)
	_versus_hit(victim, attacker, kb, special)


func _on_grabbed(target: Body) -> void:
	if _is_lan_client():
		return
	sfx.grab()
	if vfx:
		vfx.grab_pulse(target.pos + Vector3(0, 1.0, 0))
	if mode == "lan":
		var who := 1 if target == player.b else 2
		if who == 2:
			avatars[1].flash(true)
			player.shake(0.06)
		else:
			player.shake(0.08)
		_lan_send_ev({"ev": "grab", "who": who, "pos": target.pos})
		return
	if mode == "versus":
		var victim: Node = player if target == player.b else player2
		avatars[0 if victim == player else 1].flash(true)
		return
	bot.flash(true)
	player.shake(0.06)


func _on_bot_hit(kb: float, special: bool) -> void:
	_combo = 0
	_combo_t = 0.0
	hud.hurt_flash(special)
	if vfx:
		vfx.hit_burst(player.b.pos + Vector3(0, 1.0, 0), player.b.vel, kb, special, 0.0)
	_impact(kb, special, true)


## Split screen hit: the victim's half flashes red and shakes hard; the attacker's shakes a little.
func _versus_hit(victim: Node, attacker: Node, kb: float, special: bool) -> void:
	(hud if victim == player else hud2).hurt_flash(special)
	avatars[0 if victim == player else 1].flash(special)
	hit_stop = minf(0.14, 0.035 + kb * 0.004)
	victim.shake(0.06 + kb * 0.012)
	attacker.shake(0.03 + kb * 0.007)
	sfx.hit(kb, special, true)


# ---------- the tick ----------

func _physics_process(dt: float) -> void:
	if _shot_path != "":
		_screenshot_tick(dt)
		return
	if mode == "lan":
		_physics_lan(dt)
		return
	if live:
		_update_match(dt)
	var versus := mode == "versus"
	if hit_stop > 0.0:                          # frozen beat: render, don't simulate
		hit_stop -= dt
		player._prev_pos = player.b.pos
		if versus:
			player2._prev_pos = player2.b.pos
		else:
			bot._prev_pos = bot.b.pos
	elif live and state == "fight":
		if not versus:
			_bot_last_pos = bot.b.pos
		player.physics_tick(dt)
		if versus:
			player2.physics_tick(dt)
		else:
			bot.tick(dt)
		player.update_swing(dt)
		if versus:
			player2.update_swing(dt)
		projectiles.tick(dt)
	else:
		player.paused_tick(dt)
		if versus:
			player2.paused_tick(dt)
		else:
			bot._prev_pos = bot.b.pos


func _physics_lan(dt: float) -> void:
	if _is_lan_host():
		# Host runs the match even if local pause menu is open so Client never freezes
		var running := state == "countdown" or state == "fight"
		if running:
			_update_match(dt)
		if hit_stop > 0.0:
			hit_stop -= dt
			player._prev_pos = player.b.pos
			player2._prev_pos = player2.b.pos
		elif state == "fight":
			player.physics_tick(dt)
			player2.physics_tick(dt)
			player.update_swing(dt)
			player2.update_swing(dt)
			projectiles.tick(dt)
		else:
			player.paused_tick(dt)
			player2.paused_tick(dt)
		if lan.connected and (state == "countdown" or state == "fight"):
			_lan_snap_acc += dt
			if _lan_snap_acc >= LAN_SEND_INTERVAL:
				_lan_snap_acc = 0.0
				_send_lan_snapshot()
	elif _is_lan_client():
		if hit_stop > 0.0:
			hit_stop -= dt
		if state == "fight":
			player.net_client_tick(dt)
			projectiles.tick(dt)
		else:
			player.paused_tick(dt)
		if lan.connected and (state == "countdown" or state == "fight"):
			_lan_inp_acc += dt
			if _lan_inp_acc >= LAN_SEND_INTERVAL:
				_lan_inp_acc = 0.0
				if live:
					lan.send_fast({"t": "inp", "d": player.sample_local_input()})
				else:
					lan.send_fast({"t": "inp", "d": {"yaw": player.yaw, "pitch": player.pitch}})
	else:
		player.paused_tick(dt)
		if player2:
			player2.paused_tick(dt)


## Juice for every hit: the world freezes a beat (longer for harder hits) and the camera shakes.
func _impact(kb: float, special: bool, on_you: bool) -> void:
	hit_stop = minf(0.14, 0.035 + kb * 0.004)
	player.shake((0.06 if on_you else 0.03) + kb * (0.012 if on_you else 0.007))
	sfx.hit(kb, special, on_you)


## Smoke & plasma trails behind launched fighters + floating Wizard motes + Cube Guy burrow plumes & block SFX.
func _update_trails(dt: float) -> void:
	var bcount: int = projectiles.blocks.size() if projectiles else 0
	if bcount > _last_block_count:
		sfx.block_place()
	elif bcount < _last_block_count and state == "fight":
		sfx.block_break()
	_last_block_count = bcount
	if mode == "bot" and bot and bot.b.armored:
		if _prev_bot_barrier > 0.0 and bot.b.barrier < _prev_bot_barrier - 0.1:
			if bot.b.barrier <= 0.01:
				sfx.barrier_break()
				if vfx:
					vfx.barrier_break(bot.b.pos + Vector3(0, 1.05, 0))
			else:
				sfx.barrier_hit()
				if vfx:
					vfx.barrier_hit(bot.b.pos + Vector3(0, 1.05, 0))
		_prev_bot_barrier = bot.b.barrier
	else:
		_prev_bot_barrier = 0.0
	if not vfx:
		return
	var bodies: Array = [player.b, player2.b] if _is_pvp() else [player.b, bot.b]
	vfx.trail_tick(dt, bodies)
	if player.fighter == "wizard" and player.b.floating:
		vfx.float_tick(player.b.pos, dt)
	if _is_pvp() and player2 and player2.fighter == "wizard" and player2.b.floating:
		vfx.float_tick(player2.b.pos, dt)
	_burrow_clock -= dt
	if _burrow_clock <= 0.0:
		for tb: Body in bodies:
			if tb.burrow_t > 0.0 and not tb.burrow_air:
				vfx.burrow_plume(tb.pos)
				_burrow_clock = 0.055


# ---------- overlay: interactive menu, character select, LAN lobby, pause & results ----------

func _build_overlay() -> void:
	menu_ui = MenuUiScript.new()
	add_child(menu_ui)
	menu_ui.build()

	# Wire backwards-compatible references read by existing tests & HUD
	overlay = menu_ui.overlay
	title_label = menu_ui.title_label
	results_box = menu_ui.results_box
	results_grid = menu_ui.results_grid
	prompt_label = menu_ui.prompt_label
	mode_label = menu_ui.mode_label
	fighter_label = menu_ui.fighter_label
	fighter_blurb = menu_ui.fighter_blurb
	keys_label = menu_ui.keys_label
	debug_label = menu_ui.debug_label

	menu_ui.mode_selected.connect(func(m: String) -> void:
		if set_mode(m):
			sfx.ui_confirm()
		else:
			sfx.ui_move())
	menu_ui.fighter_selected.connect(func(f: String, slot: int) -> void:
		set_fighter_choice(f, slot))
	menu_ui.bot_fighter_cycled.connect(func(step: int) -> void:
		pick_bot_fighter(step))
	menu_ui.theme_cycled.connect(func(step: int) -> void:
		cycle_theme(step))
	menu_ui.play_pressed.connect(func() -> void:
		if mode == "lan":
			return
		sfx.ui_confirm()
		start_match()
		resume())
	menu_ui.resume_pressed.connect(func() -> void:
		sfx.ui_confirm()
		resume())
	menu_ui.back_to_menu_pressed.connect(func() -> void:
		return_to_menu())
	menu_ui.mute_toggled.connect(func() -> void:
		sfx.toggle_mute())
	menu_ui.lan_host_pressed.connect(func(bind_port: int) -> void:
		lan_host(bind_port))
	menu_ui.lan_join_pressed.connect(func(ip: String, connect_port: int) -> void:
		lan_join(ip, connect_port))
	menu_ui.lan_cancel_pressed.connect(func() -> void:
		lan_cancel())
	menu_ui.lan_ready_toggled.connect(func() -> void:
		lan_toggle_ready())
	menu_ui.lan_start_pressed.connect(func() -> void:
		lan_start_match())


func _fill_results() -> void:
	var t: float = float(stats.get("time", 0.0))
	var rows: Array
	if mode == "versus":
		rows = [
			["Match time", "%d:%02d" % [int(t / 60.0), int(fmod(t, 60.0))], INK],
			["P1 (%s): stocks left" % Fighters.INFO[player.fighter].name, str(player.b.stocks), GOLD],
			["P1 hits landed · damage dealt", "%d · %d%%" % [stats.hits, roundi(stats.dealt)], INK],
			["P2 (%s): stocks left" % Fighters.INFO[player2.fighter].name, str(player2.b.stocks), GOLD],
			["P2 hits landed · damage dealt", "%d · %d%%" % [stats2.hits, roundi(stats2.dealt)], INK],
		]
	elif mode == "lan":
		var h_node: Node = player2 if _is_lan_client() else player
		var c_node: Node = player if _is_lan_client() else player2
		var h_name: String = Fighters.INFO[h_node.fighter].name
		var c_name: String = Fighters.INFO[c_node.fighter].name
		rows = [
			["Match time", "%d:%02d" % [int(t / 60.0), int(fmod(t, 60.0))], INK],
			["HOST (%s): stocks left" % h_name, str(h_node.b.stocks), GOLD],
			["HOST hits · damage dealt", "%d · %d%%" % [int(stats.get("hits", 0)), roundi(float(stats.get("dealt", 0.0)))], INK],
			["CLIENT (%s): stocks left" % c_name, str(c_node.b.stocks), GOLD],
			["CLIENT hits · damage dealt", "%d · %d%%" % [int(stats2.get("hits", 0)), roundi(float(stats2.get("dealt", 0.0)))], INK],
		]
	else:
		rows = [
			["Match time", "%d:%02d" % [int(t / 60.0), int(fmod(t, 60.0))], INK],
			["Hits landed", str(stats.hits), INK],
			["Damage dealt", "%d%%" % roundi(stats.dealt), Color("#ff9a3c")],
			["Bot KOs", "%d / 3" % stats.kos, GOLD],
			["Hardest launch", "%.1f m/s" % stats.max_kb, Color("#9fdcff")],
			["Your stocks left", str(player.b.stocks), GOLD if player.b.stocks > 0 else Color("#ff6b6b")],
		]
	menu_ui.fill_results(rows)


## Which overlay screen to show: title, LAN lobby, paused, or results.
func _update_overlay() -> void:
	var vis := not live and (_shot_path == "" or _shot_scene in ["menu", "menu_lan", "menu_lan_host", "pause", "results"])
	var p2_f: String = player2.fighter if player2 else "hammer"
	var l_status: String = _lan_status_override if not _lan_status_override.is_empty() else (lan.status_text if lan else "")
	menu_ui.refresh({
		"visible": vis,
		"state": state,
		"mode": mode,
		"p1_fighter": player.fighter,
		"p2_fighter": p2_f,
		"bot_pick": bot_pick,
		"theme_name": World.THEME_NAMES[World.THEMES[theme_idx]],
		"pad_ok": Controls.first_pad() >= 0,
		"won": won,
		"winner": winner,
		"muted": sfx.muted,
		"lan_role": lan.role if lan else "none",
		"lan_connected": lan.connected if lan else false,
		"lan_status": l_status,
		"lan_local_ips": _lan_local_ips,
		"lan_games": lan.get_discovered_games() if lan else [],
		"lan_host_fighter": _lan_host_fighter if mode == "lan" else player.fighter,
		"lan_client_fighter": _lan_client_fighter if mode == "lan" else p2_f,
		"lan_client_ready": _lan_client_ready,
	})


func flash(text: String) -> void:
	hud.flash(text)
	if mode == "versus" and hud2:
		hud2.flash(text)


# ---------- input ----------

## Select a specific fighter directly (from MenuUi character cards).
func set_fighter_choice(fighter: String, slot := 1) -> void:
	if fighter not in Fighters.ORDER:
		return
	if slot == 2 and mode == "versus" and player2:
		player2.set_fighter(fighter)
		sfx.ui_move()
		return
	player.set_fighter(fighter)
	if mode == "lan":
		if _is_lan_client():
			_lan_client_fighter = fighter
		else:
			_lan_host_fighter = fighter
			if lan.role == "host":
				lan.update_beacon(fighter, World.THEMES[theme_idx], false)
		_send_lan_lobby()
	sfx.ui_move()


## Cycle a player's fighter through the roster (title and results screens only).
func pick_fighter(step: int, who: Node = null) -> void:
	var p: Node = who if who else player
	var i := Fighters.ORDER.find(p.fighter)
	var next_f: String = Fighters.ORDER[(i + step + Fighters.ORDER.size()) % Fighters.ORDER.size()]
	if p == player2:
		set_fighter_choice(next_f, 2)
	else:
		set_fighter_choice(next_f, 1)


func pick_bot_fighter(step: int) -> void:
	var pool: Array[String] = []
	for f: String in Fighters.ORDER:
		pool.append(f)
	pool.append("random")
	var i := pool.find(bot_pick)
	if i < 0:
		i = 0
	bot_pick = pool[(i + step + pool.size()) % pool.size()]
	if bot_pick != "random":
		bot.set_fighter(bot_pick)
	sfx.ui_move()


func cycle_theme(step := 1) -> void:
	if _is_lan_client():
		return                                      # Host chooses the Arena theme in LAN
	theme_idx = (theme_idx + step + World.THEMES.size()) % World.THEMES.size()
	World.apply_theme(self, World.THEMES[theme_idx])
	if _is_lan_host():
		lan.update_beacon(player.fighter, World.THEMES[theme_idx], state == "fight" or state == "countdown")
		_send_lan_lobby()
	sfx.ui_confirm()


func _cycle_mode(step := 1) -> void:
	if mode == "lan" and lan != null and lan.role != "none":
		return
	var modes: Array[String] = ["bot"]
	if Controls.first_pad() >= 0:
		modes.append("versus")
	modes.append("lan")
	var idx := modes.find(mode)
	if idx < 0:
		idx = 0
	var next_m: String = modes[(idx + step + modes.size()) % modes.size()]
	if set_mode(next_m):
		sfx.ui_confirm()
	else:
		sfx.ui_move()


func return_to_menu() -> void:
	if mode == "lan" and lan != null:
		lan.stop()
		_lan_client_ready = false
		_lan_status_override = ""
		player.net_client = false
		projectiles.cosmetic_only = false
		lan.start_discovery()
	projectiles.clear()
	if vfx:
		vfx.clear()
	_reset_fighters()
	_set_state("menu")
	pause()
	sfx.ui_move()


func _unhandled_input(e: InputEvent) -> void:
	if _shot_path != "":
		return
	if menu_ui != null and menu_ui.is_text_focused():
		if e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).physical_keycode == KEY_ESCAPE:
			if menu_ui.ip_edit:
				menu_ui.ip_edit.release_focus()
			if menu_ui.port_edit:
				menu_ui.port_edit.release_focus()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).physical_keycode == KEY_M:
		var now_muted: bool = sfx.toggle_mute()
		if live:
			flash("AUDIO MUTED" if now_muted else "AUDIO ON")
		return
	var on_menu := not live and (state == "menu" or state == "over")
	if on_menu:
		var key := e as InputEventKey
		var pad_btn := e as InputEventJoypadButton
		var pressed := (key != null and key.pressed and not key.echo) or (pad_btn != null and pad_btn.pressed)
		if pressed:
			var kc := key.physical_keycode if key else KEY_NONE
			var bt := pad_btn.button_index if pad_btn else JOY_BUTTON_INVALID
			if kc in [KEY_UP, KEY_W] or bt == JOY_BUTTON_DPAD_UP:
				_cycle_mode(-1)
				return
			if kc in [KEY_DOWN, KEY_S] or bt == JOY_BUTTON_DPAD_DOWN:
				_cycle_mode(1)
				return
			if kc == KEY_T or bt == JOY_BUTTON_Y:
				cycle_theme(1)
				return
			if mode == "bot" and (kc in [KEY_Q, KEY_BRACKETLEFT, KEY_E, KEY_BRACKETRIGHT] or bt in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
				var step := -1 if (kc in [KEY_Q, KEY_BRACKETLEFT] or bt == JOY_BUTTON_LEFT_SHOULDER) else 1
				pick_bot_fighter(step)
				return
			if mode == "versus":
				if kc in [KEY_LEFT, KEY_A] or kc in [KEY_RIGHT, KEY_D]:
					pick_fighter(-1 if kc in [KEY_LEFT, KEY_A] else 1, player)
					return
				if bt in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT] and pad_btn.device == player2.joy:
					pick_fighter(-1 if bt == JOY_BUTTON_DPAD_LEFT else 1, player2)
					return
		if mode == "bot" or mode == "lan":
			if e.is_action_pressed("ui_left") or e.is_action_pressed("move_left"):
				pick_fighter(-1)
				return
			if e.is_action_pressed("ui_right") or e.is_action_pressed("move_right"):
				pick_fighter(1)
				return
	var enter := e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]
	var go: bool = e.is_action_pressed("confirm") or enter
	if not live and go:
		if on_menu and mode == "lan":
			if _is_lan_host() and lan.connected:
				lan_start_match()
			elif _is_lan_client() and lan.connected:
				lan_toggle_ready()
			get_viewport().set_input_as_handled()
			return
		sfx.ui_confirm()
		if state == "menu" or state == "over":
			start_match()
		resume()
		get_viewport().set_input_as_handled()
	elif live and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		sfx.ui_move()
		pause()
	elif not live and (state == "countdown" or state == "fight") and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		sfx.ui_confirm()
		resume()
		get_viewport().set_input_as_handled()


func resume() -> void:
	live = true
	player.live = true
	if mode == "versus":
		player2.live = true
		player2._pad_prev["A"] = true                  # the A that resumed shouldn't also jump
	elif mode == "lan" and player2:
		player2.live = true
	if state == "fight":
		sfx.set_music(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pause() -> void:
	live = false
	player.live = false
	player.aim.active = false
	if player2 and mode != "lan":
		player2.live = false
		player2.aim.active = false
	sfx.set_music(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and live:
		pause()


func _process(dt: float) -> void:
	_update_overlay()
	if _combo_t > 0.0:
		_combo_t = maxf(0.0, _combo_t - dt)
		if _combo_t <= 0.0:
			_combo = 0
	if _combo2_t > 0.0:
		_combo2_t = maxf(0.0, _combo2_t - dt)
		if _combo2_t <= 0.0:
			_combo2 = 0
	var opp_name: String
	if mode == "versus":
		opp_name = "P2 " + Fighters.INFO[player2.fighter].short
	elif mode == "lan":
		opp_name = ("HOST " if _is_lan_client() else "RIVAL ") + Fighters.INFO[player2.fighter].short
	else:
		opp_name = "BOT" if bot.fighter == "hammer" else "BOT " + Fighters.INFO[bot.fighter].short
	var opp: Body = player2.b if _is_pvp() else bot.b
	hud.update(dt, player, projectiles, overlay.visible)
	hud.update_stocks(player.b, opp_name, opp)
	var cam1: Camera3D = player.view_cam if player.view_cam else player.cam
	hud.update_tracker(cam1, opp.pos + Vector3(0, 1.1, 0), opp.damage, live and state == "fight" and opp.stocks > 0)
	if mode == "versus" and hud2:
		hud2.update(dt, player2, projectiles, overlay.visible)
		hud2.update_stocks(player2.b, "P1 " + Fighters.INFO[player.fighter].short, player.b)
		var cam2: Camera3D = player2.view_cam if player2.view_cam else player2.cam
		hud2.update_tracker(cam2, player.b.pos + Vector3(0, 1.1, 0), player.b.damage, live and state == "fight" and player.b.stocks > 0)
	_update_trails(dt)
	debug_label.visible = (mode == "bot" or mode == "lan") and not overlay.visible
	var pb: Body = player.b
	var hs := Vector2(pb.vel.x, pb.vel.z).length()
	var lan_tag := ""
	if mode == "lan" and lan != null and lan.role != "none":
		lan_tag = "  ·  LAN %s" % lan.role.to_upper()
	debug_label.text = "SPD %.1f m/s  ·  ALT %.1f m  ·  %s%s%s" % [hs, pb.pos.y,
		"GROUNDED" if pb.grounded else "AIR (%d JUMP)" % (Tune.MAX_AIR_JUMPS - pb.air_jumps),
		lan_tag, "  ·  MUTED" if sfx.muted else ""]


# ---------- dev screenshots ----------

func _screenshot_tick(dt: float) -> void:
	_shot_ticks += 1
	if _shot_scene.begins_with("cast:"):
		_cast_shot(dt)
		return
	if _shot_scene == "versus":
		_versus_shot(dt)
		return
	if _shot_scene in ["menu", "menu_lan", "menu_lan_host", "pause", "results"]:
		if _shot_ticks == 1:
			if _shot_scene == "menu_lan":
				set_mode("lan")
			elif _shot_scene == "menu_lan_host":
				set_mode("lan")
				lan_host(17799)
			elif _shot_scene == "pause":
				start_match()
				_set_state("fight")
				pause()
			elif _shot_scene == "results":
				start_match()
				stats = {"hits": 23, "dealt": 187.0, "kos": 3, "max_kb": 31.4, "time": 74.0}
				player.b.stocks = 2
				end_match(true)
		if _shot_ticks == 30:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot_path)
			get_tree().quit()
		return
	if _shot_ticks == 1:
		start_match()
		_set_state("fight")
		player.b.pos = Vector3(0, 0, 0)
		if _shot_scene == "hit":
			bot.b.damage = 120.0
	var d: Body = bot.b
	player.yaw = atan2(-(d.pos.x - player.b.pos.x), -(d.pos.z - player.b.pos.z))
	if _shot_ticks == 40:
		if player.fighter == "wizard" and _shot_scene == "fight":
			if "--idle" not in OS.get_cmdline_user_args():
				player.start_aim("normal")
			player._add_aim(-40.0, 0.0)
		else:
			player.start_aim("special")
			player._add_aim(40.0, 0.0)
	if _shot_ticks == 62 and player.fighter == "wizard" and _shot_scene == "fight" and "--idle" not in OS.get_cmdline_user_args():
		player.release_aim()
	if _shot_ticks == 41 and _shot_scene == "hit":
		player.release_aim()
	if hit_stop > 0.0:
		hit_stop -= dt
	else:
		player.physics_tick(dt)
		bot.tick(dt)
		player.update_swing(dt)
		projectiles.tick(dt)
	if _shot_ticks == (100 if _shot_scene == "hit" else 70):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot_path)
		get_tree().quit()


## Split-screen check: P1 (top) and P2 (bottom) face each other mid-fight; P2 winds up a swing.
func _versus_shot(dt: float) -> void:
	if _shot_ticks == 1:
		set_mode("versus", 0)
		var args := OS.get_cmdline_user_args()
		var f2 := args.find("--fighter2")
		if f2 >= 0 and f2 + 1 < args.size():
			player2.set_fighter(args[f2 + 1])
		start_match()
		_set_state("fight")
		player.b.pos = Vector3(0, 0, 3)
		player2.b.pos = Vector3(0.6, 0, -1.5)
		player2.b.damage = 47.0
		player.b.damage = 12.0
	player.yaw = atan2(-(player2.b.pos.x - player.b.pos.x), -(player2.b.pos.z - player.b.pos.z))
	player2.yaw = atan2(-(player.b.pos.x - player2.b.pos.x), -(player.b.pos.z - player2.b.pos.z))
	if _shot_ticks == 30:
		player2.start_aim("normal")
		player2._add_aim(40.0, 0.0)
		player2.release_aim()
	player.physics_tick(dt)
	player2.physics_tick(dt)
	player2.update_swing(dt)
	if _shot_ticks == 44:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot_path)
		get_tree().quit()


## Dev screenshot of a spell: "cast:<normal|special>:<drag x>:<drag y>:<air 0|1>:<bot ahead m>:<bot up m>:<ticks after release>"
func _cast_shot(dt: float) -> void:
	var a := _shot_scene.split(":")
	var release := 40
	if _shot_ticks == 1:
		start_match()
		_set_state("fight")
		player.b.pos = Vector3(0, 0, 4)
		bot.cooldown = 999.0
	if _shot_ticks == 30 and a[4] == "1":
		player.b.pos.y = 2.5
		player.b.vel = Vector3(0, 6, 0)
		player.b.grounded = false
	bot.b.pos = player.b.pos + Vector3(0, float(a[6]), -float(a[5]))
	bot.b.pos.y = maxf(bot.b.pos.y, 0.0)
	bot.yaw = 0.0
	if _shot_ticks == release - 1:
		player.start_aim(a[1])
		player._add_aim(float(a[2]), float(a[3]))
	if _shot_ticks == release:
		player.release_aim()
	if hit_stop > 0.0:
		hit_stop -= dt
	else:
		player.physics_tick(dt)
		player.update_swing(dt)
		projectiles.tick(dt)
	bot._prev_pos = bot.b.pos
	if _shot_ticks == release + int(a[7]):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot_path)
		get_tree().quit()
