class_name KeybindAssist
extends RefCounted
## Motor assists a player sets once and every event of your game follows: how
## a mash event takes input (tap, hold, or by itself). Rebind Ready keeps the
## player's choices in the settings of the save file, under "assist/", and the
## Settings menu's Accessibility tab shows them; your game asks the helpers here.
##
## At startup, after KeybindStore.load():
##     KeybindAssist.read_settings(loaded["settings"])
## In a mash event (a door to force, a grab to break):
##     progress += KeybindAssist.mash_progress(&"interact", delta)
##     if progress >= presses_needed: open_the_door()

## How a mash event takes input. TAP counts each new press, as the game asks.
## HOLD counts a held button as mash_rate presses a second. AUTO counts
## mash_rate presses a second with no input at all.
enum Mash { TAP, HOLD, AUTO }

## The prefix of every key this class writes to the settings of the save file.
const KEY := "assist/"
## The presses a second HOLD and AUTO count, unless you change mash_rate.
const MASH_RATE := 6.0

## The presses a second HOLD and AUTO count. Set it near the pace your mash
## events expect, so the assist neither drags nor rushes them.
static var mash_rate: float = MASH_RATE

## The longest repeat window, in milliseconds.
const REPEAT_MAX := 1000

## Takes each buzz rumble() sends (device, weak, strong, seconds). Unset, it is
## Input.start_joy_vibration; tests set it to catch them.
static var vibrate_probe: Callable

static var _rumble := {}  # player -> strength, 0 to 1; a player not here is at 1

static var _mash: Mash = Mash.TAP
static var _was_down := {}  # action -> whether it was held when mash_progress last asked
static var _repeat_ms := 0
static var _last_press := {}  # input -> Time.get_ticks_msec() of its last press let through
static var _dropped := {}  # inputs whose press was dropped, so their release is dropped too
static var _last_event := 0  # the instance id of the event filtered() last answered
static var _last_verdict := false


## Back to the defaults: Tap, and the repeat filter off.
static func reset() -> void:
	_mash = Mash.TAP
	_was_down.clear()
	_repeat_ms = 0
	_last_press.clear()
	_dropped.clear()
	_last_event = 0
	_rumble.clear()


## A player's rumble strength, 0 (off) to 1 (full, the default). Player 0 is
## the one player of a game without KeybindPlayers.
static func rumble_strength(player: int = 0) -> float:
	return float(_rumble.get(player, 1.0))


## Sets a player's rumble strength, held between 0 and 1.
static func set_rumble_strength(value: float, player: int = 0) -> void:
	if player >= 0 and player <= KeybindPlayers.MAX_PLAYERS:
		_rumble[player] = clampf(value, 0.0, 1.0)


## Buzzes pad `device` at the strength its player chose (the pad of no player
## follows player 0): Input.start_joy_vibration with `weak` and `strong` scaled,
## for `seconds` (0: until stopped). At strength 0 it sends nothing. Call it in
## place of Input.start_joy_vibration.
static func rumble(device: int, weak: float, strong: float, seconds: float = 0.0) -> void:
	var player := KeybindPlayers.player_of(device)
	var strength := rumble_strength(player if player >= 0 else 0)
	if strength <= 0.0:
		return
	var w := clampf(weak, 0.0, 1.0) * strength
	var s := clampf(strong, 0.0, 1.0) * strength
	if vibrate_probe.is_valid():
		vibrate_probe.call(device, w, s, seconds)
	else:
		Input.start_joy_vibration(device, w, s, seconds)


## The repeat filter's window in milliseconds; 0 is off (the default).
static func repeat_window() -> int:
	return _repeat_ms


## Sets the repeat window, held between 0 (off) and REPEAT_MAX.
static func set_repeat_window(msec: int) -> void:
	_repeat_ms = clampi(msec, 0, REPEAT_MAX)


## Whether `event` is a shake to drop: a press of the same key, mouse button or
## pad button (on the same device) within repeat_window() of its last press that
## went through, or the release of such a press. Echoes of a held key, the
## mouse wheel and sticks always go through. Asked twice about one event, it
## answers the same. `now_msec` is for tests; it defaults to the clock.
static func filtered(event: InputEvent, now_msec: int = -1) -> bool:
	if _repeat_ms <= 0 or event == null or event.is_echo():
		return false
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return false
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in \
			[MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return false
	if event.get_instance_id() == _last_event:
		return _last_verdict
	var input := _input_of(event)
	var now := now_msec if now_msec >= 0 else Time.get_ticks_msec()
	var drop := false
	if event.is_pressed():
		var last: int = _last_press.get(input, -REPEAT_MAX - 1)
		drop = now - last < _repeat_ms and now >= last
		if drop:
			_dropped[input] = true
		else:
			_last_press[input] = now
			_dropped.erase(input)
	else:
		drop = _dropped.has(input)
		_dropped.erase(input)
	_last_event = event.get_instance_id()
	_last_verdict = drop
	return drop


## Like event.is_action_pressed(action), with the repeat filter: false for a
## shake. Use it in _input or _unhandled_input in place of is_action_pressed.
static func pressed(event: InputEvent, action: StringName) -> bool:
	var drop := filtered(event)
	return not drop and event.is_action_pressed(action)


# One name per physical input: the key's place, the button and its device.
static func _input_of(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		return "key:%d" % (key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return "joy:%d:%d" % [event.device, (event as InputEventJoypadButton).button_index]


static func mash() -> Mash:
	return _mash


## Sets the mash mode; a value that is not a Mash is left out.
static func set_mash(mode: int) -> void:
	if mode in Mash.values():
		_mash = mode as Mash


## The presses a mash event of `action` gains this frame: 1 for a new press in
## Tap mode, mash_rate * delta while it is held in Hold mode, and mash_rate *
## delta in Auto mode. Ask it once a frame while the event lasts.
static func mash_progress(action: StringName, delta: float) -> float:
	var down := InputMap.has_action(action) and Input.is_action_pressed(action)
	var was: bool = _was_down.get(action, false)
	_was_down[action] = down
	match _mash:
		Mash.HOLD:
			return mash_rate * delta if down else 0.0
		Mash.AUTO:
			return mash_rate * delta
	return 1.0 if down and not was else 0.0


## The choices as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	var out := {KEY + "mash": int(_mash), KEY + "repeat_ms": _repeat_ms}
	for p in KeybindPlayers.MAX_PLAYERS + 1:
		out[KEY + "rumble_%d" % p] = rumble_strength(p)
	return out


## Applies the choices in `values` (the "settings" of KeybindStore.load()). A
## value of the wrong type is left out; a number out of range is held in it.
static func read_settings(values: Dictionary) -> void:
	var m = values.get(KEY + "mash")
	if typeof(m) == TYPE_INT:
		set_mash(m)
	var r = values.get(KEY + "repeat_ms")
	if typeof(r) in [TYPE_INT, TYPE_FLOAT]:
		set_repeat_window(int(r))
	for p in KeybindPlayers.MAX_PLAYERS + 1:
		var strength = values.get(KEY + "rumble_%d" % p)
		if typeof(strength) in [TYPE_INT, TYPE_FLOAT]:
			set_rumble_strength(float(strength), p)
