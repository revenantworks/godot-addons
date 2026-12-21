class_name KeybindAxes
## Invert, sensitivity and a dead zone per stick, for the look and move axes a
## game reads itself. Rebind Ready keeps the player's choices and saves them in
## the settings of the save file; the game calls the read helpers here in its
## own code (_process, _unhandled_input), so the choices reach play.
##
## Six axes take invert and sensitivity: the look stick's X and Y, the mouse's
## X and Y, and the move stick's X and Y (its speed scales the push, so above
## 1.0 a part push reaches full speed sooner). Each stick has its own dead zone: a round one, rescaled so
## a push just past it starts at zero and a full push still reads 1. Each stick
## also takes a response curve (Linear, Exponential, Dynamic or Digital) that
## shapes how a push turns into speed.
##
## At startup, after KeybindStore.load():
##     KeybindAxes.read_settings(loaded["settings"])
## In play:
##     var look := KeybindAxes.look_from_stick() * turn_speed * delta
##     var turn := KeybindAxes.look_from_mouse(event.relative) * mouse_speed

enum Stick { LEFT, RIGHT }

## The axes that take invert and sensitivity.
const AXES: Array[String] = ["stick_x", "stick_y", "mouse_x", "mouse_y", "move_x", "move_y"]
## The prefix of every key this class writes to the settings of the save file.
const KEY := "axes/"
const SENSITIVITY_MIN := 0.1
const SENSITIVITY_MAX := 5.0
const DEADZONE_MAX := 0.9
const DEFAULT_DEADZONE := 0.2

## The stick look_from_stick() reads; the other one is the move stick.
static var look_stick: Stick = Stick.RIGHT

static var _inverted := {}
static var _sensitivity := {}
static var _deadzone := {Stick.LEFT: DEFAULT_DEADZONE, Stick.RIGHT: DEFAULT_DEADZONE}
static var _outer := {}
## The largest outer dead zone.
const OUTER_MAX := 0.5

## How a stick's push turns into speed, after its dead zones (XAG 107, input
## shaping). LINEAR keeps the push as it is. EXPONENTIAL slows small pushes for
## fine aim. DYNAMIC eases in and out: slow near the middle and near the edge,
## quick between. DIGITAL turns any push past the dead zone into a full one.
enum CurveKind { LINEAR, EXPONENTIAL, DYNAMIC, DIGITAL }
## The words for each curve, in the order of CurveKind.
const CURVE_NAMES := ["Linear", "Exponential", "Dynamic", "Digital"]  # i18n
## How strongly Exponential and Dynamic bend the push: 0 is linear, 1 the most.
const DEFAULT_CURVE_STRENGTH := 0.5
static var _curve := {}
static var _curve_strength := {}

## The two triggers, for their actuation point and dead zone.
enum Trigger { LEFT, RIGHT }
const TRIGGER_POINT_MIN := 0.05
const TRIGGER_POINT_MAX := 0.95
const DEFAULT_TRIGGER_POINT := 0.5
const TRIGGER_DEADZONE_MAX := 0.5
static var _trigger_point := {}
static var _trigger_deadzone := {}
static var _moved := {}  # action -> the deadzone it had before a trigger point changed it


## Back to the defaults: nothing inverted, sensitivity 1, dead zone 0.2, no
## outer dead zone, a linear curve.
static func reset() -> void:
	_inverted.clear()
	_sensitivity.clear()
	_outer.clear()
	_curve.clear()
	_curve_strength.clear()
	_trigger_point.clear()
	_trigger_deadzone.clear()
	apply_triggers()
	_deadzone = {Stick.LEFT: DEFAULT_DEADZONE, Stick.RIGHT: DEFAULT_DEADZONE}


static func is_inverted(axis: String) -> bool:
	return bool(_inverted.get(axis, false))


static func set_inverted(axis: String, on: bool) -> void:
	if axis in AXES:
		_inverted[axis] = on


static func sensitivity(axis: String) -> float:
	return float(_sensitivity.get(axis, 1.0))


## Sets a sensitivity, held between SENSITIVITY_MIN and SENSITIVITY_MAX.
static func set_sensitivity(axis: String, value: float) -> void:
	if axis in AXES:
		_sensitivity[axis] = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)


static func deadzone(stick: Stick) -> float:
	return float(_deadzone.get(stick, DEFAULT_DEADZONE))


## Sets a stick's dead zone, held between 0 and DEADZONE_MAX.
static func set_deadzone(stick: Stick, value: float) -> void:
	_deadzone[stick] = clampf(value, 0.0, DEADZONE_MAX)


## How much of a stick's far edge reads as full tilt; 0 (the default) is none.
## A worn stick that no longer reaches its edge gets full speed back with it.
static func outer_deadzone(stick: Stick) -> float:
	return float(_outer.get(stick, 0.0))


## Sets a stick's outer dead zone, held between 0 and OUTER_MAX.
static func set_outer_deadzone(stick: Stick, value: float) -> void:
	_outer[stick] = clampf(value, 0.0, OUTER_MAX)


## How far `trigger` must be pulled before an action bound to it fires, 0.05 to
## 0.95 (0.5 at first). A light pull for weak fingers; a short one for a pad
## with trigger stops.
## The response curve of `stick`; LINEAR until one is picked.
static func curve(stick: Stick) -> CurveKind:
	return _curve.get(stick, CurveKind.LINEAR)


## Picks the response curve of `stick`; a value that is not a CurveKind changes nothing.
static func set_curve(stick: Stick, value: int) -> void:
	if value in CurveKind.values():
		_curve[stick] = value


## How strongly the curve of `stick` bends the push, from 0 to 1.
static func curve_strength(stick: Stick) -> float:
	return _curve_strength.get(stick, DEFAULT_CURVE_STRENGTH)


static func set_curve_strength(stick: Stick, value: float) -> void:
	_curve_strength[stick] = clampf(value, 0.0, 1.0)


## A push of `amount` (0 to 1, past the dead zones) after the curve of `stick`.
## Every curve keeps 0 at 0 and 1 at 1.
static func curve_value(amount: float, stick: Stick) -> float:
	var m := clampf(amount, 0.0, 1.0)
	var k := curve_strength(stick)
	match curve(stick):
		CurveKind.EXPONENTIAL:
			return pow(m, 1.0 + 2.0 * k)
		CurveKind.DYNAMIC:
			return lerpf(m, m * m * (3.0 - 2.0 * m), k)
		CurveKind.DIGITAL:
			return 1.0 if m > 0.0 else 0.0
	return m


static func trigger_point(trigger: Trigger) -> float:
	return float(_trigger_point.get(trigger, DEFAULT_TRIGGER_POINT))


## Sets a trigger's actuation point and puts it on the InputMap at once.
static func set_trigger_point(trigger: Trigger, value: float) -> void:
	_trigger_point[trigger] = clampf(value, TRIGGER_POINT_MIN, TRIGGER_POINT_MAX)
	apply_triggers()


## The part of a trigger's travel that reads as 0 in trigger_value(), 0 to 0.5.
static func trigger_deadzone(trigger: Trigger) -> float:
	return float(_trigger_deadzone.get(trigger, 0.0))


static func set_trigger_deadzone(trigger: Trigger, value: float) -> void:
	_trigger_deadzone[trigger] = clampf(value, 0.0, TRIGGER_DEADZONE_MAX)


## A trigger's raw pull with its dead zone: 0 inside it, then rescaled to 1.
static func trigger_value_of(raw: float, trigger: Trigger) -> float:
	var dz := trigger_deadzone(trigger)
	var pull := clampf(raw, 0.0, 1.0)
	if pull <= dz:
		return 0.0
	return (pull - dz) / (1.0 - dz)


## The pull of `trigger` on pad `device`, with its dead zone; for an analog
## use of the trigger (an accelerator, a bow).
static func trigger_value(trigger: Trigger, device: int = 0) -> float:
	var axis := JOY_AXIS_TRIGGER_LEFT if trigger == Trigger.LEFT else JOY_AXIS_TRIGGER_RIGHT
	return trigger_value_of(Input.get_joy_axis(device, axis), trigger)


## Puts the trigger points on the InputMap: each action bound to a trigger
## fires at that trigger's point (the lower one when it has both), and an
## action no longer bound to one gets its own deadzone back. KeybindStore.apply()
## and read_settings() call it; call it after you change the InputMap yourself.
static func apply_triggers() -> void:
	for row: Dictionary in KeybindActions.actions:
		var name: String = row["name"]
		if not InputMap.has_action(name):
			continue
		var point := INF
		for ev in InputMap.action_get_events(name):
			if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				var t := Trigger.LEFT if (ev as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT else Trigger.RIGHT
				point = minf(point, trigger_point(t))
		if point == INF:
			if _moved.has(name):
				InputMap.action_set_deadzone(name, _moved[name])
				_moved.erase(name)
			continue
		if not _moved.has(name):
			_moved[name] = InputMap.action_get_deadzone(name)
		InputMap.action_set_deadzone(name, point)


## The choices as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	var out := {}
	for axis in AXES:
		out[KEY + "invert_" + axis] = is_inverted(axis)
		out[KEY + "sensitivity_" + axis] = sensitivity(axis)
	out[KEY + "deadzone_left"] = deadzone(Stick.LEFT)
	out[KEY + "deadzone_right"] = deadzone(Stick.RIGHT)
	out[KEY + "outer_left"] = outer_deadzone(Stick.LEFT)
	out[KEY + "outer_right"] = outer_deadzone(Stick.RIGHT)
	for pair in [[Stick.LEFT, "left"], [Stick.RIGHT, "right"]]:
		out[KEY + "curve_" + pair[1]] = curve(pair[0])
		out[KEY + "curve_strength_" + pair[1]] = curve_strength(pair[0])
	for pair in [[Trigger.LEFT, "left"], [Trigger.RIGHT, "right"]]:
		out[KEY + "trigger_point_" + pair[1]] = trigger_point(pair[0])
		out[KEY + "trigger_deadzone_" + pair[1]] = trigger_deadzone(pair[0])
	return out


## Applies the choices in `settings` (the "settings" of KeybindStore.load()).
## A value of the wrong type is left out; a number out of range is held in it.
static func read_settings(values: Dictionary) -> void:
	for axis in AXES:
		var inv = values.get(KEY + "invert_" + axis)
		if typeof(inv) == TYPE_BOOL:
			set_inverted(axis, inv)
		var sens = values.get(KEY + "sensitivity_" + axis)
		if typeof(sens) in [TYPE_FLOAT, TYPE_INT]:
			set_sensitivity(axis, float(sens))
	for pair in [[Stick.LEFT, "deadzone_left"], [Stick.RIGHT, "deadzone_right"]]:
		var dz = values.get(KEY + pair[1])
		if typeof(dz) in [TYPE_FLOAT, TYPE_INT]:
			set_deadzone(pair[0], float(dz))
	for pair in [[Stick.LEFT, "outer_left"], [Stick.RIGHT, "outer_right"]]:
		var outer = values.get(KEY + pair[1])
		if typeof(outer) in [TYPE_FLOAT, TYPE_INT]:
			set_outer_deadzone(pair[0], float(outer))
	for pair in [[Stick.LEFT, "left"], [Stick.RIGHT, "right"]]:
		var shape = values.get(KEY + "curve_" + pair[1])
		if typeof(shape) == TYPE_INT:
			set_curve(pair[0], shape)
		var strength = values.get(KEY + "curve_strength_" + pair[1])
		if typeof(strength) in [TYPE_FLOAT, TYPE_INT]:
			set_curve_strength(pair[0], float(strength))
	for pair in [[Trigger.LEFT, "left"], [Trigger.RIGHT, "right"]]:
		var point = values.get(KEY + "trigger_point_" + pair[1])
		if typeof(point) in [TYPE_FLOAT, TYPE_INT]:
			_trigger_point[pair[0]] = clampf(float(point), TRIGGER_POINT_MIN, TRIGGER_POINT_MAX)
		var tdz = values.get(KEY + "trigger_deadzone_" + pair[1])
		if typeof(tdz) in [TYPE_FLOAT, TYPE_INT]:
			set_trigger_deadzone(pair[0], float(tdz))
	apply_triggers()


## One number of `axis` with its invert and sensitivity applied. An unknown
## axis comes back as it went in.
static func apply(axis: String, value: float) -> float:
	return value * sensitivity(axis) * (-1.0 if is_inverted(axis) else 1.0)


## A stick's raw push with its round dead zone: zero inside it, then rescaled
## so the push grows from 0 at its edge to 1 at full tilt.
## With an outer dead zone, the push reaches 1 that much before full tilt.
## The stick's response curve then shapes the size of the push, never its way.
static func apply_deadzone(raw: Vector2, stick: Stick) -> Vector2:
	var dz := deadzone(stick)
	var length := minf(raw.length(), 1.0)
	if length <= dz or length == 0.0:
		return Vector2.ZERO
	var top := maxf(1.0 - outer_deadzone(stick), dz)
	var v: Vector2
	if dz == 0.0 and top == 1.0:
		v = raw.limit_length(1.0)
	elif length >= top:
		v = raw.normalized()
	else:
		v = raw.normalized() * ((length - dz) / (top - dz))
	if curve(stick) == CurveKind.LINEAR:
		return v
	return v.normalized() * curve_value(v.length(), stick)


## The raw push of a stick of pad `device`; zero with no pad there.
static func stick_vector(stick: Stick, device: int = 0) -> Vector2:
	var x := JOY_AXIS_LEFT_X if stick == Stick.LEFT else JOY_AXIS_RIGHT_X
	var y := JOY_AXIS_LEFT_Y if stick == Stick.LEFT else JOY_AXIS_RIGHT_Y
	return Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y))


## A look stick's raw push with the dead zone, invert and sensitivity applied.
static func look_from_stick_value(raw: Vector2) -> Vector2:
	var v := apply_deadzone(raw, look_stick)
	return Vector2(apply("stick_x", v.x), apply("stick_y", v.y))


## A move stick's raw push with its dead zone, invert and speed applied.
static func move_from_stick_value(raw: Vector2) -> Vector2:
	var v := apply_deadzone(raw, _move_stick())
	return Vector2(apply("move_x", v.x), apply("move_y", v.y))


## The look stick of pad `device`, ready to turn a camera with.
static func look_from_stick(device: int = 0) -> Vector2:
	return look_from_stick_value(stick_vector(look_stick, device))


## The move stick of pad `device`, with its dead zone.
static func move_from_stick(device: int = 0) -> Vector2:
	return move_from_stick_value(stick_vector(_move_stick(), device))


## A mouse motion's `relative` with the mouse's invert and sensitivity applied.
static func look_from_mouse(relative: Vector2) -> Vector2:
	return Vector2(apply("mouse_x", relative.x), apply("mouse_y", relative.y))


## Look from four actions (keys, a stick bound to actions, anything): the
## look stick's dead zone, then the player's invert and speed, as from the stick.
## A missing action counts as not held.
static func look_from_actions(left: StringName, right: StringName, up: StringName,
		down: StringName) -> Vector2:
	var push := Vector2.ZERO
	if InputMap.has_action(left) and InputMap.has_action(right):
		push.x = Input.get_axis(left, right)
	if InputMap.has_action(up) and InputMap.has_action(down):
		push.y = Input.get_axis(up, down)
	var length := push.length()
	var dz := deadzone(look_stick)
	if length <= dz:
		return Vector2.ZERO
	var v := push.limit_length(1.0)
	return Vector2(apply("stick_x", v.x), apply("stick_y", v.y))


## Input.get_vector() for four actions, with `stick`'s dead zone, for a game
## that moves through actions bound to the stick.
static func action_vector(neg_x: StringName, pos_x: StringName, neg_y: StringName,
		pos_y: StringName, stick: Stick = Stick.LEFT) -> Vector2:
	return Input.get_vector(neg_x, pos_x, neg_y, pos_y, deadzone(stick))


static func _move_stick() -> Stick:
	return Stick.LEFT if look_stick == Stick.RIGHT else Stick.RIGHT
