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
