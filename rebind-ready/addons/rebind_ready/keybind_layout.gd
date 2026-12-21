class_name KeybindLayout
extends RefCounted
## Layout flips for a player who holds the pad another way: the two sticks
## trade places (always, or only while aiming), the two triggers trade places,
## the two bumpers trade places. A flip runs before the bindings reach the
## InputMap, so every action bound to a stick, a trigger or a bumper moves with
## it, and the look and move reads of KeybindAxes follow the sticks.
##
## The bindings themselves never change: the save file, the Controls screen and
## every list keep the buttons as the player set them, and only the live
## InputMap holds the flipped events. A prompt (KeybindPrompt) reads the live
## InputMap, so it shows the button to press.
##
## With "While aiming", the sticks trade only while `aim_action` is held, and
## only their directions: the stick clicks stay. Call update() once a frame
## (in _process), or set_aiming() yourself when your aim starts and stops.
##
## At startup, after KeybindStore.load():
##     KeybindLayout.read_settings(loaded["settings"])
## The Controls screen shows the three choices under "Look and sticks" and
## saves them; in your own menu:
##     KeybindLayout.set_swap_bumpers(true)
##     KeybindStore.write_settings(KeybindLayout.settings())

enum Sticks { OFF, ALWAYS, WHILE_AIMING }

## The words of each stick choice, by Sticks, for a picker.
const STICK_NAMES := ["Off", "Always", "While aiming"]  # i18n

## The prefix of every key this class writes to the settings of the save file.
const KEY := "layout/"

## The action that counts as aiming for Sticks.WHILE_AIMING.
static var aim_action: StringName = &"aim"

static var _sticks: Sticks = Sticks.OFF
static var _triggers := false
static var _bumpers := false
static var _aiming := false


## Back to no flips, and the InputMap with them.
static func reset() -> void:
	_change(func() -> void:
		_sticks = Sticks.OFF
		_triggers = false
		_bumpers = false
		_aiming = false)


static func stick_swap() -> Sticks:
	return _sticks


## Picks when the sticks trade places; a value that is not a Sticks changes nothing.
static func set_stick_swap(value: int) -> void:
	if value in Sticks.values():
		_change(func() -> void: _sticks = value as Sticks)


static func triggers_swapped() -> bool:
	return _triggers


static func set_swap_triggers(on: bool) -> void:
	_change(func() -> void: _triggers = on)


static func bumpers_swapped() -> bool:
	return _bumpers


static func set_swap_bumpers(on: bool) -> void:
	_change(func() -> void: _bumpers = on)


## Whether the sticks have traded places right now.
static func sticks_swapped() -> bool:
	return _sticks == Sticks.ALWAYS or (_sticks == Sticks.WHILE_AIMING and _aiming)


## Tells the layout that the player started or stopped aiming. Only
## Sticks.WHILE_AIMING listens to it.
static func set_aiming(on: bool) -> void:
	if on == _aiming:
		return
	_change(func() -> void: _aiming = on)


## Reads `aim_action` and follows it: call it once a frame with "While aiming".
## Does nothing for the other choices, or when the action does not exist.
static func update() -> void:
	if _sticks != Sticks.WHILE_AIMING or not InputMap.has_action(aim_action):
		return
	set_aiming(Input.is_action_pressed(aim_action))


## `token` as the live InputMap holds it under the flips in use now. The same
## function turns a live token back into the binding, since each flip is a
## trade of two places. Keys, the mouse and combos come back as they went in.
static func flip_token(token: String) -> String:
	var parts := token.split(":")
	if parts.size() != 3 or not parts[2].is_valid_int():
		return token
	var code := parts[2].to_int()
	var kind := parts[0]
	if kind == "joy":
		if _bumpers:
			code = _trade(code, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER)
		if _sticks == Sticks.ALWAYS:
			code = _trade(code, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK)
	elif kind == "axis+" or kind == "axis-":
		if _triggers:
			code = _trade(code, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT)
		if sticks_swapped():
			code = _trade(code, JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X)
			code = _trade(code, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y)
	else:
		return token
	return "%s:%s:%d" % [kind, parts[1], code]


## Whether any flip is on now.
static func flipping() -> bool:
	return sticks_swapped() or _triggers or _bumpers


## The choices as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	return {KEY + "sticks": _sticks, KEY + "triggers": _triggers, KEY + "bumpers": _bumpers}


## Applies the choices in `values` (the "settings" of KeybindStore.load()). A
## value of the wrong type is left out.
static func read_settings(values: Dictionary) -> void:
	var sticks = values.get(KEY + "sticks")
	var triggers = values.get(KEY + "triggers")
	var bumpers = values.get(KEY + "bumpers")
	_change(func() -> void:
		if typeof(sticks) == TYPE_INT and sticks in Sticks.values():
			_sticks = sticks as Sticks
		if typeof(triggers) == TYPE_BOOL:
			_triggers = triggers
		if typeof(bumpers) == TYPE_BOOL:
			_bumpers = bumpers)


static func _trade(code: int, a: int, b: int) -> int:
	if code == a:
		return b
	if code == b:
		return a
	return code


## Reads the bindings under the flips in use, makes the change, then puts the
## same bindings back under the new flips (only once the actions are in the
## InputMap: before that, install() flips as it adds). Only actions whose events move
## are rebuilt: Godot lets go of those, and every other held action stays held.
static func _change(change: Callable) -> void:
	var was := [sticks_swapped(), _sticks, _triggers, _bumpers]
	var installed := not KeybindActions.actions.is_empty()
	for row in KeybindActions.actions:
		installed = installed and InputMap.has_action(String(row["name"]))
	var before := KeybindStore.from_input_map() if installed else {}
	var live := {}
	for name: String in before:
		live[name] = (before[name] as Array).map(func(t: String) -> String: return flip_token(t))
	change.call()
	if sticks_swapped() != was[0]:
		var look := KeybindAxes.look_stick
		KeybindAxes.look_stick = KeybindAxes.Stick.LEFT if look == KeybindAxes.Stick.RIGHT else KeybindAxes.Stick.RIGHT
	if not installed or [sticks_swapped(), _sticks, _triggers, _bumpers] == was:
		return  # nothing in the map yet (install() flips as it adds), or nothing moved
	# Only the actions whose live events move are rebuilt. Godot lets go of an
	# action when its events are erased, so an action held through the change
	# (aim under "While aiming", a key held to walk) stays held.
	for row in KeybindActions.actions:
		var name: String = row["name"]
		if not before.has(name) or not KeybindActions.context_enabled(row["context"]) \
				or not KeybindActions.binds_now(row):
			continue
		var now: Array = (before[name] as Array).map(func(t: String) -> String: return flip_token(t))
		if now == live[name]:
			continue
		KeybindActions.clear_events(name)
		for token in before[name]:
			KeybindActions.add_to_input_map(name, token)
	KeybindAxes.apply_triggers()
	KeybindPrompt.refresh_all()
