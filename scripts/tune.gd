class_name Tune
## Every tuned number from the browser prototype (edgefall/index.html, `T`).
## The prototype is the spec: change these on purpose, never by accident.

const GRAVITY := -30.0
const JUMP_V := 13.0
const AIR_JUMP_V := 12.5
const MAX_AIR_JUMPS := 1
const GROUND_ACCEL := 70.0
const AIR_ACCEL := 22.0
const FRICTION := 10.0
const WALK_SPEED := 8.0
const SPRINT_SPEED := 12.0
const EYE := 1.6
const RADIUS := 0.4
const HEIGHT := 1.8
const SENS := 0.0022           # radians per pixel of mouse motion
const MOUSE_SPIKE := 300.0     # px in one event: no real flick moves this far, so it's a glitch
const MAX_FALL := -40.0
const BLAST_Y := -30.0
const BLAST_TOP := 34.0
const BLAST_XZ := 60.0
const SPAWN := Vector3(0, 9, 7)
# Wizard float: hold jump while falling to drift down slowly (refills on landing)
const FLOAT_TIME := 1.0
const FLOAT_SINK := -0.6       # m/s while floating
