class_name Fighters
## The roster. Each fighter = names + timings + damage/knockback per move + first-person poses.
## The hammer's data lives in Combat (unchanged since the browser prototype); the Wizard's lives here.
##
## Per-move options (all optional, the hammer uses none of them):
##   t      = [windup, active, recover] for this move only (otherwise the move kind's timing)
##   reach  = hit distance in m (default 2.8)      cone  = hit cone half-angle in degrees (default 70)
##   shape  = "cone" | "spin" | "below" | "above" (default: what the hammer's move of that slot does)
##   tool   = which prop the left hand shows: "dagger" | "tome" | "palm"
##   todo   = "MQ2"/"MQ3"/… : the move is named and animates, but doesn't hit until that checkpoint

const ORDER := ["hammer", "wizard"]

# Movement stats per fighter (anything not listed uses the hammer's numbers in Tune).
const STATS := {}

const INFO := {
	"hammer": {"name": "HAMMER", "blurb": "The all-rounder. Big swings, solid weight, honest reach."},
	"wizard": {"name": "WIZARD-RANGER", "blurb": "Dagger and tome in the left hand, a wand of spells in the right."},
}

# ---------- the Wizard-Ranger ----------
# Left hand = normals (dagger, tome, palm spells). Wand (right hand) = specials.

const WIZ_ATTACKS := {
	"normal": {"neutral": "DAGGER STAB", "up": "FIREBALL", "down": "ICICLES", "left": "TOME SMACK ←", "right": "TOME SMACK →",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "WATER STREAM", "up": "BLAST-OFF", "down": "GRASPING HAND", "left": "THUNDER BALL", "right": "MAGIC MISSILE",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "ARCANE POP", "up": "MANA BURST", "down": "MANA SHOT", "left": "RIPPLING FIRE ←", "right": "RIPPLING FIRE →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "WATER STREAM", "up": "BLAST-OFF", "down": "GRASPING HAND", "left": "THUNDER BALL", "right": "MAGIC MISSILE",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
	"throw": {"neutral": "HAND THROW", "up": "HAND THROW ↑", "down": "HAND SLAM ↓", "left": "HAND THROW ←", "right": "HAND THROW →",
		"windup": 0.0, "active": 0.0, "recover": 0.2},
}

# ---------- wand specials (the same on the ground and in the air) ----------
# WATER STREAM: a fast, long-range jet along your aim that pushes them back
const WATER_STREAM := {"dmg": 5, "base": 6.5, "growth": 0.07, "kv": {"f": 1.0, "u": 0.25}, "t": [0.18, 0.10, 0.28],
	"proj": {"shape": "stream", "hand": "wand", "speed": 32.0, "life": 0.32, "radius": 0.45, "color": "#5cc8ff"}}
# THUNDER BALL: drifts slowly along your aim and hangs around for ages (cast as many as you like)
const THUNDER_BALL := {"dmg": 10, "base": 7.0, "growth": 0.14, "kv": {"f": 0.8, "u": 0.6}, "t": [0.22, 0.08, 0.30],
	"proj": {"shape": "orb", "hand": "wand", "speed": 3.0, "life": 4.0, "radius": 0.7, "lead": 1.5, "kb_travel": true,
		"color": "#bfe4ff"}}
# MAGIC MISSILE: homes in, but slower than walking (8) or sprinting (12), so it can be dodged (cast as many as you like).
# It bounces off the ground once.
const MAGIC_MISSILE := {"dmg": 9, "base": 7.0, "growth": 0.13, "kv": {"f": 1.0, "u": 0.4}, "t": [0.20, 0.08, 0.30],
	"proj": {"shape": "homing", "hand": "wand", "speed": 7.0, "turn": 2.4, "life": 3.0, "radius": 0.45, "lead": 0.8, "bounces": 1,
		"kb_travel": true, "color": "#e27bff"}}
# BLAST-OFF: an explosion at your feet launches you like a missile wherever the camera points (your recovery)
const BLAST_OFF := {"dmg": 6, "base": 7.0, "growth": 0.08, "kv": {"u": 1.0, "f": 0.2}, "t": [0.20, 0.10, 0.25],
	"proj": {"shape": "burst", "up": 0.5, "life": 0.12, "radius": 1.5, "color": "#ffb35a"},
	"blast": {"speed": 22.0, "time": 0.35}}
# GRASPING HAND: targets your opponent. A glowing mark follows them across the stage; after a short delay
# a hand erupts up out of the stage under them and reaches them, even in the air. Counterplay: be off the
# stage when it erupts (no ground = it fizzles), or hit the Wizard during the startup (cancels it).
# Caught = held for up to 1 s: hit them out of it, or throw them (special + drag).
const GRASPING_HAND := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.18, 0.10, 0.30],
	"proj": {"shape": "grab", "hand": "wand", "delay": 0.32, "rise": 0.12, "life": 0.22, "radius": 0.9,
		"reach": 12.0, "hold": 1.0, "color": "#b98cff"}}

const WIZ_MOVES := {
	"normal": {
		"neutral": {"dmg": 4, "base": 4.5, "growth": 0.07, "t": [0.07, 0.10, 0.14], "reach": 2.4, "cone": 40.0, "tool": "dagger"},
		"left": {"dmg": 5, "base": 5.0, "growth": 0.09, "t": [0.05, 0.08, 0.24], "reach": 2.5, "cone": 75.0, "tool": "tome"},
		"right": {"dmg": 5, "base": 5.0, "growth": 0.09, "t": [0.05, 0.08, 0.24], "reach": 2.5, "cone": 75.0, "tool": "tome"},
		# FIREBALL: short range, launched up at 70° in your facing: an anti-air
		"up": {"dmg": 8, "base": 6.5, "growth": 0.12, "kv": {"u": 1.0, "f": 0.45}, "t": [0.12, 0.06, 0.22], "tool": "palm",
			"proj": {"shape": "ball", "angle": 70.0, "speed": 16.0, "life": 0.35, "radius": 0.55, "color": "#ff7a1a"}},
		# ICICLES: a ring of ice erupts from the ground 2.2 m ahead after a short delay
		"down": {"dmg": 9, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.2}, "t": [0.14, 0.06, 0.24], "tool": "palm",
			"proj": {"shape": "icicles", "ahead": 2.2, "delay": 0.06, "life": 0.22, "radius": 1.1, "height": 2.0, "color": "#bfe9ff"}},
	},
	"normalAir": {
		# ARCANE POP: a ranged poke, a little explosion 3.2 m out along your aim
		"neutral": {"dmg": 5, "base": 4.5, "growth": 0.08, "kv": {"f": 1.0, "u": 0.35}, "t": [0.07, 0.06, 0.16], "tool": "palm",
			"proj": {"shape": "burst", "dist": 3.2, "life": 0.1, "radius": 0.8, "color": "#c49bff"}},
		# MANA BURST: a short blast just above your head that pops them upward
		"up": {"dmg": 7, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.1}, "t": [0.07, 0.06, 0.16], "tool": "palm",
			"proj": {"shape": "burst", "up": 2.4, "ahead": 0.4, "life": 0.12, "radius": 1.1, "color": "#9d8cff"}},
		# MANA SHOT: a bolt fired straight down that spikes; the recoil pushes you forward and floats you briefly
		"down": {"dmg": 9, "base": 5.0, "growth": 0.13, "spike": true, "t": [0.08, 0.06, 0.18], "tool": "palm",
			"self": {"fwd": 5.0, "up": 1.5, "hover": 0.4},
			"proj": {"shape": "ball", "aim": "down", "speed": 22.0, "life": 0.4, "radius": 0.5, "color": "#7a6cff"}},
		# RIPPLING FIRE: a wave of flame along your aim, longer range, knocks them sideways
		"left": {"dmg": 8, "base": 6.0, "growth": 0.12, "kv": {"r": -1.0, "u": 0.3}, "t": [0.12, 0.06, 0.22], "tool": "palm",
			"proj": {"shape": "wave", "speed": 15.0, "life": 0.42, "radius": 0.75, "wobble": 0.35, "color": "#ff9a3c"}},
		"right": {"dmg": 8, "base": 6.0, "growth": 0.12, "kv": {"r": 1.0, "u": 0.3}, "t": [0.12, 0.06, 0.22], "tool": "palm",
			"proj": {"shape": "wave", "speed": 15.0, "life": 0.42, "radius": 0.75, "wobble": 0.35, "color": "#ff9a3c"}},
	},
	"special": {"neutral": WATER_STREAM, "up": BLAST_OFF, "down": GRASPING_HAND, "left": THUNDER_BALL, "right": MAGIC_MISSILE},
	# throws from the GRASPING HAND (right click + drag while holding)
	"throw": {
		"neutral": {"dmg": 7, "base": 8.0, "growth": 0.15, "kv": {"f": 1.0, "u": 0.45}},
		"up": {"dmg": 7, "base": 8.5, "growth": 0.16, "kv": {"u": 1.0, "f": 0.15}},
		"down": {"dmg": 8, "base": 7.0, "growth": 0.15, "spike": true},
		"left": {"dmg": 7, "base": 8.5, "growth": 0.16, "kv": {"r": -1.0, "u": 0.35}},
		"right": {"dmg": 7, "base": 8.5, "growth": 0.16, "kv": {"r": 1.0, "u": 0.35}},
	},
	"specialAir": {"neutral": WATER_STREAM, "up": BLAST_OFF, "down": GRASPING_HAND, "left": THUNDER_BALL, "right": MAGIC_MISSILE},
}

# Left-hand poses: [windup, end] per direction (pivot rotation in radians + push = thrust).
const WIZ_REST := {"x": -0.15, "y": 0.2, "z": 0.0, "push": 0.0}
const WIZ_POSES := {
	"neutral": [{"x": -0.05, "y": 0.12, "z": 0.0, "push": -0.12}, {"x": -0.02, "y": 0.04, "z": 0.0, "push": 0.42}],   # stab
	"left": [{"x": -0.1, "y": -0.95, "z": -0.35, "push": 0.05}, {"x": -0.1, "y": 1.05, "z": 0.4, "push": 0.05}],     # tome swat
	"right": [{"x": -0.1, "y": 1.05, "z": 0.4, "push": 0.05}, {"x": -0.1, "y": -0.95, "z": -0.35, "push": 0.05}],
	"up": [{"x": -0.5, "y": 0.1, "z": 0.0, "push": -0.05}, {"x": 1.0, "y": 0.05, "z": 0.0, "push": 0.2}],            # palm up-throw
	"down": [{"x": 0.45, "y": 0.1, "z": 0.0, "push": 0.0}, {"x": -0.55, "y": 0.05, "z": 0.0, "push": 0.12}],        # palm slam
}
# The wand (right hand) just thrusts and glows for every special in MQ1.
const WAND_REST := {"x": -0.2, "y": -0.15, "z": 0.0, "push": 0.0}
const WAND_POSES := {
	"neutral": [{"x": -0.1, "y": 0.0, "z": 0.0, "push": -0.1}, {"x": 0.05, "y": 0.0, "z": 0.0, "push": 0.3}],
	"left": [{"x": -0.1, "y": 0.3, "z": 0.2, "push": -0.05}, {"x": 0.0, "y": -0.2, "z": -0.1, "push": 0.25}],
	"right": [{"x": -0.1, "y": -0.4, "z": -0.2, "push": -0.05}, {"x": 0.0, "y": 0.1, "z": 0.1, "push": 0.25}],
	"up": [{"x": -0.6, "y": 0.0, "z": 0.0, "push": 0.0}, {"x": 0.9, "y": 0.0, "z": 0.0, "push": 0.15}],
	"down": [{"x": 0.6, "y": 0.0, "z": 0.0, "push": 0.0}, {"x": -0.8, "y": 0.0, "z": 0.0, "push": 0.1}],
}
