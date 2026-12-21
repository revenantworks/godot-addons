class_name KeybindTurbo
extends RefCounted
## Turbo and auto-repeat: an action fires again and again at a rate the player
## sets, for a player who cannot press fast. You, the developer, offer the
## actions it may reach (fire, attack, scroll a list), and leave out any where
## repeating would be unfair; an action you never offer never repeats. The
## player picks a mode for each offered action, and one rate for all of them.
## Rebind Ready keeps those choices in the settings of the save file, under
## "turbo/", and the Settings menu's Accessibility tab shows them.
##
## WHILE_HELD fires on the press and then at the rate while the action is held.
## AUTO starts firing on one press and stops on the next, so the player need not
## hold at all. OFF fires once per press, as a plain press does.
##
## At startup, after KeybindStore.load():
##     KeybindTurbo.offer(&"fire")
##     KeybindTurbo.read_settings(loaded["settings"])
## Every frame (in _process or _physics_process):
##     if KeybindTurbo.fired(&"fire"): shoot()

enum Mode { OFF, WHILE_HELD, AUTO }

## The prefix of every key this class writes to the settings of the save file.
const KEY := "turbo/"

## The rate in presses a second: the default and its range.
const RATE_DEFAULT := 10
const RATE_MIN := 2
const RATE_MAX := 30

## Answers whether an action is held right now (action -> bool). Unset, it is
## Input.is_action_pressed; tests set it to fake held actions.
static var down_probe: Callable

## The clock in milliseconds. Unset, it is Time.get_ticks_msec; tests set it.
static var clock: Callable

## The number of the frame now. Unset, it counts process frames and physics
## ticks apart; tests set it to step frames without waiting for them.
static var frame_probe: Callable

static var _rate := RATE_DEFAULT
static var _offered: Array[StringName] = []
static var _modes := {}  # action -> Mode, the player's choice
static var _state := {}  # action -> Dictionary, see _step
static var _seen_frame := {}  # action -> the frame _step last ran on
static var _fired := {}  # action -> whether it fired on that frame


## Back to the defaults: nothing offered, every mode off, the default rate.
static func reset() -> void:
	_rate = RATE_DEFAULT
	_offered.clear()
	_modes.clear()
	forget()


## Stops every repeat in progress, AUTO included, so nothing fires from a press
## that began before. Call it when a menu opens or a round ends.
static func forget() -> void:
	_state.clear()
	_seen_frame.clear()
	_fired.clear()
	for action: StringName in _offered:
		_state[action] = _fresh(_is_down(action))


static func _fresh(ignored: bool = false) -> Dictionary:
	return {"down": ignored, "ignored": ignored, "auto": false, "next_at": 0}


## Lets the player turn on turbo for `action`. Offer it again and nothing
## changes.
static func offer(action: StringName) -> void:
	if not _offered.has(action):
		_offered.append(action)
		_state.erase(action)
		_seen_frame.erase(action)


## Takes turbo away from `action`, for fairness: its mode is dropped, it fires
## once per press, and the Settings menu no longer shows it.
static func forbid(action: StringName) -> void:
	_offered.erase(action)
	_modes.erase(action)
	_state.erase(action)
	_seen_frame.erase(action)
	_fired.erase(action)


## Every offered action, in the order offered. The Settings menu shows the turbo
## rows only when there is one.
static func offered() -> Array[StringName]:
	return _offered.duplicate()


static func is_offered(action: StringName) -> bool:
	return _offered.has(action)


## The player's mode for `action`: OFF for an action not offered.
static func mode(action: StringName) -> Mode:
	if not _offered.has(action):
		return Mode.OFF
	return _modes.get(action, Mode.OFF)


## Sets the mode of an offered action; an action not offered stays OFF.
static func set_mode(action: StringName, value: Mode) -> void:
	if not _offered.has(action) or not Mode.values().has(value):
		return
	if value == Mode.OFF:
		_modes.erase(action)
	else:
		_modes[action] = value
	_state.erase(action)
	_seen_frame.erase(action)


## The rate in presses a second.
static func rate() -> int:
	return _rate


## Sets the rate, held between RATE_MIN and RATE_MAX.
static func set_rate(per_second: int) -> void:
	_rate = clampi(per_second, RATE_MIN, RATE_MAX)


## The time between two repeats, in milliseconds.
static func period() -> int:
	return maxi(1, roundi(1000.0 / float(_rate)))


## The name the menu shows for `action`: its label in KeybindActions, or one
## made from its name.
static func label_of(action: StringName) -> String:
	for a: Dictionary in KeybindActions.actions:
		if StringName(a.get("name", "")) == action:
			return String(a.get("label", action))
	return KeybindActions.label_from_name(String(action))


## Whether `action` fired this frame: on the press, and then at the rate while
## its mode repeats. Ask it every frame you read the action. Asked again in the
## same frame, it answers the same.
static func fired(action: StringName) -> bool:
	_step(action)
	return bool(_fired.get(action, false))


## Whether AUTO is firing `action` now, for a light on the screen.
static func auto_running(action: StringName) -> bool:
	_step(action)
	return bool((_state.get(action, {}) as Dictionary).get("auto", false))


## The choices as settings for KeybindStore.save() or write_settings(). Only
## the modes that are on are written.
static func settings() -> Dictionary:
	var out := {KEY + "rate": _rate}
	for action: StringName in _modes:
		out[KEY + "mode/" + String(action)] = int(_modes[action])
	return out


## Applies the choices in `values` (the "settings" of KeybindStore.load()). A
## value of the wrong type is left out, a number out of range is held in it, and
## a mode for an action not offered is left out.
static func read_settings(values: Dictionary) -> void:
	var r: Variant = values.get(KEY + "rate")
	if typeof(r) in [TYPE_INT, TYPE_FLOAT]:
		set_rate(int(r))
	for key: Variant in values:
		if not (key is String) or not String(key).begins_with(KEY + "mode/"):
			continue
		var m: Variant = values[key]
		if typeof(m) != TYPE_INT:
			continue
		set_mode(StringName(String(key).trim_prefix(KEY + "mode/")), m)


# Follows `action` to this frame once, and records whether it fired.
static func _step(action: StringName) -> void:
	var frame := _frame()
	if _seen_frame.get(action, -1) == frame:
		return
	_seen_frame[action] = frame
	_fired[action] = false
	var s: Dictionary = _state.get(action, {})
	if s.is_empty():
		s = _fresh()
		_state[action] = s
	var down := _is_down(action)
	if s["ignored"]:
		if not down:
			s["ignored"] = false
			s["down"] = false
		return
	var now := _now()
	var pressed: bool = down and not s["down"]
	s["down"] = down
	match mode(action):
		Mode.WHILE_HELD:
			if pressed:
				_fired[action] = true
				s["next_at"] = now + period()
			elif down and now >= int(s["next_at"]):
				_fired[action] = true
				s["next_at"] = now + period()
		Mode.AUTO:
			if pressed:
				s["auto"] = not s["auto"]
				if s["auto"]:
					_fired[action] = true
					s["next_at"] = now + period()
			elif s["auto"] and now >= int(s["next_at"]):
				_fired[action] = true
				s["next_at"] = now + period()
		_:
			s["auto"] = false
			_fired[action] = pressed


static func _is_down(action: StringName) -> bool:
	if down_probe.is_valid():
		return bool(down_probe.call(action))
	if not InputMap.has_action(action):
		return false
	if not KeybindActions.context_enabled(KeybindActions.context_of(action)):
		return false
	return Input.is_action_pressed(action)


static func _now() -> int:
	if clock.is_valid():
		return int(clock.call())
	return Time.get_ticks_msec()


# Physics ticks and process frames count apart, as in KeybindActions.
static func _frame() -> int:
	if frame_probe.is_valid():
		return int(frame_probe.call())
	if Engine.is_in_physics_frame():
		return Engine.get_physics_frames() * 2 + 1
	return Engine.get_process_frames() * 2
