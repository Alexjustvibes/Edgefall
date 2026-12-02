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

const ORDER := ["hammer", "wizard", "bender"]

# Movement stats per fighter (anything not listed uses the hammer's numbers in Tune).
# The Bender's wind gives him a little more air control (AIR_ACCEL is 22 for everyone else).
const STATS := {"bender": {"air_accel": 26.0}}

# name = menus and results, short = tight HUD spots
const INFO := {
	"hammer": {"name": "HAMMER", "short": "HAMMER", "blurb": "The all-rounder. Big swings, solid weight, honest reach."},
	"wizard": {"name": "WIZARD-RANGER", "short": "WIZARD", "blurb": "Dagger and tome in the left hand, a wand of spells in the right."},
	"bender": {"name": "THE BENDER", "short": "BENDER",
		"blurb": "Stone, rime, cinder and gust: four elements, one pair of hands. Curve your shots with the drag."},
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


# ---------- The Bender ----------
# One fighter, four elements. Left hand = normals, the focus hand (right, ringed by four element orbs) = specials.
# Every move belongs to an element ("elem"), and the elements bring their own rules (see Kit):
#   STONE  hits hard and flies slow. Bracing for a stone special = STONESKIN: half knockback taken.
#          Stone downcurves ROOT a grounded foe (jump, or get hit, to break it) and spike an airborne one.
#   RIME   (water/ice) quick shots whose fire rate RAMPS up as you chain them; the downcurve roots and
#          leaves an ICE PATCH: foes on it slide and take +20% knockback.
#   CINDER (fire) upcurves send foes straight up; every cinder hit SCORCHES them for 5 s, and a cinder
#          hit on a scorched foe SEARS for +3%.
#   GUST   (wind) fast and light, +30% knockback on airborne foes; the high-jump recovery, and a gust
#          slings your own QUARRY SHOT along your aim (faster, +3%).
# The drag direction picks the curve: tap = straight, ↑ = upcurve, ↓ = downcurve, ← → = sidecurve.
#
# Bender-only move keys (all read by Kit / projectiles):
#   elem   = "stone" | "rime" | "cinder" | "gust"
#   root   = s of root on a grounded foe (an airborne one is spiked instead)
#   ramp   = RIME DART: each chained shot comes out faster
#   brace  = STONESKIN while winding up    hop / dash / slam = movement specials    nohit = no melee hitbox
# Projectile shape "shot" options: speed, life, radius, lead, grav (drop), loft (lob), curve_up,
#   swing + cross (sidecurve: leaves `swing`° to the far side and bends back across your aim `cross` m out),
#   count + spread (a fan), aim "drop" (down and ahead), rock (looks like stone), sling (a gust can sling it),
#   patch (leaves an ice patch where it lands).

const BEN_ATTACKS := {
	"normal": {"neutral": "RIME DART", "up": "CINDER ARC", "down": "RIME ROOT", "left": "GUST PALM ←", "right": "GUST PALM →",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "QUARRY SHOT", "up": "GALE HOP", "down": "QUARRY PILLAR", "left": "CINDER CURVE ←", "right": "CINDER CURVE →",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "GUST RING", "up": "CINDER ARC", "down": "QUARRY DROP", "left": "SLEET FAN ←", "right": "SLEET FAN →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "QUARRY SHOT", "up": "GALE HOP", "down": "QUARRY SLAM", "left": "EMBER DASH ←", "right": "EMBER DASH →",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
	# side effects of moves (not on the compass): the GALE HOP takeoff gust and the QUARRY SLAM shockwave
	"fx": {"hop": "GALE HOP", "slam": "QUARRY SLAM", "neutral": "", "up": "", "down": "", "left": "", "right": "",
		"windup": 0.0, "active": 0.0, "recover": 0.0},
}

# QUARRY SHOT: a heavy stone along your aim. Slow (13 m/s, drops a little), hits hard. STONESKIN while you wind up.
const QUARRY_SHOT := {"dmg": 12, "base": 8.0, "growth": 0.17, "kv": {"f": 1.0, "u": 0.35}, "t": [0.26, 0.06, 0.30],
	"elem": "stone", "brace": true,
	"proj": {"shape": "shot", "hand": "wand", "speed": 13.0, "grav": 4.0, "life": 1.3, "radius": 0.6, "lead": 0.9,
		"rock": true, "sling": true, "kb_travel": true, "color": "#9a8468"}}
# GALE HOP: a high jump on a column of wind (once per trip into the air, the ground one counts). From the
# ground it also blasts a ring of wind that pushes anyone close away. His recovery.
const GALE_HOP := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.12, 0.08, 0.26], "elem": "gust", "nohit": true,
	"hop": {"up": 20.0, "fwd": 5.0}}
# QUARRY PILLAR: a pillar of stone erupts where your crosshair meets your floor (2-9 m out; aim level = 9 m)
# after a visible 0.3 s warning, launching them straight up. STONESKIN while you wind up.
const QUARRY_PILLAR := {"dmg": 11, "base": 9.0, "growth": 0.15, "kv": {"u": 1.0, "f": 0.05}, "t": [0.20, 0.06, 0.36],
	"elem": "stone", "brace": true,
	"proj": {"shape": "pillar", "hand": "wand", "min": 2.0, "max": 9.0, "delay": 0.30, "life": 0.25, "radius": 1.0,
		"height": 2.6, "color": "#8f7a5c"}}
# CINDER CURVE: a fire shot that leaves 24° to the far side and bends back across your crosshair ~7 m out.
const CINDER_CURVE_L := {"dmg": 9, "base": 6.5, "growth": 0.13, "kv": {"f": 1.0, "u": 0.35}, "t": [0.20, 0.06, 0.30],
	"elem": "cinder",
	"proj": {"shape": "shot", "hand": "wand", "speed": 19.0, "swing": 24.0, "cross": 7.0, "life": 0.75, "radius": 0.5,
		"kb_travel": true, "color": "#ff8a2a"}}
const CINDER_CURVE_R := CINDER_CURVE_L
# CINDER ARC: an upcurve. Fired along your aim, it bends sharply upward: an anti-air that sends them straight up.
const CINDER_ARC := {"dmg": 6, "base": 6.5, "growth": 0.11, "kv": {"u": 1.0}, "t": [0.10, 0.05, 0.22], "elem": "cinder",
	"proj": {"shape": "shot", "speed": 15.0, "curve_up": 40.0, "life": 0.42, "radius": 0.5, "lead": 0.3, "color": "#ff7a1a"}}

const BEN_MOVES := {
	"normal": {
		# RIME DART: a fast, light ice shot. Chain them and each comes out 10% faster (up to 3 stacks).
		"neutral": {"dmg": 3, "base": 4.0, "growth": 0.05, "kv": {"f": 1.0, "u": 0.2}, "t": [0.09, 0.04, 0.17],
			"elem": "rime", "ramp": true,
			"proj": {"shape": "shot", "speed": 32.0, "life": 0.38, "radius": 0.3, "lead": 0.6, "kb_travel": true, "color": "#bfefff"}},
		"up": CINDER_ARC,
		# RIME ROOT: the ice downcurve, lobbed (aim higher to throw it farther). Roots a grounded foe for 0.6 s
		# (no knockback), spikes an airborne one, and leaves a 3 s ICE PATCH where it lands.
		"down": {"dmg": 5, "base": 5.0, "growth": 0.10, "spike": true, "root": 0.6, "t": [0.12, 0.05, 0.24], "elem": "rime",
			"proj": {"shape": "shot", "speed": 17.0, "grav": 26.0, "life": 0.9, "radius": 0.45,
				"patch": {"radius": 1.8, "life": 3.0, "color": "#cfefff"}, "color": "#9fe6ff"}},
		# GUST PALM: a fast, wide swat of wind that bats them sideways.
		"left": {"dmg": 4, "base": 6.0, "growth": 0.10, "kv": {"r": -1.0, "u": 0.35}, "t": [0.06, 0.08, 0.20],
			"reach": 2.7, "cone": 70.0, "elem": "gust"},
		"right": {"dmg": 4, "base": 6.0, "growth": 0.10, "kv": {"r": 1.0, "u": 0.35}, "t": [0.06, 0.08, 0.20],
			"reach": 2.7, "cone": 70.0, "elem": "gust"},
	},
	"normalAir": {
		# GUST RING: a ring of wind all around you.
		"neutral": {"dmg": 5, "base": 5.0, "growth": 0.09, "kv": {"f": 1.0, "u": 0.5}, "t": [0.07, 0.10, 0.16],
			"shape": "spin", "elem": "gust"},
		"up": CINDER_ARC,
		# QUARRY DROP: a stone dropped down and ahead (the stone downcurve): spikes an airborne foe, roots a grounded one.
		"down": {"dmg": 9, "base": 5.0, "growth": 0.13, "spike": true, "root": 0.5, "t": [0.10, 0.05, 0.20], "elem": "stone",
			"proj": {"shape": "shot", "aim": "drop", "speed": 12.0, "grav": 20.0, "life": 0.6, "radius": 0.55,
				"rock": true, "color": "#8a7a66"}},
		# SLEET FAN: three ice shards fanned across your aim, knocking them toward the drag.
		"left": {"dmg": 3, "base": 5.0, "growth": 0.09, "kv": {"r": -1.0, "u": 0.3}, "t": [0.10, 0.05, 0.20], "elem": "rime",
			"proj": {"shape": "shot", "count": 3, "spread": 9.0, "speed": 24.0, "life": 0.3, "radius": 0.3, "color": "#cdf3ff"}},
		"right": {"dmg": 3, "base": 5.0, "growth": 0.09, "kv": {"r": 1.0, "u": 0.3}, "t": [0.10, 0.05, 0.20], "elem": "rime",
			"proj": {"shape": "shot", "count": 3, "spread": 9.0, "speed": 24.0, "life": 0.3, "radius": 0.3, "color": "#cdf3ff"}},
	},
	"special": {"neutral": QUARRY_SHOT, "up": GALE_HOP, "down": QUARRY_PILLAR, "left": CINDER_CURVE_L, "right": CINDER_CURVE_R},
	"specialAir": {
		"neutral": QUARRY_SHOT,
		"up": GALE_HOP,
		# QUARRY SLAM: dive straight down. Hit someone on the way = spike them (you hang there a beat, then fall);
		# hit the floor = a shockwave that throws anyone close up and away.
		"down": {"dmg": 9, "base": 6.0, "growth": 0.14, "spike": true, "t": [0.10, 0.10, 0.30], "elem": "stone",
			"nohit": true, "slam": {"speed": 26.0}},
		# EMBER DASH: a fiery dash to the drag side, slanted 35° forward so it also carries you home while you
		# face the stage (once per trip into the air). Hits anyone you pass through.
		"left": {"dmg": 6, "base": 6.5, "growth": 0.11, "kv": {"r": -1.0, "u": 0.4}, "t": [0.08, 0.22, 0.22],
			"shape": "body", "elem": "cinder", "dash": {"speed": 17.0, "up": 2.0, "time": 0.22, "fwd_deg": 35.0}},
		"right": {"dmg": 6, "base": 6.5, "growth": 0.11, "kv": {"r": 1.0, "u": 0.4}, "t": [0.08, 0.22, 0.22],
			"shape": "body", "elem": "cinder", "dash": {"speed": 17.0, "up": 2.0, "time": 0.22, "fwd_deg": 35.0}},
	},
	"fx": {
		# GALE HOP from the ground: a ring of wind at your feet pushes anyone close away
		"hop": {"dmg": 4, "base": 7.0, "growth": 0.06, "kv": {"f": 1.0, "u": 0.6}, "elem": "gust",
			"proj": {"shape": "burst", "up": 0.4, "life": 0.12, "radius": 2.2, "kb_away": true, "color": "#d8f5e6"}},
		# QUARRY SLAM hitting the floor: a shockwave
		"slam": {"dmg": 6, "base": 7.0, "growth": 0.10, "kv": {"f": 1.0, "u": 0.7}, "elem": "stone",
			"proj": {"shape": "burst", "up": 0.3, "life": 0.14, "radius": 2.6, "kb_away": true, "color": "#b89b72"}},
	},
}

# Left-hand poses (open palm pushes and swats) and the focus hand (right) poses.
const BEN_REST := {"x": -0.15, "y": 0.2, "z": 0.0, "push": 0.0}
const BEN_POSES := {
	"neutral": [{"x": -0.05, "y": 0.1, "z": 0.0, "push": -0.1}, {"x": -0.02, "y": 0.04, "z": 0.0, "push": 0.38}],  # dart flick
	"left": [{"x": -0.1, "y": -0.9, "z": -0.3, "push": 0.05}, {"x": -0.1, "y": 1.0, "z": 0.4, "push": 0.08}],      # gust swat
	"right": [{"x": -0.1, "y": 1.0, "z": 0.4, "push": 0.05}, {"x": -0.1, "y": -0.9, "z": -0.3, "push": 0.08}],
	"up": [{"x": -0.5, "y": 0.1, "z": 0.0, "push": -0.05}, {"x": 0.95, "y": 0.05, "z": 0.0, "push": 0.2}],          # scoop up
	"down": [{"x": 0.45, "y": 0.1, "z": 0.0, "push": 0.0}, {"x": -0.5, "y": 0.05, "z": 0.0, "push": 0.14}],         # lob down
}
const BEN_FOCUS_REST := WAND_REST
const BEN_FOCUS_POSES := WAND_POSES
# The element orb colours (first-person rig, split-screen body, projectiles)
const ELEM_COLOR := {"stone": "#9a7a55", "rime": "#9fe6ff", "cinder": "#ff7a1a", "gust": "#d8f5e6"}
