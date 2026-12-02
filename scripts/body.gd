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


## Drop every element status (respawn, new match).
func clear_status() -> void:
	root_t = 0.0
	iced_t = 0.0
	scorch_t = 0.0
	brace_t = 0.0
	ramp = 0
	ramp_t = 0.0
	slam = false
