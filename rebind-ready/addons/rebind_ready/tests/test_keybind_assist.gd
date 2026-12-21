extends GutTest
## KeybindAssist: the motor assists a player sets once and every game event
## follows (mash mode, the repeat filter, rumble strength).

const PATH := "user://test_keybind_assist.cfg"


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindAssist.reset()
	KeybindPress.reset()
	_clear()


func after_each() -> void:
	Input.action_release("jump")
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindSettings.reset()
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_tap_mode_counts_each_new_press_once() -> void:
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.TAP, "Tap by default")
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.1), 0.0, "nothing held")
	Input.action_press("jump")
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.1), 1.0, "a new press")
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.1), 0.0, "still held is not a new press")
	Input.action_release("jump")
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.1), 0.0)
	Input.action_press("jump")
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.1), 1.0, "the next press")


func test_hold_mode_fills_while_held_at_the_mash_rate() -> void:
	KeybindAssist.set_mash(KeybindAssist.Mash.HOLD)
	assert_eq(KeybindAssist.mash_progress(&"jump", 0.5), 0.0, "nothing held")
	Input.action_press("jump")
	assert_almost_eq(KeybindAssist.mash_progress(&"jump", 0.5), KeybindAssist.mash_rate * 0.5, 0.0001)
	assert_almost_eq(KeybindAssist.mash_progress(&"jump", 0.25), KeybindAssist.mash_rate * 0.25, 0.0001)


func test_auto_mode_fills_with_no_input() -> void:
	KeybindAssist.set_mash(KeybindAssist.Mash.AUTO)
	assert_almost_eq(KeybindAssist.mash_progress(&"jump", 0.5), KeybindAssist.mash_rate * 0.5, 0.0001)


func test_the_mash_choice_goes_through_the_save_file() -> void:
	KeybindAssist.set_mash(KeybindAssist.Mash.HOLD)
	KeybindAssist.set_mash(99)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD, "an unknown mode is left out")
	assert_eq(KeybindStore.write_settings(KeybindAssist.settings(), PATH), OK)
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindAssist.read_settings(KeybindStore.load(PATH, false)["settings"])
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD)
	KeybindAssist.read_settings({"assist/mash": "fast"})
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD, "a wrong type is left out")


func test_the_settings_menu_offers_the_mash_mode_and_saves_it() -> void:
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	var pick := menu.find_child("Mash events", true, false) as OptionButton
	assert_not_null(pick)
	assert_eq(pick.item_count, 3)
	assert_eq(pick.get_item_text(1), "Hold")
	pick.select(2)
	pick.item_selected.emit(2)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.AUTO)
	assert_eq(int(KeybindStore.get_setting("assist/mash", -1, PATH)), KeybindAssist.Mash.AUTO, "saved")


func _key(code: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = echo
	return ev


func test_the_repeat_filter_is_off_by_default() -> void:
	assert_eq(KeybindAssist.repeat_window(), 0)
	assert_false(KeybindAssist.filtered(_key(KEY_J), 0))
	assert_false(KeybindAssist.filtered(_key(KEY_J), 10))


func test_a_repeat_of_the_same_input_inside_the_window_is_dropped_with_its_release() -> void:
	KeybindAssist.set_repeat_window(200)
	assert_false(KeybindAssist.filtered(_key(KEY_J), 1000), "the first press")
	assert_false(KeybindAssist.filtered(_key(KEY_J, false), 1050), "its release")
	var again := _key(KEY_J)
	assert_true(KeybindAssist.filtered(again, 1100), "a shake 100 ms later")
	assert_true(KeybindAssist.filtered(again, 1100), "asked twice, the same answer")
	assert_true(KeybindAssist.filtered(_key(KEY_J, false), 1120), "and the release of the shake")
	assert_false(KeybindAssist.filtered(_key(KEY_K), 1130), "another key is its own")
	assert_false(KeybindAssist.filtered(_key(KEY_J), 1300), "past the window")
	assert_false(KeybindAssist.filtered(_key(KEY_J, true, true), 1310), "a held key's echo is not a shake")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	assert_false(KeybindAssist.filtered(pad, 2000))
	assert_true(KeybindAssist.filtered(pad.duplicate(), 2050), "a pad button too")
	var m := InputEventJoypadMotion.new()
	m.axis_value = 0.9
	assert_false(KeybindAssist.filtered(m, 2060), "a stick is never dropped")
	assert_true(KeybindAssist.pressed(_key(KEY_SPACE), &"jump") , "pressed() passes a first press")
	assert_false(KeybindAssist.pressed(_key(KEY_SPACE), &"jump"), "and drops its shake")


func test_the_repeat_window_is_held_in_range_and_saved() -> void:
	KeybindAssist.set_repeat_window(5000)
	assert_eq(KeybindAssist.repeat_window(), KeybindAssist.REPEAT_MAX)
	KeybindAssist.set_repeat_window(-3)
	assert_eq(KeybindAssist.repeat_window(), 0)
	KeybindAssist.set_repeat_window(250)
	var s := KeybindAssist.settings()
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindAssist.read_settings(s)
	assert_eq(KeybindAssist.repeat_window(), 250)


func test_a_shake_on_the_controls_screen_binds_nothing() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	add_child_autofree(screen)
	await wait_process_frames(2)
	KeybindAssist.set_repeat_window(500)
	(screen.binding_buttons("jump")[0] as Button).grab_focus()
	for i in 2:
		for down in [true, false]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = JOY_BUTTON_A
			ev.pressed = down
			screen.get_viewport().push_input(ev, true)
		await wait_process_frames(1)
	assert_true(screen.is_capturing(), "the first A began the wait and the shake was dropped")
	assert_eq(screen.bindings["jump"][0], "key:-:%d" % KEY_SPACE)
	screen.cancel_capture()


func test_the_settings_menu_offers_the_repeat_filter() -> void:
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	var s := menu.find_child("Repeat filter", true, false) as HSlider
	assert_not_null(s)
	s.value = 300
	assert_eq(KeybindAssist.repeat_window(), 300)
	assert_eq(int(KeybindStore.get_setting("assist/repeat_ms", -1, PATH)), 300, "saved")


var _buzzes: Array = []


func _catch(device: int, weak: float, strong: float, duration: float) -> void:
	_buzzes.append([device, weak, strong, duration])


func test_rumble_follows_the_players_strength() -> void:
	_buzzes.clear()
	KeybindAssist.vibrate_probe = _catch
	assert_eq(KeybindAssist.rumble_strength(), 1.0, "full at first")
	KeybindAssist.rumble(0, 0.4, 1.0, 0.25)
	assert_eq(_buzzes.size(), 1)
	assert_almost_eq(float(_buzzes[0][2]), 1.0, 0.0001)
	KeybindAssist.set_rumble_strength(0.5)
	KeybindAssist.rumble(0, 0.4, 1.0, 0.25)
	assert_almost_eq(float(_buzzes[1][1]), 0.2, 0.0001, "weak scaled")
	assert_almost_eq(float(_buzzes[1][2]), 0.5, 0.0001, "strong scaled")
	assert_almost_eq(float(_buzzes[1][3]), 0.25, 0.0001, "the length stays")
	KeybindAssist.set_rumble_strength(0.0)
	KeybindAssist.rumble(0, 1.0, 1.0)
	assert_eq(_buzzes.size(), 2, "off sends nothing")
	KeybindAssist.set_rumble_strength(3.0)
	assert_eq(KeybindAssist.rumble_strength(), 1.0, "held in range")
	KeybindAssist.vibrate_probe = Callable()


func test_each_player_has_a_rumble_strength_of_their_own() -> void:
	_buzzes.clear()
	KeybindAssist.vibrate_probe = _catch
	KeybindPlayers.reset()
	KeybindPlayers.join(5, 2)
	KeybindAssist.set_rumble_strength(0.0, 2)
	KeybindAssist.rumble(5, 1.0, 1.0)
	assert_eq(_buzzes.size(), 0, "player 2 turned it off")
	KeybindAssist.rumble(3, 1.0, 1.0)
	assert_eq(_buzzes.size(), 1, "a pad of nobody follows player 0")
	var s := KeybindAssist.settings()
	assert_eq(s["assist/rumble_2"], 0.0)
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindAssist.read_settings(s)
	assert_eq(KeybindAssist.rumble_strength(2), 0.0)
	KeybindPlayers.reset()
	KeybindAssist.vibrate_probe = Callable()


func test_the_settings_menu_sets_rumble_and_tests_it() -> void:
	_buzzes.clear()
	KeybindAssist.vibrate_probe = _catch
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	var s := menu.find_child("Rumble", true, false) as HSlider
	assert_not_null(s)
	s.value = 0.3
	assert_almost_eq(KeybindAssist.rumble_strength(), 0.3, 0.0001)
	assert_almost_eq(float(KeybindStore.get_setting("assist/rumble_0", -1.0, PATH)), 0.3, 0.0001, "saved")
	var test := menu.find_child("Test rumble", true, false) as Button
	assert_not_null(test)
	test.pressed.emit()
	assert_eq(_buzzes.size(), 1, "Test buzzes the pad")
	assert_almost_eq(float(_buzzes[0][2]), 0.3, 0.0001, "at the strength set")
	KeybindAssist.vibrate_probe = Callable()
