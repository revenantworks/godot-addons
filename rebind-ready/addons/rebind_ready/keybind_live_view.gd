class_name KeybindLiveView
extends PanelContainer
## What every action is doing right now, for you while you build the game: one
## line per action with its keys and buttons, lit while it is held, and a strip
## of its last second, so a tap of one frame is easy to see. The first line names
## the device in use, the pad's family and the contexts that are on.
##
##     add_child(KeybindLiveView.new())
##
## It only reads. It takes no input, and it lets the mouse through. A release
## build of your game never shows it: it frees itself there (see debug_only).
## Its words are for you and not for a player, so they are not in the template
## for translators.

## How many samples the strip holds. One is taken each frame it is shown.
const SAMPLES := 60
const _STRIP := Vector2(120, 10)

## Frees the view in a release build. Turn it off only for a test tool of your own.
@export var debug_only: bool = true
## The actions to show; empty is every action of your table.
@export var only: PackedStringArray = []

var _head: Label
var _rows := {}  # action -> {"line": Label, "strip": Strip}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS  # a paused game still shows what is held
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _ready() -> void:
	if debug_only and not OS.is_debug_build():
		queue_free()
		return
	rebuild()


## Reads the action table again. Call it after KeybindActions.configure().
func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows.clear()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_head = _word(box)
	for action in shown_actions():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		var strip := Strip.new()
		strip.custom_minimum_size = _STRIP
		strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(strip)
		_rows[action] = {"line": _word(row), "strip": strip}
	sample()


## The actions the view lists, in the order of your table.
func shown_actions() -> Array[String]:
	var out: Array[String] = []
	for action in KeybindActions.names():
		if (only.is_empty() or only.has(action)) and InputMap.has_action(action):
			out.append(action)
	return out


## The text of one line: the action, whether it is on, and its inputs.
func line_of(action: String) -> String:
	var row: Dictionary = _rows.get(action, {})
	return (row["line"] as Label).text if not row.is_empty() else ""


## The last second of an action, the newest sample last.
func history_of(action: String) -> Array[bool]:
	var row: Dictionary = _rows.get(action, {})
	var out: Array[bool] = []
	if not row.is_empty():
		out.assign((row["strip"] as Strip).seen)
	return out


## Takes one sample. _process does it each frame while the view shows.
func sample() -> void:
	if _head == null:
		return
	var on: Array[String] = []
	for c in KeybindActions.contexts():
		if KeybindActions.context_enabled(c):
			on.append(c)
	_head.text = "%s | pad %d, %s | %s" % [
			String(KeybindDevices.Kind.find_key(KeybindDevices.kind)).to_lower(), KeybindDevices.device,
			String(KeybindActions.PadStyle.find_key(KeybindDevices.family)).to_lower(), ", ".join(on)]
	for action: String in _rows:
		var held := Input.is_action_pressed(action)
		var keys: Array[String] = []
		for token in KeybindActions.tokens_in_map(action):
			keys.append(KeybindActions.label(token))
		var line: Label = _rows[action]["line"]
		line.text = "%s: %s" % [action, ", ".join(keys) if not keys.is_empty() else "nothing bound"]
		line.modulate = Color.WHITE if held else Color(1, 1, 1, 0.6)
		(_rows[action]["strip"] as Strip).add(held)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		sample()


func _word(parent: Node) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## The strip beside an action: a bar for each sample in which it was held.
class Strip:
	extends Control

	var seen: Array[bool] = []

	func add(held: bool) -> void:
		seen.append(held)
		if seen.size() > SAMPLES:
			seen.pop_front()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
		var w := size.x / SAMPLES
		for i in seen.size():
			if seen[i]:
				draw_rect(Rect2((SAMPLES - seen.size() + i) * w, 0, maxf(w, 1.0), size.y), Color(0.34, 0.84, 0.89))
