extends GutTest
## The settings menu: KeybindSettings keeps the audio, video and accessibility
## choices, the save file keeps them between runs, and KeybindSettingsMenu
## shows them in tabs beside the Controls screen.

const PATH := "user://test_keybind_settings.cfg"
const Tab := KeybindSettingsMenu.Tab

var _fps_was := 0
var _scale_was := 1.0
var _db_was := 0.0
var _mute_was := false
var _locale_was := ""
var _added: Array[Translation] = []


func before_each() -> void:
	_locale_was = TranslationServer.get_locale()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindSettings.reset()
	_fps_was = Engine.max_fps
	_scale_was = get_tree().root.content_scale_factor
	_db_was = AudioServer.get_bus_volume_db(0)
	_mute_was = AudioServer.is_bus_mute(0)
	_clear()


func after_each() -> void:
	KeybindSettings.reset()
	KeybindDevices.reset()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	Engine.max_fps = _fps_was
	get_tree().root.content_scale_factor = _scale_was
	AudioServer.set_bus_volume_db(0, _db_was)
	AudioServer.set_bus_mute(0, _mute_was)
	for t in _added:
		TranslationServer.remove_translation(t)
	_added.clear()
	TranslationServer.set_locale(_locale_was)
	_clear()


## A language the game ships, for the language picker to find.
func _add_language(locale: String) -> void:
	var t := Translation.new()
	t.locale = locale
	t.add_message("Settings", "Settings (%s)" % locale)
	TranslationServer.add_translation(t)
	_added.append(t)


func _press(m: Control, ev: InputEvent) -> void:
	ev.pressed = true
	m.get_viewport().push_input(ev, true)
	var up: InputEvent = ev.duplicate()
	up.pressed = false
	m.get_viewport().push_input(up, true)
	await wait_process_frames(1)


func _pad(m: Control, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	await _press(m, ev)


func _key(m: Control, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	await _press(m, ev)


## Picks a size in the Resolution list that is not the one in use.
func _pick_other_size(m: KeybindSettingsMenu) -> Vector2i:
	var pick: OptionButton = m.find_child("Resolution", true, false)
	for i in pick.item_count:
		var size: Vector2i = pick.get_item_metadata(i)
		if size != KeybindSettings.resolution():
			pick.select(i)
			pick.item_selected.emit(i)
			return size
	fail_test("the list has only one size")
	return Vector2i()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _open(setup := Callable()) -> KeybindSettingsMenu:
	var m := KeybindSettingsMenu.new()
	m.save_path = PATH
	if setup.is_valid():
		setup.call(m)
	add_child_autofree(m)
	m.size = KeybindSettingsMenu.SMALLEST
	await wait_process_frames(2)
	return m


func _master() -> String:
	return AudioServer.get_bus_name(0)


func test_a_choice_never_made_is_your_games_own() -> void:
	assert_eq(KeybindSettings.settings(), {})
	assert_eq(KeybindSettings.max_fps(), Engine.max_fps)
	assert_almost_eq(KeybindSettings.volume(_master()), clampf(db_to_linear(_db_was), 0.0, 1.0), 0.001)
	assert_eq(KeybindSettings.is_muted(_master()), _mute_was)
	assert_eq(KeybindSettings.scale(), get_tree().root.content_scale_factor)
	assert_eq(KeybindSettings.text_scale(), 1.0)
	assert_false(KeybindSettings.reduced_motion())


func test_values_stay_inside_their_range() -> void:
	KeybindSettings.set_volume(_master(), 3.0)
	assert_eq(KeybindSettings.volume(_master()), 1.0)
	KeybindSettings.set_volume(_master(), -1.0)
	assert_eq(KeybindSettings.volume(_master()), 0.0)
	KeybindSettings.set_scale(9.0)
	assert_eq(KeybindSettings.scale(), KeybindSettings.SCALE_MAX)
	KeybindSettings.set_scale(0.0)
	assert_eq(KeybindSettings.scale(), KeybindSettings.SCALE_MIN)
	KeybindSettings.set_max_fps(-5)
	assert_eq(KeybindSettings.max_fps(), 0)
	KeybindSettings.set_max_fps(99999)
	assert_eq(KeybindSettings.max_fps(), KeybindSettings.FPS_MAX)
	KeybindSettings.set_text_scale(0.1)
	assert_eq(KeybindSettings.text_scale(), KeybindSettings.TEXT_MIN)
	KeybindSettings.set_text_scale(5.0)
	assert_eq(KeybindSettings.text_scale(), KeybindSettings.TEXT_MAX)
	KeybindSettings.set_window_mode(7)
	assert_eq(KeybindSettings.window_mode(), KeybindSettings.WindowMode.EXCLUSIVE)


func test_an_unknown_bus_is_left_alone() -> void:
	KeybindSettings.set_volume("No such bus", 0.5)
	KeybindSettings.set_muted("No such bus", true)
	assert_eq(KeybindSettings.settings(), {})
	assert_eq(KeybindSettings.volume("No such bus"), 0.0)
	assert_false(KeybindSettings.is_muted("No such bus"))


func test_the_choices_go_through_the_save_file() -> void:
	KeybindSettings.set_volume(_master(), 0.5)
	KeybindSettings.set_muted(_master(), true)
	KeybindSettings.set_window_mode(KeybindSettings.WindowMode.FULLSCREEN)
	KeybindSettings.set_vsync(false)
	KeybindSettings.set_scale(1.5)
	KeybindSettings.set_max_fps(60)
	KeybindSettings.set_text_scale(1.25)
	KeybindSettings.set_reduced_motion(true)
	assert_eq(KeybindStore.write_settings(KeybindSettings.settings(), PATH), OK)
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindSettings.volume(_master()), 0.5)
	assert_true(KeybindSettings.is_muted(_master()))
	assert_eq(KeybindSettings.window_mode(), KeybindSettings.WindowMode.FULLSCREEN)
	assert_false(KeybindSettings.vsync())
	assert_eq(KeybindSettings.scale(), 1.5)
	assert_eq(KeybindSettings.max_fps(), 60)
	assert_eq(KeybindSettings.text_scale(), 1.25)
	assert_true(KeybindSettings.reduced_motion())


func test_a_bad_value_in_the_file_is_skipped_or_pulled_in() -> void:
	KeybindSettings.read_settings({
		"menu/video/scale": "big",
		"menu/video/max_fps": 5000,
		"menu/audio/No such bus/volume": 0.5,
		"menu/access/reduced_motion": 1,
		"menu/access/text_scale": 0.0,
		"axes/stick_x/invert": true,
	})
	assert_false(KeybindSettings.settings().has("menu/video/scale"))
	assert_eq(KeybindSettings.max_fps(), KeybindSettings.FPS_MAX)
	assert_false(KeybindSettings.settings().has("menu/audio/No such bus/volume"))
	assert_false(KeybindSettings.reduced_motion())
	assert_eq(KeybindSettings.text_scale(), KeybindSettings.TEXT_MIN)
	assert_eq(KeybindSettings.settings().size(), 2)


func test_apply_puts_the_choices_into_the_engine() -> void:
	KeybindSettings.set_volume(_master(), 0.5)
	KeybindSettings.set_muted(_master(), true)
	KeybindSettings.set_max_fps(60)
	KeybindSettings.set_scale(1.5)
	KeybindSettings.apply()
	assert_almost_eq(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.5, 0.001)
	assert_true(AudioServer.is_bus_mute(0))
	assert_eq(Engine.max_fps, 60)
	assert_eq(get_tree().root.content_scale_factor, 1.5)


func test_apply_leaves_a_choice_never_made_alone() -> void:
	AudioServer.set_bus_volume_db(0, -6.0)
	Engine.max_fps = 75
	KeybindSettings.set_reduced_motion(true)
	KeybindSettings.apply()
	assert_eq(AudioServer.get_bus_volume_db(0), -6.0)
	assert_eq(Engine.max_fps, 75)


func test_the_menu_has_four_tabs_with_controls_last() -> void:
	var m: KeybindSettingsMenu = await _open()
	assert_eq(m.shown_tabs(), [Tab.AUDIO, Tab.VIDEO, Tab.ACCESSIBILITY, Tab.CONTROLS] as Array[Tab])
	assert_true(m._tabs.tabs_visible)
	assert_true(m.controls() is KeybindControls)
	assert_eq(m.controls().save_path, PATH)
	assert_not_null(m.find_child("Volume " + _master(), true, false))
	assert_not_null(m.find_child("Window mode", true, false))
	assert_not_null(m.find_child("Text size", true, false))


func test_a_game_can_keep_only_the_controls_tab() -> void:
	var m: KeybindSettingsMenu = await _open(func(menu: KeybindSettingsMenu) -> void:
		menu.show_audio = false
		menu.show_video = false
		menu.show_accessibility = false)
	assert_eq(m.shown_tabs(), [Tab.CONTROLS] as Array[Tab])
	assert_false(m._tabs.tabs_visible, "one tab needs no tab bar")
	assert_eq(m._tabs.current_tab, Tab.CONTROLS)
	assert_true(m.controls().is_visible_in_tree())
	m.show_video = true
	assert_eq(m.shown_tabs(), [Tab.VIDEO, Tab.CONTROLS] as Array[Tab])
	assert_true(m._tabs.tabs_visible)


func test_a_change_in_the_menu_applies_and_saves() -> void:
	var m: KeybindSettingsMenu = await _open()
	watch_signals(m)
	var fps: OptionButton = m.find_child("Frame cap", true, false)
	var at := fps.get_item_index(60)
	fps.select(at)
	fps.item_selected.emit(at)
	assert_eq(Engine.max_fps, 60)
	assert_eq(KeybindStore.get_setting("menu/video/max_fps", 0, PATH), 60)
	assert_signal_emitted(m, "settings_changed")
	var volume: HSlider = m.find_child("Volume " + _master(), true, false)
	volume.value = 0.25
	assert_almost_eq(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.25, 0.001)
	assert_eq(KeybindStore.get_setting("menu/audio/%s/volume" % _master(), 1.0, PATH), 0.25)
	(m.find_child("Reduced motion", true, false) as CheckButton).button_pressed = true
	assert_true(KeybindSettings.reduced_motion())
	assert_eq(KeybindStore.get_setting("menu/access/reduced_motion", false, PATH), true)


func test_the_settings_survive_a_save_of_the_controls_tab() -> void:
	var m: KeybindSettingsMenu = await _open()
	(m.find_child("Scale", true, false) as HSlider).value = 1.25
	assert_eq(m.controls()._save(), OK)
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindSettings.scale(), 1.25)


func test_the_menu_reads_the_file_when_it_opens() -> void:
	KeybindStore.write_settings({"menu/access/text_scale": 1.5, "menu/video/vsync": false}, PATH)
	var m: KeybindSettingsMenu = await _open()
	assert_eq((m.find_child("Text size", true, false) as HSlider).value, 1.5)
	assert_false((m.find_child("Vsync", true, false) as CheckButton).button_pressed)


func test_the_text_size_reaches_every_tab_the_controls_too() -> void:
	var m: KeybindSettingsMenu = await _open()
	var base := m.controls().get_theme_default_font_size()
	(m.find_child("Text size", true, false) as HSlider).value = 2.0
	assert_eq(m.get_theme_default_font_size(), base * 2)
	assert_eq(m.controls().get_theme_default_font_size(), base * 2)
	(m.find_child("Text size", true, false) as HSlider).value = 1.0
	assert_eq(m.controls().get_theme_default_font_size(), base)


func test_both_close_buttons_close_the_menu() -> void:
	var m: KeybindSettingsMenu = await _open()
	watch_signals(m)
	(m._close as Button).pressed.emit()
	assert_signal_emit_count(m, "closed", 1)
	m.controls().closed.emit()
	assert_signal_emit_count(m, "closed", 2)


func test_the_keys_and_the_pad_can_reach_the_first_control() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	m.grab_first_focus()
	assert_eq(get_viewport().gui_get_focus_owner(), m.find_child("Window mode", true, false))


func test_the_resolution_goes_through_the_save_file_inside_its_range() -> void:
	var now := KeybindSettings.resolution()
	assert_gt(now.x, 0, "a size never chosen is the window's own")
	assert_false(KeybindSettings.settings().has("menu/video/resolution"))
	KeybindSettings.set_resolution(Vector2i(1600, 900))
	assert_eq(KeybindStore.write_settings(KeybindSettings.settings(), PATH), OK)
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindSettings.resolution(), Vector2i(1600, 900))
	KeybindSettings.set_resolution(Vector2i(10, 10))
	assert_eq(KeybindSettings.resolution(), KeybindSettings.RES_MIN)
	KeybindSettings.set_resolution(Vector2i(99999, 99999))
	assert_eq(KeybindSettings.resolution(), KeybindSettings.RES_MAX)
	KeybindSettings.reset()
	KeybindSettings.read_settings({"menu/video/resolution": "1920x1080"})
	assert_eq(KeybindSettings.settings(), {}, "a size that is not a size is skipped")


func test_high_contrast_and_the_language_go_through_the_save_file() -> void:
	assert_false(KeybindSettings.high_contrast())
	assert_eq(KeybindSettings.language(), TranslationServer.get_locale())
	KeybindSettings.set_high_contrast(true)
	KeybindSettings.set_language("de")
	KeybindSettings.set_language("")
	assert_eq(KeybindStore.write_settings(KeybindSettings.settings(), PATH), OK)
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_true(KeybindSettings.high_contrast())
	assert_eq(KeybindSettings.language(), "de", "an empty language is ignored")
	KeybindSettings.reset()
	KeybindSettings.read_settings({"menu/access/high_contrast": 1, "menu/access/language": 7})
	assert_eq(KeybindSettings.settings(), {}, "a wrong type is skipped")


func test_apply_sets_the_language_your_game_ships() -> void:
	_add_language("de")
	KeybindSettings.set_language("de")
	KeybindSettings.apply()
	assert_eq(TranslationServer.get_locale(), "de")


func test_the_size_list_holds_the_size_in_use_smallest_first() -> void:
	var sizes := KeybindSettings.resolutions()
	assert_has(sizes, KeybindSettings.resolution())
	for i in range(1, sizes.size()):
		assert_true(sizes[i - 1].x * sizes[i - 1].y <= sizes[i].x * sizes[i].y, "sorted by area")
		assert_ne(sizes[i - 1], sizes[i], "no size twice")


func test_a_new_resolution_waits_for_keep_before_it_saves() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	var was := KeybindSettings.resolution()
	var size := _pick_other_size(m)
	assert_eq(KeybindSettings.resolution(), size, "the new size is on screen")
	assert_false(FileAccess.file_exists(PATH), "nothing is saved yet")
	var box: Control = m.find_child("Keep resolution", true, false)
	assert_true(box.is_visible_in_tree())
	var keep: Button = box.find_child("Keep", true, false)
	assert_eq(get_viewport().gui_get_focus_owner(), keep, "Keep has the focus")
	keep.pressed.emit()
	assert_false(box.visible)
	assert_ne(KeybindSettings.resolution(), was)
	assert_eq(KeybindStore.get_setting("menu/video/resolution", Vector2i(), PATH), size)
	assert_eq(get_viewport().gui_get_focus_owner(), m.find_child("Resolution", true, false))


func test_the_old_resolution_comes_back_when_time_runs_out() -> void:
	var m: KeybindSettingsMenu = await _open(func(menu: KeybindSettingsMenu) -> void:
		menu.keep_seconds = 5)
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	var was := KeybindSettings.resolution()
	var pick: OptionButton = m.find_child("Resolution", true, false)
	var was_item := pick.selected
	_pick_other_size(m)
	var box: Control = m.find_child("Keep resolution", true, false)
	m._tick_keep(4.5)
	assert_true(box.visible, "half a second is left")
	assert_string_contains((box.find_child("Keep question", true, false) as Label).text, "1")
	m._tick_keep(1.0)
	assert_false(box.visible)
	assert_eq(KeybindSettings.resolution(), was)
	assert_eq(pick.selected, was_item)
	assert_false(KeybindSettings.settings().has("menu/video/resolution"))
	assert_false(FileAccess.file_exists(PATH))
	assert_eq(get_viewport().gui_get_focus_owner(), pick)


func test_revert_and_closing_the_menu_both_bring_the_old_size_back() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	var was := KeybindSettings.resolution()
	_pick_other_size(m)
	(m.find_child("Revert", true, false) as Button).pressed.emit()
	assert_eq(KeybindSettings.resolution(), was)
	_pick_other_size(m)
	(m._close as Button).pressed.emit()
	assert_eq(KeybindSettings.resolution(), was)
	assert_false((m.find_child("Keep resolution", true, false) as Control).visible)


func test_the_pad_alone_reaches_the_resolution_and_keeps_it() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	m.grab_first_focus()
	await _pad(m, JOY_BUTTON_DPAD_DOWN)
	var pick: OptionButton = m.find_child("Resolution", true, false)
	assert_eq(get_viewport().gui_get_focus_owner(), pick, "down from Window mode")
	var size := _pick_other_size(m)
	await _pad(m, JOY_BUTTON_A)
	assert_false((m.find_child("Keep resolution", true, false) as Control).visible)
	assert_eq(KeybindStore.get_setting("menu/video/resolution", Vector2i(), PATH), size)


func test_the_keyboard_alone_keeps_a_resolution() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.VIDEO)
	await wait_process_frames(1)
	var size := _pick_other_size(m)
	await _key(m, KEY_ENTER)
	assert_false((m.find_child("Keep resolution", true, false) as Control).visible)
	assert_eq(KeybindStore.get_setting("menu/video/resolution", Vector2i(), PATH), size)


func test_high_contrast_changes_the_look_and_saves() -> void:
	var m: KeybindSettingsMenu = await _open()
	var base := m.get_theme_default_font_size()
	var toggle: CheckButton = m.find_child("High contrast", true, false)
	toggle.button_pressed = true
	assert_true(KeybindSettings.high_contrast())
	assert_eq(KeybindStore.get_setting("menu/access/high_contrast", false, PATH), true)
	assert_eq(m.theme.get_color("font_color", "Label"), KeybindSettingsMenu.CONTRAST_INK)
	assert_true(m.theme.has_stylebox("focus", "Button"), "a focus ring you can see")
	assert_eq(m.controls().get_theme_color("font_color", "Label"), KeybindSettingsMenu.CONTRAST_INK, "the controls tab too")
	assert_eq(m.get_theme_default_font_size(), base, "the text size stays")
	toggle.button_pressed = false
	assert_false(m.theme.has_color("font_color", "Label"))
	assert_false(m.theme.has_stylebox("focus", "Button"))


func test_subtitle_choices_go_through_the_save_file_and_onto_a_label() -> void:
	assert_true(KeybindSettings.subtitles(), "on until the player turns them off")
	assert_eq(KeybindSettings.subtitle_scale(), 1.0)
	KeybindSettings.set_subtitle_scale(9.0)
	KeybindSettings.set_subtitle_background(0.25)
	assert_eq(KeybindStore.write_settings(KeybindSettings.settings(), PATH), OK)
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindSettings.subtitle_scale(), KeybindSettings.SUBTITLE_MAX, "pulled back into range")
	var l := Label.new()
	add_child_autofree(l)
	KeybindSettings.style_subtitle(l, 20)
	assert_true(l.visible)
	assert_eq(l.get_theme_font_size("font_size"), 60)
	assert_almost_eq((l.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a, 0.25, 0.001)
	KeybindSettings.set_subtitles(false)
	KeybindSettings.style_subtitle(l, 20)
	assert_false(l.visible)
	KeybindSettings.reset()
	KeybindSettings.read_settings({"menu/access/subtitles": 1, "menu/access/subtitle_scale": "big"})
	assert_eq(KeybindSettings.settings(), {}, "a wrong type is skipped")


func test_the_subtitle_rows_show_when_your_game_asks_and_change_the_sample() -> void:
	var m: KeybindSettingsMenu = await _open()
	var names := ["Subtitles", "Subtitle size", "Subtitle background", "Subtitle sample"]
	for n in names:
		assert_false((m.find_child(n, true, false) as Control).visible, n + " hidden until you ask")
	m.show_subtitles = true
	for n in names:
		assert_true((m.find_child(n, true, false) as Control).visible, n + " shown")
	var sample: Label = m.find_child("Subtitle sample", true, false)
	var before := sample.get_theme_font_size("font_size")
	(m.find_child("Subtitle size", true, false) as HSlider).value = 2.0
	assert_eq(sample.get_theme_font_size("font_size"), before * 2)
	assert_eq(KeybindStore.get_setting("menu/access/subtitle_scale", 1.0, PATH), 2.0)
	(m.find_child("Subtitles", true, false) as CheckButton).button_pressed = false
	assert_false(sample.visible, "the sample goes with them")
	assert_eq(KeybindStore.get_setting("menu/access/subtitles", true, PATH), false)
	m.show_high_contrast = false  # the rows are laid out again
	assert_false(sample.visible, "and stays away")


func test_the_language_picker_lists_your_games_languages_and_sets_one() -> void:
	_add_language("de")
	_add_language("fr")
	var m: KeybindSettingsMenu = await _open()
	var pick: OptionButton = m.find_child("Language", true, false)
	assert_true(pick.visible, "two languages show the picker")
	var locales: Array[String] = []
	for i in pick.item_count:
		locales.append(pick.get_item_metadata(i))
	assert_has(locales, "de")
	assert_has(locales, "fr")
	var at := locales.find("de")
	pick.select(at)
	pick.item_selected.emit(at)
	assert_eq(TranslationServer.get_locale(), "de")
	assert_eq(KeybindStore.get_setting("menu/access/language", "", PATH), "de")
	assert_eq(m._heading.text, "Settings (de)", "the menu reads in the new language")


func test_the_language_picker_hides_when_your_game_has_one_language() -> void:
	assert_lt(KeybindSettings.locales().size(), 2, "no languages loaded for this test")
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.ACCESSIBILITY)
	await wait_process_frames(1)
	assert_false((m.find_child("Language", true, false) as Control).visible)


func test_every_new_piece_can_be_hidden_and_shown_again() -> void:
	_add_language("de")
	_add_language("fr")
	var m: KeybindSettingsMenu = await _open(func(menu: KeybindSettingsMenu) -> void:
		menu.show_resolution = false
		menu.show_high_contrast = false
		menu.show_language = false)
	for name in ["Resolution", "High contrast", "Language"]:
		assert_false((m.find_child(name, true, false) as Control).visible, name + " hidden")
	m.show_resolution = true
	m.show_high_contrast = true
	m.show_language = true
	for name in ["Resolution", "High contrast", "Language"]:
		assert_true((m.find_child(name, true, false) as Control).visible, name + " shown")


const Prompt := KeybindSettings.PromptStyle
const Family := KeybindActions.PadStyle


func test_the_prompt_style_follows_the_pad_or_holds_one_family() -> void:
	KeybindDevices.use(KeybindDevices.Kind.PAD, Family.PLAYSTATION, 0)
	assert_eq(KeybindSettings.prompt_style(), Prompt.AUTO, "Auto until the player picks")
	assert_eq(KeybindDevices.shown_family(), Family.PLAYSTATION, "Auto shows the pad in hand")
	var prompt := KeybindPrompt.new()
	prompt.token = "joy:-:%d" % JOY_BUTTON_A
	add_child_autofree(prompt)
	for pair in [[Prompt.SWITCH, Family.SWITCH], [Prompt.XBOX, Family.XBOX],
			[Prompt.GENERIC, Family.GENERIC], [Prompt.PLAYSTATION, Family.PLAYSTATION]]:
		KeybindSettings.set_prompt_style(pair[0])
		assert_eq(KeybindDevices.shown_family(), pair[1], "style %d" % pair[0])
		assert_eq(KeybindActions.pad_style, pair[1], "the names of pad buttons follow")
		assert_eq(prompt.glyph(), KeybindPrompt.glyph_for(prompt.token, pair[1]), "and the prompts")
	KeybindSettings.set_prompt_style(Prompt.SWITCH)
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_A), "B", "a Switch pad's bottom button reads B")
	KeybindDevices.use(KeybindDevices.Kind.PAD, Family.XBOX, 0)
	assert_eq(KeybindDevices.shown_family(), Family.SWITCH, "a picked style holds on any pad")
	KeybindSettings.set_prompt_style(Prompt.AUTO)
	assert_eq(KeybindDevices.shown_family(), Family.XBOX, "Auto again: the pad in hand")
	KeybindDevices.use(KeybindDevices.Kind.PAD, Family.STEAM_DECK, 0)
	assert_eq(KeybindDevices.shown_family(), Family.STEAM_DECK, "Auto keeps the Steam Deck's own")


func test_the_prompt_style_is_saved_and_a_bad_value_is_skipped() -> void:
	var m: KeybindSettingsMenu = await _open()
	var picker := m.find_child("Button prompts", true, false) as OptionButton
	assert_not_null(picker, "the Accessibility tab has a Button prompts row")
	assert_eq(picker.item_count, Prompt.size())
	var words: Array[String] = []
	for i in picker.item_count:
		words.append(picker.get_item_text(i))
	assert_eq(words, ["Auto", "Xbox", "PlayStation", "Switch", "Generic"] as Array[String])
	assert_eq(picker.get_selected_id(), Prompt.AUTO)
	var at := picker.get_item_index(Prompt.PLAYSTATION)
	picker.select(at)
	picker.item_selected.emit(at)
	assert_eq(KeybindSettings.prompt_style(), Prompt.PLAYSTATION)
	assert_eq(KeybindStore.get_setting(KeybindSettings.KEY + "controls/prompts", -1, PATH), Prompt.PLAYSTATION,
			"saved in the file with the keys")
	KeybindSettings.reset()
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindSettings.prompt_style(), Prompt.PLAYSTATION, "and read back")
	KeybindSettings.read_settings({KeybindSettings.KEY + "controls/prompts": "Switch"})
	assert_eq(KeybindSettings.prompt_style(), Prompt.PLAYSTATION, "a value of the wrong kind is skipped")
	KeybindSettings.read_settings({KeybindSettings.KEY + "controls/prompts": 99})
	assert_eq(KeybindSettings.prompt_style(), Prompt.AUTO, "one out of range is Auto")


func test_the_swap_puts_confirm_on_the_right_button_and_back_on_the_bottom() -> void:
	assert_false(KeybindSettings.swap_confirm(), "off until the player turns it on")
	assert_eq(KeybindSettings.confirm_button(), JOY_BUTTON_A, "the bottom button confirms")
	assert_eq(KeybindSettings.back_button(), JOY_BUTTON_B, "the right button goes back")
	KeybindSettings.set_swap_confirm(true)
	assert_eq(KeybindSettings.confirm_button(), JOY_BUTTON_B, "swapped: the right button confirms, as on a Switch")
	assert_eq(KeybindSettings.back_button(), JOY_BUTTON_A, "swapped: the bottom button goes back")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	assert_true(KeybindSettings.is_pad_back(b), "is_pad_back follows the swap")
	b.pressed = false
	assert_false(KeybindSettings.is_pad_back(b), "a release is not a press")
	assert_false(KeybindSettings.is_pad_back(InputEventKey.new()), "a key is not the pad's back")


func test_the_swap_is_saved_and_a_bad_value_is_skipped() -> void:
	var m: KeybindSettingsMenu = await _open()
	var row := m.find_child("Swap confirm and back", true, false) as CheckButton
	assert_not_null(row, "the Accessibility tab has a Swap confirm and back row")
	assert_false(row.button_pressed)
	row.button_pressed = true
	assert_true(KeybindSettings.swap_confirm())
	assert_eq(KeybindStore.get_setting(KeybindSettings.KEY + "controls/swap_confirm", null, PATH), true,
			"saved in the file with the keys")
	KeybindSettings.reset()
	assert_false(KeybindSettings.swap_confirm(), "reset turns it off")
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_true(KeybindSettings.swap_confirm(), "and read back")
	KeybindSettings.read_settings({KeybindSettings.KEY + "controls/swap_confirm": "yes"})
	assert_true(KeybindSettings.swap_confirm(), "a value of the wrong kind is skipped")


func test_with_the_swap_the_menus_right_button_presses_the_focused_button() -> void:
	var m: KeybindSettingsMenu = await _open()
	m.open_tab(Tab.ACCESSIBILITY)
	await wait_process_frames(1)
	var row := m.find_child("Reduced motion", true, false) as CheckButton
	row.grab_focus()
	KeybindSettings.set_swap_confirm(true)
	for button in [JOY_BUTTON_A, JOY_BUTTON_B]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = true
		m.get_viewport().push_input(ev, true)
		await wait_process_frames(1)
		assert_eq(row.button_pressed, button == JOY_BUTTON_B, "button %d" % button)


func test_high_contrast_can_be_read_on_every_look() -> void:
	KeybindSettings.set_high_contrast(true)
	for look: Variant in KeybindControls.STYLE_THEMES.values():
		var menu: KeybindSettingsMenu = KeybindSettingsMenu.new()
		menu.save_path = ""
		menu.theme = look
		add_child_autofree(menu)
		await wait_process_frames(1)
		for type in ["Button", "OptionButton", "LineEdit"]:
			var box := menu.get_theme_stylebox("normal", type) as StyleBoxFlat
			assert_not_null(box, "%s has a plain box" % type)
			if box != null:
				assert_lt(box.bg_color.get_luminance(), 0.1, "%s: white words on a dark box" % type)
		for part in ["panel", "tab_selected", "tab_unselected"]:
			var page := menu.get_theme_stylebox(part, "TabContainer") as StyleBoxFlat
			assert_true(page != null and page.bg_color.get_luminance() < 0.1, "%s is dark" % part)
	KeybindSettings.set_high_contrast(false)


func test_esc_closes_the_menu_on_every_tab() -> void:
	for tab in [KeybindSettingsMenu.Tab.AUDIO, KeybindSettingsMenu.Tab.CONTROLS]:
		var m := KeybindSettingsMenu.new()
		m.save_path = ""
		add_child_autofree(m)
		m.open_tab(tab)
		await wait_process_frames(2)
		watch_signals(m)
		watch_signals(m.controls())
		await _key(m, KEY_ESCAPE)
		assert_signal_emit_count(m, "closed", 1, "tab %d" % tab)
		assert_signal_not_emitted(m.controls(), "closed", "the menu closes, once")


func test_esc_on_the_controls_tab_answers_a_wait_first() -> void:
	var m := KeybindSettingsMenu.new()
	m.save_path = ""
	add_child_autofree(m)
	m.open_tab(KeybindSettingsMenu.Tab.CONTROLS)
	await wait_process_frames(2)
	watch_signals(m)
	m.controls().begin_capture("jump", 0)
	await _key(m, KEY_ESCAPE)
	await _key(m, KEY_ESCAPE)
	assert_false(m.controls().is_capturing(), "two Escs: the question, then the cancel")
	assert_signal_not_emitted(m, "closed")
	await _key(m, KEY_ESCAPE)
	assert_signal_emitted(m, "closed", "the third closes")


## WCAG contrast of two colours.
static func _ratio(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance() + 0.05
	var lb := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(la, lb) / minf(la, lb)


func test_ui_size_is_the_players_choice_and_one_until_they_make_it() -> void:
	assert_eq(KeybindSettings.chosen_scale(), 1.0, "nothing chosen: 1, whatever the window draws at")
	KeybindSettings.set_scale(1.5)
	assert_eq(KeybindSettings.chosen_scale(), 1.5)
	var m := await _open()
	var row := m.find_child("Scale", true, false) as HSlider
	assert_not_null(row)
	var names: Array = []
	for label: Label in m.find_children("*", "Label", true, false):
		names.append(label.text)
	assert_has(names, "UI size", "the row says what it does")


func test_high_contrast_reads_at_7_to_1_with_no_pure_white() -> void:
	KeybindSettings.set_high_contrast(true)
	var t := KeybindSettingsMenu.access_theme(null, 16)
	var ink: Color = t.get_color("font_color", "Label")
	assert_ne(ink, Color.WHITE, "pure white on black blurs for a reader with astigmatism")
	for paper in [Color.BLACK, Color(0.09, 0.09, 0.09)]:
		assert_gte(_ratio(ink, paper), 7.0, "WCAG 1.4.6 on %s" % paper)
	assert_gte(_ratio(KeybindSettingsMenu.CONTRAST_FOCUS, Color.BLACK), 3.0, "the focus ring, WCAG 1.4.11")
	KeybindSettings.set_high_contrast(false)


func test_the_access_theme_is_one_call_for_any_screen() -> void:
	KeybindSettings.set_high_contrast(true)
	var t := KeybindSettingsMenu.access_theme(null, 16)
	assert_eq(t.get_color("font_color", "Label"), KeybindSettingsMenu.CONTRAST_INK)
	assert_eq((t.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).bg_color, Color.BLACK)
	KeybindSettings.set_high_contrast(false)
	t = KeybindSettingsMenu.access_theme(null, 16)
	assert_false(t.has_color("font_color", "Label"), "off, it adds nothing")


func test_the_controls_tab_shares_the_menus_close_button() -> void:
	var m := KeybindSettingsMenu.new()
	m.save_path = ""
	add_child_autofree(m)
	m.open_tab(KeybindSettingsMenu.Tab.CONTROLS)
	await wait_process_frames(2)
	var shown := 0
	for b: Button in m.find_children("Close", "Button", true, false):
		shown += int(b.is_visible_in_tree())
	assert_eq(shown, 1, "one Close, not two")
	var screen := m.controls()
	var before := screen.bindings.duplicate(true)
	screen.staged = true
	screen.remove_binding("jump", 0)
	screen.begin_capture("jump", 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = m._close.get_global_rect().get_center()
	screen._input(click)
	assert_true(screen.is_capturing(), "the click is for Close, not the new button of Jump")
	watch_signals(m)
	m._close.pressed.emit()
	assert_signal_emitted(m, "closed")
	assert_false(screen.is_capturing())
	assert_eq(screen.bindings, before, "Close drops what was not applied")
