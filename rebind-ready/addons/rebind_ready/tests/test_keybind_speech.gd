extends GutTest
## KeybindSpeech: the Controls screen and the settings menu speak to a screen
## reader. Headless Godot has no screen reader, so each test turns the setting
## on, picks the route by hand and reads what was said.

const PATH := "user://test_keybind_speech.cfg"
const Tab := KeybindSettingsMenu.Tab

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindSettings.reset()
	KeybindSettings.set_screen_reader(true)
	_clear()
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	add_child_autofree(_screen)
	_screen.speech.route = "accesskit"


func after_each() -> void:
	await wait_process_frames(1)
	KeybindControls.Saver.stop_trying(PATH)
	KeybindSettings.reset()
	_clear()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _said(s: KeybindSpeech) -> Array[String]:
	var out: Array[String] = []
	for d in s.said:
		out.append(String(d["text"]).strip_edges())
	return out


func _last(s: KeybindSpeech) -> Dictionary:
	return s.said.back() if not s.said.is_empty() else {}


func _screen_with(rule: KeybindStore.ConflictRule) -> KeybindControls:
	_screen.conflict_rule = rule
	return _screen


# --- the setting -------------------------------------------------------------

func test_the_setting_follows_the_screen_reader_until_you_pick() -> void:
	KeybindSettings.reset()
	assert_eq(KeybindSettings.screen_reader(), KeybindSpeech.reader_state() == 1,
			"on by default only when the system says a screen reader runs")
	KeybindSettings.set_screen_reader(true)
	assert_true(KeybindSettings.screen_reader())
	KeybindSettings.reset()
	KeybindSettings.read_settings({"menu/access/screen_reader": true})
	assert_true(KeybindSettings.screen_reader(), "read back from the file")
	KeybindSettings.read_settings({"menu/access/screen_reader": "yes"})
	assert_true(KeybindSettings.screen_reader(), "a wrong type is ignored")


func test_headless_has_no_screen_reader_and_says_so() -> void:
	assert_eq(KeybindSpeech.reader_state(), -1, "headless cannot tell")


func test_the_route_prefers_accesskit_then_tts_then_none() -> void:
	var s := KeybindSpeech.new()
	add_child_autofree(s)
	var route := s.route_now()
	assert_true(route in ["accesskit", "tts", "none"], route)
	if "accessibility_live" in s:
		assert_ne(route, "none", "4.5 and later always have AccessKit nodes")


func test_nothing_is_said_when_the_setting_is_off() -> void:
	KeybindSettings.set_screen_reader(false)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_screen.speech.said, [])


func test_the_tts_route_records_what_it_would_speak() -> void:
	_screen.speech.route = "tts"
	_screen.begin_capture("jump", 0)
	assert_eq(_last(_screen.speech)["route"], "tts")
	assert_true(_last(_screen.speech)["assertive"], "capture interrupts")


# --- capture -----------------------------------------------------------------

func test_capture_start_is_said_at_once() -> void:
	_screen.begin_capture("jump", 0)
	var last := _last(_screen.speech)
	assert_string_contains(String(last["text"]), "Press the new key or button for Jump, or Esc to cancel.")
	assert_true(last["assertive"])
	assert_eq(_screen.speech.text.strip_edges(), String(last["text"]).strip_edges(), "the live label holds it")
	if "accessibility_live" in _screen.speech:
		assert_eq(_screen.speech.get("accessibility_live"), 2, "assertive")


func test_the_countdown_speaks_only_near_the_end() -> void:
	_screen.begin_capture("jump", 0)
	var timer := _screen.get_node("Countdown") as Timer
	var before := _screen.speech.said.size()
	var ticks := 0
	while _screen.is_capturing() and _screen._seconds_left > 3 and ticks < 30:
		timer.timeout.emit()
		ticks += 1
	assert_eq(_screen.speech.said.size(), before + 1, "said once, at three seconds")
	assert_string_contains(String(_last(_screen.speech)["text"]), "Waiting 3 more seconds.")
	while _screen.is_capturing() and ticks < 30:
		timer.timeout.emit()
		ticks += 1
	assert_eq(_said(_screen.speech).back(), "Nothing pressed. Jump hasn't changed.")
	assert_true(_last(_screen.speech)["assertive"])


func test_esc_says_its_question_then_cancelled() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_eq(_said(_screen.speech).back(), "Use Esc for Jump? Press Enter to use it, or Esc again to cancel.")
	_screen.capture_event(_key(KEY_ESCAPE))
	assert_eq(_said(_screen.speech).back(), "Cancelled. Jump hasn't changed.")


func test_a_plain_rebind_says_the_new_key() -> void:
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_J))
	assert_eq(_said(_screen.speech).back(), "Jump is now J.")
	assert_eq(_screen.status_text, "Jump is now J.")


# --- conflicts ---------------------------------------------------------------

func test_a_moved_key_is_said() -> void:
	_screen_with(KeybindStore.ConflictRule.MOVE).begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_said(_screen.speech).back(), "E moved from Interact to Jump.")
	assert_true(_last(_screen.speech)["assertive"], "a conflict interrupts")


func test_a_refused_key_is_said() -> void:
	_screen_with(KeybindStore.ConflictRule.REFUSE).begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_said(_screen.speech).back(), "E is already used for Interact.")
	assert_true(_last(_screen.speech)["assertive"])


func test_a_reserved_key_is_said() -> void:
	KeybindActions.reserved = ["key:-:%d" % KEY_F12]
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_F12))
	assert_eq(_said(_screen.speech).back(), "You can't use F12 here.")


func test_a_swap_and_a_shared_key_are_said() -> void:
	_screen_with(KeybindStore.ConflictRule.SWAP).begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_string_contains(_said(_screen.speech).back(), "swapped")
	_screen.reset_all()
	_screen_with(KeybindStore.ConflictRule.ALLOW_BOTH).begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_said(_screen.speech).back(), "E now works for Jump and Interact.")


# --- remove and reset --------------------------------------------------------

func test_remove_and_resets_are_said() -> void:
	_screen.remove_binding("jump", 0)
	assert_eq(_said(_screen.speech).back(), "Jump no longer uses Space.")
	_screen.reset_action("jump")
	assert_eq(_said(_screen.speech).back(), "Jump is back to its default key.")
	_screen.reset_all()
	assert_eq(_said(_screen.speech).back(), "All your controls are back to their defaults.")


func test_the_reset_question_interrupts() -> void:
	_screen._ask_reset(true)
	assert_eq(_said(_screen.speech).back(), KeybindControls.ASK_RESET_TEXT)
	assert_true(_last(_screen.speech)["assertive"])
	_screen._ask_reset(false)


func test_a_store_notice_is_said_once() -> void:
	KeybindStore._notices[PATH] = KeybindStore.PANIC_NOTICE
	_screen._tell()
	assert_eq(_said(_screen.speech).back(), KeybindStore.PANIC_NOTICE)
	var n := _screen.speech.said.size()
	_screen._tell()
	assert_eq(_screen.speech.said.size(), n, "the same line is not said twice")


# --- names -------------------------------------------------------------------

func test_buttons_carry_names_for_the_screen_reader() -> void:
	if not "accessibility_name" in _screen:
		pass_test("this engine has no accessibility names")
		return
	var b := _screen.binding_buttons("jump")[0] as Button
	assert_eq(b.get("accessibility_name"), "Jump, bound to Space")
	assert_ne(String(b.get("accessibility_description")), "", "the tooltip is the description")
	var row := _screen.find_child("jump", true, false) as HBoxContainer
	var names: Array[String] = []
	for c in row.find_children("*", "Button", true, false):
		names.append(String(c.get("accessibility_name")))
	assert_has(names, "Add a key or button for Jump")
	assert_has(names, "Reset Jump")


func test_a_glyph_button_still_has_a_name() -> void:
	if not "accessibility_name" in _screen:
		pass_test("this engine has no accessibility names")
		return
	_screen.menu_style = KeybindControls.Style.KEYCAPS
	await wait_process_frames(1)
	var b := _screen.binding_buttons("jump")[0] as Button
	assert_eq(b.get("accessibility_name"), "Jump, bound to Space", "the name stays when the text is a picture")


# --- the settings menu -------------------------------------------------------

func _open() -> KeybindSettingsMenu:
	var m := KeybindSettingsMenu.new()
	m.save_path = PATH
	add_child_autofree(m)
	m.size = KeybindSettingsMenu.SMALLEST
	await wait_process_frames(2)
	m.speech.route = "accesskit"
	return m


func test_the_menu_has_a_screen_reader_toggle() -> void:
	KeybindSettings.set_screen_reader(false)
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.ACCESSIBILITY)
	await wait_process_frames(1)
	var t := m.find_child("Screen reader", true, false) as CheckButton
	assert_not_null(t)
	assert_false(t.button_pressed)
	t.button_pressed = true
	assert_true(KeybindSettings.screen_reader())


func test_the_keep_size_question_is_said_and_said_again_near_the_end() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.keep_seconds = 10
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	var pick: OptionButton = m.find_child("Resolution", true, false)
	for i in pick.item_count:
		if pick.get_item_metadata(i) != KeybindSettings.resolution():
			pick.select(i)
			pick.item_selected.emit(i)
			break
	assert_eq(m.speech.said.size(), 1)
	assert_string_contains(String(_last(m.speech)["text"]), "Keep this size?")
	assert_true(_last(m.speech)["assertive"])
	m._tick_keep(5.0)
	assert_eq(m.speech.said.size(), 1, "not every second")
	m._tick_keep(2.5)
	assert_eq(m.speech.said.size(), 2, "once more near the end")
	assert_string_contains(String(_last(m.speech)["text"]), "3 s")
	m._tick_keep(5.0)
