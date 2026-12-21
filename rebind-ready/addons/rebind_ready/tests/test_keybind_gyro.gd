extends GutTest
## Gyro aim: KeybindGyro keeps on or off, sensitivity, invert, the ratchet and
## each pad's calibration; the settings file keeps them between runs; the
## Controls screen shows them only while a pad with motion sensors is there.

const PATH := "user://test_keybind_gyro.cfg"


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindAxes.reset()
	KeybindGyro.reset()
	KeybindGyro.preview = false
	_clear()


func after_each() -> void:
	KeybindAxes.reset()
	KeybindGyro.reset()
	KeybindGyro.preview = false
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _open(axes := true) -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = axes
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return s


func test_the_engine_check_matches_the_engine() -> void:
	assert_eq(KeybindGyro.supported(), ClassDB.class_has_method("Input", "has_joy_motion_sensors"))


func test_the_defaults_leave_gyro_off() -> void:
	assert_false(KeybindGyro.enabled)
	assert_eq(KeybindGyro.sensitivity_x, 1.0)
	assert_eq(KeybindGyro.sensitivity_y, 1.0)
	assert_false(KeybindGyro.invert_x)
	assert_false(KeybindGyro.invert_y)
	assert_eq(KeybindGyro.ratchet, KeybindGyro.Ratchet.HOLD_TO_PAUSE)
	assert_eq(KeybindGyro.aim_from_rate(Vector3(1, 1, 0), false), Vector2.ZERO)


func test_no_pad_with_sensors_means_no_gyro() -> void:
	assert_eq(KeybindGyro.sensor_device(), -1)
	assert_false(KeybindGyro.has_sensors(0))
	assert_false(KeybindGyro.available())
	KeybindGyro.enabled = true
	assert_eq(KeybindGyro.aim(0), Vector2.ZERO)


func test_turning_the_pad_turns_the_aim() -> void:
	KeybindGyro.enabled = true
	# Yaw (around Y) turns left and right, pitch (around X) up and down; a
	# pad turned left and tipped up aims left and up.
	assert_eq(KeybindGyro.aim_from_rate(Vector3(0.5, 1.0, 0.0), false), Vector2(-1.0, -0.5))
	assert_eq(KeybindGyro.aim_from_rate(Vector3(0.0, 0.0, 3.0), false), Vector2.ZERO)


func test_sensitivity_and_invert_shape_the_aim() -> void:
	KeybindGyro.enabled = true
	KeybindGyro.set_sensitivity_x(2.0)
	KeybindGyro.set_sensitivity_y(0.5)
	KeybindGyro.invert_y = true
	assert_eq(KeybindGyro.aim_from_rate(Vector3(-1.0, -1.0, 0.0), false), Vector2(2.0, -0.5))
	KeybindGyro.invert_x = true
	assert_eq(KeybindGyro.aim_from_rate(Vector3(-1.0, -1.0, 0.0), false), Vector2(-2.0, -0.5))


func test_the_space_defaults_to_player_space() -> void:
	assert_eq(KeybindGyro.space, KeybindGyro.Space.PLAYER)
	assert_eq(KeybindGyro.deadband, 0.0, "the deadband starts off")


func test_without_gravity_player_space_reads_the_pad_yaw() -> void:
	var rate := Vector3(0.2, 1.0, 0.5)
	assert_eq(KeybindGyro.turn_in_space(rate), Vector2(1.0, 0.2), "no gravity: local yaw")
	assert_eq(KeybindGyro.turn_in_space(rate, Vector3.ZERO, KeybindGyro.Space.WORLD), Vector2(1.0, 0.2))


func test_player_space_turns_the_same_flat_or_upright() -> void:
	var down := Vector3(0, -9.8, 0)
	var flat := KeybindGyro.turn_in_space(Vector3(0, 1.0, 0), down)
	assert_almost_eq(flat.x, 1.0, 0.0001, "flat: a turn about the pad's up axis")
	var upright := KeybindGyro.turn_in_space(Vector3(0, 0, 1.0), Vector3(0, 0, -9.8))
	assert_almost_eq(upright.x, 1.0, 0.0001, "upright: the same turn reads around the pad's Z")
	var tip := KeybindGyro.turn_in_space(Vector3(1.0, 0, 0), down)
	assert_almost_eq(tip.x, 0.0, 0.0001, "tipping the pad never turns the aim")
	assert_almost_eq(tip.y, 1.0, 0.0001, "it tips the aim up")


func test_player_space_never_turns_faster_than_the_pad() -> void:
	var down := Vector3(0, -1, -1)
	var turn := KeybindGyro.turn_in_space(Vector3(0, 1.0, 1.0), down)
	assert_true(absf(turn.x) <= Vector2(1.0, 1.0).length() + 0.0001, "capped at the yaw and roll together")


func test_local_roll_steers_like_a_wheel() -> void:
	var turn := KeybindGyro.turn_in_space(Vector3(0.3, 0.9, 1.0), Vector3(0, -1, 0), KeybindGyro.Space.LOCAL_ROLL)
	assert_eq(turn, Vector2(1.0, 0.3))
	KeybindGyro.enabled = true
	KeybindGyro.space = KeybindGyro.Space.LOCAL_ROLL
	assert_almost_eq(KeybindGyro.aim_from_rate(Vector3(0, 0, 2.0), false).x, -2.0, 0.0001, "aim_from_rate uses the space")


func test_world_space_reads_turn_and_tilt_against_gravity() -> void:
	var turn := KeybindGyro.turn_in_space(Vector3(0.5, 1.0, 0), Vector3(0, -1, 0), KeybindGyro.Space.WORLD)
	assert_almost_eq(turn.x, 1.0, 0.0001)
	assert_almost_eq(turn.y, 0.5, 0.0001)


func test_the_deadband_fades_a_shake_and_keeps_a_turn() -> void:
	KeybindGyro.set_deadband(4.0)
	var limit := deg_to_rad(4.0)
	assert_eq(KeybindGyro.steady(Vector2(limit * 2.0, 0)), Vector2(limit * 2.0, 0), "a real turn passes whole")
	var half := KeybindGyro.steady(Vector2(limit * 0.5, 0))
	assert_almost_eq(half.x, limit * 0.25, 0.000001, "half the deadband comes out at a quarter")
	assert_eq(KeybindGyro.steady(Vector2.ZERO), Vector2.ZERO)
	KeybindGyro.set_deadband(99.0)
	assert_eq(KeybindGyro.deadband, KeybindGyro.DEADBAND_MAX, "clamped at the top")
	KeybindGyro.set_deadband(-1.0)
	assert_eq(KeybindGyro.deadband, 0.0, "clamped at off")


func test_sensitivity_stays_inside_its_range() -> void:
	KeybindGyro.set_sensitivity_x(99.0)
	KeybindGyro.set_sensitivity_y(0.0)
	assert_eq(KeybindGyro.sensitivity_x, KeybindGyro.SENSITIVITY_MAX)
	assert_eq(KeybindGyro.sensitivity_y, KeybindGyro.SENSITIVITY_MIN)


func test_holding_the_ratchet_pauses_the_aim() -> void:
	KeybindGyro.enabled = true
	var rate := Vector3(0.0, 1.0, 0.0)
	assert_eq(KeybindGyro.aim_from_rate(rate, false), Vector2(-1.0, 0.0))
	assert_eq(KeybindGyro.aim_from_rate(rate, true), Vector2.ZERO)


func test_the_ratchet_can_turn_aim_on_while_held() -> void:
	KeybindGyro.enabled = true
	KeybindGyro.ratchet = KeybindGyro.Ratchet.HOLD_TO_AIM
	var rate := Vector3(0.0, 1.0, 0.0)
	assert_eq(KeybindGyro.aim_from_rate(rate, false), Vector2.ZERO)
	assert_eq(KeybindGyro.aim_from_rate(rate, true), Vector2(-1.0, 0.0))


func test_the_ratchet_is_an_action_the_game_binds() -> void:
	assert_eq(KeybindGyro.ratchet_action, &"gyro_ratchet")
	assert_false(KeybindGyro.ratchet_held(), "no such action in the Input Map: not held")


func test_the_settings_go_round_the_save_file() -> void:
	KeybindGyro.enabled = true
	KeybindGyro.set_sensitivity_x(2.5)
	KeybindGyro.set_sensitivity_y(0.4)
	KeybindGyro.invert_y = true
	KeybindGyro.ratchet = KeybindGyro.Ratchet.HOLD_TO_AIM
	KeybindGyro.space = KeybindGyro.Space.WORLD
	KeybindGyro.set_deadband(2.5)
	assert_eq(KeybindStore.write_settings(KeybindGyro.settings(), PATH), OK)
	KeybindGyro.reset()
	var loaded := KeybindStore.load(PATH)
	KeybindGyro.read_settings(loaded["settings"])
	assert_true(KeybindGyro.enabled)
	assert_almost_eq(KeybindGyro.sensitivity_x, 2.5, 0.0001)
	assert_almost_eq(KeybindGyro.sensitivity_y, 0.4, 0.0001)
	assert_false(KeybindGyro.invert_x)
	assert_true(KeybindGyro.invert_y)
	assert_eq(KeybindGyro.ratchet, KeybindGyro.Ratchet.HOLD_TO_AIM)
	assert_eq(KeybindGyro.space, KeybindGyro.Space.WORLD)
	assert_almost_eq(KeybindGyro.deadband, 2.5, 0.0001)


func test_damaged_settings_are_skipped_or_clamped() -> void:
	KeybindGyro.read_settings({
		"gyro/enabled": "yes",
		"gyro/sensitivity_x": 99.0,
		"gyro/sensitivity_y": "fast",
		"gyro/invert_x": 1,
		"gyro/ratchet": 7,
		"gyro/space": 9,
		"gyro/deadband": 50,
		"gyro/calibration/abc": "not a dictionary",
	})
	assert_false(KeybindGyro.enabled)
	assert_eq(KeybindGyro.sensitivity_x, KeybindGyro.SENSITIVITY_MAX)
	assert_eq(KeybindGyro.sensitivity_y, 1.0)
	assert_false(KeybindGyro.invert_x)
	assert_eq(KeybindGyro.ratchet, KeybindGyro.Ratchet.HOLD_TO_PAUSE)
	assert_eq(KeybindGyro.space, KeybindGyro.Space.PLAYER, "an unknown space is skipped")
	assert_eq(KeybindGyro.deadband, KeybindGyro.DEADBAND_MAX, "a deadband out of range is clamped")
	assert_eq(KeybindGyro.calibration_for("abc"), {})


func test_a_calibration_is_kept_per_pad() -> void:
	var cal := {"gyroscope_offset": Vector3(0.01, -0.02, 0.0)}
	KeybindGyro.remember_calibration("pad-guid", cal)
	assert_eq(KeybindGyro.calibration_for("pad-guid"), cal)
	assert_eq(KeybindGyro.calibration_for("other"), {})
	assert_eq(KeybindStore.write_settings(KeybindGyro.settings(), PATH), OK)
	KeybindGyro.reset()
	assert_eq(KeybindGyro.calibration_for("pad-guid"), {})
	KeybindGyro.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindGyro.calibration_for("pad-guid"), cal)


func test_calibrating_without_sensors_does_nothing() -> void:
	assert_false(KeybindGyro.start_calibration(0))
	assert_false(KeybindGyro.is_calibrating(0))
	assert_false(KeybindGyro.finish_calibration(0))
	assert_false(KeybindGyro.is_calibrated(0))
	assert_false(KeybindGyro.apply_to(0))
	assert_true(KeybindGyro.settings().keys().all(func(k: String) -> bool: return not k.begins_with("gyro/calibration/")))


func test_the_screen_hides_gyro_without_sensors() -> void:
	var s: KeybindControls = await _open()
	assert_not_null(s.axes_control("stick_x/invert"), "the rest of Look and sticks stays")
	assert_null(s.axes_control("gyro/enabled"))
	assert_null(s.axes_control("gyro_x/sensitivity"))
	assert_null(s.find_child("axes_gyro", true, false))


func test_the_screen_shows_gyro_with_sensors() -> void:
	KeybindGyro.preview = true
	var s: KeybindControls = await _open()
	for id in ["gyro/enabled", "gyro/calibrate", "gyro/ratchet", "gyro_feel/space", "gyro_feel/deadband",
			"gyro_x/invert", "gyro_x/sensitivity", "gyro_y/invert", "gyro_y/sensitivity"]:
		assert_not_null(s.axes_control(id), id)
	var none: KeybindControls = await _open(false)
	assert_null(none.axes_control("gyro/enabled"), "show_axes off hides gyro too")


func test_gyro_choices_on_the_screen_are_saved() -> void:
	KeybindGyro.preview = true
	var s: KeybindControls = await _open()
	(s.axes_control("gyro/enabled") as CheckBox).button_pressed = true
	(s.axes_control("gyro_y/invert") as CheckBox).button_pressed = true
	(s.axes_control("gyro_x/sensitivity") as HSlider).value = 3.0
	(s.axes_control("gyro/ratchet") as OptionButton).select(1)
	(s.axes_control("gyro/ratchet") as OptionButton).item_selected.emit(1)
	await wait_process_frames(1)
	(s.axes_control("gyro_feel/space") as OptionButton).select(2)
	(s.axes_control("gyro_feel/space") as OptionButton).item_selected.emit(2)
	(s.axes_control("gyro_feel/deadband") as HSlider).value = 3.0
	await wait_process_frames(1)
	assert_true(KeybindGyro.enabled)
	assert_true(KeybindGyro.invert_y)
	assert_almost_eq(KeybindGyro.sensitivity_x, 3.0, 0.0001)
	assert_eq(KeybindGyro.ratchet, KeybindGyro.Ratchet.HOLD_TO_AIM)
	assert_eq(KeybindStore.get_setting("gyro/enabled", false, PATH), true)
	assert_eq(KeybindStore.get_setting("gyro/invert_y", false, PATH), true)
	assert_almost_eq(float(KeybindStore.get_setting("gyro/sensitivity_x", 1.0, PATH)), 3.0, 0.0001)
	assert_eq(int(KeybindStore.get_setting("gyro/ratchet", 0, PATH)), KeybindGyro.Ratchet.HOLD_TO_AIM)
	assert_eq(KeybindGyro.space, KeybindGyro.Space.LOCAL_ROLL)
	assert_eq(int(KeybindStore.get_setting("gyro/space", 0, PATH)), KeybindGyro.Space.LOCAL_ROLL)
	assert_almost_eq(float(KeybindStore.get_setting("gyro/deadband", 0.0, PATH)), 3.0, 0.0001)


func test_calibrate_without_a_pad_tells_the_player() -> void:
	KeybindGyro.preview = true
	var s: KeybindControls = await _open()
	var button := s.axes_control("gyro/calibrate") as Button
	button.pressed.emit()
	await wait_process_frames(1)
	assert_false(KeybindGyro.is_calibrating(0))
	assert_string_contains(s.status_text, "motion sensors")
