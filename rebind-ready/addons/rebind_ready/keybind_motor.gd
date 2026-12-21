class_name KeybindMotor
extends RefCounted
## Motor assist presets: one choice, Off, Some or Full, that sets a group of
## settings at once for a player who finds fast presses, held buttons or fine
## stick work hard. Each level is a list of settings in the keys of the save
## file ("assist/mash", "axes/deadzone_left", "toggle/crouch", "gyro/enabled"),
## and applying it hands that list to the read_settings() of the class that owns
## each key, so a preset can set nothing a player could not set by hand.
##
## You, the developer, decide what each level holds: change `levels` before the
## menu opens. The shipped levels change mash mode, the repeat filter, the stick
## dead zones, the trigger actuation point, hold or toggle, fast menu holds,
## long presses and double taps (KeybindPress) and the time the Controls screen
## waits for a key. Off puts each of those back to its default,
## so a level that sets a key Off does not is a mistake (see unreset_keys()).
##
## The Settings menu's Accessibility tab shows the choice as "Motor assists". In
## your own menu:
##     KeybindStore.write_settings(KeybindMotor.apply(KeybindMotor.Level.SOME))
## At startup, after KeybindStore.load():
##     KeybindMotor.read_settings(loaded["settings"])
## (each class reads its own settings as it already does; this reads the level).

enum Level { OFF, SOME, FULL }

## The words of each level, by Level, for a picker.
const NAMES := ["Off", "Some", "Full"]  # i18n

## The key of the level in the settings of the save file.
const KEY := "assist/motor"

## The entries of a level that are not a key of the save file: "toggle_all"
## (true: every held action that offers it becomes toggle, so a button is
## pressed once in place of held down; false: back to each action's default), "listen_seconds" (how long the Controls screen waits for a
## key, 0 for ever; Off leaves the screen's own capture_seconds) and "preset"
## (a name from KeybindActions.preset_names(), applied as a new profile by the
## Controls screen given to apply()).
const SPECIAL: Array[String] = ["toggle_all", "listen_seconds", "preset"]

## What each level sets, by Level. Change it before the player picks.
static var levels: Dictionary = shipped_levels()

static var _level: Level = Level.OFF


## The levels the addon ships. Some: hold for mash events, a 150 ms repeat
## filter, toggle for every held action that offers it, a wider dead zone, a trigger
## that fires at 35%, fast menu holds and 10 seconds to press a key. Full: mash
## events that go by themselves, a 300 ms filter, a still wider dead zone, a
## trigger at 20%, fast menu holds, a plain press in place of a long press or a
## double tap, and a capture that waits for ever. Off: the defaults of every one of those.
static func shipped_levels() -> Dictionary:
	return {
		Level.OFF: {
			"assist/mash": KeybindAssist.Mash.TAP,
			"assist/repeat_ms": 0,
			"axes/deadzone_left": KeybindAxes.DEFAULT_DEADZONE,
			"axes/deadzone_right": KeybindAxes.DEFAULT_DEADZONE,
			"axes/trigger_point_left": KeybindAxes.DEFAULT_TRIGGER_POINT,
			"axes/trigger_point_right": KeybindAxes.DEFAULT_TRIGGER_POINT,
			"press/fast_menu": false,
			"press/timed": true,
			"toggle_all": false,
		},
		Level.SOME: {
			"assist/mash": KeybindAssist.Mash.HOLD,
			"assist/repeat_ms": 150,
			"axes/deadzone_left": 0.25,
			"axes/deadzone_right": 0.25,
			"axes/trigger_point_left": 0.35,
			"axes/trigger_point_right": 0.35,
			"press/fast_menu": true,
			"press/timed": true,
			"toggle_all": true,
			"listen_seconds": 10,
		},
		Level.FULL: {
			"assist/mash": KeybindAssist.Mash.AUTO,
			"assist/repeat_ms": 300,
			"axes/deadzone_left": 0.3,
			"axes/deadzone_right": 0.3,
			"axes/trigger_point_left": 0.2,
			"axes/trigger_point_right": 0.2,
			"press/fast_menu": true,
			"press/timed": false,
			"toggle_all": true,
			"listen_seconds": 0,
		},
	}


## Back to Off and the shipped levels. Leaves the settings themselves alone.
static func reset() -> void:
	_level = Level.OFF
	levels = shipped_levels()


## The level the player picked last; Off until one is picked or read.
static func level() -> Level:
	return _level


## Applies `value`: every setting of its list goes to the class that owns it,
## through that class's read_settings(), so a value out of range is held in
## range and one of the wrong type is left out. With `controls` (a
## KeybindControls), a "preset" becomes a new profile and its rows are redrawn.
## Every Controls screen waits listen_seconds() for a key from then on. A value that is not a Level
## changes nothing. Returns every motor setting as it stands now, to save:
##     KeybindStore.write_settings(KeybindMotor.apply(level), path)
static func apply(value: int, controls: Node = null) -> Dictionary:
	if not value in Level.values():
		return saved_settings()
	_level = value as Level
	var list: Dictionary = levels.get(value, {})
	KeybindAxes.read_settings(list)
	KeybindAssist.read_settings(list)
	KeybindPress.read_settings(list)
	KeybindGyro.read_settings(list)
	KeybindActions.read_toggles(list)
	if list.has("toggle_all") and typeof(list["toggle_all"]) == TYPE_BOOL:
		for name in held_toggles():
			var on: bool = list["toggle_all"] or bool(KeybindActions.row_of(name).get("toggle", false))
			KeybindActions.set_toggle(name, on)
	if controls != null and controls is KeybindControls:
		var screen := controls as KeybindControls
		if list.get("preset") is String and KeybindActions.preset_names().has(list["preset"]):
			screen.profile_from_preset(list["preset"])
		screen.refresh_view()
	return saved_settings()


## How long the Controls screen should wait for a key: the level's
## "listen_seconds", or `fallback` (the screen's own capture_seconds) when the
## level is Off or its list has none.
static func listen_seconds(fallback: int) -> int:
	var list: Dictionary = levels.get(_level, {})
	if _level == Level.OFF or not list.has("listen_seconds"):
		return fallback
	return maxi(int(list["listen_seconds"]), 0)


## The level whose every setting matches the settings in use now, or -1 when a
## setting was changed by hand since (the player made their own mix).
static func current() -> int:
	if matches(_level):
		return _level
	for value: int in Level.values():
		if matches(value):
			return value
	return -1


## Whether every setting of level `value` holds now. "listen_seconds" and
## "preset" are not compared: the screen and the profile are the player's.
static func matches(value: int) -> bool:
	if not levels.has(value):
		return false
	var list: Dictionary = levels[value]
	var now := saved_settings()
	for key: Variant in list:
		if key == "toggle_all":
			for name in held_toggles():
				var want: bool = list[key] or bool(KeybindActions.row_of(name).get("toggle", false))
				if KeybindActions.is_toggle(name) != want:
					return false
			continue
		if key in SPECIAL or not now.has(key):
			continue
		var have: Variant = now[key]
		var want: Variant = list[key]
		if typeof(have) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
			if not is_equal_approx(float(have), float(want)):
				return false
		elif have != want:
			return false
	return true


## The keys a level other than Off sets that Off does not set back. Off must
## undo every other level, so this is [] for a sound set of levels; the shipped
## ones are. "listen_seconds" and "preset" do not count.
static func unreset_keys() -> Array[String]:
	var off: Dictionary = levels.get(Level.OFF, {})
	var out: Array[String] = []
	for value: int in levels:
		if value == Level.OFF:
			continue
		for key: Variant in levels[value]:
			if key in ["listen_seconds", "preset"] or off.has(key) or out.has(String(key)):
				continue
			out.append(String(key))
	out.sort()
	return out


## The keys of the save file a level holds that no class reads, such as a typo
## ("assist/mashh"). Each would be left out by apply(). [] for a sound level.
static func unknown_keys(value: int) -> Array[String]:
	var known := saved_settings()
	var out: Array[String] = []
	for key: Variant in levels.get(value, {}):
		if key is String and (key in SPECIAL or known.has(key)):
			continue
		out.append(str(key))
	return out


## The actions "toggle_all" reaches: those of kind HELD that offer hold or
## toggle, in table order. A pressed action (jump, pause) is left alone.
static func held_toggles() -> Array[String]:
	var out: Array[String] = []
	for name in KeybindActions.toggle_actions():
		if KeybindActions.row_of(name).get("kind") == KeybindActions.HELD:
			out.append(name)
	return out


## Every setting a level can touch, as it stands now, with the level itself:
## the settings of KeybindAxes, KeybindAssist, KeybindPress, KeybindGyro and the hold or
## toggle choices. Write it with KeybindStore.write_settings().
static func saved_settings() -> Dictionary:
	var out := KeybindAxes.settings()
	out.merge(KeybindAssist.settings())
	out.merge(KeybindPress.settings())
	out.merge(KeybindGyro.settings())
	out.merge(KeybindActions.toggle_settings())
	out[KEY] = int(_level)
	return out


## The level alone, for the save file.
static func settings() -> Dictionary:
	return {KEY: int(_level)}


## Takes the level from the settings of a loaded file. It applies nothing: each
## setting was saved for itself and its class reads it back.
static func read_settings(values: Dictionary) -> void:
	var v: Variant = values.get(KEY)
	if typeof(v) == TYPE_INT and v in Level.values():
		_level = v as Level
