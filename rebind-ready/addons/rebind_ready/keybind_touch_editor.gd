class_name KeybindTouchEditor
extends Control
## Lets the player move and resize the on-screen touch controls.
##
## Open it over the game (the Controls screen does this from its Touch layout
## row). While it is open the touch controls press nothing. Drag a control to
## move it. Drag the handle on its lower right corner, or pinch with two
## fingers, to resize it. Done keeps the layout and, with a [member save_path],
## writes it to the player's file. Cancel (or the back button) puts the layout
## back as it was. Reset layout puts every control back where the scene put it.

## Sent when the editor closes. [param saved] is true for Done.
signal closed(saved: bool)

## Where Done saves the layout. Empty keeps it in memory only.
@export var save_path := ""

const HANDLE := 48.0  # the corner handle's hit square, in pixels
const TARGET := Vector2(96, 48)  # the smallest button

var _before := {}
var _open := false
var _held: KeybindTouch = null
var _resizing := false
var _finger := -1
var _start_pos := Vector2.ZERO
var _start_middle := Vector2.ZERO
var _start_size := 1.0
var _start_dist := 1.0
var _pinch_finger := -1
var _pinch_pos := Vector2.ZERO
var _pinch_dist := 0.0
var _buttons: HBoxContainer
var _done: Button
var _reset: Button
var _cancel: Button


func _enter_tree() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _buttons == null:
		_build()
	_before = KeybindTouch._layout()
	_open = true
	KeybindTouch.set_editing(true)
	queue_redraw()


func _exit_tree() -> void:
	if _open:
		_open = false
		KeybindTouch.set_editing(false)


func _process(_delta: float) -> void:
	queue_redraw()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.position.y = KeybindTouch.EDGE * 2.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var hint := Label.new()
	hint.text = tr("Drag a control to move it. Drag its corner, or pinch, to resize it.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 320
	box.add_child(hint)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 12)
	box.add_child(_buttons)
	_done = _button(tr("Done"), done)
	_reset = _button(tr("Reset layout"), KeybindTouch.reset_layout)
	_cancel = _button(tr("Cancel"), cancel)


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = text
	b.custom_minimum_size = TARGET
	b.pressed.connect(on_press)
	_buttons.add_child(b)
	return b


## The Done button.
func done_button() -> Button:
	return _done


## The Reset layout button.
func reset_button() -> Button:
	return _reset


## The Cancel button.
func cancel_button() -> Button:
	return _cancel


## Keeps the layout, saves it when there is a [member save_path], and closes.
func done() -> void:
	if not _open:
		return
	_let_go()
	if save_path != "":
		KeybindStore.write_settings(KeybindTouch.settings(), save_path)
	_close(true)


## Puts the layout back as it was when the editor opened, and closes.
func cancel() -> void:
	if not _open:
		return
	_let_go()
	KeybindTouch._restore_layout(_before)
	_close(false)


func _close(saved: bool) -> void:
	_open = false
	KeybindTouch.set_editing(false)
	closed.emit(saved)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func _input(event: InputEvent) -> void:
	if not _open or not is_visible_in_tree():
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == -1:
		return  # a mouse event made from a touch; the touch itself comes too
	if _on_button(event):
		return
	if handle(event):
		get_viewport().set_input_as_handled()


func _on_button(event: InputEvent) -> bool:
	if _held != null:
		return false
	var at := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed:
		at = event.position
	else:
		return false
	for b in [_done, _reset, _cancel]:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().has_point(at):
			return true
	return false


## Takes one touch or mouse event. Returns true when the editor used it.
## A mouse counts as one finger.
func handle(event: InputEvent) -> bool:
	if not _open:
		return false
	var index := 0
	var pos := Vector2.ZERO
	var down := false
	var up := false
	var moved := false
	if event is InputEventScreenTouch:
		index = event.index
		pos = event.position
		down = event.pressed
		up = not event.pressed
	elif event is InputEventScreenDrag:
		index = event.index
		pos = event.position
		moved = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		down = event.pressed
		up = not event.pressed
	elif event is InputEventMouseMotion and _held != null and _finger == 0:
		pos = event.position
		moved = true
	else:
		return false
	if down:
		return _press(index, pos)
	if moved:
		return _drag(index, pos)
	if up:
		return _release(index)
	return false


func _press(index: int, pos: Vector2) -> bool:
	if _held != null:
		if _pinch_finger == -1 and index != _finger:
			_pinch_finger = index
			_pinch_pos = pos
			_pinch_dist = maxf(_start_pos.distance_to(pos), 1.0)
			_start_size = KeybindTouch.control_size(_held.control_id())
			_resizing = false
			return true
		return false
	var picked: KeybindTouch = null
	var on_handle := false
	var shown := _shown_controls()
	for c in shown:
		if _handle_rect(c).has_point(pos):
			picked = c
			on_handle = true
			break
	if picked == null:
		for i in range(shown.size() - 1, -1, -1):
			if shown[i].screen_rect().has_point(pos):
				picked = shown[i]
				break
	if picked == null:
		return false
	_held = picked
	_finger = index
	_resizing = on_handle
	_start_middle = picked.screen_rect().get_center()
	picked.place_at_screen(_start_middle)
	_start_middle = picked.screen_rect().get_center()
	_start_pos = pos
	_start_size = KeybindTouch.control_size(picked.control_id())
	_start_dist = maxf(pos.distance_to(_start_middle), 1.0)
	queue_redraw()
	return true


func _drag(index: int, pos: Vector2) -> bool:
	if _held == null:
		return false
	var id := _held.control_id()
	if _pinch_finger != -1:
		if index == _finger:
			_start_pos = pos
		elif index == _pinch_finger:
			_pinch_pos = pos
		else:
			return false
		KeybindTouch.set_control_size(id, _start_size * _start_pos.distance_to(_pinch_pos) / _pinch_dist)
	elif index != _finger:
		return false
	elif _resizing:
		KeybindTouch.set_control_size(id, _start_size * pos.distance_to(_start_middle) / _start_dist)
	else:
		_held.place_at_screen(_start_middle + pos - _start_pos)
	queue_redraw()
	return true


func _release(index: int) -> bool:
	if _held == null:
		return false
	if index == _pinch_finger:
		_pinch_finger = -1
		# the first finger carries on moving from where it is now
		_start_middle = _held.screen_rect().get_center()
		return true
	if index != _finger:
		return false
	_let_go()
	return true


func _let_go() -> void:
	_held = null
	_finger = -1
	_pinch_finger = -1
	_resizing = false
	queue_redraw()


func _shown_controls() -> Array[KeybindTouch]:
	var out: Array[KeybindTouch] = []
	for c in KeybindTouch.controls():
		if c.is_visible_in_tree():
			out.append(c)
	return out


func _handle_rect(c: KeybindTouch) -> Rect2:
	var corner := c.screen_rect().end
	return Rect2(corner - Vector2.ONE * HANDLE * 0.5, Vector2.ONE * HANDLE)


func _draw() -> void:
	if not _open:
		return
	var inverse := get_global_transform_with_canvas().affine_inverse()
	for c in _shown_controls():
		var r := inverse * c.screen_rect()
		var held := c == _held
		draw_rect(r, Color(1, 1, 1, 0.9 if held else 0.6), false, 3.0 if held else 2.0)
		var h := inverse * _handle_rect(c)
		draw_rect(h.grow(-HANDLE * 0.25), Color(1, 1, 1, 0.9), true)
