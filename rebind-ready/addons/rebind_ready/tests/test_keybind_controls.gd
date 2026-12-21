extends GutTest
## KeybindControls: the ready-made screen, driven by synthetic events.

const PATH := "user://test_keybind_controls.cfg"

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	add_child_autofree(_screen)


func after_each() -> void:
	KeybindSettings.set_swap_confirm(false)
	# The screen rebuilds its rows with queue_free; let those frees land so
	# they are not counted as orphans.
	await wait_process_frames(1)
	KeybindAtomicFile.held_seam = Callable()
	KeybindControls.Saver.stop_trying(PATH)
	_clear()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _key(code: Key, ctrl := false, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.ctrl_pressed = ctrl
	ev.pressed = pressed
	return ev


func _row(action: String) -> HBoxContainer:
	return _screen.find_child(action, true, false) as HBoxContainer


func _row_label(action: String) -> String:
	return (_row(action).get_child(0) as Label).text


func test_one_row_per_action_and_dev_rows_hidden() -> void:
	var shown := _screen.visible_actions()
	assert_eq(shown.size(), KeybindActions.names().size() - 1, "every row but the dev_only one")
	assert_false(shown.has("debug_overlay"))
	for action in shown:
		assert_not_null(_row(action), "a row for %s" % action)
	assert_eq(_screen.binding_buttons("move_up").size(), 3, "W, Up and the stick")
	assert_eq((_screen.binding_buttons("move_up")[0] as Button).text, "W")
	assert_eq((_screen.binding_buttons("move_up")[2] as Button).text, "Left Stick Up")


func test_show_dev_rows_lists_them() -> void:
	var s := KeybindControls.new()
	s.show_dev_rows = true
	s.save_path = ""
	add_child_autofree(s)
	assert_true(s.visible_actions().has("debug_overlay"))


func test_capture_rebinds_saves_and_updates_the_inputmap() -> void:
	watch_signals(_screen)
	_screen.begin_capture("jump", 0)
	assert_true(_screen.is_capturing())
	assert_eq((_screen.binding_buttons("jump")[0] as Button).text, KeybindControls.CAPTURE_TEXT)
	assert_true(_screen.capture_event(_key(KEY_J)))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_J, "joy:-:%d" % JOY_BUTTON_A])
	assert_true(InputMap.action_has_event("jump", KeybindActions.decode("key:-:%d" % KEY_J)), "live at once")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], ["key:-:%d" % KEY_J, "joy:-:%d" % JOY_BUTTON_A],
			"and saved")
	assert_signal_emitted(_screen, "bindings_changed")
	assert_eq(_row_label("jump"), "Jump *", "a changed row is marked")


func test_capture_ignores_releases_and_lone_modifiers_then_takes_the_chord() -> void:
	_screen.begin_capture("quick_save", 0)
	assert_false(_screen.capture_event(_key(KEY_CTRL, true)), "Ctrl alone waits")
	assert_false(_screen.capture_event(_key(KEY_S, true, false)), "a release waits")
	assert_true(_screen.is_capturing())
	assert_true(_screen.capture_event(_key(KEY_S, true)))
	assert_eq(_screen.bindings["quick_save"], ["key:C:%d" % KEY_S])


func test_capture_of_a_taken_key_moves_it_and_says_so() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_E, "joy:-:%d" % JOY_BUTTON_A])
	assert_eq(_screen.bindings["interact"], ["joy:-:%d" % JOY_BUTTON_X], "interact lost E")
	assert_eq(_screen.status_text, "E moved from Interact to Jump.")
	assert_eq(_row_label("interact"), "Interact *")
	_screen.remove_binding("interact", 0)
	assert_eq(_row_label("interact"), "Interact (unbound)")


const ESC_ASKS := "Use Esc for Jump? Press Enter to use it, or Esc again to cancel."


func test_esc_asks_first_and_esc_again_cancels() -> void:
	var before: Dictionary = _screen.bindings.duplicate(true)
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)))
	assert_true(_screen.is_capturing(), "the first Esc only asks")
	assert_eq(_screen.status_text, ESC_ASKS)
	assert_eq(_screen.bindings, before)
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings, before)
	assert_eq(_screen.status_text, "Cancelled. Jump hasn't changed.")


func test_enter_after_esc_keeps_pause_its_only_key() -> void:
	KeybindDevices.use(KeybindDevices.Kind.KEYBOARD_MOUSE, KeybindActions.PadStyle.XBOX)
	var before: Dictionary = _screen.bindings.duplicate(true)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_true(_screen.capture_event(_key(KEY_ENTER)))
	assert_eq(_screen.bindings, before, "Esc is Pause's only key, and the guard keeps it")
	assert_eq(_screen.status_text, "Pause menu needs at least one key or mouse button, so nothing changed.")


func test_enter_after_esc_binds_esc() -> void:
	_screen.guard = KeybindControls.Guard.OFF
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_true(_screen.capture_event(_key(KEY_ENTER)))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings["jump"][0], "key:-:%d" % KEY_ESCAPE)
	_screen.begin_capture("interact", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_true(_screen.capture_event(_key(KEY_KP_ENTER)), "the keypad's Enter too")
	assert_eq(_screen.bindings["interact"][0], "key:-:%d" % KEY_ESCAPE)
	assert_false(_screen.bindings["jump"].has("key:-:%d" % KEY_ESCAPE), "Esc moved from Jump, as any key does")


func test_another_key_after_esc_is_bound_as_usual() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_true(_screen.capture_event(_key(KEY_E)))
	assert_eq(_screen.bindings["jump"][0], "key:-:%d" % KEY_E)
	assert_eq(_screen.status_text, "E moved from Interact to Jump.")
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ENTER))
	assert_eq(_screen.bindings["jump"][0], "key:-:%d" % KEY_ENTER, "Enter binds when Esc did not come first")


func test_the_question_ends_with_the_capture() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	_screen.cancel_capture()
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ENTER))
	assert_eq(_screen.bindings["jump"][0], "key:-:%d" % KEY_ENTER, "a new capture does not remember the old Esc")


func test_the_countdown_keeps_the_question_on_the_screen() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	_screen._second_passed()
	assert_string_starts_with(_screen.status_text, ESC_ASKS)
	_screen.cancel_capture()


func test_esc_closes_the_screen_when_it_waits_for_nothing() -> void:
	watch_signals(_screen)
	_screen._input(_key(KEY_ESCAPE))
	assert_signal_emit_count(_screen, "closed", 1)


func test_esc_answers_a_wait_before_it_closes() -> void:
	watch_signals(_screen)
	_screen.begin_capture("jump", 0)
	_screen._input(_key(KEY_ESCAPE))
	_screen._input(_key(KEY_ESCAPE))
	assert_false(_screen.is_capturing())
	assert_signal_not_emitted(_screen, "closed", "the question, then the cancel")
	_screen._input(_key(KEY_ESCAPE))
	assert_signal_emitted(_screen, "closed")


func test_esc_leaves_the_screen_open_when_the_game_says_so() -> void:
	_screen.esc_closes = false
	watch_signals(_screen)
	_screen._input(_key(KEY_ESCAPE))
	assert_signal_not_emitted(_screen, "closed")


func test_esc_cancels_at_once_when_the_game_says_so() -> void:
	_screen.esc_asks = false
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)))
	assert_false(_screen.is_capturing())
	_screen.esc_asks = true


func test_esc_cancels_and_changes_nothing() -> void:
	var before: Dictionary = _screen.bindings.duplicate(true)
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)))
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings, before)
	assert_false(FileAccess.file_exists(PATH), "nothing saved")
	assert_eq((_screen.binding_buttons("jump")[0] as Button).text, "Space", "the button reads its key again")


func test_capture_through_input_marks_the_event_handled() -> void:
	_screen.begin_capture("crouch", 0)
	Input.parse_input_event(_key(KEY_X))
	Input.flush_buffered_events()
	assert_eq(_screen.bindings["crouch"], ["key:-:%d" % KEY_X, "joy:-:%d" % JOY_BUTTON_B], "the screen's _input took it")


func test_a_rebind_completes_while_the_game_is_paused() -> void:
	# Under a node that stops in a pause, as a game's own UI would be.
	var game := Node.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(game)
	var screen := KeybindControls.new()
	screen.save_path = PATH
	game.add_child(screen)
	assert_eq(screen.process_mode, Node.PROCESS_MODE_ALWAYS, "the screen runs in a pause by itself")
	get_tree().paused = true
	assert_true(screen.can_process(), "it still runs")
	(screen.binding_buttons("crouch")[0] as Button).pressed.emit()
	assert_true(screen.is_capturing(), "a click starts the capture")
	await wait_process_frames(2)
	assert_true(screen.is_capturing(), "and it waits, also while paused")
	Input.parse_input_event(_key(KEY_X))
	Input.flush_buffered_events()
	var crouch: Array = screen.bindings["crouch"]
	var saved: Array = KeybindStore.load(PATH, false)["bindings"].get("crouch", [])
	get_tree().paused = false
	assert_eq(crouch, ["key:-:%d" % KEY_X, "joy:-:%d" % JOY_BUTTON_B], "the key went in while paused")
	assert_true(InputMap.action_has_event("crouch", KeybindActions.decode("key:-:%d" % KEY_X)), "live at once")
	assert_eq(saved, crouch, "and saved")


func test_a_process_mode_you_set_stays() -> void:
	var screen := KeybindControls.new()
	screen.process_mode = Node.PROCESS_MODE_PAUSABLE
	screen.save_path = ""
	add_child_autofree(screen)
	assert_eq(screen.process_mode, Node.PROCESS_MODE_PAUSABLE)
	var p := KeybindPrompt.new()
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS, "a prompt follows the device in a pause too")
	p.free()


func test_a_reserved_key_is_refused_with_a_notice() -> void:
	KeybindActions.reserved = ["key:-:%d" % KEY_F12]
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_F12)))
	assert_eq(_screen.bindings["jump"], KeybindActions.defaults_for("jump"), "unchanged")
	assert_eq(_screen.status_text, "You can't use F12 here.")


func test_add_button_appends_and_disappears_at_the_cap() -> void:
	assert_true(_screen.has_add_button("jump"))
	assert_false(_screen.has_add_button("zoom_in"), "zoom_in ships at the cap")
	_screen.begin_capture("jump", 2)
	_screen.capture_event(_key(KEY_J))
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_SPACE, "joy:-:%d" % JOY_BUTTON_A, "key:-:%d" % KEY_J],
			"a third binding")
	assert_eq(_screen.binding_buttons("jump").size(), 3)


func test_remove_reset_and_reset_all() -> void:
	_screen.remove_binding("move_up", 0)
	assert_eq(_screen.bindings["move_up"], ["key:-:%d" % KEY_UP, "axis-:-:%d" % JOY_AXIS_LEFT_Y])
	assert_false((_row("move_up").get_child(_row("move_up").get_child_count() - 1) as Button).disabled,
			"Reset is live on a changed row")
	_screen.reset_action("move_up")
	assert_eq(_screen.bindings["move_up"], KeybindActions.defaults_for("move_up"))
	assert_true((_row("move_up").get_child(_row("move_up").get_child_count() - 1) as Button).disabled,
			"and off at the default")
	_screen.remove_binding("jump", 0)
	_screen.remove_binding("pause", 0)
	_screen.reset_all()
	assert_eq(_screen.bindings, KeybindStore.reset_all())
	assert_eq(_screen.status_text, "All your controls are back to their defaults.")


func test_right_click_removes_a_binding() -> void:
	var button := _screen.binding_buttons("attack")[0] as Button
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	button.gui_input.emit(click)
	assert_eq(_screen.bindings["attack"], ["axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT])


func test_delete_or_the_pads_top_button_removes_a_binding() -> void:
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	(_screen.binding_buttons("crouch")[1] as Button).gui_input.emit(y)
	assert_eq(_screen.bindings["crouch"], ["key:-:%d" % KEY_C], "Y removed B")
	(_screen.binding_buttons("crouch")[0] as Button).gui_input.emit(_key(KEY_DELETE))
	assert_eq(_screen.bindings["crouch"], [], "Delete removed C")
	assert_false(KeybindControls.is_remove_event(_key(KEY_DELETE, false, false)), "control: a release is not")
	assert_false(KeybindControls.is_remove_event(_key(KEY_X)), "control: X is not")


func test_capture_takes_a_pad_button_or_a_pushed_stick() -> void:
	_screen.begin_capture("interact", 1)
	var b := InputEventJoypadButton.new()
	b.device = 3
	b.button_index = JOY_BUTTON_RIGHT_SHOULDER
	b.pressed = true
	assert_true(_screen.capture_event(b))
	assert_eq(_screen.bindings["interact"], ["key:-:%d" % KEY_E, "joy:-:%d" % JOY_BUTTON_RIGHT_SHOULDER])
	assert_eq((_screen.binding_buttons("interact")[1] as Button).text, "RB")
	_screen.begin_capture("crouch", 0)
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_RIGHT_Y
	m.axis_value = 0.2
	assert_false(_screen.capture_event(m), "a stick near rest waits")
	m.axis_value = 0.9
	assert_true(_screen.capture_event(m))
	assert_eq(_screen.bindings["crouch"], ["axis+:-:%d" % JOY_AXIS_RIGHT_Y, "joy:-:%d" % JOY_BUTTON_B])


func test_a_pad_button_moves_like_a_key() -> void:
	_screen.begin_capture("crouch", 1)
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	_screen.capture_event(a)
	assert_eq(_screen.bindings["crouch"], ["key:-:%d" % KEY_C, "joy:-:%d" % JOY_BUTTON_A])
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_SPACE], "jump lost A")
	assert_eq(_screen.status_text, "A moved from Jump to Crouch.")


func test_focus_stays_on_the_binding_you_changed() -> void:
	assert_true(_screen.focus_first(), "a pad can start on the first binding")
	assert_eq(get_viewport().gui_get_focus_owner(), _screen.binding_buttons("move_up")[0])
	var jump_pad := _screen.binding_buttons("jump")[1] as Button
	jump_pad.grab_focus()
	_screen.begin_capture("jump", 1)
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	_screen.capture_event(rb)
	var focused := get_viewport().gui_get_focus_owner()
	assert_eq(focused, _screen.binding_buttons("jump")[1], "the rebuilt button has the focus")
	assert_eq((focused as Button).text, "RB")
	_screen.remove_binding("jump", 1)
	assert_true(_row("jump").is_ancestor_of(get_viewport().gui_get_focus_owner()),
			"after a remove the focus stays in the row")


func test_an_empty_save_path_writes_nothing() -> void:
	_screen.save_path = ""
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_J))
	assert_true(InputMap.action_has_event("jump", KeybindActions.decode("key:-:%d" % KEY_J)), "live still")
	assert_false(FileAccess.file_exists(PATH), "no file")


func test_close_cancels_a_capture_and_emits_closed() -> void:
	watch_signals(_screen)
	_screen.begin_capture("jump", 0)
	(_screen.find_child("Close", true, false) as Button).pressed.emit()
	assert_false(_screen.is_capturing())
	assert_signal_emitted(_screen, "closed")


func test_refresh_reads_the_live_inputmap() -> void:
	var custom := KeybindStore.reset_all()
	custom["interact"] = ["key:-:%d" % KEY_G]
	KeybindStore.apply(custom)
	_screen.refresh()
	assert_eq(_screen.bindings["interact"], ["key:-:%d" % KEY_G])
	assert_eq((_screen.binding_buttons("interact")[0] as Button).text, "G")


func test_row_state_and_binding_text() -> void:
	var b := KeybindStore.reset_all()
	assert_eq(KeybindControls.row_state(b, "jump"), "")
	b["jump"] = []
	assert_eq(KeybindControls.row_state(b, "jump"), "unbound")
	b["jump"] = ["key:-:%d" % KEY_J]
	assert_eq(KeybindControls.row_state(b, "jump"), "changed")
	assert_eq(KeybindControls.binding_text("mouse:-:1"), "Left Mouse")
	assert_eq(KeybindControls.binding_text("key:C:%d" % KEY_S), "Ctrl+S")
	assert_eq(KeybindControls.binding_text("joy:-:%d" % JOY_BUTTON_START), "Start")


# --- a save that does not work -----------------------------------------------

func _shown() -> String:
	return _screen._status.text


func test_a_failed_save_is_on_the_screen_and_is_tried_again() -> void:
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_G))
	assert_true(_screen.save_failed)
	assert_string_contains(_shown(), KeybindControls.SAVE_FAILED_TEXT)
	assert_eq(_screen.bindings["jump"][0], "key:-:71", "the key works meanwhile")
	_screen.begin_capture("attack", 0)
	assert_string_contains(_shown(), KeybindControls.SAVE_FAILED_TEXT, "no other notice hides it")
	_screen.cancel_capture()
	KeybindAtomicFile.held_seam = Callable()
	(KeybindControls.Saver._for[PATH] as Timer).timeout.emit()
	assert_false(_screen.save_failed)
	assert_false(KeybindControls.Saver._for.has(PATH), "it does not try for ever")
	assert_eq(_shown(), KeybindControls.SAVED_TEXT)
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"][0], "key:-:71")


func _change_a_held_file() -> void:
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_G))
	assert_true(_screen.save_failed)


## The real seconds from `began` until the player's key is in the file (at most 6).
func _seconds_until_saved(began: int) -> float:
	while Time.get_ticks_msec() - began < 6000 and not FileAccess.get_file_as_string(PATH).contains("key:-:71"):
		await get_tree().process_frame
	return (Time.get_ticks_msec() - began) / 1000.0


func test_it_tries_again_every_two_real_seconds_also_while_the_game_is_paused_or_slowed() -> void:
	_change_a_held_file()
	var began := Time.get_ticks_msec()
	get_tree().paused = true
	Engine.time_scale = 0.1
	while Time.get_ticks_msec() - began < 2500:
		await get_tree().process_frame
	assert_true(_screen.save_failed, "the first new try found it still held")
	KeybindAtomicFile.held_seam = Callable()
	var seconds: float = await _seconds_until_saved(began)
	get_tree().paused = false
	Engine.time_scale = 1.0
	# A slow frame before the first wait counts for the timer, so it can be early.
	assert_between(seconds, 3.4, 4.8, "the second new try")
	assert_false(_screen.save_failed)


func test_it_keeps_trying_after_the_screen_was_closed_and_freed() -> void:
	_change_a_held_file()
	_screen.closed.connect(_screen.queue_free)
	_screen._close.pressed.emit()
	await wait_process_frames(2)
	assert_false(is_instance_valid(_screen))
	var began := Time.get_ticks_msec()
	KeybindAtomicFile.held_seam = Callable()
	var seconds: float = await _seconds_until_saved(began)
	assert_lt(seconds, 3.0, "no screen is open")
	var found := KeybindStore.load(PATH)
	assert_eq(found["bindings"]["jump"][0], "key:-:71")
	assert_eq(found["warnings"], [], "all is well, so nothing is said")


func test_the_next_screen_says_that_a_change_is_not_saved_yet() -> void:
	_change_a_held_file()
	_screen.free()
	var next := KeybindControls.new()
	next.save_path = PATH
	add_child_autofree(next)
	await wait_process_frames(2)
	assert_true(next.save_failed)
	assert_string_contains(next._status.text, KeybindControls.SAVE_FAILED_TEXT)
	assert_eq(next.bindings["jump"][0], "key:-:71")
	var began := Time.get_ticks_msec()
	KeybindAtomicFile.held_seam = Callable()
	assert_lt(await _seconds_until_saved(began), 3.0)
	assert_false(next.save_failed)
	assert_eq(next._status.text, KeybindControls.SAVED_TEXT)


func test_the_screen_says_that_another_copy_of_the_game_changed_keys() -> void:
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	KeybindStore.load(PATH)
	var other := KeybindStore.reset_all()
	other["interact"] = ["key:-:72"]
	assert_eq(KeybindStore.save(other, {}, PATH + "2"), OK)
	DirAccess.remove_absolute(PATH)
	assert_eq(DirAccess.rename_absolute(PATH + "2", PATH), OK)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_G))
	await wait_process_frames(2)
	assert_string_contains(_screen._status.text, KeybindStore.OTHER_GAME_NOTICE)


func test_a_held_file_gives_its_keys_back_after_the_screen_was_freed() -> void:
	var in_file := KeybindStore.reset_all()
	in_file["interact"] = ["key:-:72"]
	assert_eq(KeybindStore.save(in_file, {}, PATH), OK)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	KeybindStore.apply(KeybindStore.load(PATH)["bindings"])
	_screen.refresh()
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_G))
	_screen.free()
	KeybindAtomicFile.held_seam = Callable()
	assert_lt(await _seconds_until_saved(Time.get_ticks_msec()), 3.0)
	assert_true(InputMap.event_is_action(_key(KEY_H), "interact"), "the file's own key works in the game")
	assert_true(InputMap.event_is_action(_key(KEY_G), "jump"), "the player's change too")


func test_a_file_held_at_the_start_gives_its_keys_back_once_it_is_free() -> void:
	var in_file := KeybindStore.reset_all()
	in_file["interact"] = ["key:-:72"]
	assert_eq(KeybindStore.save(in_file, {}, PATH), OK)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	KeybindStore.apply(KeybindStore.load(PATH)["bindings"])
	_screen.refresh()
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_G))
	assert_true(_screen.save_failed)
	KeybindAtomicFile.held_seam = Callable()
	assert_eq(_screen.retry_save(), OK)
	assert_eq(_screen.bindings["interact"], ["key:-:72"], "the file's own key")
	assert_eq(_screen.bindings["jump"][0], "key:-:71", "the player's change")
	assert_true(InputMap.event_is_action(_key(KEY_H), "interact"), "both work in the game")


func test_the_screen_shows_by_itself_that_the_last_good_keys_were_loaded() -> void:
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	DirAccess.remove_absolute(PATH)
	_screen.hide()
	KeybindStore.load(PATH)
	KeybindStore.load(PATH)  # the game was started again
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	s.hide()
	await wait_process_frames(2)
	assert_eq(KeybindStore.load(PATH)["warnings"].size(), 1, "a hidden screen told nobody")
	s.show()
	await wait_process_frames(2)
	assert_eq(s._status.text, KeybindStore.LAST_GOOD_NOTICE)
	assert_eq(KeybindStore.load(PATH)["warnings"], [], "the player has read it")


func test_a_newer_file_is_not_saved_over_and_the_screen_says_why() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("[meta]\n\nversion=5\n")
	f.close()
	_screen.reset_all()
	assert_string_contains(_shown(), KeybindControls.NOT_SAVED_TEXT)
	assert_false(KeybindControls.Saver._for.has(PATH), "trying again would not help")
	assert_string_contains(FileAccess.get_file_as_string(PATH), "version=5")


# --- Shift, Ctrl, Alt and Meta alone -----------------------------------------

func _mod(code: Key, location: KeyLocation, pressed := true) -> InputEventKey:
	var ev := _key(code, false, pressed)
	ev.location = location
	return ev


func test_shift_alone_is_taken_when_it_is_let_go() -> void:
	_screen.begin_capture("crouch", 0)
	assert_false(_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT)), "down: it may become a chord")
	assert_true(_screen.is_capturing())
	assert_true(_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT, false)))
	assert_eq(_screen.bindings["crouch"][0], "modL:-:%d" % KEY_SHIFT)
	assert_eq((_screen.binding_buttons("crouch")[0] as Button).text, "Left Shift")
	assert_eq(KeybindStore.load(PATH)["bindings"]["crouch"][0], "modL:-:%d" % KEY_SHIFT, "saved and read back")


func test_ctrl_alt_and_meta_alone_are_taken_too() -> void:
	for code: Key in [KEY_CTRL, KEY_ALT, KEY_META]:
		_screen.begin_capture("crouch", 0)
		_screen.capture_event(_mod(code, KEY_LOCATION_LEFT))
		assert_true(_screen.capture_event(_mod(code, KEY_LOCATION_LEFT, false)), OS.get_keycode_string(code))
		assert_eq(_screen.bindings["crouch"][0], "modL:-:%d" % code)


func test_shift_with_another_key_is_still_a_chord() -> void:
	_screen.begin_capture("quick_save", 0)
	_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT))
	var s := _key(KEY_S)
	s.shift_pressed = true
	assert_true(_screen.capture_event(s))
	assert_eq(_screen.bindings["quick_save"], ["key:S:%d" % KEY_S])
	_screen.begin_capture("quick_load", 0)
	assert_false(_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT, false)), "the old Shift coming up binds nothing")
	assert_true(_screen.is_capturing())


func test_two_modifiers_together_bind_nothing_and_it_waits_on() -> void:
	_screen.begin_capture("crouch", 0)
	_screen.capture_event(_mod(KEY_CTRL, KEY_LOCATION_LEFT))
	_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT))
	assert_false(_screen.capture_event(_mod(KEY_SHIFT, KEY_LOCATION_LEFT, false)))
	assert_false(_screen.capture_event(_mod(KEY_CTRL, KEY_LOCATION_LEFT, false)))
	assert_true(_screen.is_capturing())
	_screen.capture_event(_mod(KEY_CTRL, KEY_LOCATION_RIGHT))
	assert_true(_screen.capture_event(_mod(KEY_CTRL, KEY_LOCATION_RIGHT, false)), "the next one alone counts")
	assert_eq(_screen.bindings["crouch"][0], "modR:-:%d" % KEY_CTRL)


# --- a capture ends by itself, and Close works during one --------------------

func _tick(times: int) -> void:
	for i in times:
		(_screen.get_node("Countdown") as Timer).timeout.emit()


func _click(at: Vector2) -> void:
	_mouse(at, true)
	_mouse(at, false)


func _mouse(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	_screen.get_viewport().push_input(ev, true)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		_screen.get_viewport().push_input(ev, true)
	await wait_process_frames(1)


func test_a_capture_counts_down_where_the_player_sees_it_and_then_ends() -> void:
	var before := _screen.bindings.duplicate(true)
	_screen.begin_capture("jump", 0)
	assert_string_contains(_shown(), "6")
	var timer := _screen.get_node("Countdown") as Timer
	assert_false(timer.is_stopped())
	assert_eq(timer.wait_time, 1.0)
	_tick(1)
	assert_string_contains(_shown(), "5")
	_tick(4)
	assert_true(_screen.is_capturing())
	_tick(1)
	assert_false(_screen.is_capturing())
	assert_true(timer.is_stopped())
	assert_eq(_screen.bindings, before, "nothing changed")
	assert_eq((_screen.binding_buttons("jump")[0] as Button).text, "Space")
	assert_string_contains(_shown(), "Jump", "and the screen says so")


func test_a_key_in_time_stops_the_countdown_and_the_next_one_starts_anew() -> void:
	_screen.begin_capture("jump", 0)
	_tick(5)
	_screen.capture_event(_key(KEY_J))
	assert_true((_screen.get_node("Countdown") as Timer).is_stopped())
	_screen.begin_capture("jump", 0)
	_tick(5)
	assert_true(_screen.is_capturing(), "six new seconds")
	_screen.capture_seconds = 0
	_screen.begin_capture("jump", 0)
	assert_true((_screen.get_node("Countdown") as Timer).is_stopped(), "0 is no limit")
	assert_true(_screen.is_capturing())


func test_a_click_on_close_during_a_capture_closes_and_binds_nothing() -> void:
	var window := SubViewport.new()  # nothing of the test runner lies over it
	window.size = Vector2i(800, 600)
	add_child_autofree(window)
	_screen.reparent(window)
	await wait_process_frames(2)
	var close := _screen.find_child("Close", true, false) as Button
	var before := _screen.bindings.duplicate(true)
	watch_signals(_screen)
	_screen.begin_capture("jump", 0)
	_click(close.get_global_rect().get_center())
	assert_eq(_screen.bindings, before)
	assert_false(_screen.is_capturing())
	assert_signal_emitted(_screen, "closed")
	_screen.begin_capture("jump", 0)
	_click(_row("pause").get_global_rect().position + Vector2(2, 2))
	assert_eq(_screen.bindings["jump"][0], "mouse:-:1", "anywhere else a click is a binding")


func test_a_screen_that_is_hidden_stops_waiting() -> void:
	_screen.begin_capture("jump", 0)
	_screen.hide()
	assert_false(_screen.is_capturing())


func test_a_player_with_only_a_pad_can_change_wait_remove_and_close() -> void:
	watch_signals(_screen)
	await wait_process_frames(2)
	_screen.focus_first()
	await _pad(JOY_BUTTON_A)
	assert_true(_screen.is_capturing(), "A opens the first binding")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(_screen.bindings["move_up"][0], "joy:-:%d" % JOY_BUTTON_RIGHT_SHOULDER)
	await _pad(JOY_BUTTON_A)
	assert_true(_screen.is_capturing(), "the focus stayed on it")
	_tick(6)
	assert_false(_screen.is_capturing(), "no Esc needed")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_Y)
	assert_eq(_screen.bindings["move_up"].size(), 2, "Y removed the second one")
	var last := KeybindActions.names()[-1] if _screen.show_dev_rows else _screen.visible_actions()[-1]
	(_screen.binding_buttons(last)[0] as Button).grab_focus()
	await wait_process_frames(2)
	var scroll := _screen.find_child("List", true, false) as ScrollContainer
	assert_true(scroll.get_global_rect().encloses(_row(last).get_global_rect()), "the list follows the focus")
	for i in 10:
		if get_viewport().gui_get_focus_owner().name == "Close":
			break
		await _pad(JOY_BUTTON_DPAD_DOWN if i < 2 else JOY_BUTTON_DPAD_RIGHT)
	assert_eq(String(get_viewport().gui_get_focus_owner().name), "Close")
	await _pad(JOY_BUTTON_A)
	assert_signal_emitted(_screen, "closed")


func test_a_projects_own_pad_button_for_ui_accept_is_respected() -> void:
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	InputMap.action_add_event("ui_accept", b)
	await wait_process_frames(2)
	_screen.focus_first()
	await _pad(JOY_BUTTON_A)
	assert_false(_screen.is_capturing(), "A is not its accept button")
	await _pad(JOY_BUTTON_B)
	assert_true(_screen.is_capturing(), "B is")
	InputMap.action_erase_event("ui_accept", b)


func test_the_nintendo_swap_presses_with_the_right_button_and_backs_out_with_the_bottom() -> void:
	KeybindSettings.set_swap_confirm(true)
	await wait_process_frames(2)
	_screen.focus_first()
	await _pad(JOY_BUTTON_A)
	assert_false(_screen.is_capturing(), "swapped: the bottom button does not press")
	await _pad(JOY_BUTTON_B)
	assert_true(_screen.is_capturing(), "swapped: the right button presses")
	_screen.cancel_capture()
	_screen._ask_reset(true)
	await _pad(JOY_BUTTON_A)
	assert_false(_screen._asking, "swapped: the bottom button says no to Reset all")
	KeybindSettings.set_swap_confirm(false)
	_screen._ask_reset(true)
	await _pad(JOY_BUTTON_B)
	assert_false(_screen._asking, "unswapped: the right button says no again")


# --- the small ones ----------------------------------------------------------

func test_a_stick_past_a_lower_threshold_is_captured() -> void:
	KeybindActions.axis_threshold = 0.25
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_RIGHT_X
	push.axis_value = 0.3
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(push))
	assert_eq(_screen.bindings["jump"][0], "axis+:-:%d" % JOY_AXIS_RIGHT_X)
	KeybindActions.axis_threshold = KeybindActions.AXIS_THRESHOLD


func test_an_action_name_with_a_slash_keeps_the_focus_and_is_saved() -> void:
	assert_eq(KeybindActions.configure([
		{"name": "ui/left", "defaults": ["key:-:%d" % KEY_A, "key:-:%d" % KEY_B]},
		{"name": "ui/right", "defaults": ["key:-:%d" % KEY_D, "key:-:%d" % KEY_E]},
	]), OK)
	KeybindActions.install()
	_screen.refresh()
	(_screen.binding_buttons("ui/right")[1] as Button).grab_focus()
	_screen.begin_capture("ui/right", 1)
	_screen.capture_event(_key(KEY_J))
	assert_eq(_screen.get_viewport().gui_get_focus_owner(), _screen.binding_buttons("ui/right")[1])
	assert_eq(KeybindStore.load(PATH)["bindings"]["ui/right"], ["key:-:%d" % KEY_D, "key:-:%d" % KEY_J])


func test_the_hint_names_the_pads_own_button() -> void:
	assert_string_contains((_screen.binding_buttons("jump")[0] as Button).tooltip_text, "Delete, or Y ")
	KeybindActions.pad_style = KeybindActions.PadStyle.PLAYSTATION
	_screen.refresh()
	assert_string_contains((_screen.binding_buttons("jump")[0] as Button).tooltip_text, "Delete, or Triangle ")
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX


func test_the_screen_speaks_the_games_language() -> void:
	var de := Translation.new()
	de.locale = "de"
	for pair in [["Jump", "Springen"], ["Interact", "Benutzen"], ["%s (unbound)", "%s (ohne Taste)"],
			["%s moved from %s to %s.", "%s: von %s nach %s."], ["Waiting %d more seconds.", "Noch %d Sekunden."],
			["Press the new key or button for %s, or Esc to cancel.", "Neue Taste für %s, Esc bricht ab."],
			["%s cancels too.", "%s bricht auch ab."],
			[KeybindStore.LAST_GOOD_NOTICE, "Die letzten guten Tasten sind geladen"]]:
		de.add_message(pair[0], pair[1])
	TranslationServer.add_translation(de)
	var before := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	await wait_process_frames(2)
	_screen.begin_capture("interact", 0)
	assert_eq(_shown(), "Neue Taste für Benutzen, Esc bricht ab. Back bricht auch ab. Noch 6 Sekunden.")
	_screen.capture_event(_key(KEY_SPACE))
	assert_eq(_shown(), "%s: von Springen nach Benutzen." % KeybindActions.label("key:-:%d" % KEY_SPACE))
	_screen.remove_binding("jump", 0)
	assert_eq(_row_label("jump"), "Springen (ohne Taste)")
	_screen.status_text = KeybindStore.LAST_GOOD_NOTICE
	assert_eq(_screen.shown_text(KeybindStore.LAST_GOOD_NOTICE), "Die letzten guten Tasten sind geladen")
	TranslationServer.set_locale(before)
	TranslationServer.remove_translation(de)


func test_the_screen_names_a_new_action_without_a_key() -> void:
	var jump := {"name": "jump", "defaults": ["key:-:%d" % KEY_SPACE]}
	var lamp := {"name": "lamp", "defaults": ["key:-:%d" % KEY_F]}
	KeybindActions.configure([jump])
	assert_eq(KeybindStore.save({"jump": ["key:-:%d" % KEY_F]}, {}, PATH), OK)
	KeybindActions.configure([jump, lamp])
	KeybindActions.install()
	_screen.hide()
	var found: Dictionary = KeybindStore.load(PATH)
	assert_eq((found["warnings"] as Array).size(), 1)
	KeybindStore.apply(found["bindings"])
	var fresh := KeybindControls.new()
	fresh.save_path = PATH
	add_child_autofree(fresh)
	await wait_process_frames(2)
	assert_eq(fresh._status.text, "Lamp has no key yet, because F is used for Jump.")
	assert_eq(KeybindStore.save(found["bindings"], {}, PATH), OK)
	assert_eq(KeybindStore.load(PATH)["warnings"], [], "said until the first save")
	assert_eq(KeybindStore.last_notice(PATH), "")


# --- the first key or pad push takes the focus --------------------------------

func _type(code: Key) -> void:
	for down in [true, false]:
		var ev := _key(code, false, down)
		ev.keycode = code
		_screen.get_viewport().push_input(ev, true)
	await wait_process_frames(1)


func _focus() -> Control:
	return _screen.get_viewport().gui_get_focus_owner()


func test_the_first_key_or_pad_push_focuses_the_first_row_and_presses_nothing() -> void:
	await wait_process_frames(2)
	var first := _screen.binding_buttons("move_up")[0] as Button
	if Input.get_connected_joypads().is_empty():
		assert_null(_focus(), "a player with a mouse sees no ring")
	for code in [KEY_TAB, KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE]:
		get_viewport().gui_release_focus()
		await _type(code)
		assert_eq(_focus(), first, OS.get_keycode_string(code))
		assert_false(_screen.is_capturing(), OS.get_keycode_string(code))
	for button in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]:
		get_viewport().gui_release_focus()
		await _pad(button)
		assert_eq(_focus(), first, "pad button %d" % button)
		assert_false(_screen.is_capturing(), "pad button %d" % button)
	await _type(KEY_RIGHT)
	assert_eq(_focus(), _screen.binding_buttons("move_up")[1], "the next one moves on")
	await _type(KEY_ENTER)
	assert_true(_screen.is_capturing(), "and Enter presses")


func _stick(value: float) -> void:
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_Y
	push.axis_value = value
	Input.parse_input_event(push)
	Input.flush_buffered_events()


func test_one_push_of_a_stick_focuses_the_first_row_and_not_the_second() -> void:
	await wait_process_frames(2)
	# Each list inside is what one frame brings.
	for push: Array in [[[0.3, 0.7, 0.9, 1.0]], [[0.3], [0.7], [0.9], [1.0]], [[0.3, 0.7], [0.9, 1.0]],
			[[0.7], [0.9, 1.0]], [[1.0], [1.0], [1.0]]]:
		get_viewport().gui_release_focus()
		for frame: Array in push:
			for value: float in frame:
				_stick(value)
			await get_tree().process_frame
		await wait_process_frames(2)
		assert_eq(_focus(), _screen.binding_buttons("move_up")[0], str(push))
		_stick(0.0)
		await wait_process_frames(2)
	_stick(1.0)
	await wait_process_frames(2)
	assert_ne(_focus(), _screen.binding_buttons("move_up")[0], "the next push moves on")
	_stick(0.0)


## A game below the screen that plays on.
class Game extends Node:
	var got := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_pressed() and not event.is_echo():
			got += 1


func _game() -> Game:
	var game := Game.new()
	add_child_autofree(game)
	move_child(game, 0)
	return game


func test_the_first_push_also_reaches_a_game_that_plays_on() -> void:
	await wait_process_frames(2)
	var game := _game()
	var menu := Button.new()
	menu.size = Vector2(120, 40)
	add_child_autofree(menu)
	watch_signals(menu)
	for covered in [false, true]:
		for code in [KEY_SPACE, KEY_ENTER, KEY_TAB, KEY_UP]:
			_screen.hide()
			get_viewport().gui_release_focus()
			if covered:
				menu.grab_focus()
			_screen.show()
			game.got = 0
			await _type(code)
			assert_eq(game.got, 1, "%s, covered menu: %s" % [OS.get_keycode_string(code), covered])
			assert_eq(_focus(), _screen.binding_buttons("move_up")[0])
			assert_false(_screen.is_capturing())
	assert_signal_emit_count(menu, "pressed", 0)
	get_viewport().gui_release_focus()
	game.got = 0
	await _pad(JOY_BUTTON_A)
	assert_eq(game.got, 1, "the pad's A")
	assert_eq(_focus(), _screen.binding_buttons("move_up")[0])


func test_without_auto_focus_a_game_that_plays_on_gets_every_push() -> void:
	await wait_process_frames(2)
	get_viewport().gui_release_focus()
	var game := _game()
	var mine := _screen.bindings.duplicate(true)
	_screen.auto_focus = false
	for code in [KEY_SPACE, KEY_SPACE, KEY_D]:
		await _type(code)
	for times in 2:
		await _pad(JOY_BUTTON_A)
	assert_eq(game.got, 5)
	assert_null(_focus())
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings, mine, "no key went to a row")


## The screen in a window of its own, where every parent of it is a Control or a
## CanvasLayer is between. Godot gives Tab to a screen of the first kind by itself.
func _window(layer: bool) -> Control:
	var window := SubViewport.new()
	window.size = Vector2i(1200, 700)
	add_child_autofree(window)
	var main := Control.new()
	main.size = window.size
	window.add_child(main)
	var above: Node = main
	if layer:
		above = CanvasLayer.new()
		main.add_child(above)
	_screen.reparent(above)
	return main


func _tab(back: bool) -> void:
	for down in [true, false]:
		var ev := _key(KEY_TAB, false, down)
		ev.keycode = KEY_TAB
		ev.shift_pressed = back
		_screen.get_viewport().push_input(ev, true)
	await wait_process_frames(1)


func test_the_first_tab_reaches_the_game_whatever_the_parents_of_the_screen_are() -> void:
	for layer in [false, true]:
		var game := Game.new()
		_window(layer).add_child(game)
		await wait_process_frames(2)
		for back in [false, true]:
			_screen.get_viewport().gui_release_focus()
			game.got = 0
			await _tab(back)
			assert_eq(game.got, 1, "layer %s, Shift %s" % [layer, back])
			assert_eq(_focus(), _screen.binding_buttons("move_up")[0], "layer %s, Shift %s" % [layer, back])
		await _tab(false)
		assert_eq(_focus(), _screen.binding_buttons("move_up")[1], "the next one moves on")
		assert_eq(game.got, 1, "and belongs to the screen")


func test_without_auto_focus_the_game_gets_tab_too_whatever_the_parents_of_the_screen_are() -> void:
	var mine := _screen.bindings.duplicate(true)
	_screen.auto_focus = false
	for layer in [false, true]:
		var main := _window(layer)
		var game := Game.new()
		main.add_child(game)
		await wait_process_frames(2)
		_screen.get_viewport().gui_release_focus()
		for back in [false, true]:
			await _tab(back)
			assert_null(_focus(), "layer %s, Shift %s" % [layer, back])
		for code in [KEY_SPACE, KEY_K]:
			await _type(code)
		assert_eq(game.got, 4, "layer %s" % layer)
		assert_eq(_screen.bindings, mine, "no key went to a row")
		var hud := Button.new()
		hud.position = Vector2(1000, 20)
		main.add_child(hud)
		hud.grab_focus()
		await _tab(false)
		await _type(KEY_LEFT)
		assert_false(_focus() != null and _screen.is_ancestor_of(_focus()), "nor from a button beside it")
		assert_true(_screen.focus_first())
		await _tab(false)
		assert_eq(_focus(), _screen.binding_buttons("move_up")[1], "after focus_first() Tab moves through the screen")
		_screen.get_viewport().gui_release_focus()
		_click((_screen.binding_buttons("move_up")[0] as Button).get_global_rect().get_center())
		assert_eq(_focus(), _screen.binding_buttons("move_up")[0], "a click gives it the focus")
		_screen.cancel_capture()
		await wait_process_frames(1)


func test_tab_does_not_go_to_a_menu_the_player_cannot_see() -> void:
	for layer in [false, true]:
		var main := _window(layer)
		var menu := VBoxContainer.new()
		main.add_child(menu)
		main.move_child(menu, 0)
		for n in 3:
			var b := Button.new()
			b.text = "Menu %d" % n
			menu.add_child(b)
		for held: int in [-1, 1]:
			for back in [false, true]:
				_screen.hide()
				_screen.get_viewport().gui_release_focus()
				if held >= 0:
					(menu.get_child(held) as Button).grab_focus()
				_screen.show()
				await wait_process_frames(2)
				if held < 0:
					_screen.get_viewport().gui_release_focus()  # a connected pad has moved it
				else:
					(menu.get_child(held) as Button).grab_focus()
				await _tab(back)
				assert_eq(_focus(), _screen.binding_buttons("move_up")[0], "layer %s, menu button %d, Shift %s" % [layer, held, back])


func test_a_tab_held_since_before_the_screen_was_shown_focuses_nothing() -> void:
	_window(false)
	await wait_process_frames(2)
	for on in [true, false]:
		_screen.auto_focus = on
		_screen.get_viewport().gui_release_focus()
		var ev := _key(KEY_TAB)
		ev.keycode = KEY_TAB
		ev.echo = true
		_screen.get_viewport().push_input(ev, true)
		await wait_process_frames(1)
		assert_null(_focus(), "auto_focus %s" % on)


func test_tab_moves_on_from_a_button_beside_the_screen() -> void:
	var main := _window(false)
	for n in 2:
		var b := Button.new()
		b.position = Vector2(1000, 20 + 60 * n)
		main.add_child(b)
	_screen.hide()
	(main.get_child(-2) as Button).grab_focus()
	_screen.show()
	await wait_process_frames(2)
	(main.get_child(-2) as Button).grab_focus()  # a connected pad has moved it
	await _tab(false)
	assert_eq(_focus(), main.get_child(-1))


func test_tab_still_finds_close_on_a_screen_without_rows() -> void:
	_window(false)
	KeybindActions.configure([])
	_screen.refresh()
	await wait_process_frames(2)
	_screen.get_viewport().gui_release_focus()
	await _tab(true)
	assert_eq(_focus(), _bar("Close"))


## A game that frees the screen at the push that would have focused it.
class Closer extends Node:
	var screen: Node

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_pressed() and screen != null:
			screen.free()
			screen = null


func test_a_menu_can_be_walked_with_tab_again_after_the_screen_was_freed_by_the_push() -> void:
	var main := _window(false)
	var menu := VBoxContainer.new()
	main.add_child(menu)
	for n in 2:
		menu.add_child(Button.new())
	var other := KeybindControls.new()
	other.save_path = ""
	main.add_child(other)
	var game := Closer.new()
	game.screen = other
	main.add_child(game)
	_screen.hide()
	await wait_process_frames(2)
	_screen.get_viewport().gui_release_focus()
	await _tab(false)
	assert_null(game.screen, "the game got the push")
	for n in 2:
		assert_eq((menu.get_child(n) as Button).focus_mode, Control.FOCUS_ALL)
	await _tab(false)
	assert_eq(_focus(), menu.get_child(0))


class WithPad extends KeybindControls:
	func _pad_is_connected() -> bool:
		return true


func test_with_a_pad_the_screen_takes_the_focus_when_it_is_shown_unless_auto_focus_is_off() -> void:
	_screen.hide()
	for on in [true, false]:
		get_viewport().gui_release_focus()
		var other := WithPad.new()
		other.save_path = ""
		other.auto_focus = on
		add_child_autofree(other)
		await wait_process_frames(2)
		assert_eq(_focus(), other.binding_buttons("move_up")[0] if on else null)
		other.hide()


func test_the_mouse_alone_focuses_nothing() -> void:
	await wait_process_frames(2)
	get_viewport().gui_release_focus()
	var move := InputEventMouseMotion.new()
	move.position = Vector2(100, 100)
	_screen.get_viewport().push_input(move, true)
	await wait_process_frames(1)
	assert_null(_focus())


func test_a_menu_under_the_screen_gives_the_focus_up_and_one_beside_or_above_it_keeps_it() -> void:
	var menu := Button.new()
	menu.text = "Controls"
	menu.size = Vector2(120, 40)
	add_child_autofree(menu)
	watch_signals(menu)
	for at: Vector2 in [Vector2(20, 20), Vector2(3000, 20)]:
		menu.position = at
		_screen.hide()
		menu.grab_focus()
		_screen.show()
		await wait_process_frames(2)
		menu.grab_focus()  # a connected pad has moved it
		await _type(KEY_ENTER)
		if at.x < 1000:
			assert_eq(_focus(), _screen.binding_buttons("move_up")[0], "nobody sees that button")
			assert_signal_emit_count(menu, "pressed", 0)
		else:
			assert_eq(_focus(), menu, "a player sees that one")
			assert_signal_emit_count(menu, "pressed", 1)
	var dialog := Button.new()
	dialog.size = Vector2(120, 40)
	add_child_autofree(dialog)
	dialog.grab_focus()
	watch_signals(dialog)
	await _type(KEY_ENTER)
	assert_signal_emit_count(dialog, "pressed", 1, "opened after the screen, so it lies above it")


func test_a_hidden_screen_takes_no_key() -> void:
	await wait_process_frames(2)
	_screen.hide()
	get_viewport().gui_release_focus()
	await _type(KEY_TAB)
	assert_null(_focus())


# --- Reset all asks first -----------------------------------------------------

const ASKS := "Reset all your controls? This replaces every key you picked."


func _bar(button: String) -> Button:
	return _screen.find_child(button, true, false) as Button


func _asks() -> bool:
	var keep := _bar("KeepKeys")
	return keep != null and keep.is_visible_in_tree() and _bar("ResetAllYes").is_visible_in_tree() \
			and not _bar("ResetAll").is_visible_in_tree() and _shown() == ASKS


## A screen with one change, whose focus is on Reset all.
func _changed() -> Dictionary:
	await wait_process_frames(2)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	await wait_process_frames(1)
	_bar("ResetAll").grab_focus()
	return _screen.bindings.duplicate(true)


func test_reset_all_asks_a_keyboard_player_and_enter_again_keeps_the_keys() -> void:
	var mine: Dictionary = await _changed()
	await _type(KEY_ENTER)
	assert_eq(_screen.bindings, mine, "nothing is gone yet")
	assert_true(_asks(), _shown())
	assert_eq(_focus(), _bar("KeepKeys"), "the safe choice has the focus")
	await _type(KEY_ENTER)
	assert_eq(_screen.bindings, mine)
	assert_false(_asks())
	assert_eq(_focus(), _bar("ResetAll"))
	assert_eq(_shown(), "E moved from Interact to Jump.", "the notice from before is back")
	await _type(KEY_ENTER)
	await _type(KEY_RIGHT)
	await _type(KEY_ENTER)
	assert_eq(_screen.bindings, mine, "Yes waits half a second")
	assert_true(_asks(), "and the question stays")
	await wait_seconds(0.6)
	await _type(KEY_ENTER)
	assert_eq(_screen.bindings, KeybindStore.reset_all(), "one question, then it is done")
	assert_eq(_shown(), "All your controls are back to their defaults.")
	assert_eq(_focus(), _bar("ResetAll"))
	assert_eq(KeybindStore.load(PATH)["bindings"], KeybindStore.reset_all())


func test_reset_all_asks_a_mouse_player_and_a_double_click_keeps_the_keys() -> void:
	var window := SubViewport.new()  # nothing of the test runner lies over it
	window.size = Vector2i(800, 600)
	add_child_autofree(window)
	_screen.reparent(window)
	var mine: Dictionary = await _changed()
	var at := _bar("ResetAll").get_global_rect().get_center()
	_click(at)
	await wait_process_frames(2)
	assert_true(_asks(), _shown())
	_click(at)
	await wait_process_frames(2)
	assert_eq(_screen.bindings, mine, "the second click of a double click hits Keep my keys")
	assert_false(_asks())
	_click(at)
	await wait_process_frames(2)
	var yes := _bar("ResetAllYes").get_global_rect().get_center()
	_click(yes)
	assert_eq(_screen.bindings, mine, "Yes waits half a second")
	_mouse(yes, true)
	await wait_seconds(0.6)
	_mouse(yes, false)
	assert_eq(_screen.bindings, mine, "a push that began too early counts for nothing")
	assert_true(_asks(), "and the question stays")
	_click(yes)
	assert_eq(_screen.bindings, KeybindStore.reset_all())


## Reset all, Keep my keys, Yes: short and long in every mix a language can bring.
const WORDS := [
	["Alles auf Standard setzen", "Behalten", "Ja, alles auf Standard"],
	["R", "K", "Y"],
	["Every single control goes back to what it was on the first day", "K", "Y"],
	["R", "No, I want to keep each one of my own keys exactly as it is", "Yes, put every single control back to what it was on the first day"],
	["R", "K", "Yes, put every single control back to what it was on the first day, and I know my own keys are gone"],
	["Alles auf\nStandard\nsetzen", "Behalten", "Ja"],
	["R", "K\nK\nK", "Y"],
	["R", "K", "Y\nY\nY"],
]


## Puts the screen in the middle of a wide window and its buttons in `words`.
func _speak(words: Array, window: SubViewport) -> Translation:
	var other := Translation.new()
	other.locale = "de"
	for n in 3:
		other.add_message(["Reset all", "Keep my keys", "Yes, reset all"][n], words[n])
	TranslationServer.add_translation(other)
	TranslationServer.set_locale("de")
	if window != null and _screen.get_viewport() != window:
		var middle := CenterContainer.new()
		middle.size = window.size
		window.add_child(middle)
		_screen.reparent(middle)
	return other


func test_a_double_click_on_reset_all_never_says_yes_in_any_language() -> void:
	var before := TranslationServer.get_locale()
	var window := SubViewport.new()
	window.size = Vector2i(1800, 600)
	add_child_autofree(window)
	for direction in [Control.LAYOUT_DIRECTION_LTR, Control.LAYOUT_DIRECTION_RTL]:
		_screen.layout_direction = direction
		for words: Array in WORDS:
			var other := _speak(words, window)
			var mine: Dictionary = await _changed()
			await wait_process_frames(2)
			var place := _bar("ResetAll").get_global_rect()
			for part: Vector2 in [Vector2(0.01, 0.5), Vector2(0.5, 0.5), Vector2(0.99, 0.5), Vector2(0.5, 0.02), Vector2(0.5, 0.98)]:
				var at := place.position + place.size * part
				_click(at)
				await wait_process_frames(2)
				assert_true(_asks(), "the first click lands: %s" % [words])
				var keep := _bar("KeepKeys").get_global_rect()
				assert_true(keep.encloses(place), "%s covers %s: %s" % [keep, place, words])
				_screen._asked_at = -10000  # the half second does not help here
				_click(at)
				await wait_process_frames(2)
				assert_eq(_screen.bindings, mine, "%s at %s" % [words, part])
				assert_false(_asks(), "%s at %s" % [words, part])
				assert_eq(_bar("ResetAll").get_global_rect(), place, "it is back in its place")
				_screen.cancel_capture()
				await wait_process_frames(2)
			TranslationServer.set_locale(before)
			TranslationServer.remove_translation(other)


func test_a_double_push_of_a_pad_on_reset_all_never_says_yes_in_any_language() -> void:
	var before := TranslationServer.get_locale()
	for words: Array in WORDS:
		var other := _speak(words, null)
		var mine: Dictionary = await _changed()
		for times in 2:
			await _pad(JOY_BUTTON_A)
			assert_true(_asks())
			await _pad(JOY_BUTTON_A)
			assert_false(_asks())
		await _pad(JOY_BUTTON_A)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		await _pad(JOY_BUTTON_A)
		assert_eq(_screen.bindings, mine, "also when a stick slips to Yes between the two")
		assert_true(_asks())
		_screen.cancel_capture()
		TranslationServer.set_locale(before)
		TranslationServer.remove_translation(other)


func test_reset_all_asks_a_pad_player() -> void:
	var mine: Dictionary = await _changed()
	for answer in [JOY_BUTTON_A, JOY_BUTTON_B]:
		await _pad(JOY_BUTTON_A)
		assert_true(_asks(), _shown())
		assert_eq(_focus(), _bar("KeepKeys"))
		await _pad(answer)
		assert_false(_asks(), "pad button %d" % answer)
		assert_eq(_screen.bindings, mine, "pad button %d keeps the keys" % answer)
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await wait_seconds(0.6)
	await _pad(JOY_BUTTON_A)
	assert_eq(_screen.bindings, KeybindStore.reset_all())


func test_esc_answers_the_question_and_does_not_close_the_game_s_menu() -> void:
	var mine: Dictionary = await _changed()
	await _type(KEY_ENTER)
	assert_true(_asks(), _shown())
	var esc := _key(KEY_ESCAPE)
	esc.keycode = KEY_ESCAPE
	get_viewport().push_input(esc, true)
	assert_true(get_viewport().is_input_handled(), "the game does not see it")
	assert_false(_asks())
	assert_eq(_screen.bindings, mine)


func test_anything_else_the_player_does_ends_the_question() -> void:
	var mine: Dictionary = await _changed()
	var others := {
		"a binding": func() -> void: (_screen.binding_buttons("move_up")[0] as Button).pressed.emit(),
		"Close": func() -> void: _bar("Close").pressed.emit(),
		"the screen hides": func() -> void: _screen.hide(),
		"refresh": func() -> void: _screen.refresh(),
	}
	for what in others:
		_bar("ResetAll").pressed.emit()
		assert_true(_asks(), what)
		(others[what] as Callable).call()
		assert_false(_bar("KeepKeys").visible, what)
		assert_true(_bar("ResetAll").visible, what)
		_screen.cancel_capture()
		_screen.show()
	assert_eq(_screen.bindings, mine)


func test_the_question_stays_when_a_late_save_works_and_moves_nothing() -> void:
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	for look in [null, load("res://addons/rebind_ready/keycaps_theme.tres")]:
		_screen.theme = look
		KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
		await _changed()
		await wait_process_frames(2)
		var size := _screen.size
		var list := _screen._scroll.get_global_rect()
		_bar("ResetAll").pressed.emit()
		assert_eq(_shown(), ASKS + "\n" + KeybindControls.SAVE_FAILED_TEXT)
		await wait_process_frames(2)
		assert_eq(_screen.size, size)
		assert_eq(_screen._scroll.get_global_rect(), list)
		KeybindAtomicFile.held_seam = Callable()
		assert_eq(_screen.retry_save(), OK)
		assert_true(_asks(), _shown())
		_screen.cancel_capture()
		assert_eq(_shown(), KeybindControls.SAVED_TEXT)
		_screen.reset_all()


func _joy(button: JoyButton, device := 0) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = true
	return ev


func test_pad_back_cancels_a_capture_by_default() -> void:
	var before: Dictionary = _screen.bindings.duplicate(true)
	assert_eq(KeybindActions.capture_abort, ["joy:-:%d" % JOY_BUTTON_BACK], "Back by default")
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_joy(JOY_BUTTON_BACK)))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings, before, "Back is not bound")
	assert_eq(_screen.status_text, "Cancelled. Jump hasn't changed.")


func test_the_abort_list_is_the_game_s_and_esc_always_cancels() -> void:
	var was := KeybindActions.capture_abort.duplicate()
	KeybindActions.capture_abort = ["joy:-:%d" % JOY_BUTTON_B]
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_joy(JOY_BUTTON_BACK)), "Back binds now")
	assert_eq(_screen.bindings["jump"][0], "joy:-:%d" % JOY_BUTTON_BACK)
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_joy(JOY_BUTTON_B)))
	assert_false(_screen.is_capturing(), "B cancels")
	assert_eq(_screen.bindings["jump"][0], "joy:-:%d" % JOY_BUTTON_BACK, "nothing bound")
	KeybindActions.capture_abort = []
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)), "Esc with an empty list")
	assert_true(_screen.capture_event(_key(KEY_ESCAPE)), "and again, past the question")
	assert_false(_screen.is_capturing())
	KeybindActions.capture_abort = was
	assert_true(KeybindActions.is_capture_abort(_joy(JOY_BUTTON_BACK)))
	assert_true(KeybindActions.is_capture_abort(_key(KEY_ESCAPE)))
	assert_false(KeybindActions.is_capture_abort(_joy(JOY_BUTTON_A)))


func test_a_slot_that_takes_one_kind_refuses_another_and_keeps_waiting() -> void:
	var rows: Array = KeybindActions.DEFAULT_ACTIONS.duplicate(true)
	for row: Dictionary in rows:
		if row["name"] == "jump":
			row["slot_kinds"] = [KeybindActions.SLOT_KEYS, KeybindActions.SLOT_PAD]
		elif row["name"] == "attack":
			row["slot_kinds"] = [KeybindActions.SLOT_ANY, KeybindActions.SLOT_ANALOG]
	assert_eq(KeybindActions.configure(rows), OK)
	_screen.refresh()
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_joy(JOY_BUTTON_Y)), "used, so the game does not get it")
	assert_true(_screen.is_capturing(), "still waiting")
	assert_eq(_screen.status_text, "Y doesn't fit this slot of Jump: it only takes keys and mouse buttons.")
	assert_true(_screen.capture_event(_key(KEY_J)))
	assert_eq(_screen.bindings["jump"][0], "key:-:%d" % KEY_J)
	_screen.begin_capture("jump", 1)
	_screen.capture_event(_key(KEY_K))
	assert_eq(_screen.status_text, "K doesn't fit this slot of Jump: it only takes gamepad buttons.")
	_screen.capture_event(_joy(JOY_BUTTON_Y))
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_J, "joy:-:%d" % JOY_BUTTON_Y])
	_screen.begin_capture("attack", 1)
	_screen.capture_event(_joy(JOY_BUTTON_X))
	assert_eq(_screen.status_text, "X doesn't fit this slot of Attack: it only takes a stick or a trigger.")
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_LEFT
	m.axis_value = 0.9
	assert_true(_screen.capture_event(m))
	assert_eq(_screen.bindings["attack"][1], "axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT)


func test_slot_kinds_are_checked_by_configure() -> void:
	assert_true(KeybindActions.slot_accepts("jump", 0, "joy:-:0"), "no filter: any")
	var bad := [{"name": "a", "defaults": [], "slot_kinds": ["keys", "wheels"]},
		{"name": "b", "defaults": [], "slot_kinds": "keys"},
		{"name": "c", "defaults": [], "slot_kinds": ["any", "any", "any", "any", "any"]}]
	var problems := KeybindActions.validate(bad)
	assert_eq(problems.size(), 3, str(problems))
	assert_true(KeybindActions.kind_fits(KeybindActions.SLOT_KEYS, "combo:key:-:65&key:-:66"))
	assert_false(KeybindActions.kind_fits(KeybindActions.SLOT_PAD, "mouse:-:1"))
	assert_true(KeybindActions.kind_fits(KeybindActions.SLOT_KEYS, "modL:-:%d" % KEY_SHIFT))
	assert_true(KeybindActions.kind_fits(KeybindActions.SLOT_PAD, "axis-:-:1"))
	assert_false(KeybindActions.kind_fits(KeybindActions.SLOT_ANALOG, "joy:-:0"))


func test_a_required_action_keeps_an_input_on_the_device_in_use() -> void:
	KeybindDevices.reset()
	assert_true(KeybindActions.is_required("pause"), "the default table guards pause")
	var before: Dictionary = _screen.bindings.duplicate(true)
	_screen.remove_binding("pause", 0)
	assert_eq(_screen.bindings, before, "Esc stays: it is pause's last key on the keyboard")
	assert_eq(_screen.status_text, "Pause menu needs at least one key or mouse button, so nothing changed.")
	_screen.remove_binding("pause", 1)
	assert_eq(_screen.bindings["pause"], ["key:-:%d" % KEY_ESCAPE], "Start may go while the keyboard is in use")
	_screen.reset_all()
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX, 0)
	_screen.begin_capture("jump", 1)
	_screen.capture_event(_joy(JOY_BUTTON_START))
	assert_eq(_screen.bindings["pause"], ["key:-:%d" % KEY_ESCAPE, "joy:-:%d" % JOY_BUTTON_START],
			"a pad player cannot move Start away from pause")
	assert_eq(_screen.bindings["jump"][1], "joy:-:%d" % JOY_BUTTON_A)
	assert_eq(_screen.status_text, "Pause menu needs at least one gamepad button, so nothing changed.")
	_screen.guard = KeybindControls.Guard.OFF
	_screen.remove_binding("pause", 1)
	assert_eq(_screen.bindings["pause"], ["key:-:%d" % KEY_ESCAPE], "with the guard off it goes")
	KeybindDevices.reset()


func test_required_is_checked_and_answered_for_a_game_of_its_own() -> void:
	var problems := KeybindActions.validate([{"name": "a", "defaults": [], "required": "yes"}])
	assert_eq(problems.size(), 1, str(problems))
	var b := {"pause": ["joy:-:%d" % JOY_BUTTON_START]}
	assert_eq(KeybindActions.required_left_without(b, false), ["pause"], "no key for the keyboard")
	assert_eq(KeybindActions.required_left_without(b, true), [], "a button for the pad")


## The binding buttons of `action`'s row that show, by slot ("+" included).
func _shown_slots(action: String) -> Array:
	var out := []
	for b in _row(action).find_children("*", "Button", true, false):
		if b.has_meta("slot") and String(b.get_meta("focus_id", "")).begins_with(action + "/") and b.visible:
			out.append(int(b.get_meta("slot")))
	return out


func test_device_filter_shows_only_the_bindings_of_the_device_in_use() -> void:
	KeybindDevices.reset()
	assert_eq(_shown_slots("jump"), [0, 1, 2], "off by default: Space, A and the add button")
	assert_false(_screen.find_child("DeviceBar", true, false).get_parent().visible, "no box while the filter is off")
	_screen.device_filter = true
	assert_true(_screen.find_child("DeviceBar", true, false).get_parent().visible)
	assert_eq(_shown_slots("jump"), [0, 2], "the keyboard is in use: A hides, the add button stays")
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX, 0)
	await wait_process_frames(2)
	assert_eq(_shown_slots("jump"), [1, 2], "the rows follow the pad")
	KeybindDevices.use(KeybindDevices.Kind.TOUCH, KeybindActions.PadStyle.XBOX)
	await wait_process_frames(2)
	assert_eq(_shown_slots("jump"), [0, 1, 2], "a touch screen shows every binding")
	KeybindDevices.reset()


func test_show_every_device_brings_the_hidden_bindings_back() -> void:
	KeybindDevices.reset()
	_screen.device_filter = true
	var box := _screen.find_child("ShowAllDevices", true, false) as CheckBox
	assert_eq(box.text, "Show every device")
	box.button_pressed = true  # the player ticks it
	assert_true(_screen.show_all_devices)
	assert_eq(_shown_slots("jump"), [0, 1, 2])
	_screen.set_show_all_devices(false)
	assert_false(box.button_pressed, "the box follows the code")
	assert_eq(_shown_slots("jump"), [0, 2])
	assert_true(_screen.shows_binding("key:-:%d" % KEY_SPACE))
	assert_false(_screen.shows_binding("joy:-:%d" % JOY_BUTTON_A))


func test_a_hidden_binding_keeps_its_slot_for_capture_and_focus() -> void:
	KeybindDevices.reset()
	_screen.device_filter = true
	var hidden: Button = null
	for b in _row("jump").find_children("*", "Button", true, false):
		if b.get_meta("focus_id", "") == "jump/1":
			hidden = b
	assert_not_null(hidden)
	assert_eq(hidden.focus_mode, Control.FOCUS_NONE, "focus never lands on a hidden binding")
	_screen.begin_capture("jump", 2)  # the add button, after the hidden A
	_screen.capture_event(_key(KEY_J))
	assert_eq(_screen.bindings["jump"], ["key:-:%d" % KEY_SPACE, "joy:-:%d" % JOY_BUTTON_A, "key:-:%d" % KEY_J],
			"the new key goes to the slot the player pressed, the pad's A stays")
	assert_eq(_shown_slots("jump"), [0, 2, 3], "Space, J and the add button")
