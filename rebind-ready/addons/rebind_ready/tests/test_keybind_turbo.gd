extends GutTest
## KeybindTurbo: turbo and auto-repeat on the actions the developer offers, at
## a rate the player sets, with a mode per action.

const PATH := "user://test_keybind_turbo.cfg"

var _now := 0
var _frame := 0
var _held := {}


func before_each() -> void:
	KeybindTurbo.reset()
	_now = 1000
	_frame = 0
	_held.clear()
	KeybindTurbo.clock = func() -> int: return _now
	KeybindTurbo.frame_probe = func() -> int: return _frame
	KeybindTurbo.down_probe = func(a: StringName) -> bool: return _held.get(a, false)


func after_each() -> void:
	KeybindTurbo.reset()
	KeybindSettings.reset()
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	KeybindTurbo.clock = Callable()
	KeybindTurbo.frame_probe = Callable()
	KeybindTurbo.down_probe = Callable()
	Input.action_release("jump")


## Steps one frame `msec` on with the action held or not; true when it fired.
func _tick(action: StringName, down: bool, msec: int = 10) -> bool:
	_now += msec
	_frame += 1
	_held[action] = down
	return KeybindTurbo.fired(action)


## How many times the action fires over a run of frames.
func _count(action: StringName, down: bool, frames: int, msec: int = 10) -> int:
	var n := 0
	for i in frames:
		if _tick(action, down, msec):
			n += 1
	return n


func test_off_fires_once_per_press() -> void:
	KeybindTurbo.offer(&"fire")
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.OFF, "off by default")
	assert_true(_tick(&"fire", true), "the press fires")
	assert_eq(_count(&"fire", true, 100), 0, "a second of holding fires nothing more")
	assert_false(_tick(&"fire", false))
	assert_true(_tick(&"fire", true), "the next press fires")


func test_while_held_repeats_at_the_rate() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.WHILE_HELD)
	KeybindTurbo.set_rate(10)
	assert_eq(KeybindTurbo.period(), 100)
	assert_true(_tick(&"fire", true), "the press fires at once")
	assert_eq(_count(&"fire", true, 100), 10, "ten more over a second at 10 a second")
	assert_eq(_count(&"fire", false, 100), 0, "let go: it stops")


func test_the_rate_sets_how_often_it_repeats() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.WHILE_HELD)
	KeybindTurbo.set_rate(20)
	_tick(&"fire", true)
	assert_eq(_count(&"fire", true, 100), 20)
	KeybindTurbo.set_rate(99)
	assert_eq(KeybindTurbo.rate(), KeybindTurbo.RATE_MAX, "held at the top")
	KeybindTurbo.set_rate(0)
	assert_eq(KeybindTurbo.rate(), KeybindTurbo.RATE_MIN, "held at the bottom")


func test_auto_starts_on_one_press_and_stops_on_the_next() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.AUTO)
	KeybindTurbo.set_rate(10)
	assert_true(_tick(&"fire", true), "the press starts it and fires")
	assert_false(_tick(&"fire", false))
	assert_true(KeybindTurbo.auto_running(&"fire"))
	assert_eq(_count(&"fire", false, 100), 10, "it keeps firing with the button up")
	assert_false(_tick(&"fire", true), "the next press stops it and does not fire")
	assert_false(KeybindTurbo.auto_running(&"fire"))
	assert_eq(_count(&"fire", true, 50) + _count(&"fire", false, 50), 0, "stopped")


func test_an_action_not_offered_never_repeats() -> void:
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.WHILE_HELD)
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.OFF, "the mode is refused")
	assert_true(_tick(&"fire", true), "a plain press still fires")
	assert_eq(_count(&"fire", true, 100), 0)


func test_forbid_takes_turbo_away() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.WHILE_HELD)
	KeybindTurbo.forbid(&"fire")
	assert_false(KeybindTurbo.is_offered(&"fire"))
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.OFF)
	_tick(&"fire", true)
	assert_eq(_count(&"fire", true, 100), 0, "a forbidden action fires once per press")
	assert_false(KeybindTurbo.settings().has("turbo/mode/fire"), "and its mode is not saved")


func test_asked_twice_in_one_frame_it_answers_the_same() -> void:
	KeybindTurbo.offer(&"fire")
	assert_true(_tick(&"fire", true))
	assert_true(KeybindTurbo.fired(&"fire"), "the same frame answers the same")


func test_forget_drops_a_press_and_stops_auto() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.AUTO)
	_tick(&"fire", true)
	_tick(&"fire", false)
	assert_true(KeybindTurbo.auto_running(&"fire"))
	KeybindTurbo.forget()
	assert_eq(_count(&"fire", false, 50), 0, "auto stopped")
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.WHILE_HELD)
	_held[&"fire"] = true
	KeybindTurbo.forget()
	assert_eq(_count(&"fire", true, 50), 0, "a press from before forget() fires nothing")
	_tick(&"fire", false)
	assert_true(_tick(&"fire", true), "a new press fires")


func test_the_choices_save_and_load() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.offer(&"scroll")
	KeybindTurbo.set_rate(15)
	KeybindTurbo.set_mode(&"fire", KeybindTurbo.Mode.AUTO)
	KeybindTurbo.set_mode(&"scroll", KeybindTurbo.Mode.WHILE_HELD)
	assert_eq(KeybindStore.write_settings(KeybindTurbo.settings(), PATH), OK)
	KeybindTurbo.reset()
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.offer(&"scroll")
	KeybindTurbo.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq(KeybindTurbo.rate(), 15)
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.AUTO)
	assert_eq(KeybindTurbo.mode(&"scroll"), KeybindTurbo.Mode.WHILE_HELD)


func test_damaged_settings_are_skipped_or_held_in_range() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.read_settings({
		"turbo/rate": 500,
		"turbo/mode/fire": "fast",
		"turbo/mode/kick": KeybindTurbo.Mode.AUTO,
	})
	assert_eq(KeybindTurbo.rate(), KeybindTurbo.RATE_MAX, "out of range is held in range")
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.OFF, "the wrong type is left out")
	assert_eq(KeybindTurbo.mode(&"kick"), KeybindTurbo.Mode.OFF, "an action not offered is left out")
	KeybindTurbo.read_settings({"turbo/mode/fire": 9})
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.OFF, "an unknown mode is left out")


func test_it_reads_the_live_input_map() -> void:
	KeybindTurbo.down_probe = Callable()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindTurbo.offer(&"jump")
	KeybindTurbo.set_mode(&"jump", KeybindTurbo.Mode.WHILE_HELD)
	Input.action_press("jump")
	_frame += 1
	assert_true(KeybindTurbo.fired(&"jump"), "the press fires")
	_frame += 1
	_now += KeybindTurbo.period()
	assert_true(KeybindTurbo.fired(&"jump"), "held one period: it fires again")
	assert_eq(KeybindTurbo.label_of(&"jump"), "Jump", "the menu names it by its label")


func test_the_settings_menu_shows_turbo_once_an_action_is_offered() -> void:
	KeybindSettings.set_controls_tier(KeybindTiers.Tier.MODERATE)
	var bare := KeybindSettingsMenu.new()
	add_child_autofree(bare)
	await wait_process_frames(2)
	assert_false((bare.find_child("Turbo rate", true, false) as Control).visible, "no row with nothing offered")
	KeybindTurbo.offer(&"fire")
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	assert_true((menu.find_child("Turbo rate", true, false) as Control).visible, "shows on Moderate")
	(menu.find_child("Turbo rate", true, false) as HSlider).value = 12
	assert_eq(KeybindTurbo.rate(), 12)
	assert_eq(int(KeybindStore.get_setting("turbo/rate", -1, PATH)), 12, "saved")
	var pick := menu.turbo_control(&"fire")
	assert_not_null(pick, "one choice per offered action")
	pick.select(pick.get_item_index(KeybindTurbo.Mode.AUTO))
	pick.item_selected.emit(pick.get_item_index(KeybindTurbo.Mode.AUTO))
	assert_eq(KeybindTurbo.mode(&"fire"), KeybindTurbo.Mode.AUTO)
	assert_eq(int(KeybindStore.get_setting("turbo/mode/fire", -1, PATH)), KeybindTurbo.Mode.AUTO, "saved")
	assert_null(menu.turbo_control(&"jump"), "an action not offered has no choice")
	KeybindSettings.set_controls_tier(KeybindTiers.Tier.BASIC)
	var basic := KeybindSettingsMenu.new()
	add_child_autofree(basic)
	await wait_process_frames(2)
	assert_false((basic.find_child("Turbo rate", true, false) as Control).visible, "hidden on Basic")
