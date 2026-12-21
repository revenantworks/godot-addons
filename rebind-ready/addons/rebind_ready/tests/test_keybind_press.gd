extends GutTest
## KeybindPress: press modes the developer declares per action (tap, long
## press, double tap, release) and the timing the player sets for all of them.

var _now := 0
var _frame := 0
var _held := {}


func before_each() -> void:
	KeybindPress.reset()
	_now = 1000
	_frame = 0
	_held.clear()
	KeybindPress.clock = func() -> int: return _now
	KeybindPress.frame_probe = func() -> int: return _frame
	KeybindPress.down_probe = func(a: StringName) -> bool: return _held.get(a, false)


const PATH := "user://test_keybind_press.cfg"


func after_each() -> void:
	KeybindPress.reset()
	KeybindMotor.reset()
	KeybindSettings.reset()
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	KeybindPress.clock = Callable()
	KeybindPress.frame_probe = Callable()
	KeybindPress.down_probe = Callable()
	Input.action_release("jump")


## Steps one frame `msec` on with the action held or not, and returns what
## happened on it, in GESTURES order.
func _tick(action: StringName, down: bool, msec: int = 16) -> Array:
	_now += msec
	_frame += 1
	_held[action] = down
	var out := []
	for g in KeybindPress.GESTURES:
		if KeybindPress.happened(action, g):
			out.append(g)
	return out


## Every gesture that happens over a run of frames.
func _run(action: StringName, down: bool, frames: int, msec: int = 16) -> Array:
	var out := []
	for i in frames:
		out.append_array(_tick(action, down, msec))
	return out


func test_a_tap_is_a_press_let_go_before_the_hold_time() -> void:
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	assert_eq(_tick(&"use", true), [], "nothing on the press itself")
	assert_eq(_run(&"use", true, 5), [], "nothing while it is held briefly")
	assert_eq(_tick(&"use", false), [KeybindPress.TAP], "the tap on the release")
	assert_eq(_run(&"use", false, 3), [], "and only once")


func test_a_hold_never_leaks_a_tap() -> void:
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	_tick(&"use", true)
	var seen := _run(&"use", true, 40)  # 640 ms, past the 500 ms hold time
	assert_eq(seen, [KeybindPress.LONG], "one long press")
	assert_eq(_tick(&"use", false), [], "no tap when the long press is let go")


func test_the_long_press_fires_at_the_hold_time_once_per_press() -> void:
	KeybindPress.declare(&"use", [KeybindPress.LONG])
	_tick(&"use", true, 0)
	assert_eq(_tick(&"use", true, 499), [], "not before 500 ms")
	assert_eq(_tick(&"use", true, 1), [KeybindPress.LONG], "at 500 ms")
	assert_eq(_run(&"use", true, 10, 100), [], "once per press")
	_tick(&"use", false)
	_tick(&"use", true, 0)
	assert_eq(_tick(&"use", true, 500), [KeybindPress.LONG], "the next press can long press again")


func test_a_double_tap_fires_on_the_second_press_and_never_a_tap() -> void:
	KeybindPress.declare(&"dodge", [KeybindPress.TAP, KeybindPress.DOUBLE])
	_tick(&"dodge", true)
	assert_eq(_tick(&"dodge", false), [], "the first tap waits")
	assert_eq(_tick(&"dodge", true, 100), [KeybindPress.DOUBLE], "the second press is the double tap")
	assert_eq(_tick(&"dodge", false), [], "its release is no tap")
	assert_eq(_run(&"dodge", false, 30), [], "and the first tap never fires")


func test_a_single_tap_waits_out_the_double_tap_window() -> void:
	KeybindPress.declare(&"dodge", [KeybindPress.TAP, KeybindPress.DOUBLE])
	_tick(&"dodge", true)
	_tick(&"dodge", false)
	assert_eq(_tick(&"dodge", false, 300), [], "not inside the 300 ms window")
	assert_eq(_tick(&"dodge", false, 1), [KeybindPress.TAP], "the tap once the window is over")
	assert_eq(_tick(&"dodge", true, 10), [], "a press after the window starts afresh")


func test_release_fires_on_every_let_go() -> void:
	KeybindPress.declare(&"charge", [KeybindPress.LONG, KeybindPress.RELEASE])
	_tick(&"charge", true)
	assert_eq(_run(&"charge", true, 40), [KeybindPress.LONG])
	assert_eq(_tick(&"charge", false), [KeybindPress.RELEASE], "the release after a long press")
	_tick(&"charge", true)
	assert_eq(_tick(&"charge", false), [KeybindPress.RELEASE], "and after a short one")


func test_asked_twice_in_one_frame_it_answers_the_same() -> void:
	KeybindPress.declare(&"use", [KeybindPress.TAP])
	_tick(&"use", true)
	_now += 16
	_frame += 1
	_held[&"use"] = false
	assert_true(KeybindPress.happened(&"use", KeybindPress.TAP))
	assert_true(KeybindPress.happened(&"use", KeybindPress.TAP), "same frame, same answer")
	_frame += 1
	assert_false(KeybindPress.happened(&"use", KeybindPress.TAP), "the next frame, gone")


func test_the_player_sets_the_hold_time_and_the_double_tap_window() -> void:
	KeybindPress.set_hold_time(1200)
	KeybindPress.declare(&"use", [KeybindPress.LONG])
	_tick(&"use", true, 0)
	assert_eq(_tick(&"use", true, 1000), [], "not at 1 second")
	assert_eq(_tick(&"use", true, 200), [KeybindPress.LONG], "at 1.2 seconds")
	KeybindPress.set_double_window(800)
	KeybindPress.declare(&"dodge", [KeybindPress.DOUBLE])
	_tick(&"dodge", true)
	_tick(&"dodge", false)
	assert_eq(_tick(&"dodge", true, 700), [KeybindPress.DOUBLE], "a slow double tap counts at 800 ms")


func test_the_timings_hold_in_range() -> void:
	KeybindPress.set_hold_time(10)
	assert_eq(KeybindPress.hold_time(), KeybindPress.HOLD_MIN)
	KeybindPress.set_hold_time(99999)
	assert_eq(KeybindPress.hold_time(), KeybindPress.HOLD_MAX)
	KeybindPress.set_double_window(1)
	assert_eq(KeybindPress.double_window(), KeybindPress.DOUBLE_MIN)
	KeybindPress.set_double_window(99999)
	assert_eq(KeybindPress.double_window(), KeybindPress.DOUBLE_MAX)


func test_fast_menu_holds_shorten_only_menu_holds() -> void:
	KeybindPress.declare(&"craft", [KeybindPress.LONG], true)
	KeybindPress.declare(&"use", [KeybindPress.LONG])
	assert_true(KeybindPress.is_menu_hold(&"craft"))
	KeybindPress.set_fast_menu_holds(true)
	assert_eq(KeybindPress.hold_time_of(&"craft"), KeybindPress.FAST_MENU_MS)
	assert_eq(KeybindPress.hold_time_of(&"use"), KeybindPress.HOLD_DEFAULT, "a game hold keeps its time")
	_tick(&"craft", true, 0)
	assert_eq(_tick(&"craft", true, 100), [KeybindPress.LONG], "the menu hold is done at 0.1 seconds")


func test_with_long_presses_and_double_taps_off_one_job_fires_on_a_press() -> void:
	KeybindPress.declare(&"craft", [KeybindPress.LONG])
	KeybindPress.declare(&"dodge", [KeybindPress.DOUBLE, KeybindPress.RELEASE])
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	KeybindPress.set_timed_presses(false)
	assert_eq(_tick(&"craft", true), [KeybindPress.LONG], "a long press on the press")
	assert_eq(_run(&"craft", true, 40), [], "once")
	assert_eq(_tick(&"dodge", true), [KeybindPress.DOUBLE], "a double tap on one press")
	assert_eq(_tick(&"dodge", false), [KeybindPress.RELEASE], "its release still counts")
	_tick(&"use", true)
	assert_eq(_run(&"use", true, 40), [KeybindPress.LONG], "two jobs keep their timing")


func test_hold_progress_fills_while_held() -> void:
	KeybindPress.declare(&"craft", [KeybindPress.LONG], true)
	_tick(&"craft", true, 0)
	_now += 250
	_frame += 1
	assert_almost_eq(KeybindPress.hold_progress(&"craft"), 0.5, 0.01, "half way at 250 of 500 ms")
	_tick(&"craft", true, 300)
	assert_eq(KeybindPress.hold_progress(&"craft"), 1.0, "full once done")
	_tick(&"craft", false)
	assert_eq(KeybindPress.hold_progress(&"craft"), 0.0, "empty when let go")


func test_an_action_never_declared_does_nothing() -> void:
	assert_eq(_tick(&"use", true), [])
	assert_eq(_tick(&"use", false), [])
	assert_eq(KeybindPress.gestures_of(&"use"), [])
	KeybindPress.declare(&"use", ["tap", "wiggle", "tap"])
	assert_eq(KeybindPress.gestures_of(&"use"), ["tap"], "unknown and repeated presses are left out")


func test_forget_drops_a_press_in_progress() -> void:
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	_tick(&"use", true)
	KeybindPress.forget()
	assert_eq(_run(&"use", true, 40), [], "a press from before is no long press")
	assert_eq(_tick(&"use", false), [], "nor a tap")


func test_the_choices_save_and_load() -> void:
	KeybindPress.set_hold_time(900)
	KeybindPress.set_double_window(450)
	KeybindPress.set_fast_menu_holds(true)
	KeybindPress.set_timed_presses(false)
	var saved := KeybindPress.settings()
	KeybindPress.reset()
	KeybindPress.read_settings(saved)
	assert_eq(KeybindPress.hold_time(), 900)
	assert_eq(KeybindPress.double_window(), 450)
	assert_true(KeybindPress.fast_menu_holds())
	assert_false(KeybindPress.timed_presses())
	KeybindPress.read_settings({"press/hold_ms": "long", "press/timed": 1, "press/double_ms": 5000.0})
	assert_eq(KeybindPress.hold_time(), 900, "the wrong type is left out")
	assert_false(KeybindPress.timed_presses(), "a number is no bool")
	assert_eq(KeybindPress.double_window(), KeybindPress.DOUBLE_MAX, "out of range is held in range")


func test_it_reads_the_live_input_map() -> void:
	KeybindPress.down_probe = Callable()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindPress.declare(&"jump", [KeybindPress.TAP])
	Input.action_press("jump")
	_frame += 1
	assert_false(KeybindPress.happened(&"jump", KeybindPress.TAP), "held")
	Input.action_release("jump")
	_frame += 1
	_now += 50
	assert_true(KeybindPress.happened(&"jump", KeybindPress.TAP), "let go: a tap")


func test_the_settings_menu_shows_the_timing_once_an_action_is_declared() -> void:
	KeybindSettings.set_controls_tier(KeybindTiers.Tier.MODERATE)
	var bare := KeybindSettingsMenu.new()
	add_child_autofree(bare)
	await wait_process_frames(2)
	assert_false((bare.find_child("Hold time", true, false) as Control).visible, "no row with nothing declared")
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	var menu := KeybindSettingsMenu.new()
	menu.save_path = PATH
	add_child_autofree(menu)
	await wait_process_frames(2)
	for row in ["Hold time", "Double tap window", "Fast menu holds", "Long presses and double taps"]:
		assert_true((menu.find_child(row, true, false) as Control).visible, "%s shows on Moderate" % row)
	(menu.find_child("Hold time", true, false) as HSlider).value = 800
	assert_eq(KeybindPress.hold_time(), 800)
	assert_eq(int(KeybindStore.get_setting("press/hold_ms", -1, PATH)), 800, "saved")
	(menu.find_child("Fast menu holds", true, false) as CheckButton).button_pressed = true
	assert_true(KeybindPress.fast_menu_holds())
	assert_eq(KeybindStore.get_setting("press/fast_menu", false, PATH), true, "saved")
	KeybindSettings.set_controls_tier(KeybindTiers.Tier.BASIC)
	var basic := KeybindSettingsMenu.new()
	add_child_autofree(basic)
	await wait_process_frames(2)
	assert_false((basic.find_child("Hold time", true, false) as Control).visible, "hidden on Basic")


func test_motor_assists_set_the_press_timing() -> void:
	KeybindMotor.apply(KeybindMotor.Level.SOME)
	assert_true(KeybindPress.fast_menu_holds(), "Some: fast menu holds")
	assert_true(KeybindPress.timed_presses(), "Some keeps long presses and double taps")
	KeybindMotor.apply(KeybindMotor.Level.FULL)
	assert_true(KeybindPress.fast_menu_holds())
	assert_false(KeybindPress.timed_presses(), "Full: plain presses")
	assert_eq(KeybindMotor.current(), KeybindMotor.Level.FULL)
	KeybindMotor.apply(KeybindMotor.Level.OFF)
	assert_false(KeybindPress.fast_menu_holds(), "Off puts them back")
	assert_true(KeybindPress.timed_presses())
	assert_eq(KeybindMotor.unreset_keys(), [], "Off undoes both")
