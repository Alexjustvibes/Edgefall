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

const ORDER := ["hammer", "wizard", "bender", "spiderguy", "captain", "cube", "gambler"]

# Movement stats per fighter (anything not listed uses the hammer's numbers in Tune).
# The Bender's wind gives him a little more air control (AIR_ACCEL is 22 for everyone else).
# SPIDER-GUY is quick on his feet and steers hard in the air. MASTER CAPTAIN GUY is heavy: a bit slower.
# CUBE GUY is a middleweight: a touch slower than the hammer on his feet.
# RESTLESS GAMBLER is sleek and brisk, with a slot-machine speed buff on top.
const STATS := {"bender": {"air_accel": 26.0}, "spiderguy": {"walk": 8.6, "sprint": 12.6, "air_accel": 30.0},
	"captain": {"walk": 7.6, "sprint": 11.4, "air_accel": 20.0}, "cube": {"walk": 7.8, "sprint": 11.8, "air_accel": 21.0},
	"gambler": {"walk": 8.3, "sprint": 12.4, "air_accel": 25.0}}

# name = menus and results, short = tight HUD spots
const INFO := {
	"hammer": {"name": "HAMMER", "short": "HAMMER", "blurb": "The all-rounder. Big swings, solid weight, honest reach."},
	"wizard": {"name": "WIZARD-RANGER", "short": "WIZARD", "blurb": "Dagger and tome in the left hand, a wand of spells in the right."},
	"bender": {"name": "THE BENDER", "short": "BENDER",
		"blurb": "Stone, rime, cinder and gust: four elements, one pair of hands. Curve your shots with the drag."},
	"spiderguy": {"name": "SPIDER-GUY", "short": "SPIDER-GUY",
		"blurb": "A light, quick acrobat with silk lines: snare, reel them in, zip to the ledge. A hunch warns him of hits."},
	"captain": {"name": "MASTER CAPTAIN GUY", "short": "CAPTAIN",
		"blurb": "An armored super-soldier: burst carbine, charged arc pistol, grenades, an arc blade. A barrier soaks hits."},
	"cube": {"name": "CUBE GUY", "short": "CUBE",
		"blurb": "A blocky builder-brawler: places solid cubes for cover and footing, burrows, and drops like a ton of bricks."},
	"gambler": {"name": "RESTLESS GAMBLER", "short": "GAMBLER",
		"blurb": "Three cards in his left fist, a lucky die in his right. Spin the slots for buffs, drop a roulette table, or test your luck."},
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


# ---------- SPIDER-GUY ----------
# A light, quick acrobat. The left hand throws silk (SILK SHOT, SNARE NET); his feet do the melee (kicks);
# the right wrist's silk spinner fires the specials (REEL-IN, TETHER ZIP, TRIPLINE, LOOP SWING, SILK DROP).
# Every SPIDER-GUY move has "silk": true, so its hit goes through Kit.silk_hit. His rules (see Kit):
#   WEBBED  "web"  = s of slow on the target (walk/air speed and acceleration ×0.6). Not a stun.
#   ROOT    "root" = s of root on a grounded foe (the Bender's rules: never blocks attacks, jump/hit breaks it)
#   YANK    "yank" = pulls the foe to `stop` m in front of you in a short hop (REEL-IN)
#   zip / swing / dive = movement specials (TETHER ZIP, LOOP SWING, DIVE KICK)
#   LIGHT   he takes ×1.08 knockback.   CLING  hold toward a stage wall in the air: cling, jump off.
#   HUNCH   a passive sense: a tell when a hit is about to land, plus an auto-sidestep once every 8 s.

const SPG_ATTACKS := {
	"normal": {"neutral": "SILK SHOT", "up": "HANDSPRING KICK", "down": "SNARE NET", "left": "WHIP KICK ←", "right": "WHIP KICK →",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "REEL-IN", "up": "TETHER ZIP", "down": "TRIPLINE", "left": "LOOP SWING ←", "right": "LOOP SWING →",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "CORKSCREW KICK", "up": "FLIP KICK", "down": "DIVE KICK", "left": "SCISSOR KICK ←", "right": "SCISSOR KICK →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "REEL-IN", "up": "TETHER ZIP", "down": "SILK DROP", "left": "LOOP SWING ←", "right": "LOOP SWING →",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
}

# REEL-IN: a fast silk line along your aim (~12 m). On a hit it YANKS them to 1.8 m in front of you in a
# short hop (~0.4 s); the tug's hitstun is only 0.25 s, so they can act before they land: a set-up, not a lock.
# Same on the ground and in the air.
const REEL_IN := {"dmg": 4, "base": 4.0, "growth": 0.0, "kv": {"f": -1.0, "u": 0.3}, "t": [0.14, 0.06, 0.22], "silk": true,
	"yank": {"stop": 1.8, "up": 5.0},
	"proj": {"shape": "shot", "hand": "wand", "speed": 36.0, "life": 0.34, "radius": 0.35, "lead": 0.5, "silk": true,
		"tether": true, "color": "#7ff0e0"}}
# TETHER ZIP: a silk line to a point along your aim; it prefers a ledge or the top of a platform (see Kit.zip_anchor)
# and reels you to it. Once per trip into the air (a ground zip counts). His recovery.
const TETHER_ZIP := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.12, 0.06, 0.24], "silk": true, "nohit": true, "zip": true}
# LOOP SWING: a pendulum swing to the drag side (slanted forward): dips, then rises, ~6 m along. Kicks anyone
# you swing through. The boost is once per trip into the air (a ground swing counts).
const LOOP_SWING_L := {"dmg": 9, "base": 8.0, "growth": 0.175, "kv": {"r": -1.0, "u": 0.5, "f": 0.2}, "t": [0.08, 0.40, 0.20],
	"shape": "body", "silk": true, "swing": true}
const LOOP_SWING_R := {"dmg": 9, "base": 8.0, "growth": 0.175, "kv": {"r": 1.0, "u": 0.5, "f": 0.2}, "t": [0.08, 0.40, 0.20],
	"shape": "body", "silk": true, "swing": true}

const SPG_MOVES := {
	"normal": {
		# SILK SHOT: a quick glob of silk along your aim (~10 m). WEBS them (slowed 1.2 s); barely moves them.
		"neutral": {"dmg": 2, "base": 3.0, "growth": 0.04, "kv": {"f": 1.0, "u": 0.1}, "t": [0.06, 0.04, 0.14], "silk": true,
			"web": 1.2,
			"proj": {"shape": "shot", "speed": 30.0, "life": 0.34, "radius": 0.3, "lead": 0.5, "kb_travel": true, "silk": true,
				"color": "#e8fff9"}},
		# HANDSPRING KICK: flip onto your hands and kick straight up. Anti-air (hits above and right next to you).
		"up": {"dmg": 7, "base": 6.5, "growth": 0.13, "kv": {"u": 1.0, "f": 0.2}, "t": [0.07, 0.10, 0.18], "shape": "above",
			"silk": true},
		# SNARE NET: a lobbed net (aim higher to throw farther). Grounded foe: ROOTED 0.5 s and webbed.
		# Airborne foe: knocked down a little and webbed.
		"down": {"dmg": 4, "base": 4.0, "growth": 0.08, "spike": true, "root": 0.5, "web": 1.0, "t": [0.12, 0.05, 0.26],
			"silk": true,
			"proj": {"shape": "shot", "speed": 16.0, "grav": 22.0, "life": 0.9, "radius": 0.8, "silk": true, "net": true,
				"color": "#dff7f2"}},
		# WHIP KICK: a wide spinning roundhouse that sends them toward the drag side.
		"left": {"dmg": 7, "base": 7.5, "growth": 0.16, "kv": {"r": -1.0, "u": 0.35}, "t": [0.06, 0.08, 0.20],
			"reach": 2.6, "cone": 70.0, "silk": true},
		"right": {"dmg": 7, "base": 7.5, "growth": 0.16, "kv": {"r": 1.0, "u": 0.35}, "t": [0.06, 0.08, 0.20],
			"reach": 2.6, "cone": 70.0, "silk": true},
	},
	"normalAir": {
		# CORKSCREW KICK: a spinning kick all around you.
		"neutral": {"dmg": 5, "base": 5.0, "growth": 0.09, "kv": {"f": 1.0, "u": 0.5}, "t": [0.07, 0.10, 0.16], "shape": "spin",
			"silk": true},
		# FLIP KICK: a backflip kick that pops them upward.
		"up": {"dmg": 6, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.15}, "t": [0.07, 0.08, 0.18], "shape": "above",
			"silk": true},
		# DIVE KICK: dive down and forward (12 m/s ahead, 18 m/s down), kicking whoever you pass: spikes in the air.
		"down": {"dmg": 8, "base": 5.0, "growth": 0.13, "spike": true, "t": [0.08, 0.28, 0.22], "shape": "body", "silk": true,
			"dive": {"fwd": 12.0, "down": 18.0}},
		# SCISSOR KICK: a sideways scissor kick toward the drag side.
		"left": {"dmg": 5, "base": 5.5, "growth": 0.11, "kv": {"r": -1.0, "u": 0.3}, "t": [0.06, 0.10, 0.18],
			"reach": 2.6, "cone": 65.0, "silk": true},
		"right": {"dmg": 5, "base": 5.5, "growth": 0.11, "kv": {"r": 1.0, "u": 0.3}, "t": [0.06, 0.10, 0.18],
			"reach": 2.6, "cone": 65.0, "silk": true},
	},
	"special": {
		"neutral": REEL_IN,
		"up": TETHER_ZIP,
		# TRIPLINE: a silk trap strung on the floor where your crosshair meets it (2-8 m out; level aim = 8 m).
		# Arms after 0.35 s (visible), lasts 5 s, one at a time. The first grounded foe to step in is ROOTED 0.6 s
		# and webbed. Fizzles past the edge.
		"down": {"dmg": 3, "base": 3.0, "growth": 0.0, "root": 0.6, "web": 1.5, "kv": {"u": 1.0}, "t": [0.16, 0.06, 0.30],
			"silk": true,
			"proj": {"shape": "trap", "hand": "wand", "min": 2.0, "max": 8.0, "delay": 0.35, "life": 5.0, "radius": 1.0,
				"max_alive": 1, "color": "#7ff0e0"}},
		"left": LOOP_SWING_L,
		"right": LOOP_SWING_R,
	},
	"specialAir": {
		"neutral": REEL_IN,
		"up": TETHER_ZIP,
		# SILK DROP: a net flung down and ahead: spikes an airborne foe, roots a grounded one (0.5 s). Webs either way.
		"down": {"dmg": 6, "base": 5.0, "growth": 0.12, "spike": true, "root": 0.5, "web": 1.0, "t": [0.10, 0.05, 0.22],
			"silk": true,
			"proj": {"shape": "shot", "hand": "wand", "aim": "drop", "speed": 14.0, "grav": 20.0, "life": 0.6, "radius": 0.7,
				"silk": true, "net": true, "color": "#dff7f2"}},
		"left": LOOP_SWING_L,
		"right": LOOP_SWING_R,
	},
}

# Left hand (silk throws, a guard pose for the kicks) and the right wrist's silk spinner.
const SPG_REST := {"x": -0.15, "y": 0.2, "z": 0.0, "push": 0.0}
const SPG_POSES := {
	"neutral": [{"x": -0.05, "y": 0.1, "z": 0.0, "push": -0.1}, {"x": -0.02, "y": 0.04, "z": 0.0, "push": 0.4}],    # flick
	"left": [{"x": -0.2, "y": -0.8, "z": -0.4, "push": 0.0}, {"x": -0.2, "y": 0.9, "z": 0.5, "push": 0.05}],      # guard swing
	"right": [{"x": -0.2, "y": 0.9, "z": 0.5, "push": 0.0}, {"x": -0.2, "y": -0.8, "z": -0.4, "push": 0.05}],
	"up": [{"x": -0.6, "y": 0.1, "z": 0.0, "push": -0.05}, {"x": 1.0, "y": 0.05, "z": 0.0, "push": 0.15}],
	"down": [{"x": 0.5, "y": 0.1, "z": 0.0, "push": 0.0}, {"x": -0.5, "y": 0.05, "z": 0.0, "push": 0.14}],
}
const SPG_SPINNER_REST := WAND_REST
const SPG_SPINNER_POSES := WAND_POSES
# His palette: charcoal suit, teal accents (gloves, wrist spinners, goggles)
const SPG_SUIT := "#2a2e35"
const SPG_TEAL := "#22c4b0"


# ---------- MASTER CAPTAIN GUY ----------
# An armored super-soldier. Heavy (×0.95 knockback taken), a little slower on his feet and in the air, good
# damage per hit. The left hand works a compact carbine (BURST CARBINE, the rifle-butt STOCK moves, the TUMBLE
# FRAG); the right hand holds the ARC PISTOL, which fires the specials. A recharging BARRIER soaks half of the
# damage he takes and cuts knockback while it has charge (exact rules in Kit). No stuns anywhere.
# Captain-only move keys (read by Kit / projectiles; nobody else's moves have them):
#   charge  = ARC PISTOL: power grows with how long the aim was held (dmg/base/growth → *_max at full charge)
#   hop     = THRUST HOP (boost jump)   dash = THRUST DODGE (air dash with a short evasion)
#   lunge   = ARC BLADE (a forward dash slash)   slam = ORBITAL DROP (the Bender's slam rules, its own numbers)
# Projectile shapes: "shot" with burst + gap (three rounds in quick succession), "frag" (bounces, fixed fuse,
# area blast) and "cling" (sticks to the foe or the floor, then goes off after a fixed delay).

const CAP_ATTACKS := {
	"normal": {"neutral": "BURST CARBINE", "up": "STOCK LIFT", "down": "TUMBLE FRAG", "left": "STOCK SMASH ←", "right": "STOCK SMASH →",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "ARC PISTOL", "up": "THRUST HOP", "down": "CLING CHARGE", "left": "ARC BLADE ←", "right": "ARC BLADE →",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "BURST CARBINE", "up": "STOCK LIFT", "down": "TUMBLE FRAG", "left": "STOCK SMASH ←", "right": "STOCK SMASH →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "ARC PISTOL", "up": "THRUST HOP", "down": "ORBITAL DROP", "left": "THRUST DODGE ←", "right": "THRUST DODGE →",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
	# a side effect (not on the compass): the ORBITAL DROP shockwave
	"fx": {"slam": "ORBITAL DROP", "neutral": "", "up": "", "down": "", "left": "", "right": "",
		"windup": 0.0, "active": 0.0, "recover": 0.0},
}

# BURST CARBINE: three small fast rounds, 0.08 s apart, along your aim (~12 m). No hitscan: each round flies.
const BURST_CARBINE := {"dmg": 3, "base": 3.5, "growth": 0.05, "kv": {"f": 1.0, "u": 0.2}, "t": [0.08, 0.05, 0.26],
	"proj": {"shape": "shot", "speed": 34.0, "life": 0.36, "radius": 0.22, "lead": 0.5, "kb_travel": true,
		"burst": 3, "gap": 0.08, "color": "#ffd9a0"}}
# ARC PISTOL: a slow bolt whose power grows with how long you held the aim (full at Kit.CHARGE_FULL s).
const ARC_PISTOL := {"dmg": 4, "dmg_max": 12, "base": 4.5, "base_max": 8.5, "growth": 0.06, "growth_max": 0.19,
	"kv": {"f": 1.0, "u": 0.35}, "t": [0.16, 0.05, 0.28], "charge": true,
	"proj": {"shape": "shot", "hand": "wand", "speed": 16.0, "life": 0.9, "radius": 0.3, "radius_max": 0.6, "lead": 0.6,
		"kb_travel": true, "color": "#7fd4ff"}}
# THRUST HOP: a boost jump (up and a little forward). Once per trip into the air (a ground hop counts).
const THRUST_HOP := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.10, 0.06, 0.24], "nohit": true,
	"hop": {"up": 18.5, "fwd": 6.0}}
# ARC BLADE: a forward lunge (15 m/s for 0.22 s, ~3.3 m) with an energy blade; knocks them toward the drag side.
const ARC_BLADE_L := {"dmg": 12, "base": 8.5, "growth": 0.17, "kv": {"r": -1.0, "u": 0.35, "f": 0.3}, "t": [0.12, 0.22, 0.26],
	"shape": "lunge", "lunge": {"speed": 15.0, "time": 0.22}}
const ARC_BLADE_R := {"dmg": 12, "base": 8.5, "growth": 0.17, "kv": {"r": 1.0, "u": 0.35, "f": 0.3}, "t": [0.12, 0.22, 0.26],
	"shape": "lunge", "lunge": {"speed": 15.0, "time": 0.22}}
# THRUST DODGE: an air dash to the drag side, slanted 40° forward, a little lift, 0.15 s of evasion.
# Once per trip into the air.
const THRUST_DODGE_L := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.06, 0.28, 0.22], "nohit": true,
	"dash": {"speed": 18.0, "up": 3.0, "time": 0.28, "fwd_deg": 40.0, "evade": 0.15}}
const THRUST_DODGE_R := THRUST_DODGE_L
# TUMBLE FRAG: lobbed along your aim; bounces on the stage and goes off 1.2 s after the throw (area blast).
const TUMBLE_FRAG := {"dmg": 11, "base": 7.5, "growth": 0.16, "kv": {"f": 1.0, "u": 0.7}, "t": [0.14, 0.05, 0.30],
	"proj": {"shape": "frag", "speed": 15.0, "grav": 22.0, "life": 1.2, "fuse": 1.2, "radius": 0.25, "blast": 2.6,
		"bounce": 0.4, "keep": 0.6, "max_alive": 2, "color": "#ff8a2a"}}
# STOCK SMASH: the heavy rifle-butt swing: slow, strong, close. Sends them toward the drag side.
const STOCK_SMASH_L := {"dmg": 10, "base": 7.5, "growth": 0.17, "kv": {"r": -1.0, "u": 0.35}, "t": [0.16, 0.08, 0.26],
	"reach": 2.5, "cone": 60.0}
const STOCK_SMASH_R := {"dmg": 10, "base": 7.5, "growth": 0.17, "kv": {"r": 1.0, "u": 0.35}, "t": [0.16, 0.08, 0.26],
	"reach": 2.5, "cone": 60.0}

const CAP_MOVES := {
	"normal": {
		"neutral": BURST_CARBINE,
		# STOCK LIFT: a rising rifle-butt jab: hits right above / next to you. Anti-air.
		"up": {"dmg": 8, "base": 6.5, "growth": 0.12, "kv": {"u": 1.0, "f": 0.2}, "t": [0.10, 0.08, 0.22], "shape": "above"},
		"down": TUMBLE_FRAG,
		"left": STOCK_SMASH_L,
		"right": STOCK_SMASH_R,
	},
	"normalAir": {
		"neutral": BURST_CARBINE,
		"up": {"dmg": 7, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.15}, "t": [0.08, 0.08, 0.18], "shape": "above"},
		"down": TUMBLE_FRAG,
		"left": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"r": -1.0, "u": 0.3}, "t": [0.10, 0.08, 0.20], "reach": 2.5, "cone": 60.0},
		"right": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"r": 1.0, "u": 0.3}, "t": [0.10, 0.08, 0.20], "reach": 2.5, "cone": 60.0},
	},
	"special": {
		"neutral": ARC_PISTOL,
		"up": THRUST_HOP,
		# CLING CHARGE: thrown along your aim (17 m/s, drops). Touch the foe = it sticks to them and goes off 0.9 s
		# later (always hits them, unless they're evading then). Touch the floor/wall = it sticks there and goes
		# off 0.9 s later (2 m blast). Never touches anything = it goes off when its 1.2 s flight ends.
		"down": {"dmg": 12, "base": 8.0, "growth": 0.17, "kv": {"f": 1.0, "u": 0.6}, "t": [0.16, 0.05, 0.32],
			"proj": {"shape": "cling", "hand": "wand", "speed": 17.0, "grav": 18.0, "life": 1.2, "fuse": 0.9, "radius": 0.3,
				"blast": 2.0, "max_alive": 1, "color": "#9fe8ff"}},
		"left": ARC_BLADE_L,
		"right": ARC_BLADE_R,
	},
	"specialAir": {
		"neutral": ARC_PISTOL,
		"up": THRUST_HOP,
		# ORBITAL DROP: dive straight down. Hit someone on the way = spike them; hit the floor = a wide shockwave.
		"down": {"dmg": 12, "base": 6.5, "growth": 0.15, "spike": true, "t": [0.12, 0.10, 0.30], "nohit": true,
			"slam": {"speed": 28.0}},
		"left": THRUST_DODGE_L,
		"right": THRUST_DODGE_R,
	},
	"fx": {
		# ORBITAL DROP hitting the floor: a shockwave that throws anyone close up and away
		"slam": {"dmg": 8, "base": 7.5, "growth": 0.11, "kv": {"f": 1.0, "u": 0.7},
			"proj": {"shape": "burst", "up": 0.3, "life": 0.14, "radius": 3.0, "kb_away": true, "color": "#ffb070"}},
	},
}

# Left hand (the carbine: shoot, butt-strike, lob) and the right hand's ARC PISTOL.
const CAP_REST := {"x": -0.1, "y": 0.1, "z": 0.0, "push": 0.0}
const CAP_POSES := {
	"neutral": [{"x": -0.02, "y": 0.05, "z": 0.0, "push": 0.05}, {"x": 0.08, "y": 0.05, "z": 0.0, "push": -0.06}],  # recoil
	"left": [{"x": -0.1, "y": -0.9, "z": -0.4, "push": 0.0}, {"x": -0.1, "y": 1.0, "z": 0.45, "push": 0.1}],          # butt swing
	"right": [{"x": -0.1, "y": 1.0, "z": 0.45, "push": 0.0}, {"x": -0.1, "y": -0.9, "z": -0.4, "push": 0.1}],
	"up": [{"x": 0.5, "y": 0.1, "z": 0.0, "push": -0.05}, {"x": -1.0, "y": 0.05, "z": 0.0, "push": 0.2}],             # stock up
	"down": [{"x": 0.45, "y": 0.1, "z": 0.0, "push": 0.0}, {"x": -0.5, "y": 0.05, "z": 0.0, "push": 0.14}],          # lob
}
const CAP_PISTOL_REST := WAND_REST
const CAP_PISTOL_POSES := WAND_POSES
# His palette: slate grey armor, white accents, an orange visor (and orange glows)
const CAP_ARMOR := "#59626d"
const CAP_TRIM := "#e9edf2"
const CAP_VISOR := "#ff7a1f"


# ---------- CUBE GUY ----------
# A blocky builder-brawler: square head, box limbs, flat colours. The left fist punches; the right hand works
# a stubby stone CHIPPER (a one-sided wedge on a short handle) and does the building. Middleweight (×1.0
# knockback taken, walk 7.8 / sprint 11.8), good damage per hit, slightly shorter reach than the hammer.
# Cube-only move keys (read by Kit / projectiles; nobody else's moves have them):
#   chip    = this melee move breaks a placed block in one hit (CHIP SWING)
#   hop     = BOUNCE LEAP (a high jump, once per trip into the air; a ground leap counts)
#   burrow  = BURROW DASH: on the ground he dips under the floor line and shoots forward (hits pass over him),
#             in the air a short down-forward dash; either way a small burst hits on the way out
#   slam    = CUBE DROP (the Bender's slam rules, its own numbers, and a cube-shaped shockwave)
# Projectile shape "block" = SLAB DOWN / STAIR RAISE: solid cubes that are cover and footing (rules in Kit).

const CUBE_ATTACKS := {
	"normal": {"neutral": "BLOCK PUNCH", "up": "BRICK UPPERCUT", "down": "DIG STRIKE", "left": "CHIP SWING ←", "right": "CHIP SWING →",
		"windup": 0.10, "active": 0.12, "recover": 0.18},
	"special": {"neutral": "SLAB DOWN", "up": "BOUNCE LEAP", "down": "BURROW DASH", "left": "STAIR RAISE ←", "right": "STAIR RAISE →",
		"windup": 0.28, "active": 0.16, "recover": 0.34},
	"normalAir": {"neutral": "BLOCK PUNCH", "up": "CUBE HEADER", "down": "BRICK STOMP", "left": "CHIP SWING ←", "right": "CHIP SWING →",
		"windup": 0.08, "active": 0.14, "recover": 0.16},
	"specialAir": {"neutral": "SLAB DOWN", "up": "BOUNCE LEAP", "down": "CUBE DROP", "left": "BURROW DASH ←", "right": "BURROW DASH →",
		"windup": 0.18, "active": 0.20, "recover": 0.30},
	# side effects (not on the compass): the CUBE DROP shockwave and the BURROW DASH exit bursts
	"fx": {"slam": "CUBE DROP", "burrow": "BURROW DASH", "dive": "BURROW DASH", "neutral": "", "up": "", "down": "", "left": "", "right": "",
		"windup": 0.0, "active": 0.0, "recover": 0.0},
}

# SLAB DOWN: a solid cube right in front of you (on the ground), or right under your feet (in the air: a
# stepping stone, once per trip into the air that ends on real ground). Exact rules in Kit (CUBE_*).
const SLAB_DOWN := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.10, 0.05, 0.22], "nohit": true,
	"proj": {"shape": "block", "hand": "wand", "life": 6.0, "radius": 0.6, "color": "#c98a52"}}
# STAIR RAISE: three cubes rising away from you, slanted 45° toward the drag side (1.5 m up per step).
const STAIR_RAISE := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.16, 0.05, 0.30], "nohit": true,
	"proj": {"shape": "block", "hand": "wand", "stairs": 3, "life": 6.0, "radius": 0.6, "color": "#c98a52"}}
# BOUNCE LEAP: a big jump (higher than the hammer's UPDRAFT). Once per trip into the air (a ground leap counts).
const BOUNCE_LEAP := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.10, 0.06, 0.24], "nohit": true,
	"hop": {"up": 21.0, "fwd": 4.0}}
# BURROW DASH (air): a short dash to the drag side, slanted 35° forward and a little down. Once per trip.
const BURROW_DIVE_L := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.08, 0.24, 0.24], "nohit": true,
	"burrow": {"air": true, "speed": 17.0, "down": 3.0, "time": 0.24, "fwd_deg": 35.0}}
const BURROW_DIVE_R := BURROW_DIVE_L
# CHIP SWING: a sideways swing of the CHIPPER: close, strong, breaks a placed block in one hit.
const CHIP_SWING_L := {"dmg": 12, "base": 7.5, "growth": 0.24, "kv": {"r": -1.0, "u": 0.35}, "t": [0.08, 0.08, 0.22],
	"reach": 2.5, "cone": 70.0, "chip": true}
const CHIP_SWING_R := {"dmg": 12, "base": 7.5, "growth": 0.24, "kv": {"r": 1.0, "u": 0.35}, "t": [0.08, 0.08, 0.22],
	"reach": 2.5, "cone": 70.0, "chip": true}

const CUBE_MOVES := {
	"normal": {
		# BLOCK PUNCH: a quick, short straight punch.
		"neutral": {"dmg": 4, "base": 4.5, "growth": 0.07, "kv": {"f": 1.0, "u": 0.3}, "t": [0.06, 0.08, 0.14],
			"reach": 2.3, "cone": 45.0},
		# BRICK UPPERCUT: a rising square fist: hits right above / next to you. Anti-air.
		"up": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"u": 1.0, "f": 0.2}, "t": [0.09, 0.08, 0.20], "shape": "above"},
		# DIG STRIKE: an overhead CHIPPER blow into the floor in front of you that pops them up and away.
		"down": {"dmg": 11, "base": 6.5, "growth": 0.16, "kv": {"u": 1.0, "f": 0.5}, "t": [0.12, 0.06, 0.24],
			"reach": 2.4, "cone": 50.0},
		"left": CHIP_SWING_L,
		"right": CHIP_SWING_R,
	},
	"normalAir": {
		"neutral": {"dmg": 5, "base": 5.0, "growth": 0.09, "kv": {"f": 1.0, "u": 0.45}, "t": [0.06, 0.08, 0.14],
			"shape": "cone", "reach": 2.3, "cone": 50.0},
		# CUBE HEADER: a head-first bump with his square head. Pops them up.
		"up": {"dmg": 7, "base": 6.0, "growth": 0.12, "kv": {"u": 1.0, "f": 0.15}, "t": [0.08, 0.08, 0.18], "shape": "above"},
		# BRICK STOMP: both block feet straight down: spikes an airborne foe.
		"down": {"dmg": 9, "base": 5.0, "growth": 0.13, "spike": true, "t": [0.10, 0.08, 0.20], "shape": "below"},
		"left": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"r": -1.0, "u": 0.3}, "t": [0.10, 0.08, 0.20],
			"reach": 2.4, "cone": 60.0, "chip": true},
		"right": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"r": 1.0, "u": 0.3}, "t": [0.10, 0.08, 0.20],
			"reach": 2.4, "cone": 60.0, "chip": true},
	},
	"special": {
		"neutral": SLAB_DOWN,
		"up": BOUNCE_LEAP,
		# BURROW DASH (ground): dip under the floor line and shoot forward (16 m/s for 0.30 s, ~5 m); attacks pass
		# over you while you're under. Stops at the stage's edge instead of going off it. Pops out with a burst.
		"down": {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.10, 0.30, 0.18], "nohit": true,
			"burrow": {"speed": 16.0, "time": 0.30}},
		"left": STAIR_RAISE,
		"right": STAIR_RAISE,
	},
	"specialAir": {
		"neutral": SLAB_DOWN,
		"up": BOUNCE_LEAP,
		# CUBE DROP: curl into a cube and slam straight down (slow to start, heavy landing). Land on someone =
		# a spike; hit the floor = a wide cube-shaped shockwave.
		"down": {"dmg": 14, "base": 7.0, "growth": 0.17, "spike": true, "t": [0.26, 0.10, 0.42], "nohit": true,
			"slam": {"speed": 30.0}},
		"left": BURROW_DIVE_L,
		"right": BURROW_DIVE_R,
	},
	"fx": {
		# CUBE DROP hitting the floor: a cube-shaped shockwave, up and away
		"slam": {"dmg": 12, "base": 8.0, "growth": 0.18, "kv": {"f": 1.0, "u": 0.7},
			"proj": {"shape": "burst", "up": 0.3, "life": 0.16, "radius": 3.2, "kb_away": true, "cube": true, "color": "#ffd27a"}},
		# BURROW DASH (ground) popping out: a burst of dirt around you
		"burrow": {"dmg": 13, "base": 8.0, "growth": 0.24, "kv": {"f": 0.4, "u": 1.0},
			"proj": {"shape": "burst", "up": 0.6, "life": 0.12, "radius": 2.2, "kb_away": true, "cube": true, "color": "#d9a066"}},
		# BURROW DASH (air) ending: a smaller burst
		"dive": {"dmg": 7, "base": 6.5, "growth": 0.12, "kv": {"f": 1.0, "u": 0.5},
			"proj": {"shape": "burst", "up": 0.6, "life": 0.12, "radius": 1.6, "kb_away": true, "cube": true, "color": "#d9a066"}},
	},
}

# Left fist (punches, header guard) and the right hand's CHIPPER (swings, building).
const CUBE_REST := {"x": -0.12, "y": 0.15, "z": 0.0, "push": 0.0}
const CUBE_POSES := {
	"neutral": [{"x": -0.05, "y": 0.1, "z": 0.0, "push": -0.12}, {"x": -0.02, "y": 0.04, "z": 0.0, "push": 0.45}],   # punch
	"left": [{"x": -0.1, "y": -0.9, "z": -0.35, "push": 0.0}, {"x": -0.1, "y": 1.0, "z": 0.4, "push": 0.08}],        # swing
	"right": [{"x": -0.1, "y": 1.0, "z": 0.4, "push": 0.0}, {"x": -0.1, "y": -0.9, "z": -0.35, "push": 0.08}],
	"up": [{"x": -0.6, "y": 0.1, "z": 0.0, "push": -0.05}, {"x": 1.0, "y": 0.05, "z": 0.0, "push": 0.2}],          # uppercut
	"down": [{"x": 0.55, "y": 0.1, "z": 0.0, "push": 0.0}, {"x": -0.6, "y": 0.05, "z": 0.0, "push": 0.14}],        # overhead
}
const CUBE_TOOL_REST := WAND_REST
const CUBE_TOOL_POSES := WAND_POSES
# His palette (original): mustard-yellow torso and arms, a stone-grey square head, moss-green legs, a dark pixel-grid
# face; clay-orange blocks
const CUBE_MUSTARD := "#e2a93b"
const CUBE_STONE := "#aab3bd"
const CUBE_MOSS := "#3e6e45"
const CUBE_EYE := "#1d1d2b"
const CUBE_CLAY := "#c98a52"


# ---------- RESTLESS GAMBLER ----------
# Three cards fanned in his left fist, a lucky die in his right. Fast hands, sharp pokes, and casino specials:
#   SLOT MACHINE     rolls a 9 s buff: SPEED (×1.35 speed), STRENGTH (×1.35 dmg & KB), JUMP (+1 air jump, resets
#                    used air jumps), or JACKPOT (all three at once). 5 s cooldown.
#   CARD SPLASH      a rising burst of golden cards that launches him up and forward (once per trip into the air).
#   CARD EXPLOSION   a crimson ring of exploding cards around him.
#   ROULETTE TABLE   drops a heavy casino roulette table from above ahead of him (spikes airborne foes).
#   RUSSIAN ROULETTE escalating 1/chambers live shot (6 → 1); blanks click for chip damage, live hits like a cannon.
#   KICKSLAM (air)   fast-fall dive kickslam; spikes on direct impact or shockwaves on landing.

const GAM_SUIT := "#181922"
const GAM_CRIMSON := "#e63950"
const GAM_GOLD := "#f2c14e"
const GAM_IVORY := "#f5f0e1"
const GAM_FELT := "#1b6b46"

const GAM_ATTACKS := {
	"normal": {"neutral": "POKER CHIPS", "up": "CARD UPPERCUT", "down": "KICKSLAM", "left": "LEFT HOOK", "right": "RIGHT HOOK",
		"windup": 0.08, "active": 0.12, "recover": 0.16},
	"normalAir": {"neutral": "POKER CHIPS", "up": "CARD UPPERCUT", "down": "KICKSLAM", "left": "LEFT HOOK", "right": "RIGHT HOOK",
		"windup": 0.08, "active": 0.12, "recover": 0.16},
	"special": {"neutral": "SLOT MACHINE", "up": "CARD SPLASH", "down": "CARD EXPLOSION", "left": "ROULETTE TABLE", "right": "RUSSIAN ROULETTE",
		"windup": 0.22, "active": 0.14, "recover": 0.28},
	"specialAir": {"neutral": "SLOT MACHINE", "up": "CARD SPLASH", "down": "CARD EXPLOSION", "left": "ROULETTE TABLE", "right": "RUSSIAN ROULETTE",
		"windup": 0.18, "active": 0.16, "recover": 0.26},
	"fx": {"rr_blank": "RUSSIAN ROULETTE", "rr_live": "RUSSIAN ROULETTE", "slot": "SLOT MACHINE", "slam": "KICKSLAM",
		"neutral": "", "up": "", "down": "", "left": "", "right": "", "windup": 0.0, "active": 0.0, "recover": 0.0},
}

const POKER_CHIPS := {"dmg": 3, "base": 4.0, "growth": 0.05, "kv": {"f": 1.0, "u": 0.25}, "t": [0.07, 0.06, 0.16],
	"proj": {"shape": "chips", "count": 3, "spread": 7.5, "speed": 26.0, "life": 0.48, "radius": 0.34, "color": "#e63950"}}
const SLOT_MACHINE := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.12, 0.08, 0.22], "nohit": true, "slot": true}
const CARD_SPLASH := {"dmg": 8, "base": 7.0, "growth": 0.13, "kv": {"u": 1.0, "f": 0.3}, "t": [0.10, 0.10, 0.24],
	"nohit": true, "hop": {"up": 19.5, "fwd": 5.0},
	"proj": {"shape": "cardsplash", "life": 0.22, "radius": 2.2, "up": 0.8, "color": "#f2c14e"}}
const CARD_EXPLOSION := {"dmg": 13, "base": 8.5, "growth": 0.19, "kv": {"f": 1.0, "u": 0.65}, "t": [0.16, 0.08, 0.30],
	"nohit": true, "proj": {"shape": "cardboom", "life": 0.20, "radius": 2.9, "up": 0.9, "kb_away": true, "color": "#e63950"}}
const ROULETTE_TABLE := {"dmg": 14, "base": 8.5, "growth": 0.18, "spike": true, "t": [0.18, 0.08, 0.32], "nohit": true,
	"proj": {"shape": "roulette", "hand": "wand", "delay": 0.34, "drop_h": 11.0, "speed": 30.0, "life": 0.9,
		"radius": 1.55, "ahead": 5.0, "color": "#1b6b46"}}
const RUSSIAN_ROULETTE := {"dmg": 0, "base": 0.0, "growth": 0.0, "t": [0.16, 0.08, 0.26], "nohit": true, "roulette_gun": true}

const GAM_MOVES := {
	"normal": {
		"neutral": POKER_CHIPS,
		"up": {"dmg": 8, "base": 6.8, "growth": 0.14, "kv": {"u": 1.0, "f": 0.25}, "t": [0.08, 0.10, 0.20], "shape": "above", "reach": 2.6},
		"down": {"dmg": 10, "base": 6.5, "growth": 0.15, "kv": {"u": 0.85, "f": 0.55}, "t": [0.11, 0.08, 0.22], "reach": 2.5, "cone": 55.0},
		"left": {"dmg": 7, "base": 6.0, "growth": 0.13, "kv": {"r": -1.0, "u": 0.32}, "t": [0.06, 0.09, 0.16], "reach": 2.6, "cone": 70.0, "hand": "left"},
		"right": {"dmg": 7, "base": 6.0, "growth": 0.13, "kv": {"r": 1.0, "u": 0.32}, "t": [0.06, 0.09, 0.16], "reach": 2.6, "cone": 70.0, "hand": "right"},
	},
	"normalAir": {
		"neutral": POKER_CHIPS,
		"up": {"dmg": 8, "base": 6.5, "growth": 0.13, "kv": {"u": 1.0, "f": 0.2}, "t": [0.07, 0.09, 0.18], "shape": "above"},
		"down": {"dmg": 11, "base": 6.0, "growth": 0.15, "spike": true, "t": [0.12, 0.10, 0.24], "nohit": true, "slam": {"speed": 26.0}},
		"left": {"dmg": 7, "base": 6.0, "growth": 0.13, "kv": {"r": -1.0, "u": 0.3}, "t": [0.06, 0.09, 0.16], "reach": 2.6, "cone": 70.0, "hand": "left"},
		"right": {"dmg": 7, "base": 6.0, "growth": 0.13, "kv": {"r": 1.0, "u": 0.3}, "t": [0.06, 0.09, 0.16], "reach": 2.6, "cone": 70.0, "hand": "right"},
	},
	"special": {
		"neutral": SLOT_MACHINE,
		"up": CARD_SPLASH,
		"down": CARD_EXPLOSION,
		"left": ROULETTE_TABLE,
		"right": RUSSIAN_ROULETTE,
	},
	"specialAir": {
		"neutral": SLOT_MACHINE,
		"up": CARD_SPLASH,
		"down": CARD_EXPLOSION,
		"left": ROULETTE_TABLE,
		"right": RUSSIAN_ROULETTE,
	},
	"fx": {
		"rr_blank": {"dmg": 3, "base": 5.0, "growth": 0.05, "kv": {"f": 1.0, "u": 0.2},
			"proj": {"shape": "rr_shot", "hand": "wand", "live": false, "speed": 36.0, "life": 0.22, "radius": 0.35, "color": "#cbd5e1"}},
		"rr_live": {"dmg": 18, "base": 11.5, "growth": 0.24, "kv": {"f": 1.0, "u": 0.45},
			"proj": {"shape": "rr_shot", "hand": "wand", "live": true, "speed": 52.0, "life": 0.45, "radius": 0.65, "color": "#ffd04a"}},
		"slot": {"dmg": 0, "base": 0.0, "growth": 0.0,
			"proj": {"shape": "slot", "life": 0.85, "radius": 0.6, "color": "#f2c14e"}},
		"slam": {"dmg": 9, "base": 7.0, "growth": 0.15, "kv": {"f": 1.0, "u": 0.7},
			"proj": {"shape": "burst", "up": 0.35, "life": 0.14, "radius": 2.4, "kb_away": true, "color": "#e63950"}},
	},
}

# Left 3-card fist (poker chips, left hook, card uppercut) and right lucky-die hand (right hook, casino specials).
const GAM_REST := {"x": -0.14, "y": 0.18, "z": 0.0, "push": 0.0}
const GAM_POSES := {
	"neutral": [{"x": -0.05, "y": 0.14, "z": -0.10, "push": -0.10}, {"x": -0.02, "y": 0.04, "z": 0.12, "push": 0.40}],  # chip flick
	"left": [{"x": -0.10, "y": -0.85, "z": -0.35, "push": -0.04}, {"x": -0.08, "y": 1.05, "z": 0.42, "push": 0.22}],    # left hook
	"right": [{"x": -0.12, "y": 0.35, "z": 0.15, "push": -0.06}, {"x": -0.18, "y": -0.25, "z": -0.15, "push": 0.05}],   # guard tuck
	"up": [{"x": -0.62, "y": 0.12, "z": 0.0, "push": -0.06}, {"x": 1.05, "y": 0.04, "z": 0.0, "push": 0.24}],           # card uppercut
	"down": [{"x": 0.50, "y": 0.10, "z": 0.0, "push": 0.0}, {"x": -0.65, "y": 0.05, "z": 0.0, "push": 0.16}],           # kickslam sweep
}
const GAM_DIE_REST := {"x": -0.16, "y": -0.18, "z": 0.0, "push": 0.0}
const GAM_DIE_POSES := {
	"neutral": [{"x": 0.35, "y": -0.12, "z": 0.0, "push": -0.08}, {"x": -0.45, "y": -0.05, "z": 0.20, "push": 0.28}],   # slot pull / die roll
	"left": [{"x": -0.10, "y": 0.45, "z": 0.25, "push": -0.06}, {"x": 0.05, "y": -0.45, "z": -0.20, "push": 0.30}],     # roulette snap
	"right": [{"x": -0.10, "y": -0.85, "z": -0.35, "push": -0.04}, {"x": -0.08, "y": 0.95, "z": 0.35, "push": 0.32}],   # right hook / revolver draw
	"up": [{"x": -0.58, "y": -0.08, "z": 0.0, "push": -0.04}, {"x": 0.95, "y": -0.04, "z": 0.0, "push": 0.22}],         # card splash toss
	"down": [{"x": 0.55, "y": -0.08, "z": 0.0, "push": 0.0}, {"x": -0.78, "y": -0.04, "z": 0.0, "push": 0.18}],         # card explosion drop
}
