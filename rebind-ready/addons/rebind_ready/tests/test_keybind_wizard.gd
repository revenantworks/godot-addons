extends GutTest
## KeybindWizard, "Map my buttons": it walks the actions in order, one input a
## step, with Skip, Back and Cancel, asks swap or pick on a taken input, shows a
## summary to keep or revert, and saves the map as a profile the player names.

const PATH := "user://test_keybind_wizard.cfg"
const Phase := KeybindWizard.Phase
const Device := KeybindWizard.Device

var _wiz: KeybindWizard


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	KeybindSettings.reset()
	_clear()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindSettings.reset()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	_clear()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".bad", ".lock"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


func _open(device := Device.PAD, path := PATH) -> KeybindWizard:
	_wiz = KeybindWizard.new()
	_wiz.device = device
	_wiz.save_path = path
	add_child_autofree(_wiz)
	_wiz.size = Vector2(800, 600)
	_wiz.start(KeybindStore.reset_all())
	await wait_process_frames(1)
	return _wiz


func _to(action: String) -> void:
	while _wiz.action() != action and _wiz.phase == Phase.LISTEN:
		_wiz.skip()
	assert_eq(_wiz.action(), action, "reached %s" % action)


static func _button(index: JoyButton, down := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = index
	ev.pressed = down
	return ev


static func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


static func _key(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	return ev


func _push(ev: InputEvent) -> void:
	_wiz.get_viewport().push_input(ev, true)
	await wait_process_frames(1)


func _press(index: JoyButton) -> void:
	await _push(_button(index))
	await _push(_button(index, false))


func _finish() -> void:
	while _wiz.phase == Phase.LISTEN:
		_wiz.skip()


# --- the walk -----------------------------------------------------------------

func test_the_steps_go_movement_then_camera_then_the_rest() -> void:
	await _open()
	assert_eq(_wiz.steps(), ["move_up", "move_down", "move_left", "move_right", "zoom_in", "zoom_out",
			"jump", "interact", "attack", "crouch", "quick_save", "quick_load", "pause", "fullscreen_toggle"] as Array[String],
			"movement, then aim, then the rest in table order; no developer row")
	assert_eq(_wiz.phase, Phase.LISTEN)
	assert_eq(_wiz.step(), 0)
	_wiz.first_groups = PackedStringArray(["Game"])
	_wiz.start(KeybindStore.reset_all())
	assert_eq(_wiz.steps()[0], "quick_save", "your game names the groups that come first")


func test_a_pad_button_maps_the_step_and_moves_on() -> void:
	await _open()
	_to("jump")
	assert_string_contains(_wiz.prompt_text(), "Jump")
	assert_string_contains(_wiz.prompt_text(), KeybindActions.label("joy:-:%d" % JOY_BUTTON_A), "it shows the button in use")
	await _push(_button(JOY_BUTTON_Y))
	assert_eq(_wiz.bindings["jump"], ["key:-:%d" % KEY_SPACE, "joy:-:%d" % JOY_BUTTON_Y], "the pad's binding is replaced, the key kept")
	assert_eq(_wiz.action(), "interact", "and the next step starts")
	await _push(_key(KEY_K))
	assert_eq(_wiz.action(), "interact", "a key does not map a pad step")
	assert_string_contains(_wiz.status_text, "pad")


func test_a_stick_maps_once_and_waits_to_be_let_go() -> void:
	await _open()
	assert_eq(_wiz.action(), "move_up")
	await _push(_axis(JOY_AXIS_RIGHT_Y, -0.9))
	assert_eq(_wiz.bindings["move_up"][2], "axis-:-:%d" % JOY_AXIS_RIGHT_Y)
	assert_eq(_wiz.action(), "move_down")
	await _push(_axis(JOY_AXIS_RIGHT_Y, -0.95))
	await _push(_axis(JOY_AXIS_RIGHT_Y, 0.9))
	assert_eq(_wiz.action(), "move_down", "the stick still pushed from the last step maps nothing")
	await _push(_axis(JOY_AXIS_RIGHT_Y, 0.0))
	await _push(_axis(JOY_AXIS_RIGHT_Y, 0.9))
	assert_eq(_wiz.bindings["move_down"][2], "axis+:-:%d" % JOY_AXIS_RIGHT_Y, "let go, the next push maps")


func test_a_trigger_maps_like_a_button() -> void:
	await _open()
	_to("attack")
	await _push(_axis(JOY_AXIS_TRIGGER_LEFT, 0.8))
	assert_eq(_wiz.bindings["attack"], ["mouse:-:1", "axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT])


func test_keys_mode_maps_keys_and_the_mouse_and_leaves_the_pad_alone() -> void:
	await _open(Device.KEYS)
	assert_string_contains(_wiz.prompt_text(), "key")
	await _push(_key(KEY_I))
	assert_eq(_wiz.bindings["move_up"], ["key:-:%d" % KEY_I, "key:-:%d" % KEY_UP, "axis-:-:1"], "the first key is replaced")
	await _push(_button(JOY_BUTTON_X))
	assert_eq(_wiz.action(), "move_down", "a pad button does not map a keys step")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	assert_true(_wiz.capture_event(click))
	assert_eq(_wiz.bindings["move_down"][0], "mouse:-:%d" % MOUSE_BUTTON_RIGHT, "a mouse button maps")


func test_skip_keeps_and_back_undoes() -> void:
	await _open()
	_wiz.back()
	assert_eq(_wiz.step(), 0, "nothing before the first step")
	await _push(_axis(JOY_AXIS_RIGHT_Y, -0.9))
	await _push(_axis(JOY_AXIS_RIGHT_Y, 0.0))
	_wiz.skip()
	assert_eq(_wiz.action(), "move_left")
	assert_eq(_wiz.bindings["move_down"], KeybindActions.defaults_for("move_down"), "a skipped step keeps its keys")
	_wiz.back()
	_wiz.back()
	assert_eq(_wiz.action(), "move_up")
	assert_eq(_wiz.bindings["move_up"], KeybindActions.defaults_for("move_up"), "back takes the step's change away")


func test_cancel_changes_nothing() -> void:
	await _open()
	watch_signals(_wiz)
	_to("jump")
	await _push(_button(JOY_BUTTON_Y))
	_wiz.cancel()
	assert_signal_emitted_with_parameters(_wiz, "finished", [false])
	assert_eq(_wiz.phase, Phase.DONE)
	assert_false(KeybindActions.tokens_in_map("jump").has("joy:-:%d" % JOY_BUTTON_Y), "nothing applied")
	assert_false(FileAccess.file_exists(PATH), "nothing saved")


# --- the menu while listening ------------------------------------------------

func test_start_opens_a_menu_that_can_also_bind_start() -> void:
	await _open()
	_to("quick_save")
	await _press(JOY_BUTTON_START)
	assert_eq(_wiz.phase, Phase.MENU, "every other button binds, so Start opens the choices")
	assert_eq(_wiz.action(), "quick_save")
	_wiz.resume()
	assert_eq(_wiz.phase, Phase.LISTEN)
	await _push(_key(KEY_ESCAPE))
	assert_eq(_wiz.phase, Phase.MENU, "Esc opens them too")
	_wiz.use_start()
	assert_eq(_wiz.phase, Phase.CONFLICT, "Start is the pause menu's")
	assert_eq(_wiz.conflict_holder(), "pause")


func test_esc_opens_a_menu_that_can_also_bind_esc() -> void:
	await _open(Device.KEYS)
	_to("move_left")
	await _push(_key(KEY_ESCAPE))
	assert_eq(_wiz.phase, Phase.MENU, "Esc opens the choices")
	var use := _wiz.find_child("UseEsc", true, false) as Button
	assert_not_null(use, "one of them binds Esc")
	assert_eq(use.text, "Use Escape for Move left")
	use.pressed.emit()
	assert_eq(_wiz.phase, Phase.CONFLICT, "Esc is the pause menu's")
	assert_eq(_wiz.conflict_holder(), "pause")
	_wiz.swap()
	assert_has(_wiz.bindings["move_left"], "key:-:%d" % KEY_ESCAPE)


func test_esc_twice_leaves_map_my_buttons_and_changes_nothing() -> void:
	await _open(Device.KEYS)
	var before: Dictionary = _wiz.bindings.duplicate(true)
	watch_signals(_wiz)
	await _push(_key(KEY_ESCAPE))
	assert_eq(_wiz.phase, Phase.MENU, "the first Esc opens the choices")
	var hint := _wiz.find_child("Hint", true, false) as Label
	assert_not_null(hint)
	assert_eq(hint.text, "Press Escape again to leave Map my buttons.", "and says what the second does")
	await _push(_key(KEY_ESCAPE))
	assert_eq(_wiz.phase, Phase.DONE, "the second leaves")
	assert_signal_emitted_with_parameters(_wiz, "finished", [false])
	assert_eq(_wiz.bindings, before, "nothing changed")


func test_the_pads_back_button_still_goes_back_to_the_step() -> void:
	await _open()
	await _press(JOY_BUTTON_START)
	assert_eq(_wiz.phase, Phase.MENU)
	await _press(JOY_BUTTON_B)
	assert_eq(_wiz.phase, Phase.LISTEN, "B goes back to waiting, as before")


func test_the_pad_menu_offers_start_and_not_esc() -> void:
	await _open()
	await _press(JOY_BUTTON_START)
	assert_null(_wiz.find_child("UseEsc", true, false), "a pad step takes no key")
	assert_not_null(_wiz.find_child("UseStart", true, false))


func test_the_menu_answers_the_pad_with_the_nintendo_swap() -> void:
	await _open()
	KeybindSettings.set_swap_confirm(true)
	await _press(JOY_BUTTON_START)
	assert_eq(_wiz.phase, Phase.MENU)
	await _press(JOY_BUTTON_A)
	assert_eq(_wiz.phase, Phase.LISTEN, "swapped: the bottom button goes back, to listening")
	await _press(JOY_BUTTON_START)
	var focused := get_viewport().gui_get_focus_owner() as Button
	assert_not_null(focused, "the menu takes the focus")
	assert_eq(String(focused.name), "Resume")
	await _press(JOY_BUTTON_B)
	assert_eq(_wiz.phase, Phase.LISTEN, "swapped: the right button presses Go on")
	assert_eq(_wiz.action(), "move_up", "and nothing was bound")


# --- conflicts ---------------------------------------------------------------

func test_a_taken_button_asks_swap_or_pick_another() -> void:
	await _open()
	_to("jump")
	await _push(_button(JOY_BUTTON_B))
	assert_eq(_wiz.phase, Phase.CONFLICT)
	assert_eq(_wiz.conflict_holder(), "crouch")
	assert_string_contains(_wiz.status_text, "Crouch")
	assert_eq(_wiz.bindings["jump"][1], "joy:-:%d" % JOY_BUTTON_A, "nothing moves before the answer")
	_wiz.pick_again()
	assert_eq(_wiz.phase, Phase.LISTEN)
	assert_eq(_wiz.action(), "jump")
	await _push(_button(JOY_BUTTON_B, false))
	await _push(_button(JOY_BUTTON_B))
	_wiz.swap()
	assert_eq(_wiz.bindings["jump"][1], "joy:-:%d" % JOY_BUTTON_B)
	assert_eq(_wiz.bindings["crouch"][1], "joy:-:%d" % JOY_BUTTON_A, "Crouch takes Jump's old button")
	assert_eq(_wiz.action(), "interact")


# --- the end -------------------------------------------------------------------

func test_the_summary_lists_the_changes_and_revert_keeps_nothing() -> void:
	await _open()
	watch_signals(_wiz)
	_to("jump")
	await _push(_button(JOY_BUTTON_B))
	_wiz.swap()
	_finish()
	assert_eq(_wiz.phase, Phase.SUMMARY)
	var changed: Array = _wiz.changes().map(func(c: Dictionary) -> String: return c["action"])
	assert_eq(changed, ["jump", "crouch"], "the swap shows on both")
	assert_string_contains(_wiz.summary_text(), "Jump")
	_wiz.revert()
	assert_signal_emitted_with_parameters(_wiz, "finished", [false])
	assert_eq(_wiz.bindings, KeybindStore.reset_all(), "revert puts every key back")
	assert_false(FileAccess.file_exists(PATH))


func test_keep_saves_a_named_profile_and_puts_it_in_use() -> void:
	await _open()
	watch_signals(_wiz)
	_to("jump")
	await _push(_button(JOY_BUTTON_Y))
	_finish()
	_wiz.keep()
	assert_eq(_wiz.phase, Phase.NAME)
	assert_eq(_wiz.profile_name(), "My pad", "a name is offered, so a pad player can just say Done")
	_wiz.confirm_name()
	assert_signal_emitted_with_parameters(_wiz, "finished", [true])
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "My pad"] as Array[String])
	assert_eq(KeybindStore.active_profile(PATH), "My pad", "the new profile is in use")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"][1], "joy:-:%d" % JOY_BUTTON_Y, "saved")
	assert_true(KeybindActions.tokens_in_map("jump").has("joy:-:%d" % JOY_BUTTON_Y), "and applied")
	var back := KeybindStore.switch_profile(_wiz.bindings, "Default", PATH)
	assert_eq(back["bindings"]["jump"][1], "joy:-:%d" % JOY_BUTTON_A, "the old keys wait under their profile")


func test_the_name_can_be_typed_with_the_pad() -> void:
	await _open()
	_finish()
	_wiz.keep()
	await wait_process_frames(1)
	for label in ["A", "Z", "0", "9", "Space", "Delete", "Done"]:
		assert_not_null(_wiz.find_child("Key " + label, true, false), "an on-screen key %s" % label)
	_wiz.set_profile_name("")
	(_wiz.find_child("Key K", true, false) as Button).grab_focus()
	await _press(JOY_BUTTON_A)
	(_wiz.find_child("Key 2", true, false) as Button).grab_focus()
	await _press(JOY_BUTTON_A)
	assert_eq(_wiz.profile_name(), "K2", "the pad's confirm button types the focused key")
	(_wiz.find_child("Key Delete", true, false) as Button).grab_focus()
	await _press(JOY_BUTTON_A)
	assert_eq(_wiz.profile_name(), "K")
	var line := _wiz.find_child("Name", true, false) as LineEdit
	assert_not_null(line, "a keyboard types in the box")
	assert_eq(line.text, "K")


func test_an_existing_name_asks_before_it_is_replaced() -> void:
	await _open()
	assert_eq(KeybindStore.copy_profile(KeybindStore.reset_all(), "Default", "Couch", PATH), OK)
	_to("jump")
	await _push(_button(JOY_BUTTON_Y))
	_finish()
	_wiz.keep()
	assert_eq(_wiz.profile_name(), "My pad")
	_wiz.set_profile_name("Couch")
	_wiz.confirm_name()
	assert_eq(_wiz.phase, Phase.REPLACE, "it asks first")
	assert_eq(KeybindStore.active_profile(PATH), "Default", "nothing saved yet")
	_wiz.rename()
	assert_eq(_wiz.phase, Phase.NAME)
	_wiz.confirm_name()
	_wiz.replace()
	assert_eq(_wiz.phase, Phase.DONE)
	assert_eq(KeybindStore.profile_names(PATH), ["Couch", "Default"] as Array[String], "replaced, not added")
	assert_eq(KeybindStore.active_profile(PATH), "Couch")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"][1], "joy:-:%d" % JOY_BUTTON_Y)


func test_a_blank_name_is_refused() -> void:
	await _open()
	_finish()
	_wiz.keep()
	_wiz.set_profile_name("   ")
	_wiz.confirm_name()
	assert_eq(_wiz.phase, Phase.NAME)
	assert_string_contains(_wiz.status_text, "name")


func test_without_a_save_path_keep_applies_only() -> void:
	await _open(Device.PAD, "")
	_to("jump")
	await _push(_button(JOY_BUTTON_Y))
	_finish()
	_wiz.keep()
	assert_eq(_wiz.phase, Phase.DONE, "no file, so no name to ask")
	assert_true(KeybindActions.tokens_in_map("jump").has("joy:-:%d" % JOY_BUTTON_Y))


func test_the_words_follow_the_prompt_style() -> void:
	await _open()
	_to("jump")
	KeybindSettings.set_prompt_style(KeybindSettings.PromptStyle.PLAYSTATION)
	_wiz.refresh()
	assert_string_contains(_wiz.prompt_text(), "Cross", "the prompts picker names the buttons")

# --- Shift, Ctrl, Alt and Meta alone ------------------------------------------

func test_shift_alone_binds_when_it_is_let_go() -> void:
	await _open(Device.KEYS)
	_to("jump")
	_wiz._input(_key(KEY_SHIFT))
	assert_eq(_wiz.action(), "jump", "down, it may still become Shift and a key")
	_wiz._input(_key(KEY_SHIFT, false))
	assert_true(KeybindActions.holds(_wiz.bindings["jump"], "mod:-:%d" % KEY_SHIFT), str(_wiz.bindings["jump"]))
	assert_ne(_wiz.action(), "jump", "and the run goes on")


func test_every_modifier_binds_alone() -> void:
	await _open(Device.KEYS)
	for code: Key in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		var act := _wiz.action()
		_wiz._input(_key(code))
		_wiz._input(_key(code, false))
		assert_true(KeybindActions.holds(_wiz.bindings[act], "mod:-:%d" % code), OS.get_keycode_string(code))


func test_shift_and_a_key_bind_as_one_and_the_let_go_binds_nothing() -> void:
	await _open(Device.KEYS)
	_to("jump")
	_wiz._input(_key(KEY_SHIFT))
	var f := _key(KEY_F9)
	f.shift_pressed = true
	_wiz._input(f)
	assert_true(KeybindActions.holds(_wiz.bindings["jump"], "key:S:%d" % KEY_F9), str(_wiz.bindings["jump"]))
	var next := _wiz.action()
	var had: Array = _wiz.bindings[next].duplicate()
	_wiz._input(_key(KEY_F9, false))
	_wiz._input(_key(KEY_SHIFT, false))
	assert_eq(_wiz.action(), next, "the Shift of the last step is not this step's answer")
	assert_eq(_wiz.bindings[next], had)


func test_a_shift_held_over_a_skip_binds_nothing() -> void:
	await _open(Device.KEYS)
	_wiz._input(_key(KEY_SHIFT))
	_wiz.skip()
	var next := _wiz.action()
	_wiz._input(_key(KEY_SHIFT, false))
	assert_eq(_wiz.action(), next)


func test_a_shift_another_action_has_asks_and_a_second_one_is_heard() -> void:
	await _open(Device.KEYS)
	var first := _wiz.action()
	_wiz._input(_key(KEY_SHIFT))
	_wiz._input(_key(KEY_SHIFT, false))
	assert_ne(_wiz.action(), first)
	_wiz._input(_key(KEY_SHIFT))
	_wiz._input(_key(KEY_SHIFT, false))
	assert_eq(_wiz.phase, Phase.CONFLICT)
	assert_eq(_wiz.conflict_holder(), first)


func test_shift_in_a_run_for_the_pad_is_told_and_not_bound() -> void:
	await _open(Device.PAD)
	var act := _wiz.action()
	_wiz._input(_key(KEY_SHIFT))
	_wiz._input(_key(KEY_SHIFT, false))
	assert_eq(_wiz.action(), act)
	assert_string_contains(_wiz.status_text, "not your gamepad")


func test_a_modifier_let_go_at_a_question_is_not_held_for_ever() -> void:
	await _open(Device.KEYS)
	var first := _wiz.action()
	_wiz._input(_key(KEY_SHIFT))
	var chord := _key(KEY_F9)
	chord.shift_pressed = true
	_wiz.bindings[_wiz.steps()[1]] = ["key:S:%d" % KEY_F9]
	_wiz._input(chord)
	assert_eq(_wiz.phase, Phase.CONFLICT)
	_wiz._input(_key(KEY_F9, false))
	_wiz._input(_key(KEY_SHIFT, false))
	_wiz.swap()
	assert_ne(_wiz.action(), first)
	var act := _wiz.action()
	_wiz._input(_key(KEY_CTRL))
	_wiz._input(_key(KEY_CTRL, false))
	assert_true(KeybindActions.holds(_wiz.bindings[act], "mod:-:%d" % KEY_CTRL), str(_wiz.bindings[act]))


func test_one_push_of_the_stick_moves_the_summary_one_step() -> void:
	await _open(Device.PAD)
	while _wiz.phase == Phase.LISTEN:
		_wiz.skip()
	var list := _wiz.find_child("SummaryList", true, false) as ScrollContainer
	(list.get_child(0) as Label).text = "line\n".repeat(80)
	await wait_process_frames(2)
	for value in [0.6, 0.7, 0.8, 0.9, 1.0]:
		_wiz._input(_axis(JOY_AXIS_LEFT_Y, value))
	var once := list.scroll_vertical
	assert_gt(once, 0)
	assert_lte(once, KeybindWizard.SCROLL_STEP)
	_wiz._input(_axis(JOY_AXIS_LEFT_Y, 0.0))
	_wiz._input(_axis(JOY_AXIS_LEFT_Y, 1.0))
	assert_eq(list.scroll_vertical, once * 2, "let go and pushed again: one more")
