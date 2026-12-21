extends GutTest
## Hold or toggle: an action the player would have to hold down can be set to
## toggle instead (press once to start, press again to stop). The game asks
## KeybindActions.is_active(action), and the choice is kept in the save file.

const PATH := "user://test_keybind_toggle.cfg"


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func after_each() -> void:
	for action in ["crouch", "zoom_in", "jump", "move_up"]:
		_act(action, false)
	await wait_process_frames(1)
	KeybindActions.set_context_enabled(KeybindActions.CONTEXT_GAMEPLAY, true)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _act(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_held_rows_offer_toggle_and_movement_does_not() -> void:
	assert_true(KeybindActions.can_toggle("crouch"))
	assert_true(KeybindActions.can_toggle("zoom_in"))
	assert_false(KeybindActions.can_toggle("move_up"), "movement stays a hold")
	assert_false(KeybindActions.can_toggle("jump"), "a press is not held")
	assert_false(KeybindActions.can_toggle("no_such_action"))
	assert_true(KeybindActions.toggle_actions().has("crouch"))
	assert_false(KeybindActions.toggle_actions().has("jump"))
	assert_false(KeybindActions.is_toggle("crouch"), "hold is the default")


func test_in_hold_mode_it_is_active_while_held() -> void:
	assert_false(KeybindActions.is_active("crouch"))
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	_act("crouch", false)
	await wait_process_frames(1)
	assert_false(KeybindActions.is_active("crouch"))


func test_in_toggle_mode_one_press_starts_and_the_next_stops() -> void:
	KeybindActions.set_toggle("crouch", true)
	assert_true(KeybindActions.is_toggle("crouch"))
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	_act("crouch", false)
	await wait_process_frames(2)
	assert_true(KeybindActions.is_active("crouch"), "it stays on after the key comes up")
	_act("crouch", true)
	assert_false(KeybindActions.is_active("crouch"), "the next press stops it")
	_act("crouch", false)
	await wait_process_frames(2)
	assert_false(KeybindActions.is_active("crouch"))


func test_asking_twice_in_one_frame_flips_once() -> void:
	KeybindActions.set_toggle("crouch", true)
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	assert_true(KeybindActions.is_active("crouch"), "the same press counts once")
	await wait_process_frames(1)
	assert_true(KeybindActions.is_active("crouch"), "held on, still on")


func test_release_toggles_and_a_mode_change_let_go() -> void:
	KeybindActions.set_toggle("crouch", true)
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	_act("crouch", false)
	await wait_process_frames(1)
	KeybindActions.release_toggles()
	assert_false(KeybindActions.is_active("crouch"), "released")
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	KeybindActions.set_toggle("crouch", false)
	_act("crouch", false)
	await wait_process_frames(1)
	assert_false(KeybindActions.is_active("crouch"), "back to hold, nothing stays on")


func test_an_action_that_cannot_toggle_stays_a_hold() -> void:
	KeybindActions.set_toggle("move_up", true)
	assert_false(KeybindActions.is_toggle("move_up"))
	_act("move_up", true)
	assert_true(KeybindActions.is_active("move_up"))
	_act("move_up", false)
	await wait_process_frames(1)
	assert_false(KeybindActions.is_active("move_up"))


func test_a_context_that_is_off_is_never_active() -> void:
	KeybindActions.set_toggle("crouch", true)
	_act("crouch", true)
	assert_true(KeybindActions.is_active("crouch"))
	_act("crouch", false)
	await wait_process_frames(1)
	KeybindActions.set_context_enabled(KeybindActions.CONTEXT_GAMEPLAY, false)
	assert_false(KeybindActions.is_active("crouch"))
	KeybindActions.set_context_enabled(KeybindActions.CONTEXT_GAMEPLAY, true)
	assert_false(KeybindActions.is_active("crouch"), "it does not come back on by itself")


func test_a_row_can_set_its_own_default_and_bad_fields_are_refused() -> void:
	var row := {"name": "rr_aim", "defaults": ["key:-:%d" % KEY_K], "kind": KeybindActions.HELD, "toggle": true}
	var press := {"name": "rr_dash", "defaults": ["key:-:%d" % KEY_J], "can_toggle": true}
	assert_eq(KeybindActions.configure([row, press]), OK)
	assert_true(KeybindActions.is_toggle("rr_aim"), "the row's default")
	assert_true(KeybindActions.can_toggle("rr_dash"), "a press may offer it too")
	assert_ne(KeybindActions.configure([{"name": "a", "defaults": [], "can_toggle": "yes"}]), OK, "can_toggle is a bool")
	assert_ne(KeybindActions.configure([{"name": "a", "defaults": [], "toggle": 1}]), OK, "toggle is a bool")
	assert_ne(KeybindActions.configure([{"name": "a", "defaults": [], "can_toggle": false, "toggle": true}]), OK,
		"a toggle default needs can_toggle")
	assert_push_error_count(3, "one push_error per refused table")


func test_the_choice_goes_through_the_save_file_and_back() -> void:
	KeybindActions.set_toggle("crouch", true)
	assert_eq(KeybindActions.toggle_settings(), {"toggle/crouch": true, "toggle/zoom_in": false, "toggle/zoom_out": false})
	assert_eq(KeybindStore.save(KeybindStore.from_input_map(), KeybindActions.toggle_settings(), PATH), OK)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	assert_false(KeybindActions.is_toggle("crouch"), "configure starts from the table")
	var loaded := KeybindStore.load(PATH)
	KeybindActions.read_toggles(loaded["settings"])
	assert_true(KeybindActions.is_toggle("crouch"))
	assert_false(KeybindActions.is_toggle("zoom_in"))
	KeybindActions.read_toggles({"toggle/move_up": true, "toggle/zoom_in": "yes", "volume": 3})
	assert_false(KeybindActions.is_toggle("move_up"), "only rows that offer it")
	assert_false(KeybindActions.is_toggle("zoom_in"), "only a bool")
	assert_true(KeybindActions.is_toggle("crouch"), "a missing entry changes nothing")


func _open() -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return s


func test_the_screen_has_a_hold_or_toggle_button_on_rows_that_offer_it() -> void:
	var s: KeybindControls = await _open()
	assert_null(s.mode_button("jump"), "a press has none")
	assert_null(s.mode_button("move_up"), "movement has none")
	var b := s.mode_button("crouch")
	assert_not_null(b)
	assert_eq(b.text, "Hold")
	assert_string_contains(b.tooltip_text, "keep")
	b.grab_focus()
	b.pressed.emit()
	await wait_process_frames(1)
	assert_true(KeybindActions.is_toggle("crouch"))
	b = s.mode_button("crouch")
	assert_eq(b.text, "Toggle")
	assert_string_contains(b.tooltip_text, "press again")
	assert_eq(get_viewport().gui_get_focus_owner(), b, "the focus stays on it")
	assert_eq(KeybindStore.get_setting("toggle/crouch", false, PATH), true, "it is saved")
	assert_eq(KeybindStore.get_setting("toggle/zoom_in", true, PATH), false)
	s.mode_button("crouch").pressed.emit()
	await wait_process_frames(1)
	assert_false(KeybindActions.is_toggle("crouch"))
	assert_eq(KeybindStore.get_setting("toggle/crouch", true, PATH), false, "and saved back")


func test_the_mode_button_comes_before_reset() -> void:
	var s: KeybindControls = await _open()
	var line := s._row_line("crouch")
	assert_eq(line.get_child(-1).get_meta("focus_id"), "crouch/reset", "Reset stays last")
	assert_eq(line.get_child(-2), s.mode_button("crouch"))
