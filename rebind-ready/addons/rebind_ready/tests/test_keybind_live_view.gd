extends GutTest
## The developer's live view (keybind_live_view.gd): it lists the actions with
## their inputs, shows what is held and what was held for one frame, takes no
## input itself, and lists only the actions you ask for.

func after_each() -> void:
	for action in KeybindActions.names():
		if InputMap.has_action(action):
			Input.action_release(action)
	KeybindActions.install()


func _view(only: PackedStringArray = []) -> KeybindLiveView:
	var v := KeybindLiveView.new()
	v.only = only
	add_child_autofree(v)
	v.set_process(false)  # the test takes the samples
	return v


func _table() -> void:
	KeybindActions.install()
	assert_gt(KeybindActions.names().size(), 1, "the default table has two actions to borrow")


func test_it_lists_every_action_with_its_inputs() -> void:
	_table()
	var v := _view()
	assert_eq(v.shown_actions(), KeybindActions.names())
	for action in KeybindActions.names():
		assert_string_starts_with(v.line_of(action), action + ": ")
		for token in KeybindActions.tokens_in_map(action):
			assert_string_contains(v.line_of(action), KeybindActions.label(token))


func test_a_tap_of_one_sample_stays_on_the_strip() -> void:
	_table()
	var v := _view()
	var action: String = KeybindActions.names()[0]
	Input.action_press(action)
	v.sample()
	Input.action_release(action)
	v.sample()
	v.sample()
	var seen := v.history_of(action)
	assert_eq(seen.count(true), 1, "one sample held")
	assert_eq(seen.slice(-3), [true, false, false] as Array[bool])
	for i in KeybindLiveView.SAMPLES + 5:
		v.sample()
	assert_eq(v.history_of(action).size(), KeybindLiveView.SAMPLES, "the strip keeps the last second")
	assert_eq(v.history_of(action).count(true), 0, "and lets the old go")


func test_it_lists_only_what_you_ask_for_and_says_when_nothing_is_bound() -> void:
	_table()
	var action: String = KeybindActions.names()[1]
	InputMap.action_erase_events(action)
	var v := _view([action])
	assert_eq(v.shown_actions(), [action] as Array[String])
	assert_eq(v.line_of(action), action + ": nothing bound")
	assert_eq(v.line_of(KeybindActions.names()[0]), "")


func test_it_takes_no_input_and_shows_while_the_game_is_paused() -> void:
	_table()
	var v := _view()
	assert_eq(v.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(v.process_mode, Node.PROCESS_MODE_ALWAYS)
	for c in v.find_children("*", "Control", true, false):
		assert_eq((c as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, str(c))
		assert_eq((c as Control).focus_mode, Control.FOCUS_NONE, str(c))
