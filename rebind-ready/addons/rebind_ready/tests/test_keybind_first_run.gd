extends GutTest
## The first-run setup screen: shown once, a preset, the button prompts and the
## text size applied and saved on Done, nothing but the shown mark on Skip, and
## "Map my buttons" opened next when asked.

const PATH := "user://test_keybind_first_run.cfg"
const ROWS := [
	{"name": "move_left", "defaults": ["axis-:-:0", "key:-:65"]},
	{"name": "turn_left", "defaults": ["axis-:-:2"]},
	{"name": "jump", "defaults": ["joy:-:0", "key:-:32"]},
]


func before_each() -> void:
	KeybindSettings.reset()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	KeybindActions.configure(ROWS)
	KeybindActions.install()
	_clear()


func after_each() -> void:
	KeybindSettings.reset()
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _screen(path := PATH) -> KeybindFirstRun:
	var s := KeybindFirstRun.new()
	s.save_path = path
	s.close_on_finish = false
	add_child_autofree(s)
	s.start(KeybindStore.reset_all())
	return s


func _live(action: String) -> Array:
	return InputMap.action_get_events(action).map(func(e: InputEvent) -> String: return KeybindActions.encode(e))


func test_shown_once_then_only_when_opened() -> void:
	assert_false(KeybindFirstRun.seen(PATH), "a new save file has not seen it")
	var first := KeybindFirstRun.show_once(self, {}, PATH)
	assert_not_null(first, "the first start shows it")
	assert_true(first.visible)
	first.close_on_finish = false
	first.skip()
	assert_true(KeybindFirstRun.seen(PATH), "Skip marks it shown")
	assert_null(KeybindFirstRun.show_once(self, {}, PATH), "the second start does not")
	var again := KeybindFirstRun.open(self, {}, PATH)
	assert_not_null(again, "your menu can open it again")
	assert_true(again.visible)
	first.free()
	again.free()


func test_done_applies_and_saves_every_choice() -> void:
	var s := _screen()
	watch_signals(s)
	s.pick_preset(KeybindActions.PRESET_SOUTHPAW)
	s.pick_prompt_style(KeybindSettings.PromptStyle.SWITCH)
	s.pick_text_scale(1.5)
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.AUTO, "nothing applied before Done")
	assert_eq(s.done(), OK)
	assert_signal_emitted_with_parameters(s, "finished", [false])
	assert_eq(_live("move_left"), ["axis-:-:2", "key:-:65"], "the preset is live")
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.SWITCH)
	assert_eq(KeybindActions.pad_style, KeybindActions.PadStyle.SWITCH, "the prompts follow at once")
	assert_eq(KeybindSettings.text_scale(), 1.5)
	var file := KeybindStore.load(PATH, false)
	assert_eq(file["bindings"]["move_left"], ["axis-:-:2", "key:-:65"], "the keys are saved")
	assert_true(bool(file["settings"][KeybindFirstRun.DONE_KEY]), "and the shown mark")
	KeybindSettings.reset()
	KeybindSettings.read_settings(file["settings"])
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.SWITCH, "the prompts are saved")
	assert_eq(KeybindSettings.text_scale(), 1.5, "the text size is saved")
	assert_false(s.visible, "the screen goes away")


func test_skip_changes_nothing_but_the_mark() -> void:
	var s := _screen()
	watch_signals(s)
	s.pick_preset(KeybindActions.PRESET_SOUTHPAW)
	s.pick_prompt_style(KeybindSettings.PromptStyle.PLAYSTATION)
	s.pick_text_scale(2.0)
	s.set_map_buttons(true)
	assert_eq(s.skip(), OK)
	assert_signal_emitted_with_parameters(s, "finished", [false])
	assert_eq(_live("move_left"), ["axis-:-:0", "key:-:65"], "the keys stay")
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.AUTO)
	assert_eq(KeybindSettings.text_scale(), 1.0)
	assert_null(s.wizard, "no mapping opens")
	var file := KeybindStore.load(PATH, false)
	assert_false(file["bindings"].has("move_left") and file["bindings"]["move_left"] != ROWS[0]["defaults"])
	assert_eq(file["settings"].keys(), [KeybindFirstRun.DONE_KEY], "only the mark is written")


func test_keep_my_keys_is_the_first_choice() -> void:
	var s := _screen()
	var keys := KeybindStore.reset_all()
	keys["jump"] = ["joy:-:3"]
	s.start(keys)
	assert_eq(s.preset_name, "")
	var picker := s.find_child("Controls preset", true, false) as OptionButton
	assert_eq(picker.item_count, KeybindActions.preset_names().size() + 1)
	assert_eq(picker.get_item_text(0), KeybindFirstRun.KEEP_KEYS)
	assert_eq(picker.selected, 0)
	s.pick_preset("No such preset")
	assert_eq(s.preset_name, "", "an unknown name keeps the keys")
	s.done()
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], ["joy:-:3"], "the keys in use are saved as they were")


func test_choices_are_held_in_range() -> void:
	var s := _screen()
	s.pick_prompt_style(99)
	assert_eq(s.prompt_style, KeybindSettings.PromptStyle.AUTO)
	s.pick_text_scale(5.0)
	assert_eq(s.text_scale, KeybindSettings.TEXT_MAX)
	s.pick_text_scale(0.1)
	assert_eq(s.text_scale, KeybindSettings.TEXT_MIN)
	s.pick_text_scale(2.0)
	assert_eq(s.theme.default_font_size, roundi(ThemeDB.fallback_font_size * 2.0), "the screen shows the size at once")
	var sizes := s.find_child("Text size", true, false) as OptionButton
	assert_eq(sizes.get_item_text(sizes.selected), "200%")
	assert_eq(sizes.get_item_text(0), "75%", "from 75%")
	assert_eq(sizes.get_item_text(sizes.item_count - 1), "200%", "to 200%")


func test_the_pickers_drive_the_choices() -> void:
	var s := _screen()
	var presets := s.find_child("Controls preset", true, false) as OptionButton
	presets.select(presets.item_count - 1)
	presets.item_selected.emit(presets.item_count - 1)
	assert_eq(s.preset_name, KeybindActions.preset_names()[-1])
	var styles := s.find_child("Button prompts", true, false) as OptionButton
	assert_eq(range(styles.item_count).map(func(n: int) -> String: return styles.get_item_text(n)),
			["Auto", "Xbox", "PlayStation", "Switch", "Generic"])
	var i := styles.get_item_index(KeybindSettings.PromptStyle.GENERIC)
	styles.item_selected.emit(i)
	assert_eq(s.prompt_style, KeybindSettings.PromptStyle.GENERIC)
	var map := s.find_child("Map my buttons", true, false) as CheckBox
	map.button_pressed = true
	assert_true(s.map_buttons)
	assert_eq(map.text, KeybindWizard.TITLE)


func test_map_my_buttons_opens_next() -> void:
	var s := _screen()
	watch_signals(s)
	s.pick_preset(KeybindActions.PRESET_SOUTHPAW)
	s.set_map_buttons(true)
	s.done()
	assert_signal_emitted_with_parameters(s, "finished", [true])
	assert_not_null(s.wizard, "the guided mapping opens")
	assert_eq(s.wizard.get_parent(), self, "beside the screen")
	assert_eq(s.wizard.save_path, PATH)
	assert_eq(s.wizard.bindings["move_left"], ["axis-:-:2", "key:-:65"], "it starts from the preset")
	autofree(s.wizard)


func test_your_own_code_can_open_the_mapping() -> void:
	var s := _screen()
	s.open_wizard = false
	watch_signals(s)
	s.set_map_buttons(true)
	s.done()
	assert_signal_emitted_with_parameters(s, "finished", [true])
	assert_null(s.wizard)


func test_pad_back_skips() -> void:
	var s := _screen()
	watch_signals(s)
	var b := InputEventJoypadButton.new()
	b.button_index = KeybindSettings.back_button()
	b.pressed = true
	s._input(b)
	assert_signal_emitted_with_parameters(s, "finished", [false])
	assert_true(KeybindFirstRun.seen(PATH))


func test_no_save_path_saves_nothing() -> void:
	var s := _screen("")
	s.pick_prompt_style(KeybindSettings.PromptStyle.XBOX)
	assert_eq(s.done(), OK)
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.XBOX, "applied")
	assert_false(FileAccess.file_exists(PATH), "nothing written")


func test_it_closes_itself_by_default() -> void:
	var s := KeybindFirstRun.new()
	s.save_path = ""
	add_child(s)
	s.start({})
	s.skip()
	assert_true(s.is_queued_for_deletion())
	await wait_process_frames(1)
	assert_false(is_instance_valid(s))


func test_the_screen_keeps_the_theme_the_game_gave_it() -> void:
	var look: Theme = KeybindControls.STYLE_THEMES[KeybindControls.Style.PAPER]
	var screen := KeybindFirstRun.new()
	screen.save_path = ""
	screen.theme = look
	add_child_autofree(screen)
	for i in 2:  # opened again, too
		screen.start(KeybindStore.reset_all())
		screen.pick_text_scale(1.5)
		assert_eq(screen.get_theme_stylebox("panel", "PanelContainer"), look.get_stylebox("panel", "PanelContainer"))
		assert_eq(screen.theme.default_font_size, roundi(ThemeDB.fallback_font_size * 1.5))
	KeybindSettings.reset()
