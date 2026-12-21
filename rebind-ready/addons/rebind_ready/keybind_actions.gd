class_name KeybindActions
extends RefCounted
## The table of rebindable actions, the installer that puts it in the live
## InputMap, and the token codec that the table and the bindings file share.
##
## A binding is stored as a token string, "<kind>:<mods>:<code>":
##   kind  "key" (a physical key, the same place on every layout),
##         "keycode" (a layout key), "mouse" (a mouse button or wheel),
##         "joy" (a gamepad button), "axis+" / "axis-" (a gamepad stick
##         or trigger pushed toward its positive or negative end), or "modL",
##         "modR" and "mod" (Ctrl, Shift, Alt or Meta alone: the left one, the
##         right one, either one).
##   mods  "-" for none, else the letters C (Ctrl), S (Shift), A (Alt),
##         M (Meta), in that order. "SC" is not a token: one chord, one
##         spelling. Gamepad and modifier-alone tokens always have "-".
##   code  Godot's Key, MouseButton, JoyButton or JoyAxis enum value.
## So "key:-:87" is W, "key:CS:83" is Ctrl+Shift+S, "mouse:-:4" is the
## wheel going up, "joy:-:0" is the bottom face button (A, Cross) and
## "axis-:-:1" is the left stick pushed up and "modL:-:4194325" is the left
## Shift key. A trigger's negative end is never a binding (a trigger rests at
## 0 and only goes up). Gamepad tokens match every connected pad.
##
## The table is `actions`: one Dictionary per action, with
##   "name"      the InputMap action name (required, unique),
##   "defaults"  its default tokens (required, at most MAX_BINDINGS),
##   "label"     the text the Controls screen shows (default: from the name),
##   "group"     a heading for the Controls screen (default: ""),
##   "kind"      HELD or PRESSED, a hint for your own code (default: PRESSED),
##   "dev_only"  true to bind its keys only while `dev_keys` is on,
##   "context"   where the action plays (default: CONTEXT_GAMEPLAY). A key
##               belongs to one action inside a context, but a menu action
##               and a gameplay action may share it. CONTEXT_GLOBAL shares
##               with every context; any other name is a context of your own.
##   "can_toggle" true when the player may switch the action from hold to
##               toggle on the Controls screen (default: true for HELD rows),
##   "toggle"    true to start the action in toggle mode (default: false),
##   "locked"    true to show its keys but never let them change (default: false),
##   "description"  a sentence the Controls screen shows as its tooltip and a
##               screen reader says with its keys (default: none),
##   "slot_kinds" what each slot takes from a capture, by slot: SLOT_ANY,
##               SLOT_KEYS, SLOT_PAD or SLOT_ANALOG (default: any input in
##               every slot). The Controls screen refuses, out loud, an input
##               of another kind and keeps waiting.
##   "required"  true for an action a player must never lose, such as pause or
##               a menu's confirm: the Controls screen will not leave it with no
##               input on the device in use (see required_left_without()).
## It starts as DEFAULT_ACTIONS. Replace it with configure(), or build rows
## from the actions already in your project's Input Map with from_input_map().

const HELD := "held"
const PRESSED := "pressed"

## The contexts the addon names. A row without "context" is in gameplay;
## from_input_map() puts Godot's ui_ actions in menu. Global keys (a
## screenshot, a console) clash with every context.
const CONTEXT_GAMEPLAY := "gameplay"
const CONTEXT_MENU := "menu"
const CONTEXT_GLOBAL := "global"

## The most tokens one action may hold. KeybindStore refuses a new slot past
## it and drops extra tokens from a hand-edited file.
const MAX_BINDINGS := 4

## The names of the six presets the addon ships (see preset()).
const PRESET_DEFAULT := "Default"  # i18n
const PRESET_LEFT_HAND := "Left hand"  # i18n
const PRESET_RIGHT_HAND := "Right hand"  # i18n
const PRESET_LEFT_PAD := "Left-hand pad"  # i18n
const PRESET_RIGHT_PAD := "Right-hand pad"  # i18n
const PRESET_SOUTHPAW := "Southpaw"  # i18n

## How far a stick or trigger must move (0 to 1) before a capture reads it
## as a binding, unless axis_threshold is changed.
const AXIS_THRESHOLD := 0.5

## The button names label() uses for gamepad tokens. Godot numbers pad
## buttons by position (JOY_BUTTON_A is the bottom face button on every pad),
## so only the names change. SWITCH names follow the print on a Nintendo pad,
## where the bottom button reads B. STEAM_DECK follows the print on a Steam Deck
## (A B X Y, L1 R1, L2 R2, back grips L4 L5 R4 R5). GENERIC is for a pad nobody
## knows: it names buttons by where they sit ("Bottom Button"), never by a
## letter that may not be printed on it. Known pads of other makers read as XBOX.
enum PadStyle { XBOX, PLAYSTATION, SWITCH, STEAM_DECK, GENERIC }

const _KINDS: Array[String] = ["key", "keycode", "mouse", "joy", "axis+", "axis-", "mod", "modL", "modR"]

## The sixteen canonical modifier strings, in the fixed order C S A M.
const _VALID_MODS: Array[String] = [
	"-", "C", "S", "A", "M", "CS", "CA", "CM", "SA", "SM", "AM",
	"CSA", "CSM", "CAM", "SAM", "CSAM",
]

## A small generic table, so the addon works out of the box and the demo has
## something to show. The ints are Godot's Key, MouseButton, JoyButton and
## JoyAxis enum values (the tests check them against the KEY_*,
## MOUSE_BUTTON_*, JOY_BUTTON_* and JOY_AXIS_* constants). The pad defaults
## are the left stick to move, A to jump, X to interact, the right trigger to
## attack, B to crouch and Start to pause. zoom_in sits at the MAX_BINDINGS
## cap on purpose.
const DEFAULT_ACTIONS: Array[Dictionary] = [
	{"name": "move_up", "group": "Movement", "label": "Move up", "kind": HELD, "can_toggle": false,
		"defaults": ["key:-:87", "key:-:4194320", "axis-:-:1"]},
	{"name": "move_down", "group": "Movement", "label": "Move down", "kind": HELD, "can_toggle": false,
		"defaults": ["key:-:83", "key:-:4194322", "axis+:-:1"]},
	{"name": "move_left", "group": "Movement", "label": "Move left", "kind": HELD, "can_toggle": false,
		"defaults": ["key:-:65", "key:-:4194319", "axis-:-:0"]},
	{"name": "move_right", "group": "Movement", "label": "Move right", "kind": HELD, "can_toggle": false,
		"defaults": ["key:-:68", "key:-:4194321", "axis+:-:0"]},
	{"name": "jump", "group": "Actions", "label": "Jump", "kind": PRESSED,
		"defaults": ["key:-:32", "joy:-:0"]},
	{"name": "interact", "group": "Actions", "label": "Interact", "kind": PRESSED,
		"defaults": ["key:-:69", "joy:-:2"]},
	{"name": "attack", "group": "Actions", "label": "Attack", "kind": PRESSED,
		"defaults": ["mouse:-:1", "axis+:-:5"]},
	{"name": "crouch", "group": "Actions", "label": "Crouch", "kind": HELD,
		"defaults": ["key:-:67", "joy:-:1"]},
	{"name": "zoom_in", "group": "Camera", "label": "Zoom in", "kind": HELD,
		"defaults": ["mouse:-:4", "key:-:61", "key:S:61", "key:-:4194437"]},
	{"name": "zoom_out", "group": "Camera", "label": "Zoom out", "kind": HELD,
		"defaults": ["mouse:-:5", "key:-:45", "key:-:4194435"]},
	{"name": "quick_save", "group": "Game", "label": "Quick save", "kind": PRESSED,
		"defaults": ["key:-:4194336"]},
	{"name": "quick_load", "group": "Game", "label": "Quick load", "kind": PRESSED,
		"defaults": ["key:-:4194340"]},
	{"name": "pause", "group": "Game", "label": "Pause menu", "kind": PRESSED, "required": true,
		"defaults": ["key:-:4194305", "joy:-:6"]},
	{"name": "fullscreen_toggle", "group": "Game", "label": "Fullscreen", "kind": PRESSED,
		"defaults": ["key:-:4194342", "key:A:4194309", "key:A:4194310"]},
	{"name": "debug_overlay", "group": "Developer", "label": "Debug overlay", "kind": PRESSED,
		"defaults": ["key:-:4194334"], "dev_only": true},
]

## The live table. Change it with configure(), never by hand.
static var actions: Array[Dictionary] = _normalised(DEFAULT_ACTIONS)

## Whether rows marked "dev_only" bind their keys. Starts on in the editor and
## off in an exported game. The actions exist either way, so code that asks
## Input about them never asks for an action the map lacks.
static var dev_keys: bool = OS.has_feature("editor")

## Tokens no action may ever hold: chords your game reads straight off the
## event (a screenshot key, a console key). configure() refuses a default that
## is reserved, and KeybindStore.rebind() refuses to bind one.
static var reserved: Array[String] = []

## When true, install() removes Space from Godot's built-in ui_accept action.
## Turn it on when Space is one of your actions: otherwise a focused button or
## list row takes Space as its own press. Enter stays ui_accept.
static var keep_space_out_of_accept: bool = false

## The names label() gives gamepad tokens. Set it from the player's pad with
## guess_pad_style(), from KeybindDevices.family (which knows Switch pads too),
## or from a setting of your own.
static var pad_style: PadStyle = PadStyle.XBOX

## How far a stick or trigger must move before a capture takes it, 0 to 1. Lower
## it for a player who cannot push a stick far.
static var axis_threshold: float = AXIS_THRESHOLD

## The inputs that cancel a capture on the Controls screen, as tokens. Esc
## always cancels too. The default is the pad's Back (View, Select, Share,
## Minus) button, so a player with only a pad can back out of a capture; an
## input in this list can never be bound from the screen. [] leaves Esc alone.
static var capture_abort: Array = ["joy:-:%d" % JOY_BUTTON_BACK]

## What one slot of an action may take, in a row's "slot_kinds": any input, keys
## and mouse buttons only, gamepad inputs only, or a stick or trigger only.
const SLOT_ANY := "any"
const SLOT_KEYS := "keys"
const SLOT_PAD := "pad"
const SLOT_ANALOG := "analog"
const SLOT_KINDS: Array[String] = [SLOT_ANY, SLOT_KEYS, SLOT_PAD, SLOT_ANALOG]

## The contexts turned off with set_context_enabled(), as a set.
static var _off := {}

## The tokens an action of a context that is off keeps until it comes back on.
static var _parked := {}

## The settings key prefix for an action's hold or toggle choice:
## "toggle/crouch" in the save file's [settings] section.
const TOGGLE_KEY := "toggle/"

## The actions the player set to toggle, as a set. configure() fills it from
## the rows' "toggle".
static var _toggled := {}

## The toggle actions that are on right now, as a set.
static var _latched := {}

## The frame each toggle action last flipped on, so one press flips it once.
static var _flipped := {}

## The most inputs one combo holds.
const MAX_COMBO_PARTS := 4

## Answers whether one plain token is held right now (token -> bool). Unset, the
## keyboard, the mouse and the pads are asked. Tests set it to fake held inputs.
static var held_probe: Callable

## The combos each action holds, name -> Array of combo tokens. A combo lives
## here, not in the InputMap: the InputMap cannot ask for every input at once.
static var _combos := {}

## The actions whose combo was held last time is_active() asked, as a set, so a
## toggle flips once when its combo goes down.
static var _combo_down := {}


## Replaces the table with `rows`, after checking them: every row needs a
## unique, non-empty "name" and an Array of "defaults" that all decode, at
## most MAX_BINDINGS of them, none reserved and none shared with another row.
## Missing "label", "group", "kind", "dev_only", "can_toggle" and "toggle" are
## filled in; "can_toggle" and "toggle" must be bools. On any
## problem it prints one error per problem, leaves the table unchanged and
## returns ERR_INVALID_DATA. It does not touch the InputMap: call install().
static func configure(rows: Array) -> Error:
	var problems := validate(rows)
	for p in problems:
		push_error("KeybindActions: " + p)
	if not problems.is_empty():
		return ERR_INVALID_DATA
	actions = _normalised(rows)
	if lint_in_editor and OS.has_feature("editor"):
		for line in lint(rows):
			push_warning("KeybindActions: " + line)
	_parked.clear()
	_combos.clear()
	_combo_down.clear()
	_reset_toggles()
	return OK


## Whether configure() prints lint()'s findings as warnings while the game runs
## from the editor. An exported game never prints them.
static var lint_in_editor := true


## Advice on `rows` that configure() takes but a player may struggle with, one
## line per action; [] when there is none. Today it names every action whose
## only defaults are chords (Ctrl+S) or combos (two buttons held together): a
## player with one hand, or a tremor, may not be able to press one. A single key
## or button beside the chord settles it.
static func lint(rows: Array = actions) -> Array[String]:
	var out: Array[String] = []
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY or not row.has("defaults"):
			continue
		var defaults: Array = row["defaults"]
		if defaults.is_empty():
			continue
		if defaults.all(func(t: Variant) -> bool: return t is String and _needs_two(t)):
			out.append("%s: every default is a chord or a combo; add a single key or button beside it" % String(row.get("name", "")))
	return out


# Whether `token` needs two inputs held at once: a combo, or a key or mouse
# button with modifier letters.
static func _needs_two(token: String) -> bool:
	return is_combo(token) or (token.get_slice_count(":") == 3 and token.get_slice(":", 1) != "-")


## The problems configure() would refuse `rows` for; [] when they are fine.
static func validate(rows: Array) -> Array[String]:
	var out: Array[String] = []
	var names := {}
	var owners := {}
	for i in rows.size():
		var row = rows[i]
		if typeof(row) != TYPE_DICTIONARY:
			out.append("row %d is not a Dictionary" % i)
			continue
		var name = row.get("name", "")
		if typeof(name) != TYPE_STRING and typeof(name) != TYPE_STRING_NAME:
			out.append("row %d: name is not a String" % i)
			continue
		name = String(name)
		if name == "":
			out.append("row %d has no name" % i)
			continue
		if names.has(name):
			out.append("'%s' appears twice" % name)
		names[name] = true
		var can_flip = row.get("can_toggle", true)
		var flip = row.get("toggle", false)
		if typeof(can_flip) != TYPE_BOOL:
			out.append("'%s': can_toggle is not a bool" % name)
		if typeof(flip) != TYPE_BOOL:
			out.append("'%s': toggle is not a bool" % name)
		elif flip and typeof(can_flip) == TYPE_BOOL and not can_flip:
			out.append("'%s': toggle is true but can_toggle is false" % name)
		if typeof(row.get("required", false)) != TYPE_BOOL:
			out.append("'%s': required is not a bool" % name)
		if typeof(row.get("locked", false)) != TYPE_BOOL:
			out.append("'%s': locked is not a bool" % name)
		if typeof(row.get("description", "")) != TYPE_STRING:
			out.append("'%s': description is not a String" % name)
		var slot_kinds = row.get("slot_kinds", [])
		if typeof(slot_kinds) != TYPE_ARRAY:
			out.append("'%s': slot_kinds is not an Array" % name)
		elif (slot_kinds as Array).size() > MAX_BINDINGS:
			out.append("'%s' has %d slot_kinds, more than MAX_BINDINGS (%d)" % [name, slot_kinds.size(), MAX_BINDINGS])
		else:
			for k in slot_kinds:
				if not (typeof(k) == TYPE_STRING and String(k) in SLOT_KINDS):
					out.append("'%s': slot kind %s is not one of %s" % [name, str(k), str(SLOT_KINDS)])
		var defaults = row.get("defaults", null)
		if typeof(defaults) != TYPE_ARRAY:
			out.append("'%s': defaults is not an Array" % name)
			continue
		var ctx = row.get("context", CONTEXT_GAMEPLAY)
		if (typeof(ctx) != TYPE_STRING and typeof(ctx) != TYPE_STRING_NAME) or String(ctx) == "":
			out.append("'%s': context is not a name" % name)
			ctx = CONTEXT_GAMEPLAY
		ctx = String(ctx)
		if (defaults as Array).size() > MAX_BINDINGS:
			out.append("'%s' has %d defaults, more than MAX_BINDINGS (%d)" % [name, defaults.size(), MAX_BINDINGS])
		for tok in defaults:
			if typeof(tok) != TYPE_STRING or not is_valid(tok):
				out.append("'%s': %s is not a valid token" % [name, str(tok)])
				continue
			if holds(reserved, tok):
				out.append("'%s': %s is reserved" % [name, tok])
			var taken := ""
			for other in owners:
				if not same_key(other, tok):
					continue
				for held in owners[other]:
					if contexts_overlap(held[1], ctx):
						taken = held[0]
			if taken != "":
				out.append("%s (%s) is a default of both '%s' and '%s'; a key belongs to one action in a context, so take it from one of them or put them in different contexts" % [
						label(tok), tok, taken, name])
			else:
				(owners.get_or_add(tok, []) as Array).append([name, ctx])
	return out


## Rows for the actions already in the live InputMap (the ones your project
## defines in Project Settings > Input Map), in the order of `names`. Each
## row's defaults are the action's key, mouse and gamepad events, encoded (at
## most MAX_BINDINGS, in the map's order, with a warning for the rest); events that cannot be a binding
## here (a stick event with no direction) are left out, and a name the map
## lacks is skipped with a warning. Ctrl, Shift, Alt or Meta alone goes to the first action
## that has it, with a warning for the others, and never in the place of another
## key: version 1.0.0 left them all out. Pass the result to configure().
##
## `context` puts every row in that context. Left "", a name that starts with
## "ui_" goes to CONTEXT_MENU and the rest to CONTEXT_GAMEPLAY, so a menu key
## and a game key may be the same key with no setup.
static func from_input_map(action_names: Array, group: String = "", context: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var given: Array[String] = []  # the modifiers an earlier row has
	for n in action_names:
		var name := String(n)
		if not InputMap.has_action(name):
			push_warning("KeybindActions: no action '%s' in the Input Map, so it is left out; add it in Project Settings > Input Map" % name)
			continue
		var found: Array[String] = []
		var others := 0
		for ev in InputMap.action_get_events(name):
			var tok := encode(ev)
			if tok != "" and not holds(found, tok):
				found.append(tok)
				others += 0 if tok.begins_with("mod") else 1
		var tokens: Array[String] = []
		var left_out: Array[String] = []
		var room := maxi(0, MAX_BINDINGS - others)  # for modifiers
		for tok in found:
			if tok.begins_with("mod"):
				if holds(given, tok):
					push_warning("KeybindActions: '%s' does not get %s, because an action before it has it" % [name, label(tok)])
					continue
				if room > 0:
					room -= 1
					given.append(tok)
					tokens.append(tok)
					continue
			elif tokens.size() < MAX_BINDINGS:
				tokens.append(tok)
				continue
			left_out.append(label(tok))
		if not left_out.is_empty():
			push_warning("KeybindActions: '%s' has more than %d bindings; left out: %s" % [
					name, MAX_BINDINGS, ", ".join(left_out)])
		var ctx := context
		if ctx == "":
			ctx = CONTEXT_MENU if name.begins_with("ui_") else CONTEXT_GAMEPLAY
		out.append({"name": name, "group": group, "label": label_from_name(name),
				"kind": PRESSED, "defaults": tokens, "context": ctx})
	return out


## "move_left" -> "Move left".
static func label_from_name(name: String) -> String:
	var words := name.replace("_", " ").replace("-", " ").strip_edges()
	if words == "":
		return name
	return words.substr(0, 1).to_upper() + words.substr(1)


## Creates every action of the table in the live InputMap with its default
## events. Idempotent: an action that already exists has its events erased
## and re-added, so it is safe to call more than once.
static func install() -> void:
	for row in actions:
		var name: String = row["name"]
		clear_events(name)
		if not context_enabled(row["context"]) and not _parked.has(name):
			_parked[name] = (row["defaults"] as Array).duplicate()
		if not binds_now(row):
			continue
		for token in row["defaults"]:
			add_to_input_map(name, token)
	if keep_space_out_of_accept:
		_drop_space_from_accept()


## Adds `token` to the live InputMap action `name`. Some systems count Shift
## itself as held in the event of pressing it and some do not, so Ctrl, Shift,
## Alt and Meta alone go in both ways; otherwise a game that asks for an exact
## match would miss them on one of the two.
static func add_to_input_map(name: String, token: String) -> void:
	if is_combo(token):
		if not combo_parts(token).is_empty() and not holds(_combos.get(name, []), token):
			if not _combos.has(name):
				_combos[name] = []
			(_combos[name] as Array).append(token)
		return
	var event := decode(KeybindLayout.flip_token(token))  # a pad held another way (KeybindLayout)
	if event == null:
		return
	InputMap.action_add_event(name, event)
	if not is_modifier_key(event):
		return
	var counted := event.duplicate() as InputEventKey
	match counted.physical_keycode:
		KEY_CTRL:
			counted.ctrl_pressed = true
		KEY_SHIFT:
			counted.shift_pressed = true
		KEY_ALT:
			counted.alt_pressed = true
		KEY_META:
			counted.meta_pressed = true
	InputMap.action_add_event(name, counted)


## Whether two tokens are the same key or button: equal, or a modifier without
## a side ("mod") and its left or right one. A combo is the same as another
## combo of the same inputs in any order, and as the chord of the same keys
## (Ctrl + S held as a combo is Ctrl+S).
static func same_key(a: String, b: String) -> bool:
	if a == b:
		return true
	if is_combo(a) or is_combo(b):
		var x := _inputs_of(a)
		var y := _inputs_of(b)
		return not x.is_empty() and x.size() == y.size() and _covers(y, x)
	return _same_one(a, b)


static func _same_one(a: String, b: String) -> bool:
	if a == b:
		return true
	if not a.begins_with("mod") or not b.begins_with("mod"):
		return false
	return (a.begins_with("mod:") or b.begins_with("mod:")) and a.get_slice(":", 2) == b.get_slice(":", 2)


# Whether every input of `small` is one of `big`.
static func _covers(big: Array, small: Array) -> bool:
	for want in small:
		if not big.any(func(t: String) -> bool: return _same_one(t, want)):
			return false
	return true


## Whether `token` is a combo: "combo:<part>&<part>", two to MAX_COMBO_PARTS
## keys or buttons held together in any order.
static func is_combo(token: String) -> bool:
	return token.begins_with("combo:")


## The parts of combo `token`, in its order; [] when it is not a valid combo.
## A valid combo has 2 to MAX_COMBO_PARTS different parts, each a plain token
## with no modifier letters ("-"), all of the keyboard and mouse or all of a pad.
static func combo_parts(token: String) -> Array:
	if not is_combo(token):
		return []
	var parts := token.substr(6).split("&")
	if parts.size() < 2 or parts.size() > MAX_COMBO_PARTS:
		return []
	var out := []
	for part in parts:
		if is_combo(part) or part.get_slice_count(":") != 3 or part.get_slice(":", 1) != "-":
			return []
		if decode(part) == null or holds(out, part):
			return []
		if is_pad_token(part) != is_pad_token(parts[0]):
			return []
		out.append(part)
	return out


## Whether `token` can be bound: a token that decodes to one event, or a combo.
static func is_valid(token: String) -> bool:
	return decode(token) != null or not combo_parts(token).is_empty()


## The combos action `name` holds now.
static func combos_of(name: String) -> Array:
	return (_combos.get(name, []) as Array).duplicate()


## Takes every key, button and combo off action `name`, creating it in the
## InputMap if it is missing.
static func clear_events(name: String) -> void:
	if InputMap.has_action(name):
		InputMap.action_erase_events(name)
	else:
		InputMap.add_action(name)
	_combos.erase(name)
	_combo_down.erase(name)


# The single inputs `token` needs held: a combo's parts, a chord's modifiers
# and its key, or the token itself.
static func _inputs_of(token: String) -> Array:
	if is_combo(token):
		return combo_parts(token)
	var kind := token.get_slice(":", 0)
	var mods := token.get_slice(":", 1)
	if mods == "-" or mods == "" or not kind in ["key", "keycode", "mouse"]:
		return [token]
	var out := []
	for pair in [["C", KEY_CTRL], ["S", KEY_SHIFT], ["A", KEY_ALT], ["M", KEY_META]]:
		if mods.contains(pair[0]):
			out.append("mod:-:%d" % pair[1])
	out.append("%s:-:%s" % [kind, token.get_slice(":", 2)])
	return out


## Whether every key or button of `token` is held right now: a combo's parts,
## a chord's modifiers and key. held_probe answers when set.
static func is_held(token: String) -> bool:
	var parts := _inputs_of(token)
	if parts.is_empty():
		return false
	for part: String in parts:
		if not _held_one(part):
			return false
	return true


static func _held_one(token: String) -> bool:
	if held_probe.is_valid():
		return bool(held_probe.call(token))
	var kind := token.get_slice(":", 0)
	var code := token.get_slice(":", 2).to_int()
	match kind:
		"key", "mod", "modL", "modR":
			return Input.is_physical_key_pressed(code)
		"keycode":
			return Input.is_key_pressed(code)
		"mouse":
			return Input.is_mouse_button_pressed(code)
		"joy":
			for device in _pads():
				if Input.is_joy_button_pressed(device, code):
					return true
		"axis+", "axis-":
			for device in _pads():
				var value := Input.get_joy_axis(device, code)
				if (value if kind == "axis+" else -value) >= axis_threshold:
					return true
	return false


static func _pads() -> Array[int]:
	var out: Array[int] = [0]
	for device in Input.get_connected_joypads():
		if not out.has(device):
			out.append(device)
	return out


# Whether another action that shares a context holds a bigger combo, fully
# held now, that has every input of `token`: then `token` stays quiet.
static func _covered(token: String, action: String) -> bool:
	var mine := _inputs_of(token)
	for other in _combos:
		if other == action or not share_context(other, action):
			continue
		for combo: String in _combos[other]:
			var theirs := _inputs_of(combo)
			if theirs.size() > mine.size() and _covers(theirs, mine) and is_held(combo):
				return true
	return false


# Whether a combo of `action` is held and no bigger combo covers it.
static func _combo_held(action: String) -> bool:
	for combo: String in _combos.get(action, []):
		if is_held(combo) and not _covered(combo, action):
			return true
	return false


# Whether every held key of `action`'s InputMap events sits inside a bigger
# held combo of another action, so the action stays quiet.
static func _suppressed(action: String) -> bool:
	if _combos.is_empty() or not InputMap.has_action(action):
		return false
	var held := false
	for ev in InputMap.action_get_events(action):
		var tok := KeybindLayout.flip_token(encode(ev))
		if tok == "" or not is_held(tok):
			continue
		held = true
		if not _covered(tok, action):
			return false
	return held


# Whether `event` presses one of the parts of combo `combo`.
static func _hits_part(event: InputEvent, combo: String) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	var got := encode(event)
	if got == "":
		return false
	for part: String in combo_parts(combo):
		if part.begins_with("key:") and ("keycode" + part.substr(3)) == got:
			return true
		for one: String in _inputs_of(got):
			if _same_one(one, part):
				return true
	return false


## Whether `tokens` holds the key or button of `token` (see same_key).
static func holds(tokens: Array, token: String) -> bool:
	for t in tokens:
		if same_key(t, token):
			return true
	return false


## Whether `event` presses `action` and no action of the table that fits the
## event better. Godot fires S, Ctrl+S and Ctrl+Shift+S all three for
## Ctrl+Shift+S; ask this in _unhandled_input() and only the last one answers.
## W with Shift held still walks while nothing is bound to Shift+W. A combo
## answers for the press that completes it, and the keys inside a held combo
## of another action stay quiet.
static func pressed_only(event: InputEvent, action: StringName) -> bool:
	var mine := String(action)
	for combo: String in _combos.get(mine, []):
		if _hits_part(event, combo) and is_held(combo) and not _covered(combo, mine):
			return true
	if not InputMap.has_action(action) or not event.is_action_pressed(action):
		return false
	if _suppressed(mine):
		return false
	if event.is_action(action, true):
		return true
	for name in names():
		if name != String(action) and not share_context(name, action):
			continue  # another context may use the same key its own way
		if InputMap.has_action(name) and event.is_action(name, true):
			return false
	return true


## Whether `row` binds its keys now: every row whose context is on, but a
## dev_only row only while dev_keys is on.
static func binds_now(row: Dictionary) -> bool:
	if not context_enabled(String(row.get("context", CONTEXT_GAMEPLAY))):
		return false
	return not bool(row.get("dev_only", false)) or dev_keys


## The context of action `name`; CONTEXT_GAMEPLAY for a name the table lacks.
static func context_of(name: String) -> String:
	var row := row_of(name)
	return String(row.get("context", CONTEXT_GAMEPLAY))


## Whether a key in context `a` clashes with one in context `b`: the same
## context, or either one global.
static func contexts_overlap(a: String, b: String) -> bool:
	return a == b or a == CONTEXT_GLOBAL or b == CONTEXT_GLOBAL


## Whether actions `a` and `b` would clash on one key (see contexts_overlap).
static func share_context(a: String, b: String) -> bool:
	return contexts_overlap(context_of(a), context_of(b))


## Every context of the table, in the order its first action appears.
static func contexts() -> Array[String]:
	var out: Array[String] = []
	for row in actions:
		if not out.has(row["context"]):
			out.append(row["context"])
	return out


## The heading the Controls screen shows for a context, untranslated (pass it
## through tr()). A context of your own reads like a label: "vehicle" -> "Vehicle".
static func context_label(ctx: String) -> String:
	match ctx:
		CONTEXT_GAMEPLAY:
			return "Gameplay"  # i18n
		CONTEXT_MENU:
			return "Menu"  # i18n
		CONTEXT_GLOBAL:
			return "Everywhere"  # i18n
	return label_from_name(ctx)


## Whether context `ctx` binds its keys. Every context starts on.
static func context_enabled(ctx: String) -> bool:
	return not _off.has(ctx)


## Turns a whole context on or off: open a menu, turn gameplay off, and the
## menu's keys answer alone. Off, its actions stay in the InputMap with no
## events, and the keys they held are kept (KeybindStore.from_input_map()
## still reads them, so a save never loses them); on, they come back.
static func set_context_enabled(ctx: String, on: bool) -> void:
	if on == context_enabled(ctx):
		return
	if not on:
		for row in actions:
			if row["context"] != ctx:
				continue
			var name: String = row["name"]
			if binds_now(row):
				_parked[name] = tokens_in_map(name)
			elif not _parked.has(name):
				_parked[name] = (row["defaults"] as Array).duplicate()
			clear_events(name)
		_off[ctx] = true
		return
	_off.erase(ctx)
	for row in actions:
		if row["context"] != ctx:
			continue
		var name: String = row["name"]
		var tokens: Array = _parked.get(name, row["defaults"])
		_parked.erase(name)
		clear_events(name)
		if not binds_now(row):
			continue
		for token in tokens:
			add_to_input_map(name, token)


## The tokens the live InputMap holds for `name`, in order, each once (a
## modifier is in the map twice, see add_to_input_map), then its combos.
static func tokens_in_map(name: String) -> Array[String]:
	var tokens: Array[String] = []
	if InputMap.has_action(name):
		for ev in InputMap.action_get_events(name):
			var tok := KeybindLayout.flip_token(encode(ev))  # back to the binding under a flip
			if tok != "" and not (tokens.has(tok) and tok.begins_with("mod")):
				tokens.append(tok)
	for combo: String in _combos.get(name, []):
		tokens.append(combo)
	return tokens


## The keys an action of a context that is off keeps; its defaults when it
## has none kept.
static func parked_tokens(name: String) -> Array:
	return (_parked.get(name, defaults_for(name)) as Array).duplicate()


## Keeps `tokens` for action `name` until its context comes back on.
static func park(name: String, tokens: Array) -> void:
	_parked[name] = tokens.duplicate()


## Turns the dev_only rows' keys on or off, back to their defaults.
static func set_dev_keys(on: bool) -> void:
	dev_keys = on
	for row in actions:
		if not bool(row.get("dev_only", false)):
			continue
		clear_events(row["name"])
		if on and binds_now(row):
			for token in row["defaults"]:
				add_to_input_map(row["name"], token)


## Whether the player may switch `action` between hold and toggle: the row's
## "can_toggle". False for a name the table lacks.
static func can_toggle(action: String) -> bool:
	return bool(row_of(action).get("can_toggle", false))


## Whether `action` is in toggle mode (press once to start, again to stop).
static func is_toggle(action: String) -> bool:
	return _toggled.has(action)


## Sets `action` to toggle (true) or hold (false). An action that cannot
## toggle stays a hold. A change lets go of the action if it was on.
static func set_toggle(action: String, on: bool) -> void:
	if on and not can_toggle(action):
		return
	if on:
		_toggled[action] = true
	else:
		_toggled.erase(action)
	_latched.erase(action)
	_flipped.erase(action)


## The actions that offer hold or toggle, in table order.
static func toggle_actions() -> Array[String]:
	var out: Array[String] = []
	for row in actions:
		if row.get("can_toggle", false):
			out.append(row["name"])
	return out


## Whether the game should treat `action` as on this frame. In hold mode that
## is while its key is down. In toggle mode one press turns it on and the next
## press turns it off. Call it every frame you read the action (from _process
## or _physics_process), so it sees each press. An action in a context that is
## off is never active, and comes back off. A combo is on while every one of
## its inputs is held, in any order; while it is held, the single keys and
## smaller combos inside it stay quiet for the other actions of its context.
static func is_active(action: String) -> bool:
	if not InputMap.has_action(action):
		return false
	if not context_enabled(context_of(action)):
		_latched.erase(action)
		_combo_down.erase(action)
		return false
	var combo_on := _combo_held(action)
	var rose := combo_on and not _combo_down.has(action)
	if combo_on:
		_combo_down[action] = true
	else:
		_combo_down.erase(action)
	if not _toggled.has(action):
		return combo_on or (Input.is_action_pressed(action) and not _suppressed(action))
	if rose or (Input.is_action_just_pressed(action) and not _suppressed(action)):
		var frame := _frame()
		if _flipped.get(action, -1) != frame:
			_flipped[action] = frame
			if _latched.has(action):
				_latched.erase(action)
			else:
				_latched[action] = true
	return _latched.has(action)


## Turns off every toggle action that is on, or only `action`. Call it when a
## round ends, the player dies or a cutscene starts.
static func release_toggles(action: String = "") -> void:
	if action == "":
		_latched.clear()
	else:
		_latched.erase(action)


## The hold or toggle choice of every action that offers it, as settings
## ("toggle/crouch": true). Save it with KeybindStore.write_settings() or
## KeybindStore.save().
static func toggle_settings() -> Dictionary:
	var out := {}
	for name in toggle_actions():
		out[TOGGLE_KEY + name] = _toggled.has(name)
	return out


## Applies the choices in `settings` (the "settings" of KeybindStore.load()).
## Only bools for actions that offer the choice count; the rest is left alone.
static func read_toggles(settings: Dictionary) -> void:
	for name in toggle_actions():
		var value = settings.get(TOGGLE_KEY + name)
		if typeof(value) == TYPE_BOOL:
			set_toggle(name, value)


static func _reset_toggles() -> void:
	_toggled.clear()
	_latched.clear()
	_flipped.clear()
	_combo_down.clear()
	for row in actions:
		if row["toggle"]:
			_toggled[row["name"]] = true


## A number for the frame the caller runs in: physics ticks and process
## frames count apart, so a press read in _physics_process flips once too.
static func _frame() -> int:
	if Engine.is_in_physics_frame():
		return Engine.get_physics_frames() * 2 + 1
	return Engine.get_process_frames() * 2


static func _drop_space_from_accept() -> void:
	if not InputMap.has_action("ui_accept"):
		return
	for ev in InputMap.action_get_events("ui_accept"):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			if k.keycode == KEY_SPACE or k.physical_keycode == KEY_SPACE:
				InputMap.action_erase_event("ui_accept", ev)


## The table row for `name`, or {} when there is none.
## Whether action `name` is locked: its keys are its defaults, shown on the
## Controls screen and never changed by a rebind, a file, a share code or a preset.
static func is_locked(name: String) -> bool:
	return bool(row_of(name).get("locked", false))


static func row_of(name: String) -> Dictionary:
	for row in actions:
		if row["name"] == name:
			return row
	return {}


## A copy of one action's default tokens, or [] if the name is not in the table.
static func defaults_for(name: String) -> Array:
	var row := row_of(name)
	return (row["defaults"] as Array).duplicate() if not row.is_empty() else []


## Every action name, in table order.
static func names() -> Array[String]:
	var out: Array[String] = []
	for row in actions:
		out.append(row["name"])
	return out


## The names of the presets: the six the addon ships, then your game's own
## (see `presets`), in the order you added them.
static func preset_names() -> Array[String]:
	var out: Array[String] = [PRESET_DEFAULT, PRESET_LEFT_HAND, PRESET_RIGHT_HAND,
		PRESET_LEFT_PAD, PRESET_RIGHT_PAD, PRESET_SOUTHPAW]
	for name in presets:
		if not out.has(String(name)):
			out.append(String(name))
	return out


## The bindings of one preset, every action of the table, or {} when there is
## no preset of that name. "Default" is every action's defaults. "Left hand"
## and "Right hand" keep the gamepad and move every key to one side of the
## keyboard: WASD and the arrows trade places, keys on the far side and mouse
## buttons give way to spare keys on the near side. A game's own preset (see
## `presets`) is its keys over the defaults. "Left-hand pad" and "Right-hand
## pad" keep the keyboard and move every pad binding to one half of the pad;
## "Southpaw" trades the two sticks and their clicks. A reserved key is never taken:
## each one left out adds a sentence for the player to `warnings`.
static func preset(name: String, warnings: Array = []) -> Dictionary:
	return _keep_locked(_preset(name, warnings))


# A locked row keeps its defaults, and no other row of its context keeps one of them.
static func _keep_locked(keys: Dictionary) -> Dictionary:
	for row in actions:
		if not bool(row.get("locked", false)) or not keys.has(row["name"]):
			continue
		keys[row["name"]] = (row["defaults"] as Array).duplicate()
		for other in keys:
			if other == row["name"] or not share_context(other, row["name"]):
				continue
			keys[other] = (keys[other] as Array).filter(func(t: String) -> bool: return not holds(row["defaults"], t))
	return keys


static func _preset(name: String, warnings: Array = []) -> Dictionary:
	var base := {}
	for row in actions:
		base[row["name"]] = (row["defaults"] as Array).duplicate()
	if presets.has(name):
		var own: Dictionary = presets[name]
		for action in own:
			if base.has(action) and own[action] is Array:
				base[action] = (own[action] as Array).filter(func(t: Variant) -> bool:
					return t is String and is_valid(t) and not holds(reserved, t)).slice(0, MAX_BINDINGS)
		return base
	match name:
		PRESET_DEFAULT:
			return base
		PRESET_LEFT_HAND:
			return _one_hand(base, true, warnings)
		PRESET_RIGHT_HAND:
			return _one_hand(base, false, warnings)
		PRESET_LEFT_PAD:
			return _one_hand_pad(base, true, warnings)
		PRESET_RIGHT_PAD:
			return _one_hand_pad(base, false, warnings)
		PRESET_SOUTHPAW:
			return _southpaw(base, warnings)
	return {}


## Your game's own presets: a name, and the keys of the actions it changes, as
## {"Speedrun": {"jump": ["key:-:4194309"]}}. Every other action keeps its
## defaults. A preset of the same name as a shipped one takes its place.
static var presets: Dictionary = {}


## Where a key goes on the other side: the arrows, IJKL and the numpad arrows
## to WASD for the left hand, WASD to the arrows for the right.
const _TO_LEFT := {4194320: 87, 4194319: 65, 4194322: 83, 4194321: 68,
	73: 87, 74: 65, 75: 83, 76: 68, 4194446: 87, 4194442: 65, 4194440: 83, 4194444: 68}
const _TO_RIGHT := {87: 4194320, 65: 4194319, 83: 4194322, 68: 4194321}
## The keys one hand reaches beside its side of the keyboard: Esc to F6, ` to 5,
## Q to T, A to G, Z to B, Space, Tab and Caps Lock for the left; F7 to F12, 6
## to =, Y to ], H to ', N to /, Enter, Backspace, the arrows, the six keys
## above them and the numpad for the right.
const _LEFT_KEYS: Array[int] = [96, 49, 50, 51, 52, 53, 81, 87, 69, 82, 84, 65, 83, 68, 70, 71,
	90, 88, 67, 86, 66, 32, 4194306, 4194329, 4194305,
	4194332, 4194333, 4194334, 4194335, 4194336, 4194337]
const _RIGHT_KEYS: Array[int] = [54, 55, 56, 57, 48, 45, 61, 89, 85, 73, 79, 80, 91, 93, 92,
	72, 74, 75, 76, 59, 39, 78, 77, 44, 46, 47, 4194309, 4194308, 4194310,
	4194319, 4194320, 4194321, 4194322, 4194311, 4194312, 4194317, 4194318, 4194323, 4194324,
	4194433, 4194434, 4194435, 4194436, 4194437, 4194438, 4194439, 4194440, 4194441, 4194442,
	4194443, 4194444, 4194445, 4194446, 4194447,
	4194338, 4194339, 4194340, 4194341, 4194342, 4194343]
## The keys an action without one gets, in this order: Q, R, F, G, T, Z, X, V,
## B, 1 to 5 and Tab on the left; Right Ctrl, Right Shift, Enter, Delete, End,
## Page Down, Insert, Home, Page Up, / . ; ' and the numpad digits on the right.
const _LEFT_SPARES: Array[String] = ["key:-:81", "key:-:82", "key:-:70", "key:-:71", "key:-:84",
	"key:-:90", "key:-:88", "key:-:86", "key:-:66", "key:-:49", "key:-:50", "key:-:51",
	"key:-:52", "key:-:53", "key:-:4194306"]
const _RIGHT_SPARES: Array[String] = ["modR:-:4194326", "modR:-:4194325", "key:-:4194309",
	"key:-:4194312", "key:-:4194318", "key:-:4194324", "key:-:4194311", "key:-:4194317",
	"key:-:4194323", "key:-:47", "key:-:46", "key:-:59", "key:-:39",
	"key:-:4194438", "key:-:4194439", "key:-:4194440", "key:-:4194441", "key:-:4194442",
	"key:-:4194443", "key:-:4194444", "key:-:4194445", "key:-:4194446", "key:-:4194447"]


## The pad's two halves. A button or axis on the far half moves to its mirror on
## the near one: face buttons to the d-pad (A to down, B to right, X to left, Y
## to up), the right bumper, trigger, stick and click to the left ones, Start to
## Back. Guide, Misc, the paddles and the touchpad sit on neither half and stay.
const _PAD_TO_LEFT := {"joy:0": "joy:12", "joy:1": "joy:14", "joy:2": "joy:13", "joy:3": "joy:11",
	"joy:10": "joy:9", "joy:8": "joy:7", "joy:6": "joy:4", "axis+:5": "axis+:4",
	"axis-:2": "axis-:0", "axis+:2": "axis+:0", "axis-:3": "axis-:1", "axis+:3": "axis+:1"}
## The near half's buttons an action that lost its own gets, in this order:
## the d-pad, the bumper, the trigger, the stick click and Back (Start on the right).
const _LEFT_PAD_SPARES: Array[String] = ["joy:-:11", "joy:-:12", "joy:-:13", "joy:-:14",
	"joy:-:9", "axis+:-:4", "joy:-:7", "joy:-:4"]
const _RIGHT_PAD_SPARES: Array[String] = ["joy:-:3", "joy:-:0", "joy:-:2", "joy:-:1",
	"joy:-:10", "axis+:-:5", "joy:-:8", "joy:-:6"]


# A single pad token ("kind:-:code") moved by `map` ("kind:code" -> "kind:code"),
# or as it was when the map does not name it.
static func _pad_moved(tok: String, map: Dictionary) -> String:
	var key := "%s:%s" % [tok.get_slice(":", 0), tok.get_slice(":", 2)]
	if not map.has(key):
		return tok
	var to: String = map[key]
	return "%s:-:%s" % [to.get_slice(":", 0), to.get_slice(":", 1)]


# Whether a single pad token sits on the half of the pad that `left` names.
static func _on_pad_half(tok: String, left: bool) -> bool:
	var key := "%s:%s" % [tok.get_slice(":", 0), tok.get_slice(":", 2)]
	var far := _PAD_TO_LEFT if left else _pad_to_right()
	return not far.has(key)


static func _pad_to_right() -> Dictionary:
	var out := {}
	for k: String in _PAD_TO_LEFT:
		out[_PAD_TO_LEFT[k]] = k
	return out


static func _one_hand_pad(base: Dictionary, left: bool, warnings: Array) -> Dictionary:
	var map: Dictionary = _PAD_TO_LEFT if left else _pad_to_right()
	var out := {}
	var had_pad := {}
	# Keys and the near half first, so an action already there keeps its button.
	for action in names():
		var kept: Array = []
		for tok: String in base[action]:
			if not is_pad_token(tok):
				kept.append(tok)
				continue
			had_pad[action] = true
			if is_combo(tok):
				if combo_parts(tok).all(func(p: String) -> bool: return _on_pad_half(p, left)):
					kept.append(tok)
			elif _on_pad_half(tok, left) and not _taken(out, tok, action):
				kept.append(tok)
		out[action] = kept
	for action in names():
		var kept: Array = out[action]
		for tok: String in base[action]:
			if not is_pad_token(tok) or is_combo(tok) or _on_pad_half(tok, left):
				continue
			var moved := _pad_moved(tok, map)
			if kept.size() >= MAX_BINDINGS or holds(kept, moved) or _taken(out, moved, action):
				continue
			if holds(reserved, moved):
				warnings.append(_cannot_use(action, moved))
				continue
			kept.append(moved)
	for action in names():
		var tokens: Array = out[action]
		if not had_pad.has(action) or tokens.any(func(t: String) -> bool: return is_pad_token(t)):
			continue
		var found := false
		for spare in (_LEFT_PAD_SPARES if left else _RIGHT_PAD_SPARES):
			if tokens.size() < MAX_BINDINGS and not holds(reserved, spare) and not _taken(out, spare, ""):
				tokens.append(spare)
				found = true
				break
		if not found:
			warnings.append(translated("There's no free button for %s on that side of the pad.") % \
				translated(String(row_of(action).get("label", action))))
	for action in names():
		out[action] = (out[action] as Array).slice(0, MAX_BINDINGS)
	return out


## The sticks and their clicks trade places: left for right, in every pad
## binding, combos too. Keys and the other buttons stay.
const _SOUTHPAW := {"axis-:0": "axis-:2", "axis+:0": "axis+:2", "axis-:1": "axis-:3",
	"axis+:1": "axis+:3", "axis-:2": "axis-:0", "axis+:2": "axis+:0", "axis-:3": "axis-:1",
	"axis+:3": "axis+:1", "joy:7": "joy:8", "joy:8": "joy:7"}


static func _southpaw(base: Dictionary, warnings: Array) -> Dictionary:
	var out := {}
	for action in names():
		var kept: Array = []
		for tok: String in base[action]:
			var moved := tok
			if is_combo(tok) and is_pad_token(tok):
				moved = "combo:" + "&".join(combo_parts(tok).map(func(p: String) -> String: return _pad_moved(p, _SOUTHPAW)))
			elif is_pad_token(tok):
				moved = _pad_moved(tok, _SOUTHPAW)
			if holds(reserved, moved):
				warnings.append(_cannot_use(action, moved))
				continue
			kept.append(moved)
		out[action] = kept
	return out


static func _one_hand(base: Dictionary, left: bool, warnings: Array) -> Dictionary:
	var to: Dictionary = _TO_LEFT if left else _TO_RIGHT
	var zone: Array[int] = _LEFT_KEYS if left else _RIGHT_KEYS
	var out := {}
	for action in names():
		var kept: Array = []
		for given: String in base[action]:
			var tok := given
			if is_combo(tok) and not is_pad_token(tok):
				continue  # a combo of keys does not move to one hand
			var kind := tok.get_slice(":", 0)
			var code := tok.get_slice(":", 2).to_int()
			if kind == "mouse":
				continue
			if kind in ["key", "keycode"]:
				code = to.get(code, code)
				if not zone.has(code):
					continue
				tok = "%s:%s:%d" % [kind, tok.get_slice(":", 1), code]
			elif (kind == "modL" and not left) or (kind == "modR" and left):
				continue
			if holds(kept, tok) or _taken(out, tok, action):
				continue
			if holds(reserved, tok):
				warnings.append(_cannot_use(action, tok))
				continue
			kept.append(tok)
		out[action] = kept.slice(0, MAX_BINDINGS)
	for action in names():
		var tokens: Array = out[action]
		if tokens.any(func(t: String) -> bool: return not is_pad_token(t)) or tokens.size() >= MAX_BINDINGS:
			continue
		for spare in (_LEFT_SPARES if left else _RIGHT_SPARES):
			if not holds(reserved, spare) and not _taken(out, spare, ""):
				tokens.append(spare)
				break
	return out


## Whether an action of `so_far` other than `action` holds `tok`.
static func _taken(so_far: Dictionary, tok: String, action: String) -> bool:
	for other in so_far:
		if other != action and holds(so_far[other], tok):
			return true
	return false


static func _cannot_use(action: String, tok: String) -> String:
	var row := row_of(action)
	return translated("%s can't use %s. The game needs that one.") % [
		translated(String(row.get("label", action))), label(tok)]


## A token decoded into a live event: InputEventKey, InputEventMouseButton,
## InputEventJoypadButton or InputEventJoypadMotion, or null when the token
## is unparseable (wrong shape, unknown kind, non-canonical mods, mods on a
## gamepad or modifier token, a negative, non-integer or out-of-range code, a
## "key" or "keycode" that is itself a modifier, a "mod" that is not, or a
## trigger's negative end). Gamepad events
## are for every device (-1), as Project Settings writes them.
static func decode(token: String) -> InputEvent:
	var parts := token.split(":")
	if parts.size() != 3:
		return null
	var kind: String = parts[0]
	var mods: String = parts[1]
	var code_str: String = parts[2]
	if not _KINDS.has(kind):
		return null
	if not _VALID_MODS.has(mods):
		return null
	if not code_str.is_valid_int():
		return null
	var code := code_str.to_int()
	if code < 0:
		return null

	if kind == "joy":
		if mods != "-" or code >= JOY_BUTTON_MAX:
			return null
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = code
		jb.pressed = true
		return jb
	if kind == "axis+" or kind == "axis-":
		if mods != "-" or code >= JOY_AXIS_MAX:
			return null
		if kind == "axis-" and _is_trigger(code):
			return null
		var jm := InputEventJoypadMotion.new()
		jm.device = -1
		jm.axis = code
		jm.axis_value = 1.0 if kind == "axis+" else -1.0
		return jm

	if kind.begins_with("mod"):
		if mods != "-" or not _is_modifier_code(code):
			return null
		var alone := InputEventKey.new()
		alone.physical_keycode = code
		alone.pressed = true
		if kind == "modL":
			alone.location = KEY_LOCATION_LEFT
		elif kind == "modR":
			alone.location = KEY_LOCATION_RIGHT
		return alone

	if kind != "mouse" and _is_modifier_code(code):
		return null

	var ctrl := mods.contains("C")
	var shift := mods.contains("S")
	var alt := mods.contains("A")
	var meta := mods.contains("M")

	if kind == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = code
		mb.pressed = true
		mb.ctrl_pressed = ctrl
		mb.shift_pressed = shift
		mb.alt_pressed = alt
		mb.meta_pressed = meta
		return mb

	var key := InputEventKey.new()
	if kind == "key":
		key.physical_keycode = code
	else:
		key.keycode = code
	key.pressed = true
	key.ctrl_pressed = ctrl
	key.shift_pressed = shift
	key.alt_pressed = alt
	key.meta_pressed = meta
	return key


## The reverse of decode(): "" when the event cannot be a binding (not a key,
## mouse button or gamepad event, no code, a stick or trigger nearer rest
## than axis_threshold, or a trigger's negative end). A key with a physical
## code encodes as "key", otherwise as "keycode". Ctrl, Shift, Alt and Meta
## themselves encode as "modL", "modR" or "mod", so a screen of your own that
## wants chords asks is_modifier_key() first and waits for the release. The
## pad's device number is not kept: a binding works on every pad.
static func encode(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return "mouse:%s:%d" % [_mods_string(mb), mb.button_index]
	if event is InputEventKey:
		var key := event as InputEventKey
		var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == 0:
			return ""
		if _is_modifier_code(code):
			match key.location:
				KEY_LOCATION_LEFT:
					return "modL:-:%d" % code
				KEY_LOCATION_RIGHT:
					return "modR:-:%d" % code
			return "mod:-:%d" % code
		var kind := "key" if key.physical_keycode != 0 else "keycode"
		return "%s:%s:%d" % [kind, _mods_string(key), code]
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.button_index < 0 or jb.button_index >= JOY_BUTTON_MAX:
			return ""
		return "joy:-:%d" % jb.button_index
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis < 0 or jm.axis >= JOY_AXIS_MAX or absf(jm.axis_value) < minf(axis_threshold, 1.0):
			return ""
		if jm.axis_value < 0.0 and _is_trigger(jm.axis):
			return ""
		return "%s:-:%d" % ["axis+" if jm.axis_value > 0.0 else "axis-", jm.axis]
	return ""


## Whether `token` is a gamepad token ("joy", "axis+" or "axis-").
static func is_pad_token(token: String) -> bool:
	if is_combo(token):
		var parts := combo_parts(token)
		return not parts.is_empty() and is_pad_token(parts[0])
	return token.begins_with("joy:") or token.begins_with("axis+:") or token.begins_with("axis-:")


## A best guess at the button names for the pad `device`, from the name the
## OS gives it: SWITCH for a Nintendo pad, PLAYSTATION for a Sony pad, else
## XBOX. Assign the result to pad_style. A device that is not connected reads
## as XBOX. KeybindDevices.family_of(device) also reads the maker in the GUID.
static func guess_pad_style(device: int) -> PadStyle:
	return pad_style_for_name(Input.get_joy_name(device))


## The same guess for a name. A PlayStation pad on Bluetooth often calls itself
## only "Wireless Controller"; pads of other makers put their own name before it.
## "Steam Deck" reads as STEAM_DECK; a cheap pad that calls itself only
## "USB Gamepad" or "Generic USB Joystick" reads as GENERIC.
static func pad_style_for_name(joy_name: String) -> PadStyle:
	var name := " ".join(joy_name.to_lower().split(" ", false))
	if name.contains("steam deck"):
		return PadStyle.STEAM_DECK
	for word in ["nintendo", "switch", "joy-con", "joycon", "pro controller"]:
		if name.contains(word):
			return PadStyle.SWITCH
	if name == "wireless controller":
		return PadStyle.PLAYSTATION
	for word in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"]:
		if name.contains(word):
			return PadStyle.PLAYSTATION
	for word in ["generic", "usb gamepad", "usb joystick", "dragonrise"]:
		if name.contains(word):
			return PadStyle.GENERIC
	return PadStyle.XBOX


## The text a player reads for a token: "W", "Ctrl+Shift+S", "Wheel Up",
## "Middle Mouse", "Numpad +", "A", "Left Stick Up", "RT". A physical key is
## shown in the player's own keyboard layout when a display server is
## running; headless it falls back to the US name. Gamepad names follow
## pad_style ("Cross", "R2" for PLAYSTATION; "B", "ZR" for SWITCH).
static func label(token: String) -> String:
	if is_combo(token):
		var names := PackedStringArray()
		for part: String in combo_parts(token):
			names.append(label(part))
		return " + ".join(names)
	var parts := token.split(":")
	if parts.size() != 3:
		return ""
	var kind: String = parts[0]
	var mods: String = parts[1]
	var code_str: String = parts[2]
	if not code_str.is_valid_int():
		return ""
	var code := code_str.to_int()
	var prefix := _mods_label(mods)
	match kind:
		"mouse":
			return prefix + translated(_mouse_label(code))
		"joy":
			return translated(_pad_button_label(code))
		"axis+":
			return translated(_pad_axis_label(code, true))
		"axis-":
			return translated(_pad_axis_label(code, false))
		"mod":
			return translated(_key_label(code))
		"modL":
			return translated("Left %s") % translated(_key_label(code))
		"modR":
			return translated("Right %s") % translated(_key_label(code))
		"keycode":
			return prefix + translated(_key_label(code))
		"key":
			var kc := code
			if _layout_names(code) and DisplayServer.get_name() != "headless":
				var local := DisplayServer.keyboard_get_keycode_from_physical(code)
				if local != KEY_NONE:
					kc = local
			return prefix + translated(_key_label(kc))
		_:
			return ""


## `text` in the game's language, where your project has a translation for it
## (TranslationServer.translate, for code that is not a Node). Every name
## label() gives goes through it, and so does every word the addon shows.
static func translated(text: String) -> String:
	return String(TranslationServer.translate(text))


## Whether the keyboard layout decides what stands on the key. Asking it about
## the numpad would call "Numpad -" just "Minus", like the key beside 0.
static func _layout_names(code: int) -> bool:
	return code & KEY_SPECIAL == 0


## Whether the event's own key is Ctrl, Shift, Alt or Meta. A capture waits
## after it: another key makes a chord, letting go binds the modifier itself.
static func is_modifier_key(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
	return _is_modifier_code(code)


## Esc, with or without modifiers. The Controls screen uses it to cancel a
## capture.
static func is_cancel_key(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
	return code == KEY_ESCAPE


## Esc, or a press of an input in capture_abort: what cancels a capture.
static func is_capture_abort(event: InputEvent) -> bool:
	if is_cancel_key(event):
		return true
	if not (event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventKey):
		return false
	var token := encode(event)
	return token != "" and holds(capture_abort, token)


## What slot `slot` of `action` takes from a capture (SLOT_ANY with no filter).
static func slot_kind(action: String, slot: int) -> String:
	var kinds: Array = row_of(action).get("slot_kinds", [])
	return String(kinds[slot]) if slot >= 0 and slot < kinds.size() else SLOT_ANY


## Whether `token` (a combo by its first part) is of slot kind `kind`.
static func kind_fits(kind: String, token: String) -> bool:
	if is_combo(token):
		var parts := combo_parts(token)
		token = String(parts[0]) if not parts.is_empty() else ""
	var k := token.get_slice(":", 0)
	match kind:
		SLOT_KEYS:
			return k in ["key", "keycode", "mouse", "mod", "modL", "modR"]
		SLOT_PAD:
			return k in ["joy", "axis+", "axis-"]
		SLOT_ANALOG:
			return k in ["axis+", "axis-"]
	return true


## Whether `name`'s row says "required".
static func is_required(name: String) -> bool:
	return bool(row_of(name).get("required", false))


## The required actions that hold no input of the pad (`pad` true) or of the
## keyboard and mouse in `bindings` (action -> tokens). Rows hidden by dev_keys
## are left out. Check it before you save keys a player changed in a screen of
## your own, so nobody locks themselves out of pause or a menu.
static func required_left_without(bindings: Dictionary, pad: bool) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in actions:
		if not bool(row.get("required", false)) or (bool(row["dev_only"]) and not dev_keys):
			continue
		var found := false
		for tok in bindings.get(row["name"], []):
			if kind_fits(SLOT_PAD if pad else SLOT_KEYS, String(tok)):
				found = true
		if not found:
			out.append(String(row["name"]))
	return out


## Whether slot `slot` of `action` may take `token` from a capture.
static func slot_accepts(action: String, slot: int, token: String) -> bool:
	return kind_fits(slot_kind(action, slot), token)


## A pressed, non-echo key whose token is exactly `token` (its physical or
## layout spelling). For reading a reserved chord straight off an event.
static func matches_token(event: InputEvent, token: String) -> bool:
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return false
	var got := encode(key)
	return (got != "" and same_key(got, token)) or ("keycode" + token.substr(3)) == got


static func _normalised(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in rows:
		var name := String(row["name"])
		var defaults: Array[String] = []
		for tok in row["defaults"]:
			defaults.append(String(tok))
		var kind := String(row.get("kind", PRESSED))
		var flip := bool(row.get("toggle", false))
		out.append({
			"name": name,
			"defaults": defaults,
			"label": String(row.get("label", label_from_name(name))),
			"group": String(row.get("group", "")),
			"kind": kind,
			"dev_only": bool(row.get("dev_only", false)),
			"context": String(row.get("context", CONTEXT_GAMEPLAY)),
			"can_toggle": bool(row.get("can_toggle", kind == HELD or flip)),
			"toggle": flip,
		})
		if bool(row.get("required", false)):
			out.back()["required"] = true
		if bool(row.get("locked", false)):
			out.back()["locked"] = true
		if String(row.get("description", "")) != "":
			out.back()["description"] = String(row["description"])
		var slot_kinds: Array = row.get("slot_kinds", [])
		if not slot_kinds.is_empty():
			out.back()["slot_kinds"] = slot_kinds.map(func(k): return String(k))
	return out


static func _is_trigger(axis: int) -> bool:
	return axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT


static func _is_modifier_code(code: int) -> bool:
	return code == KEY_CTRL or code == KEY_SHIFT or code == KEY_ALT or code == KEY_META


static func _mods_string(event: InputEventWithModifiers) -> String:
	var out := ""
	if event.ctrl_pressed:
		out += "C"
	if event.shift_pressed:
		out += "S"
	if event.alt_pressed:
		out += "A"
	if event.meta_pressed:
		out += "M"
	return out if out != "" else "-"


static func _mods_label(mods: String) -> String:
	if mods == "-":
		return ""
	var out := ""
	if mods.contains("C"):
		out += translated("Ctrl+")
	if mods.contains("S"):
		out += translated("Shift+")
	if mods.contains("A"):
		out += translated("Alt+")
	if mods.contains("M"):
		out += translated("Meta+")
	return out


# i18n: begin (tools/make_pot.py puts every text from here to "end" in the template)
## OS.get_keycode_string spells the numpad "Kp Add", "Kp Subtract" and so on;
## players read "Numpad +", so the numpad range is named here first.
static func _key_label(code: int) -> String:
	match code:
		KEY_KP_0:
			return "Numpad 0"
		KEY_KP_1:
			return "Numpad 1"
		KEY_KP_2:
			return "Numpad 2"
		KEY_KP_3:
			return "Numpad 3"
		KEY_KP_4:
			return "Numpad 4"
		KEY_KP_5:
			return "Numpad 5"
		KEY_KP_6:
			return "Numpad 6"
		KEY_KP_7:
			return "Numpad 7"
		KEY_KP_8:
			return "Numpad 8"
		KEY_KP_9:
			return "Numpad 9"
		KEY_KP_ADD:
			return "Numpad +"
		KEY_KP_SUBTRACT:
			return "Numpad -"
		KEY_KP_MULTIPLY:
			return "Numpad *"
		KEY_KP_DIVIDE:
			return "Numpad /"
		KEY_KP_PERIOD:
			return "Numpad ."
		KEY_KP_ENTER:
			return "Numpad Enter"
		_:
			return OS.get_keycode_string(code)


static func _mouse_label(code: int) -> String:
	match code:
		MOUSE_BUTTON_LEFT:
			return "Left Mouse"
		MOUSE_BUTTON_RIGHT:
			return "Right Mouse"
		MOUSE_BUTTON_MIDDLE:
			return "Middle Mouse"
		MOUSE_BUTTON_WHEEL_UP:
			return "Wheel Up"
		MOUSE_BUTTON_WHEEL_DOWN:
			return "Wheel Down"
		MOUSE_BUTTON_WHEEL_LEFT:
			return "Wheel Left"
		MOUSE_BUTTON_WHEEL_RIGHT:
			return "Wheel Right"
		MOUSE_BUTTON_XBUTTON1:
			return "Mouse 4"
		MOUSE_BUTTON_XBUTTON2:
			return "Mouse 5"
		_:
			return translated("Mouse %d") % code


## The name for the pad style in use: an Xbox, a PlayStation, a Switch, a
## Steam Deck or a generic name.
static func _by_style(xbox: String, playstation: String, switch: String, deck: String, generic: String) -> String:
	match pad_style:
		PadStyle.PLAYSTATION:
			return playstation
		PadStyle.SWITCH:
			return switch
		PadStyle.STEAM_DECK:
			return deck
		PadStyle.GENERIC:
			return generic
		_:
			return xbox


static func _pad_button_label(code: int) -> String:
	match code:
		JOY_BUTTON_A:
			return _by_style("A", "Cross", "B", "A", "Bottom Button")
		JOY_BUTTON_B:
			return _by_style("B", "Circle", "A", "B", "Right Button")
		JOY_BUTTON_X:
			return _by_style("X", "Square", "Y", "X", "Left Button")
		JOY_BUTTON_Y:
			return _by_style("Y", "Triangle", "X", "Y", "Top Button")
		JOY_BUTTON_BACK:
			return _by_style("Back", "Share", "Minus", "View", "Select")
		JOY_BUTTON_GUIDE:
			return _by_style("Guide", "PS", "Home", "Steam", "Home")
		JOY_BUTTON_START:
			return _by_style("Start", "Options", "Plus", "Menu", "Start")
		JOY_BUTTON_LEFT_STICK:
			return _by_style("Left Stick Press", "L3", "Left Stick Press", "L3", "Left Stick Press")
		JOY_BUTTON_RIGHT_STICK:
			return _by_style("Right Stick Press", "R3", "Right Stick Press", "R3", "Right Stick Press")
		JOY_BUTTON_LEFT_SHOULDER:
			return _by_style("LB", "L1", "L", "L1", "Left Shoulder")
		JOY_BUTTON_RIGHT_SHOULDER:
			return _by_style("RB", "R1", "R", "R1", "Right Shoulder")
		JOY_BUTTON_DPAD_UP:
			return "D-pad Up"
		JOY_BUTTON_DPAD_DOWN:
			return "D-pad Down"
		JOY_BUTTON_DPAD_LEFT:
			return "D-pad Left"
		JOY_BUTTON_DPAD_RIGHT:
			return "D-pad Right"
		JOY_BUTTON_MISC1:
			return _by_style("Share", "Mic", "Capture", "Quick Access", "Extra Button")
		JOY_BUTTON_PADDLE1:
			return _by_style("P1", "Paddle 1", "Paddle 1", "R4", "Paddle 1")
		JOY_BUTTON_PADDLE2:
			return _by_style("P3", "Paddle 2", "Paddle 2", "L4", "Paddle 2")
		JOY_BUTTON_PADDLE3:
			return _by_style("P2", "Paddle 3", "Paddle 3", "R5", "Paddle 3")
		JOY_BUTTON_PADDLE4:
			return _by_style("P4", "Paddle 4", "Paddle 4", "L5", "Paddle 4")
		JOY_BUTTON_TOUCHPAD:
			return "Touchpad"
		_:
			return translated("Button %d") % code


static func _pad_axis_label(code: int, positive: bool) -> String:
	match code:
		JOY_AXIS_LEFT_X:
			return "Left Stick Right" if positive else "Left Stick Left"
		JOY_AXIS_LEFT_Y:
			return "Left Stick Down" if positive else "Left Stick Up"
		JOY_AXIS_RIGHT_X:
			return "Right Stick Right" if positive else "Right Stick Left"
		JOY_AXIS_RIGHT_Y:
			return "Right Stick Down" if positive else "Right Stick Up"
		JOY_AXIS_TRIGGER_LEFT:
			return _by_style("LT", "L2", "ZL", "L2", "Left Trigger")
		JOY_AXIS_TRIGGER_RIGHT:
			return _by_style("RT", "R2", "ZR", "R2", "Right Trigger")
		_:
			return translated("Axis %d +" if positive else "Axis %d -") % code
# i18n: end
