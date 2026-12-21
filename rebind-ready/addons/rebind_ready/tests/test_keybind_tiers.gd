extends GutTest
## The Controls view: Basic, Moderate or Advanced. Every setting carries one
## tier; Basic is the first-run view; the screen and the Settings menu show the
## settings of the picked tier and the ones under it; the choice is saved.

const PATH := "user://test_keybind_tiers.cfg"
const BASIC := KeybindTiers.Tier.BASIC
const MODERATE := KeybindTiers.Tier.MODERATE
const ADVANCED := KeybindTiers.Tier.ADVANCED


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_reset()
	_clear()


func after_each() -> void:
	_reset()
	_clear()


func _reset() -> void:
	KeybindSettings.reset()
	KeybindAxes.reset()
	KeybindAssist.reset()
	KeybindPress.reset()
	KeybindGyro.reset()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _open() -> KeybindControls:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	add_child_autofree(s)
	s.size = KeybindControls.SMALLEST
	await wait_process_frames(2)
	return s


func _menu() -> KeybindSettingsMenu:
	var m := KeybindSettingsMenu.new()
	m.save_path = PATH
	add_child_autofree(m)
	await wait_process_frames(2)
	return m


func _shown(s: KeybindControls, id: String) -> bool:
	var c := s.axes_control(id)
	return c != null and c.is_visible_in_tree()


# --- The tags -----------------------------------------------------------------

func test_every_setting_has_exactly_one_tier() -> void:
	var seen := {}
	for tier: int in KeybindTiers.Tier.values():
		for id in KeybindTiers.settings_in(tier):
			assert_false(seen.has(id), "%s in one tier only" % id)
			seen[id] = tier
	assert_eq(seen.size(), KeybindTiers.SETTINGS.size(), "every setting sits in a tier")
	for id: String in KeybindTiers.SETTINGS:
		assert_has(KeybindTiers.Tier.values(), KeybindTiers.tier_of(id), id)
	assert_eq(KeybindTiers.tier_of("no such setting"), -1)


func test_the_tiers_follow_the_plan() -> void:
	for id in ["rebinding", "prompts", "swap_confirm", "map_my_buttons", "invert"]:
		assert_eq(KeybindTiers.tier_of(id), BASIC, id)
	for id in ["sensitivity", "deadzone", "rumble", "mash", "scope"]:
		assert_eq(KeybindTiers.tier_of(id), MODERATE, id)
	for id in ["trigger", "repeat_filter", "outer_deadzone", "guard", "capture_filter", "turn_boost"]:
		assert_eq(KeybindTiers.tier_of(id), ADVANCED, id)


func test_every_saved_controls_choice_maps_to_a_tagged_setting() -> void:
	# Make a choice of every kind, so every key the add-on saves is in the lists.
	for axis in KeybindAxes.AXES:
		KeybindAxes.set_inverted(axis, true)
		KeybindAxes.set_sensitivity(axis, 1.5)
	for stick: int in KeybindAxes.Stick.values():
		KeybindAxes.set_deadzone(stick, 0.3)
		KeybindAxes.set_outer_deadzone(stick, 0.1)
	for trigger: int in KeybindAxes.Trigger.values():
		KeybindAxes.set_trigger_point(trigger, 0.3)
		KeybindAxes.set_trigger_deadzone(trigger, 0.1)
	KeybindAssist.set_mash(KeybindAssist.Mash.HOLD)
	KeybindAssist.set_repeat_window(200)
	KeybindAssist.set_rumble_strength(0.5)
	KeybindSettings.set_prompt_style(KeybindSettings.PromptStyle.XBOX)
	KeybindSettings.set_swap_confirm(true)
	KeybindTiers.set_tier(ADVANCED)
	var keys: Array = []
	for d: Dictionary in [KeybindAxes.settings(), KeybindAssist.settings(), KeybindGyro.settings(),
			KeybindTouch.settings(), KeybindSettings.settings(), KeybindPress.settings(), KeybindLookFeel.settings()]:
		keys.append_array(d.keys())
	keys.append(KeybindActions.TOGGLE_KEY + "jump")
	keys.append(KeybindGyro.KEY + "enabled")
	keys.append(KeybindTouch.KEY + "jump")
	var named := 0
	for key: String in keys:
		var id := KeybindTiers.setting_of_key(key)
		if key.begins_with(KeybindSettings.KEY) and not key.begins_with(KeybindSettings.KEY + "controls/"):
			assert_eq(id, "", "%s is not a controls setting" % key)
			continue
		named += 1
		assert_ne(KeybindTiers.tier_of(id), -1, "%s -> %s has a tier" % [key, id])
	assert_gt(named, 30, "the controls keys were all looked at")
	KeybindSettings.reset()


func test_no_control_on_the_screen_is_untagged() -> void:
	KeybindTiers.set_tier(ADVANCED)
	var s: KeybindControls = await _open()
	var ids := 0
	for c in s.find_children("*", "Control", true, false):
		var id := String(c.get_meta("focus_id", ""))
		if id == "" or id.begins_with(KeybindActions.TOGGLE_KEY) or "/" not in id:
			continue
		if s.axes_control(id) != c:
			continue  # a key row, not a setting of the "Look and sticks" part
		ids += 1
		var setting := KeybindTiers.setting_of_control(id)
		assert_ne(KeybindTiers.tier_of(setting), -1, "%s -> %s has a tier" % [id, setting])
	assert_gt(ids, 15, "the settings of the screen were looked at")
	for id in ["gyro/enabled", "gyro/calibrate", "gyro/ratchet", "gyro_feel/space", "gyro_feel/deadband", "gyro_x/invert", "gyro_y/sensitivity",
			"touch/move", "touch/reset", "tier/view", "turn_boost/boost", "turn_boost/ramp", "turn_boost/delay", "scope/speed"]:
		assert_ne(KeybindTiers.tier_of(KeybindTiers.setting_of_control(id)), -1, id)


func test_the_developer_only_settings_are_advanced() -> void:
	assert_eq(KeybindTiers.tier_of("guard"), ADVANCED, "the navigation guard")
	assert_eq(KeybindTiers.tier_of("capture_filter"), ADVANCED, "the capture abort filter")


# --- The default ----------------------------------------------------------------

func test_basic_is_the_first_run_view() -> void:
	assert_eq(KeybindTiers.DEFAULT, BASIC)
	assert_eq(KeybindTiers.tier(), BASIC)
	assert_true(KeybindTiers.shows("invert"))
	assert_false(KeybindTiers.shows("sensitivity"))
	assert_false(KeybindTiers.shows("trigger"))


func test_a_file_from_before_the_view_opens_on_basic() -> void:
	# A version 4 file with settings but no view key.
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", KeybindStore.VERSION)
	cfg.set_value("settings", KeybindAxes.KEY + "invert_stick_y", true)
	cfg.set_value("settings", KeybindSettings.KEY + "controls/prompts", KeybindSettings.PromptStyle.XBOX)
	cfg.save(PATH)
	var loaded := KeybindStore.load(PATH)
	KeybindSettings.read_settings(loaded["settings"])
	assert_eq(KeybindTiers.tier(), BASIC)
	assert_eq(KeybindSettings.prompt_style(), KeybindSettings.PromptStyle.XBOX, "the rest still loads")


# --- The filtering --------------------------------------------------------------

func test_each_tier_adds_to_the_one_before() -> void:
	var shows := func(id: String) -> bool: return KeybindTiers.shows(id)
	KeybindTiers.set_tier(BASIC)
	var basic := KeybindTiers.SETTINGS.keys().filter(shows)
	KeybindTiers.set_tier(MODERATE)
	var moderate := KeybindTiers.SETTINGS.keys().filter(shows)
	KeybindTiers.set_tier(ADVANCED)
	var advanced := KeybindTiers.SETTINGS.keys().filter(shows)
	assert_eq(basic.size(), KeybindTiers.settings_in(BASIC).size())
	assert_eq(moderate.size(), basic.size() + KeybindTiers.settings_in(MODERATE).size())
	assert_eq(advanced.size(), KeybindTiers.SETTINGS.size(), "Advanced shows everything")
	for id in basic:
		assert_has(moderate, id, "Moderate keeps " + id)
	for id in moderate:
		assert_has(advanced, id, "Advanced keeps " + id)


func test_the_screen_shows_only_the_settings_of_the_view() -> void:
	var s: KeybindControls = await _open()
	assert_true(_shown(s, "tier/view"), "the picker shows")
	assert_true(_shown(s, "stick_y/invert"), "Basic: invert")
	assert_false(_shown(s, "stick_y/sensitivity"), "Basic: no speed")
	assert_false(_shown(s, "deadzone_left/deadzone"), "Basic: no dead zone")
	assert_false(_shown(s, "trigger_left/point"), "Basic: no trigger")
	assert_false(s.find_child("axes_deadzone_left", true, false).visible, "a line with nothing shown hides")
	var pick := s.axes_control("tier/view") as OptionButton
	pick.select(pick.get_item_index(MODERATE))
	pick.item_selected.emit(pick.get_item_index(MODERATE))
	await wait_process_frames(2)
	assert_eq(KeybindTiers.tier(), MODERATE)
	assert_true(_shown(s, "stick_y/sensitivity"), "Moderate: speed")
	assert_true(_shown(s, "deadzone_left/deadzone"), "Moderate: dead zone")
	assert_false(_shown(s, "deadzone_left/outer"), "Moderate: no outer dead zone")
	assert_false(_shown(s, "trigger_left/point"), "Moderate: no trigger")
	pick = s.axes_control("tier/view") as OptionButton
	pick.select(pick.get_item_index(ADVANCED))
	pick.item_selected.emit(pick.get_item_index(ADVANCED))
	await wait_process_frames(2)
	for id in ["deadzone_left/outer", "trigger_left/point", "trigger_right/deadzone", "mouse_x/sensitivity"]:
		assert_true(_shown(s, id), "Advanced: " + id)


func test_the_view_can_be_switched_off_by_your_game() -> void:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	s.show_tiers = false
	add_child_autofree(s)
	await wait_process_frames(2)
	assert_null(s.axes_control("tier/view"), "no picker")
	assert_true(_shown(s, "trigger_left/point"), "everything shows")


func test_the_settings_menu_hides_the_rows_above_the_view() -> void:
	var m: KeybindSettingsMenu = await _menu()
	var view := m.find_child("Controls view", true, false) as OptionButton
	assert_not_null(view, "the menu has the picker")
	assert_eq(view.get_selected_id(), BASIC)
	assert_true((m.find_child("Button prompts", true, false) as Control).visible, "Basic: prompts")
	assert_true((m.find_child("Swap confirm and back", true, false) as Control).visible, "Basic: swap")
	assert_false((m.find_child("Mash events", true, false) as Control).visible, "Basic: no mash")
	assert_false((m.find_child("Rumble", true, false) as Control).visible, "Basic: no rumble")
	assert_false((m.find_child("Test rumble", true, false) as Control).visible, "Basic: no test")
	assert_false((m.find_child("Repeat filter", true, false) as Control).visible, "Basic: no repeat filter")
	view.select(view.get_item_index(MODERATE))
	view.item_selected.emit(view.get_item_index(MODERATE))
	assert_true((m.find_child("Mash events", true, false) as Control).visible, "Moderate: mash")
	assert_true((m.find_child("Rumble", true, false) as Control).visible, "Moderate: rumble")
	assert_false((m.find_child("Repeat filter", true, false) as Control).visible, "Moderate: no repeat filter")
	view.select(view.get_item_index(ADVANCED))
	view.item_selected.emit(view.get_item_index(ADVANCED))
	assert_true((m.find_child("Repeat filter", true, false) as Control).visible, "Advanced: repeat filter")
	assert_eq(KeybindStore.get_setting(KeybindTiers.SAVE_KEY, -1, PATH), ADVANCED, "saved")


func test_the_menu_and_its_controls_tab_agree() -> void:
	var m: KeybindSettingsMenu = await _menu()
	m.controls().show_axes = true
	await wait_process_frames(1)
	var view := m.find_child("Controls view", true, false) as OptionButton
	view.select(view.get_item_index(ADVANCED))
	view.item_selected.emit(view.get_item_index(ADVANCED))
	await wait_process_frames(1)
	var tab_pick := m.controls().axes_control("tier/view") as OptionButton
	assert_eq(tab_pick.get_selected_id(), ADVANCED, "the Controls tab follows the menu")
	tab_pick.select(tab_pick.get_item_index(BASIC))
	tab_pick.item_selected.emit(tab_pick.get_item_index(BASIC))
	await wait_process_frames(1)
	assert_eq(view.get_selected_id(), BASIC, "the menu follows the Controls tab")
	assert_false((m.find_child("Repeat filter", true, false) as Control).visible)


# --- Save and load --------------------------------------------------------------

func test_the_view_is_saved_and_read_back() -> void:
	var s: KeybindControls = await _open()
	var pick := s.axes_control("tier/view") as OptionButton
	pick.select(pick.get_item_index(ADVANCED))
	pick.item_selected.emit(pick.get_item_index(ADVANCED))
	await wait_process_frames(1)
	assert_eq(KeybindStore.get_setting(KeybindTiers.SAVE_KEY, -1, PATH), ADVANCED, "in the file")
	KeybindSettings.reset()
	assert_eq(KeybindTiers.tier(), BASIC, "a restart forgets until the file is read")
	KeybindSettings.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindTiers.tier(), ADVANCED, "the file brings it back")


func test_a_bad_view_in_the_file_is_skipped_or_pulled_in() -> void:
	KeybindSettings.read_settings({KeybindTiers.SAVE_KEY: "advanced"})
	assert_eq(KeybindTiers.tier(), BASIC, "a word is skipped")
	KeybindSettings.read_settings({KeybindTiers.SAVE_KEY: 9})
	assert_eq(KeybindTiers.tier(), ADVANCED, "too high is pulled in")
	KeybindSettings.read_settings({KeybindTiers.SAVE_KEY: -3})
	assert_eq(KeybindTiers.tier(), BASIC, "too low is pulled in")


func test_the_picker_keeps_the_focus() -> void:
	var s: KeybindControls = await _open()
	var pick := s.axes_control("tier/view") as OptionButton
	pick.grab_focus()
	pick.select(pick.get_item_index(MODERATE))
	pick.item_selected.emit(pick.get_item_index(MODERATE))
	await wait_process_frames(2)
	assert_eq(get_viewport().gui_get_focus_owner(), s.axes_control("tier/view"))
