extends GutTest
## Layout flips: the sticks, the triggers or the bumpers trade places in the
## live InputMap, the bindings and the save file keep the buttons as set, and the
## Controls screen shows and saves the choices.

const PATH := "user://test_keybind_layout.cfg"
const ROWS := [
	{"name": "fire", "defaults": ["axis+:-:5", "mouse:-:1"]},
	{"name": "aim", "defaults": ["axis+:-:4"]},
	{"name": "next", "defaults": ["joy:-:10"]},
	{"name": "prev", "defaults": ["joy:-:9"]},
	{"name": "move_left", "defaults": ["axis-:-:0", "key:-:65"]},
	{"name": "turn_left", "defaults": ["axis-:-:2"]},
	{"name": "crouch", "defaults": ["joy:-:7"]},
	{"name": "jump", "defaults": ["joy:-:0", "key:-:32"]},
]


func before_each() -> void:
	KeybindLayout.reset()
	KeybindActions.configure(ROWS)
	KeybindActions.install()
	KeybindAxes.reset()
	KeybindAxes.look_stick = KeybindAxes.Stick.RIGHT
	KeybindLayout.aim_action = &"aim"
	_clear()


func after_each() -> void:
	KeybindLayout.reset()
	KeybindAxes.look_stick = KeybindAxes.Stick.RIGHT
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## The tokens the live InputMap holds for `action`, as encoded, no flip undone.
func _live(action: String) -> Array:
	return InputMap.action_get_events(action).map(func(e: InputEvent) -> String: return KeybindActions.encode(e))


func _button(index: int, pressed := true) -> InputEventJoypadButton:
	var b := InputEventJoypadButton.new()
	b.button_index = index as JoyButton
	b.pressed = pressed
	return b


func test_nothing_flips_at_first() -> void:
	assert_eq(KeybindLayout.stick_swap(), KeybindLayout.Sticks.OFF)
	assert_false(KeybindLayout.triggers_swapped())
	assert_false(KeybindLayout.bumpers_swapped())
	assert_false(KeybindLayout.flipping())
	for t in ["joy:-:9", "axis+:-:5", "axis-:-:0", "key:-:65", "mouse:-:1"]:
		assert_eq(KeybindLayout.flip_token(t), t)
	assert_eq(_live("next"), ["joy:-:10"])


func test_the_bumpers_trade_in_the_map_and_the_bindings_stay() -> void:
	KeybindLayout.set_swap_bumpers(true)
	assert_eq(_live("next"), ["joy:-:9"], "next now fires on the left bumper")
	assert_eq(_live("prev"), ["joy:-:10"])
	assert_eq(_live("jump"), ["joy:-:0", "key:-:32"], "the face button stays")
	var saved := KeybindStore.from_input_map()
	assert_eq(saved["next"], ["joy:-:10"], "the binding is still the right bumper")
	assert_true(_button(JOY_BUTTON_LEFT_SHOULDER).is_action("next"), "a press of the left bumper is next")
	assert_eq(KeybindPrompt.token_for_action("next"), "joy:-:9", "the prompt shows the button that now fires it")
	KeybindLayout.set_swap_bumpers(false)
	assert_eq(_live("next"), ["joy:-:10"], "and back")


func test_the_triggers_trade() -> void:
	KeybindLayout.set_swap_triggers(true)
	assert_eq(_live("fire"), ["axis+:-:4", "mouse:-:1"], "the mouse stays")
	assert_eq(_live("aim"), ["axis+:-:5"])
	assert_eq(KeybindStore.from_input_map()["fire"], ["axis+:-:5", "mouse:-:1"])


func test_the_sticks_trade_with_their_clicks_and_the_look_reads() -> void:
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.ALWAYS)
	assert_true(KeybindLayout.sticks_swapped())
	assert_eq(_live("move_left"), ["axis-:-:2", "key:-:65"])
	assert_eq(_live("turn_left"), ["axis-:-:0"])
	assert_eq(_live("crouch"), ["joy:-:8"], "the left click moves to the right stick")
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.LEFT, "the look read follows")
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.OFF)
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.RIGHT)
	assert_eq(_live("crouch"), ["joy:-:7"])


func test_a_game_that_looks_with_the_left_stick_keeps_its_choice() -> void:
	KeybindAxes.look_stick = KeybindAxes.Stick.LEFT
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.ALWAYS)
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.RIGHT, "the swap trades the game's own choice")
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.OFF)
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.LEFT)


func test_while_aiming_trades_the_directions_only_while_aim_is_held() -> void:
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.WHILE_AIMING)
	assert_false(KeybindLayout.sticks_swapped(), "not yet aiming")
	assert_eq(_live("move_left"), ["axis-:-:0", "key:-:65"])
	Input.action_press("aim")
	KeybindLayout.update()
	assert_true(KeybindLayout.sticks_swapped())
	assert_eq(_live("move_left"), ["axis-:-:2", "key:-:65"])
	assert_eq(_live("crouch"), ["joy:-:7"], "the clicks stay while aiming")
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.LEFT)
	assert_true(Input.is_action_pressed("aim"), "aim itself is never let go by the swap")
	Input.action_release("aim")
	KeybindLayout.update()
	assert_false(KeybindLayout.sticks_swapped())
	assert_eq(_live("move_left"), ["axis-:-:0", "key:-:65"])
	assert_eq(KeybindAxes.look_stick, KeybindAxes.Stick.RIGHT)


func test_an_action_held_through_a_moved_event_is_let_go() -> void:
	Input.action_press("move_left")
	Input.action_press("jump")
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.ALWAYS)
	assert_false(Input.is_action_pressed("move_left"), "its stick moved, so it does not stay pressed")
	assert_true(Input.is_action_pressed("jump"), "an action whose events stayed is left alone")
	Input.action_release("jump")


func test_a_capture_under_a_flip_binds_the_button_pressed() -> void:
	KeybindLayout.set_swap_bumpers(true)
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	await wait_process_frames(2)
	s.begin_capture("jump", 0)
	s.capture_event(_button(JOY_BUTTON_RIGHT_SHOULDER))
	s.capture_event(_button(JOY_BUTTON_RIGHT_SHOULDER, false))
	await wait_process_frames(1)
	assert_true(_button(JOY_BUTTON_RIGHT_SHOULDER).is_action("jump"), "the right bumper pressed is the right bumper used")
	assert_true(KeybindStore.from_input_map()["jump"].has("joy:-:9"), "kept as the left bumper's binding while swapped")
	KeybindLayout.set_swap_bumpers(false)
	assert_true(_button(JOY_BUTTON_LEFT_SHOULDER).is_action("jump"), "and on the left one once the swap is off")


func test_a_flip_set_before_install_is_used_by_install() -> void:
	InputMap.erase_action("next")
	KeybindLayout.set_swap_bumpers(true)
	KeybindActions.install()
	assert_eq(_live("next"), ["joy:-:9"])


func test_the_choices_survive_a_save_and_a_load() -> void:
	KeybindLayout.set_stick_swap(KeybindLayout.Sticks.WHILE_AIMING)
	KeybindLayout.set_swap_triggers(true)
	assert_eq(KeybindStore.write_settings(KeybindLayout.settings(), PATH), OK)
	KeybindLayout.reset()
	assert_false(KeybindLayout.triggers_swapped())
	KeybindLayout.read_settings(KeybindStore.load(PATH, false)["settings"])
	assert_eq(KeybindLayout.stick_swap(), KeybindLayout.Sticks.WHILE_AIMING)
	assert_true(KeybindLayout.triggers_swapped())
	assert_false(KeybindLayout.bumpers_swapped())
	assert_eq(_live("fire"), ["axis+:-:4", "mouse:-:1"], "the load puts the flip in the map")


func test_a_bad_value_is_left_out() -> void:
	KeybindLayout.set_stick_swap(7)
	assert_eq(KeybindLayout.stick_swap(), KeybindLayout.Sticks.OFF)
	KeybindLayout.read_settings({"layout/sticks": "always", "layout/triggers": 1, "layout/bumpers": true})
	assert_eq(KeybindLayout.stick_swap(), KeybindLayout.Sticks.OFF, "a word is not a choice")
	assert_false(KeybindLayout.triggers_swapped(), "nor is a number")
	assert_true(KeybindLayout.bumpers_swapped(), "a good value next to them still counts")
	assert_eq(KeybindLayout.flip_token("combo:joy:-:9&joy:-:10"), "combo:joy:-:9&joy:-:10", "a combo keeps its buttons")


func test_the_screen_shows_saves_and_tags_the_choices() -> void:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	var sticks := s.axes_control("layout/sticks") as OptionButton
	var bumpers := s.axes_control("layout_buttons/bumpers") as CheckBox
	assert_not_null(sticks)
	assert_not_null(s.axes_control("layout_buttons/triggers"))
	assert_not_null(bumpers)
	assert_eq(sticks.item_count, KeybindLayout.Sticks.size())
	bumpers.button_pressed = true
	var index := sticks.get_item_index(KeybindLayout.Sticks.ALWAYS)
	sticks.select(index)
	sticks.item_selected.emit(index)
	await wait_process_frames(1)
	assert_true(KeybindLayout.bumpers_swapped())
	assert_eq(KeybindLayout.stick_swap(), KeybindLayout.Sticks.ALWAYS)
	assert_true(KeybindStore.get_setting("layout/bumpers", false, PATH))
	assert_eq(KeybindStore.get_setting("layout/sticks", 0, PATH), KeybindLayout.Sticks.ALWAYS)
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["next"], ["joy:-:10"], "the file keeps the binding as set")
	assert_eq(KeybindTiers.setting_of_control("layout/sticks"), "layout")
	assert_eq(KeybindTiers.setting_of_control("layout_buttons/bumpers"), "layout")
	assert_eq(KeybindTiers.setting_of_key("layout/triggers"), "layout")
	assert_eq(KeybindTiers.tier_of("layout"), KeybindTiers.Tier.BASIC)
