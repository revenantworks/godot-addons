class_name KeybindLookFeel
## How the look stick feels past its speed: a turn boost that adds turn speed
## while the stick is held all the way to the side, and a scope speed for
## aiming down the sights. The player's choices are saved under "look_feel/" in
## the settings of the save file and shown on the Controls screen's "Look and
## sticks" part. The boost is off by default and the scope speed is 1.0, so a
## game that never calls this class plays as before.
##
## The boost waits `delay` seconds at full tilt, then grows over `ramp_time`
## seconds until the turn is (1 + `boost`) times as fast. Letting the stick back
## from full tilt, or pushing it to the other side, starts the wait again. It
## adds speed to the left and right turn only, never to up and down, and it is
## off while the scope is up, so it never throws a careful aim.
##
## At startup, after KeybindStore.load():
##     KeybindLookFeel.read_settings(loaded["settings"])
## In _process, in place of KeybindAxes.look_from_stick():
##     KeybindLookFeel.scoped = Input.is_action_pressed("aim")  # your game says when
##     var look := KeybindLookFeel.look_from_stick(delta) * turn_speed * delta
## In _unhandled_input, for the mouse:
##     var turn := KeybindLookFeel.look_from_mouse(event.relative) * mouse_speed

## The prefix of every key this class writes to the settings of the save file.
const KEY := "look_feel/"
## How far to the side the look stick, after its dead zone, counts as full tilt.
const FULL_TILT := 0.9
## The most extra turn speed, as a share of the turn: 1.0 doubles it.
const BOOST_MAX := 3.0
## The longest ramp and the longest wait, in seconds.
const RAMP_MAX := 2.0
const DELAY_MAX := 1.0
const DEFAULT_RAMP := 0.4
const SCOPE_MIN := 0.1
const SCOPE_MAX := 2.0

## Extra turn speed at full tilt once the ramp is done; 0 is off.
static var boost := 0.0
## Seconds from the start of the boost to its full speed; 0 jumps to it.
static var ramp_time := DEFAULT_RAMP
## Seconds at full tilt before the boost starts.
static var delay := 0.0
## The look speed while the scope is up, for the stick and the mouse.
static var scope := 1.0
## True while your game's scope is up. Your game sets it; it is not saved.
static var scoped := false

static var _held := 0.0  # seconds at full tilt to one side
static var _side := 0  # -1 left, 1 right, 0 not at full tilt


## Back to the defaults: no boost, a 0.4 second ramp, no wait, scope speed 1.0.
static func reset() -> void:
	boost = 0.0
	ramp_time = DEFAULT_RAMP
	delay = 0.0
	scope = 1.0
	scoped = false
	_held = 0.0
	_side = 0


static func set_boost(value: float) -> void:
	boost = clampf(value, 0.0, BOOST_MAX)


static func set_ramp_time(value: float) -> void:
	ramp_time = clampf(value, 0.0, RAMP_MAX)


static func set_delay(value: float) -> void:
	delay = clampf(value, 0.0, DELAY_MAX)


static func set_scope(value: float) -> void:
	scope = clampf(value, SCOPE_MIN, SCOPE_MAX)


## How many times as fast the left and right turn is now: 1.0 with no boost,
## up to 1 + boost at the end of the ramp.
static func yaw_multiplier() -> float:
	if boost <= 0.0 or _side == 0 or scoped:
		return 1.0
	var t := _held - delay
	if t < 0.0:
		return 1.0
	var grown := 1.0 if ramp_time <= 0.0 else clampf(t / ramp_time, 0.0, 1.0)
	return 1.0 + boost * grown


## The scope speed while `scoped`, otherwise 1.0.
static func scope_multiplier() -> float:
	return scope if scoped else 1.0


## A look stick's raw push, through KeybindAxes (dead zone, curve, invert and
## speed), then the boost and the scope speed. Call it once a frame with that
## frame's `delta`: it counts how long the stick has been at full tilt.
static func look_from_stick_value(raw: Vector2, delta: float) -> Vector2:
	var push := KeybindAxes.apply_deadzone(raw, KeybindAxes.look_stick)
	var side := 0
	if absf(push.x) >= FULL_TILT:
		side = 1 if push.x > 0.0 else -1
	if side == 0 or side != _side:
		_held = 0.0
	else:
		_held += maxf(delta, 0.0)
	_side = side
	var v := KeybindAxes.look_from_stick_value(raw)
	v.x *= yaw_multiplier()
	return v * scope_multiplier()


## The look stick of pad `device`, with the boost and the scope speed.
static func look_from_stick(delta: float, device: int = 0) -> Vector2:
	return look_from_stick_value(KeybindAxes.stick_vector(KeybindAxes.look_stick, device), delta)


## A mouse motion's `relative` through KeybindAxes, then the scope speed. The
## boost is for the stick only.
static func look_from_mouse(relative: Vector2) -> Vector2:
	return KeybindAxes.look_from_mouse(relative) * scope_multiplier()


## The choices as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	return {KEY + "boost": boost, KEY + "ramp": ramp_time, KEY + "delay": delay, KEY + "scope": scope}


## Applies the choices in `values` (the "settings" of KeybindStore.load()).
## A value that is not a number is left out; one out of range is held in it.
static func read_settings(values: Dictionary) -> void:
	for name in ["boost", "ramp", "delay", "scope"]:
		var value = values.get(KEY + name)
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
			continue
		match name:
			"boost":
				set_boost(float(value))
			"ramp":
				set_ramp_time(float(value))
			"delay":
				set_delay(float(value))
			"scope":
				set_scope(float(value))
