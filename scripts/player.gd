extends Node3D
## You: first-person movement, ported line by line from the prototype's `step()`.
## Physics runs on a fixed 120 Hz clock; the camera is smoothed between ticks
## so it looks fluid on any monitor.

signal rang_out
signal hit_landed(kb: float, special: bool, move_name: String)
signal swung(special: bool)
signal jumped(air: bool)
signal landed(strength: float)
signal spell_cast(spell_name: String)
signal thrown_grab
signal swing_active(kind: String, dir_name: String)
signal hunch_triggered
signal barrier_changed(broken: bool)
signal slot_rolled(buff: String)
signal roulette_fired(live: bool)
signal aim_released(base_kind: String, dir_name: String, yaw_val: float, pitch_val: float, held: float)
signal local_jump_pressed

var fighting := true            # false during the countdown/results: no attacks or jumps
var device := "any"             # "any" = keyboard, mouse or any controller (single player)
                                # "kbm" = keyboard + mouse only, "pad" = controller `joy` only (split screen)
var joy := 0
var spawn := Tune.SPAWN         # where you come back after a ring-out
var view_cam: Camera3D          # split screen: the camera in your half of the screen follows yours
var hand_layers := 1            # render layers for your first-person hands (split screen: only your view)
var hand_raise := 0.0           # split screen: a half-height view sees less below the crosshair, so lift the hands into it
var _pad_prev := {}
var live := true                # false while paused or on a menu screen: ignore look/attack input
var _pad_aiming := false        # the current aim was started with a controller trigger
var shake_amt := 0.0

var opponent: Body              # who your swings can hit (the bot, for now)
var rival: Node                 # the opponent's node (bot or other player): SPIDER-GUY's HUNCH reads its swing
var projectiles: Node           # where your spells go (set by main; tests make their own)

var b := Body.new()
var yaw := 0.0
var pitch := 0.0
var platforms: Array = []
var cam: Camera3D

var _prev_pos := Vector3()
var _jump_queued := false

# ---- attacks: hold a button, drag to pick a direction, release to swing ----
var aim := {"active": false, "kind": "normal", "x": 0.0, "y": 0.0, "dir": "neutral"}
var swing := {"phase": "idle", "t": 0.0, "kind": "normal", "dir": "neutral", "hit_done": false}
var name_hold := 0.0          # seconds the move name stays on screen after a swing
var pivot: Node3D             # the attack hand swings around this (child of the camera)
var head_mat: StandardMaterial3D
var fighter := "hammer"       # "hammer" | "wizard" | "bender" | "spiderguy" (see Fighters)
var rig := {}
var _tether: MeshInstance3D   # SPIDER-GUY: the silk line while he zips
var last_ko_pos := Vector3.ZERO
var _fov_cur := 80.0
var _bob_phase := 0.0
var _land_dip := 0.0
var _rig_anchor_pos := Vector3.ZERO
var _prev_hunch_t := 0.0
var _prev_barrier := 0.0
var net_client := false         # true on a LAN client's own player: instant local look/compass/hand anim, host simulates
var remote_inp := {"w": false, "s": false, "a": false, "d": false, "sprint": false, "hold_jump": false, "move": Vector2.ZERO}
var remote_jump_queued := false


func _ready() -> void:
	b.pos = Tune.SPAWN
	_prev_pos = b.pos
	cam = Camera3D.new()
	cam.fov = 80.0
	cam.near = 0.05
	cam.far = 500.0
	cam.top_level = true
	add_child(cam)
	cam.current = true
	set_fighter(fighter)


## Swap fighters: rebuild what you see of yourself in first person.
func set_fighter(f: String) -> void:
	fighter = f
	b.light = f == "spiderguy"        # SPIDER-GUY: light, and has the HUNCH sense
	b.hunch = f == "spiderguy"
	b.armored = false                  # (picking someone else after MASTER CAPTAIN GUY drops his armor)
	b.barrier = 0.0
	if f == "captain":                 # MASTER CAPTAIN GUY: heavy armor and a full BARRIER
		Kit.cap_init(b)
	b.cube_cd = 0.0                    # (picking someone else after CUBE GUY drops his build/burrow state)
	b.slab_air = false
	b.burrow_t = 0.0
	b.gamble_buff = ""
	b.gamble_buff_t = 0.0
	b.slot_cd = 0.0
	b.rr_chambers = 6
	b.rr_last = ""
	b.rr_flash_t = 0.0
	if rig.has("root") and rig.root:
		rig.root.free()
	rig = Rigs.build(f, cam)
	if hand_layers != 1:
		_set_layers(rig.root, hand_layers)
	if hand_raise != 0.0:
		(rig.pivot if rig.root == rig.pivot else rig.root).position.y += hand_raise
	var anchor: Node3D = rig.pivot if rig.root == rig.pivot else rig.root
	_rig_anchor_pos = anchor.position
	pivot = rig.pivot
	head_mat = rig.glow
	swing.phase = "idle"
	aim.active = false
	_show_tool("dagger")
	_apply_pose(_rest(false), false)
	if rig.wand_pivot:
		_apply_pose(_rest(true), true)


func _rest(wand: bool) -> Dictionary:
	if fighter == "gambler":
		return Fighters.GAM_DIE_REST if wand else Fighters.GAM_REST
	if fighter == "cube":
		return Fighters.CUBE_TOOL_REST if wand else Fighters.CUBE_REST
	if fighter == "captain":
		return Fighters.CAP_PISTOL_REST if wand else Fighters.CAP_REST
	if fighter == "spiderguy":
		return Fighters.SPG_SPINNER_REST if wand else Fighters.SPG_REST
	if fighter == "bender":
		return Fighters.BEN_FOCUS_REST if wand else Fighters.BEN_REST
	if fighter == "wizard":
		return Fighters.WAND_REST if wand else Fighters.WIZ_REST
	return Combat.REST


func _poses(wand: bool) -> Dictionary:
	if fighter == "gambler":
		return Fighters.GAM_DIE_POSES if wand else Fighters.GAM_POSES
	if fighter == "cube":
		return Fighters.CUBE_TOOL_POSES if wand else Fighters.CUBE_POSES
	if fighter == "captain":
		return Fighters.CAP_PISTOL_POSES if wand else Fighters.CAP_POSES
	if fighter == "spiderguy":
		return Fighters.SPG_SPINNER_POSES if wand else Fighters.SPG_POSES
	if fighter == "bender":
		return Fighters.BEN_FOCUS_POSES if wand else Fighters.BEN_POSES
	if fighter == "wizard":
		return Fighters.WAND_POSES if wand else Fighters.WIZ_POSES
	return Combat.POSES


## Wizard specials are cast with the wand (right hand), the Bender's with his focus hand;
## Restless Gambler uses his right (die) hand for specials AND right hooks, and his left (3-card) fist for left hooks & normals.
func _uses_wand(kind: String, dir := "") -> bool:
	if fighter == "gambler":
		if Combat.is_special(kind):
			return true
		return dir == "right"
	return (fighter == "wizard" or fighter == "bender" or fighter == "spiderguy" or fighter == "captain" or fighter == "cube") \
		and Combat.is_special(kind)


func _show_tool(tool: String) -> void:
	if rig.get("dagger"):
		rig.dagger.visible = tool == "dagger"
		rig.tome.visible = tool == "tome"


func _set_layers(n: Node, bits: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = bits
	for c in n.get_children():
		_set_layers(c, bits)


func _unhandled_input(e: InputEvent) -> void:
	if not live or device == "remote":
		return
	if device == "pad":
		return                     # your controller is read directly (see _pad_frame)
	if device == "kbm" and (e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return                     # the controller belongs to the other player
	if e is InputEventMouseMotion:
		var d: Vector2 = e.relative
		on_mouse_move(d.x, d.y)
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT: start_aim("normal")
			elif mb.button_index == MOUSE_BUTTON_RIGHT: start_aim("special")
		else:
			if mb.button_index == MOUSE_BUTTON_LEFT and aim.kind == "normal": release_aim()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and aim.kind == "special": release_aim()
	elif e.is_action_pressed("jump", false):
		_jump_queued = true
		if net_client and fighting:
			local_jump_pressed.emit()


## Controller: right-stick look, and triggers + right-stick flick for attacks.
## Runs every frame (like mouse events do), not on the physics clock.
func _pad_frame(dt: float) -> void:
	if not live or device == "kbm" or device == "remote":
		return
	if device == "pad":
		_own_pad_frame(dt)
		return
	var k := Combat.AIM_CAM if aim.active else 1.0      # aiming turns the camera at 35%, same as the mouse
	var look := Controls.look_vector()
	yaw -= look.x * Controls.LOOK_SPEED.x * k * dt
	pitch = clampf(pitch - look.y * Controls.LOOK_SPEED.y * k * dt, -1.5, 1.5)
	# hold a trigger to aim, flick the right stick to choose, release to swing
	for pair: Array in [["attack_normal", "normal"], ["attack_special", "special"]]:
		if Input.is_action_just_pressed(pair[0]):
			if start_aim(pair[1]):
				_pad_aiming = true
		elif Input.is_action_just_released(pair[0]) and _pad_aiming and aim.active and aim.kind == pair[1]:
			_pad_aiming = false
			release_aim()
	if _pad_aiming and aim.active:
		var flick := Controls.flick_vector()
		if flick.length() >= Controls.FLICK:           # the direction locks on the flick, so the stick
			aim.x = flick.x * Combat.AIM_MAX              # snapping back to centre doesn't reset it
			aim.y = flick.y * Combat.AIM_MAX
			aim.dir = Combat.aim_dir(aim.x, aim.y)
	elif not aim.active:
		_pad_aiming = false


## Split screen: read ONE controller directly (look, aim with triggers + flick, jump).
func _own_pad_frame(dt: float) -> void:
	var k := Combat.AIM_CAM if aim.active else 1.0
	var look := Controls.joy_stick(joy, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	look *= look.length()                                       # same response curve as single player
	yaw -= look.x * Controls.LOOK_SPEED.x * k * dt
	pitch = clampf(pitch - look.y * Controls.LOOK_SPEED.y * k * dt, -1.5, 1.5)
	for pair: Array in [[JOY_AXIS_TRIGGER_RIGHT, "normal"], [JOY_AXIS_TRIGGER_LEFT, "special"]]:
		var down := Input.get_joy_axis(joy, pair[0]) > 0.4
		var was: bool = _pad_prev.get(pair[0], false)
		if down and not was:
			if start_aim(pair[1]):
				_pad_aiming = true
		elif not down and was and _pad_aiming and aim.active and aim.kind == pair[1]:
			_pad_aiming = false
			release_aim()
		_pad_prev[pair[0]] = down
	if _pad_aiming and aim.active:
		var flick := Controls.joy_stick(joy, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if flick.length() >= Controls.FLICK:
			aim.x = flick.x * Combat.AIM_MAX
			aim.y = flick.y * Combat.AIM_MAX
			aim.dir = Combat.aim_dir(aim.x, aim.y)
	elif not aim.active:
		_pad_aiming = false
	var a_down := Input.is_joy_button_pressed(joy, JOY_BUTTON_A)
	if a_down and not _pad_prev.get("A", false):
		if net_client:
			local_jump_pressed.emit()
		else:
			_jump_queued = true
	_pad_prev["A"] = a_down


## Mouse look. While aiming, the same motion also picks the attack and the camera follows at 35%.
func on_mouse_move(dx: float, dy: float) -> void:
	if absf(dx) > Tune.MOUSE_SPIKE or absf(dy) > Tune.MOUSE_SPIKE:
		return   # drop glitch frames
	var k := Combat.AIM_CAM if aim.active else 1.0
	if aim.active:
		_add_aim(dx, dy)
	yaw -= dx * Tune.SENS * k
	pitch = clampf(pitch - dy * Tune.SENS * k, -1.5, 1.5)


func start_aim(kind: String) -> bool:
	if not fighting or b.hitstun > 0.0 or swing.phase != "idle":   # no attacking before FIGHT! or while launched
		return false   # no attacking while launched, and no queueing during a swing
	aim.active = true
	aim.kind = kind
	aim.x = 0.0
	aim.y = 0.0
	aim.dir = "neutral"
	aim.held = 0.0                     # s the aim has been held (MASTER CAPTAIN GUY's ARC PISTOL charges with it)
	return true


func _add_aim(dx: float, dy: float) -> void:
	aim.x += dx
	aim.y += dy
	var l := Vector2(aim.x, aim.y).length()
	if l > Combat.AIM_MAX:
		aim.x *= Combat.AIM_MAX / l
		aim.y *= Combat.AIM_MAX / l
	aim.dir = Combat.aim_dir(aim.x, aim.y)


## The move you'd get right now (it changes if you take off or land mid-aim).
func aim_kind() -> String:
	return Combat.move_kind(aim.kind, b.grounded)


func release_aim() -> Dictionary:
	if not aim.active:
		return {}
	var base_kind: String = aim.kind
	var rel_dir: String = aim.dir
	var rel_held: float = float(aim.get("held", 0.0))
	if net_client:
		aim.active = false
		var ckind := aim_kind()
		swing.phase = "windup"
		swing.t = 0.0
		swing.kind = ckind
		swing.dir = rel_dir
		swing.hit_done = true
		name_hold = 0.45
		_show_tool(Combat.move(fighter, ckind, rel_dir).get("tool", "dagger"))
		aim_released.emit(base_kind, rel_dir, yaw, pitch, rel_held)
		return {"kind": ckind, "dir": rel_dir, "name": Combat.move_name(ckind, rel_dir, fighter)}
	if aim.kind == "special" and projectiles and projectiles.holding(b):
		aim.active = false
		var dir: String = aim.dir
		projectiles.throw(b, dir, yaw)        # throw where you dragged
		swing.phase = "recover"               # a quick wand flick for the throw
		swing.t = 0.0
		swing.kind = "special"
		swing.dir = dir
		swing.hit_done = true
		name_hold = 0.45
		swung.emit(true)
		thrown_grab.emit()
		aim_released.emit(base_kind, rel_dir, yaw, pitch, rel_held)
		return {"kind": "throw", "dir": dir, "name": Combat.move_name("throw", dir, fighter)}
	aim.active = false
	var kind := aim_kind()   # air or ground is decided the moment you let go
	swing.phase = "windup"
	swing.t = 0.0
	swing.kind = kind
	swing.dir = aim.dir
	swing.hit_done = false
	if fighter == "bender":
		swing.ramp = b.ramp                   # RIME DART: this shot's timing uses the chain so far
	if fighter == "captain":
		b.charge = clampf(aim.get("held", 0.0) / Kit.CHARGE_FULL, 0.0, 1.0)   # ARC PISTOL: held longer = stronger
	name_hold = 0.45
	swung.emit(Combat.is_special(kind))
	_show_tool(Combat.move(fighter, kind, aim.dir).get("tool", "dagger"))
	aim_released.emit(base_kind, rel_dir, yaw, pitch, rel_held)
	return {"kind": kind, "dir": aim.dir, "name": Combat.move_name(kind, aim.dir, fighter)}


## Advance the swing: windup → active → recover → idle, and pose the hand that's swinging.
func update_swing(dt: float) -> void:
	var special := Combat.is_special(swing.kind)
	if swing.phase == "idle":
		var aim_wand: bool = aim.active and _uses_wand(aim.kind, aim.dir)
		var rest := _rest(aim_wand)
		var p: Dictionary = Combat.lerp_pose(rest, _poses(aim_wand)[aim.dir][0], 0.35) if aim.active else rest
		_apply_pose(p, aim_wand)   # telegraph while aiming
		if rig.get("wand_pivot"):
			_apply_pose(_rest(not aim_wand), not aim_wand)
		_glow(Color("#401800") if aim.active and aim.kind == "special" else Color.BLACK, aim_wand)
		return
	var wand := _uses_wand(swing.kind, swing.dir)
	var A := Combat.timing(fighter, swing.kind, swing.dir) if fighter != "bender" \
		else Kit.timing(fighter, swing.kind, swing.dir, swing.get("ramp", 0))
	var m := Combat.move(fighter, swing.kind, swing.dir)
	var rest := _rest(wand)
	var wind: Dictionary = _poses(wand)[swing.dir][0]
	var end: Dictionary = _poses(wand)[swing.dir][1]
	var hot := Color("#5ab8ff") if wand else (Color("#ff5a00") if special else Color("#333333"))
	swing.t += dt
	if swing.phase == "windup":
		_apply_pose(Combat.lerp_pose(rest, wind, Combat.ease_out(minf(1.0, swing.t / A.windup))), wand)
		_glow(Color("#1d4a80") if wand else (Color("#803000") if special else Color.BLACK), wand)
		if fighter == "hammer":
			Combat.windup_fx(b, swing.kind, swing.dir)
		elif m.has("blast") and not b.used_up:              # BLAST-OFF: hang in the air while it charges
			b.vel.y = maxf(b.vel.y, -1.5)
		elif fighter == "bender":
			Kit.windup_fx(b, m)                              # STONESKIN brace, hang before a hop/dash/slam
			_elem_glow(m.get("elem", ""), 0.5)
		elif fighter == "spiderguy" or fighter == "captain" or fighter == "cube" or fighter == "gambler":
			Kit.windup_fx(b, m)                              # hang before a zip / swing / dive / hop / dodge / drop / card splash
		if swing.t >= A.windup:
			swing.phase = "active"
			swing.t = 0.0
			if projectiles and not projectiles.blocks.is_empty():   # CUBE GUY's blocks in reach take the swing
				projectiles.melee_blocks(b, yaw, pitch, fighter, swing.kind, swing.dir)
			swing_active.emit(swing.kind, swing.dir)
			if fighter == "hammer":
				Combat.attack_fx(b, swing.kind, swing.dir, yaw)   # air specials move you
			if m.has("proj") and projectiles:                     # spells leave your hand here
				projectiles.cast(b, yaw, pitch, opponent, fighter, swing.kind, swing.dir)
				spell_cast.emit(Combat.move_name(swing.kind, swing.dir, fighter))
			elif m.has("blast") or fighter in ["bender", "spiderguy", "captain", "cube"] or (fighter == "gambler" and not m.has("slot") and not m.has("roulette_gun")):
				spell_cast.emit(Combat.move_name(swing.kind, swing.dir, fighter))
			if m.has("blast"):                                    # BLAST-OFF: launch where the camera points
				if not b.used_up:                                 # once per trip into the air
					b.used_up = true
					var look := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
					b.vel = look * m.blast.speed
					b.blast_t = m.blast.time
					b.grounded = false
					b.hover_t = 0.0
			if m.has("self"):                                     # recoil: a spell that moves you
				var fx: Dictionary = m.self
				b.vel += Combat.fwd_of(yaw) * fx.get("fwd", 0.0)
				b.vel.y = maxf(b.vel.y, fx.get("up", b.vel.y))
				b.hover_t = maxf(b.hover_t, fx.get("hover", 0.0))
			if fighter == "bender":                               # hops, dashes, the slam, the ramp, gust slings
				Kit.active_fx(b, m, yaw, pitch, projectiles, opponent, fighter, swing.dir)
			elif fighter == "spiderguy":                          # TETHER ZIP, LOOP SWING, DIVE KICK
				Kit.silk_active_fx(b, m, yaw, pitch, platforms, swing.dir)
			elif fighter == "captain":                            # THRUST HOP / DODGE, ARC BLADE, ORBITAL DROP
				Kit.cap_active_fx(b, m, yaw, swing.dir)
			elif fighter == "cube":                               # BOUNCE LEAP, BURROW DASH, CUBE DROP
				Kit.cube_active_fx(b, m, yaw, swing.dir)
			elif fighter == "gambler":                            # SLOT MACHINE, CARD SPLASH hop, KICKSLAM dive, RUSSIAN ROULETTE
				var gres := Kit.gambler_active_fx(b, m, yaw, pitch, projectiles, opponent, fighter, swing.dir)
				if str(gres.get("slot", "")) != "":
					slot_rolled.emit(str(gres.slot))
				if str(gres.get("rr", "")) != "":
					roulette_fired.emit(str(gres.rr) == "bang")
	elif swing.phase == "active":
		_apply_pose(Combat.lerp_pose(wind, end, Combat.ease_out(minf(1.0, swing.t / A.active))), wand)
		_glow(hot, wand)
		# where you're aiming (yaw/pitch), not the shaken camera; "todo" moves don't hit yet
		if fighter == "bender":
			Kit.active_tick(b, m)
			_elem_glow(m.get("elem", ""), 1.0)
		if opponent and not swing.hit_done and not m.has("todo") and not m.has("proj") and not m.has("nohit") \
				and Combat.in_reach(b, yaw, pitch, opponent, swing.kind, swing.dir, fighter):
			swing.hit_done = true
			var mult: float = Kit.gambler_strength_mult(b) if fighter == "gambler" else 1.0
			var kb := Combat.apply_hit(opponent, swing.kind, swing.dir, yaw, fighter, 0.0, mult)
			hit_landed.emit(kb, special, Combat.move_name(swing.kind, swing.dir, fighter))
		if swing.t >= A.active:
			swing.phase = "recover"
			swing.t = 0.0
	elif swing.phase == "recover":
		_apply_pose(Combat.lerp_pose(end, rest, Combat.ease_out(minf(1.0, swing.t / A.recover))), wand)
		_glow(Color.BLACK, wand)
		if swing.t >= A.recover:
			swing.phase = "idle"
			swing.t = 0.0
			_show_tool("dagger")
			_elem_glow("", 0.0)


func _apply_pose(p: Dictionary, wand := false) -> void:
	var piv: Node3D = rig.get("wand_pivot") if wand else pivot
	if piv == null:
		return   # headless tests have no rig
	piv.rotation = Vector3(p.x, p.y, p.z)   # YXZ order, same as the prototype
	piv.position.z = (rig.wand_base_z if wand else rig.base_z) - p.push


## Movement half of a tick (main runs: you move → the bot moves → your swing resolves, like the prototype).
func physics_tick(dt: float) -> void:
	_prev_pos = b.pos
	if device == "remote":
		var rinp := {
			"w": bool(remote_inp.get("w", false)),
			"s": bool(remote_inp.get("s", false)),
			"a": bool(remote_inp.get("a", false)),
			"d": bool(remote_inp.get("d", false)),
			"sprint": bool(remote_inp.get("sprint", false)),
			"hold_jump": bool(remote_inp.get("hold_jump", false)),
			"jump": remote_jump_queued,
		}
		var rmv: Vector2 = remote_inp.get("move", Vector2.ZERO)
		if rmv.length_squared() > 0.0001:
			rinp["move"] = rmv
		sim_step(dt, rinp)
		remote_jump_queued = false
		name_hold = maxf(0.0, name_hold - dt)
		return
	if device == "pad":                                      # split screen: your controller only
		var pmv := Controls.joy_stick(joy, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		var pinp := {"jump": _jump_queued, "hold_jump": Input.is_joy_button_pressed(joy, JOY_BUTTON_A),
			"sprint": Input.is_joy_button_pressed(joy, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(joy, JOY_BUTTON_LEFT_STICK)}
		if pmv.length() > 0.0:
			pinp["move"] = Vector2(pmv.x, -pmv.y)
		sim_step(dt, pinp)
		_jump_queued = false
		name_hold = maxf(0.0, name_hold - dt)
		return
	var inp := {"sprint": Input.is_action_pressed("sprint"), "jump": _jump_queued,
		"hold_jump": Input.is_action_pressed("jump")}
	if device == "kbm":                                      # split screen: keys only (the pad is player 2's)
		inp.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		inp.hold_jump = Input.is_physical_key_pressed(KEY_SPACE)
	var mv := Controls.move_vector() if device != "kbm" else Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) 			or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D):
		inp.merge({"w": Input.is_physical_key_pressed(KEY_W), "s": Input.is_physical_key_pressed(KEY_S),
			"a": Input.is_physical_key_pressed(KEY_A), "d": Input.is_physical_key_pressed(KEY_D)})
	elif mv.length() > 0.0:
		inp["move"] = mv        # a stick: any direction, not just 8
	sim_step(dt, inp)
	_jump_queued = false
	name_hold = maxf(0.0, name_hold - dt)


func paused_tick(dt: float) -> void:
	_prev_pos = b.pos
	_jump_queued = false
	update_swing(dt)   # let a swing finish its animation while paused


## LAN Host: apply latest remote client input packet to player2.
func apply_remote_input(pkt: Dictionary) -> void:
	yaw = float(pkt.get("yaw", yaw))
	pitch = clampf(float(pkt.get("pitch", pitch)), -1.5, 1.5)
	remote_inp["w"] = bool(pkt.get("w", false))
	remote_inp["s"] = bool(pkt.get("s", false))
	remote_inp["a"] = bool(pkt.get("a", false))
	remote_inp["d"] = bool(pkt.get("d", false))
	remote_inp["sprint"] = bool(pkt.get("sprint", false))
	remote_inp["hold_jump"] = bool(pkt.get("hold_jump", false))
	remote_inp["move"] = pkt.get("move", Vector2.ZERO)
	if fighting and b.hitstun <= 0.0 and swing.phase == "idle":
		aim.active = bool(pkt.get("aim_active", false))
		aim.kind = str(pkt.get("aim_kind", "normal"))
		aim.dir = str(pkt.get("aim_dir", "neutral"))
		aim.x = float(pkt.get("aim_x", 0.0))
		aim.y = float(pkt.get("aim_y", 0.0))
		aim.held = float(pkt.get("aim_held", 0.0))


func queue_remote_jump() -> void:
	remote_jump_queued = true


func trigger_remote_release(base_kind: String, dir_name: String, r_yaw: float, r_pitch: float, held: float) -> Dictionary:
	yaw = r_yaw
	pitch = clampf(r_pitch, -1.5, 1.5)
	if not fighting or b.hitstun > 0.0 or swing.phase != "idle":
		return {}
	aim.active = true
	aim.kind = base_kind
	aim.dir = dir_name
	aim.held = held
	return release_aim()


## LAN Client: sample local KBM/controller input to stream to Host.
func sample_local_input() -> Dictionary:
	var mv := Controls.move_vector()
	var w_down := Input.is_physical_key_pressed(KEY_W)
	var s_down := Input.is_physical_key_pressed(KEY_S)
	var a_down := Input.is_physical_key_pressed(KEY_A)
	var d_down := Input.is_physical_key_pressed(KEY_D)
	if w_down or s_down or a_down or d_down:
		mv = Vector2.ZERO
	return {
		"w": w_down, "s": s_down, "a": a_down, "d": d_down,
		"move": mv,
		"sprint": Input.is_action_pressed("sprint"),
		"hold_jump": Input.is_action_pressed("jump"),
		"yaw": yaw, "pitch": pitch,
		"aim_active": aim.active, "aim_kind": aim.kind, "aim_dir": aim.dir,
		"aim_x": aim.x, "aim_y": aim.y, "aim_held": float(aim.get("held", 0.0)),
	}


## LAN Client: advance local cosmetic hand pose & charge timer without running duplicate physics/hits.
func net_client_tick(dt: float) -> void:
	name_hold = maxf(0.0, name_hold - dt)
	if aim.active:
		aim.held = float(aim.get("held", 0.0)) + dt
	var special := Combat.is_special(swing.kind)
	if swing.phase == "idle":
		var aim_wand: bool = aim.active and _uses_wand(aim.kind, aim.dir)
		var rest := _rest(aim_wand)
		var p: Dictionary = Combat.lerp_pose(rest, _poses(aim_wand)[aim.dir][0], 0.35) if aim.active else rest
		_apply_pose(p, aim_wand)
		if rig.get("wand_pivot"):
			_apply_pose(_rest(not aim_wand), not aim_wand)
		_glow(Color("#401800") if aim.active and aim.kind == "special" else Color.BLACK, aim_wand)
		return
	var wand := _uses_wand(swing.kind, swing.dir)
	var A := Combat.timing(fighter, swing.kind, swing.dir) if fighter != "bender" \
		else Kit.timing(fighter, swing.kind, swing.dir, swing.get("ramp", 0))
	var rest := _rest(wand)
	var wind: Dictionary = _poses(wand)[swing.dir][0]
	var end: Dictionary = _poses(wand)[swing.dir][1]
	var hot := Color("#5ab8ff") if wand else (Color("#ff5a00") if special else Color("#333333"))
	swing.t += dt
	if swing.phase == "windup":
		_apply_pose(Combat.lerp_pose(rest, wind, Combat.ease_out(minf(1.0, swing.t / maxf(0.01, A.windup)))), wand)
		_glow(Color("#1d4a80") if wand else (Color("#803000") if special else Color.BLACK), wand)
		if swing.t >= A.windup:
			swing.phase = "active"
			swing.t = 0.0
	elif swing.phase == "active":
		_apply_pose(Combat.lerp_pose(wind, end, Combat.ease_out(minf(1.0, swing.t / maxf(0.01, A.active)))), wand)
		_glow(hot, wand)
		if swing.t >= A.active:
			swing.phase = "recover"
			swing.t = 0.0
	elif swing.phase == "recover":
		_apply_pose(Combat.lerp_pose(end, rest, Combat.ease_out(minf(1.0, swing.t / maxf(0.01, A.recover)))), wand)
		_glow(Color.BLACK, wand)
		if swing.t >= A.recover:
			swing.phase = "idle"
			swing.t = 0.0
			_show_tool("dagger")
			_elem_glow("", 0.0)


func _process(dt: float) -> void:
	_pad_frame(dt)
	var f := Engine.get_physics_interpolation_fraction()
	cam.global_position = _prev_pos.lerp(b.pos, f) + Vector3(0, Tune.EYE, 0)
	if b.burrow_t > 0.0 and not b.burrow_air:  # CUBE GUY burrowing: your view dips under the floor line
		cam.global_position.y -= Kit.BURROW_SINK
	cam.rotation = Vector3(pitch, yaw, 0)   # Godot's default rotation order is YXZ, same as the prototype
	# Dynamic FOV punch: widens on sprint, Blast-Off, and high-speed launches
	var hspeed := Vector2(b.vel.x, b.vel.z).length()
	var fov_bonus := 0.0
	if b.blast_t > 0.0 or b.zip_t > 0.0:
		fov_bonus = 9.0
	elif b.swing_t > 0.0 or b.thrust_t > 0.0 or b.burrow_t > 0.0 or b.slam:
		fov_bonus = 7.0
	elif b.hitstun > 0.0 and b.vel.length() > 14.0:
		fov_bonus = minf(10.0, (b.vel.length() - 12.0) * 0.45)
	elif b.grounded and hspeed > Tune.WALK_SPEED + 1.0:
		fov_bonus = clampf((hspeed - Tune.WALK_SPEED) / maxf(0.1, Tune.SPRINT_SPEED - Tune.WALK_SPEED), 0.0, 1.0) * 5.0
	_fov_cur = lerpf(_fov_cur, 80.0 + fov_bonus, minf(1.0, dt * 10.0))
	cam.fov = _fov_cur
	# Viewmodel walk bob + landing dip (anchored safely without affecting swing poses or aim)
	_land_dip = move_toward(_land_dip, 0.0, dt * 0.42)
	if rig.has("root") and rig.root:
		var anchor: Node3D = rig.pivot if rig.root == rig.pivot else rig.root
		var move_factor := clampf(hspeed / Tune.SPRINT_SPEED, 0.0, 1.0) if (b.grounded and live) else 0.0
		_bob_phase += dt * (2.4 + move_factor * 9.5)
		var bob_x := sin(_bob_phase) * (0.004 + move_factor * 0.016)
		var bob_y := absf(cos(_bob_phase)) * (0.003 + move_factor * 0.015) - _land_dip
		anchor.position.x = lerpf(anchor.position.x, _rig_anchor_pos.x + bob_x, minf(1.0, dt * 14.0))
		anchor.position.y = lerpf(anchor.position.y, _rig_anchor_pos.y + bob_y, minf(1.0, dt * 14.0))
	if view_cam:                            # split screen: your half of the screen sees what you see
		view_cam.global_transform = cam.global_transform
		view_cam.fov = 105.0 + (_fov_cur - 80.0) * 0.85
	if fighter == "spiderguy" or _tether:
		_draw_tether()
	if shake_amt > 0.001:                   # screen shake: jitter the view, never your aim
		var sx := (randf() - 0.5) * shake_amt
		var sy := (randf() - 0.5) * shake_amt
		var sr := (randf() - 0.5) * shake_amt * 0.15
		cam.global_position += Vector3(sx, sy, 0)
		cam.rotation.z += sr
		if view_cam:
			view_cam.global_position += Vector3(sx, sy, 0)
			view_cam.rotation.z += sr
		shake_amt *= exp(-9.0 * dt)


func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)


func do_jump() -> void:
	if b.hitstun > 0.0 or not fighting:
		return
	if b.grounded:
		b.vel.y = Tune.JUMP_V
		b.grounded = false
		jumped.emit(false)
	else:
		var max_air: int = Kit.gambler_max_air_jumps(b) if fighter == "gambler" else Tune.MAX_AIR_JUMPS
		if b.air_jumps < max_air:
			b.vel.y = Tune.AIR_JUMP_V
			b.air_jumps += 1
			jumped.emit(true)


## One physics tick. `inp` = {w, a, s, d, sprint, jump}. Also driven directly by the parity test.
func sim_step(dt: float, inp: Dictionary) -> void:
	if fighter == "captain":                # MASTER CAPTAIN GUY: armor, BARRIER recharge, ARC PISTOL charge
		Kit.cap_init(b)
		Kit.barrier_tick(b, dt)
		if aim.active:
			aim.held = aim.get("held", 0.0) + dt
	if fighter == "cube":                   # CUBE GUY: block cooldown, the air stepping stone comes back on real ground
		Kit.cube_tick(b, dt, platforms)
	if fighter == "gambler":                # RESTLESS GAMBLER: slot buff & cooldown timers, revolver flash
		Kit.gambler_tick(b, dt)
	if b.held_t > 0.0:                     # caught in a grab: frozen until it ends or you're hit out
		b.held_t -= dt
		b.pos = b.held_pos
		b.vel = Vector3()
		return
	var jump: bool = inp.get("jump", false)
	if jump and b.cling_t > 0.0 and b.hitstun == 0.0:    # SPIDER-GUY clinging to a wall: jump off it
		Kit.wall_jump(b)
		jumped.emit(true)
		jump = false
	if jump:
		do_jump()
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var wish := Vector3()
	if inp.get("w", false): wish += fwd
	if inp.get("s", false): wish -= fwd
	if inp.get("d", false): wish += right
	if inp.get("a", false): wish -= right
	if inp.has("move"):
		var mv: Vector2 = inp.move
		wish += fwd * mv.y + right * mv.x
	b.hitstun = maxf(0.0, b.hitstun - dt)
	b.invuln = maxf(0.0, b.invuln - dt)
	Kit.tick_status(b, dt)                  # the Bender's element effects wear off (no-op if never touched)
	if fighter == "spiderguy":
		b.light = true
		b.hunch = true
		var pre_hunch := b.hunch_t
		Kit.hunch_step(b, rival, projectiles, dt)   # SPIDER-GUY's HUNCH: a tell, and a sidestep every 8 s
		if b.hunch_t > 0.0 and pre_hunch <= 0.0:
			hunch_triggered.emit()
	if b.armored:
		if _prev_barrier > 0.0 and b.barrier < _prev_barrier - 0.1:
			barrier_changed.emit(b.barrier <= 0.01)
		_prev_barrier = b.barrier
	else:
		_prev_barrier = 0.0
	if b.hitstun > 0.0:
		wish = Vector3()   # stunned: no control while you're sent flying
	if b.root_t > 0.0:                      # ROOTED: no walking; jumping (or leaving the ground) breaks it
		if b.grounded:
			wish = Vector3()
		else:
			b.root_t = 0.0
	if wish.length_squared() > 0.0:
		wish = wish.normalized()
	var st: Dictionary = Fighters.STATS.get(fighter, {})
	var max_speed: float = st.get("sprint", Tune.SPRINT_SPEED) if inp.get("sprint", false) else st.get("walk", Tune.WALK_SPEED)

	var accel: float = Tune.GROUND_ACCEL if b.grounded else st.get("air_accel", Tune.AIR_ACCEL)
	if b.iced_t > 0.0 and b.grounded:
		accel *= Kit.ICE_ACCEL                 # on ice: hard to change direction
	if b.web_t > 0.0:                       # WEBBED by a SPIDER-GUY: slowed
		max_speed *= Kit.WEB_SLOW
		accel *= Kit.WEB_SLOW
	if fighter == "gambler":                # SLOT MACHINE speed / jackpot buff
		var sm := Kit.gambler_speed_mult(b)
		max_speed *= sm
		accel *= sm
	var hv := Vector3(b.vel.x, 0, b.vel.z)
	var speed_before := hv.length()
	hv += wish * accel * dt
	if b.grounded and wish.length_squared() == 0.0:
		var fr := 5.0 if b.hitstun > 0.0 else Tune.FRICTION
		if b.iced_t > 0.0:
			fr *= Kit.ICE_FRICTION              # ... and you slide
		hv *= maxf(0.0, 1.0 - fr * dt)
	if b.grounded and b.hitstun > 0.0:
		pass   # sliding from a hit: knockback carries, friction does the rest
	elif b.grounded:
		if hv.length() > max_speed:
			hv = hv.normalized() * max_speed
	else:
		# Air: input can steer and speed you up to max_speed, but never beyond.
		# Extra speed from a launch is kept and only bleeds off slowly.
		var cap := maxf(max_speed, speed_before - 4.0 * dt)
		if hv.length() > cap:
			hv = hv.normalized() * cap
	if b.root_t > 0.0 and b.grounded:
		hv = Vector3()
	b.vel.x = hv.x
	b.vel.z = hv.z
	var falls := true
	if fighter == "spiderguy":                           # zip reel, swing arc, wall cling
		falls = not Kit.silk_move(b, dt, wish, platforms)
	elif fighter == "captain":                           # THRUST DODGE / ARC BLADE hold your velocity
		falls = not Kit.cap_move(b, dt)
	elif fighter == "cube":                              # BURROW DASH holds your velocity (and pops out with a burst)
		falls = not Kit.cube_move(b, dt, platforms, projectiles, opponent, yaw, fighter)
	if b.blast_t > 0.0:                                  # mid BLAST-OFF: a missile, gravity waits
		b.blast_t -= dt
	elif falls:
		b.vel.y = maxf(b.vel.y + Tune.GRAVITY * dt, Tune.MAX_FALL)
	if fighter == "wizard":
		_float(dt, inp.get("hold_jump", false))
	var was_grounded := b.grounded
	var pre_vy := b.vel.y
	Phys.move(b, dt, platforms)
	if b.slam:                                         # QUARRY SLAM / CUBE DROP / KICKSLAM: spike or floor shockwave
		var kb := Kit.slam_step(b, yaw, opponent, projectiles, fighter)
		if kb >= 0.0:
			var slam_kind := "normalAir" if fighter == "gambler" else "specialAir"
			hit_landed.emit(kb, slam_kind == "specialAir", Combat.move_name(slam_kind, "down", fighter))
	if b.grounded and not was_grounded and pre_vy < -3.5:
		_land_dip = minf(0.10, -pre_vy * 0.005)
		landed.emit(-pre_vy)
	if Phys.out_of_bounds(b):
		last_ko_pos = b.pos
		respawn(true)


## Wizard float: hold jump while falling and you drift down slowly, for up to FLOAT_TIME per trip into the air.
## (MANA SHOT's recoil gives a short free float on top.)
func _float(dt: float, holding_jump: bool) -> void:
	b.floating = false
	if b.grounded or b.hitstun > 0.0:
		b.hover_t = 0.0
		return
	if b.hover_t > 0.0:
		b.hover_t -= dt
		b.vel.y = maxf(b.vel.y, Tune.FLOAT_SINK)
		b.floating = true
	elif holding_jump and b.vel.y <= 0.0 and b.float_left > 0.0:
		b.float_left -= dt
		b.vel.y = maxf(b.vel.y, Tune.FLOAT_SINK)
		b.floating = true


func respawn(lost_stock: bool) -> void:
	if lost_stock:
		b.stocks = maxi(0, b.stocks - 1)
	b.pos = spawn
	b.vel = Vector3()
	b.air_jumps = 0
	b.damage = 0.0
	b.hitstun = 0.0
	b.used_up = false
	b.used_side = false
	b.float_left = Tune.FLOAT_TIME
	b.hover_t = 0.0
	b.blast_t = 0.0
	b.clear_status()
	b.invuln = 1.5 if lost_stock else 0.0   # brief safety after a ring-out
	_prev_pos = b.pos   # no camera streak across the map
	if lost_stock:
		rang_out.emit()


## SPIDER-GUY's TETHER ZIP: a thin silk line from his right wrist to the anchor while it reels him in.
func _draw_tether() -> void:
	if _tether == null:
		_tether = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.012
		cm.height = 1.0
		cm.radial_segments = 6
		_tether.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#e8fff9")
		_tether.material_override = mat
		_tether.top_level = true
		_tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_tether)
	var on := fighter == "spiderguy" and b.zip_t > 0.0
	_tether.visible = on
	if not on:
		return
	var from := cam.global_position + cam.global_transform.basis * Vector3(0.23, -0.25, -0.4)
	var to := b.zip_to - Vector3(0, Kit.ZIP_LIP_UP if b.zip_ledge else 0.0, 0)   # the anchor itself
	var d := to - from
	if d.length() < 0.05:
		_tether.visible = false
		return
	_tether.global_position = from + d * 0.5
	_tether.global_transform.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.FORWARD) \
		* Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, d.length(), 1))


## The Bender's element orbs: the one for the move being made lights up.
func _elem_glow(elem: String, k: float) -> void:
	var orbs: Dictionary = rig.get("orbs", {})
	for e: String in orbs:
		var mat: StandardMaterial3D = orbs[e]
		mat.emission = Color(Fighters.ELEM_COLOR[e]) * (k * 1.6 if e == elem else 0.25)


func _glow(c: Color, wand := false) -> void:
	var m: StandardMaterial3D = rig.get("wand_glow") if wand else head_mat
	if m:
		m.emission = c
