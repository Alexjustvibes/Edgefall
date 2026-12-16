extends Node3D
## The match: menu → 3, 2, 1, FIGHT! → fight → results → rematch, the juice (hit-stop, shake, trails,
## sound) and input. Two modes:
##   "bot"    = you vs the sparring bot (keyboard + mouse, or a controller)
##   "versus" = local split screen: P1 on keyboard + mouse (top half), P2 on a controller (bottom half)
## Each physics tick runs in the prototype's order: movement → the bot → swings resolve → spells.

const PlayerScript := preload("res://scripts/player.gd")
const BotScript := preload("res://scripts/bot.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const ProjectilesScript := preload("res://scripts/projectiles.gd")
const HudScript := preload("res://scripts/hud.gd")
const AvatarScript := preload("res://scripts/avatar.gd")
const VfxScript := preload("res://scripts/vfx.gd")

const GOLD := Color("#ffcf4a")
const INK := Color("#e8eefc")
# render layers (bits): the world is layer 1; each player's hands and body get their own layer
const L_P1_HANDS := 1 << 1
const L_P1_BODY := 1 << 2
const L_P2_HANDS := 1 << 3
const L_P2_BODY := 1 << 4
const P2_SPAWN := Vector3(0, 9, -7)
const SPLIT_HAND_RAISE := 0.17     # half-height views see less below the crosshair: lift the hands into view

var mode := "bot"                  # "bot" | "versus"
var player: Node3D                 # P1 (you)
var player2: Node3D                # P2 (split screen only)
var bot: Node3D
var sfx: Node
var projectiles: Node3D
var vfx: Node3D
var avatars: Array = []            # [P1's body, P2's body] (split screen only)

# match state, same shape as the prototype's `M`
var state := "menu"                # menu | countdown | fight | over
var countdown_t := 0.0
var last_beep := 0
var stats := {}                    # P1's stats
var stats2 := {}                   # P2's stats (split screen)
var won := false
var winner := 0                    # split screen: 1 or 2
var live := false                  # playing (not on a menu, results or pause screen)

# juice & combo tracking
var hit_stop := 0.0
var _combo := 0
var _combo_t := 0.0
var _combo2 := 0
var _combo2_t := 0.0
var _bot_last_pos := Vector3.ZERO
var _overlay_card: PanelContainer
var _subtitle_label: Label
var _mode_card: PanelContainer
var _fighter_card: PanelContainer
var _results_card: PanelContainer
var _keys_card: PanelContainer
var _last_card_accent := Color.TRANSPARENT
var _matchup_bar: Label
var bot_pick := "hammer"           # "hammer" | "wizard" | "bender" | "spiderguy" | "captain" | "cube" | "random"
var theme_idx := 0                 # index into World.THEMES
var _burrow_clock := 0.0
var _last_block_count := 0
var _prev_bot_barrier := 0.0

# HUD
var hud: Node                      # P1's HUD (main screen in bot mode, top half in split screen)
var hud2: Node                     # P2's HUD (bottom half)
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

# dev check: `-- --screenshot <file.png>`
var _shot_path := ""
var _shot_scene := "fight"      # fight | menu | results | hit | versus | cast:…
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
	projectiles.hit.connect(_on_spell_hit)
	projectiles.struck.connect(_on_spell_struck)
	projectiles.grabbed.connect(_on_grabbed)
	bot.hit_player.connect(_on_bot_hit)
	player.swung.connect(func(special: bool) -> void: sfx.swing(special))
	player.jumped.connect(func(air: bool) -> void:
		sfx.jump(air)
		vfx.jump_ring(player.b.pos, air))
	player.landed.connect(func(strength: float) -> void:
		sfx.land(strength > 14.0)
		vfx.land_dust(player.b.pos, clampf(strength / 14.0, 0.55, 1.8)))
	player.spell_cast.connect(func(spell_name: String) -> void: sfx.cast(spell_name))
	player.thrown_grab.connect(func() -> void: sfx.throw_sfx())
	player.swing_active.connect(func(kind: String, dir_name: String) -> void: _spawn_swing_arc(player, kind, dir_name))
	player.hunch_triggered.connect(func() -> void:
		sfx.hunch_ping()
		if vfx:
			vfx.hunch_flash(player.b.pos + Vector3(0, 1.0, 0)))
	player.barrier_changed.connect(func(broken: bool) -> void:
		if broken:
			sfx.barrier_break()
			if vfx:
				vfx.barrier_break(player.b.pos + Vector3(0, 1.05, 0))
		else:
			sfx.barrier_hit()
			if vfx:
				vfx.barrier_hit(player.b.pos + Vector3(0, 1.05, 0)))
	player.slot_rolled.connect(func(buff: String) -> void:
		sfx.slot_spin(buff == "jackpot")
		if vfx:
			vfx.slot_burst(player.b.pos + Combat.fwd_of(player.yaw) * 1.6 + Vector3(0, 0.15, 0), buff)
		if buff == "jackpot":
			hud.flash("777 JACKPOT!"))
	player.roulette_fired.connect(func(is_live: bool) -> void:
		if is_live:
			sfx.rr_bang()
			player.shake(0.28)
		else:
			sfx.rr_click())

	var args := OS.get_cmdline_user_args()
	var fi := args.find("--fighter")
	if fi >= 0 and fi + 1 < args.size():
		player.set_fighter(args[fi + 1])
	var bf := args.find("--bot-fighter")              # dev: the bot plays "wizard", "bender", "spiderguy", "captain" or "cube"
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
	var i := args.find("--screenshot")
	if i >= 0 and i + 1 < args.size():
		_shot_path = args[i + 1]
		if i + 2 < args.size():
			_shot_scene = args[i + 2]


# ---------- modes ----------

## Switch between "bot" and "versus" (split screen). Only from the title or results screen.
func set_mode(m: String, pad := -2) -> bool:
	if m == "versus":
		var joy := Controls.first_pad() if pad == -2 else pad
		if joy < 0:
			return false                            # no controller for player 2
		_ensure_player2()
		player2.joy = joy
	mode = m
	var versus := m == "versus"
	player.device = "kbm" if versus else "any"
	player.hand_layers = L_P1_HANDS if versus else 1
	player.hand_raise = SPLIT_HAND_RAISE if versus else 0.0
	player.set_fighter(player.fighter)              # rebuild the hands on the right layer
	player.opponent = player2.b if versus else bot.b
	player.rival = player2 if versus else bot
	bot.visible = not versus
	bot.set_process(not versus)
	if player2:
		player2.visible = versus
		player2.set_process(versus)
		player2.set_process_unhandled_input(versus)
		player2.opponent = player.b
		player2.rival = player
	_build_split(versus)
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
		vfx.jump_ring(player2.b.pos, air))
	player2.landed.connect(func(strength: float) -> void:
		sfx.land(strength > 14.0)
		vfx.land_dust(player2.b.pos, clampf(strength / 14.0, 0.55, 1.8)))
	player2.spell_cast.connect(func(spell_name: String) -> void: sfx.cast(spell_name))
	player2.thrown_grab.connect(func() -> void: sfx.throw_sfx())
	player2.swing_active.connect(func(kind: String, dir_name: String) -> void: _spawn_swing_arc(player2, kind, dir_name))
	player2.hunch_triggered.connect(func() -> void:
		sfx.hunch_ping()
		if vfx:
			vfx.hunch_flash(player2.b.pos + Vector3(0, 1.0, 0)))
	player2.barrier_changed.connect(func(broken: bool) -> void:
		if broken:
			sfx.barrier_break()
			if vfx:
				vfx.barrier_break(player2.b.pos + Vector3(0, 1.05, 0))
		else:
			sfx.barrier_hit()
			if vfx:
				vfx.barrier_hit(player2.b.pos + Vector3(0, 1.05, 0)))
	player2.slot_rolled.connect(func(buff: String) -> void:
		sfx.slot_spin(buff == "jackpot")
		if vfx:
			vfx.slot_burst(player2.b.pos + Combat.fwd_of(player2.yaw) * 1.6 + Vector3(0, 0.15, 0), buff)
		if buff == "jackpot" and hud2:
			hud2.flash("777 JACKPOT!"))
	player2.roulette_fired.connect(func(is_live: bool) -> void:
		if is_live:
			sfx.rr_bang()
			player2.shake(0.28)
		else:
			sfx.rr_click())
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
		c.keep_aspect = Camera3D.KEEP_WIDTH        # a wide, short view: keep the horizontal field of view
		c.fov = 105.0
		c.near = 0.05
		c.far = 500.0
		# see the world, your own hands, and the other player's body
		c.cull_mask = 1 | (L_P1_HANDS | L_P2_BODY if k == 0 else L_P2_HANDS | L_P1_BODY)
		vp.add_child(c)
		c.current = true
		var layer := CanvasLayer.new()
		vp.add_child(layer)
		var h: Node = HudScript.new()
		vp.add_child(h)
		h.build(layer, "P%d" % (k + 1), true)
		views.append({"cam": c, "hud": h})
	var line := ColorRect.new()                      # the divider between the halves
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
	_reset_body(player, Vector3(0, 0, 6), 0.0)
	if mode == "versus":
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
	d.grounded = true   # starts standing, like the prototype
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
	winner = 1 if player_won else 2
	_set_state("over")
	sfx.set_music(false)
	sfx.end(won if mode == "bot" else true)
	if mode == "versus":
		flash("PLAYER %d WINS!" % winner)
	else:
		flash("YOU WIN!" if won else "DEFEATED")
	_fill_results()
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		if state == "over":
			pause())


func _update_match(dt: float) -> void:
	if state == "countdown":
		countdown_t -= dt
		var n := ceili(countdown_t)
		if n != last_beep and n > 0:
			last_beep = n
			flash(str(n))
			sfx.beep(false)
		if countdown_t <= 0.0:
			_set_state("fight")
			flash("FIGHT!")
			sfx.beep(true)
			sfx.set_music(true)
	elif state == "fight":
		stats.time += dt


# ---- results of hits and KOs ----

func _on_ring_out() -> void:                       # P1 lost a stock
	sfx.ko()
	player.shake(0.55)
	if vfx:
		vfx.ko_explosion(player.last_ko_pos)
	_combo = 0
	_combo_t = 0.0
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
	sfx.ko()
	player2.shake(0.55)
	if vfx:
		vfx.ko_explosion(player2.last_ko_pos)
	_combo2 = 0
	_combo2_t = 0.0
	stats.kos += 1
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
		if _combo2 >= 2:
			sfx.combo_ping(_combo2)


func _on_player_hit(kb: float, special: bool, move_name: String) -> void:   # P1's melee landed
	var dmg: float = Combat.move(player.fighter, player.swing.kind, player.swing.dir).dmg
	stats.hits += 1
	stats.max_kb = maxf(stats.max_kb, kb)
	stats.dealt += dmg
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
	var dmg: float = Combat.move(player2.fighter, player2.swing.kind, player2.swing.dir).dmg
	stats2.hits += 1
	stats2.max_kb = maxf(stats2.max_kb, kb)
	stats2.dealt += dmg
	if vfx:
		vfx.hit_burst(player.b.pos + Vector3(0, 1.05, 0), player.b.vel, kb, special, dmg)
	_register_combo(false, move_name, dmg, kb)
	_versus_hit(player, player2, kb, special)


## A spell connected (bot mode). If the bot is playing a spell-casting kit, its spells can hit you too.
func _on_spell_hit(kb: float, special: bool, dmg: float, move_name: String) -> void:
	if mode == "versus":
		return                                     # split screen uses _on_spell_struck (it knows who got hit)
	if bot.fighter != "hammer":
		return                                     # a kit bot casts too: _on_spell_struck tells whose spell hit whom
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
	if mode != "versus":
		if bot.fighter != "hammer":                # kit bot: route by who got hit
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
	if vfx:
		vfx.hit_burst(target.pos + Vector3(0, 1.05, 0), target.vel, kb, special, dmg)
	_register_combo(attacker == player, "SPELL", dmg, kb)
	_versus_hit(victim, attacker, kb, special)


func _on_grabbed(target: Body) -> void:
	sfx.grab()
	if vfx:
		vfx.grab_pulse(target.pos + Vector3(0, 1.0, 0))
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
	var bodies: Array = [player.b, player2.b] if mode == "versus" else [player.b, bot.b]
	vfx.trail_tick(dt, bodies)
	if player.fighter == "wizard" and player.b.floating:
		vfx.float_tick(player.b.pos, dt)
	if mode == "versus" and player2 and player2.fighter == "wizard" and player2.b.floating:
		vfx.float_tick(player2.b.pos, dt)
	_burrow_clock -= dt
	if _burrow_clock <= 0.0:
		for tb: Body in bodies:
			if tb.burrow_t > 0.0 and not tb.burrow_air:
				vfx.burrow_plume(tb.pos)
				_burrow_clock = 0.055


# ---------- overlay: title, pause and results screens ----------

func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10                                # above both split-screen halves
	add_child(layer)
	debug_label = HudScript.label(13, Color(0.86, 0.91, 1.0, 0.72), 3)
	debug_label.position = Vector2(16, 12)
	layer.add_child(debug_label)
	overlay = ColorRect.new()
	overlay.color = Color(0.02, 0.04, 0.09, 0.68)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	_overlay_card = PanelContainer.new()
	_overlay_card.custom_minimum_size = Vector2(720, 0)
	_overlay_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudScript.style_title_card(_overlay_card, GOLD)
	center.add_child(_overlay_card)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_overlay_card.add_child(col)
	title_label = HudScript.label(70, INK, 8)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.08, 0.18, 0.85))
	title_label.add_theme_constant_override("shadow_offset_y", 5)
	col.add_child(title_label)
	_subtitle_label = HudScript.label(14, Color("#9fdcff"), 3)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.text = "FIRST-PERSON SKY-CITADEL PLATFORM FIGHTER"
	col.add_child(_subtitle_label)

	_results_card = PanelContainer.new()
	_results_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var res_sb: StyleBoxFlat = HudScript.make_panel_style(Color(0.03, 0.05, 0.11, 0.85), Color(GOLD.r, GOLD.g, GOLD.b, 0.42), 12, 1, 10)
	res_sb.content_margin_left = 26
	res_sb.content_margin_right = 26
	res_sb.content_margin_top = 14
	res_sb.content_margin_bottom = 14
	_results_card.add_theme_stylebox_override("panel", res_sb)
	col.add_child(_results_card)
	results_box = VBoxContainer.new()
	results_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_results_card.add_child(results_box)
	results_grid = GridContainer.new()
	results_grid.columns = 2
	results_grid.add_theme_constant_override("h_separation", 48)
	results_grid.add_theme_constant_override("v_separation", 6)
	var grid_center := CenterContainer.new()
	grid_center.add_child(results_grid)
	results_box.add_child(grid_center)

	_mode_card = PanelContainer.new()
	_mode_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mode_sb: StyleBoxFlat = HudScript.make_panel_style(Color(0.05, 0.09, 0.18, 0.82), Color(0.55, 0.78, 1.0, 0.45), 10, 1, 6)
	mode_sb.content_margin_left = 20
	mode_sb.content_margin_right = 20
	mode_sb.content_margin_top = 8
	mode_sb.content_margin_bottom = 8
	_mode_card.add_theme_stylebox_override("panel", mode_sb)
	col.add_child(_mode_card)
	mode_label = HudScript.label(18, Color("#9fdcff"), 3)     # ◀ VS BOT ▶ / ◀ 2 PLAYERS ▶
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_card.add_child(mode_label)

	_fighter_card = PanelContainer.new()
	_fighter_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fig_sb: StyleBoxFlat = HudScript.make_panel_style(Color(0.06, 0.08, 0.16, 0.88), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 12, 2, 10)
	fig_sb.content_margin_left = 24
	fig_sb.content_margin_right = 24
	fig_sb.content_margin_top = 12
	fig_sb.content_margin_bottom = 12
	_fighter_card.add_theme_stylebox_override("panel", fig_sb)
	col.add_child(_fighter_card)
	var fig_col := VBoxContainer.new()
	fig_col.alignment = BoxContainer.ALIGNMENT_CENTER
	fig_col.add_theme_constant_override("separation", 6)
	_fighter_card.add_child(fig_col)
	fighter_label = HudScript.label(28, GOLD, 5)               # fighter picker: ◀ HAMMER ▶
	fighter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fig_col.add_child(fighter_label)
	fighter_blurb = HudScript.label(15, Color(0.91, 0.94, 1.0, 0.88), 2)
	fighter_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fig_col.add_child(fighter_blurb)
	_matchup_bar = HudScript.label(14, Color("#9fdcff"), 3)
	_matchup_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fig_col.add_child(_matchup_bar)

	prompt_label = HudScript.label(22, GOLD, 5)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(prompt_label)

	_keys_card = PanelContainer.new()
	_keys_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var keys_sb: StyleBoxFlat = HudScript.make_panel_style(Color(0.03, 0.05, 0.10, 0.72), Color(0.45, 0.58, 0.82, 0.28), 10, 1, 0)
	keys_sb.content_margin_left = 18
	keys_sb.content_margin_right = 18
	keys_sb.content_margin_top = 10
	keys_sb.content_margin_bottom = 10
	_keys_card.add_theme_stylebox_override("panel", keys_sb)
	col.add_child(_keys_card)
	keys_label = HudScript.label(14, Color(0.84, 0.89, 0.98, 0.82), 2)
	keys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_label.text = "WASD move · Shift sprint · Space jump (×2 air jump / hold to float) · Esc pause · M mute\n" \
		+ "Hold LMB (normal) or RMB (special), drag ↑ ↓ ← → or release neutral to swing · Air attacks change mid-air\n" \
		+ "Controller: L-stick move · R-stick look · A jump · LB sprint · RT/LT + R-stick flick to attack\n" \
		+ "Knock your rival off the sky-citadel 3 times to claim victory"
	_keys_card.add_child(keys_label)


func _fill_results() -> void:
	for c in results_grid.get_children():
		c.queue_free()
	var t: float = stats.time
	var rows: Array
	if mode == "versus":
		rows = [
			["Match time", "%d:%02d" % [int(t / 60.0), int(fmod(t, 60.0))], INK],
			["P1 (%s): stocks left" % Fighters.INFO[player.fighter].name, str(player.b.stocks), GOLD],
			["P1 hits landed · damage dealt", "%d · %d%%" % [stats.hits, roundi(stats.dealt)], INK],
			["P2 (%s): stocks left" % Fighters.INFO[player2.fighter].name, str(player2.b.stocks), GOLD],
			["P2 hits landed · damage dealt", "%d · %d%%" % [stats2.hits, roundi(stats2.dealt)], INK],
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
	for r in rows:
		var pair: Array = HudScript.style_stat_row(r[0], r[1], r[2], 16)
		results_grid.add_child(pair[0])
		results_grid.add_child(pair[1])


## Which overlay screen to show: title, paused, or results.
func _update_overlay() -> void:
	overlay.visible = not live and (_shot_path == "" or _shot_scene == "menu" or _shot_scene == "results")
	if not overlay.visible:
		return
	results_box.visible = state == "over"
	_results_card.visible = state == "over"
	keys_label.visible = state != "over"
	_keys_card.visible = state != "over"
	_subtitle_label.visible = state == "menu"
	var picking := state == "menu" or state == "over"     # switch fighters (and mode) between matches
	fighter_label.visible = picking
	fighter_blurb.visible = picking
	_fighter_card.visible = picking
	mode_label.visible = picking
	_mode_card.visible = picking
	var versus := mode == "versus"
	if picking:
		var pad_ok := Controls.first_pad() >= 0
		mode_label.text = ("◀   %s   ▶" % ("2 PLAYERS · split screen" if versus else "VS BOT")) \
			+ "\n(↑ ↓ or W / S or the D-pad to switch mode)" \
			+ ("" if versus or pad_ok else "\n2 PLAYERS needs a controller connected for player 2")
		if versus:
			fighter_label.text = "P1 ◀ %s ▶        P2 ◀ %s ▶" % [Fighters.INFO[player.fighter].name, Fighters.INFO[player2.fighter].name]
			fighter_blurb.text = "P1 (keyboard + mouse, top): ← → or A / D        P2 (controller, bottom): D-pad ← →"
			_matchup_bar.text = "ARENA: %s  (T to change sky)" % World.THEME_NAMES[World.THEMES[theme_idx]]
		else:
			fighter_label.text = "◀   %s   ▶" % Fighters.INFO[player.fighter].name
			fighter_blurb.text = Fighters.INFO[player.fighter].blurb + "\n(← → or A / D or the D-pad to switch fighter)"
			var rival_name: String = "RANDOM" if bot_pick == "random" else Fighters.INFO[bot_pick].name
			_matchup_bar.text = "RIVAL BOT: %s  (Q / E)    ·    ARENA: %s  (T)" % [rival_name, World.THEME_NAMES[World.THEMES[theme_idx]]]
		var fig_accent: Color = GOLD if versus else HudScript.fighter_accent(player.fighter)
		fighter_label.add_theme_color_override("font_color", fig_accent)
	var card_accent := GOLD
	if state == "menu":
		title_label.text = "EDGEFALL"
		title_label.add_theme_color_override("font_color", INK)
		title_label.add_theme_color_override("font_shadow_color", Color("#2a548f"))
		card_accent = HudScript.fighter_accent(player.fighter)
		prompt_label.text = "Click, Enter, or press A to fight"
	elif state == "over":
		if versus:
			title_label.text = "PLAYER %d WINS" % winner
			title_label.add_theme_color_override("font_color", GOLD)
			title_label.add_theme_color_override("font_shadow_color", Color("#a2410f"))
			card_accent = GOLD
		else:
			title_label.text = "VICTORY" if won else "DEFEATED"
			title_label.add_theme_color_override("font_color", GOLD if won else Color("#ff6b6b"))
			title_label.add_theme_color_override("font_shadow_color", Color("#a2410f") if won else Color("#6b1010"))
			card_accent = GOLD if won else Color("#ff4c5b")
		title_label.add_theme_constant_override("shadow_offset_y", 5)
		prompt_label.text = "Click, Enter, or press A to play again"
	else:
		title_label.text = "PAUSED"
		title_label.add_theme_color_override("font_color", INK)
		title_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.1, 0.22, 0.8))
		card_accent = Color("#9fdcff")
		prompt_label.text = "Click, Enter, or press A to resume"
	if card_accent != _last_card_accent:
		_last_card_accent = card_accent
		HudScript.style_title_card(_overlay_card, card_accent)


func flash(text: String) -> void:
	hud.flash(text)
	if mode == "versus" and hud2:
		hud2.flash(text)


# ---------- input ----------

## Cycle a player's fighter through the roster (title and results screens only).
func pick_fighter(step: int, who: Node = null) -> void:
	var p: Node = who if who else player
	var i := Fighters.ORDER.find(p.fighter)
	p.set_fighter(Fighters.ORDER[(i + step + Fighters.ORDER.size()) % Fighters.ORDER.size()])
	sfx.ui_move()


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
	theme_idx = (theme_idx + step + World.THEMES.size()) % World.THEMES.size()
	World.apply_theme(self, World.THEMES[theme_idx])
	sfx.ui_confirm()


func _toggle_mode() -> void:
	if set_mode("bot" if mode == "versus" else "versus"):
		sfx.ui_confirm()
	else:
		sfx.ui_move()                               # no controller for player 2


func _unhandled_input(e: InputEvent) -> void:
	if _shot_path != "":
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
			if kc in [KEY_UP, KEY_DOWN, KEY_W, KEY_S] or bt in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
				_toggle_mode()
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
		if mode == "bot":
			if e.is_action_pressed("ui_left") or e.is_action_pressed("move_left"):
				pick_fighter(-1)
				return
			if e.is_action_pressed("ui_right") or e.is_action_pressed("move_right"):
				pick_fighter(1)
				return
	var enter := e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]
	var go: bool = (e is InputEventMouseButton and e.pressed) or e.is_action_pressed("confirm") or enter
	if not live and go:
		sfx.ui_confirm()
		if state == "menu" or state == "over":
			start_match()
		resume()
		get_viewport().set_input_as_handled()     # this click/press only starts or resumes
	elif live and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		sfx.ui_move()
		pause()


func resume() -> void:
	live = true
	player.live = true
	if mode == "versus":
		player2.live = true
		player2._pad_prev["A"] = true                  # the A that resumed shouldn't also jump
	if state == "fight":
		sfx.set_music(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pause() -> void:
	live = false
	player.live = false
	player.aim.active = false
	if player2:
		player2.live = false
		player2.aim.active = false
	sfx.set_music(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and live:
		pause()                                    # alt-tab pauses instead of leaving you fighting blind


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
	var opp_name: String = ("P2 " + Fighters.INFO[player2.fighter].short) if mode == "versus" \
		else ("BOT" if bot.fighter == "hammer" else "BOT " + Fighters.INFO[bot.fighter].short)
	var opp: Body = player2.b if mode == "versus" else bot.b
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
	debug_label.visible = mode == "bot" and not overlay.visible
	var pb: Body = player.b
	var hs := Vector2(pb.vel.x, pb.vel.z).length()
	debug_label.text = "SPD %.1f m/s  ·  ALT %.1f m  ·  %s%s" % [hs, pb.pos.y,
		"GROUNDED" if pb.grounded else "AIR (%d JUMP)" % (Tune.MAX_AIR_JUMPS - pb.air_jumps),
		"  ·  MUTED" if sfx.muted else ""]


# ---------- dev screenshots ----------

func _screenshot_tick(dt: float) -> void:
	_shot_ticks += 1
	if _shot_scene.begins_with("cast:"):
		_cast_shot(dt)
		return
	if _shot_scene == "versus":
		_versus_shot(dt)
		return
	if _shot_scene == "menu" or _shot_scene == "results":
		if _shot_ticks == 1 and _shot_scene == "results":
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
		player.b.pos = Vector3(0, 0, 0)   # start closer so the shot shows the bot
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
	bot.b.pos = player.b.pos + Vector3(0, float(a[6]), -float(a[5]))   # keep the target posed in front of you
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
