class_name KeybindGyro
## Gyro aim for pads with motion sensors (DualShock 4, DualSense, Switch Pro,
## Joy-Con), on the motion sensor API of Godot 4.7 and later. Rebind Ready
## keeps the player's choices (on or off, sensitivity, invert, the ratchet) and
## each pad's calibration in the settings of the save file; the game reads the
## aim here in its own code, as it does with KeybindAxes.
##
## On Godot 4.5 and 4.6, and with no pad with sensors connected, there is no
## gyro: available() is false, aim() gives zero and the Controls screen shows
## no gyro rows. Every call into the engine's sensor API is looked up at run
## time, so this script loads on every engine the addon supports.
##
## The ratchet is an action of the game's Input Map, `gyro_ratchet` by default
## (ratchet_action). While it is held the aim pauses, so the player can put the
## pad back to the middle; with Ratchet.HOLD_TO_AIM the aim runs only while it
## is held. Add the action to your project (and to KeybindActions) to let the
## player bind it like any other.
##
## The space says which turn of the pad aims left and right. PLAYER (the
## default) reads the turn around the up direction, from gravity, so the aim
## works the same with the pad flat, upright (a Steam Deck) or a Joy-Con held
## sideways. LOCAL_YAW turns with the pad's own up axis, as it lies flat;
## LOCAL_ROLL steers by rolling the pad like a wheel; WORLD reads both turn and
## tilt against gravity. Without gravity from the pad, PLAYER and WORLD read as
## LOCAL_YAW. The deadband takes out the small shake of a tremor: a turn slower
## than it is scaled down toward zero, softly, so slow aim still moves.
##
## At startup, after KeybindStore.load():
##     KeybindGyro.read_settings(loaded["settings"])
## In play (radians per second, like the pad's own gyroscope):
##     var turn := KeybindGyro.aim() * delta
##     camera_yaw += turn.x
##     camera_pitch += turn.y

enum Ratchet { HOLD_TO_PAUSE, HOLD_TO_AIM }
## Which turn of the pad aims left and right (see the class notes).
enum Space { PLAYER, LOCAL_YAW, LOCAL_ROLL, WORLD }

## The prefix of every key this class writes to the settings of the save file.
const KEY := "gyro/"
const SENSITIVITY_MIN := 0.1
const SENSITIVITY_MAX := 5.0
## The tremor deadband, in degrees per second: off, and its top.
const DEADBAND_MAX := 10.0
## How much of the turn around up PLAYER space keeps before it reads the pad's
## own yaw and roll in full (GyroWiki's relax factor).
const PLAYER_RELAX := 1.41

static var enabled := false
static var sensitivity_x := 1.0
static var sensitivity_y := 1.0
static var invert_x := false
static var invert_y := false
static var ratchet: Ratchet = Ratchet.HOLD_TO_PAUSE
static var space: Space = Space.PLAYER
## Turns slower than this, in degrees per second, are scaled down (0: off).
static var deadband := 0.0
## The action that pauses the aim while held (or runs it, with HOLD_TO_AIM).
static var ratchet_action := &"gyro_ratchet"
## Shows the gyro rows with no pad with sensors connected: for screenshots,
## previews and tests. The aim itself still needs a real pad.
static var preview := false

static var _calibrations := {}  # pad GUID -> the engine's calibration Dictionary


## Puts every choice back to its default and forgets every calibration.
static func reset() -> void:
	enabled = false
	sensitivity_x = 1.0
	sensitivity_y = 1.0
	invert_x = false
	invert_y = false
	ratchet = Ratchet.HOLD_TO_PAUSE
	space = Space.PLAYER
	deadband = 0.0
	_calibrations.clear()


static func set_sensitivity_x(value: float) -> void:
	sensitivity_x = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)


static func set_sensitivity_y(value: float) -> void:
	sensitivity_y = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)


static func set_deadband(value: float) -> void:
	deadband = clampf(value, 0.0, DEADBAND_MAX)


## Whether this engine has the motion sensor API (Godot 4.7 and later).
static func supported() -> bool:
	return ClassDB.class_has_method("Input", "has_joy_motion_sensors")


## Whether pad `device` is connected and has motion sensors.
static func has_sensors(device: int) -> bool:
	if not supported() or device < 0 or not Input.get_connected_joypads().has(device):
		return false
	return bool(Input.call("has_joy_motion_sensors", device))


## The first connected pad with motion sensors, or -1.
static func sensor_device() -> int:
	for device in Input.get_connected_joypads():
		if has_sensors(device):
			return device
	return -1


## Whether the gyro rows belong on the screen: a pad with sensors is
## connected, or `preview` is on.
static func available() -> bool:
	return preview or sensor_device() >= 0


## Turns the sensors of pad `device` on and gives it its saved calibration.
## False when the pad has no sensors.
static func apply_to(device: int) -> bool:
	if not has_sensors(device):
		return false
	Input.call("set_joy_motion_sensors_enabled", device, true)
	var cal := calibration_for(Input.get_joy_guid(device))
	if not cal.is_empty():
		Input.call("set_joy_motion_sensors_calibration", device, cal)
	return true


## Starts calibrating pad `device`: the player sets it down and keeps it still.
## False when the pad has no sensors.
static func start_calibration(device: int) -> bool:
	if not apply_to(device):
		return false
	Input.call("start_joy_motion_sensors_calibration", device)
	return true


## Ends the calibration of pad `device` and keeps its result for that pad.
## False when the pad has no sensors or was not calibrating.
static func finish_calibration(device: int) -> bool:
	if not is_calibrating(device):
		return false
	Input.call("stop_joy_motion_sensors_calibration", device)
	var cal: Variant = Input.call("get_joy_motion_sensors_calibration", device)
	if cal is Dictionary and not (cal as Dictionary).is_empty():
		remember_calibration(Input.get_joy_guid(device), cal)
	return true


## Forgets the calibration of pad `device`, in the engine and in the settings.
static func clear_calibration(device: int) -> void:
	if not has_sensors(device):
		return
	Input.call("clear_joy_motion_sensors_calibration", device)
	_calibrations.erase(Input.get_joy_guid(device))


static func is_calibrating(device: int) -> bool:
	return has_sensors(device) and bool(Input.call("is_joy_motion_sensors_calibrating", device))


static func is_calibrated(device: int) -> bool:
	return has_sensors(device) and bool(Input.call("is_joy_motion_sensors_calibrated", device))


## Keeps `calibration` (the engine's Dictionary) for the pad with GUID `guid`.
static func remember_calibration(guid: String, calibration: Dictionary) -> void:
	if guid != "":
		_calibrations[guid] = calibration.duplicate(true)


## The kept calibration of the pad with GUID `guid`, or an empty Dictionary.
static func calibration_for(guid: String) -> Dictionary:
	return (_calibrations.get(guid, {}) as Dictionary).duplicate(true)


## Whether the ratchet action is held; false when the game has no such action.
static func ratchet_held() -> bool:
	return InputMap.has_action(ratchet_action) and Input.is_action_pressed(ratchet_action)


## The aim from a gyroscope reading `rate` (radians per second around the
## pad's X, Y and Z): turning the pad left aims left (x), tipping it up aims
## up (y, negative as on the screen). `gravity` is the pad's gravity (pointing
## down, as Input.get_joy_gravity gives it), for the PLAYER and WORLD spaces.
## The space, the deadband, sensitivity, invert and the ratchet are applied;
## zero while gyro aim is off.
static func aim_from_rate(rate: Vector3, ratchet_is_held: bool, gravity: Vector3 = Vector3.ZERO) -> Vector2:
	if not enabled:
		return Vector2.ZERO
	if ratchet_is_held == (ratchet == Ratchet.HOLD_TO_PAUSE):
		return Vector2.ZERO
	var turn := steady(turn_in_space(rate, gravity))
	var x := -turn.x * sensitivity_x * (-1.0 if invert_x else 1.0)
	var y := -turn.y * sensitivity_y * (-1.0 if invert_y else 1.0)
	return Vector2(x, y)


## The turn (x) and the tilt (y) of a gyroscope reading in `space`, in radians
## per second, before sensitivity and invert: positive x turns left, positive y
## tips up. With no gravity, PLAYER and WORLD read as LOCAL_YAW.
static func turn_in_space(rate: Vector3, gravity: Vector3 = Vector3.ZERO, in_space: int = -1) -> Vector2:
	var s := space if in_space < 0 else in_space
	var down := gravity.normalized() if gravity.length() > 0.01 else Vector3.ZERO
	if down == Vector3.ZERO and (s == Space.PLAYER or s == Space.WORLD):
		s = Space.LOCAL_YAW
	match s:
		Space.LOCAL_ROLL:
			return Vector2(rate.z, rate.x)
		Space.PLAYER:
			# GyroWiki's player space: the turn around up, from the pad's yaw and
			# roll only, so tipping the pad never turns the aim.
			var world_yaw := -(down.y * rate.y + down.z * rate.z)
			var most := Vector2(rate.y, rate.z).length()
			return Vector2(signf(world_yaw) * minf(absf(world_yaw) * PLAYER_RELAX, most), rate.x)
		Space.WORLD:
			var side := Vector3.RIGHT - down * down.x
			var tilt := rate.dot(side.normalized()) if side.length() > 0.01 else rate.x
			return Vector2(-rate.dot(down), tilt)
	return Vector2(rate.y, rate.x)


## `turn` with the tremor deadband applied: a turn slower than `deadband`
## degrees per second is scaled by how far it got toward it, so a shake fades
## out and slow aim still moves.
static func steady(turn: Vector2) -> Vector2:
	var limit := deg_to_rad(deadband)
	var speed := turn.length()
	if limit <= 0.0 or speed >= limit:
		return turn
	return turn * (speed / limit)


## The aim of pad `device` this frame, in radians per second; zero with no
## sensors there or with gyro aim off.
static func aim(device: int = 0) -> Vector2:
	if not enabled or not has_sensors(device):
		return Vector2.ZERO
	if not bool(Input.call("is_joy_motion_sensors_enabled", device)):
		apply_to(device)
	var rate: Variant = Input.call("get_joy_gyroscope", device)
	var gravity: Variant = Input.call("get_joy_gravity", device) \
			if ClassDB.class_has_method("Input", "get_joy_gravity") else Vector3.ZERO
	return aim_from_rate(rate if rate is Vector3 else Vector3.ZERO, ratchet_held(),
			gravity if gravity is Vector3 else Vector3.ZERO)


## Every choice as keys for KeybindStore.write_settings().
static func settings() -> Dictionary:
	var out := {
		KEY + "enabled": enabled,
		KEY + "sensitivity_x": sensitivity_x,
		KEY + "sensitivity_y": sensitivity_y,
		KEY + "invert_x": invert_x,
		KEY + "invert_y": invert_y,
		KEY + "ratchet": int(ratchet),
		KEY + "space": int(space),
		KEY + "deadband": deadband,
	}
	for guid: String in _calibrations:
		out[KEY + "calibration/" + guid] = _calibrations[guid]
	return out


## Takes the choices from the settings of a loaded save file. A value of the
## wrong type is skipped; a number out of range is clamped.
static func read_settings(values: Dictionary) -> void:
	for key: String in [KEY + "enabled", KEY + "invert_x", KEY + "invert_y"]:
		if values.get(key) is bool:
			match key.trim_prefix(KEY):
				"enabled": enabled = values[key]
				"invert_x": invert_x = values[key]
				"invert_y": invert_y = values[key]
	var sx: Variant = values.get(KEY + "sensitivity_x")
	if sx is float or sx is int:
		set_sensitivity_x(float(sx))
	var sy: Variant = values.get(KEY + "sensitivity_y")
	if sy is float or sy is int:
		set_sensitivity_y(float(sy))
	var r: Variant = values.get(KEY + "ratchet")
	if r is int and Ratchet.values().has(r):
		ratchet = r
	var sp: Variant = values.get(KEY + "space")
	if sp is int and Space.values().has(sp):
		space = sp
	var db: Variant = values.get(KEY + "deadband")
	if db is float or db is int:
		set_deadband(float(db))
	for key: Variant in values:
		if key is String and (key as String).begins_with(KEY + "calibration/") and values[key] is Dictionary:
			remember_calibration((key as String).trim_prefix(KEY + "calibration/"), values[key])
