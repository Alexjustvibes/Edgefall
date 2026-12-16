class_name Body
extends RefCounted
## One fighter's physical state. You, the bot and a LAN rival all use the same rules.

var pos := Vector3()
var vel := Vector3()
var grounded := false
var air_jumps := 0
var used_up := false      # UPDRAFT boost spent this trip into the air
var used_side := false    # WIND DASH boost spent
var hitstun := 0.0
var invuln := 0.0
var damage := 0.0
var stocks := 3
var float_left := Tune.FLOAT_TIME   # seconds of float left this trip into the air (Wizard)
var hover_t := 0.0                  # a free float from a spell (MANA SHOT), doesn't use the meter
var floating := false               # floating this tick (for the HUD)
var blast_t := 0.0                  # Wizard BLAST-OFF: seconds of missile flight left (no gravity)
var held_t := 0.0                   # GRASPING HAND: seconds left in someone's grip (frozen, can't act)
var held_pos := Vector3()           # where the hand is holding you
# ---- the Bender's elements (see Kit). All zero/false for anyone a Bender never touched ----
var root_t := 0.0                   # ROOTED: can't walk until it wears off, you jump, or you're hit (can still attack)
var iced_t := 0.0                   # standing on an ICE PATCH: you slide and take +20% knockback
var scorch_t := 0.0                 # SCORCHED: the next cinder hit SEARS for extra damage
var brace_t := 0.0                  # STONESKIN: half knockback while the Bender braces for a stone special
var ramp := 0                       # RIME DART chain stacks (each makes the next dart faster)
var ramp_t := 0.0                   # chain window left before the stacks drop
var slam := false                   # mid QUARRY SLAM dive
# ---- SPIDER-GUY (see Kit). All zero/false for anyone else, unless a SPIDER-GUY webs them ----
var web_t := 0.0                    # WEBBED: slowed (speed and acceleration ×0.6) until it wears off
var light := false                  # SPIDER-GUY himself: a light fighter, takes ×1.08 knockback
var hunch := false                  # SPIDER-GUY himself: has the HUNCH sense
var hunch_cd := 0.0                 # s until the HUNCH sidestep is ready again
var hunch_t := 0.0                  # s the HUNCH tell stays on screen
var zip_t := 0.0                    # TETHER ZIP: s of reeling left (no gravity)
var zip_to := Vector3()             # ... where it pulls you (your feet)
var zip_ledge := false              # ... to a ledge/platform (true) or a free point in the air
var swing_t := 0.0                  # LOOP SWING: s of swing left (no gravity)
var swing_len := 0.0
var swing_h := Vector3()            # ... its horizontal direction
var swing_air := false              # ... started in the air (dips first) or from the ground
var cling_t := 0.0                  # clinging to a wall: s left
var cling_n := Vector3()            # ... the wall's outward normal
var clings := 0                     # clings used this trip into the air
# ---- MASTER CAPTAIN GUY (see Kit). All zero/false for anyone else ----
var armored := false                # MASTER CAPTAIN GUY himself: heavy armor (×0.95 knockback) + the BARRIER
var barrier := 0.0                  # BARRIER points left (0..Kit.BARRIER_MAX)
var barrier_wait := 0.0             # s until the BARRIER starts recharging (reset by every hit taken)
var charge := 0.0                   # ARC PISTOL: the charge (0-1) of the bolt being fired
var thrust_t := 0.0                 # THRUST DODGE / ARC BLADE: s of thrust left
var thrust_v := Vector3()           # ... the velocity it holds you at
# ---- CUBE GUY (see Kit). All zero/false for anyone else ----
var cube_cd := 0.0                  # s until he can place blocks again (SLAB DOWN / STAIR RAISE)
var slab_air := false               # an air SLAB DOWN (stepping stone) was used since he last stood on real ground
var burrow_t := 0.0                 # BURROW DASH: s of dash left
var burrow_v := Vector3()           # ... the velocity it holds him at
var burrow_air := false             # ... the air version (a down-forward dash) or the ground one (under the floor line)
# ---- RESTLESS GAMBLER (see Kit). All zero/default for anyone else ----
var gamble_buff := ""               # "" | "speed" | "strength" | "jump" | "jackpot"
var gamble_buff_t := 0.0            # s left on the active SLOT MACHINE buff
var slot_cd := 0.0                  # s until SLOT MACHINE can spin again
var rr_chambers := 6                # chambers left before RUSSIAN ROULETTE is guaranteed live (6..1)
var rr_last := ""                   # "" | "click" | "bang"
var rr_flash_t := 0.0               # s the RUSSIAN ROULETTE tell/flash stays visible


## Drop every element status (respawn, new match).
func clear_status() -> void:
	gamble_buff = ""
	gamble_buff_t = 0.0
	slot_cd = 0.0
	rr_chambers = 6
	rr_last = ""
	rr_flash_t = 0.0
	cube_cd = 0.0
	slab_air = false
	burrow_t = 0.0
	barrier = Kit.BARRIER_MAX if armored else 0.0   # a CAPTAIN comes back with a full BARRIER
	barrier_wait = 0.0
	thrust_t = 0.0
	charge = 0.0
	root_t = 0.0
	iced_t = 0.0
	scorch_t = 0.0
	brace_t = 0.0
	ramp = 0
	ramp_t = 0.0
	slam = false
	web_t = 0.0
	hunch_cd = 0.0
	hunch_t = 0.0
	zip_t = 0.0
	swing_t = 0.0
	cling_t = 0.0
	clings = 0
