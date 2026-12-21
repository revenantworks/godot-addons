extends GutTest
## Local multiplayer: players join with a pad or the keyboard, keep their pad's
## number when it is unplugged, and each has keys, a save file and a Controls
## screen of their own.

const PATH := "user://test_keybind_players.cfg"
const SPACE := 32
const G_KEY := 71

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindPlayers.reset()
	KeybindPlayers.first_path = PATH
	_clear()


func after_each() -> void:
	if _screen != null:
		await wait_process_frames(1)
		for p in range(1, KeybindPlayers.MAX_PLAYERS + 1):
			KeybindControls.Saver.stop_trying(KeybindPlayers.path_for(p))
		_screen = null
	KeybindPlayers.reset()
	KeybindPlayers.first_path = KeybindStore.DEFAULT_PATH
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file().get_basename()):
			DirAccess.remove_absolute("user://" + f)


func _button(device: int, index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = index
	ev.pressed = true
	return ev


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _open(player: int) -> KeybindControls:
	_screen = KeybindControls.new()
	_screen.player = player
	add_child_autofree(_screen)
	_screen.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return _screen


# --- Joining ------------------------------------------------------------------

func test_a_pad_joins_as_the_next_player() -> void:
	assert_eq(KeybindPlayers.join(0), 1)
	assert_eq(KeybindPlayers.join(3), 2)
	assert_eq(KeybindPlayers.device_of(2), 3)
	assert_eq(KeybindPlayers.player_of(3), 2)
	assert_eq(KeybindPlayers.players(), [1, 2] as Array[int])


func test_the_same_pad_joining_again_keeps_its_player() -> void:
	assert_eq(KeybindPlayers.join(0), 1)
	assert_eq(KeybindPlayers.join(0), 1)
	assert_eq(KeybindPlayers.players().size(), 1)


func test_no_seat_left_answers_minus_one() -> void:
	KeybindPlayers.max_players = 2
	KeybindPlayers.join(0)
	KeybindPlayers.join(1)
	assert_eq(KeybindPlayers.join(2), -1)
	assert_eq(KeybindPlayers.join_keyboard(), -1)


func test_one_player_has_the_keyboard() -> void:
	assert_eq(KeybindPlayers.join_keyboard(), 1)
	assert_eq(KeybindPlayers.join_keyboard(), 1, "the keyboard joins once")
	assert_eq(KeybindPlayers.join(0), 2)
	assert_true(KeybindPlayers.has_keyboard(1))
	assert_false(KeybindPlayers.has_keyboard(2))
	assert_eq(KeybindPlayers.keyboard_player(), 1)


func test_the_keyboard_player_can_pick_up_a_pad() -> void:
	KeybindPlayers.join_keyboard()
	assert_eq(KeybindPlayers.join(4, 1), 1)
	assert_eq(KeybindPlayers.device_of(1), 4)
	assert_true(KeybindPlayers.has_keyboard(1))


func test_a_press_joins_the_one_who_pressed() -> void:
	assert_eq(KeybindPlayers.join_from(_button(2, JOY_BUTTON_START)), 1)
	assert_eq(KeybindPlayers.join_from(_key(KEY_ENTER)), 2)
	assert_eq(KeybindPlayers.join_from(_button(2, JOY_BUTTON_A)), 1, "a pad that joined stays")
	var up := _button(5, JOY_BUTTON_A)
	up.pressed = false
	assert_eq(KeybindPlayers.join_from(up), -1, "a release joins no one")
	assert_eq(KeybindPlayers.players().size(), 2)


func test_leaving_frees_the_seat_and_the_actions() -> void:
	KeybindPlayers.join(0)
	assert_true(InputMap.has_action("p1_jump"))
	KeybindPlayers.leave(1)
	assert_eq(KeybindPlayers.players().size(), 0)
	assert_false(InputMap.has_action("p1_jump"))
	assert_eq(KeybindPlayers.join(4), 1)


# --- Pads that go and come back -------------------------------------------------

func test_an_unplugged_pad_keeps_its_player_and_number() -> void:
	var hub := KeybindPlayers.events()
	watch_signals(hub)
	assert_eq(KeybindPlayers.join(2), 1)
	hub._on_joy_changed(2, false)
	assert_signal_emitted_with_parameters(hub, "pad_lost", [1])
	assert_eq(KeybindPlayers.device_of(1), 2, "the number stays with the player")
	assert_eq(KeybindPlayers.join(5), 2, "another pad takes no one's seat")
	hub._on_joy_changed(2, true)
	assert_signal_emitted_with_parameters(hub, "pad_back", [1])
	assert_eq(KeybindPlayers.join(2), 1)


# --- Keys of their own --------------------------------------------------------------

func test_each_player_has_a_save_file_of_their_own() -> void:
	assert_eq(KeybindPlayers.path_for(1), PATH)
	assert_eq(KeybindPlayers.path_for(2), "user://test_keybind_players_p2.cfg")
	KeybindPlayers.first_path = KeybindStore.DEFAULT_PATH
	assert_eq(KeybindPlayers.path_for(1), "user://keybinds.cfg")
	assert_eq(KeybindPlayers.path_for(3), "user://keybinds_p3.cfg")


func test_a_player_who_joins_gets_the_keys_in_their_file() -> void:
	var keys := KeybindStore.reset_all()
	keys["jump"] = ["key:-:%d" % G_KEY, "joy:-:3"]
	assert_eq(KeybindStore.save(keys, {}, KeybindPlayers.path_for(2)), OK)
	KeybindPlayers.join_keyboard()
	assert_eq(KeybindPlayers.join(0), 2)
	assert_eq(KeybindPlayers.bindings_of(2)["jump"], keys["jump"])
	assert_eq(KeybindPlayers.bindings_of(1)["jump"], KeybindActions.defaults_for("jump"))
	assert_true(InputMap.event_is_action(_button(0, 3), "p2_jump"))
	assert_false(InputMap.event_is_action(_key(G_KEY), "p2_jump"), "player 2 has no keyboard")


func test_a_players_pad_keys_answer_only_their_pad() -> void:
	KeybindPlayers.join(0)
	KeybindPlayers.join(1)
	assert_eq(KeybindPlayers.action_for(2, "jump"), "p2_jump")
	assert_true(InputMap.event_is_action(_button(1, JOY_BUTTON_A), "p2_jump"))
	assert_false(InputMap.event_is_action(_button(1, JOY_BUTTON_A), "p1_jump"))
	assert_true(InputMap.event_is_action(_button(0, JOY_BUTTON_A), "p1_jump"))


func test_keys_and_the_mouse_go_only_to_the_keyboard_player() -> void:
	KeybindPlayers.join_keyboard()
	KeybindPlayers.join(0)
	assert_true(InputMap.event_is_action(_key(SPACE), "p1_jump"))
	assert_false(InputMap.event_is_action(_key(SPACE), "p2_jump"))
	assert_false(InputMap.event_is_action(_button(0, JOY_BUTTON_A), "p1_jump"), "player 1 has no pad")


func test_a_player_reads_only_their_own_actions() -> void:
	KeybindPlayers.join(0)
	KeybindPlayers.join(1)
	Input.action_press("p2_jump")
	assert_true(KeybindPlayers.is_pressed(2, "jump"))
	assert_false(KeybindPlayers.is_pressed(1, "jump"))
	assert_eq(KeybindPlayers.strength(2, "jump"), 1.0)
	Input.action_release("p2_jump")
	assert_false(KeybindPlayers.is_pressed(2, "jump"))


func test_player_ones_keys_stay_on_the_plain_actions() -> void:
	var keys := KeybindStore.reset_all()
	keys["jump"] = ["key:-:%d" % G_KEY]
	KeybindPlayers.apply(1, keys)
	assert_eq(KeybindActions.tokens_in_map("jump"), ["key:-:%d" % G_KEY] as Array[String])
	KeybindPlayers.apply(2, keys)
	assert_eq(KeybindActions.tokens_in_map("jump"), ["key:-:%d" % G_KEY] as Array[String],
		"player 2 leaves the plain actions alone")


# --- A Controls screen per player ---------------------------------------------------

func test_a_players_screen_saves_to_that_players_file() -> void:
	KeybindPlayers.join_keyboard()
	KeybindPlayers.join(0)
	var s := await _open(2)
	assert_eq(s.save_path, KeybindPlayers.path_for(2))
	s.begin_capture("jump", 0)
	assert_true(s.capture_event(_button(0, 3)))
	assert_eq(KeybindPlayers.bindings_of(2)["jump"][0], "joy:-:3")
	assert_true(FileAccess.file_exists(KeybindPlayers.path_for(2)))
	assert_eq(KeybindStore.load(KeybindPlayers.path_for(2))["bindings"]["jump"][0], "joy:-:3")
	assert_true(KeybindActions.tokens_in_map("jump").has("joy:-:0"), "the plain actions stay")
	assert_true(InputMap.event_is_action(_button(0, 3), "p2_jump"))


func test_a_players_screen_takes_only_that_players_pad_and_keys() -> void:
	KeybindPlayers.join_keyboard()
	KeybindPlayers.join(0)
	var s := await _open(2)
	s.begin_capture("jump", 0)
	assert_false(s.capture_event(_button(1, 3)), "another pad")
	assert_false(s.capture_event(_key(G_KEY)), "player 1's keyboard")
	assert_true(s.is_capturing())
	s.cancel_capture()


func test_a_players_screen_names_the_player() -> void:
	KeybindPlayers.join(0)
	KeybindPlayers.join(1)
	var s := await _open(2)
	assert_eq(s._heading.text, "Controls: Player 2")


func test_a_player_has_profiles_of_their_own() -> void:
	KeybindPlayers.join_keyboard()
	KeybindPlayers.join(0)
	var s := await _open(2)
	assert_eq(s.profile_copy(), OK)
	s.begin_capture("jump", 0)
	assert_true(s.capture_event(_button(0, 3)))
	assert_eq(s.profile_switch("Default"), OK)
	assert_eq(KeybindPlayers.bindings_of(2)["jump"], KeybindActions.defaults_for("jump"))
	assert_eq(s.profile_switch("Default copy"), OK)
	assert_eq(KeybindPlayers.bindings_of(2)["jump"][0], "joy:-:3")
	assert_true(InputMap.event_is_action(_button(0, 3), "p2_jump"))
	assert_eq(KeybindStore.profile_names(KeybindPlayers.path_for(2)), ["Default", "Default copy"])
	assert_false(KeybindStore.profile_names(PATH).has("Default copy"), "player 1's file has its own")
