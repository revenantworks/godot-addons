extends GutTest
## Combos: up to four keys or buttons held together, in any order, as one
## binding ("combo:<part>&<part>"). A held combo answers alone: the single key
## or the smaller combo inside it stays quiet. Keys go through Input as a
## keyboard's do; a pad's buttons go through Input too, and through
## KeybindActions.held_probe where a test needs a pad that is not there.

const Q := "key:-:%d" % KEY_Q
const SPACE := "key:-:%d" % KEY_SPACE
const S := "key:-:%d" % KEY_S
# Concatenation, not % with an array: 4.5 and 4.6 refuse that as a constant.
const SPECIAL := "combo:" + Q + "&" + SPACE
const PATH := "user://test_keybind_combos.cfg"

var _held := {}


func before_each() -> void:
	_held.clear()
	KeybindActions.held_probe = Callable()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func after_each() -> void:
	for code in [KEY_Q, KEY_SPACE, KEY_S, KEY_CTRL]:
		_key(code, false)
	for button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_A]:
		_button(button, false)
	_held.clear()
	KeybindActions.held_probe = Callable()
	KeybindActions.set_context_enabled("gameplay", true)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _key(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	return ev


func _button(index: JoyButton, down := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = index
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	return ev


func _with(extra: Array) -> Array:
	var rows: Array = KeybindActions.DEFAULT_ACTIONS.duplicate(true)
	rows.append_array(extra)
	return rows


func _install(extra: Array) -> void:
	assert_eq(KeybindActions.configure(_with(extra)), OK)
	KeybindActions.install()


func test_a_combo_of_two_to_four_parts_is_valid_and_nothing_else_is() -> void:
	assert_true(KeybindActions.is_valid(SPECIAL))
	assert_true(KeybindActions.is_combo(SPECIAL))
	assert_true(KeybindActions.is_valid("combo:%s&%s&%s&key:-:%d" % [Q, SPACE, S, KEY_E]), "four parts")
	assert_null(KeybindActions.decode(SPECIAL), "a combo is no one event")
	for bad in ["combo:%s" % Q, "combo:%s&%s" % [Q, Q], "combo:%s&%s&%s&key:-:69&key:-:70" % [Q, SPACE, S],
			"combo:key:C:%d&%s" % [KEY_Q, SPACE], "combo:%s&joy:-:0" % Q, "combo:%s&nope" % Q, "combo:"]:
		assert_false(KeybindActions.is_valid(bad), bad)
		assert_eq(KeybindActions.combo_parts(bad), [], bad)
	assert_eq(KeybindActions.combo_parts(SPECIAL), [Q, SPACE])


func test_order_does_not_matter_and_a_combo_with_a_modifier_is_that_chord() -> void:
	assert_true(KeybindActions.same_key(SPECIAL, "combo:%s&%s" % [SPACE, Q]))
	assert_true(KeybindActions.same_key("combo:mod:-:%d&%s" % [KEY_CTRL, S], "key:C:%d" % KEY_S))
	assert_false(KeybindActions.same_key(SPECIAL, Q), "a combo is not its own part")
	assert_false(KeybindActions.same_key(SPECIAL, "combo:%s&%s&%s" % [Q, SPACE, S]))


func test_the_label_joins_the_parts() -> void:
	assert_eq(KeybindActions.label(SPECIAL), KeybindActions.label(Q) + " + " + KeybindActions.label(SPACE))
	assert_true(KeybindActions.is_pad_token("combo:joy:-:9&joy:-:0"))
	assert_false(KeybindActions.is_pad_token(SPECIAL))


func test_validate_reports_one_combo_twice_in_any_order_and_a_combo_that_is_a_chord() -> void:
	var twice := KeybindActions.validate(_with([
		{"name": "a", "defaults": [SPECIAL]}, {"name": "b", "defaults": ["combo:%s&%s" % [SPACE, Q]]}]))
	assert_eq(twice.size(), 1, str(twice))
	var chord := KeybindActions.validate(_with([
		{"name": "a", "defaults": ["combo:mod:-:%d&%s" % [KEY_CTRL, S]]}, {"name": "b", "defaults": ["key:C:%d" % KEY_S]}]))
	assert_eq(chord.size(), 1, str(chord))
	assert_eq(KeybindActions.validate(_with([{"name": "special", "defaults": [SPECIAL]}])), [] as Array[String])


func test_a_combo_lives_beside_the_inputmap_and_reads_back() -> void:
	_install([{"name": "special", "defaults": [SPECIAL, "key:-:%d" % KEY_F]}])
	assert_eq(KeybindActions.combos_of("special"), [SPECIAL])
	assert_eq(KeybindActions.tokens_in_map("special"), ["key:-:%d" % KEY_F, SPECIAL] as Array[String])
	assert_eq(InputMap.action_get_events("special").size(), 1, "only F is an InputMap event")
	assert_eq(KeybindStore.from_input_map()["special"], ["key:-:%d" % KEY_F, SPECIAL])


func test_held_combo_fires_alone_and_its_single_key_stays_quiet() -> void:
	_install([{"name": "special", "defaults": [SPECIAL]}])
	_key(KEY_Q)
	assert_false(KeybindActions.is_active("special"), "one of two")
	var space := _key(KEY_SPACE)
	assert_true(Input.is_action_pressed("jump"), "Godot itself still sees Space")
	assert_true(KeybindActions.is_active("special"))
	assert_false(KeybindActions.is_active("jump"), "the single key inside the combo stays quiet")
	assert_true(KeybindActions.pressed_only(space, &"special"))
	assert_false(KeybindActions.pressed_only(space, &"jump"))
	_key(KEY_Q, false)
	assert_false(KeybindActions.is_active("special"))
	assert_true(KeybindActions.is_active("jump"), "Space alone again")


func test_the_single_key_alone_fires_its_own_action_not_the_combo() -> void:
	_install([{"name": "special", "defaults": [SPECIAL]}])
	var space := _key(KEY_SPACE)
	assert_true(KeybindActions.is_active("jump"))
	assert_false(KeybindActions.is_active("special"))
	assert_true(KeybindActions.pressed_only(space, &"jump"))
	assert_false(KeybindActions.pressed_only(space, &"special"))


func test_a_bigger_combo_silences_the_smaller_combo_inside_it() -> void:
	_install([{"name": "special", "defaults": [SPECIAL]},
			{"name": "super", "defaults": ["combo:%s&%s&%s" % [Q, SPACE, S]]}])
	_key(KEY_Q)
	_key(KEY_SPACE)
	assert_true(KeybindActions.is_active("special"))
	_key(KEY_S)
	assert_true(KeybindActions.is_active("super"))
	assert_false(KeybindActions.is_active("special"), "a sub-combo stays quiet")
	assert_false(KeybindActions.is_active("jump"))


func test_a_pad_combo_fires_alone() -> void:
	_install([{"name": "guard", "defaults": ["combo:joy:-:%d&joy:-:%d" % [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_A]]},
			{"name": "block", "defaults": ["joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER]}])
	KeybindActions.held_probe = func(token: String) -> bool: return _held.has(token)
	_held["joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER] = true
	_button(JOY_BUTTON_LEFT_SHOULDER)
	assert_true(KeybindActions.is_active("block"))
	assert_false(KeybindActions.is_active("guard"))
	_held["joy:-:%d" % JOY_BUTTON_A] = true
	_button(JOY_BUTTON_A)
	assert_true(KeybindActions.is_active("guard"))
	assert_false(KeybindActions.is_active("block"))
	assert_false(KeybindActions.is_active("jump"))


func test_a_combo_of_another_context_leaves_the_key_alone() -> void:
	_install([{"name": "menu_combo", "context": "menu", "defaults": [SPECIAL]}])
	_key(KEY_Q)
	_key(KEY_SPACE)
	assert_true(KeybindActions.is_active("menu_combo"))
	assert_true(KeybindActions.is_active("jump"), "menu and gameplay keys do not clash")


func test_a_context_off_parks_its_combo_and_on_brings_it_back() -> void:
	_install([{"name": "special", "defaults": [SPECIAL]}])
	KeybindActions.set_context_enabled("gameplay", false)
	assert_eq(KeybindActions.combos_of("special"), [])
	assert_eq(KeybindActions.parked_tokens("special"), [SPECIAL])
	KeybindActions.set_context_enabled("gameplay", true)
	assert_eq(KeybindActions.combos_of("special"), [SPECIAL])


func test_a_toggle_combo_flips_once_per_press() -> void:
	_install([{"name": "dash", "defaults": [SPECIAL], "can_toggle": true, "toggle": true}])
	_key(KEY_Q)
	_key(KEY_SPACE)
	assert_true(KeybindActions.is_active("dash"))
	await wait_process_frames(1)
	_key(KEY_SPACE, false)
	assert_true(KeybindActions.is_active("dash"), "still on after the release")
	await wait_process_frames(1)
	_key(KEY_SPACE)
	assert_false(KeybindActions.is_active("dash"), "the next press turns it off")


func test_a_combo_saves_and_loads_and_an_old_save_loads_unchanged() -> void:
	_install([{"name": "special", "defaults": [Q]}])
	var mine := KeybindStore.reset_all()
	mine["special"] = [SPECIAL]
	assert_eq(KeybindStore.save(mine, {}, PATH), OK)
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["special"], [SPECIAL])
	assert_eq(KeybindStore.VERSION, 4)
	var old := KeybindStore.reset_all()
	old["jump"] = ["key:-:%d" % KEY_J]
	for version in [1, 2, 3]:
		assert_eq(KeybindStore.save(old, {}, PATH), OK)
		var cfg := ConfigFile.new()
		assert_eq(cfg.load(PATH), OK)
		cfg.set_value("meta", "version", version)
		# An old file as the old game wrote it; a kept checksum would read as damage.
		if cfg.has_section_key("meta", "checksum"):
			cfg.erase_section_key("meta", "checksum")
		assert_eq(cfg.save(PATH), OK)
		var got: Dictionary = KeybindStore.load(PATH, false)
		assert_eq(got["bindings"], old, "a version %d save loads unchanged" % version)


func test_the_controls_screen_captures_a_held_combo_and_the_release_ends_it() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.begin_capture("interact", 0)
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	assert_true(screen.capture_event(q), "a lone key binds at once")
	assert_eq(screen.bindings["interact"][0], Q)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	assert_false(screen.capture_event(e), "a key pressed after Q was let go is no combo")
	assert_eq(screen.bindings["interact"][0], Q)
	screen.begin_capture("interact", 0)
	assert_true(screen.capture_event(q))
	KeybindActions.held_probe = func(token: String) -> bool: return token == Q
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	assert_true(screen.capture_event(space), "a second key while Q is held grows a combo")
	assert_eq(screen.bindings["interact"][0], SPECIAL)
	assert_eq(screen.bindings["jump"][0], SPACE, "Space alone stays jump's")
	var up := q.duplicate() as InputEventKey
	up.pressed = false
	assert_true(screen.capture_event(up), "the release ends the combo")
	var s := InputEventKey.new()
	s.physical_keycode = KEY_S
	s.pressed = true
	assert_false(screen.capture_event(s), "nothing waits any more")
	assert_eq(screen.bindings["interact"][0], SPECIAL)
