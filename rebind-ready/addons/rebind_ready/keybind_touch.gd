@tool
class_name KeybindTouch
extends Control
## An on-screen touch button or stick that presses your game's actions, so a
## phone, a tablet or a touch-screen PC plays the same game as the keyboard.
##
## Put one in your HUD, give it an action and size it like any Control. A
## BUTTON holds its action while a finger is on it. A STICK presses its four
## direction actions with a strength from 0 to 1, after its own round dead zone,
## so Input.get_vector() reads it like a pad's stick:
##
##     var stick := KeybindTouch.new()
##     stick.mode = KeybindTouch.Mode.STICK
##     stick.left_action = "move_left"   # and right, up, down
##
## Each control follows the finger that pressed it, so two thumbs work two
## controls at once; a finger that slides off and lifts still lets go.
##
## A touch makes KeybindDevices TOUCH, and every KeybindPrompt then shows the
## on-screen control for its action (a round button with the action's name, or
## the stick with an arrow), or the key when no control presses the action.
##
## The touch profile is the player's own layout choices: when the controls show
## (set_shown), how see-through they are (set_opacity), how big (set_size_scale)
## and which action each control presses (set_action). They are static, like
## KeybindAxes, and go to the settings of the save file:
##     KeybindStore.write_settings(KeybindTouch.settings())
##     KeybindTouch.read_settings(KeybindStore.load()["settings"])
##
## The profile also holds the layout: where the player moved each control
## (set_place, a point from 0 to 1 across the control's parent) and how big each
## one is (set_control_size). KeybindTouchEditor lets the player drag and resize
## them with a finger; reset_layout() puts every control back where its scene
## put it.

enum Mode { BUTTON, STICK }
## When the control shows: AUTO while the touch screen is the device in use (or
## on a touch screen before any pad is used), ALWAYS, or NEVER.
enum Shown { AUTO, ALWAYS, NEVER }

## The prefix of every key this class writes to the settings of the save file.
const KEY := "touch/"
const OPACITY_MIN := 0.1
const OPACITY_MAX := 1.0
const SIZE_MIN := 0.5
const SIZE_MAX := 2.0
const DEFAULT_OPACITY := 0.75
const DEADZONE_MAX := 0.9
const GROUP := "keybind_touch"
## The stick's parts in a touch token ("touch:<id>:<part>"); 0 is a button.
const DIRS: Array[String] = ["left", "right", "up", "down"]
## A placed control keeps this far from every edge of its area, so it never sits
## where the system's edge gestures start.
const EDGE := 24.0

## A button, or a stick with four direction actions.
@export var mode: Mode = Mode.BUTTON:
	set(value):
		mode = value
		queue_redraw()
## The name the touch profile and the prompts know this control by. Empty means
## the node's name.
@export var id: String = ""
## The action a BUTTON presses.
@export var action: String = ""
## The actions a STICK presses.
@export var left_action: String = ""
@export var right_action: String = ""
@export var up_action: String = ""
@export var down_action: String = ""
## The word on a button. Empty means the action's label from KeybindActions.
@export var text: String = "":
	set(value):
		text = value
		queue_redraw()
## A stick's round dead zone, 0 to 0.9. A push just past it starts at 0.
@export_range(0.0, 0.9, 0.05) var deadzone: float = 0.2
## When the control shows, unless the touch profile says otherwise.
@export var shown: Shown = Shown.AUTO:
	set(value):
		shown = value
		_apply()

static var _shown := -1
static var _opacity := DEFAULT_OPACITY
static var _size := 1.0
static var _actions := {}
static var _places := {}  # control id -> its middle, 0 to 1 across its area
static var _scales := {}  # control id -> its own size
static var _gone := {}  # "at_<id>" and "size_<id>" keys the next save clears
static var _editing := false

var _finger := -1
var _vec := Vector2.ZERO
var _held := {}
var _home: Array = []  # the scene's offsets, kept while the player's place is used
var _area_node: Node = null


func _init() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _enter_tree() -> void:
	var hub := KeybindDevices.events()
	if not hub.changed.is_connected(_on_device_changed):
		hub.changed.connect(_on_device_changed)
	_area_node = get_parent() if get_parent() is Control else get_viewport()
	if _area_node is Control and not (_area_node as Control).resized.is_connected(_on_area_resized):
		(_area_node as Control).resized.connect(_on_area_resized)
	elif _area_node is Viewport and not (_area_node as Viewport).size_changed.is_connected(_on_area_resized):
		(_area_node as Viewport).size_changed.connect(_on_area_resized)
	_apply()


func _exit_tree() -> void:
	var hub := KeybindDevices.events()
	if hub.changed.is_connected(_on_device_changed):
		hub.changed.disconnect(_on_device_changed)
	if _area_node is Control and (_area_node as Control).resized.is_connected(_on_area_resized):
		(_area_node as Control).resized.disconnect(_on_area_resized)
	elif _area_node is Viewport and (_area_node as Viewport).size_changed.is_connected(_on_area_resized):
		(_area_node as Viewport).size_changed.disconnect(_on_area_resized)
	_area_node = null
	_let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	KeybindDevices.feed(event)
	if handle(event):
		get_viewport().set_input_as_handled()


# --- the touch profile (static) ------------------------------------------------

## Back to the defaults: the scene decides when controls show, opacity 0.75,
## size 1, every control on the action set in its scene and in the place its
## scene gave it.
static func reset() -> void:
	_shown = -1
	_opacity = DEFAULT_OPACITY
	_size = 1.0
	_actions.clear()
	_places.clear()
	_scales.clear()
	_gone.clear()
	_editing = false
	_apply_all()


## Puts every control back in the place and size its scene gave it, and the
## size of them all back to 1. Opacity, when they show and their actions stay.
## The next settings() clears the old places from the save file.
static func reset_layout() -> void:
	for k: String in _places:
		_gone["at_" + k] = true
	for k: String in _scales:
		_gone["size_" + k] = true
	_places.clear()
	_scales.clear()
	_size = 1.0
	_apply_all()


## Moves the control `control_id`: `at` is its middle, from 0 to 1 across its
## parent Control (or the screen), held in 0 to 1. The control keeps EDGE pixels
## from every edge of that area.
static func set_place(control_id: String, at: Vector2) -> void:
	if control_id == "":
		return
	_places[control_id] = at.clamp(Vector2.ZERO, Vector2.ONE)
	_gone.erase("at_" + control_id)
	_apply_all()


## Where the player put the control, 0 to 1 across its area, or (-1, -1) when
## it sits where its scene put it.
static func place_of(control_id: String) -> Vector2:
	return _places.get(control_id, Vector2(-1, -1))


## Sets how big one control is, on top of set_size_scale(), held between
## SIZE_MIN and SIZE_MAX.
static func set_control_size(control_id: String, value: float) -> void:
	if control_id == "":
		return
	_scales[control_id] = clampf(value, SIZE_MIN, SIZE_MAX)
	_gone.erase("size_" + control_id)
	_apply_all()


## One control's own size, 1 by default.
static func control_size(control_id: String) -> float:
	return float(_scales.get(control_id, 1.0))


## While the layout is edited every control rests: none presses its action, and
## each one shows unless its scene or the player hides it (Shown NEVER).
static func set_editing(on: bool) -> void:
	_editing = on
	for c in controls():
		c._let_go()
	_apply_all()


static func is_editing() -> bool:
	return _editing


## The layout as it is now, for KeybindTouchEditor to put back on Cancel.
static func _layout() -> Dictionary:
	return {"places": _places.duplicate(), "scales": _scales.duplicate(), "size": _size, "gone": _gone.duplicate()}


static func _restore_layout(layout: Dictionary) -> void:
	_places = (layout.get("places", {}) as Dictionary).duplicate()
	_scales = (layout.get("scales", {}) as Dictionary).duplicate()
	_gone = (layout.get("gone", {}) as Dictionary).duplicate()
	_size = float(layout.get("size", 1.0))
	_apply_all()


## Overrides when every control shows: a Shown value, or -1 to let each scene decide.
static func set_shown(value: int) -> void:
	if value == -1 or Shown.values().has(value):
		_shown = value
		_apply_all()


## The player's shown mode, or -1 when each scene decides.
static func shown_override() -> int:
	return _shown


## Sets how see-through the controls are, held between OPACITY_MIN and OPACITY_MAX.
static func set_opacity(value: float) -> void:
	_opacity = clampf(value, OPACITY_MIN, OPACITY_MAX)
	_apply_all()


static func opacity() -> float:
	return _opacity


## Sets how big the controls are drawn and hit, held between SIZE_MIN and SIZE_MAX.
static func set_size_scale(value: float) -> void:
	_size = clampf(value, SIZE_MIN, SIZE_MAX)
	_apply_all()


static func size_scale() -> float:
	return _size


## Makes the control `control_id` press `action_name` (a stick: its `part`, 1
## left, 2 right, 3 up, 4 down). An empty name goes back to the scene's action.
## Returns false, and changes nothing, for an action the InputMap does not have.
static func set_action(control_id: String, action_name: String, part: int = 0) -> bool:
	if control_id == "" or part < 0 or part > DIRS.size():
		return false
	if action_name != "" and not InputMap.has_action(action_name):
		return false
	_actions[_key(control_id, part)] = action_name
	for c in controls():
		if c.control_id() == control_id:
			c._let_go()
			c.queue_redraw()
	return true


## The action the player chose for a control, or "" when it uses its scene's.
static func action_for(control_id: String, part: int = 0) -> String:
	return String(_actions.get(_key(control_id, part), ""))


## The profile as settings for KeybindStore.save() or write_settings().
static func settings() -> Dictionary:
	var out := {
		KEY + "shown": _shown,
		KEY + "opacity": _opacity,
		KEY + "size": _size,
	}
	for k: String in _actions:
		out[KEY + "action_" + k] = _actions[k]
	for k: String in _gone:
		out[KEY + k] = null  # write_settings() takes a null key out of the file
	for k: String in _places:
		out[KEY + "at_" + k] = _places[k]
	for k: String in _scales:
		out[KEY + "size_" + k] = _scales[k]
	return out


## Applies the profile in `values` (the "settings" of KeybindStore.load()). A
## value of the wrong type or an unknown action is left out; a number out of
## range is held in it.
static func read_settings(values: Dictionary) -> void:
	var s = values.get(KEY + "shown")
	if typeof(s) in [TYPE_INT, TYPE_FLOAT]:
		set_shown(int(s))
	var o = values.get(KEY + "opacity")
	if typeof(o) in [TYPE_INT, TYPE_FLOAT]:
		_opacity = clampf(float(o), OPACITY_MIN, OPACITY_MAX)
	var z = values.get(KEY + "size")
	if typeof(z) in [TYPE_INT, TYPE_FLOAT]:
		_size = clampf(float(z), SIZE_MIN, SIZE_MAX)
	for key in values:
		if typeof(key) != TYPE_STRING:
			continue
		if String(key).begins_with(KEY + "at_"):
			var at := _read_place(values[key])
			if at != Vector2(-1, -1):
				_places[String(key).trim_prefix(KEY + "at_")] = at
			continue
		if String(key).begins_with(KEY + "size_"):
			var n = values[key]
			if typeof(n) in [TYPE_INT, TYPE_FLOAT]:
				_scales[String(key).trim_prefix(KEY + "size_")] = clampf(float(n), SIZE_MIN, SIZE_MAX)
			continue
		if not String(key).begins_with(KEY + "action_"):
			continue
		var v = values[key]
		if typeof(v) != TYPE_STRING and typeof(v) != TYPE_STRING_NAME:
			continue
		var a := String(v)
		if a == "" or InputMap.has_action(a):
			_actions[String(key).trim_prefix(KEY + "action_")] = a
	_apply_all()


## A saved place: a Vector2, or a list of two numbers, held in 0 to 1. Anything
## else reads (-1, -1).
static func _read_place(v: Variant) -> Vector2:
	if typeof(v) in [TYPE_VECTOR2, TYPE_VECTOR2I]:
		return Vector2(v).clamp(Vector2.ZERO, Vector2.ONE)
	if typeof(v) == TYPE_ARRAY and (v as Array).size() == 2:
		var a: Array = v
		if typeof(a[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(a[1]) in [TYPE_INT, TYPE_FLOAT]:
			return Vector2(float(a[0]), float(a[1])).clamp(Vector2.ZERO, Vector2.ONE)
	return Vector2(-1, -1)


## Every KeybindTouch in the running scene tree.
static func controls() -> Array[KeybindTouch]:
	var out: Array[KeybindTouch] = []
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return out
	for n in tree.get_nodes_in_group(GROUP):
		if n is KeybindTouch:
			out.append(n)
	return out


## The control named `control_id`, or null.
static func find(control_id: String) -> KeybindTouch:
	for c in controls():
		if c.control_id() == control_id:
			return c
	return null


## The touch token of the first shown control that presses `action_name`
## ("touch:<id>:0" for a button, "touch:<id>:<1-4>" for a stick's direction),
## or "" when none does.
static func token_for(action_name: String) -> String:
	if action_name == "":
		return ""
	for c in controls():
		if c._shown_now() == Shown.NEVER:
			continue
		var parts := [0] if c.mode == Mode.BUTTON else [1, 2, 3, 4]
		for part: int in parts:
			if c.bound_action(part) == action_name:
				return "touch:%s:%d" % [c.control_id(), part]
	return ""


## The words a prompt shows for a touch control, untranslated: the button's text
## or its action's label. A control that is not in the tree shows its id.
static func label_for(control_id: String, part: int = 0) -> String:
	var c := find(control_id)
	if c == null:
		return KeybindActions.label_from_name(control_id)
	if part == 0 and c.text != "":
		return c.text
	return _action_label(c.bound_action(part))


static func _action_label(action_name: String) -> String:
	var row := KeybindActions.row_of(action_name)
	return String(row.get("label", KeybindActions.label_from_name(action_name)))


static func _key(control_id: String, part: int) -> String:
	return control_id if part == 0 else "%s_%d" % [control_id, part]


static func _apply_all() -> void:
	for c in controls():
		c._apply()


# --- one control ---------------------------------------------------------------

## The name the touch profile knows this control by.
func control_id() -> String:
	return id if id != "" else String(name).replace(":", "_")


## The action this control presses (a stick: its `part`, 1 to 4): the player's
## choice from the touch profile, else the one set in the scene.
func bound_action(part: int = 0) -> String:
	var own := action_for(control_id(), part)
	if own != "":
		return own
	match part:
		0: return action
		1: return left_action
		2: return right_action
		3: return up_action
		4: return down_action
	return ""


## Whether a finger holds this control.
func is_pressed() -> bool:
	return _finger != -1


## The stick's push after its dead zone, each axis -1 to 1 (up is negative y).
func vector() -> Vector2:
	return _vec


## Reads one touch event. Returns true when this control took it. _input calls
## it; call it yourself from your own input code when the control does not get
## _input (a SubViewport, a test).
func handle(event: InputEvent) -> bool:
	if _editing or not is_inside_tree() or not is_visible_in_tree():
		return false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _finger != -1 or not _hit(t.position):
				return false
			_finger = t.index
			if mode == Mode.STICK:
				_move(t.position)
			else:
				_press_button()
			return true
		if t.index != _finger:
			return false
		_let_go()
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _finger:
			return false
		if mode == Mode.STICK:
			_move(d.position)
		return true
	return false


## How big this control is drawn: the size of them all times its own size, held
## between SIZE_MIN and SIZE_MAX.
func effective_scale() -> float:
	return clampf(_size * control_size(control_id()), SIZE_MIN, SIZE_MAX)


## Where the control is drawn and hit, in screen pixels.
func screen_rect() -> Rect2:
	return get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size)


## Moves the control so its middle sits on the screen point `middle` (the layout
## editor calls it as a finger drags).
func place_at_screen(middle: Vector2) -> void:
	var area := _area_size()
	if area.x <= 0.0 or area.y <= 0.0:
		return
	var parent_xform := get_global_transform_with_canvas() * get_transform().affine_inverse()
	set_place(control_id(), (parent_xform.affine_inverse() * middle) / area)


func _area_size() -> Vector2:
	var parent := get_parent()
	if parent is Control:
		return (parent as Control).size
	return get_viewport_rect().size if is_inside_tree() else Vector2.ZERO


func _on_area_resized() -> void:
	_apply.call_deferred()


func _local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _hit(screen_pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(_local(screen_pos))


func _press_button() -> void:
	var a := bound_action(0)
	if InputMap.has_action(a):
		Input.action_press(a)
		_held[a] = true
	queue_redraw()


func _move(screen_pos: Vector2) -> void:
	var half := size * 0.5
	var raw := ((_local(screen_pos) - half) / maxf(minf(half.x, half.y), 1.0)).limit_length(1.0)
	var dz := clampf(deadzone, 0.0, DEADZONE_MAX)
	var length := raw.length()
	_vec = Vector2.ZERO if length <= dz else raw / length * ((length - dz) / (1.0 - dz))
	var push := [maxf(-_vec.x, 0.0), maxf(_vec.x, 0.0), maxf(-_vec.y, 0.0), maxf(_vec.y, 0.0)]
	var want := {}
	for i in DIRS.size():
		var a := bound_action(i + 1)
		if push[i] > 0.0 and InputMap.has_action(a):
			want[a] = maxf(float(want.get(a, 0.0)), push[i])
	for a: String in _held.keys():
		if not want.has(a):
			Input.action_release(a)
			_held.erase(a)
	for a: String in want:
		Input.action_press(a, want[a])
		_held[a] = true
	queue_redraw()


func _let_go() -> void:
	for a: String in _held:
		if InputMap.has_action(a):
			Input.action_release(a)
	_held.clear()
	_finger = -1
	_vec = Vector2.ZERO
	queue_redraw()


func _shown_now() -> int:
	return _shown if _shown != -1 else int(shown)


func _apply() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return  # the profile never writes itself into the scene being edited
	match _shown_now():
		Shown.ALWAYS:
			visible = true
		Shown.NEVER:
			visible = false
		_:
			visible = _editing or KeybindDevices.is_touch() \
					or (DisplayServer.is_touchscreen_available() and not KeybindDevices.is_pad())
	modulate.a = _opacity
	pivot_offset = Vector2.ZERO
	scale = Vector2.ONE * effective_scale()
	_apply_place()
	if not visible and _finger != -1:
		_let_go()
	queue_redraw()


## Puts the control where the player placed it, kept EDGE pixels inside its
## area; with no place, back on the offsets its scene gave it.
func _apply_place() -> void:
	if not is_inside_tree():
		return
	var at := place_of(control_id())
	if at == Vector2(-1, -1):
		if not _home.is_empty():
			offset_left = _home[0]
			offset_top = _home[1]
			offset_right = _home[2]
			offset_bottom = _home[3]
			_home = []
		return
	var area := _area_size()
	if area.x <= 0.0 or area.y <= 0.0:
		return
	if _home.is_empty():
		_home = [offset_left, offset_top, offset_right, offset_bottom]
	var drawn := size * scale
	var middle := at * area
	for axis in 2:
		var low := EDGE + drawn[axis] * 0.5
		var high := area[axis] - EDGE - drawn[axis] * 0.5
		middle[axis] = area[axis] * 0.5 if low > high else clampf(middle[axis], low, high)
	position = middle - drawn * 0.5


func _on_device_changed(_kind: KeybindDevices.Kind, _family: KeybindActions.PadStyle) -> void:
	_apply()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var mid := size * 0.5
	var ink := Color(1, 1, 1, 0.9)
	var fill := Color(0, 0, 0, 0.35 if _finger == -1 else 0.6)
	var ring := maxf(2.0, r * 0.06)
	if mode == Mode.STICK:
		draw_circle(mid, r, fill)
		draw_arc(mid, r - ring * 0.5, 0.0, TAU, 48, ink, ring, true)
		draw_circle(mid + _vec * r * 0.55, r * 0.4, Color(1, 1, 1, 0.5 if _finger == -1 else 0.8))
		return
	draw_circle(mid, r, fill)
	draw_arc(mid, r - ring * 0.5, 0.0, TAU, 48, ink, ring, true)
	var words := KeybindActions.translated(label_for(control_id(), 0))
	var font := get_theme_default_font()
	if font == null or words == "":
		return
	var fs := maxi(8, int(r * 0.42))
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while w > r * 1.7 and fs > 8:
		fs -= 1
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(mid.x - w * 0.5, mid.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
