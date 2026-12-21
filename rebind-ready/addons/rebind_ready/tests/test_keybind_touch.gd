extends GutTest
## On-screen touch buttons and sticks: they press their actions, a touch moves
## the prompts to touch glyphs, and the touch profile survives a save.

const PATH := "user://test_keybind_touch.cfg"

var _deck_safe := false


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_deck_safe = KeybindDevices.deck_safe
	KeybindDevices.deck_safe = false
	KeybindDevices.reset()
	KeybindTouch.reset()
	_clear()


func after_each() -> void:
	for a in ["jump", "attack", "move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	KeybindDevices.deck_safe = _deck_safe
	KeybindDevices.reset()
	KeybindTouch.reset()
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _button(id := "jump_button", action := "jump", at := Vector2.ZERO) -> KeybindTouch:
	var b := KeybindTouch.new()
	b.name = id
	b.mode = KeybindTouch.Mode.BUTTON
	b.action = action
	b.shown = KeybindTouch.Shown.ALWAYS
	add_child_autofree(b)
	b.position = at
	b.size = Vector2(100, 100)
	return b


func _stick(id := "move_stick") -> KeybindTouch:
	var s := KeybindTouch.new()
	s.name = id
	s.mode = KeybindTouch.Mode.STICK
	s.left_action = "move_left"
	s.right_action = "move_right"
	s.up_action = "move_up"
	s.down_action = "move_down"
	s.shown = KeybindTouch.Shown.ALWAYS
	add_child_autofree(s)
	s.position = Vector2.ZERO
	s.size = Vector2(200, 200)
	return s


func _touch(at: Vector2, pressed := true, index := 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = pressed
	e.index = index
	return e


func _drag(at: Vector2, index := 0) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.position = at
	e.index = index
	return e


# --- buttons -----------------------------------------------------------------

func test_button_presses_and_releases_its_action() -> void:
	var b := _button()
	assert_true(b.handle(_touch(Vector2(50, 50))), "a touch on the button is taken")
	assert_true(Input.is_action_pressed("jump"))
	assert_true(b.is_pressed())
	assert_true(b.handle(_touch(Vector2(50, 50), false)))
	assert_false(Input.is_action_pressed("jump"))
	assert_false(b.is_pressed())


func test_touch_outside_the_button_is_left_alone() -> void:
	var b := _button()
	assert_false(b.handle(_touch(Vector2(300, 300))))
	assert_false(Input.is_action_pressed("jump"))


func test_button_follows_the_finger_that_pressed_it() -> void:
	var b := _button()
	b.handle(_touch(Vector2(50, 50), true, 0))
	assert_false(b.handle(_touch(Vector2(50, 50), false, 1)), "another finger lifting does not let go")
	assert_true(Input.is_action_pressed("jump"))
	b.handle(_touch(Vector2(500, 500), false, 0))  # the finger slid off, then lifted
	assert_false(Input.is_action_pressed("jump"))


func test_button_rebound_in_the_profile_presses_the_new_action() -> void:
	var b := _button()
	KeybindTouch.set_action("jump_button", "attack")
	assert_eq(b.bound_action(), "attack")
	b.handle(_touch(Vector2(50, 50)))
	assert_true(Input.is_action_pressed("attack"))
	assert_false(Input.is_action_pressed("jump"))
	KeybindTouch.set_action("jump_button", "")
	assert_eq(b.bound_action(), "jump", "an empty action goes back to the one set in the scene")


func test_unknown_action_is_not_taken_into_the_profile() -> void:
	KeybindTouch.set_action("jump_button", "no_such_action")
	assert_eq(KeybindTouch.action_for("jump_button"), "")


# --- sticks ------------------------------------------------------------------

func test_stick_gives_a_strength_per_direction() -> void:
	var s := _stick()
	assert_true(s.handle(_touch(Vector2(100, 100))))
	assert_eq(s.vector(), Vector2.ZERO, "a touch in the middle is no push")
	s.handle(_drag(Vector2(200, 100)))
	assert_almost_eq(s.vector().x, 1.0, 0.001)
	assert_almost_eq(Input.get_action_strength("move_right"), 1.0, 0.001)
	assert_eq(Input.get_action_strength("move_left"), 0.0)
	s.handle(_drag(Vector2(100, 50)))  # half way up; dead zone 0.2 rescaled
	assert_almost_eq(Input.get_action_strength("move_up"), 0.375, 0.001)
	assert_false(Input.is_action_pressed("move_right"), "the old direction lets go")
	s.handle(_touch(Vector2(100, 50), false))
	assert_eq(s.vector(), Vector2.ZERO)
	assert_false(Input.is_action_pressed("move_up"))


func test_stick_push_past_the_rim_reads_one() -> void:
	var s := _stick()
	s.handle(_touch(Vector2(100, 100)))
	s.handle(_drag(Vector2(900, 900)))
	assert_almost_eq(s.vector().length(), 1.0, 0.001)


func test_stick_dead_zone_is_its_own() -> void:
	var s := _stick()
	s.deadzone = 0.5
	s.handle(_touch(Vector2(100, 100)))
	s.handle(_drag(Vector2(140, 100)))  # 0.4 out, inside the dead zone
	assert_eq(s.vector(), Vector2.ZERO)


func test_drag_from_another_finger_does_not_move_the_stick() -> void:
	var s := _stick()
	s.handle(_touch(Vector2(100, 100), true, 0))
	assert_false(s.handle(_drag(Vector2(200, 100), 1)))
	assert_eq(s.vector(), Vector2.ZERO)


# --- showing -----------------------------------------------------------------

func test_shown_never_hides_and_takes_no_touch() -> void:
	var b := _button()
	b.shown = KeybindTouch.Shown.NEVER
	assert_false(b.visible)
	assert_false(b.handle(_touch(Vector2(50, 50))))
	assert_false(Input.is_action_pressed("jump"))


func test_auto_follows_the_device() -> void:
	var b := _button()
	b.shown = KeybindTouch.Shown.AUTO
	KeybindDevices.use(KeybindDevices.Kind.TOUCH, KeybindDevices.family)
	assert_true(b.visible, "shown once the player touches the screen")
	b.handle(_touch(Vector2(50, 50)))
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX, 0)
	assert_false(b.visible, "hidden when the pad comes out")
	assert_false(Input.is_action_pressed("jump"), "a hidden button lets go")


func test_profile_shown_mode_wins_over_the_scene() -> void:
	var b := _button()
	KeybindTouch.set_shown(KeybindTouch.Shown.NEVER)
	assert_false(b.visible)
	KeybindTouch.set_shown(-1)
	assert_true(b.visible, "-1 hands the choice back to the scene")


func test_opacity_and_size_reach_the_controls() -> void:
	var b := _button()
	assert_almost_eq(b.modulate.a, 0.75, 0.001, "0.75 to start")
	KeybindTouch.set_opacity(0.0)
	assert_almost_eq(KeybindTouch.opacity(), 0.1, 0.001, "never fully gone")
	KeybindTouch.set_size_scale(9.0)
	assert_almost_eq(KeybindTouch.size_scale(), 2.0, 0.001, "twice the size at most")
	KeybindTouch.set_size_scale(0.1)
	assert_almost_eq(KeybindTouch.size_scale(), 0.5, 0.001, "half the size at least")
	KeybindTouch.set_opacity(0.4)
	KeybindTouch.set_size_scale(1.5)
	assert_almost_eq(b.modulate.a, 0.4, 0.001)
	assert_almost_eq(b.scale.x, 1.5, 0.001)
	assert_true(b.handle(_touch(Vector2(140, 140))), "a bigger button is hit where it is drawn")


# --- devices -----------------------------------------------------------------

func test_screen_touch_switches_the_device_to_touch() -> void:
	assert_true(KeybindDevices.feed(_touch(Vector2(10, 10))))
	assert_eq(KeybindDevices.kind, KeybindDevices.Kind.TOUCH)
	assert_true(KeybindDevices.is_touch())
	assert_false(KeybindDevices.is_pad())


func test_mouse_made_from_touch_keeps_touch() -> void:
	KeybindDevices.feed(_touch(Vector2(10, 10)))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.device = InputEvent.DEVICE_ID_EMULATION
	assert_false(KeybindDevices.feed(click))
	assert_eq(KeybindDevices.kind, KeybindDevices.Kind.TOUCH)
	click.device = 0
	KeybindDevices.feed(click)
	assert_eq(KeybindDevices.kind, KeybindDevices.Kind.KEYBOARD_MOUSE, "a real mouse still counts")


func test_deck_safe_keeps_the_pad_on_a_screen_touch() -> void:
	KeybindDevices.deck_safe = true
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.STEAM_DECK, 0)
	assert_false(KeybindDevices.feed(_touch(Vector2(10, 10))))
	assert_false(KeybindDevices.feed(_drag(Vector2(20, 20))))
	assert_eq(KeybindDevices.kind, KeybindDevices.Kind.PAD)


# --- glyphs ------------------------------------------------------------------

func test_prompt_shows_the_touch_button_in_touch_mode() -> void:
	_button()
	var p := KeybindPrompt.new()
	p.action = "jump"
	add_child_autofree(p)
	assert_true(p.shown_token().begins_with("key:"), "the keyboard first")
	KeybindDevices.use(KeybindDevices.Kind.TOUCH, KeybindDevices.family)
	assert_eq(p.shown_token(), "touch:jump_button:0")
	var g := p.glyph()
	assert_eq(g["shape"], "touch")
	assert_eq(g["symbol"], "button")
	assert_eq(g["text"], "Jump")
	await wait_process_frames(1)  # it draws without an error


func test_prompt_shows_the_stick_direction() -> void:
	_stick()
	assert_eq(KeybindTouch.token_for("move_right"), "touch:move_stick:2")
	var g := KeybindPrompt.glyph_for("touch:move_stick:2", KeybindActions.PadStyle.XBOX)
	assert_eq(g["shape"], "touch")
	assert_eq(g["symbol"], "stick")
	assert_eq(g["dir"], "right")
	assert_eq(KeybindPrompt.glyph_for("touch:move_stick:3", KeybindActions.PadStyle.XBOX)["dir"], "up")


func test_action_with_no_touch_control_falls_back() -> void:
	_button()
	KeybindDevices.use(KeybindDevices.Kind.TOUCH, KeybindDevices.family)
	assert_eq(KeybindTouch.token_for("crouch"), "")
	var p := KeybindPrompt.new()
	p.action = "crouch"
	add_child_autofree(p)
	assert_eq(p.shown_token(), "key:-:67")


func test_touch_glyph_takes_your_picture() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	var g := KeybindPrompt.glyph_for("touch:jump_button:0", KeybindActions.PadStyle.XBOX,
			{"touch:jump_button:0": tex})
	assert_eq(g["shape"], "texture")


func test_stick_and_button_draw() -> void:
	var b := _button()
	var s := _stick("look_stick")
	s.position = Vector2(200, 0)
	await wait_process_frames(2)
	assert_true(b.is_visible_in_tree() and s.is_visible_in_tree())


# --- the touch profile -------------------------------------------------------

func test_touch_profile_survives_a_save_and_a_load() -> void:
	KeybindTouch.set_shown(KeybindTouch.Shown.ALWAYS)
	KeybindTouch.set_opacity(0.4)
	KeybindTouch.set_size_scale(1.5)
	KeybindTouch.set_action("jump_button", "attack")
	KeybindStore.save(KeybindStore.from_input_map(), {}, PATH)
	assert_eq(KeybindStore.write_settings(KeybindTouch.settings(), PATH), OK)
	KeybindTouch.reset()
	assert_eq(KeybindTouch.action_for("jump_button"), "")
	var loaded := KeybindStore.load(PATH)
	KeybindTouch.read_settings(loaded["settings"])
	assert_eq(KeybindTouch.shown_override(), KeybindTouch.Shown.ALWAYS)
	assert_almost_eq(KeybindTouch.opacity(), 0.4, 0.001)
	assert_almost_eq(KeybindTouch.size_scale(), 1.5, 0.001)
	assert_eq(KeybindTouch.action_for("jump_button"), "attack")


func test_hand_edited_touch_profile_is_checked() -> void:
	KeybindTouch.read_settings({
		"touch/opacity": 9.0,
		"touch/size": "big",
		"touch/shown": 7,
		"touch/action_jump_button": "no_such_action",
		"touch/action_other": 12,
	})
	assert_almost_eq(KeybindTouch.opacity(), KeybindTouch.OPACITY_MAX, 0.001, "held in range")
	assert_almost_eq(KeybindTouch.size_scale(), 1.0, 0.001, "the wrong type is left out")
	assert_eq(KeybindTouch.shown_override(), -1)
	assert_eq(KeybindTouch.action_for("jump_button"), "")
	assert_eq(KeybindTouch.action_for("other"), "")


# --- the layout: where each control sits and how big ----------------------------

func _area(at := Vector2(800, 600)) -> Control:
	var a := Control.new()
	a.name = "TouchArea"
	add_child_autofree(a)
	a.position = Vector2.ZERO
	a.size = at
	return a


func _in(area: Control, id := "jump_button", action := "jump", at := Vector2(200, 200)) -> KeybindTouch:
	var b := KeybindTouch.new()
	b.name = id
	b.mode = KeybindTouch.Mode.BUTTON
	b.action = action
	b.shown = KeybindTouch.Shown.ALWAYS
	area.add_child(b)
	b.position = at
	b.size = Vector2(100, 100)
	return b


func _centre(c: KeybindTouch) -> Vector2:
	return c.screen_rect().get_center()


func test_a_placed_control_sits_where_the_player_put_it() -> void:
	var b := _in(_area())
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(-1, -1), "the scene decides at first")
	KeybindTouch.set_place("jump_button", Vector2(0.5, 0.5))
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(0.5, 0.5))
	assert_almost_eq(_centre(b).x, 400.0, 0.01)
	assert_almost_eq(_centre(b).y, 300.0, 0.01)
	assert_true(b.handle(_touch(Vector2(400, 300))), "it is hit where it is drawn")
	assert_true(Input.is_action_pressed("jump"))


func test_a_placed_control_keeps_out_of_the_screen_edges() -> void:
	var b := _in(_area())
	KeybindTouch.set_place("jump_button", Vector2.ZERO)
	var r := b.screen_rect()
	assert_true(r.position.x >= KeybindTouch.EDGE - 0.01 and r.position.y >= KeybindTouch.EDGE - 0.01, str(r))
	KeybindTouch.set_place("jump_button", Vector2(5, 5))
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2.ONE, "held between 0 and 1")
	r = b.screen_rect()
	assert_true(r.end.x <= 800 - KeybindTouch.EDGE + 0.01 and r.end.y <= 600 - KeybindTouch.EDGE + 0.01, str(r))


func test_a_control_has_its_own_size() -> void:
	var area := _area()
	var a := _in(area)
	var b := _in(area, "attack_button", "attack", Vector2(400, 200))
	KeybindTouch.set_control_size("jump_button", 1.5)
	assert_almost_eq(KeybindTouch.control_size("jump_button"), 1.5, 0.001)
	assert_almost_eq(a.scale.x, 1.5, 0.001)
	assert_almost_eq(b.scale.x, 1.0, 0.001, "the other control keeps its size")
	assert_almost_eq(KeybindTouch.control_size("attack_button"), 1.0, 0.001)
	KeybindTouch.set_control_size("jump_button", 9.0)
	assert_almost_eq(KeybindTouch.control_size("jump_button"), KeybindTouch.SIZE_MAX, 0.001)
	KeybindTouch.set_size_scale(1.5)
	assert_almost_eq(a.effective_scale(), KeybindTouch.SIZE_MAX, 0.001, "both sizes together stay in range")
	assert_almost_eq(b.effective_scale(), 1.5, 0.001)


func test_reset_layout_puts_every_control_back() -> void:
	var b := _in(_area())
	KeybindTouch.set_opacity(0.4)
	KeybindTouch.set_size_scale(1.5)
	KeybindTouch.set_action("jump_button", "attack")
	KeybindTouch.set_place("jump_button", Vector2(0.8, 0.2))
	KeybindTouch.set_control_size("jump_button", 0.6)
	KeybindTouch.reset_layout()
	assert_eq(b.position, Vector2(200, 200), "back where the scene put it")
	assert_almost_eq(b.scale.x, 1.0, 0.001)
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(-1, -1))
	assert_almost_eq(KeybindTouch.size_scale(), 1.0, 0.001)
	assert_almost_eq(KeybindTouch.opacity(), 0.4, 0.001, "opacity is not layout")
	assert_eq(KeybindTouch.action_for("jump_button"), "attack", "nor are the actions")


func test_a_new_screen_size_keeps_the_place() -> void:
	var area := _area()
	var b := _in(area)
	KeybindTouch.set_place("jump_button", Vector2(0.5, 0.5))
	area.size = Vector2(400, 300)
	await wait_process_frames(2)
	assert_almost_eq(_centre(b).x, 200.0, 0.01)
	assert_almost_eq(_centre(b).y, 150.0, 0.01)


func test_the_layout_survives_a_save_and_a_load() -> void:
	KeybindTouch.set_place("jump_button", Vector2(0.25, 0.75))
	KeybindTouch.set_control_size("jump_button", 1.25)
	KeybindStore.save(KeybindStore.from_input_map(), {}, PATH)
	assert_eq(KeybindStore.write_settings(KeybindTouch.settings(), PATH), OK)
	KeybindTouch.reset()
	KeybindTouch.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(0.25, 0.75))
	assert_almost_eq(KeybindTouch.control_size("jump_button"), 1.25, 0.001)


func test_a_reset_layout_is_saved_too() -> void:
	KeybindTouch.set_place("jump_button", Vector2(0.25, 0.75))
	KeybindStore.save(KeybindStore.from_input_map(), {}, PATH)
	KeybindStore.write_settings(KeybindTouch.settings(), PATH)
	KeybindTouch.reset_layout()
	assert_eq(KeybindStore.write_settings(KeybindTouch.settings(), PATH), OK)
	KeybindTouch.reset()
	KeybindTouch.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(-1, -1), "the old place left the file")


func test_hand_edited_layout_is_checked() -> void:
	KeybindTouch.read_settings({
		"touch/at_jump_button": Vector2(5, -1),
		"touch/at_left": "left",
		"touch/at_listed": [0.25, 0.75],
		"touch/at_short": [0.5],
		"touch/size_jump_button": 9.0,
		"touch/size_big": "big",
	})
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(1, 0), "held between 0 and 1")
	assert_eq(KeybindTouch.place_of("left"), Vector2(-1, -1), "the wrong type is left out")
	assert_eq(KeybindTouch.place_of("listed"), Vector2(0.25, 0.75), "two numbers are a place")
	assert_eq(KeybindTouch.place_of("short"), Vector2(-1, -1))
	assert_almost_eq(KeybindTouch.control_size("jump_button"), KeybindTouch.SIZE_MAX, 0.001)
	assert_almost_eq(KeybindTouch.control_size("big"), 1.0, 0.001)


func test_controls_press_nothing_while_the_layout_is_edited() -> void:
	var b := _in(_area())
	KeybindTouch.set_editing(true)
	assert_true(KeybindTouch.is_editing())
	assert_false(b.handle(_touch(Vector2(250, 250))))
	assert_false(Input.is_action_pressed("jump"))
	KeybindTouch.set_editing(false)
	assert_true(b.handle(_touch(Vector2(250, 250))))


# --- the layout editor -------------------------------------------------------------

func _editor(path := "") -> KeybindTouchEditor:
	var e := KeybindTouchEditor.new()
	e.save_path = path
	add_child_autofree(e)
	return e


func test_the_editor_moves_a_control_with_a_finger() -> void:
	var b := _in(_area())
	var e := _editor()
	assert_true(KeybindTouch.is_editing(), "the controls rest while it is open")
	assert_true(e.handle(_touch(Vector2(250, 250))))
	e.handle(_drag(Vector2(400, 300)))
	e.handle(_touch(Vector2(400, 300), false))
	assert_almost_eq(_centre(b).x, 400.0, 0.01)
	assert_almost_eq(_centre(b).y, 300.0, 0.01)
	assert_almost_eq(KeybindTouch.place_of("jump_button").x, 0.5, 0.001)
	assert_false(Input.is_action_pressed("jump"), "moving it pressed nothing")


func test_the_editor_handle_resizes_a_control() -> void:
	var b := _in(_area())
	var e := _editor()
	var corner := b.screen_rect().end  # the handle sits on the lower right corner
	assert_true(e.handle(_touch(corner)))
	e.handle(_drag(Vector2(250, 250) + (corner - Vector2(250, 250)) * 1.5))
	e.handle(_touch(corner, false))
	assert_almost_eq(KeybindTouch.control_size("jump_button"), 1.5, 0.01)
	assert_almost_eq(_centre(b).x, 250.0, 0.01, "it grows around its middle")


func test_the_editor_pinch_resizes_a_control() -> void:
	_in(_area())
	var e := _editor()
	e.handle(_touch(Vector2(230, 250), true, 0))
	e.handle(_touch(Vector2(270, 250), true, 1))
	e.handle(_drag(Vector2(310, 250), 1))
	assert_almost_eq(KeybindTouch.control_size("jump_button"), 2.0, 0.01, "twice as far apart, twice the size")


func test_the_editor_done_saves_and_cancel_puts_it_back() -> void:
	var b := _in(_area())
	KeybindStore.save(KeybindStore.from_input_map(), {}, PATH)
	var e := _editor(PATH)
	watch_signals(e)
	e.handle(_touch(Vector2(250, 250)))
	e.handle(_drag(Vector2(400, 300)))
	e.handle(_touch(Vector2(400, 300), false))
	e.done()
	assert_signal_emitted_with_parameters(e, "closed", [true])
	assert_false(KeybindTouch.is_editing())
	var saved = KeybindStore.load(PATH)["settings"].get("touch/at_jump_button")
	assert_eq(saved, Vector2(0.5, 0.5))
	var again := _editor()
	watch_signals(again)
	again.handle(_touch(Vector2(400, 300)))
	again.handle(_drag(Vector2(600, 300)))
	again.cancel()
	assert_signal_emitted_with_parameters(again, "closed", [false])
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(0.5, 0.5), "cancel puts the old layout back")
	assert_almost_eq(_centre(b).x, 400.0, 0.01)


func test_the_editor_reset_and_its_buttons() -> void:
	var b := _in(_area())
	KeybindTouch.set_place("jump_button", Vector2(0.5, 0.5))
	var e := _editor()
	await wait_process_frames(1)
	for button in [e.done_button(), e.reset_button(), e.cancel_button()]:
		assert_true(button.size.x >= 48.0 and button.size.y >= 48.0, "a 48 px target: %s" % button.size)
	e.reset_button().pressed.emit()
	assert_eq(b.position, Vector2(200, 200))
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(-1, -1))


# --- the Controls screen -----------------------------------------------------------

func _screen() -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return s


func test_the_screen_has_no_touch_row_without_touch_controls() -> void:
	var s: KeybindControls = await _screen()
	assert_null(s.axes_control("touch/move"))


func test_the_screen_moves_and_resets_the_layout() -> void:
	_in(_area())
	var s: KeybindControls = await _screen()
	var move := s.axes_control("touch/move") as Button
	assert_not_null(move)
	move.pressed.emit()
	await wait_process_frames(1)
	var e := s.touch_editor()
	assert_not_null(e, "Move opens the layout editor")
	e.handle(_touch(Vector2(250, 250)))
	e.handle(_drag(Vector2(400, 300)))
	e.handle(_touch(Vector2(400, 300), false))
	e.done()
	await wait_process_frames(1)
	assert_eq(KeybindStore.get_setting("touch/at_jump_button", null, PATH), Vector2(0.5, 0.5))
	(s.axes_control("touch/reset") as Button).pressed.emit()
	await wait_process_frames(1)
	assert_eq(KeybindTouch.place_of("jump_button"), Vector2(-1, -1))
	assert_null(KeybindStore.get_setting("touch/at_jump_button", null, PATH), "the reset is saved")
	assert_string_contains(s.status_text, "layout")
