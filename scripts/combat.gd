class_name Combat
## Attack data from the prototype: names, timings, aiming constants and hammer poses.
## Hold a mouse button, drag up/down/left/right (or don't, for neutral), release to swing.
## In the air, the same inputs give a different move set.

const AIM_DEAD := 14.0     # px of drag before a direction is chosen
const AIM_MAX := 60.0      # compass travel clamp
const AIM_CAM := 0.35      # while aiming, the camera still follows the mouse, just slower

const ATTACKS := {
	"normal": {"neutral": "JAB", "up": "UPPERCUT", "down": "OVERHEAD SLAM", "left": "LEFT SWEEP", "right": "RIGHT SWEEP",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "SHOCKWAVE", "up": "SKYBREAKER", "down": "GROUND POUND", "left": "GALE SWEEP ←", "right": "GALE SWEEP →",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "SPIN KICK", "up": "SKY FLIP", "down": "METEOR STOMP", "left": "AIR SLASH ←", "right": "AIR SLASH →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "AIR BURST", "up": "UPDRAFT", "down": "COMET DIVE", "left": "WIND DASH ←", "right": "WIND DASH →",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
}

# Hammer poses: pivot rotation (radians, YXZ) + push = thrust distance. [windup, end] per direction.
const REST := {"x": -0.25, "y": -0.35, "z": 0.0, "push": 0.0}
const POSES := {
	"left": [{"x": -0.1, "y": -1.35, "z": -0.5, "push": 0.0}, {"x": -0.1, "y": 1.35, "z": 0.5, "push": 0.0}],
	"right": [{"x": -0.1, "y": 1.35, "z": 0.5, "push": 0.0}, {"x": -0.1, "y": -1.35, "z": -0.5, "push": 0.0}],
	"up": [{"x": -1.35, "y": 0.0, "z": 0.0, "push": 0.0}, {"x": 1.2, "y": 0.0, "z": 0.0, "push": 0.0}],
	"down": [{"x": 1.35, "y": 0.0, "z": 0.0, "push": 0.0}, {"x": -1.1, "y": 0.0, "z": 0.0, "push": 0.0}],
	"neutral": [{"x": -0.05, "y": 0.0, "z": 0.0, "push": -0.15}, {"x": -0.05, "y": 0.0, "z": 0.0, "push": 0.55}],
}


static func is_special(kind: String) -> bool:
	return kind.begins_with("special")


static func is_air(kind: String) -> bool:
	return kind.ends_with("Air")


## "normal" in the air → "normalAir"
static func move_kind(base: String, grounded: bool) -> String:
	return base if grounded else base + "Air"


## ---------- per-fighter lookups (fighter "hammer" = the original tables, untouched) ----------

static func attacks(fighter: String) -> Dictionary:
	if fighter == "bender":
		return Fighters.BEN_ATTACKS
	if fighter == "spiderguy":
		return Fighters.SPG_ATTACKS
	if fighter == "captain":
		return Fighters.CAP_ATTACKS
	if fighter == "cube":
		return Fighters.CUBE_ATTACKS
	if fighter == "gambler":
		return Fighters.GAM_ATTACKS
	return Fighters.WIZ_ATTACKS if fighter == "wizard" else ATTACKS


static func move(fighter: String, kind: String, dir: String) -> Dictionary:
	if fighter == "bender":
		return Fighters.BEN_MOVES[kind][dir]
	if fighter == "spiderguy":
		return Fighters.SPG_MOVES[kind][dir]
	if fighter == "captain":
		return Fighters.CAP_MOVES[kind][dir]
	if fighter == "cube":
		return Fighters.CUBE_MOVES[kind][dir]
	if fighter == "gambler":
		return Fighters.GAM_MOVES[kind][dir]
	return (Fighters.WIZ_MOVES if fighter == "wizard" else MOVES)[kind][dir]


## {windup, active, recover} for one move: its own "t" if it has one, else its kind's.
static func timing(fighter: String, kind: String, dir: String) -> Dictionary:
	var m := move(fighter, kind, dir)
	if m.has("t"):
		return {"windup": m.t[0], "active": m.t[1], "recover": m.t[2]}
	return attacks(fighter)[kind]


static func move_name(kind: String, dir: String, fighter := "hammer") -> String:
	return attacks(fighter)[kind][dir]


static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


static func lerp_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {"x": lerpf(a.x, b.x, t), "y": lerpf(a.y, b.y, t), "z": lerpf(a.z, b.z, t), "push": lerpf(a.push, b.push, t)}


## Which direction a drag of (x, y) pixels picks.
static func aim_dir(x: float, y: float) -> String:
	if Vector2(x, y).length() < AIM_DEAD:
		return "neutral"
	if absf(x) > absf(y):
		return "right" if x > 0.0 else "left"
	return "down" if y > 0.0 else "up"


# ---------- damage % and knockback ----------
#   kb speed = base + growth × damage% (after the hit). Higher % = flies farther.
#   kv = aerial knockback direction in the attacker's frame (f = forward, u = up, r = right)
const MOVES := {
	"normal": {
		"neutral": {"dmg": 3, "base": 4.5, "growth": 0.06},
		"up": {"dmg": 8, "base": 6.0, "growth": 0.13},
		"down": {"dmg": 9, "base": 5.5, "growth": 0.12},
		"left": {"dmg": 7, "base": 6.0, "growth": 0.12},
		"right": {"dmg": 7, "base": 6.0, "growth": 0.12},
	},
	"special": {
		"neutral": {"dmg": 10, "base": 8.0, "growth": 0.16},
		"up": {"dmg": 15, "base": 9.0, "growth": 0.21},
		"down": {"dmg": 16, "base": 8.5, "growth": 0.20},
		"left": {"dmg": 14, "base": 9.0, "growth": 0.20},
		"right": {"dmg": 14, "base": 9.0, "growth": 0.20},
	},
	"normalAir": {
		"neutral": {"dmg": 6, "base": 5.0, "growth": 0.09, "kv": {"f": 1.0, "u": 0.45}},
		"up": {"dmg": 7, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.15}},     # juggle them higher
		"down": {"dmg": 10, "base": 5.0, "growth": 0.14, "spike": true},              # the meteor: straight down
		"left": {"dmg": 8, "base": 6.0, "growth": 0.12, "kv": {"r": -1.0, "u": 0.3}},
		"right": {"dmg": 8, "base": 6.0, "growth": 0.12, "kv": {"r": 1.0, "u": 0.3}},
	},
	"specialAir": {
		"neutral": {"dmg": 9, "base": 7.5, "growth": 0.15, "kv": {"f": 1.0, "u": 0.6}},
		"up": {"dmg": 11, "base": 8.0, "growth": 0.17, "kv": {"u": 1.0, "f": 0.2}},
		"down": {"dmg": 14, "base": 7.0, "growth": 0.18, "spike": true},
		"left": {"dmg": 11, "base": 8.5, "growth": 0.18, "kv": {"r": -1.0, "u": 0.25}},
		"right": {"dmg": 11, "base": 8.5, "growth": 0.18, "kv": {"r": 1.0, "u": 0.25}},
	},
}


static func fwd_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


static func right_of(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


## Launch direction for a hit. yaw = the attacker's facing.
static func knock_dir(kind: String, dir: String, target: Body, yaw: float, fighter := "hammer") -> Vector3:
	var fwd := fwd_of(yaw)
	var right := right_of(yaw)
	var up := Vector3.UP
	var v := Vector3()
	var m: Dictionary = move(fighter, kind, dir)
	if m.get("spike", false):
		if target.grounded: v = up * 0.7 + fwd * 0.5      # can't spike into the floor: pop them
		else: v = up * -1.0 + fwd * 0.1
	elif m.has("kv"):
		var kv: Dictionary = m.kv
		v = fwd * kv.get("f", 0.0) + up * kv.get("u", 0.0) + right * kv.get("r", 0.0)
	elif dir == "up": v = up + fwd * 0.25
	elif dir == "down":
		if target.grounded: v = up * 0.75 + fwd * 0.55    # grounded: popped up & away
		else: v = up * -1.0 + fwd * 0.15                   # airborne: SPIKE
	elif dir == "left": v = right * -1.0 + up * 0.4
	elif dir == "right": v = right + up * 0.4
	else: v = fwd + up * 0.3
	return v.normalized()


## Land a hit: add damage, launch, stun. Returns the launch speed.
## `bonus` = extra % (the Bender's slung stones), or the charge 0-1 of a MASTER CAPTAIN GUY's ARC PISTOL bolt.
## `dmg_mult` = damage and knockback multiplier (RESTLESS GAMBLER's STRENGTH / JACKPOT buff; 1.0 for everyone else).
static func apply_hit(target: Body, kind: String, dir: String, yaw: float, fighter := "hammer", bonus := 0.0, dmg_mult := 1.0) -> float:
	if target.armored:                                 # MASTER CAPTAIN GUY is the one hit: armor + BARRIER (Kit)
		return Kit.armored_hit(target, kind, dir, yaw, fighter, bonus, dmg_mult)
	return hit_core(target, kind, dir, yaw, fighter, bonus, dmg_mult)


## The hit itself (everyone's rules). apply_hit wraps it for an armored target.
static func hit_core(target: Body, kind: String, dir: String, yaw: float, fighter := "hammer", bonus := 0.0, dmg_mult := 1.0) -> float:
	var m: Dictionary = move(fighter, kind, dir)
	if m.has("charge"):                                # MASTER CAPTAIN GUY's ARC PISTOL: scales with its charge
		return Kit.charged_hit(target, m, kind, dir, yaw, fighter, bonus)
	if m.has("elem"):                                  # the Bender's moves follow their element's rules (Kit)
		return Kit.elem_hit(target, m, kind, dir, yaw, fighter, bonus)
	if m.has("silk"):                                  # SPIDER-GUY's moves: webs, roots (Kit)
		return Kit.silk_hit(target, m, kind, dir, yaw, fighter)
	var dealt: float = float(m.dmg) * dmg_mult
	target.damage = minf(999.0, target.damage + dealt)
	if dmg_mult != 1.0:
		Kit.last_dealt = dealt
	var speed: float = (m.base + m.growth * target.damage) * dmg_mult
	if target.iced_t > 0.0 or target.brace_t > 0.0 or target.light:   # ice patch, STONESKIN, or a light SPIDER-GUY
		speed *= Kit.kb_scale(target)
	target.root_t = 0.0                                # any hit breaks a root
	target.slam = false
	target.vel = knock_dir(kind, dir, target, yaw, fighter) * speed
	if target.vel.y > 0.0:
		target.grounded = false
	target.hitstun = speed * 0.03
	target.used_up = false     # getting hit gives your recovery moves back
	target.used_side = false
	target.held_t = 0.0        # any hit breaks a grab (that's the combo: grab, then hit them out of it)
	return speed


## Does an attack from `att` (facing yaw/pitch) reach `tgt`? Shared by you, the bot and a LAN rival.
static func in_reach(att: Body, yaw: float, pitch: float, tgt: Body, kind: String, dir: String, fighter := "hammer") -> bool:
	if tgt.invuln > 0.0:
		return false
	var m := move(fighter, kind, dir)
	var hd := Vector2(tgt.pos.x - att.pos.x, tgt.pos.z - att.pos.z).length()
	var dy := tgt.pos.y - att.pos.y
	var shape: String = m.get("shape", "")
	if shape == "" and is_air(kind):
		shape = {"down": "below", "up": "above", "neutral": "spin"}.get(dir, "cone")
	if shape == "below": return hd < 1.9 and dy > -2.8 and dy < 0.8      # stomps and dives hit what's under you
	if shape == "above": return hd < 1.9 and dy > -0.4 and dy < 2.9      # flips and updrafts hit what's above you
	if shape == "spin": return hd < 2.3 and absf(dy) < 2.2               # spins hit all the way around
	if shape == "body": return hd < 1.5 and absf(dy) < 1.9               # dashes hit whoever you pass through
	if shape == "lunge": return hd < 1.9 and absf(dy) < 1.9              # ARC BLADE: the blade reaches a little wider
	var eye := att.pos + Vector3(0, Tune.EYE, 0)
	var to := tgt.pos + Vector3(0, 1.3, 0) - eye
	if to.length() > m.get("reach", 2.8):
		return false
	var fwd := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, -1)
	return to.normalized().dot(fwd) > cos(deg_to_rad(m.get("cone", 70.0)))


## While a recovery move winds up you hang in the air instead of sinking (if it still has its boost).
static func windup_fx(b: Body, kind: String, dir: String) -> void:
	if kind != "specialAir":
		return
	if (dir == "up" and not b.used_up) or ((dir == "left" or dir == "right") and not b.used_side):
		b.vel.y = maxf(b.vel.y, -1.5)


## Air specials move you: how you get back to the stage (or dive on someone).
## Runs once, when the swing goes active. UPDRAFT and WIND DASH boost once per trip into the air.
static func attack_fx(b: Body, kind: String, dir: String, yaw: float) -> void:
	if kind != "specialAir":
		return
	var fwd := fwd_of(yaw)
	var right := right_of(yaw)
	if dir == "up":
		if b.used_up: return
		b.used_up = true
		b.vel = Vector3(fwd.x * 3.0, 19.0, fwd.z * 3.0)
		b.grounded = false
	elif dir == "left" or dir == "right":
		if b.used_side: return
		b.used_side = true
		var s := 15.0 if dir == "right" else -15.0
		b.vel.x = right.x * s
		b.vel.z = right.z * s
		b.vel.y = maxf(b.vel.y, 2.5)
	elif dir == "down":
		b.vel.x *= 0.3
		b.vel.z *= 0.3
		b.vel.y = -24.0                                     # COMET DIVE
	else:
		b.vel.x *= 0.4
		b.vel.z *= 0.4
		b.vel.y = maxf(b.vel.y, 3.0)                        # AIR BURST hangs you in the air a beat
