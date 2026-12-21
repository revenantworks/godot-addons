extends GutTest
## KeybindControls: Undo, the search box and the letters a pad can type with.

const PATH := "user://test_keybind_undo_search.cfg"

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	_screen.show_search = true
	add_child_autofree(_screen)


func after_each() -> void:
	KeybindDevices.reset()
	KeybindSettings.set_swap_confirm(false)
	await wait_process_frames(1)  # the rows are freed at the end of the frame
	KeybindControls.Saver.stop_trying(PATH)
	_clear()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


func _bind(action: String, code: Key) -> void:
	_screen.begin_capture(action, 0)
	_screen.capture_event(_key(code))


func _node(called: String) -> Control:
	return _screen.find_child(called, true, false) as Control


func _rows_shown() -> Array[String]:
	var out: Array[String] = []
	for action in _screen.visible_actions():
		if not _screen.binding_buttons(action).is_empty():
			out.append(action)
	return out


# --- Undo ---------------------------------------------------------------------

func test_undo_puts_the_last_change_back_in_the_game_and_in_the_file() -> void:
	var before := KeybindStore.from_input_map()
	_bind("jump", KEY_F)
	assert_ne(KeybindStore.from_input_map(), before)
	assert_true(_screen.undo())
	assert_eq(KeybindStore.from_input_map(), before, "the game has its old keys")
	assert_eq(KeybindStore.load(PATH)["bindings"], before, "and so has the file")
	assert_eq(_screen.status_text, "Undone.")


func test_undo_gives_a_moved_key_back_to_both_actions() -> void:
	var before := _screen.bindings.duplicate(true)
	_bind("jump", KEY_E)  # it was Interact's
	assert_ne(_screen.bindings["interact"], before["interact"])
	_screen.undo()
	assert_eq(_screen.bindings, before)


func test_undo_goes_back_one_change_at_a_time() -> void:
	var first := _screen.bindings.duplicate(true)
	_bind("jump", KEY_F)
	var second := _screen.bindings.duplicate(true)
	_bind("interact", KEY_G)
	_screen.undo()
	assert_eq(_screen.bindings, second)
	_screen.undo()
	assert_eq(_screen.bindings, first)
	assert_false(_screen.undo(), "nothing is left to undo")
	assert_eq(_screen.bindings, first)


func test_undo_takes_back_a_reset_of_everything_and_a_removed_key() -> void:
	_bind("jump", KEY_F)
	var mine := _screen.bindings.duplicate(true)
	_screen.reset_all()
	_screen.undo()
	assert_eq(_screen.bindings, mine, "the player's own keys are back")
	_screen.remove_binding("jump", 1)
	_screen.undo()
	assert_eq(_screen.bindings, mine)


func test_the_undo_button_is_there_only_while_there_is_something_to_undo() -> void:
	assert_false(_node("Undo").visible)
	_bind("jump", KEY_F)
	assert_true(_node("Undo").visible)
	(_node("Undo") as Button).grab_focus()
	(_node("Undo") as Button).pressed.emit()
	assert_false(_node("Undo").visible)
	assert_eq(get_viewport().gui_get_focus_owner(), _node("Close"), "a pad is not left without a focus")


func test_a_change_that_changes_nothing_is_no_step_of_undo() -> void:
	_screen.reset_action("jump")
	assert_false(_node("Undo").visible)


func test_undo_remembers_twenty_changes() -> void:
	for i in 25:
		_bind("jump", KEY_F if i % 2 == 0 else KEY_G)
	var steps := 0
	while _screen.undo():
		steps += 1
	assert_eq(steps, KeybindControls.UNDO_STEPS)


func test_another_profile_has_nothing_to_undo() -> void:
	_bind("jump", KEY_F)
	assert_eq(_screen.profile_copy(), OK)
	assert_false(_node("Undo").visible, "an undo would put one profile's keys in the other")
	assert_false(_screen.undo())


func test_undo_works_on_staged_keys_and_leaves_the_game_alone() -> void:
	_screen.staged = true
	var live := KeybindStore.from_input_map()
	_bind("jump", KEY_F)
	assert_true(_screen.has_pending())
	_screen.undo()
	assert_false(_screen.has_pending(), "the screen is back at the game's keys")
	assert_eq(KeybindStore.from_input_map(), live)
	_bind("jump", KEY_F)
	_screen.discard_changes()
	assert_false(_screen.undo(), "Discard is an answer, not a change")


func test_undo_stops_a_capture_first() -> void:
	_bind("jump", KEY_F)
	_screen.begin_capture("interact", 0)
	_screen.undo()
	assert_false(_screen.is_capturing())


# --- Search -------------------------------------------------------------------

func test_the_search_box_is_off_until_a_game_asks_for_it() -> void:
	var s := KeybindControls.new()
	s.save_path = ""
	add_child_autofree(s)
	assert_false((s.find_child("Search", true, false) as Control).is_visible_in_tree())
	assert_true(_node("Search").is_visible_in_tree())


func test_search_finds_an_action_by_its_name_in_any_case() -> void:
	_screen.search("JUM")
	assert_eq(_rows_shown(), ["jump"] as Array[String])


func test_search_finds_an_action_by_the_key_it_uses() -> void:
	_bind("jump", KEY_F9)
	_screen.search("f9")
	assert_eq(_rows_shown(), ["jump"] as Array[String])


func test_every_word_of_a_search_counts() -> void:
	_screen.search("move up")
	assert_true(_rows_shown().has("move_up"))
	assert_false(_rows_shown().has("move_down"))


func test_an_empty_search_shows_every_row_again() -> void:
	var all := _rows_shown()
	_screen.search("jump")
	_screen.search("")
	assert_eq(_rows_shown(), all)


func test_a_search_without_a_result_says_so() -> void:
	_screen.search("zzzz")
	assert_eq(_rows_shown().size(), 0)
	assert_not_null(_node("NothingFound"))
	assert_eq((_node("NothingFound") as Label).text, "Nothing matches that search.")
	assert_false(_screen.focus_first(), "there is no row to focus")


func test_search_also_goes_through_look_and_sticks() -> void:
	_screen.show_axes = true
	_screen.search("invert")
	_screen.search("mouse")
	var lines := []
	for line in _screen.find_children("axes_*", "HBoxContainer", true, false):
		if (line as Control).visible:
			lines.append(String(line.get_meta("action")))
	assert_true(lines.has("axes/mouse_x"), str(lines))
	assert_false(lines.has("axes/stick_x"), str(lines))


func test_a_change_keeps_the_search() -> void:
	_screen.search("jump")
	_bind("jump", KEY_F)
	assert_eq(_rows_shown(), ["jump"] as Array[String])


func test_a_capture_of_a_hidden_row_shows_every_row_first() -> void:
	_screen.search("jump")
	_screen.begin_capture("interact", 0)
	assert_true(_rows_shown().has("interact"))
	assert_true(_screen.is_capturing())


func test_the_first_focus_goes_to_the_first_row_found() -> void:
	_screen.search("jump")
	assert_true(_screen.focus_first())
	assert_true(_screen.binding_buttons("jump").has(get_viewport().gui_get_focus_owner()))


# --- Letters for a pad --------------------------------------------------------

func _open_with_the_pad(box: String) -> void:
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX, 0)
	_node(box).grab_focus()
	_screen._input(_pad(JOY_BUTTON_A))


func _type(called: String) -> void:
	(_node("Letter" + called) as Button).pressed.emit()


func test_the_pads_confirm_button_on_the_name_box_opens_letters() -> void:
	assert_false(_node("Letters").visible)
	_open_with_the_pad("ProfileName")
	assert_true(_node("Letters").visible)
	assert_true(_node("Letters").is_ancestor_of(get_viewport().gui_get_focus_owner()), "the pad is on the letters")


func test_a_pad_can_rename_a_profile() -> void:
	_open_with_the_pad("ProfileName")
	for each in ["M", "Y", "Space", "2", "3", "Delete"]:
		_type(each)
	_type("Done")
	assert_eq(KeybindStore.active_profile(PATH), "MY 2")
	assert_false(_node("Letters").visible)
	assert_not_null(get_viewport().gui_get_focus_owner(), "a pad is not left without a focus")


func test_a_pad_can_search() -> void:
	_open_with_the_pad("Search")
	for each in ["J", "U", "M"]:
		_type(each)
	assert_eq(_rows_shown(), ["jump"] as Array[String], "the list follows each letter")
	_type("Done")
	assert_true(_screen.binding_buttons("jump").has(get_viewport().gui_get_focus_owner()))


func test_back_closes_the_letters_and_nothing_else() -> void:
	watch_signals(_screen)
	_open_with_the_pad("ProfileName")
	_screen._input(_pad(JOY_BUTTON_B))
	assert_false(_node("Letters").visible)
	assert_eq(get_viewport().gui_get_focus_owner(), _node("ProfileName"))
	assert_signal_not_emitted(_screen, "closed")


func test_a_game_can_show_a_keyboard_of_its_own() -> void:
	_screen.pad_letters = false
	watch_signals(_screen)
	_open_with_the_pad("ProfileName")
	assert_signal_emitted_with_parameters(_screen, "text_wanted", [_node("ProfileName")])
	assert_false(_node("Letters").visible, "Steam's own keyboard, for one")


func test_a_click_on_a_box_opens_letters_on_a_steam_deck_only() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var deck := KeybindDevices.steam_deck
	KeybindDevices.steam_deck = false
	_node("ProfileName").gui_input.emit(click)
	assert_false(_node("Letters").visible, "a keyboard is there to type with")
	KeybindDevices.steam_deck = true
	_node("ProfileName").gui_input.emit(click)
	assert_true(_node("Letters").visible)
	KeybindDevices.steam_deck = deck


func test_a_hidden_screen_forgets_its_letters_and_its_undo_stays() -> void:
	_bind("jump", KEY_F)
	_open_with_the_pad("ProfileName")
	_screen.hide()
	_screen.show()
	assert_false(_node("Letters").visible)
	assert_true(_node("Undo").visible)


func test_a_combo_is_one_step_of_undo() -> void:
	var before := _screen.bindings.duplicate(true)
	KeybindActions.install()
	_screen.begin_capture("jump", 0)
	for code: Key in [KEY_F7, KEY_F8]:
		var down := _key(code)
		down.keycode = code
		Input.parse_input_event(down)
		Input.flush_buffered_events()
	assert_true(KeybindActions.is_combo(_screen.bindings["jump"][0]), str(_screen.bindings["jump"]))
	for code: Key in [KEY_F7, KEY_F8]:
		var up := _key(code)
		up.keycode = code
		up.pressed = false
		Input.parse_input_event(up)
		Input.flush_buffered_events()
	_screen.undo()
	assert_eq(_screen.bindings, before, "not half the combo")


# --- Anything a player may do, in any order -----------------------------------

const KEYS: Array[Key] = [KEY_A, KEY_E, KEY_F, KEY_SPACE, KEY_F9, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_ESCAPE, KEY_DELETE, KEY_TAB]
const PADS: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_DOWN]


func _any_event(rng: RandomNumberGenerator) -> InputEvent:
	if rng.randf() < 0.65:
		var key := _key(KEYS[rng.randi() % KEYS.size()])
		key.pressed = rng.randf() < 0.6
		key.ctrl_pressed = rng.randf() < 0.15
		key.shift_pressed = rng.randf() < 0.15
		return key
	if rng.randf() < 0.8:
		var button := _pad(PADS[rng.randi() % PADS.size()])
		button.pressed = rng.randf() < 0.6
		return button
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X if rng.randf() < 0.5 else JOY_AXIS_TRIGGER_RIGHT
	stick.axis_value = rng.randf_range(-1.0, 1.0) if stick.axis == JOY_AXIS_LEFT_X else rng.randf()
	return stick


func test_a_thousand_random_steps_never_part_the_screen_from_the_game() -> void:
	for start in [1, 2, 3, 4]:
		var rng := RandomNumberGenerator.new()
		rng.seed = start
		_screen.reset_all()
		_screen.search("")
		var names := _screen.visible_actions()
		for i in 250:
			var act: String = names[rng.randi() % names.size()]
			match rng.randi() % 12:
				0, 1:
					_screen.begin_capture(act, rng.randi() % 4)
				2:
					_screen.remove_binding(act, rng.randi() % 3)
				3:
					_screen.reset_action(act)
				4:
					_screen.undo()
				5:
					_screen.search(["", "", "move", "zz", "e", "jump"][rng.randi() % 6])
				6:
					_screen.conflict_rule = rng.randi() % 4 as KeybindStore.ConflictRule
				7:
					_screen._want_text(_screen._profile_name if rng.randf() < 0.5 else _screen._search)
				_:
					_screen._input(_any_event(rng))
			assert_eq(KeybindStore.from_input_map(), _screen.bindings, "seed %d step %d" % [start, i])
			if _screen._letters.is_open() != _node("Letters").visible:
				fail_test("the letters are half open at seed %d step %d" % [start, i])
		_screen.cancel_capture()
		_screen._letters.close()
		while _screen.undo():
			pass
		assert_eq(KeybindStore.load(PATH)["bindings"], _screen.bindings, "the file holds what the screen shows")


func test_a_thousand_random_presses_never_break_map_my_buttons() -> void:
	for start in [1, 2, 3, 4]:
		var rng := RandomNumberGenerator.new()
		rng.seed = start
		var wizard := KeybindWizard.new()
		wizard.device = KeybindWizard.Device.KEYS if start % 2 else KeybindWizard.Device.PAD
		wizard.save_path = PATH
		add_child_autofree(wizard)
		wizard.start(KeybindStore.reset_all())
		for i in 250:
			if wizard.phase == KeybindWizard.Phase.DONE:
				wizard.start(KeybindStore.from_input_map())
			wizard._input(_any_event(rng))
			for act: String in wizard.bindings:
				assert_lte((wizard.bindings[act] as Array).size(), KeybindStore.MAX_BINDINGS)
			assert_between(wizard.step(), 0, wizard.steps().size())
		wizard.cancel()


# --- What a review found (2026-12-16) -----------------------------------------

func _send(code: Key, down := true) -> void:
	var ev := _key(code)
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func test_a_combo_that_starts_with_the_key_in_the_slot_can_be_undone() -> void:
	_bind("interact", KEY_F6)
	var before := _screen.bindings.duplicate(true)
	_screen.begin_capture("jump", 0)  # Space already
	_send(KEY_SPACE)
	_send(KEY_F8)
	assert_true(KeybindActions.is_combo(_screen.bindings["jump"][0]), str(_screen.bindings["jump"]))
	_send(KEY_SPACE, false)
	_send(KEY_F8, false)
	_screen.undo()
	assert_eq(_screen.bindings, before, "the combo alone is undone, not the change before it")


func test_undo_never_puts_defaults_over_keys_a_freed_file_brought() -> void:
	var mine := KeybindStore.reset_all()
	mine["crouch"] = ["key:-:%d" % KEY_F11]
	KeybindStore.save(mine, {}, PATH)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	KeybindStore.apply(KeybindStore.load(PATH)["bindings"])
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	s.begin_capture("jump", 0)
	s.capture_event(_key(KEY_F))
	KeybindAtomicFile.held_seam = Callable()
	s.retry_save()
	assert_eq(s.bindings["crouch"], mine["crouch"], "the file is free and its keys are back")
	s.undo()
	assert_eq(KeybindStore.load(PATH)["bindings"]["crouch"], mine["crouch"], "and Undo leaves them alone")


func test_refresh_forgets_undo_only_when_the_game_has_other_keys() -> void:
	_bind("jump", KEY_F)
	_screen.refresh()
	assert_true(_node("Undo").visible, "nothing changed elsewhere")
	KeybindStore.apply(KeybindStore.reset_all())
	_screen.refresh()
	assert_false(_node("Undo").visible)


func test_a_row_found_by_its_key_stays_after_the_key_changes() -> void:
	_bind("jump", KEY_F9)
	_screen.search("f9")
	_screen.binding_buttons("jump")[0].grab_focus()
	_bind("jump", KEY_F10)
	assert_eq(_rows_shown(), ["jump"] as Array[String])
	assert_true(_screen.binding_buttons("jump").has(get_viewport().gui_get_focus_owner()), "a pad keeps its place")
	_screen.search("f9")
	assert_eq(_rows_shown().size(), 0, "the next search looks again")


func test_a_pad_is_never_stuck_on_an_empty_list() -> void:
	_screen.search("zzzz")
	get_viewport().gui_release_focus()
	_screen._focus_now()
	assert_eq(get_viewport().gui_get_focus_owner(), _node("Search"))


func test_nothing_found_is_said_only_when_nothing_is_there() -> void:
	_screen.show_axes = true
	_screen.search("look stick")
	assert_null(_node("NothingFound"), "its lines stand below")
	_screen.search("zzzz")
	assert_not_null(_node("NothingFound"))


func test_letters_of_a_games_own_box_answer_the_pad() -> void:
	var box := LineEdit.new()
	add_child_autofree(box)
	var letters := KeybindLetters.new()
	add_child_autofree(letters)
	letters.open(box)
	letters._input(_pad(JOY_BUTTON_A))
	assert_eq(box.text, "A", "the confirm button types the letter with the focus")
	letters._input(_pad(JOY_BUTTON_B))
	assert_false(letters.visible, "the back button closes them")
	assert_eq(box.text, "A")
