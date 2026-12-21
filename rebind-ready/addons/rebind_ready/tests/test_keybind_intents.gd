extends GutTest
## Network-ready input: what a player is pressing on one tick, as a few bytes a
## game's own netcode sends (encode, decode, tick, player id). The addon ships
## no networking; it makes the message and reads it back.

const PATH := "user://test_keybind_intents.cfg"


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindPlayers.reset()
	KeybindPlayers.first_path = PATH
	KeybindIntents.setup()
	_clear()


func after_each() -> void:
	_release_all()
	await wait_process_frames(1)
	KeybindActions.release_toggles()
	KeybindActions.set_context_enabled(KeybindActions.CONTEXT_GAMEPLAY, true)
	KeybindPlayers.reset()
	KeybindPlayers.first_path = KeybindStore.DEFAULT_PATH
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindIntents.setup()
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file().get_basename()):
			DirAccess.remove_absolute("user://" + f)


func _release_all() -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)


func _act(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _intent(tick: int, player: int, values: Dictionary) -> KeybindIntents.Intent:
	return KeybindIntents.Intent.new(tick, player, values)


func test_an_intent_goes_to_bytes_and_back_with_tick_player_and_strengths() -> void:
	Input.action_press("jump")
	Input.action_press("move_right", 0.6)
	Input.action_press("attack", 0.001)
	var sent := KeybindIntents.capture(4242, 3)
	assert_eq(sent.tick, 4242)
	assert_eq(sent.player, 3)
	var got := KeybindIntents.decode(KeybindIntents.encode(sent))
	assert_not_null(got, "the bytes read back")
	assert_eq(got.tick, 4242)
	assert_eq(got.player, 3)
	assert_true(got.is_pressed("jump"))
	assert_eq(got.strength("jump"), 1.0)
	assert_almost_eq(got.strength("move_right"), 0.6, 1.0 / 255.0)
	assert_true(got.is_pressed("attack"), "the lightest touch still counts as pressed")
	assert_gt(got.strength("attack"), 0.0)
	assert_false(got.is_pressed("crouch"))
	assert_eq(got.strength("crouch"), 0.0)
	assert_false(got.is_pressed("no_such_action"))
	assert_eq(got.pressed(), ["move_right", "jump", "attack"] as Array[String], "in table order")
	# The edges: the first and last tick and player that fit.
	for tick in [0, 0xFFFFFFFF]:
		for player in [0, 255]:
			var edge := KeybindIntents.decode(KeybindIntents.encode(_intent(tick, player, {"jump": 1.0})))
			assert_not_null(edge)
			assert_eq(edge.tick, tick)
			assert_eq(edge.player, player)
	assert_eq(KeybindIntents.capture(-1).tick, 0xFFFFFFFF, "a tick wraps at 32 bits")
	assert_eq(KeybindIntents.capture(0x100000000).tick, 0)
	assert_eq(KeybindIntents.encode(_intent(1, 256, {})).size(), 0, "a player id over 255 is refused")
	assert_eq(KeybindIntents.encode(_intent(1, -1, {})).size(), 0, "a negative player id is refused")
	assert_eq(KeybindIntents.encode(null).size(), 0)


func test_a_message_is_a_few_bytes() -> void:
	assert_eq(KeybindIntents.encode(KeybindIntents.capture(1)).size(), 10, "idle: 8 header bytes, 2 mask bytes")
	assert_eq(KeybindIntents.encode(_intent(1, 0, {"jump": 1.0})).size(), 10, "a button costs no byte")
	assert_eq(KeybindIntents.encode(_intent(1, 0, {"move_right": 0.6})).size(), 11, "a stick or trigger costs one")
	var three := _intent(1, 0, {"move_right": 0.6, "move_up": 1.0, "attack": 0.5})
	assert_eq(KeybindIntents.encode(three).size(), 13)
	var ignored := _intent(1, 0, {"jump": 1.0, "not_in_the_layout": 1.0})
	assert_eq(KeybindIntents.encode(ignored).size(), 10, "an action outside the layout is left out")


func test_newer_compares_ticks_across_the_wrap() -> void:
	assert_true(KeybindIntents.newer(1, 0))
	assert_false(KeybindIntents.newer(0, 1))
	assert_false(KeybindIntents.newer(5, 5))
	assert_true(KeybindIntents.newer(0, 0xFFFFFFFF), "tick 0 comes after the last tick")
	assert_true(KeybindIntents.newer(3, 0xFFFFFFFE))
	assert_false(KeybindIntents.newer(0xFFFFFFFF, 0))


func test_bad_bytes_are_refused() -> void:
	var good := KeybindIntents.encode(_intent(7, 2, {"move_right": 0.6, "jump": 1.0}))
	assert_not_null(KeybindIntents.decode(good))
	assert_null(KeybindIntents.decode(PackedByteArray()), "empty")
	assert_null(KeybindIntents.decode(good.slice(0, good.size() - 1)), "cut short")
	var longer := good.duplicate()
	longer.append(0)
	assert_null(KeybindIntents.decode(longer), "a byte too many")
	var other_format := good.duplicate()
	other_format[0] = 2
	assert_null(KeybindIntents.decode(other_format), "another format")
	var spare_bit := KeybindIntents.encode(KeybindIntents.capture(1))
	spare_bit[9] = spare_bit[9] | 0x80
	assert_null(KeybindIntents.decode(spare_bit), "a bit past the last action")
	var zero := good.duplicate()
	zero[zero.size() - 1] = 0
	assert_null(KeybindIntents.decode(zero), "a pressed stick at strength 0")


func test_a_message_from_another_action_table_is_refused() -> void:
	var before := KeybindIntents.schema_id()
	var bytes := KeybindIntents.encode(_intent(9, 1, {"jump": 1.0}))
	var rows: Array = KeybindActions.DEFAULT_ACTIONS.duplicate(true)
	rows.append({"name": "dash", "group": "Actions", "label": "Dash", "kind": KeybindActions.PRESSED,
		"defaults": ["key:-:81"]})
	assert_eq(KeybindActions.configure(rows), OK)
	assert_ne(KeybindIntents.schema_id(), before, "a new action is a new layout")
	assert_null(KeybindIntents.decode(bytes), "the other build's message is refused")
	assert_true(KeybindIntents.decode(KeybindIntents.encode(_intent(9, 1, {"dash": 1.0}))).is_pressed("dash"))
	assert_eq(KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS), OK)
	assert_eq(KeybindIntents.schema_id(), before, "the same table, the same id")
	assert_not_null(KeybindIntents.decode(bytes))


func test_just_pressed_and_released_compare_two_ticks() -> void:
	var idle := _intent(1, 0, {})
	var down := _intent(2, 0, {"jump": 1.0})
	assert_true(down.is_just_pressed("jump", idle))
	assert_true(down.is_just_pressed("jump", null), "no tick before: it went down now")
	assert_false(down.is_just_pressed("jump", down))
	assert_true(idle.is_just_released("jump", down))
	assert_false(idle.is_just_released("jump", idle))
	assert_false(idle.is_just_released("jump", null))


func test_capture_follows_hold_or_toggle() -> void:
	KeybindActions.set_toggle("crouch", true)
	_act("crouch", true)
	assert_true(KeybindIntents.capture(1).is_pressed("crouch"))
	_act("crouch", false)
	await wait_process_frames(2)
	assert_true(KeybindIntents.capture(2).is_pressed("crouch"), "a toggled action stays on after the key comes up")
	_act("crouch", true)
	assert_false(KeybindIntents.capture(3).is_pressed("crouch"), "the next press stops it")
	_act("crouch", false)


func test_capture_skips_a_context_that_is_off() -> void:
	Input.action_press("jump")
	assert_true(KeybindIntents.capture(1).is_pressed("jump"))
	KeybindActions.set_context_enabled(KeybindActions.CONTEXT_GAMEPLAY, false)
	Input.action_press("jump")
	assert_false(KeybindIntents.capture(2).is_pressed("jump"), "gameplay is off while a menu is open")


func test_a_seated_player_is_read_from_their_own_actions() -> void:
	assert_eq(KeybindPlayers.join(0), 1)
	Input.action_press("jump")
	assert_false(KeybindIntents.capture(1, 1).is_pressed("jump"), "player 1 reads p1_jump, not jump")
	Input.action_press(KeybindPlayers.action_for(1, "jump"))
	Input.action_press(KeybindPlayers.action_for(1, "move_left"), 0.4)
	var got := KeybindIntents.capture(2, 1)
	assert_true(got.is_pressed("jump"))
	assert_almost_eq(got.strength("move_left"), 0.4, 1.0 / 255.0)
	assert_eq(got.player, 1)
	assert_true(KeybindIntents.capture(3, 7).is_pressed("jump"), "an id with no seat reads the plain actions")


func test_play_presses_and_releases_the_plain_actions() -> void:
	KeybindIntents.play(_intent(1, 4, {"jump": 1.0, "move_right": 0.5}))
	assert_true(Input.is_action_pressed("jump"))
	assert_almost_eq(Input.get_action_strength("move_right"), 0.5, 0.01)
	assert_false(Input.is_action_pressed("crouch"))
	KeybindIntents.play(_intent(2, 4, {}))
	assert_false(Input.is_action_pressed("jump"))
	assert_eq(Input.get_action_strength("move_right"), 0.0)
	KeybindIntents.play(null)


func test_play_into_a_seated_player() -> void:
	assert_eq(KeybindPlayers.join(0), 1)
	KeybindIntents.play(_intent(1, 9, {"jump": 1.0}), 1)
	assert_true(Input.is_action_pressed(KeybindPlayers.action_for(1, "jump")))
	assert_false(Input.is_action_pressed("jump"))
	KeybindIntents.play(_intent(2, 9, {"jump": 1.0}), 3)
	assert_false(Input.is_action_pressed("jump"), "a player with no actions gets nothing")


func test_pack_sends_the_last_few_ticks_in_one_packet() -> void:
	var sent: Array = [_intent(10, 2, {}), _intent(11, 2, {"jump": 1.0}), _intent(12, 2, {"move_up": 0.75})]
	var bytes := KeybindIntents.pack(sent)
	var got := KeybindIntents.unpack(bytes)
	assert_eq(got.size(), 3)
	for i in 3:
		assert_eq(got[i].tick, sent[i].tick)
		assert_true(got[i].same_input(sent[i]))
	assert_eq(KeybindIntents.unpack(bytes.slice(0, bytes.size() - 1)), [], "a cut packet gives nothing")
	var longer := bytes.duplicate()
	longer.append(1)
	assert_eq(KeybindIntents.unpack(longer), [], "a byte too many gives nothing")
	assert_eq(KeybindIntents.unpack(KeybindIntents.pack([])), [])
	var many: Array = []
	for i in 256:
		many.append(_intent(i, 0, {}))
	assert_eq(KeybindIntents.pack(many).size(), 0, "more than 255 is refused")


func test_same_input_ignores_the_tick() -> void:
	Input.action_press("move_right", 0.6)
	var a := KeybindIntents.capture(1)
	var b := KeybindIntents.capture(2)
	assert_true(a.same_input(b))
	assert_true(_intent(1, 0, {"move_right": 0.6}).same_input(_intent(5, 0, {"move_right": 0.601})), "within a step")
	assert_false(_intent(1, 0, {"move_right": 0.6}).same_input(_intent(1, 0, {"move_right": 0.7})))
	assert_false(_intent(1, 0, {"jump": 1.0}).same_input(_intent(1, 0, {})))
	assert_false(a.same_input(null))


func test_a_game_can_send_only_some_actions() -> void:
	var table := KeybindIntents.schema_id()
	var full := KeybindIntents.encode(_intent(1, 0, {"jump": 1.0}))
	assert_eq(KeybindIntents.setup(["jump", "move_right"], ["move_right"]), OK)
	assert_eq(KeybindIntents.layout(), ["jump", "move_right"] as Array[String])
	assert_ne(KeybindIntents.schema_id(), table)
	assert_eq(KeybindIntents.encode(_intent(1, 0, {})).size(), 9, "one mask byte")
	assert_null(KeybindIntents.decode(full), "a message of the whole table is refused")
	assert_eq(KeybindIntents.setup(["no_such_action"]), ERR_INVALID_PARAMETER)
	assert_eq(KeybindIntents.setup(["jump", "jump"]), ERR_INVALID_PARAMETER)
	assert_eq(KeybindIntents.setup(["jump"], ["move_right"]), ERR_INVALID_PARAMETER)
	assert_eq(KeybindIntents.layout(), ["jump", "move_right"] as Array[String], "a refused layout keeps the last one")
	assert_eq(KeybindIntents.setup(), OK)
	assert_eq(KeybindIntents.layout(), KeybindActions.names(), "back to the action table")
	assert_eq(KeybindIntents.schema_id(), table)
