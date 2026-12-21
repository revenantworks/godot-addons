class_name KeybindPress
extends RefCounted
## Press modes: one button, more than one job. You, the developer, declare which
## presses an action answers to (a tap, a long press, a double tap, the release),
## and your game asks each frame which of them happened. The player sets the
## timing once for every action: how long a long press takes, how quick a double
## tap must be, whether menu holds are fast, and whether long presses and double
## taps are on at all. Rebind Ready keeps those choices in the settings of the
## save file, under "press/", and the Settings menu's Accessibility tab shows them.
##
## A hold never leaks a tap: when an action answers to a long press, a press held
## past the hold time is a long press and only that, and a tap is a press let go
## before it. When an action answers to a double tap, one tap waits out the
## double tap window before it counts, so the first tap of a double never fires.
##
## At startup, after KeybindStore.load():
##     KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
##     KeybindPress.declare(&"craft", [KeybindPress.LONG], true)  # a menu hold
##     KeybindPress.read_settings(loaded["settings"])
## Every frame (in _process or _physics_process):
##     if KeybindPress.happened(&"use", KeybindPress.TAP): open_the_door()
##     if KeybindPress.happened(&"use", KeybindPress.LONG): pick_the_lock()
##     ring.value = KeybindPress.hold_progress(&"craft")

## The presses an action can answer to. TAP: pressed and let go before the hold
## time. LONG: held for the hold time, once per press. DOUBLE: a second press
## within the double tap window of the first one's release. RELEASE: let go.
const TAP := "tap"
const LONG := "long"
const DOUBLE := "double"
const RELEASE := "release"
const GESTURES: Array[String] = [TAP, LONG, DOUBLE, RELEASE]

## The prefix of every key this class writes to the settings of the save file.
const KEY := "press/"

## The hold time a long press takes, in milliseconds: the default and its range.
const HOLD_DEFAULT := 500
const HOLD_MIN := 200
const HOLD_MAX := 2000

## The double tap window, in milliseconds: the default and its range.
const DOUBLE_DEFAULT := 300
const DOUBLE_MIN := 150
const DOUBLE_MAX := 1000

## The hold time of a menu hold while fast menu holds are on, in milliseconds.
const FAST_MENU_MS := 100

## Answers whether an action is held right now (action -> bool). Unset, it is
## Input.is_action_pressed; tests set it to fake held actions.
static var down_probe: Callable

## The clock in milliseconds. Unset, it is Time.get_ticks_msec; tests set it.
static var clock: Callable

## The number of the frame now. Unset, it counts process frames and physics
## ticks apart; tests set it to step frames without waiting for them.
static var frame_probe: Callable

static var _hold_ms := HOLD_DEFAULT
static var _double_ms := DOUBLE_DEFAULT
static var _fast_menu := false
static var _timed := true  # long presses and double taps on

static var _declared := {}  # action -> Array of gestures
static var _menu := {}  # the actions declared as menu holds, as a set
static var _state := {}  # action -> Dictionary, see _step
static var _seen_frame := {}  # action -> the frame _step last ran on
static var _fired := {}  # action -> the gestures that happened on that frame


## Back to the defaults: nothing declared, and every timing at its default.
static func reset() -> void:
	_hold_ms = HOLD_DEFAULT
	_double_ms = DOUBLE_DEFAULT
	_fast_menu = false
	_timed = true
	_declared.clear()
	_menu.clear()
	forget()


## Forgets every press in progress, so nothing fires from a press that began
## before. Call it when a menu opens or a round ends.
static func forget() -> void:
	_state.clear()
	_seen_frame.clear()
	_fired.clear()
	for action: StringName in _declared:
		_state[action] = _fresh(_is_down(action))


# A press record. `ignored` marks a press from before forget(): it counts as
# held until it is let go, and nothing it does fires.
static func _fresh(ignored: bool = false) -> Dictionary:
	return {"down": ignored, "ignored": ignored, "down_at": 0, "long_done": false,
			"second": false, "waiting": false, "up_at": 0}


## Declares the presses `action` answers to, from GESTURES (others are left out).
## `menu` true marks a menu hold (crafting, buying, spending points), which fast
## menu holds shorten. Declaring an action again replaces its list.
static func declare(action: StringName, gestures: Array, menu: bool = false) -> void:
	var list: Array[String] = []
	for g: Variant in gestures:
		if g is String and GESTURES.has(g) and not list.has(g):
			list.append(g)
	_declared[action] = list
	if menu:
		_menu[action] = true
	else:
		_menu.erase(action)
	_state.erase(action)
	_seen_frame.erase(action)


## The presses `action` answers to, or [] for an action never declared.
static func gestures_of(action: StringName) -> Array[String]:
	var list: Array[String] = []
	list.assign(_declared.get(action, []))
	return list


## Every declared action, in the order declared. The Settings menu shows the
## timing rows only when there is one.
static func declared_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for action: StringName in _declared:
		out.append(action)
	return out


## Whether `action` was declared as a menu hold.
static func is_menu_hold(action: StringName) -> bool:
	return _menu.has(action)


## The hold time of a long press, in milliseconds.
static func hold_time() -> int:
	return _hold_ms


## Sets the hold time, held between HOLD_MIN and HOLD_MAX.
static func set_hold_time(msec: int) -> void:
	_hold_ms = clampi(msec, HOLD_MIN, HOLD_MAX)


## The double tap window, in milliseconds.
static func double_window() -> int:
	return _double_ms


## Sets the double tap window, held between DOUBLE_MIN and DOUBLE_MAX.
static func set_double_window(msec: int) -> void:
	_double_ms = clampi(msec, DOUBLE_MIN, DOUBLE_MAX)


## Whether menu holds take FAST_MENU_MS in place of the hold time.
static func fast_menu_holds() -> bool:
	return _fast_menu


static func set_fast_menu_holds(on: bool) -> void:
	_fast_menu = on


## Whether long presses and double taps are on (the default). Off, an action
## with one job, a long press or a double tap, does it on a plain press, for a
## player who cannot hold or double tap. An action with two jobs keeps its
## timing: give its second job an action of its own too, so it can be bound.
static func timed_presses() -> bool:
	return _timed


static func set_timed_presses(on: bool) -> void:
	_timed = on
	forget()


## The hold time `action` asks for now: FAST_MENU_MS for a menu hold while fast
## menu holds are on, else hold_time().
static func hold_time_of(action: StringName) -> int:
	if _fast_menu and _menu.has(action):
		return mini(FAST_MENU_MS, _hold_ms)
	return _hold_ms


## Whether `gesture` happened to `action` this frame. Ask it every frame you
## read the action: the press is followed from frame to frame, and one press
## answers once. Asked again in the same frame, it answers the same.
static func happened(action: StringName, gesture: String) -> bool:
	_step(action)
	return (_fired.get(action, []) as Array).has(gesture)


## How far a long press of `action` has come, 0 to 1: 0 while it is not held,
## 1 once the long press has happened. Draw a ring or a bar with it.
static func hold_progress(action: StringName) -> float:
	_step(action)
	var s: Dictionary = _state.get(action, {})
	if not s.get("down", false):
		return 0.0
	if s.get("long_done", false):
		return 1.0
	var need := hold_time_of(action)
	return clampf(float(_now() - int(s["down_at"])) / float(need), 0.0, 1.0)


## The choices as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	return {KEY + "hold_ms": _hold_ms, KEY + "double_ms": _double_ms,
			KEY + "fast_menu": _fast_menu, KEY + "timed": _timed}


## Applies the choices in `values` (the "settings" of KeybindStore.load()). A
## value of the wrong type is left out; a number out of range is held in it.
static func read_settings(values: Dictionary) -> void:
	var h = values.get(KEY + "hold_ms")
	if typeof(h) in [TYPE_INT, TYPE_FLOAT]:
		set_hold_time(int(h))
	var d = values.get(KEY + "double_ms")
	if typeof(d) in [TYPE_INT, TYPE_FLOAT]:
		set_double_window(int(d))
	var f = values.get(KEY + "fast_menu")
	if typeof(f) == TYPE_BOOL:
		set_fast_menu_holds(f)
	var t = values.get(KEY + "timed")
	if typeof(t) == TYPE_BOOL and t != _timed:
		set_timed_presses(t)


# Follows `action` to this frame once, and records what happened on it.
static func _step(action: StringName) -> void:
	var frame := _frame()
	if _seen_frame.get(action, -1) == frame:
		return
	_seen_frame[action] = frame
	var fired: Array[String] = []
	_fired[action] = fired
	var list: Array = _declared.get(action, [])
	if list.is_empty():
		return
	var s: Dictionary = _state.get(action, {})
	if s.is_empty():
		s = _fresh()
		_state[action] = s
	var now := _now()
	var down := _is_down(action)
	if s["ignored"]:
		if not down:
			s["ignored"] = false
			s["down"] = false
		return
	var one_job := list.size() - int(list.has(RELEASE)) == 1
	var plain := not _timed and one_job and (list.has(LONG) or list.has(DOUBLE))
	if down and not s["down"]:
		s["down"] = true
		s["down_at"] = now
		s["long_done"] = false
		s["second"] = false
		if plain:
			fired.append(LONG if list.has(LONG) else DOUBLE)
			s["long_done"] = true
			s["second"] = true
		elif list.has(DOUBLE) and s["waiting"] and now - int(s["up_at"]) <= _double_ms:
			fired.append(DOUBLE)
			s["second"] = true
		s["waiting"] = false
	elif down and s["down"]:
		if list.has(LONG) and not s["long_done"] and not s["second"] \
				and now - int(s["down_at"]) >= hold_time_of(action):
			fired.append(LONG)
			s["long_done"] = true
	elif not down and s["down"]:
		s["down"] = false
		if list.has(RELEASE):
			fired.append(RELEASE)
		var quick := now - int(s["down_at"]) < hold_time_of(action)
		if not s["long_done"] and not s["second"] and quick:
			if list.has(DOUBLE):
				s["waiting"] = true
				s["up_at"] = now
			elif list.has(TAP):
				fired.append(TAP)
	elif s["waiting"] and now - int(s["up_at"]) > _double_ms:
		s["waiting"] = false
		if list.has(TAP):
			fired.append(TAP)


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
