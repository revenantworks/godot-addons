extends GutTest
## The live dot beside each stick's dead-zone sliders, and the Xbox Elite
## paddle names.

const PATH := "user://test_keybind_stick_dot.cfg"
const LEFT := KeybindAxes.Stick.LEFT
const RIGHT := KeybindAxes.Stick.RIGHT


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindAxes.reset()
	_clear()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindControls.Saver.stop_trying(PATH)
	KeybindAxes.reset()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file()):
			DirAccess.remove_absolute("user://" + f)


func _open() -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return s


func test_each_stick_has_a_live_dot() -> void:
	var s := await _open()
	var left := s.axes_control("deadzone_left/dot") as KeybindControls.StickDot
	var right := s.axes_control("deadzone_right/dot") as KeybindControls.StickDot
	assert_not_null(left)
	assert_not_null(right)
	assert_eq(left.stick, LEFT)
	assert_eq(right.stick, RIGHT)
	assert_true(left.is_processing(), "it follows the stick every frame")
	assert_ne(String(left.get("accessibility_name")), "")


func test_the_dot_says_whether_the_push_counts() -> void:
	var s := await _open()
	var dot := s.axes_control("deadzone_left/dot") as KeybindControls.StickDot
	dot.fake_push = Vector2(0.1, 0.0)
	assert_eq(dot.push(), Vector2(0.1, 0.0))
	assert_false(dot.counts(), "inside the 0.2 dead zone")
	dot.fake_push = Vector2(0.5, 0.0)
	assert_true(dot.counts())


func test_the_dot_follows_the_dead_zone_slider() -> void:
	var s := await _open()
	var dot := s.axes_control("deadzone_left/dot") as KeybindControls.StickDot
	dot.fake_push = Vector2(0.0, 0.5)
	assert_true(dot.counts())
	(s.axes_control("deadzone_left/deadzone") as HSlider).value = 0.6
	assert_false(dot.counts(), "the bigger dead zone swallows the same push")


func test_without_a_pad_the_dot_rests_in_the_middle() -> void:
	var s := await _open()
	var dot := s.axes_control("deadzone_right/dot") as KeybindControls.StickDot
	dot.device = 7
	assert_eq(dot.push(), Vector2.ZERO)
	assert_false(dot.counts())


func test_the_dot_draws_without_error() -> void:
	var s := await _open()
	var dot := s.axes_control("deadzone_left/dot") as KeybindControls.StickDot
	dot.fake_push = Vector2(0.7, -0.7)
	dot.queue_redraw()
	await wait_process_frames(2)
	assert_gt(dot.custom_minimum_size.x, 0.0)


func test_xbox_names_the_elite_paddles_p1_to_p4() -> void:
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE1), "P1")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE2), "P3")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE3), "P2")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE4), "P4")


func test_other_pads_keep_their_paddle_names() -> void:
	KeybindActions.pad_style = KeybindActions.PadStyle.STEAM_DECK
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE1), "R4")
	KeybindActions.pad_style = KeybindActions.PadStyle.GENERIC
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE1), "Paddle 1")
