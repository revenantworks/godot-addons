extends GutTest
## KeybindControls: a stick or d-pad that is held moves on from row to row. The
## pushes are made events that go through Input, as a pad's do, and the clock is
## the real one. Upper bounds are wide, for a machine with other work.

const PAUSE := 400
const STEP := 100
const DOWN := JOY_BUTTON_DPAD_DOWN
const UP := JOY_BUTTON_DPAD_UP
const X := JOY_AXIS_LEFT_X
const Y := JOY_AXIS_LEFT_Y

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_screen = KeybindControls.new()
	_screen.save_path = ""
	add_child_autofree(_screen)
	_screen.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	_screen.focus_first()


func after_each() -> void:
	for axis in [X, Y]:
		_axis(axis, 0.0)
	for button in [DOWN, UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]:
		_button(button, false)
	get_window().propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	get_tree().paused = false
	Engine.time_scale = 1.0
	KeybindActions.axis_threshold = KeybindActions.AXIS_THRESHOLD
	await wait_process_frames(1)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, value: float) -> void:
	var push := InputEventJoypadMotion.new()
	push.axis = axis
	push.axis_value = value
	_send(push)


func _button(button: JoyButton, down: bool) -> void:
	var push := InputEventJoypadButton.new()
	push.button_index = button
	push.pressed = down
	_send(push)


func _tap(button: JoyButton) -> void:
	_button(button, true)
	await get_tree().process_frame
	_button(button, false)
	await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _first(action: String) -> Button:
	return _screen.binding_buttons(action)[0]


## The row that has the focus, or the name of the button below the list.
func _row() -> String:
	for action in _screen.visible_actions():
		if _screen.find_child(action, true, false).is_ancestor_of(_focus()):
			return action
	return String(_focus().name) if _focus() != null else ""


## Looks at every frame for `msec`: [[msec since now, what has the focus], ...], one for each change.
func _watch(msec: int, look := Callable()) -> Array:
	var began := Time.get_ticks_msec()
	var was := _focus()
	var seen := []
	while Time.get_ticks_msec() - began < msec:
		await get_tree().process_frame
		if _focus() != was:
			was = _focus()
			seen.append([Time.get_ticks_msec() - began, was])
			if look.is_valid():
				look.call()
	return seen


## Holds the d-pad down until it has moved on by itself.
func _hold_down() -> void:
	_button(DOWN, true)
	var seen := await _watch(PAUSE + 250)
	assert_gt(seen.size(), 0, "it moves on while held")


func _stays(msec: int, why: String) -> void:
	assert_eq((await _watch(msec)).size(), 0, why)


func test_a_held_stick_or_d_pad_takes_a_step_then_waits_then_moves_on() -> void:
	for push: Array in [[func() -> void: _button(DOWN, true), func() -> void: _button(DOWN, false), "d-pad"],
			[func() -> void: _axis(Y, 1.0), func() -> void: _axis(Y, 0.0), "stick"]]:
		_screen.focus_first()
		var from := _focus()
		push[0].call()
		await get_tree().process_frame
		assert_ne(_focus(), from, "%s: the first step comes at once" % push[2])
		var seen := await _watch(1100)
		assert_between(seen.size(), 3, 7, "%s: the steps of the first second" % push[2])
		if seen.is_empty():
			return
		assert_between(seen[0][0], PAUSE - 35, PAUSE + 250, "%s: the pause" % push[2])
		for i in range(1, seen.size()):
			assert_between(seen[i][0] - seen[i - 1][0], STEP - 35, STEP + 250, "%s: step %d" % [push[2], i])
		push[1].call()
		await _stays(PAUSE + 200, "%s: it stops when it goes back" % push[2])


func test_holding_visits_every_row_as_taps_do_shows_it_whole_and_stops_at_both_ends() -> void:
	var scroll := _screen.find_child("List", true, false) as ScrollContainer
	var rows := _screen.visible_actions()
	for start: int in [0, 1]:  # the first column and the second
		for way: JoyButton in [DOWN, UP]:
			var first: String = rows[0] if way == DOWN else rows[-1]
			var last: String = rows[-1] if way == DOWN else rows[0]
			(_screen.binding_buttons(first)[start] as Button).grab_focus()
			await wait_process_frames(2)
			var tapped: Array = [_focus()]  # a row with long names has two lines
			while tapped.size() < 60:
				await _tap(way)
				if _focus() == tapped[-1] or not _row() in rows:
					break
				tapped.append(_focus())
			(_screen.binding_buttons(first)[start] as Button).grab_focus()
			await wait_process_frames(2)
			var hidden := []
			_button(way, true)
			await get_tree().process_frame
			var held: Array = [tapped[0], _focus()]
			var whole := func() -> void:
				var row := _screen.find_child(_row(), true, false) as Control
				if row == null or not scroll.get_global_rect().grow(1.0).encloses(row.get_global_rect()):
					hidden.append(_row())
			for step in await _watch(PAUSE + 150 * tapped.size() + 300, whole):
				held.append(step[1])
			_button(way, false)
			assert_eq(held, tapped, "the same places as with taps, and no further")
			assert_eq(_row(), last)
			assert_eq(hidden, [], "every row is fully visible when it has the focus")
	(_screen.binding_buttons(rows[-1])[0] as Button).grab_focus()
	await wait_process_frames(2)
	_button(DOWN, true)
	await _watch(PAUSE + 500)
	_button(DOWN, false)
	assert_eq(_row(), rows[-1])
	await _tap(DOWN)
	assert_true(_row() in ["ResetAll", "Close"], "a new push goes on below the list, got " + _row())
	_button(UP, true)
	await _watch(PAUSE + 300)
	assert_true(_row() in rows and _row() != rows[-1], "and holding up comes back into it, got " + _row())


func test_left_and_right_move_on_only_inside_the_row() -> void:
	_screen.remove_binding("move_down", 0)  # its "Reset" comes, at the right of every other row
	await wait_process_frames(2)
	for action: String in ["move_up", "move_down", "move_left", "pause"]:
		for way: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
			var from := _first(action) if way == JOY_BUTTON_DPAD_RIGHT else _focus()
			from.grab_focus()
			var tapped: Array = [from]
			while tapped.size() < 9:
				await _tap(way)
				if _focus() == tapped[-1] or _row() != action:
					break
				tapped.append(_focus())
			assert_gt(tapped.size(), 2, action + " has several things side by side")
			from.grab_focus()
			_axis(X, 1.0 if way == JOY_BUTTON_DPAD_RIGHT else -1.0)
			var held: Array = [from, _focus()]
			for step in await _watch(PAUSE + 150 * tapped.size() + 300):
				held.append(step[1])
			_axis(X, 0.0)
			await wait_process_frames(1)
			assert_eq(held, tapped, "%s: as with taps, and it ends with the row" % action)


func test_it_stops_when_the_pad_no_longer_says_so_though_no_release_came() -> void:
	var eats := Eater.new()
	for push: Array in [[func() -> void: _button(DOWN, true), func() -> void: _button(DOWN, false)],
			[func() -> void: _axis(Y, 1.0), func() -> void: _axis(Y, 0.0)]]:
		_screen.focus_first()
		push[0].call()
		assert_gt((await _watch(PAUSE + 250)).size(), 0, "it moves on while held")
		add_child(eats)
		push[1].call()
		remove_child(eats)
		await _stays(PAUSE + 200, "the screen never saw the release")
	eats.free()


## Comes before the screen and keeps every event from it, as a pad that is unplugged does.
class Eater extends Node:
	func _input(_event: InputEvent) -> void:
		get_viewport().set_input_as_handled()


func test_it_stops_when_another_window_comes_in_front() -> void:
	for pair: Array in [[NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_IN],
			[NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]]:
		_screen.focus_first()
		await _hold_down()
		_screen.propagate_notification(pair[0])
		await _stays(PAUSE + 200, "the window is behind")
		_screen.propagate_notification(pair[1])
		await _stays(PAUSE + 200, "a push from before does not start again")
		_button(DOWN, false)
		_screen.propagate_notification(pair[0])
		_button(DOWN, true)
		await get_tree().process_frame
		await _stays(PAUSE + 200, "and none starts while it is behind")
		_screen.propagate_notification(pair[1])
		_button(DOWN, false)
	_screen.focus_first()
	await _hold_down()


func test_it_stops_under_a_dialog_of_the_game() -> void:
	get_window().gui_embed_subwindows = true
	await _hold_down()
	var dialog := AcceptDialog.new()
	add_child_autofree(dialog)
	dialog.popup_centered()
	var row := _row()
	await wait_seconds(0.001 * (PAUSE + 200))
	assert_eq(_row(), row, "the list below the dialog stays")
	dialog.hide()


func test_it_stops_when_the_focus_leaves_the_screen_or_the_screen_goes() -> void:
	var beside := Button.new()
	add_child_autofree(beside)
	await _hold_down()
	beside.grab_focus()
	await _stays(PAUSE + 200, "the game's own button keeps the focus")
	_first("jump").grab_focus()
	await _stays(PAUSE + 200, "the old push does not go on when the focus comes back")
	_button(DOWN, false)
	_first("move_up").grab_focus()
	await _hold_down()
	_screen.hide()
	_screen.show()
	_first("jump").grab_focus()
	await _stays(PAUSE + 200, "hidden and shown again")
	_button(DOWN, false)
	_first("move_up").grab_focus()
	await _hold_down()
	remove_child(_screen)
	add_child(_screen)
	_first("jump").grab_focus()
	await wait_process_frames(2)
	await _stays(PAUSE + 200, "out of the tree and back")


func test_a_stick_held_since_before_the_screen_came_moves_nothing() -> void:
	_screen.hide()
	_axis(Y, 1.0)
	await wait_process_frames(2)
	_screen.show()
	_screen.focus_first()
	await wait_process_frames(2)
	for value in [0.98, 1.0, 0.97]:
		_axis(Y, value)
		await get_tree().process_frame
	await _stays(PAUSE + 200, "it was pushed for the game")


func test_the_first_push_that_brings_the_ring_never_moves_on() -> void:
	for push: Callable in [func() -> void: _button(DOWN, true), func() -> void: _axis(Y, 1.0)]:
		get_viewport().gui_release_focus()
		push.call()
		await wait_process_frames(2)
		assert_eq(_focus(), _first("move_up"))
		await _stays(PAUSE + 300, "held on, it stays at the first row")
		_button(DOWN, false)
		_axis(Y, 0.0)
		await wait_process_frames(1)


func test_a_stick_that_trembles_where_a_push_begins_is_one_step() -> void:
	_axis(Y, 0.52)
	await get_tree().process_frame
	var place := _focus()
	assert_ne(place, _first("move_up") as Control, "one step")
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < PAUSE + 400:
		_axis(Y, 0.48)
		await get_tree().process_frame
		_axis(Y, 0.52)
		await get_tree().process_frame
	assert_eq(_focus(), place, "and no more while it trembles")
	_axis(Y, 0.2)
	_axis(Y, 0.6)
	await get_tree().process_frame
	assert_ne(_focus(), place, "a stick that was back moves again")
	assert_gt((await _watch(PAUSE + 250)).size(), 0, "and on, when held")
	_axis(Y, 0.42)
	await _stays(PAUSE + 200, "it stops as soon as it is less than a push")


func test_two_parts_of_one_push_in_one_frame_are_one_step() -> void:
	await _tap(DOWN)
	var place := _focus()
	_first("move_up").grab_focus()
	for value in [0.3, 0.6, 0.8, 1.0]:
		_axis(Y, value)
	await wait_process_frames(2)
	assert_eq(_focus(), place)


func test_a_stick_held_not_quite_straight_goes_the_way_it_is_pushed_most() -> void:
	_first("move_up").grab_focus()
	for down_first: bool in [true, false]:
		_first("move_up").grab_focus()
		if down_first:
			_axis(Y, 0.95)
		_axis(X, 0.55)
		_axis(Y, 0.95)
		var list := _screen.find_child("move_up", true, false).get_parent() as Control
		var at := _focus().global_position - list.global_position
		var seen := await _watch(PAUSE + 600)
		assert_gt(seen.size(), 2, "it moves on")
		for step in seen:
			var to := (step[1] as Control).global_position - list.global_position
			assert_gt(to.y, at.y, "every step goes down, none to the right")
			at = to
		assert_ne(_row(), "move_up")
		_axis(X, 0.0)
		_axis(Y, 0.0)
		await wait_process_frames(1)


func test_holding_moves_nothing_while_a_key_is_awaited_and_is_not_taken_for_it() -> void:
	var before: Dictionary = _screen.bindings.duplicate(true)
	_axis(Y, 1.0)
	assert_gt((await _watch(PAUSE + 250)).size(), 0, "it moves on while held")
	await _tap(JOY_BUTTON_A)
	assert_true(_screen.is_capturing(), "A, with the stick still held, opens the question for a key")
	var at := _focus()
	for value in [0.98, 1.0, 0.9, 0.4, 0.45, 0.6]:
		_axis(Y, value)
		await get_tree().process_frame
		assert_eq(_focus(), at, "the focus stays at %s" % value)
	await _stays(PAUSE + 200, "the list stays")
	assert_true(_screen.is_capturing(), "the stick that was held is not the answer")
	assert_eq(_screen.bindings, before)
	var row := _row()
	_axis(Y, 0.0)
	_axis(Y, 1.0)
	assert_false(_screen.is_capturing(), "a new push is")
	assert_has(_screen.bindings[row], "axis+:-:%d" % Y)
	var place := _row()
	for value in [0.97, 1.0]:
		_axis(Y, value)
		await get_tree().process_frame
	await _stays(PAUSE + 200, "and that push moves nothing")
	assert_eq(_row(), place)


func test_the_answer_of_a_stick_moves_nothing_whatever_the_threshold() -> void:
	for threshold: float in [0.2, 0.8]:
		KeybindActions.axis_threshold = threshold
		_screen.begin_capture("jump", 0)
		_first("jump").grab_focus()
		for value in [0.1, 0.25, 0.6, 0.7, 0.85, 1.0]:
			_axis(Y, value)
			assert_eq(_row(), "jump", "threshold %s: the focus stays at %s" % [threshold, value])
			await get_tree().process_frame
		assert_false(_screen.is_capturing())
		assert_eq(_screen.bindings["jump"][0], "axis+:-:%d" % Y, str(threshold))
		await _stays(PAUSE + 200, "threshold %s: the push is used up" % threshold)
		assert_eq(_row(), "jump", str(threshold))
		_axis(Y, 0.0)
		await wait_process_frames(1)
		_axis(Y, 1.0)
		await get_tree().process_frame
		assert_ne(_row(), "jump", "the next one moves")
		_axis(Y, 0.0)
		await wait_process_frames(1)


func test_nothing_that_is_held_answers_reset_all() -> void:
	_screen.remove_binding("jump", 0)
	var mine: Dictionary = _screen.bindings.duplicate(true)
	(_screen.find_child("ResetAll", true, false) as Button).grab_focus()
	_button(JOY_BUTTON_DPAD_RIGHT, true)
	await wait_process_frames(1)
	(_screen.find_child("ResetAll", true, false) as Button).grab_focus()
	_button(JOY_BUTTON_A, true)
	await get_tree().process_frame
	assert_eq(_row(), "KeepKeys", "the question, and the keys are kept")
	await _stays(PAUSE + 400, "right and A held")
	assert_eq(_screen.bindings, mine)
	_button(JOY_BUTTON_DPAD_RIGHT, false)
	for way: JoyButton in [UP, DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		(_screen.find_child("KeepKeys", true, false) as Button).grab_focus()
		_button(way, true)
		await get_tree().process_frame
		await _stays(PAUSE + 200, "one step at most while the question stands")
		_button(way, false)
	assert_eq(_screen.bindings, mine)


func test_a_held_a_presses_once() -> void:
	watch_signals(_screen)
	_first("jump").pressed.connect(func() -> void: _screen.set_meta("presses", int(_screen.get_meta("presses", 0)) + 1))
	_first("jump").grab_focus()
	_button(JOY_BUTTON_A, true)
	await wait_seconds(0.001 * (PAUSE + 300))
	assert_eq(_screen.get_meta("presses", 0), 1)
	assert_true(_screen.is_capturing(), "and it is not the answer")


func test_a_held_arrow_of_a_keyboard_moves_with_the_systems_repeat_and_no_faster() -> void:
	var tapped: Array = []
	for i in 4:
		await _tap(DOWN)
		tapped.append(_focus())
	_first("move_up").grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_DOWN
	key.physical_keycode = KEY_DOWN
	key.pressed = true
	_send(key)
	await wait_process_frames(1)
	assert_eq(_focus(), tapped[0])
	await _stays(PAUSE + 300, "nothing without the system's repeat")
	for i in 3:
		var echo := key.duplicate() as InputEventKey
		echo.echo = true
		_send(echo)
		await wait_process_frames(2)
	assert_eq(_focus(), tapped[3], "one step for each")
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	_send(up)


func test_a_button_of_the_game_beside_the_screen_gets_no_steps() -> void:
	_screen.hide()
	var menu := VBoxContainer.new()
	add_child_autofree(menu)
	for i in 6:
		var b := Button.new()
		b.text = str(i)
		menu.add_child(b)
	_screen.show()
	_screen.position = Vector2(300, 0)
	await wait_process_frames(2)
	(menu.get_child(0) as Button).grab_focus()
	for push: Callable in [func() -> void: _button(DOWN, true), func() -> void: _axis(Y, 1.0)]:
		push.call()
		await get_tree().process_frame
		await _stays(PAUSE + 200, "the game's menu is moved by Godot alone")
		_button(DOWN, false)
		_axis(Y, 0.0)
		await wait_process_frames(1)
	assert_eq(_focus(), menu.get_child(2), "one step for each push")


func test_it_moves_on_in_a_paused_and_in_a_slowed_game() -> void:
	_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Engine.time_scale = 0.01
	_button(DOWN, true)
	await get_tree().process_frame
	assert_between((await _watch(1100)).size(), 3, 7)


func test_an_idle_screen_costs_nothing() -> void:
	var holding := _screen.find_child("Holding", true, false)
	await wait_process_frames(2)
	assert_not_null(holding)
	if holding != null:
		assert_false(holding.is_processing())
		_button(DOWN, true)
		assert_true(holding.is_processing())
		_button(DOWN, false)
		await wait_process_frames(2)
		assert_false(holding.is_processing())
		_screen.hide()
		_button(DOWN, true)
		assert_false(holding.is_processing(), "nor does a hidden one while the game is played")
