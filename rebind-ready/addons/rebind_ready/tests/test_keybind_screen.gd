extends GutTest
## KeybindControls: how the screen looks and how it keeps still.

const KEYCAPS := "res://addons/rebind_ready/keycaps_theme.tres"

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_screen = await _open(null)


func after_each() -> void:
	await wait_process_frames(1)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _open(look: Theme) -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = ""
	s.theme = look
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(3)
	return s


func _scroll(s: KeybindControls) -> ScrollContainer:
	return s.find_child("List", true, false)


func _press(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	_screen.capture_event(ev)


func _reset_of(action: String) -> Button:
	return _screen._row_line(action).get_child(-1) as Button


func test_the_list_keeps_its_place_after_a_change() -> void:
	var scroll := _scroll(_screen)
	var names := _screen.visible_actions()
	var action: String = names[names.size() - 4]
	for with_focus in [true, false]:
		var button := _screen.binding_buttons(action)[0] as Button
		button.grab_focus()
		await wait_process_frames(3)
		if not with_focus:
			button.release_focus()
		var place := scroll.scroll_vertical
		assert_gt(place, 60, "control: the list is scrolled down")
		_screen.begin_capture(action, 0)
		_press(KEY_J if with_focus else KEY_K)
		await wait_process_frames(3)
		assert_eq(scroll.scroll_vertical, place, "after a change")
		_screen.begin_capture(action, 0)
		_screen.cancel_capture()
		await wait_process_frames(3)
		assert_eq(scroll.scroll_vertical, place, "after a cancel")


func test_the_rows_do_not_move_when_a_notice_comes() -> void:
	var before := _scroll(_screen).size
	_screen._set_status("One line\nand a second one")
	await wait_process_frames(2)
	assert_eq(_scroll(_screen).size, before)
	# A wide screen keeps no line for the notice: it stands in the bottom bar, between
	# the buttons, and the list has that line's room.
	var wide := await _open(null)
	wide.size = Vector2(1100, 540)
	await wait_process_frames(4)
	var list := _scroll(wide).size
	_notice_stands_clear(wide, "an empty notice")
	var bar := wide._close.get_parent_control()
	assert_true(bar.is_visible_in_tree(), "control: the bottom bar shows")
	assert_lt(bar.get_global_rect().position.y - _scroll(wide).get_global_rect().end.y, wide._status.get_line_height() * 1.5,
			"the list reaches down to the bottom bar: no line is kept for the notice")
	wide._set_status("One line\nand a second one")
	await wait_process_frames(3)
	assert_eq(_scroll(wide).size, list, "a wide screen: the rows do not move either")
	_notice_stands_clear(wide, "two lines")
	# While a save has failed, every notice has a second sentence under it. The notice then
	# has its own line, as wide as the screen, and the rows hold still there as before.
	wide.save_failed = true
	wide._set_status("Jump is now J.")
	await wait_process_frames(4)
	var failed := wide._status.get_global_rect()
	assert_eq(wide._status.get_line_count(), 2, "control: the notice and the failed save under it")
	assert_lte(failed.end.y, wide._close.get_global_rect().position.y, "a failed save: the notice has its own line")
	var short_list := _scroll(wide).size
	assert_lt(short_list.y, list.y, "and the list gave it that line")
	wide._set_status("")
	await wait_process_frames(3)
	assert_eq(_scroll(wide).size, short_list, "a failed save: the rows do not move when a notice goes")
	wide.save_failed = false
	wide._set_status("")
	await wait_process_frames(4)
	assert_eq(_scroll(wide).size, list, "saved again: the list has its line back")
	_notice_stands_clear(wide, "saved again")
	wide.begin_capture("jump", 0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	wide.capture_event(key)
	wide._ask_reset(true)
	await wait_process_frames(3)
	assert_true(wide._undo.visible and wide._yes.visible, "control: every button of the bar shows")
	assert_eq(_scroll(wide).size, list, "the question moves no row")
	_notice_stands_clear(wide, "the question")
	wide._ask_reset(false)
	wide._set_status("Left Stick Up is used for Open the inventory and the crafting table, and that one can't be changed. ".repeat(2))
	await wait_process_frames(3)
	_notice_stands_clear(wide, "a long notice")
	wide._set_status("One line")
	wide.size = Vector2(1100, KeybindControls.SMALLEST.y)
	await wait_process_frames(4)
	_notice_stands_clear(wide, "a wide and short screen")
	# Made narrow again, the notice has its own line back, between the list and the buttons.
	wide._set_status("One line")
	wide.size = KeybindControls.SMALLEST
	await wait_process_frames(4)
	var back := wide._status.get_global_rect()
	assert_gt(back.size.y, 0.0, "narrow again: it shows")
	assert_gte(back.position.y, _scroll(wide).get_global_rect().end.y, "narrow again: below the list")
	assert_lte(back.end.y, wide._close.get_global_rect().position.y, "narrow again: above the bottom bar")
	assert_true(wide.get_global_rect().grow(0.5).encloses(back), "narrow again: inside the screen")


## The notice is in the bottom bar of `s`: beside Close, inside the screen and on no button.
func _notice_stands_clear(s: KeybindControls, what: String) -> void:
	var note := s._status.get_global_rect()
	var close := s._close.get_global_rect()
	assert_gt(note.size.y, 0.0, "%s: it shows" % what)
	assert_true(note.position.y < close.end.y and note.end.y > close.position.y, "%s: beside Close" % what)
	assert_true(s.get_global_rect().grow(0.5).encloses(note), "%s: inside the screen" % what)
	for b: Button in [s._reset_all, s._keep, s._yes, s._undo, s._close]:
		if b.is_visible_in_tree():
			assert_false(b.get_global_rect().intersects(note), "%s: not on %s" % [what, b.name])


func test_both_rows_of_a_move_are_marked_until_the_next_change() -> void:
	_screen.begin_capture("jump", 0)
	assert_eq(_screen._marked, ["jump"], "the row that waits")
	_press(KEY_E)
	assert_eq(_screen._marked, ["jump", "interact"])
	_screen.remove_binding("crouch", 0)
	assert_eq(_screen._marked, ["crouch"])
	_screen.reset_all()
	assert_eq(_screen._marked, [])


func test_reset_stands_only_where_something_changed() -> void:
	assert_eq(_reset_of("jump").modulate.a, 0.0)
	assert_eq(_reset_of("jump").focus_mode, Control.FOCUS_NONE, "a pad cannot get lost on it")
	_screen.remove_binding("jump", 0)
	assert_eq(_reset_of("jump").modulate.a, 1.0)
	assert_eq(_reset_of("jump").focus_mode, Control.FOCUS_ALL)
	assert_eq(_reset_of("attack").modulate.a, 0.0, "and not on the others")


func test_long_names_fit_the_smallest_screen() -> void:
	KeybindActions.configure([{"name": "long", "group": "Play",
			"label": "Open the inventory and the crafting table",
			"defaults": ["axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT, "key:CSA:%d" % KEY_PAGEDOWN, "key:-:%d" % KEY_KP_SUBTRACT]}])
	for look: Theme in [null, load(KEYCAPS)]:
		var s := await _open(look)
		var row: HBoxContainer = s._row_line("long")
		assert_eq(s.size.x, KeybindControls.SMALLEST.x, "it did not have to grow")
		for part in row.find_children("*", "Control", true, false):
			assert_true(row.get_global_rect().grow(0.5).encloses((part as Control).get_global_rect()), str(part))


func test_the_screen_follows_the_text_size_of_the_games_theme() -> void:
	var large := Theme.new()
	large.default_font_size = 32
	var s := await _open(large)
	s.size = KeybindControls.SMALLEST * 2.0  # room for its notice: see the next test
	await wait_process_frames(3)
	var small_key := _screen.binding_buttons("jump")[0] as Button
	var large_key := s.binding_buttons("jump")[0] as Button
	assert_almost_eq(large_key.size.y, small_key.size.y * 2.0, 1.0, "a key")
	assert_eq(s._heading.get_theme_font_size("font_size"), _screen._heading.get_theme_font_size("font_size") * 2)
	assert_gt(s._status.custom_minimum_size.y, _screen._status.custom_minimum_size.y * 1.8, "the notice")
	assert_almost_eq(s._close.size.y, _screen._close.size.y * 2.0, 1.0, "Close")
	s._set_status("Jump is now J.")
	await wait_process_frames(3)
	assert_gt(s._status.size.y, 0.0, "control: the notice shows")
	assert_lte(s._status.get_global_rect().end.y, s._close.get_global_rect().position.y,
			"text this large leaves no room in the bottom bar: the notice has its own line")
	s.theme = null
	await wait_process_frames(4)
	assert_almost_eq((s.binding_buttons("jump")[0] as Button).size.y, small_key.size.y, 1.0, "and back, while it is open")
	_notice_stands_clear(s, "small text again, on the same wide screen")


func test_a_short_screen_gives_an_empty_notice_s_room_to_the_list() -> void:
	assert_gt(_screen._status.custom_minimum_size.y, 0.0, "with room, two lines wait for a notice")
	var big := Theme.new()
	big.default_font_size = 24  # at the smallest size, the list has under three rows' room
	var s := await _open(big)
	assert_eq(s._status.custom_minimum_size.y, 0.0, "a short screen keeps no room for an empty notice")
	var list := _scroll(s).size.y
	assert_gte(list, 3.0 * s._em(), "the list has that room")
	assert_false(s._status.get_parent().visible, "the empty notice line steps aside")
	s._set_status("Jump is now J.")
	await wait_process_frames(3)
	assert_true(s._status.is_visible_in_tree(), "a notice brings its line back")
	assert_gt(s._status.size.y, 0.0, "a notice still shows")
	assert_lt(_scroll(s).size.y, list, "and the list makes room for it")
	s._set_status("")
	await wait_process_frames(3)
	assert_almost_eq(_scroll(s).size.y, list, 1.0, "an empty notice gives the room back")
	assert_true(s.get_global_rect().encloses(s._status.get_global_rect()), "inside the screen")
	s.size = KeybindControls.SMALLEST * 2.0
	await wait_process_frames(4)
	s._set_status("")
	await wait_process_frames(3)
	assert_gt(s._status.custom_minimum_size.y, 0.0, "a taller screen keeps the room again")


func test_the_profile_line_wraps_on_the_smallest_screen() -> void:
	const PATH := "user://rebind_ready_wrap_test.cfg"
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(3)
	assert_true(s._profile_bar.visible, "the profile line shows")
	assert_eq(s.size.x, KeybindControls.SMALLEST.x, "it did not have to grow")
	for b: Control in [s._profiles, s._profile_name, s._rename, s._copy, s._delete]:
		assert_true(s.get_global_rect().encloses(b.get_global_rect()), "%s on the screen" % b.name)
	s.free()
	for p in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_it_works_with_the_plain_theme_of_godot() -> void:
	var key := _screen.binding_buttons("jump")[0] as Button
	assert_eq(key.theme_type_variation, KeybindControls.KEY_TYPE)
	assert_eq(key.get_theme_stylebox("normal"), _screen._close.get_theme_stylebox("normal"), "a key is drawn as a Button")
	assert_false(_screen.has_theme_stylebox("mark", KeybindControls.ROW_TYPE))
	_screen.remove_binding("jump", 0)
	await wait_process_frames(2)
	assert_eq(_screen._marked, ["jump"], "and the mark is drawn without a StyleBox of the Theme")


func test_the_numpad_is_not_named_by_the_keyboard_layout() -> void:
	assert_ne(KeybindActions.label("key:-:%d" % KEY_KP_SUBTRACT), KeybindActions.label("key:-:%d" % KEY_MINUS))
	assert_false(KeybindActions._layout_names(KEY_KP_SUBTRACT), "a layout would call it Minus")
	assert_false(KeybindActions._layout_names(KEY_F5))
	assert_true(KeybindActions._layout_names(KEY_W), "control: W is Z on a French keyboard")
