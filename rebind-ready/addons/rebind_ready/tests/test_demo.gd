extends GutTest
## The demo scene loads, installs the actions and opens its Controls screen.

const DEMO := "res://addons/rebind_ready/demo/demo.tscn"
const PAD := KeybindDevices.Kind.PAD
const KBM := KeybindDevices.Kind.KEYBOARD_MOUSE
const XBOX := KeybindActions.PadStyle.XBOX


func before_each() -> void:
	_clear_save()
	KeybindDevices.reset()
	KeybindDevices.use(KBM, XBOX)
	KeybindActions.pad_style = XBOX


func after_each() -> void:
	await wait_process_frames(1)
	_release_look()
	for code in [KEY_Q, KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_M, KEY_EQUAL]:
		_key(code, false)
	for action in ["dash", "attack", "move_right"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	_motion(JOY_AXIS_LEFT_X, 0.0)
	_motion(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	if InputMap.has_action("crouch"):
		Input.action_release("crouch")
		KeybindActions.set_toggle("crouch", false)
	KeybindPlayers.reset()
	KeybindGyro.reset()
	KeybindSettings.reset()
	KeybindKenney.stop()
	KeybindPrompt.textures.clear()
	KeybindActions.reserved = []
	get_tree().paused = false
	KeybindAxes.reset()
	KeybindDevices.reset()
	KeybindActions.pad_style = XBOX
	KeybindStore.conflict_rule = KeybindStore.ConflictRule.MOVE
	KeybindActions.keep_space_out_of_accept = false
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	InputMap.load_from_project_settings()
	KeybindActions.install()
	_clear_save()


## The demo's save, its last good copy and an unfinished save: a copy left by an
## earlier run would load in the next test.
static func _clear_save() -> void:
	for p in ["user://rebind_ready_demo.cfg", "user://rebind_ready_demo.cfg.bak", "user://rebind_ready_demo.cfg.tmp",
			"user://rebind_ready_demo_p2.cfg", "user://rebind_ready_demo_p2.cfg.bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_the_demo_runs_and_pause_opens_the_settings_menu() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	assert_true(InputMap.has_action("move_up"), "the demo installs the actions")
	var controls := demo.find_child("Controls", true, false) as KeybindControls
	assert_not_null(controls)
	assert_false(controls.visible, "closed at start")
	var hint := demo.find_child("Hint", true, false) as Label
	assert_string_contains(hint.text, "W")
	assert_string_contains(demo.hint_text(1), "Move up: Left Stick Up")
	assert_string_contains(demo.hint_text(1), "Jump: A")
	assert_string_contains(demo.hint_text(0), "Jump: Space")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	demo._unhandled_input(esc)
	assert_not_null(demo.settings_menu, "pause opens the Settings menu")
	assert_true(get_tree().paused, "and pauses the game")
	(demo.settings_menu.find_child("ToControls", true, false) as Button).pressed.emit()
	assert_null(demo.settings_menu, "its Controls button closes the menu")
	assert_true(controls.visible, "and opens the Controls screen")
	assert_true(get_tree().paused, "in a game still paused")
	# A rebind works in the paused demo: the key goes in through the engine's input.
	controls.begin_capture("jump", 0)
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	j.pressed = true
	Input.parse_input_event(j)
	Input.flush_buffered_events()
	assert_eq(controls.bindings["jump"][0], "key:-:%d" % KEY_J, "a rebind while paused")
	controls.closed.emit()
	assert_false(controls.visible, "and Close shuts it")
	assert_false(get_tree().paused, "and the game goes on")


func test_the_controls_fit_a_small_and_a_large_window() -> void:
	for room: Vector2i in [Vector2i(800, 500), Vector2i(1280, 720), Vector2i(3440, 1440)]:
		var vp := SubViewport.new()
		vp.size = room
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.add_child(demo)
		demo.controls.visible = true
		await wait_process_frames(3)
		assert_true(Rect2(Vector2.ZERO, room).encloses(demo.controls.get_global_rect()),
				"%s in %s" % [demo.controls.get_global_rect(), room])
		assert_false(demo.hint.visible, "the hint does not show behind the screen")


func test_the_demos_text_grows_with_the_window() -> void:
	# With a mouse the demo is drawn for 1280 x 720, so the Controls screen has room for its
	# list; a touch screen keeps the larger text, for fingers (the third value: a touch screen).
	for pair in [[Vector2i(800, 500), 16.0, 0], [Vector2i(1280, 720), 16.0, 0], [Vector2i(1920, 1080), 24.0, 0],
			[Vector2i(3840, 2160), 48.0, 0], [Vector2i(1280, 720), 19.0, 1], [Vector2i(1920, 1080), 28.0, 1],
			[Vector2i(3840, 2160), 57.0, 1]]:
		var window := Window.new()
		window.size = pair[0]
		add_child_autofree(window)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		demo.touch_screen = pair[2]
		window.add_child(demo)
		demo.controls.visible = true
		await wait_process_frames(4)
		var grown: float = window.size.y / window.get_visible_rect().size.y
		var text: float = demo.controls.get_theme_font_size("font_size", "Label") * grown
		var where := "%s, touch screen %d" % [pair[0], pair[2]]
		assert_between(text, pair[1] - 0.1, pair[1] + 1.5, "pixels of text at " + where)
		assert_true(window.get_visible_rect().encloses(demo.controls.get_global_rect()), "it fits " + where)
		if pair[0] == Vector2i(1920, 1080) and pair[2] == 0:
			# What the first store picture shows: the list, not two and a half rows of it.
			var list := (demo.controls.find_child("List", true, false) as ScrollContainer).get_global_rect()
			var whole := 0
			for action: String in demo.controls.visible_actions():
				if list.encloses((demo.controls.binding_buttons(action)[0] as Control).get_global_rect()):
					whole += 1
			assert_gte(whole, 5, "whole rows in the list at 1920 x 1080")


func test_the_prompts_switch_with_the_device() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var row := demo.find_child("Prompts", true, false)
	assert_not_null(row, "the demo has a row of prompts")
	var prompts: Array = row.find_children("*", "KeybindPrompt", true, false)
	assert_eq(prompts.map(func(p: KeybindPrompt) -> String: return p.action), ["jump", "interact", "pause"])
	var jump: KeybindPrompt = prompts[0]
	var device := demo.find_child("Device", true, false) as Label
	var hint := demo.find_child("Hint", true, false) as Label
	assert_eq(device.text, "Keyboard and mouse")
	assert_eq(jump.glyph()["shape"], "keycap", "a keycap on the keyboard")
	assert_string_contains(hint.text, "Jump: Space")

	KeybindDevices.use(PAD, KeybindActions.PadStyle.PLAYSTATION, 0)
	assert_true(KeybindActions.is_pad_token(jump.shown_token()), "a pad button once a pad is used")
	assert_eq(jump.glyph()["shape"], "face")
	assert_string_contains(device.text, "PlayStation")
	assert_eq(KeybindActions.pad_style, KeybindActions.PadStyle.PLAYSTATION, "pad names follow the pad")
	assert_string_contains(hint.text, "Move up: Left Stick Up")

	KeybindDevices.use(PAD, KeybindActions.PadStyle.SWITCH, 0)
	assert_string_contains(device.text, "Switch")

	KeybindDevices.use(KBM, KeybindActions.PadStyle.SWITCH, 0)
	assert_false(KeybindActions.is_pad_token(jump.shown_token()), "back to keys on the keyboard")
	assert_string_contains(hint.text, "Jump: Space")

	KeybindDevices.use(KeybindDevices.Kind.TOUCH, KeybindActions.PadStyle.SWITCH, 0)
	assert_eq(device.text, "Touch screen", "the touch screen has its own name")
	KeybindDevices.use(KBM, KeybindActions.PadStyle.SWITCH, 0)


func test_the_style_picker_changes_the_look_of_the_controls() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var picker := demo.find_child("StylePicker", true, false) as OptionButton
	assert_not_null(picker)
	assert_eq(picker.item_count, KeybindControls.Style.size(), "one entry per style")
	for style: int in KeybindControls.Style.values():
		assert_ne(picker.get_item_index(style), -1, "style %d has an entry" % style)
	assert_eq(picker.get_selected_id(), KeybindControls.Style.KEYCAPS, "keycaps at start")
	assert_eq(demo.controls.menu_style, KeybindControls.Style.KEYCAPS)
	for style: int in [KeybindControls.Style.COMPACT, KeybindControls.Style.PAPER, KeybindControls.Style.TEXT]:
		var i := picker.get_item_index(style)
		picker.select(i)
		picker.item_selected.emit(i)
		assert_eq(demo.controls.menu_style, style)
		assert_eq(demo.controls.theme, KeybindControls.STYLE_THEMES.get(style), "theme of style %d" % style)


func test_the_rule_picker_sets_what_happens_to_a_taken_key() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var picker := demo.find_child("RulePicker", true, false) as OptionButton
	assert_not_null(picker)
	assert_eq(picker.item_count, KeybindStore.ConflictRule.size(), "one entry per rule")
	assert_eq(picker.get_selected_id(), KeybindStore.ConflictRule.MOVE, "move at start")
	for rule: int in [KeybindStore.ConflictRule.SWAP, KeybindStore.ConflictRule.ALLOW_BOTH, KeybindStore.ConflictRule.REFUSE]:
		var i := picker.get_item_index(rule)
		assert_ne(i, -1, "rule %d has an entry" % rule)
		picker.select(i)
		picker.item_selected.emit(i)
		assert_eq(demo.controls.conflict_rule, rule)
		assert_eq(KeybindStore.conflict_rule, rule)
	var before := KeybindStore.from_input_map()
	demo.controls.save_path = ""
	demo.controls.visible = true
	demo.controls.begin_capture("jump", 0)
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.pressed = true
	demo.controls.capture_event(w)
	await wait_process_frames(1)
	var after := KeybindStore.from_input_map()
	assert_eq(after["move_up"], before["move_up"], "refuse keeps W on Move up")
	assert_eq(after["jump"], before["jump"], "and Jump as it was")


func test_the_pickers_stay_clear_of_the_controls() -> void:
	for room: Vector2i in [Vector2i(800, 500), Vector2i(1280, 720)]:
		var vp := SubViewport.new()
		vp.size = room
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.add_child(demo)
		demo.controls.visible = true
		await wait_process_frames(3)
		var pickers := demo.find_child("Pickers", true, false) as Control
		assert_not_null(pickers)
		assert_true(pickers.is_visible_in_tree(), "the pickers show while the screen is open")
		var r := pickers.get_global_rect()
		assert_false(r.intersects(demo.controls.get_global_rect()), "%s clear of %s" % [r, demo.controls.get_global_rect()])
		assert_true(Rect2(Vector2.ZERO, room).encloses(r), "%s in %s" % [r, room])


const LOOK := ["look_left", "look_right", "look_up", "look_down"]


func _release_look() -> void:
	for action in LOOK:
		if InputMap.has_action(action):
			Input.action_release(action)


func test_the_demo_has_four_look_actions_on_the_right_stick() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var want := {"look_left": ["axis-:-:2", "key:-:74"], "look_right": ["axis+:-:2", "key:-:76"],
			"look_up": ["axis-:-:3", "key:-:73"], "look_down": ["axis+:-:3", "key:-:75"]}
	var b := KeybindStore.from_input_map()
	for action: String in want:
		assert_true(InputMap.has_action(action), action + " is installed")
		assert_false(KeybindActions.row_of(action).is_empty(), action + " has a row on the Controls screen")
		for token: String in want[action]:
			assert_has(b.get(action, []), token, action)
	assert_eq(KeybindActions.validate(KeybindActions.actions), [] as Array[String],
			"the look keys clash with no other action")


func test_the_right_stick_turns_the_box_and_it_holds_its_facing() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var body := demo.find_child("Body", true, false) as Control
	assert_almost_eq(body.rotation, 0.0, 0.001, "faces right at the start")
	Input.action_press("look_down", 1.0)
	await wait_process_frames(2)
	assert_almost_eq(body.rotation, PI / 2, 0.01, "the stick down turns the box down")
	_release_look()
	await wait_process_frames(2)
	assert_almost_eq(body.rotation, PI / 2, 0.01, "released, it keeps its facing")
	Input.action_press("look_left", 0.1)
	await wait_process_frames(2)
	assert_almost_eq(body.rotation, PI / 2, 0.01, "a push inside the dead zone turns nothing")
	_release_look()
	KeybindAxes.set_inverted("stick_x", true)
	Input.action_press("look_right", 1.0)
	await wait_process_frames(2)
	assert_almost_eq(absf(body.rotation), PI, 0.01, "an inverted stick_x turns it the other way")
	_release_look()
	KeybindAxes.reset()
	KeybindAxes.set_sensitivity("stick_y", 3.0)
	Input.action_press("look_right", 1.0)
	Input.action_press("look_up", 1.0)
	await wait_process_frames(2)
	assert_almost_eq(body.rotation, -atan2(3.0, 1.0), 0.01, "sensitivity weighs each axis")
	_release_look()
	KeybindAxes.reset()


func test_every_text_on_the_keycaps_can_be_read() -> void:
	var theme: Theme = load("res://addons/rebind_ready/keycaps_theme.tres")
	for state in ["normal", "hover", "pressed"]:
		var text := theme.get_color("font_color" if state == "normal" else "font_%s_color" % state, "Button")
		var key := (theme.get_stylebox(state, "Button") as StyleBoxFlat).bg_color
		assert_gt(_contrast(text, key), 4.5, state)
	var panel := (theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).bg_color
	assert_gt(_contrast(theme.get_color("font_color", "Label"), panel), 4.5, "labels")
	assert_gt(_contrast((theme.get_stylebox("focus", "Button") as StyleBoxFlat).border_color, panel), 3.0, "focus ring")


## WCAG 2.2 contrast ratio.
func _contrast(a: Color, b: Color) -> float:
	var light := [a, b].map(func(c: Color) -> float:
		var l := c.srgb_to_linear()
		return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b)
	return (maxf(light[0], light[1]) + 0.05) / (minf(light[0], light[1]) + 0.05)


const SAVE := "user://rebind_ready_demo.cfg"


static func _key(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	return ev


static func _key_event(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _demo(panic := PackedStringArray()) -> Node:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	demo.panic_args = panic
	add_child_autofree(demo)
	await wait_process_frames(2)
	return demo


func test_a_mapped_press_shows_its_key_its_action_and_what_it_does() -> void:
	var demo: Node = await _demo()
	var line := demo.find_child("LastPress", true, false) as Label
	assert_not_null(line, "the line is there")
	assert_false(line.visible, "and hidden until a press")
	demo._unhandled_input(_key_event(KEY_E))
	assert_true(line.visible)
	assert_eq(line.text, "E: Interact. Changes the square's colour.")
	demo._unhandled_input(_key_event(KEY_SPACE))
	assert_eq(line.text, "Space: Jump. Makes the square hop.")
	var up := InputEventKey.new()
	up.physical_keycode = KEY_E
	demo._unhandled_input(up)
	assert_eq(line.text, "Space: Jump. Makes the square hop.", "a key let go says nothing")
	demo._process(demo.LAST_PRESS_SECONDS + 0.1)
	assert_false(line.visible, "it goes after a moment")


func test_every_action_the_player_can_press_says_what_it_does() -> void:
	var demo: Node = await _demo()
	var actions: Array = KeybindStore.from_input_map().keys()
	assert_gt(actions.size(), 15, "the demo's actions are installed")
	for action: String in actions:
		assert_true(demo.DOES.has(action), action)


func test_esc_pauses_the_game_and_closes_the_settings_menu() -> void:
	var demo: Node = await _demo()
	assert_eq(KeybindActions.context_of("menu_back"), KeybindActions.CONTEXT_MENU, "Back plays in the menu")
	var b := KeybindStore.from_input_map()
	assert_has(b["menu_back"], "key:-:%d" % KEY_ESCAPE, "Esc is Back in the menu")
	assert_has(b["pause"], "key:-:%d" % KEY_ESCAPE, "and pause in the game")
	(demo.find_child("SettingsButton", true, false) as Button).pressed.emit()
	var menu: KeybindSettingsMenu = demo.settings_menu
	assert_not_null(menu, "Settings opens the Settings menu")
	assert_true(get_tree().paused, "over a paused game")
	assert_false(menu.show_controls, "the Controls screen has its own key")
	assert_true(menu.game_fits_window, "the demo fits its own screens, so UI size starts at 100%")
	await wait_process_frames(1)
	var size := menu.find_child("Text size", true, false) as HSlider
	assert_not_null(size, "the Accessibility tab is there")
	size.value = 1.5
	assert_eq(KeybindStore.load(SAVE)["settings"].get(KeybindSettings.KEY + "access/text_scale"), 1.5,
			"a choice is saved in the demo's file, beside the keys")
	demo._unhandled_input(_key_event(KEY_ESCAPE))
	assert_null(demo.settings_menu, "Esc closes the menu")
	assert_false(demo.controls.visible, "and does not open the Controls screen")
	assert_false(get_tree().paused)
	demo._unhandled_input(_key_event(KEY_ESCAPE))
	assert_not_null(demo.settings_menu, "in the game Esc pauses and opens the menu")
	assert_true(get_tree().paused)
	assert_false(demo.controls.visible)
	var focus := demo.get_viewport().gui_get_focus_owner()
	assert_true(focus != null and demo.settings_menu.is_ancestor_of(focus),
			"the focus starts in the menu, so a pad or the keys reach its buttons")
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	demo._unhandled_input(start)
	assert_null(demo.settings_menu, "Start, which opens the menu on a pad, closes it too")
	assert_false(get_tree().paused)
	demo._unhandled_input(start)
	assert_not_null(demo.settings_menu, "and opens it again")
	var quit := demo.settings_menu.find_child("Quit", true, false) as Button
	assert_not_null(quit, "with a way out of the demo where it has a window")
	assert_true(quit.pressed.is_connected(demo.quit_demo))
	var row := quit.get_parent()
	assert_eq(row.get_children().map(func(b: Node) -> String: return String(b.name)), ["ToControls", "Quit", "OwnGap", "Close"])
	assert_eq(quit.text, "Quit", "a Button translates its own text: the demo hands it over untranslated")
	demo.close_settings()
	demo.offers_quit = false
	demo._unhandled_input(_key_event(KEY_F1))
	assert_not_null(demo.settings_menu, "F1 opens the Settings menu")
	assert_null(demo.settings_menu.find_child("Quit", true, false), "no Quit in a browser tab or on a phone")
	assert_not_null(demo.settings_menu.find_child("ToControls", true, false))
	demo.close_settings()


func test_the_controls_have_profiles_share_codes_and_an_apply_toggle() -> void:
	var demo: Node = await _demo()
	assert_true(demo.controls.show_profiles, "profiles and presets")
	assert_true(demo.controls.show_share_codes, "share codes")
	var apply := demo.find_child("ApplyToggle", true, false) as CheckBox
	assert_not_null(apply)
	assert_false(demo.controls.staged, "changes apply at once at the start")
	apply.button_pressed = true
	assert_true(demo.controls.staged, "ticked, changes wait for Apply")
	apply.button_pressed = false
	assert_false(demo.controls.staged)


func test_crouch_squashes_the_square_held_or_toggled() -> void:
	var demo: Node = await _demo()
	var body := demo.find_child("Body", true, false) as Control
	Input.action_press("crouch")
	await wait_process_frames(2)
	assert_lt(body.scale.y, 1.0, "held, the square crouches")
	Input.action_release("crouch")
	await wait_process_frames(2)
	assert_eq(body.scale.y, 1.0, "let go, it stands")
	KeybindActions.set_toggle("crouch", true)
	Input.action_press("crouch")
	await wait_process_frames(2)
	Input.action_release("crouch")
	await wait_process_frames(2)
	assert_lt(body.scale.y, 1.0, "in toggle mode it stays down after the key is let go")
	Input.action_press("crouch")
	await wait_process_frames(2)
	Input.action_release("crouch")
	await wait_process_frames(2)
	assert_eq(body.scale.y, 1.0, "and the next press stands it up")


func test_the_demo_reads_the_gyro_choices_from_its_save() -> void:
	KeybindGyro.enabled = true
	KeybindGyro.sensitivity_x = 2.0
	KeybindStore.write_settings(KeybindGyro.settings(), SAVE)
	KeybindGyro.reset()
	await _demo()
	assert_true(KeybindGyro.enabled, "gyro on comes back from the file")
	assert_eq(KeybindGyro.sensitivity_x, 2.0)


func test_a_second_pad_joins_as_player_two() -> void:
	var demo: Node = await _demo()
	var press := func(device: int) -> void:
		var ev := InputEventJoypadButton.new()
		ev.device = device
		ev.button_index = JOY_BUTTON_Y
		ev.pressed = true
		demo._unhandled_input(ev)
	press.call(0)
	assert_eq(KeybindPlayers.device_of(1), 0, "the first pad is player 1's")
	assert_null(demo.find_child("Player2", true, false))
	press.call(1)
	assert_eq(KeybindPlayers.player_of(1), 2, "the next pad seats player 2")
	var p2 := demo.find_child("Player2", true, false) as Node2D
	assert_not_null(p2, "with a square of their own")
	var was := p2.position
	var p1_was: Vector2 = demo.player.position
	Input.action_press(KeybindPlayers.action_for(2, "move_right"))
	await wait_process_frames(3)
	Input.action_release(KeybindPlayers.action_for(2, "move_right"))
	assert_gt(p2.position.x, was.x, "their own move keys move it")
	assert_eq(demo.player.position, p1_was, "and not player 1")


func test_the_demo_shows_each_frame_as_a_message() -> void:
	var demo: Node = await _demo()
	var net := demo.find_child("Net", true, false) as Label
	assert_not_null(net)
	assert_string_contains(net.text, "bytes")
	var n := net.text.get_slice(": ", 1).to_int()
	assert_between(n, 1, 64, "a few bytes: " + net.text)


func test_the_picture_picker_shows_kenney_and_own_pictures() -> void:
	var demo: Node = await _demo()
	var picker := demo.find_child("PicturePicker", true, false) as OptionButton
	assert_not_null(picker)
	assert_eq(picker.item_count, 3)
	var space := "key:-:%d" % KEY_SPACE
	assert_null(KeybindPrompt.texture_for(space, XBOX), "drawn at the start")
	picker.select(1)
	picker.item_selected.emit(1)
	assert_true(KeybindKenney.in_use(), "Kenney's pictures")
	assert_not_null(KeybindPrompt.texture_for(space, XBOX))
	picker.select(2)
	picker.item_selected.emit(2)
	assert_false(KeybindKenney.in_use(), "Kenney's go")
	assert_true(KeybindPrompt.texture_for(space, XBOX) is ImageTexture, "and the demo's own picture stands in for Space")
	picker.select(0)
	picker.item_selected.emit(0)
	assert_null(KeybindPrompt.texture_for(space, XBOX), "drawn again")


func test_the_tip_names_the_jump_key_and_follows_a_rebind() -> void:
	var demo: Node = await _demo()
	var tip := demo.find_child("Tip", true, false) as KeybindRichText
	assert_not_null(tip)
	assert_string_contains(tip.text, "Space")
	demo.controls.save_path = ""
	demo.controls.visible = true
	demo.controls.begin_capture("jump", 0)
	demo.controls.capture_event(_key_event(KEY_J))
	await wait_process_frames(1)
	assert_string_contains(tip.text, "J", "the sentence follows the rebind")
	assert_false(tip.text.contains("Space"))


func test_a_reserved_key_is_refused_in_the_demo() -> void:
	var demo: Node = await _demo()
	assert_has(KeybindActions.reserved, "key:-:%d" % KEY_F12)
	demo.controls.save_path = ""
	demo.controls.visible = true
	demo.controls.begin_capture("jump", 0)
	demo.controls.capture_event(_key_event(KEY_F12))
	await wait_process_frames(1)
	assert_does_not_have(demo.controls.bindings["jump"], "key:-:%d" % KEY_F12, "F12 is refused")
	assert_has(demo.controls.bindings["jump"], "key:-:%d" % KEY_SPACE, "and Jump keeps Space")


func test_the_panic_flag_brings_the_default_keys_back() -> void:
	var moved := {"jump": ["key:-:%d" % KEY_J]}
	assert_eq(KeybindStore.save(moved, {}, SAVE), OK)
	var demo: Node = await _demo()
	assert_has(KeybindStore.from_input_map()["jump"], "key:-:%d" % KEY_J, "the saved key comes back")
	demo.free()
	var again: Node = await _demo(PackedStringArray([KeybindStore.PANIC_FLAG]))
	assert_has(KeybindStore.from_input_map()["jump"], "key:-:%d" % KEY_SPACE, "--reset-controls: the default key")
	assert_true(FileAccess.file_exists(SAVE + ".bak"), "the old file stays as a backup")
	assert_not_null(again)


func test_q_and_space_together_spin_the_square() -> void:
	var demo: Node = await _demo()
	_key(KEY_Q)
	_key(KEY_SPACE)
	await wait_process_frames(2)
	assert_gt(demo._spin, 0.0, "the combo spins the square")
	assert_eq(demo._hop, 0.0, "and Space inside it does not jump")
	_key(KEY_Q, false)
	_key(KEY_SPACE, false)


func test_every_word_of_the_demo_is_in_the_template() -> void:
	var pot := FileAccess.get_file_as_string("res://addons/rebind_ready/translations/rebind_ready.pot")
	var demo_script: GDScript = load("res://addons/rebind_ready/demo/demo.gd")
	var words: Array = []
	words.append_array((demo_script.get_script_constant_map()["PICTURE_NAMES"] as Dictionary).values())
	words.append_array([demo_script.get_script_constant_map()["TIP"], demo_script.get_script_constant_map()["NET_LINE"],
			"Wait for Apply", "Settings", "Key in use", "Back", "Spin", "Pictures", "Menu style", "Theme",
			"Support Me", "Demo mode", "Quit", "Closes the demo.", "Pauses the game and opens the Settings menu.",
			"To try it: open Controls, click Jump's key, then press the key Move up uses."])
	for w: String in words:
		assert_string_contains(pot, 'msgid "%s"' % w)


## The kinds of input the token grammar has (KeybindActions: "<kind>:<mods>:<code>"),
## plus a combo and a modifier chord, each with a demo action that answers it.
const KINDS := ["key", "keycode", "mouse", "joy", "axis+", "axis-", "mod", "modL", "modR"]


static func _motion(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


static func _mouse(button: MouseButton, down := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	ev.position = Vector2(-1000, -1000)  # beside every button of the screen
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	return ev


static func _pad(button: JoyButton, down := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = down
	return ev


static func _side(code: Key, location: KeyLocation, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.location = location
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	return ev


func test_the_demos_table_has_every_kind_of_input() -> void:
	await _demo()
	var kinds := {}
	var wheel := false
	var trigger := false
	var combo_keys := false
	var combo_pad := false
	var chord := false
	for row in KeybindActions.actions:
		for token: String in row["defaults"]:
			if KeybindActions.is_combo(token):
				combo_keys = combo_keys or not KeybindActions.is_pad_token(KeybindActions.combo_parts(token)[0])
				combo_pad = combo_pad or KeybindActions.is_pad_token(KeybindActions.combo_parts(token)[0])
				continue
			kinds[token.get_slice(":", 0)] = true
			chord = chord or token.get_slice(":", 1) != "-"
			wheel = wheel or token in ["mouse:-:%d" % MOUSE_BUTTON_WHEEL_UP, "mouse:-:%d" % MOUSE_BUTTON_WHEEL_DOWN]
			trigger = trigger or token in ["axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT, "axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT]
	for kind in KINDS:
		assert_true(kinds.has(kind), "a demo action binds a '%s' input" % kind)
	assert_true(wheel, "the wheel")
	assert_true(trigger, "a trigger")
	assert_true(chord, "a key with a modifier (Shift+=)")
	assert_true(combo_keys, "a combo of keys")
	assert_true(combo_pad, "a combo of pad buttons")
	assert_eq(KeybindActions.validate(KeybindActions.actions), [] as Array[String], "and no two defaults clash")


func test_every_input_kind_has_a_demo_action_that_reacts() -> void:
	var demo: Node = await _demo()
	var body := demo.find_child("Body", true, false) as Control
	# A key: Space jumps.
	_key(KEY_SPACE)
	_key(KEY_SPACE, false)
	assert_gt(demo._hop, 0.0, "key: Space jumps")
	# A layout key: M (where the layout prints it) drops a mark.
	var marks: int = demo.marks.get_child_count()
	_key(KEY_M)
	_key(KEY_M, false)
	assert_eq(demo.marks.get_child_count(), marks + 1, "layout key: M drops a mark")
	# A mouse button: the left one attacks.
	_mouse(MOUSE_BUTTON_LEFT)
	_mouse(MOUSE_BUTTON_LEFT, false)
	assert_gt(demo._attack, 0.0, "mouse button: the left one attacks")
	demo._attack = 0.0
	# The wheel zooms.
	var zoom: float = demo.camera.zoom.x
	_mouse(MOUSE_BUTTON_WHEEL_UP)
	assert_gt(demo.camera.zoom.x, zoom, "wheel: up zooms in")
	# A pad button: X recolours.
	var colour: Color = (body as ColorRect).color
	demo._unhandled_input(_pad(JOY_BUTTON_X))
	assert_ne((body as ColorRect).color, colour, "pad button: X recolours")
	# A trigger: the right one attacks, the left one dashes.
	_motion(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	assert_gt(demo._attack, 0.0, "trigger: the right one attacks")
	_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_motion(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait_process_frames(1)
	assert_eq(demo.speed(), demo.SPEED * demo.DASH, "trigger: the left one dashes")
	_motion(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait_process_frames(1)
	assert_eq(demo.speed(), demo.SPEED, "let go, it walks")
	# A stick: pushed right, the square goes right.
	var at: Vector2 = demo.player.position
	_motion(JOY_AXIS_LEFT_X, 1.0)
	await wait_process_frames(3)
	_motion(JOY_AXIS_LEFT_X, 0.0)
	assert_gt(demo.player.position.x, at.x, "stick: the left stick moves")
	# A modifier alone: either Shift dashes, left Ctrl spins, right Ctrl drops a mark.
	_side(KEY_SHIFT, KEY_LOCATION_RIGHT)
	await wait_process_frames(1)
	assert_eq(demo.speed(), demo.SPEED * demo.DASH, "modifier: Shift alone dashes")
	_side(KEY_SHIFT, KEY_LOCATION_RIGHT, false)
	_side(KEY_CTRL, KEY_LOCATION_LEFT)
	await wait_process_frames(1)
	assert_gt(demo._spin, 0.0, "left modifier: left Ctrl spins")
	_side(KEY_CTRL, KEY_LOCATION_LEFT, false)
	marks = demo.marks.get_child_count()
	_side(KEY_CTRL, KEY_LOCATION_RIGHT)
	_side(KEY_CTRL, KEY_LOCATION_RIGHT, false)
	assert_eq(demo.marks.get_child_count(), marks + 1, "right modifier: right Ctrl drops a mark")
	# A modifier chord: Shift+= zooms in.
	await wait_process_frames(SPIN_FRAMES)
	zoom = demo.camera.zoom.x
	var plus := InputEventKey.new()
	plus.physical_keycode = KEY_EQUAL
	plus.keycode = KEY_EQUAL
	plus.shift_pressed = true
	plus.pressed = true
	Input.parse_input_event(plus)
	Input.flush_buffered_events()
	await wait_process_frames(2)
	_key(KEY_EQUAL, false)
	assert_gt(demo.camera.zoom.x, zoom, "chord: Shift+= zooms in")
	# A combo of pad buttons: both bumpers spin.
	await wait_process_frames(SPIN_FRAMES)
	KeybindActions.held_probe = func(token: String) -> bool: return token in ["joy:-:9", "joy:-:10"]
	demo._spin_was = false
	await wait_process_frames(2)
	assert_gt(demo._spin, 0.0, "pad combo: both bumpers spin")
	KeybindActions.held_probe = Callable()


const SPIN_FRAMES := 40


func test_every_kind_of_input_can_be_rebound_and_the_demo_follows() -> void:
	var demo: Node = await _demo()
	var c: KeybindControls = demo.controls
	c.save_path = ""
	c.visible = true
	var take := func(action: String, ev: InputEvent) -> String:
		c.begin_capture(action, 0)
		c.capture_event(ev)
		c.cancel_capture()
		return String(c.bindings[action][0])
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	assert_eq(take.call("jump", key), "key:-:%d" % KEY_G, "a key")
	var chord := InputEventKey.new()
	chord.physical_keycode = KEY_G
	chord.ctrl_pressed = true
	chord.pressed = true
	assert_eq(take.call("mark", chord), "key:C:%d" % KEY_G, "a key with a modifier")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_MIDDLE
	mouse.pressed = true
	assert_eq(take.call("attack", mouse), "mouse:-:%d" % MOUSE_BUTTON_MIDDLE, "a mouse button")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	assert_eq(take.call("zoom_in", wheel), "mouse:-:%d" % MOUSE_BUTTON_WHEEL_DOWN, "the wheel")
	assert_eq(take.call("interact", _pad(JOY_BUTTON_Y)), "joy:-:%d" % JOY_BUTTON_Y, "a pad button")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = -1.0
	assert_eq(take.call("move_left", stick), "axis-:-:%d" % JOY_AXIS_RIGHT_X, "a stick")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	assert_eq(take.call("crouch", trigger), "axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT, "a trigger")
	c.begin_capture("dash", 0)
	var alt := InputEventKey.new()
	alt.physical_keycode = KEY_ALT
	alt.keycode = KEY_ALT
	alt.location = KEY_LOCATION_LEFT
	alt.pressed = true
	c.capture_event(alt)
	var up := alt.duplicate() as InputEventKey
	up.pressed = false
	c.capture_event(up)
	assert_eq(String(c.bindings["dash"][0]), "modL:-:%d" % KEY_ALT, "a modifier alone, pressed and let go")
	c.visible = false
	await wait_process_frames(1)
	# The demo answers the new inputs.
	_key(KEY_G)
	_key(KEY_G, false)
	assert_gt(demo._hop, 0.0, "G now jumps")
	_mouse(MOUSE_BUTTON_MIDDLE)
	_mouse(MOUSE_BUTTON_MIDDLE, false)
	assert_gt(demo._attack, 0.0, "the middle button now attacks")
	var body := demo.find_child("Body", true, false) as Control
	var colour: Color = (body as ColorRect).color
	demo._unhandled_input(_pad(JOY_BUTTON_Y))
	assert_ne((body as ColorRect).color, colour, "Y now recolours")
	_side(KEY_ALT, KEY_LOCATION_LEFT)
	await wait_process_frames(1)
	assert_eq(demo.speed(), demo.SPEED * demo.DASH, "left Alt now dashes")
	_side(KEY_ALT, KEY_LOCATION_LEFT, false)


func test_map_my_buttons_saves_a_named_profile_the_controls_show() -> void:
	var demo: Node = await _demo()
	KeybindDevices.use(PAD, XBOX, 0)
	(demo.find_child("MapButton", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	var wiz: KeybindWizard = demo.wizard
	assert_not_null(wiz, "the bar's Map my buttons opens it")
	assert_eq(wiz.device, KeybindWizard.Device.PAD, "for the pad in use")
	assert_true(get_tree().paused, "over the paused game")
	while wiz.action() != "jump":
		wiz.skip()
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	assert_true(wiz.capture_event(y))
	assert_eq(wiz.phase, KeybindWizard.Phase.CONFLICT, "Y is the demo's Mark button")
	wiz.swap()
	while wiz.phase == KeybindWizard.Phase.LISTEN:
		wiz.skip()
	wiz.keep()
	wiz.set_profile_name("Couch pad")
	wiz.confirm_name()
	await wait_process_frames(1)
	assert_null(demo.wizard, "it closes when the profile is saved")
	assert_false(get_tree().paused)
	assert_eq(KeybindStore.active_profile(SAVE), "Couch pad", "the demo's file has the new profile, in use")
	assert_true(demo.controls.bindings["jump"].has("joy:-:%d" % JOY_BUTTON_Y), "the Controls screen shows the new map")
	assert_true(demo.controls.profile_names().has("Couch pad"))


func test_the_setup_screen_opens_again_and_hands_on_to_map_my_buttons() -> void:
	var demo: Node = await _demo()
	KeybindDevices.use(PAD, XBOX, 0)
	(demo.find_child("SetupButton", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	var setup: KeybindFirstRun = demo.setup
	assert_not_null(setup, "the bar's setup button opens it")
	assert_true(get_tree().paused, "over the paused game")
	setup.pick_preset(KeybindActions.PRESET_SOUTHPAW)
	setup.pick_prompt_style(KeybindSettings.PromptStyle.PLAYSTATION)
	setup.set_map_buttons(true)
	assert_eq(setup.done(), OK)
	await wait_process_frames(1)
	assert_null(demo.setup, "it closes on Done")
	assert_true(KeybindFirstRun.seen(SAVE), "the demo's file remembers it")
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.PLAYSTATION)
	assert_not_null(demo.wizard, "Map my buttons opens next")
	assert_true(demo.wizard.bindings["move_left"].has("axis-:-:%d" % JOY_AXIS_RIGHT_X), "from the Southpaw keys")
	demo.wizard.cancel()
	await wait_process_frames(1)
	assert_null(demo.wizard)
	assert_false(get_tree().paused)
	KeybindSettings.reset()


func test_with_the_swap_the_pads_bottom_button_closes_the_demos_settings() -> void:
	var demo: Node = await _demo()
	demo.open_settings()
	await wait_process_frames(1)
	var row := demo.settings_menu.find_child("Swap confirm and back", true, false) as CheckButton
	assert_not_null(row, "the demo's Settings menu has the swap")
	row.button_pressed = true
	get_viewport().gui_release_focus()
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	get_viewport().push_input(a, true)
	await wait_process_frames(1)
	assert_null(demo.settings_menu, "swapped: the bottom button goes back")
	assert_eq(KeybindStore.get_setting(KeybindSettings.KEY + "controls/swap_confirm", null, SAVE), true,
			"saved in the demo's file")
	demo.free()
	KeybindSettings.reset()


func test_the_settings_menu_picks_the_demos_button_prompts() -> void:
	var demo: Node = await _demo()
	demo.open_settings()
	await wait_process_frames(1)
	var picker := demo.settings_menu.find_child("Button prompts", true, false) as OptionButton
	assert_not_null(picker, "the demo's Settings menu has the prompt picker")
	var at := picker.get_item_index(KeybindSettings.PromptStyle.PLAYSTATION)
	picker.select(at)
	picker.item_selected.emit(at)
	demo.close_settings()
	KeybindDevices.use(PAD, XBOX, 0)
	assert_string_contains(demo.hint_text(), "Jump: Cross", "an Xbox pad in hand, PlayStation names")
	var jump: KeybindPrompt = demo.find_child("Prompts", true, false).find_children("*", "KeybindPrompt", true, false)[0]
	assert_eq(jump.glyph(), KeybindPrompt.glyph_for(jump.shown_token(), KeybindActions.PadStyle.PLAYSTATION))
	assert_eq(KeybindStore.get_setting(KeybindSettings.KEY + "controls/prompts", -1, SAVE),
			KeybindSettings.PromptStyle.PLAYSTATION, "saved in the demo's file")
	demo.free()
	KeybindSettings.reset()
	var again: Node = await _demo()
	KeybindDevices.use(PAD, XBOX, 0)
	assert_string_contains(again.hint_text(), "Jump: Cross", "the next run reads it back")


func test_the_demo_shows_the_controls_view_and_keeps_it() -> void:
	var demo: Node = await _demo()
	assert_eq(KeybindTiers.tier(), KeybindTiers.Tier.BASIC, "a first run opens on Basic")
	demo.controls.visible = true
	await wait_process_frames(1)
	var pick := demo.controls.axes_control("tier/view") as OptionButton
	assert_not_null(pick, "the Controls screen has the view picker")
	assert_true(demo.controls.axes_control("stick_y/invert").is_visible_in_tree(), "Basic: invert")
	assert_false(demo.controls.axes_control("stick_y/sensitivity").is_visible_in_tree(), "Basic: no speed")
	var at := pick.get_item_index(KeybindTiers.Tier.ADVANCED)
	pick.select(at)
	pick.item_selected.emit(at)
	await wait_process_frames(2)
	assert_true(demo.controls.axes_control("trigger_left/point").is_visible_in_tree(), "Advanced: the trigger")
	demo.controls.visible = false  # the demo opens its Settings menu only over the game
	demo.open_settings()
	await wait_process_frames(1)
	var view := demo.settings_menu.find_child("Controls view", true, false) as OptionButton
	assert_not_null(view, "the Settings menu has the picker too")
	assert_eq(view.get_selected_id(), KeybindTiers.Tier.ADVANCED, "and it agrees")
	assert_true((demo.settings_menu.find_child("Repeat filter", true, false) as Control).visible)
	demo.close_settings()
	assert_eq(KeybindStore.get_setting(KeybindTiers.SAVE_KEY, -1, SAVE), KeybindTiers.Tier.ADVANCED,
			"saved in the demo's file")
	demo.free()
	KeybindSettings.reset()
	var again: Node = await _demo()
	assert_eq(KeybindTiers.tier(), KeybindTiers.Tier.ADVANCED, "the next run reads it back")
	again.free()
	KeybindSettings.reset()


func test_the_demo_reads_back_the_assist_choices() -> void:
	KeybindStore.write_settings({KeybindAssist.KEY + "mash": KeybindAssist.Mash.HOLD}, SAVE)
	var demo: Node = await _demo()
	assert_eq(KeybindAssist.mash(), KeybindAssist.Mash.HOLD, "the mash mode survives a restart")
	demo.free()
	KeybindAssist.reset()
	KeybindPress.reset()


const DemoLook := preload("res://addons/rebind_ready/demo/demo_look.gd")
const DemoReadouts := preload("res://addons/rebind_ready/demo/demo_readouts.gd")


func test_the_low_vision_theme_reaches_every_screen() -> void:
	var demo: Node = await _demo()
	var card := demo.find_child("TopCard", true, false) as PanelContainer
	demo.set_theme(DemoLook.Scheme.CONTRAST)
	assert_true(KeybindSettings.high_contrast(), "the addon's High contrast goes on with it")
	assert_eq((card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,
			DemoLook.palette_for(DemoLook.Scheme.CONTRAST, demo.dark).card)
	assert_eq(demo.controls.get_theme_color("font_color", "Label"), KeybindSettingsMenu.CONTRAST_INK, "the Controls screen too")
	demo.set_theme(DemoLook.Scheme.STANDARD)
	assert_false(KeybindSettings.high_contrast(), "and off again")
	assert_eq(demo.controls.theme, KeybindControls.STYLE_THEMES.get(demo.controls.menu_style),
			"the Controls screen has its menu style back")
	KeybindSettings.set_high_contrast(true)
	demo.open_settings()
	demo.close_settings()
	assert_eq(demo.look_theme, DemoLook.Scheme.CONTRAST, "High contrast in Settings picks the theme too")
	KeybindSettings.set_high_contrast(false)


func test_the_theme_and_its_light_or_dark_are_two_pickers_side_by_side() -> void:
	var demo: Node = await _demo()
	var theme_picker := demo.find_child("ThemePicker", true, false) as OptionButton
	var mode_picker := demo.find_child("LookPicker", true, false) as OptionButton
	assert_not_null(theme_picker)
	assert_not_null(mode_picker)
	assert_eq(theme_picker.get_parent(), mode_picker.get_parent(), "the light or dark switch sits next to the theme")
	var caption := theme_picker.get_parent().get_child(0) as Label
	assert_not_null(caption, "the two pickers have a caption, as the others do")
	assert_eq(caption.text, "Theme")
	assert_eq(demo.LOOK_NAMES.values(), ["Auto", "Light", "Dark"])
	var card := demo.find_child("TopCard", true, false) as PanelContainer
	for theme: int in demo.THEME_NAMES:
		for dark in [false, true]:
			demo.set_theme(theme)
			demo.set_look(DemoLook.Mode.DARK if dark else DemoLook.Mode.LIGHT)
			assert_eq((card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,
					DemoLook.palette_for(theme, dark).card, "%s, dark %s" % [demo.THEME_NAMES[theme], dark])
			assert_eq(theme_picker.get_selected_id(), theme, "the picker shows the theme")
	demo.set_theme(DemoLook.Scheme.STANDARD)


func test_each_access_theme_is_named_for_whom_it_serves_and_keeps_its_floor() -> void:
	var demo: Node = await _demo()
	var floors := {
		DemoLook.Scheme.CONTRAST: ["Low vision (high contrast)", 7.0],
		DemoLook.Scheme.COLOUR_SAFE: ["Colour blindness (safe colours)", 4.5],
		DemoLook.Scheme.LOW_STIMULUS: ["Sensory sensitivity (low stimulus)", 4.5],
		DemoLook.Scheme.GREYSCALE: ["No colour vision (greyscale)", 4.5],
	}
	for theme: int in floors:
		assert_eq(demo.THEME_NAMES[theme], floors[theme][0])
		for dark in [false, true]:
			var p := DemoLook.palette_for(theme, dark)
			var name := "%s, dark %s" % [floors[theme][0], dark]
			for ink in ["text", "muted", "primary"]:
				for paper in ["ground", "card", "raised"]:
					assert_gte(DemoLook.contrast(p[ink], p[paper]), floors[theme][1], "%s: %s on %s" % [name, ink, paper])
			assert_gte(DemoLook.contrast(p.on_primary, p.primary), 4.5, "%s: on_primary" % name)
			for role: String in p:
				if theme == DemoLook.Scheme.CONTRAST:
					assert_ne(p[role], Color.WHITE, "%s: no pure white (%s)" % [name, role])
				if theme == DemoLook.Scheme.GREYSCALE:
					assert_lt((p[role] as Color).s, 0.02, "%s: %s has no colour" % [name, role])


func test_the_low_stimulus_theme_has_no_near_white_glare_and_no_glaring_text() -> void:
	# The British Dyslexia Association: dark (not black) text on a light (not white)
	# ground, not overly contrasted. APCA: body text Lc 75 to 90.
	for dark in [false, true]:
		var p := DemoLook.palette_for(DemoLook.Scheme.LOW_STIMULUS, dark)
		for paper in ["ground", "card", "raised"]:
			var lum: float = (p[paper] as Color).srgb_to_linear().get_luminance()
			assert_lte(lum, 0.75, "%s is off-white, not near-white (%.2f)" % [paper, lum])
			assert_lte(DemoLook.contrast(p.text, p[paper]), 12.0, "text on %s is not overly contrasted" % paper)
		assert_gt((p.text as Color).srgb_to_linear().get_luminance(), 0.0, "dark, not black, text")


func test_the_greyscale_states_step_apart_in_lightness() -> void:
	for dark in [false, true]:
		var p := DemoLook.palette_for(DemoLook.Scheme.GREYSCALE, dark)
		var steps: Array = []
		for state in ["primary", "error", "warn", "ok"]:
			steps.append((p[state] as Color).srgb_to_linear().get_luminance() + 0.05)
		for i in range(1, steps.size()):
			var ratio: float = maxf(steps[i], steps[i - 1]) / minf(steps[i], steps[i - 1])
			assert_gte(ratio, 1.25, "dark %s: each state a clear step from the one before" % dark)


func test_the_low_stimulus_theme_holds_the_motion_still_and_gives_it_back() -> void:
	var demo: Node = await _demo()
	KeybindSettings.set_reduced_motion(false)
	demo.set_theme(DemoLook.Scheme.LOW_STIMULUS)
	assert_true(KeybindSettings.reduced_motion(), "reduced motion goes on with it")
	demo.set_look(DemoLook.Mode.DARK)
	assert_true(KeybindSettings.reduced_motion(), "in its dark version too")
	demo.set_theme(DemoLook.Scheme.STANDARD)
	assert_false(KeybindSettings.reduced_motion(), "and off with it, as it was")
	KeybindSettings.set_reduced_motion(true)
	demo.set_theme(DemoLook.Scheme.LOW_STIMULUS)
	demo.set_theme(DemoLook.Scheme.STANDARD)
	assert_true(KeybindSettings.reduced_motion(), "the player's own choice stays")
	KeybindSettings.set_reduced_motion(false)


func test_the_ui_size_multiplies_the_fit_to_the_window() -> void:
	var demo: Node = await _demo()
	demo.touch_screen = 0
	assert_eq(demo.drawn_for(), demo.DRAWN_FOR_MOUSE, "with a mouse")
	demo.touch_screen = 1
	assert_eq(demo.drawn_for(), demo.DRAWN_FOR, "on a touch screen")
	var drawn: Vector2 = demo.drawn_for()
	assert_eq(demo.fit_factor(drawn, 1.0), 1.0, "the size it is drawn for")
	assert_eq(demo.fit_factor(drawn * 2.0, 1.0), 2.0, "twice the pixels, twice the size: it follows the resolution")
	assert_eq(demo.fit_factor(drawn * 2.0, 1.5), 3.0, "the player's UI size on top")
	assert_eq(demo.fit_factor(drawn, 0.75), 0.75, "and smaller too")
	assert_eq(demo.fit_factor(drawn * 0.5, 1.0), 1.0, "never smaller than drawn by the fit alone")


func test_esc_leaves_the_controls_screen_when_esc_plays_another_part() -> void:
	var demo: Node = await _demo()
	demo._open_controls()
	assert_true(demo.controls.visible)
	demo.controls.begin_capture("pause", 0)
	demo.controls.capture_event(_key_event(KEY_P))
	assert_false(KeybindActions.holds(demo.controls.bindings["pause"], "key:-:%d" % KEY_ESCAPE), "Pause is on P now")
	demo.controls._input(_key_event(KEY_ESCAPE))
	assert_false(demo.controls.visible, "Esc still closes the screen with Pause on P")
	assert_false(get_tree().paused)


func test_the_demo_wears_the_house_look_light_and_dark() -> void:
	# Every text role reads at 4.5:1 or more on the ground, a panel and a control.
	for dark in [true, false]:
		var p := DemoLook.palette(dark)
		for ink in ["text", "muted", "primary"]:
			for paper in ["ground", "card", "raised"]:
				assert_gte(DemoLook.contrast(p[ink], p[paper]), 4.5, "%s on %s, dark %s" % [ink, paper, dark])
		assert_gte(DemoLook.contrast(p.on_primary, p.primary), 4.5, "on_primary, dark %s" % dark)
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var card := demo.find_child("TopCard", true, false) as PanelContainer
	var body := demo.find_child("Body", true, false) as ColorRect
	var controls_theme: Theme = demo.controls.theme
	demo.set_look(DemoLook.Mode.LIGHT)
	assert_false(demo.dark, "Light is light")
	assert_eq((card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, DemoLook.LIGHT.card, "the panel is the light card")
	assert_eq(demo.hint.get_theme_color("font_color"), DemoLook.LIGHT.text, "its text the light text")
	assert_eq(body.color, DemoLook.LIGHT.mark, "the square wears the mark")
	demo.set_look(DemoLook.Mode.DARK)
	assert_true(demo.dark, "Dark is dark")
	assert_eq((card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color, DemoLook.DARK.card, "the panel is the dark card")
	assert_eq(body.color, DemoLook.DARK.mark)
	# The addon's own screens keep their menu styles: the demo themes none of them.
	assert_eq(demo.controls.theme, controls_theme, "the Controls screen's theme is its own")
	var up: Node = demo.controls.get_parent()
	while up != null:
		if up is Control:
			assert_null((up as Control).theme, "%s sets no theme over the Controls screen" % up.name)
		up = up.get_parent()
	var picker := demo.find_child("LookPicker", true, false) as OptionButton
	assert_not_null(picker, "a picker for the look")
	picker.select(picker.get_item_index(DemoLook.Mode.LIGHT))
	picker.item_selected.emit(picker.selected)
	assert_false(demo.dark, "the picker sets it")


func test_the_readouts_show_the_pad_in_use() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	var readouts := demo.find_child("Readouts", true, false) as Control
	assert_not_null(readouts)
	assert_eq(readouts.sample().pad, -1, "no pad: the readouts say so")
	KeybindDevices.use(PAD, XBOX, 0)
	KeybindAxes.set_deadzone(KeybindAxes.Stick.LEFT, 0.2)
	_motion(JOY_AXIS_LEFT_X, 0.1)
	var s: Dictionary = readouts.sample()
	assert_eq(s.pad, 0, "the pad in use")
	assert_almost_eq((s.left as Vector2).x, 0.1, 0.001, "the raw push")
	assert_eq(s.left_out, Vector2.ZERO, "inside the dead zone it counts as none")
	_motion(JOY_AXIS_LEFT_X, 0.6)
	_motion(JOY_AXIS_TRIGGER_RIGHT, 0.7)
	s = readouts.sample()
	assert_gt((s.left_out as Vector2).x, 0.0, "past it, it counts")
	assert_almost_eq(s.rt, 0.7, 0.001, "the trigger's raw pull")
	await wait_process_frames(2)
	assert_eq(readouts.custom_minimum_size, DemoReadouts.SIZE, "the plots get their room")
	_motion(JOY_AXIS_LEFT_X, 0.0)
	_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	# A touch screen's own controls stand where the readouts were.
	KeybindDevices.use(KeybindDevices.Kind.TOUCH, XBOX)
	await wait_process_frames(2)
	assert_false(readouts.is_visible_in_tree(), "hidden on a touch screen")


func test_f3_shows_what_every_action_does() -> void:
	var d: Node = await _demo()
	assert_false(d.live_view.visible)
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.physical_keycode = KEY_F3
	key.pressed = true
	d._unhandled_input(key)
	assert_true(d.live_view.visible)
	assert_string_starts_with(d.live_view.line_of("jump"), "jump: ")


func test_reduced_motion_holds_the_flair_still() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(3)
	var card := demo.find_child("TopCard", true, false) as Control
	demo._open_controls()
	await wait_process_frames(1)
	demo._close_controls()
	assert_lt(card.modulate.a, 1.0, "the hints fade back in")
	await wait_seconds(demo.FADE_SECONDS + 0.1)
	assert_eq(card.modulate.a, 1.0, "and end whole")
	KeybindSettings.set_reduced_motion(true)
	await wait_process_frames(2)
	assert_eq(demo.halo.pulse(), 0.0, "the halo holds still")
	demo._open_controls()
	await wait_process_frames(1)
	demo._close_controls()
	assert_eq(card.modulate.a, 1.0, "the hints come back at once")


func test_the_square_starts_clear_of_the_panels() -> void:
	for room: Vector2i in [Vector2i(800, 500), Vector2i(1280, 720)]:
		var vp := SubViewport.new()
		vp.size = room
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.add_child(demo)
		await wait_process_frames(4)
		var at: Vector2 = demo.get_viewport().get_canvas_transform() * demo.player.global_position
		var square := Rect2(at - Vector2(36, 36), Vector2(72, 72))
		for card_name in ["TopCard", "ReadoutsCard", "BarCard"]:
			var r := (demo.find_child(card_name, true, false) as Control).get_global_rect()
			assert_false(r.intersects(square), "%s: %s clear of %s at %s" % [card_name, square, r, room])


func test_the_controls_button_opens_the_list_with_its_search_and_undo() -> void:
	var demo: Node = await _demo()
	(demo.find_child("ControlsButton", true, false) as Button).pressed.emit()
	assert_true(demo.controls.visible, "every action in one list")
	assert_true(get_tree().paused, "over the paused game")
	assert_true((demo.controls.find_child("Search", true, false) as Control).is_visible_in_tree())
	var before: Dictionary = demo.controls.bindings.duplicate(true)
	demo.controls.remove_binding("jump", 0)
	assert_true((demo.controls.find_child("Undo", true, false) as Control).is_visible_in_tree())
	demo.controls.undo()
	assert_eq(demo.controls.bindings, before)
	demo.controls.search("jump")
	assert_eq(demo.controls.binding_buttons("jump").size() > 0, true)
	demo.controls.search("")


func test_another_device_keeps_undo_and_what_waits_for_apply() -> void:
	var demo: Node = await _demo()
	demo._open_controls()
	demo.controls.staged = true
	demo.controls.remove_binding("jump", 0)
	var mine: Dictionary = demo.controls.bindings.duplicate(true)
	KeybindDevices.use(PAD, XBOX, 0)
	KeybindDevices.use(KBM, XBOX, -1)
	await wait_process_frames(2)
	assert_eq(demo.controls.bindings, mine)
	assert_true((demo.controls.find_child("Undo", true, false) as Control).visible)
	demo.controls.discard_changes()
