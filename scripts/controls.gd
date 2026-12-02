class_name Controls
## Input actions for keyboard + mouse AND controller, set up in code (easy to rebind later).
##
## Controller layout (Xbox names; PlayStation/Switch map automatically):
##   left stick move · right stick look · A jump · LB or L3 sprint · Start pause
##   hold RT (normal) or LT (special), flick the right stick to pick a direction, release to swing

const STICK_DEAD := 0.15        # ignore tiny stick drift
const LOOK_SPEED := Vector2(3.4, 2.4)   # rad/s at full right-stick tilt (yaw, pitch)
const FLICK := 0.5              # how far the right stick must tilt to pick an attack direction

const KEYS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"sprint": [KEY_SHIFT],
	"jump": [KEY_SPACE],
}
const PAD_BUTTONS := {
	"jump": [JOY_BUTTON_A],
	"sprint": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK],
	"pause": [JOY_BUTTON_START],
	"confirm": [JOY_BUTTON_A, JOY_BUTTON_START],
}
# [action, axis, direction]
const PAD_AXES := [
	["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0],
	["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0],
	["look_left", JOY_AXIS_RIGHT_X, -1.0], ["look_right", JOY_AXIS_RIGHT_X, 1.0],
	["look_up", JOY_AXIS_RIGHT_Y, -1.0], ["look_down", JOY_AXIS_RIGHT_Y, 1.0],
	["attack_normal", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["attack_special", JOY_AXIS_TRIGGER_LEFT, 1.0],
]


static func setup() -> void:
	for action: String in KEYS:
		_ensure(action)
		for key: Key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in PAD_BUTTONS:
		_ensure(action)
		for button: JoyButton in PAD_BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)
	for a: Array in PAD_AXES:
		_ensure(a[0], STICK_DEAD)
		var ev := InputEventJoypadMotion.new()
		ev.axis = a[1]
		ev.axis_value = a[2]
		InputMap.action_add_event(a[0], ev)
	InputMap.action_set_deadzone("attack_normal", 0.4)
	InputMap.action_set_deadzone("attack_special", 0.4)


static func _ensure(action: String, deadzone := 0.5) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


## Left stick (or WASD) as a vector: x = right, y = forward. Full 360° on a stick.
static func move_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_back", "move_forward", STICK_DEAD)
	return v


## Right stick, with a squared response curve so small tilts give fine control.
static func look_vector() -> Vector2:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down", STICK_DEAD)
	return v * v.length()


## One specific controller's stick, with a round deadzone (for split screen: each pad is one player).
static func joy_stick(joy: int, ax: JoyAxis, ay: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(joy, ax), Input.get_joy_axis(joy, ay))
	var l := v.length()
	if l < STICK_DEAD:
		return Vector2.ZERO
	return v / l * minf(1.0, (l - STICK_DEAD) / (1.0 - STICK_DEAD))


## The first connected controller, or -1.
static func first_pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if pads.size() > 0 else -1


## Raw right stick for picking attack directions (no curve).
static func flick_vector() -> Vector2:
	return Input.get_vector("look_left", "look_right", "look_up", "look_down", STICK_DEAD)
