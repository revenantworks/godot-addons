@tool
class_name KeybindKenney
extends RefCounted
## Kenney's Input Prompts pictures (CC0, www.kenney.nl) as an optional prompt
## style. Drawn prompts stay the default; call use() once at start to show
## Kenney's keyboard, mouse, Xbox, PlayStation, Switch and Steam Deck pictures
## instead, and stop() to go back. It works through KeybindPrompt.textures, so
## the Controls screen, every KeybindPrompt and every KeybindRichText follow.
##
## [codeblock]
## func _ready() -> void:
##     KeybindKenney.use()
## [/codeblock]
##
## A picture you set yourself (plain or for one pad family) always wins: use()
## never replaces one. A generic pad and a key with modifiers (Ctrl+S) stay
## drawn, because no single picture shows them. Not using it? Delete the
## prompts/kenney folder; use() then adds nothing and the drawn prompts stay.

## Where the pictures and Kenney's License.txt live.
const FOLDER := "res://addons/rebind_ready/prompts/kenney"

static var _table: Dictionary = {}


## Puts Kenney's pictures in KeybindPrompt.textures and redraws every prompt.
## Skips a token you already gave a picture (plain or for that family) and any
## picture file that is not in the project. Returns how many it put in.
static func use() -> int:
	var added := 0
	var own := KeybindPrompt.textures
	for key: String in table():
		if own.has(key) or own.has(key.get_slice("@", 0)):
			continue
		var path: String = FOLDER + "/" + table()[key] + ".png"
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex == null:
			continue
		own[key] = tex
		added += 1
	if added > 0:
		KeybindPrompt.refresh_all()
	return added


## Takes Kenney's pictures out again (yours stay) and redraws every prompt.
static func stop() -> void:
	var own := KeybindPrompt.textures
	var gone := false
	for key in own.keys():
		if _is_ours(own[key]):
			own.erase(key)
			gone = true
	if gone:
		KeybindPrompt.refresh_all()


## True while any of Kenney's pictures is in KeybindPrompt.textures.
static func in_use() -> bool:
	for value in KeybindPrompt.textures.values():
		if _is_ours(value):
			return true
	return false


## Token key -> picture file name (no folder, no ".png"). Keys are those of
## KeybindPrompt.textures: a plain token for the keyboard and mouse, a
## "<token>@<family>" key for a pad button or stick.
static func table() -> Dictionary:
	if _table.is_empty():
		_table = _build()
	return _table


static func _is_ours(value: Variant) -> bool:
	return value is Texture2D and (value as Texture2D).resource_path.begins_with(FOLDER + "/")


static func _build() -> Dictionary:
	var t := {}
	var keys := {}
	var letters := "abcdefghijklmnopqrstuvwxyz"
	for i in letters.length():
		keys[KEY_A + i] = letters[i]
	for i in 10:
		keys[KEY_0 + i] = str(i)
	for i in 12:
		keys[KEY_F1 + i] = "f" + str(i + 1)
	var named := {
		KEY_ESCAPE: "escape", KEY_TAB: "tab", KEY_BACKSPACE: "backspace", KEY_ENTER: "enter",
		KEY_KP_ENTER: "numpad_enter", KEY_INSERT: "insert", KEY_DELETE: "delete", KEY_HOME: "home",
		KEY_END: "end", KEY_PAGEUP: "page_up", KEY_PAGEDOWN: "page_down", KEY_UP: "arrow_up",
		KEY_DOWN: "arrow_down", KEY_LEFT: "arrow_left", KEY_RIGHT: "arrow_right", KEY_SPACE: "space",
		KEY_CAPSLOCK: "capslock", KEY_NUMLOCK: "numlock", KEY_SCROLLLOCK: "scroll_lock",
		KEY_PAUSE: "pause", KEY_PRINT: "printscreen", KEY_MINUS: "minus", KEY_EQUAL: "equals",
		KEY_BRACKETLEFT: "bracket_open", KEY_BRACKETRIGHT: "bracket_close",
		KEY_BACKSLASH: "slash_back", KEY_SLASH: "slash_forward", KEY_SEMICOLON: "semicolon",
		KEY_APOSTROPHE: "apostrophe", KEY_COMMA: "comma", KEY_PERIOD: "period",
		KEY_QUOTELEFT: "tilde", KEY_KP_ADD: "numpad_plus", KEY_KP_MULTIPLY: "asterisk",
	}
	keys.merge(named)
	for code in keys:
		for kind in ["key", "keycode"]:
			t[kind + ":-:" + str(code)] = "keyboard_" + keys[code]
	var mods := {KEY_SHIFT: "shift", KEY_CTRL: "ctrl", KEY_ALT: "alt", KEY_META: "win"}
	for code in mods:
		for kind in ["key", "keycode", "mod", "modL", "modR"]:
			t[kind + ":-:" + str(code)] = "keyboard_" + mods[code]
	var mouse := {
		MOUSE_BUTTON_LEFT: "left", MOUSE_BUTTON_RIGHT: "right", MOUSE_BUTTON_MIDDLE: "scroll",
		MOUSE_BUTTON_WHEEL_UP: "scroll_up", MOUSE_BUTTON_WHEEL_DOWN: "scroll_down",
		MOUSE_BUTTON_XBUTTON1: "side_back", MOUSE_BUTTON_XBUTTON2: "side_forward",
	}
	for b in mouse:
		t["mouse:-:" + str(b)] = "mouse_" + mouse[b]
	_pad(t, "xbox", "xbox", {
		0: "button_color_a", 1: "button_color_b", 2: "button_color_x", 3: "button_color_y",
		4: "button_view", 5: "guide", 6: "button_menu", 7: "stick_l_press", 8: "stick_r_press",
		9: "lb", 10: "rb", 15: "button_share", 16: "elite_paddle_top_right",
		17: "elite_paddle_top_left", 18: "elite_paddle_bottom_right", 19: "elite_paddle_bottom_left",
	}, "lt", "rt")
	_pad(t, "playstation", "playstation", {
		0: "button_color_cross", 1: "button_color_circle", 2: "button_color_square",
		3: "button_color_triangle", 7: "button_l3", 8: "button_r3", 9: "trigger_l1", 10: "trigger_r1",
	}, "trigger_l2", "trigger_r2")
	var ps5 := {4: "button_create", 6: "button_options", 15: "button_mute", 20: "touchpad_press"}
	for b in ps5:
		t["joy:-:" + str(b) + "@playstation"] = "playstation5_" + ps5[b]
	_pad(t, "switch", "switch", {
		0: "button_b", 1: "button_a", 2: "button_y", 3: "button_x", 4: "button_minus",
		5: "button_home", 6: "button_plus", 7: "stick_l_press", 8: "stick_r_press",
		9: "button_l", 10: "button_r",
	}, "button_zl", "button_zr")
	_pad(t, "steam_deck", "steamdeck", {
		0: "button_a", 1: "button_b", 2: "button_x", 3: "button_y", 4: "button_view",
		5: "button_guide", 6: "button_options", 7: "stick_l_press", 8: "stick_r_press",
		9: "button_l1", 10: "button_r1", 16: "button_r4", 17: "button_l4", 18: "button_r5",
		19: "button_l5",
	}, "button_l2", "button_r2")
	return t


## One pad family: its buttons, the d-pad, both sticks and both triggers.
static func _pad(t: Dictionary, family: String, prefix: String, buttons: Dictionary,
		left_trigger: String, right_trigger: String) -> void:
	var at := "@" + family
	var dpad := {
		JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down",
		JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
	}
	for b in dpad:
		buttons[b] = "dpad_" + dpad[b]
	for b in buttons:
		t["joy:-:" + str(b) + at] = prefix + "_" + buttons[b]
	var sticks := {
		JOY_AXIS_LEFT_X: ["l", "right", "left"], JOY_AXIS_LEFT_Y: ["l", "down", "up"],
		JOY_AXIS_RIGHT_X: ["r", "right", "left"], JOY_AXIS_RIGHT_Y: ["r", "down", "up"],
	}
	for axis in sticks:
		var s: Array = sticks[axis]
		t["axis+:-:" + str(axis) + at] = prefix + "_stick_" + s[0] + "_" + s[1]
		t["axis-:-:" + str(axis) + at] = prefix + "_stick_" + s[0] + "_" + s[2]
	t["axis+:-:" + str(JOY_AXIS_TRIGGER_LEFT) + at] = prefix + "_" + left_trigger
	t["axis+:-:" + str(JOY_AXIS_TRIGGER_RIGHT) + at] = prefix + "_" + right_trigger
