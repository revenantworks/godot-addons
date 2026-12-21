extends GutTest
## KeybindMotor: one motor assist choice (Off, Some, Full) that sets a group of
## settings through the read_settings() of the classes that own them.

const PATH := "user://test_keybind_motor.cfg"
const Level := KeybindMotor.Level


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_reset_all()
	_clear()


func after_each() -> void:
	_reset_all()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _reset_all() -> void:
	KeybindMotor.reset()
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindAxes.reset()
	KeybindGyro.reset()
	KeybindSettings.reset()
	for name in KeybindActions.toggle_actions():
		KeybindActions.set_toggle(name, bool(KeybindActions.row_of(name).get("toggle", false)))


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_off_is_the_level_of_a_first_run_and_matches_the_defaults() -> void:
	assert_eq(KeybindMotor.level(), Level.OFF)
	assert_true(KeybindMotor.matches(Level.OFF), "fresh settings are Off's")
	assert_false(KeybindMotor.matches(Level.SOME))
	assert_eq(KeybindMotor.current(), Level.OFF)


func test_some_sets_every_setting_of_its_list() -> void:
	var saved := KeybindMotor.apply(Level.SOME)
	assert_eq(KeybindMotor.level(), Level.SOME)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD)
	assert_eq(KeybindAssist.repeat_window(), 150)
	assert_almost_eq(KeybindAxes.deadzone(KeybindAxes.Stick.LEFT), 0.25, 0.0001)
	assert_almost_eq(KeybindAxes.deadzone(KeybindAxes.Stick.RIGHT), 0.25, 0.0001)
	assert_almost_eq(KeybindAxes.trigger_point(KeybindAxes.Trigger.RIGHT), 0.35, 0.0001)
	assert_true(KeybindActions.is_toggle("crouch"), "a held action becomes toggle")
	assert_true(KeybindActions.is_toggle("zoom_in"))
	assert_false(KeybindActions.is_toggle("jump"), "a pressed action stays as it was")
	assert_false(KeybindActions.is_toggle("pause"))
	assert_eq(saved[KeybindMotor.KEY], Level.SOME, "the level goes in what to save")
	assert_eq(saved["assist/mash"], KeybindAssist.Mash.HOLD, "and every setting with it")
	assert_true(saved["toggle/crouch"])
	assert_true(KeybindMotor.matches(Level.SOME))


func test_full_sets_its_list_and_off_puts_every_default_back() -> void:
	KeybindMotor.apply(Level.FULL)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.AUTO)
	assert_eq(KeybindAssist.repeat_window(), 300)
	assert_almost_eq(KeybindAxes.deadzone(KeybindAxes.Stick.LEFT), 0.3, 0.0001)
	assert_almost_eq(KeybindAxes.trigger_point(KeybindAxes.Trigger.LEFT), 0.2, 0.0001)
	assert_true(KeybindActions.is_toggle("crouch"))
	KeybindMotor.apply(Level.OFF)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.TAP)
	assert_eq(KeybindAssist.repeat_window(), 0)
	assert_almost_eq(KeybindAxes.deadzone(KeybindAxes.Stick.LEFT), KeybindAxes.DEFAULT_DEADZONE, 0.0001)
	assert_almost_eq(KeybindAxes.trigger_point(KeybindAxes.Trigger.LEFT), KeybindAxes.DEFAULT_TRIGGER_POINT, 0.0001)
	assert_false(KeybindActions.is_toggle("crouch"), "back to hold")
	assert_true(KeybindMotor.matches(Level.OFF))


func test_off_keeps_an_action_whose_default_is_toggle() -> void:
	var table: Array[Dictionary] = []
	for row in KeybindActions.DEFAULT_ACTIONS:
		table.append(row.duplicate(true))
	for row in table:
		if row["name"] == "zoom_out":
			row["toggle"] = true
	KeybindActions.configure(table)
	KeybindActions.install()
	assert_true(KeybindActions.is_toggle("zoom_out"), "the table makes it toggle")
	KeybindMotor.apply(Level.SOME)
	KeybindMotor.apply(Level.OFF)
	assert_true(KeybindActions.is_toggle("zoom_out"), "Off puts back the table's toggle, not hold")
	assert_false(KeybindActions.is_toggle("crouch"))


func test_the_shipped_levels_are_sound() -> void:
	assert_eq(KeybindMotor.unreset_keys(), [] as Array[String], "Off undoes every other level")
	for value: int in Level.values():
		assert_eq(KeybindMotor.unknown_keys(value), [] as Array[String], "every key has a reader")


func test_a_level_that_off_does_not_undo_is_named() -> void:
	KeybindMotor.levels[Level.FULL]["gyro/enabled"] = true
	assert_eq(KeybindMotor.unreset_keys(), ["gyro/enabled"] as Array[String])
	KeybindMotor.levels[Level.OFF]["gyro/enabled"] = false
	assert_eq(KeybindMotor.unreset_keys(), [] as Array[String])


func test_a_key_no_class_reads_is_named() -> void:
	KeybindMotor.levels[Level.SOME]["assist/mashh"] = 1
	assert_eq(KeybindMotor.unknown_keys(Level.SOME), ["assist/mashh"] as Array[String])


func test_the_developer_defines_a_level_and_each_value_is_held_in_range() -> void:
	KeybindMotor.levels[Level.SOME] = {
		"gyro/enabled": true,
		"gyro/sensitivity_x": 9.0,
		"axes/sensitivity_stick_x": 0.5,
		"axes/deadzone_left": 5.0,
		"assist/rumble_0": 0.0,
		"assist/mash": "fast",
	}
	KeybindMotor.apply(Level.SOME)
	assert_true(KeybindGyro.enabled, "gyro is set like any other setting")
	assert_almost_eq(KeybindGyro.sensitivity_x, KeybindGyro.SENSITIVITY_MAX, 0.0001, "held in range")
	assert_almost_eq(KeybindAxes.sensitivity("stick_x"), 0.5, 0.0001)
	assert_almost_eq(KeybindAxes.deadzone(KeybindAxes.Stick.LEFT), KeybindAxes.DEADZONE_MAX, 0.0001)
	assert_eq(KeybindAssist.rumble_strength(), 0.0)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.TAP, "a value of the wrong type is left out")


func test_a_value_that_is_not_a_level_changes_nothing() -> void:
	KeybindMotor.apply(Level.SOME)
	KeybindMotor.apply(7)
	assert_eq(KeybindMotor.level(), Level.SOME)
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD)


func test_a_change_by_hand_leaves_no_level_matching() -> void:
	KeybindMotor.apply(Level.FULL)
	assert_eq(KeybindMotor.current(), Level.FULL)
	KeybindAssist.set_mash(KeybindAssist.Mash.TAP)
	assert_eq(KeybindMotor.current(), -1, "the player's own mix")
	KeybindAssist.set_mash(KeybindAssist.Mash.AUTO)
	assert_eq(KeybindMotor.current(), Level.FULL, "positive control: back to Full")


func test_the_capture_wait_follows_the_level() -> void:
	assert_eq(KeybindMotor.listen_seconds(6), 6, "Off keeps the screen's own")
	KeybindMotor.apply(Level.SOME)
	assert_eq(KeybindMotor.listen_seconds(6), 10)
	KeybindMotor.apply(Level.FULL)
	assert_eq(KeybindMotor.listen_seconds(6), 0, "Full waits for ever")
	KeybindMotor.apply(Level.OFF)
	assert_eq(KeybindMotor.listen_seconds(4), 4)


func test_the_controls_screen_waits_as_long_as_the_level_says() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	add_child_autofree(screen)
	await wait_process_frames(2)
	KeybindMotor.apply(Level.SOME, screen)
	screen.begin_capture("jump", 0)
	assert_eq(screen._seconds_left, 10)
	screen.cancel_capture()
	KeybindMotor.apply(Level.OFF, screen)
	screen.begin_capture("jump", 0)
	assert_eq(screen._seconds_left, screen.capture_seconds, "Off: the screen's own wait")
	screen.cancel_capture()


func test_the_level_goes_through_the_save_file() -> void:
	assert_eq(KeybindStore.write_settings(KeybindMotor.apply(Level.FULL), PATH), OK)
	_reset_all()
	var stored: Dictionary = KeybindStore.load(PATH, false)["settings"]
	KeybindMotor.read_settings(stored)
	KeybindAssist.read_settings(stored)
	KeybindAxes.read_settings(stored)
	KeybindActions.read_toggles(stored)
	KeybindPress.read_settings(stored)
	assert_eq(KeybindMotor.level(), Level.FULL)
	assert_eq(KeybindMotor.current(), Level.FULL, "every setting came back")
	KeybindMotor.read_settings({KeybindMotor.KEY: "full"})
	KeybindMotor.read_settings({KeybindMotor.KEY: 9})
	assert_eq(KeybindMotor.level(), Level.FULL, "a wrong value is left out")


func test_the_choice_is_a_basic_setting_of_the_controls_view() -> void:
	assert_eq(KeybindTiers.tier_of("motor"), KeybindTiers.Tier.BASIC)
	assert_eq(KeybindTiers.setting_of_key(KeybindMotor.KEY), "motor")
	assert_eq(KeybindTiers.setting_of_key("assist/mash"), "mash", "the other assist keys keep theirs")


func test_the_settings_menu_offers_the_levels_applies_and_saves() -> void:
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	var pick := menu.find_child("Motor assists", true, false) as OptionButton
	assert_not_null(pick)
	assert_eq(pick.item_count, 3)
	assert_eq(pick.get_item_text(2), "Full")
	assert_eq(pick.selected, pick.get_item_index(Level.OFF), "shows Off on a first run")
	pick.select(pick.get_item_index(Level.FULL))
	pick.item_selected.emit(pick.get_item_index(Level.FULL))
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.AUTO)
	var mash := menu.find_child("Mash events", true, false) as OptionButton
	assert_eq(mash.get_selected_id(), KeybindAssist.Mash.AUTO, "the mash row moved with it")
	var repeat := menu.find_child("Repeat filter", true, false) as HSlider
	assert_eq(int(repeat.value), 300, "and the repeat filter row")
	assert_eq(int(KeybindStore.get_setting(KeybindMotor.KEY, -1, PATH)), Level.FULL, "the level is saved")
	assert_eq(int(KeybindStore.get_setting("assist/repeat_ms", -1, PATH)), 300)
	assert_almost_eq(float(KeybindStore.get_setting("axes/deadzone_left", -1.0, PATH)), 0.3, 0.0001, "an axes setting too")
	assert_true(bool(KeybindStore.get_setting("toggle/crouch", false, PATH)), "and the toggles")
	mash.select(mash.get_item_index(KeybindAssist.Mash.TAP))
	mash.item_selected.emit(mash.get_item_index(KeybindAssist.Mash.TAP))
	assert_eq(pick.selected, -1, "a change by hand leaves no level shown")
