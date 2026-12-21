extends GutTest
## Invert, sensitivity and a dead zone per stick: KeybindAxes keeps them, the
## settings file keeps them between runs, and the Controls screen shows them.

const PATH := "user://test_keybind_axes.cfg"
const LEFT := KeybindAxes.Stick.LEFT
const RIGHT := KeybindAxes.Stick.RIGHT


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindAxes.reset()
	_clear()


func after_each() -> void:
	KeybindAxes.reset()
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


func test_the_defaults_change_nothing() -> void:
	for axis in KeybindAxes.AXES:
		assert_false(KeybindAxes.is_inverted(axis), axis)
		assert_eq(KeybindAxes.sensitivity(axis), 1.0, axis)
	assert_eq(KeybindAxes.deadzone(LEFT), KeybindAxes.DEFAULT_DEADZONE)
	assert_eq(KeybindAxes.deadzone(RIGHT), KeybindAxes.DEFAULT_DEADZONE)
	assert_eq(KeybindAxes.look_from_mouse(Vector2(10, -4)), Vector2(10, -4))


func test_values_stay_inside_their_range() -> void:
	KeybindAxes.set_sensitivity("mouse_x", 99.0)
	assert_eq(KeybindAxes.sensitivity("mouse_x"), KeybindAxes.SENSITIVITY_MAX)
	KeybindAxes.set_sensitivity("mouse_x", 0.0)
	assert_eq(KeybindAxes.sensitivity("mouse_x"), KeybindAxes.SENSITIVITY_MIN)
	KeybindAxes.set_deadzone(RIGHT, 2.0)
	assert_eq(KeybindAxes.deadzone(RIGHT), KeybindAxes.DEADZONE_MAX)
	KeybindAxes.set_deadzone(LEFT, -1.0)
	assert_eq(KeybindAxes.deadzone(LEFT), 0.0)


func test_an_unknown_axis_is_left_alone() -> void:
	KeybindAxes.set_inverted("stick_z", true)
	KeybindAxes.set_sensitivity("stick_z", 3.0)
	assert_false(KeybindAxes.is_inverted("stick_z"))
	assert_eq(KeybindAxes.sensitivity("stick_z"), 1.0)
	assert_false(KeybindAxes.settings().has("axes/invert_stick_z"))


func test_invert_and_sensitivity_shape_the_mouse() -> void:
	KeybindAxes.set_sensitivity("mouse_x", 2.0)
	KeybindAxes.set_inverted("mouse_y", true)
	assert_eq(KeybindAxes.look_from_mouse(Vector2(10, 4)), Vector2(20, -4))
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-3, 5)
	assert_eq(KeybindAxes.look_from_mouse(motion.relative), Vector2(-6, -5))


func test_apply_shapes_one_number() -> void:
	KeybindAxes.set_inverted("stick_y", true)
	KeybindAxes.set_sensitivity("stick_y", 2.0)
	assert_almost_eq(KeybindAxes.apply("stick_y", 0.5), -1.0, 0.0001)
	assert_almost_eq(KeybindAxes.apply("stick_x", 0.5), 0.5, 0.0001)
	assert_almost_eq(KeybindAxes.apply("no_such_axis", 0.5), 0.5, 0.0001)


func test_the_dead_zone_is_round_and_rescaled() -> void:
	KeybindAxes.set_deadzone(LEFT, 0.2)
	assert_eq(KeybindAxes.apply_deadzone(Vector2(0.1, 0.1), LEFT), Vector2.ZERO)
	var v := KeybindAxes.apply_deadzone(Vector2(0.6, 0.0), LEFT)
	assert_almost_eq(v.x, 0.5, 0.0001)  # (0.6 - 0.2) / (1 - 0.2)
	assert_almost_eq(v.y, 0.0, 0.0001)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(1, 0), LEFT).x, 1.0, 0.0001)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(2, 2), LEFT).length(), 1.0, 0.0001)
	# Round, not square: a push along a diagonal keeps its direction.
	var d := KeybindAxes.apply_deadzone(Vector2(0.5, 0.5), LEFT)
	assert_almost_eq(d.x, d.y, 0.0001)
	KeybindAxes.set_deadzone(RIGHT, 0.0)
	assert_eq(KeybindAxes.apply_deadzone(Vector2(0.05, 0), RIGHT), Vector2(0.05, 0))


func test_the_look_stick_takes_dead_zone_invert_and_sensitivity() -> void:
	KeybindAxes.set_deadzone(RIGHT, 0.2)
	KeybindAxes.set_inverted("stick_y", true)
	KeybindAxes.set_sensitivity("stick_x", 3.0)
	assert_eq(KeybindAxes.look_from_stick_value(Vector2(0.1, 0.1)), Vector2.ZERO)
	var v := KeybindAxes.look_from_stick_value(Vector2(0.6, 0.0))
	assert_almost_eq(v.x, 1.5, 0.0001)
	v = KeybindAxes.look_from_stick_value(Vector2(0.0, 0.6))
	assert_almost_eq(v.y, -0.5, 0.0001)
	# The move stick takes its own dead zone and nothing else.
	KeybindAxes.set_deadzone(LEFT, 0.0)
	assert_eq(KeybindAxes.move_from_stick_value(Vector2(0.0, 0.6)), Vector2(0.0, 0.6))


func test_the_move_stick_takes_invert_and_speed_of_its_own() -> void:
	assert_true("move_x" in KeybindAxes.AXES and "move_y" in KeybindAxes.AXES)
	KeybindAxes.set_deadzone(LEFT, 0.0)
	KeybindAxes.set_inverted("move_y", true)
	KeybindAxes.set_sensitivity("move_x", 2.0)
	var v := KeybindAxes.move_from_stick_value(Vector2(0.4, 0.5))
	assert_almost_eq(v.x, 0.8, 0.0001)
	assert_almost_eq(v.y, -0.5, 0.0001)
	KeybindAxes.set_deadzone(RIGHT, 0.0)
	assert_eq(KeybindAxes.look_from_stick_value(Vector2(0.4, 0.5)), Vector2(0.4, 0.5), "the look stick keeps its own")
	KeybindAxes.look_stick = LEFT
	v = KeybindAxes.move_from_stick_value(Vector2(0.0, 0.5))
	assert_almost_eq(v.y, -0.5, 0.0001, "the move choices follow the move stick")
	KeybindAxes.look_stick = RIGHT


func test_the_move_choices_survive_a_save_and_a_load() -> void:
	KeybindAxes.set_inverted("move_x", true)
	KeybindAxes.set_sensitivity("move_y", 0.5)
	var settings := KeybindAxes.settings()
	assert_eq(settings["axes/invert_move_x"], true)
	KeybindAxes.reset()
	KeybindAxes.read_settings(settings)
	assert_true(KeybindAxes.is_inverted("move_x"))
	assert_almost_eq(KeybindAxes.sensitivity("move_y"), 0.5, 0.0001)


func test_the_screen_names_the_move_stick() -> void:
	var s: KeybindControls = await _open()
	assert_not_null(s.axes_control("move_y/invert"))
	assert_not_null(s.axes_control("move_x/sensitivity"))
	var row := s.find_child("axes_move_x", true, false)
	assert_not_null(row)
	assert_eq((row.get_child(0) as Label).text, "Move stick, left/right")


func test_the_outer_dead_zone_reaches_full_tilt_sooner() -> void:
	assert_eq(KeybindAxes.outer_deadzone(LEFT), 0.0, "none at first")
	KeybindAxes.set_deadzone(LEFT, 0.2)
	KeybindAxes.set_outer_deadzone(LEFT, 0.2)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.8, 0), LEFT).x, 1.0, 0.0001, "full at 0.8")
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.95, 0), LEFT).x, 1.0, 0.0001, "and held there")
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.5, 0), LEFT).x, 0.5, 0.0001, "(0.5 - 0.2) / (0.8 - 0.2)")
	assert_eq(KeybindAxes.apply_deadzone(Vector2(0.1, 0), LEFT), Vector2.ZERO, "the inner one still holds")
	KeybindAxes.set_outer_deadzone(RIGHT, 2.0)
	assert_eq(KeybindAxes.outer_deadzone(RIGHT), KeybindAxes.OUTER_MAX)
	KeybindAxes.set_deadzone(RIGHT, 0.9)
	KeybindAxes.set_outer_deadzone(RIGHT, 0.5)
	var v := KeybindAxes.apply_deadzone(Vector2(0.95, 0), RIGHT)
	assert_almost_eq(v.x, 1.0, 0.0001, "an inner zone past the outer edge still gives full tilt past it")
	var s := KeybindAxes.settings()
	assert_almost_eq(float(s["axes/outer_left"]), 0.2, 0.0001)
	KeybindAxes.reset()
	KeybindAxes.read_settings(s)
	assert_almost_eq(KeybindAxes.outer_deadzone(LEFT), 0.2, 0.0001)


func test_the_screen_has_an_outer_dead_zone_per_stick() -> void:
	var s: KeybindControls = await _open()
	var outer := s.axes_control("deadzone_left/outer") as HSlider
	assert_not_null(outer)
	assert_not_null(s.axes_control("deadzone_right/outer"))
	outer.value = 0.15
	assert_almost_eq(KeybindAxes.outer_deadzone(LEFT), 0.15, 0.0001)


func _trigger(value: float) -> InputEventJoypadMotion:
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_RIGHT
	m.axis_value = value
	return m


func test_a_trigger_fires_at_the_point_the_player_sets() -> void:
	const T := KeybindAxes.Trigger
	assert_eq(KeybindAxes.trigger_point(T.RIGHT), 0.5, "half travel at first")
	assert_false(_trigger(0.3).is_action_pressed("attack"), "attack is on the right trigger")
	KeybindAxes.set_trigger_point(T.RIGHT, 0.2)
	assert_almost_eq(InputMap.action_get_deadzone("attack"), 0.2, 0.0001)
	assert_true(_trigger(0.3).is_action_pressed("attack"), "a light pull fires now")
	KeybindStore.apply(KeybindStore.reset_all())
	assert_almost_eq(InputMap.action_get_deadzone("attack"), 0.2, 0.0001, "a rebind keeps it")
	KeybindAxes.set_trigger_point(T.LEFT, 2.0)
	assert_eq(KeybindAxes.trigger_point(T.LEFT), KeybindAxes.TRIGGER_POINT_MAX)
	var jump_before := InputMap.action_get_deadzone("jump")
	KeybindAxes.reset()
	assert_almost_eq(InputMap.action_get_deadzone("attack"), 0.5, 0.0001, "reset puts it back")
	assert_eq(InputMap.action_get_deadzone("jump"), jump_before, "an action with no trigger is left alone")


func test_a_trigger_dead_zone_shapes_its_value() -> void:
	const T := KeybindAxes.Trigger
	assert_eq(KeybindAxes.trigger_deadzone(T.LEFT), 0.0)
	assert_almost_eq(KeybindAxes.trigger_value_of(0.6, T.LEFT), 0.6, 0.0001)
	KeybindAxes.set_trigger_deadzone(T.LEFT, 0.2)
	assert_eq(KeybindAxes.trigger_value_of(0.1, T.LEFT), 0.0)
	assert_almost_eq(KeybindAxes.trigger_value_of(0.6, T.LEFT), 0.5, 0.0001)
	assert_almost_eq(KeybindAxes.trigger_value_of(1.0, T.LEFT), 1.0, 0.0001)
	KeybindAxes.set_trigger_deadzone(T.RIGHT, 0.9)
	assert_eq(KeybindAxes.trigger_deadzone(T.RIGHT), KeybindAxes.TRIGGER_DEADZONE_MAX)
	KeybindAxes.set_trigger_point(T.RIGHT, 0.3)
	var s := KeybindAxes.settings()
	KeybindAxes.reset()
	KeybindAxes.read_settings(s)
	assert_almost_eq(KeybindAxes.trigger_deadzone(T.LEFT), 0.2, 0.0001)
	assert_almost_eq(KeybindAxes.trigger_point(T.RIGHT), 0.3, 0.0001)
	assert_almost_eq(InputMap.action_get_deadzone("attack"), 0.3, 0.0001, "a load applies it")


func test_the_screen_has_both_triggers() -> void:
	var s: KeybindControls = await _open()
	var point := s.axes_control("trigger_right/point") as HSlider
	assert_not_null(point)
	assert_not_null(s.axes_control("trigger_left/deadzone"))
	point.value = 0.25
	assert_almost_eq(KeybindAxes.trigger_point(KeybindAxes.Trigger.RIGHT), 0.25, 0.0001)


func test_with_no_pad_the_sticks_read_zero() -> void:
	assert_eq(KeybindAxes.look_from_stick(7), Vector2.ZERO)
	assert_eq(KeybindAxes.move_from_stick(7), Vector2.ZERO)


func test_the_choices_survive_a_save_and_a_load() -> void:
	KeybindAxes.set_inverted("mouse_y", true)
	KeybindAxes.set_sensitivity("stick_x", 2.5)
	KeybindAxes.set_deadzone(LEFT, 0.35)
	assert_eq(KeybindStore.save(KeybindStore.from_input_map(), KeybindAxes.settings(), PATH), OK)
	KeybindAxes.reset()
	assert_false(KeybindAxes.is_inverted("mouse_y"))
	var loaded := KeybindStore.load(PATH)
	KeybindAxes.read_settings(loaded["settings"])
	assert_true(KeybindAxes.is_inverted("mouse_y"))
	assert_almost_eq(KeybindAxes.sensitivity("stick_x"), 2.5, 0.0001)
	assert_almost_eq(KeybindAxes.deadzone(LEFT), 0.35, 0.0001)
	assert_eq(KeybindAxes.deadzone(RIGHT), KeybindAxes.DEFAULT_DEADZONE)


func test_a_hand_edited_value_is_checked() -> void:
	KeybindAxes.read_settings({
		"axes/invert_mouse_y": "yes",  # not a bool: ignored
		"axes/sensitivity_mouse_x": 50.0,  # too big: clamped
		"axes/sensitivity_stick_y": 2,  # a whole number counts
		"axes/deadzone_left": 1,  # too big: clamped
		"axes/deadzone_right": "wide",  # not a number: ignored
	})
	assert_false(KeybindAxes.is_inverted("mouse_y"))
	assert_eq(KeybindAxes.sensitivity("mouse_x"), KeybindAxes.SENSITIVITY_MAX)
	assert_eq(KeybindAxes.sensitivity("stick_y"), 2.0)
	assert_eq(KeybindAxes.deadzone(LEFT), KeybindAxes.DEADZONE_MAX)
	assert_eq(KeybindAxes.deadzone(RIGHT), KeybindAxes.DEFAULT_DEADZONE)


func test_the_screen_hides_the_axes_unless_asked() -> void:
	var s := await _open(false)
	assert_null(s.axes_control("mouse_y/invert"))
	assert_null(s.find_child("Axes", true, false))


func test_the_screen_shows_every_axis_and_both_sticks() -> void:
	var s := await _open()
	assert_not_null(s.find_child("Axes", true, false))
	for axis in KeybindAxes.AXES:
		assert_true(s.axes_control("%s/invert" % axis) is CheckBox, axis)
		assert_true(s.axes_control("%s/sensitivity" % axis) is HSlider, axis)
	for side in ["left", "right"]:
		assert_true(s.axes_control("deadzone_%s/deadzone" % side) is HSlider, side)


func test_the_screen_shows_the_values_in_use() -> void:
	KeybindAxes.set_inverted("stick_y", true)
	KeybindAxes.set_sensitivity("mouse_x", 1.5)
	var s := await _open()
	assert_true((s.axes_control("stick_y/invert") as CheckBox).button_pressed)
	assert_almost_eq((s.axes_control("mouse_x/sensitivity") as HSlider).value, 1.5, 0.0001)


func test_a_flip_on_the_screen_is_used_and_saved() -> void:
	var s := await _open()
	var box := s.axes_control("mouse_y/invert") as CheckBox
	box.grab_focus()
	box.button_pressed = true
	await wait_process_frames(1)
	assert_true(KeybindAxes.is_inverted("mouse_y"))
	assert_true(KeybindStore.get_setting("axes/invert_mouse_y", false, PATH))
	assert_eq(get_viewport().gui_get_focus_owner(), box, "the focus stays on the box")


func test_a_slider_on_the_screen_is_used_and_saved() -> void:
	var s := await _open()
	var speed := s.axes_control("stick_x/sensitivity") as HSlider
	speed.value = 2.5
	var dead := s.axes_control("deadzone_right/deadzone") as HSlider
	dead.value = 0.3
	await wait_process_frames(1)
	assert_almost_eq(KeybindAxes.sensitivity("stick_x"), 2.5, 0.0001)
	assert_almost_eq(KeybindAxes.deadzone(RIGHT), 0.3, 0.0001)
	assert_almost_eq(KeybindStore.get_setting("axes/sensitivity_stick_x", 1.0, PATH), 2.5, 0.0001)
	assert_almost_eq(KeybindStore.get_setting("axes/deadzone_right", 0.2, PATH), 0.3, 0.0001)


func test_the_axes_keep_the_other_settings() -> void:
	KeybindActions.set_toggle("crouch", true)
	var s := await _open()
	KeybindStore.write_settings(KeybindActions.toggle_settings(), PATH)
	(s.axes_control("mouse_x/invert") as CheckBox).button_pressed = true
	await wait_process_frames(1)
	assert_true(KeybindStore.get_setting("toggle/crouch", false, PATH), "the toggle choice is still there")
	assert_true(KeybindStore.get_setting("axes/invert_mouse_x", false, PATH))
	KeybindActions.set_toggle("crouch", false)


func test_a_new_language_keeps_the_focus_on_a_slider() -> void:
	var s := await _open()
	var speed := s.axes_control("mouse_x/sensitivity") as HSlider
	speed.grab_focus()
	s._fill_rows()
	await wait_process_frames(1)
	var now := get_viewport().gui_get_focus_owner()
	assert_not_null(now)
	assert_eq(String(now.get_meta("focus_id", "")), "mouse_x/sensitivity")


# --- Response curves ----------------------------------------------------------

func test_the_curve_is_linear_until_picked() -> void:
	for stick: int in KeybindAxes.Stick.values():
		assert_eq(KeybindAxes.curve(stick), KeybindAxes.CurveKind.LINEAR)
		assert_almost_eq(KeybindAxes.curve_strength(stick), KeybindAxes.DEFAULT_CURVE_STRENGTH, 0.0001)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.5, 0), LEFT).x, 0.375, 0.0001,
			"(0.5 - 0.2) / 0.8, as before curves")
	KeybindAxes.set_curve(LEFT, KeybindAxes.CurveKind.EXPONENTIAL)
	assert_lt(KeybindAxes.apply_deadzone(Vector2(0.5, 0), LEFT).x, 0.375, "a curve changes it (positive control)")


func test_each_curve_shapes_the_push() -> void:
	KeybindAxes.set_deadzone(LEFT, 0.0)
	KeybindAxes.set_curve(LEFT, KeybindAxes.CurveKind.EXPONENTIAL)
	KeybindAxes.set_curve_strength(LEFT, 0.5)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.5, 0), LEFT).x, 0.25, 0.0001, "0.5 squared")
	KeybindAxes.set_curve_strength(LEFT, 0.0)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.5, 0), LEFT).x, 0.5, 0.0001, "strength 0 is linear")
	KeybindAxes.set_curve(LEFT, KeybindAxes.CurveKind.DYNAMIC)
	KeybindAxes.set_curve_strength(LEFT, 1.0)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.25, 0), LEFT).x, 0.15625, 0.0001, "smoothstep of 0.25")
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.75, 0), LEFT).x, 0.84375, 0.0001, "smoothstep of 0.75")
	KeybindAxes.set_deadzone(LEFT, 0.2)
	KeybindAxes.set_curve(LEFT, KeybindAxes.CurveKind.DIGITAL)
	assert_almost_eq(KeybindAxes.apply_deadzone(Vector2(0.25, 0), LEFT).x, 1.0, 0.0001, "just past the dead zone is full")
	assert_eq(KeybindAxes.apply_deadzone(Vector2(0.1, 0), LEFT), Vector2.ZERO, "inside it is still nothing")
	var v := KeybindAxes.apply_deadzone(Vector2(0.0, -0.4), LEFT)
	assert_almost_eq(v.y, -1.0, 0.0001, "the way of the push is kept")
	assert_almost_eq(v.x, 0.0, 0.0001)
	for c: int in KeybindAxes.CurveKind.values():
		KeybindAxes.set_curve(RIGHT, c)
		for k in [0.0, 0.5, 1.0]:
			KeybindAxes.set_curve_strength(RIGHT, k)
			assert_almost_eq(KeybindAxes.curve_value(0.0, RIGHT), 0.0, 0.0001, "%d keeps 0" % c)
			assert_almost_eq(KeybindAxes.curve_value(1.0, RIGHT), 1.0, 0.0001, "%d keeps 1" % c)
			var last := 0.0
			for i in range(1, 11):
				var now := KeybindAxes.curve_value(i / 10.0, RIGHT)
				assert_true(now >= last - 0.0001, "%d never falls back" % c)
				last = now
	assert_eq(KeybindAxes.curve(LEFT), KeybindAxes.CurveKind.DIGITAL, "each stick keeps its own curve")


func test_a_bad_curve_is_left_out() -> void:
	KeybindAxes.set_curve(LEFT, 9)
	assert_eq(KeybindAxes.curve(LEFT), KeybindAxes.CurveKind.LINEAR)
	KeybindAxes.set_curve_strength(LEFT, 3.0)
	assert_eq(KeybindAxes.curve_strength(LEFT), 1.0)
	KeybindAxes.set_curve_strength(LEFT, -1.0)
	assert_eq(KeybindAxes.curve_strength(LEFT), 0.0)
	KeybindAxes.read_settings({"axes/curve_left": "Dynamic", "axes/curve_right": 2.0,
			"axes/curve_strength_right": "lots"})
	assert_eq(KeybindAxes.curve(LEFT), KeybindAxes.CurveKind.LINEAR, "a word is not a curve")
	assert_eq(KeybindAxes.curve(RIGHT), KeybindAxes.CurveKind.LINEAR, "nor is a float")
	assert_almost_eq(KeybindAxes.curve_strength(RIGHT), KeybindAxes.DEFAULT_CURVE_STRENGTH, 0.0001)
	KeybindAxes.reset()
	assert_eq(KeybindAxes.curve_strength(LEFT), KeybindAxes.DEFAULT_CURVE_STRENGTH, "reset puts it back")


func test_the_curves_survive_a_save_and_a_load() -> void:
	KeybindAxes.set_curve(LEFT, KeybindAxes.CurveKind.DIGITAL)
	KeybindAxes.set_curve(RIGHT, KeybindAxes.CurveKind.EXPONENTIAL)
	KeybindAxes.set_curve_strength(RIGHT, 0.8)
	assert_eq(KeybindStore.write_settings(KeybindAxes.settings(), PATH), OK)
	KeybindAxes.reset()
	KeybindAxes.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindAxes.curve(LEFT), KeybindAxes.CurveKind.DIGITAL)
	assert_eq(KeybindAxes.curve(RIGHT), KeybindAxes.CurveKind.EXPONENTIAL)
	assert_almost_eq(KeybindAxes.curve_strength(RIGHT), 0.8, 0.0001)


func test_the_look_and_move_sticks_read_through_their_curves() -> void:
	KeybindAxes.set_deadzone(RIGHT, 0.0)
	KeybindAxes.set_curve(RIGHT, KeybindAxes.CurveKind.EXPONENTIAL)
	KeybindAxes.set_curve_strength(RIGHT, 0.5)
	KeybindAxes.set_sensitivity("stick_x", 2.0)
	assert_almost_eq(KeybindAxes.look_from_stick_value(Vector2(0.5, 0)).x, 0.5, 0.0001, "0.5 squared, then speed 2")
	KeybindAxes.set_deadzone(LEFT, 0.0)
	assert_almost_eq(KeybindAxes.move_from_stick_value(Vector2(0.5, 0)).x, 0.5, 0.0001, "the move stick stays linear")


func test_the_screen_has_a_curve_per_stick() -> void:
	var s: KeybindControls = await _open()
	var pick := s.axes_control("curve_left/curve") as OptionButton
	var strength := s.axes_control("curve_left/strength") as HSlider
	assert_not_null(pick)
	assert_not_null(strength)
	assert_not_null(s.axes_control("curve_right/curve"))
	assert_eq(pick.item_count, KeybindAxes.CurveKind.size())
	assert_false(strength.editable, "linear has no strength to set")
	var index := pick.get_item_index(KeybindAxes.CurveKind.EXPONENTIAL)
	pick.select(index)
	pick.item_selected.emit(index)
	await wait_process_frames(1)
	assert_eq(KeybindAxes.curve(LEFT), KeybindAxes.CurveKind.EXPONENTIAL)
	assert_true(strength.editable, "exponential takes a strength")
	strength.value = 0.75
	assert_almost_eq(KeybindAxes.curve_strength(LEFT), 0.75, 0.0001)
	assert_eq(KeybindStore.get_setting("axes/curve_left", 0, PATH), KeybindAxes.CurveKind.EXPONENTIAL)
	assert_almost_eq(KeybindStore.get_setting("axes/curve_strength_left", 0.5, PATH), 0.75, 0.0001)
	assert_eq(KeybindTiers.setting_of_control("curve_left/strength"), "response_curve")
	assert_eq(KeybindTiers.tier_of("response_curve"), KeybindTiers.Tier.MODERATE)
